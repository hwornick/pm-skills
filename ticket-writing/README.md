# ticket-writing

**Write a ticket for the reader who will actually pick it up: a human engineer who needs the
problem, or a builder agent who needs every decision.**

## Why this exists

Once a PM can ship small changes with a coding agent, there are two kinds of ticket, and what makes
one good makes the other bad.

- An **engineering ticket** that prescribes the fix wastes the engineer. They own the solution,
  they will find what the investigation missed, and a confident "agreed fix" in the description
  makes them less likely to look.
- A **self-build ticket** that leaves the solution open wastes the agent. A builder agent catches
  contradictions in a spec, but it doesn't question product choices and it doesn't invent the
  details nobody wrote down. Whatever is missing becomes a guess, and you find the guess in
  staging.

This skill makes the agent decide which ticket it is writing before it writes anything, and then
holds each kind to its own standard.

"The owner" throughout is the person who owns the work, usually the PM.

## What you get

- **An update-or-create check**, so "write a ticket" at the end of a session about an existing
  ticket doesn't produce a duplicate.
- **One routing decision, with criteria.** Self-build needs a pinned root cause, decided behavior,
  a small surface, and a way for the owner to verify it. Anything on your org's risk list leans
  engineering.
- **A requirements walkthrough for self-build tickets.** Seven topics settled with the owner before
  drafting: feature-flag state, every surface and the neighboring screens that share its code,
  exact UX copy and states, known residual issues, what must not change (analytics events
  included), edge cases, and how it will be verified.
- **Sub-tasks that merge independently.** A preference order that avoids stacked PRs, and a rule
  for when a parent ticket isn't worth having.
- **A staging-test gate in three layers** (ticket, builder, reviewer), with the steps kept in one
  place.
- **Engineering tickets that read like a diagnosis:** bottom line, numbered "what's happening" with
  code pointers, the outcome in user terms, and an approach labeled as the engineer's call. No
  Priority set by the owner.
- **One confirmation before anything is written** to the tracker.
- **A builder handoff** for self-build tickets: a model recommendation by risk, one builder per
  ticket, and the spec session as the single inbox for the builder's questions.

It writes tickets. It does not triage a backlog ([`jira-triage`](../jira-triage/)) or work out
whether a customer request should be built at all
([`feature-request-intake`](../feature-request-intake/), which hands off to this skill once the
answer is "build it").

## Configure for your stack

Two fill-in files, about ten minutes each:

1. [`references/tracker-conventions.md`](references/tracker-conventions.md): your site, the
   project routing table, link type names, fields to leave alone, custom-field quirks, and how
   your tracker handles images.
2. [`references/risk-surfaces.md`](references/risk-surfaces.md): the code surfaces you keep with
   human engineers, and what the owner can and can't verify in your test environment.

The examples are Jira-flavored, and the skill assumes a tracker integration (for Jira, the
Atlassian MCP server) that can create, edit, link and comment. Nothing else is Jira-specific.

The self-build path assumes you have a builder agent to hand the ticket to.
[`ticket-to-pr-builder`](../ticket-to-pr-builder/) is the one this was written alongside, and
[`ai-pr-reviewer`](../ai-pr-reviewer/) is the reviewer. If you only write engineering tickets,
skip Step 2a and Step 4 and the skill still stands.

## Quick start

- *"Write this up for engineering."* At the end of a debugging session. You get a draft bug with
  the diagnosis and code pointers, then a single confirmation before it's filed.
- *"Make this self-build."* The agent reads the code, walks you through the seven topics, proposes
  one ticket or a set of sub-tasks, and shows the full plan of tracker writes.
- *"Update the ticket."* It asks who the ticket is for if that isn't clear, and rewrites in place.

## What's in here

| File | What it is |
|---|---|
| [`SKILL.md`](SKILL.md) | The step-by-step: update or create, who it's for, the two paths, confirm, after filing |
| [`references/templates.md`](references/templates.md) | Engineering bug, engineering story, self-build ticket and sub-task, each with an invented example |
| [`references/builder-handoff.md`](references/builder-handoff.md) | Starting a builder: model by risk, one per ticket, the decisions inbox |
| [`references/tracker-conventions.md`](references/tracker-conventions.md) | Fill-in: your tracker |
| [`references/risk-surfaces.md`](references/risk-surfaces.md) | Fill-in: your risk list and verification reach |

## Limits

- The self-build criteria are a recommendation. The owner makes the call, and the skill won't stop
  them from self-building something on the risk list.
- The walkthrough is only as good as the code reading before it. On a surface the agent hasn't
  read, it will miss the neighboring screen that shares a component.
- The "why" notes come from one team's experience with agent-built PRs in one web application.
  Treat the specifics (which surfaces are risky, what staging can show) as yours to replace.
- It doesn't set Priority, estimate effort, or schedule work.
