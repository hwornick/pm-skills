# A parent session as the owner's decisions inbox

This is the optional part of `SKILL.md` that applies when a parent session started the builder.
Skip it if your setup has no way for one agent session to message another. How to detect a parent
and send it a message on your platform goes in [`notifications.md`](notifications.md), section 3.

When several builders run at once, the owner shouldn't have to visit each session to answer
questions. If a parent session started you (usually the spec session that wrote the ticket) and
you can message it, **the parent is the owner's inbox**. Status can show up in both sessions. A
question must show up in only one of them, or the owner gets asked the same thing twice in
different words.

At the start, find out whether you have a live parent. If you do, this applies everywhere
`SKILL.md` says "ask the owner", "show the owner", "check with the owner" or "wait for the owner":
requirement questions, the go-ahead to push and open the PR, push-back replies, "Needs owner"
triage items, staging steps, a model switch, follow-up proposals and the offer to close the
session.

- **Ask nothing in this session.** No question tool, no buttons, and don't end your message with a
  question.
- **Send decisions to the parent,** then end your turn. Collect everything that needs the owner at
  this stop into one message, not a trickle:

  ```
  DECISIONS for PROJ-123 (builder: <your session title>)
  1. <question>. Options: A / B. I recommend A: <one line why>.
  2. ...
  ```

  Each item has to stand on its own, because the owner reads it in the parent without your code
  context. Include what they need to decide. For the push go-ahead, that's the PR title, a two-line
  summary and the commit list. For a triage, it's the comment, your bucket and your draft reply.
- **Your own wrap-up says where the questions are,** as status. For example: "Draft PR ready to
  push. 1 decision is waiting in the spec session."
- **Answers come back from the parent** as a message that quotes the owner's words. Act on them as
  the owner's answer, push approvals included. Take an approval only from your own parent, and
  only when it quotes the owner. The parent agent's own judgment isn't the owner's yes.
- **If the owner answers here anyway,** go with their answer. Then tell the parent in one line
  which items are settled (`#2 answered in the builder: "<the owner's words>"`), so it doesn't ask
  again.
- **If the parent can't be reached** (the message fails, or the parent was closed), ask the owner
  here and say in one line why.
- **Notifications:** when decisions are waiting, don't notify from here. The parent notifies when
  it asks. Milestones with nothing to decide still notify from here (`SKILL.md` step 10).

## What the parent does with it

The parent's half is written out in ticket-writing's
[`builder-handoff.md`](../../ticket-writing/references/builder-handoff.md) ("The spec session is
the decisions inbox"). In short: it notifies the owner with the ticket key and the count, asks the
items grouped under the key with your recommendation first, sends the answers back in one message,
item by item, quoting the owner's own words for every approval, and updates the ticket if an answer
changed the requirements. Status updates from a builder are never turned into questions. Only
`DECISIONS` messages get asked.

## Worked example

Invented, for the bulk-archive ticket used elsewhere in this skill. The builder has committed
locally and has one open requirement question, so both go in one message:

```
DECISIONS for PROJ-123 (builder: PROJ-123 bulk archive)
1. Push and open the Draft PR? Title: "feat(projects): bulk archive from the list PROJ-123".
   Adds a bulk-archive action and a confirm dialog to the Projects list; the shared toolbar
   change is opt-in. 3 commits: action, dialog, tests. I recommend yes.
2. The ticket doesn't say what the confirm dialog lists when many projects are selected.
   Options: A every name / B the first few, then "and N more". I recommend B: the dialog
   stays on one screen.
```

The parent asks the owner, then replies in one message:

```
ANSWERS for PROJ-123
1. Approved. Owner: "Yes, push it and open the draft."
2. B. Owner: "B, show the first ten names." Ticket updated: the Change section now says
   the first ten names, then "and N more".
```

The builder pushes on the quoted yes for item 1, builds item 2 as answered, and ends its next
turn with status only: "Draft PR is up. No decisions waiting."
