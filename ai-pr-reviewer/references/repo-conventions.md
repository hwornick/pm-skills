# Repo conventions for the reviewer: fill this in

Replace every `<placeholder>`. The reviewer reads this file before each review. If you also use
`ticket-to-pr-builder`, keep the persona, repo and tracker values the same as in its conventions
files, so the two agents' comments match.

## Persona label

- Persona: `<Persona>` (the owner's first name, a team name, or "Factory")
- Every comment the reviewer posts starts with: `**<Persona>'s Reviewer agent:**`

Agents post through a human's accounts. The label is how everyone else tells agent text from that
person's own words. Pick it once and don't vary it; people filter on it.

## Repository

- GitHub repo: `<owner>/<repo>`
- Base branch: `<main>`
- Local clone the reviewer may attach throwaway worktrees to: `<absolute path>`. The reviewer never
  changes this clone's working tree; it only adds and removes a detached worktree in a scratch
  directory.
- Fetch method: `<plain git fetch | HTTPS with the gh credential helper, if the agent has no SSH keys>`

## Tracker

- Tracker and site: `<e.g. Jira at <your-site>>`; site or cloud id, if your tools need one:
  `<cloud-id>`
- Ticket link format: `<https://<your-site>/browse/<KEY>>`
- Ticket key pattern, for finding the key in a PR title or branch: `<e.g. PROJ-123>`
- Comment format: `<Markdown | the tracker's own markup>`

## Rules the reviewer must read

- Repo-wide agent or contributor rules: `<e.g. AGENTS.md, CONTRIBUTING.md>`
- Per-area rules, read for each area the PR touches: `<e.g. services/<area>/AGENTS.md>`
- Existing review guidance (a review checklist, a bot's review prompt): `<path, or none>`

## Code-review tool

- General review tool for pass A: `<e.g. Claude Code's built-in /code-review <level> <PR>, run without posting | none>`

## Model per effort level

This table is the single source for which model reviews at which level. The builder reads it when
it starts a reviewer, because a sub-agent can't change its own model.

| Effort level | Model |
|---|---|
| `low` | `<smaller, faster model, e.g. sonnet>` |
| `medium`, `high`, `xhigh`, `max` | `<strongest model, e.g. opus>` |

Why two tiers: at `low` the reviewer reports only clear bugs in a small diff, which the smaller
model does well and cheaply. From `medium` up, the value is in following callers and weighing
risk, where the stronger model finds more and raises fewer false alarms.

## Extra high-risk triggers

The effort table in `SKILL.md` step 3 lists generic `high` triggers. Add the ones specific to your
codebase, with paths where you can:

- `<e.g. anything under src/billing/>`
- `<e.g. the shared table component, used by many screens>`
- `<e.g. the job that syncs to the accounting system>`

## Notification (optional)

- Tool for a one-line "review done" message when the owner starts the reviewer directly:
  `<tool name, or none>`. When a builder starts the reviewer, the builder notifies instead.
