-- Per-opp data for the "Renewals" sheet of the raw-data spreadsheet.
-- One row per Renewal opp closed in the quarter (won + lost) PLUS pending
-- renewal opps whose close_date falls in the quarter. Pending rows are included
-- so the spreadsheet captures the full quarterly pipeline.
--
-- segment comes from _segment.sql, so step-0 overrides are already applied: excluded opps
-- are dropped and reclassified opps show their corrected segment. Out-of-scope opps stay
-- in the sheet, labeled.
--
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

SELECT
  a.name                                    AS account_name,
  TRY_CAST(a.org_id AS NUMBER)              AS org_id,
  COALESCE(s.segment, 'Unclassified')       AS segment,
  o.amount                                  AS amount,
  o.stage_name                              AS stage,
  u.name                                    AS opportunity_owner,
  o.close_date,
  a.churn_notes,
  o.next_step
FROM analytics.crm_opportunities o
LEFT JOIN analytics.crm_accounts a ON o.account_id = a.id
JOIN ({{opp_segment}}) s           ON s.opp_id = o.id
LEFT JOIN analytics.crm_users    u ON o.owner_id  = u.user_id
WHERE o.close_date >= '{{quarter_start}}'
  AND o.close_date <  '{{quarter_end}}'
  AND o.record_type = 'Renewal'
  AND COALESCE(o.is_deleted, FALSE) = FALSE
  AND COALESCE(s.segment, 'Unclassified') <> 'Excluded'
ORDER BY a.name;
