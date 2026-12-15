---
name: win-loss-analysis
description: Generate a quarterly win/loss report for the prior complete quarter. Runs a data-quality preflight, then pulls CRM opportunity counts and ARR (split into Acquisition and Retention), product-usage activity from won logos, subscription-tier and ARR breakdowns, trailing-12-month usage retention for renewals, loss-text clustering from a data warehouse, and (optionally) per-customer account-notes docs that reveal the reason beneath the stated loss reason. Use when the user says "win/loss report", "quarterly win loss", or invokes /win-loss-analysis.
---

# Quarterly Win/Loss Report

This skill assembles a quarterly win/loss report for a B2B SaaS business. The output is
markdown matching `template.md`, plus a raw-data spreadsheet. It is built for a CRM
(opportunities + accounts) landed in a data warehouse, with optional product-usage and
subscription facts for measuring how won logos actually adopt the product.

The report has two top-level sections: **Acquisition** (new logos) and **Retention**
(renewals). ARR (`opportunity.amount`) is the single revenue metric throughout.

Two ideas hold the numbers together:

- **One classification.** Whether an opp is in scope, out of scope or excluded, and which
  segment it belongs to, is decided in one file that every query inlines. The counts, cohorts,
  loss text and spreadsheet cannot disagree about which deals are in.
- **The user decides what moves.** A preflight surfaces suspect records, the user rules on
  them, and the rulings live in one overrides file. There is exactly one automatic move: an
  opp whose account country is not `home_country` leaves the counts as out of scope. The
  preflight lists every such opp before anything is counted, and the report names them.

## How to invoke

The user will typically say one of:
- "generate the quarterly win/loss report"
- "win/loss report for Q1 2026"
- `/win-loss-analysis`

If no quarter is specified, default to the **prior complete quarter** based on today's date.

## Configure for your stack

The SQL in `queries/` uses generic table and column names. Before the first run, fill in
`references/stack-mapping.md` and repoint the queries to match. It covers, once:

1. **Connection, tables and columns**, including which SQL functions are Snowflake-specific.
2. **Record types**: the labels for new-business and renewal opps (`'New Logo'`, `'Renewal'`).
3. **Scope and segments**: `home_country`, and your segment rules if you segment.
4. **Preflight keywords**: the country and segment-name lists in `00`.
5. **BI link templates** (optional).

Two more fill-ins live with the steps that use them: the ICP mapping
(`references/company-research.md`, step 4.5) and the account-notes conventions
(`references/account-notes.md`, step 4.6).

If `references/stack-mapping.md` still has unfilled `<placeholders>`, fill it in with the
user before running anything.

**The one mapping that fails silently is the org id.** `a.org_id` must be the account's
**own** product org, not a parent or ultimate-parent id. Joining on the parent pulls in every
sibling account's usage, and because the two ids are equal for standalone accounts, most rows
still look right. The full explanation is in `references/stack-mapping.md`.

## Inputs to determine first

Set these once and reuse them. The names are the `{{placeholders}}` the SQL files use.

| Input | Value |
|---|---|
| `quarter_label` | The prior complete quarter, e.g. `Q1 2026`. Used in the report title and file names. |
| `quarter_start` | First day of the quarter, inclusive, e.g. `2026-01-01`. |
| `quarter_end` | First day of the NEXT quarter, exclusive, e.g. `2026-04-01`. |
| `usage_window_start` | First day of the quarter BEFORE the report quarter, e.g. `2025-10-01` for Q1 2026. Lower bound for product usage (see step 2). |
| `report_date` | Today, `YYYY-MM-DD`. Exclusive upper bound of the usage window, and the report's assembled date. |
| `home_country` | Code of the market you report on, e.g. `US`, written exactly as your CRM stores it. Opps on accounts elsewhere are out of scope (see "Buckets and segments"). |
| `segment` | `All`, unless you segment your market. |
| `segment_overrides` | `@<path>` to this quarter's step-0 decisions file. Empty until step 0 is settled. |

**Working directory.** Pick a per-quarter folder **outside the skill directory** (for
example `~/win-loss/2026-Q1/`). Two working files go there: `overrides.sql` (step 0) and
`research.md` (steps 4.5 and 4.6). Both hold real opp ids and customer names. If the skill
lives in a git repository, keeping them outside it is what stops them being committed. If you
must keep them inside a repository, add them to its `.gitignore` first.

## Rendering a query

Never paste a `.sql` file into the warehouse as is, and don't fill the placeholders by hand.
Render it from the skill directory, then run the printed SQL:

```
python3 scripts/render_sql.py queries/<file>.sql \
    quarter_start=2026-01-01 quarter_end=2026-04-01 home_country=US segment=All \
    usage_window_start=2025-10-01 report_date=2026-04-10 \
    segment_overrides=@<working dir>/overrides.sql
```

Pass the same full set of inputs to every query. A query ignores the ones it doesn't use.
The script inlines the shared classification (`queries/_segment.sql`) wherever a query says
`{{opp_segment}}`, fills the other placeholders (`key=@path` reads a value from a file), and
exits with an error, printing no SQL, if any is left unfilled. A query with a forgotten date
bound should fail on your machine, not return a plausible wrong number from the warehouse.

**Why one classification file and one overrides file.** A won opp that changes segment has
to move in the counts, in the usage and subscription cohorts, in the loss text and in the
spreadsheet. An override applied to the count query but not the cohort query produces a
report whose halves disagree, and nobody notices until a reader adds up the rows. With one
file there is nothing to forget. For the same reason `segment_overrides` has no default:
before step 0 is settled, pass it empty (`segment_overrides=`), and after that pass the file
to every query. The script refuses to render a query without it.

## Buckets and segments

Two dimensions classify every opp.

**Bucket** comes from the record type:

| Bucket | Record type |
|---|---|
| Acquisition | `record_type = 'New Logo'` |
| Retention | `record_type = 'Renewal'` |

**Segment** comes from `queries/_segment.sql`:

| Segment | Meaning | In the report |
|---|---|---|
| `All` (or your own segment names) | In scope | Everything |
| `Out of scope` | Outside the market you report on | One line, and a labeled row in the spreadsheet |
| `Excluded` | Step-0 exclusions: test accounts, duplicates, anything the reviewer drops | Nowhere. Every query drops these. |
| `Unclassified` | Matched no segment rule | Nowhere, which is the problem. Resolve in step 0. Only possible once you add your own segment rules. |

**Out-of-scope opps.** By default an opp is out of scope when its account country is not
`home_country`. A blank country counts as in scope. The reviewer can also move an opp there
in step 0. This is the one classification applied without asking, so it is made visible in
four places: the preflight lists each opp (step 0), `01` returns `Out of scope` rows, the
spreadsheet keeps the opps with a label, and the report carries one line,
`{{out_of_scope_note}}`:

`*Excluded as out of scope: N opps (W won, L lost): Acme Co, Beta Co.*`

Set it to an empty string when there are none. Don't analyze these opps or write up their
loss reasons. It is a reporting line, not a focus area. To report on every market instead,
delete the `'Out of scope'` line in `queries/_segment.sql`.

**Pending policy.** Opps with a close date in the quarter that are *not yet closed* stay in
the denominator as "pending". Win rate = wins / (wins + losses + pending). Do not drop them:
a quarter's slipped deals are part of its result. Step 1 says how each section renders them.

## Without a usage fact

The usage steps are optional. If you have no product-usage fact (`fact_orders`), everything
else still works from CRM and subscription data. This is the complete list of what changes:

- **Skip** steps 2, 2a and 4. Run `queries/02_won_acquisition_orgs.sql` on its own to get the
  won orgs' ids for BI links and for the account-notes lookups.
- **Template, Acquisition Win Notes:** delete the usage bullet (`{{acq_total}} wins · ...`)
  with its sub-bullets and `{{acq_adoption_callouts}}`.
- **Template, Retention Win Notes:** delete the TTM line.
- **Template, Retention Loss Notes:** replace the combined-churned line with
  `* **${{ret_churned_arr}} ARR churned**`.
- **`queries/07_loss_text_retention.sql`:** drop the `items` and `per_opp_ttm` CTEs and sort
  by `lost_arr`. In step 6, rank high-value churn by `lost_arr`.

## Steps

### 0. Data-quality preflight

Run `queries/00_data_quality_preflight.sql` (first run: `segment_overrides=` empty). It scans
every closed + pending opp in the quarter for records that would quietly distort the report,
and returns only the rows that tripped at least one signal column.

**Look at `home_country_check` first.** It is set when the scope rule itself looks
misconfigured: no account carries the exact `home_country` code, a quarter or more of the
opps would go out of scope, or an account's country is written in another format (`USA` or
`United States` when `home_country` is `US`). The rule is an exact comparison, so a format
mismatch would drop most of the quarter without an error. If any row has it, stop, show the
user the message, fix `home_country` (or the rule in `_segment.sql`) and rerun before
anything else.

**Already applied: out of scope** (`out_of_scope_signal`). These opps have already left the
counts, by the country rule or by an override. They sort last. Show them in their own table
so the user can veto any of them.

**Suggestions.** Every other signal is a suggestion for the user to rule on.
`references/preflight-signals.md` explains each one and its traps:

| Signal column | What it means | Usual ruling |
|---|---|---|
| `no_segment_signal` | Matches no segment rule, so it would vanish from every bucket | Assign a segment, or exclude |
| `segment_rule_signal` | A derived rule (or, on a rerun, an override) moved it away from the plain CRM segment. Already applied | Name the exceptions |
| `segment_signals` | The CRM says one segment, the name says another | Reclassify the real ones |
| `region_signals_name` | In scope, but the account or opp name points outside the home market. Usually right | Move out of scope |
| `region_signals_notes` | In scope, but the loss text names a country. Noisy | Read the note first |
| `test_signals` | Test-account flag, or "test" as a whole word in the name | Exclude |
| `dupe_signals` | Notes say duplicate, or 2+ opps of one record type on the account, or a lost renewal named like an upsell | Exclude the extra opp |

The lost-upsell case under `dupe_signals` matters most. Expansion opps often get filed under
the renewal record type. When one is lost while the base plan renews, the CRM shows a lost
renewal, and a report that takes it at face value announces a churned customer who is still
paying. Ask the user whether to exclude the extra opp.

Surface the suggestion rows to the user in a compact table:

```
| Record type | Account | Opp | Currently | Suggestion | Signal |
```

**Wait for the user to confirm** which rows to reclassify or exclude. Never auto-apply a
suggestion: keyword matches are guesses (a "Foundation" can be a for-profit company).

**Applying the decisions.** Every exclusion and reclassification goes in
`<working dir>/overrides.sql`, as `CASE` branches that `_segment.sql` evaluates before its
own rules. Start from `queries/_overrides.example.sql`:

```sql
WHEN o.id IN ('OPP-0001', 'OPP-0002') THEN 'Excluded'       -- test account, and a duplicate of OPP-0003
WHEN o.id = 'OPP-0004'               THEN 'Out of scope'   -- notes say the buyer is outside the home market
WHEN o.id = 'OPP-0005'               THEN 'Segment B'      -- CRM segment blank, reviewer confirmed Segment B
```

Use the alias `o` for the opportunity. Valid targets are `'Excluded'`, `'Out of scope'`, and
your segment names (`'All'` unless you segment; use it to bring a wrongly out-of-scope opp
back in). Keep the trailing comment: it is the audit trail.

Then rerun `00` with the file and check the result against what the user confirmed:
excluded opps are gone, resolved opps no longer show `no_segment_signal`, opps moved to
another segment show under `segment_rule_signal`, and opps moved out of scope show under
`out_of_scope_signal`. Record the applied overrides in the research file so you can explain
anything surprising in the final numbers.

**Rulings the overrides file cannot express.** Two kinds of decision are not a segment move.
Apply them by hand after the queries run, to the step-1 numbers and to the spreadsheet, and
record them with the overrides:

- **A re-signed downsell is a renewal win, not a loss plus a new deal.** When a customer
  declines the renewal as quoted and then signs a smaller plan, the CRM often holds a lost
  renewal opp and a separate won opp. Exclude both in the overrides file, then add one
  retention win at the new ARR.
- **A wrong amount.** An opp carrying a placeholder or zero amount understates ARR. Correct
  it to the figure the user gives you. Do not guess one.

### 1. Counts + ARR (one query, fills both sections)

Run `queries/01_close_counts.sql`. Output has one row per `segment` × `bucket` with `wins`,
`losses`, `pending`, `total`, `win_rate_pct`, `won_arr`, `lost_arr`, `pending_arr`.

- Rows for your report segment (`All` by default) fill the template.
- `Out of scope` rows feed `{{out_of_scope_note}}`. For the account names, win/loss status
  and ARR behind them, run `queries/11_out_of_scope_region.sql`. Its row count per bucket
  must equal the `Out of scope` totals from `01`. If not, one of the two was rendered
  without the overrides file.
- **`Unclassified` rows must not exist.** They are opps that matched no segment rule and
  slipped past step 0. If one is there, stop and ask the user where those opps belong, add
  the answer to the overrides file, and rerun. Do not fill the template around them: an
  unclassified opp is missing from every win rate in the report.

Fill into the template:

- **Acquisition:** `acq_wins`, `acq_losses`, `acq_closed` (wins + losses), `acq_win_rate`
  (`win_rate_pct`), `acq_won_arr`, `acq_lost_arr`, and `acq_arr_per_logo` =
  `acq_won_arr / acq_wins`, rounded to the nearest $100.
- **Acquisition pending:** `acq_pending_inline` is ` (N pending)` with a leading space when
  pending > 0, otherwise an empty string.
- **Retention:** `ret_wins`, `ret_losses`, `ret_closed` (wins + losses), `ret_win_rate`
  (`win_rate_pct`), `ret_won_arr` (ARR renewed), `ret_churned_arr` = `lost_arr`, and
  `ret_arr_pct` = `round(100 * won_arr / (won_arr + lost_arr))` (ARR retention rate).
- **Retention pending:** `ret_pending` is the raw pending count and is always shown
  (`+ 0 pending` when there are none). `ret_pending_pct_line` is an italic line beneath the
  win rate: `*{pct}% pending*`, where pct = `round(100 * pending / (wins + losses + pending))`,
  when pending > 0, otherwise an empty string so the line disappears.

If step 0 produced hand-applied rulings (a re-signed downsell, a corrected amount), adjust
these numbers now and recompute the rates from the adjusted counts.

**Zero denominators.** If a ratio's denominator is 0 (no wins, nothing closed, no usage in
the cohort), render `n/a` for that placeholder. Never divide by zero and never print `0%`
for a rate that has no population: "0% win rate" and "no opps" are different findings.

### 2. Product-usage rollup for won logos

*(Needs the usage fact. See "Without a usage fact".)*

The cohort for steps 2–3 is the orgs behind the quarter's won New Logo opps.
`queries/02_won_acquisition_orgs.sql` lists that cohort on its own (opp id, account, org id).
Run it to eyeball the cohort before the rollups.

Run `queries/03_usage_acquisition.sql`. The activity window runs from `usage_window_start`
(start of the *prior* quarter) to `report_date` (exclusive). It starts one quarter early to
catch trial and onboarding activity that precedes the won opp's close date.

Output has one row with `active_orgs`, `users`, `usage_value`. Fill `acq_users` and
`acq_usage_value`. Keep `active_orgs` as `acq_active_orgs`: it is not rendered, it is the
cross-check for step 2a. `usage_value` is how much the won logos actually transacted or
consumed. It measures adoption, not revenue, and is distinct from ARR.

#### 2a. Per-org adoption breakdown

Run `queries/03b_usage_per_org_acquisition.sql` with the same window. It returns **one row
per won org** with `account_name`, `org_id`, `engagements`, `usage_value`. Zero-activity
orgs are included.

Classify each won org into one of four buckets:

| Bucket | Condition | Meaning |
|---|---|---|
| `no_org_id` | `org_id IS NULL` | The CRM account has no usable org id, so its activity cannot be looked up. **Not evidence of non-use.** |
| `inactive` | `org_id` present AND `engagements = 0` | Won opp but never engaged with the product in the activity window |
| `active_not_purchasing` | `engagements > 0 AND usage_value = 0` | Engaging but no purchase/usage conversion |
| `purchasing` | `usage_value > 0` | Adopted |

The `no_org_id` bucket exists because the query's `LEFT JOIN` returns zero engagements for
an account it could not match, which looks identical to an account that signed and never
logged in. Reporting those as inactive blames the customer for a missing CRM field.

Compute three counts, where `purchasing ≤ active ≤ total`:

- `acq_total` = total won orgs (equals `acq_wins`, unless one account won two opps)
- `acq_active` = count where `engagements > 0`
- `acq_purchasing` = count where `usage_value > 0`

Check: `acq_active` should equal `acq_active_orgs` from step 2 (both count distinct orgs with
any activity in the same window). If they diverge by more than 1, surface this to the user
before continuing.

Render two blocks from these buckets, following `references/output-formats.md`:
`acq_adoption_callouts` (which orgs are inactive, not purchasing, or have no org id) and
`acq_adoption_summary` (one sentence on how adoption went). Judge adoption on the orgs that
have an org id. Mention `no_org_id` orgs separately and never count them as non-adopters.

**BI links.** If you use them, build `acq_bi_usage_url` and `acq_bi_subs_url` from this
query's org ids (skip NULLs), per the templates in `references/stack-mapping.md`.

### 3. Subscription tiers + ARR KPIs for won logos

Run `queries/04_subscriptions_acquisition.sql`. One row per won org with `opp_amount` (the
won opp's amount), `subscription_products` (a string naming the org's plan and add-ons),
`current_mrr` / `base_arr` (base tier only, add-ons excluded) and `addons_mrr` / `addons_arr`
(all recurring add-ons).

**Break down every product, not just the ones you expect.**

- **Tier**: extract the plan name (example tiers: `Tier A`, `Tier B`, `Tier C`). Tally every
  distinct value that appears.
- **Add-on**: extract add-on names, split on the separator, tally every distinct add-on.
- **New names.** Keep the list of tier and add-on names you already know in your private
  copy of this skill. When a name shows up that is not on it, render it anyway and tell the
  user it is new. A parser that only counts known names silently drops the launch you most
  want to see.
- **Free vs paid add-ons.** An add-on on a $0 or free-tier price is adoption, not revenue.
  Report it on its own line, separate from paid add-ons, and leave it out of the attach
  uplift.
- **One-time fees are not ARR.** Implementation, onboarding, or setup fees often show up as
  "add-ons" in the product string. Tally them separately and never include them in ARR.
- **Unknown is not unsubscribed.** `subscription_products` NULL with an `org_id` means not
  yet subscribed: name those orgs. `org_id` NULL means the subscription cannot be looked up:
  name those separately (the same idea as `no_org_id` in step 2a).

**Check the add-on counts against the billing system of record.** Subscription dimensions
are usually derived views built for revenue reporting, and such views often filter out
zero-price items. If add-ons are sometimes given away, the dimension will undercount them
and the report will understate attach. Do this check once: compare the dimension's add-on
list for a handful of won orgs with the raw billing records. If they differ, source add-ons
from billing and keep the dimension for tiers and MRR.

**ARR math.**

- Tie-out first: `base_arr + addons_arr` should equal `opp_amount`. If it doesn't for a given
  org, flag that org rather than averaging bad data.
- Base-tier ARR per org = `base_arr`. Average it per tier.
- Add-on ARR per org = `addons_arr`. Average it across orgs where it is > 0. It bundles all
  recurring add-ons into one number, so you can average ARR per tier but usually not per
  individual add-on.
- **Attach uplift** = average `opp_amount` of orgs *with* a paid add-on vs *without*. This
  is usually the most useful packaging number in the section.
- **Were setup fees actually charged?** If your billing data has a lifetime-invoiced amount
  per org, compare it with the recurring ARR. Equal means the one-time fee was waived or
  bundled: say so ("$0 booked") instead of implying revenue.

Render `acq_subs_summary` as the nested bullet block under "Subscription Info": one line per
tier, one line per add-on (paid, then free, then one-time fees), the attach-uplift rollup,
and the not-yet-subscribed and no-org-id lines when non-empty. The exact structure and a
finished block are in `references/output-formats.md`.

### 4. TTM usage retention for renewals

*(Needs the usage fact. See "Without a usage fact".)*

ARR retention only covers the subscription. If renewing customers also generate usage value
(transactions, consumption, overage), measure how much of that value you kept. Run
`queries/05_ttm_usage_retention.sql`.

Two things about how it counts:

- **Per org, not per opp.** An org with two closed renewal opps in the quarter (next year's
  renewal closed early, or a lost upsell next to a won renewal) is counted once, and counts
  as retained if either opp was won. Counting per opp doubles that org's usage, and in the
  lost-upsell case reports the same dollars as both kept and lost.
- **Each org's own trailing 12 months**, ending at its renewal close date, not one shared
  window for the whole cohort.

Orgs without a usable org id are left out of both sides of the ratio.

Fill `ret_ttm_usage` (= `retained_ttm_usage`) and `ret_ttm_pct` (= `ttm_usage_retention_pct`).

### 4.5. Company research (acquisition only)

Applies only to new logos. Renewals are handled by the churn-notes path in step 6.

**Goal:** for each closed acquisition opp (won + lost) in the quarter, produce one row with a
one-line description, ICP classification, funding stage, last round, employee count,
public/private, and an external-factor flag. The rows feed the loss segmentation block and
the per-loss context tags (step 5) and the vertical appendix (step 8). The ICP mapping, the
subagent prompt and the row schema are in `references/company-research.md`.

1. **Pull CRM context.** Run `queries/08_won_logos_for_vertical.sql`. One row per closed New
   Logo opp (excluded and out-of-scope opps already dropped) with `segment`, `arr`,
   `industry`, `product_info`, `biggest_pain_point`, `opp_description`, `current_process`,
   `incumbent_system`, `account_category`, `account_sub_category`, `account_focus`. If you
   segment, filter to the segment you are writing up.

2. **Seed ICP from the CRM.** Map `account_category` to your ICP buckets with the mapping
   table. Categories it does not cover get decided from the research row.

3. **Research in parallel.** Split the opps into batches of ~10 and spawn one
   `general-purpose` subagent per batch with the prompt from the reference file. Subagents
   use web search. Aim for ≤12 subagents to keep coordination simple, then concatenate the
   rows.

4. **Derive the external-factor flag** for each lost opp. The default for an acquisition
   loss is **product gap (our fault)**. Promote it to an external factor only on explicit
   textual evidence:
   - The loss text (`lost_reason_code`, `reason_for_win_loss`, `opportunity_notes`) mentions
     "no budget", "lost funding", "too small", "too early", "not the right time",
     "pre-revenue", and so on.
   - Web research confirms it: the company is at seed AND mentioned budget concerns, or
     recent layoffs were reported.
   - Funding or size signals alone (~5 employees, no recent round) are NOT enough. They are
     context, not the basis.

   Put the supporting quote or source in the row's `external_factor` field so the report can
   cite it.

5. **Save** the table to `<working dir>/research.md` for audit. Research every quarter
   fresh: funding and headcount go stale, so don't cache rows across quarters.

### 4.6. Account notes (optional)

Many customer-facing teams keep one running notes doc per customer. The CRM records the
last-mile reason for a loss ("moved to a competitor", "budget"). The doc often shows the
older, underlying one: a sponsor who left, a feature asked for three times. This step reads
only the docs that matter for this quarter:

- **Required:** every retention loss above a size threshold you set.
- **If a substantive doc exists:** acquisition wins, and smaller retention losses.
- **Never:** retention wins, churn-risk accounts, acquisition losses.

Follow `references/account-notes.md`. It covers finding the docs by org id, reading only the
notes above the transcripts (`scripts/extract_notes.py`), the gotchas, the extraction schema,
and how to render `acq_account_notes`. Its rows also feed step 6.

Skip this step if you keep no such docs or have no document-store connector. Then tell the
user, set `acq_account_notes` to an empty string, and add
`*Account notes skipped — doc store not connected.*` under the report's assembled-date line.

### 5. Loss theme grouping (acquisition)

Run `queries/06_loss_text_acquisition.sql`. This is the most analytical step in the report,
so slow down here. The goal is not to summarize what reps wrote but to understand the
**why** behind each loss, looking past surface-level objections.

#### Pass 1: per-loss analysis

For every lost opp, read all signals together:

- `lost_reason_code` (single-select picklist: **low weight, often misleading**)
- `reason_for_win_loss` (free text: high weight)
- `opportunity_notes` (free text: high weight)
- the company research row (step 4.5): funding, stage, size, public/private

For each loss, determine:

- **Surface reason**: what the rep recorded
- **Underlying reason**: what actually drove the decision (may or may not match the surface)
- **Primary category**: Product Gap / Positioning-GTM Gap / Other-External
- **Product area** (if applicable): map to your own product surfaces, e.g. Reporting &
  Analytics / Integrations & API / Access Control & Admin / Collaboration /
  Pricing-Packaging / Mobile / Other

Criteria for telling surface from underlying:

| Surface reason | Treat as external (truthful) when... | Treat as our issue (excuse) when... |
|---|---|---|
| "No budget / lost funding" | Company research shows recent layoffs, no funding in >24mo, pre-revenue with no runway, or loss text explicitly cites a funding event | Company recently raised, well-funded for size, OR price was discussed but value-prop wasn't conveyed clearly in the notes |
| "Too small (2-3 employees)" | Pre-product / solo founder / not yet a real buyer | Functional team of 5-10 using free tools — we didn't show value at their scale |
| "Switching to X / chose competitor" | Never | Always. Note which competitor and why they won. Could be product gap or positioning gap. |
| "DIY / internal tool" | Usually. Flag as "Other" | Notes show we never engaged with the buyer's actual workflow: treat as positioning gap |
| "Not the right time" | Specific blocker mentioned (e.g. ERP migration, M&A in flight) | Generic — usually means we didn't establish urgency |

A loss can have several contributing reasons. Pick the **one with the most weight in the
decision** as the primary and mention the others as secondary.

#### Pass 2: aggregate analysis

Look for overlap within each product area. For each area with ≥3 losses, ask: are these the
**same** pain point, **similar** pain points (three features that are really one complete
solution), or **distinct** features? That is the difference between "build 1 thing, win 5
deals" and "build 5 things, win 5 deals." Quantify the overlap in the output: *"3
access-control losses, all asking for the same capability (high signal); 2 reporting losses
on unrelated features (lower signal)."*

#### Output: `acq_loss_segmentation`

Rendered above Product Topics:

- `* X non-ICP opps in [industries]`: losses whose `icp_bucket` starts with `Non-ICP`
- `* Y deals attributed to external factors`: losses categorized Other/External in pass 1
- `* That leaves Z deals where we probably had a real shot`: losses in Product Gaps +
  Positioning. These are the ones analyzed in detail in Product Topics.

#### Output: `acq_loss_themes`

Open with a 2-3 sentence synthesis (what is the why this quarter, which lens dominates),
then three top-level sections matching the three lenses: **Product Gaps** (grouped by
product area), **Positioning / GTM Gaps**, **Other / External**. A full worked example is in
`references/output-formats.md`. Rules:

- **Per-loss bullets** lead with the analysis (surface → underlying) and end with a
  company-context tag from the research table: `{vertical} / {funding_stage} / {employees}`.
  Vertical is `icp_bucket` without its `ICP — ` / `Non-ICP — ` prefix. Omit any value that is
  unknown (`Vertical B / ~60 employees`), and omit the tag if all three are. Leave ARR out
  of the tag: who the company is explains a loss better than what the deal was worth.
- **Non-ICP grouping.** Within each product-gap area, give each **ICP** loss its own bullet,
  but collapse all **non-ICP** losses into ONE sub-bullet: `*Non-ICP (N):* Acme Co
  (one-phrase reason), Beta Co (reason)`. The area's cluster count is the **ICP** count:
  write "2 ICP losses clustering on …", not the combined total. Non-ICP gaps are lower
  priority, and counting them inflates a theme that isn't your market's problem.
- **Competitor losses: pull the intel, don't just name it.** When a loss cites a named
  competitor, quote the specific lines from `reason_for_win_loss` / `opportunity_notes`: the
  competitor's weak spots the buyer mentioned, the buyer's contract end date with the
  incumbent, whether they're a former customer of yours, and pricing specifics and contract
  terms. If a competitor is the #1 loss theme, its bullet must carry these specifics. It is
  the most actionable GTM output in the report.

### 6. Loss theme grouping (retention / churn)

Run `queries/07_loss_text_retention.sql`. It returns one row per lost renewal opp with churn
notes, `lost_arr`, `ttm_usage_value` (usage in the 12 months before that opp's close date),
and two flags, sorted by TTM usage value, then lost ARR.

**Lost upsell or churn?** Rows with `org_also_renewed_in_quarter = TRUE` belong to accounts
that also have a won renewal this quarter. The "loss" is almost certainly a lost upsell or
upgrade opp, not a churned customer. Step 0 should already have asked the user about them.
If one is still here, do not write it up as churn: list it as "lost upsell, account renewed"
under Loss reasons, and leave it out of the high-value churn callout.

**Combined churned amount.** Compute:

- `ret_lost_ttm_usage` = `SUM(ttm_usage_value)` over rows where `first_row_for_org` is TRUE
  and `org_also_renewed_in_quarter` is FALSE (NULL as 0). **Count each org once.** Two lost
  opps on the same org cover nearly the same twelve months, so summing every row counts that
  org's usage twice. An org that also renewed did not take its usage anywhere.
- `ret_churned_total` = `ret_churned_arr + ret_lost_ttm_usage`

**Framing.** Unlike acquisition, "business change" (company shutting down, acquired, ran out
of funding, pivoted) is **common and expected** in retention. It is the default attribution
when the churn notes support it. Don't go as deep as acquisition: no three-lens framework,
no company research. Do web research only if the churn notes (and account notes, if you
have them) are too vague to extract a destination or a reason.

**Use the account-notes rows from step 4.6** (if you ran it):

- For every lost account with a doc, combine the CRM churn notes with the doc's
  `underlying_reason`, `warning_signs`, and `contradicts_crm`.
- When the doc shows the stated reason was only the last-mile trigger (CRM says "no budget",
  but the doc shows the sponsor left and usage stopped months earlier), categorize by the
  underlying reason and show both.
- When the CRM has no churn notes at all, the doc is the source.
- Genuine business change (closure, acquisition, lost funding) stays business change. The
  doc just confirms it.

**Output: `ret_loss_themes`**, three blocks in this order (worked example in
`references/output-formats.md`):

1. **High-value churn, flagged for follow-up research.** The top 3 lost accounts by value
   lost: TTM usage value if you have it (it captures value the subscription line alone
   misses), otherwise `lost_arr`. Show both numbers when you have both, with a short
   paraphrase of the stated reason. The biggest losses of the quarter deserve a "did we
   really understand why we lost them?" review later.
2. **Loss reasons.** A short tally: N due to business change (names), N switching systems,
   N other, and N lost upsells if any remain. For **switching destinations**, name the
   system each customer is switching to (a competitor, a spreadsheet, an internal build) and
   add a phrase of color per account: why they left, how engaged they were, whether we tried
   a save offer. This is the most useful competitive signal in the report. Then name the
   aggregate pattern if there is one.
3. **Beneath the stated reason** (only if you ran step 4.6). For each lost account with a
   HIGH or MEDIUM account-notes row, one bullet:
   `<Account> — stated: "<CRM reason>"; notes show: <underlying reason + the key dated warning sign>`.
   Then one line naming the cross-account pattern, if there is one. Close with a coverage
   line: `*Account notes found for N of M lost accounts; K had an entry in the 6 months before churn.*`
   If no row is HIGH/MEDIUM, render only the coverage line.

Keep retention terse. The Loss reasons list stays a short tally. Detail from account notes
goes only in the third block, and only where the doc adds something.

### 7. Churn Risk

Leave blank: the user writes this section by hand. Render the `# Churn Risk` heading only.

### 8. New-logo vertical analysis appendix (always-on)

Render this appendix on every run.

Reuse the `queries/08_won_logos_for_vertical.sql` result from step 4.5 (closed New Logo opps
in the quarter, filtered to your segment) and combine it with the research table
(`icp_bucket`, `funding_stage`, `employees`, `description`).

Group wins + losses by vertical, using the rendering name of `icp_bucket`. For each vertical
list won accounts and lost accounts separately with one line of context per row
(`account_name — {description}; {funding_stage} / {employees}`). Sum ARR per vertical.

Render the block into `{{vertical_analysis_appendix}}` under the header
`# Appendix: New Logo Vertical Analysis`. If `acq_wins + acq_losses == 0`, set the
placeholder to an empty string.

### 9. Raw-data spreadsheet (always-on)

Generate an XLSX alongside the markdown report, with two sheets and one row per opp: "New
Logos" from `queries/09_spreadsheet_new_logos.sql` and "Renewals" from
`queries/10_spreadsheet_renewals.sql`. Each holds the won, lost and pending opps with a close
date in the quarter. The column order and header labels are in
`references/output-formats.md`.

Both queries take `segment` from `_segment.sql`, so excluded opps are already gone and
reclassified opps show their corrected segment. Out-of-scope opps stay in the sheets,
labeled, so a reader can see what the counts left out. Hand-applied rulings from step 0 must
be edited into the sheets by hand.

Build the file with the `anthropic-skills:xlsx` skill or any spreadsheet library. Default
path: `~/Downloads/Q<N> <YYYY> Win_Loss Raw Data.xlsx`. Substitute the final path into
`{{spreadsheet_path}}`.

## Assembly

1. Read `template.md`.
2. Do literal `{{placeholder}}` substitution with the values gathered above.
   - **Dollar slots take the number without a `$`.** The template writes `${{acq_won_arr}}`,
     so a value of `$12,000` renders as `$$12,000`. Counts-and-ARR slots take whole dollars
     with thousands separators (`12,000`). The TTM and churned slots (`ret_ttm_usage`,
     `ret_lost_ttm_usage`, `ret_churned_arr`, `ret_churned_total`) take the short form
     (`1.2m`, `45k`). Free-text blocks (`acq_subs_summary`, the loss themes) carry their own
     `$`.
   - Percent slots take the number without `%`, or `n/a` (then drop the template's `%`).
   - When a multi-line placeholder is empty, remove the blank line it leaves so bullet lists
     stay contiguous.
   - If you have no usage fact, apply the template edits listed in "Without a usage fact".
3. Check that no `{{` remains in the output.
4. Write the report to a new file (default `~/Downloads/Q<N> <YYYY> Win_Loss Report.md`;
   confirm the path with the user) and save the XLSX alongside it.
5. Show the rendered markdown to the user, and tell them both file paths.

## Validation notes

When testing changes to this skill, run against a known prior quarter and check the internal
consistency of the numbers rather than memorizing absolute figures:

- `wins + losses + pending == total` for both buckets, and win rate ==
  `round(100 * wins / total)`.
- `purchasing ≤ active ≤ total`, and step 2a's `acq_active` matches step 2's `active_orgs`
  within 1. A bigger gap signals a join or filter mismatch.
- `ret_arr_pct` and TTM usage retention are between 0 and 100. `ret_churned_arr` equals the
  Retention `lost_arr` from `01` (after any hand-applied ruling), and
  `ret_churned_total == ret_churned_arr + ret_lost_ttm_usage`.
- Step 3 tie-out: `base_arr + addons_arr` matches each won org's `opp_amount`.
- `ret_lost_ttm_usage` (step 6) equals `total_closed_ttm_usage - retained_ttm_usage` from `05`,
  to rounding. If it is larger, an org was counted twice or a lost upsell was counted as churn.
- `11`'s row count per bucket equals the `Out of scope` totals from `01`, and the preflight's
  `out_of_scope_signal` rows are the same opps.
- Every query was rendered with the same `segment_overrides` file. `01` returns no
  `Unclassified` row, and an excluded opp appears in neither spreadsheet sheet.

**Two known inconsistencies in the queries.** Neither is large, but both can explain a small
gap between two numbers:

- **Usage value is filtered two ways.** `03` and `03b` count only line items that belong to
  an engagement event (`activity_id IS NOT NULL`). `05` and `07` count every line item. If
  your fact table has line items with no event, acquisition usage and TTM usage are not
  measured on quite the same basis.
- **Opps with no account.** `01`, `09`, `10` and `11` keep an opp whose `account_id` matches
  no account. The cohort and loss-text queries (`02`–`08`) drop it. Such an opp is counted
  as a win or a loss but is absent from the cohorts and the loss analysis. If a count in
  step 1 is one higher than the rows you analyzed, look for an orphaned opp.

**Live data drifts.** CRM opps keep changing after a report is assembled: pending opps
close, opps get deleted or re-dated, amounts get corrected. Re-running an old quarter will
not reproduce the numbers you published, and the gap says nothing about whether your change
is right. To validate a query change, run the old and the new version of the query on the
same day and compare those two results. Use stored figures only as a rough sanity range.

**Regression tripwire.** Once a quarter has been assembled and checked by hand, write down a
few of its numbers in your private copy of this skill: the won-org counts per bucket, the
active/purchasing counts, and the usage totals for whichever segment has the most child
accounts (that is where the org-id join bug shows up first). When you change a query, rerun
that quarter. Counts and ARR come straight from opps and move only as far as the CRM itself
has been edited since. If the usage numbers jump by multiples, the join has drifted to a
parent org id.

Spot-check a few opps end-to-end (CRM → warehouse → report line) before trusting a run.
