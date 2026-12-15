# pr-vs-spec-review

**Check a batch of pull requests against the product spec they're supposed to implement, and
get back a short, private list of what's missing, what's built differently than specified, and
what's broken, each with a concrete way to confirm it on staging.**

## Why this exists

Code review answers "is this code good?". It rarely answers "is this what we said we'd build?".
Reviewers read the diff, not the spec, and the spec's owner (usually the PM) rarely reads the
diff. So requirement gaps surface late: in QA, in a demo, or from a customer. When a feature ships
as ten PRs across three engineers and a couple of coding agents, nobody holds the whole spec
against the whole change set.

"The owner" below is the person who owns the work, here the spec: usually the PM.

Asking a model "does this PR match the spec?" gets you a confident, padded list that mostly
judges the PR against the wrong standard. This skill encodes what makes the answer useful:

- **Classify the spec before reading any code.** Product-behavior sections are the source of
  truth. A phased build plan means a phase-1 PR isn't flagged for phase-3 behavior. Open questions
  are never "requirements"; if a PR quietly decides one, that's raised as a question. A feature
  flag means flag-off must behave exactly as before. Most false positives come from skipping this
  step.
- **The ticket sets scope; the spec sets behavior.** Each PR is judged on what its own ticket
  asked for, against how the spec says that should work. A ticket and spec that disagree become a
  question for the owner, not a bug filed against the engineer.
- **Functional findings only.** No style, naming, structure, or test-coverage notes. Other
  reviewers own those, and they bury the three findings that matter.
- **Every finding carries a confidence rating and a staging check.** Confirmed (here are the
  lines), Likely (depends on data the code can't show), or Needs staging check, plus the exact
  steps and expected result. The owner confirms before anything reaches engineering.
- **Private by construction.** It never comments, reviews, or edits a ticket. Findings are
  hypotheses until the owner tests them; posting an unconfirmed "bug" on someone's PR costs trust.
- **Doesn't touch your checkout.** It reads PR code through a throwaway git worktree in a temp
  directory, so your branch, uncommitted work, and running dev server are left alone. The skill
  spells out exactly which git commands are safe to run in your repo and why.
- **Scales by fanning out.** Past a few PRs, one subagent reviews each PR in parallel, and the
  main agent re-checks every Confirmed finding against the cited lines before you see it.

## What you get

In chat: a one-line tally, then one block per PR with findings, then one line each for clean,
PR-less, and out-of-scope tickets. On request, the same report as a local markdown file with a
**Comment drafts** section: ready-to-paste notes for the findings you've confirmed, for you to post
under your own name.

A synthetic example (fictional project, tickets, and PRs):

```
7 PRs · 2 with findings · 4 clean · 1 unrelated

## PROJ-424 — Save the current filter set as a named view
PR #1234 (open) https://github.com/acme/webapp/pull/1234 · dev-a

**Verdict:** 2 issues, 1 question

### Issues
1. **Saving a 21st view silently replaces the oldest one instead of showing the limit message** — Confirmed
   - What's wrong: at the 20-view cap the save handler evicts the oldest view; the spec says block the save and explain why.
   - Requirement: Product Spec › Limits: "At 20 saved views, Save is disabled with the message 'You've reached the limit of 20 views.'"
   - Where: https://github.com/acme/webapp/blob/a1b2c3d/app/views/save_view.ts#L41-L58
   - How to check on staging: flag `saved-views` on; with Test Data user "Tier A admin", create 20 views, then try to save a 21st. Expected: Save disabled plus the message. If the bug is real: the save succeeds and the first view disappears from the list.
   - Draft note for the engineer (only after the PM confirms): At the 20-view cap, saving should be blocked with the limit message rather than evicting the oldest view (spec › Limits).
2. **With the flag off, the Filters menu loses its "Reset" item** — Likely
   - What's wrong: the menu was refactored to add "Save as view", and the flag-off branch builds the item list without "Reset".
   - Requirement: Product Spec › Rollout: "With the flag off, nothing about the Filters menu changes."
   - Where: https://github.com/acme/webapp/blob/a1b2c3d/app/filters/menu.tsx#L12-L30
   - How to check on staging: flag `saved-views` off; open any list and its Filters menu. Expected: "Reset" is present as it is today.
   - Draft note for the engineer (only after the PM confirms): The flag-off Filters menu is missing "Reset"; flag-off should match current behavior exactly.

### Questions for the PM
- The PR makes view names unique per user. Open Decisions › Q2 ("unique per user or per workspace?") is still open. Is per-user the call?

### What I checked
- Save, rename, and delete for a single view; the default view is never deletable; "view_saved" event name and properties match Tracking › Events.

## PROJ-427 — Share a view with the workspace
PR #1240 (draft) https://github.com/acme/webapp/pull/1240 · coding agent · in scope: child of the epic

**Verdict:** 1 issue

### Issues
1. **Shared views are visible to guest users** — Needs staging check
   - What's wrong: the shared-views query filters by workspace but not by role; whether guests reach this endpoint depends on routing the diff doesn't show.
   - Requirement: Product Spec › Sharing: "Guests never see shared views."
   - Where: https://github.com/acme/webapp/blob/e4f5a6b/app/views/shared_query.ts#L8-L22
   - How to check on staging: as "Tier B guest" from Test Data, open the Saved views menu in a workspace where an admin has shared a view. Expected: no shared views listed.
   - Draft note for the engineer (only after the PM confirms): Guests can see shared views; the spec says they never should (spec › Sharing).

PROJ-425 PR #1236 — no functional issues; checked: rename, empty-name validation, 60-char limit.
PROJ-426 PR #1237, #1238 — no functional issues; checked: views persist per list, URL deep link restores the view.
PROJ-428 PR #1241 — no functional issues; checked (regressions only): shared filter parser unchanged for existing lists.
PROJ-429 — no PR yet.
PROJ-431 PR #1243 — not in scope (dependency upgrade that moved to review in the same window).
```

## Quick start

1. **Fill in [`references/repo-conventions.md`](references/repo-conventions.md)**: your repo slug
   and local checkout path, branch-name patterns (including the ones coding agents produce), the
   tracker and its status names, query recipes, timezone, what "staging" means for you, and the
   thresholds. Ten minutes, once.
2. Make sure `gh` is installed and authenticated for the repo, your tracker is reachable (an MCP
   server or CLI), and, for Google Doc specs, a Google Docs connector is connected.
3. Invoke it with the spec and a plain-language PR description, e.g.
   *"/pr-vs-spec-review <spec link> the PRs for PROJ-423's children that moved to In Review
   today"* or *"check #1234 and #1240 against <spec link>"*.
4. It reads the spec, shows you the resolved PR list, reviews, and reports. Then work the findings
   in the same session: ask it to dig into one, re-check after a push, or write the report and
   comment drafts to a file.

The full workflow is in [`SKILL.md`](SKILL.md), in six numbered steps. Steps 3 and 4 are the
requirements pass. [`ai-pr-reviewer`](../ai-pr-reviewer/) applies the same two-step method inline,
to one PR and its ticket, and points here for multi-PR audits.

## Configure for your stack

Everything stack-specific is in [`references/repo-conventions.md`](references/repo-conventions.md):

| Setting | Why it matters |
|---|---|
| Repo slug and local checkout path | Every `gh` call and the throwaway-worktree recipe use them. With no local checkout, the skill reads files through the GitHub API instead |
| Branch-name patterns | Finding a ticket's PRs depends on them, and agent-authored PRs often carry the key only in a lowercased branch name |
| Tracker, status names, query recipes | Turns "moved to In Review today" into a real query |
| Timezone | "Today" near midnight otherwise drops or adds a day |
| Staging definition | What "How to check on staging" means: a shared environment, preview deploys, or local, and what it can't test |
| `ASK_ABOVE_PRS` (default 8), `FAN_OUT_ABOVE_PRS` (default 3), `PAGES` (default 3), `OUTPUT_DIR` | When to ask before a big run, when to use subagents, how far back to scan for a ticket's PRs, where the report file goes |

**Google Doc specs.** [`scripts/extract_gdoc_tabs.py`](scripts/extract_gdoc_tabs.py) splits a
saved Docs read (raw API JSON or a connector's tool result) into one markdown file per tab, so a
long multi-tab spec can be read tab by tab. Standard library only; `--help` for details.

## Limitations

- **GitHub only as written.** PR lookup, diffs, and links use `gh`. GitLab or Bitbucket would need
  the step 2 and 3 commands swapped; the method carries over unchanged.
- **Code reading, not running.** It doesn't execute the app. That's why "Needs staging check"
  exists, and why the owner confirms before anything is shared.
- **Only as good as the spec.** Vague requirements produce vague findings. A spec with explicit
  phases, open decisions, test data, and flag behavior gets the sharpest review.
- **The ticket-to-PR scan is bounded.** It searches the most recently updated PRs (`PAGES` x 100).
  A ticket whose PR hasn't been touched in a long time on a busy repo needs the PR number given
  directly, or a bigger `PAGES`.
