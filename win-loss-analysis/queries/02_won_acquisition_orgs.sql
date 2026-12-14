-- Resolves the list of organization ids for won acquisition (New Logo) opps in the quarter.
-- This is the cohort the product-usage and subscription rollups (03, 03b, 04) are built on.
-- Run it when you want to eyeball the cohort or build drill-down links.
--
-- ORG ID: a.org_id must be the account's OWN product org, not a parent/ultimate-parent id
-- (see "Configure your data source" in SKILL.md).
--
-- {{segment}} = the segment to report on ('All' unless you segment; see _segment.sql)
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

WITH won_opps AS (
  SELECT DISTINCT
    o.id                            AS opp_id,
    o.account_id,
    a.name                          AS account_name,
    a.org_id                        AS org_id_text,
    TRY_CAST(a.org_id AS NUMBER)    AS org_id
  FROM analytics.crm_opportunities o
  JOIN analytics.crm_accounts a
    ON o.account_id = a.id
  JOIN ({{opp_segment}}) s ON s.opp_id = o.id
  WHERE o.close_date >= '{{quarter_start}}'
    AND o.close_date <  '{{quarter_end}}'
    AND o.is_closed = TRUE
    AND o.is_won    = TRUE
    AND o.record_type = 'New Logo'
    AND s.segment = '{{segment}}'
    AND COALESCE(o.is_deleted, FALSE) = FALSE
)
SELECT * FROM won_opps ORDER BY account_name;
