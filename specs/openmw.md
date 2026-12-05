# OpenMW feasibility and adoption decision

**Decision, 2 December 2026.** Proceed to a bounded OpenMW 0.51.0 greybox spike. A standalone boot and a player Lua update in third person have run. **Update, 3 December 2026:** the engine probe (M0a.1) ran the unchanged domain inside the engine, rendered both string tables and calibrated ENU. See the [results](#m0a-engine-probe-results-3-december-2026). Production architecture remains provisional until the field interactions, original assets and protection boundary below pass on the same release.

## Runtime evidence

On Linux x86-64, a clean user configuration loaded only the engine's built-in scripts, the upstream game template and the repository's player probe. The release reported revision `f4bec41444`. The template came from Example Suite revision `5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9`. The template master SHA-256 was `376ed9ee516e26f05a95aae247eaaff49b5f1e51b8bbd0c334994c22ecb29116`. The archive must contain real Git LFS objects. A pointer file makes esmtool report an invalid format.

| Observed | Interpretation |
| --- | --- |
| esmtool parsed template.omwgame and found the exterior cell Island at (0,0). The runtime loaded that cell and advanced simulation updates. | A standalone content root works without Morrowind.esm or its archives. |
| After a player script requested third person, the camera reported thirdPerson=true. The Controls and Combat interfaces were visible to the player script. | The camera request and script context work. Animation quality, weapon behavior and the appearance of the rendered character need separate tests. |
| Mesa llvmpipe rendered offscreen with audio disabled. The log reported missing energy-bar textures, hu_male.dds and ash, blight, snow and blizzard meshes. | This test checks boot and Lua execution. Validate every asset actually referenced in the shipping profile, including UI/character defaults. Supply original replacements or point unused effects to appropriate licensed resources. |

### Reproduce the probe

`tools/omw_probe.sh` builds a fresh, throwaway profile and runs the engine with the pinned template and the test-only probe in `specs/probe`:

1. Extract the [Linux release](https://github.com/OpenMW/openmw/releases/tag/openmw-0.51.0). The archive's SHA-256 is `a39459e6adad06163eb0ffd4d80229e13aec8748211c3dfd5bf95c204ae68f0b`.
2. Clone the [example suite](https://gitlab.com/OpenMW/example-suite/-/tree/5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9) and check out the pinned revision, then run `git lfs pull --include "game_template/**"`. A pointer file instead of an LFS object makes esmtool report an invalid format.
3. On a headless Linux machine, install Mesa: `sudo apt-get install libegl1 libegl-mesa0 libgl1-mesa-dri libgl1 libglx-mesa0`. Without it the engine stops with "Could not load EGL library".
4. Run:

```sh
tools/omw_probe.sh /path/to/openmw-0.51.0-Linux-64Bit /path/to/example-suite --locale pt_BR
# --display xvfb also saves screenshots; --extra-data DIR adds a data directory last
```

The script copies `domain/` into a staging data directory, so the engine's `require('domain.survey')` loads exactly the files the headless tests run. It also adds `content/` (string tables, the generated valley `datum.omwaddon`, `datum.omwscripts` and `scripts/datum/`) and the probe. It prints the `DATUM_*` markers and the missing-resource lines. It exits non-zero if a marker is missing, the in-engine domain self-test fails, the land misses a fixture height (`DATUM_TERRAIN`) or a new game does not start at the entry spawn (`DATUM_SPAWN`). With `--display xvfb` it also saves one capture per valley viewpoint (`DATUM_SHOT <name>`). The probe quits the engine when it is done. The `Engine probe` workflow runs it in CI, in both languages, whenever `content/`, `domain/` or the probe changes.

## M0a engine probe results (3 December 2026)

These were measured headless on Linux x86-64: Ubuntu 24.04, Mesa llvmpipe, offscreen and under Xvfb at 1280×720, with sound off. The release reported revision `f4bec41444`, and the template master SHA-256 matched. Every run reproduced the earlier smoke marker `DATUM_PROBE cell=exterior(0, 0, "sys::default") thirdPerson=true`.

| Check | Result | Consequence |
| --- | --- | --- |
| Pure domain inside the engine | A global script `require`s the unchanged `domain/` modules and the generated fixture. It replays the golden and trap-selection cases and a full scripted mission (install, 30 s setup at 60 Hz, five dwells, submit). 20/20 checks pass. The engine reports `Lua 5.1`, and no `jit` table is visible to scripts. | The Lua 5.1 subset rule holds. The adapters can call the domain directly. |
| String tables | `l10n/DS/en.yaml` and `l10n/DS/pt_BR.yaml` load under `core.l10n('DS')`, chosen by the `preferred locales` setting in `[General]`. A gender `select` gives Agrimensor/Agrimensora. An apostrophe before a letter is literal. A missing key renders as the key itself. | The locale file name is `pt_BR.yaml`. Parity is enforced in CI, so a missing pt-BR key never reaches a build. |
| Numbers | The locale picks the decimal separator by itself (`13.5` / `13,5`). The skeleton `::.0 group-off` gives 0.1 m and `::precision-integer group-off` whole units: `110,0 m`, `14 mm`. | Adapters pass raw numbers. The format lives in the string (L06). |
| UI font, pt-BR | The default UI font, MysticCards, has every pt-BR letter, but on capitals the accents are squashed into the letter tops, so É and Ê read like “e” ([capture](evidence/m0a/ui-font-pt_BR.png), top). It has no glyph for “·” (U+00B7), which the HUD strings use, and draws “_” instead. An override `fonts/MysticCards.omwfont` in a later data directory replaced it cleanly (bottom row, with the engine's DejaVu LGC Sans Mono). | L09 fails for the default font. [M0a.2d](#m0a2d-font-and-locomotion-5-december-2026) ships Atkinson Hyperlegible instead and repeats the capture. |
| Engine UI text | The release has no pt-BR file for its own l10n contexts (`Interface`, `OMWControls`, `OMWCamera`, ...). | Any engine menu the player sees, such as settings, needs `l10n/<Context>/pt_BR.yaml` shipped by the game (N08). M2 lists the visible contexts. |
| Third person | The camera switched to third person, and the template character renders ([capture](evidence/m0a/third-person-pt_BR.png)). | As expected. Animation quality is still an asset task. |
| Missing resources | `textures/hu_male.dds`, the three `menu_small_energy_bar_*.dds`, and the `ashcloud`, `blightcloud`, `snow` and `blizzard` meshes. | The same list as before. The HUD bars need a project texture (already in [controls and HUD](controls-and-hud.md#hud-layout-at-1280720)), and the weather effects must be pointed at our own or no meshes. |

### ENU calibration

Remeasured on 3 December 2026 on a workstation (Ubuntu 24.04, GTX 1050, driver 535.309.01), three runs. The probe locks mouse look and overrides movement, because player input disturbed earlier runs.

| Measurement | Result |
| --- | --- |
| Axes | Yaw 0, 90, 180 and 270 walk on bearings 0, 90, 180 and 270. Strafing right at yaw 0 goes to 90. Gravity pulls along -Z. So **east = +X, north = +Y, up = +Z**, right-handed. |
| Movement in engine units | Walk 150, strafe 112.5, run 337.5 units/s as reported by the engine. Measured displacement agrees within 0.6 %. This does not use the metre constant. |
| Scale | **69.99125109 units per metre is a project convention, not a measurement.** The API exposes no metre. The earlier "20.0000 m" read-back used the constant in both directions, so it only checks the transform. At this scale the character is 133.4 units, or 1.91 m, and gravity (620 to 642 units/s2) is about 8.9 to 9.2 m/s2. Plausible, not proof. |
| Template speeds at this scale | Walk 2.14, strafe 1.61, run 4.82 m/s. The [targets](encounter-tuning.md) are 1.6 and 5.0, which [M0a.2d](#m0a2d-font-and-locomotion-5-december-2026) sets. |

NVIDIA driver 535 crashes in `libnvidia-tls` at startup on this machine. `__GL_WRITE_TEXT_SECTION=0` avoids it. Changing the language in the settings menu needs a restart, and the menu says so (L02). Engine menus stay English until we translate them. Portuguese work is deferred until the game is playable.

### Still open after M0a.1

- Original assets (AI-agent-generated atmospheric exterior cell and mutant insect, survey prop, rig, kit), the asset ledger, the replacement UI font, a workstation capture and the reference hardware (Q06) make up M0a.2. M0a.2a below delivered the land and the ledger.

## M0a.2a generated valley land (5 December 2026)

`tools/gen_valley.py` writes `content/datum.omwaddon`, an ESM3 addon on top of `template.omwgame`, and six ground textures. It uses only the Python standard library (`tools/esm3.py` writes the records), so CI regenerates it and fails on any drift. The land is fictional and seeded (seed 1907). See [world layout](world-layout.md#engine-placement) for how it is placed.

| Check | Result | Consequence |
| --- | --- | --- |
| Land records | 36 exterior cells (−2…3 × −2…3) with `LAND` heights, normals, vertex colours and texture indices, six `LTEX` records and a `REGN` with foggy and overcast weather. The engine loads them over the template's island without errors. | Writing ESM3 directly works. The CS is not needed for land. |
| Fixture heights | `core.land.getHeightAt` at all 73 anchors (marks, clues, landmarks, patrol, spawn, retreat and trap nodes, path vertices) is within 0.057 m of the fixture, which is the 8-unit height step. The generator checks the same anchors in the file it wrote, under both triangle splits of each quad. | Content checks for heights are automated in CI and in the engine. |
| Paths | Inside the road and paths the steepest slope is 10.5°. The valley floor follows the route, and the sides rise into mountains up to about 296 m outside the playable area. | Walkable at the template's slope limit. Walking every route with a test actor waits for M3. |
| New game | A global script (`scripts/datum/bootstrap.lua`) puts a new game's player at the entry spawn, facing the clearing, and fixes the hour at 17.5 with the game time scale at 0. The probe reads the spawn back to 0.0000 m. | F01's starting position. Loading a save keeps the saved position. |
| Rendering | Under Xvfb (llvmpipe, 1280×720) the [viewpoints](evidence/m0a2/terrain-views.jpg) show a dim, foggy valley, mountains in the fog and the warmer, brighter clearing. The vertex colours darken the valley and light the refuge and its ring. | Land and refuge contrast only. Landmarks, vegetation, light and the creature follow in M0a.2b–d. The workstation capture is still owed. |

## M0a.2b landmarks (5 December 2026)

`tools/gen_props.py` builds 13 props with the small mesh kit in `tools/meshkit.py` and writes them as COLLADA 1.4.1 in engine units with Z up, like the template's own meshes. `tools/gen_valley.py` adds a `STAT` record per prop and places 43 references in the cells. The generated text is deterministic, so CI compares it byte for byte.

| Check | Result | Consequence |
| --- | --- | --- |
| Import | Every mesh loads with its texture and no errors. A material needs an ambient term, otherwise the props render nearly black under the foggy weather. Binding `UV0` with `bind_vertex_input` avoids the template meshes' `CHANNEL1` warning. | Hand-written COLLADA is a validated static export path (A10). Rigged and animated meshes are still to be tested (M0a.2d). |
| Collision | A node named `collision` gives the collision shape and is not drawn. Walking east at the rock for 3.5 s stops 3.5 m short of its centre. Walking at the pump-house west wall stops 0.2 m short of it, which is the actor's radius. Walking north through the doorway ends inside, beside the field book. | F01's collision check and the F07 line-of-sight walls work. Flush marks, stakes and small props have no collision, so the player can stand on a mark. |
| Orientation | A reference's Z rotation turns the model clockwise seen from above, like a bearing. The K03 notice on the mast faces the approach road. | Props use bearings for yaw. |
## M0a.2c vegetation and atmosphere (5 December 2026)

`tools/gen_flora.py` generates eight vegetation models (three conifers, two dead trees, a shrub, a fallen log and the BR01 brush patch) and four textures, and places 1,708 of them. The open asset hosts named in A04 cannot be reached from the build environment, so these are the procedural fallback the asset pipeline allows. They may stay final. The addon also carries an invisible warm light, `ds_refuge_sun`, 9 m above B01 with a 34 m radius.

| Check | Result | Consequence |
| --- | --- | --- |
| Weather | A global script can rewrite weather records: the foggy, overcast and cloudy records get one cold grey-green palette for fog, sky, ambient light and sun, and differ only in fog depth. A weather change takes about a minute of real time, however the game clock runs, so a new game opened in clear weather and faded into fog. `world.advanceTime`, like waiting, applies the pending change at once. Setting the `GameHour` variable from Lua did not move the clock (it stayed at 8.00), and `world.advanceTime` to 17.5 did. The probe now requires `weather=foggy hour=17.50`. | Bootstrap: change to foggy, advance to 17:30, then set the game time scale to 0. Weather changes in play, as fog density only, need a transition the player can watch. |
| Refuge | The light and the vertex colours make the clearing a warm, bright island seen from the forest and the road ([captures](evidence/m0a2/atmosphere-views.jpg)). | F02's light contrast. Birdsong and the boundary sound need audio assets. |
| Collision | Trunks and logs collide, foliage does not. Walking along the weed cut at BR01 stops 2.95 m from its centre (radius 3 m), so the cut is blocked until the brush is cleared. | F06 can swap BR01 for a cleared variant. |
| Camera | The lowest foliage tier starts at a third of the tree's height, so the third-person camera stays below the canopy. | Keep that rule for replacement trees. |
| Frame rate | 14.3 frames per second during the viewpoint tour, under llvmpipe at 1280×720 on four CPU cores, teleports and captures included. | Not an N03 measurement. The workstation run is still owed. |

## M0a.2e creature and kit (5 December 2026)

`tools/gen_creature.py` builds the mutant ant with `tools/rigkit.py`, a skinned and animated COLLADA writer that follows the layout of the engine's example creature: a `collision` node, a `rig` node whose root joint is `Bip01`, one `<animation_clip>` per group with channels timed from zero, and the text keys in `meshes/datum/ds_mutant_ant.txt`. It has 28 bones (a humanoid layout plus gaster, mandibles, antennae and a second pair of arms), 6,860 rigid triangles on three procedural textures, and six groups: idle, walkforward, runforward, attack1 (with `attack1: hit`), hit1 and death1. `Bip01` carries the root motion of the walk (the fixture's 2.0 m/s patrol speed) and the run (4.33 m/s, the mean pursuit speed). The record `ds_mutant_ant` takes its health, damage and Speed from the fixture's default level, is not hostile and has no engine name. Nothing places it; the probe spawns one at runtime. `tools/gen_kit.py` builds the base station, the rover pack and the field controller with named socket nodes. Both antenna reference points sit at `rover.antennaHeightM`, and the generator checks them and the creature's animation contract.

| Check | Result | Consequence |
| --- | --- | --- |
| Import | The engine loads the creature with no warnings: all six groups, the `attack1: hit` key at 4.683 s and the bone `Bip01` (`DATUM_ANT ready`). | The engine reads this skinned COLLADA layout. Later creatures can reuse `rigkit.py`. |
| Animation | Spawned on the road ahead of the entry spawn, the ant idles. Sent on a travel package it walks with walkforward, and sent into combat against the player it runs with runforward and strikes with attack1. Set to zero health it plays death1, ends dead and stays down ([captures](evidence/m0a2/creature-views.jpg)). | Patrol, pursuit, attack and death have readable animations. Retreat reuses the walk. Hit1 is not yet triggered in the probe. |
| Speed | The engine's walk and run speeds for the ant are both 2.01 m/s (Speed 46). Mid-walk it covers 2.00 m/s, matching the engine's 2.01. | In this engine creatures run no faster than they walk. Pursuit at 4.0 or 4.5 m/s needs the encounter scripts to raise Speed while pursuing (M0b). |
| Runtime population | A global script creates the ant, attaches a script, drives it with AI packages and removes it out of sight. | Covers one creature of the M0b population check. Save and load with live creatures is still M0b. |
| Kit | The base station placed on B01 by a global script sits 0.000 m from the mark. The rover pack, attached with `animation.addVfx` to the player's root bone `Bip01`, stays on the back and keeps its antenna beside the head ([capture](evidence/m0a2/creature-views.jpg), last tile). | M2 can install the base with `ds_base_station` and show the pack on the player without editing the character. The engine has no socket query, so socket positions are checked by the generator. |
| Look | In the fog the ant reads as a dark, hunched figure with a heavy gaster and twitching extra limbs. The [model sheet](evidence/m0a2/creature-sheet.png) shows every pose from the generator's own preview renderer. | A09's silhouette and readable animation. The workstation capture still owes a review at full quality. |

## M0a.2d font and locomotion (5 December 2026)

The UI font is Atkinson Hyperlegible Regular 1.006 (SIL Open Font License 1.1), shipped as `content/fonts/AtkinsonHyperlegible-Regular.otf` with its license and the definition `content/fonts/DatumSans.omwfont`. The line `fallback=Fonts_Font_0,DatumSans` in `openmw.cfg` selects it, and the probe writes that line. The player's speeds are four game settings in the generated addon, computed from the fixture's `encounter.player`, and `content/scripts/datum/player.lua` applies its `jumpEnabled`.

| Check | Result | Consequence |
| --- | --- | --- |
| UI font | With the fallback line, the engine loads `DatumSans` and not MysticCards. Capitals keep their accents apart from the letter, and “·”, “–” and “—” render, in English and pt-BR ([capture](evidence/m0a2/ui-font.png)). At the template's resolution of 70 the text was too small to read the accents, so the definition uses 96. `tools/check_assets.py` reads each packaged font's character map and fails if the pt-BR test string or the HUD punctuation is missing; it confirms MysticCards lacks “·”. | L09 passes for the UI font. The shipped `openmw.cfg` must carry the fallback line (M6). The journal and book fonts are not used yet. |
| Speeds | `fMinWalkSpeed` = `fMaxWalkSpeed` = 1.6 m/s in units, `fAthleticsRunBonus` = 0 and `fBaseRunMultiplier` = run / walk = 3.125, so the speeds do not depend on the character's Speed or Athletics. The engine reports 111.99 units/s walking and 349.96 running. Measured over 1.2 s: walk 1.59 to 1.60 m/s and run 5.02 to 5.05 m/s in both runs (`DATUM_LOCOMOTION`, within 3 %). Strafing is 1.20 m/s (0.75 of walk). | Encounter tuning's 1.6 and 5.0 m/s hold. Creatures keep their own settings. Encumbrance still slows the player; M2 sets the kit's weight. |
| Jump | The player script turns the Jumping control switch off on start and load. Pressing Jump through the input layer rises 1.76 to 1.83 m with the switch forced on and 0.00 m as shipped (`DATUM_JUMP`). | No jump in the slice, as the fixture says. The dodge (M0b) is separate. |

## Candidate interfaces and required proofs

| Capability and evidence | Smallest runtime experiment | Decision if it fails |
| --- | --- | --- |
| Standalone world and assets. OpenMW-CS supports world records. The upstream docs describe static and animated COLLADA imports. The template includes implicit model settings. | Create one original atmospheric exterior landscape and landmark, collidable survey prop, brush patch, rigged surveyor with backpack and AI-agent-generated animated mutant insect. Import them into a clean profile and walk around them. Inspect textures, orientation, scale, animation keys, collision and log. | Change export preset or rig and repeat on a single asset. Use isolated disposable test geometry for export troubleshooting only; keep the playable landscape atmospheric from the first world milestone. See [asset pipeline](asset-pipeline.md). |
| Input, inventory, activation and HUD. The release documents global Activation, player Controls/Camera, item use and UI. | Walk and run, toggle kit, place a receiver once, sample position, hold a timed occupation and show one reason on the HUD. Verify metre calibration, pause and a normal save/load. Calibration passes when each axis scale is within 1 % over a displacement of at least 20 m and east, north and up map to the expected engine axes with right-handed orientation. | Isolate missing functionality behind one adapter. Test an explicit interaction prompt if native activation cannot select the point reliably. |
| Dodge and disabled jump. No native dodge exists. | Script a 2.5 m, 0.35 s dodge with a 0.25 s window in which creature hits are ignored, in third person with collision. Disable jump through the Controls interface. Check it against walls, slopes and the setup radius. | Use a short scripted impulse without an animation. Keep invulnerability project-owned in the damage decision. |
| Saving only inside the refuge. It is unverified whether a script can refuse a native save. | Try to block quicksave and menu save while exposed and show the refusal message. Save while protected and confirm success. | On load, if the restored position is exposed and the save was not a checkpoint autosave, restore the newest refuge save or checkpoint instead, with a message. Record the chosen path. |
| Creature AI and the refuge. The release exposes actor-local AI and Combat hit handlers. Handler ordering and the effect on native damage need verification. | Cross the refuge boundary during pursuit and again during an attack already in progress. Check player health before/after, AI targeting, the retreat out of sight, save/load and boundary re-entry. Confirm a weak ant (tolerance 5) stops at the 22 m ring edge and a strong ant (tolerance 6) reaches the 18 m edge. | Prototype a project-owned creature damage decision and patrol leash. Require zero hostile damage in the refuge before adoption. |
| Modern pistol and facão. Melee/ranged combat and nearby spatial queries are documented. A working pistol, suitable aiming and original animations are unverified. A native marksman weapon with ammunition, reskinned as the pistol, is the first candidate. | Equip both original placeholders. Clear the brush once, exercise melee defense and spend one game round against the creature with the pistol. Confirm occlusion, an empty action, ammo persistence, input arbitration and third-person feedback. | Compare native ranged behavior with a small scripted interaction on the pinned build. Keep the pistol requirement. Record a blocker if both paths fail. |
| Runtime population for difficulty. Global scripts are documented as able to create and remove objects. Live stat changes on actors need verification. | Spawn two creatures from a global script at nodes out of sight, change their health and damage while they pursue, make one non-hostile and remove it out of sight. Save and load in between. | Pre-place four disabled creatures per level and enable or disable them instead of creating them. |
| Traps and the hunch arc. Proximity checks and custom UI elements are documented. | Place a trap trigger on a slope, trigger it at walk and run speed, immobilise the player for 2 s, and draw a directional edge arc with chevrons that follows camera yaw. Measure the warning distance in log output. | Use a per-update distance check in the player script instead of a collision trigger. Keep the arc as a simple rotated image. |
| Bilingual text. OpenMW documents Lua localization with per-context YAML files and ICU MessageFormat. Runtime language switching, `select` for gender and the template font's coverage of Portuguese characters need verification. | Show one HUD message, one gendered pt-BR line and one decimal-comma number in en and pt-BR. Switch language from settings and note whether a restart is needed. Render “ÁÀÂÃÉÊÍÓÔÕÚÇ áàâãéêíóôõúç” in every UI font. | Use a project-owned Lua string table with the same keys and a small formatter. Replace any font that lacks the characters. |
| Persistence. Lua onSave/onLoad can serialize script state. onLoad can run while an object is inactive. | Save at 29 s, during occupation, after an acceptance and after delivery. Restore without relying on nearby objects during load. Compare records and retry checkpoint against expected state. | Restore plain domain data first, reconnect scene objects when active, then retry all four cases. |

**Asset provenance.** Record path, source URL or author, revision, license, attribution, modifications and redistributable source/export for each shipped item. For AI-assisted originals record the tool, source inputs and review outcome. Verify the exact files being packaged. The upstream template guide singles out a font, and the pinned tree has its own LICENSE and AUTHORS. Audit the engine resources and notices separately. Keep the upstream example weapons and hub out of the game package.

**Provisional boundary.** Mission definitions, fixtures and unit tests use ordinary data and pure survey rules. A thin global coordinator would own mission progress and consume validated commands. A player-local adapter would handle input, HUD and camera, and creature-local code would handle perception and damage. Pass IDs, positions and typed events across contexts. Verify event ordering and inactive-object behavior in the spike. If an essential check remains blocked, document the smallest failing scene, alternatives tested, and their cost. Revisit the engine decision before setting up production content or switching engines.

### Primary references

- [OpenMW 0.51.0 release](https://openmw.org/2026/openmw-0-51-0-released/) and [versioned Lua interfaces](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/index_interfaces.html)
- [Standalone game template](https://openmw.readthedocs.io/en/stable/reference/modding/openmw-game-template.html) (the `stable` page; pin it to the 0.51.0 docs once a versioned copy is confirmed) and [upstream files at the tested revision](https://gitlab.com/OpenMW/example-suite/-/tree/5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9)
- [Combat hit interface](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_combat.html), [nearby spatial queries](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_nearby.html) and [engine lifecycle handlers](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/engine_handlers.html)
