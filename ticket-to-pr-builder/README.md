# ticket-to-pr-builder

**One agent session takes one well-specified ticket from the first commit to the merge: branch,
build, test, Draft PR, independent AI review, review triage, CI fixes, and a risk-based call on
whether a human needs to test it first.**

This is the builder half of a two-agent "software factory". The reviewer half is
[`ai-pr-reviewer`](../ai-pr-reviewer/). The tickets it builds from are described in
[`ticket-writing`](../ticket-writing/).

## Why this exists

A coding agent can write a PR from a ticket in minutes. Getting that PR merged is the slow part,
and most of what slows it down isn't the code:

- the first real test run happens late, because CI skipped the Draft;
- the agent's own review of its work finds nothing, because it wrote the work;
- human reviewers get a very large PR with no way to tell tests from risky changes;
- the agent accepts a reviewer's challenge to a requirement, and the ticket stops matching what
  shipped;
- the person who owns the ticket gets asked the same question in three places, or isn't told the
  PR has been waiting on them since yesterday.

"The owner" throughout is the person who owns the work, usually the PM.

This skill is the operating procedure a PM-run factory settled on after shipping real PRs this
way. Each rule in it is there because its absence cost a review round, a broken build or a
confused engineer.

- **The builder lives for the whole PR.** The session that wrote the code handles every later
  round: CI failures, review comments, merge conflicts. It ends at merge, and new work gets a
  fresh session, because by then its context is large and every turn pays for all of it.
- **The reviewer is a fresh agent with a minimal brief.** The builder starts it with the PR, the
  ticket, the round and the effort level, and nothing about its own reasoning. An anchored
  reviewer agrees with the author.
- **Draft PR, with CI forced on.** The PR stays a Draft until the owner says otherwise, so no
  human reviewer is notified early. A label makes the tests run anyway.
- **A PR description in two layers.** A few visible sentences (what it's for, how risky, staging
  or not), a small table of how the changed lines split into tests, new code and changes to
  existing code, and everything else collapsed.
- **A pre-commit pass for AI-code smells.** Fallbacks that do nothing, logic in templates,
  workarounds of your own code, comments that restate the ticket. The list is shared with the
  reviewer and lives in one file.
- **Triage into Fix / Push back / Needs owner.** Every review comment, from the AI reviewer or a
  person, gets a bucket and a recommendation. Anything that touches the requirements goes to the
  owner. The builder never changes what the ticket asks for on its own.
- **Milestones that notify, and milestones that only record.** Five kinds of ticket comment, no
  more. The owner is notified only when there's something for them to do.
- **Staging by risk.** The ticket can require a staging test; if it doesn't, the builder judges
  from what the change touches and says "required" or "optional, low risk" with the reason.
- **A push policy written into the skill.** Never push without the owner's OK. The first push and
  opening the PR need a yes; after that, standing approval covers CI fixes, base-branch merges
  and agreed review fixes on its own branch, and nothing else.

## The loop

```
 owner + spec session        builder                          reviewer
 (writes the ticket)         (one session per ticket)         (fresh agent per round)

 ticket, every decision ---> read ticket, branch, build
                             test, smell pass, commit
 "OK to push?" <------------ title, summary, commits
 yes ----------------------> push, Draft PR + CI label
                             wait for green CI
                             minimal brief -----------------> pass A: code and risk checklist
                                                              pass B: requirements
                             triage each finding <----------- labeled review, verdict,
                               Fix / Push back / Needs owner    merge risk
 decisions <---------------- recommendation per item
                             fix, push, green CI
                             (round 2 if logic changed)
 staging test, if the risk
 calls for it
 mark ready ---------------> ticket to In Review
 human review -------------> triage human comments
 merge --------------------> ticket to QA, prod check,
                             clean up, session ends
```

## What you get

- A branch named for the ticket, cut from a fresh base.
- A Draft PR whose description a reviewer can size up in ten seconds:

  ```
  Adds bulk archive to the Projects list for PROJ-123 (parent: PROJ-100). Medium risk: it changes
  the shared list toolbar, but behind an opt-in. Staging test optional.

  **What's in the 310 changed lines:** about half is tests.

  |                                                       | Added | Removed |
  | Tests                                                 | 150   | 4       |
  | New code: bulk-archive action and confirm dialog      | 95    | 0       |
  | Changes to existing code: list toolbar and its styles | 40    | 21      |

  ▸ Full description (model name)
  ```

- An independent AI review on the PR, already triaged, with AI threads resolved before any human
  looks.
- A ticket that shows the history in a handful of labeled one-line comments:
  `**Sam's Builder agent:** CI is green. AI review started.`
- Decisions brought to the owner as a short table or one batched `DECISIONS` message, each with a
  recommendation.

## Configure for your stack

Fill in the reference files. Each has `<placeholders>` and explains why it asks.

1. [`references/repo-conventions.md`](references/repo-conventions.md): repo and base branch, the
   rule files an agent must read, branch, commit and PR-title rules, the commit-trailer policy,
   the label that makes CI test a Draft, how to read a failing CI job, test and lint commands per
   area, and generated-code rules.
2. [`references/tracker-conventions.md`](references/tracker-conventions.md): tracker site, the
   two status moves the builder makes, your tickets' section names, and the persona label
   (`**<Persona>'s Builder agent:**`).
3. [`references/notifications.md`](references/notifications.md), optional: a way to notify the
   owner, a way to wake the builder on PR events, and a parent session as a decisions inbox.
   Without any of these, the skill still works; the owner checks the session and pings it. The
   inbox protocol itself is in [`references/parent-session.md`](references/parent-session.md).
4. [`references/local-testing.md`](references/local-testing.md): an empty template. Builders
   add every local-testing workaround they find, with the date and the ticket. It also holds an
   optional pattern for trying a pushed branch on a shared local stack.
5. Install [`ai-pr-reviewer`](../ai-pr-reviewer/) next to this skill. The builder starts it in
   step 8, and reads two things from it instead of keeping its own copies: the effort levels with
   the model for each, and the AI-code-smells list in its risk checklist.
6. Tools: `git`, the GitHub CLI (`gh`), a way to start a sub-agent, and read, comment and
   transition access to your tracker (for example the Atlassian MCP server).

## Quick start

1. Write a ticket that carries every decision: acceptance criteria, out of scope, edge cases,
   staging steps. [`ticket-writing`](../ticket-writing/) covers how.
2. Start a fresh session in its own git worktree and say: *"Use ticket-to-pr-builder to build
   PROJ-123."*
3. Answer its questions, say yes to the push, and read the triage table when the review comes
   back. Mark the PR ready when you're satisfied; merge when the humans are.

See [`SKILL.md`](SKILL.md) for the full procedure.

## Limits, honestly

- **It needs a ticket with the decisions made.** A builder is good at catching contradictions
  inside a spec. It doesn't question product choices and doesn't invent details nobody wrote
  down. Vague tickets produce confident, wrong PRs.
- **It's sized for bounded work:** one PR per ticket or sub-task, contained in a few areas. Large
  or exploratory work belongs with an engineer.
- **A human still owns every gate.** The push, marking ready, the staging test and the merge are
  the owner's or the engineers'. The AI review comes before human review, not instead of it.
- **Some parts depend on your agent platform.** Push notifications, being woken by PR events and
  the parent-session inbox are optional sections; the core loop needs only git, `gh` and a
  tracker connection.
- **The local-stack pattern in `local-testing.md` is a starting point.** Its diff-to-action
  table ships empty, because the right answers are specific to each stack.
