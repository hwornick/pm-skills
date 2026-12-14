#!/usr/bin/env python3
"""Split a Google Docs JSON export into one markdown file per tab.

Long specs are usually multi-tab Google Docs, and a connector's read of one
often comes back too large to read in one piece (the agent harness saves it to
a file instead). This script turns that saved JSON into one small markdown
file per tab, so the agent can read the spec tab by tab and classify each
tab's role.

Accepted input shapes (all are Google Docs API `documents.get` output, wrapped
or not):
  - a Document object: {"title": ..., "tabs": [...]} or {"body": {...}}
  - the same wrapped in a "content" or "document" key
  - an MCP tool result: a list of {"type": "text", "text": "<json>"} blocks,
    or {"content": [ ...those blocks... ]}

Headings become '#' lines, bullets become '- ' lines (indented by nesting
level), tables become '| a | b |' rows. Child tabs are written as their own
files, flattened. Two tabs with the same title (or titles that only differ
in punctuation or case) get distinct files: Notes.md, Notes_2.md, ...

Prints one line per file written: '<path>\t<tab path>'. Exits 0 on success,
1 on bad input (unreadable file, invalid JSON, no document found), 2 on
usage errors.
"""
import argparse
import json
import os
import re
import sys


class InputError(Exception):
    pass


def run_text(elements):
    return "".join(e.get("textRun", {}).get("content", "") for e in elements)


def to_markdown(content):
    out = []
    for c in content:
        if "paragraph" in c:
            p = c["paragraph"]
            s = run_text(p.get("elements", []))
            style = p.get("paragraphStyle", {}).get("namedStyleType", "")
            m = re.fullmatch(r"HEADING_(\d)", style)
            if m:
                s = "#" * int(m.group(1)) + " " + s
            elif style == "TITLE":
                s = "# " + s
            if p.get("bullet") is not None:
                s = "  " * p["bullet"].get("nestingLevel", 0) + "- " + s
            out.append(s)
        elif "table" in c:
            for row in c["table"].get("tableRows", []):
                cells = [
                    " / ".join(
                        run_text(cc["paragraph"].get("elements", [])).strip()
                        for cc in cell.get("content", [])
                        if "paragraph" in cc
                    ).replace("|", "\\|")
                    for cell in row.get("tableCells", [])
                ]
                out.append("| " + " | ".join(cells) + " |\n")
            out.append("\n")
    return "".join(out)


def _from_text_blocks(blocks):
    texts = [b.get("text", "") for b in blocks if isinstance(b, dict) and b.get("type") == "text"]
    if not texts:
        return None
    joined = "".join(texts)
    try:
        return json.loads(joined)
    except json.JSONDecodeError as e:
        raise InputError(f"tool-result text block is not JSON ({e}); is this a Google Docs read?")


def find_document(raw, depth=0):
    """Unwrap common envelopes until we reach an object with 'tabs' or 'body'."""
    if depth > 5:
        return None
    if isinstance(raw, list):
        inner = _from_text_blocks(raw)
        return find_document(inner, depth + 1) if inner is not None else None
    if not isinstance(raw, dict):
        return None
    if "tabs" in raw or "body" in raw:
        return raw
    for key in ("content", "document", "result"):
        if key in raw:
            val = raw[key]
            if isinstance(val, str):
                try:
                    val = json.loads(val)
                except json.JSONDecodeError:
                    continue
            found = find_document(val, depth + 1)
            if found is not None:
                return found
    return None


class Namer:
    """Filesystem-safe, collision-free file names (case-insensitive, for macOS/Windows)."""

    def __init__(self):
        self.used = set()

    def __call__(self, title):
        base = re.sub(r"[^0-9A-Za-z]+", "_", title).strip("_")[:80] or "Untitled"
        name, n = base, 1
        while name.lower() in self.used:
            n += 1
            name = f"{base}_{n}"
        self.used.add(name.lower())
        return name + ".md"


def walk(tabs, out_dir, namer, parents=()):
    written = []
    for t in tabs:
        title = t.get("tabProperties", {}).get("title", "") or "Untitled"
        path = parents + (title,)
        body = t.get("documentTab", {}).get("body", {}).get("content", [])
        fn = os.path.join(out_dir, namer(title))
        with open(fn, "w", encoding="utf-8") as f:
            f.write(to_markdown(body))
        written.append((fn, " > ".join(path)))
        written += walk(t.get("childTabs", []), out_dir, namer, path)
    return written


def main(argv=None):
    ap = argparse.ArgumentParser(
        description="Split a Google Docs JSON export (or a saved connector result) into one markdown file per tab.",
        epilog="Example: extract_gdoc_tabs.py saved_read_doc.json ./spec",
    )
    ap.add_argument("input_json", help="path to the saved Google Docs JSON / tool result")
    ap.add_argument("out_dir", help="directory to write <Tab_Title>.md files into (created if missing)")
    args = ap.parse_args(argv)

    try:
        with open(args.input_json, encoding="utf-8") as f:
            raw = json.load(f)
    except FileNotFoundError:
        raise InputError(f"no such file: {args.input_json}")
    except json.JSONDecodeError as e:
        raise InputError(f"{args.input_json} is not valid JSON ({e})")

    doc = find_document(raw)
    if doc is None:
        raise InputError(
            f"{args.input_json} does not look like a Google Docs document "
            "(no 'tabs' or 'body' found, directly or inside a 'content'/'document' wrapper)"
        )

    os.makedirs(args.out_dir, exist_ok=True)
    namer = Namer()
    if doc.get("tabs"):
        written = walk(doc["tabs"], args.out_dir, namer)
    else:
        fn = os.path.join(args.out_dir, namer(doc.get("title", "") or "Doc"))
        with open(fn, "w", encoding="utf-8") as f:
            f.write(to_markdown(doc.get("body", {}).get("content", [])))
        written = [(fn, doc.get("title", "") or "(single-tab document)")]

    for fn, tab_path in written:
        print(f"{fn}\t{tab_path}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except InputError as e:
        print(f"extract_gdoc_tabs: error: {e}", file=sys.stderr)
        sys.exit(1)
