-- Close counts for the quarter: one row per segment x bucket, where bucket is
-- Acquisition (new logos) or Retention (renewals).
-- Win rate denominator includes pending (close date in the quarter, not yet closed).
--
-- segment comes from _segment.sql (inlined by scripts/render_sql.py), with the step-0
-- overrides already applied. Rows you will see:
--   'All' (or your own segment names)  -> fill the report
--   'Out of scope'                     -> the one-line out-of-scope note (cross-check with 11)
--   'Unclassified'                     -> matched no segment rule. Should be absent after
--                                         step 0. If present, stop and ask.
-- 'Excluded' opps (step-0 exclusions) are dropped here.
--
-- {{quarter_start}} (inclusive), {{quarter_end}} (exclusive) = quarter bounds,
--   e.g. Q1 2026 -> 2026-01-01 / 2026-04-01
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

WITH opps AS (
  SELECT
    o.id,
    o.record_type,
    o.is_closed,
    o.is_won,
    o.amount,
    s.segment
  FROM analytics.crm_opportunities o
  JOIN ({{opp_segment}}) s ON s.opp_id = o.id
  WHERE o.close_date >= '{{quarter_start}}'
    AND o.close_date <  '{{quarter_end}}'
    AND o.record_type IN ('New Logo', 'Renewal')
    AND COALESCE(o.is_deleted, FALSE) = FALSE
),
classified AS (
  SELECT
    COALESCE(segment, 'Unclassified') AS segment,
    CASE
      WHEN record_type = 'New Logo' THEN 'Acquisition'
      WHEN record_type = 'Renewal'  THEN 'Retention'
    END AS bucket,
    is_closed, is_won, amount
  FROM opps
  WHERE COALESCE(segment, 'Unclassified') <> 'Excluded'
)
SELECT
  segment,
  bucket,
  COUNT_IF(is_closed AND is_won)         AS wins,
  COUNT_IF(is_closed AND NOT is_won)     AS losses,
  COUNT_IF(NOT is_closed)                AS pending,
  COUNT(*)                               AS total,
  ROUND(100.0 * COUNT_IF(is_closed AND is_won) / NULLIF(COUNT(*), 0), 0) AS win_rate_pct,
  ROUND(SUM(IFF(is_closed AND is_won,     amount, NULL)), 0) AS won_arr,
  ROUND(SUM(IFF(is_closed AND NOT is_won, amount, NULL)), 0) AS lost_arr,
  ROUND(SUM(IFF(NOT is_closed,            amount, NULL)), 0) AS pending_arr
FROM classified
GROUP BY segment, bucket
ORDER BY
  CASE segment WHEN 'Out of scope' THEN 2 WHEN 'Unclassified' THEN 3 ELSE 1 END,
  segment,
  CASE bucket WHEN 'Acquisition' THEN 1 ELSE 2 END;
