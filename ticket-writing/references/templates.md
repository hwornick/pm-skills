# Ticket templates

Shapes, not forms. Adapt the headings to the ticket and skip a section that would be empty. Every
example below is invented (Acme Co, a made-up task-tracking app) to show the level of detail, not
to be copied.

Contents: [engineering bug](#engineering-ticket-bug) ·
[engineering story or task](#engineering-ticket-story-or-task) ·
[self-build ticket](#self-build-ticket) · [sub-task](#sub-task)

## Engineering ticket: bug

Unassigned. No Priority. The problem in technical terms, the outcome in product terms, and any
approach labeled as the engineer's call.

```
## Bottom line
One or two sentences: what's broken, for whom, and how sure you are of the cause.

## What's happening
1. Numbered steps through the failure, each with its evidence: a code pointer (path and line), a
   log or error link, a query. Mark every hypothesis as a hypothesis.
2. …
Scale, if it matters: who is affected and how often, and how you counted.

## Steps to reproduce
1. …
Expected: …   Actual: …

## What the user should experience
The fixed behavior from the user's point of view, and anything that must not change.

## Suggested approach (the engineer's call)
Only if useful. An option to consider, not a decision.
```

Example:

```
Summary: Weekly digest email is sent twice to people who belong to two workspaces

## Bottom line
Anyone in more than one workspace gets the Monday digest once per workspace, with identical
content. The cause looks like the recipient query; I haven't confirmed it against production data.

## What's happening
1. The digest job builds its recipient list from workspace memberships, not users
   (`jobs/digest/recipients.py:41`), so a person with two memberships appears twice.
2. The email body is built per user, not per workspace (`jobs/digest/render.py:17`), which is why
   both copies are identical.
3. Hypothesis: this started when multi-workspace membership shipped. I did not check the history.
Scale: 3 reports to support this month. I don't have a count of multi-workspace users.

## Steps to reproduce
1. Add test user A to workspaces W1 and W2.
2. Run the digest job for the current week.
Expected: one email to A.   Actual: two identical emails.

## What the user should experience
One digest per person per week, covering all their workspaces. People in one workspace see no
change.

## Suggested approach (the engineer's call)
De-duplicating recipients by user would stop the double send. Whether the digest should instead be
one email per workspace is a product question; my answer is one combined email.
```

## Engineering ticket: story or task

```
## Problem
Who has the problem, what it costs them today, and the customer's view (quotes or links to the
feedback ticket when you have them).

## Current system
How it works today, at the level an engineer needs to orient. Code pointers where you have them.

## Desired outcome
What the user should be able to do. Acceptance criteria from a product and design standpoint.

## Open questions
Product questions that aren't settled, and anything the engineer should come back to the owner about.

## Options to consider (not decisions)
Only if useful.
```

Example (abridged):

```
Summary: Let workspace admins archive several projects at once

## Problem
Admins cleaning up at year end archive projects one at a time: open the project, Settings,
Archive, confirm. Two customers have asked; one described doing it for "a whole afternoon".

## Current system
Archive is a per-project action on the project settings page. The Projects list has row selection
already, used only for bulk export.

## Desired outcome
- An admin can select projects in the Projects list and archive them in one action.
- The confirmation names how many projects will be archived.
- Non-admins see no change. Archived projects behave exactly as they do today.

## Open questions
- Is there an upper limit on one bulk action? I have no view; tell me if the system needs one.
```

## Self-build ticket

Assigned to the owner. Written so a builder can execute without coming back with questions: every
decision from the requirements walkthrough is in here. If you find yourself writing "or", go back
to the walkthrough.

**Summary:** the user-visible outcome, not the code change.

```
## Background
Why this matters, in two or three sentences: who hits it and what it costs them. Link the feedback
ticket, the thread, or the parent story.

## Current behavior
What happens today and where it's enforced in code (file paths with line numbers). Whether it's a
regression (name the change that caused it) or has always worked this way.

## Change
Exactly what should change. Who it applies to (roles), which states, which feature-flag state.
Every surface and write path that must agree. Exact copy and UX details: spacing, plurals, and the
empty, loading, error and long-text states.

## Out of scope / must not change
What stays as it is, explicitly: neighboring screens that share this code, other roles, other
fields, downstream records, analytics events. Known residual issues left for a follow-up, with the
follow-up's key.

## Acceptance criteria
- User-observable outcomes, one per bullet
- What must NOT change
- Tests that must be added or updated

## Edge cases
Each one found during investigation, and how it should behave.

## Relevant code
Paths, functions, test fixtures.

## Staging test
Required: yes / no / optional, and why in one line.
When: after code approval (default) / before code review, and why.
Steps (what a human does, about 8 lines):
1. …
Expected: …
Limits: anything the test environment can't show, and how that part gets verified instead.
Owner: the ticket reporter, who may delegate it.
```

Example:

```
Summary: Add a "Copy link" button to the task header

## Background
People share tasks by copying the URL from the address bar, which doesn't work from the side-panel
preview because the URL there is the list's. Feedback: PROJ-310.

## Current behavior
The task header (`web/src/tasks/TaskHeader.tsx:22`) renders the title and the overflow menu. It is
used by both the full task page and the side-panel preview. There is no share action. Always been
this way.

## Change
- Add a "Copy link" icon button to the left of the overflow menu, in both the full page and the
  side-panel preview. Tooltip: "Copy link".
- On click, copy the task's canonical URL (`/tasks/<id>`, never the list URL) and show the toast
  "Link copied". If the clipboard write fails, show the toast "Couldn't copy link" instead.
- All roles that can view the task. Flag `new_task_header`: ON only. With the flag off, nothing
  changes.

## Out of scope / must not change
- The overflow menu and its items.
- The Projects list, which has its own header component.
- Analytics: do not fire `task_shared`. That event means "shared by email" and feeds a dashboard.
  No new event in this ticket.
- Known residual: the button is hidden on screens under 360px wide. Follow-up: PROJ-311.

## Acceptance criteria
- The button appears in both surfaces with the flag on, and in neither with it off.
- The copied URL opens the full task page when pasted, from either surface.
- Failure toast on a rejected clipboard write.
- Component test for both toasts; existing TaskHeader tests still pass unchanged.

## Edge cases
- A title long enough to truncate: the button stays visible and the title truncates earlier.
- Archived task: the button still works.

## Relevant code
`web/src/tasks/TaskHeader.tsx`, `web/src/tasks/TaskHeader.test.tsx`, `web/src/ui/toast.ts`.

## Staging test
Required: yes. Shared header, two surfaces, and the layout can't be shown by unit tests.
When: after code approval.
Steps:
1. With `new_task_header` on, open any task full-page. Click Copy link. Paste in a new tab.
2. From the Tasks list, open a task in the side panel. Click Copy link. Paste in a new tab.
3. Open a task with a very long title in both surfaces.
4. Turn the flag off and reload both surfaces.
Expected: steps 1 and 2 open the full task page and show "Link copied". Step 3 keeps the button
visible. Step 4 shows no button.
Limits: the failure toast can't be triggered by hand in staging; the component test covers it.
Owner: the ticket reporter.
```

## Sub-task

Same template as the self-build ticket, once per sub-task, under a parent story that holds the
shared context and the overall outcome. Three additions:

- **Repeat what the builder needs.** Background, file paths, acceptance criteria and the Staging
  test block go in each sub-task. Never "see parent" for anything load-bearing.
- **State the merge order.** One line near the top, in every sub-task.
- **Staging can live on one sub-task.** When a piece is invisible on its own, its Staging test
  block says "not required" and names the sub-task that carries the test.

Example parent with two sub-tasks, in the second shape from SKILL.md (backend first, harmless on
its own):

```
PROJ-200 (Story): Show a due-soon badge on tasks due within 48 hours

PROJ-201 (Sub-task, self-build): Return `due_soon` on the task list API
  Merge order: independent. Adds an optional response field; no client reads it yet.
  Staging test: not required. Covered by API tests; PROJ-202 carries the visible test.

PROJ-202 (Sub-task, self-build): Render the due-soon badge in the Tasks list
  Merge order: branch from the main branch after PROJ-201 has merged. Not stacked on its branch.
  Staging test: required (layout in a shared list row).
```

If a true stack is unavoidable, both sub-tasks say so in the merge-order line ("stacked on
PROJ-201's branch; cannot merge first") and the two are joined by a "blocks" link.

Independent fixes with no shared context don't get a parent at all: file them as separate tickets
with a "relates to" link.
