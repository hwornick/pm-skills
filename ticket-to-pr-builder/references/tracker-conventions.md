# Tracker conventions for the builder: fill this in

Replace every `<placeholder>`. Examples are Jira-flavored, but the same fields exist in Linear,
GitHub Issues and most trackers. If a call fails on a status or transition name, look it up with
the tracker's metadata call instead of guessing.

## Persona label

- Persona: `<Persona>` (the owner's first name, a team name, or "Factory")
- Every ticket comment, PR comment and review reply the builder posts starts with:
  `**<Persona>'s Builder agent:**`
- Not labeled: PR titles, PR descriptions, commit messages.

Agents post through a human's accounts. The label is how everyone else tells agent text from that
person's own words. Use the same `<Persona>` in `ai-pr-reviewer`'s conventions file, so the pair
reads as `**<Persona>'s Builder agent:**` and `**<Persona>'s Reviewer agent:**`.

## Site

- Tracker and site: `<e.g. Jira at <your-site>>`
- Site or cloud id, if your tools need one: `<cloud-id>`
- Ticket link format: `<https://<your-site>/browse/<KEY>>`
- Tools: `<e.g. the Atlassian MCP server: read issue, list comments, add comment, list
  transitions, transition issue>`
- Comment format: `<Markdown | the tracker's own markup>`. Write whichever the API actually
  renders; a comment full of unrendered markup looks broken.

## Statuses the builder moves

Look transitions up by **name** every time. Their ids differ between projects.

| When | Move the ticket to | Who triggers it |
|---|---|---|
| The owner asks to mark the PR ready for review | `<In Review>` | the owner's request |
| The PR merges | `<In QA>` (or `<Done>`, if you have no QA status) | the merge |

The builder moves nothing else. In particular it doesn't move a ticket to "in progress" at start
unless you add that row here, and it never moves a ticket through intermediate statuses to reach
one that has no direct transition; it tells the owner instead.

## Ticket anatomy the builder relies on

Name the sections your tickets use, so the builder finds them:

- Acceptance criteria: `<heading>`
- Out of scope / must not change: `<heading>`
- Open questions: `<heading>`
- Staging test steps: `<heading>`. Steps live in the description, never in a comment.
- Sub-tasks: `<one PR per sub-task; the parent is context only>`

If your tickets don't have these sections yet, see
[`../../ticket-writing/SKILL.md`](../../ticket-writing/SKILL.md) for a ticket shape a builder can
work from.

## Fields the builder leaves alone

`<e.g. priority, labels, sprint, components, assignee>`
