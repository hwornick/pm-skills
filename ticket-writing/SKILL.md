---
name: ticket-writing
description: >-
  Write or update a tracker ticket (bug, story, task, or sub-task) for one of two audiences and get
  each one right: an engineering ticket (a human engineer works out the fix, so the ticket states
  the problem, the customer's view and the evidence, and leaves the solution open) or a self-build
  ticket (the PM and a builder agent write the PR themselves, so every decision is settled up front
  through a requirements walkthrough). Covers the update-vs-create check, choosing the audience,
  the walkthrough, splitting into independently mergeable sub-tasks, the staging-test gate,
  engineering-ticket readability, confirming all tracker writes before filing, and handing a
  self-build ticket to a builder. Use whenever the user says "write a ticket", "file a bug", "make a
  ticket for this", "write this up for engineering", "make this self-build", "turn this into a
  Jira", "update the ticket", or ends a debugging or investigation session with a concrete problem
  to hand off. Not for recording a customer's feature request on a feedback board
  (feature-request-intake) or for bulk backlog triage (jira-triage).
---

# Writing tickets

A ticket is for one of two audiences, and they need opposite things:

- **Engineering.** A human engineer (often working with their own AI agent) works out the right
  solution and comes back to the PM with the right questions. They need the problem and the
  customer's view stated clearly, with evidence. They don't need a prescribed fix.
- **Self-build.** The PM and a builder agent write the PR themselves, and a separate reviewer agent
  checks it against the ticket. A builder is good at catching contradictions inside a spec (a
  wrong handler name, an acceptance criterion that conflicts with the out-of-scope list). It does
  not question product or UX choices, and it does not fill in details nobody wrote down. Every
  decision has to be made before the ticket is filed.

Route between these two and nothing else, and give the reason in terms of the ticket ("the root
cause is still a hypothesis, so this goes to engineering").

"The owner" below is the person who owns the work and answers for the ticket, usually the PM.

Before the first run, check the two fill-in files. If either still has `<placeholders>`, fill it in
with the owner (about ten minutes each), or ask for the specific fact when a step needs it.

- `references/tracker-conventions.md`: site, project routing, link types, field and attachment
  quirks.
- `references/risk-surfaces.md`: the code surfaces your org keeps with human engineers, and what
  the owner can and can't verify themselves.

## Step 0: Update or create?

If the session is already working on an existing ticket and the owner says "write a ticket", ask in
one short question whether they mean updating that ticket or creating a new one.

*Why: creating an issue is outward-facing and messy to undo. "Write a ticket" in a session about
an existing ticket often means "rewrite that one", and guessing wrong leaves a duplicate that
other people have already seen.*

## Step 1: Who is it for?

This is the only place the audience gets decided. If the owner has said, don't re-argue it. If they
haven't, ask one short question and lead with a recommendation:

- **Lean self-build** when all four hold:
  - the root cause is pinned in the code, not a hypothesis;
  - the behavior is fully decided;
  - the surface is small (roughly 1 to 5 files in one service or one frontend area);
  - the owner can verify it themselves, by automated tests or in a test environment they can reach
    (see "Verification reach" in `references/risk-surfaces.md`).
- **Lean engineering** when the root cause is still a hypothesis, a product or design decision is
  open, it needs production logs, production data or a customer-specific repro, or the change is
  broad. Also lean engineering for anything on the list in `references/risk-surfaces.md`, unless
  the owner chooses to take it on.
- **Partly one, partly the other:** split it. Self-build sub-tasks for the safe pieces,
  engineering for the rest (see "Shape" below).

The assignee is not the audience. A ticket assigned to the owner can still be an engineering ticket,
so when updating an existing ticket, ask.

Pick the project from the routing table in `references/tracker-conventions.md`, and say which you
picked and why.

## Step 2a: Self-build path

### Requirements walkthrough (before drafting)

Go through the requirements with the owner one topic at a time. Read the code first so the questions
are concrete, ask a few at a time, and put your best guess first (in Claude Code, `AskUserQuestion`
with four or fewer per call). A builder can come back with questions later, but each one costs a
round trip, and the ones it doesn't think to ask become rework. Cover:

1. **Feature flags.** Which flag state is this for? Does the change need its own flag?
   *Why: a builder given no flag state will pick one, and can build the whole change against the
   wrong version of the screen.*
2. **Every surface.** List every screen and write path where the behavior shows up, plus the
   neighboring screens that share the same component, service, or layout. For each one: change it,
   or must it stay the same?
   *Why: regressions from agent-built PRs cluster in shared frontend state and layout. A fix that
   is correct on the screen in the ticket breaks two others that share its container.*
3. **Exact UX details.** Copy, spacing, pluralization, and the empty, loading, error, and long-text
   states.
   *Why: a builder won't invent these. Each one left out costs a rework round after someone sees it
   in a test environment.*
4. **Known residual issues.** If the investigation found a side effect that may remain after the
   fix, decide now: fix it in this ticket, or leave it out explicitly and file a follow-up.
5. **What must not change.** Other roles, other fields, downstream records, and analytics events
   (names, properties, and when they fire).
6. **Edge cases.** Each one found during investigation, and how it should behave.
7. **Verification.** How the owner will check it, and whether the test environment can show it. If it
   can't (say, the change depends on an integration that staging doesn't have), decide on the
   alternative now, such as production behind a flag.

Stop and resolve anything you would otherwise write as "either (a) or (b)". If the owner can't decide
yet, that piece isn't ready to build: move it to engineering or to an open-questions list.

### Shape: one ticket or sub-tasks

If the change touches more than one surface, or any piece belongs with engineering, write a parent
story (shared context and the overall outcome) with one self-contained sub-task per piece. Each
self-build sub-task is one PR a builder can carry to merge on its own. Pieces that go to
engineering are engineering sub-tasks, unassigned.

Skip the parent when the pieces are independent fixes (different code, no merge order, each with
its own background). File separate tickets joined by a "relates to" link: a parent there adds a
layer to read and nothing else.

**Make sub-tasks independently mergeable, not stacked.** Stacked PRs (B branched off A) are the
slowest shape there is: each PR waits on the other's review and merge, and a test environment that
deploys one branch at a time needs a hand-built combined branch to show the feature at all. Prefer,
in order:

1. Pieces that touch different code and can merge in any order.
2. Backend first, written so it is harmless on its own (a new optional parameter, or behind a
   flag). File the frontend sub-task after the backend merges, or file it now with a note that the
   builder branches from the main branch once the backend has landed.
3. A true stack, only if unavoidable. Say so in both sub-tasks, add a "blocks" link, and warn the
   owner that it will move slowly.

Each sub-task repeats the background, file paths, acceptance criteria, and staging section it
needs. Never write "see parent" for anything load-bearing: the builder's scope is the sub-task.

### The staging-test gate

Every self-build ticket says whether a human test in staging (or whatever your pre-production
environment is) is required. Three parties can require one, in this order:

1. **The ticket.** You decide here, during the walkthrough, and write the steps into the
   description.
2. **The builder.** If the ticket says "not required" or is silent, the builder judges risk from
   the code it actually wrote and can require a test.
3. **The reviewer.** If neither did, the code reviewer (agent or human) can require one from the
   diff.

Three layers because each sees something the earlier one couldn't: the ticket knows the intent, the
builder knows what the change turned out to touch, and the reviewer comes to it fresh.

Whoever requires it, **the steps live in the ticket description**, and only the "ready for staging"
ask goes in a comment. That keeps one current copy of the steps instead of several in a comment
thread. The ticket's reporter owns the test and can delegate it.

- **Require it** when the change is visual or layout, touches shared frontend state, changes a
  multi-step user flow, touches money or permissions, or when unit tests can't show the user-facing
  behavior.
- **Skip it** for analytics-only changes, copy-only changes, and backend changes fully covered by
  tests. For a low-risk UI change, write "optional, low risk" and let the owner choose.
- Keep the steps to what a human actually does, about 8 lines.
- Default the timing to after code approval, so the test runs on the final code. Say so if a
  reviewer should see the behavior first.

### Write it

Use the self-build template in `references/templates.md`. Full technical detail is the point here:
problem, root cause with file paths, the exact change, out of scope, acceptance criteria, edge
cases, relevant code, and the Staging test block. Assign it to the owner. Leave Priority, labels,
sprint and components alone unless `references/tracker-conventions.md` says otherwise.

## Step 2b: Engineering path

Write it the way a clear in-session diagnosis reads:

1. The bottom line first.
2. A numbered "what's happening" with code pointers, and scale if it matters.
3. What the user should experience instead.
4. A short suggested approach, labeled as the engineer's call.

The templates in `references/templates.md` are a guide, not a form. Don't add a section or a caveat
because a rule here mentions it. *Why: tickets written to satisfy every rule get longer and harder
to read, and the engineer skims past the part that mattered.*

- **Bugs:** state the problem in technical terms: what happens, where, the repro, and what the code
  investigation found, as findings with evidence. Mark hypotheses as hypotheses.
- **Stories and tasks:** describe the current system and the customer's problem.
- Write the desired outcome and acceptance criteria from a product standpoint: what the user should
  experience, and what must not change.
- If a technical approach is worth sharing, label it *an option to consider, not a decision*. There
  is no "agreed fix" on an engineering ticket, even if you and the owner talked one through. The
  engineer owns the solution and will find things the investigation missed.
- Don't over-specify, and skip the requirements walkthrough. Ask the owner only what you need to state
  the problem correctly. The engineer will ask about the rest.
- **Don't set or suggest Priority.** Priority belongs to whoever triages the engineering queue.
  The ticket's job is to give them what they need to set it: who is affected, how often, and what
  it costs. Leave the ticket unassigned.

## Step 3: Confirm, then write

Show the owner every tracker write in one message: each ticket with its project, type, summary and
assignee, plus every link and comment. Wait for a yes before creating, editing, linking, or
commenting. One message, because a plan approved piecemeal is a plan nobody saw whole.

- Self-build tickets (the parent story and each self-build sub-task) are assigned to the owner.
  Engineering tickets and engineering sub-tasks stay unassigned.
- Check the attachments quirk in `references/tracker-conventions.md` before rewriting a
  description that has inline images.
- If the substance of a report is in a screenshot you can't see, ask the owner to paste it.
- Write in the owner's voice, usually a technical PM's. For self-build, technical detail is the
  point. For engineering, stay product-side everywhere except the problem description.
- Don't change any ticket's status at filing time.

## Step 4: After filing

- **Engineering tickets end here.** Give the owner the key and link. Never start a builder on one.
- **Self-build tickets:** offer to hand each ticket or sub-task to a builder. Follow
  `references/builder-handoff.md`: recommend a model by risk and get the owner's OK, start one
  builder per ticket with fresh context, and keep this session open as the place the builder's
  questions come back to. The builder's own process is [`ticket-to-pr-builder`](../ticket-to-pr-builder/SKILL.md).

## Keeping this skill current

When the owner corrects how a ticket was written, or a builder or reviewer shows that a requirement
was missing from a ticket, add the lesson here as a rule with its "why".
