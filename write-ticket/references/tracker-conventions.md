# Tracker conventions: fill this in for your org

Replace every `<placeholder>`. The examples are Jira-flavored, but the same facts exist in Linear,
GitHub Issues, and most trackers. If a call fails on a field, status, or link name, re-check with
the tracker's metadata calls (for Jira: project issue-type metadata, transitions, link types)
instead of guessing.

If you already filled in `feature-request-intake/references/tracker-conventions.md`, the Site and
Link types sections are the same facts. Copy them over.

## Site

- Site / workspace: `<your-site>`; cloud id (Jira): `<cloud-id>`
- Ticket link format: `https://<your-site>/browse/<KEY>`
- The owner's account id, used as the assignee on self-build tickets: `<owner-account-id>`
- Search results that include descriptions or comments often exceed the tool's output cap and get
  saved to a file. That's expected: query the file with `jq`, don't read it whole, and keep the
  requested fields lean.

## Project routing

This table is the one place routing is decided. SKILL.md points here and repeats none of it.

| Project | What goes there |
|---|---|
| `<DEFAULT_KEY>` | Default for new tickets. `<area it covers>` |
| `<KEY_B>` | `<area>` |
| `<KEY_C>` | `<area>` |
| `<INTAKE_KEY>` | `<e.g. support/ops bug intake. Tickets arrive here; see the rule below.>` |
| `<FEEDBACK_KEY>` | Customer feedback. Not handled by this skill (see `feature-request-intake`). |

Rules:

- New self-build tickets are created in `<the owning team's project, never the intake project>`.
- An existing ticket in `<INTAKE_KEY>` that becomes self-build work `<stays where it is / moves to
  the owning project>`. See "Custom-field quirks" for how it reaches the right board.
- Issue types in use: `<Story, Bug, Task, Sub-task (under a Story)>`.

## Fields to leave alone

- Priority: not set by the owner on engineering tickets (see SKILL.md, Step 2b). On self-build
  tickets: `<leave alone / your rule>`.
- Labels, sprint, components: `<leave alone unless listed here>`.
- Optional review-urgency tag. Some teams tag a PR or ticket with how fast it needs review, which
  is a different question from Priority. If yours does: `<tag names and what each means>`. If not,
  delete this line. The skill does not need one.

## Custom-field quirks

Record each quirk as: what you wanted to do, what the tracker needs instead, and the exact payload.
The common pattern is a ticket that must appear on a team's board without changing projects:

- **Goal:** `<show an intake ticket on the owning team's board>`
- **How:** set the `<Team>` field (`<custom-field-id>`) instead of moving the ticket.
- **Payload:** `<e.g. {"<custom-field-id>": {"id": "<option-id>"}}. Select-type fields usually
  take the option's id, not its display name.>`
- **Option ids:** `<team name: option id>`, `<team name: option id>`

Custom-field ids differ per site and drift. If a write fails, re-read the field metadata.

## Attachments and images

- `<Does your tracker integration return image content, or only links? If only links, the agent
  can't see screenshots, so ask the owner to paste them into the session.>`
- `<Does rewriting a description through the API drop inline images? In Jira, replacing a
  description with markdown removes the inline images from the body. The files stay in the
  ticket's attachments, so refer to them by filename in the new description.>`

## Statuses

- Status a self-build ticket moves to when its PR is marked ready for human review: `<In Review>`
- Don't transition anything at filing time. Suggest a transition once work has actually started,
  and make it only on the owner's yes.

## Link types

Jira's link call takes `type`, `inwardIssue`, `outwardIssue`, and the convention is that the
**inwardIssue performs the outward verb on the outwardIssue** (for Blocks, the inwardIssue is the
blocker). Direction mistakes are easy, so confirm by fetching one side's links after linking.

| Use | Type name on your site | Reads as | inwardIssue | outwardIssue |
|---|---|---|---|---|
| Same problem, non-canonical ticket | `<Duplicate>` | X duplicates C | X | C |
| Independent but related tickets | `<Relates>` | relates to (symmetric) | either | either |
| A must land before B | `<Blocks>` | A blocks B | A | B |
| Ticket fully delivers a feedback ask | `<Implements>` (if your site has it) | BUILD-n implements FB-m | BUILD-n | FB-m |

Type names vary by site (some carry a prefix or different capitalization). Read them from the
link-types call once and record the exact strings here.
