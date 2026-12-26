#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGINS=("wjt-coding" "conductor")

USE_SYMLINK=false
GEMINI_DIR=""

HAS_CYGPATH=false
if command -v cygpath >/dev/null 2>&1; then
  HAS_CYGPATH=true
fi

usage() {
  cat <<'EOF'
Usage: install_cgywin.sh [OPTIONS]

Install the wjt-coding and conductor plugins into the local Antigravity / Jetski CLI
from a Cygwin shell.

Options:
  --symlink           Link plugins into <gemini-dir>/config/plugins using a Windows
                      directory junction (falling back to a native Windows symlink)
                      instead of copying via the CLI's `plugin install` command.
  --gemini-dir <dir>  Override the target Gemini config root (accepts POSIX or Windows
                      paths; default: %USERPROFILE%\.gemini, or ~/.gemini if unset).
  -h, --help          Show this help message and exit.

Environment:
  AGY_CLI             Explicit POSIX or Windows path to the `agy` / `jetski-cli` binary.
EOF
}

to_posix_path() {
  local path="$1"
  if [[ "$HAS_CYGPATH" == true ]]; then
    cygpath -u "$path"
  else
    printf '%s\n' "$path"
  fi
}

to_win_path() {
  local path="$1"
  if [[ "$HAS_CYGPATH" == true ]]; then
    cygpath -w "$path"
  else
    printf '%s\n' "$path"
  fi
}

normalize_cli_path() {
  local path
  local base
  path="$(to_posix_path "$1")"
  base="${path##*/}"
  if [[ "$base" != *.* && -f "${path}.exe" && -x "${path}.exe" ]]; then
    printf '%s\n' "${path}.exe"
    return 0
  fi
  printf '%s\n' "$path"
}

is_windows_cli() {
  local lower="${1,,}"
  case "$lower" in
    *.exe|*.cmd|*.bat|*.com) return 0 ;;
    *) return 1 ;;
  esac
}

default_gemini_dir() {
  if [[ -n "${USERPROFILE:-}" ]]; then
    printf '%s/.gemini\n' "$(to_posix_path "$USERPROFILE")"
    return 0
  fi
  if command -v cmd.exe >/dev/null 2>&1; then
    local win_profile
    win_profile="$(cmd.exe /c "echo %USERPROFILE%" 2>/dev/null | tr -d '\r' || true)"
    if [[ -n "$win_profile" && "$win_profile" != "%USERPROFILE%" ]]; then
      printf '%s/.gemini\n' "$(to_posix_path "$win_profile")"
      return 0
    fi
  fi
  printf '%s/.gemini\n' "$HOME"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --symlink)
      USE_SYMLINK=true
      shift
      ;;
    --gemini-dir)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Error: --gemini-dir requires a directory argument." >&2
        exit 1
      fi
      GEMINI_DIR="$2"
      shift 2
      ;;
    --gemini-dir=*)
      GEMINI_DIR="${1#*=}"
      if [[ -z "$GEMINI_DIR" ]]; then
        echo "Error: --gemini-dir requires a non-empty directory argument." >&2
        exit 1
      fi
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ "$HAS_CYGPATH" == false ]]; then
  echo "Warning: 'cygpath' not found; path conversion for Windows executables will be skipped." >&2
fi

find_cli() {
  local candidate
  local resolved

  if [[ -n "${AGY_CLI:-}" ]]; then
    candidate="$(normalize_cli_path "$AGY_CLI")"
    if [[ -f "$candidate" && -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
    resolved="$(command -v "$AGY_CLI" 2>/dev/null || true)"
    if [[ -n "$resolved" ]]; then
      resolved="$(normalize_cli_path "$resolved")"
      if [[ -f "$resolved" && -x "$resolved" ]]; then
        printf '%s\n' "$resolved"
        return 0
      fi
    fi
    echo "Error: AGY_CLI='$AGY_CLI' is not executable or not found on PATH." >&2
    return 1
  fi

  local candidates=()
  candidates+=("$(command -v agy.exe 2>/dev/null || true)")
  candidates+=("$(command -v agy 2>/dev/null || true)")
  if [[ -n "${LOCALAPPDATA:-}" ]]; then
    candidates+=("$(to_posix_path "$LOCALAPPDATA")/agy/bin/agy.exe")
  fi
  if [[ -n "${USERPROFILE:-}" ]]; then
    local win_profile_posix
    win_profile_posix="$(to_posix_path "$USERPROFILE")"
    candidates+=("$win_profile_posix/AppData/Local/agy/bin/agy.exe")
    candidates+=("$win_profile_posix/.local/bin/agy.exe")
    candidates+=("$win_profile_posix/.local/bin/agy")
  fi
  candidates+=("$HOME/.local/bin/agy.exe")
  candidates+=("$HOME/.local/bin/agy")
  candidates+=("$(command -v jetski-cli.exe 2>/dev/null || true)")
  candidates+=("$(command -v jetski-cli 2>/dev/null || true)")
  candidates+=("/google/bin/releases/jetski-devs/tools/cli")

  for candidate in "${candidates[@]}"; do
    if [[ -z "$candidate" ]]; then
      continue
    fi
    candidate="$(normalize_cli_path "$candidate")"
    if [[ -f "$candidate" && -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  for candidate in \
    "$(command -v jetski.exe 2>/dev/null || true)" \
    "$(command -v jetski 2>/dev/null || true)"
  do
    if [[ -z "$candidate" ]]; then
      continue
    fi
    candidate="$(normalize_cli_path "$candidate")"
    if [[ -f "$candidate" && -x "$candidate" ]] && "$candidate" plugin --help >/dev/null 2>&1; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  return 1
}

if [[ -n "$GEMINI_DIR" ]]; then
  GEMINI_DIR="$(to_posix_path "$GEMINI_DIR")"
  mkdir -p "$GEMINI_DIR"
  GEMINI_DIR="$(cd -- "$GEMINI_DIR" && pwd -P)"
fi

run_cli() {
  if [[ -n "$GEMINI_DIR" ]]; then
    local cli_gemini_dir="$GEMINI_DIR"
    if is_windows_cli "$CLI_BIN"; then
      cli_gemini_dir="$(to_win_path "$GEMINI_DIR")"
    fi
    "$CLI_BIN" --gemini_dir="$cli_gemini_dir" "$@"
  else
    "$CLI_BIN" "$@"
  fi
}

remove_existing_dest() {
  local dest="$1"
  if [[ -L "$dest" ]]; then
    if [[ "$HAS_CYGPATH" == true ]] && command -v cmd.exe >/dev/null 2>&1; then
      local win_dest
      win_dest="$(to_win_path "$dest")"
      if (cd -- "$(dirname -- "$dest")" 2>/dev/null || true; cmd.exe /c rmdir "$win_dest") >/dev/null 2>&1; then
        return 0
      fi
    fi
    rm -f "$dest"
  elif [[ -e "$dest" ]]; then
    rm -rf "$dest"
  fi
}

create_plugin_link() {
  local plugin="$1"
  local src="$2"
  local dest="$3"
  local win_src
  local win_dest

  win_src="$(to_win_path "$src")"
  win_dest="$(to_win_path "$dest")"

  if [[ "$HAS_CYGPATH" == true ]] && command -v cmd.exe >/dev/null 2>&1; then
    if (cd -- "$(dirname -- "$dest")" 2>/dev/null || true; cmd.exe /c mklink /J "$win_dest" "$win_src") >/dev/null 2>&1; then
      echo "Linked (junction) $plugin -> $dest ($win_dest)"
      return 0
    fi
  fi

  if CYGWIN="winsymlinks:nativestrict" ln -s "$src" "$dest" 2>/dev/null; then
    echo "Linked (native symlink) $plugin -> $dest"
    return 0
  fi

  echo "Error: failed to create a Windows-readable link for $plugin at $win_dest." >&2
  echo "Re-run without --symlink to copy via the CLI, or enable Windows Developer Mode." >&2
  return 1
}

for plugin in "${PLUGINS[@]}"; do
  if [[ ! -f "$SCRIPT_DIR/$plugin/plugin.json" ]]; then
    echo "Error: plugin manifest not found at $SCRIPT_DIR/$plugin/plugin.json" >&2
    exit 1
  fi
done

if [[ "$USE_SYMLINK" == true ]]; then
  if [[ -n "$GEMINI_DIR" ]]; then
    TARGET_GEMINI_DIR="$GEMINI_DIR"
  else
    TARGET_GEMINI_DIR="$(default_gemini_dir)"
  fi
  TARGET_PLUGINS_DIR="$TARGET_GEMINI_DIR/config/plugins"
  mkdir -p "$TARGET_PLUGINS_DIR"

  for plugin in "${PLUGINS[@]}"; do
    src="$SCRIPT_DIR/$plugin"
    dest="$TARGET_PLUGINS_DIR/$plugin"
    remove_existing_dest "$dest"
    create_plugin_link "$plugin" "$src" "$dest"
  done

  if CLI_BIN="$(find_cli 2>/dev/null)"; then
    echo
    run_cli plugin list
  fi
  exit 0
fi

if ! CLI_BIN="$(find_cli)"; then
  echo "Error: could not locate Antigravity CLI ('agy' / 'agy.exe') or Jetski CLI." >&2
  echo "Install Antigravity CLI (https://antigravity.google/docs/cli-getting-started)," >&2
  echo "set AGY_CLI=/path/to/cli, or re-run with --symlink." >&2
  exit 1
fi

echo "Using CLI: $CLI_BIN"
for plugin in "${PLUGINS[@]}"; do
  plugin_path="$SCRIPT_DIR/$plugin"
  if is_windows_cli "$CLI_BIN"; then
    plugin_path="$(to_win_path "$plugin_path")"
  fi
  echo "Installing $plugin..."
  run_cli plugin install "$plugin_path"
done

echo
run_cli plugin list
