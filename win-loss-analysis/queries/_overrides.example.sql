-- Step-0 decisions for ONE quarter, as CASE branches. Copy this file to your working
-- directory, replace the examples with the rows the reviewer confirmed, and pass it to
-- every query:  segment_overrides=@/path/to/overrides.sql
--
-- Each line must be a complete "WHEN <condition> THEN '<segment>'" branch. Use the alias
-- o for the opportunity (a for the account is also available). Valid targets are
-- 'Excluded', 'Out of scope', and your own segment names ('All' unless you segment).
-- Keep the trailing comment: it is the audit trail for why the opp moved. Leave semicolons
-- out of it, since some query runners split statements on them even inside a comment.

WHEN o.id IN ('OPP-0001', 'OPP-0002') THEN 'Excluded'       -- test account, and a duplicate of OPP-0003
WHEN o.id = 'OPP-0004'               THEN 'Out of scope'   -- notes say the buyer is outside the home market
WHEN o.id = 'OPP-0005'               THEN 'Segment B'      -- CRM segment blank; reviewer confirmed Segment B
