# Local testing workarounds: a template that grows

This file starts almost empty on purpose. It's where your builders record every way around a
broken "standard path" for running tests locally, so the next builder spends two minutes reading
instead of an hour rediscovering. Nothing in here is generic advice except the first section;
everything else is yours to add.

**Rules for entries**

- Add an entry the moment a workaround works. Include the **date** and the **ticket** it came
  from, so a stale entry can be traced and questioned.
- Write the exact commands, and what the failure looked like before the fix (the error text is
  what the next builder will search for).
- Say what still can't be run locally and has to be left to CI.
- Delete an entry once the standard path works again. A long file of dead workarounds is worse
  than none.
- No secrets. Refer to where a credential comes from; don't paste it.

Entry format:

```
- **<What was broken> (<date>, <ticket>):** <what works instead, with commands>.
  - Symptom: `<error text>`
  - Still missing: <tests that need CI, if any>
```

## Container hygiene (all areas)

This one applies to any setup that uses containers for tests.

- **Containers outlive the session.** Closing or archiving an agent session stops the agent's
  process. Containers, networks and volumes it started keep running, and keep using memory and
  disk, until someone removes them.
- Name everything you start with a `<ticket-key>-` prefix.
- After each test round, remove your containers (with their anonymous volumes) and your network.
  Test databases are rebuilt from migrations and seeds each run, so nothing in them is worth
  keeping.
- Between rounds, keep only a named dependency-cache volume, so reinstalling stays fast. Remove
  it when the PR merges.
- Don't leave a container running with no end. If you need a long-lived one for repeated runs,
  cap it (for example a `sleep` with a two-hour limit as its command).
- Quick audit: `docker ps -a --filter name=<ticket-key>` and `docker system df`.

## Workarounds by area

One heading per area of your repo. Leave an area out until it has an entry.

### `<area, e.g. services/api>`

- `<entry>`

### `<area, e.g. apps/web>`

- `<entry>`

Things that commonly end up here, to give you an idea of what's worth recording:

- running an area's tests without the team's full container stack (a throwaway image, or the
  host toolchain), and what has to be mounted or installed for that to work;
- dependencies that need a token for a private package source, and where the token comes from;
- a linter or tool that is broken locally but works in CI, and what to run instead;
- running browser tests headless, so they don't open windows on the owner's machine;
- a CI job that hangs instead of failing, and how to find the test that never finishes.

## Generated-code recipes

Record here how to regenerate each generated client or schema **with a minimal diff**. See
"Generated code" in `SKILL.md` step 3: if a raw regen reformats every file, don't commit it;
reproduce the committed style.

- `<Generator> (<date>, <ticket>):` `<command>`, then `<the formatter or the mechanical rewrites
  that make the output match the committed files>`. Files that still differ for unrelated
  reasons: `<restore them with git checkout>`.

## Optional: trying a pushed branch on a shared local stack

Some teams run the whole app locally from one main checkout that containers mount. The stack then
runs whatever is checked out there, and a builder's worktree is invisible to it. If the owner
wants to click through a builder's branch locally before staging, two ideas carry over to any
stack:

- **Check the branch out detached.** Git won't check out a branch that a worktree already has
  checked out, and the builder's worktree owns it. In the main checkout, use
  `git fetch origin && git switch --detach origin/<branch>`. Confirm the commit matches the PR
  head, and switch back to the base branch when done. If the working tree isn't clean first, find
  out why before discarding anything (see "Don't commit lockfile churn" in `SKILL.md` step 4).
- **Map the diff to what must restart or migrate.** Run
  `git diff --stat origin/<base>...origin/<branch>` (three dots: only what the branch added) and
  look each changed path up in a table like this one. Fill it in from experience; don't guess.

  | The diff touches | Do | Confirmed (date, ticket) |
  |---|---|---|
  | `<frontend app path>` | `<restart its dev server, hard-refresh>` | |
  | `<migrations path>` | `<run that service's migrations; decide up front how you'll return to the base schema>` | |
  | `<API schema files>` | `<restart the schema/gateway service>` | |
  | `<dependency manifests>` | `<reinstall or restart the service>` | |
  | `<env or compose files>` | `<recreate the container, not just restart>` | |

Be upfront about what a local stack can't prove: it usually has seed data and no live external
integrations, so it complements a staging test and doesn't replace one. A problem found there is
either a setup problem (fix it and note it here) or a real bug in the branch (write it up and hand
it back to the builder; don't patch the branch from the main checkout).

## What can't be tested locally

Keep a running list, so builders name the gap in the PR description instead of discovering it
each time.

- `<e.g. tests that call the payments sandbox>`: `<CI only>`
