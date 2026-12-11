#!/usr/bin/env python3
"""Check the slice's pt-BR files for the engine's own l10n contexts (M6.3).

    python3 tools/check_engine_l10n.py ENGINE_DIR

The engine ships English (and some other languages) for its contexts
(Interface, OMWEngine, OMWControls, ...), but no Brazilian Portuguese, so the
slice supplies content/l10n/<Context>/pt_BR.yaml for each (L-rules in
specs/localization.md). For every context the engine has, this fails when the
slice has no pt_BR file, when a key is missing or extra against the engine's
en.yaml, when a string's placeholders differ from the English one, or when a
value is empty where the English is not.
"""
import os
import re
import sys

import yaml

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLACEHOLDER = re.compile(r"\{\s*([A-Za-z_][A-Za-z0-9_]*)\s*[,}]")


def load(path):
    with open(path, encoding="utf-8") as f:
        # BaseLoader: every scalar a string, so Yes, No, On and Off stay keys.
        data = yaml.load(f, Loader=yaml.BaseLoader) or {}
    return {str(k): ("" if v is None else str(v)) for k, v in data.items()}


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.split("\n\n")[1])
    engine_l10n = os.path.join(sys.argv[1], "resources", "vfs", "l10n")
    errors, counted = [], 0
    for context in sorted(os.listdir(engine_l10n)):
        en_path = os.path.join(engine_l10n, context, "en.yaml")
        if not os.path.isfile(en_path):
            continue
        pt_path = os.path.join(ROOT, "content", "l10n", context, "pt_BR.yaml")
        if not os.path.isfile(pt_path):
            errors.append(f"{context}: no content/l10n/{context}/pt_BR.yaml")
            continue
        en, pt = load(en_path), load(pt_path)
        for key in sorted(set(en) - set(pt)):
            errors.append(f"{context}: missing {key}")
        for key in sorted(set(pt) - set(en)):
            errors.append(f"{context}: extra {key}")
        for key in sorted(set(en) & set(pt)):
            if set(PLACEHOLDER.findall(en[key])) != set(PLACEHOLDER.findall(pt[key])):
                errors.append(f"{context}: {key} placeholders {sorted(set(PLACEHOLDER.findall(en[key])))}"
                              f" != {sorted(set(PLACEHOLDER.findall(pt[key])))}")
            if en[key].strip() and not pt[key].strip():
                errors.append(f"{context}: {key} is empty")
        counted += len(pt)
    for error in errors:
        print("check_engine_l10n: " + error)
    if errors:
        sys.exit(1)
    print(f"check_engine_l10n: {counted} pt_BR strings match the engine's English keys and placeholders")


if __name__ == "__main__":
    main()
