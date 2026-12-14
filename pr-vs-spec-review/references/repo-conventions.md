# Repo conventions — fill this in for your stack

The workflow in `SKILL.md` is repo- and tracker-agnostic. Everything specific to *your* code
host, tracker, and team habits lives here. Replace every `<placeholder>`. The examples show the
*shape* of a good answer; delete them once yours are in.

## Repositories

| Setting | Value | Used in |
|---|---|---|
| Default repo (`<repo>`) | `<org>/<repo>` | steps 2–3, every `gh` call |
| Local checkout of the default repo | `<absolute path, or "none">` | step 3 worktree recipe (`REPO_DIR`) |
| Other repos specs sometimes touch | `<org>/<other-repo>` at `<path>` | step 2, when a PR lives elsewhere |
| PR web URL format | `https://github.com/<org>/<repo>/pull/<N>` | step 5 links |

If there's no local checkout, step 3 reads files through `gh api .../contents/<path>?ref=<sha>` or a
blobless clone in the scratchpad. Nothing in the skill needs write access to the repo.

## Branch-name patterns

List every pattern a ticket key can appear in, including the ones coding agents produce. The
ticket-to-PR scan in step 2 matches the key case-insensitively anywhere in the branch name, title,
or body, so the main point of this list is to tell you (and the next person) what to expect.

- Human branches: `<e.g. PROJ-123, PROJ-123-short-description, feature/PROJ-123>`
- Agent-authored branches: `<e.g. agent/proj-123-short-description>` (agents often lowercase the
  key and put it only in the branch name)
- Branches that carry no key at all: `<e.g. dependency bots, release branches>` (these can only be
  found by author, date, or path)

## Per-service rules / agent guidance files

`<e.g. services/*/AGENTS.md, or a top-level CONTRIBUTING.md, or "none">`

Step 3 skims the relevant one for orientation (what a service owns, where its entry points are).
It's context, never a source of requirements.

## Tracker

- Tracker: `<Jira | Linear | GitHub Issues | other>`
- Site / workspace: `<your-site>.atlassian.net` or `<workspace>`
- Ticket link format: `<e.g. https://<your-site>.atlassian.net/browse/<KEY>>`
- Key format: `<e.g. PROJ-123>`; projects whose tickets map to `<repo>`: `<PROJ, ...>`
- Does the tracker expose linked PRs through its API? `<yes, via ... | no, use the step 2 scan>`

### Status names

| Meaning | Your status name |
|---|---|
| Work started | `<In Progress>` |
| Ready for code review | `<In Review>` |
| Merged / waiting for release | `<Ready for Release>` |
| Done | `<Done>` |

### Query recipes

Step 2 turns phrases like "tickets that moved to review today" into tracker queries. Write the
recipe for each phrase your team uses.

> Example shapes (Jira JQL):
> - Moved to review since a time: `project = PROJ AND status CHANGED TO "<In Review>" AFTER "yyyy/MM/dd HH:mm"`
> - Children of an epic in review: `parent = PROJ-100 AND status = "<In Review>"`
> - Everything under an epic: `parent = PROJ-100 ORDER BY updated DESC`
>
> For other trackers, write the equivalent filter (project, status, updated-since). If the filter
> can't express "moved to this status since X", filter by current status and updated time, then
> confirm the transition time from each issue's history.

## Time

- Timezone for "today", "yesterday", "this week": `<IANA name, e.g. America/New_York>`
- Week starts on: `<Monday>`

Why this matters: tracker queries and `merged:>=` filters run in the tracker's or the code host's
timezone, and "today" near midnight silently drops or adds a day's work.

## Staging

- What "staging" means for your team: `<e.g. the shared staging environment | per-PR preview deploys | local dev>`
- How a PR reaches it: `<e.g. merged to main deploys to staging | a preview URL is posted on the PR>`
- Feature-flag tool and how to flip a flag for a test account: `<e.g. flag dashboard, per-org override>`
- Things staging can't test: `<e.g. third-party integrations, emails, payments>`. Findings in
  these areas need a different check; say so in the "How to check" line.

## Thresholds and output

| Knob | Default | Meaning |
|---|---|---|
| `ASK_ABOVE_PRS` | `8` | Step 2: proceed without asking up to this many related PRs; above it, show the list and ask |
| `FAN_OUT_ABOVE_PRS` | `3` | Step 3: above this many PRs, one subagent per PR (or per tightly coupled ticket) |
| `PAGES` | `3` | Step 2 ticket-to-PR scan: pages of 100 recently updated PRs to search. Raise it if tickets sit open for weeks in a busy repo |
| `OUTPUT_DIR` | `.` | Step 6: where `pr-vs-spec-<spec-slug>-<YYYY-MM-DD>.md` is written |
