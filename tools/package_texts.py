#!/usr/bin/env python3
"""Write the package's README.txt and CREDITS.txt (M6.1, tools/package.sh).

README.txt: how to start the game, where its profile lives, and the default
controls, read from specs/controls-and-hud.md. CREDITS.txt: every license and
attribution the asset ledger (assets/ledger.csv) records, grouped, then the
engine and the game template with their versions and sources. Then checks
the ledger's copy in LICENSES/ against the packaged files.
"""
import argparse
import collections
import csv
import hashlib
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENGINE_SOURCE = "https://github.com/OpenMW/openmw"
SUITE_SOURCE = "https://gitlab.com/OpenMW/example-suite"


def controls():
    """The default bindings table: (action in English, key)."""
    with open(os.path.join(ROOT, "specs", "controls-and-hud.md"), encoding="utf-8") as f:
        text = f.read()
    section = text.split("## Default bindings", 1)[1].split("\n## ", 1)[0]
    rows = []
    for line in section.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 2 or cells[0].startswith(("Action", "---")) or not line.startswith("|"):
            continue
        rows.append((cells[0].split(" / ")[0], cells[1]))
    return rows


def ledger_groups():
    groups = collections.OrderedDict()
    with open(os.path.join(ROOT, "assets", "ledger.csv"), newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            groups.setdefault((row["license"], row["attribution"]), []).append(row["path"])
    return groups


def engine_version(engine):
    with open(os.path.join(engine, "resources", "version"), encoding="utf-8") as f:
        return f.readline().strip()


def suite_revision(suite):
    try:
        return subprocess.check_output(["git", "-C", suite, "rev-parse", "HEAD"], text=True).strip()
    except (OSError, subprocess.CalledProcessError):
        return "unknown"


def readme():
    width = max(len(a) for a, _ in controls())
    lines = [
        "DS: Twilight of Surveying",
        "=========================",
        "",
        "A third-person survival surveying game: bring a GNSS base back online in",
        "Relay Valley, survey five marks and bring the numbers home. English and",
        "Brazilian Portuguese; aimed at players aged 16 and over.",
        "",
        "Starting",
        "--------",
        "Linux x86-64 with OpenGL. Unpack the archive anywhere and run ./play.sh.",
        "Nothing else is needed: the engine (OpenMW) and every file the game uses",
        "are in this directory, and it needs no network.",
        "",
        "The game keeps its settings and saves in its own profile,",
        "~/.local/share/datum-stranding (set DATUM_PROFILE to move it). It never",
        "touches an OpenMW installation's profile. Delete that directory to start",
        "afresh.",
        "",
        "Language, difficulty and key bindings are in the pause menu (Esc). A new",
        "language applies, title screen included, the next time you start the game.",
        "",
        "Default controls",
        "----------------",
    ]
    for action, key in controls():
        lines.append(f"  {action.ljust(width)}  {key}")
    lines += ["", "Credits and licenses: CREDITS.txt and LICENSES/.", ""]
    return "\n".join(lines)


def credits(engine, suite):
    lines = [
        "DS: Twilight of Surveying: credits",
        "==================================",
        "",
        "The game",
        "--------",
        "Datum Stranding contributors. Code under the MIT license",
        "(LICENSES/MIT-code.txt); original media under the licenses below.",
        "",
    ]
    for (lic, attribution), paths in ledger_groups().items():
        lines.append(f"{lic}: {attribution}")
        lines.append(f"  {len(paths)} file(s), e.g. {paths[0]}")
    lines += [
        "",
        "Licenses: LICENSES/CC-BY-4.0.txt, LICENSES/OFL-1.1-AtkinsonHyperlegible.txt,",
        "LICENSES/MIT-code.txt. The per-file record (source, license, attribution,",
        "changes and checksum of every file under data/datum) is",
        "LICENSES/asset-ledger.csv; its content/ is data/datum here.",
        "",
        "Engine",
        "------",
        f"OpenMW {engine_version(engine)}, GPL-3.0 (LICENSES/GPL-3.0-OpenMW.txt).",
        f"Source: {ENGINE_SOURCE}, tag openmw-{engine_version(engine)}. The engine is",
        "shipped unmodified, without its editor, launcher, wizard and importers.",
        "",
        "Game template",
        "-------------",
        f"OpenMW example-suite game template, revision {suite_revision(suite)}:",
        "assets CC0 1.0 (LICENSES/example-suite.txt).",
        f"Source: {SUITE_SOURCE}",
        "",
    ]
    return "\n".join(lines)


def check_ledger(out):
    """Every ledger row's file is in the package with the recorded checksum."""
    bad = []
    with open(os.path.join(out, "LICENSES", "asset-ledger.csv"), newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    for row in rows:
        path = os.path.join(out, "data", "datum", row["path"][len("content/"):])
        if not os.path.isfile(path):
            bad.append("missing " + row["path"])
            continue
        with open(path, "rb") as g:
            if hashlib.sha256(g.read()).hexdigest() != row["sha256"]:
                bad.append("checksum " + row["path"])
    if bad:
        raise SystemExit("asset ledger does not match the package: " + ", ".join(bad))
    print("ledger: %d rows, every file present with its checksum" % len(rows))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--engine", required=True)
    ap.add_argument("--suite", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    with open(os.path.join(args.out, "README.txt"), "w", encoding="utf-8") as f:
        f.write(readme())
    with open(os.path.join(args.out, "CREDITS.txt"), "w", encoding="utf-8") as f:
        f.write(credits(args.engine, args.suite))
    check_ledger(args.out)


if __name__ == "__main__":
    main()
