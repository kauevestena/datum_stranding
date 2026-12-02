# Engineering conventions

How the code, content and evidence are organised. These conventions are *(provisional)* and are revised by the first PR that implements them (M0a for content, M1 for the domain).

## Language and runtime

The survey and mission rules are pure Lua 5.1, so the same files run inside OpenMW 0.51.0 and headless under LuaJIT 2.1. The rules in [survey model](survey-model.md#implementation-constraints) apply. Engine adapters are thin OpenMW scripts that convert engine data to plain tables, call the rules and apply the results. The rules return codes and numbers only. The adapters turn them into text through the string tables in [localization](localization.md).

## Repository layout

```
domain/                 pure rules, no openmw.* requires
  survey.lua            geometry, coverage, quality, reduction
  mission.lua           phases, ledger, checkpoints, commands, report
  perils.lua            difficulty population, trap selection, hunch trigger
  fixtures/relay_01.lua generated from specs/fixtures/relay-01.json
tests/                  busted specs, headless
content/                OpenMW data directory for the game
  datum.omwgame / .omwaddon
  scripts/datum/        global coordinator, player adapter, creature adapter
  meshes/ textures/ sound/ fonts/
  l10n/DS/en.yaml       English source strings (locale file naming verified in M0a)
  l10n/DS/pt_BR.yaml    Brazilian Portuguese strings
tools/
  gen_fixture.lua       JSON → Lua table
  check_assets.lua      compares the package with the asset ledger
  check_l10n.lua        key parity, placeholders, gender forms, length budgets
assets/ledger.csv       provenance for every shipped file
specs/                  this specification
```

The engine probe in `specs/probe` stays a test-only profile and never ships.

## Tests and CI

- Run the domain suite with `busted --lua=luajit tests/` from the repository root. It must pass with no window, audio, actor or engine (N05).
- `tools/gen_fixture.lua` uses the pure-Lua `dkjson` library at build time only. A test loads both the JSON and the generated table and asserts they are deeply equal, so the generated file can't drift.
- CI (GitHub Actions on Ubuntu) installs LuaJIT, LuaRocks, busted and dkjson, regenerates the fixture, fails if it differs from the committed file, runs `tools/check_l10n.lua` and runs the suite. Engine smoke runs stay manual until a headless OpenMW run is reliable in CI.
- Numeric comparisons in tests use 0.001 m and 0.01 mm (N02). Threshold decisions use unrounded values.

## Saves

OpenMW `onSave` returns a plain Lua table with `saveVersion = 1` and the fields of the runtime save record in the [survey model](survey-model.md#data-and-integration-contract). `onLoad` restores plain domain data first, then reconnects scene objects when they become active. A save with an unknown `saveVersion` is refused with the unsupported-save message and left untouched.

## Asset ledger

`assets/ledger.csv` has one row per shipped file, with these columns:

`path, kind, source (URL or author), revision, license, attribution, modifications, redistributable_source, ai_tool, ai_inputs, review_outcome, sha256`

The AI columns are empty for non-AI assets. `tools/check_assets.lua` fails if a packaged file has no row, a row has no file, or a hash differs. Engine resources and notices are audited separately (see [OpenMW feasibility](openmw.md)).

## Licensing

Code and machine-read data are MIT ([LICENSE](../LICENSE)). Documentation and original media are CC BY 4.0 ([LICENSES/CC-BY-4.0.txt](../LICENSES/CC-BY-4.0.txt)). MIT is GPL-compatible, so scripts can run on the GPLv3 OpenMW engine without conflict.

- Every third-party asset needs a ledger row whose license permits redistribution in the package. Prefer CC0, CC BY or MIT. Reject non-commercial and no-derivatives licenses.
- Anything derived from the Example Suite template keeps that tree's LICENSE and AUTHORS (see [OpenMW feasibility](openmw.md)).
- Credits list every CC BY attribution the ledger requires.

## PR conventions

Each PR names the milestone and feature IDs it exercises, attaches the evidence listed in the [roadmap](roadmap.md), and updates the spec and fixture in the same PR when an experiment changes a rule.
