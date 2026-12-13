---
name: conductor-process-github-issue
description: Pull a GitHub issue, including title and body, and then treat it as a feature/task to implement.
---

# Conductor in processing issue from Github

Use this skill when the user asks to get or fetch the feature, task from the Github issue.

## Instructions
1. **Verify `gh` CLI & Auth:** Before querying GitHub, check `command -v gh` and `gh auth status`. If `gh` is missing or unauthenticated, stop cleanly and ask the user to install `gh` or run `gh auth login` (do not guess or fabricate issue contents).
2. **Identify Repository:** If the user provides a full GitHub issue URL (`https://github.com/<owner>/<repo>/issues/<number>`) or `-R <owner/repo>`, use that target directly. Otherwise, detect the repository dynamically from the current working directory:
   ```bash
   git remote -v
   gh repo view --json nameWithOwner,url,isFork,parent
   ```
   If the local clone is a fork (`isFork: true`) or has multiple remotes, confirm which repository (`owner/repo`) to query and pass `-R <owner/repo>` explicitly.
3. **List Recent Issues:** To get a list of the most recent issues with their titles and bodies, run:
   ```bash
   gh issue list [-R <owner/repo>] --limit 10 --json number,title,body,labels,state,url
   ```
4. **Pull Specific Issue:** If a specific issue number or URL is mentioned, run:
   ```bash
   gh issue view <NUMBER_OR_URL> [-R <owner/repo>] --json number,title,body,labels,state,url
   ```
5. **Formatting:** When presenting the results, clearly separate the Title and the Body (plus repository/issue number/state if helpful). If the body is long, summarize it unless the user asks for the full text.

## Constraints
- Only fetch from public repositories or those the user has authenticated access to via `gh auth`.
- Default to the last 10 issues when listing without a specific issue number or URL.
- Handle missing/unauthenticated `gh`, non-Git directories, or nonexistent issue numbers gracefully with actionable error messages.
