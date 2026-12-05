#!/usr/bin/env python3
"""Compare the game's media and data files with the asset ledger (assets/ledger.csv).

    python3 tools/check_assets.py           # check
    python3 tools/check_assets.py --update  # refresh the sha256 column of existing rows

Every file under content/ needs exactly one ledger row, except project source
code and string tables (scripts/, l10n/, *.omwscripts), which the repository's
MIT license covers. The check fails if a file has no row, a row has no file, a
hash differs, a license is not redistributable or a required column is empty.
"""
import argparse
import csv
import hashlib
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "content")
LEDGER = os.path.join(ROOT, "assets", "ledger.csv")
COLUMNS = ["path", "kind", "source", "revision", "license", "attribution", "modifications",
           "redistributable_source", "ai_tool", "ai_inputs", "review_outcome", "sha256"]
REQUIRED = ["path", "kind", "source", "revision", "license", "attribution", "redistributable_source",
            "review_outcome", "sha256"]
LICENSES = {"CC0-1.0", "CC-BY-4.0", "CC-BY-3.0", "MIT", "OFL-1.1", "GPL-3.0-or-later"}
CODE_DIRS = ("scripts/", "l10n/")


def packaged_files():
    out = []
    for base, _, names in os.walk(CONTENT):
        for name in names:
            rel = os.path.relpath(os.path.join(base, name), ROOT).replace(os.sep, "/")
            inner = rel[len("content/"):]
            if inner.startswith(CODE_DIRS) or name.endswith(".omwscripts"):
                continue
            out.append(rel)
    return sorted(out)


def sha256(path):
    h = hashlib.sha256()
    with open(os.path.join(ROOT, path), "rb") as f:
        for block in iter(lambda: f.read(1 << 16), b""):
            h.update(block)
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--update", action="store_true", help="rewrite sha256 for rows whose file exists")
    args = ap.parse_args()
    with open(LEDGER, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        if reader.fieldnames != COLUMNS:
            print(f"check_assets: ledger columns must be {','.join(COLUMNS)}")
            return 1
        rows = list(reader)
    errors = []
    by_path = {}
    for row in rows:
        if row["path"] in by_path:
            errors.append(f"duplicate row for {row['path']}")
        by_path[row["path"]] = row
    files = packaged_files()
    for path in files:
        if path not in by_path:
            errors.append(f"no ledger row for {path}")
    for path, row in by_path.items():
        if not os.path.isfile(os.path.join(ROOT, path)):
            errors.append(f"ledger row without a file: {path}")
            continue
        if args.update:
            row["sha256"] = sha256(path)
        elif row["sha256"] != sha256(path):
            errors.append(f"hash differs for {path} (run python3 tools/check_assets.py --update after review)")
        missing = [c for c in REQUIRED if not row[c].strip()]
        if missing:
            errors.append(f"{path}: empty {', '.join(missing)}")
        if row["license"] not in LICENSES:
            errors.append(f"{path}: license {row['license']!r} is not on the redistributable list")
        if row["ai_tool"].strip() and not (row["ai_inputs"].strip() and row["review_outcome"].strip()):
            errors.append(f"{path}: AI-assisted assets record their inputs and review outcome")
    if args.update:
        with open(LEDGER, "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator="\n")
            w.writeheader()
            w.writerows(sorted(by_path.values(), key=lambda r: r["path"]))
    if errors:
        print("\n".join("check_assets: " + e for e in errors))
        return 1
    print(f"check_assets: {len(files)} packaged files match the ledger")
    return 0


if __name__ == "__main__":
    sys.exit(main())
