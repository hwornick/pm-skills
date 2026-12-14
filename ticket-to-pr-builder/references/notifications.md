# Notifications and wake-ups (optional): fill this in

The builder works without anything in this file. Then the owner finds out about milestones by
looking at the session, and tells the builder when a review comment comes in. Each section below
removes one of those manual steps, if your agent setup has the capability.

## 1. Notifying the owner

Why it's needed: comments that an agent posts through the owner's own tracker and GitHub accounts
never notify the owner, because those systems don't notify you about your own activity.

- Notification tool: `<e.g. your agent app's push-notification tool, a chat webhook to a private
  channel, a CLI that raises a desktop notification | none>`
- How to call it: `<tool name and arguments, or command>`
- Message shape: one line under 200 characters, leading with what the owner would act on, plus
  the ticket key. `PROJ-123: AI review passed (2 FYI). Ready for staging test.`

Notify only for the milestones that need the owner (the "Notify?" column in `SKILL.md` step 10):
review done, ready for staging or human review, CI blocked. Everything else is recorded on the
ticket and nothing more. A builder that notifies on every step gets muted.

Keep ticket keys and PR numbers in the message; keep code, customer names and anything
confidential out of it if the channel is shared.

## 2. Waking the builder on PR events

Why it's needed: the builder's session is idle between rounds. Something has to bring it back
when CI fails, a merge conflict appears or a reviewer comments.

- PR event subscription: `<e.g. your agent app's "watch this PR" feature | a scheduled check |
  none: the owner pings the session>`
- How to turn it on for a PR: `<tool name and arguments, or steps>`
- Events it delivers: `<CI failure, merge conflict, new review comment, merge>`

Two things to know whatever you use:

- Subscriptions like this usually fire on failures and comments, **not on a green run**. After
  opening the PR the builder must wait for CI itself (`gh pr checks <N> --watch` in the
  background), or the AI review never starts.
- If nothing delivers the "merged" event, the owner tells the builder the PR merged, so it can do
  its after-merge steps (`SKILL.md` step 12).

## 3. A parent session as the decisions inbox

Only if your setup lets one agent session message another. See "Optional: a parent session as the
owner's decisions inbox" in `SKILL.md`.

- How the builder finds out whether it has a live parent: `<tool or convention>`
- How it sends a message to the parent: `<tool name and arguments>`
- How the parent replies to a specific builder: `<tool name and arguments>`
