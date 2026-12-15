# Preflight signals (step 0)

`queries/00_data_quality_preflight.sql` returns one row per opp that tripped at least one of
the signal columns below. Step 0 of `SKILL.md` says what to do with the result. This file
explains each signal and where it misleads.

## Applied already, shown for review

- **Out of scope** (`out_of_scope_signal`): the opp has already left the counts, because its
  account country is not `home_country` or because an override moved it. This is the one
  move the skill makes without asking. Show these rows in their own table. To bring one back,
  add an override to your in-scope segment (`'All'` unless you segment).
- **Scope rule looks misconfigured** (`home_country_check`): set on out-of-scope rows when no
  account carries the exact `home_country` code, when a quarter or more of the opps would go
  out of scope, or when an account's country is written in another format or case. The rule
  is an exact string comparison, so `US` does not match `USA`, `us` or `United States`.
  Treat it as a stop: fix `home_country` or the rule, then rerun. If your business really
  does close a quarter of its opps outside the home market, the message is expected. Confirm
  it with the user once and carry on.

## Suggestions for the user to rule on

- **No usable segment** (`no_segment_signal`): the opp matches no rule in `_segment.sql`.
  Left alone it vanishes from every bucket: not a win, not a loss, not pending. Ask the user
  which segment it belongs in, or whether to exclude it. Only fires once you add your own
  segment rules.
- **Moved by a rule** (`segment_rule_signal`): a derived rule in `_segment.sql` (or, on a
  rerun, an override) put the opp in a different segment from the one the plain CRM field
  gives. These moves are already applied. List them so the user can name the exceptions.
- **Segment mismatch** (`segment_signals`): the CRM says one segment but the name says
  another (tagged Commercial, but named "… University" or "Department of …"). Only relevant
  if you segment.
- **Region mismatch**: counted as in scope, but something points outside your home market.
  Two columns, because they deserve different trust:
  - `region_signals_name`: the account or opp **name** has a country name, a demonym, or a
    `(UK)`-style suffix. Usually right.
  - `region_signals_notes`: the **loss text** names a country or says "international". Reps
    often record the region only in the notes, so scanning names alone misses real cases.
    But the notes match is noisy ("their supplier is in Germany" is not a German customer).
    Read the note before suggesting a change.

  Keyword matching has substring traps: a bare match on "India" also flags every account in
  Indiana, and "Mexico" flags New Mexico. The query handles those two. When you add a
  country, think about what else contains its name.
- **Test accounts** (`test_signals`): the test-account flag, or "test" as a whole word in
  the name. Exclude from all counts.
- **Duplicates and double counting** (`dupe_signals`): three different things.
  - The loss text says "duplicate", "dupe", or "created by mistake" (often a disqualified
    loss with a null or zero amount). Exclude the confirmed ones.
  - The account has **2+ opps of the same record type** in the quarter. For new logos that
    is usually a double-created opp. For renewals it is usually next year's renewal closed
    early (should it count once?) or a **lost upsell sitting next to a won renewal**.
  - A **lost renewal opp named like an upsell** ("upgrade", "expansion", "seat add"), even
    when the base renewal closed in a different quarter.

  The lost-upsell case matters most. Expansion opps often get filed under the renewal
  record type. When one is lost while the base plan renews, the CRM shows a lost renewal,
  and a report that takes it at face value announces a churned customer who is still paying.
  Ask the user whether to exclude the extra opp.
