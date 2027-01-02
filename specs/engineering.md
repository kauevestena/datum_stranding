# Engineering conventions

How the code, content and evidence are organised. These conventions are *(provisional)* and are revised by the first PR that implements them (M0a for content, M1 for the domain).

## Language and runtime

The survey and mission rules are pure Lua 5.1, so the same files run inside OpenMW 0.51.0 and headless under LuaJIT 2.1. The rules in [survey model](survey-model.md#implementation-constraints) apply. Engine adapters are thin OpenMW scripts that convert engine data to plain tables, call the rules and apply the results. The rules return codes and numbers only. The adapters turn them into text through the string tables in [localization](localization.md).

## Repository layout

```
domain/                 pure rules, no openmw.* requires
  survey.lua            geometry, coverage, quality, reduction
  mission.lua           phases, ledger, checkpoints, commands, report
  perils.lua            difficulty population, patrol species, trap selection, trap sight cone, hunch, sunlight
  creature.lua          creature decisions: patrol, pursuit, attack, retreat, search, kept off ground brighter than the creature's tolerance; each species' threat cue; the breach's raid, over the bridge and through the gap
  hide.lua              hiding places: their plan, who is inside, which gap a creature waits at (C7.6)
  harmless.lua          the mantis and the butterfly: where each goes, dances, leaps and cries (C7.5)
  leap.lua              a leap's pace frame by frame, the cricket's and the mantis's (C7.10)
  field.lua             field tools and the dodge: facão reach, noises heard, dodge direction, speed and window
  hud.lua               what the HUD shows: message keys and arguments for reasons and events, progress bars, the RTK panel, pending IDs, the weapon line, the hunch's arc, chevrons, layout and hiss
  journal.lua           the pack journal's entries: the mission's briefing, the field note, in the basement the next commission and the lore revealed, the sample reports and the theory panels shown, then the found clues in fixture order; and its list: which group is open, the rows in view and how they scroll
  teaching.lua          mission 1's theory panels: which are due at each trigger, each shown once, in definition order
  basechoice.lua        the choice of base mark from mission 3: the candidates, what each gives, the definition run from the chosen one
  campaign.lua          the campaign: built missions in order with their briefing and debrief texts, the basement between them, its lore, the handover and the campaign record
  plan.lua              the pack status and the map: base, baseline, corrections, ledger, objectives, map features and projection
  debrief.lua           the debrief: the delivered report as string keys and arguments, in the mission's own words
  route.lua             the reference survey route, its no-kill start windows per leg and level, and the
                        timed planner: the paths' graph, the hides, the space-time search and the escape
  timer.lua             clamped steps and completion epsilon
  clip.lua              the flash drive's clip: which picture of which sheet shows when
  story.lua             a special mission's story stage (mission 5): the bodies found, the drive, the video,
                        the story's own checkpoints
  attack.lua            the breach mission's attack (mission 9): the fall, the people and the creatures everywhere in
                        the quarter, the beacon, the boxes, the soldiers, the end, and the attack's own checkpoints
  duel.lua              the final mission's duel (mission 10): Kauê's coming, the jam, his lines, the shield, his
                        conduct and bash, the wound, the account, the duel's own checkpoints and the game's end
  truths.lua            a truth mission's sites (missions 6 to 8): each seen once within its sight radius, kept over
                        a restore and a load, in the journal after the clues, and the debrief's last line
  lastjob.lua           the open job's own state (C7.7): the uncle's things on his mark, the pouch, the lines, and when
                        the creature wakes
  puzzle.lua            a truth mission's records put in order by the player (mission 7): the cards, the questions, the
                        hint, what is kept, and the lore entry that offers it afterwards
  outsider.lua          an outsider met on a mission (mission 6): the call, the talk, the warning, the leaving
  suspicion.lua         what the Surveyor adds to a job (mission 8): the thoughts, the old line's marks, the answer, its
                        figures, kept out of the report
  validate.lua          mission content validation (N07)
  util.lua              deep copy and ordered helpers
  fixtures/bestiary.lua generated from specs/fixtures/bestiary.json (each creature kind's numbers, shared by the missions)
  fixtures/relay_01.lua generated from specs/fixtures/relay-01.json
  fixtures/tutorial_01.lua generated from specs/fixtures/tutorial-01.json
  fixtures/quarry_03.lua generated from specs/fixtures/quarry-03.json (mission 3)
  fixtures/flats_04.lua generated from specs/fixtures/flats-04.json (mission 4)
  fixtures/watchpost_05.lua generated from specs/fixtures/watchpost-05.json (mission 5, with its story stage)
  fixtures/orchard_06.lua generated from specs/fixtures/orchard-06.json (mission 6, with its truth sites)
  fixtures/station_07.lua generated from specs/fixtures/station-07.json (mission 7, with its records)
  fixtures/boundary_08.lua generated from specs/fixtures/boundary-08.json (mission 8, with its contradictions)
  fixtures/breach_09.lua  generated from specs/fixtures/breach-09.json (mission 9, with its attack)
  fixtures/divide_10.lua  generated from specs/fixtures/divide-10.json (mission 10, with its duel)
  fixtures/sawmill_11.lua generated from specs/fixtures/sawmill-11.json (the open job, with the uncle's things)
tests/                  busted specs, headless (*_spec.lua)
.busted                 busted configuration: LuaJIT, tests/ root
content/                OpenMW data directory for the game (domain/ is staged in beside it)
  datum.omwaddon        generated Relay Valley land and prop placements (tools/gen_valley.py), mission 1's home field and the basement interior, loaded over template.omwgame
  datum.omwscripts      script registration
  scripts/datum/        global coordinator, player adapter, creature adapter
    enu.lua             ENU metres <-> engine units and the valley origin (pure, calibrated in M0a)
    valley.lua          fixture anchors and viewpoints in engine terms, per mission frame (pure)
    start.lua           the mission a new game starts: mission 1 (replaced by the probes' standalone slice, specs/probe/standalone)
    resume.lua          whether that new game takes the campaign up there (the playtest package, M6.10)
    current.lua         the mission definition the engine runs: the new game's, the one a save names, the one a switch starts, run from its chosen base mark (pure)
    campaign.lua        the campaign record, the hatch down to the basement after the report, the way home after a later mission's debrief, the lore, the register's commission and base-mark choice, and the stairs up to the next mission (global)
    basement_layout.lua the basement's cell and the places in it, generated by tools/gen_basement.py (pure)
    bootstrap.lua       new-game spawn, each mission's own hour and weather, and the weather palette (global)
    encounter.lua       one ant per active patrol of the level, spawned and removed at runtime; level changes; the attack's creatures put in the world and taken out of it with their health (global)
    creature.lua        creature adapter: sight rays, attack and hit, each kind's voice (custom, per creature)
    walker.lua          the walk and the leap creature.lua and bystander.lua share: AI travel, Speed, turning (module)
    harmless.lua        a mission's mantis or butterfly put in its place, on every level (global)
    bystander.lua       one of those: its walk, its dance and its sounds; no blow touches the mantis (custom, per creature)
    breach.lua          the lower quarter's props during the attack: the fence whole or fallen, the lamps out, the beacon's lights, the soldiers' cart at the gap (global)
    attack.lua          the attack's figures: people, creatures and soldiers near the Surveyor where the domain has them, blood, the bell, the moment of black and the quiet after it (global)
    runner.lua          one of the quarter's people or soldiers: runs to a goal by their own controls, is held, falls, kneels, shoots (custom, on their figure)
    fade.lua            a moment of black over the screen (player)
    divide.lua          Kauê's figure in the final mission: his coming, the restores, the shield's break and its halves, his lines and his fall, his walk while the engine does not move him (global)
    kaue.lua            Kauê's adapter: his conduct by his own controls, the bash, the Surveyor's hits reported to the mission, his talk and his fall (custom, on his figure)
    outsider.lua        mission 6's outsider: her figure on her place, her gestures, her leaving (global)
    person.lua          a person who stands, turns to the Surveyor and cannot be hurt (custom, on their figure)
    lastjob.lua         the uncle's things on his mark and, once the job is closed, the keepsake in the basement (C7.7, global)
    field.lua           the field tools given once, each mission's rounds, brush clearing (global)
    mission.lua         mission state, the base setup timer, commands, the survey action, clue activation, the deployed base, the receiver in the pack, checkpoint autosaves, refuge-only saving and Survival's snares (global)
    menu.lua            writes the checkpoint autosaves (menu)
    player.lua          jump rule, the worn rover pack, E as the survey action, footstep and tool noises, the dodge, the damage decision for creature hits and snares, which trap sites are in view, and no rest (player)
    hud.lua             the slice's HUD on its own layer: protection, health, message line, progress bar, pending IDs, RTK panel, weapon line, the hunch arc and its hiss, F11 (player)
    journal.lua         the pack journal in place of the engine's window, the briefing at the spawn, each theory panel as it falls due, and the station's records put together; the list's clicks and its wheel (player)
    weapons.lua         1 and 2 draw the facão and the pistol, X stows (player)
    plan.lua            the pack status (Tab) and the map (M) in place of the engine's Stats and Map windows; the debrief, and word to the campaign once it is closed (player)
    basechoice.lua      the register's window: the commissions when there are two, the next one's base marks, the flash drive (player)
    video.lua           a special mission's video window: its clip with subtitles, closed once ended (player)
    check.lua           the solution check's window (missions 5 and 10): the fix, the signals, the correlation, Space locks the filter (player)
    talk.lua            the talk window: Kauê's account and the outsider's talk, their pages over the paused game, read on and closed with Space (player)
    closeup.lua         Kauê's close-up at his first line (C6.3; player)
    ending.lua          the game's end: the last frame, the credits roll and the title screen (player)
    settings.lua        the slice's settings page: the difficulty, applied on the next unpaused update (player)
  meshes/ textures/ sound/ fonts/
  l10n/DS/en.yaml       English source strings (locale file naming verified in M0a)
  l10n/DS/pt_BR.yaml    Brazilian Portuguese strings
tools/
  gen_fixture.lua       JSON → Lua table
  gen_valley.py         seeded land, ground textures and the map's relief from the fixture (stdlib Python)
  gen_home.py           mission 1's home field, written into the same addon by gen_valley.py
  gen_quarry.py         mission 3's old quarry: ground through every anchor's height, terraces, props, map
  gen_flats.py          mission 4's reed flats: marsh ground just above the water plane, pools and ditch, props and their meshes, map
  gen_watchpost.py      mission 5's watchpost: the grass ridge through every anchor's height, the hut, the crew and the terminal, map
  gen_orchard.py        mission 6's far orchard: the plain, the stream and the outsiders' rise through every anchor's
                        height, the fruit trees, the windmill, the outsiders' fence, houses and shelter, map
  gen_station.py        mission 7's monitor station: the hill through every anchor's height, the panel field, the
                        windbreak's cypresses, the mast, the field lab, the light cages and the pillar, map
  gen_boundary.py       mission 8's old boundary: the rise through every anchor's height, the stone wall and its
                        hedgerow, the hamlet and its well, the patrol post, the ditch, the old line's holes, map
  gen_breach.py         mission 9's lower quarter: the rise through every anchor's height, the ravine and its
                        bridge, the hall and its lamps, the six houses, the Carbolife fence and its gap, map
  gen_divide.py         mission 10's divide: the broad grass top from the pillar to the crest's corners through
                        every anchor's height, the fall west to the settlement and east to the valley, the
                        valley track, the cairn and the pillar, the thorn scrub, map
  gen_sawmill.py        the open job's old sawmill (C7.7): the rise through every anchor's height, the haul road, the mill,
                        the hill of sawdust with the lair, the stumps and trunks, the uncle's things, map
  gen_basement.py       the White Dovers' basement: its interior cell, meshes, activators and lamp, written into the same addon by gen_valley.py
  esm3.py               minimal ESM3 record writer used by gen_valley.py
  gen_props.py          generated landmark and prop meshes, textures and placements
  gen_flora.py          generated vegetation meshes, textures and placements
  gen_bugs.py           the insects' bodies and textures, sculpted for the game (C7.2 on): the ant, the wasp, the ladybug, the bee and the termite in three looks each, the cricket, the fly, the cockroach, the mantis, the butterfly and the Rhinoceros Bug in one; kept in bugs/*.json; numpy; --check, --preview
  sculptkit.py          the sculpting shapes and shell textures gen_bugs.py uses
  gen_creature.py       the mutant ant: rig, animations and creature records for its three looks
  gen_people.py         generated people on Kauê's skeleton: Dalva; their clothes' atlas and creature records
  gen_people_heads.py   their heads, sculpted and wrapped as Kauê's (run by hand; the results are kept)
  gen_winged.py         the crooked-winged wasp: the ant's rig and poses with crooked wings on the biped arm bones, the rattle group, creature records for its three looks
  gen_upright.py        the ladybug, the bee, the fly, the termite and the cockroach: the ant's bones at their own lengths, their own poses, creature records (C7.3, C7.4)
  gen_cricket.py        the cricket: a rig of its own on six legs, the leap, its creature record (C7.3)
  gen_hides.py          the four hiding places on the plan of domain/hide.lua: a store, a shed and a container (C7.6), and a log stack (C7.7)
  gen_crouch.py         the Surveyor's crouch: a rig with the template's skeleton and new crouched clips (needs the suite; run by hand; A03, C7.6)
  gen_harmless.py       the mantis and the butterfly: their rigs, the dance and the leap, the limp and the fall under its wings, their creature records (C7.5)
  gen_rhinoceros.py     the Rhinoceros Bug: its rig, the sleep, the waking, the roar, the charge on all fours and the reach into a gap, its creature record (C7.7)
  gen_kit.py            generated survey kit meshes with sockets
  gen_tools.py          generated field tools (pistol, rounds, facão) and the cut brush: meshes, textures, WEAP records
  gen_body.py           the two surveyors' bodies from the template's CC0 body: clothes, hair, reshaping (needs the suite; A03)
  gen_swap.py           replacement head and base station for the asset swap check, as extra data (asset pipeline acceptance)
  gen_face_test.py      a rigged generic test head and a morph-target head for the facial feasibility probe (A02; not shipped)
  gen_kaue.py           Kauê's palette, his head for his figure, and a bust to capture it (omw_probe.sh --kaue; not shipped)
  gen_kaue_head.py      Kauê's head and scarf for the game (C6.2): the clip's sculpted man in a light mesh (kept in kaue_head.json) and its texture; needs numpy
  gen_kaue_figure.py    Kauê's figure for mission 10 (C5.8a): his rig, clothes, face (gen_kaue.py) and shield, with it and without it, the broken halves, the clothes' texture atlas, creature and static records
  gen_clip.py           the flash drive's animated clip (mission 5), ray traced and packed in sheets (C3.5; numpy, Pillow)
  clip_face.py          Kauê's face in that clip, a sculpted signed-distance surface (gen_clip.py's)
  gen_video.py          the finale's last frame, a still (mission 10); --check in CI
  gen_audio.py          generated sound cues: the hunch hiss, pre-panned in 8 directions, the creatures' voices and the wing rattle, with their sound records (stdlib Python)
  gen_music.py          the original soundtrack, composed as data (numpy and ffmpeg; the approved pieces in content/music/datum are pinned by the ledger)
  synth.py              the soundtrack's instruments, synthesised without samples (numpy)
  music_first/          the generator and the instruments of the title's, the field's and the pursuit's first versions, kept as they were
  gen_hud.py            generated HUD icons, bars and the hunch atlas (arc and chevron in 24 directions)
  meshkit.py            procedural mesh primitives and the COLLADA writer
  rigkit.py             skinned, animated COLLADA writer and pose preview
  procnoise.py          seeded noise shared by the generators
  check_assets.py       compares content/ with the asset ledger; fonts cover the pt-BR letters; animation keys lie inside their clips
  check_l10n.lua        key parity, placeholders, gender forms, length budgets
  check_content.lua     validates every mission definition before play (N07, M6.6)
  check_engine_l10n.py  the engine contexts' pt_BR files against the engine's English (M6.3)
  omw_probe.sh          clean-profile engine probe (headless, Xvfb or the desktop's own display)
  package.sh            the distributable package (M6.1), with package_texts.py; --playtest adds playtest.sh and PLAYTEST.txt (M6.10)
  check_playtest.sh     begins a new game at each mission with the playtest package (M6.10)
  input_v3.xml          the default key bindings of a fresh profile (K1)
  gen_menu.py           the title screen, menu buttons and credits roll per language (M6.2)
  route_replay.lua      replays a stuck route search headless from the route probe's log
assets/ledger.csv       provenance for every shipped file
specs/                  this specification
```

The engine probe in `specs/probe` stays a test-only profile and never ships. `route.omwscripts` replaces its scripts with the route autopilot (`scripts/route.lua`, `scripts/route_global.lua`) for `omw_probe.sh --route LEVEL`. `perf.omwscripts` replaces them with the frame-time probe (`scripts/perf.lua`) for `omw_probe.sh --perf`. `dodge.omwscripts` replaces them with the dodge probe (`scripts/dodge.lua`, `scripts/dodge_global.lua`) for `omw_probe.sh --dodge FPS`, and `leap.omwscripts` with the leap probe (`scripts/leap.lua`, `scripts/leap_global.lua`, `scripts/leap_one.lua`) for `omw_probe.sh --leap FPS`. `snares.omwscripts` replaces them with the snares' probe (`scripts/snares.lua`, `scripts/snares_global.lua`) for `omw_probe.sh --snares`. `mission1.omwscripts` replaces them with the mission 1 autopilot (`scripts/mission1.lua`, `scripts/mission1_global.lua`) for `omw_probe.sh --mission1`. `campaign.omwscripts` replaces them with the campaign autopilot (`scripts/campaign_probe.lua`) for `omw_probe.sh --campaign`, which starts a new game as a player would. `quarry.omwscripts` replaces them with the mission 3 autopilot (`scripts/quarry.lua`, with `scripts/mission1_global.lua`) for `omw_probe.sh --quarry BASE`. Every other probe stages `standalone/scripts/datum/start.lua`, so its new game starts Relay Valley by itself, as before C1.5. Its own strings use a separate `DSProbe` l10n context. `specs/evidence/` keeps milestone captures, which show CC0 template assets.

## Tests and CI

- Run the domain suite with `busted` from the repository root. `.busted` selects LuaJIT and the `tests/` directory, so it is the same as `busted --lua=luajit tests/`. It must pass with no window, audio, actor or engine (N05).
- Install the tools from the Ubuntu archive: `sudo apt-get install luajit lua-busted lua-dkjson`. These are the same versions CI uses. LuaRocks also works where it is reachable.
- After editing the JSON fixture, run `luajit tools/gen_fixture.lua` and commit the regenerated `domain/fixtures/relay_01.lua` with it.
- `tools/gen_fixture.lua` uses the pure-Lua `dkjson` library at build time only. A test loads both the JSON and the generated table and asserts they are deeply equal, so the generated file can't drift.
- CI (`.github/workflows/domain.yml`, GitHub Actions on Ubuntu) installs LuaJIT, busted and dkjson from apt. It regenerates the fixture, fails if it differs from the committed file and runs the suite. It also runs `tools/check_content.lua` (every mission definition through `domain/validate.lua`), `tools/check_l10n.lua`, `python3 tools/gen_valley.py --check` (the land and textures must match a fresh generation; textures are compared by pixels, because zlib builds compress differently), `python3 tools/check_patrols.py` (no creature starts or turns within a metre of anything solid, no mesh is solid all over because its collision node was forgotten, and every gap of a shelter is high enough to walk through), `python3 tools/check_assets.py` and `python3 tools/gen_swap.py --check` (the swap check's base station keeps the asset interface's sockets).
- After changing the fixture's layout or the generator, run `python3 tools/gen_valley.py`, then `python3 tools/check_assets.py --update` once you have looked at the result in the engine, and commit the addon, textures and ledger together.
- `.github/workflows/engine-probe.yml` downloads the pinned engine and template, verifies their SHA-256 and runs `tools/omw_probe.sh` in English and pt-BR, one job per locale, under Xvfb (Mesa llvmpipe) and keeps the captures. Its route job runs `--route easy` in both locales and `--route medium` in English, and fails unless the survey reaches the submission without harm or an incapacitation. Its `route-long` job runs `--route hard` and `--route survival` for up to 50 minutes of game time each, only when the workflow is started by hand: the engine's frame timing makes those runs differ, and one may fail where the next passes. Its `package` job builds the package with `tools/package.sh`, unpacks the archive, checks its manifest and runs `--package --offline --route easy` on it (M6.1), then `--menu` in both languages and a check of `play.sh`'s language choice (M6.2), and `check_engine_l10n.py` against the pinned engine (M6.3). Each Easy route's quick save, and the package's, is loaded again with `--load` in the other language and its debrief checked (M6.4). The probe job also runs `--broken-content`, and each Easy route job loads its save with `--bump-save-version`, in the other language (M6.6). Each probe job also plays mission 1 with `--mission1` and loads its save again (C1.3b), and, in English, plays it on Medium with `--mission1 --level medium` (C1.6), then plays a new game through mission 1 to the basement and up to Relay Valley with `--campaign`, and loads the basement save again to play on through Relay Valley and the quarry and home (C1.5, C2.5). Its `quarry` job plays mission 3 with `--quarry` from B31 on Easy in English, from B32 on Easy in pt-BR and from B31 on Medium in English (C2.5). The English probe job runs `--perf` to check the frame-time probe; in software rendering it misses N03's target, which is accepted there (M6.7). It also runs `--dodge` and `--leap` at 20, 30 and 60 frames a second, and fails when a dodge misses its distance or a leap its landing place (C7.9, C7.10). And it runs `--snares`, which fails when one of the four kinds of snare does not show, spring or come apart as it should (C7.11). It runs when `content/`, `domain/` or the probe changes, and on demand. Visual review of the captures and layout is still manual.
- Numeric comparisons in tests use 0.001 m and 0.001 mm (N02). Threshold decisions use unrounded values.

## Wiki synchronization

The specifications are the source of truth for lore, backstory, installation, and technical instructions. Change the relevant specification first. Record any wiki-facing wording changes in [the article specifications](wiki/articles.json) or [the installation specification](wiki/installation.json) in the same PR. The canon page draws its text directly from [the story specification](world-and-story.md).

- After changing an article specification, run `python3 tools/build_wiki.py` to regenerate the HTML in `docs/`.
- When the builder flags a changed source, check the affected articles against that source, edit the article specifications as needed, then run `python3 tools/build_wiki.py --reviewed`. Commit the updated specifications, source review and generated HTML together.
- The Wiki sync workflow regenerates the expected HTML and checks it against the committed pages. It also checks that the wiki has been reviewed against changes to the source specifications it covers. Fix failures in the specifications and regenerate the site.

Use `python3 tools/build_wiki.py --check` to run the same check locally. The generated HTML is what GitHub Pages serves from `docs/`.

### Creature and character pages

Every kind of risen insect and every human character has a page of its own ([Q43](open-questions.md#decided)), with a sidebar beside its first paragraph as the large game wikis have: the name, a picture with its caption, then facts in titled groups.

- **An insect's sidebar** gives its name in Portuguese, the insect it was, its role, size and first mission; its health, the bullets and strikes that end it, its damage and its speed on Medium and on Hard and Survival; the light it endures; and whether it is in the game yet. The page says how it behaves, where it is met and how to deal with it.
- **A kind's numbers come from `specs/fixtures/bestiary.json`**, read by the builder, once the kind is in it. A change of the game's numbers shows on the wiki as soon as it is rebuilt, and `--check` fails until it is.
- **A person's sidebar** gives their role, community, first mission, ties, what they carry and what becomes of them. A page with the campaign's secrets keeps the spoiler warning.
- **Pictures** are in `docs/images/` and are all the project's own. Whoever is in the game has a portrait of the game's own model in good light (`tools/gen_wiki_images.py`). Until C7.7 a kind not built yet had a concept picture from a rough sculpt, and its caption said so. Someone who is never seen in the game has a plain silhouette, and the caption says so.
- **Taking them again.** `tools/gen_wiki_images.py --studio DIR` writes a small addon with a grey room, lamps and a two-metre ranging pole, none of which ships. `tools/omw_probe.sh … --studio DIR` photographs every sitter there, and a second run with `--surveyor fem` takes Lua. `tools/gen_wiki_images.py --pick` then crops the captures into `docs/images/` and draws the silhouettes. A new sitter is a line in `specs/probe/scripts/studio.lua`.
- Every picture has a text for those who cannot see it. `--check` fails when a picture is missing.

## Saves

OpenMW `onSave` returns a plain Lua table with `saveVersion = 1` and the fields of the runtime save record in the [survey model](survey-model.md#data-and-integration-contract). `onLoad` restores plain domain data first, then reconnects scene objects when they become active. A save with an unknown `saveVersion` is refused with the unsupported-save message and left untouched.

Each engine script also saves the id of the mission it runs (`missionId`) and, on loading, takes that mission's definition before it restores anything else; a save without one is Relay Valley's. The scripts do not share the id through global storage, because a load does not restore it ([C1.3b](openmw.md#c13b-mission-loading-15-december-2026)). The campaign record (`scripts/datum/campaign.lua`) is saved the same way, beside the mission's: a save made in the basement loads back there, after the delivery, and does not deliver again ([C1.5](openmw.md#c15-the-basement-and-the-new-game-15-december-2026)).

In the campaign the save also keeps the campaign record (`domain/campaign.lua`, its own `saveVersion = 1`) beside the mission state: the index of the current mission and where the campaign started, the stage (`MISSION` or `BASEMENT`), the basement visits, each delivered mission's report, level and incapacitations, the lore revealed, what the Surveyor decided about the flash drive, the theory panels seen, the protagonist and the level carried into the next mission. A record with an unknown version, stage or mission is refused the same way. A delivery is recorded once: a repeat after a reload or a second input is refused with `ALREADY_DELIVERED`.

## Asset ledger

`assets/ledger.csv` has one row per shipped file, with these columns:

`path, kind, source (URL or author), revision, license, attribution, modifications, redistributable_source, ai_tool, ai_inputs, review_outcome, sha256`

The AI columns are empty for non-AI assets. `tools/check_assets.py` fails if a file under `content/` has no row, a row has no file, a hash differs, a license is not on its redistributable list or a required column is empty. Scripts, string tables and `.omwscripts` files are project source under the MIT license and have no rows. Procedurally generated files name their generator as source and redistributable source, and the seed as revision. Engine resources and notices are audited separately (see [OpenMW feasibility](openmw.md)). For L09 it also reads the character map of every font a `fonts/*.omwfont` definition names and fails if a pt-BR test character or HUD punctuation mark is missing from the font or from the definition's code ranges.

## Licensing

Code and machine-read data are MIT ([LICENSE](../LICENSE)). Documentation and original media are CC BY 4.0 ([LICENSES/CC-BY-4.0.txt](../LICENSES/CC-BY-4.0.txt)). MIT is GPL-compatible, so scripts can run on the GPLv3 OpenMW engine without conflict.

- Every third-party asset needs a ledger row whose license permits redistribution in the package. Prefer CC0, CC BY or MIT. Reject non-commercial and no-derivatives licenses.
- Anything derived from the Example Suite template keeps that tree's LICENSE and AUTHORS (see [OpenMW feasibility](openmw.md)).
- Credits list every CC BY attribution the ledger requires.

Personal likeness captures and derived assets are excluded from the default original-media license. Keep them private unless the owner explicitly approves distribution under a separately documented license. Follow the [asset pipeline](asset-pipeline.md) for stable asset IDs, acquisition and substitute/replacement rules.

## PR conventions

Each PR names the milestone and feature IDs it exercises, attaches the evidence listed in the [roadmap](roadmap.md), and updates the spec and fixture in the same PR when an experiment changes a rule.
