# Feedback-ticket templates

Markdown bodies. Adapt the section headings to the request; these are shapes, not forms.

Build tickets (self-build or engineering) use the templates in the companion
[`ticket-writing`](../../ticket-writing/SKILL.md) skill. This file covers only what intake writes
itself: the comment that records a customer's ask, and a new feedback ticket when none fits.

## Feedback-ticket comment (readable by sales and support)

Plain language, no file paths. Skip any section that's empty.

```
[Customer name](<link to the account in your admin tool>) — via <sales rep>, <date>   ← only when adding a new customer's ask

**What they're asking for:** the need in one or two sentences, plus their proposed solution if they
gave one.

**Where it stands:**
- Build ticket: <slice> — <BUILD-KEY>
- Not yet: <rest>, because <the decisions it needs, in one line>

**Open product/design questions:**
- …

**Questions for the customer / sales rep:**
- …

**Related:** <FB-KEY>, <FB-KEY>
```

Notes:
- If part of the ask is already possible today, say how ("Save a filter for your accounts and
  turn on its daily email"), so sales can relay it.
- Don't promise timelines. A filed build ticket isn't work in progress, so say "build ticket", not
  "shipping now"; the feedback ticket's status changes only once someone is actually working on it.

## New feedback ticket (only when no existing ticket fits)

- **Type:** the default "idea" type (use "problem" only for a pain point with no clear feature shape).
- **Summary:** the need, generalized beyond this customer, in the user's terms ("Account managers
  hear about their customers' new issues the same day"), not the proposed solution ("daily Slack
  digest").
- **Description:** two or three sentences on the generalized need, the current workaround, and who
  has it (segment / role). Keep customer-specific detail out of the description.
- **Then add the customer's ask as the first comment** using the comment template above.
