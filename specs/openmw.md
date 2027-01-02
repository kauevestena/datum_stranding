# OpenMW feasibility and adoption decision

**Decision, 2 December 2026.** Proceed to a bounded OpenMW 0.51.0 greybox spike. A standalone boot and a player Lua update in third person have run. **Update, 3 December 2026:** the engine probe (M0a.1) ran the unchanged domain inside the engine, rendered both string tables and calibrated ENU. See the [results](#m0a-engine-probe-results-3-december-2026). Production architecture remains provisional until the field interactions, original assets and protection boundary below pass on the same release.

**Decision, 5 December 2026: adopt.** The M0b spike ([encounter](#m0b1-encounter-5-december-2026), [field tools and dodge](#m0b2-field-tools-and-dodge-5-december-2026), [persistence](#m0b3-persistence-5-december-2026)) passed every experiment the roadmap set for it on the pinned 0.51.0 release, without engine changes. Production milestones (M2 onward) build on OpenMW 0.51.0 with the boundary below: pure rules in `domain/`, thin engine adapters, project-owned damage, saving and dodge. The [open items](#open-after-m0b) do not block adoption. Each is assigned to the milestone that needs it. Revisit the decision if a later release breaks a recorded finding, or if the reference hardware (Q06) cannot hold the frame budget.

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
# --display xvfb also saves screenshots and runs the save and load checks (needs xvfb,
# imagemagick and xdotool); --extra-data DIR adds a data directory last
```

The script copies `domain/` into a staging data directory, so the engine's `require('domain.survey')` loads exactly the files the headless tests run. It also adds `content/` (string tables, the generated valley `datum.omwaddon`, `datum.omwscripts` and `scripts/datum/`) and the probe. It prints the `DATUM_*` markers and the missing-resource lines. It exits non-zero if a marker is missing, the in-engine domain self-test fails, the land misses a fixture height (`DATUM_TERRAIN`) or a new game does not start at the entry spawn (`DATUM_SPAWN`). With `--display xvfb` it also saves one capture per valley viewpoint (`DATUM_SHOT <name>`) and presses keys in the game window when the probe asks (`DATUM_KEY <key>`, quick save and quick load), so the save and load checks run only there. The probe quits the engine when it is done. The `Engine probe` workflow runs it in CI, in both languages, whenever `content/`, `domain/` or the probe changes.

## M0a engine probe results (3 December 2026)

These were measured headless on Linux x86-64: Ubuntu 24.04, Mesa llvmpipe, offscreen and under Xvfb at 1280×720, with sound off. The release reported revision `f4bec41444`, and the template master SHA-256 matched. Every run reproduced the earlier smoke marker `DATUM_PROBE cell=exterior(0, 0, "sys::default") thirdPerson=true`.

| Check | Result | Consequence |
| --- | --- | --- |
| Pure domain inside the engine | A global script `require`s the unchanged `domain/` modules and the generated fixture. It replays the golden and trap-selection cases and a full scripted mission (install, 30 s setup at 60 Hz, five dwells, submit). 20/20 checks pass. The engine reports `Lua 5.1`, and no `jit` table is visible to scripts. | The Lua 5.1 subset rule holds. The adapters can call the domain directly. |
| String tables | `l10n/DS/en.yaml` and `l10n/DS/pt_BR.yaml` load under `core.l10n('DS')`, chosen by the `preferred locales` setting in `[General]`. A gender `select` gives Agrimensor/Agrimensora. An apostrophe before a letter is literal. A missing key renders as the key itself. | The locale file name is `pt_BR.yaml`. Parity is enforced in CI, so a missing pt-BR key never reaches a build. |
| Numbers | The locale picks the decimal separator by itself (`13.5` / `13,5`). The skeleton `::.0 group-off` gives 0.1 m and `::precision-integer group-off` whole units: `110,0 m`, `14 mm`. | Adapters pass raw numbers. The format lives in the string (L06). |
| UI font, pt-BR | The default UI font, MysticCards, has every pt-BR letter, but on capitals the accents are squashed into the letter tops, so É and Ê read like “e” ([capture](evidence/m0a/ui-font-pt_BR.png), top). It has no glyph for “·” (U+00B7), which the HUD strings use, and draws “_” instead. An override `fonts/MysticCards.omwfont` in a later data directory replaced it cleanly (bottom row, with the engine's DejaVu LGC Sans Mono). | L09 fails for the default font. [M0a.2d](#m0a2d-font-and-locomotion-5-december-2026) ships Atkinson Hyperlegible instead and repeats the capture. |
| Engine UI text | The release has no pt-BR file for its own l10n contexts (`Interface`, `OMWControls`, `OMWCamera`, ...). | Any engine menu the player sees, such as settings, needs `l10n/<Context>/pt_BR.yaml` shipped by the game (N08). Done in [M6.3](#m63-engine-menus-in-portuguese-11-december-2026). |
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

NVIDIA driver 535 crashes in `libnvidia-tls` at startup on this machine. `__GL_WRITE_TEXT_SECTION=0` avoids it. Changing the language in the settings menu needs a restart, and the menu says so (L02). Engine menus stayed English until [M6.3](#m63-engine-menus-in-portuguese-11-december-2026) translated them.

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
| Speeds | `fMinWalkSpeed` = `fMaxWalkSpeed` = 1.6 m/s in units, `fAthleticsRunBonus` = 0 and `fBaseRunMultiplier` = run / walk = 3.125, so the speeds do not depend on the character's Speed or Athletics. The engine reports 111.99 units/s walking and 349.96 running. Measured over 1.2 s: walk 1.59 to 1.60 m/s and run 5.02 to 5.05 m/s in both runs (`DATUM_LOCOMOTION`, within 3 %). Strafing is 1.20 m/s (0.75 of walk). | Encounter tuning's 1.6 and 5.0 m/s hold. Creatures keep their own settings. Encumbrance no longer slows the player ([M2.3](#m23-inventory-and-checkpoints-5-december-2026)). |
| Jump | The player script turns the Jumping control switch off on start and load. Pressing Jump through the input layer rises 1.76 to 1.83 m with the switch forced on and 0.00 m as shipped (`DATUM_JUMP`). | No jump in the slice, as the fixture says. The dodge (M0b) is separate. |

## M0b.1 encounter (5 December 2026)

The first of three M0b PRs. `domain/creature.lua` decides what a mutant ant does from what it senses: patrol, investigate a noise, pursue, attack, retreat and search, with the tolerance edge, sight (range, field of view and a line-of-sight answer) and the choice of retreat node as pure functions with headless tests. `content/scripts/datum/creature.lua` is its engine adapter: it casts the sight rays, walks with AI Travel packages, sets Speed for each mode, plays attack1 and sends the hit. `content/scripts/datum/encounter.lua`, a global script, keeps one ant per active patrol of the current level, and `content/scripts/datum/player.lua` decides every creature hit on the player. Nothing in the valley places an ant; the director spawns them at runtime. The probe ran these checks on C1 on Medium ([captures](evidence/m0b/encounter-views.jpg): pursuit, retreat, the stop at the edge).

| Check | Result | Consequence |
| --- | --- | --- |
| Runtime population | A new game on Medium gets C1 and C2 at their first patrol node at least 40 m from the player. Switching to Hard adds C3 and C4 and sets every ant's health to 100; back to Medium removes C3 and C4 and sets 50; Easy removes them all (`DATUM_ENC population`, four checks). An ant created in the same frame is not in a cell until its teleport lands, and removing it then fails with "Can't remove 0 of 0 items", so the director removes it once it is placed. | Runtime creation and removal replace pre-placed disabled creatures. Changing stats during a pursuit and saving with live ants are still to test (M0b.3). |
| Pursuit speed | Seen at 20 m, C1 pursues at 3.84 to 3.92 m/s measured over one second, with the engine reporting 4.00 m/s at Speed 93 (`DATUM_ENC pursue`, target 4.0). Writing the Speed modifier every frame drifted the value (modified Speed fell to 0 on a patrolling ant). Writing the base value only when it changes holds it. | The adapter sets Speed from `fMinWalkSpeedCreature` and `fMaxWalkSpeedCreature` for patrol, pursuit and retreat. |
| Strike | After the 0.8 s windup the ant's hit takes exactly 25 health (`DATUM_ENC strike`). The built-in hit handler would apply armor (the unarmored rating cut 25 to 24.4) and the engine's difficulty slider, so the player script decides creature hits itself: no damage when protected, otherwise exactly the fixture's damage. The handler runs before the built-in one because content scripts register later, and returning false stops the chain. | Creature damage is project-owned, as the feasibility row asked. The player's own weapons need the same on the creature side (M0b.2). |
| Retreat | C1 attacks again after its recovery. The player steps into the refuge 0.37 s into that 0.8 s windup: the attack lands nothing, and C1 leaves for retreat node 2, the nearest one hidden from the player by a ray test, arriving 0.9 m from it after 15 to 16 s at patrol speed, never nearer the centre than 30 m (`DATUM_ENC retreat`). While retreating it takes no damage from a protected player. | Zero hostile damage across the crossing, including an attack in progress. |
| Tolerance edge | Pursued, the player stops in the bright ring at 19.2 m. The Medium ant (tolerance 5) stops 23.2 m from the centre, at the ring's outer edge plus its stopping distance, then searches and returns to patrol (`DATUM_ENC edge`). The domain tests the Hard and Survival ants (tolerance 6) reaching the 18 m edge. | A weak ant never enters the ring. The Hard run came in [M4b.1](#m4b1-hard-in-the-field-10-december-2026). |
| Veto at the boundary | Hits sent to the player alternately at 17.6 m (inside) and 18.4 m (outside), four times each: the inside hits do nothing and the outside hits land (`DATUM_ENC veto`). | Repeated crossings are safe. |
| Sight | Line of sight from the ant's eye (0.6 m) to the player's (1.6 m) flickered over uneven ground, and a chase ended half a second in. A pursuer that loses sight now runs on to the last position it saw the player at before it searches. | Recorded in encounter tuning. |
| Camera | After 30 s without input the engine's vanity camera orbits the player, and the probe's shots looked backwards. The probe turns the VanityMode control switch off. | Whether the slice keeps the vanity camera is a controls decision. Since [M6.5](#m65-third-person-in-play-11-december-2026) the game turns it off itself. |

## M0b.2 field tools and dodge (5 December 2026)

The second M0b PR. `tools/gen_tools.py` generates the placeholder pistol, its rounds, the facão and the cut brush. The pistol is a native marksman crossbow with bolts for rounds, and the facão is a one-handed short blade, all WEAP records in the generated addon. `content/scripts/datum/field.lua`, a global script, gives the player the facão, the pistol and the fixture's six rounds once, and clears a brush patch. `domain/field.lua` holds the pure rules with headless tests: the facão's reach, which noises a creature hears, and the dodge's direction, speed and window. `content/scripts/datum/player.lua` turns the weapons' animation keys into noises and brush cuts and runs the dodge. The probe ran these checks against C1 on Medium ([captures](evidence/m0b/tools-views.jpg): the facão and the pistol in hand in third person, a facão hit, the cleared brush).

| Check | Result | Consequence |
| --- | --- | --- |
| Kit | A new game holds one facão, one pistol and six rounds (`DATUM_TOOLS kit`). The HUD shows the record names as written in the addon ("Facão", "Pistol"): ESM record names are not localized. The creature's tooltip shows its record id. | M2's HUD names the tools from the string tables. The creature needs a display name or no tooltip. |
| Facão | Wielded, a chop at C1 1.3 m ahead takes exactly 12.5 health (50 to 37.5) as melee damage (`DATUM_TOOLS facao`). The creature script decides the player's hits as the player script decides the creature's: the engine's hit chance, armor and difficulty are not used, and a retreating ant takes nothing from a protected player. | Damage is project-owned on both sides, as the feasibility row asked. |
| Pistol | Readied, one shot at C1 8 m ahead takes exactly 25 health as ranged damage and spends one round, 6 to 5 (`DATUM_TOOLS pistol`). The round shows at the muzzle through an ArrowBone node in the pistol's mesh. | A native marksman weapon with ammunition carries the pistol. No scripted fallback is needed. |
| Empty action | With no rounds left, attacking with the pistol does nothing: no hit and no round spent (`DATUM_TOOLS empty`). | As encounter tuning says. |
| Noise | A shot (radius 60 m) sends C1, 45 m behind the player and out of sight, to investigate 1.9 s after the attack input. That is the time the crossbow animation takes to reach its release key (`DATUM_TOOLS noise`). Footsteps make a walk or a run noise every 0.5 s, by the player's speed. The facão's hit key, the pistol's release key and a dodge make their own noises. | Noises reach the creatures as positions, and the domain decides who hears them. |
| Brush | A facão hit with BR01's edge within 1.5 m, and within 60° of the player's facing, clears it: the patch's static is disabled and a cut-brush static takes its place (`DATUM_TOOLS brush`). The player then walks 4.1 m through the cleared patch (`DATUM_TOOLS brush-walk`). A static with no collision node collides with its drawn mesh, so the cut brush has a tiny buried triangle as collision. While the combat controls are overridden the engine does not move the player, so the probe releases them before walking. | Brush clearing is a scripted swap of statics. The global script saves which patches are cleared. |
| Dodge | Space starts a dodge in the movement direction, backward when standing. The script raises the player's Speed so that a run moves at the dodge's pace, 2.5 m in 0.35 s, and drives the movement controls. The engine moves the player, so walls and slopes stop a dodge as they stop a run. The positions the engine reports trail the movement by one or two frames, so neither a distance check nor feedback from them can steer the dodge: ending on distance overshot to 3.1 m, and ending on time spread from 2.2 to 2.9 m with the frame times. The script adds up the distance it has asked for, frame by frame, and slows the frame that reaches 2.5 m. At 15 frames per second the dodge moved 2.6 to 2.7 m forward, back and left in 0.35 to 0.37 s, and 0.3 m into the pump house's wall (`DATUM_DODGE`, within one frame at its pace). A second press 0.5 s after the first does nothing (1 s cooldown). A creature hit 0.1 s in takes nothing, and one 0.3 s in lands (0.25 s window). The engine's walk speed setting is now twice the walk speed, with the player's Speed held at 0 outside a dodge, so walking and running are unchanged (`DATUM_LOCOMOTION`). | [C7.9](#c79-the-dodge-at-any-frame-rate-1-january-2027) plans each frame before it moves, so the distance no longer depends on the frame rate. The probe teleports with the Looking switch off: with it on, the camera turned the player back to its earlier yaw. |

## M0b.3 persistence (5 December 2026)

The last M0b PR. `content/scripts/datum/mission.lua`, a global script, owns the mission state of the pure domain (`domain/mission.lua`). It feeds the domain the player's position, running, dodging, a drawn weapon and hostile hits every frame, runs its commands (here INSTALL at B01), keeps it in the save and decides whether the engine may save. The probe presses F5 and F9 in the game window under Xvfb, as a player would, and resumes after the load at the step its own save named ([captures](evidence/m0b/persistence-views.jpg): the refused save, the world after the load).

| Check | Result | Consequence |
| --- | --- | --- |
| Save refused outside the refuge | No Lua API blocks a native save. The engine refuses every save while the `CharGenState` global is not -1, but the template's start script runs `EnableMenus`, which sets it to -1 every frame. The generated addon overrides `EnableMenus` with the same menus and no reset (a source-only SCPT record that the engine compiles on load), and the mission script sets `CharGenState` to -1 inside the refuge and 1 outside. F5 at 28 m from the centre writes nothing, and the engine shows "You cannot save your game at this time." The player script adds the slice's reason, "You can only save inside the refuge." (`DATUM_SAVE refused`). F5 at B01 saves (`DATUM_SAVE refuge`). | The native-refusal path works, so the load-time fallback in the feasibility row is not needed. While exposed, the player is "in character generation" to the engine and Lua (`isCharGenFinished` is false): the quick-keys menu does not open, and the main menu's save entry follows the same rule ([M4a.4](#m4a4-rest-pause-menu-and-dodges-6-december-2026)). M2 hides the engine's generic line or accepts it beside the slice's. |
| Interrupted timer | INSTALL at B01 deploys the base and its 30 s setup timer runs. Five seconds in, the player steps 5 m away, out of the 3 m setup radius, and the timer resets (`DATUM_TIMER reset`). Back at B01 it runs again from zero. | The domain's timer rules hold in the engine: clamped steps, a reset on exit. |
| Stats changed during a pursuit | C1 pursues on Medium (health 50). Switching to Hard mid-chase sets its health to 100 and adds C3 and C4, and C1 keeps pursuing (`DATUM_LOAD live`). | Live stat changes need no respawn. |
| Save and load with live creatures | A quick save at 26 s of setup, with four ants on Hard. The base then activates. A quick load restores the level, the four ants (same ids, health and modes), the mission phase and the setup timer, with the epoch increased by one, the kit (rounds, the cleared brush) and the save gate (`DATUM_LOAD restored`). The timer resumes where the save left it: the base activates 3.7 s after the load, 30 s of setup in total (`DATUM_TIMER activated`). Runtime-created ants keep their custom scripts and saved state across the load. The encounter director restarts with every ant on patrol, so each creature reports its restored mode on its first update. | Saves restore plain domain data first, then the scene. The probe saves its own position in its step list and its samples, as any script must: a load rebuilds every Lua script from its saved data. |

### Open after M0b

| Item | Owner and milestone |
| --- | --- |
| The workstation capture, the reference hardware (Q06, decided: the owner's desktop) and the L02 result | Project owner, before M6. |
| Saves after delivery (saves after the acceptances passed in [M3.2](#m32-paths-and-clues-5-december-2026)). Every mark is outside the refuge, so no manual save falls during an occupation; a load discards one (domain tests). | M5. |
| The engine's generic refusal line beside the slice's ([M2.2](#m22-rtk-panel-and-field-hud-5-december-2026)), and record names (the tools in the inventory, the creature's tooltip, the clue props) that are not localized | M6, with the language review. |
| Traps and the hunch arc | M4b. |

## M2.1 survey action and HUD (5 December 2026)

The first M2 PR. E now sends the survey action: `content/scripts/datum/mission.lua` asks the domain which action applies where the player stands (`M.surveyAction`: Install, Observe or Submit at B01 or a point, nothing elsewhere) and runs it as a command. The deployed base stands on B01 while the mission says it is out of the pack. `content/scripts/datum/hud.lua` draws the HUD's top-left, top-centre and bottom-centre regions from `domain/hud.lua`, which maps every reason and event to its string key and arguments, with headless tests that each key exists in both languages with its placeholders. `tools/gen_hud.py` generates one icon shape per feedback state. The probe ran these checks in the persistence scene ([captures](evidence/m2/hud-views.jpg): the setup bar, the missing-points reason).

| Check | Result | Consequence |
| --- | --- | --- |
| Install with E | E at 0.7 m from B01, with the base in the pack, installs it: one base station stands on the mark (`DATUM_BASE placed`), none before (`DATUM_BASE carried`). After a save at 26 s of setup and a load, exactly one station is on B01 (`DATUM_LOAD restored`). The probe first stood 1.0 m away and the install was refused with its reason: the install radius is 1 m in three dimensions. | A runtime-created object kept in a script's saved data survives a load without a duplicate. |
| Reasons on the message line | A refused quick save shows "You can only save inside the refuge." (`DATUM_HUD refused`). E at B01 before activation is Submit, refused with "The base is not online yet." (`DATUM_HUD wrong-phase`). Leaving the setup radius shows the reset line and hides the bar (`DATUM_HUD reset`). After activation, E at B01 lists the five missing points (`DATUM_HUD missing`). | The domain decides each message; the adapter only formats it. |
| Setup bar | While the base initializes, the bottom-centre bar shows INITIALIZING with whole seconds counted down from the elapsed time (`DATUM_HUD setup`). | |
| The engine's HUD | `I.UI.setHudVisibility(false)` hides the engine's bars, weapon and spell icons and minimap. The slice's HUD has its own layer (`DatumHUD`, after `HUD`), which stays visible. | F11 (Toggle HUD) no longer hides the slice's HUD: M2.2 handles it. |
| E and the engine's activation | A trigger handler cannot cancel the engine's own activation, so E still activates what the crosshair points at. Survey sites hold nothing activatable. | Clues stay outside survey context, as the layout already requires. |

## M2.2 RTK panel and field HUD (5 December 2026)

The second M2 PR completes the HUD layout. `domain/hud.lua` builds the bottom-right RTK solution panel from the domain's passive coverage sample every update: the state with its symbol, live H/V only for a valid solution, and the base line. It also builds the top-right pending point IDs and the bottom-left weapon line, with headless tests that every state has its own icon and that each string exists in both languages with its placeholders. The mission script sends the panel only when what it shows changes. `tools/gen_hud.py` adds three symbols: out of range, obstructed and jammed. The probe ran these checks in English and Brazilian Portuguese ([captures](evidence/m2/hud-panel-views.jpg): the fix at B01 and out of range, in both languages).

| Check | Result | Consequence |
| --- | --- | --- |
| RTK panel | Before activation the panel shows NO CORRECTIONS and "No active base" (`DATUM_HUD rtk-nobase`). After activation, at 0.7 m from B01: "FIX · H 10 mm V 18 mm" and "Base B01 · 0.7 m" (`DATUM_HUD rtk-fix`). At 255 m from B01: "OUT OF RANGE" with no H/V, and "B01 is beyond 250 m" (`DATUM_HUD rtk-range`). | The panel follows the domain's coverage between marks and in invalid states. The obstructed and jammed states are covered by the domain tests: the slice has no live obstruction outside P04's patch, and the jam belongs to the finale. |
| Pending IDs | "Pending: P01 P02 P03 P04 P05" until points are accepted, in fixture order. | |
| Weapon line | "Facão" with the facão drawn (`DATUM_HUD weapon-facao`). "Pistol" and "Rounds: 5" after one shot (`DATUM_HUD weapon-pistol`). "stowed" otherwise. The names come from the string tables. The engine's inventory still shows the record names. | |
| F11 | F11 hides the slice's HUD and shows it again. The engine toggles its own HUD on the same key, and the HUD script hides it again on the next frame (`DATUM_HUD toggle-off`, `toggle-on`, Xvfb only). | |
| Layout | In both languages at 1280×720, the six regions do not overlap, and every line drawn fits its region. The obstructed and jammed lines were not drawn in the engine. The longer of them, "RTK SOB INTERFERÊNCIA", is about as long as the drawn "FIXA · H 10 mm V 18 mm". | Check the jammed line in the engine with the finale. |
| The engine's refusal line | The template defines the `sSaveGameDenied` game setting ("You cannot save your game at this time."), and the engine reads its line from it, in every language. A game setting has one value, so it cannot follow the language setting. The slice's localized reason shows on the HUD's message line. | Since [M6.3](#m63-engine-menus-in-portuguese-11-december-2026) the engine reads its line from `OMWEngine:SaveGameDenied` in the slice's tables, in the player's language, rather than from the game setting. |

## M2.3 inventory and checkpoints (5 December 2026)

The third M2 PR. The base receiver is now an item (`ds_base_receiver`, a MISC record with a generated icon), given with the field tools. `content/scripts/datum/mission.lua` keeps it in the pack exactly while the base is carried. Install needs it, it leaves the pack once when the base deploys, and a restored entry checkpoint puts it back. The player wears the rover pack from the start. The entry checkpoint, at mission start, and the active-base checkpoint, on activation, are written as autosaves by a menu script (`content/scripts/datum/menu.lua`), the only kind of script that can save. Each checkpoint has its own slot. The mission script holds the save gate open until the menu script reports the save, so the entry autosave works outside the refuge. ([Captures](evidence/m2/checkpoint-views.jpg): the worn pack beside the kit at B01, and the station on B01 with the fix after the load.)

| Check | Result | Consequence |
| --- | --- | --- |
| F01, Observe on the approach | E on P01's mark before the base is installed is Observe, refused with "The base is not online yet." (`DATUM_HUD observe-approach`). | |
| F03, the base leaves the pack once | The receiver is in the pack before Install and gone after it, with one station on B01 (`DATUM_BASE carried`, `placed`). After a load, still none in the pack and one station (`DATUM_LOAD restored`). | A second Install is Submit at B01, and the domain refuses a second deploy (`ALREADY_INSTALLED`), so no input can make a second receiver. |
| F03, a load just before activation | A quick save at 28.0 s of setup, 2 s before the activation (the roadmap asked for 29 s: the probe keeps a margin for the key press on slower runners), then the player leaves and the setup resets. F9 restores the timer, and the base activates 1.8 to 2.0 s after the load (three runs) (`DATUM_TIMER activated`). | |
| Checkpoint autosaves | A new game writes the entry autosave (`DATUM_CHECKPOINT autosave checkpoint=ENTRY`). The activation writes exactly one more save, the active-base autosave (`DATUM_CHECKPOINT autosave checkpoint=ACTIVE_BASE`, `DATUM_CHECKPOINT saved`). | |
| F9 and the newest save | The engine's quick load loads the newest save of any kind, autosaves included. The probe therefore leaves the setup radius right after its quick save, before the activation's autosave would be newer. | F9 already loads what the field mission's Continue must: the newest of the manual saves and checkpoint autosaves. A Continue entry in the main menu is not checked yet. |
| The worn rover pack | Added from the player script's `onInit`, the pack did not show. Added on the first update, it did not show either once the probe switched to the third-person view: the engine rebuilds the player's model when the view changes between first person and the others, and drops its effects. The player script now wears the pack again on each such change, and the kit capture shows it on the surveyor's back. | Any effect worn on the player is re-applied after a view change. |
| Encumbrance | With the receiver (6 kg) in the pack, the engine's walk speed fell 1.5 % (109.87 units/s against 111.49), and one run measured 1.53 m/s, outside `DATUM_LOCOMOTION`'s 3 %. The addon now sets `fEncumberedMoveEffect` to 0. | The slice has no encumbrance: the kit's weights show in the inventory and never change the speeds. |

## M3.1 occupation (5 December 2026)

The first M3 PR. The probe observes the five marks with E once the base is active, standing on each mark as a player would. `domain/hud.lua` adds two messages: a cancelled observation and the return objective ("All points recorded. Submit at B01."). A command now sees the same running state as the update, so Observe while running is refused with its reason. On a mark the RTK panel reads the mark's own cover, the obstructed patch included, so it agrees with an observation there. The English run takes the marks in fixture order and the Brazilian Portuguese run in reverse, so CI covers two orders ([captures](evidence/m3/survey-views.jpg): the dwell at P01 in English and at P05 in Brazilian Portuguese, the obstructed patch beside P04, the return objective).

| Check | Result | Consequence |
| --- | --- | --- |
| Observations against the golden cases | Each recorded observation matches the fixture's golden case at its mark, with the same position and cover class (`DATUM_OBS`, within 0.1 mm and 0.1 m). P01 GOOD, H 13.000 V 23.000 mm, 50.000 m. P02 USABLE, 28.000 and 48.000 mm, 100.000 m. P03 USABLE, 31.000 and 53.000 mm, 150.000 m. P04 GOOD, 19.013 and 33.022 mm, 150.216 m. P05 USABLE, 33.541 and 57.236 mm, 192.357 m. The base is B01, and the ground mark is reduced into the register's frame: B01's registered coordinates plus the mark's offset from B01. | Standing on a mark, the engine's position is within millimetres of the mark, so the precision the player earns is the fixture's. |
| Two orders | Five points accepted and the phase is RETURN in fixture order (English) and in reverse (Brazilian Portuguese) (`DATUM_SURVEY`). | |
| Reasons at a mark | With the facão drawn: "Stow your weapon to observe." (`DATUM_HUD hands-busy`). 1.5 m from P01: "Step onto P01's mark." (`outside-tolerance`). On P04's obstructed patch: "Obstructed. Change your stance.", with the panel on OBSTRUCTED (`obstructed`); on the mark half a metre west the observation is GOOD. After the fifth point, E on it again: "P05 is already recorded." (`already-recorded`, P01 in reverse order). | |
| Cancel and interrupt | E during P02's dwell cancels it: "Observation of P02 cancelled.", the bar hides and P02 stays pending (`DATUM_HUD observing`, `cancelled`). Drawing the facão during P03's dwell interrupts it with its cause, and P03 stays pending (`interrupted`). Both are then observed again and accepted. | A stow asked for while the draw animation still plays is ignored by the engine; the probe asks again until the weapon is away. A player's stow key is handled by the engine itself. |
| Return objective | The fifth acceptance shows "All points recorded. Submit at B01." and the pending line reads "All points recorded" (`DATUM_HUD return`). | Submission and the report are M5. |
| The engine probe's save refusal | In one CI run the key press landed quickly and the 3 s refusal line had expired by the check, though the save was refused. The check now runs while the line is up. | |

## M3.2 paths and clues (5 December 2026)

The second M3 PR. The four clue props are now activators (`ds_field_book`, `ds_logger`, `ds_notice`, `ds_memorial`, ACTI records from `tools/gen_props.py`). E on one is the engine's activation: the mission script catches it with an activation handler, collects the clue in the ledger and opens the pack journal at its entry; the engine's own activation does nothing. `content/scripts/datum/journal.lua` replaces the engine's journal window, so J and Esc open and close it and the game pauses while it is open. It lists the briefing and the found clues in fixture order (`domain/journal.lua`), with the selected entry's text beside the list and the clue count below. The briefing opens by itself at the spawn of a new game. The probe walks the four path legs as a player would, with the run key and the mouse aim, and activates each prop with the engine's own activation ([captures](evidence/m3/journal-views.jpg): the briefing at the spawn and the field book in English, and the same in Brazilian Portuguese).

| Check | Result | Consequence |
| --- | --- | --- |
| Both paths walked | From P01 to P04 by the sheltered path, from P02 to P04 by the weed cut once BR01 is cleared (it is cut earlier in the run, `DATUM_TOOLS brush`), P04 to P05 by the final leg, and from B01 to the relay repeater (`DATUM_PATH`). English: sheltered path 21.8 s, weed cut 13.7 s, final leg 9.7 s, repeater path 16.2 s. Brazilian Portuguese: sheltered path 22.2 s, weed cut 14.0 s, final leg 9.9 s, repeater path 16.7 s. | The walk re-aims at each vertex every 1.5 s and counts a vertex passed within 2.5 m to the side as reached. A stuck leg prints where it stopped and keeps a capture. A re-aim is a teleport from a player script, which lands a frame or two later at the position it was sent from, so the walk records a vertex as reached when it is, not by measuring again after a teleport may have landed. |
| The repeater cutting | The first walk stopped at the ridge on the repeater path: its cutting was 4 m wide and the floor between the 2 to 3 m walls was about 1 m. The corridor is now 6 m wide ([world layout](world-layout.md)), and the walk takes it. | |
| Each clue once, one entry | E on each prop adds its clue and opens the journal at its entry, with "Clue K01 added to journal." on the message line (`DATUM_CLUE`, `DATUM_JOURNAL`, `DATUM_HUD clue-found`). E on the field book again opens its entry with no message and no second entry (`K01-again`). | |
| The briefing | At the spawn the journal is open at the briefing, with no clues (`DATUM_JOURNAL briefing`). It stays in the list as the first entry, so it can be read again. | The briefing does not open again after a load. |
| Clues through a load | With K01 to K03 read and the five points recorded, a quick save at B01. K04 is read after the save, then F9. The ledger has K01 to K03, five observations and the RETURN phase, and the journal lists the briefing and K01 to K03 (`DATUM_SAVE after-survey`, `DATUM_LOAD after-survey`, `DATUM_JOURNAL restored`). | A save after the acceptances keeps them; a clue read after the save is lost with the rest of that play. Clues kept through incapacitation are M4a. |
| Record names | The props' tooltip names come from the records and are English in both locales. | M6, with the other record names. |
| CI budget | The engine probe now runs 540 s per locale, in a 25-minute job. | |

## M3.3 map and pack (5 December 2026)

The third M3 PR. `content/scripts/datum/plan.lua` replaces the engine's Stats and Map windows with the pack status (Tab) and the map (M). Each opens in the engine's Interface mode with only its own window, so the game pauses and Esc closes it. `domain/plan.lua` decides what they show from the mission state, which the mission script sends whenever the phase, the base, the observation count or the coverage changes. The pack status lists the base and its state, the baseline from the player to B01 while the base is active, whether corrections reach the player, and the ledger: each accepted point with its class, H, V and baseline, the pending IDs and the worst values. The map draws the valley's relief with the road and paths (generated by `tools/gen_valley.py` from the same heights as the land), the refuge edge, the base's 250 m coverage boundary (blue while the base is active, grey otherwise), B01, the five marks (hollow while pending, filled once accepted), the broken repeater and the player, with the objectives and their status beside it. The probe opens each window with its key, presses E and the other window's key inside it, and closes it as a player would ([captures](evidence/m3/plan-views.jpg): the pack status past the range edge and the map before the first point, in English and Brazilian Portuguese).

| Check | Result | Consequence |
| --- | --- | --- |
| Pack status at the first point | Base online, corrections reach, no rows and no observations yet. The baseline matches the mark's distance from B01: 50.00 m at P01 (English, fixture order), 192.36 m at P05 (Brazilian Portuguese, reverse order) (`DATUM_MENU pack-survey`). | |
| Pack status past the range edge | At the broken repeater with the five points recorded: corrections do not reach, baseline 263.2 to 263.3 m of 250 m, five rows and the worst values (`DATUM_MENU pack-range`). The HUD's RTK panel reads out of range at the same spot (`DATUM_HUD rtk-range`), and corrections come back by themselves within range (domain test). | |
| Map and objectives | Before the first point: setup done, points current, submission next, the coverage boundary live and every mark pending (`DATUM_MENU map-survey`). After the five points: setup and points done, submission current, every mark accepted (`DATUM_MENU map-return`). | |
| Closing keys | Tab closes the pack status, M or Esc the map, Esc the pause menu. Tab and M switch between the two windows. The engine sends no key presses to scripts while a menu is open, so the plan script watches the two bound keys itself while one of its windows is open. A key must be released and pressed again to close the window it opened. | Rebinding the two keys through the engine's bindings changes the keys watched too. |
| No action from a menu (F11) | E pressed inside the pack status and the map, and the keys that closed them, start no observation, show no message and spend no round (`DATUM_MENU *-closed`). | |
| The engine's inventory | The engine's own Interface mode (its inventory key) shows every window it holds: there the map shows in place of the pack status. | M5 decides what the slice's inventory screen shows. |
| CI budget | Each locale's run takes about 427 s of its 540 s. | |

## M4a.1 recovery (5 December 2026)

The first M4a PR. A creature's hit that would take the surveyor's last health incapacitates them instead: the player script keeps the engine from ever seeing zero health and tells the mission script, and the domain restores the latest checkpoint (`domain/mission.lua`). The mission script then puts the world back to it. The player goes to the checkpoint's spawn: the entry spawn on the road, facing the clearing, or the checkpoint spawn in the clearing, facing P01. Health is full and the weapon is stowed. The field script restores the brush and the rounds (`scripts/datum/field.lua`): a patch cut since the checkpoint grows back and the pack holds the stored rounds. The base and its receiver follow the restored base state, and the encounter director puts every ant of the level at the first node of its patrol, patrolling, at full health; a defeated ant comes back (`scripts/datum/encounter.lua`). The mission keeps a copy of the rounds and the cleared brush every frame (`M.syncKit`), so each checkpoint stores them. The HUD names the lost count ([capture](evidence/m4/recovery-views.jpg): back in the clearing after five points, in English and Brazilian Portuguese).

| Check | Result | Consequence |
| --- | --- | --- |
| Before the install | On Medium, after a round is spent and BR01 cut, four hits from C1 on the road. The player is at the entry spawn with 100/100 health and the fixture's six rounds, BR01 is uncut, the receiver is in the pack and no station stands on B01, in the Approach phase. C1 and C2 patrol from their first nodes at full health. The epoch and the incapacitation count are one higher, and the difficulty and the elapsed time are kept (`DATUM_RECOVERY entry`, `DATUM_HUD recovery-entry`: "Back at the road. Observations lost: 0."). | |
| After two points | Two more rounds given after the activation, then incapacitated 3 m from the second point. Back at the checkpoint spawn with an empty ledger, two lost, the base online, the rounds the activation had (two taken back), BR01 still cut as at the activation (`DATUM_RECOVERY after-two`). The survey then records the two points again and goes on. | |
| After five points | After the survey, the save and load, and K01 to K03 read: incapacitated near the repeater, five lost, the found clues kept in the journal (`DATUM_RECOVERY after-five`). | |
| The surveyor's health | The template's character has 35 health, so two of Medium's 25-point hits incapacitated where the fixture says four. The player script sets the fixture's 100 at the start and after a load. | |
| Probe key presses | The runner holds each key 0.2 s. With the 60 ms the press used to last, a frame of the slow software renderer could miss it, and the plan windows watch their keys frame by frame (M3.3). | |
| CI budget | A locale's run takes about 455 s; the limit is now 600 s per locale. | |

## M4a.2 patrols in the field (5 December 2026)

The second M4a PR. The pause menu's Options list a Datum Stranding settings page (`scripts/datum/settings.lua`) with the difficulty, Easy or Medium for now; Hard and Survival join it in M4b. A change applies on the next unpaused update, as [difficulty](difficulty.md#changing-level-during-play) asks. The encounter director (`scripts/datum/encounter.lua`) dismisses the ants the new level drops: each turns non-hostile at once, cancelling an attack in progress, and walks to the spawn node farthest from the player (`C.dismiss`, `domain/creature.lua`). The director removes it once the player cannot see it. The ants the new level adds wait for a spawn node (`P.spawnNode`, `domain/perils.lua`): out of the player's sight by the player script's rays to the four nodes, at least 40 m away and not taken by another ant spawning in the same second. The director retries each second. Dismissed and waiting ants are kept in the save. The probe drives the page's own setting and meets C1 on its patrol ([capture](evidence/m4/field-views.jpg): C1 turning away as Easy takes effect mid-pursuit, in English and Brazilian Portuguese).

| Check | Result | Consequence |
| --- | --- | --- |
| Settings page to Easy | From the clearing on Medium: C1 and C2 dismissed and removed, none left, the mission's level Easy (`DATUM_FIELD settings-easy`). | |
| Back to Medium | Within four seconds C1 and C2 spawn on two different nodes out of sight, 199 m and 122 m away (`DATUM_FIELD spawn-medium`). | Two ants once took the same node in the same second; the director now skips a node taken in that pass. |
| Detection on the patrol | 18 m ahead of C1 on its first leg, C1 pursues (`DATUM_FIELD detect`). | |
| Cover | Behind the pump house, C1 goes on to where it last saw the surveyor and searches there; no pursuit and no attack, health unchanged (`DATUM_FIELD cover`). | |
| Dodge in the field | C1 attacks and one dodge clears the blow, 100/100 health (`DATUM_FIELD dodge`). | |
| Medium to Easy during a pursuit | C1, 4 to 5 m away and pursuing, turns away at once with C2; no blow lands in 3 s (`DATUM_FIELD easy-pursuit`, `easy-harmless`). At the road spawn, C1 is removed and none is left (`DATUM_FIELD easy-gone`). | |
| A leaving ant | It walks in legs of at most 30 m and heads for the node farthest from where the player is now. It counts as out of sight beyond 100 m too: the engine draws nothing past its viewing distance and moves no actor past its processing range, both 7168 units (102 m) by default. One left in cells the engine no longer simulates is removed as well. | A 210 m travel package never moved the ant, and at the road the player stood 170 m from it in a clear line. |
| Boundary attack after a load | After the save and load, two of C1's blows at 17.6 m from the centre do nothing and two at 18.4 m land: 100 to 90 health (`DATUM_ENC veto-after-load`). | |
| CI budget | Each locale's run takes about 485 s of its 600 s. | |

## M4a.3 no-kill route (6 December 2026)

The third M4a PR. `domain/route.lua` holds the reference route: the legs from the road spawn to B01, P01 to P05 in fixture order, P04 approached from the west, clear of the obstructed patch, then back along the sheltered path to the submission beside the station. For each leg and level it also gives the share of patrol phases at which a start goes unseen and unheard by every ant of the level (`R.windows`). It counts the run-noise radius, the level's sight range and the field of view, but not cover. The route probe (`tools/omw_probe.sh --route LEVEL`, `specs/probe/scripts/route.lua`) runs that plan in the engine with no weapon drawn. It watches the ants before each leg and goes only when none, kept on its patrol, would notice the surveyor on the leg and the dwell at its end. When chased, it runs away from the ant along the plan's graph toward the refuge, and it dodges a blow winding up within reach. After an incapacitation it runs the plan again from the checkpoint. It logs the escapes, dodges, waits, lost points and time (`DATUM_ROUTE done`).

| Check | Result | Consequence |
| --- | --- | --- |
| Easy in the engine | The whole survey with no ant on patrol: install, five points, submission. 175 s of game time; no escape, dodge, wait, incapacitation or lost point, and no weapon drawn (`DATUM_ROUTE done ok=true level=easy`, in English and Brazilian Portuguese). About three minutes of wall time per run. | The CI route job runs Easy in both locales. |
| Medium by timing | Every leg has a no-kill start window (`tests/route_spec.lua`). Shares of patrol phases that go unnoticed: the legs to P01 and P02 and from the sheltered path back to the road 1.0; P02 to P03 0.53 (C1); to P04 0.29; P04 to P05 0.065 (C2 0.13 alone); P05 back to the sheltered path 0.054 (C2 0.09); the sheltered path 0.20 and 0.44. | A no-kill route exists on Medium by waiting for the window, at most about one start in twenty near P05. |
| Hard by timing | Every leg above zero with C1 to C4; the thinnest is P05 back to the sheltered path, 0.017 (C2 0.03). | Input to M4b's tuning: on Hard, P05 needs cover or another approach. |
| Medium in the engine | Not completed. The best runs recorded all five points by 352 s and P04 by 138 s, then a chase near P05 ended in an incapacitation and the excursion's points were lost. P05 lies inside C2's loop, so the watcher's predictions of an ant on patrol are thin there. Behind cover, an ant that lost sight searches off its patrol, and the probe's extrapolation of that search was not reliable enough to time the legs. | Completed in [M4a.5](#m4a5-medium-in-the-engine-10-december-2026). |
| The dodge and the movement override | The template's `endDodge` releases `overrideMovementControls`. A script that drives the player must set it again after each dodge and send no movement while the dodge plays. | The route probe does both. |
| Attack reach and windup | An ant seeing the surveyor at distance d reaches a mark in time only if `d < reach + 2 + pursueMps × (time left + windup)`. The probe goes on with a dwell under pursuit only past that distance. | |

## M4a.4 rest, pause menu and dodges (6 December 2026)

The fourth M4a PR closes three open items from M0b. The slice has no rest: the rest key opened the engine's rest window anywhere, and resting would move the fixed late-afternoon clock, heal outside the refuge and write the engine's rest autosave. MWScript has no command that disables rest; removing `EnableRest` from the generated `EnableMenus` override still left the window opening. So the player script closes the window as soon as it opens (`UiModeChanged` to `Rest`), before any hour passes. The pause menu's save entry follows the refusal rule by itself: the engine lists Save only while `CharGenState` is -1, that is, inside the refuge. The dodge was checked on slopes and inside B01's setup radius ([capture](evidence/m4/save-menus.jpg): the pause menu outside the refuge without Save, and inside it with Save).

| Check | Result | Consequence |
| --- | --- | --- |
| Rest outside the refuge | T opens the rest window once and the player script closes it: no window left open, no save, no hour passed (`DATUM_REST exposed`). | |
| Rest in the refuge | The same, at B01 after the survey (`DATUM_REST refuge`). | Health regenerates in the refuge by the slice's own rule (encounter tuning), not by resting. |
| The pause menu's save entry | Outside the refuge, Esc shows Return, New, Load, Options and Exit; inside it, Save as well (`DATUM_MENU pause-exposed`, `pause-refuge`; captures `menu-exposed`, `menu-refuge`). | The main menu cannot save outside the refuge; F5's refusal names the reason. |
| Dodge on a 41-degree slope | East of the clearing, up: 2.76 m across the ground, 1.79 m higher, in 0.36 s. Down: 2.64 m, 1.97 m lower, in 0.33 s (`DATUM_DODGE slope-up`, `slope-down`). | On slopes the engine keeps the horizontal pace, as on flat ground (2.65 to 2.75 m). |
| Dodge up the sheltered path's steepest stretch | 2.72 m across, 1.66 m higher, in 0.36 s (`DATUM_DODGE slope-path`). | That stretch was a step in the land, regraded in [M4a.5](#m4a5-medium-in-the-engine-10-december-2026). |
| Dodge inside the setup radius | From 1.3 m west and 1.2 m north of B01 during the setup, back past the station: 2.63 m, ending 1.79 m from the mark. No reset and the setup bar stays up; the base then activates on time (`DATUM_DODGE setup-radius`). A domain test pins the rule: a dodge inside the radius keeps the timer, one that carries the player out resets it. | |
| CI budget | Each locale's run takes about 500 s of its 600 s. | The next probe steps need a larger limit or a split job. |

## M4a.5 Medium in the engine (10 December 2026)

The fifth M4a PR completes the survey on Medium in the engine without a kill. The route probe no longer runs fixed legs. It works in parts, a mark and then a hide or a hop home, and searches each part in space and time (`R.search` in `domain/route.lua`). The search runs over a graph of the paths, the spots around the pump house and its inside, from where the ants stand on their patrols at that moment. A hide is a node where a surveyor standing still is never noticed: the road below the clearing, the pump house's inside, its doorstep and the turn west of P04, and the repeater path beyond 183 m east. The search counts sight with the pump house's walls, the field of view and the run and walk noise radii, with margins of 1 m, 5 degrees and 0.5 s either side. A plan says when to leave, where to wait, when to run or walk and when to observe. The probe follows it and searches again when it falls a second behind or an ant is 3 m along its learnt track from where the plan put it for half a second (until [M4b.2](#m4b2-survival-traps-10-december-2026), 3 m along its loop's lines at once). While it watches, it learns each ant's real track, facing and pace at every metre of its loop: the engine's ants stray about 2.5 m from their loop lines and turn before corners (and, from [M4b.2](#m4b2-survival-traps-10-december-2026), the search foretells each ant at that pace, metre by metre). Where nothing is learnt yet, an ant counts as looking all round. A leg that takes longer than planned makes its edge slower in later searches. Caught out in the open with no plan, the probe heads for the nearest hide. When chased, it runs along the path with the widest lead on the ant, the refuge when it can (`R.escape`). Before pressing E it walks onto the stance, within 0.2 m: at CI's frame rate a run could stop past the 0.75 m occupy radius, and the mission refused every observation (`OUTSIDE_TOLERANCE`). A run now passes only with no incapacitation.

| Check | Result | Consequence |
| --- | --- | --- |
| Medium in the engine | The whole survey with C1 and C2 on patrol and no weapon drawn: install, five points, submission. 612 s of game time; no escape, dodge, incapacitation or lost point; 6 waits for 64 s in all, 82 searches of which 20 found no way yet, and 50 searches again (`DATUM_ROUTE done ok=true level=medium`). The longest wait is in the turn west of P04, for C2 to leave P05. The run uses only the survey kit: the install, five observations and the submission, each logged by the mission (`DATUM_MISSION`). | The CI route job runs Medium in English, with a 1200 s limit and a 30-minute job. |
| Earlier engine runs on Medium | Four complete runs with the planner before the last changes: one with an incapacitation near P04, three with one escape each and no kill. The log of each escape set the plan's foretold ant against the real one (`DATUM_ROUTE foretold`). C1 looked south-south-west at a spot of its loop not yet learnt, and elsewhere looked 35 degrees off its learnt facing. | Unlearnt spots count as looking all round. Each metre keeps how far the ant's facing wanders (median 0, 90th percentile 8–19 degrees, up to 114 at corners), and the field of view widens there by twice its running mean. |
| The sheltered path's ramp | Between P03 (0 m) and the trap site T03 (3 m) the land rose about 3 m in 4 m, up to 42 degrees, so the surveyor ran it about three times slower than planned. Two causes in the generator: the flat pads at the path's vertices, from which a sloping path left with a step, and the 3 m pad at T03, flat above the path. | `tools/gen_valley.py` now raises a path between the edges of its vertices' pads, trap sites are 1 m pads, and T03 is at the path's height, 2.4 m. No stretch of the sheltered path, final leg or road is now steeper than 24 degrees. `DATUM_TERRAIN` holds (worst 0.090 m), and the path walks, collisions and dodges pass. |
| Dodge up the regraded path | Its steepest 2.5 m now climbs 0.97 m: 2.73 m across, 1.03 m higher, in 0.37 s (`DATUM_DODGE slope-path`, threshold 0.8 m). | |
| Easy after the changes | 176 s, no replan, wait, escape or incapacitation (`DATUM_ROUTE done ok=true level=easy`, Brazilian Portuguese). The old ramp had cost six replans. | |
| A wall in the graph | The edge from the sheltered path's end to the turn west of P04 crossed the pump house's west wall, so the surveyor stuck on it. | It now goes round the south-west corner; a domain test checks that no edge crosses a wall. |
| Search time | In the Medium run, 82 searches took a median of 0.14 s and at most 0.47 s of real time, run inside one frame under software rendering. | Fine for a probe; a player-facing use would spread a search over frames. |

## M4b.1 Hard in the field (10 December 2026)

The first M4b PR. The settings page now offers Hard beside Easy and Medium; Survival joins with its traps in [M4b.2](#m4b2-survival-traps-10-december-2026). The encounter director already kept any level's patrols, so Hard needed no new engine code: C3 and C4 join C1 and C2, and every ant takes the Hard stats at once. The probe checks those stats on C1 and the switches into and out of Hard ([captures](evidence/m4/hard-views.jpg): C1 closing from 32 m, and following the player into the bright ring).

| Check | Result | Consequence |
| --- | --- | --- |
| Population | Medium to Hard spawns C3 and C4, back to Medium dismisses them. Easy to Hard spawns all four, Hard to Easy dismisses all four. Every Hard ant has 100 health (`DATUM_ENC population`, seven switches). From the settings page at the spawn, Hard spawns four ants out of sight and at least 40 m away; back on Easy they leave (`DATUM_FIELD spawn-hard`, `hard-gone`). | |
| Sight | C1 sees the player 32 m away, beyond Medium's 25 m (`DATUM_ENC seen`, Hard's sight 35 m). Placed with the player off its way to its next patrol node, the ant turned toward the node before its first sight ray, and saw nothing. | The probe places it with the player on its way. |
| Pursuit and blow | 4.48 m/s against 4.5, and a blow of 34 (`DATUM_ENC pursue`, `strike`). | |
| The bright ring | C1 follows the player into the ring, to 21.0 m from the centre, and strikes there: two blows leave 32 of 100 (`DATUM_ENC ring`). Medium's ant still stops at 23.2 m (`DATUM_ENC edge`). | Sunlight tolerance 6 reaches the ring, as [difficulty](difficulty.md#levels) sets. |
| The refuge edge | Inside the refuge C1 retreats to a hidden node and searches; it never comes nearer than the ring's 21.0 m (`DATUM_ENC retreat`, edge 18 m). | |
| Every run of a check | The runner now fails if any `DATUM_ENC` line reports `ok=false`, so Medium's and Hard's runs of the same check must both pass. | |
| CI | The full probe takes about 530 s of wall time with the Hard steps. | The probe job runs each locale as its own job, with a 900 s limit. |

## M4b.2 Survival traps (10 December 2026)

The second M4b PR. Survival is on the settings page: Hard's four ants plus four snares. The mission selects them when Survival is entered and again on each checkpoint restore (`domain/perils.lua`'s seeded draw). It keeps the selection in its save, with the sites still waiting to be set. A selected site waits while the player can see it and is set as soon as it leaves view; once set, it stays set. Four times a second the player script reports which sites are in view: inside the camera's horizontal view widened by 10 degrees each side, or within 4 m, nearer than the view distance, with a clear ray from the camera to 0.3 m above the site. A snare is the player script's to apply, like a creature's blow: 40 health (incapacitating at the last of it), a 2 s hold on movement and the dodge, and the 30 m trap noise, which every ant within range hears. The HUD shows SNARED. The mission now also passes the player's velocity to the domain, so the hunch already spots traps; its ring, chevrons and cue came in [M4b.3](#m4b3-the-hunch-10-december-2026).

| Check | Result | Consequence |
| --- | --- | --- |
| Selection | Entering Survival at epoch 1 selects T08, T04, T06 and T03, as the seeded draw predicts. T08, 6 m ahead along the road with the player facing it, waits; the other three are set at once (`DATUM_TRAP waits-in-view`). | |
| In view | Walking straight across T08 while it waits, passing 0.02 m from its centre, sets and triggers nothing (`DATUM_TRAP crossed`, `crossed-in-view`). | A snare never appears under the player's eyes. |
| Out of sight | 7 m beyond T08, facing away, it is set within a second (`DATUM_TRAP set-out-of-sight`). | |
| The snare | Walked into from 4 m, T08 triggers at 0.96 m: health 100 to 60, SNARED on the HUD, the player held to 0.02 m for 2 s with the walk key still down, a dodge refused, one trap noise. The trap is spent, the selection keeps the other three, and walking on over it triggers nothing (`DATUM_TRAP snared`, `spent`, `released`, `spent-twice`; `DATUM_HUD trap-snared`). After the hold the player walks 1.9 m in 1.2 s. | The owner raised the hold to 5 s ([Q09](open-questions.md)); the probe reads it from the fixture and checks the 5 s hold. |
| A lethal snare | At 30 health T04 incapacitates. The restore heals the player and selects T01, T05, T02 and T04 for epoch 2, as the draw predicts (`DATUM_TRAP reselected`). | |
| Leaving and entering again | Easy clears every trap; Survival again selects the epoch's set (`DATUM_TRAP left`, `reentered`, `left-again`). | |
| A load | The persistence run saves in the refuge with the mission on Survival (T01, T05, T02 and T04 selected and all set) and quick-loads: the level and the selection come back, with no site waiting and none spotted, and the epoch moves on (`DATUM_LOAD restored`). | The domain tests the spotted set and the waiting sites across a load. |
| CI | The full probe takes about 580 s of wall time with the trap steps. | Within the job's 900 s limit. |
| The Medium route | The Medium route job failed on main about one run in two: the probe dropped some 40 plans and ran out of time. Three causes, each fixed in the probe. Its phase for an ant came from the loop's lines, which jump metres at the corners the ants cut, so plans started from the wrong phase: it now takes the nearest point of the learnt track. One pace for the whole loop foretold C1 5 m past the corner at (130, 118), where it lingers about 5 s turning, on every lap: the search now foretells each ant at its pace learnt metre by metre (`R.timeline`, `R.phaseAfter`). An escape could leave it near the refuge with no way to the next mark for minutes: it now hops to a hide at least 20 m nearer the mark (`R.approachStages`), and after 45 s without a way it searches with half margins. A run that overshoots B01 walks back onto it before pressing Install. Locally the route passes in 458 s of game time with no escape, no incapacitation and 37 replans (759 s and 54 replans with the pause still capped). | |
| The level | The settings page lists Survival beside Easy, Medium and Hard, with its line in both languages. | |

## M4b.3 The hunch (10 December 2026)

The third M4b PR. On the screen edge, a segment of a ring points to the closest lit trap relative to the camera, with 1 to 3 chevrons inward from it for its distance to the trigger edge (more than 2 m, 1 to 2 m, less than 1 m). The arc and the chevron are white shapes on any background, so they read without color. OpenMW's UI cannot rotate an image, so `tools/gen_hud.py` draws both in 24 directions into one atlas (`textures/datum/hud_hunch.png`), and the HUD shows the cell nearest the bearing (`H.hunchCell`). The arc runs on an ellipse inset from the screen edge (60 px at the sides, 112 px at the top, 190 px at the bottom), so neither it nor its chevrons cover another region; a domain test checks every direction at 1280 x 720. When the hunch fires, a hiss panned toward the trap plays (`openmw.ambient`): a player script's sounds have no position, so `tools/gen_audio.py` writes it pre-panned in 8 directions, muffled from behind. The mission sends the HUD the trap it shows and each trap it fires for; the HUD reads its own position and the camera every frame.

| Check | Result | Consequence |
| --- | --- | --- |
| Dark | 7 m back from a set trap, facing it, nothing is shown (`DATUM_HUNCH dark`). | |
| Walking | Walking straight at it, the hunch fires at 1.45 m from the trigger edge and the HUD shows it at 1.34 m, one frame later: the arc straight ahead (cell 0), two chevrons, one cue. Stopped 0.5 s after the HUD lit, the player stands 0.41 m short of the trigger; nothing fires (`DATUM_HUNCH walk`). | At the probe's 12 to 20 frames a second the warning lands within a frame of the 1.5 to 1.6 m the domain asks for. |
| Turned | Turned 90 degrees right where it stopped, the arc points left (cell 18), with three chevrons at 0.41 m (`DATUM_HUNCH left`). | |
| Re-armed | 12 m back it re-arms and nothing is shown (`DATUM_HUNCH rearmed`). | |
| Running | Running straight at it, the hunch fires at 4.95 m and shows at 4.73 m: ahead, one chevron, one cue. Stopped 0.5 s later, the player stands 1.75 m short; the trap count is unchanged (`DATUM_HUNCH run`, `DATUM_TRAP hunch-avoided`). | The probe checks the distance where the domain fires, allowing one frame of travel inside the warning distance: on CI's slower frames the domain fired at 4.80 m and the HUD showed it at 4.50 m, a frame later. |
| The Medium route | On this PR's first CI run the Medium route job ran out of time again: near the corner C1 cuts at (130, 118) its phase on the learnt track is uncertain by a few metres every lap, and the probe dropped every plan through there, ten laps running. Keeping each ant's phase continuously (from its last one at the learnt pace) was not enough on its own. Now, when an ant strays from where the plan put it, the probe checks the rest of the plan from where the ants are, with the search's margins (`R.planSafe`), and goes on if it is still unnoticed. Locally the route passes in 386 s of game time with no escape, no incapacitation, 13 replans and 15 plans kept. | |
| Muted and monochrome | The probe runs without sound and decides from the cell and chevron count alone; the [captures](evidence/m4/hunch-views.jpg), in grey, show the arc ahead with chevrons, to the left, and ahead again. | N04 holds for the hunch: the arc alone suffices. |

## M4b.4 Hard and Survival routes (11 December 2026)

The fourth M4b PR runs the route probe on Hard and Survival (`tools/omw_probe.sh --route hard|survival`). On Hard four ants patrol, see 35 m and pursue at 4.5 m/s, against the surveyor's 5 m/s run. P03 lies 1 m from C1's loop, and C1's loop runs round the pump house, the only hide near P03 and P04. No way through P03 and on to a hide stays unseen at any relative phase of the ants, so the probe now takes measured risks where the margins allow none, and escapes when it is seen. Survival adds four traps of eight, chosen anew each epoch, that the surveyor learns only from the hunch.

- **Clock ants.** Each ant's last whole lap is kept by the clock, a sample every 0.2 s, and the search foretells it from its lap time, not from metres along its loop: at a corner it cuts, its metre phase was off by 8–11 m every lap. Where it snaps round a corner, the search counts both facings. A clock ant seen metres from where its last lap puts it is re-anchored to the nearest point of that lap within 8 s: a slower lap read C2 5.8 m behind it for a quarter of a lap.
- **Fallbacks at a hide.** After 90 s with no way, a way unseen to the end of the dwell, the way off left to the next search (`-bold`). After 180 s, a way an ant may notice if, wherever it runs at its pursue speed from where it noticed, it cannot strike before the dwell ends (`R.search`'s `chase`, `R.caught`; `-chased`); the probe goes on while chased on such a plan while no hunting ant can reach the rest of it (`R.outruns`). Failing that, a spot 60 m nearer the mark, hide or not (`-waypoint`), and from there hides on towards the mark before any other (`-on-onward`). A waypoint that leads back to the hide it left from gives way to the mark and the way off it unseen at 28 m and then 20 m sight (`-wary`): from the road no way to P04 opens at the full margins at any phase, and one opens at 20 m at every phase tried. Home has the same fallbacks once every mark is done, bold included: in the pump house after P05, no way home opens at the full margins, and one opens at 28 m in six phases of ten.
- **A plan's own margins.** A plan is held, when an ant strays, to the margins it was found with: a bold plan checked against the full margins was dropped every 0.8 s, and the surveyor dithered by C1's corner until it saw them.
- **Caught in the open.** Into a hide on towards the next mark, then any hide; then, at 28 m sight and then 20 m, the nearest; or home by a way no noticing ant can catch.
- **Escape.** It weighs every ant in view, not only the hunter (`R.escape`'s `others`), keeps to the end it runs for unless another is 2 s of lead better, and keeps that end while an ant comes within 22 m of it (`keep`): re-weighed every step, the way flipped between the pump house, the sheltered path and the north-east, back past the ant.
- **Hides.** Worked out again every 20 s from the tracks the ants are seen to walk. The margins shorten each pump-house wall 0.5 m at the corners (`R.walls`' `corner`), so a sight line that only grazes one counts as clear.
- **Traps.** On a hunch the graph's nodes on the trap, and any edge past it, move or split 2.2 m beside it (`R.avoidTrap`); the escape keeps the same clearance (a wider one shut the sheltered path past T03), and a node beside a trap that the surveyor cannot reach flips to the trap's other side. From beside a trap the sidestep rounds it along the tangent (`R.sidestep`): a straight line to a point across the ring passed 1.1 m from the centre, and the surveyor was snared a second after the hunch.
- **Weed cut.** On Hard and Survival the paths' graph also has the weed cut (`R.graph`'s `weedCut`), shut at BR01 until the brush is cut (`R.setBrush`). After P02 the probe cuts it as a planned step: from a spot 1 m short of the patch along the cut, facing it, the facão drawn and one swing, which the search times as 4.5 s of the facão's 12 m noise (a stage's `dwell` and `mode = "cut"`, act `cut`). The facão is then put away, and the probe waits until the stance reads Nothing: a stance set while the swing still played did not hold, and the mission refused P03 three times as `HANDS_BUSY`. With the brush cut the graph has a loop: from by the pump house an escape runs west along the weed cut and down the road to the refuge, instead of into the north-east. This is the only time the probe draws a tool.
- **Replay.** `tools/route_replay.lua LEVEL MARK openmw.log [n]` replays a stuck search headless from the probe's dump of the ants (`CLOCK=1` for the clock ants, `FROM=x,y` from another spot, `MARK` `home` for the way home): with and without margins, each ant left out, later, and chased.

Four faults in the game and its probe showed up on the way, three of them leaving an ant standing for the rest of a run:

| Fault | Fix |
| --- | --- |
| A retreating ant stopped 1.4 m short of its node, outside the 1 m arrival distance. | A creature counts a goal as reached after 3 s of walking towards it without moving 0.25 m (`C.STALL_SECONDS`, [encounter tuning](encounter-tuning.md)). |
| At retreat node 3 the ant walked against the rock that hides the node, 4 m from it, and stuck there. | The retreat rocks stand 6.5 m from their nodes ([world layout](world-layout.md)). Node 2's rock then stood on the engine probe's pursuit start: C1 starts 5 m aside of it. |
| An ant led 110 m from its patrol by a pursuit never walked back: the engine's Travel does not move an actor towards a destination more than 7168 units away. | The creature adapter sends at most 60 m of the way at once. The engine probe's pistol check had relied on the old limit to keep C1 standing 128 m from its next node; it now holds C1 on its spot until the shot. |

| Check | Result |
| --- | --- |
| Hard | Passed with the weed cut, locally: `DATUM_ROUTE done ok=true level=hard seconds=1351 escapes=3 dodges=2 incapacitations=0 lost=0 hurt=0 snared=0 rounds=6/6`. BR01 cut at 276 s; chased by C1 from 33 m after P05, the escape ran the loop round twice, west along the weed cut, up the sheltered path past P03 and back down to the weed cut, then down the road into the refuge with a lead of 8 m. Another run with the weed cut was chased at P05 by an ant coming up the final leg, the one way back: the escape could only go north-east, and the surveyor was caught at the dead end. Before the weed cut, Hard passed locally and on CI's on-demand job. Locally: `DATUM_ROUTE done ok=true level=hard seconds=867 escapes=2 dodges=4 incapacitations=0 lost=0 hurt=0 rounds=6/6`; P03 bold from the road, P04 by a waypoint and on, chased off P05 and home with four dodges. On CI ([run](https://github.com/kauevestena/datum_stranding/actions/runs/48806023982)): `DATUM_ROUTE done ok=true level=hard seconds=530 escapes=1 dodges=2 incapacitations=0 lost=0 hurt=0 snared=0 rounds=6/6`, all five marks by 437 s. |
| Survival | Passed on CI's on-demand job ([run](https://github.com/kauevestena/datum_stranding/actions/runs/48840895358)): `DATUM_ROUTE done ok=true level=survival seconds=1226 escapes=2 dodges=1 incapacitations=0 lost=0 hurt=0 hunches=3 snared=0 rounds=6/6`, BR01 cut at 288 s and all five marks by 1142 s. Passed locally too once the weed cut was in: `DATUM_ROUTE done ok=true level=survival seconds=1498 escapes=5 dodges=0 incapacitations=0 lost=0 hurt=0 hunches=3 snared=0 rounds=6/6`. BR01 cut at 422 s; P03, P04 and P05 observed at 1307, 1324 and 1431 s; chased off P05 by C2 from 25 m, the escape ran west through the cut brush and down the road; its lead, under 1 m past BR01, grew to 9 m, the ant gave up 45 m behind with the surveyor on the road at (18, 23), and the way home followed. Before it, of thirteen runs on the code as it grew (runs 7 to 19), five observed all five marks with no harm, and five of the last six ended the same way: seen at the pump house or chased off P05, the escape ran into the north-east, the only end 30 m from every ant, and the hunter was still behind it there (running opens distance at 0.5 m/s but does not break sight). |
| Easy and Medium | Unchanged: Medium in 367 s with no escape, Easy in 181 s; both pass on CI. |

Runs differ: the engine's frame timing shifts the ants' laps, so the same code observed all five marks by 437 s in one Hard run and never reached P03 in the next. Hard and Survival run in CI only on demand (`route-long`, up to 120 minutes); Easy and Medium still gate pull requests.

## M5.1 Delivery and debrief (11 December 2026)

The first M5 PR shows the report. The domain already guarded the submission (one report; a second Submit is `ALREADY_SUBMITTED`, and after delivery E at B01 is the native activation again) and froze the report into the save. This PR draws it.

- **The view.** `domain/debrief.lua` (`D.view`) turns a report into the debrief's lines, as string keys of `content/l10n/DS` with their arguments, so the frozen report, codes and numbers only (L04), reads in the language of the moment. On the left the figures: points accepted and the share, each point's class, precision and baseline, the worst accepted values, the longest baseline and its base, the fence line P02–P03–P05 with its worst horizontal precision, then the field apart from precision: active time, times brought down, the time at each level (a level held under half a second, the start's default, is left out), the lowest level, the snares, the kit and the clues. On the right the paragraphs: the run's consequence by [field mission](field-mission.md)'s order, the reference-bias note, the planning comparison from A01 and the White Dovers' closing message.
- **The window.** It is the pack page after delivery: the mission script sends the report with the plan (`DatumPlan`'s `report`), and the plan window draws the debrief in place of the pack, 1220 × 680 over the HUD, in two columns. It opens by itself once in a script's life: on delivery, and on loading a save made after it. Tab and Esc close it, and Tab opens it again.
- **The checks.** After the submission the route probe no longer stops: the debrief must open with all five points, the 110 m fence line and A01's five GOOD points at 96.2 m; Tab must close it; E at B01 again must send no command and no second report; then a quick save and a quick load, after which the debrief must open again with the same figures. A route passes only with these (`delivery=true` on its `done` line), so every CI route checks them.

| Check | Result |
| --- | --- |
| Easy (en) | Passed locally: `DATUM_ROUTE delivery open ok=true fence=110.0 alt=A01 altGood=5 altLongest=96.2 accepted=5 lines=25`, `close ok=true key=Tab waited=0.3`, `again ok=true results=0 reports=0`, `save ok=true`, `load ok=true reloaded=true`, `reload ok=true same=true`, then `done ok=true level=easy seconds=178 ... delivery=true`. Its capture showed a Medium row of 0 min 0 s, the start's default held for a fraction of a second, now left out, and gaps under the paragraphs, now closed. |
| Easy (pt-BR) | Passed locally: the same figures (`fence=110.0 alt=A01 altGood=5 altLongest=96.2 accepted=5 lines=24`, no Medium row), every check `ok=true`, `done ok=true level=easy seconds=177 ... delivery=true`. [Capture](evidence/m5/debrief.jpg): the Portuguese paragraphs fit their column. |

## M5.2 Protagonist (11 December 2026)

The second M5 PR adds the protagonist choice ([world and story](world-and-story.md#characters), L07).

- **The choice.** The mission holds it (`state.protagonist`, `masc` or `fem`, nil until chosen): `CHOOSE_PROTAGONIST` takes it once, and a second pick is `ALREADY_CHOSEN`, so only a new game changes it. It survives a checkpoint restore and a load, and the delivered report carries it, so the debrief's closing message keeps the form of the surveyor who delivered it. A save made before the choice existed offers it once on loading.
- **The window.** `scripts/datum/protagonist.lua` offers it when the mission says none is chosen (`DatumProtagonist`, sent on the first frame of a game, after a load and when it changes): two boxes, picked with the mouse or with 1 and 2, in the engine's Interface mode with none of its own windows, so the game pauses. It comes back after Esc until a surveyor is picked. The English options add the pronoun, the only place English text tells the two apart; the pt-BR ones are O Agrimensor and A Agrimensora. Both shared the template's body until each had their own (A03, [below](#a03-the-surveyors-bodies-13-december-2026)).
- **The forms.** The briefing opens after the choice, and its pt-BR greeting and the closing message follow it.
- **The field note.** A journal entry after the briefing, [survey model](survey-model.md)'s note with each statement labelled real practice or game fiction and its sources (N09).

| Check | Result |
| --- | --- |
| Engine probe (pt-BR) | Passed locally. The choice opened before the briefing (`DATUM_PROTAGONIST offered ok=true journal=false`); the 2 key picked the second surveyor (`chosen ok=true gender=fem key=true`); the briefing opened after it with the field note and the greeting in the feminine (`DATUM_JOURNAL briefing ok=true entries=briefing,note gender=fem greeting=Agrimensora,`). After the quick load the choice was kept and not offered again (`DATUM_JOURNAL restored ok=true entries=briefing,note,K01,K02,K03 gender=fem offered=false`). [Captures](evidence/m5/protagonist.jpg). |
| Easy route (pt-BR) | Passed locally with the second surveyor: `DATUM_ROUTE delivery open ok=true fence=110.0 alt=A01 altGood=5 altLongest=96.2 accepted=5 lines=24 gender=fem`, after the reload `reload ok=true same=true ... offered=false`, `done ok=true level=easy seconds=176 ... delivery=true`. A first run failed both checks on a fault of the probe's own (it compared against its pick before declaring it), with every figure right. |

The route probe picks the second surveyor on Easy and Hard and the first on Medium and Survival, and its debrief check requires the closing message in that form, before and after the reload.

## M5.3 Reference shift and the whole run (11 December 2026)

The third M5 PR closes M5's checks.

- **Reference shift.** `tests/reference_shift_spec.lua` runs the same survey twice: once on the fixture, once with B01 registered 2 m out to the east. Every reported coordinate moves 2 m east: P01, the [survey model](survey-model.md)'s worked example, from [1030, 2040, 100] to [1032, 2040, 100]. Every baseline, precision and class stays the same, and so do the worst values, the 110 m fence line, the planning comparison from A01, the consequences and the whole debrief, which shows no coordinate. This is what the debrief's reference-bias note tells the player.
- **The whole run, recorded.** The route probe logs and captures each milestone in order: the spawn, the base installed and active, each mark accepted, a clue found and a checkpoint restored when they happen, the delivery (logged; the debrief's capture shows it), then the debrief, before and after the reload. Every CI route uploads the captures.
- **The unlock.** The report sets the mission's `progression` flag on delivery, and the save keeps it: a reload after completion has the flag, the same report and no second submission (`tests/mission_spec.lua`, and the route probe's delivery checks). The owner kept it per save ([Q02](open-questions.md), decided 13 December 2026): a new game starts without it.

| Check | Result |
| --- | --- |
| Reference shift | `busted`: 4 tests, all pass. |
| Easy route (en), recorded | Passed locally: `DATUM_ROUTE milestone 1 spawn t=1.0`, `2 install t=23.0`, `3 active t=53.0`, `4 mark-P01 t=67.7`, `5 mark-P02 t=80.4`, `6 mark-P03 t=94.9`, `7 mark-P04 t=109.3`, `8 mark-P05 t=123.7`, `9 delivery t=175.6`, then `done ok=true level=easy seconds=176 ... delivery=true`. [Contact sheet](evidence/m5/run-easy.jpg). A first run captured the spawn again after the quick load, over the first capture: the probe now keeps its record over the load. |

## M6.1 Package and standalone check (11 December 2026)

The first M6 PR builds the thing a player unpacks, and checks it the way N01 asks: on its own files, in a clean profile, with no network.

- **The package.** `tools/package.sh ENGINE SUITE [--out DIR] [--tar]` writes `datum-stranding/`: `engine/`, the pinned release without its editor, launcher, wizard, importers and test tools; `data/template`, the example-suite template; `data/datum`, the slice as `content/` has it; `data/core`, the domain the scripts require; `settings.cfg`, the template's settings at 1280 × 720; `play.sh`; `README.txt` (how to start, where the profile is, the default controls from [controls and HUD](controls-and-hud.md)); `CREDITS.txt` (the ledger's licenses and attributions grouped, the engine and template with their versions and sources); `LICENSES/` (MIT, CC BY 4.0, OFL 1.1, the engine's GPL-3.0, the template's notice and the asset ledger itself); and `MANIFEST.sha256`. The build fails if a ledger row's file is not in the package with its checksum. `--tar` also writes `datum-stranding-linux-x86_64.tar.gz`, owned by root, modes readable by everyone: the release's own modes (`rwxr--r--`) would not run for another user.
- **Its own profile.** `play.sh` writes the profile's `openmw.cfg` for wherever the directory is, copies the settings once and runs the engine with `XDG_CONFIG_HOME` and `XDG_DATA_HOME` inside `DATUM_PROFILE` (default `~/.local/share/datum-stranding`). It never reads or writes `~/.config/openmw`, so an OpenMW installation on the same machine is neither needed nor touched.
- **The check.** `tools/omw_probe.sh --package DIR` runs a probe on the package's engine, template, slice and domain, with nothing from the checkout but the probe scripts. `--offline` runs the engine in a network namespace of its own (`unshare -rn`, or through `sudo` where unprivileged namespaces are off, as on CI's Ubuntu 24.04), and fails rather than run online. On a package the probe also requires the content list exactly as shipped (`template.omwgame`, `datum.omwaddon`, `datum.omwscripts`, then the probe's) and that every resource the engine could not find is one of the template's eight known gaps (its weather meshes, energy-bar textures and `hu_male.dds`), none of the slice's. The probe's own settings now replace the package's resolution, window and locale lines instead of repeating them: the engine refuses a setting given twice (`duplicate setting: [Video] resolution x`), which ended the first packaged run at once.
- **On CI.** The `package` job builds the package, unpacks its archive in another directory, checks the manifest and plays the Easy route on it offline, the delivery, debrief and reload included; it keeps the captures and, for 14 days, the archive.
- **Not covered here.** The probes run muted (`--no-sound`), and CI and this container are not a clean desktop: audio in the shipping build and a launch on another machine stay for M6.9's fresh-profile runs. The main menu still showed the template's title and credits until M6.2.

| Check | Result |
| --- | --- |
| Build | 1098 files, 352 MB unpacked, a 100 MB archive; ledger: 100 rows, every file present with its checksum; the unpacked archive matches `MANIFEST.sha256`. |
| `play.sh` | From the unpacked archive, under Xvfb with no network and a fresh `DATUM_PROFILE`, it reached the main menu (still the template's, M6.2). Everything the engine wrote went into the profile (`openmw.cfg`, settings, shader settings, logs, console history, the navmesh cache); outside it only Mesa's shader cache in `~/.cache`, the graphics driver's, not the game's. |
| Easy route on the package, offline (en) | Passed locally (`offline: unshare -rn`): `content: builtin.omwscripts template.omwgame datum.omwaddon datum.omwscripts route.omwscripts`, `missing: 8 resources, all known template gaps`, `DATUM_ROUTE delivery open ok=true fence=110.0 alt=A01 altGood=5 altLongest=96.2 accepted=5 lines=24 gender=fem`, `reload ok=true same=true`, `done ok=true level=easy seconds=176 ... delivery=true`. [Capture](evidence/m6/package-debrief.jpg). |

## M6.2 Title screen and credits (11 December 2026)

The second M6 PR replaces the template's title screen, its blackletter buttons and its empty Credits with the slice's own, in both languages.

- **What the engine allows.** The main and pause menus are images with fixed names: `textures/menu_morrowind.dds` for the title, drawn in a 4:3 box, and `textures/menu_<button>.dds` with `_over` and `_pressed` for New, Load, Save, Options, Credits, Exit and Return. There is no text fallback: without the images the engine draws its error texture. Credits plays `video/mw_credits.bik`, which the template lacks, so the button did nothing. The engine reads videos through FFmpeg, which goes by content, not by name: a VP8 WebM stream under that name plays.
- **The art.** `tools/gen_menu.py` (Pillow and FFmpeg, seeded) writes `content/menu/<locale>/` for `en` and `pt_BR`. The title is a dusk over the valley's treeline, a satellite pass arcing across it, and the [L11](localization.md) titles. Since 24 December 2026 the title and the roll name the game alone, without Relay Valley under it ([Q34](open-questions.md#decided)); the captures below are from before. Each locale has 21 buttons in the UI font, ivory with an amber hover and press. The credits roll lists the game, the type, the engine and the template with their licenses, and points to `CREDITS.txt`. It is DXT1 and DXT5 DDS as the template's, about 2.9 MB a language, in the ledger.
- **One language at a time.** A data directory cannot change while the engine runs, and the language takes effect at the next start anyway (L02). So `play.sh` reads `preferred locales` from the profile's settings and adds `data/datum/menu/<locale>`, defaulting to English: a fresh profile starts in English whatever the system's language (L01). The probe adds the one for `--locale`.
- **The check.** `tools/omw_probe.sh --menu` starts the engine at the main menu with a menu script (`specs/probe/scripts/menu_probe.lua`). The script captures the title screen and clicks Credits through the wrapper's new `DATUM_CLICK`. No script runs while a video plays, so the wrapper takes the roll's capture 3 s after the click, and the probe's clock jumping by the roll's length shows that the roll played through. The run fails if a title, button or roll resource is missing. On CI the package job runs it on the package, offline, in both languages. It also checks that `play.sh` starts a fresh profile in English even under a Portuguese system locale, and switches to the Portuguese menu once the settings name `pt_BR`.

| Check | Result |
| --- | --- |
| Title screen, repository (en, pt-BR) | Passed locally: `DATUM_MENU title`, `DATUM_MENU credits played=29` in both. |
| Title screen, package offline (en, pt-BR) | Passed locally: `content: ... datum.omwscripts menu.omwscripts`, `missing: 8 resources, all known template gaps`, `DATUM_MENU credits played=29` (en) and `played=30` (pt-BR). [Captures](evidence/m6/title-views.jpg): the title and the buttons, then the roll 3 s in, in each language. |
| `play.sh` language | A fresh profile under `LANG=pt_BR.UTF-8` got `menu/en`; with `preferred locales = pt_BR,en` it got `menu/pt_BR`. |
| Package | 1144 files, 358 MB; ledger 146 rows, every file present with its checksum. |

## M6.3 Engine menus in Portuguese (11 December 2026)

The third M6 PR puts the engine's own text in Portuguese: the options window and its pages, the save and load dialogs, the confirmations, the controls and camera pages, the engine's prompts.

- **The tables.** `content/l10n/<Context>/pt_BR.yaml` for each of the engine's eight contexts (`Interface`, `OMWEngine`, `OMWControls`, `OMWCamera`, `OMWCombat`, `OMWMusic`, `OMWShaders`, `Calendar`): 456 strings, translated from the engine's English with the [glossary](glossary.md)'s terms. `tools/check_engine_l10n.py ENGINE_DIR` fails when a context has no Portuguese file, or when a key is missing or extra, its placeholders differ from the English, or it is empty. It reads every scalar as a string, since PyYAML would otherwise read the keys `Yes`, `No`, `On` and `Off` as booleans and merge them.
- **Strings over game settings.** The engine first looks a string up in the template's game settings (`gmst.yaml`), which are English only, and only then in the language tables: with the tables alone, most of the options window stayed English. The package's settings, and the probe's, set `gmst overrides l10n = false`. This also gives the engine's save refusal line in the player's language (`OMWEngine:SaveGameDenied`), which [M2.2](#m22-rtk-panel-and-field-hud-5-december-2026) had left English.
- **The calendar.** The engine's Morrowind layer (`resources/vfs-mw`) replaces the English month and day names with that game's own. The slice ships `Calendar/en.yaml` with the engine's plain months and days over it, so no other world's calendar shows.
- **Two languages listed.** The options window lists every language the engine finds a file for. The package leaves out the engine's German, French, Polish, Russian and Swedish files, so the list is English and Portuguese, as L01 asks. The engine names them in the current language ("inglês", "português (Brasil)"), not each in its own as L01 says: the list is the engine's. The engine also lists and stores the language in lower case (`pt_br`), from its file names. `play.sh` and the probe take `pt_br` as Portuguese, and CI tests that spelling.
- **The check.** The title screen probe now also prints `OMWEngine`'s `SettingsWindow` and `SaveGameDenied` strings in its language, and opens Options for a capture. It fails unless they are `Opções` and `Não é possível salvar o jogo agora.` in Portuguese, and `Options` and `The game cannot be saved right now.` in English. The CI package job runs it for `en` and `pt_br` and runs `check_engine_l10n.py`. It also requires that the package offers only `en` and `pt_BR`.
- **Left.** The Prefs page keeps the engine's own Difficulty slider, which is not the slice's difficulty (that one is in the pause menu, Esc); the engine offers no way to hide it. The native-speaker review of these strings is M6.9's.

| Check | Result |
| --- | --- |
| `check_engine_l10n.py` | 456 pt-BR strings match the engine's English keys and placeholders; a removed `Yes`, an extra key and a dropped `{file}` each fail it. |
| Title screen probe, package offline | `en`: `DATUM_MENU engine options=Options refusal=The game cannot be saved right now.`; `pt_br`: `options=Opções refusal=Não é possível salvar o jogo agora.`; title, roll (30 s) and options captured in both. [Captures](evidence/m6/engine-menus.jpg): Options in English and in Portuguese, and the language list. The full pt-BR probe passed too (`DATUM_SAVE refused ok=true`). |
| Package | 1109 files: the engine's other languages left out; `l10n` files `en.yaml`, `pt_BR.yaml` and the engine's `gmst.yaml` only. `play.sh`: `pt_br` and `pt_BR` give the Portuguese title screen, `en` and `de` the English one. |

## M6.4 Languages across saves (11 December 2026)

The fourth M6 PR checks N08's last clause: a save and a frozen report made in one language render fully in the other.

- **The check.** `tools/omw_probe.sh --route LEVEL --load SAVE` starts the engine on a save instead of a new game. SAVE is an `.omwsave` or a directory, such as another run's `data/openmw/saves`, from which the newest save is taken. The engine's save folders have spaces in their names, so the probe loads a copy from its own directory. On a route's own quick save, made after the delivery, `route.lua` resumes at the step after its quick load. It compares the debrief's figures, the protagonist and the journal's entries with the ones it kept from the run, and requires every debrief line to be rendered: text, not its key, and no `{placeholder}` left. The wrapper then requires the debrief title in the language of `--locale` and fails if a new game ran instead.
- **What it showed.** The frozen report keeps the run's data, not its text (`domain/debrief.lua`). After the load, the debrief, the journal and the HUD are drawn again in the language of the moment, with the protagonist's forms (L07). In Portuguese the English run's closing reads "Agrimensora, os números chegaram." Nothing in the save is in a language.
- **On CI.** Each Easy route job loads its save in the other language: the English run's in Portuguese and the Portuguese run's in English. The package job loads the offline Easy run's save in `pt_br`, offline. The checks before the load also gained the rendered lines and the debrief title, so every route run checks them in its own language too.

| Check | Result |
| --- | --- |
| Easy, English, then its save in Portuguese (repo) | `delivery open ok=true ... gender=fem unrendered=0`, `delivery title Survey report · Relay Valley`; after the load in pt-BR: `delivery reload ok=true same=true sig=110.0\|A01\|5\|96.2\|5\|24\|fem offered=false unrendered=0 journal=true`, `delivery title Relatório do levantamento · Vale da Repetidora`, `done ok=true`. |
| Easy, Portuguese, then its save in English (repo) | `delivery open ok=true ... gender=fem unrendered=0`, `delivery title Relatório do levantamento · Vale da Repetidora`; after the load in English: `delivery reload ok=true same=true ... unrendered=0 journal=true`, `delivery title Survey report · Relay Valley`, `done ok=true`. |
| Package, offline: Easy in English, then its save in `pt_br` | The route as in M6.1, then after the load in `pt_br`: the package's content list and its 8 known template gaps only, `delivery reload ok=true same=true ... unrendered=0 journal=true`, `delivery title Relatório do levantamento · Vale da Repetidora`, `done ok=true`. |

[Captures](evidence/m6/save-languages.jpg): the debrief of each run and the same report after the load in the other language.

## M6.5 Third person in play (11 December 2026)

A course correction: the game is third person, as the [controls](controls-and-hud.md) and F01 always said, but only the probes had put the camera there. The engine starts every game in first person and the slice turns its view switch off (Tab is the pack status), so a player who started the game was held in first person, with no surveyor on screen. Every route capture before this PR was in first person too.

- **The camera.** `scripts/datum/player.lua` sets the third-person camera on every update that finds it in first person: from the first frame of a new game, after a load or a checkpoint restore. It leaves other modes alone, such as the engine's preview or a probe's static camera. The engine's over-the-shoulder view (`SettingsOMWCameraThirdPerson.viewOverShoulder`) is set once per profile: the surveyor stands off-centre, the way ahead stays clear and the engine shows the crosshair in third person, which the pistol needs. A player who turns it off in Options › Camera keeps the centred view behind the surveyor. The vanity orbit after 30 s without input is off, so a surveyor waiting in cover keeps the view.
- **The pack.** The engine rebuilds the player's model a moment after the view changes, which drops the worn rover pack ([M2.3](#m23-inventory-and-checkpoints-5-december-2026)). Worn again in the same update as the switch, the pack was lost. The script now waits 0.5 s after its own switch before it wears the pack.
- **The check.** The engine probe no longer sets third person itself: `DATUM_PROBE` reports the camera the game chose, and the wrapper fails unless it is `thirdPerson=true shoulder=true`. Every probe and route capture from now on shows the surveyor.

| Check | Result |
| --- | --- |
| Engine probe, English | `DATUM_PROBE ... thirdPerson=true shoulder=true ...`; every other check passed as before. |
| Easy route, English | Spawn to debrief and reload in 177 s, `done ok=true` with no harm; the captures show the surveyor with the pack, over the shoulder. [Captures](evidence/m6/third-person.jpg): the spawn before and after, P01 accepted, P01 observed. |

## M6.6 Content checked before play (11 December 2026)

The first M6.6 PR covers N07's last clause: a broken mission definition must fail content validation before play. `domain/validate.lua` already named the failing field for every rule, but only the tests ran it.

- **In CI.** `tools/check_content.lua` loads every mission definition under `domain/fixtures` (or the files named) and runs it through `domain/validate.lua`. It prints each error, field first, and exits 1 if any definition fails. The domain job runs it before the tests. A modder can run it on a changed definition: `luajit tools/check_content.lua my_mission.lua`.
- **In the engine.** The mission script validates the definition when it loads and prints `DATUM_CONTENT ok=... errors=... first=...`. If the definition fails, no mission starts: there is no mission state, nothing to save and no HUD panels. The player sees the first error in the middle of the screen until they quit, in the language of the moment (`content.invalid`): "This mission's content failed its check: {error}. The mission cannot start." The error itself is the validator's own field and reason, in English, as a developer's diagnostic.
- **The probe.** `tools/omw_probe.sh --broken-content` stages the definition with the obstructed patch on the point `P09`, which does not exist. It requires the refusal (`DATUM_CONTENT ok=false errors=1 first=obstructedPatch.pointId: unknown point P09`), the reason on the HUD in `--locale`, no mission on the HUD, and a capture. Every other game run of the probe now requires `DATUM_CONTENT ok=true errors=0`. The CI probe job runs `--broken-content` in both languages.
- **Already covered.** N07's other cases were already tests (`tests/fixture_spec.lua`). A changed correction radius and cover region change only the predicted coverage and quality. An unknown point ID, a non-positive radius and a trap site breaking an exclusion rule each fail validation, with the field named.

| Check | Result |
| --- | --- |
| `check_content.lua` | `relay-01 OK`; the same definition with the patch on P09: `obstructedPatch.pointId: unknown point P09`, exit 1. |
| `--broken-content`, English and pt-BR | `DATUM_CONTENT ok=false errors=1 first=obstructedPatch.pointId: unknown point P09`; `DATUM_CONTENT_HUD shown=true ... mission=none`, the reason in each language. [Captures](evidence/m6/content-invalid.jpg). |
| Easy route, English | `DATUM_CONTENT ok=true errors=0`; spawn to debrief and reload in 176 s, `done ok=true`. |

## M6.6 Repeatability and save integrity (11 December 2026)

The second M6.6 PR collects N02 and N06 as checks, and closes the one N06 case the engine did not meet.

- **N02, one trace twice.** `tests/repeatability_spec.lua` writes one input trace as data. It covers the installation and setup, Survival entered (its traps drawn and set), two observations, an incapacitation (the checkpoint restored, a new attempt epoch, the traps drawn again), Hard, the obstructed patch refused, the five observations, Medium and the submission. The trace plays twice on a new mission. Every step's events, command result, phase, epoch, base, difficulty timeline, ledger, armed, waiting and spotted traps and trap counts must match, and so must the report. Numbers are compared to 0.001 (the finer of N02's 0.001 m and 0.01 mm), everything else exactly. A test checks that the trace really reaches each of those states, and that the comparison catches a 0.002 m drift and another trap draw.
- **N06, one matrix.** `tests/save_integrity_spec.lua` plays one run with a save and a load at each of N06's moments: in the refuge before activation, at 29 s of setup, after activation, in Survival with its traps set, with a partial ledger (P01, P02) and after delivery. Each save point is in the refuge. Each load keeps the mission but its epoch, which moves on by one. Setup resumes from 29 s. The run ends as the same run without saves: each point once, the same rounds and trap counts, one report (a second Submit after the last load gives none), no trap twice. A load starts a new attempt epoch and the trap draw follows the epoch ([difficulty](difficulty.md)), so the run with saves may draw other sites than the run without them; each load still restores its own armed traps exactly. The single cases stay in `tests/mission_spec.lua` and `tests/traps_spec.lua`: a save refused outside the refuge, an in-flight occupation discarded on a load, another version or mission refused.
- **A save of another version, in the engine.** Until now the mission script logged the refusal and then started a new mission over the loaded world, silently. Now a save whose mission this version refuses starts no mission. The player is shown why, in the language of the moment: another save version (`save.refused.version`) or another mission (`save.refused.mission`). With no mission the game refuses saves as well, so the refused save is not replaced by an empty one. A save with no mission data at all (from before the mission had any) still starts a new mission. The content refusal of the first M6.6 PR and this one share the HUD's centre line.
- **The probe.** `tools/omw_probe.sh --load SAVE --bump-save-version` stages the domain with its save version raised by one, so a route's own save is from another version, and loads it. It loads the route's scripts too: the engine stops to ask about a save whose content is missing. It requires the refusal (`DATUM_MISSION load refused reason=UNSUPPORTED_SAVE`), the reason on the HUD in `--locale`, no mission and a capture. Each Easy route job in CI runs it on its save, in the other language.

| Check | Result |
| --- | --- |
| Full engine probe, English | exit 0, with the load handling changed. |
| `busted` | 226 tests, with `repeatability_spec.lua` (4) and `save_integrity_spec.lua` (3). |
| `--load --bump-save-version`, English and pt-BR | `DATUM_MISSION load refused reason=UNSUPPORTED_SAVE`; `DATUM_CONTENT_HUD shown=true text=This save is from another version of the game and cannot be continued. Start a new game. mission=none`, and in pt-BR `Este jogo salvo é de outra versão do jogo e não pode ser continuado. Comece um novo jogo.` [Captures](evidence/m6/save-refused-version.jpg). |
| `--broken-content`, pt-BR | Still refused with its reason after the HUD's centre line was shared. |

## M6.7 Frame-time measurement (13 December 2026)

N03 asks for a median of at least 30 frames per second and a 95th-percentile frame time of at most 50 ms at 1280×720, over one forest traversal on Hard after a warm-up, on the reference desktop. M6.7 makes that measurement a probe the owner runs there. The number itself is M6.9's: this container and CI render in software.

- **The run.** `tools/omw_probe.sh … --perf` starts a new game on Hard and picks the protagonist, then walks the road from the spawn to the forest edge as the warm-up. It then runs one traversal twice: the sheltered path, the final leg and the repeater path out to the broken repeater, and back the same way to the forest edge, about 395 m each time. The four ants of Hard patrol, see, pursue and strike as in play, so their cost is in the measurement. The surveyor's health is topped up after each hit, so no incapacitation moves the run off its path, and the two traversals stay the same.
- **What it records.** While the world runs during a traversal, every frame's real duration (`core.getRealFrameDuration`). Each traversal prints its samples, seconds, median frame rate, 95th-percentile and slowest frame times, mean frame rate, stalls (frames over 100 ms) and distance (`DATUM_PERF traversal=N ok=…`). The run ends with `DATUM_PERF done ok=… worse_stalls=…`, which is true when the second traversal stalls more often than the first.
- **The report.** `perf-report.txt` in the output directory adds what N03 asks to record: the date, the display mode, the OS and kernel, the CPU and its threads, the memory, the OpenGL vendor, renderer and version from the engine's log, the engine version, the video settings, the level and the warm-up time. A run that is not on `--display native` is marked as not an N03 measurement.
- **The reference desktop.** `--display native` runs the engine on the machine's own display, graphics driver and sound, as a player has them. Offscreen and Xvfb runs force software OpenGL and no sound. On the package: `tools/omw_probe.sh --package DIR --perf --display native`.
- **Exit codes.** 0 when the measurement completed and met the target, 3 when it completed and missed it, 1 when it did not complete. CI runs it on the English probe job and accepts 3.

| Check | Result |
| --- | --- |
| `--perf`, offscreen, this container (llvmpipe, 4 threads) | Exit 3, as expected in software. Warm-up 39.8 s. Traversal 1: 1424 frames in 80.9 s, median 18.2 fps, 95th percentile 74.6 ms, slowest 200.0 ms, 3 stalls, 397 m. Traversal 2: 1421 frames in 80.3 s, median 18.3 fps, 95th percentile 73.6 ms, slowest 94.6 ms, no stall, 394 m. No sidestep was needed. Not an N03 measurement. |
| `--perf --display native` with no desktop session | Refused with its reason, exit 2. |

## M6.8 The remaining checks in the engine (13 December 2026)

M6.8 takes the sign-off leftovers of the [acceptance matrix](acceptance.md) that a machine can judge and adds them to the full probe, which requires both.

- **F13, every level during a dwell.** At P05 the probe sets Easy, starts the dwell, then switches to Medium, Hard, Survival, Hard, Medium and Easy, a quarter of a second apart. The probe's global side records each level the mission takes while the dwell runs, and the seconds the mission's difficulty timeline gives each. `DATUM_FIELD dwell-levels` requires the whole sequence, a share of the timeline for every level, and the point accepted with no interruption or cancel. P05's `DATUM_OBS` still matches its golden case, so the survey result is the same through the switches (N05). The pt-BR probe surveys the marks in reverse, so P05 is its first mark and the English probe's last.
- **F02, the boundary on Hard.** After the Hard retreat the probe stands the surveyor at 17.98 m from the refuge centre, the boundary itself, and 0.6 m outside the 18 m edge (one step), on the south side and the north-east side. C1 lands a 5-point blow at each place. `DATUM_ENC boundary-hard` requires the two blows inside to do nothing and the two outside to land (health 90). The refuge stakes are not collidable, so the surveyor stands exactly where placed. The valley is foggy at every moment of the probe.
- **Left for a person.** Leading an ant to the boundary from a second direction by hand, on Hard. Also whether repeated input spends a second pistol round: one shot spends one round and an empty pistol spends none (M0b.2), but how soon a second press is a second action is the engine's attack cycle, judged in play. The rest of the matrix's leftovers are feel, sound, reading and review.

| Check | Result |
| --- | --- |
| Full engine probe, English | Exit 0. `DATUM_FIELD dwell-levels ok=true levels=easy,medium,hard,survival,hard,medium,easy gained=easy:0.95,medium:0.59,hard:0.36,survival:0.30 accepted=true interrupted=false`; `DATUM_ENC boundary-hard ok=true health=90.0 expected=90.0`. |
| Full engine probe, pt-BR | Exit 0 on a clean run, P05 its first mark: `dwell-levels ok=true` (easy 0.91, medium 0.57, hard 0.47, survival 0.22 s), `boundary-hard ok=true health=90.0`. The first pt-BR run failed `DATUM_HUNCH run`, a check these changes do not touch: the hunch fired 0.81 m inside the 5.0 m warning distance with 0.086 s frames, about two frames of running, where the check allows one. Its other checks, the new ones included, passed. The check is unchanged, and the cause is not yet found: at software frame rates it has little margin (4.56 m and 4.62 m in the passing runs). |

## A03 The surveyors' bodies (13 December 2026)

Until now both surveyors had the template's player body, a bare blue mannequin. This change gives each surveyor a body of their own, on the same skeleton and animations ([world and story](world-and-story.md#characters)). These are the usable substitutes for [asset A03](asset-pipeline.md#workstreams), not the acquired bodies.

- **The meshes.** `tools/gen_body.py` derives both from the template's `BasicPlayerBody.dae` (CC0 1.0). That file is one skinned mesh on the template skeleton. Joints, inverse bind matrices, skin weights and the body's triangles stay the template's. What changes:
  - The atlas is repainted by body region: skin on the head, neck and hands, a shirt over the torso and arms, trousers, boots. Each triangle's region comes from its vertices' bone weights. The template's shading is kept within each region.
  - Hair is a shell over the scalp on the scalp's own weights. It is short for the first surveyor and longer with a bun at the nape for the second, and it takes its colour from a patch of the atlas the body does not use.
  - The second surveyor's torso is narrower at the shoulders and waist and wider at the hips. Her arms and legs move with the band they hang from.
  - The engine reads a PNG's rows in the opposite order to the template's DDS, so the texture is stored flipped. The generator needs the suite, so CI checks the files against the ledger and does not regenerate them.
- **In the game.** The template's race and player records stay as they are. Each body is a clothing body part (`BODY`, Groin, the slot the template's whole body uses) worn by a nameless pair of trousers (`CLOT` `ds_surveyor_a` or `ds_surveyor_b`), written by `tools/gen_valley.py`. The engine draws a worn clothing part in place of the skin in that slot. The mission puts the chosen surveyor's item in the pack when the choice is made and after a load. `scripts/datum/protagonist.lua` puts it on whenever it is in the pack and not worn. After it has been taken off, it waits a quarter of a second first, so that a script which set the whole equipment has had that change applied. If it is dropped from the engine's inventory, the mission puts it back in the pack. A worn item makes the engine's inventory ask for its frame, `textures/menu_icon_equip.dds`, which the template lacks. The package check caught the request on the first CI run. `tools/gen_hud.py` now writes the frame as an uncompressed DDS, so the package still misses only the template's known gaps.
- **Checks.** The full probe requires `DATUM_PROTAGONIST body` once the second surveyor is chosen and `body-after-load` after the quick load, and captures her from behind. The route probe requires `DATUM_ROUTE body` with each level's surveyor (the second on Easy and Hard, the first on Medium and Survival), and its reload check requires the same body after a load.

| Check | Result |
| --- | --- |
| Full engine probe, English | Exit 0. `DATUM_PROTAGONIST body ok=true body=ds_surveyor_b` as soon as the 2 key picked her; after the quick load `body-after-load ok=true body=ds_surveyor_b`, with `DATUM_JOURNAL restored ok=true`. Every other check passed, the hunch's `run` among them (fired 4.91 m). |
| Medium route, English | Exit 0 with the first surveyor: `DATUM_ROUTE body ok=true body=ds_surveyor_a want=ds_surveyor_a`, `done ok=true level=medium seconds=429 ... delivery=true`. |
| Engine inventory, by hand in a scratch probe | The nameless item shows in the engine's inventory, worn. Taken off, it is worn again within a quarter of a second. Dropped into the world, it is back in the pack at once and worn again 0.3 s later (`DATUM_PROTAGONIST body returned ds_surveyor_b`). |
| Assets | `check_assets` matches 151 files; `gen_valley --check` matches. In the engine the bodies render with their clothes, hair and the pack in place; the left capture is the first surveyor on Medium, the right the second in the full probe. |

[Captures](evidence/a03/surveyors.jpg) and [model sheet](evidence/a03/surveyors-sheet.png).

## L03 The right click shows the game's map alone (13 December 2026)

In play, the right mouse button opens the engine's interface mode with every window it allows. Until now that meant the engine's inventory and spell windows, both with English labels from the template's game settings even in Portuguese, under the game's own map. Item names would have shown there in English too. The map's own key opens it alone.

- **The change.** `scripts/datum/plan.lua` already replaces the engine's `Map` and `Stats` windows with the map and the pack status. It now also registers the engine's `Inventory` and `Magic` windows with handlers that show nothing. A right click shows the map alone, as M does, in either language. The pack page lists what the surveyor carries, so nothing is lost. The bodies' re-equip and drop-return logic (A03) stays, in case an engine path still reaches the inventory.
- **Icons.** Every item the player carries now has an icon of its own, in case an engine window shows one: the pistol, the rounds, the facão and the field clothes (the two bodies). They are white silhouettes in the style of the existing tool icons, written by `tools/gen_hud.py`, and the records carry them as `ITEX` (`tools/esm3.py`).
- **Checks.** The full probe presses the right mouse button on the first mark (key `Button3` in the wrapper's key list), requires `DATUM_MENU map-rclick` (interface mode, the map showing with the same objectives as after M), and captures `plan-rclick`. Escape closes it, and `map-rclick-closed` requires that nothing fired meanwhile.

| Check | Result |
| --- | --- |
| Scratch probe, before the change, Portuguese | The right click opened the interface mode. The engine's inventory (All, Weapon, Apparel, Magic, Misc, `Armor: 0`) and its spell window (Delete) showed beside and under the game's map. |
| Full engine probe, English | Exit 0. `DATUM_MENU map-rclick ok=true mode=Interface objectives=DONE,CURRENT,PENDING` 0.3 s after the M visit closed, and `map-rclick-closed ok=true keys=Button3,Escape` with nothing fired. The map showed alone, [capture](evidence/m6/right-click.jpg). Every other check passed. |
| Assets | `check_assets` matches 156 files; `gen_valley --check` matches 103. [Icon sheet](evidence/m6/inventory-icons.png). |

## Asset swap: a head and the base station (13 December 2026)

The asset pipeline's acceptance asks for a generic head and one equipment model to be swapped without changing the mission or domain logic or the saved IDs, with socket alignment, collision and survey results unchanged ([asset pipeline](asset-pipeline.md#milestone-integration-and-acceptance)).

- **The replacements.** `tools/gen_swap.py OUT` writes two files into a data directory the engine loads after the game's own (`omw_probe.sh --extra-data OUT`). The game's files and records stay as they are.
  - The second surveyor's body, head and hair included, is replaced by the first surveyor's mesh. The record and the item the mission equips are still `ds_surveyor_b`.
  - The base station's tripod is replaced by a pole on a bipod, with no battery case. It keeps `tools/gen_kit.py`'s asset interface: `socket_mark` at the origin, on the B01 mark, and `socket_arp` at the fixture's antenna height above it. It also keeps the same slim collision column at the centre.
- **Checks.**
  - `gen_swap.py --check` compares the replacement's sockets with the game's base station, and CI runs it.
  - The route probe now logs each accepted point's horizontal and vertical precision, baseline and class from the debrief (`DATUM_ROUTE delivery points`), so runs can be compared.
  - The plan view passes each debrief line's class key through to read that.

| Check | Result |
| --- | --- |
| Easy route, game's own models, twice | Exit 0 both times. `P01:13.0/23.1/50.58/GOOD, P02:28.0/48.0/100.39/USABLE, P03:31.0/53.0/149.94/USABLE, P04:19.0/33.0/150.13/GOOD, P05:33.6/57.3/192.55/USABLE`, then `P01:13.0/23.0/50.36/GOOD`, `P02 … 100.07`, `P03 … 150.38`, `P04 … 150.14`, `P05 … 192.78`. |
| Easy route, swapped models | Exit 0 in 177 s, against 178 s. `DATUM_ROUTE body ok=true body=ds_surveyor_b`, the same before and after the reload, and `delivery reload ok=true same=true`. The debrief figures are the same: `fence=110.0 alt=A01 altGood=5 altLongest=96.2 accepted=5`. The points: `P01:13.0/23.0/50.26/GOOD, P02:28.0/48.0/100.19/USABLE, P03:31.0/53.0/150.29/USABLE, P04:19.0/33.0/150.20/GOOD, P05:33.6/57.3/192.66/USABLE`. |
| What that shows | Every class is the same. Every precision matches to within 0.1 mm. The baselines differ by up to 0.35 m, as they do between two runs on the game's own models: the route stands at a slightly different spot within each mark's dwell tolerance each run. The route installed the base at B01, walked around and past the replacement, observed all five points and delivered without getting stuck. The capture shows the pole's antenna at the tripod's height over the mark. |

[Captures](evidence/m6/asset-swap.jpg): the installation on the game's own models (left) and on the replacements (right).

## A02 Facial feasibility (13 December 2026)

The asset pipeline asks for a generic head to be tested on the pinned engine before any facial work: import, body attachment, head movement, blink, jaw and at least one expression, with unsupported operations logged ([facial pipeline](asset-pipeline.md#facial-pipeline-and-feasibility-experiment)). Nothing from this test ships.

- **The test head.** `tools/gen_face_test.py OUT` writes the test files and a test addon `face_test.omwaddon`, over the template:
  - `ds_face_test` is a generic bust rigged through `tools/rigkit.py`, like the mutant ant. It has bones for the skull, the chin, both upper eyelids, both brows and both mouth corners.
  - Its groups are `idle`, `blink`, `turn`, `talk` and `smile`. The smile is the expression: mouth corners up and out, brows up, a slight squint.
  - `ds_face_morph` is a skull with one COLLADA morph target, 1.4 times as tall, and an animation of the target's weight. The addon carries it as a static and as a creature.
- **The probe.** `tools/omw_probe.sh --face OUT` (Xvfb) spawns the heads in front of a fixed camera.
  - It plays each group from Lua (`openmw.animation`), freezes it at its peak and captures it.
  - It plays `talk` live and logs its time advancing.
  - It captures the morph heads at four moments.
  - It requires every group to be found and played. The captures are judged by eye.

| Operation | Result in OpenMW 0.51.0 |
| --- | --- |
| Import | The rigged COLLADA bust loads as a creature with its text keys, like the ant. The engine warns that the bust lacks the default creature animations' clavicle and spine bones, as it does for the ant, and nothing else. |
| Body attachment | Shown by A03, not by this bust: each surveyor's head is part of a skinned body bound to the template skeleton by bone name. Facial bones would have to be in the actor's own skeleton and keyed in its clips. The template's player skeleton has none. |
| Head movement | Works. `turn` turns the head 35° each way. |
| Blink | Works with eyelid bones. The lids close most of the way over the eyes. |
| Jaw | Works. `talk` opens and closes the jaw, and the live run advanced through the group (`DATUM_FACE time group=talk t=8.03 playing=true`). |
| Expression | Works. `smile` raises the mouth corners and the brows and narrows the eyes. |
| Bone names | First named `Head` and `Jaw`, neither bone took its keys: the head did not turn and the jaw did not open, while the lids and brows parented to them moved. Renamed `Skull` and `Chin`, both did. The engine looks up a node named `Head` itself; this test did not trace which use overrode the keys. A facial rig for this engine avoids those two names. |
| `idle` | The engine plays a creature's `idle` itself, so a script that freezes `idle` does not hold it. The checks freeze `blink` instead. |
| Morph targets | Unsupported. The COLLADA morph model loads and shows its base shape, as a static and as an actor with a group over its weight animation. The weight never moved in four captures over several seconds. Facial animation in this engine is skeletal. |

**Conclusion.** Skeletal facial animation of a generic head works in the pinned engine: head turn, blink, jaw and an expression, played from Lua. Morph-target faces do not. The surveyors keep their neutral generic heads, as the asset pipeline allows for M6. A facial rig would mean facial bones in the actor's skeleton and every clip keyed for them, and the over-the-shoulder camera rarely shows the face. [Captures](evidence/a02/face-test.jpg).

## C1.3a The home field (15 December 2026)

Mission 1's ground ([measurement tutorial](measurement-tutorial.md#ground-and-engine-placement)) is generated by `tools/gen_home.py` and written into `content/datum.omwaddon` beside Relay Valley. It occupies exterior cells x 18 to 23, y −2 to 3, in the region `home_field`, with B00 at `E.HOME_ORIGIN` (167936, 4096, 2048).

- **Generator.** All 20 anchors are on their pads: worst 0.000 m against the 0.1 m tolerance. The heights range from −1.3 to 66.6 m. There are 896 placed objects: 234 woodlot trees, 552 hill conifers, 47 meadow shrubs, the refuge's 24 stakes and the fence's 33, two sheds, B00's benchmark and the three marks.
- **Engine.** `core.land.getHeightAt` reads the same land from the global script, though the player is in the valley: `DATUM_TERRAIN_HOME ok=true anchors=20 worst=0.000 m`. The valley's check is unchanged (`DATUM_TERRAIN ok=true anchors=73 worst=0.090 m at T06`).
- **Views.** After the valley views, the probe captures four views of the home field ([contact sheet](evidence/c1/home-views.jpg)):
  - the path in from the spawn;
  - the meadow from B00 towards E02;
  - the woodlot edge;
  - the fence and sheds against the western hill.

  The engine loads the cells after each teleport, and the mission's ant, HUD and pack run as before. They are still Relay Valley's: the pack shows B01 out of range. Loading the current mission's definition, and each mission's own time and weather, are C1.3b's. The home field's region is usually clear; one run drew it in the valley's fog.

## C1.3b Mission loading (15 December 2026)

The engine scripts run the current mission's definition, no longer Relay Valley's alone. `scripts/datum/current.lua` names the definitions (from `domain/campaign.lua`'s mission list) and the default, `relay-01`, so a new game still starts in Relay Valley until C1.5.

- **What a load restores.** A spike in the pinned engine settled the design:
  - Loading a save in the same session runs every script's top-level code again with fresh module state.
  - Global storage is not restored by a load: a value set after the save survives it. A menu script cannot write it at all.

  So no script reads the mission from shared storage. Each one keeps its own definition in a module variable and saves its `missionId`; `onLoad` takes that mission's definition first, and a save without the field is Relay Valley's. The ants get the id in their `initData`.
- **The switch.** The global event `DatumStartMission { missionId }` is handled by `mission.lua`:
  - It keeps the level and the protagonist, removes a deployed base, and starts a fresh mission state on the new definition.
  - It broadcasts `DatumMissionSet { missionId }` to the global scripts and the player.
  - `encounter.lua` removes every ant of the old mission and populates the new one's patrols (none in mission 1). `field.lua` restores its brush. `bootstrap.lua` moves the player to the spawn and sets the mission's hour and weather. The HUD, journal and plan take the new definition, and the map fits the new frame in the same box.
- **Hour and weather.**
  - Relay Valley keeps its foggy 17:30.
  - Mission 1 runs at 10:30 in clear weather, and the home field's region is now always clear.
- **Content check.** `DATUM_CONTENT` names the mission it checked.
- **Probe.** `omw_probe.sh --mission1` starts a new game, sets Easy and switches to mission 1. It then runs the tutorial's survey through the global events the HUD uses, files the report, and saves. With `--load` it loads that save. Both pass in English and pt-BR (the captures are in pt-BR):
  - **The switch:** the definition and frame are `home-field-enu`; the spawn is in cell 20, −1; the hour is 10.50, the weather clear, no ants on Easy; the phase is `APPROACH`.
  - **Base and rovers:** the base is installed on B00, active after its setup, and the station is 0 m from the mark. E01 and E02 are accepted; the stance in the obstructed patch is rejected with `LOW_QUALITY`, and E03 is accepted.
  - **The report:** it is filed at B00 with 100 % completion, the 66.212 m fence line, no planning line and three observations. The debrief opens.
  - **The load:** the save is still in mission 1, at `REPORT`, with three observations, the player at B00, and the debrief open again.

  The regular probe and the Easy route are unchanged. [Captures](evidence/c1/mission1.jpg): the spawn, the base on B00, the obstructed stance and the debrief.
- **Still Relay Valley's** (C1.4): the journal's briefing, and in the debrief the title, the fence line's point names, the lessons, and the rows for snares and clues, which mission 1 does not have. [C1.4](#c14-theory-panels-and-reports-15-december-2026) makes them the mission's own.

## C1.4 Theory panels and reports (15 December 2026)

Mission 1's teaching runs in the engine ([theory panels](measurement-tutorial.md#theory-panels), [reports](measurement-tutorial.md#reports)).

- **Panels.**
  - `mission.lua` steps `domain/teaching.lua` with the player's position, the update's events, the events of the commands since the last update, and the Observe rejections. Its state is saved beside the mission state but is no part of it, so a checkpoint restore shows no panel again.
  - A panel due goes to the journal (`DatumTheory { due, shown }`). It opens in the journal's window on its own once nothing else is open, pauses play, and closes with Space or Esc. It is then selected, so J reads it again.
  - A panel due and not yet read when the game is saved is still due after a load.
- **Journal.** The briefing is the mission's own (the campaign's `briefingKeys`). Under **Theory** it lists the sample report from the start, then each panel read, with its labelled parts. A mission without clues shows no clue count.
- **Debrief.**
  - `domain/debrief.lua` takes the mission's `texts` from `domain/campaign.lua`: the report's title, the closing message and any lesson worded for its ground.
  - The fence line names its own points (the string's `{line}`, so Relay Valley's reads P02–P03–P05 as before).
  - A mission without trap sites or clues has no snare or clue rows.
  - The debrief no longer gives way to another open window: it waits for it to close.
- **Probe.** `--mission1` now also checks the teaching. Both runs pass in English and pt-BR:
  - The six panels open once each, in order: SATELLITES at the start, BASE_ROVER beside B00, INITIALIZATION at the install, BASELINE after E01, CANOPY at the obstructed stance, and REPORT at the submit.
  - The first panel is closed by Space pressed in the game window (`DATUM_KEY space`).
  - The journal then lists the briefing, the field note, the sample report and all six panels, and J reopens the canopy panel.
  - The debrief is titled `report.tutorial.title`, with the fence line E02–E03, the canopy lesson and the basement closing, and no snare, clue or planning rows.
  - After the load, no panel opens again and the journal still holds all six.

  [Captures](evidence/c1/panels-reports.jpg) (pt-BR): the first panel, the journal at the canopy panel, the filed report, and the canopy panel at the obstructed stance.

## C1.5 The basement and the new game (15 December 2026)

A new game starts the campaign at mission 1. After its report the Surveyor goes down to [the White Dovers' basement](basement.md), and from there up to Relay Valley.

- **The room.** `tools/gen_basement.py` writes the interior cell `ds_basement` (10 × 8 × 3 m, lamplight, no weather) into `content/datum.omwaddon`:
  - the room, the register table and the stairs as COLLADA meshes on the props' textures, with a lamp;
  - three activators: the hatch in the home field's yard, 5 m west of B00 (placed by `gen_home.py`), the survey register and the stairs up;
  - `scripts/datum/basement_layout.lua`, the cell and its places for the scripts.

  `esm3.py` gained `interior_cell`.
- **The campaign script.** `scripts/datum/campaign.lua` (global) keeps the campaign record from `domain/campaign.lua` and saves it.
  - **The hatch.** Before the report it is shut (`basement.shut`). After it, the hatch delivers the mission once, adds the visit's theory panels to the record, teleports the Surveyor to the foot of the stairs, and opens the journal at the first lore entry.
  - **The register.** It opens the journal at the next commission.
  - **The stairs.** They leave the basement and start the next mission through the mission switch (`DatumStartMission`).
  - **The journal.** It receives the record (`DatumCampaign`) and lists the commission, **What we know**, and the earlier missions' panels and sample reports with the current ones.
- **Protected underground.** In an interior the mission script takes the Surveyor to stand at B00 (`V.enuOf`), so the HUD reads protected and the game can be saved. The basement checkpoint's autosave is *Checkpoint: the basement*.
- **New game.** `scripts/datum/start.lua` names the mission a new game starts: `tutorial-01`. A data directory loaded after the game can replace it. Every probe but `--campaign` stages `specs/probe/standalone`, so its new game is Relay Valley by itself, as before. A save without a campaign record continues as that mission's standalone slice.
- **Probe.** `omw_probe.sh --campaign` plays a new game from a fresh profile (`scripts/campaign_probe.lua`). Both runs pass in English and pt-BR:
  - **The new game.** Mission 1 starts at its spawn at 10:30, and SATELLITES opens first.
  - **The hatch.** It is shut before the report. The probe surveys E01–E03 and files the report, and the hatch then delivers once and the Surveyor stands in `ds_basement`.
  - **The journal.** It opens at the Waking, with all seven lore entries in order, the six panels and the sample report. The register shows Relay Valley's commission.
  - **The autosave.** *Checkpoint: the basement* is written.
  - **The stairs.** They start Relay Valley at its road spawn, with its setting and its own briefing, and the panels still in the journal.
  - **The load.** With `--load`, the basement save loads back in the basement, delivered once, and the stairs again lead to Relay Valley.
- **Not yet.** In the campaign, Relay Valley still ends at its debrief: the visit after it comes with mission 3 (C2). TU05 on Medium and the knockout case of TU07 are C1.6.

  [Captures](evidence/c1/basement.jpg) (English): a theory panel on the home field, the journal at the next commission in the basement, and the room.

## C1.6 Mission 1 on Medium (15 December 2026)

The last tutorial checks in the engine: TU05, the woodlot's slow ant, and TU07's panels after a knockout ([acceptance](measurement-tutorial.md#walkthrough-and-feature-acceptance)).

- **A gap in the creature rules.** `domain/creature.lua` kept ants out of the refuge's circle and its bright ring only. In Relay Valley that is all the bright ground there is. In mission 1, the meadow around the woodlot is level 6 too, so its weak ants (tolerance 5) would have chased the Surveyor out into it.
  - A creature now also treats ground beyond its tolerance as out of reach (`C.groundAllowed`, from `P.groundSunLevel`: the default level and the shade regions, without the clearing).
  - Its goals are moved 0.5 m inside the nearest shade dark enough for it (`C.clampToEdge`).
  - Relay Valley has no shade regions, and its default level of 5 is within every tolerance, so nothing changes there.
  - New `creature_spec` cases: the meadow is out of reach and the woodlot within it; a chase that runs out into the meadow ends at the woodlot's edge with no strike, on Medium and Hard, the ant never leaving the shade; a player seen in the meadow is never chased. They fail against the old rules.
- **Probe.** `omw_probe.sh --mission1 --level medium` plays mission 1 on Medium (`scripts/mission1_level.lua`). It passes in English and pt-BR:
  - **The ant.** One ant, W1, is out.
  - **TU07.** After E01 and its panel, five creature hits knock the Surveyor out. The active-base checkpoint is restored. No panel opens again, BASE_ROVER beside B00 included, and E01 observed again shows no BASELINE.
  - **TU05, the chase.** The Surveyor is placed in the woodlot 8 m in front of the ant, which gives chase. The Surveyor then stands in the meadow 15 m beyond the woodlot's edge, in plain view, and the ant gives up within 4 s (search) without a hit.
  - **E03.** It is taken once the ant is 30 m away.
  - **The track.** In some 3,000 samples the ant never stood on ground brighter than level 5; it came no nearer B00 than 175 m.
  - **The end.** The mission ends with all six rounds.
- **CI.** The English probe job runs it.
- **Checkpoint names.** Mission 1's autosaves are named for its own ground, *Checkpoint: home field, settlement path* and *Checkpoint: home field, base active*, no longer Relay Valley's road and clearing. They come from the campaign's `texts.checkpointKeys` (`domain/campaign.lua`), which `mission.lua` passes to the menu script with each autosave.

  [Captures](evidence/c1/medium-perils.jpg) (pt-BR): back beside B00 after the knockout, and the meadow after the chase, the ant searching at the woodlot's edge.

## C2.3a The old quarry (16 December 2026)

Mission 3's ground ([the old quarry](quarry.md#ground-and-engine-placement)) is generated by `tools/gen_quarry.py` and written into `content/datum.omwaddon` beside Relay Valley and the home field. It occupies exterior cells x 30 to 35, y −2 to 3, in the region `old_quarry` (always cloudy), with B31 at `E.QUARRY_ORIGIN` (266240, 4096, 2048).

- **Generator.** All 47 anchors are on their pads: worst 0.057 m at K31, against the 0.1 m tolerance. The heights range from −0.4 to 58.8 m.
  - The ground between the anchors stays walkable: the steepest patrol leg is 27° (on R1), and the ramp's is 22°. The first build had a 66° drop on the ramp, where F1's first node sat on its embankment. That node moved, and the terraces now stay away from walked ground.
  - There are 630 placed objects:
    - both base benchmarks and the four marks;
    - the three clue activators;
    - the 24 refuge stakes and 27 along the rim;
    - the crusher housing and the drums;
    - 76 boulders, and the dead trees and shrubs in the pit;
    - the conifers on the outer walls.
- **Engine.** `DATUM_TERRAIN_QUARRY ok=true anchors=47 worst=0.057 m at K31`, beside the unchanged valley (`anchors=73 worst=0.090 m at T06`) and home field (`anchors=20 worst=0.000 m`) checks.
- **Views.** After the valley and home-field views, the probe captures four views of the quarry, all in the region's cloudy weather ([contact sheet](evidence/c2/quarry-views.jpg)):
  - the haul road in;
  - the yard and its refuge towards Q02;
  - the ramp;
  - the view back down from the rim mark.

  The HUD is still Relay Valley's mission, as the home field's was in C1.3a. From these viewpoints the terraces read more as rolling ground than as crisp benches, which is left for the art pass. The full probe is otherwise unchanged: EXIT 0 with its usual eight expected refusals.

## C2.3b Into the quarry (16 December 2026)

The campaign now runs from mission 1 through Relay Valley and the second basement visit into mission 3 ([the basement](basement.md#the-visit), [the old quarry](quarry.md#the-choice-of-base)).

- **The way home.** In a campaign begun at mission 1, every mission after the first goes home once its debrief is closed (`Campaign.returnsHome`). `plan.lua` sends `DatumDebriefClosed` when no window is left open after the debrief was on screen. `campaign.lua` then delivers the mission and takes the Surveyor down, as the hatch does after mission 1. A standalone slice, begun at Relay Valley, still ends at its report: the regular probe and the routes are unchanged.
- **The choice window.** In the basement the register opens `scripts/datum/basechoice.lua` when the next commission offers candidate marks. It shows one row per mark from `BC.compare`, with the commission's name in the title. Rows are picked by click or number key, and Esc closes the window unchosen. The choice goes to the campaign script (`DatumChooseBase`, `Campaign.chooseBase`). The stairs refuse without one (`basement.choose`) and otherwise start the quarry from the chosen mark.
- **Mission 3 joins the campaign.** `built = false` is gone from `Campaign.MISSIONS`, so after Relay Valley the register hands the quarry over. After the quarry, no commission is built yet.
- **Probe.** The campaign probe's `--load` run now continues past Relay Valley's start:
  - It surveys Relay Valley on Easy (no creatures) and files the report. The debrief opens by itself and is closed, and the Surveyor stands in `ds_basement`: visit 2, two missions delivered, the journal at the commission (BA07).
  - The register opens the window with B31 (2 of 4 FIX, fence worst H 33.3 mm, in the light) and B32 (4 of 4 FIX, 24.8 mm, in the open), in both languages ([capture](evidence/c2/basechoice.jpg), beside the arrival in the quarry). Closed unchosen, the stairs refuse (`CHOOSE_BASE`).
  - Opened again, the window takes the 2 key through xdotool, as a player would press it, and B32 is chosen. The stairs start `quarry-03` from B32 in cell (32, −1) at the quarry's spawn at 13:00 (BA08, QU01, QU02).
  - Locally the run takes about 130 s after the load, so CI's limit for it is now 420 s.
- **Unchanged.** The new-game run (BA01–BA06), the full probe and the Easy route are unchanged.

## C2.4 Crooked-winged mutants (16 December 2026)

Mission 3's second creature in the engine ([the old quarry](quarry.md#crooked-winged-mutants)), with its threat cue: the wing rattle.

- **The model.** `tools/gen_winged.py` builds `ds_winged_mutant` from the ant's rig and poses (`gen_creature.py`), with a wasp-like body and two pairs of crooked wings ([model sheet](evidence/c2/winged-sheet.png)). Its creature record has the ant's stats. `tools/gen_valley.py` writes it into the addon with the sound record `ds_wing_rattle` (a new `SOUN` record in `tools/esm3.py`), and checks its contract: the seven groups, the hit key, the root-motion speeds and the wing bones.
- **Blend masks for COLLADA go by bone name.** The rattle plays on the wings alone (blend mask `LeftArm + RightArm`) while the legs keep walking. The wings first hung from the clavicles under names of their own (`ForeWing_L` and so on), and the engine's source shows that cannot work. For a COLLADA model, OpenMW 0.51 splits each animation's channels between its four blend masks by a fixed list of biped bone names (`components/resource/keyframemanager.cpp`), not by the hierarchy as it does for NIF. A channel joins an arm mask only if its bone is named like a biped arm, in lower case once the engine has read underscores as spaces. So the wing bones borrow those names, and `gen_winged.verify` checks them against that list:
  - `bip01_l_clavicle` is the root of each pair;
  - `bip01_l_upperarm` is the forewing, and `bip01_l_forearm` its crooked panel;
  - `bip01_l_hand` is the hind wing;
  - the same four on the right.
- **The cue.** `domain/creature.lua`'s `C.cue` says when a species cues: `RATTLE` for `winged-mutant` on the step a calm creature sights the Surveyor (`cmd.sighted`) and on each wind-up. `scripts/datum/creature.lua` plays the sound on the creature (`core.sound.playSound3d`). On sighting it also plays the `rattle` group on the arm masks at Scripted priority; in a wind-up, `attack1` already raises and rattles the wings. The encounter now spawns each patrol by its species (`RECORDS` in `encounter.lua`), ready for the quarry's R1 and R2 in C2.5.
- **Probe.** The full probe spawns the winged mutant in Relay Valley after the ant and checks it (`DATUM_WINGED`, required by `omw_probe.sh`):
  - its seven groups, the hit key and the record's speeds (`ready ok=true groups=7/7`);
  - the rattle played over a walk, while the arms report `rattle` and the legs `walkforward` (`getActiveGroup`) and the creature moves on (1.5 m in one run);
  - the sound record and its file. The probes run the engine without sound (`--no-sound`), so the check is that the record resolves to `sound/datum/wing_rattle.wav` with ranges 10 and 60 and that playing it raises no error.
- **Screenshots lag.** Each probe screenshot lands half a second or more after its `DATUM_SHOT` line, later than one 0.8 s rattle lasts. Early captures showed the wings at rest for that reason. For its captures, the probe plays the rattle at a quarter speed ([capture](evidence/c2/winged-views.jpg): at rest, the rattle standing, and the rattle over a walk, mid-stride). `loops` does not help: it needs loop keys the group does not have.
- **Unchanged.** The ant's checks, the routes and the campaign runs are unchanged. The engine still warns that it can find no `bip01 spine1` for either creature: neither has a torso mask. (It was thought that they do not need one. They do, for the neck and the head: see [C7.7](#c77-the-rhinoceros-bug-31-december-2026).)

## C2.5 Mission 3 probes (16 December 2026)

Mission 3 is played through in the engine, from each candidate base mark and with its creatures, and the campaign runs from the basement through the quarry and home again ([the old quarry](quarry.md#walkthrough-and-feature-acceptance); [captures](evidence/c2/quarry-runs.jpg): B31's debrief, B32's setup in the open in pt-BR, R1's chase on Medium, and home after the quarry).

- **The quarry probe.** `omw_probe.sh --quarry B31|B32 [--level medium]` swaps in `quarry.omwscripts`: `scripts/quarry.lua` for the player and the mission 1 probe's global helper, `scripts/mission1_global.lua`. A new game starts in Relay Valley, and the probe starts `quarry-03` from the given mark (`DatumStartMission` with its `baseId`). It requires `DATUM_Q3 done ok=true`. The global helper now also reports the fence's worst H, the clues found, the planning comparison, each point's class and H, the creatures' species, records and the heights they have walked, and the threat cues. It activates a clue's prop as E does (`DatumM1Activate`).
- **Easy, from B31 (QU03, QU05, QU08).** The spawn is in cell (32, −1) at 13:00, and the base is set up in the refuge. Q01 GOOD (H 18.6 mm), Q02 USABLE (33.3), Q03 GOOD (16.2), Q04 USABLE (31.0), each within 0.5 mm of `baseChoiceCases`. The fence's worst H is 33.3 mm.
  - K31 to K33 activated: each is added to the journal, and the report reads clues 3/3.
  - The debrief, titled `report.quarry.title`, names B32 as the mark not chosen with its 4 FIX points (`report.planning.unchosen`), and shows no lost-mark line.
- **Easy, from B32, in pt-BR (QU04).** The base is set up in the open. All four marks are GOOD, the fence's worst H is 24.8 mm, and the debrief names B31 with its 2 FIX points.
- **Medium, from B31 (QU06, QU07).** R1 is a `ds_winged_mutant` and F1 a `ds_mutant_ant`, and neither can fly (`canFly` false).
  - **Patrols.** Over 20 s after the setup, R1 walked about 80 m between heights of 17.8 and 20.7 m (the terraces and the rim), and F1 about 110 m below 8 m (the pit floor).
  - **R1's chase.** The Surveyor stands in front of R1: it rattles on sighting (cue `RATTLE`, no wind-up), then again in its wind-up. The blow is dodged at under 2 m (1.7 to 1.8 m in local runs), with health unchanged (100/100). Back in the refuge the chase ends (`lost`, then `retreat`).
  - **F1's chase.** F1 gives chase with no cue and is lost in the refuge the same way.
  - **Refuge.** No creature ever stood in the refuge or on ground brighter than its tolerance; the nearest came within 47 m.
- **The campaign through mission 3.** The campaign probe's `--load` run goes on past the choice:
  - **The quarry.** From B32: the setup, the four marks and the report (100 %, planning unchosen B31, 4 GOOD).
  - **Home a third time.** Once its debrief is closed, the Surveyor is taken down to the basement: visit 3, three missions delivered, the journal at the commission, B32 kept in the campaign record.
  - **No commission yet.** The stairs then refuse with `basement.none` (`NOT_BUILT`).
- **A probe timing fix.** The probe closes each `Interface` window after a hold. Its timer was left set by the choice window, which closes by itself, so the next debrief was closed in the frame it opened, before the engine ever showed it, and the Surveyor stayed in the quarry. The timer is now cleared whenever no `Interface` window is open.
  - **Why it closed unseen.** `I.UI.getMode()` reads the Lua mode stack at once, but the engine applies a mode change later (`_setUiModeStack` queues an action). A removal queued in the same frame cancels the push.
  - **Reading the refusal.** The refusal line shows for three seconds (`HUD.MESSAGE_SECONDS`), so the probe now reads it within that.
- **CI.** A `quarry` job runs B31 on Easy in English, B32 on Easy in pt-BR and B31 on Medium in English. The probe job's limit rises to 35 minutes for the longer campaign run.
- **Unchanged.** The full probe, the routes, mission 1's runs and the new-game campaign run are unchanged.

## C2.7a The reed flats (16 December 2026)

Mission 4's ground ([the reed flats](reed-flats.md#ground-and-engine-placement)) is generated by `tools/gen_flats.py` and written into `content/datum.omwaddon` after the quarry. It occupies exterior cells x 40 to 45, y −2 to 3, in the region `reed_flats` (always foggy), with B41 at `E.FLATS_ORIGIN` (348160, 4096, 84).

- **Water.** Unlike the other missions' origins, 2048 units above the water plane, B41 stands only 84 units (1.2 m) above it. The flats' open water is the engine's own water plane, showing wherever the ground dips under it: 17% of the mapped ground. No mark, clue, pad, road, causeway or patrol leg is under water (the generator reports the deepest walked water, 0.00 m), and the valley test checks every anchor stays above the plane.
- **Generator.** All 52 anchors are on their pads: worst 0.057 m at spawnNode4, against the 0.1 m tolerance. The heights range from −2.5 to 6.6 m.
  - The ground is a smooth surface through the anchors' heights. Pools sink up to 1.9 m into it, and the willow ditch 1.1 m, but only away from the walked ground. Past the map bounds it rises into low banks.
  - The steepest walk is 16°, on the causeway, where it steps up 0.5 m to B42's pad.
  - There are 843 placed objects:
    - the three base benchmarks and the five marks;
    - the three clue activators: the drain's culvert (K41), the duster wreck (K42), and the tally board (K43) on the fishing hut's front wall, facing the refuge;
    - the 24 refuge stakes, the fishing hut and the pump house by B42;
    - the two reed beds BR41 and BR42 on the causeway (the valley's `ds_brush_patch`, which `field.lua` finds and cuts as it does BR01);
    - 421 reed tufts in the shallows;
    - willows along both banks of the ditch and on the banks, and dead trees.
  - Five new meshes (`ds_fishing_hut`, `ds_willow`, `ds_reeds`, `ds_culvert`, `ds_duster_wreck`) are built in the generator from the existing prop and flora materials.
- **Engine.** `DATUM_TERRAIN_FLATS ok=true anchors=52 worst=0.057 m at checkpointSpawn`, beside the unchanged valley (`anchors=73 worst=0.090 m at T06`), home field (`anchors=20 worst=0.000 m`) and quarry (`anchors=47 worst=0.057 m at K31`) checks.
- **Views.** After the quarry's views, the probe captures four views of the flats, all in the region's foggy weather ([contact sheet](evidence/c2/flats-views.jpg)):
  - the levee road in, with water beside it;
  - the sandbank and its refuge, the fishing hut at the edge;
  - along the causeway, past the open water, with the willows in the mist;
  - the duster wreck nose-down in the reeds.

  The HUD is still Relay Valley's mission, as in C2.3a. In the fog the willows read as dark cones, which is left for the art pass. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Mission 4 is still listed with `built = false`, so the basement does not hand it over. Loading it, the map window and RF01 to RF08 are C2.7b's.

## C2.7b Into the reed flats (16 December 2026)

Mission 4 joins the campaign: the basement hands over the reed flats after the quarry (`built` removed from `Campaign.MISSIONS`). It is played through in the engine from each of its three marks and with its creatures, and the campaign runs from the basement through the quarry and the flats and home again ([the reed flats](reed-flats.md#walkthrough-and-feature-acceptance); [captures](evidence/c2/flats-runs.jpg): BR41 held at its edge from B43, B43's setup in the open, W1's chase on Medium, B43's debrief).

- **One probe for both missions.** `scripts/quarry.lua` is now mission-generic. `scripts/quarry_config.lua` names the mission, and from it come the fixture, the hour (13:00 or 10:30), the spawn's cell, the mark not chosen (`BC.unchosen`), the fence line, the report's title and the ground each medium creature keeps to.
  - `omw_probe.sh --flats B41|B42|B43 [--level medium]` runs it on the flats and requires `DATUM_Q4 done ok=true`; `--quarry` is unchanged (`DATUM_Q3`).
  - Every chosen mark is now in the global helper's campaign record, not only the quarry's.
- **Easy, from each mark (RF03, RF04, RF05, RF06, RF08).** The spawn is in cell (42, −1) at 10:30. Each grade is within 0.5 mm of `baseChoiceCases`:

  | From | Setup | M01 | M02 | M03 | M04 | M05 | Fence worst H | Debrief's mark not chosen |
  | --- | --- | --- | --- | --- | --- | --- | --- | --- |
  | B41 (pt-BR) | refuge | GOOD 14.3 | USABLE 27.0 | USABLE 33.8 | USABLE 36.4 | GOOD 22.1 | 36.4 mm | B43, 4 FIX |
  | B42 | open | GOOD 16.0 | GOOD 24.1 | USABLE 30.5 | USABLE 33.0 | GOOD 19.6 | 33.0 mm | B43, 4 FIX |
  | B43 | open | GOOD 23.7 | USABLE 29.6 | GOOD 24.8 | GOOD 24.7 | GOOD 16.6 | 29.6 mm | B42, 3 FIX |

  - K41 to K43 activated: each is added to the journal, and the report reads clues 3/3. The fence line reads M02–M03–M04, 176.9 m, and the debrief is titled `report.flats.title`.
  - **The reed beds (RF05).** From 6 m before each bed, along the causeway, the probe walks for 4.5 s with the engine's movement controls set aside. The tangle holds it at its edge (BR41 after 3.1 m, BR42 after 3.0 m, against an edge 3 m in). `DatumCutBrush`, as the facão's swing sends it, then clears the bed, and the same walk goes through (7.2 m).
- **Medium, from B41 (RF07).** W1 is a `ds_winged_mutant` and A1 a `ds_mutant_ant`, and neither can fly.
  - **Patrols.** Over 20 s after the setup, W1 walked about 84 m and A1 about 100 m, both between 0.07 and 0.71 m, never in the water (1.2 m below B41).
  - **W1's chase.** W1 rattles on sighting and again in its wind-up. The blow is dodged at 1.81 m, with health unchanged (100/100). Back in the refuge the chase ends.
  - **A1's chase.** A1 gives chase with no cue and is lost the same way.
  - **Refuge.** No creature stood in the refuge or on ground brighter than its tolerance.
- **The campaign through mission 4 (RF01, RF02).** The campaign probe's `--load` run goes on past the quarry:
  - **The choice.** The register's window shows three rows, B41 (2 of 5 FIX, 36.4 mm), B42 (3, 33.0) and B43 (4, 29.6); key 3 picks B43.
  - **The flats.** The stairs start them from B43 at its spawn at 10:30, mission index 4. Then the setup, the five marks and the report (100 %, planning unchosen B42, 4 GOOD).
  - **Home a fourth time.** Visit 4, four missions delivered, B32 and B43 kept in the campaign record. The stairs then refuse with `basement.none`.
  - The run takes about 5.5 minutes, so its limit rises from 420 to 600 s.
- **RF09** is the domain's (`tests/flats_spec.lua`), with a new test that the briefing names the three marks in both languages (RF01).
- **CI.** The `quarry` job adds the flats from B41 on Easy in pt-BR, B42 and B43 on Easy in English, and B41 on Medium in English.
- **Unchanged.** The quarry's runs (B31 on Easy and Medium, run again locally), the full probe and the new-game campaign run.
- **Left for later.** From the probe's viewpoints the reed beds read as thin sticks rather than a dense tangle, and the willows as dark cones; both are for the art pass.

## C3.3a The watchpost (17 December 2026)

Mission 5's ground ([the silent watchpost](watchpost.md#ground-and-engine-placement)) is generated by `tools/gen_watchpost.py` (seed 5101) and written into `content/datum.omwaddon` after the reed flats. It occupies exterior cells x 50 to 55, y −2 to 3, in the region `watchpost_ridge` (always overcast), with B51 at `E.WATCHPOST_ORIGIN` (430080, 4096, 2048).

- **Ground.** An analytic ridge carries the anchors' surface:
  - the crest runs from the ridge's west end by W02 (5.5 m) past W03 (9.2 m) round to its east end by W04;
  - it falls on a bell curve to the pasture on B51's side and to an upland at 5 m beyond, where the hut and the crew lie;
  - each anchor's difference from the ridge is spread by inverse-distance weights that fade out 30 m away, so every anchor's height is met without the bullseyes a plain inverse-distance surface leaves.

  The heights range from −0.1 to 16.3 m with the hills past the map bounds. The steepest walk is 17°, on W51's leg along the ridge. The generator also checks that the ground hides the hut's roof from a standing eye at B51, and fails the build if not.
- **Generator.** All 47 anchors are on their pads: worst 0.057 m at W01, against the 0.1 m tolerance. The anchors include the five bodies, the hut and the terminal (`V.anchors` lists a definition's story). There are 797 placed objects:
  - B51's benchmark and the five marks;
  - the hut, its door facing the last body, with the terminal inside;
  - the five crew activators `ds_wp_crew_D1` to `D5`, heads toward the hut;
  - the 24 refuge stakes;
  - 67 shrubs in the crest's SCRUB cover, and a few shrubs, rocks and dead trees on the pasture;
  - conifers and dead trees on the hills.

  Three new meshes (`ds_watchpost_hut`, `ds_wp_body`, `ds_wp_terminal`) are built from the existing prop and flora materials. The map backdrop `map_watchpost.png` adds 1 m contours, so the ridge reads on the map.
- **Engine.** `DATUM_TERRAIN_WATCHPOST ok=true anchors=47 worst=0.057 m at W01`, beside the unchanged valley, home field, quarry and flats checks.
- **Views.** After the flats' views, the probe captures four views of the watchpost ([contact sheet](evidence/c3/watchpost-views.jpg)):
  - the cart track in;
  - the sunlit clearing toward the crest;
  - along the ridge from W02;
  - the crew below the hut.

  The HUD is still Relay Valley's mission. Under the overcast sky the bodies read as small dark shapes and the scrub barely shows at a distance; both are left for the art pass. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Mission 5 is still listed with `built = false`. Kauê's frame is C3.3b's; loading the mission, its story in the engine and WP01 to WP07 are C3.4's.

## C3.3b Kauê's frame and the video (17 December 2026)

The flash drive's video ([the silent watchpost](watchpost.md#the-video)) was at first ([C3.5](#c35-the-flash-drives-clip-24-december-2026) has replaced them) four still frames, 480 × 270, shown by the terminal's window with the string table's subtitles over them (C3.4). They are generated by `tools/gen_video.py` (seed 5141) into `content/textures/datum/video_V1.png` to `video_V4.png` ([contact sheet](evidence/c3/video-frames.jpg)):

- **V1:** the burned settlement beyond a barbed-wire fence: walls without roofs, their tops broken, three columns of smoke; tilted as if held by hand.
- **V2:** five bodies under sheets in a row, one of them small, a child's red shoe in the mud, and three figures walking away with white armbands. Aftermath only.
- **V3:** a dark title card, two lines smeared past reading. It holds no letters, so no language needs its own frame.
- **V4:** Kauê, close to the camera, cropped from the capture of his bust.

Every frame gets the same grade: washed colour toward green-grey, contrast, grain, scan lines and a dark edge.

- **Kauê's bust.** `tools/gen_kaue.py` builds a static bust on the generic head's proportions, with Kauê's own features:
  - weathered brown skin, short black hair grey at the temples, heavy lids and low brows;
  - a broad nose and jaw, a short beard with a moustache;
  - a rust scarf over a patched work jacket.

  It writes the bust, its textures and a test addon to a scratch directory; nothing of it ships.
- **The capture.** `tools/omw_probe.sh --kaue DIR` spawns the bust 2.5 m ahead of the Surveyor in Relay Valley, holds a static camera 0.5 m from its face and captures it straight on (`kaue-frame.png`) and from one side (`kaue-side.png`). It exits 0 only with both captures. The straight-on capture is kept unmodified as `assets/kaue-frame.png`. `gen_video.py` crops it clear of the HUD's corners and fails if it is not the probe's 1280 × 720.
- **Checks.** `python3 tools/gen_video.py --check` regenerates the four frames and compares their pixels with the committed ones. It runs in the domain workflow. The four textures have ledger rows, pending the video window (C3.4).
- **Not yet.** The terminal, the video window and its subtitles are C3.4's.

## C3.4a The story in the engine (17 December 2026)

Mission 5 is built ([the silent watchpost](watchpost.md#story-stages-and-checkpoints)). The basement hands it over after the reed flats' report, from its one mark B51, with no choice to make.

- **The props.** E on a crew member's body, or on the terminal in the hut, is the engine's own activation: `scripts/datum/mission.lua` finds the story prop by its position, as it finds a clue's, and sends `FIND_BODY` with the body's id or `PLAY_DRIVE`. The HUD lines are the domain's (`domain/hud.lua`). A story line no longer replaces the story line on screen: the last body's line is read before the drive's.
- **The video window** (`scripts/datum/video.lua`, player). `VIDEO_STARTED` opens it in the engine's Interface mode with none of its own windows, so the game pauses. It shows each frame (`textures/datum/video_<id>.png`, C3.3b) at 960 × 540 over a dark screen, with its subtitle beneath in the language of the moment. Each frame stays for 2.5 s plus 0.055 s a character of its subtitle, at least 4 s: about 28 s in all in English. Esc does nothing until the last frame has ended. Then the window shows `story.watchpost.video.close`, and Space or Esc closes it and sends `DatumVideoEnded`, which the mission script turns into `VIDEO_ENDED`. A load while it plays leaves nothing of it, and the domain cuts it short (`VIDEO_INTERRUPTED`).
- **The journal.** The mission script sends the story's watched state with the clues (`DatumJournal`), and the journal passes it on (`domain/journal.lua` `opts.story`): “The flash drive” is listed once the video has ended.
- **The probe.** `tools/omw_probe.sh --watchpost B51` (`specs/probe/scripts/watchpost.lua`, `DATUM_WP`) starts the mission on Easy after a new game ([contact sheet](evidence/c3/watchpost-run.jpg)). It checks:
  - the spawn, the hour and no creatures; the base set up on B51;
  - W01 and W02, then WEST_FENCE made once both are accepted;
  - a knockout (the lethal hurt the player script sends) restores at the clearing with the two points;
  - W03 to W05, and the report refused with `STORY_UNFINISHED`;
  - the crew sighted (from W03 on the crest, within 15 m of D1);
  - the terminal with nothing to play (`NO_DRIVE`);
  - the five bodies found in order, each with its own HUD line; the drive's line after D5's, and DRIVE made;
  - the four frames in order with their subtitles, Esc refused while they play, the window closed after the last;
  - the journal's lore entry; a knockout after DRIVE keeping the five points, the drive and the video;
  - the report: W03 USABLE and the others GOOD, the fence 166.53 m with its worst H 33.2 mm, and the Surveyor's own last line in the debrief.

  It runs in CI from B51 in English and in Portuguese, in the quarry job's matrix. Both runs pass here (EXIT 0).
- **The campaign.** The campaign probe's load run goes on after the reed flats:
  - WP01: the register hands over the watchpost, and the stairs start it from B51 at its spawn at 16:30, mission 5 of the record;
  - it is surveyed on Easy, its bodies found and its video played to its end;
  - WP07: the report is filed and its debrief closed, taking the Surveyor home on the fifth visit with “The flash drive” in the journal;
  - the register then holds no commission.

  The load run now takes about 7 min 45 s here; its limit in CI is 900 s, and the probe job's is 45 min.
- **Captures.** The bodies are small, dark shapes in the grass, and the hut is dark inside. Both are left for the art pass.
- **Not yet (C3.4b).** WP06: A51 and W51 on Medium, kept off the bodies.

## C3.4b The watchpost's creatures (18 December 2026)

WP06 ([the silent watchpost](watchpost.md#perils)). `tools/omw_probe.sh --watchpost B51 --level medium` runs the quarry probe (`specs/probe/scripts/quarry.lua`, `DATUM_Q5`) for mission 5. Its one mark is its base, so no unchosen mark is compared. The run checks:

- the spawn at 16:30, and the two Medium creatures out: A51 an ant of `ds_mutant_ant` and W51 a crooked-winged mutant of `ds_winged_mutant`, neither able to fly;
- the base set up in the refuge on B51;
- their patrols for 20 s: W51 on the ridge's near side (5.0 to 7.5 m), A51 on the western upland (1.3 to 2.7 m), each over 100 m walked;
- W51 lured: its rattle on sighting and in its wind-up, the blow dodged at 1.8 m with no damage, and the chase ended in the refuge;
- A51 likewise, with no cue;
- never on ground brighter than their tolerance (4910 samples), never nearer than 61 m to the refuge's centre;
- never within the story's clearance of a body: 38.4 m at the nearest, against `story.creatureClearM` 25 m.

EXIT 0 here. It runs in CI from B51 in English, in the quarry job's matrix.

## C4.3a The far orchard (18 December 2026)

Mission 6's ground ([the far orchard](orchard.md#ground-and-engine-placement)) is generated by `tools/gen_orchard.py` (seed 6101) and written into `content/datum.omwaddon` after the watchpost. It occupies exterior cells x 60 to 65, y −2 to 3, in the region `far_orchard` (cloudy), with B61 at `E.ORCHARD_ORIGIN` (512000, 4096, 2048).

- **Ground.** The surface is analytic, and every anchor's height is met on it:
  - a plain rises 3.2 m from the gate to the orchard;
  - the outsiders' ground rises another 1.5 m beyond the stream;
  - the stream bed is 1.1 m deep, running past the orchard's east edge to the culvert under the south lane.

  Each anchor's difference from that surface is spread by inverse-distance weights that fade out, as at the watchpost. Anchors that are not survey marks (trap sites, patrol nodes, spawn and retreat nodes, the south lane) were moved onto the plain in the definition, so the ground shows no pits or knolls round them. The south lane climbs to 4.3 m over the culvert, and S63's shelter sits in the culvert's mouth at 2 m.

  The heights range from −0.2 to 16.4 m, with the hills past the map bounds. The steepest walk is 10°, on W62's leg. The build fails if a truth site lies inside the outsiders' fence.
- **Generator.** All 53 anchors are on their pads: worst 0.057 m, against the 0.1 m tolerance. The anchors include the three truth sites and the south lane (`V.anchors` lists a definition's truths). Placed objects:
  - the two candidate benchmarks (B61 by the gate, B62 by the windmill) and the five marks;
  - the gate, the windmill and the stakes;
  - 286 fruit trees in rows across the ORCHARD_EDGE cover;
  - the hives at K61 and the notice board at K62;
  - the outsiders' fence in 3 m bays, flattened within 15 m of S61;
  - three shacks and a wall of names at S62;
  - the shelter at S63;
  - reeds and rocks on the stream's banks, and scatter.

  Nine new meshes (`ds_fruit_tree`, `ds_windmill`, `ds_or_gate`, `ds_or_fence`, `ds_or_fence_down`, `ds_or_shack`, `ds_or_shelter`, `ds_or_names`, `ds_or_hives`) are built from the existing prop and flora materials. The map backdrop is `map_orchard.png`.
- **Engine.** `DATUM_TERRAIN_ORCHARD ok=true anchors=53 worst=0.057 m at S63`, beside the unchanged valley, home field, quarry, flats and watchpost checks.
- **Views.** After the watchpost's views, the probe captures four views of the orchard ([contact sheet](evidence/c4/orchard-views.jpg)):
  - the track in from the gate;
  - the fruit trees' rows;
  - the outsiders' fence from G03, toward S61;
  - the shelter from G04.

  The HUD is still Relay Valley's mission. Under the cloudy sky the fence's posts read only at close range, and the houses past it are lost in the haze; both are left for the art pass. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Mission 6 is still listed with `built = false`. Loading the mission, the truth sites in the engine (the HUD lines and the journal) and the probes OR01 to OR09 are C4.3b's.

## C4.3b Into the orchard (18 December 2026)

Mission 6 is built: after the watchpost's debrief the basement hands over [the far orchard](orchard.md). Its truths now reach the engine:
- the HUD shows each `TRUTH_SEEN` as a story line (`story.truth.S6n.seen`), queued behind any line on screen;
- the mission script sends the sites seen to the journal with the clues, again after a load;
- the journal lists them, in definition order, under their own heading, "What I saw" / "O que vi" (`journal.truths`).

- **The orchard's probe.** `tools/omw_probe.sh --orchard B61|B62 [--level medium]` is the quarry probe's (`DATUM_Q6`). Its checks:
  - on Easy, the survey from either mark, with its grades (OR03, OR04);
  - the fence's worst H: 30.5 mm from B61, 29.5 mm from B62;
  - the unchosen mark in the debrief (OR05), and both clues (OR08);
  - the truths (OR06): at the fence's corners each site is seen exactly once, its line shows on the HUD and its entry is in the journal, and the debrief adds `report.orchard.truth`.

  From B61 in English and from B62 in Portuguese: `DATUM_Q6 check truths ok=true S61:1/true/true,S62:1/true/true,S63:1/true/true`, and EXIT 0 on both ([contact sheet](evidence/c4/orchard-runs.jpg)).
- **Creatures (OR07).** On Medium from B61:
  - W61 walks 109 m of the east rows, at 2.0 to 3.2 m;
  - A61 walks the far bank, at 3.4 to 4.2 m;
  - W61 rattles on sighting and in its wind-up, and the blow is dodged at full health;
  - W61 is lost in the refuge; A61, with no cue, is lost out of its sight;
  - neither ever stands in the refuge or in light (nearest 98.8 m).

  EXIT 0.
- **An engine limit.** The engine moves actors only within the 3 × 3 cells around the player's. B61 sits mid-cell, so from the gate the far bank's A61 stops at the edge of the next cell east; it walks on once the Surveyor is a cell nearer, as anywhere in the east rows.
  - The probe therefore watches the patrols from 62 m east of the gate, a cell on, 38 m from W61's walk and beyond its sight.
  - A61, lured on the far bank, is lost from there too, out of its sight, rather than in the refuge, a cell beyond it.

  Relay Valley, the quarry, the flats and the watchpost fit inside one player's grid and need neither.
- **The campaign (OR01, OR02, OR09).** The campaign probe's load run goes on after the watchpost:
  - the register's window compares B61 and B62 (30.5 and 29.5 mm), and B62 is chosen;
  - the stairs start the orchard at its spawn in cell (62, −1) at 09:00;
  - it is surveyed on Easy, with all three truth sites seen, and its report filed with the unchosen B61;
  - closing the debrief takes the Surveyor home, the sixth visit, with "The outsiders" in the journal beside "The flash drive";
  - the register then holds no new commission.

  `DATUM_CP done ok=true load=true` in about 9.5 minutes against the 900 s limit, with `check orchard-truths ok=true seen=3` and `check no-commission ok=true stage=BASEMENT index=6`; EXIT 0.
- **CI.** Three orchard rows in the quarry job: B61 on Easy (en), B62 on Easy (pt_BR) and B61 on Medium (en).
- **Not yet.** A restore and a load keeping the truths are the domain's tests (C4.2), not played in the engine. The map window for mission 6 stays pending, as for missions 4 and 5. Missions 7 and 8 are next.

## C4.5a The monitor station (18 December 2026)

Mission 7's ground ([the monitor station](station.md#ground-and-engine-placement)) is generated by `tools/gen_station.py` (seed 7103) and written into `content/datum.omwaddon` after the orchard. It occupies exterior cells x 70 to 75, y −2 to 3, in the region `monitor_station` (clear), with B71 at `E.STATION_ORIGIN` (593920, 4096, 2048).

- **Ground.** The surface is analytic, and every anchor's height is met on it: the hill rises 14 m from the gate (east 20 m) to the crest (east 150 m), then runs level. Each anchor's difference from it is spread by inverse-distance weights that fade out, as at the orchard.
  - The marks, the clues, the records and the spawns stand on level pads.
  - The creatures' nodes, the trap sites and the tracks' vertices tilt with the hill. On level pads the hill climbed a step at each pad's edge, and W71's leg reached 20°; tilted, the steepest walk is 11°, on the hill track.

  The heights range from −0.3 to 25.7 m, with the hills past the map bounds. The build fails if a record stands off the crest (below 11 m, or under the windbreak).
- **Generator.** All 51 anchors are on their pads: worst 0.055 m, against the 0.1 m tolerance. The anchors include the three records and the hill track (`V.anchors` lists a definition's `trackM`). Placed objects:
  - the two candidate benchmarks (B71 at the gate, B72 on the crest) and the five marks;
  - the lower gate (the orchard's gate mesh) and the stakes;
  - 323 solar panels in rows across the panel field, the track left clear through them;
  - 126 cypresses in the WINDBREAK cover;
  - the tank at K71 and the work order at K72;
  - the mast, with the air logger's cabinet at S71;
  - the field lab, its window facing S72;
  - the light cages and their board by S73;
  - the station's pillar beside B72, 1.6 m east and 1.2 m north of the mark, so the receiver's tripod stands clear of it;
  - shrubs, rocks and the hills' conifers.

  Eight new meshes (`ds_st_panel`, `ds_cypress`, `ds_st_mast`, `ds_st_cabinet`, `ds_st_lab`, `ds_st_cages`, `ds_st_pillar`, `ds_st_tank`) are built from the existing prop and flora materials. The map backdrop is `map_station.png`.
- **Engine.** `DATUM_TERRAIN_STATION ok=true anchors=51 worst=0.055 m at H03`, beside the unchanged valley, home field, quarry, flats, watchpost and orchard checks.
- **Views.** After the orchard's views, the probe captures four views of the station, all under `current=clear` ([contact sheet](evidence/c4/station-views.jpg)):
  - the track in to the lower gate;
  - the panel field from the gate, toward H03;
  - the crest from H03, under the cypresses, toward the mast;
  - the lab from S72.

  The HUD is still Relay Valley's mission. The clear weather keeps the engine's own daylight palette, as the home field's does, and the land fog still greys the far crest; the mast's lattice reads only against the sky. The lab's walls were first rust and read as orange blotches, so they are painted dark. Both are left for the art pass. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Mission 7 is still listed with `built = false`. Loading the mission, the records in the engine and the probes MS01 to MS09 are C4.5b's.

## C4.5b Up to the station (18 December 2026)

Mission 7 is built: after the orchard's debrief the basement hands over [the monitor station](station.md). Its records reach the engine as the orchard's truth sites do (C4.3b), with nothing new in the scripts.

- **The station's probe.** `tools/omw_probe.sh --station B71|B72 [--level medium]` is the quarry probe's (`DATUM_Q7`). Its checks:
  - on Easy, the survey from either mark, with its grades (MS03, MS04): from B71 H01 and H05 GOOD, the corners USABLE; from B72 H01, H03 and H05 GOOD;
  - the fence's worst H: 31.1 mm from B71 (`worstH=31.084`), 27.9 mm from B72 (`worstH=27.923`);
  - the setup in the refuge from B71 (`setup-protected`) and in the open from B72 (`setup-exposed`);
  - the unchosen mark in the debrief (MS05), and both clues (MS08);
  - the records (MS06): at the fence's corners each is seen exactly once, its line shows on the HUD and its entry is in the journal, and the debrief adds `report.station.truth`.

  From B71 in English and from B72 in Portuguese: `DATUM_Q7 check truths ok=true S71:1/true/true,S72:1/true/true,S73:1/true/true`, and EXIT 0 on both ([contact sheet](evidence/c4/station-runs.jpg)).
- **Creatures (MS07).** On Medium from B71, watched from the gate itself:
  - W71 walks 104 m below the windbreak, at 7.1 to 7.7 m;
  - A71 walks 93 m of the crest, at 14.0 to 14.7 m;
  - W71 rattles on sighting and in its wind-up, and the blow is dodged at full health;
  - both are lost in the refuge, A71 with no cue;
  - neither ever stands in the refuge or in light (nearest 88.5 m).

  EXIT 0. Every patrol node lies within a cell of the refuge's (C4.4), so unlike the orchard's A61 both walk while the Surveyor stands at the gate, and the probe needs no watch point.
- **The campaign (MS01, MS02, MS09).** The campaign probe's load run goes on after the orchard:
  - the register's window compares B71 and B72 (31.1 and 27.9 mm), and B72 is chosen;
  - the stairs start the station at its spawn at 14:00;
  - it is surveyed on Easy from the pillar, with all three records seen, and its report filed with the unchosen B71;
  - closing the debrief takes the Surveyor home, the seventh visit, with "The station's records" in the journal beside "The outsiders";
  - the register then holds no new commission.

  `DATUM_CP done ok=true load=true` in 675 s here, with `check station-truths ok=true seen=3`, `check home-7 ok=true visits=7 delivered=7` and `check no-commission ok=true stage=BASEMENT index=7`; EXIT 0. The load run took 569 s in CI through the orchard; with the station it nears the old 900 s limit, which is raised to 1200 s.
- **CI.** Three station rows in the quarry job: B71 on Easy (en), B72 on Easy (pt_BR) and B71 on Medium (en).
- **Not yet.** The map window for mission 7 stays pending, as for missions 4 to 6. Mission 8 is next.

## C4.7a The old boundary (18 December 2026)

Mission 8's ground ([the old boundary](boundary.md#ground-and-engine-placement)) is generated by `tools/gen_boundary.py` (seed 8103) and written into `content/datum.omwaddon` after the station. It occupies exterior cells x 80 to 85, y −2 to 3, in the region `old_boundary` (overcast), with B81 at `E.BOUNDARY_ORIGIN` (675840, 4096, 2048).

- **Ground.** The surface is analytic, as at the station: the ground rises 4 m from the crossroads (east 40 m) to the field past the wall (east 140 m), then runs level, and each anchor's difference from it fades out by inverse-distance weights. The marks, the clues, the sites and the spawns stand on level pads; the creatures' nodes, the trap sites and the lane's vertices tilt with the rise. The steepest walk is 8°, on the lane. The heights range from −0.2 to 15.4 m, with the hills past the map bounds. The build fails if a site stands on the crossroads' side of the wall or under the hedgerow.
- **Generator.** All 51 anchors are on their pads: worst 0.057 m, against the 0.1 m tolerance (the lane's vertices are anchors, as `V.anchors` lists `laneM`). Placed objects:
  - the two candidate benchmarks (B81 at the crossroads, B82 past the wall) and the five marks, with the stakes;
  - 65 bays of the dry-stone wall, 1.8 m east of the fence's line, with gaps for the lane by J03 and the south path by J04;
  - 96 hedge bushes over the wall and in the HEDGEROW cover;
  - the shrine at K81 and the notice at K82;
  - the ditch north of S81, the old line's stones tipped into it, and 23 holes along the old line;
  - four houses (the outsiders' house mesh) facing the capped well by S82;
  - the patrol post, its doorway facing S83;
  - the boundary stone beside B82, 1.2 m west and 1.2 m north of the mark, clear of the tripod and of A81's walk;
  - shrubs, rocks and the hills' trees.

  Eight new meshes (`ds_bd_wall`, `ds_bd_hedge`, `ds_bd_ditch`, `ds_bd_well`, `ds_bd_post`, `ds_bd_hole`, `ds_bd_stone`, `ds_bd_shrine`) are built from the existing prop and flora materials. The map backdrop is `map_boundary.png`.
- **Engine.** `DATUM_TERRAIN_BOUNDARY ok=true anchors=51 worst=0.057 m at S82`, beside the unchanged checks of the other grounds.
- **Views.** After the station's views, the probe captures four views of the boundary, all under `current=overcast` ([contact sheet](evidence/c4/boundary-views.jpg)):
  - the path in to the crossroads;
  - the lane from the crossroads toward J03, the shrine beside it;
  - the wall from J03 toward the hamlet, the ditch's stones past it;
  - the post from S83.

  The HUD is still Relay Valley's mission. The hedge bushes read as dark mounds rather than foliage, and the noon fog hides the hamlet from J03; both are left for the art pass. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Mission 8 is still listed with `built = false`. Loading the mission, the contradictions in the engine and the probes BD01 to BD09 are C4.7b's.

## C4.7b Along the wall (18 December 2026)

Mission 8 is built: after the station's debrief the basement hands over [the old boundary](boundary.md). Its contradictions reach the engine as the station's records do (C4.5b), with nothing new in the scripts.

- **The boundary's probe.** `tools/omw_probe.sh --boundary B81|B82 [--level medium]` is the quarry probe's (`DATUM_Q8`). Its checks:
  - on Easy, the survey from either mark, with its grades (BD03, BD04): from B81 J01 and J05 GOOD, the corners USABLE; from B82 J01, J03 and J05 GOOD;
  - the fence's worst H: 30.1 mm from B81 (`worstH=30.074`), 28.8 mm from B82 (`worstH=28.807`);
  - the setup in the refuge from B81 (`setup-protected`) and in the open from B82 (`setup-exposed`);
  - the unchosen mark in the debrief (BD05), and both clues (BD08);
  - the contradictions (BD06): at the fence's corners each is seen exactly once, its line shows on the HUD and its entry is in the journal, and the debrief adds `report.boundary.truth`.

  From B81 in English and from B82 in Portuguese: `DATUM_Q8 check truths ok=true S81:1/true/true,S82:1/true/true,S83:1/true/true`, and EXIT 0 on both ([contact sheet](evidence/c4/boundary-runs.jpg)).
- **Creatures (BD07).** On Medium from B81, watched from the crossroads:
  - W81 walks 110 m along the wall, at 1.0 to 2.0 m;
  - A81 walks 88 m of the old line, at 4.0 to 4.7 m;
  - W81 rattles on sighting and in its wind-up, and the blow is dodged at full health;
  - both are lost in the refuge, A81 with no cue;
  - neither ever stands in the refuge or in light (nearest 72.7 m).

  The first run failed only `ground-A81`: its bound for the field past the wall was set below 4.6 m, and A81 reached 4.71 m over the grass's relief. The bound is now under 5.5 m, still short of the hills past the map bounds; the rerun gave EXIT 0.
- **The campaign (BD01, BD02, BD09).** The campaign probe's load run goes on after the station:
  - the register's window compares B81 and B82 (30.1 and 28.8 mm), and B82 is chosen;
  - the stairs start the boundary at its spawn at 12:00;
  - it is surveyed on Easy from the boundary stone, with all three contradictions seen, and its report filed with the unchosen B81;
  - closing the debrief takes the Surveyor home, the eighth visit, with "The old lines" in the journal beside "The station's records";
  - the register then holds no new commission.

  The first load run failed `boundary-truths` (`seen=2`), though the journal held all three. In an interior `V.enuOf` places the Surveyor at the base mark, and B82 stands 22.7 m from S81, inside the 30 m sight radius. So S81 was sighted, its HUD line shown, the moment the mission started, while the Surveyor was still in the basement and before the probe counted. No earlier mission has a candidate within sight of a site. `M.update` now sights nothing while the player is indoors (`input.indoors`, set by `scripts/datum/mission.lua`), for the truth sites and the story's alike, and a domain test covers it (`tests/boundary_spec.lua`).

  With the fix, `DATUM_CP done ok=true load=true` in 782 s here, with `check boundary-truths ok=true seen=3`, `check home-8 ok=true visits=8 delivered=8` and `check no-commission ok=true stage=BASEMENT index=8`; EXIT 0. The 1200 s limit still holds.
- **CI.** Three boundary rows in the quarry job: B81 on Easy (en), B82 on Easy (pt_BR) and B81 on Medium (en).
- **Not yet.** The map window for mission 8 stays pending, as for missions 4 to 7. Missions 9 and 10 (C5) are next.

## C5.3 The lower quarter (18 December 2026)

Mission 9's ground ([the breach](breach.md#ground-and-engine-placement)) is generated by `tools/gen_breach.py` (seed 9101) and written into `content/datum.omwaddon` after the boundary. It occupies exterior cells x 90 to 95, y −2 to 3, in the region `lower_quarter` (clear), with B91 at `E.BREACH_ORIGIN` (757760, 4096, 2048). The mission's start at 22:00 under a clear sky is in `bootstrap.lua`.

- **Ground.** The surface is analytic, as at the boundary: level by the hall, rising 1 m to the east fence (east 20 to 140 m), then level past it, with each anchor's difference from it fading out by inverse-distance weights. The ravine is cut 3 m deep after the pads, between east 143.5 and 148.5 m. The heights range from −2.1 to 11.3 m, with the hills past the map bounds.
  - The first build cut the ravine from the bridge's own ends (east 142 and 150 m). The vertices, 1.83 m apart, carried the cut back under the west end, and the creatures' way in from the bridge to H91 climbed 39°. With the ravine 1.5 m inside each end, and the bridge, its spawn nodes and its retreat nodes raised from 0.5 m to the quarter's 1 m, the steepest walk is 2°.
  - The build fails if a door stands outside the fence, in the ravine or in the pear row.
- **Generator.** All 29 anchors are on their pads: worst 0.057 m, against the 0.1 m tolerance. The hall moved from 6 m to 16 m north of B91: at 6 m its 9 m depth reached within 1.5 m of the mark, over the tripod. Placed objects:
  - the benchmark and the five marks;
  - the hall north of B91, its doorway facing the yard, and six lamp posts round the yard, each with a Carbolife light;
  - the six houses, each door on its `doorM` and facing the lane, each with a lit window;
  - 84 bays of the Carbolife fence along `layout.fenceEN`, with none in the gap, and 20 glows along its strip;
  - the gap's fallen posts and the chalked post at `rescue.fallenPostM`;
  - the bridge across the ravine, from `rescue.bridgeM`'s far end to the gap;
  - 18 pear trees in the PEAR_ROW cover (the orchard's fruit tree), shrubs, rocks and the hills' trees.

  Seven new meshes (`ds_br_hall`, `ds_br_house`, `ds_br_fence`, `ds_br_fallen`, `ds_br_chalk`, `ds_br_bridge`, `ds_br_lamppost`) are built from the existing prop materials, with three light records (`ds_br_glow`, `ds_br_window`, `ds_br_lamp_light`). The map backdrop is `map_breach.png`.
- **Engine.** `DATUM_TERRAIN_BREACH ok=true anchors=29 worst=0.057 m at H95`, beside the unchanged checks of the other grounds.
- **Views.** After the boundary's views, the probe captures four views of the lower quarter, all under `current=clear` ([contact sheet](evidence/c5/breach-views.jpg)):
  - the path in to the hall and its lamp posts;
  - the lane from the yard east toward the gap, past the houses;
  - the fence and its strip from beside R04, toward the bridge;
  - the quarter from the bridge's west end, over the gap's fallen posts.

  The views run at the probe's own hour, so they show daylight rather than the mission's night, and the HUD is still Relay Valley's mission. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** The gap stands open from the start: closing it until the fence falls, the windows going dark for a lost household, the guards' cart and lamps, the creatures of the breach and the doors in the engine are C5.4's ([C5.4a](#c54a-into-the-breach-18-december-2026)). Mission 9 is still listed with `built = false`.

## C5.4a Into the breach (18 December 2026)

Mission 9's rescue ([the breach](breach.md#ground-and-engine-placement)) runs in the engine on Medium, from the commission's mark to the debrief, in the new breach probe (`tools/omw_probe.sh --breach B91`, `specs/probe/breach.omwscripts`), which CI runs beside the other missions' probes. Mission 9 is still listed with `built = false`: it joins the campaign in [C5.4b](#c54b-mission-9-in-the-campaign-18-december-2026).

- **The creatures of the breach.** Each is a raider (`domain/creature.lua`, mode `raid`), not a patrol:
  - **Release.** `scripts/datum/encounter.lua` places it at the bridge's far end at its release time, facing the bridge, and sends it the door that `Rs.target` gives it whenever that changes.
  - **Raid.** A raider walks at patrol speed towards that door, or towards the Surveyor when it has none. `C.breachWay` routes every goal across the fence: inside the fence, by way of the gap's inner side; past it, by way of the bridge's two ends. The routing is stateless, from the creature's position and its goal, so a reload or a restore needs nothing more.
  - **Pursuit.** Seeing the Surveyor, a raider pursues and attacks as any creature does. Losing them, it searches, then raids again.
  - **Restores and the end.** A restore withdraws the raiders not yet defeated. The rescue's end retires the living: each is dismissed, and removed as soon as the Surveyor cannot see it.
  - **Defeats.** Each defeat is reported to the domain as `BREACH_DOWN`.

  In 3,800 samples of the creatures' positions in the run, none stood in the ravine off the bridge or crossed the fence outside the gap.
- **The doors.** E within the rover's target radius of an unsaved door saves its household (`Rs.doorAt`), before any mark. With a creature within 8 m it is refused (`CREATURE_AT_DOOR`).
- **The props** (`scripts/datum/breach.lua`, global) follow the rescue. They are found in the gap's and the houses' cells, since a disabled object never becomes active again, and are switched only in mission 9:
  - the gap's own four fence bays and their glow stand until the fall;
  - the fallen and chalked posts appear from the fall;
  - the guards' cart and two lamps appear from the end;
  - each house's window light stays lit until its household is lost.

  The probe counts them at each stage:
  - before the fall: fence 5 of 5, fallen 0, guards 0, windows 6;
  - after the fall: fence 0, fallen 2;
  - after two losses: windows 4, and all 6 again after the restore;
  - at the end: guards 5, windows 5.

  Four new records (`ds_br_gap_fence`, `ds_br_gap_glow`, `ds_br_guard_lamp`, `ds_br_guard_light`) reuse C5.3's meshes. One new mesh, `ds_br_cart`, collides nowhere: its only collision box is under the ground, so a creature walks through it rather than being held at the gap.
- **The HUD.** An event line now also waits while story lines are queued, so a batch keeps its order. The rescue's failure (`story.breach.hud.failed`) is shown before the restore it causes, rather than three seconds after it.
- **The probe** (`DATUM_BR`, Medium, 22:00). Its checks, all passing:
  - **The night and the strip.** Mission 9 starts in cell (92, 0) at 22:00 with no creature in the quarter. R01 to R03 are measured from B91.
  - **The fall.** Accepting R03 brings down the fence at the gap, gives the HUD line and makes the BREACH checkpoint. R04 and R05 are refused until the end, and the fallen post is sighted once.
  - **The first creature.** A91 is released at the bridge's far end (149.1, 10.1).
  - **The checkpoints.** A knockout after BREACH and again after HALF restores the hall's yard, with its points, its households and no creature.
  - **Too many lost.** Three households lost by placing creatures at their doors fail the rescue and restore HALF. The failure keeps three saved, none lost and every lamp lit.
  - **Refused at a door.** E is refused at a door with a creature beside it.
  - **Lost by walking.** A household is lost to a creature that walked to it: H92, by A94. Its lamp goes out.
  - **The end.** The live creatures are shot, the remaining households saved, and the rescue ends with five saved and one lost. The guards stand at the gap and A93, released after the shots, is retired.
  - **The gap.** R04 and R05 are GOOD, with the gap 10.00 m; R03 is USABLE and the others GOOD.
  - **The debrief.** It reports five households of six and ends on the Surveyor's own line.

  `DATUM_BR done ok=true level=medium`, EXIT 0 ([contact sheet](evidence/c5/breach-run.jpg)).

## C5.4b Mission 9 in the campaign (18 December 2026)

Mission 9 is built: `built = false` is gone from `Campaign.MISSIONS`, so after the old boundary's debrief the basement hands the breach over, and after the breach no commission is built yet (mission 10 is not listed).

- **The campaign probe** goes on, in its load run, from the eighth visit home ([contact sheet](evidence/c5/breach-campaign.jpg)):
  - **BR01.** The stairs start the breach from B91 at its spawn in cell (92, 0), at 22:00, the campaign's ninth mission. There is no choice of mark: B91 is its one mark.
  - **The rescue on Easy.** R01 to R03 are measured and the fence falls. The six households are saved one after another, nearest the gap first, before Easy's first creature, A91, released 10 s after the fall, reaches a door. The rescue ends with every household saved.
  - **The gap.** R04 and R05 are measured and the report filed.
  - **BR09.** Closing the debrief takes the Surveyor home, the ninth visit, with “The breach” in the journal. The stairs then say that no commission is built.

  `DATUM_CP done ok=true load=true`, in about 15 minutes against its 1200 s limit.
- **The breach's rounds.** The HUD showed six rounds in the breach, the new game's, where the spec gives the Surveyor twelve. Every mission's state starts with its own `pistol.rounds`, and its entry checkpoint keeps them, but the pack kept whatever the last mission had left, and the next update took that count back into the state. Now `scripts/datum/mission.lua` sets the pack to the new mission's rounds when it starts a mission (`DatumField.setRounds`). The breach probe and the campaign probe check for twelve.
- **CI.** The campaign's load run covers mission 9; the breach probe is the `breach` row of the mission matrix (C5.4a).

## C5.7 The divide (18 December 2026)

Mission 10's ground ([the divide](divide.md#ground-and-engine-placement)) is generated by `tools/gen_divide.py` (seed 10101) and written into `content/datum.omwaddon` after the lower quarter. It occupies exterior cells x 100 to 105, y −2 to 3, in the region `the_divide` (clear), with B101 at `E.DIVIDE_ORIGIN` (839680, 4096, 2048). The mission's start at 07:30 under a clear sky is in `bootstrap.lua`.

- **Ground.** A profile across the divide (`PROFILE_EN`), joined by a monotone cubic so that slopes run on through its knots without flats:
  - a broad grass top from the pillar out to the crest's corners, 2.5 m up at D02 and D03, sinking 1.5 m along the crest towards its ends;
  - west, a fall past D01 to the track up from the settlement, with a swell under the cairn that meets D01's height;
  - east, a steeper fall to the valley floor, 14 m below at Kauê's way in.

  Each anchor's difference from it fades out by inverse-distance weights, as at the watchpost. The tracks' vertices are small pads (1 m), so that a track's slope runs through them without a step. The heights range from −15.9 to 11.1 m, with the hills past the map bounds.
  - The first build blended the profile's knots with a smoothstep, which left flats at the knots and steeper ground between them, and gave the tracks' vertices 3 m pads. The track up from the settlement climbed 20° into its middle vertex. With the cubic and the small pads, the steepest walk is 15°, on the way from B101 to D01 where the mark's pad meets the slope.
  - From a standing eye at B101 the ground hides a man's head at Kauê's way in: he walks up into sight.
- **Generator.** All 15 anchors are on their pads: worst 0.057 m, against the 0.1 m tolerance. Placed objects:
  - the benchmark and the three marks;
  - the monitor station's survey pillar (`ds_st_pillar`) beside B101, its mark at its foot, clear of the tripod;
  - the cairn beside D01;
  - the refuge's 24 stakes;
  - thorn shrubs in the THORN_SCRUB cover;
  - rocks half sunk in the grass of the top, dead trees, shrubs and rocks down the valley side, and conifers on the hills.

  One new mesh, `ds_dv_cairn`, is built from the existing prop materials. The map backdrop is `map_divide.png`.
- **Engine.** `DATUM_TERRAIN_DIVIDE ok=true anchors=15 worst=0.063 m at valleyTrackM.1`, beside the unchanged checks of the other grounds.
- **Views.** After the lower quarter's views, the probe captures four views of the divide, all under `current=clear` ([contact sheet](evidence/c5/divide-views.jpg)):
  - the track up from the settlement towards the pillar;
  - the crest from the pillar to its north corner;
  - the valley from below D02, towards Kauê's way in;
  - the pillar from the thorn scrub at D03.

  The views run at the probe's own hour and the HUD is still Relay Valley's mission. The full probe is otherwise unchanged: EXIT 0.
- **Not yet.** Kauê, the jam on the RTK panel, the account window, the last frame and the credits are C5.8's. Mission 10 is still listed with `built = false`.

## C5.8a Kauê's figure (18 December 2026)

Kauê for the final mission ([the divide](divide.md#ground-and-engine-placement)), built by `tools/gen_kaue_figure.py` (seed 10103) from mission 10's definition and written into the addon by `tools/gen_valley.py`, which checks its contract (`gen_kaue_figure.verify`). The duel's script for him and his place in the mission are C5.8b's.

- **The figure.** A man of his own on an 18-bone rig ([model sheet](evidence/c5/kaue-sheet.png)):
  - **Clothes.** A patched work jacket over a shirt, patched trousers and old boots, and a sling across his chest.
  - **Face.** The face and scarf of his frame, from `tools/gen_kaue.py`'s head and neck. Since [C6.2](#c62-kauês-face-in-mission-10-25-december-2026) they are the animated clip's man.
  - **The shield.** A round shield of riveted scrap plate on his left forearm, with a dented rim and a boss. On its back is the box that jams the RTK solution.
  - **Texture and size.** Every material is a cell of one 256-pixel atlas, `kaue_atlas.png`, so the figure was drawn as one material. Each record was about 9,400 triangles (C6.2 gives his head a second material and brings them to about 11,500).
- **Two creatures and a static.** The engine can neither hide one part of a model nor hang an object from a bone through Lua, so his shield's break is a swap.
  - `ds_kaue` carries the shield. `ds_kaue_bare` has only its straps left on the forearm, and its hands open, pleading.
  - The broken shield's two halves are a static, `ds_dv_shield_broken`, laid where it broke.
  - Both creatures walk at the duel's 1.4 m/s. Their engine health (1000) is never brought down: the duel counts his wounds.
- **Groups.** Both creatures share these groups, with their own poses:
  - `idle`: in guard behind the shield, or pleading once it is broken;
  - `walkforward` and `walkback`, at the duel's speed;
  - `runforward`;
  - `attack1`: the bash, the shield drawn back, then driven out from the hips, with its `attack1: hit` key;
  - `hit1`: a flinch behind the shield, or a stagger;
  - `talk`: a gesture of the right arm, or of both arms, pleading;
  - `death1`: he sinks to his knees and falls on his side.

  The arm bones carry the biped names the engine masks by (as the winged mutant's wings do, C2.4), so `talk` plays on the arms while the legs walk.
- **The clavicles.** In the first build the arms hung from the spine, and they took no animation at all: every group left them in the bind pose, while `getActiveGroup` still reported the group on both arm masks. The engine attaches an arm mask's channels from its root bone, `bip01 l clavicle` or `bip01 r clavicle`, and warned that it could find neither. Each arm now hangs from a clavicle bone of that name, and `verify` checks it.
- **The UVs.** The first build flipped the atlas's rows and dressed him in the eyes' and skin's cells. The engine reads a COLLADA texture's v from the image's first row down, as it is stored.
- **Driven by his own controls.** The probe spawns both creatures on the divide, east of B101 (`probe_kaue.lua`, `DATUM_KAUE_FIG`, required by `omw_probe.sh`). It turns the engine's AI off (`self:enableAI(false)`) and drives him through `self.controls`, as the duel's script will:
  - all eight groups and the hit key, with the record's walk at 1.42 m/s against the duel's 1.40;
  - a walk forward to a point at 1.42 m/s;
  - backing away while he faces the Surveyor, at 1.40 m/s with `walkback`;
  - `talk` on both arm masks while his legs walk;
  - the bash and the flinch;
  - the bare figure pleading over a walk, its fall (dead in the engine), and the broken shield beside him.

  The captures are in the [contact sheet](evidence/c5/kaue-figure.jpg). The full probe is otherwise unchanged: EXIT 0.

## C5.8b Kauê in the mission (18 December 2026)

Kauê comes into mission 10 ([the divide](divide.md#kauê-and-the-duel)) and the duel runs in the engine up to his fall. The account window, the last frame and the credits are C5.8c's.

- **His script.** `scripts/datum/kaue.lua` (custom, on his figure) runs his conduct, `Du.step`, every frame, as `creature.lua` runs a creature's. The engine's AI is off (`self:enableAI(false)`), so he never fights or shoots on his own; he moves only by his own controls.
  - A goal within 40° of the line to the Surveyor he walks to facing them, forward when closing. One within 40° of the line away from them he walks to backwards, still facing them: stepping back to his hold after a bash, or backing away once the shield is broken. Any other goal, his way up the valley track, he turns to and walks to.
  - A bash plays `attack1` over the level's windup, its hit key at the strike. If `Du.step` says it landed, the bash's damage goes to the Surveyor as a creature's hit.
  - The Surveyor's hits never take his engine health: his hit handler names the tool (the pistol by its round, the facão by the weapon) and sends it to the mission, which runs `KAUE_HIT`. With the shield broken, he flinches (`hit1`).
  - His lines play `talk` on his arm masks; at `KAUE_DOWN` his health goes to none and the engine plays `death1`.
- **His place in the world.** `scripts/datum/divide.lua` (global, interface `DatumDivide`) holds his figure. `mission.lua` gives it the duel's events and, every frame, the duel's state, and asks it where he stands for each update and command (`kaue`), for the surveying action (`KNEEL`) and for the jam.
  - `KAUE_CAME` places `ds_kaue` at his way in, facing up the track; `KAUE_RESET` places a fresh figure where the restore puts him, with or without the shield; `KAUE_WITHDRAWN` and any mission without a duel leave none.
  - At `SHIELD_BROKEN`, `ds_kaue_bare` takes his place, facing as he did, and the shield's two halves lie at his left.
  - His body can be neither looted nor spoken to; E by it is the survey action alone.
- **Two engine limits, one walk.** A local script runs only while its object's cell is loaded, and his way in is two cells east of the pillar. The engine also moves an actor only within its actor processing range of the player, 7168 units (about 102 m), even when the cell is loaded and his script runs. On the first run he came at D02, 148 m off, and stood at his way in, active but still. While either holds (his cell not loaded, or the Surveyor more than 100 m away), `divide.lua` walks him up the track itself, a step every 0.25 s at the duel's walk speed, by `Du.step` with nobody near. To hand him on to his own script without his turning back, `Du.step` now counts a node of his way as passed once he is nearer the next node than it is (`Du.pastNode`, tested in `tests/duel_spec.lua`).
- **The jam on the panel.** `mission.lua` passes `M.jammed` to the RTK panel: RTK JAMMED with its bolt, no H/V and no base line, until the shield breaks.
- **The refuge.** He is a man, not a creature: `player.lua` lets his bash through in the refuge, where a creature's hit is refused.
- **The HUD's lines.** Story lines wait for the one on screen, so six blocked rounds queued six identical lines and pushed his own lines far behind. The same line again now stays on screen for its full time, or is queued once.
- **The probe.** `tools/omw_probe.sh --divide B101` (`specs/probe/divide.omwscripts`, `DATUM_DV`, in CI) starts the divide on Medium after a new game. Its global side, `divide_global.lua`, reports the duel and his figure, and shoots, strikes and places him as the field tools and the breach probe do. Every check passes ([captures](evidence/c5/divide-duel.jpg)):
  - **The crest (DV02).** The spawn on the track at 07:30 with no creature and no Kauê; the base set up at B101; D01 and D02 accepted.
  - **His coming (DV03).** At D02, `KAUE_CAME`, the KAUE checkpoint and its line; his figure at his way in, then 7 m up the track five seconds on.
  - **The jam (DV04).** An occupation at D03 interrupted (`JAMMED`) once he is 40 m off; RTK JAMMED with no H/V and no base line; D03 refused with the duel's line; the jam's line once, then “Defeat Kauê”.
  - **His lines and hold (DV05).** From 15 m he closes and holds 6.9 m off (his hold, 6 m, within the 1 m he counts as arrived); his three lines in order, 6.0 s apart; no hit on the Surveyor.
  - **The bash (DV07).** Within reach, one windup and one bash for 20; stepping out of reach in the next windup, no bash.
  - **Rounds blocked (DV06).** Two rounds, two `KAUE_BLOCKED`, no strike counted.
  - **KAUE (DV08).** A knockout: the Surveyor by the pillar with D01 and D02 kept; Kauê at his way in with his shield whole, then walked on up the track by `divide.lua` while his cell is not loaded.
  - **The break (DV06).** Three facão strikes counted; the fourth breaks the shield: `ds_kaue_bare` in his place with the halves beside him, the SHIELD checkpoint, the fix back (FIX · H 21 mm V 36 mm), then the break's line, his cry of the name and the Surveyor's question, in that order.
  - **Backing away.** From 2 m he backs to 5.1 m, with no windup.
  - **SHIELD (DV08).** A knockout: the Surveyor by the pillar with D01 and D02 kept; Kauê at his hold, 6 m off the spawn, the shield broken, his wounds none.
  - **His fall.** Three rounds (75 on Medium): `KAUE_DOWN` and its line, his figure dead; E by him is `KNEEL`, and `ACCOUNT_STARTED` with seven pages.

  Two checks failed on the first run and were the probe's own: one asked for the duel's state again before reading the answer, so it never saw the windup; the other cleared his lines one step after the first was spoken. The full probe is otherwise unchanged: EXIT 0.

## C5.8c The account and the end (18 December 2026)

Once Kauê is down and the Surveyor kneels by him, his account, the last frame, the credits and the title screen run in the engine ([the divide](divide.md#ground-and-engine-placement)). Mission 10 joins the campaign in [C5.9](#c59-mission-10-in-the-campaign-19-december-2026).

- **The account.** `scripts/datum/account.lua` (player) opens on `DatumAccount`, which `mission.lua` sends once per load while the Surveyor kneels and the account is not over. It opens in the engine's Interface mode with none of its own windows, as the video's window does, so the game pauses.
  - The window shows his name, the page's number and the page in the player's language, with the Surveyor's gender for any form that needs it. After two real seconds on a page it gives its hint ("Space: read on", or "Space: close" on the last page).
  - Esc clears the mode; the window puts it back the next frame, on the same page.
  - The last page's close sends `DatumAccountEnded`. `mission.lua` runs `ACCOUNT_ENDED`: `KAUE_DIED` and `FINALE`, and the mission's phase is `FINALE`.
- **The end.** `scripts/datum/ending.lua` (player) opens on `DatumFinale`, which `mission.lua` sends once per load in `FINALE`. Both go out before the update's early return on a paused frame, as the windows pause the game.
  - **The last frame.** `textures/datum/divide_end.png`, drawn by `tools/gen_video.py` as the video's frames are, without their scan lines, with `story.divide.end` under it, for nine real seconds.
  - **The credits.** The engine plays its credits video only from its own menu, and a script cannot play it. So the roll is drawn in Lua over black at the video's speed (60 px/s), from `scripts/datum/credits_roll.lua`. `tools/gen_menu.py --roll` writes that file from the same roll as the video, in each language's menu directory, so the roll follows the language the game starts in, as the title art does. `--roll --check` runs in CI. Space skips the roll.
  - **The title screen.** `I.UI.setMode('MainMenu')` from a player script opens the engine's main menu over the game. Lua has no call to return to the start-up title (`openmw.menu` can only start a new game, load or quit), so this menu is the end's title screen. In the game the engine centres the menu's six buttons (Return, New game, Save, Load, Options, Exit), where on the start-up screen they sit at the bottom, and they covered the title art's title. `gen_menu.py --end-title` draws the end's own art (`textures/datum/title_end.dds`), with the title smaller in the top band, and `ending.lua` puts it on the `MainMenuBackground` layer at 4:3 on black. Return clears the menu; `ending.lua` opens it again.
- **The probe.** `tools/omw_probe.sh --divide B101` goes on past the kneel (DV09). Its CI matrix now runs it in English and in Portuguese. Every check passes in both languages ([captures](evidence/c5/divide-end.jpg)):
  - **The account.** Open over the game in Interface mode, page 1 of 7 under "Kauê". It cannot be turned before its two seconds. Each page is checked in order against the player's language, with no form left unresolved. Esc on page 2 brings it back on page 2. The simulation clock moves 0.04 s across all seven pages: the game is paused.
  - **His death.** The last page's close: `KAUE_DIED`, `FINALE`, the window shut.
  - **The last frame.** Its line in the language's gender form ("abraçado" for a man in Portuguese), with the name.
  - **The roll and the title.** The roll's 22 lines in each language; the skip; the main menu over the end's title. Return clears it, and the menu is back a second later.

  The first run's capture of the roll was taken after its skip, and its account capture after the page had turned: the probe now captures one step before it acts. The full probe is unchanged with the two new player scripts.

## C5.9 Mission 10 in the campaign (19 December 2026)

Mission 10 is built: `built = false` is gone from `Campaign.MISSIONS`, so after the breach's debrief the basement hands the divide over, and the campaign ends with it ([the divide](divide.md#delivery)).

- **The end's save.** When the account's last page closes, `mission.lua` sends `DatumFinale` at once and then calls the campaign's new `finish()`: `Campaign.finish` records the stage `ENDED` with the ten missions delivered, and the mission's autosave writes the checkpoint `ENDED` ("Checkpoint: the end of the campaign"; "Ponto de retorno: o fim da campanha").
  - The finale is sent from that handler and not on the next update: the next update would find the campaign already `ENDED` and go straight to the title screen. The first run did that, without the last frame or the credits.
  - The save is made while the game is paused under the end: global handlers run in Interface mode.
- **Its load.** A save in `FINALE` whose campaign is `ENDED` asks `ending.lua` for the title screen alone (`DatumTitle`): no account, no last frame, no credits.
- **The probe.** `tools/omw_probe.sh --campaign-end --load DIR` loads the newest save in DIR with the campaign's own scripts and `specs/probe/scripts/campaign_end.lua`, which the campaign probe stands aside for. It needs the campaign's scripts too: a save whose content names a script file that is not loaded stops on the engine's prompt. The campaign probe's load run now ends at the ninth visit home with mission 10's commission (DV01) and saves there ([contact sheet](evidence/c5/campaign-end.jpg)):
  - **From the basement.** The tenth mission from the stairs, at B101 in cell (101, 0) at 07:30, on Easy, with nine delivered. The base is installed and active; D01 and D02 are observed; Kauê comes; three strikes break the shield and the pistol brings him down. On the kneel, the seven pages, the finale, the last frame in the player's gender form, the skip of the roll and the main menu. `Campaign.finish` ok with ten missions, and the `ENDED` autosave ok.
  - **Debriefs on load.** The breach's debrief opens again on load and pauses the game; the probe closes the game's windows until the kneel.
  - **From the end's save.** The campaign is `ENDED`, the title screen opens over the game without the last frame, the credits or the account, and Return clears the menu until it comes back.
- **CI.** The probe job runs both after the campaign's load run, in English and Portuguese, and its limit goes from 45 to 60 minutes.
- **The divide's own probe** (`--divide B101`, Medium) passes with the finale sent from the handler. On CI in Portuguese its DV06 check of the blocked rounds failed once: the rounds' line came 1.2 s after the check, queued behind one of Kauê's lines on screen (the HUD's story queue, C5.4a). The check now waits up to a line's time for it, as the check of his fall's line does, and logs each of its parts.
- **`omw_probe.sh --help`** printed its usage only up to line 96; it now prints all of it.

## The map window's title (19 December 2026)

The map window's title was one fixed text, “Map · Relay Valley” (“Mapa · Vale da Repetidora”), on every mission since the campaign began. `plan.map.title` now takes the mission's name (“Map · {name}”), from `Campaign.nameKey`, by the definition's `missionId`; Relay Valley keeps its own name (`mission.name`).

- **Tests.** `tests/campaign_spec.lua` checks the name key of every mission by its id, and both languages' title.
- **The probe.** The plan window's view gives its map title; the probe of missions 3, 4, 6, 7 and 8 (`--quarry`, `--flats`, `--orchard`, `--station`, `--boundary`) checks that it names the mission and not Relay Valley, in either language (`map-title`).

## P1 Millimetre precision (19 December 2026)

The kit is millimetric ([Q32](open-questions.md#decided)): the [survey model](survey-model.md#geometry-and-decision-rules) is the earlier one scaled by 1/25, H = 0.4 + 0.0024d + 0.48c mm and V = 0.72 + 0.004d + 0.8c mm, GOOD up to 1.0/1.8 mm and USABLE up to 1.6/2.8 mm. Every class, range and boundary falls where it did, so no route, base choice or consequence changes; only the millimetres do. The numbers in the sections above are the ones recorded before P1.

- **Fixtures.** Every `specs/fixtures/*.json` takes the scale in its `quality`, its golden, planning and base-choice cases and its expected precisions (`expectedMm`, `expectedFenceWorstHMm`), and `tools/gen_fixture.lua` regenerates `domain/fixtures/`. P01 is now H 0.52 mm and V 0.92 mm at 50 m.
- **Tests.** The tests that name millimetres take the same scale, and N02's tolerance is 0.001 mm (it was 0.01 mm). `tests/hud_spec.lua` checks the RTK panel's H/V at P01 in hundredths.
- **Display.** Every H and V is shown to a hundredth of a millimetre in both languages ([L06](localization.md)): the RTK panel, the map's ledger and worst line, the base-choice window, the debrief and the sample report (`::.00 group-off`). `domain/hud.lua` had rounded the panel's H and V to whole millimetres, which would have shown every reading as 1 mm; it now rounds to hundredths. Tenths would not do: the base-choice rows differ by as little as 0.04 mm (B61 and B62, 1.22 and 1.18 mm).
- **Fiction.** The field note, the base-and-rover and canopy panels name the pack's inertial unit (IMU) and downward-pointed lasers and the 3 mm ceiling, labelled game fiction, in both languages.
- **Probes.** Their tolerances on H take the same scale: `DATUM_OBS` within 0.004 mm (it was 0.1 mm), the in-engine golden cases within 0.001 mm, the quarry's, the watchpost's and the breach's grades and fence worst H within 0.02 mm (it was 0.5 mm). The campaign probe reads each base-choice window's rows for the new worst H, in hundredths (B31 1.33 mm and B32 0.99 mm; B41 to B43 1.46, 1.32 and 1.18; B61 and B62 1.22 and 1.18; B71 and B72 1.24 and 1.12; B81 and B82 1.20 and 1.15).

## C5.10 The spoof and the jam in the domain (21 December 2026)

The spoof, the anti-spoofing filter and the jam are in the definitions and the domain, for [the watchpost's planted spoofer](watchpost.md#the-planted-spoofer) (mission 5) and [Kauê's shield](divide.md#kauê-and-the-duel) (mission 10), on one module, `domain/spoof.lua`. The engine sends them on and the probes drive them by commands; [C5.11a](#c511a-the-solution-check-24-december-2026) draws the check's window, C5.11b the false position on the map and the spoofer's prop.

- **Definitions.** `watchpost-05.json` gains `story.spoofer` (S51 at 186, 52, 6.5, reach 45 m, lore `PLANTED_SPOOFER`), `story.spoof`, `story.filter` and `teaching` with the SPOOFING panel. `divide-10.json` gains `duel.spoof`, `duel.filter`, `duel.jam` (9 satellites over 3 s) and `revealSeconds`, and `teaching` with the JAMMING panel; `jamRadiusM` is gone. The values are the specs' (Q31's defaults); each spoof's bearing (300° on the ridge, 96° towards the valley) and true peak (0.62 and 0.38 of the sweep) are prototype values of the definitions, not of the specs.
- **Validation.** The spoof's drift, hint and standing still, and the filter's sweep, retry, true peak and bands, each band within the sweep on every level; the spoofer's reach takes in a mark and not the base mark, and its id and lore are its own; the jam's satellites and lesson and `revealSeconds`. Kauê's way in lies beyond his voice's reach of the base (it was beyond the jam's radius). `teaching.nearBaseM` is needed only by a `NEAR_BASE` panel.
- **The rules.** `M.update` grades the passive reading at the true position; while spoofed it keeps that class and H/V and takes the baseline from the reported position. The hint is two events, `SPOOF_HINT` and `CHECK_HINT`, so the HUD shows the doubt and then how to check, each a story line. The check's first opening is the SPOOFING panel's trigger (`SPOOF_CHECK`); `KAUE_JAMMED` the JAMMING panel's. `FILTER_PRESS` carries `at` and the check's own `t`, the game being paused while the check is open. In the divide `M.jammed` holds from the lock (it was the last update's reading); `M.satellites` gives the count falling to none, and the RTK panel's base line shows it (`hud.rtk.satellites`, then `hud.rtk.noSatellites`). Kauê comes `revealSeconds` of running time after `KAUE_JAMMED`: the JAMMING panel pauses the game, so they count from its close with no report of it; the KAUE checkpoint is made on that update. E on the spoofer after the lock is `FIND_SPOOFER`; the report keeps `spoof`, the debrief's remarks read it, and the next basement visit adds “The planted spoofer” when it was found.
- **Loads.** A save from before C5.10 loads: mission 5's spoof is taken as beaten when a mark within the reach is recorded, and mission 10's once Kauê has come, his jam on and its lesson over.
- **Tests.** `tests/spoof_spec.lua` (WP09 to WP11, DV13 and the loads), and `tests/duel_spec.lua` and `tests/divide_spec.lua` for DV03, DV04, DV11 and DV12 with the new flow. `H.beatSpoof` and `H.observeThrough` play the spoof out where a test only needs the marks. DV04's “an occupation interrupted” cannot happen in play, since the spoof refuses every observation until the lock: the domain test starts one by hand.
- **The engine.** `mission.lua` forwards a command's `at` and `t`, passes the satellites to the RTK panel (its change signature includes the count) and logs the spoof's events (`DATUM_SPOOF`).
- **The probes.** The divide's (`--divide B101`) and the watchpost's (`--watchpost B51`) drive the spoof, the check and the filter by commands and record the theory panels as they open (DV11, DV12, DV04, DV03 in order; WP09 to WP11). The watchpost on Medium, the campaign and the campaign's end beat the spoof where it starts.

## C5.11a The solution check (24 December 2026)

The [solution check's](divide.md#the-solution-check) window, so that a player can lock the anti-spoofing filter in missions 5 and 10. Since C5.10 the spoof ran in the game, but only the probes sent the filter's press: W04 and D03 stayed refused for good, and Kauê never came. The probes had passed all the same, because they sent the press past the player's keys; the watchpost's now presses the real ones.

- **The window.** `scripts/datum/check.lua` opens over the paused game when the mission says the check is open (`DatumCheck`, sent once per opening and per load), after the SPOOFING panel when that is due. It draws the fix walking away from the mark, one bar per satellite over the strongest an open sky gives, and the correlation with the level's band and the line sweeping across it on the real clock. At the watchpost each part has its numbered step. Space sends `FILTER_PRESS` with where the line is; a miss says so and the line waits for the retry time; the lock shows for a second and the window closes. Esc sends `CHECK_CLOSED`, and standing still opens the check again. [Captures](evidence/c5/solution-check.jpg): the watchpost's check in pt-BR, a miss and the lock, and the divide's in English.
- **Its rules** are `domain/spoof.lua`'s: `Sp.check` (what the window draws), `Sp.sweepAt` (the line) and `Sp.correlation` (the counterfeit's tall peak, 0.28 of the scale from the true one, outside every level's band). A load clears the last miss, since the window's clock starts again.
- **The hint.** A Surveyor already standing still opens the check before “Stand still to check the solution” has shown, and the line then came up after the filter had locked, holding Kauê's lines back. The HUD now drops it when the check opens (`HUD.supersededMessage`), and shows it again when Esc closes the check.
- **The probes.** The watchpost's walks to and fro until the hint has shown, closes the check with the Esc key, misses once, and locks the filter with the Space key, asked for ahead of the line. The divide's stands still, misses, tries again too soon (`RETRY`) and locks, all through the window. The watchpost on Medium, the campaign and its end play the window where it opens.

| Check | Result |
| --- | --- |
| `busted` | 490 passed. |
| `--watchpost B51`, Easy (pt-BR) and Medium (en) | Passed locally: `check-window`, `check-drifts`, `check-esc`, `check-again`, `filter-miss`, `filter-locked keys=1`, `check-closed`. |
| `--divide B101 --level medium` (en) | Passed locally: `check-window`, `filter-miss`, `filter-retry`, `filter-locked`, `no-stale-line`. |
| `--campaign`, its load and `--campaign-end` (en) | Passed locally, each from the last one's save: `watchpost-check`, `watchpost-filter`, `check-open`, `filter-locked`, `came`, to the title screen. |

## C5.11b The spoof and the jam on the pack and the map (24 December 2026)

What the player reads while the [spoof](watchpost.md#the-planted-spoofer) and the [jam](divide.md#kauê-and-the-duel) last, beyond the check's window: the map, the satellite count and the spoofer itself.

- **The map.** `Sp.fix` gives the position the pack reports, and `P.map` puts the player there: walking off the mark while spoofed, back on it once the filter locks, and at the IMU's estimate, labelled so, once jammed. The corrections line of the pack status reads “No corrections: every signal is jammed”.
- **The spoofer's mark.** Once the filter has locked at the watchpost, the map marks S51 in red as “Counterfeit” / “Sinal falso”; found, it is grey, “Spoofer, off” / “Falsificador desligado”.
- **The satellites.** Nine bars on the RTK panel's title row while jammed, going out with the count. The unlit bars were first drawn too dark to see on the panel; the captures showed it.
- **The spoofer.** `ds_wp_spoofer` (`tools/gen_watchpost.py`): a small box with a flat antenna on a short mast, turned towards W04, wired to a battery, within seven shrubs open on W04's side.
- **The base range label** on the map now goes left of the boundary when the map ends too soon on its right: on the divide it ran over the objectives.
- **Kauê's coming**, found here and not fixed: at `duel.entryM` he cannot be made out from D03, 110 m away, though nothing on the ground hides him, and he walks all of `duel.approachM` before he turns to a Surveyor who waits there. [C5.12](#c512-kauês-reveal-24-december-2026) fixes it.

| Check | Result |
| --- | --- |
| `busted` | 493 passed. |
| `--watchpost B51`, Easy (en and pt-BR) | Passed locally: `map-spoofed` (5.2 m off the mark), `map-locked` (0.0 m, S51 marked), `spoofer-found`, `map-found`. |
| `--divide B101 --level medium` (en and pt-BR) | Passed locally: `map-spoofed`, `rtk-jammed` (the bars with the count), `no-satellites`. |

![The map while spoofed and once the filter has locked, the planted spoofer in its shrubs, and the satellites going out on the divide](evidence/c5/spoof-map.jpg)

## C5.12 Kauê's reveal (24 December 2026)

The owner asked for Kauê to show himself a few seconds after the jam. As built he appeared at `duel.entryM`, 110 m from a Surveyor at D03, where he could not be made out, and walked 163 m up the valley track before he turned to them: by his route and his 1.4 m/s, about three minutes.

- **Where he comes.** `Du.comingPoint`: 30 m from the Surveyor (`duel.comesAtM`, a prototype value beyond his voice's 20 m) towards his way in, on the ground there. A restore before the shield's break uses the same rule from the pillar. The track walk (`duel.approachM`) is gone; the divide's ground does not change.
- **When.** His figure is placed on `KAUE_JAMMED`, as the JAMMING panel opens over the game, and walks once it closes; `KAUE_CAME`, his line and the objective still come 2 s later. Without the panel (already read, after a load) he appears in the open.
- **Left behind.** If the Surveyor goes beyond the engine's processing range, `divide.lua` walks him after them, where it used to walk him up the track.

| Check | Result |
| --- | --- |
| `busted` | 492 passed (two tests of the track walk replaced by two of the new rule, one of joining it gone). |
| `--divide B101 --level medium` (en and pt-BR) | Passed locally: `came` (27 m off), `approach` (21 m after five seconds), `speaks-soon` (5 s after he came), `hold`, `reset-kaue`, `comes-again`. The Surveyor no longer walks to meet him in the probe. |
| `--campaign-end` (en) | Passed locally from the campaign's save, to the title screen. |

![Kauê coming over the ridge at dawn a few seconds after the jam, and at his hold](evidence/c5/kaue-reveal.jpg)

## S2 The soundtrack's cues (24 December 2026)

The game's states choose the music ([the rules](soundtrack.md#in-the-game)); the pieces themselves waited for the owner. `scripts/datum/music.lua` (global) reads the campaign, the mission and the creatures four times a second and sends the cue when it changes; `scripts/datum/musicplayer.lua` plays it, for a player script in the game and a menu script at the title screen.

- **The engine's own music script stops ours.** `resources/vfs-mw/scripts/omw/music/music.lua` runs in every game, plays Morrowind's `music/explore` and `music/battle` and, finding no tracks, calls `ambient.stopMusic()` on every frame. It has no interface to register other tracks. The slice's own script at the same path takes its place: later data directories win.
- **Menu scripts have no `core.sound`**, though the API's reference lists `openmw.core` for them; `ambient` works there.
- **Heard, not only logged.** `tools/omw_probe.sh --sound` runs the engine with its sound on and OpenAL's file writer in place of a sound card, which leaves what the game played in `<out>/sound.wav`. The first build logged every piece as started and played none.

| Check | Result |
| --- | --- |
| `busted` | 499 passed; `tests/music_spec.lua` covers each cue, the pursuit's hold and what the music must not tell. |
| The recordings, with the three drafts as extra data (`--sound --extra-data`) | Each 3 s window matched against the drafts: `crepusculo` at the title screen, `nevoa` in the field (quarry and divide), `casca` once an ant pursues (correlation up to 1.00); silence in the refuge, in the jam and while Kauê is there, whose pieces are not written. |
| `--divide B101 --level medium`, `music` | The cues in order from the field on: silence at the jam, `kaue`, silence at his fall, `account`, `credits`. In CI, without sound. |

**All nine pieces in the engine** (24 December 2026), recorded with `--sound` and matched against the files as above, each at a correlation of 1.00 once faded in:

| Run | Heard |
| --- | --- |
| `--breach B91 --level medium` | `nevoa`, `refugio`, `brecha` twice, the second after its end |
| `--divide B101 --level medium` | `refugio`, `nevoa`, silence at the jam, `kaue`, silence at the fall, `relato`, `creditos` |
| `--campaign` | `nevoa`, `refugio`, `porao` in the basement after mission 1 |
| `--menu`; `--quarry B31 --level medium` | `crepusculo`, then its first version (with the main one cut short); `casca` |

## K1 The documented keys (24 December 2026)

The [default bindings](controls-and-hud.md#default-bindings-keyboard-and-mouse) did not work in a fresh profile. The watchpost's probe, the first to press Space in the field, started an occupation with it.

- **The fault.** OpenMW's defaults are Activate on Space and Jump on E, and the game reads those two actions as the survey action and the dodge: Space surveyed and E dodged, against every text and the package's README. The weapon keys 1, 2 and X did nothing at all: the engine's quick keys are empty until filled from its inventory window, which the game never shows, so only the engine's own F drew the facão or the pistol, and only once equipped. The probes never saw it: they activate the engine's triggers, send the commands and equip the weapons from scripts, and press few keys.
- **The bindings.** `tools/input_v3.xml` is the file the engine writes for its defaults, with E and Space exchanged. The package carries it and `play.sh` copies it into a profile that has none; it never replaces the player's own. The probes start from the same file.
- **The weapons.** `scripts/datum/weapons.lua` draws the facão (1) and the pistol with its rounds (2), and stows or draws again (X), with three triggers bound as the map's and the pack's are. They do nothing over a window, where 1 and 2 choose the surveyor and the base.
- **The probe.** The watchpost's presses the real keys at its start, in a fresh profile: 1, 2, X three times, Space for the dodge, and E to install the base.

| Check | Result |
| --- | --- |
| `--watchpost B51`, Easy (en and pt-BR) | Passed locally: `key-facao`, `key-pistol`, `key-stow`, `key-unstow`, `key-stow-again`, `key-dodge`, `install`. |
| `--watchpost B51 --level medium` and the default probe (en) | Passed locally from the new binding file; neither presses these keys. |
| `play.sh` | A fresh profile gets the file; a profile with its own keeps it. |

## C3.5 The flash drive's clip (24 December 2026)

The [video](watchpost.md#the-video) is an animated clip in place of [C3.3b's four stills](#c33b-kauês-frame-and-the-video-17-december-2026), which are gone with the capture they used.

- **No video for scripts.** The engine plays Bink and other files only from its own menus and MWScript, full screen, with no window or subtitles of ours. `ui.texture` takes an `offset` and a `size`, so a sheet of 28 pictures serves as film: the window makes a texture of the picture due and updates its image.
- **On the real clock.** The picture follows the time since the scene began, so a slow machine skips pictures and never falls behind. The window redraws when the picture changes.
- **The sheets.** Eleven JPEGs, 4.1 MB, and a 1.1 MB PNG of grain and scan lines laid over them at a random even offset, so the grain costs nothing in the sheets. A pixel is left out round each picture, or its neighbours bleed in when it is enlarged.

| Check | Result |
| --- | --- |
| `busted` | 509 passed; `tests/clip_spec.lua` covers the order, the sheets, the reading time in both languages and that the generator and the domain agree. |
| `--watchpost B51`, Easy (en and pt-BR), `video-clip` | Passed locally on software rendering: 283 and 285 of the 305 pictures shown (257 and 265 before the window redrew with the picture), the clip on time within 0.2 s, [captures](evidence/c3/video-clip.jpg). |

## C6.1 Hard and Survival across the campaign (24 December 2026)

Until now only Relay Valley had been played on Hard and Survival; the other nine missions stopped at Medium.

- **The survey missions (3 to 8).** The probe lures and loses all four creatures and dodges a blow. On Survival it stands at each of the eight snare sites, then walks into the four set: the hunch first, 40 health lost, held for the snare's seconds. It then measures and files the whole survey among the creatures, going to a mark only while none is within 24 m of it, as a player would. Each creature stays within 4 m of its patrol's heights, or of the Surveyor's while it hunts them (corrected 25 December: R1 of the quarry can see the Surveyor caught in snare T37 and go down 6 m for them).
- **Missions 1, 9 and 10** run their own probes on both levels: two woodlot ants in place of one, seven creatures at the breach, four rounds to bring Kauê down.
- **A way without a fight.** `tests/hard_routes_spec.lua` searches missions 1 and 3 to 8 for a way to every mark and back that no creature notices. The search is stricter than the game: neither cover nor terrain hides the Surveyor, sight reaches a metre farther, and all eight snare sites are avoided.
- **Fault found and fixed: off the bridge.** In the breach, a creature backing off after a chase could be pushed aside by the post in the gap, walk past the bridge's edge and pace in the ravine for good, on any level. It now lines up with the bridge before it crosses, and a creature that comes no nearer to where it is going for 15 s gives that up (`domain/creature.lua`).
- **By design, noted.** A creature backing off from a Surveyor in the refuge takes no harm from in there, and heeds nothing until it has withdrawn.

| Check | Result |
| --- | --- |
| `busted` | 518 passed; the two new tests of the fault fail on the code before it. |
| `--quarry B31`, `--flats B41`, `--watchpost B51`, `--orchard B61`, `--station B71`, `--boundary B81` on Hard and on Survival (en) | Passed locally. |
| `--mission1`, `--breach B91` and `--divide B101` on Hard and on Survival (en) | Passed locally; the breach on Medium too, with the fix. |

The dodge depends on the frame rate at the low end. A run of dodges against one Hard creature, whose wind-up is 0.6 s, was unhurt in 14 of 14 at about 55 frames a second, the blow landing over a metre short, and in 11 of 12 at about 15. With three probes at once on software rendering, about 7 frames a second, a whole dodge lasts three or four frames and roughly half were hit. So on Hard and Survival the probe may try five blows to dodge one unhurt.

## C6.2 Kauê's face in mission 10 (25 December 2026)

The Surveyor met one man in the flash drive's clip and another on the divide: the figure's head was still the first one, put together from plain ellipsoids. It is now the clip's man ([before, after and on the divide](evidence/c6/kaue-head.jpg)).

- **The same sculpture.** `tools/gen_kaue_head.py` wraps a mesh round the surface that `tools/clip_face.py` sculpts for the clip: 5,372 triangles for the head, closest together over the face, and 1,120 for the scarf. The old head and scarf were 4,440.
- **One texture.** `kaue_face.png` (1024 px) takes every texel's colour from the sculpture: the skin and its lines, the beard greying at the chin, the grey temples, the scar through his right brow, the eyes. It also carries the shade of folds that the mesh is too coarse to have. The skin's tone is matched to his hands'.
- **Kept, not rebuilt.** The wrap needs numpy, which `tools/gen_valley.py` does without, so its mesh is kept in `tools/kaue_head.json`. `gen_kaue_head.py --check` builds it again and compares.
- **Smooth shading.** `meshkit` and `rigkit` take a normal for each corner of a triangle, so the head is shaded round. Everything else stays flat, byte for byte.
- **The dawn.** On the divide he comes up with the sun behind him, and in the engine's shade for a clear sunrise he was a black shape. `bootstrap.lua` lifts that shade. Mission 10 is the only one played in a clear sunrise, so no other mission changes.
- **What did not change.** His lips do not move when he talks, and the clip itself is the same: three of its frames were drawn before and after the change in `clip_face.py` and match exactly.

| Check | Result |
| --- | --- |
| The bust | `--kaue`: captured straight on and from one side. |
| The figure | The regular probe's `DATUM_KAUE_FIG` checks: every group, his walk, the talk on the arms alone, the fall, with the shield and without it. |
| The duel | `--divide B101` on Medium in English and on Survival in Portuguese. It took a capture of his face from the Surveyor's side while he talks (`dv-face`); [C6.3](#c63-kauês-close-up-25-december-2026) puts the game's own close-up in its place. |

## C6.3 Kauê's close-up (25 December 2026)

[The close-up](divide.md#the-close-up) of mission 10: for three seconds, at his first line, [the player sees his face](evidence/c6/kaue-closeup.jpg).

- **When.** `domain/duel.lua` puts `closeUp` on the mission's first `KAUE_SPOKE`, once, whatever is restored later. `divide.lua` sends his figure to the player's script `closeup.lua` (`DatumCloseUp`).
- **The camera.** The engine's static mode, 1.75 m from his face and 20° off the line to the Surveyor, with a field of view of 16.5°. Each frame it goes with him, smoothed, since he walks on at 1.4 m/s. At the end the field of view and the third-person view go back, facing as the Surveyor does.
- **Holding the Surveyor.** The engine's Controls switch, off for the three seconds; saves keep it, so a load turns it on. The mouse's turns are cancelled each frame, not by the Looking switch: turning that off faces the player north, and the first build left the Surveyor with their back to Kauê. The slice's own keys (E, Space, 1, 2, X, M, Tab) ask `I.DatumCloseUp.active()` first.
- **The light.** `bootstrap.lua` raises the dawn's shade for those seconds (`DatumFillLight`). Only he and the sky are in the picture, and the sky has colours of its own.
- **The HUD.** It hides and its lines wait. The line that someone is walking up is dropped when the close-up begins.
- **A fault found: his scarf.** In the close picture the sky showed through it. In a deep fold the sculpture's normals point inward, and `gen_kaue_head.py` turned each triangle to agree with them: 4 of the scarf's and 14 of the head's faced in. Each part now has one winding.
- **The captures.** The harness saves one at a time, and on a busy machine fell behind the three seconds. It now packs them lightly, and the close-up's is asked for as it starts. A probe can also turn the mouse (`DATUM_KEY Look`).
- **A fault found: Portuguese.** The HUD showed his first line without the Surveyor's gender, so Agrimensora read as Agrimensor. The HUD now passes it with every line.

| Check | Result |
| --- | --- |
| The rules | `tests/duel_spec.lua`: the first line alone, not after a knockout, and Kauê out of his bash's reach throughout. |
| In the engine | `--divide B101` on Medium in English and Survival in Portuguese (DV14): his line, the static camera, the HUD away, Space, M and the mouse unanswered, 3 s, then the Surveyor and the view facing as before, the mouse answered again, and no second close-up after the restore. The campaign's end on a real save (`--campaign-end`) passes with it. |

## C6.4 What becomes of the flash drive (25 December 2026)

[The choice](basement.md#the-flash-drive) after mission 5: [the register asks](evidence/c6/drive-choice.jpg), and the stairs wait.

- **The window.** `basechoice.lua` draws it: the event `DatumBaseChoice` names a `choiceId`, a title, a hint and each row's text, and the pick goes back as `DatumDecide`. `campaign.lua` runs `Campaign.decide` and opens the journal at the new entry.
- **The echoes.** The global script asks `I.DatumCampaign.echo` for the debrief's line (sent with the plan) and `accountKeys` for the account's pages. `DatumCampaign` carries the mission's own opening message, so the pack's briefing keeps the line in the field.
- **The room.** The debriefs of missions 8 and 9 gain a line; the window's view now tells the room left under its text (`debriefRoom`), and the probe refuses less than none.
- **The journal's list.** One entry more: its letters now shrink with its rows, once the campaign's entries need rows under 17 pixels.

| Check | How |
| --- | --- |
| Rules | `tests/campaign_spec.lua`: asked once and first, each echo, old saves, unknown options refused, texts in both languages. |
| Both ways | `--campaign --load` in English hands the drive over and in Portuguese keeps it: the stairs refuse, the window, the record, the journal, mission 6's briefing, the debriefs of 8 and 9. |
| The account | `--campaign-end` from each of those saves: eight pages, the seventh on the drive as it was decided. |

## M6.10 The playtest package (25 December 2026)

Every mission is checked by probes, which cannot say whether it is any good. `tools/package.sh --playtest` builds the package for the people who can.

- **Starting anywhere.** `./playtest.sh N` is `play.sh` with one more data directory, `data/playtest/N`, that replaces `scripts/datum/start.lua` with mission N and `scripts/datum/resume.lua` with `true`. A new game then begins at mission N in a campaign taken up there (`Campaign.new { startMissionId, resume = true }`): the earlier visits' lore and the earlier theory panels are in the journal, and every report goes home to the basement and on to the next mission. Unlike the standalone slice, it is the campaign. The missions passed over have no report on record. A save made this way loads under `play.sh` too, since the record is in the save.
- **What to judge.** `PLAYTEST.txt` (`tools/PLAYTEST.txt`, stamped with the build's date and commit) lists the questions a machine cannot answer, by mission, with a 20-minute and a one-hour path, and what to keep when something breaks.
- **A click on the words.** Trying the package by hand found a fault that no probe had seen: in the Surveyor's window a click on the name did nothing, only one on the box around it. The engine gives a click to the topmost widget alone, and the label lay over the box. The base-mark window was the same, with the words over most of each row. The labels now carry the box's click. The campaign probe picks the Surveyor and four of its five base marks with clicks on the words, and fails if the name does not answer.
- **On CI.** The `package` job builds with `--playtest`, so the archive it keeps for 14 days is the playtest build. `tools/check_playtest.sh` then starts each of the ten missions from it in a fresh profile, and requires the campaign taken up there and its entry checkpoint saved.
- **Not covered here.** The launcher's check stops at each mission's first checkpoint. That a campaign taken up at mission 5 goes home and on to mission 6 is checked in the domain (`tests/campaign_spec.lua`), and the way from mission to mission by the campaign probe, which begins at mission 1.

## C6.5 Dalva (26 December 2026)

The Surveyor meets [Dalva](orchard.md#the-outsider) in mission 6, and Kauê names her at the end if they spoke.

- **The rules.** `domain/outsider.lua`, from the definition's `outsider` section: her call, once within 15 m; E within 2.5 m (`TALK`), which opens her talk, warns while a creature is after the Surveyor, or gives one short line once the talk is over; the window's end (`TALK_ENDED`, `TALK_LEFT`); her leaving. A finished talk survives a restore and a load. A save from before C6.5 loads with her not met. The report and `Campaign.outsidersMet` keep whether they spoke, and `Campaign.accountKeys` puts her page after the one on the raid.
- **Her figure.** `ds_dalva` stands on Kauê's skeleton (`tools/gen_people.py`), nine tenths of his height, with an atlas for the other people still to come. Her head is sculpted as his was, wrapped in the same light mesh, with the headscarf part of its surface (`tools/gen_people_heads.py`; `--check` compares it with what is kept). `outsider.lua` places her and `person.lua` turns her to the Surveyor within 15 m and has her gesture as she speaks. Nothing hurts her and she cannot be looted.
- **One window for both talks.** The account's window became `talk.lua`. Kauê's account cannot be left; Dalva's closes with Esc and starts again from its first page.
- **A warning does not wait.** The HUD queues story lines so that each is read. Her “Not now! Run!” waited behind a truth site's line for up to five seconds, by when the chase was over. It now shows at once, and the line it interrupts is read after it.
- **A tree in the way.** The Medium probe's dodge took a blow once in four runs: it went 1.17 m instead of 2.7 m, stopped by an orchard tree at the Surveyor's side. The game was right. The probe now looks for the clear side first, as a player does.

| Check | How |
| --- | --- |
| Rules | `tests/orchard_spec.lua`: the call, the talk, the warning, her leaving, a restore, a load, an old save, the debrief, the lore, the page, the definition's faults. |
| OR11 | `--orchard B61` in both languages: her line, her place, the talk left and read, her short line, her leaving, the debrief. |
| OR12 | `--orchard B62`: passed by, no line. `--level medium`: the warning, and no window. |
| The campaign | `--campaign --load`: in English they speak and the journal has “Dalva”, in Portuguese not. `--campaign-end` from each: nine pages with hers sixth, and eight without. |

Captures: `specs/evidence/c6/dalva.jpg`.

## C6.6 The records put together (26 December 2026)

Mission 7 no longer says its truth. The player [puts its three records in order](station.md#putting-it-together) in the journal, and only then does the game state what they mean.

- **The rules.** `domain/puzzle.lua`: the cards and the right order come from the definition (`truths.puzzle`), a full answer keeps its right cards and gives the first wrong question's hint, and nothing is counted. `SOLVE` tells the mission, which changes the records' entries, the debrief and the report already filed; `Campaign.solve` tells the campaign, which changes the lore entry. It survives a restore, a load and the delivery.
- **The window** is one more layout of the journal's, so it pauses the game and closes as the journal does. The cards carry the lines the HUD showed when each record was seen.
- **The mission answers at once.** The mission sends the journal its changes in its update, which stands still while the journal is open: solved, the entry still offered the records until the journal was closed. The mission now sends it with the answer.
- **An old save** from after mission 7 counts as solved, since its player has read the conclusion.

| Check | How |
| --- | --- |
| Rules | `tests/station_spec.lua`: the offer with two and three records, all six orders, a card taken back, a restore, a load, the delivery, an old save, the definition's faults, and no conclusion in any text before it is worked out. |
| MS11 | `--station B71` in both languages, by keys: the line, the offer, a wrong order and its hint, a card taken back, the right order, the entry and the debrief. |
| MS12 | `--station B72`: the debrief's open line. `--campaign --load` in both languages: the debrief and the lore entry without it, then the records put together in the basement by clicks, and the entry changed. |

Captures: `specs/evidence/c6/records.jpg`.

## C6.7 The old line (26 December 2026)

In mission 8 the Surveyor [cannot go home](boundary.md#the-flea-behind-the-ear) without measuring where the line used to be.

- **The rules.** `domain/suspicion.lua`, from the definition's `suspicion` section: a thought after each site past the wall, whichever comes first; the flea once the five marks are accepted and the three sites seen; the answer once J06 and J07 are. `Su.points` is the one list of marks that the action, the HUD, the map, the pack's page and the report's refusal read, so nothing gives the two holes away before. The filed report counts the five marks as before.
- **The figures** come from the definition's stations and land: 222.20 m and 11,232.5 m². The debrief shows them under “Not filed”, in one row, which leaves room for a row per difficulty level at 1280 by 720.
- **The ground.** The holes run on to J06, and J06 and J07 are two of them. Neither has a survey mark's prop.
- **A line lost.** The prompt to return to the base arrived with the Surveyor's answer and replaced it in the same frame. An event line now waits when a story line has only just been shown.

| Check | How |
| --- | --- |
| Rules | `tests/boundary_spec.lua`: both marks from both bases, the figures, nothing known before, the thoughts in any order, the refusal, either order of measuring, a restore, a load, an old save, the definition's faults. |
| A way without a shot | `tests/hard_routes_spec.lua` now walks to J06 and J07 too, on Hard's sight and Survival's snares. |
| BD11, BD12 | `--boundary B81` and `B82`, one in each language: every line, the marks before and after, the refusal, the answer, the debrief's part and its room. Also on Medium and Survival, and in the campaign. |

Captures: `specs/evidence/c6/oldline.jpg`.

## C6.8 The attack (26 December 2026)

Mission 9's rescue, one door at a time, is now [the attack](breach.md#the-attack): three minutes to survive while people run for the hall, the beacon, and the soldiers.

- **Two simulations, one state.** `domain/attack.lua` moves all forty people and every creature. `scripts/datum/attack.lua` draws those within 86 m of the Surveyor and takes them away beyond 94 m, since the engine moves no actor much farther than 100 m from the player. In each update the domain takes the engine's position for whoever is drawn and walks the rest. A restore, a load or a new mission needs nothing of its own: the figures follow the state in the next frame.
- **The figures.** Two women, two men, a child and a soldier (`tools/gen_people.py`), with two faces sculpted for them (`tools/gen_people_heads.py`). They run by their own controls, not by the engine's AI packages, and step round what stands in their way. A person killed is given a second figure in the same place, with the wound in its mesh, which falls and stays; the creatures' bodies are kept too, ten at a time.
- **No refuge.** A creature of the attack sees the quarter without a refuge (`At.darkDef`), and the player's scripts are told that the lamps are out (`DatumDark`): no protection, no healing, no saving by hand.
- **The end** changes the quarter behind a moment of black (`scripts/datum/fade.lua`): sheets, people kneeling, the soldiers at the gap, the lamps.

Found while building it:

- **The engine crashed in the middle of the attack**, in three of the first six runs, as somebody died in sight. The wound was first worn as an effect (`anim.addVfx`). In 0.51 `Animation::addEffect` puts a new attribute into the render state of the effect's mesh, which every copy on screen shares, and frees the old one while the drawing thread may be using it. One wearer is safe (the rover pack); a dozen dead with the same wound are not. **An effect's mesh must have one wearer at a time.**
- **Creatures after the Surveyor never let go.** One now turns back to a person nearer to it than they are, unless they stand close or have just hit it.
- **It was too dark to see.** With the Carbolife out nothing lit the lane. Ten oil lanterns now do, off the line, with ordinary light that stops no creature.
- **People came out inside their own walls.** Each group formed up around its door, and the back row was indoors. They now form up on the lane's side.
- **Every figure leaned backwards**, Kauê and Dalva too: in the rig a pitch that swings a hanging limb forwards tips an upward bone back. `gen_kaue_figure.upright` turns the spine, neck and head over, and their meshes are written again.

| Check | How |
| --- | --- |
| Rules | `tests/breach_spec.lua`: the caps, who is killed and never a child, the beacon, the boxes, the soldiers, the restores, a load, an old save, the definition's faults. |
| BR02 to BR08, BR11 to BR13 | `--breach B91` on Medium, Hard and Survival, the last in Portuguese: every row, a load of the charged beacon's autosave in the middle of the attack, no creature in the ravine or through the fence. |
| BR01, BR09 | The campaign, in both languages. |
| BR14 | Not measured here: the reference machine's, by the owner. |

Captures: `specs/evidence/c6/attack.jpg`.

## C6.9 The last fight and the friendship (26 December 2026)

Mission 10's fight is [harder](divide.md#the-harder-fight), and Kauê's account is about [the friendship](divide.md#the-friendship).

- **The rules.** `domain/duel.lua` holds the charge, the bursts and his two lines after the break; `Du.step` returns what he does next (face, run, crouch, charge, stumble, knock), and `scripts/datum/kaue.lua` does it. A charge is judged by where he and the Surveyor really are in the engine.
- **The figure.** `tools/gen_kaue_figure.py`: he sinks behind the shield, runs with it before him, stumbles, and once down lies breathing. He is laid down by a group of his own, not by the engine's death, so he is alive through his whole account.
- **His run was three times too fast.** The engine times a creature's run by its walk group's pace, whatever pace the run group carries it at: the charge went at 17 to 20 m/s. His Speed is now set from both groups' paces, and the probe measures his run.
- **A late dodge.** At a low frame rate he heard of a dodge a frame or two after it began, and counted a charge the Surveyor had escaped as landed. The Surveyor's own script now answers it (`Du.slipped`).
- **The burst.** `scripts/datum/interference.lua`: a haze from the edges and a shriek, each full, low or off in Options, Scripts, kept for every save. The panel's and the map's false numbers come from the domain (`Du.nonsense`). Nothing flashes.
- **The refuge heals.** [Encounter tuning](encounter-tuning.md#player-and-locomotion) has always given the refuge 10 health per second, and nothing in the engine did it. It does now, in every mission; during the fight it does not, until the shield breaks.
- **The name.** Luan or Lua by the model, in both languages, chosen by the texts' own gender forms.

| Check | How |
| --- | --- |
| Rules | `tests/duel_spec.lua`: the charge, the dodge, the bursts, the pleas, no attack after the break, and a simulated way through on every level. `tests/divide_spec.lua`: the ten pages, the name in every text, the definition's faults. |
| DV02 to DV09, DV15 to DV18 | `--divide B101` on Medium, Hard and Survival, in both languages, as the man and as the woman (`--surveyor fem`): the first charge taken and the next dodged, both bursts, the second with the haze and the noise off, no healing in the light until the break, his two lines, his breathing on the ground. |
| DV10 | The campaign's end, in both languages. |

Captures: `specs/evidence/c6/fight.jpg`.

## C6.10 The satellites' twilight (29 December 2026)

[Satellites are lost](twilight.md) between missions 1 and 5, and nobody can replace them.

- **The rules.** `domain/sky.lua` gives each mission its count and each mark its reading time. The mission, the HUD and the route planner ask it; precision is untouched.
- **The panel.** Sixteen bars, always. In mission 10 the jam takes them from 12 to none, and the fix brings the 12 back.
- **The card.** `scripts/datum/titlecard.lua`, sent only by the basement's stairs. Two faults were found by the campaign probe and fixed: loading the ground puts the engine in a mode of its own, which the card took for Esc and closed after 0.2 to 1.3 s; and the briefing opened over it. The lines now wait for the ground, and the briefing for the card.

| Check | How |
| --- | --- |
| TW01, TW02, TW05, TW07 | `tests/sky_spec.lua`: the table, the refused skies, a mark in the open and one under trees timed to a tenth of a second, the bars and the entries. |
| TW02 in the engine | `--campaign --load`: in mission 2 the open marks are accepted at 2 s and those under trees still counting, with “/ 2.5 s” on the bar. |
| TW03 | The baselines and grades of every mission's own tests, unchanged. |
| TW04 | `tests/hard_routes_spec.lua` and CI's route probes, with the longer readings. |
| TW05 | `--divide B101` (`rtk-jammed`, `no-satellites`, `fix-back`) and `--watchpost B51` (`satellites`). |
| TW06 | `--campaign --load` in both languages: `card-relay-01` to `card-watchpost-05`, each held 3 s, and none after (`cards-end`); `--watchpost B51`: none in a mission on its own (`no-card`). |
| TW07 | The same run: each visit's journal opens at its new entry. |
| TW08 | A campaign save from before C6.10 loads and goes on, with its mission's count. It keeps the entries it had. |

Captures: `specs/evidence/c6/twilight.jpg`.

## C7.1 The bestiary's numbers and bullets (29 December 2026)

[The bestiary](bestiary.md) begins with what it needs before any new creature.

- **C7.1a, the numbers.** Each kind's own are in `specs/fixtures/bestiary.json`, read through `P.stat` in `domain/perils.lua`. The ant is fast and weak, the wasp as it was.
- **C7.1b, the bullets.** Four in the pack, and the rest in [bags](bestiary.md#the-bags). `domain/supply.lua` has the rules, `scripts/datum/supply.lua` places the bags when a mission is loaded and swaps each for its open model once searched, `tools/gen_props.py` makes both models.
- **C7.1c, how many.** The [packs](bestiary.md#the-ant) of ants and the numbers in missions 2 to 8, with the kinds built so far.
  - A follower is a patrol with `pack`: the first ant's loop, moved about 3 m. `domain/creature.lua` keeps it at its place by the first one, and `scripts/datum/encounter.lua` passes on who patrols and who has seen the Surveyor.
  - **Turns to strike.** At first each ant only waited a while after another's blow. Two that waited together then struck together. Now the encounter gives the turns, to the one that has been within reach the longest.
  - **Sides.** In the first captures two ants stood in one another beside the Surveyor. Now each goes round to a side of its own (`C.packSide`) and turns to the Surveyor before it waits for its turn. The engine's AI turns an actor only where it walks, so the ant's script turns that off for the while and turns it itself, as Kauê's does.
  - **Keeping pace.** The quarry's pack strayed 8 m apart in CI, against 3 to 5 m elsewhere, for two reasons. Each new Travel order costs the engine one standing frame, and a follower got one every metre, for a point that moved with the first ant: at the five frames a second of the longest round it lost more than its hurry gave back. A follower now walks its own round, node by node, and takes only its pace from the first ant (`C.leadNode`), so it needs an order per node, and it no longer creeps on past a first one that stands. The second reason was the probe's: after the Surveyor is set down somewhere, the engine starts each creature in its own time, one of them 2 to 3 s after the others with its order in hand. The probe now measures from when a follower has first gathered, still within 7 m, and fails one that never does. `tests/pack_spec.lua` walks every mission's packs at five frames a second with the standing frame.
  - **Stopping short.** The engine ends a walk about 0.6 m short of its goal. An ant sent to its side stopped there, still too near the next one, waited 2.5 s for nothing and struck from 45 to 60 degrees beside it instead of 80: 1.15 to 1.4 m apart, where two bodies touch at about 1.2. Its goal now lies 25 degrees past its side, and `walkTo` orders a walk that has ended anew as soon as its goal moves. In the quarry and the boundary on Survival they stand 1.8 to 2.0 m apart.
  - **The no-kill walk** on Medium foretold each follower by a clock of its own and dropped good plans for the fourth mark. `specs/probe/scripts/route.lua` now tells a follower's lap by its first ant's clock, and finds it 0.3 to 1.5 m from there on most laps.
  - **The way from a refuge.** In the watchpost the wasp, walking away from the refuge, passed 24.4 m from a body, inside the 25 m of WP06, though no patrol does. `C.retreatNode` now takes only a place whose straight way keeps clear, and the mission has a fourth one, north-east of the ridge.
  - **Far patrols stand still** in the engine: it moves only actors within about 100 m of the player. The probe watches the station's from the slope between them, and the orchard's far pack from the ground east of it (`WATCH` and `WATCH_ANT` in `specs/probe/scripts/quarry.lua`).
  - **Where a pack walks** decides whether the Surveyor can still pass. With its followers south of it, C1's pack in Relay Valley closed the way home on Medium; north of it, every part of the survey has its way again. The route search in the tests found it, before any run in the engine.
  - **And how far off it walks.** That search has the ants look straight along their lines. In the engine they look about, most of all at the corners, and three of them left the walk on Medium 521 of its 1033 seconds waiting, with CI's limit at 1200. Replayed with the ants as that run saw them, the fourth mark had no way off unseen at any moment. C1's loop now lies 8 m farther north, clear of the shelter by the pump house, and the same replay comes home at each of the four moments it tries. Three walks in the engine then delivered in 617, 790 and 850 s, without a hit or a shot. They still waited 253 to 309 s: with what the ants had been seen to do by then, the ways past the fourth and fifth marks close for minutes at a time, longest round the pair by P05. `tools/route_replay.lua LEVEL tour LOG` is that replay, and its `MOVE` tries another loop before the ground is made anew.
  - **A corner beside a path** can block it. The loop's first corner, set 1 m higher than the sheltered path 4 m from it, made a bank the Surveyor could not run up, and all three walks stopped there. The corners now have the height the ground already had.
- **Held between two ants.** In CI and in 3 of 11 runs here, the Surveyor of `--perf`'s walk on Hard was held at one spot until its time ran out, with a way open to the south. Two ants touched them, one on either side. The engine lets nobody who touches two others slide past either, except straight along the gap: set down like that, with a run at an angle to the gap, the Surveyor moved less than 0.2 m in 6 s, and a player would have been struck down there. An ant now leaves room (`C.ROOM_M`, `tests/creature_spec.lua`). It could not at first: the engine moves a creature by its animation alone, and the ant and the wasp had none for a step back, so `tools/gen_creature.py` and `tools/gen_winged.py` now make `walkback`. The regular probe sets the ants down at four of the places that held (`squeezed-between-two`): none let the Surveyor go before, and all four do now, within the 6 s.
- **Thrown back at the end of a stride.** With the new group in its file, the probe's ant ran towards the Surveyor for 7 s and came no nearer. The engine reads a clip up to its start plus its length, added in single precision. The run's last key now lay one digit past that, where there is no pose and no place, and each stride ended with the ant back where it had begun. The same digit had been waiting in the townspeople's and Dalva's step back. `tools/rigkit.py` now puts every last key half a millisecond inside its clip, and `tools/check_assets.py` fails on one that lies past the end.
- **A probe that measured wrong.** The regular probe's walk was read as 1.54 to 1.65 m/s and failed now and then. In OpenMW a position that a script reads belongs to the frame before, so with uneven frames the last frame's time was counted against the wrong distance. `specs/probe/scripts/probe.lua` now gives each position the clock it belongs to, and reads 1.598 m/s for a walk of 1.6. The tolerance is the same 3%.
- **Three ways to never end a chase, or never begin one**, met in CI on 30 December and each repeated in the engine before it was mended:
  - *Held on the way.* An ant that had lost the Surveyor ran on to where it last saw them, and one that could not come within a metre of there pursued for ever. It now searches from where it is held (`domain/creature.lua`, `tests/creature_spec.lua`).
  - *Beyond the cells in play.* An actor's script stops with it, about 100 m from the player, in whatever it was doing. The station's probe led the Surveyor away to the north while the pack stood at the south end of its loop, and called the chase unending. It now leaves 65 m towards the refuge. Fourteen chases in one run, down to 96 m south of the refuge, all ended within 2.6 s.
  - *A heading that did not hold.* A walking creature that a script sets down elsewhere sometimes keeps the heading of its walk, whatever rotation the script gave it; one that stands takes the new one. The regular probe set an ant down facing the Surveyor, all its next nodes 76 to 88° aside, and set it down again every second until it saw them. At CI's 0.085 to 0.095 s a frame that took 1 to 15 times, and 8 of 40 rounds ran out of their 15 s. On the other side of the refuge the ant's nodes lie the Surveyor's way, and 66 rounds of 66 needed one. In the game a creature is only set down on its patrol, where any heading will do.

| Check | How |
| --- | --- |
| BE01, the bullets | `tests/supply_spec.lua`: every mission's pack and bags against the bestiary's table. |
| BE02, and BE03 for the two kinds built | `tests/bestiary_spec.lua`; in the engine the regular probe (one bullet ends an ant on Medium), `--mission1 --level medium`, `--quarry B31` on Medium and Survival. |
| BE13 | `tests/supply_spec.lua`: once each, a restore, a save, a save from before. In the engine, in every mission from 3 to 8 (`bag-…`, `bag-line-…`, `bag-empty-…`, `bags-restored`): on Easy from its first mark, and in mission 5 on Medium. |
| BE01, the creatures | `tests/pack_spec.lua`: every mission's packs and lone creatures, on every level. |
| BE12 | `tests/hard_routes_spec.lua`: a way without being noticed through missions 3 to 8 on Medium too, a pack walking together; `tests/route_spec.lua`: Relay Valley's on Medium. |
| BE18 | `tests/creature_spec.lua`; in the engine the regular probe (`squeezed-between-two`). |
| BE14 | `tests/pack_spec.lua`; in the engine `--quarry B31` and each later mission on Medium, Hard and Survival (`pack-together-…`, `pack-called-…`, `pack-turns-…`, `pack-sides-…`). |
| WP06, walking away | `tests/watchpost_spec.lua`: from every 10 m of the map, whichever places the Surveyor sees; in the engine `crew-clear`. |
| F07 | `--route` on Medium and Hard, below. |

**The no-kill walk with the packs.** On Medium the survey was delivered in 697 s without a hit (`escapes=2 incapacitations=0 hurt=0 rounds=4/4 delivery=true`). On Hard it was delivered too, without a blow or a shot, but after being knocked out once (`ok=false level=hard seconds=2454 escapes=6 dodges=13 incapacitations=1 rounds=4/4 delivery=true`). Chased from P04 by a pair, the Surveyor ran through the ground of two packs, and seven of the level's eight ants were after them when they fell, with three marks lost. Before the packs, Hard passed at the first try in some runs and not in others. The unit tests' search does find a way unnoticed on Hard and Survival, so the way is there, and it is narrow. Whether seven at once is too many on Hard is for the first playtest to say.

Captures: `specs/evidence/c7/bags.jpg`, `specs/evidence/c7/packs.jpg`.

## C7.2 The ant and the wasp, rebuilt (29 December 2026)

The owner found the creatures poor, and they were: chains of ellipsoids over a skeleton, one of each. [Both are sculpted again](bestiary.md#how-they-look), three looks each.

- **The bodies.** `tools/gen_bugs.py` builds them from the shapes in `tools/sculptkit.py`: tubes that swell and narrow, overlapping plates with a lip and breaks, faceted eyes, bristles, torn wings with veins. It writes one piece per bone, look and material to `tools/bugs/ant.json` and `wasp.json`, and the shell textures, with cracks, pits, stains, dust and pale worn edges.
- **The rig stays.** `tools/gen_creature.py` and `tools/gen_winged.py` put the pieces on the skeletons they had, with the same keys and sockets, so nothing in the game's rules or in the probes' timing changes.
- **They had leaned backwards since the first ant**, in the run and in the strike, and forwards when hit: the same slip of the rig's signs that Kauê had until C6.8. `upright` in `tools/gen_creature.py` now turns the back, neck and head over for every pose, the people's and the creatures' alike.
- **Weight.** About 16,000 triangles for an ant and 18,000 for a wasp, up from about 7,000 each. The engine skins every point on the processor, so points that agree are now shared (`rigkit.collada(shared=True)`): 12,000 to 14,000 points, against 20,600 before.
- **Looks.** Each is a creature record of its own (`ds_mutant_ant`, `_b`, `_c`; `ds_winged_mutant` and its two), with its size in the record's scale. `P.look` in `domain/perils.lua` chooses by the patrol's ID, so nothing is saved, and the ants of a pack take the looks in turn.
- **What the pictures corrected.** The first colours were too bright for something long dead. The ant's jaws closed into a beak, and are now two short toothed sickles that stand apart.

| Check | How |
| --- | --- |
| BE15 | `tests/bestiary_spec.lua`: every patrol of missions 2 to 8 has one look, no two alike in a pack, and each look is met. In the engine each mission's probe checks every creature's record (`species`, `pack-look-…`, `stats-…`). |
| The models | `tools/gen_bugs.py --check` builds them again and compares. The generators' own checks: every point on the skin of its bones, the sockets and the keys. |
| In the game | The regular probe (`DATUM_ANT`, `DATUM_WINGED`), `--quarry B31` on Medium and Survival. |

Captures, in the studio of the wiki's portraits: `specs/evidence/c7/ant-and-wasp.jpg`.

## C7.3 The ladybug, the bee, the cricket and the fly (30 December 2026)

Four kinds more, two of them on the ant's pattern and two with a way of their own ([the cast](bestiary.md#the-cast)).

- **The leap, tried first.** OpenMW gives a creature no leap. The cricket's is made as the Surveyor's dodge is: for 0.7 s the creature's script takes its controls from the engine's AI, runs it straight at the point the domain names, at whatever speed covers the way in that time, and the `leap` animation carries the body up and over while the root stays on the ground. What stops a walk stops a leap, and nothing falls through the ground.
- **A trap in the priorities.** While any animation plays at `Scripted` priority, the engine holds an actor still. The gathering plays at that priority, so it is cancelled on the step the leap begins, and the leap plays at `Hit`, on the body and arms alone, over the run whose motion carries it.
- **A rig for it.** The cricket walks on six legs. The engine's blend masks go by the biped's bone names, so each of its bones but the root bears one of the trunk's or the arms' names: that way the whole body, legs and all, follows the leap and not the run beneath.
- **Whom a leap lands on.** The blow was first judged from where the cricket's body was when the leap's time was up. At ten frames a second the body is then still about 2 m behind, and a Surveyor who had not moved at all was missed. The probe had passed that as a dodge, without asking whether there had been one. The blow now goes by where the leap comes down, unless something stopped the body more than 2.5 m short of it (`C.LEAP_LAG_M`), and the probe measures the dodge.
- **It turns as it rests.** One who stepped aside stood 2.9 m away and out of its sight, and it searched for them for 8 s. It now turns to them while it rests.
- **A pack that left one behind.** In the orchard on Survival one ant struck at the Surveyor while the other stood 6 m off with its back turned: it had lost them, and the call to the pack went out only at the first sighting. Every blow calls the others now.
- **Feet on the ground.** The first walks sank 10 to 18 cm, since a new body's legs are not the ant's. The root's height now comes from the pose's lowest point, frame by frame (`grounded` in `tools/gen_creature.py`), for the four of them.
- **The sting.** A bee's blow says it is a sting. The Surveyor's script, which alone knows whether they dodged, answers that it hurt, and only then does the bee fall.
- **The smell.** Each fly tells the Surveyor's script while they are within its reach; that script does the harm, once a second whoever tells it, so two flies are no worse than one. `scripts/datum/smell.lua` draws the green, as the jam's haze is drawn, with its own setting; the HUD shows the icon and the word whatever the setting.
- **Creatures that stand at first.** On a busy machine the quarry's first wasp stood 34 s to over 50 s after the start with its order in hand, 137 m from the Surveyor, and then walked as it should at 150 m. In OpenMW's source (`AiPackage::pathTo`, `PathFinder::buildPath`) a creature finds no path until the navigation mesh under it is built, and the engine builds that around the player outwards. So it is a matter of the first minute and of the far ones only, out of anyone's sight. The probe now starts its watch once the patrols walk.
- **One size for the engine.** It builds a navigation mesh for each size of creature there is, so these kinds share one collision box (0.6 × 0.6 × 1.95 m), the cricket too, though it is lower. That also favours the player: in the air its body rises, and the box, which takes the bullets, stays on the ground.
- **A dodge at eight frames a second.** With three engines on the machine a frame lasted 0.15 s. The dodge began two frames after the key, and the wasp's blow landed first, once in the 22 runs on Medium that got that far. The probe on Hard had known this since C6.1 and tried again, up to five times; on Medium it now does the same. The exact moments are the unit tests' to check.
- **Voices.** The bee hums and the fly buzzes for as long as they live, in loops of 2 s; the cricket chirps every 1.5 s and stops as it gathers itself. A probe normally runs with the sound off, where nothing ever plays, so the creature probes on Medium now play to OpenAL's null device and can ask whether a creature is heard.
- **The route search** (`domain/route.lua`) knows a kind's own pace on patrol, and counts anyone within a fly's smell as noticed. It also counts the first footfall of a run now: a second look over a found way showed a ladybug 14.8 m off that would have heard one start, at 15 m.

| Check | How |
| --- | --- |
| BE05 | `--orchard B61` on Medium: H61 comes at a hum, stings a Surveyor who stands still for 45 of 45, and falls dead 0.2 s later. Its health and its look are its kind's. |
| BE06 | `--quarry B31` on Medium: C31 chirps on its round. It gathers itself, leaps 5.8 m in 0.70 s and misses a Surveyor who dodged 2.7 m aside. It leaps again at one who stands still and takes 25 of 25. No chirp sounds from the gathering to the landing, and one strike of the facão ends it. |
| BE07 | `--flats B41` on Medium: F41 heard as it comes; inside its smell the icon and FOUL SMELL, the green at its full, and 20 health gone in 4.3 s. With the green off the picture is as before and the word still there. Past 6 m the health stands still. The smell ends with the fly. |
| BE01, BE02, BE15 | Each mission's probe checks every creature's kind, record and health (`kind-…` on Medium, `stats-…` on Hard and Survival); `tests/pack_spec.lua` the numbers of each mission. |
| BE03 | The same probes' `kept-out`: no creature stood in a refuge or on ground too bright for it. The leap's edge is `tests/conduct_spec.lua`'s. |
| BE12 | `tests/hard_routes_spec.lua`: a way without being noticed through missions 1 and 3 to 8, on Medium and Survival. |

Captures: `specs/evidence/c7/ladybug-bee-cricket-fly.jpg` in the studio of the wiki's portraits, `specs/evidence/c7/smell.jpg` on the reed flats, with the green and without.

## C7.4 The termite and the cockroach (30 December 2026)

One that knows nothing but steps, and one that never forgets ([the cast](bestiary.md#the-cast)).

- **A creature without eyes.** The termite has no sight in the rules at all: `domain/creature.lua` gives it the step it felt last and the touch of whoever is within 1.5 m. From how far it feels a run, a walk, a dodge or a cut are its kind's numbers (`feelRunM`, `feelWalkM`, `feelNearM` in `specs/fixtures/bestiary.json`), and `F.hears` in `domain/field.lua` takes the kind, where all of them once shared one ear.
- **A creature that endures more light.** The tolerance was the level's, the same for all. `P.creatureMayEnter`, the edge a chase stops at and the walk back from the refuge now take the kind, so the cockroach stands in the bright ring on Medium while an ant beside it stops at the ring's edge.
- **A body too wide for the others' size.** The engine builds a navigation mesh for each size of creature. Up to C7.3 every kind shared one, 0.6 m wide, in which a cockroach would have walked its shoulders through walls. It has its own, 1.0 × 1.0 × 2.2 m, and the engine builds a second mesh in the missions that have one.
- **Knocks that stand it still.** An animation at `Scripted` priority holds an actor where it is (C7.3). The termite's knocking uses that on purpose: it stops, bows and knocks. A step felt in the middle of it cancels the animation, or it would finish its knocking before it came.
- **The attack's kinds.** Over the bridge of mission 9 the creatures come in the order of `attack.levels.*.stream`, and the cockroach by the clock. The ants and the wasps keep the attack's own numbers, the others have their kind's. How many are alive at once is unchanged.
- **A probe that led too well.** Its Surveyor, led down before the cockroach to show that it follows, was set inside the refuge on the last step, where the cockroach rightly gave up. It now stops 3 m short of the light.
- **A probe that waited too little.** After a chase a creature walks to a hiding place, and heeds nothing on the way. The cockroach, at 1.2 m/s, needs up to 209 s for the farthest one. The probe waited 90 s before it lured it again, enough only for the quicker kinds and the nearer places. It waits for as long as that walk takes now.
- **A round that began in a wall.** The station's termite never left its place on Hard and Survival: the first point of its round lay inside the laboratory. The point has moved, and `tools/check_patrols.py`, a CI step, now holds every point of every round at least 1 m from anything solid.
- **Solid where nothing should be.** Going round the boundary's refuge, the cockroach was led up to 0.9 m inside its light. The 24 stakes stand right on that edge, and a body a metre wide ran into every one; the engine took it past on the inner side. The stakes were never meant to stop anyone, nor were shrubs, reeds and marks, but the engine gives a mesh that has no collision node the shape of all its triangles. It had stopped the Surveyor at them too since the first valley. `Mesh.passable` in `tools/meshkit.py` now leaves such a mesh a small box underground, `tools/check_patrols.py` fails on the next one, and the regular probe walks through a stake and a shrub (`DATUM_COLLIDE through-…`).
- **Through the refuge's edge.** A creature on its way round the refuge walked towards a point pushed out from the line it could not take. From close to the edge that way cut the circle: the boundary's cockroach came 2.3 m inside it on Survival. Now it goes by the line from where it stands that only touches the edge. A test walks an ant and a cockroach round from every side, and fails with the old way.

| Check | How |
| --- | --- |
| BE04 | `--station B71` on Medium: U71 comes knocking along its round, passes 3.5 m from a Surveyor who stands still, and goes on. At a run behind it, it answers with a roll and comes. It feels about where the last step fell, 6 m from a Surveyor who has not moved since, strikes nobody and gives up. `tests/conduct_spec.lua` has the rest: each noise's reach, the touch, the refuge's ground. |
| BE10 | The same run: G71 hisses on sighting and in its wind-up, misses a Surveyor who dodges, and follows one who keeps up to 32 m ahead, farther than it can see, down to the refuge. There it turns away. |
| BE01, BE02, BE15 | Each mission's probe checks every creature's kind, record and health; `tests/pack_spec.lua` the numbers of each mission, `tests/breach_spec.lua` the attack's. |
| BE03 | The same probes' `kept-out`, each kind by its own tolerance. |
| BE12 | `tests/hard_routes_spec.lua`, with the termite's reach for steps and the cockroach's sight. |

Captures: `specs/evidence/c7/termite-cockroach.jpg`, in the studio and at the station.

## C7.5 The mantis and the butterfly (30 December 2026)

The two that harm nobody ([the mantis](bestiary.md#the-mantis), [the butterfly](bestiary.md#the-butterfly)).

- **A list of their own.** They are `layout.harmless` in a mission's fixture, not patrols, and `domain/harmless.lua` moves them, not `domain/creature.lua`. So they are there on Easy too, no rule about numbers, levels, stealth or the no-kill way counts them, and no event of theirs reaches the mission. That is how the game keeps silent about the butterfly: there is nothing to tell it.
- **Never where a blow falls.** `bystander.lua` adds a damage handler after the engine's, so its own is asked first and ends the matter there: the mantis loses no health and shows no blood. A shot is asked for its direction, and one within a few degrees of the mantis starts its leap. The leap is the cricket's (C7.3), and the spot it goes to is on this side of the Surveyor, never past them.
- **Off the way by the data.** `domain/validate.lua` refuses a mission whose mantis has a spot, or whose butterfly turns a corner, inside the refuge's rings or within 10 m of a mark. `tests/harmless_spec.lua` holds the places of the five missions to the clues, the bags and the ways between the marks as well.
- **A leap is a leap.** A mantis struck a step after it had set out from a spot leapt back to that same spot, 0.7 m, and stayed within reach of the blade. It now takes a spot at least 4 m off: one farther from the Surveyor than it stands, or else one still 9 m from them. It hops to a nearer one only where there is neither (under one leap in fifty). BE08 strikes it a step after it has set out.
- **Not there before it has set out.** A walk that gets no farther counts as arrived, so that nothing pushes at a rock for ever. But the engine lets nobody walk until it has the ground's paths, up to a minute after a mission loads, and the butterfly ticked off corner after corner where it stood, then cut across its round. Such a stop counts only once it has moved since the game put it there.
- **Torn, not scattered.** What is left of the butterfly's wings hangs from their roots or their leading edges; scraps held by nothing are gone (`loose` in `sculptkit.wing`).
- **The lament gives way.** The voice is stopped on the frame of the blow, and the last sound plays on the body for its 5.6 s. Both are made in `tools/gen_audio.py` out of one voice and air, without samples.
- **The last sound's second making.** The first settled into four tones like an organ's, and the owner sent it back. Of three new ones the owner took the one whose wings open, but heard a fly in it. Its eleven strokes in two seconds made the sound flutter 15 to 40 times a second, twice as strongly as the fly's own buzz does, and a breath close to the voice's note rubbed against it. Five slow swells of broad, soft air took their place. `LAST_STROKES` in `tools/gen_audio.py` times them, and the butterfly's fall in `tools/gen_harmless.py` beats its wings on the same times.
- **Voices in the probe.** The creature probes on Easy now play their voices to OpenAL's null device, as Medium's do since C7.3, or a lament could not be told from a silence.

| Check | How |
| --- | --- |
| BE08 | `--flats B41` on Easy: M41 comes no nearer than 9 m, dances there and whets. A shot at it and a strike beside it find it leaping 11 m in 0.8 s. No health lost on either side, off the marks throughout, and nothing said. `tests/harmless_spec.lua` tries every spot of both mantises against Surveyors all round them. |
| BE09 | `--quarry B31` on Easy: Y31 laments three times while it is watched, keeps to its round and turns to nobody, falls to one blow with the last sound and no lament after it. No line on the HUD, no event and no offer follow. |

Captures: `specs/evidence/c7/mantis-butterfly.jpg`, in the studio and in the two missions.

## C7.6 Crouching and hiding places (30 December 2026)

[Both](encounter-tuning.md#crouching-and-hiding-places) are for every mission, and the Rhinoceros Bug's needs them.

- **The engine's own sneaking** is the crouch: its key held, its pace, its clips. `domain/field.lua` has the numbers, and `domain/creature.lua` looks for lower eyes and hears a softer step.
- **A crouch that shows.** The template's sneaking clips hardly bend the knees. `tools/gen_crouch.py` makes new ones on the same skeleton, with the hips low and the legs solved to feet that stand on the ground, and keeps what the arms do with bare hands, the facão and the pistol. The player's record names this rig, and the engine takes every other clip from the template's file.
- **Gaps that let the Surveyor through and nothing else.** The engine moves actors as boxes that never turn: the Surveyor's is 0.38 m wide and the smallest creature's 0.60 m. A gap of 0.50 m is wide enough for the one and too narrow for the others, as long as the shelter stands square to the map, so `domain/validate.lua` takes only quarter turns. `domain/hide.lua` has the plan, and `tools/gen_hides.py` builds the three models on it.
- **High enough on a slope.** The shelters stand level and the ground does not. In Relay Valley it rises 0.2 m from one end to the other, which left 1.97 m under the second gap's head for a Surveyor whose box is 1.98 m tall: in by one gap, and stuck in the other. Three more shelters had such a gap. The heads are now 2.35 m up, and `tools/check_patrols.py` asks for 2.1 m over the highest ground in every gap.
- **No order without a way.** No walk leads a creature to someone in a shelter, so none is ordered. In there the Surveyor counts as out of reach, and whoever hunts them is sent to a gap instead and waits.
- **No fix under a roof.** At first the receiver kept its solution in a shelter. Then the roof counted as thick cover, and within 100 m of the base that still gives a usable solution: a picture of the boundary's shed showed it. A roof is now a class of cover of its own (`S.ROOF_CLASS`), under which no base is near enough.
- **Away from the flies.** In the boundary the shelter stood 5 m from a fly's round, and its smell brought down a Surveyor who had just waited out an ant. The validator now asks for 10 m, as from a mark.

| Check | How |
| --- | --- |
| BE16 | `tests/field_spec.lua`, `tests/creature_spec.lua`; in the engine the regular probe (`DATUM_CROUCH`): the pace, unseen crouched at 20 m and seen upright there, seen crouched at 13 m, unseen crouched behind a dry-stone wall and seen upright over it. |
| BE17 | `tests/hide_spec.lua`: every kind against every shelter; in the engine `--quarry B31` and each later mission on Medium (`hide-in-…`, `hide-out-of-reach-…`, `hide-left-alone-…`, `hide-out-…`), and the station's cockroach (`hide-waits-…`, `hide-round-…`). |

Captures: `specs/evidence/c7/crouching-and-hiding.jpg`, the hunters at the gaps from within and from without.

## C7.7 The Rhinoceros Bug and the open job (31 December 2026)

[The open job](sawmill.md) brings [one kind more](bestiary.md#the-rhinoceros-bug), 3.6 m tall, that sleeps until something wakes it and that nothing in the pack harms.

- **Necks and heads that never moved.** On all fours its back tips 64° forward and its head comes up again, so that the horn leads. In the studio the horn dragged along the ground instead. The engine puts every channel of a bone named `neck`, `head`, `chest` or `groin` in the torso's blend mask (`components/resource/keyframemanager.cpp`), and it moves that mask from a bone called `Bip01 Spine1`. No skeleton of ours has one, so in the engine no neck or head of our models had ever moved, whatever their animations say: the insects', Kauê's and the people's. `rigkit.collada` can now give those bones another id, and the Rhinoceros Bug was the first to use it. The other models followed in [C7.8](#c78-the-heads-move-1-january-2027).
- **Its conduct is in the domain** (`domain/creature.lua`, `tests/rhinoceros_spec.lua`): asleep, woken, by its road to where the reading was taken, the roar, the charge, one blow, the wait at a gap. On every level a whole sidestep escapes the blow wherever in its wind-up it falls. That is a test, and the engine's part of it is that the Surveyor's dodge covers its 2.5 m beside the creature's bulk.
- **The yard in two cells by two.** A creature's script runs only within the cells round the player, 117 m to a side. The other missions' origins are the middle of a cell, and with that the creature would have stopped thinking on the far side of the yard. The sawmill's origin is off the middle, so that the whole yard is active from anywhere in it.
- **The hollow stays open.** The lair is part of the land, on the land's 2 m grid. `tools/gen_valley.py` fails unless the way out of the hollow is level and the sawdust stands over 2 m high round its other sides.
- **What it needs to pass.** `tools/check_patrols.py` holds its round, its bed and every mark's surroundings to its size: 1.6 m free to each side of its way, up to 3.5 m high. Whatever the others walk under stops this one.
- **The uncle's things follow the state.** They are not props of the addon but objects that `scripts/datum/lastjob.lua` puts there while the mission's state has them, so a restore, a load and a change of mission need no case of their own.
- **A name on a tooltip in both languages.** The engine's tooltip shows a record's name, and the addon has one language. The keepsake's record is made when the game runs, from the addon's, with the text of the string table.
- **The register's stroke.** The engine's Lua UI has no struck text. A line of the paper's muted colour is drawn through the row, as long as its text.
- **The basement was not always a refuge.** Indoors the Surveyor counted as at the last mission's base mark. After a base chosen in the open (the quarry's B32, the boundary's B82), the HUD in the basement said that they were exposed, a quick save was refused and nothing healed. They now count as in the middle of the refuge, and the campaign's probe checks the sign and the save on every visit (BA06).
- **Sounds in its probe.** The creature is heard before it is seen, so `--sawmill` plays its sounds to OpenAL's null device on every level and checks that it breathes asleep and roars as it rises.

`tools/omw_probe.sh --sawmill B111 [--level LEVEL]` plays one attempt from a new game, on every level, and CI runs it on Easy in Portuguese and on Medium and Survival in English:

| Check | How |
| --- | --- |
| OJ02 | It lies in the hollow, breathing. A walk past it at 11 m changes nothing. |
| OJ03, OJ04 | The tripod and the pouch stand on V01, and the first line comes from 8 m. The reading is accepted with 6 rounds in the pack, the things are gone, the two lines follow each other, then the last one. It roars, rises, comes to within 5 m of V01 in about 30 s and goes on its round. |
| OJ05 | Two shots and a strike: its health is what it was, and it comes. |
| OJ06 | A dodge in the wind-up leaves the Surveyor whole. Standing still brings them down from full health to the base's checkpoint, with the creature asleep, the things back on V01 and 4 rounds; the second reading of V01 gives them again. |
| OJ07 | In by the gap of a log stack, the shed and a container with it behind. It comes to the gap and stands 0.85 m outside the wall at the nearest, 3.2 m from the middle where its blow reaches 2.6 m. It waits, searches and goes back to its round, and the Surveyor walks out. |
| OJ08 | The four marks, both clues and the report: V01, V02 and V04 GOOD, V03 USABLE, 311.3 m of fence, and the debrief's last three lines. |

The campaign's probe takes the job after mission 7: two commissions in the window (OJ01), the job picked and surveyed on Easy, the same visit afterwards with the keepsake, the entry and the line struck through (OJ09), and 6, 14 and 8 rounds in missions 8, 9 and 10 (OJ10). The legend (OJ11) is in the campaign's, the orchard's and the station's probes.

Captures: `specs/evidence/c7/rhinoceros-bug.jpg`, in the studio, and `specs/evidence/c7/open-job.jpg`, at the sawmill.

## C7.8 The heads move (1 January 2027)

The owner saw the same movements with the head as the engine held it and with the head free, and chose to free [everyone's](bestiary.md#how-they-look) (Q49).

- **Which models.** `rigkit.collada` gives the bones `neck`, `head`, `chest` and `groin` an id of their own (`own_head`, `own_neck`) whenever the skeleton has no `Bip01 Spine1`, so no generator has to ask for it: the ant, the wasp, the ladybug, the bee, the fly, the termite, the cockroach and the butterfly in all their looks, Kauê with and without his shield, Dalva, the soldier and the people of the lower quarter. The cricket and the mantis have that bone, for the leap and the dance, and their heads have moved from the start. The Surveyor's figure is another file's (`ds_player.dae`) and stays as it was.
- **No clip was changed.** The heads now do what the clips have said since each model was made. Every kind was filmed in the engine standing, hit and falling, held and free: the necks stay closed at the widest angle (the ant's 63°, as it falls), and a fallen head lies on the ground with the body. Two poses gained what they were made for: the termite's knock brings its jaws down to the ground, and the people who kneel bow their heads.
- **What keeps it so.** `tools/check_assets.py` fails on a rig in `content/` with a bone that the engine would hold still.

Captures: `specs/evidence/c7/heads.jpg`, five of them hit and fallen, with the head held and free.

## C7.9 The dodge at any frame rate (1 January 2027)

The fight with Kauê on a very slow machine had shown dodges that were not 2.5 m long. The owner chose to measure them and make every one [the same](encounter-tuning.md) (Q50).

- **The fault.** The player script planned each frame of the dodge in `onUpdate`. The engine runs that beside the frame's own movement, so the Speed set there moves the player only in the next frame, whose length is not known yet. The frame of the key press moved as well, without being counted, and at a pace that depended on the gait: a run out of a run, a walk from standing. So a dodge out of a run went furthest, and further the slower the frames.
- **The repair.** The dodge is planned in `onFrame`, which runs after the keys and before the movement of the same frame, with that frame's own length. The press's frame is the first one planned. `F.dodgeDrive` (`domain/field.lua`) gives what to ask of the engine: the Speed for the pace wanted, higher in a first frame that the engine still walks, and the move key held only part of the way for a last frame slower than a run, because a Speed below 0 counts as 0.
- **The measure.** `tools/omw_probe.sh --dodge FPS` holds the engine to that many frames a second and makes 36 dodges: each direction from standing, out of a walk, a run and a crouched walk, and with one frame of the dodge held up to about 0.17 s. The engine moves in steps of a sixtieth of a second, 0.12 m at the dodge's pace, and each dodge must be within two of them of 2.5 m.

| Frames a second | Before: shortest to longest | Out of a run, before | Now: shortest to longest |
| --- | --- | --- | --- |
| 10 | 2.65 to 3.44 m | 3.22 to 3.29 m | 2.48 to 2.56 m |
| 20 | 2.46 to 2.88 m | 2.88 m | 2.48 to 2.59 m |
| 30 | 2.08 to 2.81 m | 2.79 to 2.81 m | 2.41 to 2.57 m |
| 60 (52 reached here) | 2.44 to 2.78 m | 2.58 to 2.78 m | 2.43 to 2.60 m |

It lasts 0.30 to 0.37 s with even frames, as before, and its 0.25 s without harm, its cooldown and its noise are unchanged. The regular probe now asks for the same 0.24 m in place of a whole frame's distance, and dodges to the right as well. CI runs `--dodge` at 20, 30 and 60.

## C7.10 The leaps at any frame rate (1 January 2027)

The cricket's and the mantis's leaps are made as the dodge was before C7.9: a speed set in one frame moves the body in the next. The owner asked for the same measurement (Q50). They needed no repair.

- **Why not.** A leap counts each frame one frame early, and at even frames that comes out the same in the end. The dodge's fault was the frame of the key press, moved and not counted; a leap has no such frame, because nothing moves before its first order is counted.
- **The measure.** `tools/omw_probe.sh --leap FPS` puts a cricket and a mantis in the clearing and has each leap 19 times: 2.5, 5.5 and 8 m for the cricket, 4, 9 and 14 m for the mantis, which also starts turned aside and turned away; ten of them with a frame held up to about 0.17 s, at five moments of the leap. They go by the game's own rule, now in one place for both (`domain/leap.lua`), and the game's own way of moving (`walker.lua`).

| Frames a second | Even frames: farthest from its place | Cricket, a frame held up | Mantis, a frame held up |
| --- | --- | --- | --- |
| 10 | 0.00 m | 0.76 m too far | 1.56 m too far |
| 20 | 0.00 m | 0.57 m | 2.33 m |
| 30 | 0.00 m | 0.57 m | 2.72 m |
| 60 | 0.20 m | 0.76 m | 2.72 m |

- **What a stutter does.** Only one in the last instant shows: the last order goes on for as long as that frame lasts, and the body comes to rest farther on. The cricket ends up to 0.76 m nearer the Surveyor than it meant to, but whom it hits goes by where it meant to come down, so a step aside that was enough is still enough. The mantis, twice as fast, ends up to 2.7 m past its spot, hurts nobody, and walks back to it.
- **Whom it lands on.** When its time is up the body is still on its way, and one more than 2.5 m behind counts as stopped by something (`C.LEAP_LAG_M`). The cricket was never more than 1.76 m behind, from 7 to 60 frames a second and with a frame held up just before the end, so one that lands on someone does not count as a miss.
- **What keeps it so.** CI runs `--leap` at 20, 30 and 60. Each leap must come down within two of the engine's steps of its place, and a held-up frame may carry it on by no more than that frame's extra length. `tests/leap_spec.lua` asks the same of the rule alone, from 7 to 144 frames a second.

The first runs had the mantis stop 2 to 7 m short every time: its lane in the clearing ran into something solid. On free ground it came down in its place.

## C7.12 Low leaps (1 January 2027)

The owner saw a hole in the plot: a cricket that jumps high could get over a Carbolife fence ([Q52](open-questions.md#decided)). To the engine no creature ever left the ground, so none could cross one. But the leap looked as if it could.

| | Feet over the ground, at most | Body above where it stands |
| --- | --- | --- |
| Cricket, before | 1.31 m | 1.50 m |
| Cricket, now | 0.30 m | 0.20 m |
| Mantis, before | 1.32 m | 1.05 m |
| Mantis, now | 0.29 m | 0.12 m |
| The strip on the fence of mission 9 | 0.86 to 0.98 m | |

- **The cricket** goes off its hind legs with its body level, its leaping legs half straight behind it and the middle ones drawn up, and lands on all six.
- **The mantis** skims: its legs are drawn up behind it, its cases thrown open.
- **What stays.** Length, time in the air, blow and the sounds are as they were, so nothing in the fights changes.
- **What keeps it so.** `G.leap_problems` (`tools/gen_creature.py`) measures both leaps whenever the models are made or checked, and fails if the feet rise above 0.31 m or the body rises more than that.

## C7.11 The snares (1 January 2027)

![The four kinds of snare: set, sprung, and in the field](evidence/c7/snares.jpg)

The rules for spotting and disarming a snare had been in the domain and its tests since M4b.2. In the game three things were missing: a spotted snare was not drawn, a shot at one did nothing, and the key E never offered to disarm one. Disarming by hand had passed its tests and never worked for a player.

| Part | How | Measured (`tools/omw_probe.sh --snares`) |
| --- | --- | --- |
| The looks | `tools/gen_snares.py` makes the [four kinds](difficulty.md#how-a-snare-looks), each set and sprung. | 1,500 to 4,200 triangles each. |
| What shows | `domain/snares.lua` says which snares show, and how; `scripts/datum/snares.lua` draws them, leant with the slope. | Nothing at the site until the hunch warns; then its kind, in its place. Sprung after a shot, a hand or a foot. All gone outside Survival. |
| The shot | The engine tells scripts only of rounds that hit the living. When a round leaves the pistol, the player's script takes the line through the middle of the view and asks `Sn.struck` whether it passes a snare that is set; a ray then looks for anything solid, or anybody, before it. | A round 1.6 m aside does nothing. One at the snare disarms it, from 2.6 m and from 12 m. One into the ground before it does nothing. |
| The hand | `M.surveyAction` offers Disarm within 2.0 m of a spotted snare that is still set. Its refusals use their own words, not those of an observation. | Disarmed in 5 s with E. |

- **One shot, four keys.** The engine read the text key `shoot release` four times for each shot, once for each part of the body that it moves, so each shot made its noise four times over. Nothing counted them, but now each shot is taken once.
- **Saves.** A save keeps the snares that show. One made before this has none sprung, and its spotted snares appear when it is loaded.
- **What keeps it so.** CI runs `--snares`.
- **Three checks that went by luck** (`specs/probe/scripts/quarry.lua`). CI failed the missions' probe twice where the snares had no part. Forced to the bad moment, each old check fails as CI did and the new one passes.
  - *The fly's smell (BE07).* The Surveyor was put before the fly by where it had faced half a second earlier, just as it turned a corner of its round, so it walked away. The check now starts with 8 m of a leg to go.
  - *The end of a pack's chase.* It was ended from the refuge, up to 198 m away on the reed flats, where the engine no longer moves the ants (7,168 units, 102 m) and may drop their cell, so the chase could stay open. The Surveyor now leaves them to a place 65 m off. The cockroach's still ends in the refuge, since only that makes it give up.
  - *The cockroach's lead (BE10).* The Surveyor waited for it on a termite's round, and the termite struck them. They now wait where no other creature is within 18 m.
- **The way without a kill or a shot.** The long walk through Relay Valley on Survival passes with the snares drawn: `DATUM_ROUTE done ok=true level=survival seconds=1796 escapes=4 dodges=4 incapacitations=0 lost=0 hurt=0 hunches=3 snared=0 rounds=4/4`.

## C7.14 The journal's list (2 January 2027)

The journal's list [folds](controls-and-hud.md#the-journals-list), and its letters keep their size ([Q54](open-questions.md#decided)). [In the engine](evidence/c7/journal.jpg), in Portuguese, in the basement before mission 10: on the left the longest group scrolled to its end, on the right the other group open, with the page of the first still shown.

- **Before.** With 33 rows at mission 10, each row had shrunk to 13 px and its letters with it.
- **Now.** Fifteen rows of 30 px. *What we know* shows 10 of its 20 or so pages at a time, and everything else stays in view. `tests/journal_spec.lua` tries every mission, and the basement after it, with more pages than a campaign can hold: the rows always fit, and every page can be reached.
- **The wheel.** The engine hands each notch to the player's scripts (`onMouseWheel`), also while a window pauses the game. Its own camera zooms with the wheel only while no window is open, so the two never mix. A notch is two rows.
- **What keeps it so.** `--campaign-end` opens the longest list with the mouse as a player has it, in both languages: the wheel down and up, a click on the bar, the other group's heading, a page of it, the heading again, then J twice, which finds the list as it was left.

## C7.15 How a snare sounds (2 January 2027)

Each of the four kinds now [goes off with a sound of its own](difficulty.md#how-a-snare-sounds) ([Q55](open-questions.md#decided)). The owner heard them, each beside its picture, and approved all four before they went in.

- **Made.** `tools/snare_sounds.py`, without a sample: each thing in a snare is a few ringing filters, pushed by blows, and the air, the leaves and the cloth are noise between two pitches. They are at 32 kHz, twice the other sounds, for the brass and the tin.
- **Played.** `Sn.goesOff` (`domain/snares.lua`) says which events of the mission set a snare off: a catch and a shot, never a hand. `scripts/datum/snares.lua` plays the sound on the sprung snare one frame later, once it is in the world, so it comes from where the snare lies.
- **Measured** in a recording of the game's own sound (`--snares --sound`). The wire, shot from 6 m, matches its file at 0.93 of 1 and the cloth, walked into, at 0.85. The scrap, shot from 12 m, is 5 dB over the music before it. The sapling, disarmed by hand, is nowhere in it.
- **What keeps it so.** CI's `--snares` now runs with the sound on and no sound card. It checks that each kind that goes off is heard once, its own sound alone, that the hand is silent, and that all four files are there.
- **Found on the way: most of the Surveyor's own sounds are missing.** The template's 107 sound records name no file, so the engine plays nothing for the pistol, the facão, steps, landing, swimming, rain, being hurt or a click in a menu. In the same recording the pistol's shot changes nothing. Only the 21 sounds and the music that this project has made are heard.

## Candidate interfaces and required proofs

| Capability and evidence | Smallest runtime experiment | Decision if it fails |
| --- | --- | --- |
| Standalone world and assets. OpenMW-CS supports world records. The upstream docs describe static and animated COLLADA imports. The template includes implicit model settings. | Create one original atmospheric exterior landscape and landmark, collidable survey prop, brush patch, rigged surveyor with backpack and AI-agent-generated animated mutant insect. Import them into a clean profile and walk around them. Inspect textures, orientation, scale, animation keys, collision and log. | Change export preset or rig and repeat on a single asset. Use isolated disposable test geometry for export troubleshooting only; keep the playable landscape atmospheric from the first world milestone. See [asset pipeline](asset-pipeline.md). |
| Input, inventory, activation and HUD. The release documents global Activation, player Controls/Camera, item use and UI. | Walk and run, toggle kit, place a receiver once, sample position, hold a timed occupation and show one reason on the HUD. Verify metre calibration, pause and a normal save/load. Calibration passes when each axis scale is within 1 % over a displacement of at least 20 m and east, north and up map to the expected engine axes with right-handed orientation. | Isolate missing functionality behind one adapter. Test an explicit interaction prompt if native activation cannot select the point reliably. |
| Dodge and disabled jump. No native dodge exists. | Script a 2.5 m, 0.35 s dodge with a 0.25 s window in which creature hits are ignored, in third person with collision. Disable jump through the Controls interface. Check it against walls, slopes and the setup radius. **M0b.2:** a raised-Speed run in the movement direction, stopped by a wall, with the invulnerable window and the cooldown ([results](#m0b2-field-tools-and-dodge-5-december-2026)). Slopes and the setup radius wait for marks (M2). **M4a.4:** on a 41-degree slope, up the sheltered path and inside B01's setup radius ([results](#m4a4-rest-pause-menu-and-dodges-6-december-2026)). | Use a short scripted impulse without an animation. Keep invulnerability project-owned in the damage decision. |
| Saving only inside the refuge. It is unverified whether a script can refuse a native save. | Try to block quicksave and menu save while exposed and show the refusal message. Save while protected and confirm success. **M0b.3:** a script can refuse native saves through `CharGenState`, once the template stops resetting it. F5 outside the refuge saves nothing, and inside it saves ([results](#m0b3-persistence-5-december-2026)). | On load, if the restored position is exposed and the save was not a checkpoint autosave, restore the newest refuge save or checkpoint instead, with a message. Record the chosen path. |
| Creature AI and the refuge. The release exposes actor-local AI and Combat hit handlers. Handler ordering and the effect on native damage need verification. | Cross the refuge boundary during pursuit and again during an attack already in progress. Check player health before/after, AI targeting, the retreat out of sight, save/load and boundary re-entry. Confirm a weak ant (tolerance 5) stops at the 22 m ring edge and a strong ant (tolerance 6) reaches the 18 m edge. **M0b.1:** zero damage across the crossing during pursuit, during an attack's windup and across repeated crossings; retreat to a hidden node; the Medium ant stops at the ring edge ([results](#m0b1-encounter-5-december-2026)). Save and load passed in M0b.3. The Hard route passed in M4b.4 ([results](#m4b4-hard-and-survival-routes-11-december-2026)). | Prototype a project-owned creature damage decision and patrol leash. Require zero hostile damage in the refuge before adoption. |
| Modern pistol and facão. Melee/ranged combat and nearby spatial queries are documented. A working pistol, suitable aiming and original animations are unverified. A native marksman weapon with ammunition, reskinned as the pistol, is the first candidate. | Equip both original placeholders. Clear the brush once, exercise melee defense and spend one game round against the creature with the pistol. Confirm occlusion, an empty action, ammo persistence, input arbitration and third-person feedback. **M0b.2:** both tools in hand in third person, the brush cleared, exact facão and pistol damage, one round spent, an empty action ([results](#m0b2-field-tools-and-dodge-5-december-2026)). Ammo across save/load remains (M0b.3). | Compare native ranged behavior with a small scripted interaction on the pinned build. Keep the pistol requirement. Record a blocker if both paths fail. |
| Runtime population for difficulty. Global scripts are documented as able to create and remove objects. Live stat changes on actors need verification. | Spawn two creatures from a global script at nodes out of sight, change their health and damage while they pursue, make one non-hostile and remove it out of sight. Save and load in between. **M0b.1:** two to four ants created and removed by a global script across level changes, with health set live ([results](#m0b1-encounter-5-december-2026)). Health changed during a pursuit and a save and load with four live ants passed in M0b.3 ([results](#m0b3-persistence-5-december-2026)). A non-hostile ant remains (M4a). | Pre-place four disabled creatures per level and enable or disable them instead of creating them. |
| Traps and the hunch arc. Proximity checks and custom UI elements are documented. | Place a trap trigger on a slope, trigger it at walk and run speed, immobilise the player for 2 s (5 s since [Q09](open-questions.md)), and draw a directional edge arc with chevrons that follows camera yaw. Measure the warning distance in log output. **M4b.2:** a per-update distance check in the domain, triggered at walk speed, and a 2 s hold on movement and the dodge ([results](#m4b2-survival-traps-10-december-2026)). **M4b.3:** the warning at walk and run speed (1.45 m and 4.95 m from the trigger edge), and the arc and chevrons from a pre-rotated atlas, which follow the camera ([results](#m4b3-the-hunch-10-december-2026)). **M4b.4:** on the Survival route T03, on the sheltered path's slope, held the surveyor twice and was rounded after the hunch in other runs ([results](#m4b4-hard-and-survival-routes-11-december-2026)). | Use a per-update distance check in the player script instead of a collision trigger. Keep the arc as a simple rotated image. |
| Bilingual text. OpenMW documents Lua localization with per-context YAML files and ICU MessageFormat. Runtime language switching, `select` for gender and the template font's coverage of Portuguese characters need verification. | Show one HUD message, one gendered pt-BR line and one decimal-comma number in en and pt-BR. Switch language from settings and note whether a restart is needed. Render “ÁÀÂÃÉÊÍÓÔÕÚÇ áàâãéêíóôõúç” in every UI font. | Use a project-owned Lua string table with the same keys and a small formatter. Replace any font that lacks the characters. |
| Persistence. Lua onSave/onLoad can serialize script state. onLoad can run while an object is inactive. | Save at 29 s, during occupation, after an acceptance and after delivery. Restore without relying on nearby objects during load. Compare records and retry checkpoint against expected state. **M0b.3:** a save at 26 s of the base setup, with live creatures, restored the timer, the creatures, the kit and the epoch, without relying on nearby objects during load ([results](#m0b3-persistence-5-december-2026)). Saves during an occupation, after an acceptance and after delivery remain (M2, M3). | Restore plain domain data first, reconnect scene objects when active, then retry all four cases. |

**Asset provenance.** Record path, source URL or author, revision, license, attribution, modifications and redistributable source/export for each shipped item. For AI-assisted originals record the tool, source inputs and review outcome. Verify the exact files being packaged. The upstream template guide singles out a font, and the pinned tree has its own LICENSE and AUTHORS. Audit the engine resources and notices separately. Keep the upstream example weapons and hub out of the game package.

**Provisional boundary.** Mission definitions, fixtures and unit tests use ordinary data and pure survey rules. A thin global coordinator would own mission progress and consume validated commands. A player-local adapter would handle input, HUD and camera, and creature-local code would handle perception and damage. Pass IDs, positions and typed events across contexts. Verify event ordering and inactive-object behavior in the spike. If an essential check remains blocked, document the smallest failing scene, alternatives tested, and their cost. Revisit the engine decision before setting up production content or switching engines.

### Primary references

- [OpenMW 0.51.0 release](https://openmw.org/2026/openmw-0-51-0-released/) and [versioned Lua interfaces](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/index_interfaces.html)
- [Standalone game template](https://openmw.readthedocs.io/en/stable/reference/modding/openmw-game-template.html) (the `stable` page; pin it to the 0.51.0 docs once a versioned copy is confirmed) and [upstream files at the tested revision](https://gitlab.com/OpenMW/example-suite/-/tree/5cfb3cf53db4e744ef7a2f0b37f59e53719f2ad9)
- [Combat hit interface](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/interface_combat.html), [nearby spatial queries](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/openmw_nearby.html) and [engine lifecycle handlers](https://openmw.readthedocs.io/en/openmw-0.51.0/reference/lua-scripting/engine_handlers.html)

