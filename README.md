# pm-skills

A small collection of **Claude Code / Agent skills** for product-management work. Each is a
self-contained skill (a `SKILL.md` plus its supporting scripts, queries, and references)
that encodes a real, hard-won workflow, not a toy demo.

These are genericized versions of skills I built and use. The methodology is intact; the
company-specific schema, names, and numbers have been replaced with placeholders you map to
your own stack.

## The skills

| Skill | What it does |
|---|---|
| [**pr-summary**](pr-summary/) | Summarizes a repo's merged PRs over a date range into a plain-English rollup of what shipped, grouped by product initiative. Built for PMs/execs: describes the work, leaving value and positioning to the reader. |
| [**win-loss-analysis**](win-loss-analysis/) | Assembles a quarterly win/loss report from a CRM + data warehouse: a data-quality preflight, win rates and ARR for Acquisition and Retention, product-adoption and usage-retention rollups, and loss-theme analysis that gets past the picklist (and, optionally, into each churned customer's account notes) to the real *why*. |
| [**feature-request-digest**](feature-request-digest/) | Turns an issue tracker's feature-request activity into a monthly digest: ranked themes, the customers (and account value) behind each, and cross-cycle trend tracking. Runs on demand or on a schedule. |
| [**feature-request-intake**](feature-request-intake/) | Takes one customer request from a sales paraphrase to a decision: separates the need from the proposed solution, checks claims against the code, traces downstream impact, and recommends Ship / Split / Discuss, then records it once on the right feedback ticket. Hands the delivery ticket to **ticket-writing**. |
| [**jira-triage**](jira-triage/) | Triages a few hundred open Jira tickets from any JQL query into urgent / important / backlog / close / ignore, using parallel subagents for the per-ticket reading, and proves every ticket made it into the report. |
| [**ticket-writing**](ticket-writing/) | Writes a ticket for the reader who will actually pick it up: an engineering ticket (the problem and the customer's view, never a prescribed fix) or a self-build ticket (every decision settled up front through a requirements walkthrough, so a builder agent never has to ask). Covers independently mergeable sub-tasks and a three-layer staging-test gate. |
| [**ticket-to-pr-builder**](ticket-to-pr-builder/) | The builder half of an AI "software factory": one agent session takes one ticket from the first commit to the merge (Draft PR, a fresh independent reviewer, review triage, CI fixes, and a risk-based call on whether a human must test it first). |
| [**ai-pr-reviewer**](ai-pr-reviewer/) | The reviewer half: an independent review of one PR against its ticket, with effort scaled to risk, a verdict kept separate from merge risk, and a starter checklist of the failure modes AI-written code tends to have. |
| [**pr-vs-spec-review**](pr-vs-spec-review/) | A private, read-only check of a batch of PRs against the product spec they implement: what's missing, what's built differently than specified, and what's broken, each with a concrete way to confirm it on staging. |

## How they fit together

The ticket skills form a pipeline: **feature-request-intake** decides whether a customer ask is
worth building, **ticket-writing** turns the decision into a ticket for the right reader,
**ticket-to-pr-builder** and **ai-pr-reviewer** build and review the PR as a pair, and
**pr-vs-spec-review** lets the PM audit a whole batch of PRs against the spec afterward. Each
one also works on its own. The data skills (**win-loss-analysis**, **feature-request-digest**,
**jira-triage**, **pr-summary**) stand alone.

## Using a skill

Each skill is a directory with a `SKILL.md` at its root. To use one with Claude Code, make
it discoverable as a skill (e.g. drop the directory under your skills path, or reference it
from a plugin/marketplace), then invoke it by name or by the phrases listed in its
`SKILL.md` description. Start with each skill's own `README.md` for the "why" and its
`SKILL.md` for the step-by-step.

## Configure for your stack

Every skill that touches an external system ships with **placeholders**, not live config:

- **win-loss-analysis** and **feature-request-digest** reference generic warehouse tables
  (`analytics.crm_opportunities`, `fact_orders`, `dim_customers`, …) and generic CRM/tracker
  fields. Each skill has a "Configure your data source" section — map the placeholders to
  your own schema before running.
- **jira-triage** and **feature-request-intake** each have a fill-in reference file
  (`references/org-context.md`, `references/tracker-conventions.md`) for your Jira site,
  custom fields, statuses, and the priority rules your team uses.
- **ticket-writing**, **ticket-to-pr-builder**, **ai-pr-reviewer** and **pr-vs-spec-review** each
  have fill-in reference files (`tracker-conventions.md`, `repo-conventions.md`,
  `risk-surfaces.md`) for your tracker, repo rules, CI, and the surfaces your team keeps with
  humans. `ai-pr-reviewer`'s risk checklist is a starter: its real value comes from adding your
  own incidents to it.
- BI drill-down URLs, issue-tracker base URLs, and Slack webhooks are all parameterized.

Nothing here is wired to a specific company; you bring your own data source.

## License

MIT — see [LICENSE](LICENSE).
