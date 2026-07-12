# Antigravity Plugins for GitHub Workflows

This repository provides a collection of plugins for the [Antigravity](https://antigravity.google/) platform to facilitate working on GitHub repositories.

## Plugins Available

### 1. `wjt-coding`

The [wjt-coding](wjt-coding/) plugin provides a suite of agents and skills to automate the development lifecycle of a GitHub repository, from processing issues to refinement and publishing.

It is configured in [wjt-coding/plugin.json](wjt-coding/plugin.json).

#### Agents

*   **[conductor-agent](wjt-coding/agents/conductor-agent/agent.json)**: An autonomous engineering orchestrator. It manages the development lifecycle:
    1.  Processes a GitHub issue using `conductor-process-github-issue`.
    2.  Applies initial changes via `conductor:implement`.
    3.  Runs tests and verifies quality via `conductor:review`.
    4.  Delegates test failures or style violations to `code-refinement-agent`.
    5.  Repeats the review/refine loop until tests pass.
*   **[code-refinement-agent](wjt-coding/agents/code-refinement-agent/agent.json)**: A tactical code repair specialist. It analyzes review feedback and patches the codebase using `conductor:refine`.
*   **[sys-agent](wjt-coding/agents/sys-agent/agent.json)**: A helper agent to retrieve system metrics (time, memory, disk space) using the `sys-info` skill.

#### Skills

*   **[conductor-process-github-issue](wjt-coding/skills/github-issue-puller/SKILL.md)**: Pulls a GitHub issue's title and body using the `gh` CLI.
*   **[publish-package](wjt-coding/skills/publish-package/SKILL.md)**: Automates publishing a Python package (specifically targetted for `financial-stock-agent`) to PyPI. Updates version, builds with `uv`, publishes, commits, and tags the release.
*   **[sys-info](wjt-coding/skills/sys-info/SKILL.md)**: Helper skill to run system commands (`date`, `free`, `df`) and report metrics.

## Installation & Setup

To use the plugins in this repository with your Antigravity installation:

1.  Clone this repository.
2.  Symlink or copy the desired plugin folder (e.g., `wjt-coding`) into your Antigravity plugins directory.
    *   On Linux/macOS, this is typically located at `~/.gemini/config/plugins/`.

    Example:
    ```bash
    ln -s $(pwd)/wjt-coding ~/.gemini/config/plugins/wjt-coding
    ```

3.  Restart your Antigravity instance or reload plugins.
