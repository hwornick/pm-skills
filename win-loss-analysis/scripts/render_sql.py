#!/usr/bin/env python3
"""Render one of this skill's queries into runnable SQL.

Usage:
    python3 scripts/render_sql.py queries/<file>.sql key=value [key=value ...]

    python3 scripts/render_sql.py queries/01_close_counts.sql \\
        quarter_start=2026-01-01 quarter_end=2026-04-01 home_country=US \\
        segment_overrides=@/tmp/overrides.sql

What it does:
  1. Replaces {{opp_segment}} with the shared classification in queries/_segment.sql, so
     every query takes each opp's segment from the same place.
  2. Replaces every other {{key}} with the value you passed. key=@path reads the value
     from a file (used for segment_overrides, the step-0 decisions).
  3. Exits non-zero, printing nothing to stdout, if any {{placeholder}} is still unfilled.
     A query with a forgotten parameter must not reach the warehouse.

segment_overrides has no default. Pass segment_overrides=@<file> once step 0 is settled, or
an explicit empty value (segment_overrides=) for the first preflight run. Forgetting the
overrides on one query is exactly the inconsistency this script exists to prevent, so it is
an error rather than a silent "no overrides".

Comment lines (starting with --) are left as written and are not checked, so a query's
header can document its {{placeholders}} by name.
"""
import os
import re
import sys

PLACEHOLDER_RE = re.compile(r"\{\{(\w+)\}\}")
SEGMENT_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "queries", "_segment.sql")


def is_comment(line: str) -> bool:
    return line.lstrip().startswith("--")


def strip_comment_lines(sql: str) -> str:
    return "\n".join(l for l in sql.splitlines() if not is_comment(l)).strip()


def parse_args(argv):
    vals = {}
    for arg in argv:
        if "=" not in arg:
            sys.exit(f"render_sql: expected key=value, got {arg!r}")
        key, val = arg.split("=", 1)
        if val.startswith("@"):
            try:
                with open(val[1:], encoding="utf-8") as f:
                    val = f.read().strip()
            except OSError as e:
                sys.exit(f"render_sql: cannot read {key} file: {e}")
        elif "'" in val or ";" in val:
            # Values land inside quoted SQL literals; a quote or semicolon would change the query.
            sys.exit(f"render_sql: value for {key} contains a quote or semicolon: {val!r}")
        vals[key] = val
    return vals


def fill(sql: str, vals: dict) -> str:
    out = []
    for line in sql.splitlines():
        if not is_comment(line):
            line = PLACEHOLDER_RE.sub(lambda m: vals.get(m.group(1), m.group(0)), line)
        out.append(line)
    return "\n".join(out)


def main() -> None:
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help"):
        sys.exit(__doc__)
    src = sys.argv[1]
    vals = parse_args(sys.argv[2:])
    try:
        with open(src, encoding="utf-8") as f:
            sql = f.read()
        with open(SEGMENT_FILE, encoding="utf-8") as f:
            segment_sql = strip_comment_lines(f.read())
    except OSError as e:
        sys.exit(f"render_sql: {e}")

    # Inline the shared classification first so its own placeholders get filled below.
    # Override comment lines are dropped too: the file is inlined mid-expression.
    if "segment_overrides" in vals:
        vals["segment_overrides"] = strip_comment_lines(vals["segment_overrides"])
    sql = fill(sql, {"opp_segment": "\n" + segment_sql + "\n"})
    sql = fill(sql, vals)

    left = sorted({m for line in sql.splitlines() if not is_comment(line)
                   for m in PLACEHOLDER_RE.findall(line)})
    if left:
        hint = ""
        if "segment_overrides" in left:
            hint = ("\n  segment_overrides has no default: pass segment_overrides=@<file>, "
                    "or segment_overrides= (empty) before step 0 is settled.")
        sys.exit(f"render_sql: unfilled placeholders in {src}: {', '.join(left)}{hint}")
    print(sql)


if __name__ == "__main__":
    main()
