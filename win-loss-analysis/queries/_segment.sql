-- Shared classification: one row per New Logo / Renewal opp with a close date in the quarter,
-- and the ONE segment that opp belongs to. Every other query inlines this file as a derived
-- table wherever it says "JOIN (opp_segment placeholder) s" (scripts/render_sql.py does the
-- inlining), so a rule or an override written here moves an opp in every count, cohort,
-- loss-text and spreadsheet query at once. Do not copy these rules into another query.
--
-- segment values:
--   'All'           the default single segment (this report is segment-agnostic out of the box)
--   'Out of scope'  outside the market you report on (here: account country is not home_country).
--                   Listed in one reporting line, never analyzed.
--   'Excluded'      step-0 exclusions: test accounts, duplicates, anything the reviewer drops.
--                   Only an override can produce it. Every query drops these rows.
--   NULL            matched no rule. Shows up as 'Unclassified' in 01 and must be resolved
--                   in step 0. Cannot happen with the default single-segment rule.
--
-- TO SEGMENT YOUR MARKET: replace the "WHEN TRUE THEN 'All'" line in BOTH case expressions
-- with your own rules, most specific first, and leave no catch-all at the end. An opp that
-- matches nothing should fall through to NULL so the preflight makes someone decide. Example:
--     WHEN a.segment = 'Commercial'                     THEN 'Segment A'
--     WHEN a.segment IN ('Education', 'Public Sector')  THEN 'Segment B'
-- The first case expression may also hold DERIVED rules that deliberately disagree with the
-- CRM field. Put them above the plain CRM rules. Example: classify by what the customer
-- actually bought instead of by a picklist a rep filled in:
--     WHEN a.segment = 'Segment B' AND <the org's current plan is a Segment A plan>  THEN 'Segment A'
-- The second case expression (crm_segment) holds ONLY the plain CRM rules. The preflight
-- compares the two columns and lists every opp a derived rule or an override moved, so the
-- reviewer can catch the exceptions.
--
-- The segment_overrides placeholder is replaced with the step-0 decisions, written as CASE
-- branches (see _overrides.example.sql). They sit first, so they win over every rule.
-- Aliases available to rules and overrides: o = opportunity, a = account.
--
-- The 'Out of scope' line is the one rule that moves opps out of the counts without anyone
-- confirming it. The preflight lists every opp it moved (out_of_scope_signal) and checks that
-- home_country is written the way the CRM writes it (home_country_check): the comparison is
-- exact, so 'US' does not match 'USA' or 'us'. A blank country counts as in scope.
-- If you report on every market, delete the 'Out of scope' line. If the account country is
-- unreliable for one record type (new accounts are often created with a default country),
-- key that record type's rule on a field your reps actually maintain.

SELECT
  o.id                                                        AS opp_id,
  CASE
    {{segment_overrides}}
    WHEN COALESCE(a.country_code, a.billing_country_code, '{{home_country}}') <> '{{home_country}}' THEN 'Out of scope'
    WHEN TRUE THEN 'All'
  END                                                         AS segment,
  CASE
    WHEN TRUE THEN 'All'
  END                                                         AS crm_segment
FROM analytics.crm_opportunities o
LEFT JOIN analytics.crm_accounts a ON o.account_id = a.id
WHERE o.close_date >= '{{quarter_start}}'
  AND o.close_date <  '{{quarter_end}}'
  AND o.record_type IN ('New Logo', 'Renewal')
  AND COALESCE(o.is_deleted, FALSE) = FALSE
