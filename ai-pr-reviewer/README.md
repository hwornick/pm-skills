# ai-pr-reviewer

**An independent AI review of one pull request against its ticket: a pass/fail verdict, a
separate merge-risk rating, and a short list of comments an engineer would be glad to get.**

This is the reviewer half of a two-agent "software factory". The builder half is
[`ticket-to-pr-builder`](../ticket-to-pr-builder/). The reviewer also works on its own, on any PR
that has a ticket.

## Why this exists

Having the agent that wrote the code review it doesn't work. It has already convinced itself, and
it reviews its own reasoning instead of the code. Generic review bots have the opposite problem:
they haven't read the ticket, so they can't say whether the PR does the right thing, and they pad
their output with nits until people stop reading.

"The owner" throughout is the person who owns the work, usually the PM.

This skill encodes what made AI review useful in a real factory:

- **A fresh agent every round.** The reviewer gets a minimal brief: the PR, the ticket, the
  round and the effort level. It never sees the builder's reasoning, so it can't be anchored on
  it.
- **Two passes.** First code quality and risk: a general code-review tool, then a risk checklist
  aimed at what those tools miss (concurrency, regressions in other callers, tenant scoping,
  cross-service contracts, money units). Then requirements: every acceptance criterion, state and
  edge case in the ticket, and everything the ticket said must not change.
- **It may question the ticket.** A contradiction or an undecided edge case in the requirements is
  raised as a question for the human who owns the ticket, never as an instruction to the builder.
- **Effort scales with risk.** A copy change gets a quick look on a small model. A migration or a
  permissions change gets a deep review on the strongest one. The level comes from what the diff
  touches, not from anyone's confidence.
- **Verdict and merge risk are separate.** "Pass" says there is nothing that must be fixed.
  Merge risk says how bad it would be if the review is wrong, which tells the owner how hard to
  test before merging.
- **Comment, don't decide.** It posts a review with comments. It never approves, never requests
  changes, never pushes. People make the merge decision.
- **Every finding is verified before it's posted.** The reviewer opens the lines and follows the
  callers. A wrong finding costs more than a missed nit.

## The loop

```
 owner + spec session        builder                          reviewer
 (writes the ticket)         (one session per ticket)         (fresh agent per round)

 ticket, every decision ---> build, test, Draft PR
                             wait for green CI
                             minimal brief -----------------> read ticket, diff, code at PR head
                                                              pass A: code and risk checklist
                                                              pass B: requirements
                             triage each finding <----------- one labeled review, verdict,
                               Fix / Push back / Needs owner    merge risk, summary
 decisions <---------------- recommendation per item
                             fix, push, green CI
                             round 2 if logic changed ------> new fresh agent; doesn't re-raise
                                                              points that were pushed back on
 staging test, human review, merge
```

## What you get

One GitHub review, labeled so nobody mistakes it for a person:

```
**Sam's Reviewer agent:** fail: 1 required, 2 recommended, 1 question, 0 FYI · round 1 · effort high on <your strongest model> (touches permissions)
**Merge risk:** medium: a member of one workspace could archive another workspace's project.

Adds bulk archive to the Projects list. The flow matches the ticket; the server-side check is
missing on one of the two endpoints.

**Required**
- Bulk endpoint isn't scoped to the caller's workspace: inline

**Questions about the requirements (for the owner)**
- The ticket doesn't say what happens to projects with open tasks. Recommendation: block and
  list them. (ticket line: "archive the selected projects")

▸ Full review   (acceptance-criteria table, recommended, questions, what was checked and OK)
```

Plus inline comments on the right lines, a one-line summary on the ticket, and a structured
summary returned to the builder for triage.

Labels: **Required** / **Recommended** / **Question** / **FYI**, each with a confidence of
**Confirmed** / **Likely** / **Needs staging check** when it isn't obvious.

## Configure for your stack

1. [`references/repo-conventions.md`](references/repo-conventions.md): the persona label
   (`**<Persona>'s Reviewer agent:**`), your repo and tracker, the rule files to read, the model
   for each effort level, and any high-risk areas specific to your codebase.
2. [`references/risk-checklist.md`](references/risk-checklist.md): works as shipped, with
   invented examples. Its "Your incidents" section starts empty. Add to it every time a human
   reviewer or production catches something the AI review passed. That section is what makes the
   reviewer yours.
3. Tools: the GitHub CLI (`gh`), a local clone of the repo, and read and comment access to your
   tracker (for example the Atlassian MCP server). A general code-review tool is optional.

## Quick start

- From a builder: it starts the reviewer for you, with the brief in
  [`ticket-to-pr-builder`](../ticket-to-pr-builder/SKILL.md) step 8.
- Directly: *"Use ai-pr-reviewer on PR #1234 against PROJ-123."* Add *"review at high"* to set the
  effort, or *"round 2"* after fixes.

See [`SKILL.md`](SKILL.md) for the full workflow.

## Limits, honestly

- It reads code; it doesn't run the app. Layout, timing and data-dependent behavior come back as
  "Needs staging check", and someone has to do that check.
- It reviews one PR against one ticket. For a set of PRs against a larger product spec, use
  [`pr-vs-spec-review`](../pr-vs-spec-review/).
- It is only as good as the ticket. A vague ticket gets a review of the code alone, plus a list
  of questions. See [`ticket-writing`](../ticket-writing/) for tickets that carry every decision.
- It supplements human review. It doesn't replace it.
