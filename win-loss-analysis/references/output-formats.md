# Output formats: worked examples and the spreadsheet layout

The steps in `SKILL.md` say what each block must contain. This file shows what a finished
block looks like. Every name and number here is made up.

## `acq_adoption_callouts` and `acq_adoption_summary` (step 2a)

**Callouts.** Nested bullets at the END of the usage bullet block, a position that lets the
placeholder be empty without breaking the list. List only the non-empty sub-buckets, indented
two spaces, with no trailing newline:

```
  * Inactive (N): Acme Co, Beta Co, Gamma Co
  * Engaging but not purchasing (M): Delta Co, Epsilon Co
  * No org id in the CRM (K), activity unknown: Zeta Co
```

If every sub-bucket is empty (everyone is active and purchasing), set the placeholder to an
empty string.

**Summary.** One short sentence, picked from these patterns by the active / purchasing ratios
(use judgment for the thresholds):

- Both active and purchasing high (≥80% of total) → "Strong adoption — most won logos are
  active and purchasing."
- Active high (≥80%) with low purchasing (<50%) → "Purchase conversion isn't happening —
  most are engaging but not buying."
- Both low (<60%) → "Adoption is weak — a large share of won logos never engaged."
- In between → write a short bespoke sentence matching the numbers.

Compute the ratios over the orgs that have an org id.

## `acq_subs_summary` (step 3)

Every line is indented two spaces (`  * `) because the template line is just the
placeholder. No trailing newline. Structure:

1. **One line per tier**, largest first: count, average base ARR, and which add-ons that
   tier's orgs carry.
2. **One line per add-on**: how many orgs, and on which tiers. Paid recurring add-ons first,
   then free ones, then one-time fees.
3. **Rollup**: the attach-uplift comparison. If one family of add-ons matters most to your
   strategy, add a line counting the won orgs that pay for any add-on in it.
4. Not-yet-subscribed and no-org-id lines, only when non-empty.

```
  * 5x Tier A — avg $1,000 base ARR (2 with Add-on X)
  * 3x Tier B — avg $2,000 base ARR (1 with Add-on X, 1 with Add-on Y)
  * 1x Tier C — $5,000 base ARR
  * Add-on: Add-on X ×3 (2 Tier A, 1 Tier B), paid
  * Add-on: Add-on Y ×1 (Tier B), free tier
  * One-time: setup fee ×2, $0 booked (waived)
  * Customers with a paid add-on average $2,600 total ARR vs $2,000 without (+30%)
  * 1 not yet subscribed: Acme Co
```

## `acq_loss_themes` (step 5)

```
**Product Topics from Losses**

[2-3 sentence overall synthesis. What's the WHY this quarter? Which lens dominates?
 Example: "Access control is the highest-signal area this quarter: several losses ask for the
 same capability in different words. Reporting losses each point at a different gap (lower
 signal). A few losses are positioning failures, not product gaps."]

* **Product Gaps** — where the data points to needed builds

  * *Access Control & Admin* — 3 ICP losses, all asking for the same capability (high signal)
    * Acme Co: needed per-team roles and permissions — Vertical A / Seed / ~10 employees
    * Beta Co: surface "not ready to switch"; underlying — could not restrict who approves what — Vertical B / Series C / ~200 employees
    * Gamma Co: needed an audit trail of permission changes — Vertical A / Bootstrapped / ~30 employees
    * *Non-ICP (1):* Kappa Co (wanted sign-on through a provider we don't support)

  * *Reporting & Analytics* — 2 ICP losses on unrelated features. Low concentration: each loss points to a different gap.
    * Delta Co: wanted scheduled exports — Vertical A / Series A / ~40 employees
    * Epsilon Co: surface "missing dashboards"; underlying — the feature exists but the demo never showed it (also a positioning gap) — Vertical B / ~60 employees

* **Positioning / GTM Gaps** — where the data points to messaging, pitch, packaging, or process

  * *Value not established* — 2 losses recorded as "too expensive" where the notes show no price objection until the last call (Zeta Co, Eta Co). Likely value communication, not price.
  * *Wrong buyer* — Theta Co: the champion had no budget authority and the economic buyer never joined a call.

* **Other / External** — outside our direct control, or where loss-text evidence supports external attribution

  * *Built in-house*: Iota Co
  * *Company event*: Lambda Co was acquired mid-evaluation
  * *Genuine budget*: …  (per the surface-vs-underlying criteria in step 5)
```

## `ret_loss_themes` (step 6)

```
**High-value churn — flagged for follow-up research:**
* <Account>: $XXk TTM usage + $Xk ARR lost. Stated reason: "<short paraphrase of churn notes>"
* ...

**Loss reasons:**
* N due to business change: <names>  — company shut down, acquired, ran out of funding, etc.
* N switching systems:
  * <Account> → competitor
  * <Account> → spreadsheet
  * <Account> → internal system
* N other — catch-all when needed.
* N lost upsell, account renewed: <names>  — not churn; only if any remain after step 0

**Beneath the stated reason (account notes):**
* Acme Co — stated: "no budget"; notes show: the executive sponsor left in the spring and logins fell to near zero by summer
* Beta Co — stated: "switched tools"; notes show: they asked three times for a reporting feature we never shipped (dated entries)
* Pattern: <N> of <M> non-closure churns trace to <shared underlying cause>.
*Account notes found for N of M lost accounts; K had an entry in the 6 months before churn.*
```

The last block appears only if you ran the account-notes step.

## Spreadsheet layout (step 9)

Two sheets, one row per opp, each with a frozen header row and auto-widened columns. Column
order and header labels exactly as below.

**Sheet 1, "New Logos"** (`queries/09_spreadsheet_new_logos.sql`):

| Column header | Source field |
|---|---|
| Opportunity Name | `opportunity_name` |
| Reason for Win/Loss | `reason_for_win_loss` |
| Opportunity Notes | `opportunity_notes` |
| Stage Name | `stage_name` |
| Org ID | `org_id` |
| Org Name | `org_name` |
| Org Country | `org_country` |
| Opp or Account Owner | `opp_or_account_owner` |
| New ARR or Amount | `new_arr_or_amount` |
| Opportunity Lost Reason | `opportunity_lost_reason` |

**Sheet 2, "Renewals"** (`queries/10_spreadsheet_renewals.sql`):

| Column header | Source field |
|---|---|
| Account Name | `account_name` |
| Org ID | `org_id` |
| Amount | `amount` |
| Stage | `stage` |
| Opportunity Owner | `opportunity_owner` |
| Close Date | `close_date` |
| Churn Notes | `churn_notes` |
| Next Step | `next_step` |

Both queries also return `segment`. Add a **Segment** column (after Org Name on sheet 1,
after Org ID on sheet 2) if you segment your market or the quarter has out-of-scope rows.
With a single segment and nothing out of scope it is a column of identical values, so leave
it out.
