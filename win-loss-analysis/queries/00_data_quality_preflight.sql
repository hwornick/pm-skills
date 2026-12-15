-- Data-quality preflight.
-- Scans every closed + pending opp in the quarter for records that would silently distort
-- the counts if left alone. Returns one row per flagged opp with the matched signal(s).
-- The orchestrator surfaces this list to the user and WAITS for confirmation before
-- applying any override or exclusion. Nothing here is auto-applied.
--
-- Signal columns:
--   no_segment_signal    — the opp matches no segment rule, so it would vanish from every
--                          bucket (not a win, not a loss, not pending).
--   segment_rule_signal  — a derived rule or an override in _segment.sql put the opp
--                          somewhere other than where the plain CRM rules would.
--   segment_signals      — the CRM says one segment, but the account/opp name implies another.
--                          Example below: a commercial / public-sector split, where names like
--                          "University", "Hospital", ".edu", "Department of" imply public
--                          sector or education. Swap the label and keyword list for your own
--                          segments. Inert until _segment.sql produces a 'Commercial' value.
--   region_signals_name  — in scope, but the account/opp NAME points outside the home market
--                          (country name, demonym, "(UK)"-style suffix). High confidence.
--   region_signals_notes — in scope, but the LOSS TEXT mentions a country or "international".
--                          Noisy: "their supplier is in Germany" is not a German customer.
--                          Read the note before suggesting a change.
--   out_of_scope_signal  — NOT a suggestion: this opp has ALREADY left the counts, because the
--                          country rule in _segment.sql (or an override) put it out of scope.
--                          It is the one move the skill makes without asking, so every such
--                          opp is listed here for the reviewer to veto. These rows sort last.
--   home_country_check   — LOUD. Set on out-of-scope rows when the scope rule itself looks
--                          misconfigured: no account carries the exact home_country code, a
--                          quarter or more of the opps are out of scope, or this account's
--                          country is written in another format ("USA" or "United States"
--                          when home_country is "US", or a different case). A format mismatch
--                          would otherwise drop most of the quarter without an error.
--   test_signals         — test accounts that inflate counts (usually zero ARR).
--   dupe_signals         — possible duplicates or double counting: the notes say so, or the
--                          account has 2+ opps of the same record type in the quarter, or a
--                          lost renewal opp is named like an upsell.
--
-- {{quarter_start}}, {{quarter_end}} = quarter bounds
-- {{home_country}} = your home-market country code, e.g. US, written exactly as the CRM
--   stores it (used by _segment.sql and by home_country_check below)
-- {{segment_overrides}} = step-0 decisions so far; empty on the first run. Rerun with the
--   file once the reviewer has decided: excluded opps drop out (and stop counting toward
--   the 2+ opps check) and resolved opps stop showing no_segment_signal.
--
-- Regex dialect: REGEXP_LIKE here must match the WHOLE string (Snowflake semantics), hence
-- the leading and trailing ".*". Word boundaries are spelled out as [^A-Z] instead of \b
-- because \b support varies by engine. Test one known row in yours before trusting a clean run.

WITH opps AS (
  SELECT
    o.id                     AS opp_id,
    o.name                   AS opp_name,
    o.record_type,
    o.is_closed,
    o.is_won,
    o.amount,
    a.id                     AS account_id,
    a.name                   AS account_name,
    s.segment,
    s.crm_segment,
    COALESCE(a.country_code, a.billing_country_code) AS country_code,
    a.is_test_account,
    -- Whitespace is collapsed so multi-line notes behave as one line for the patterns below.
    UPPER(REGEXP_REPLACE(COALESCE(a.name, '') || ' ' || COALESCE(o.name, ''), '\\s+', ' '))                             AS name_text,
    UPPER(REGEXP_REPLACE(COALESCE(o.reason_for_win_loss, '') || ' ' || COALESCE(o.opportunity_notes, ''), '\\s+', ' ')) AS loss_text,
    -- An opp with no account is its own group, so orphans don't look like duplicates of each other.
    COUNT(*) OVER (PARTITION BY COALESCE(o.account_id, o.id), o.record_type)               AS opps_same_type_on_account,
    COUNT_IF(o.is_closed AND o.is_won)
             OVER (PARTITION BY COALESCE(o.account_id, o.id), o.record_type)               AS won_same_type_on_account,
    -- Quarter-wide totals for home_country_check.
    COUNT(*) OVER ()                                                                       AS opps_total,
    COUNT_IF(s.segment = 'Out of scope') OVER ()                                           AS opps_out_of_scope,
    COUNT_IF(COALESCE(a.country_code, a.billing_country_code) = '{{home_country}}') OVER () AS opps_on_home_code
  FROM analytics.crm_opportunities o
  LEFT JOIN analytics.crm_accounts a ON o.account_id = a.id
  JOIN ({{opp_segment}}) s ON s.opp_id = o.id
  WHERE o.close_date >= '{{quarter_start}}'
    AND o.close_date <  '{{quarter_end}}'
    AND o.record_type IN ('New Logo', 'Renewal')
    AND COALESCE(o.is_deleted, FALSE) = FALSE
    AND COALESCE(s.segment, 'Unclassified') <> 'Excluded'
),
-- The region keyword list is written once and applied to two texts: the names and the notes.
region_scan AS (
  SELECT opp_id, 'name'  AS src, name_text AS t FROM opps WHERE COALESCE(segment, 'Unclassified') <> 'Out of scope'
  UNION ALL
  SELECT opp_id, 'notes' AS src, loss_text AS t FROM opps WHERE COALESCE(segment, 'Unclassified') <> 'Out of scope'
),
region_hits AS (
  SELECT
    opp_id,
    src,
    -- The parenthetical-suffix regex is an explicit allowlist of country codes. Leave out
    -- codes that collide with your home market's state/province abbreviations (for a US
    -- home market: CA, IL, IN, DE read as states far more often than countries) and rely
    -- on the country-name lines for those countries instead.
    --
    -- Substring traps to keep in mind when you add a country: a bare LIKE '%INDIA%' also
    -- matches "Indiana", and '%MEXICO%' matches "New Mexico". Both are handled below.
    NULLIF(ARRAY_TO_STRING(ARRAY_COMPACT(ARRAY_CONSTRUCT(
      IFF(REGEXP_LIKE(t, '.*\\((UK|GB|FR|JP|KR|CN|SG|CH|NL|BR|MX|AU|NZ|BE|SE|NO|DK|FI|ES|IT|AT|PL|IE|TW|HK|AE|ZA)\\).*'),
          'country-code suffix', NULL),
      IFF(t LIKE '%CANADA%' OR t LIKE '%CANADIAN%',                               'Canada',      NULL),
      IFF(t LIKE '%GERMANY%' OR t LIKE '%GERMAN %',                               'Germany',     NULL),
      IFF(t LIKE '%FRANCE%' OR t LIKE '%FRENCH %',                                'France',      NULL),
      IFF(t LIKE '%UNITED KINGDOM%' OR t LIKE '%ENGLAND%' OR t LIKE '%BRITISH %'
          OR REGEXP_LIKE(t, '(.*[^A-Z])?UK([^A-Z].*)?'),                          'UK',          NULL),
      IFF(t LIKE '%ISRAEL%',                                                      'Israel',      NULL),
      IFF(REGEXP_LIKE(t, '.*INDIA([^N].*)?') OR REGEXP_LIKE(t, '.*INDIAN([^A].*)?'), 'India',    NULL),
      IFF(t LIKE '%JAPAN%',                                                       'Japan',       NULL),
      IFF(t LIKE '%KOREA%',                                                       'Korea',       NULL),
      IFF(t LIKE '%CHINA%' OR t LIKE '%CHINESE%',                                 'China',       NULL),
      IFF(t LIKE '%SINGAPORE%',                                                   'Singapore',   NULL),
      IFF(t LIKE '%AUSTRALIA%',                                                   'Australia',   NULL),
      IFF(t LIKE '%SWITZERLAND%' OR t LIKE '%SWISS %',                            'Switzerland', NULL),
      IFF(t LIKE '%NETHERLANDS%' OR t LIKE '%DUTCH %',                            'Netherlands', NULL),
      IFF(t LIKE '%SPAIN%' OR t LIKE '%SPANISH %',                                'Spain',       NULL),
      IFF(t LIKE '%ITALY%' OR t LIKE '%ITALIAN %',                                'Italy',       NULL),
      IFF(t LIKE '%SWEDEN%' OR t LIKE '%NORWAY%' OR t LIKE '%DENMARK%' OR t LIKE '%FINLAND%', 'Nordics', NULL),
      IFF(t LIKE '%BELGIUM%',                                                     'Belgium',     NULL),
      IFF(t LIKE '%MEXICO%' AND t NOT LIKE '%NEW MEXICO%',                        'Mexico',      NULL),
      IFF(t LIKE '%BRAZIL%',                                                      'Brazil',      NULL),
      IFF(src = 'notes' AND (t LIKE '%INTERNATIONAL%' OR REGEXP_LIKE(t, '(.*[^A-Z])?INTL([^A-Z].*)?')),
          '"international"', NULL)
    )), ', '), '') AS signals
  FROM region_scan
),
region AS (
  SELECT
    opp_id,
    MAX(IFF(src = 'name',  signals, NULL)) AS region_signals_name,
    MAX(IFF(src = 'notes', signals, NULL)) AS region_signals_notes
  FROM region_hits
  GROUP BY opp_id
),
flagged AS (
  SELECT
    o.opp_id, o.account_id, o.account_name, o.opp_name, o.record_type,
    o.segment, o.crm_segment, o.country_code, o.is_closed, o.is_won, o.amount,

    -- No usable segment: lands in no bucket until someone decides.
    IFF(o.segment IS NULL, 'matches no segment rule', NULL) AS no_segment_signal,

    -- Moved by a derived rule or an override: listed so the reviewer can catch exceptions.
    IFF(o.segment IS NOT NULL AND o.crm_segment IS NOT NULL
        AND o.segment <> o.crm_segment AND o.segment <> 'Out of scope',
        'CRM rules say ' || o.crm_segment || ', final segment is ' || o.segment, NULL) AS segment_rule_signal,

    -- Segment signal (only for opps the CRM rules put in 'Commercial' — adapt the label).
    -- Add the agency and institution acronyms that matter in your market.
    CASE WHEN o.crm_segment = 'Commercial' THEN
      NULLIF(ARRAY_TO_STRING(ARRAY_COMPACT(ARRAY_CONSTRUCT(
        IFF(o.name_text LIKE '%UNIVERSITY%',      'university',     NULL),
        IFF(o.name_text LIKE '%COLLEGE%',         'college',        NULL),
        IFF(o.name_text LIKE '% SCHOOL%' OR o.name_text LIKE 'SCHOOL %', 'school', NULL),
        IFF(o.name_text LIKE '%ACADEMY%',         'academy',        NULL),
        IFF(o.name_text LIKE '%HOSPITAL%',        'hospital',       NULL),
        IFF(o.name_text LIKE '%MEDICAL CENTER%' OR o.name_text LIKE '%MEDICAL CENTRE%', 'medical center', NULL),
        IFF(o.name_text LIKE '%HEALTH SYSTEM%',   'health system',  NULL),
        IFF(o.name_text LIKE '%DEPARTMENT OF%',   'department of',  NULL),
        IFF(o.name_text LIKE '%MINISTRY OF%',     'ministry of',    NULL),
        IFF(o.name_text LIKE '%NATIONAL LAB%',    'national lab',   NULL),
        IFF(o.name_text LIKE '%STATE OF %' OR o.name_text LIKE '%COUNTY OF %' OR o.name_text LIKE '%CITY OF %', 'state/county/city of', NULL),
        IFF(o.name_text LIKE '%.EDU%',            '.edu',           NULL),
        IFF(o.name_text LIKE '%FOUNDATION%',      'foundation (low confidence)', NULL)
      )), ', '), '')
    END AS segment_signals,

    r.region_signals_name,
    r.region_signals_notes,

    -- Already out of scope: listed so the one automatic move is visible before step 1.
    IFF(o.segment = 'Out of scope',
        IFF(COALESCE(o.country_code, '{{home_country}}') <> '{{home_country}}',
            'left the counts: account country is ' || o.country_code,
            'left the counts: moved by an override'),
        NULL) AS out_of_scope_signal,

    -- Is the scope rule misconfigured? See the header.
    CASE WHEN o.segment = 'Out of scope'
          AND (o.opps_on_home_code = 0
               OR 100.0 * o.opps_out_of_scope / o.opps_total >= 25
               OR LENGTH(o.country_code) <> LENGTH('{{home_country}}')
               OR (UPPER(o.country_code) = UPPER('{{home_country}}') AND o.country_code <> '{{home_country}}'))
      THEN 'CHECK THE home_country FORMAT: ' || ROUND(100.0 * o.opps_out_of_scope / o.opps_total)
           || '% of opps (' || o.opps_out_of_scope || ' of ' || o.opps_total || ') would go out of scope; '
           || o.opps_on_home_code || ' carry the exact code "{{home_country}}"; this account has "'
           || COALESCE(o.country_code, '(blank)') || '"'
    END AS home_country_check,

    -- Test-account signal
    NULLIF(ARRAY_TO_STRING(ARRAY_COMPACT(ARRAY_CONSTRUCT(
      IFF(COALESCE(o.is_test_account, FALSE),                            'test-account flag', NULL),
      IFF(REGEXP_LIKE(o.name_text, '(.*[^A-Z])?TEST([^A-Z].*)?'),        '"test" in name',    NULL)
    )), ', '), '') AS test_signals,

    -- Duplicate / double-counting signal
    NULLIF(ARRAY_TO_STRING(ARRAY_COMPACT(ARRAY_CONSTRUCT(
      IFF(o.loss_text LIKE '%DUPLICATE%' OR REGEXP_LIKE(o.loss_text, '(.*[^A-Z])?DUPES?([^A-Z].*)?'),
          'notes say duplicate', NULL),
      IFF(o.loss_text LIKE '%DIDN''T MEAN TO%' OR o.loss_text LIKE '%DID NOT MEAN TO%'
          OR o.loss_text LIKE '%CREATED BY MISTAKE%',
          'notes say created by mistake', NULL),
      IFF(o.opps_same_type_on_account > 1,
          o.opps_same_type_on_account || ' ' || o.record_type || ' opps on this account this quarter'
          || IFF(o.record_type = 'Renewal' AND o.won_same_type_on_account > 0 AND o.is_closed AND NOT o.is_won,
                 ' (this lost one sits next to a won renewal: likely a lost upsell, not churn)', ''),
          NULL),
      IFF(o.record_type = 'Renewal' AND o.is_closed AND NOT o.is_won
          AND REGEXP_LIKE(UPPER(COALESCE(o.opp_name, '')), '.*(UPGRADE|UPSELL|EXPANSION|ADD-ON|ADD ON|SEAT ADD).*'),
          'lost renewal opp named like an upsell: check whether the base renewal was won', NULL)
    )), ', '), '') AS dupe_signals
  FROM opps o
  LEFT JOIN region r ON r.opp_id = o.opp_id
)
SELECT *
FROM flagged
WHERE no_segment_signal    IS NOT NULL
   OR segment_rule_signal  IS NOT NULL
   OR segment_signals      IS NOT NULL
   OR region_signals_name  IS NOT NULL
   OR region_signals_notes IS NOT NULL
   OR out_of_scope_signal  IS NOT NULL
   OR test_signals         IS NOT NULL
   OR dupe_signals         IS NOT NULL
ORDER BY IFF(out_of_scope_signal IS NULL, 0, 1), record_type, account_name;
