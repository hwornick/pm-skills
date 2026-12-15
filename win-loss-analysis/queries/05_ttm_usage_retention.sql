-- Trailing-12-month (TTM) product-usage retention for renewals.
-- ARR retention only tells you about the subscription. If your customers also generate
-- usage value (transactions, consumption, seats beyond the plan), this measures how much
-- of that value you kept:
--   numerator   = TTM usage value from orgs with a renewal closed WON in the quarter
--   denominator = TTM usage value from ALL orgs with a renewal CLOSED in the quarter
--
-- ONE ROW PER ORG, NOT PER OPP. An org can have two closed renewal opps in one quarter:
-- next year's renewal closed early, or a lost upsell opp filed next to a won renewal.
-- Summing per opp counts that org's usage twice, and in the lost-upsell case puts the same
-- dollars in both the retained and the lost column. So opps are collapsed to orgs first,
-- and an org counts as retained if ANY of its renewal opps in the quarter was won.
--
-- TTM is PER ORG: each org's window is the 12 months ending at ITS (latest) renewal close
-- date, not one shared window for the whole cohort. A renewal that closed in week 1 of the
-- quarter and one that closed in week 13 are each measured over their own prior year.
--
-- Orgs with no usable org id are left out: their usage cannot be looked up.
--
-- usage_value here = (unit_price - unit_discount) * quantity. Swap in whichever value
-- measure your business reports on (net revenue, consumption units, seats in use).
--
-- ORG ID: a.org_id must be the account's OWN product org, not a parent/ultimate-parent id.
-- See "Configure your data source" in SKILL.md.
--
-- {{segment}} = the segment to report on ('All' unless you segment; see _segment.sql)
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

WITH renewal_cohort AS (
  SELECT
    o.id                          AS opp_id,
    TRY_CAST(a.org_id AS NUMBER)  AS org_id,
    o.close_date,
    o.is_closed,
    o.is_won
  FROM analytics.crm_opportunities o
  JOIN analytics.crm_accounts a ON o.account_id = a.id
  JOIN ({{opp_segment}}) s ON s.opp_id = o.id
  WHERE o.close_date >= '{{quarter_start}}'
    AND o.close_date <  '{{quarter_end}}'
    AND o.record_type = 'Renewal'
    AND s.segment = '{{segment}}'
    AND COALESCE(o.is_deleted, FALSE) = FALSE
    AND TRY_CAST(a.org_id AS NUMBER) IS NOT NULL
),
renewal_orgs AS (
  SELECT
    org_id,
    MAX(close_date)                AS close_date,
    MAX(IFF(is_won, 1, 0)) = 1     AS is_retained
  FROM renewal_cohort
  WHERE is_closed
  GROUP BY org_id
),
-- Broad window: 12 months before the earliest possible close (quarter_start) through the
-- latest possible close (quarter_end). The per-org join below trims to each org's window.
items AS (
  SELECT
    dc.organization_id                     AS org_id,
    fo.line_item_id,
    fo.activity_date,
    ANY_VALUE(fo.unit_price)               AS p,
    ANY_VALUE(COALESCE(fo.unit_discount, 0)) AS d,
    ANY_VALUE(fo.quantity)                 AS q
  FROM analytics.fact_orders fo
  JOIN analytics.dim_customers dc
    ON fo.org_unit_id = dc.org_unit_id
  WHERE fo.activity_date >= DATEADD('month', -12, DATE '{{quarter_start}}')
    AND fo.activity_date <  '{{quarter_end}}'
    AND (NOT dc.is_test_account OR dc.is_test_account IS NULL)
    AND fo.line_item_id IS NOT NULL
    AND dc.organization_id IN (SELECT org_id FROM renewal_orgs)
  GROUP BY dc.organization_id, fo.line_item_id, fo.activity_date
),
per_org AS (
  SELECT
    ro.org_id,
    ro.is_retained,
    COALESCE(SUM((i.p - i.d) * i.q), 0) AS ttm_usage_value
  FROM renewal_orgs ro
  LEFT JOIN items i
    ON i.org_id = ro.org_id
   AND i.activity_date >= DATEADD('month', -12, ro.close_date)
   AND i.activity_date <  ro.close_date
  GROUP BY ro.org_id, ro.is_retained
)
SELECT
  COUNT(*)                                          AS orgs_closed,
  COUNT_IF(is_retained)                             AS orgs_retained,
  ROUND(SUM(IFF(is_retained, ttm_usage_value, 0)))  AS retained_ttm_usage,
  ROUND(SUM(ttm_usage_value))                       AS total_closed_ttm_usage,
  ROUND(100.0
        * SUM(IFF(is_retained, ttm_usage_value, 0))
        / NULLIF(SUM(ttm_usage_value), 0), 1)       AS ttm_usage_retention_pct
FROM per_org;
