# Company research (step 4.5): ICP mapping, subagent prompt, row schema

Step 4.5 of `SKILL.md` describes the workflow. This file holds its three reference pieces.

## ICP mapping (fill in once)

Map `account_category` (your CRM's industry category, returned by
`queries/08_won_logos_for_vertical.sql`) to your ICP buckets. Replace the placeholders:

| CRM category | ICP bucket |
|---|---|
| `<core_vertical_a>` | ICP — Vertical A |
| `<core_vertical_b>` | ICP — Vertical B |
| `<adjacent_vertical>` | ICP — Adjacent (note feature gaps) |
| `<out_of_market_a>` | Non-ICP — Category A |
| `<out_of_market_b>` | Non-ICP — Category B |
| `uncategorized`, null | Decide from the research row |

When strategy changes which verticals count as ICP, change the mapping here and apply it
from that quarter forward. Do not restate earlier reports.

## Subagent prompt

Adapt with the batch's company list:

> For each company below, return one structured row with: (1) a one-line description of what they do (industry, what they sell), (2) funding stage (Pre-seed/Seed/Series A-D/Public/Acquired/Private-PE/Bootstrapped), (3) last funding round amount + month/year if known, (4) approximate employee count (e.g. "~30" or "~5K"), (5) public/private. Use WebSearch — prioritize Crunchbase, company About pages, LinkedIn employee count, recent press. If a company is unfamiliar, say so explicitly rather than guessing. Return as a markdown table. Companies: [list].

## Row schema

One row per closed acquisition opp (won and lost):

| Column | Notes |
|---|---|
| `opp_id` | from CRM |
| `account_name` | from CRM |
| `is_won` | from CRM |
| `description` | one line, neutral tone |
| `icp_bucket` | one of: ICP — <vertical>; Non-ICP — <category>; Unknown |
| `funding_stage` | Pre-seed / Seed / Series A..D / Public / Private-PE / Acquired / Bootstrapped / Unknown |
| `last_round` | "$10M (Jan 2025)" or "—" |
| `employees` | "~30" or "~5K" or "Unknown" |
| `is_public` | Public / Private / Acquired |
| `external_factor` | null OR `{flag}: {quote from loss text}` |
| `sources` | brief citation list |
