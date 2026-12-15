---
name: pr-vs-spec-review
description: >-
  Private functional review of a set of pull requests against a product spec, for the PM who owns
  the spec: does each PR miss a requirement, implement it differently than specified, or introduce a
  user-visible bug or regression? Takes two inputs: the spec (a Google Doc, a tracker epic or
  ticket, a wiki page, or a local file) and a plain-language description of which PRs to read
  ("PRs for PROJ-423's children that moved to In Review today", "#1234 and #1240", "open PRs on
  PROJ-430", "everything merged this week under the epic"). Use whenever the user invokes
  /pr-vs-spec-review, or asks to check PRs against a spec, "does this PR match the spec", "review
  the PRs for this feature", "what did engineering miss", "audit these PRs against the requirements",
  or similar. Read-only toward everyone but the owner: it never comments, reviews, or edits tickets.
argument-hint: <spec link or path> <which PRs, in plain language>
---

# PR vs spec review

The owner of the product spec, usually the PM ("the owner" below), wants to know, **privately**,
whether a set of PRs misses a functional requirement or introduces a bug. The owner confirms
findings personally, usually on staging, before anything reaches engineering. ("Staging" here
means whatever pre-production environment the owner tests in; `repo-conventions.md` names yours.)
This runs in session, on demand; the owner works through the findings with you afterwards.

Input: `$ARGUMENTS`. The first link, ID, or path is the spec; the rest describes which PRs to read.
If either is missing, or you can't tell which part is which, ask before doing anything else.

**Configuration.** Read [`references/repo-conventions.md`](references/repo-conventions.md) first:
it holds the repo slug and local checkout path, branch-name patterns, tracker and status names,
timezone, staging environment, thresholds, and output location. If it still has unfilled
`<placeholders>`, ask the owner for the values this run needs (repo, tracker, timezone at minimum)
and offer to fill the file in.

## Steps at a glance

Steps 3 and 4 together, run on one PR, are "the requirements pass".
[`ai-pr-reviewer`](../ai-pr-reviewer/SKILL.md) applies the same two-step method inline, to a single
PR and its ticket, and links here for multi-PR audits against a spec.

1. **Read the spec** and classify its tabs/sections by role.
2. **Resolve the PR set**: turn the plain-language description into a concrete PR list.
3. **Read each PR**: metadata, diff, discussion, ticket, surrounding code.
4. **Review** (with step 3, "the requirements pass"): requirement gaps and user-visible bugs,
   each rated Confirmed / Likely / Needs staging check.
5. **Report** in the fixed format below.
6. **Hand-off**: work the findings with the owner; on request, write the report to a local file with
   comment drafts the owner can post.

## Hard rules

- **Read-only toward everyone except the owner.** Don't comment on, review, approve, or label any PR;
  don't comment on, edit, or transition tickets; don't post to chat or send email. Anything outward
  happens later, only when the owner explicitly asks for that specific action, and the owner posts it
  (step 6). Why: findings are hypotheses until the owner confirms them, and an unconfirmed "bug" posted
  on an engineer's PR costs trust that a private false positive doesn't.
- **Leave the owner's checkout exactly as it was.** The owner may have uncommitted work, a branch they're
  testing, or a running dev server in that checkout. Read PR code through a throwaway worktree
  (step 3). Precisely:
  - **Safe to run in the owner's checkout**, because none of them touch HEAD, the current branch, the
    index, the working files, the stash, or the `origin/*` remote-tracking branches:
    - `git fetch origin +pull/<N>/head:refs/pr-spec-review/pr-<N>`. It adds objects and one ref
      in a private namespace. A fetch with an explicit refspec only updates that ref.
    - `git worktree add --detach <scratchpad path> ...` with hooks disabled. It creates a new
      directory outside the checkout and registers it under `.git/worktrees`. Without disabling
      hooks, the repo's `post-checkout` hook would run, and some repos install dependencies there.
    - `git worktree remove` and `git update-ref -d` on those same paths and refs, and
      `git worktree prune` (the cleanup).
    - Read-only commands: `log`, `show`, `diff`, `grep`, `ls-tree`, `rev-parse`.
  - **Never run there:** `checkout`, `switch`, `restore`, `reset`, `stash`, `pull`, `merge`,
    `rebase`, `commit`, `clean`, `branch -D`. Also no bare `git fetch` or `fetch --prune`: they move
    remote-tracking branches and change what the owner's `git status` reports.
- **Functional review only.** Other reviewers cover code quality. Don't report style, naming,
  structure, test coverage, refactors, performance (unless a user would notice it), or security.
  Report only (a) a ticket or spec requirement that's missing or implemented differently, and
  (b) bugs: behavior a user or downstream system would experience as wrong, including regressions to
  existing behavior. Why: the owner's time goes to confirming findings, and every non-functional item
  dilutes the list.

## 1. Read the spec

Read it once, before resolving PRs. It tells you what "related" means in step 2.

- **Google Doc**: read it with your Google Docs connector. Multi-tab specs are often too big for one
  tool result and get saved to a file. Split that file into one markdown file per tab and read the
  tabs from there:
  ```bash
  python3 <this skill's dir>/scripts/extract_gdoc_tabs.py <saved_result.json> <scratchpad>/spec
  ```
  It prints `<file>\t<tab path>` per tab (child tabs flattened, duplicate titles disambiguated) and
  exits nonzero with a message if the input isn't a Docs document. `--help` for details.
- **Tracker epic or ticket**: read the description and comments. A document linked from the epic is
  usually the real spec; read that too.
- **Wiki page, local file, pasted text**: read it directly.
- If the spec can't be read, stop and tell the owner. Don't review against tickets alone unless the owner
  says to: tickets carry scope, not the full intended behavior.

Then sort the spec's tabs or sections by role. Names vary per doc. If anything was ambiguous, tell
the owner in one line how you classified it.

| Role | Typical names | How to use |
|---|---|---|
| Product behavior | Product Spec, Requirements, Use Cases | Primary source of truth for intended behavior |
| Phasing | Build Plan, Milestones, Phases, Pieces | Judge each PR against its own phase. **Don't flag what a later phase owns** or what the spec marks out of scope |
| Sub-specs | Tracking/Analytics, edge-case tabs | Use when the PR touches that area. A tracking tab is authoritative for event names and properties |
| Open decisions | Open Decisions, Open Questions, TBD | Never flag a PR for not matching these. If the PR *makes* a call on one, raise it as a question |
| Test data | Test Data, Examples, Test Cases | Use for the staging-check steps |
| Feature flag | wherever the spec names one | New behavior behind the flag; **flag-off must behave exactly as before** |
| Ignore | Scratch notes, comment dumps, personal notes tabs | Skip |
| Tech spec | Tech Spec, Eng Design | Not a source of requirements (it's engineering's plan for meeting them). Use only to orient in the code |

Why the table matters: most false positives in this kind of review come from judging a PR against
the wrong standard. Flagging a phase-1 PR for missing phase-3 behavior, or for not following an
idea that is still an open question, turns the review into noise.

## 2. Resolve the PR set

Translate the owner's description into PR numbers in `<repo>` (from `references/repo-conventions.md`).

- **PR numbers or URLs**: use as given.
- **Ticket keys, an epic, or a status-shaped description** ("tickets that moved to In Review since
  yesterday", "children of PROJ-423 in review"): query the tracker with the recipe in
  `references/repo-conventions.md`. Page through all results. Interpret "today" and "yesterday" in
  the configured timezone.
- **Ticket to PRs**: use the tracker's PR links if your tracker exposes them reliably. Otherwise scan
  recent PRs for the key in the branch name, title, or body:
  ```bash
  REPO=<org>/<repo>; KEY=PROJ-423; PAGES=3   # PAGES from repo-conventions.md
  for p in $(seq 1 "$PAGES"); do
    gh api "repos/$REPO/pulls?state=all&sort=updated&direction=desc&per_page=100&page=$p" \
      --jq ".[] | select((.head.ref + \" \" + .title + \" \" + (.body // \"\")) | test(\"(?i)$KEY([^0-9]|\$)\")) | {number, title, state, draft, merged_at, head: .head.ref, sha: .head.sha, user: .user.login, html_url}"
  done
  ```
  Why a bounded scan rather than search: GitHub search doesn't index branch names, and
  agent-authored PRs often carry the key only there (e.g. `agent/proj-423-fix-copy`, which is why
  the match is case-insensitive). Never `--paginate` the PR list on a large repo; it pulls the whole
  history. The `([^0-9]|$)` guard stops `PROJ-42` from matching `PROJ-423`. Ignore PRs closed without
  merging. A ticket can have several PRs (one per service, or a follow-up fix); review each.
- **Author, date range, or path** ("Riley's open PRs", "merged this week touching the billing
  service"): `gh pr list --repo <repo> --search "..."` with search qualifiers (`author:`,
  `merged:>=`, `is:open`), then filter by changed files if needed.

**Relatedness.** When the description implies "the PRs for this project" but the set came from a
broad query (e.g. everything that moved to a review status), decide per ticket whether it belongs
to the spec's project. If the parent epic matches, it's related. Otherwise judge from the ticket and
the PR's changed files against what the spec describes. Also count a PR as related if it materially
changes code the feature depends on, even when its ticket is about something else; review that one
for regressions only. List the unrelated ones with a short reason rather than silently dropping
them.

**Show the resolved list, then go or ask.** Show a compact table (ticket, PR, title, state/draft,
related?). Then:
- **Proceed without waiting** when the description was unambiguous and the related set has at most
  `ASK_ABOVE_PRS` PRs (default 8).
- **Ask first** when it is larger, or when you had to guess what the description meant. Give the
  count, which PRs you'd drop as unrelated, and a rough size (total changed lines). The owner may want
  to narrow the set. Why ask: a big set can take a long time and many subagents, and a
  misread description wastes all of it.

## 3. Read each PR

For each PR `N` in `<repo>`:

- Metadata and files: `gh api repos/<repo>/pulls/N`, `gh api --paginate repos/<repo>/pulls/N/files`.
- Diff: `gh pr diff N --repo <repo>`.
- Existing discussion: `gh api --paginate repos/<repo>/pulls/N/comments` and
  `gh api --paginate repos/<repo>/issues/N/comments`. Don't re-report what a reviewer already raised
  unless it's still unresolved in the latest code; say so if you do.
- The ticket: description, acceptance criteria, comments. **The ticket defines the PR's scope; the
  spec defines intended behavior within that scope.** If the two contradict, that's a question for
  the owner, not a bug in the PR.
- Surrounding code at the PR head, through a throwaway worktree in your scratchpad (see the hard
  rules for why each command is safe in the owner's checkout; `<scratchpad>` is your session's
  temporary directory, never a path inside the checkout):
  ```bash
  REPO_DIR=<local checkout>; N=1234
  REF=refs/pr-spec-review/pr-$N; WT=<scratchpad>/worktrees/pr-$N
  git -C "$REPO_DIR" fetch -q origin "+pull/$N/head:$REF"
  git -C "$REPO_DIR" -c core.hooksPath=/dev/null worktree add -q --detach "$WT" "$REF"
  # ... read / grep under $WT ...
  git -C "$REPO_DIR" worktree remove --force "$WT"
  git -C "$REPO_DIR" update-ref -d "$REF"
  ```
  The `+` lets a re-check succeed after the author force-pushes. Always clean up, even if the
  review fails; if a run died midway, `git -C "$REPO_DIR" worktree prune` clears stale entries. With
  no local checkout, read files at the head SHA with
  `gh api "repos/<repo>/contents/<path>?ref=<sha>"`, or make a blobless clone into the scratchpad.
  If the repo keeps per-service rules or agent guidance files (see `repo-conventions.md`), skim the
  relevant one for orientation.
- Draft PRs still get reviewed; say it's a draft.

**More than `FAN_OUT_ABOVE_PRS` PRs (default 3):** review them in parallel subagents, one per PR,
or one per ticket when its PRs are tightly coupled. Give each subagent:
- the spec tab file paths and your role verdict for each tab;
- the ticket key and PR number(s);
- the hard rules, and steps 3 and 4 of this skill, verbatim enough to follow;
- an instruction to return findings in the step 5 block format.

Before presenting, open the cited lines for every **Confirmed** finding yourself, and downgrade or
drop anything that doesn't hold up. Why: a subagent that only sees one PR over-reads its diff, and
the owner should never be the first to discover that a Confirmed finding was wrong.

## 4. Review

For the behavior the PR is responsible for (its ticket, plus its phase of the spec), check:

- Every acceptance criterion in the ticket, and the spec behavior for the use cases it covers.
  Is each one implemented? Does it behave as specified?
- Bugs: wrong logic, edge cases the spec explicitly calls out, wrong data shown, broken hand-offs
  into downstream flows, wrong analytics event names or properties.
- Feature flag: new behavior gated as the spec says, and the flag-off path unchanged. Any flag-off
  change is a regression, however small.
- Regressions in shared code paths that other surfaces use.

Rate each finding:
- **Confirmed**: the code clearly does the wrong thing, and you can point to the lines.
- **Likely**: strong evidence, but it depends on data or runtime behavior you can't see.
- **Needs staging check**: plausible, but the code alone can't settle it. The owner will test it.

Every finding gets a drafted staging check: what to set up, the exact input (prefer the spec's test
data), and what the owner would see if the bug is real versus if it isn't. Leave out weak hunches.
Don't pad the list; a clean PR is a useful result.

## 5. Report

Write for a technical PM: lead with user-visible behavior, and include implementation detail only
where it's needed to locate or judge the issue.

Start with a one-line summary, e.g. `5 PRs · 2 with findings · 2 clean · 1 unrelated`. Then, for
each PR **with findings**:

```
## <TICKET-KEY> — <ticket summary>
PR #<N> (<open | draft | merged>) <PR URL> · <author> · <why it's in scope, if judged rather than given>

**Verdict:** <N issue(s), M question(s)>

### Issues
1. **<one-line headline in product terms>** — <Confirmed | Likely | Needs staging check>
   - What's wrong: <behavior vs. what the ticket or spec requires>
   - Requirement: <ticket AC, or spec tab › section, with a short quote>
   - Where: <https://github.com/<repo>/blob/<head sha>/<path>#L<x>-L<y>>
   - How to check on staging: <flag on/off, setup, exact input, expected vs. what you'd see if the bug is real>
   - Draft note for the engineer (only after the PM confirms): <1–2 sentences>

### Questions for the PM
- <spec/ticket conflicts, open-decision calls the PR made, ambiguities>

### What I checked
- <short list of requirements verified as correct>
```

Then one line each for:
- clean PRs: `<KEY> PR #<N> — no functional issues; checked: …`
- related tickets with no PR yet
- unrelated items: `<KEY> PR #<N> — not in scope (<reason>)`

Link to the head SHA, not the branch, so the line numbers still point at the right code after the
next push.

## 6. Hand-off

Stay in session and work the findings with the owner: dig deeper on one, re-check after a new push
(focus on what changed and whether earlier findings were fixed), or tighten the staging-check steps.

When the report is long, or the owner asks for it, write it to a local markdown file at
`<OUTPUT_DIR>/pr-vs-spec-<spec-slug>-<YYYY-MM-DD>.md` (see `repo-conventions.md`; default the
current directory). Put the full step 5 report first, then a **Comment drafts** section:

```
## Comment drafts (not posted)

### PR #<N> — <finding headline>  [status: confirmed by PM | unconfirmed]
<a ready-to-paste PR or ticket comment: the behavior, the requirement it misses with a link to the
spec section, the test steps that show it, and what "fixed" looks like. Neutral tone, no blame.>
```

Write drafts only for findings the owner has confirmed, or mark them `unconfirmed` if the owner asks for
drafts before testing. Don't post them: the owner does, under their own name, after testing. Update
the same file on re-checks rather than creating a new one, and note what changed since the last
run at the top.

If the owner asks you to post or file something yourself, treat it as a new, specific request: show the
exact text and target, and wait for a yes.
