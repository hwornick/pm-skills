#!/usr/bin/env python3
"""Extract the notes section of a customer account-notes doc (everything above the transcripts).

Usage:
    python3 extract_notes.py <path> [--max-chars N] [--cut-heading TEXT]

<path> is either a file your doc connector saved a large read result to (JSON with a
"fileContent" key) or a plain-text / markdown dump of the doc.

Many teams keep one running doc per customer: a header of links and template tables, then
dated call notes (newest first), then a big "Transcripts" section of raw meeting
transcripts. The transcripts are usually most of the doc and mostly repeat the notes, so
this script cuts at the first top-level heading that starts with --cut-heading
(default: "transcript", which also matches "Transcripts").

Only a level-1 or level-2 heading cuts. A deeper "### Transcript" sub-heading inside a
single call entry does not, because cutting there would drop every older entry below it.
Doc connectors that flatten a multi-tab document into one text stream usually render each
tab title as a level-1 heading, so a separate "Transcripts" tab is cut the same way as an
inline "# Transcripts" section.

Prints a short header, then the notes text with link-only lines, struck-through checklist
items, and runs of blank lines removed. The header reports:
  - total / notes / cleaned character counts and whether the cut heading was found
  - where the cut happened (percent of the doc) and on which heading
  - the top-level sections AFTER the cut, i.e. what was skipped
  - the date markers found in the notes, in document order
Read the header before trusting the cut: a very early cut with few dates, or a skipped
section that is not transcripts (a second notes tab placed after the transcripts), means
the notes you want are below the cut line.
"""
import argparse
import json
import re
import sys

# Top-level headings (tab titles usually render as these): used to report what the cut skipped.
H1_RE = re.compile(r"^[ \t]*#(?!#)[ \t]*(.+?)[ \t*]*$", re.MULTILINE)

DATE_RES = [
    re.compile(r"\b(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Sept|Oct|Nov|Dec)[a-z]*\.? \d{1,2},? \d{4}\b"),
    re.compile(r"\b\d{1,2}/\d{1,2}/\d{2,4}\b"),
    re.compile(r"\b\d{1,2}\.\d{1,2}\.\d{2,4}\b"),
    re.compile(r"\b\d{4}-\d{2}-\d{2}\b"),
]

# Lines that are only a markdown link (dashboard / CRM / admin links in the doc header).
LINK_ONLY_RE = re.compile(r"^\s*(\*\*[^*]*\*\*)?\s*\[[^\]]*\]\([^)]*\)\s*$")
STRUCK_RE = re.compile(r"~~.*?~~")


def cut_heading_re(text: str) -> re.Pattern:
    # Level-1 or level-2 markdown heading, tolerant of bold markers and case:
    # "# Transcripts", "## transcripts", "# **Transcripts** **". Not "### Transcript".
    return re.compile(
        r"^[ \t]*#{1,2}(?!#)[ \t]*\**[ \t]*" + re.escape(text) + r"s?\b",
        re.IGNORECASE | re.MULTILINE,
    )


def load_text(path: str) -> str:
    with open(path, encoding="utf-8") as f:
        raw = f.read()
    try:
        data = json.loads(raw)
    except ValueError:
        return raw
    if isinstance(data, dict) and "fileContent" in data:
        return data["fileContent"]
    return raw


def clean(notes: str) -> str:
    out = []
    for line in notes.splitlines():
        if LINK_ONLY_RE.match(line):
            continue
        out.append(STRUCK_RE.sub("", line).rstrip())
    text = "\n".join(out)
    return re.sub(r"\n\s*\n(\s*\n)+", "\n\n", text).strip()


def date_markers(notes: str) -> list:
    """Distinct date strings in the order they appear in the doc."""
    hits = sorted((d.start(), d.group(0)) for rx in DATE_RES for d in rx.finditer(notes))
    seen = []
    for _, text in hits:
        if text not in seen:
            seen.append(text)
    return seen


def main() -> None:
    ap = argparse.ArgumentParser(description="Print the notes section of an account-notes doc.")
    ap.add_argument("path")
    ap.add_argument("--max-chars", type=int, default=0, help="truncate notes output (0 = no limit)")
    ap.add_argument("--cut-heading", default="transcript",
                    help='heading text where the notes end (default: "transcript", matches "Transcripts")')
    args = ap.parse_args()

    text = load_text(args.path)
    m = cut_heading_re(args.cut_heading).search(text)
    notes = text[: m.start()] if m else text
    cleaned = clean(notes)
    seen = date_markers(notes)

    print(f"total_chars={len(text)} notes_chars={len(notes)} cleaned_chars={len(cleaned)} "
          f"cut_heading_found={'yes' if m else 'no'}")
    if m:
        line_end = text.find("\n", m.start())
        heading = text[m.start(): line_end if line_end != -1 else len(text)].strip()
        skipped = [h.group(1).strip("* ") for h in H1_RE.finditer(text, m.start())]
        print(f"cut_at={100 * m.start() // max(len(text), 1)}% of doc on {heading!r}; "
              f"top-level sections skipped: {', '.join(skipped[:10]) or 'none'}")
    print(f"date_markers ({len(seen)} found; doc order, first 15): {', '.join(seen[:15]) or 'none'}")
    print("-" * 60)
    if args.max_chars and len(cleaned) > args.max_chars:
        print(cleaned[: args.max_chars])
        print(f"\n[... truncated at {args.max_chars} chars]")
    else:
        print(cleaned)


if __name__ == "__main__":
    main()
