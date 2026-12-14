# Build tickets: self-build or engineering

When a request lands as **Ship** (or as the safe slice of a **Split**), it becomes a build ticket.
There are two kinds, and they need opposite things:

- **Self-build ticket.** The PM drives a build session: a builder agent writes the PR from the
  ticket, and a separate reviewer agent checks the PR against it. A builder is good at catching
  contradictions inside a spec (an acceptance criterion that conflicts with the out-of-scope list),
  but it doesn't question product or UX choices and doesn't fill in details nobody wrote down. So
  every decision is made before the ticket is filed.
- **Engineering ticket.** A human engineer, probably working with their own AI assistant, works out
  the right fix and comes back with questions. They need the problem and the customer's view stated
  clearly, not a prescribed solution. Any technical approach you share is labeled an *option to
  consider, not a decision*.

Ship and self-build are separate calls. Ship means the PM can approve the behavior change alone.
Self-build means the PM can also take responsibility for how it gets built and checked. Plenty of
Ship outcomes are engineering tickets.

## The bar for lean self-build

Recommend self-build only when **all** of these hold. Each one exists because its absence is how a
self-build goes wrong:

- **Root cause pinned in the code, not a hypothesis.** The ticket names the files and the logic. A
  builder implements what the ticket says; if the diagnosis is wrong you get a confident, tidy PR
  that fixes the wrong thing.
- **Behavior fully decided.** If you catch yourself writing "either (a) or (b)," it isn't ready.
  A builder will either pick one silently or stop and ask, and both put the decision in the wrong
  place. Get the PM to choose, or move that piece to the Discuss list.
- **Small surface.** Roughly 1–5 files in one service or one frontend area. Regressions from
  agent-built PRs cluster in shared state and in layout that neighboring screens also use; a small
  surface keeps the blast radius something a reviewer can actually see.
- **The PM can verify it.** Automated tests, or a check the PM can run personally on staging. If
  verification needs an integration the PM can't reach on staging, prod logs or prod data, or a
  repro in one customer's account, it isn't self-build.
- **Not on a risky surface** (list below), unless the PM deliberately takes it on.

If any of these fails, lean engineering. If some pieces pass and others don't, split: self-build
for the safe pieces, engineering for the rest. Split up front rather than hoping a mixed ticket goes
through. A ticket is only as safe as its riskiest piece, and one risky change bundled with a safe
one holds up both.

### Risky surfaces (fill in for your codebase)

Changes here are expensive when wrong, hard to judge from a diff, and often hard to test on staging.
Replace the examples with your own list:

```
- <search index queries and ranking>
- <auth, sessions, tokens>
- <database schema, foreign keys, migrations>
- <access-control logic: who can see which accounts or records>
- <billing, licensing or seat counts; the payment provider>
- <public API schema or resolver changes>
- <writes to an external system (accounting, ERP), which also need a reviewer who knows that
  integration>
```

## Writing the ticket

The full process for writing either kind of ticket lives in the companion
[`ticket-writing`](../../ticket-writing/SKILL.md) skill: deciding who the ticket is for, the
requirements walkthrough a self-build ticket needs, splitting into independently mergeable
sub-tasks, the staging-test decision, the engineering-ticket shape, the templates, and handing a
self-build ticket to a builder.

From intake, hand it:

- the need as restated in step 1 (not the customer's proposed solution),
- the exact scope, and what is explicitly out of scope,
- the evidence from step 2: file paths, edge cases, and which downstream areas you checked,
- the feedback-ticket key, so the build ticket links back to the ask.

If you don't use that skill, two rules carry most of the value: **a self-build ticket carries every
decision; an engineering ticket states the problem and leaves the fix to the engineer.**
