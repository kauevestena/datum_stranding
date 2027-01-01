#!/usr/bin/env python3
"""Compare the game's media and data files with the asset ledger (assets/ledger.csv).

    python3 tools/check_assets.py           # check
    python3 tools/check_assets.py --update  # refresh the sha256 column of existing rows

Every file under content/ needs exactly one ledger row, except project source
code and string tables (scripts/, l10n/, *.omwscripts), which the repository's
MIT license covers. The check fails if a file has no row, a row has no file, a
hash differs, a license is not redistributable or a required column is empty.

L09 (specs/localization.md): every UI font definition (fonts/*.omwfont) must
name a font file whose character map has each pt-BR test character and the
HUD punctuation, and must declare those characters in its code ranges.

Every animation group's last key (*.txt beside a rigged *.dae) must lie inside
its clip as the engine reads it: start plus length, in single precision. Past
that a creature has no place, and is thrown back by the length of its stride.

A rig without the bone the engine moves the torso's mask from must not use the
names it gives to that mask: their bones would stay still (tools/rigkit.py).
"""
import argparse
import csv
import hashlib
import os
import re
import struct
import sys

from rigkit import TORSO_NAMES, TORSO_ROOT

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(ROOT, "content")
LEDGER = os.path.join(ROOT, "assets", "ledger.csv")
COLUMNS = ["path", "kind", "source", "revision", "license", "attribution", "modifications",
           "redistributable_source", "ai_tool", "ai_inputs", "review_outcome", "sha256"]
REQUIRED = ["path", "kind", "source", "revision", "license", "attribution", "redistributable_source",
            "review_outcome", "sha256"]
LICENSES = {"CC0-1.0", "CC-BY-4.0", "CC-BY-3.0", "MIT", "OFL-1.1", "GPL-3.0-or-later"}
CODE_DIRS = ("scripts/", "l10n/")
# L09: the pt-BR letters and the punctuation the string tables use.
FONT_TEST = "ÁÀÂÃÉÊÍÓÔÕÚÇ áàâãéêíóôõúç ·–—’“”…°"


def font_cmap(data):
    """Code points of a TrueType/OpenType font, from its Unicode cmap (format 4 or 12)."""
    tables = {}
    for i in range(struct.unpack_from(">H", data, 4)[0]):
        tag, _, offset, _ = struct.unpack_from(">4sIII", data, 12 + 16 * i)
        tables[tag] = offset
    base = tables[b"cmap"]
    codes = set()
    for i in range(struct.unpack_from(">H", data, base + 2)[0]):
        platform, encoding, offset = struct.unpack_from(">HHI", data, base + 4 + 8 * i)
        if (platform, encoding) not in ((3, 1), (3, 10), (0, 3), (0, 4)):
            continue
        sub = base + offset
        fmt = struct.unpack_from(">H", data, sub)[0]
        if fmt == 4:
            segs = struct.unpack_from(">H", data, sub + 6)[0] // 2
            ends = struct.unpack_from(f">{segs}H", data, sub + 14)
            starts = struct.unpack_from(f">{segs}H", data, sub + 16 + 2 * segs)
            deltas = struct.unpack_from(f">{segs}h", data, sub + 16 + 4 * segs)
            ro_at = sub + 16 + 6 * segs
            ranges = struct.unpack_from(f">{segs}H", data, ro_at)
            for k in range(segs):
                for c in range(starts[k], ends[k] + 1):
                    if c == 0xFFFF:
                        continue
                    if ranges[k]:
                        g = struct.unpack_from(">H", data, ro_at + 2 * k + ranges[k] + 2 * (c - starts[k]))[0]
                        g = (g + deltas[k]) & 0xFFFF if g else 0
                    else:
                        g = (c + deltas[k]) & 0xFFFF
                    if g:
                        codes.add(c)
        elif fmt == 12:
            for k in range(struct.unpack_from(">I", data, sub + 12)[0]):
                start, end, glyph = struct.unpack_from(">III", data, sub + 16 + 12 * k)
                codes.update(c for c in range(start, end + 1) if glyph + c - start)
    return codes


def check_font(path):
    """Errors for one .omwfont: its font file and code ranges must cover FONT_TEST."""
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        text = f.read()
    source = re.search(r'key="Source" value="([^"]+)"', text)
    if not source:
        return [f"{path}: no Source property"]
    font = os.path.join(os.path.dirname(path), source.group(1))
    if not os.path.isfile(os.path.join(ROOT, font)):
        return [f"{path}: font file {font} is not packaged"]
    with open(os.path.join(ROOT, font), "rb") as f:
        have = font_cmap(f.read())
    declared = set()
    for a, b in re.findall(r'<Code range="(\d+)(?: (\d+))?"', text):
        declared.update(range(int(a), int(b or a) + 1))
    errors = []
    for ch in sorted(set(FONT_TEST) - {" "}):
        if ord(ch) not in have:
            errors.append(f"{font}: no glyph for {ch!r} (U+{ord(ch):04X}, L09)")
        elif ord(ch) not in declared:
            errors.append(f"{path}: code ranges omit {ch!r} (U+{ord(ch):04X}, L09)")
    return errors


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


def single(x):
    """x as the engine's single-precision number."""
    return struct.unpack("f", struct.pack("f", x))[0]


def check_keys(path):
    """Errors for one rigged mesh: a stop key past the end of its clip."""
    with open(os.path.join(ROOT, path[:-4] + ".txt"), encoding="ascii") as f:
        stops = re.findall(r"^(\w+): ((?:loop )?stop) ([0-9.]+)$", f.read(), re.M)
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        text = f.read()
    ends = {}
    for name, start, first in re.findall(r'<animation_clip id="([^"]+)" start="([^"]+)"[^>]*>\s*<instance_animation url="#([^"]+)"', text):
        at = text.index(f'id="{first}"')
        times = text[text.index(">", text.index("<float_array", at)) + 1:text.index("</float_array>", at)].split()
        ends[name] = single(single(float(start)) + single(float(times[-1])) - single(float(times[0])))
    return [f"{path}: {name}: {key} at {t} lies past the end of its clip, {ends[name]:.7f}"
            for name, key, t in stops if name in ends and single(float(t)) > ends[name]]


def check_still(path):
    """Errors for one rigged mesh: animated bones that the engine would hold still."""
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        text = f.read()
    if re.search(rf'<node id="{TORSO_ROOT}"', text):
        return []
    return [f"{path}: the engine never moves a bone called {b}" for b in TORSO_NAMES if f'target="{b}/transform"' in text]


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
    fonts = [p for p in files if p.endswith(".omwfont")]
    for path in fonts:
        errors += check_font(path)
    rigs = [p for p in files if p.endswith(".dae") and p[:-4] + ".txt" in files]
    for path in rigs:
        errors += check_keys(path) + check_still(path)
    if args.update:
        with open(LEDGER, "w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=COLUMNS, lineterminator="\n")
            w.writeheader()
            w.writerows(sorted(by_path.values(), key=lambda r: r["path"]))
    if errors:
        print("\n".join("check_assets: " + e for e in errors))
        return 1
    print(f"check_assets: {len(files)} packaged files match the ledger; "
          f"{len(fonts)} UI font(s) cover the pt-BR test string; "
          f"the last keys of {len(rigs)} rigs lie inside their clips, and none has a bone the engine holds still")
    return 0


if __name__ == "__main__":
    sys.exit(main())
