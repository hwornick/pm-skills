-- Subscription tier + add-on breakdown for won acquisition orgs: one row per won org.
-- The orchestrator parses subscription_products to tally tiers (Tier A / Tier B / Tier C)
-- and add-ons (e.g. paid integrations).
--   opp_amount  = the won opp's amount (summed if the org won more than one New Logo opp)
--   current_mrr = base-tier MRR (EXCLUDES add-ons); addons_mrr = all recurring add-on MRR
--   base_arr    = current_mrr * 12;  addons_arr = addons_mrr * 12
--   Tie-out: base_arr + addons_arr should equal opp_amount.
-- org_id NULL = the CRM account has no usable org id, so the subscription cannot be looked
--   up. That is "unknown", not "not subscribed".
--
-- dim_customers may hold several rows per organization (one per org unit) with the
-- subscription fields repeated on each; the QUALIFY keeps one. It partitions by org id AND
-- account name so that accounts with a NULL org id stay one row each instead of collapsing
-- into a single row.
--
-- CAUTION: if subscription_products comes from a derived history view, check how that view
-- treats free or zero-price items. A view built for revenue reporting can drop them, which
-- undercounts add-ons that are given away. See step 3 in SKILL.md.
--
-- ORG ID: a.org_id must be the account's OWN product org, not a parent/ultimate-parent id
-- (see "Configure your data source" in SKILL.md).
--
-- {{segment}} = the segment to report on ('All' unless you segment; see _segment.sql)
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

WITH won_orgs AS (
  SELECT
    TRY_CAST(a.org_id AS NUMBER) AS org_id,
    a.name                       AS account_name,
    SUM(o.amount)                AS opp_amount
  FROM analytics.crm_opportunities o
  JOIN analytics.crm_accounts a ON o.account_id = a.id
  JOIN ({{opp_segment}}) s ON s.opp_id = o.id
  WHERE o.close_date >= '{{quarter_start}}'
    AND o.close_date <  '{{quarter_end}}'
    AND o.is_closed AND o.is_won
    AND o.record_type = 'New Logo'
    AND s.segment = '{{segment}}'
    AND COALESCE(o.is_deleted, FALSE) = FALSE
  GROUP BY 1, 2
)
SELECT
  w.account_name,
  w.org_id,
  w.opp_amount,
  dc.subscription_products,
  ROUND(dc.current_mrr, 2)   AS current_mrr,
  ROUND(dc.addons_mrr, 2)    AS addons_mrr,
  ROUND(dc.current_mrr * 12) AS base_arr,
  ROUND(dc.addons_mrr * 12)  AS addons_arr
FROM won_orgs w
LEFT JOIN analytics.dim_customers dc
  ON dc.organization_id = w.org_id
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY w.org_id, w.account_name
  ORDER BY dc.current_mrr DESC NULLS LAST
) = 1
ORDER BY w.account_name;
