# The old quarry (mission 3)

The third mission of the [ten-mission campaign](world-and-story.md#campaign), the first survey job after Relay Valley. The families who farm the terraces of an abandoned quarry need a fence before the rains. This is the first mission in which the register offers **candidate base marks** and the Surveyor chooses one before setting out, and the first with **crooked-winged mutants**. It reveals nothing new beyond its clues ([Q20](open-questions.md)).

The definition is [specs/fixtures/quarry-03.json](fixtures/quarry-03.json). It uses the same schema and rules as [Relay Valley](field-mission.md) (the [survey model](survey-model.md), [difficulty](difficulty.md), [controls and HUD](controls-and-hud.md)), plus the base candidates and patrol species described here. Its numbers are prototype defaults. "The old quarry" / "A pedreira velha" is a working name, as is the territory itself ([Q20](open-questions.md)).

## Layout

The quarry is an east-north-up frame (`quarry-enu`) centred on B31 in the quarry yard. The yard is the refuge: full sunlight within 18 m of B31, penumbra to 22 m. North and east of it the pit floor rises in terraces to the rim, about 20 m above the yard. A ramp climbs from the yard to the rim mark B32. The rest of the quarry is at sun level 5, like Relay Valley's forest.

| Place | Position (m, E N U) | Cover | From B31 (yard) | From B32 (rim) |
| --- | --- | --- | --- | --- |
| Spawn on the haul road | 10, −70, 0 | — | — | — |
| B31 yard mark (refuge centre) | 0, 0, 0 | — | — | 142 m from the refuge |
| B32 rim mark | 95, 105, 20 | — | — | — |
| Q01 control, pit floor | 140, 30, 6 | 0 | GOOD · H 0.74 mm (143 m) | GOOD · H 0.61 mm (89 m) |
| Q02 fence corner, upper terrace | 125, 140, 22 | 1 | USABLE · H 1.33 mm (189 m) | GOOD · H 0.99 mm (46 m) |
| Q03 control, west bench | −40, 95, 14 | 0 | GOOD · H 0.65 mm (104 m) | GOOD · H 0.72 mm (136 m) |
| Q04 fence corner, upper terrace | 60, 135, 21 | 1 | USABLE · H 1.24 mm (149 m) | GOOD · H 0.99 mm (46 m) |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE | OUT_OF_RANGE |

The terraces (the `TERRACES` cover region, 40 to 150 m east and 120 to 165 m north) are cover class 1: the quarry wall shades part of the sky. The fence line Q02–Q04 is 65.2 m from reduced coordinates. The register gives B31 at (2400, 3100, 210) and B32 at (2495, 3205, 230), in one frame, so a point reduces to the same ground from either mark: Q01 reduces to (2540, 3130, 216). These values are the definition's golden, reduction and base-choice cases, and the domain tests check them.

## The choice of base

Before setting out the Surveyor chooses the base mark. The register lists both candidates with what each gives (`domain/basechoice.lua`, `BC.compare`):

| Mark | Setup | Grades | Fence worst H |
| --- | --- | --- | --- |
| B31 · the quarry yard | In the light: installation and the 30 s setup inside the refuge, and the report submitted there. | 2 of 4 GOOD; Q02 and Q04 USABLE | 1.33 mm |
| B32 · the rim | In the open: setup and submission 142 m from the refuge, under the winged mutants' roost. | 4 of 4 GOOD | 0.99 mm |

Both choices complete the mission: USABLE points are accepted. The choice is the trade-off Relay Valley's [planning comparison](field-mission.md#walkthrough-and-feature-acceptance) only described: precision against safety. The rules:

- The choice is made at the basement's register, before the mission is loaded (`Campaign.chooseBase`). The register opens it in a window of its own, one row per candidate as `BC.compare` gives it, picked with the mouse or the row's number ([the basement](basement.md#the-visit)). It can be changed until the Surveyor leaves the basement, and the stairs refuse to lead up until a mark is chosen (`CHOOSE_BASE`). The campaign record keeps it (`bases`, by mission), so a reload keeps it; it cannot be changed in the field.
- The engine loads the mission from the chosen mark (`Current.load(missionId, baseId)`, the same table each time). `DatumStartMission` and `DatumMissionSet` carry `baseId` beside `missionId`, and every script saves both.
- The mission runs from the chosen mark (`BC.apply`): its id, mark and registered coordinates take the base's place, and the base keeps its radii, setup time and range. The checkpoint spawn stays in the refuge either way.
- The debrief's planning comparison names the mark not chosen (`planningAlternative.status = "unchosen"`), with its grades, instead of a lost mark.
- A mission without `baseCandidates` offers no choice: its one candidate is its own base.

Content validation (`domain/validate.lua`) requires unique candidate ids that are no point's, one candidate equal to the definition's base, and every candidate in the base's register frame (registered minus mark the same offset).

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 6: a winged mutant (R1) over the terraces and the rim, a second (R2) on the west bench, a [pack](bestiary.md#the-ant) of three ants (F1) on the pit floor, a [cricket](bestiary.md#the-cricket) (C31) on the bank between Q03 and Q04 | ant 4.6 m/s, winged 4.0 m/s, the cricket in leaps of 8 m | ant 15, winged and cricket 25 | none |
| Hard | 9: those of Medium, and a second pack of three ants (F2) east of Q01 | ant 4.8 m/s, winged 4.5 m/s, the cricket in leaps of 8 m | ant 20, winged and cricket 34 | none |
| Survival | as Hard | as Hard | as Hard | 4, out of sight ([Q09](open-questions.md)) |

On every level, Easy included, a [butterfly](bestiary.md#the-butterfly) (Y31) limps round a small loop on the pit floor west of Q01. It harms no one.

The levels' other values are Relay Valley's. Each patrol names its species (`layout.patrols[].species`, else `encounter.creatureCommon.species`, else the mutant ant; `P.species`).

### Crooked-winged mutants

Mutants descended from winged insects, groundbound like every creature in the campaign ([creatures](world-and-story.md#creatures)): the Waking twisted their wings until they were unusable. The rules:

- They roost on the rim and the upper terraces, on patrol loops like the ants', and walk and climb the terrace steps as the ants do. They never fly.
- Their wings are their threat cue: on sighting the Surveyor, and again in each attack's wind-up, they rattle and buzz their crooked wings in a failed take-off. The rattle is a sound heard farther than footsteps and an animation, so the Surveyor hears them before seeing them.
- Otherwise they follow the ants' rules on the same level: the same sunlight tolerance, never into the refuge or past the bright ring, the same wind-up, reach and recovery, so the dodge works on them alike. Their pursuit, hit and health are their own ([the bestiary](bestiary.md#numbers-by-level)): slower than an ant, tougher, and a harder blow.

Their difference is where they wait: on the rim and the terraces, the ground the rim mark and the fence corners need. Choosing B32 means setting up beside their roost.

As built in C2.4:

- **The model.** `tools/gen_winged.py` generates `ds_winged_mutant` ([model sheet](evidence/c2/winged-sheet.png)). C7.2 rebuilds its body as [the bestiary](bestiary.md#how-they-look) says, faded yellow and black, in three looks; the rig, the wings' crook and the rattle stay. As first built, it was a wasp-like mutant as tall as the ant:
  - a domed olive-bronze thorax and a narrow waist;
  - a long, banded abdomen hanging behind, ending in a sting;
  - huge compound eyes and short antennae;
  - spined, hooked forearms.

  Each forewing is bent sharply at a crook, and its torn outer panel hangs down. The hind wings droop behind.
- **The rig.** It has the ant's bones under the same names, so it walks, runs, lunges, flinches and dies with the ant's poses, at the same root-motion speeds. The wings hang from extra bones that carry the biped arm names: a clavicle root for each pair, then the forewing as the upper arm, its crooked panel as the forearm and the hind wing as the hand. For COLLADA models the engine assigns bones to its arm blend masks by those names alone ([why](openmw.md#c24-crooked-winged-mutants-16-december-2026)).
- **The rattle.** A seventh group, `rattle` (0.8 s), is a failed take-off: the wings jerk up, buzz at 7.5 beats a second and drop back. It plays with the arm blend masks, so only the wings take it and the creature keeps walking or running. The attack's wind-up raises and rattles the wings too.
- **The sound.** `tools/gen_audio.py` generates `wing_rattle.wav`: a strained buzz under bursts of dry clatter. Its sound record `ds_wing_rattle` plays it on the creature at full volume within 2.9 m and fading to silence at 43 m, past the creatures' sight (25 m on Medium, 35 m on Hard). So it can be heard before it is seen.
- **When.** `domain/creature.lua` decides when it rattles: on the step a calm creature becomes aware of the Surveyor and gives chase (`sighted`), and on each wind-up (`C.cue`, `RATTLE` for the `winged-mutant` species only). `scripts/datum/creature.lua` plays the sound, and on sighting the `rattle` group. The encounter spawns each patrol's creature by its species, so R1 and R2 get `ds_winged_mutant` and F1 and F2 the ant.

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K31 · Settling pond | mystery | 130, −20, 2, on the pit floor | Poisoned land: husks under an oily skin, the sprayers' drums rusting by the fence. |
| K32 · Foreman's log | mystery | −30, 22, 0, by the crusher housing at the yard's edge | Insects killed by spraying: "all dead after the spraying. Burn them Monday." There is no entry for Monday. |
| K33 · Register stub | world | 95, 112, 20, near the rim mark | The two candidates in the old crew's hand, and a pencilled warning: "Not after dark. They come down off the rim." |

They follow the [clue-writing rule](world-and-story.md#the-mystery): hints that the creatures were insects killed by poison, never the whole cause, which is mission 7's. "They come down off the rim" means on foot: nothing in the quarry flies.

## Ground and engine placement

`tools/gen_quarry.py` generates the quarry (seed 3307), and `tools/gen_valley.py` writes it into `content/datum.omwaddon` beside Relay Valley and the home field. It has its own block of exterior cells, x 30 to 35 and y −2 to 3, in the region `old_quarry`, always cloudy. The mission runs at 13:00 (`bootstrap.lua`). B31's mark, the ENU origin, is at `E.QUARRY_ORIGIN` (266240, 4096, 2048), the middle of cell (32, 0).

The anchors stand at many heights, from the yard at 0 m to the rim at 22 m. The generator builds the ground in three layers:
1. **A smooth surface through every anchor's height** (inverse-distance weights).
2. **Terraces cut into it:** a 4 m bench every 4 m of height, with a steep riser. The terraces stay away from the anchors, the haul road, the ramp and the patrols' legs, so all of those remain walkable: the steepest patrol leg is 27°, and the ramp is 22°.
3. **A flat pad at every anchor, and along the road and the ramp,** blended into the terraced ground.

Past the map bounds, the land rises into the quarry's outer walls, about 40 m high.

On the ground:
- **The base marks:** both candidates' benchmarks, B31 in the yard and B32 on the rim.
- **Survey marks** on Q01 to Q04, and the refuge's ring of 24 stakes.
- **The three clue props** on their positions, activators named for their clues: the settling pond's sign, the foreman's log and the register stub.
- **Buildings and dressing:**
  - the crusher housing west of the yard;
  - the sprayers' drums by the pond;
  - stakes along the rim's edge;
  - seeded boulders, dead trees and shrubs in the pit, clear of every pad, the road and the patrols;
  - conifers on the outer walls.

The ground textures:
- the sunlit refuge;
- gravel on the floor and the road;
- mud around the pond;
- bare rock on the risers;
- weeds on the upper benches.

The map backdrop is `textures/datum/map_quarry.png`. The node heights were adjusted where the ground between them would have been too steep:
- retreat2 to 10 m beside the ramp;
- retreat3 to 12 m beside T37;
- T35 to 8 m.

F1's first node moved to (75, 15, 3), off the ramp's embankment.

The generator fails if any anchor is more than 0.1 m off its height. The engine probe checks the same 47 anchors on the engine's land (`DATUM_TERRAIN_QUARRY`) and captures four views of the quarry.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| QU01 · Commission | After Relay Valley's debrief the basement hands over the quarry's briefing. | The briefing reads in both languages and names both candidate marks. |
| QU02 · Choice | At the register the Surveyor compares the two marks and chooses one. | Each candidate shows its setup (in the light or in the open), its GOOD count and its fence worst H as `BC.compare` gives them. The choice is saved with the mission and survives a reload. |
| QU03 · From the yard | Choose B31: install and set up in the refuge, measure the four marks. | Q02 and Q04 are USABLE, Q01 and Q03 GOOD. The report's fence worst H is 1.33 mm. |
| QU04 · From the rim | Choose B32: climb the ramp, set up on the rim, measure the four marks. | All four GOOD; the fence worst H is 0.99 mm. The setup's 30 s is spent outside the refuge. |
| QU05 · Unchosen mark | Read the debrief. | The planning comparison names the mark not chosen, with its grades, and says it was a choice, not a lost mark. |
| QU06 · Crooked-winged mutants | On Medium, R1 patrols the terraces and the rim. | It stays on the ground, rattles its wings on sighting the Surveyor and in each wind-up, can be dodged, and never enters the refuge. |
| QU07 · Ground ants | On Medium, F1's pack patrols the pit floor. | As Relay Valley's ants. |
| QU08 · Clues | Find K31 to K33. | Each is added to the journal; the report shows clues found out of three. |
| QU09 · Spoilers | Nothing early is told. | No mission 3 text names the Surveyor or Kauê, or explains the Waking or why sunlight works, in either language. |

## Delivery

Mission 3 is built in milestone C2 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C2.1 (this spec):** the definition with its two candidates and species, `domain/basechoice.lua`, the validation, the texts in both languages and the domain tests (QU03 and QU04's grades, the choice's comparison, apply and the unchosen mark).
- **C2.2:** the choice in the domain and the engine's loading: the campaign record's chosen mark, the basement's comparison and the refusal to leave without a choice, the definition run from that mark, the debrief's unchosen mark (QU05's wording, `report.planning.unchosen`), and `baseId` through every engine script's mission switch and save. Mission 3 is listed in `Campaign.MISSIONS` with `built = false`, so the basement does not hand it over yet.
- **C2.3a:** the quarry ground in the engine (above).
- **C2.3b (done):** the return from Relay Valley to the basement once its debrief is closed, the register's choice window (QU02), and mission 3 joining the campaign (`built` removed), so the basement after Relay Valley hands it over and the stairs lead into the quarry from the chosen mark (QU01). The campaign probe's `--load` run plays this through ([results](openmw.md#c23b-into-the-quarry-16-december-2026)).
- **C2.4 (done):** the crooked-winged mutants: their asset, animations and the wing rattle, as built [above](#crooked-winged-mutants). In the engine, the probe checks its seven groups and the rattle over a walk ([results](openmw.md#c24-crooked-winged-mutants-16-december-2026)). QU06 on the quarry's ground is C2.5's.
- **C2.5 (done):** the engine probes for QU01 to QU08 and the campaign through mission 3: `omw_probe.sh --quarry B31|B32 [--level medium]` and the campaign probe's `--load` run home from the quarry ([results](openmw.md#c25-mission-3-probes-16-december-2026)). QU09 is a domain test of both string tables.
- **C2.6 and C2.7:** mission 4, [the reed flats](reed-flats.md): its spec, definition, ground and probes. C2.6 also names the unchosen mark when a mission offers three (`BC.unchosen`); with two, as here, it is still the other one.
