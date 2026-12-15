# Repo conventions for the builder: fill this in

Replace every `<placeholder>`. The builder reads this file before its first edit and again before
committing. Where your repo already documents a rule, point to the file instead of copying it
here, so there's one copy to keep current.

## Repository

- GitHub repo: `<owner>/<repo>`
- Base branch: `<main>`
- The team's main checkout, which builders must **not** work in: `<absolute path>`. Each builder
  gets its own worktree.
- Fetch method: `<plain git fetch | HTTPS with the gh credential helper, if the agent has no SSH keys>`

## Rules the builder must read

- Repo-wide agent or contributor rules, loaded automatically: `<e.g. AGENTS.md / CLAUDE.md>`
- Rules that do **not** load automatically and must be opened by hand, with when to read each:
  - `<path>`: before committing or opening a PR
  - `<path>`: before calling the tracker, GitHub or CI through tools
- Per-area rules, read for each area the ticket touches: `<e.g. services/<area>/AGENTS.md>`
- Repo-provided agent skills or runbooks: `<directory>`. List it at run time; the set changes.

## Branches

- Branch name: `<exactly the ticket key, e.g. PROJ-123>`; follow-ups on the same ticket:
  `<PROJ-123a, PROJ-123b>`
- Cut from: `origin/<main>`, freshly fetched.

## Commits

- Subject: `<e.g. under 50 characters, imperative>`
- Body: `<e.g. at most 4 lines, under 72 characters each>`
- Commit trailers: `<keep the agent's default co-author trailer | no trailers>`.
  Default: keep it. It's an honest record of how the commit was made. Choose "no trailers" only
  if your repo's version-control rules forbid them.

## Pull requests

- Title format: `<type(scope): description KEY>`, under `<72>` characters
- Allowed types and scopes: `<feat, fix, chore…; scope = area name>`
- Always open as Draft: `gh pr create --draft`
- **Label that forces CI to run tests on a Draft:** `<ci-label, or "none: CI runs fully on Drafts">`.
  Check your pipeline config for a "skip on draft" rule. If it has one and you set no label here,
  a green Draft build means only that it compiled.
- Attribution line at the end of the PR description: `<the agent's default line | none>`
- Push policy: `<standing approval after the first push (the skill's default) | ask before every push>`

## CI

- Provider and pipeline: `<provider>`, `<org/pipeline or workflow name>`
- How to read a failing job's log: `<CLI command, tool, or URL pattern>`
- How to rebuild the same commit: `<command or button>`
- Known flaky or infrastructure failures that get a rebuild, not a fix: `<list, or none yet>`

## Test and lint commands per area

Targeted runs only: one file or one module, not the suite.

| Area (path) | Run one test file | Lint the changed files | Notes |
|---|---|---|---|
| `<services/api/>` | `<command>` | `<command>` | `<needs the database container>` |
| `<apps/web/>` | `<command>` | `<command>` | `<headless browser only>` |
| `<…>` | | | |

How to run things locally when the standard path is broken:
[`local-testing.md`](local-testing.md).

## Generated code

- Generated directories and files: `<paths>`. Change them only by regenerating, then bring the
  output back to the committed style with the formatter or a scripted rewrite, never by editing
  the files by hand. List them in the PR description.
- How to regenerate: `<command per generator>`
- Does a raw regen match the committed style? `<yes | no>`. If no: `<the formatter or script that
  reproduces the committed style>`. Never commit a raw regen that reformats files you didn't
  change; the recipe for getting a minimal diff belongs in `local-testing.md`.
- Files that must be regenerated before tests will pass (and are git-ignored):
  `<e.g. a merged API schema>`

## Repo-specific lessons

Short rules the builder has had to learn in this codebase, one line each, newest first. Examples
of the kind of thing that belongs here:

- `<Framework quirk: this accessor looks redundant but is needed for the view to re-render.>`
- `<This API returns null instead of an error when permission is denied; check the returned value.>`
- `<Errors are raised as typed exceptions and rendered centrally; don't build error responses in handlers.>`
