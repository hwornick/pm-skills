# Handing a self-build ticket to a builder

This is Step 4 of SKILL.md in full. It is written tool-neutrally: "start a session" means whatever
your agent harness uses to launch a separate agent with its own context. The builder's side of the
process is [`ticket-to-pr-builder`](../../ticket-to-pr-builder/SKILL.md).

Two sessions are involved:

- **The spec session**: this one. It did the requirements walkthrough and filed the ticket.
- **The builder**: a separate agent that takes one ticket from the first commit to the merge.

## Before starting one

- **Self-build tickets only.** An engineering ticket ends at filing.
- **The assignee doesn't tell you the audience.** When you've just updated an existing ticket, ask
  who it's for before offering a builder. *Why: a builder started on an engineering ticket that
  happened to be assigned to the owner produces a PR nobody asked for, and the work is thrown away.*
- **The owner says go.** Offer the handoff; don't start it unasked.

## Recommend a model, and get a yes

Builders are usually the largest share of agent spend, so don't leave the model to the default. Say
which tier you'd use and why in one line, then wait for the owner to confirm or change it.

- **The cheaper, faster tier** when the ticket is well specified and bounded: copy or styling
  changes, a frontend tweak on one screen, a single-service change with clear acceptance criteria
  and existing test patterns to follow.
- **The strongest tier** when a wrong call is costly or the work needs judgment: money, pricing or
  tax, permissions or tenant scoping, migrations or data backfills, changes across services, shared
  frontend state, or a ticket that still leaves real design choices open. Anything the owner took on
  from `risk-surfaces.md` goes here.
- When it's close, recommend the cheaper tier. The owner can switch up mid-ticket if it struggles.

## Start it

- **Fresh context.** The builder should read the ticket, not inherit the spec session's reasoning.
  If it needs something the ticket doesn't say, that is a gap in the ticket.
- **Its own worktree, inside the repository.** Start the builder with the repository as its working
  directory and give it an isolated checkout. *Why: spec sessions often run from a parent folder
  that isn't a git repository. A builder started there gets no worktree, shares files with other
  sessions, and in some harnesses can't be linked to the PR it opens.*
- **A short brief.** "Use the ticket-to-pr-builder skill to build `<KEY>` in `<repo>`." Add only
  what is load-bearing and not in the ticket (a sibling PR to coordinate with, a decision made
  after filing). If it's load-bearing, it probably belongs in the ticket first.
- **Parallel when independent.** Independent sub-tasks can each get a builder at the same time. A
  sub-task that waits on another's merge gets its builder only after that merge has landed.

## One builder per ticket, ending at merge

The builder stays with its ticket through CI failures, review comments and merge conflicts, because
it is the one that knows the code. It ends when the PR merges. Work that comes up afterwards (a
production bug, a follow-up ticket) gets a new builder with fresh context, not a revived old one:
the old session's context is long, stale, and anchored on the first design.

The spec session stays open for requirements questions and a later check that the PR still matches
the ticket. It does not review the code. A separate reviewer agent does that, so the review isn't
anchored on either session's reasoning.

## The spec session is the decisions inbox

Every question a builder has for the owner comes to the spec session, and the builder asks nothing in
its own session. *Why: with several builders running, the owner otherwise gets the same question in
two places in different words, answers it twice, and the answers don't match.*

The protocol, from the spec session's side. The builder's half, the message format and a worked
example with the owner's reply are in
[`parent-session.md`](../../ticket-to-pr-builder/references/parent-session.md).

1. A builder sends one message headed `DECISIONS for <KEY>`: numbered questions, each with its
   options and the builder's recommendation.
2. Notify the owner if your harness can (`<KEY>: 3 decisions waiting`), then ask them, grouped under
   the ticket key. Keep the builder's recommendation first. Add your view from the requirements
   side when you have one, and say so when you disagree with the builder.
3. Send the answers back to that builder in one message, item by item, quoting the owner's own words
   for every approval. Paraphrased approvals drift.
4. If an answer changes the requirements, update the ticket. The ticket is the decision record,
   and the reviewer checks the PR against it. The usual rule holds: show the owner the tracker write
   and get a yes first.
5. Status updates from a builder ("CI green", "review round done") are status. Report them in a
   line at most, and never turn something in one into a question for the owner. Only `DECISIONS`
   messages get asked.

## What not to do at handoff

- Don't change the ticket's status when filing or handing off. Suggest it once a builder is
  actually working, and make the change only on the owner's yes.
- Don't start a second builder on a ticket that already has one.
