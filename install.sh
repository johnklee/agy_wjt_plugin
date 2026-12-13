#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGINS=("wjt-coding" "conductor")

USE_SYMLINK=false
GEMINI_DIR=""

usage() {
  cat <<'EOF'
Usage: install.sh [OPTIONS]

Install the wjt-coding and conductor plugins into the local Antigravity / Jetski CLI.

Options:
  --symlink           Symlink plugins into <gemini-dir>/config/plugins instead of
                      copying via the CLI's `plugin install` command.
  --gemini-dir <dir>  Override the target Gemini config root (default: ~/.gemini).
  -h, --help          Show this help message and exit.

Environment:
  AGY_CLI             Explicit path to the `agy` / `jetski-cli` binary.
EOF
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

find_cli() {
  if [[ -n "${AGY_CLI:-}" ]]; then
    if [[ -f "$AGY_CLI" && -x "$AGY_CLI" ]]; then
      printf '%s\n' "$AGY_CLI"
      return 0
    fi
    local resolved
    resolved="$(command -v "$AGY_CLI" 2>/dev/null || true)"
    if [[ -n "$resolved" && -f "$resolved" && -x "$resolved" ]]; then
      printf '%s\n' "$resolved"
      return 0
    fi
    echo "Error: AGY_CLI='$AGY_CLI' is not executable or not found on PATH." >&2
    return 1
  fi

  local candidate
  for candidate in \
    "$(command -v agy 2>/dev/null || true)" \
    "$HOME/.local/bin/agy" \
    "$(command -v jetski-cli 2>/dev/null || true)" \
    "/google/bin/releases/jetski-devs/tools/cli"
  do
    if [[ -n "$candidate" && -f "$candidate" && -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done

  candidate="$(command -v jetski 2>/dev/null || true)"
  if [[ -n "$candidate" && -f "$candidate" && -x "$candidate" ]] && "$candidate" plugin --help >/dev/null 2>&1; then
    printf '%s\n' "$candidate"
    return 0
  fi

  return 1
}

if [[ -n "$GEMINI_DIR" ]]; then
  mkdir -p "$GEMINI_DIR"
  GEMINI_DIR="$(cd -- "$GEMINI_DIR" && pwd -P)"
fi

run_cli() {
  if [[ -n "$GEMINI_DIR" ]]; then
    "$CLI_BIN" --gemini_dir="$GEMINI_DIR" "$@"
  else
    "$CLI_BIN" "$@"
  fi
}

for plugin in "${PLUGINS[@]}"; do
  if [[ ! -f "$SCRIPT_DIR/$plugin/plugin.json" ]]; then
    echo "Error: plugin manifest not found at $SCRIPT_DIR/$plugin/plugin.json" >&2
    exit 1
  fi
done

if [[ "$USE_SYMLINK" == true ]]; then
  TARGET_GEMINI_DIR="${GEMINI_DIR:-$HOME/.gemini}"
  TARGET_PLUGINS_DIR="$TARGET_GEMINI_DIR/config/plugins"
  mkdir -p "$TARGET_PLUGINS_DIR"

  for plugin in "${PLUGINS[@]}"; do
    src="$SCRIPT_DIR/$plugin"
    dest="$TARGET_PLUGINS_DIR/$plugin"
    if [[ -L "$dest" || -e "$dest" ]]; then
      rm -rf "$dest"
    fi
    ln -s "$src" "$dest"
    echo "Linked $plugin -> $dest"
  done

  if CLI_BIN="$(find_cli 2>/dev/null)"; then
    echo
    run_cli plugin list
  fi
  exit 0
fi

if ! CLI_BIN="$(find_cli)"; then
  echo "Error: could not locate Antigravity CLI ('agy') or Jetski CLI." >&2
  echo "Install Antigravity CLI (https://antigravity.google/docs/cli-getting-started)," >&2
  echo "set AGY_CLI=/path/to/cli, or re-run with --symlink." >&2
  exit 1
fi

echo "Using CLI: $CLI_BIN"
for plugin in "${PLUGINS[@]}"; do
  echo "Installing $plugin..."
  run_cli plugin install "$SCRIPT_DIR/$plugin"
done

echo
run_cli plugin list
