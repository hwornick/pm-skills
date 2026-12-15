-- Won + lost logos with industry/description signals, for company research (step 4.5) and
-- the vertical-analysis appendix (step 8).
-- One row per closed-won or closed-lost New Logo opp in the quarter.
-- Returns every in-scope segment with a segment column: filter to the segment you are
-- writing up. Excluded and out-of-scope opps are dropped.
--
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

SELECT
  o.id                       AS opp_id,
  a.name                     AS account_name,
  o.is_won,
  COALESCE(s.segment, 'Unclassified') AS segment,
  o.amount                   AS arr,
  o.industry,
  o.product_info,
  o.biggest_pain_point,
  o.description              AS opp_description,
  o.current_process,
  o.incumbent_system,
  a.industry_category        AS account_category,
  a.sub_category             AS account_sub_category,
  a.account_focus
FROM analytics.crm_opportunities o
JOIN analytics.crm_accounts a ON o.account_id = a.id
JOIN ({{opp_segment}}) s ON s.opp_id = o.id
WHERE o.close_date >= '{{quarter_start}}'
  AND o.close_date <  '{{quarter_end}}'
  AND o.is_closed = TRUE
  AND o.record_type = 'New Logo'
  AND COALESCE(o.is_deleted, FALSE) = FALSE
  AND COALESCE(s.segment, 'Unclassified') NOT IN ('Excluded', 'Out of scope')
ORDER BY o.is_won DESC, a.name;
