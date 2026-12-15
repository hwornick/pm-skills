#!/usr/bin/env python3
r"""
Fetch + filter + compact merged PRs from a GitHub repo for a date range.

Why this script exists:
- The `gh` API call + pagination + JSON shape parsing is deterministic and
  the same every run. Bundling it means each invocation skips reinventing it.
- The dependabot / bot-noise filter rules are decisions, not judgment calls.
  Bundling them keeps every run consistent.
- The search API silently stops at 1000 results. The script checks for that
  and says so loudly, instead of handing back a truncated list that looks
  complete.
- The output is a small text bundle the calling agent can read into context
  to do the actual judgment work (clustering, naming, plain-language framing).

Usage:
    python fetch_prs.py --repo owner/name --start 2025-01-01                 # end = today
    python fetch_prs.py --repo owner/name --start 2025-01-01 --end 2025-03-31
    python fetch_prs.py --repo owner/name --start 2025-01-01 --out /tmp/prs.txt
    python fetch_prs.py --repo owner/name --start 2025-01-01 --base release   # non-default base
    python fetch_prs.py --repo owner/name --start 2025-01-01 \
        --drop-title '^\[automated\]' --drop-title '^chore\(release\)'      # drop bot-noise titles

Output:
    Writes a compact text file (one entry per PR, sorted by merge date) to
    the --out path (default /tmp/pr-summary-prs.txt) and prints a short
    summary (count, date range, top contributors) to stdout.
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from collections import Counter
from datetime import date, datetime
from pathlib import Path
from urllib.parse import quote_plus

DEPENDABOT_LOGIN = "dependabot[bot]"
# Title patterns (regexes, case-insensitive) for bot-noise PRs to drop from a completed-work
# summary, e.g. an error-monitoring bot's auto-fix PRs or automated release/changelog PRs.
# Empty by default on purpose: a broad pattern silently drops real work, and dropped PRs only
# show up as a count. Add patterns that match your bots' exact title conventions, here or with
# --drop-title on the command line.
BOT_NOISE_PATTERNS: list[str] = []
HTML_COMMENT_RE = re.compile(r"<!--.*?-->", re.DOTALL)

# The GitHub search API returns at most this many results per query, however many match.
SEARCH_RESULT_CAP = 1000
# Seconds before a `gh` call is abandoned. A malformed query can make `gh api` hang rather
# than fail, so every call gets a ceiling.
DEFAULT_TIMEOUT = 120


def run_gh(cmd: list, timeout: int) -> subprocess.CompletedProcess:
    """Run a `gh` command with a timeout, exiting with a clear message on failure."""
    try:
        return subprocess.run(
            cmd, capture_output=True, text=True, check=False, timeout=timeout
        )
    except FileNotFoundError:
        sys.exit("Error: the `gh` CLI is not installed or not on PATH.")
    except subprocess.TimeoutExpired:
        sys.exit(
            f"Error: `gh` did not finish within {timeout}s. Check `gh auth status` and your "
            "network, or retry with a shorter date window or a larger --timeout."
        )


def default_branch(repo: str, timeout: int) -> str:
    """Look up the repo's default branch (e.g. main / master / trunk)."""
    result = run_gh(["gh", "api", f"repos/{repo}", "--jq", ".default_branch"], timeout)
    if result.returncode != 0 or not result.stdout.strip():
        sys.stderr.write(
            f"Could not look up the default branch of {repo}. "
            "Is `gh` installed and authenticated, and does the repo exist?\n"
        )
        sys.stderr.write(result.stderr)
        sys.exit(1)
    return result.stdout.strip()


def run_gh_search(repo: str, base: str, start: str, end: str, timeout: int):
    """Use the GitHub search API to get all merged PRs in the window.

    Search-API is preferred over /repos/.../pulls because it supports
    server-side date filtering on merged_at -- no need to over-fetch and
    filter client-side.

    The query MUST be URL-encoded: unencoded spaces in the path make
    `gh api` hang instead of erroring.

    Returns (prs, total_count, incomplete). total_count is how many PRs the
    search matched, which can exceed what the API will return.
    """
    query = quote_plus(
        f"repo:{repo} is:pr is:merged base:{base} "
        f"merged:{start}..{end}"
    )
    cmd = [
        "gh", "api", "--paginate",
        f"search/issues?q={query}&per_page=100",
        "--jq",
        # One meta line per page (total_count, incomplete_results), then one line per PR.
        "{_meta: {total: .total_count, incomplete: .incomplete_results}}, "
        "(.items[] | {number, title, user: .user.login, "
        "merged_at: .pull_request.merged_at, url: .html_url, body})",
    ]
    result = run_gh(cmd, timeout)
    if result.returncode != 0:
        sys.stderr.write(
            "gh command failed. Is `gh` installed and authenticated?\n"
        )
        sys.stderr.write(result.stderr)
        sys.exit(1)

    prs = []
    total_count = 0
    incomplete = False
    for line in result.stdout.splitlines():
        line = line.strip()
        if not line:
            continue
        obj = json.loads(line)
        if "_meta" in obj:
            total_count = max(total_count, obj["_meta"].get("total") or 0)
            incomplete = incomplete or bool(obj["_meta"].get("incomplete"))
            continue
        prs.append(obj)
    return prs, total_count, incomplete


def truncation_warning(fetched: int, total_count: int, incomplete: bool, start: str, end: str):
    """Return a warning string if the search result is truncated, else None."""
    truncated = total_count > fetched
    if not truncated and not incomplete:
        return None
    reasons = []
    if truncated:
        reasons.append(
            f"the search matched {total_count} PRs but only {fetched} were "
            f"fetched (GitHub returns at most {SEARCH_RESULT_CAP} results per search)"
        )
    if incomplete:
        reasons.append("GitHub flagged the search as incomplete (it timed out server-side)")
    return (
        "WARNING: THIS PR LIST IS INCOMPLETE -- " + "; ".join(reasons) + ".\n"
        f"Split {start}..{end} into consecutive, non-overlapping windows small enough that "
        f"each matches fewer than {SEARCH_RESULT_CAP} PRs (one month each is a good start; "
        "halve any window that still warns), run this script once per window with its own "
        "--out, and concatenate the files before clustering. Do not summarize this file as-is."
    )


def compile_noise_patterns(patterns):
    """Compile each bot-noise pattern on its own, case-insensitively.

    Patterns are kept separate rather than joined into one regex, so inline flags
    like `(?i)` and numbered backreferences in one pattern can't break another.
    """
    compiled = []
    for pat in patterns:
        try:
            compiled.append(re.compile(pat, re.IGNORECASE))
        except re.error as e:
            sys.exit(f"Error: invalid --drop-title regex {pat!r}: {e}")
    return compiled


def filter_noise(prs, noise_res):
    """Drop dependency bumps and PRs whose title matches any bot-noise pattern.

    Returns (kept_prs, filter_counts).
    """
    kept = []
    counts = {"dependabot": 0, "bot_noise": 0}
    for p in prs:
        if p.get("user") == DEPENDABOT_LOGIN:
            counts["dependabot"] += 1
            continue
        title = p.get("title") or ""
        if any(r.search(title) for r in noise_res):
            counts["bot_noise"] += 1
            continue
        kept.append(p)
    return kept, counts


def trim_body(body, max_chars: int = 500) -> str:
    """Strip HTML comments and excess whitespace; cap at max_chars."""
    if not body:
        return ""
    body = HTML_COMMENT_RE.sub("", body)
    body = body.replace("\r", "")
    body = re.sub(r"\n{3,}", "\n\n", body).strip()
    return body[:max_chars]


def write_compact(prs, out_path: Path, warning=None) -> None:
    """Write one entry per PR, sorted by merge date ascending.

    A truncation warning, if any, goes at the top so whoever reads the file sees it.
    """
    out_path.parent.mkdir(parents=True, exist_ok=True)
    with out_path.open("w") as f:
        if warning:
            f.write(warning + "\n\n")
        for p in sorted(prs, key=lambda x: x.get("merged_at") or ""):
            merged_day = (p.get("merged_at") or "")[:10]
            f.write(f"#{p['number']} | {merged_day} | {p['title']}\n")
            body = trim_body(p.get("body"))
            if body:
                indented = "\n".join("    " + line for line in body.splitlines())
                f.write(indented + "\n")
            f.write("\n")


def print_summary(prs, counts, out_path: Path) -> None:
    if not prs:
        print(f"No qualifying PRs found. Output: {out_path}")
        return
    merged = [p["merged_at"][:10] for p in prs if p.get("merged_at")]
    authors = Counter(p["user"] for p in prs).most_common(5)
    print(f"PRs written: {len(prs)}")
    print(f"Date range:  {min(merged)} -> {max(merged)}")
    print(
        f"Filtered out: {counts['dependabot']} dependabot, "
        f"{counts['bot_noise']} bot-noise"
    )
    print("Top authors: " + ", ".join(f"{u} ({n})" for u, n in authors))
    print(f"Output:      {out_path}")


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    p.add_argument("--repo", required=True, help="GitHub repo as owner/name")
    p.add_argument(
        "--base",
        default=None,
        help="Only count PRs merged into this branch. Defaults to the repo's default branch.",
    )
    p.add_argument("--start", required=True, help="Start date YYYY-MM-DD (inclusive)")
    p.add_argument("--end", default=None, help="End date YYYY-MM-DD (inclusive). Defaults to today.")
    p.add_argument(
        "--out",
        default="/tmp/pr-summary-prs.txt",
        help="Path to write the compact PR file (default: /tmp/pr-summary-prs.txt)",
    )
    p.add_argument(
        "--drop-title",
        action="append",
        default=[],
        metavar="REGEX",
        help="Drop PRs whose title matches this case-insensitive regex (bot noise). "
        "Repeatable; a PR matching any pattern is dropped. Each pattern is compiled on its own, "
        "so inline flags like (?i) are fine. Added to BOT_NOISE_PATTERNS in the script, which "
        "is empty by default.",
    )
    p.add_argument(
        "--timeout",
        type=int,
        default=DEFAULT_TIMEOUT,
        help=f"Seconds before a gh call is abandoned (default: {DEFAULT_TIMEOUT})",
    )
    return p.parse_args()


def validate_date(s: str, label: str) -> str:
    try:
        datetime.strptime(s, "%Y-%m-%d")
    except ValueError:
        sys.exit(f"Error: --{label} must be YYYY-MM-DD, got: {s}")
    return s


def main() -> None:
    args = parse_args()
    start = validate_date(args.start, "start")
    end = validate_date(args.end, "end") if args.end else date.today().isoformat()

    if end < start:
        sys.exit(f"Error: --end ({end}) is before --start ({start})")

    noise_res = compile_noise_patterns(BOT_NOISE_PATTERNS + args.drop_title)

    base = args.base or default_branch(args.repo, args.timeout)
    raw, total_count, incomplete = run_gh_search(args.repo, base, start, end, args.timeout)
    warning = truncation_warning(len(raw), total_count, incomplete, start, end)
    kept, counts = filter_noise(raw, noise_res)
    out_path = Path(args.out)
    write_compact(kept, out_path, warning)
    print_summary(kept, counts, out_path)
    if warning:
        sys.stdout.flush()
        sys.stderr.write("\n" + "!" * 72 + "\n" + warning + "\n" + "!" * 72 + "\n")
        sys.exit(2)


if __name__ == "__main__":
    main()
