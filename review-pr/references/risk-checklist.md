# Risk checklist

Questions to ask of every PR, after the general code-review tool has run. Check every item that
applies to the diff; skip the ones that clearly don't.

**How to read this file.** The categories are a starter set, ordered roughly by how often they
produced a finding that mattered in practice. The examples are invented (Acme Co, made-up ticket keys) and
only show the shape of the problem. The real value comes from the last section, "Your incidents":
every time a human reviewer or production catches something the AI review passed, add it there as
a question. A checklist grown from your own misses beats any generic one within a few weeks.

## 1. Concurrency, idempotency, state machines

Usually the highest-value category, and the one generic review tools miss most, because the bug
isn't on any single line.

- **Check-then-act without a lock.** The code reads a status, decides, then writes, and another
  request or job can change the status in between.
  - Synthetic example: Acme Co's "redeem code" endpoint checks that a single-use discount code is
    unused, then marks it used in a second statement. Two requests that arrive together both pass
    the check, and the code is redeemed twice.
- **Lost updates on a shared blob.** A JSON or settings column written back whole from a copy
  loaded earlier overwrites whatever another writer saved in between.
- **State that lives only in a cache.** Job or run progress kept only in an in-memory store is
  gone after a flush or restart. What is left stuck, and does anything recover it?
- **Retries and duplicate dispatch.** Is the job idempotent if it runs twice? Can a reader see a
  half-written batch (an export that reads rows while another job is still enriching them)?
- **Request guards on routes (dedupe, throttle, idempotency keys), in two directions.** Tests often
  run with these guards off or with a mocked request, so they show neither problem.
  - The PR newly calls an endpoint, or calls it more often (a flow that fires the same request
    twice, a screen that re-fetches after a state change): open the route's guard list. Will a
    legitimate second call now be rejected?
  - The PR edits a route group's guard list, even as a side effect of adding one route: every
    route in that group changes behavior. Check what each caller does under the new rules.
  - Dormant configuration is a trap: a limit or guard that never took effect looks like dead
    weight, and a cleanup that corrects it turns it on for everything it covers.
    - Synthetic example: a rate limit on Acme Co's export routes sat under a misspelled settings
      key, so it never applied. A config tidy-up fixes the key, and a partner's nightly sync, which
      makes many calls a minute, starts getting rejected.

## 2. Parity with the reference implementation, and regressions elsewhere

- **Ports and "do it like X".** When the ticket says to reuse or copy existing logic, open the
  original and list every rule it applies. Then list which ones the new code leaves out.
  - Synthetic example: PROJ-140 asks for a mobile "next available slot" card that uses "the same
    availability rules as the calendar page". The calendar page also skips public holidays and
    applies a per-location override. The new card does neither, so the two screens disagree.
- **Shared components, utils, services and API types.** Grep every caller. Does each one keep its
  behavior? A new option should default to the old behavior.
- **Feature flags.** With the flag off, behavior must be exactly as before.

## 3. Authorization and tenancy

- Every new query, mutation, RPC or endpoint is scoped to the caller's tenant (account, workspace,
  organization). Look for lookups that scan across tenants.
- New permission surfaces (delegation, approval steps, admin-only actions): who can do it, and
  does the check run on the server, not only in the UI?
- Identifier types. Public ids and internal ids are easy to confuse when one is a UUID and the
  other numeric, and a third-party service (feature flags, analytics) may key users by yet another
  id. Is the right one passed at each boundary?

## 4. Cross-service contracts

- Model classes, RPC fields and API types match on both sides of a boundary. Two services often
  have a class with the same name and different fields; returning one where the other is expected
  fails only at runtime.
- New required constructor arguments or parameters break existing callers and tests.
- String normalization at boundaries: case, whitespace, Unicode vs. punycode domains, codes with
  and without separators. Two forms of the same value can fail to match, or two different values
  can collide.

## 5. Regressions introduced by merging from the base branch

- When the base branch was merged into the PR branch, diff what came in against the PR's files.
  Did the conflict resolution drop a fix that landed on the base branch in the meantime?
  - Synthetic example: while PROJ-141 was open, a fix landed on main in the same list component.
    The merge kept the PR's version of the block, and the fix silently disappeared.
- Say whether anything already tested on staging needs a re-run because of the merge.

## 6. Dates, times, business days

- Which clock is "today"? The server's time zone, the tenant's and the browser's can be three
  different dates. A date check for a tenant (a window that opens or closes, a cutoff) must use
  the tenant's date.
- Day boundaries, weekends, holidays, daylight-saving transitions, and the time zone a displayed
  deadline is shown in.

## 7. Money and units

- Know which fields hold minor units (cents) and which hold decimal amounts; codebases often mix
  the two across tables and external APIs. Check every arithmetic and display path that crosses
  from one to the other.
- Currency and rounding: don't assume a single currency unless the product truly has one. Where
  is rounding applied, and is it applied once?
- This category rarely shows up in automated reviews. It's cheap to check and costly to miss.

## 8. Performance

- A function wrapped around an indexed column in a filter (lower-casing, casting, date
  truncation) defeats the index.
- N+1 queries in resolvers and list endpoints; unbounded or cross-tenant scans; missing
  pagination.
- Frontend: an extra network request per row in a long list, and heavy work in computed values
  that re-run on every render.

## 9. Tests that would catch a regression

- The new risky branch is actually executed in a test, not fully mocked out. A test that mocks
  the query it's meant to cover proves nothing about the query.
- A fix has a regression test that would fail if the fix were reverted.
- Time-dependent tests pin the clock; there's no unmocked "now".
- Only raise a missing test when it would let a real regression through. "Add a test for X" for a
  trivial getter is noise.
- The other direction counts too: flag low-value tests worth deleting, such as one that only
  checks an argument toggle or a pass-through. One Recommended comment listing them is enough.

## 10. AI-code smells (what human reviewers push back on)

Patterns that coding agents produce and that pass a general AI review, because each line is
locally reasonable. Human reviewers reject them. This section is the single list for both agents:
the reviewer raises each as **Recommended**, with the line, and the builder runs the same list
over its own diff before committing.

- **Fallback code that does nothing.** A null-coalescing default, an `|| default`, a
  read-with-fallback helper, or a wrapper for a case no caller produces. Check what the callers
  and services actually pass before flagging (or before writing it). If the case can't happen, the
  fallback hides bugs and adds reading time.
  - Exception: some framework idioms look like a no-op and aren't, such as an accessor that is
    needed for reactivity or lazy loading. When you learn one the hard way, record it under "Your
    incidents" so neither agent removes or flags it again.
- **Logic in templates.** A condition with more than a couple of terms in a view template belongs
  in a named, testable property or function in the component.
- **Workarounds of the PR's own code.** A faked object, a patched method, or a util called in a
  way it wasn't built for, to get the behavior the PR needs. Suggest an explicit option on the
  util instead.
- **Comments that restate.** Comments that repeat the code, the ticket, the design spec (sizes,
  colors, "label is 20px tall") or a component's argument list. The ticket and the PR description
  carry the spec. A comment earns its place only with a non-obvious *why*: a value that mirrors
  another system (with its file), a time-zone or framework quirk, a workaround.
- **One test per argument.** Tests of trivial toggles and pass-through arguments. Good tests cover
  the ticket's states, its edge cases and the regressions a reviewer would worry about.

## 11. Data and migrations

Rare in automated reviews, but required whenever the diff touches them.

- Migrations: reversible, safe on large tables (locks, backfills in batches), and ordered
  correctly against the deploy of the code that reads the new column.
- Analytics events and exported data: names and properties unchanged unless the ticket says so.
  Downstream models and dashboards depend on them, and nothing in the app's tests will fail when
  they break.

## 12. Accessibility and lint

Only when tied to a real failure:

- a rule your accessibility lint actually enforces (so CI will fail);
- keyboard or screen-reader users locked out of a function (a hover-only popover, a control with
  no focus state or name).

Skip comments like "could document an invariant".

## What reviewers found noisy

Leave all of these out. Each one was tried by some review bot and taught people to skim:

- praise and "positives";
- long recaps of the PR's metadata;
- fun facts and badges;
- low-severity documentation suggestions;
- "Required" labels on test-only nits;
- many small edge-case comments for inputs that can't realistically occur.

## Your incidents

**Add to this section after every miss.** When a human reviewer, staging or production catches
something the AI review passed, write it down as a question the reviewer can ask of a future diff.
Also record the opposite: comments people told you were noise.

Keep each entry short and concrete. Use your real PR and ticket references here; this copy is
yours and private.

```
### <category from above, or a new one>
- <The question to ask of a diff, phrased so it can be checked.>
  - Seen: <date>, <PR / ticket>. <What happened, in one or two lines. How it was caught.>
  - Don't flag when: <the legitimate case that looks the same, if there is one.>
```

A filled-in entry, invented, to show the level of detail:

```
### Parity with the reference implementation
- When a PR adds a new place that shows a price, does it apply the same discount rules as the
  cart, including the per-customer override?
  - Seen: 14 March, #1250 / PROJ-142. The new quote PDF showed list price to customers with an
    override. The AI review passed it; the owner caught it on staging with a test account that
    had an override.
  - Don't flag when: the screen shows list price on purpose (the public catalog), and the
    ticket says so.
```

When an entry has proved itself a few times, promote it into the matching category above and
delete the incident. A checklist only stays useful if it stays short enough to be read in full on
every review.
