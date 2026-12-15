# Optional: running the digest on a schedule

The digest works fine on demand. If you want it to run unattended every month and publish
itself, here's a pattern that's been battle-tested. It's optional, so wire up only the parts
you need.

The shape:

```
scheduled agent (cron)
  └─ generates cycles/<YYYY-MM>.md, pushes, a PR opens
       └─ CI workflow auto-merges report-only PRs
            └─ same CI run posts the digest to Slack
```

You need a git repo to hold the reports (`cycles/`, which doubles as the prior-reports
directory the skill reads for trends), a hosted agent runner that can run on a cron with
your tracker (and optionally warehouse) connectors attached, and CI on that repo.

## 1. Schedule guard (run on the first weekday only)

Cron can't say "first weekday of the month", so fire on the 1st, 2nd, and 3rd and have the
agent gate itself:

```
cron: 0 <hour> 1-3 * *
```

At the top of the agent's prompt: compute the first Mon–Fri of the current month **in your
timezone**; if today isn't it, print `Skipping: not first weekday of month.` and exit
without querying, writing, or pushing anything.

Why this shape:
- If the 1st is a Saturday, the first weekday is the 3rd, so days 1–3 always cover it. A
  plain "1st of the month" schedule would publish on weekends; a weekdays-only schedule
  would skip months that start on a weekend.
- The guard makes the three firings idempotent: exactly one of them does work.
- Many schedulers run cron in UTC. Pick an hour that lands in your morning and where the
  UTC date and your local date agree (e.g. 14:00 UTC is mid-morning in New York and
  mid-afternoon in Berlin), and compute the guard and the reporting window in your local
  timezone, or a run near midnight will report on the wrong month.
- If your scheduler has its own "skip weekends" option, leave it off. The guard handles it,
  and two layers of weekday logic will eventually disagree.

## 2. Let the agent generate + commit, let CI publish

Have the scheduled agent:
1. Run the digest (the steps in `SKILL.md`) and write `cycles/<cycle_label>.md`.
2. `git add cycles/<cycle_label>.md && git commit -m "Cycle report: <cycle_label>" && git push`.

Its job ends at the push. Then a CI workflow does the merge and the notification. Three
reasons for this split:

- **Hosted agent runners usually can't push to your default branch.** A common sandbox
  behavior is to redirect the agent's push to a generated branch under a fixed prefix and
  open a PR from it. That prefix is `<agent-branch-prefix>` in the workflow below. So the
  agent shouldn't try to pick a branch or merge anything; CI picks up the PR. Without the
  auto-merge, every month's report would sit in an open PR until someone clicked merge.
- **Don't post to Slack from the agent.** Many sandboxed runners block outbound traffic to
  arbitrary hosts (e.g. the webhook host returns 403 "host not in allowlist"). Firing the
  webhook from CI, which has open egress, sidesteps that entirely.
- **A report-only PR is trivially safe to auto-merge.** Gate the auto-merge on "this PR
  touches nothing but `cycles/YYYY-MM.md`", so a malformed or scope-creeping change never
  merges itself.

## 3. CI workflow (GitHub Actions example)

Copy `references/post-to-slack.py` into your reports repo at `.github/scripts/post-to-slack.py`,
then add this as `.github/workflows/cycle-pipeline.yml`:

```yaml
name: Cycle pipeline (auto-merge + Slack notify)

# Combined workflow: GITHUB_TOKEN-authored pushes don't trigger downstream
# workflows, so doing merge + Slack in the same run sidesteps that.

on:
  pull_request:
    types: [opened, synchronize, reopened]
  workflow_dispatch:
    inputs:
      cycle:
        description: 'Cycle to notify about (YYYY-MM), for ad-hoc fires.'
        required: true
        type: string

permissions:
  contents: write
  pull-requests: write

jobs:
  pr-merge-and-notify:
    if: github.event_name == 'pull_request' && startsWith(github.head_ref, '<agent-branch-prefix>/')
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Verify PR only touches cycles/YYYY-MM.md
        id: verify
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: |
          set -euo pipefail
          FILES=$(gh pr view ${{ github.event.pull_request.number }} \
                    --json files --jq '.files[].path')
          if [ -z "$FILES" ] || echo "$FILES" | grep -vE '^cycles/[0-9]{4}-[0-9]{2}\.md$' | grep -q .; then
            echo "::warning::PR touches files outside cycles/YYYY-MM.md; not auto-merging."
            echo "safe=false" >> "$GITHUB_OUTPUT"
          else
            CYCLE_FILE=$(echo "$FILES" | head -1)
            echo "safe=true" >> "$GITHUB_OUTPUT"
            echo "report_file=$CYCLE_FILE" >> "$GITHUB_OUTPUT"
            echo "cycle_label=$(basename "$CYCLE_FILE" .md)" >> "$GITHUB_OUTPUT"
          fi

      - name: Merge PR
        if: steps.verify.outputs.safe == 'true'
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: gh pr merge ${{ github.event.pull_request.number }} --merge --delete-branch

      - name: Re-checkout main (now includes merged cycle file)
        if: steps.verify.outputs.safe == 'true'
        uses: actions/checkout@v4
        with:
          ref: main

      - name: Post to Slack
        if: steps.verify.outputs.safe == 'true'
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}
          REPORT: ${{ steps.verify.outputs.report_file }}
          CYCLE: ${{ steps.verify.outputs.cycle_label }}
          TICKET_BASE_URL: ${{ vars.TICKET_BASE_URL }}
          TICKET_PREFIX: ${{ vars.TICKET_PREFIX }}
        run: python3 .github/scripts/post-to-slack.py

  manual-notify:
    if: github.event_name == 'workflow_dispatch'
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          ref: main
      - name: Post to Slack
        env:
          SLACK_WEBHOOK_URL: ${{ secrets.SLACK_WEBHOOK_URL }}
          REPORT: cycles/${{ inputs.cycle }}.md
          CYCLE: ${{ inputs.cycle }}
          TICKET_BASE_URL: ${{ vars.TICKET_BASE_URL }}
          TICKET_PREFIX: ${{ vars.TICKET_PREFIX }}
        run: python3 .github/scripts/post-to-slack.py
```

The `manual-notify` job re-posts any existing cycle to Slack (Actions tab → Run workflow),
which is handy if the first post failed or you've edited a report by hand.

## 4. Credentials: secrets, never the prompt

| Who needs it | What | Where it lives |
|---|---|---|
| Agent | Tracker access (read-only is enough) | The runner's connector/integration settings |
| Agent | Warehouse access, if you use step 5 (read-only) | Same |
| Agent | Push access to the reports repo | The runner's repo integration, or a token scoped to that one repo, stored as a runner secret |
| Agent | Shell (for git) and file read/write tools | The runner's tool permissions |
| CI | `SLACK_WEBHOOK_URL` | Repo secret |
| CI | `TICKET_BASE_URL`, `TICKET_PREFIX` | Repo variables (not secret) |

Store every credential as a secret in the runner or CI. Never paste a webhook URL or token
into the agent's prompt, even as a stopgap: anyone who can view the scheduled job can read
its prompt, and prompts get copied into docs and chat. In this design the agent never needs
the Slack webhook at all, because CI does the posting.

## 5. Dry run before you enable the schedule

Trigger the job manually once before turning on the cron, with three temporary changes:

1. **Disable the schedule guard** in the prompt, so it runs regardless of today's date.
2. **Narrow the window to the last ~7 days** in the prompt, so the run is fast and the test
   report is small enough to check by eye.
3. **Point `SLACK_WEBHOOK_URL` at a test channel**, not the real one, so the people who
   follow the digest don't get a partial test report.

This exercises every hop in one go: the tracker query returns tickets, the warehouse lookup
resolves at least some names (or the 5c fallback renders cleanly), the push opens a PR from
the expected branch prefix, CI's scope check passes and merges, and Slack accepts the
payload. Then restore the guard, the monthly window, and the real channel's webhook.

Afterwards, delete the dry-run report from `cycles/` (or overwrite it with a real full-month
run). Otherwise the next real run reads that partial, 7-day report as a prior cycle, and the
"heating up" comparison is skewed against it.

After the first real scheduled run, check that the report merged, the Slack post landed,
and the "Full report" link opens. Once two or three cycles are on record, revisit theme
granularity, the recurrence heuristic, and the fuzzy-match thresholds against the real
"Unresolved customer references" list.

## 6. The Slack poster

`references/post-to-slack.py` reads the merged report markdown and posts a trimmed digest
(headline stats, themes, trends) to a Slack incoming webhook, with a link to the full report
on GitHub. It leaves out the customer-exposure table and the ticket detail: account values
stay in the report, and the channel gets something short enough to read. Configure it with
env vars: `SLACK_WEBHOOK_URL`, `REPORT`, `CYCLE`, `GITHUB_REPOSITORY` (auto-set by Actions),
and optionally `TICKET_BASE_URL` / `TICKET_PREFIX`. It uses only the Python standard library.

### The auto-unfurl trick

If your tracker has a Slack integration, posting raw `<PREFIX>-NNN` ticket keys triggers a
dozen auto-unfurls per message and buries the digest. The poster defends against this two
ways: (1) it strips the `**Tickets:** ...` bullet lines from the themes section entirely,
and (2) for any ticket key left in prose, it inserts a zero-width non-joiner (U+200C)
between the prefix and the number. It's invisible to humans, but it breaks the tracker bot's
regex so the key doesn't unfurl. The clickable link still resolves because the ZWNJ is only
in the visible label, not the URL.
