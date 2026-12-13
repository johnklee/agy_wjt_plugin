---
name: github-issue-opener
description: >-
  Classifies, formats, and opens single or multi-part GitHub issues via the gh
  CLI so they are ready for implementation by conductor-agent or /conductor:implement.
  Infers issue title conventions from existing repository issues, falls back to a
  structured project/module/part naming pattern, renders structured descriptions
  with PR line-delta constraints, and links sub-issues and blocking dependencies.
  Use when creating structured GitHub issues from planned requirements, breaking
  a large goal into sequenced implementation issues, or filing child/dependency
  issues under an existing GitHub issue. Don't use for reading or pulling an
  existing issue for implementation (use conductor-process-github-issue).
---

# GitHub Issue Opener Skill

This skill guides agents in classifying, inferring title conventions for,
sequencing, formatting, and creating single or multi-part GitHub issues via the
`gh` CLI so downstream implementation can be handled cleanly by
`conductor-agent` and `conductor` skills (`/conductor-process-github-issue`,
`/conductor:newTrack`, `/conductor:implement`).

## 1. Prerequisites & Rules

- **Explicit User Authorization Gate:** Every `gh issue create`, `gh issue edit`,
  or mutating `gh api` call is a write action. Never execute a write command
  without first presenting the complete draft plan (target `owner/repo`,
  labels, milestone, assignees, relationships, titles, and rendered issue
  bodies) and receiving explicit user authorization.
- **CLI Tool & Auth Verification:** Execute GitHub operations with the `gh` CLI.
  Before running write commands, verify `command -v gh` and `gh auth status`. If
  `gh` is unavailable or unauthenticated, stop and ask the user to install/log
  in (`gh auth login`).
- **Verify Target Repo & Fork Safety:** Never guess the target repository.
  Inspect `git remote -v` and run:

  ```bash
  gh repo view --json nameWithOwner,url,isFork,parent,defaultBranchRef
  ```

  If `isFork` is `true`, `gh` can default to the upstream parent repository.
  Confirm explicitly with the user whether to file into the fork or upstream,
  and pass `-R <owner/repo>` explicitly on every `gh` command.
- **Validate Labels & Milestones Before Creating:** Never pass nonexistent
  labels or milestones to `gh issue create` (`gh` rejects unknown labels/
  milestones). Always inspect existing labels and milestones first via
  `gh label list -R <owner/repo>` and `gh api repos/<owner>/<repo>/milestones`,
  and only use verified names (or get explicit approval before creating a new
  label).
- **Multi-Line Body Hardening & Clean Git Working Tree:** Write each rendered
  markdown body outside the repository working tree—to the conversation
  artifact scratch directory (for example,
  `<artifact_dir>/scratch/wjt_issue_desc_<n>.md`) or a `mktemp --suffix=.md
  /tmp/wjt_issue_desc_XXXXXX` file—and pass `--body-file "<path>"` to prevent
  shell-quoting issues and keep `git status` clean. Clean up any `/tmp/`
  temporary files after issue creation.
- **Shell Quoting & Secret Redaction:** Wrap `--title` in single quotes
  (escaping embedded single quotes as `'\''`) so `$(...)`, backticks, and
  `$VAR` never expand. Never include credentials, tokens, API keys, or PII in
  issue bodies.
- **GitHub Link Formatting:** Never put local machine paths (such as
  `/home/...`, `/usr/local/...`, or `file://` URLs) in GitHub issue bodies.
  Use repository-relative paths (`src/...`, `tests/...`) and standard GitHub
  references (`#<number>` or `<owner>/<repo>#<number>`) so GitHub renders and
  auto-links them properly.

--------------------------------------------------------------------------------

## 2. Issue Classification & Field Rules

Classify each issue by the nature of the work rather than casual phrasing.

### 2.1 Work Types & Label Mapping

| Work Type | Candidate Repo Labels (verify first) | Default Target Timeline |
| :--- | :--- | :--- |
| **Feature** | `enhancement`, `feature` | 3 weeks from today (`YYYY-MM-DD`) |
| **Task** | `task`, `chore`, `documentation` | 3 weeks from today (`YYYY-MM-DD`) |
| **Cleanup / Refactor** | `refactor`, `cleanup`, `chore` | 3 weeks from today (`YYYY-MM-DD`) |
| **Bug** | `bug` | 2 weeks from today (`YYYY-MM-DD`) |

- **Choosing Labels:** Match the work type (and any user-requested priority or
  area labels) strictly against labels verified to exist in `<owner/repo>`.
  If no matching label exists in the repository, omit `--label` (or ask the
  user before creating a new label).
- **Target Timeline / Expected Deadline:** GitHub issues do not have a native
  `--deadline` flag. Use GitHub Milestones when requested or when the repo uses
  them; otherwise record an optional computed target date (`+3 weeks` for
  Feature/Task/Cleanup, `+2 weeks` for Bug, or a user-specified date) in
  `#### Expected Deadline (Optional):` (or `N/A` if not applicable).

### 2.2 Use Case Section Rules

- **Feature:** Populate `#### Use Case:` with calling functions, user
  workflows, CLI/UI interactions, or test scenarios. If no usage context was
  provided, use `<!-- To be populated during local testing -->`.
- **Bug, Task, or Cleanup / Refactor:** Populate `#### Use Case:` with concrete
  reproduction steps, failure symptoms, or maintenance/refactoring context.

--------------------------------------------------------------------------------

## 3. Issue Title Convention Inference & Fallback Pattern

Always check existing issues in the target repository (and parent/anchor issue,
if specified) before choosing titles so new issues match local project
conventions whenever a clear convention exists.

### 3.1 List Existing Issues From Target Placement

- **When filing under a parent or anchor issue (`#<parent_number>`):**

  1. Inspect the parent/anchor issue to check its title style, labels, and body:

     ```bash
     gh issue view <parent_number> -R <owner/repo> \
       --json number,title,labels,body,state
     ```

  2. Check any existing sub-issues or referenced child issues (if supported by
     the repo):

     ```bash
     gh api repos/<owner>/<repo>/issues/<parent_number>/sub_issues \
       --jq '.[] | {number, title, state}' 2>/dev/null || true
     ```

- **Across the target repository (`<owner/repo>`):** List recent issues across
  open and closed states to capture established title conventions:

  ```bash
  gh issue list -R <owner/repo> --state all --limit 20 \
    --json number,title,labels,state,author
  ```

Exclude automated bot/alert noise (for example, Dependabot, Renovate, or
automated CI alert tickets) when counting human-authored sample issues and
inferring naming style. Also inspect `.github/ISSUE_TEMPLATE/` if present in the
repo for any required title prefixes.

### 3.2 Pattern Inference vs. General Fallback Rule

1. **More than 3 relevant issues (`> 3`) AND a clear convention is
   identifiable:** Follow the inferred title convention (prefix structure,
   casing, module tags, Conventional Commit prefixes, verb style). When
   creating multiple sequenced issues, keep the inferred convention and append a
   sequence suffix (` - Part-1`, ` - Part-2`, etc., or match the repo's
   existing numbering style if one is already established).
2. **No more than 3 relevant issues (`<= 3`) OR no consistent pattern can be
   inferred:** Use the general fallback pattern:

   ```text
   [{Project Name}][{Module/Package}] {Message or short description of this issue} - {Part-N}
   ```

   Where:

   - **`{Project Name}`:** The project name of the target repository (inferred
     from `README.md`, `pyproject.toml`, `package.json`, `conductor/product.md`,
     or repo name).
   - **`{Module/Package}`:** The specific module, package, or subsystem to work
     on.
   - **`{Message or short description of this issue}`:** Action-oriented summary
     explaining what to expect or implement from this issue.
   - **`{Part-N}`:** `Part-1`, `Part-2`, `Part-3`, etc. to indicate the sequence
     of implementation or handling order. (When opening a strictly single
     standalone issue with no follow-up parts, omit `- {Part-N}` unless
     indicating `Part-1` of a planned series.)

**Fallback Title Examples:**

- Single standalone issue: `[finance_agent][cli] Add structured portfolio export
  command`
- Multi-part sequenced issues:
  - `[finance_agent][core] Add portfolio export schema and serializer - Part-1`
  - `[finance_agent][cli] Wire export CLI subcommand and unit tests - Part-2`
  - `[finance_agent][docs] Update README and CLI examples for export - Part-3`

--------------------------------------------------------------------------------

## 4. Multi-Issue Decomposition & Sequencing for `conductor-agent`

A single user goal may be fulfilled by one issue or broken into multiple ordered
issues so `conductor-agent` / `/conductor:implement` can execute each cleanly:

- **Split into multiple issues (`Part-1` .. `Part-N`) when:**
  - Implementing the whole goal in one shot would exceed the `< 600` line-delta
    PR guideline.
  - The work naturally separates into independently testable stages (e.g.,
    `Part-1` interfaces/schemas -> `Part-2` core logic + unit tests -> `Part-3`
    CLI/integration + docs).
- **Make every issue self-contained for `conductor-agent`:**
  - Include exact repo-relative file/directory paths, numbered requirements, and
    concrete test/linter commands.
  - Keep the `< 600` line-delta constraint from
    [issue template](assets/issue_template.md) in
    `#### Expected Implementation:` across every work type.
  - Document prerequisite and follow-up parts in `#### Request Context:` and
    link dependencies in Step 7 so handling order is explicit in GitHub.

--------------------------------------------------------------------------------

## 5. GitHub Issue Creation & Linking Workflow

### Step 1: Resolve & Verify Target Repository

1. Confirm target `<owner/repo>` (and optional parent issue `#<parent_number>`
   or dependency issue `#<existing_number>`). Run:

   ```bash
   gh auth status
   gh repo view <owner/repo> --json nameWithOwner,url,isFork,parent,defaultBranchRef
   ```

2. Inspect available labels, milestones, and `.github/ISSUE_TEMPLATE/`:

   ```bash
   gh label list -R <owner/repo> --limit 100 --json name,description
   gh api repos/<owner>/<repo>/milestones --jq '.[] | {number, title, state}'
   ```

3. Check for open duplicates before filing:

   ```bash
   gh issue list -R <owner/repo> --state open --search "<keywords>" --limit 5 \
     --json number,title,url
   ```

   If an open issue already tracks the exact same request, surface its URL and
   `#<number>` to the user before creating a new issue.

### Step 2: List Existing Issues & Format Title(s)

Run the Section 3.1 lookup against `<owner/repo>` (and `<parent_number>` if
applicable), evaluate the `> 3` threshold and pattern consistency from Section
3.2, and generate the title for each planned issue. Explicitly tell the user
whether an existing pattern was inferred (citing observed issues) or the
general fallback pattern was used (and why).

### Step 3: Classify, Sequence & Prepare Metadata

For each issue in execution order (`Part-1` .. `Part-N`), determine:

- Work type (`Feature`, `Task`, `Cleanup / Refactor`, `Bug`)
- Verified `--label` values (only labels confirmed in Step 1)
- `--assignee` (GitHub handle or `@me` if requested; omit if unassigned)
- `--milestone` (verified milestone title if requested; omit otherwise)
- Optional target timeline (`YYYY-MM-DD`) per Section 2.1

### Step 4: Render Description(s) From Template

Load [assets/issue_template.md](assets/issue_template.md) (sibling to this
`SKILL.md`) and render one markdown body per issue, filling every applicable
section:

1. `#### Project & Target Scope:` — Project name, module/package, and
   repo-relative paths.
2. `#### Category:` — Target subsystem or domain.
3. `#### Expected Implementation:` — Summary, numbered requirements/acceptance
   criteria, and the `< 600` line-delta PR constraint.
4. `#### Use Case:` — Usage/test scenarios (Feature) or reproduction /
   maintenance context (Bug/Task/Refactor).
5. `#### Request Context:` — Agreed design rationale, parent/anchor issue links
   (`#<number>`), and part ordering (`Part-k of N`).
6. `#### Check Existence:` — Existing repo functions/utilities or issues checked
   during codebase inspection.
7. `#### API Input and Output (Optional):` — Signatures, flags, schemas, or
   `N/A`.
8. `#### Verification Criteria:` — Exact test commands, linters, and expected
   verification signals for `conductor-agent` / `/conductor:review`.
9. `#### Expected Deadline (Optional):` — Target date (`YYYY-MM-DD`),
   milestone, or `N/A`.

Write each rendered body to an isolated scratch file outside the Git working
tree (for example, `<artifact_dir>/scratch/wjt_issue_desc_<n>.md` or
`mktemp --suffix=.md /tmp/wjt_issue_desc_XXXXXX`).

### Step 5: Present Draft Plan & Confirm Authorization

Before running any mutating `gh` command, present the complete plan to the user:

- Target repository (`owner/repo`, noting fork vs. upstream if applicable)
- Parent / sub-issue or blocking dependency links to create
- Table of planned issues (order, title, work type, labels, assignee, milestone,
  target timeline)
- Clickable links to or inline previews of each rendered body file

Wait for explicit user authorization before executing Step 6 and Step 7.

### Step 6: Create Issues via `gh` CLI

For each planned issue in order, run `gh issue create` with `-R <owner/repo>`,
single quotes around `--title`, and `--body-file`:

```bash
gh issue create -R <owner/repo> \
  --title '<Formatted Title>' \
  --body-file "<desc_file_path>" \
  [--label "<label1>" --label "<label2>"] \
  [--assignee "<handle>"] \
  [--milestone "<milestone_title>"]
```

Capture the created issue URL and `#<number>` from stdout (e.g.
`https://github.com/<owner>/<repo>/issues/<number>`). If any command fails,
stop immediately and report the exact CLI error to the user.

### Step 7: Link Sub-Issues & Blocking Dependencies

Apply requested relationships after creating all issues. Prefer native GitHub
REST API links (passing `-F` for integer database IDs) and fall back cleanly to
body cross-references if the repository or GitHub plan does not enable native
sub-issues or dependencies (`403`/`404`/`422`):

1. **Sub-issues under a Parent Issue:**

   ```bash
   child_db_id="$(gh api "repos/<owner>/<repo>/issues/<child_num>" --jq .id)"
   gh api --method POST "repos/<owner>/<repo>/issues/<parent_num>/sub_issues" \
     -F sub_issue_id="$child_db_id"
   ```

   *Fallback if native sub-issues fail:* Edit the child issue body to prepend
   `Part of #<parent_num>` and update the parent issue body to include a
   `- [ ] #<child_num>` task-list checklist.

2. **Blocking Dependencies (Existing Issue or Sequential `Part-1` -> `Part-2`):**
   To mark `<blocked_num>` as blocked by `<blocker_num>`:

   ```bash
   blocker_db_id="$(gh api "repos/<owner>/<repo>/issues/<blocker_num>" --jq .id)"
   gh api --method POST "repos/<owner>/<repo>/issues/<blocked_num>/dependencies/blocked_by" \
     -F issue_id="$blocker_db_id"
   ```

   - Existing issue must finish BEFORE new issue: `<blocked_num>` = new issue,
     `<blocker_num>` = existing issue.
   - New issue must finish BEFORE existing issue: `<blocked_num>` = existing
     issue, `<blocker_num>` = new issue.
   - Sequential multi-part (`Part-k` -> `Part-(k+1)`): `<blocked_num>` =
     `Part-(k+1)`, `<blocker_num>` = `Part-k`.

   *Fallback if native dependencies fail:* Edit the blocked issue body to
   prepend `Blocked by: #<blocker_num>` (and optionally note `Blocks: #<blocked_num>`
   in the blocker's `#### Request Context:`).

### Step 8: Clean Up & Return Handoff Summary

1. Remove any `/tmp/wjt_issue_desc_*.md` temporary files created via `mktemp`
   and verify `git status` in the target repo remains unchanged.
2. Return an ordered summary to the user with:
   - Clickable GitHub issue URLs, `#<number>`, and final titles in handling
     order
   - Labels, milestone, assignee, and parent/sub-issue or blocking links
     applied (noting whether native GitHub links or body cross-references were
     used)
   - Ready-to-run next-step commands for downstream implementation:
     - Autonomous pipeline: `Use conductor-agent to implement #<part_1_num>`
       (or `/conductor-agent Implement GitHub issue #<part_1_num>`)
     - Step-by-step Conductor flow: `/conductor-process-github-issue
       #<part_1_num>`, then `/conductor:newTrack` / `/conductor:implement` ->
       `/conductor:review`
