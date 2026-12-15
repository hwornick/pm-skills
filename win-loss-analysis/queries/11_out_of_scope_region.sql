-- OPTIONAL. Opps the shared classification put in 'Out of scope' (by default: the account
-- country is not the home market), plus any the reviewer moved there in step 0.
-- Won, lost and pending opps with a close date in the quarter, one row each.
--
-- Use it to write the one-line out-of-scope note with account names. Its row counts per
-- bucket must equal the 'Out of scope' rows of 01_close_counts.sql. If they differ, one of
-- the two was rendered without the overrides file.
--
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}}, {{segment_overrides}} = used by _segment.sql

SELECT
  IFF(o.record_type = 'New Logo', 'Acquisition', 'Retention')          AS bucket,
  o.id                                                                 AS opp_id,
  a.name                                                               AS account_name,
  TRY_CAST(a.org_id AS NUMBER)                                         AS org_id,
  COALESCE(a.country_code, a.billing_country_code, a.billing_country)  AS country,
  CASE WHEN NOT o.is_closed THEN 'Pending' WHEN o.is_won THEN 'Won' ELSE 'Lost' END AS status,
  o.amount                                                             AS arr,
  o.close_date,
  o.lost_reason_code                                                   AS lost_reason_picklist,
  o.reason_for_win_loss,
  o.opportunity_notes,
  a.churn_notes
FROM analytics.crm_opportunities o
LEFT JOIN analytics.crm_accounts a ON o.account_id = a.id
JOIN ({{opp_segment}}) s ON s.opp_id = o.id
WHERE o.close_date >= '{{quarter_start}}'
  AND o.close_date <  '{{quarter_end}}'
  AND o.record_type IN ('New Logo', 'Renewal')
  AND COALESCE(o.is_deleted, FALSE) = FALSE
  AND s.segment = 'Out of scope'
ORDER BY bucket, status, a.name;
