# feature-request-digest

**Turn a pile of feature-request tickets into product intelligence: what's new,
what's heating up, which customers are asking, and how much account value sits behind each ask.**

## Why this exists

Feature requests accumulate in a tracker faster than anyone can read them, and the backlog
view tells you nothing about momentum. By the time a theme is obvious, you've been losing
deals to it for too long. The questions that actually matter aren't answerable by staring at a ticket list: *what's gaining steam
this month? which asks come from your biggest accounts? is this a new pattern or the same
one we keep deferring?*

This skill does the synthesis a PM would do by hand if they had the time:

- **Classifies activity, not just existence.** New tickets, newly-commented old tickets, and
  field-only "stale" updates are treated differently. e.g. a three-month-old ticket that just
  got five new customer comments is a signal, not noise.
- **Pulls the customers out of the prose.** It extracts the accounts named in descriptions
  and comments, then (optionally) fuzzy-matches them to your data warehouse at every level
  of the account hierarchy and rolls value up to the top-level parent. So "five customers
  want this" becomes "five customers worth $1.2M want this." You choose the value metric
  (trailing revenue, margin, ARR) and the report labels it as exactly that.
- **Clusters into themes and ranks them.** 3–7 themes, sorted by ticket count, each with the
  underlying need and the customers behind it.
- **Tracks momentum across cycles.** By reading prior reports it labels each theme NEW or
  RECURRING, and flags what's *heating up* and what's *faded* (the trend line, not just the
  snapshot).

Run it on demand for any window, or wire it to a schedule so a digest lands in Slack the
first weekday of every month (see [`references/automation.md`](references/automation.md)).

## What you get

A markdown report, `cycles/<YYYY-MM>.md`. An excerpt (synthetic data):

```markdown
## Headline stats
- Tickets created: 14
- Tickets updated (new comments): 6
- Stale-only updates: 9
- Total new comments added: 23
- Unique customers referenced: 5

## Customer exposure (trailing-365-day revenue)
| Customer | Matched account | Value |
|---|---|---|
| Acme West | Acme Co | $410,000 |
| Beta Co | Beta Co | $95,000 |
| Delta Group | Delta Co | $38,000 |
| Epsilon Co | Epsilon Co | $22,000 |

**Unresolved customer references:** Gamma
**Total exposure this cycle:** $565,000

## Themes this cycle

### SSO / SAML support [5 tickets] — RECURRING (cf. 2026-03, 2026-02)
- **Need:** IT admins want sign-in enforced through their identity provider.
- **Tickets:** PROJ-101, PROJ-114, PROJ-120, PROJ-131, PROJ-137
- **Customers:** Acme West, Delta Group, Epsilon Co
- **Comments added this cycle:** 9
- **Notes:** Third straight cycle. Two of the five tickets are older asks that picked up
  new comments, so this is demand building, not new noise.

## Trends
- **Recurring:** SSO / SAML support (also in 2026-03, 2026-02)
- **Heating up:** Bulk CSV export — 4 tickets this cycle vs 1 last cycle
- **Faded:** Offline mode, last seen 2026-02
```

The full report also lists every remaining theme and a ticket-detail section (new, newly
commented, and stale-only tickets). With automation on, a trimmed version (stats, themes,
trends, and a link to the full report) posts to Slack; ticket keys in it are defused so your
tracker's Slack bot doesn't unfurl a dozen of them.

## Configure for your stack

The configuration lives in the "Configure your sources" section of [`SKILL.md`](SKILL.md):

- **Tracker project** (`<PROJECT_KEY>`). Tracker-agnostic: Jira JQL is the worked example;
  Linear or GitHub Issues work with the equivalent query.
- **(Optional) Warehouse and value metric.** Map the example tables (`analytics.dim_customers`,
  `analytics.fact_orders`) and hierarchy columns to your schema, then set `<VALUE_LABEL>` and
  `<value_expression>` to the metric you want. Skip the warehouse and the report lists the
  customers referenced without figures; themes, trends, and detail are unaffected.
- **Reports directory.** Where `YYYY-MM.md` reports are written and read back for trends.
- **(Optional) Automation.** Cron, CI auto-merge, Slack webhook, and ticket-link settings:
  see [`references/automation.md`](references/automation.md).

## Quick start

1. Fill in the tracker project (and, if you want values, the warehouse mapping and metric).
2. Invoke the skill for a window, e.g. *"feature request digest for last month"*. It
   defaults to the prior calendar month.
3. It classifies, extracts customers, looks up values, clusters, compares against prior
   cycles, and writes `cycles/<YYYY-MM>.md`. The first run notes "First cycle on record";
   trends appear from the second run on.

The full method is in [`SKILL.md`](SKILL.md); the optional cron + CI + Slack automation
(including a neat trick to stop the tracker bot from unfurling a dozen tickets per Slack
post) is in [`references/automation.md`](references/automation.md), with the poster script
at [`references/post-to-slack.py`](references/post-to-slack.py).
