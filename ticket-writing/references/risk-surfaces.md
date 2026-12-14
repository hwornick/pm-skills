# Risk surfaces and verification reach: fill this in for your org

Step 1 of SKILL.md uses this file twice: to decide whether a change is safe to self-build, and to
decide whether the PM can verify it. Replace every `<placeholder>`. The examples in each row are
common starting points, not a recommendation for your codebase.

## Surfaces that stay with engineering

A change that touches one of these leans engineering even when it is small and the fix looks
obvious, because a wrong call is expensive, hard to see in review, or hard to undo. The PM can
still choose to take one on. Then the ticket says so, and the builder handoff uses the stronger
model (see `builder-handoff.md`).

| Surface | Why it's on the list | Where it lives in your code |
|---|---|---|
| Authentication, sessions, tokens | A mistake is a security incident, not a bug | `<paths>` |
| Access control and tenant scoping (who can see whose data) | Failures are silent and cross-customer | `<paths>` |
| Schema changes, migrations, data backfills | Hard to roll back once run | `<paths>` |
| Billing, seat or usage counts, the payment provider | Wrong numbers reach invoices | `<paths>` |
| Money math: pricing, tax, currency units | Small errors, real money | `<paths>` |
| Search or index queries | Behavior is hard to predict from the diff | `<paths>` |
| Public API or schema contracts | Other clients depend on the old shape | `<paths>` |
| `<your surface>` | `<why>` | `<paths>` |

Delete rows that don't apply and add your own. A good test for a new row: has a small, confident
change here ever caused an incident?

## Verification reach

"The PM can verify it themselves" is one of the four self-build criteria. Write down what that
means here, so the question isn't re-answered on every ticket.

- **Test environment:** `<name, URL pattern, how a branch gets deployed to it, and whether it can
  hold more than one branch at a time>`
- **What the PM can reach there:** `<apps, roles, and test accounts the PM has>`
- **What it doesn't have:** `<e.g. external integrations that aren't connected in staging: the
  accounting sync, the shipping-status provider, the chat integration>`
- **When staging can't show it:** `<the agreed alternative, e.g. production behind a flag limited
  to an internal account, or an engineer verifies that part>`

A change the PM can only verify through something on the "doesn't have" list is not a clean
self-build candidate. Either decide the alternative during the walkthrough (topic 7), or route that
piece to engineering.
