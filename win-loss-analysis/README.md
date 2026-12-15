# win-loss-analysis

**A quarterly win/loss report that gets past the loss-reason picklist to the actual *why*,
and ties every win to whether the customer actually adopted the product.**

## Why this exists

Most win/loss reviews are a bar chart of the CRM loss-reason field. That field is the least
trustworthy signal in the whole dataset: it's a single-select a rep clicked on the way out
the door, and it systematically hides the real story. "No budget" is sometimes true and
sometimes a polite way of saying we never conveyed value. "Too small" is sometimes a
solo founder and sometimes a ten-person team we failed to show up for.

This skill encodes a more honest method:

- **Surface reason vs. underlying reason.** Every loss is read across the free-text fields,
  the notes, and live company research (funding stage, headcount, public/private) to
  separate what the rep wrote from what actually drove the decision.
- **Three lenses, not one bucket.** Losses sort into *product gaps* (build this), *positioning/GTM
  gaps* (say it better, price it better), and *external* (genuinely out of our control),
  because those three demand completely different responses.
- **Overlap quantified.** Within each product area it asks: are these five losses the *same*
  gap or five *different* gaps? That's the difference between "build one thing, win five
  deals" and "build five things to win five deals."
- **Wins measured by adoption, not signatures.** It rolls won logos forward into real
  product-usage data (who's active, who's purchasing, who signed and then ghosted) so a
  "win" that never adopted doesn't get to hide.
- **Clean data before analysis.** A preflight flags deals in the wrong segment or region,
  test accounts, duplicate opps, and lost upsells that look like churn. You confirm the
  fixes, and they go in one overrides file.
- **One definition of "which deals count".** Every query takes each opp's classification
  from a single shared file, so an exclusion or a reclassification moves the deal in the
  counts, the cohorts, the loss text and the spreadsheet at once. A small render script
  inlines that file and refuses to emit SQL with an unfilled parameter.
- **The reason beneath the stated reason.** Optionally, it reads each churned customer's
  running account-notes doc. The CRM records the last-mile trigger; the notes often show
  the cause months earlier (a stakeholder change, a missing feature).
- **Retention measured by value, not just seats.** Alongside ARR, it measures how much
  trailing-12-month usage value renewing customers kept, and ranks churn by what it cost.

The report splits into **Acquisition** (new logos) and **Retention** (renewals), uses ARR
as its business metric, and outputs a polished markdown report plus a two-sheet
raw-data spreadsheet.

## What it produces

A markdown report (matching [`template.md`](template.md)) with win rates and ARR for
Acquisition and Retention, a product-adoption rollup for won logos, a subscription-tier and
ARR breakdown (including add-on attach uplift), TTM usage retention for renewals, onboarding
signals from account notes, a deeply-analyzed loss-themes section, a new-logo
vertical-analysis appendix, and a linked XLSX of the underlying opportunities.

## What's in the folder

| Path | What it is |
|---|---|
| [`SKILL.md`](SKILL.md) | The step-by-step the agent follows, plus the "Configure for your stack" section |
| [`template.md`](template.md) | The report skeleton, with `{{placeholders}}` |
| [`queries/_segment.sql`](queries/_segment.sql) | The one place an opp's segment is decided (in scope, out of scope, excluded) |
| [`queries/_overrides.example.sql`](queries/_overrides.example.sql) | Format for the per-quarter file of confirmed exclusions and reclassifications |
| `queries/00`–`11` | Preflight, counts, cohorts, usage, subscriptions, loss text, spreadsheet, out-of-scope listing |
| [`scripts/render_sql.py`](scripts/render_sql.py) | Inlines the shared classification into a query and fills its parameters; fails on an unfilled one |
| [`scripts/extract_notes.py`](scripts/extract_notes.py) | Cuts a long account-notes doc down to the notes above the transcripts |

## How to use

1. **Configure for your stack.** The bundled SQL uses generic table/column placeholders
   (`analytics.crm_opportunities`, `crm_accounts`, `fact_orders`, `dim_customers`, etc.).
   Map them to your warehouse, set your record-type labels and home market, and adjust the
   preflight keyword lists: see the "Configure for your stack" section of
   [`SKILL.md`](SKILL.md). Three things are optional and the report degrades gracefully
   without them: a product-usage fact (adoption and TTM usage retention), a doc-store
   connector (account notes), and market segmentation (off by default; one segment, `All`).
2. Invoke the skill (e.g. "generate the quarterly win/loss report"). It defaults to the
   prior complete quarter.
3. It runs the data-quality preflight and waits for you to confirm fixes, then pulls counts
   and loss text, researches the new logos, reads account notes, clusters the losses, and
   assembles the report + spreadsheet.

To try the query renderer on its own:

```
python3 scripts/render_sql.py queries/01_close_counts.sql \
    quarter_start=2026-01-01 quarter_end=2026-04-01 home_country=US segment_overrides=
```

## Limitations

- The SQL is written in Snowflake dialect and has not been run against any other engine.
  The preflight's regular expressions in particular assume whole-string matching.
- The keyword checks in the preflight are suggestions for a human, tuned for English-language
  account names and a US home market. Expect false positives; nothing is auto-applied.
- Company research uses web search, so funding and headcount figures are approximate.
- CRM data keeps changing after a quarter closes, so a rerun months later will not
  reproduce an earlier report exactly.

> Built for a Snowflake warehouse with CRM data landed in it, but written to be repointed
> at any SQL warehouse and CRM.
