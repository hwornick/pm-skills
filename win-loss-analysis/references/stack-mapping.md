# Stack mapping — fill this in for your warehouse and CRM

The method in `SKILL.md` is stack-agnostic. Everything specific to *your* warehouse, CRM and
BI tool lives here. Replace every `<placeholder>`, then make the same substitutions in the
files under `queries/` (a find-and-replace per table and per column). The queries ship with
the generic names in the left-hand columns below.

## Connection

- Warehouse / engine: `<warehouse>` (the SQL is written in Snowflake dialect)
- Role or credentials: `<role>`, a read-only analytics context
- How queries are run: `<your SQL tool, e.g. a warehouse MCP query tool>`

If you are not on Snowflake, adjust the dialect-specific functions: `DATEADD`, `QUALIFY`,
`ANY_VALUE`, `IFF`, `COUNT_IF`, `TRY_CAST`, `TO_VARCHAR`, `REGEXP_LIKE`, `REGEXP_REPLACE`,
`ARRAY_CONSTRUCT` / `ARRAY_COMPACT` / `ARRAY_TO_STRING`. The preflight's regular expressions
assume `REGEXP_LIKE` matches the whole string.

## Tables

| Generic name in `queries/` | What it is | Yours |
|---|---|---|
| `analytics.crm_opportunities` | one row per CRM opportunity | `<schema.table>` |
| `analytics.crm_accounts` | one row per CRM account | `<schema.table>` |
| `analytics.crm_users` | CRM user/owner lookup | `<schema.table>` |
| `analytics.fact_orders` | product-usage / transactional activity, line-item grain (optional) | `<schema.table>` or none |
| `analytics.dim_customers` | customer/org dimension: maps usage to an org, carries the subscription fields | `<schema.table>` |
| `analytics.dim_users` | end-user dimension | `<schema.table>` |

Columns the queries read from each:

| Table | Columns |
|---|---|
| `crm_opportunities` | `id`, `name`, `account_id`, `owner_id`, `record_type`, `close_date`, `is_closed`, `is_won`, `is_deleted`, `amount`, `stage_name`, `next_step`, `lost_reason_code`, `reason_for_win_loss`, `opportunity_notes`, `lost_details`, `competitors`, `software_competitors`, `current_process`, `incumbent_system`, `industry`, `product_info`, `biggest_pain_point`, `description` |
| `crm_accounts` | `id`, `name`, `org_id`, `country_code`, `billing_country_code`, `billing_country`, `is_test_account`, `account_owner_name`, `churn_notes`, `churn_reason`, `churn_risk`, `date_churned`, `industry_category`, `sub_category`, `account_focus` |
| `crm_users` | `user_id`, `name` |
| `fact_orders` | `activity_id` (engagement event), `line_item_id`, `unit_price`, `unit_discount`, `quantity`, `activity_date`, `org_unit_id`, `user_unit_id` |
| `dim_customers` | `org_unit_id`, `organization_id`, `is_test_account`, `subscription_products`, `current_mrr`, `addons_mrr` |
| `dim_users` | `org_unit_user_id`, `user_id` |

Columns that need a word of explanation:

| Column | Meaning |
|---|---|
| `record_type` | opp record type. The queries use the labels `'New Logo'` (acquisition) and `'Renewal'` (retention). Yours: `<new-business label>`, `<renewal label>` |
| `amount` | opp ARR / deal value: the single revenue metric |
| `org_id` | account → org identifier that joins the CRM to the warehouse dimensions (see below) |
| `is_deleted` | optional soft-delete flag. Drop the filter if your CRM extract has none |
| `lost_reason_code` | single-select loss picklist (low weight, often misleading) |
| `reason_for_win_loss`, `opportunity_notes` | free-text loss signals (high weight) |
| `churn_notes`, `churn_reason` | account-level retention/churn narrative |
| `industry`, `industry_category`, `sub_category` | fields used to classify verticals/ICP |
| `current_process`, `incumbent_system` | what the buyer used before you, if your reps record it. The loss-text queries carry several such optional context fields. Delete the ones you don't have |
| `country_code`, `billing_country_code` | account country, used by the out-of-scope rule in `queries/_segment.sql` |
| `is_test_account` | test/demo account flag on `crm_accounts` and `dim_customers` |
| `unit_price`, `unit_discount`, `quantity` | usage value = `(unit_price - unit_discount) * quantity`. Swap in whichever value measure your business reports on (net revenue, consumption units, seats in use) |
| `subscription_products` | a string naming the org's plan and add-ons, e.g. `Tier B + Add-on X, Add-on Y`. Every billing model encodes this differently, so adapt the parse in step 3 to yours |

## The org-id join: get this right or the usage numbers are silently wrong

`org_id` must be the account's **own** product org: the one that subscribes and generates the
usage. Many CRMs also carry a parent / ultimate-parent / "highest-level" org id for accounts
that sit under a larger entity (a subsidiary under a corporate parent, a franchise location
under a brand). Joining on the parent pulls in every *sibling* account's usage and
subscriptions.

The bug hides well. For standalone accounts the two ids are equal, so most rows look fine,
and only the segments full of child accounts come out inflated. Pick the account's own id in
every query (they all read `a.org_id`), and keep the regression tripwire described under
"Validation notes" in `SKILL.md`.

- Your own-org id field: `<crm_accounts column>`
- The parent id field you must NOT use: `<crm_accounts column, if you have one>`

An account with no org id at all is a separate case: its usage is unknown, not zero (step 2a).

## Scope and segments

- `home_country`: `<code>`, written **exactly** as your CRM stores it in `country_code`
  (`US` is not `USA` and is not `us`). The out-of-scope rule in `queries/_segment.sql` is an
  exact comparison. If the format is wrong, the preflight's `home_country_check` column says
  so loudly instead of letting most of the quarter drop out.
- Report on every market? Delete the `'Out of scope'` line in `queries/_segment.sql`.
- Account country unreliable for one record type (new accounts are often created with a
  default country)? Key that record type's rule on a field your reps actually maintain.

**Optional: market segmentation.** The report is single-segment by default: every in-scope opp
gets the segment `All`. If you split your market (SMB / Mid-Market / Enterprise, by industry,
by customer type), put the rules in `queries/_segment.sql`, following the instructions in
its header. Then run the segment-specific queries (`02`–`07`) once per segment with
`segment=<name>`, and render the Acquisition and Retention sections of the template once per
segment. Keep it off unless you need it. The single-cohort view is simpler and reads better.

- Your segments: `<none, or the list of names>`

## Preflight keywords

In `queries/00_data_quality_preflight.sql`:

- The country-name list and the `(UK)`-style suffix allowlist assume English-language names
  and a US home market. Remove your home country, add the markets you see, and leave out
  suffix codes that collide with your own state or province abbreviations.
- The segment-mismatch keyword list is an example for a commercial vs public-sector split
  and does nothing until `_segment.sql` produces a `'Commercial'` value. Swap in your own
  label and keywords.
- The upsell-name pattern (`UPGRADE`, `EXPANSION`, `SEAT ADD`, ...) should match how your
  team names expansion opps.

## BI drill-down links (optional)

The report can link each cohort to the underlying records in your BI tool. Define one URL
template per explore or dashboard, with a filter on the org-id field:

```
usage:          https://<your-bi-host>/<path>?<org-id filter>={ORG_IDS}
subscriptions:  https://<your-bi-host>/<path>?<org-id filter>={ORG_IDS}
```

After step 2a, substitute a comma-separated list of the won orgs' ids for `{ORG_IDS}` and
fill `acq_bi_usage_url` and `acq_bi_subs_url`. With no BI tool, remove the two
`([view ... in BI](...))` links from `template.md`.
