# feature-request-intake

**Take one customer feature request from "sales sent this over" to a decision: ship it, ship
part of it, or park it with the exact questions that block it, recorded once on the right
feedback ticket.**

## Why this exists

Feature requests arrive as a sales rep's paraphrase of a customer's proposed solution. Handled
badly, they go one of two ways: a ticket that builds exactly what was described (often the wrong
thing), or a feedback ticket that sits forever because nobody worked out what's blocking it. Both
waste time, and the second one means asking the same customer the same questions again a quarter
later.

This skill encodes the PM work in between:

- **Need vs. proposed solution.** It restates the job the customer is trying to get done,
  separately from the feature they asked for, so the build answers the need.
- **It checks claims against the code.** "We can't do X" is often "X exists but is hard to find."
  "It used to work" gets checked against git history, and a real regression is routed as a bug, not
  a feature request.
- **It traces what the change would touch.** Parallel subagents trace every downstream area
  (permissions and every write path, billing, notifications, audit trail, analytics). Only
  then does it recommend **Ship**, **Split**, or **Discuss**. The split case is common: one safe
  slice ships now while the risky part waits for a design decision.
- **Questions someone can decide.** Not "how should we handle permissions?" but "do old
  members (a) lose access, (b) keep read-only access, or (c) move with the project?" Those go to
  the PM in chat or onto the ticket for design and engineering.
- **One home per ask.** It searches the feedback board across all statuses (including closed and
  "won't do"), links duplicates, and adds the customer to the existing ticket instead of opening a
  new one.
- **Nothing is written without a yes.** It drafts every ticket, comment, link, and status change,
  shows the full plan, and waits for approval.

## Self-build or engineering

A Ship outcome becomes one of two kinds of build ticket, and they need opposite things.
A **self-build** ticket is for a build session the PM drives: a builder agent writes the PR and a
separate reviewer agent checks it against the ticket, so every product decision has to be in the
ticket before it's filed. An **engineering** ticket is for a human engineer, who needs the problem
and the customer's view stated clearly and works out the fix themselves.

[`references/build-tickets.md`](references/build-tickets.md) sets the bar for recommending
self-build (root cause pinned, behavior decided, a small surface, something the PM can verify, no
risky surface). The risky-surface list itself is shared with ticket-writing, so both skills judge
a change against the same list. Writing the ticket itself, from the requirements walkthrough to
the staging test, is the job of the companion [`ticket-writing`](../ticket-writing/) skill. Intake decides *whether* and *what*; ticket-writing
decides *how it's written down*.

## What it produces

A recommendation (Ship / Split / Discuss / needs clarification / actually a bug) with the
evidence, then, after you approve: build ticket(s) (self-build or engineering, written with
`ticket-writing`), a feedback-ticket comment that sales can read, links to duplicates and related
asks, and, once someone is actually building it, a suggested status for the feedback ticket.

## How to use

1. Fill in [`references/tracker-conventions.md`](references/tracker-conventions.md): your feedback
   project, statuses, where build tickets go, and your prioritization lens.
2. Install the companion [`ticket-writing`](../ticket-writing/) skill alongside this one, for the
   build tickets themselves, and fill in its risky-surface list,
   [`ticket-writing/references/risk-surfaces.md`](../ticket-writing/references/risk-surfaces.md).
   Intake checks the same list when it recommends self-build.
3. Give the agent read access to your product's codebase and connect your issue tracker (e.g. the
   Atlassian MCP server).
4. Paste a request or point at a feedback ticket: *"process this feature request: …"*.

See [`SKILL.md`](SKILL.md) for the full workflow and
[`references/templates.md`](references/templates.md) for the feedback-ticket comment and
new-ticket shapes.
