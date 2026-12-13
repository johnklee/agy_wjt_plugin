# Antigravity Plugins for GitHub Workflows

This repository provides a collection of plugins for the [Antigravity](https://antigravity.google/) platform to facilitate working on GitHub repositories.

## Plugins Available

### 1. `wjt-coding`

The [wjt-coding](wjt-coding/) plugin provides a suite of agents and skills to automate the development lifecycle of a GitHub repository, from interactive requirements planning and issue creation to implementation, refinement, and publishing.

It is configured in [wjt-coding/plugin.json](wjt-coding/plugin.json).

#### Agents

*   **[planner-agent](wjt-coding/agents/planner-agent/agent.md)**: An interactive Git/GitHub requirements planner and issue-breakdown agent. It collaborates with the user to clarify goals against the target repository, automatically runs `critizer-agent` in Step 3 as a pre-LGTM critique gate before requesting explicit LGTM on the plan, confirms target repository placement, and invokes `github-issue-opener` to create single or multi-part GitHub issues for `coordinator-agent` or `conductor-agent`.
*   **[critizer-agent](wjt-coding/agents/critizer-agent/agent.md)**: A strictly read-only, fact-grounded critique agent that reviews plans, proposals, specs, code, local changes, diffs, and GitHub issues/PRs against real codebase evidence, external documentation, and explicit policies. Used both standalone (`mainAgent`) and automatically by `planner-agent` in Step 3, it outputs a structured `BLOCKED` / `READY` verdict with prioritized `🔴 Must Do`, `🟡 Good to Consider`, and `🟢 Suggestions & Nits` findings.
*   **[coordinator-agent](wjt-coding/agents/coordinator-agent/agent.md)**: An autonomous end-to-end Git/GitHub delivery coordinator (`planner-agent` -> `coordinator-agent` -> `conductor-agent` -> `code-refinement-agent`). It:
    1.  Normalizes input from a GitHub issue (`#123` / URL), local spec/URL, or free-text requirement (optionally creating a GitHub issue first via `github-issue-opener`).
    2.  Checks Git working tree hygiene and prepares a clean feature branch.
    3.  Dispatches implementation to `conductor-agent` while keeping changes local.
    4.  Verifies diffs/tests, commits remaining changes, confirms with the user before pushing to `origin`, and optionally opens a PR via `gh pr create` (with optional opt-in PR monitoring).
    5.  When PR monitoring is opted in for a newly created PR or explicitly confirmed for an existing PR (configurable `monitor_time`, defaulting to `24 hrs`), watches PR reviews (including unsubmitted `PENDING` draft comments), inline threads, trusted collaborator/owner/bot comments, and CI checks via hybrid `gh event listen` + 5-minute polling, delegates actionable in-scope fixes to `conductor-agent` (while escalating oversized >500-line, architectural, or unrelated comments/questions for follow-up issue creation via `github-issue-opener` and keeping those threads unresolved), pushes non-force fix commits, posts direct inline replies citing commit SHAs (using `pending_reply_threads` to flush public replies and `resolveReviewThread` once `PENDING` reviews are submitted, plus replying/resolving already-handled comments on request), and stops with a Ready-to-Merge report without running `gh pr merge`.
*   **[conductor-agent](wjt-coding/agents/conductor-agent/agent.md)**: An autonomous engineering orchestrator. It manages the local implementation lifecycle:
    1.  Accepts a GitHub issue (via `conductor-process-github-issue`) or a direct requirement/spec (via `conductor:newTrack` or direct planning).
    2.  Applies initial changes via `conductor:implement`.
    3.  Runs tests and verifies quality via `conductor:review`.
    4.  Delegates test failures or style violations to `code-refinement-agent`.
    5.  Repeats the review/refine loop until tests pass and keeps changes local (never runs `git push`).
*   **[code-refinement-agent](wjt-coding/agents/code-refinement-agent/agent.md)**: A tactical code repair specialist. It analyzes review feedback and patches the codebase using `conductor:refine`.
*   **[sys-agent](wjt-coding/agents/sys-agent/agent.md)**: A helper agent to retrieve system metrics (time, memory, disk space) using the `sys-info` skill.

#### Skills

*   **[github-issue-opener](wjt-coding/skills/github-issue-opener/SKILL.md)**: Classifies requirements, infers GitHub issue title conventions, renders structured descriptions, creates single or multi-part GitHub issues via `gh`, and links sub-issues and blocking dependencies.
*   **[conductor-process-github-issue](wjt-coding/skills/github-issue-puller/SKILL.md)**: Pulls a GitHub issue's title and body using the `gh` CLI with dynamic repository detection from the working directory, explicit `-R <owner/repo>` or issue URL support, and `gh` availability/auth error handling.
*   **[publish-package](wjt-coding/skills/publish-package/SKILL.md)**: Automates publishing a Python package (specifically targetted for `financial-stock-agent`) to PyPI. Updates version, builds with `uv`, publishes, commits, and tags the release.
*   **[sys-info](wjt-coding/skills/sys-info/SKILL.md)**: Helper skill to run system commands (`date`, `free`, `df`) and report metrics.

## Installation & Setup

### Option 1: Using `install.sh` (Recommended)

Run [install.sh](install.sh) from the repository root to install both `wjt-coding` and `conductor`:

1.  Clone this repository and change into its directory:
    ```bash
    git clone <repo-url>
    cd agy_wjt_plugin
    ```
2.  Install both plugins using the local Antigravity / Jetski CLI (`agy`, `jetski-cli`, `jetski`, or `/google/bin/releases/jetski-devs/tools/cli`):
    ```bash
    ./install.sh
    ```
    Or symlink them directly into `~/.gemini/config/plugins/` instead of copying (useful when developing plugin changes locally):
    ```bash
    ./install.sh --symlink
    ```

    Available options and environment variables:
    *   `--symlink`: Symlink plugins into `<gemini-dir>/config/plugins` instead of running `plugin install`.
    *   `--gemini-dir <dir>`: Override the target Gemini config root (default: `~/.gemini`).
    *   `-h`, `--help`: Show usage help and exit.
    *   `AGY_CLI`: Explicit path to the `agy` / `jetski-cli` binary (e.g., `AGY_CLI=/path/to/agy ./install.sh`).

3.  Restart your Antigravity instance or reload plugins if your session is already open.

### Option 2: Manual Symlink

To manually link a single plugin (e.g., `wjt-coding`) into your Antigravity plugins directory (`~/.gemini/config/plugins/` on Linux/macOS):

```bash
mkdir -p ~/.gemini/config/plugins
ln -s $(pwd)/wjt-coding ~/.gemini/config/plugins/wjt-coding
```

Then restart your Antigravity instance or reload plugins.

## FAQ & Troubleshooting

### 1. `ln: failed to create symbolic link '...': No such file or directory`
**Cause:** The target plugins directory (`~/.gemini/config/plugins`) does not exist yet.  
**Solution:** Ensure the destination directory exists by running `mkdir -p` before creating the symbolic link:
```bash
mkdir -p ~/.gemini/config/plugins
ln -s $(pwd)/wjt-coding ~/.gemini/config/plugins/wjt-coding
```

### 2. `ln: failed to create symbolic link '...': File exists`
**Cause:** A symbolic link or folder named `wjt-coding` already exists at `~/.gemini/config/plugins/wjt-coding`.  
**Solution:** Remove the existing link or directory before re-creating it:
```bash
rm -rf ~/.gemini/config/plugins/wjt-coding
ln -s $(pwd)/wjt-coding ~/.gemini/config/plugins/wjt-coding
```

### 3. Broken symbolic link target
**Cause:** The command `ln -s` was executed from outside the repository directory or using a non-existent relative path.  
**Solution:** Ensure you are in the repository root directory when using `$(pwd)` or specify the full absolute path:
```bash
ln -s /path/to/agy_wjt_plugin/wjt-coding ~/.gemini/config/plugins/wjt-coding
```
You can inspect the symbolic link target with:
```bash
ls -la ~/.gemini/config/plugins/
```

### 4. Plugin not recognized or loaded by Antigravity
**Cause:** `plugin.json` is missing or invalid, or Antigravity needs a restart to discover newly installed plugins.  
**Solution:** Verify that `plugin.json` exists in `~/.gemini/config/plugins/wjt-coding/plugin.json` and reload/restart your Antigravity instance.

