# Measurement tutorial (mission 1)

The first mission of the [ten-mission campaign](world-and-story.md#campaign). The Surveyor already holds the White Dovers' commission and starts in the field, by daylight, beside their settlement: measure the home field. This is a short survey job, more teaching than danger. A base on the gate benchmark B00, three marks to record, and a new garden fence from E02 to E03 whose wire is cut to the reported length. Between the steps, GNSS theory panels explain what the kit does, and the job is framed by two technical reports: a sample report from the register read before setting out, and the player's own report filed at the end. Afterwards the Surveyor goes down to the [White Dovers' basement](world-and-story.md#the-white-dovers-basement). The premise and its limits are in [campaign opening](world-and-story.md#campaign-opening).

The definition is [specs/fixtures/tutorial-01.json](fixtures/tutorial-01.json). It uses the same schema and rules as [Relay Valley](field-mission.md) (the [survey model](survey-model.md), [difficulty](difficulty.md), [controls and HUD](controls-and-hud.md)), plus the shade regions and teaching panels described here. Its numbers are prototype defaults. The title is still to be named ([Q21](open-questions.md)); "Measurement tutorial" is the working name.

## Layout

The home field is an east-north-up frame (`home-field-enu`) centred on B00 at the gate. A sunlit meadow lies between the settlement fence and a woodlot to the north-east. The refuge is the yard around the gate: full sunlight within 18 m of B00, penumbra to 22 m. The meadow is in daylight (sun level 6). The woodlot is a shaded polygon (sun level 5) from 60 to 220 m east and 120 to 230 m north.

| Place | Position (m, E N U) | Sun | Expected grade from B00 |
| --- | --- | --- | --- |
| Spawn on the settlement path | −8, −60, 0 | 6 | — |
| B00 gate benchmark (refuge centre) | 0, 0, 0 | 7 | — |
| E01 control mark, in the meadow | 30, −20, 0 | 6 | GOOD · H 12 mm · V 22 mm (36 m) |
| E02 fence corner, open ground | 170, 100, 0 | 6 | GOOD · H 22 mm · V 38 mm (197 m) |
| E03 fence corner, at the woodlot edge | 110, 128, 0 | 5 | USABLE under light canopy · H 32 mm · V 55 mm (169 m) |
| E03 obstructed stance, half a step aside | 110.5, 128, 0 | 5 | Rejected LOW_QUALITY (heavy canopy) |
| Beyond the range | 251 m from B00 | — | OUT_OF_RANGE |

The fence line E02–E03 is 66.2 m from reduced coordinates. The base registers B00 at (500, 800, 50); E01 reduces to (530, 780, 50). These values are the definition's golden and reduction cases, and the domain tests check them.

## Perils

Daytime and open ground keep the danger small ([Q19](open-questions.md)). The creatures are weak ants that stand sunlight up to level 5, so they keep to the woodlot shade: the meadow, the refuge, E01 and E02 are closed to them, while E03 and the woodlot are not. They are slow, so running into the meadow always loses them.

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 1, patrolling the woodlot's south edge | 2.6 m/s | 20 | none |
| Hard and Survival | 2, the second deeper in the woodlot | 3.0 m/s | 25 | none |

The Surveyor runs at 5.0 m/s. Pursuit is never faster than 3.0 m/s, so the run stays at least 2 m/s ahead. The mission has no snares and no clues. The checkpoints are those of [F08](field-mission.md#walkthrough-and-feature-acceptance): the entry checkpoint at the spawn, then the active-base checkpoint.

## Ground and engine placement

`tools/gen_home.py` generates the home field (seed 2611) and `tools/gen_valley.py` writes it into `content/datum.omwaddon`, beside Relay Valley. It has its own block of exterior cells, x 18 to 23 and y −2 to 3, far east of the valley's cells (x and y −2 to 3), in the region `home_field`, always clear. The mission runs at 10:30 in clear weather (`bootstrap.lua`). B00's mark, the ENU origin, is at `E.HOME_ORIGIN` (167936, 4096, 2048) in `content/scripts/datum/enu.lua`, the middle of cell (20, 0). `E.ORIGINS` maps each definition's `frameId` to its origin, and `V.toEngine(enu, def)` places a definition's positions in its own frame.

Every anchor is at height 0: the spawn and checkpoint spawn, B00, the three marks, the patrol, spawn and retreat nodes, and the path's vertices. Each stands on a flat pad. Between the pads the meadow undulates gently (about ±1.6 m), and past the map bounds the land rises into hills about 55 m high that close the view. On the ground:

- the gate benchmark on B00 and a survey mark on each point, with the refuge's ring of 24 stakes;
- the settlement fence, a stake every 3 m along `layout.settlementFenceM`, and two sheds behind it;
- the woodlot, seeded conifers and dead trees on a 7 m jittered grid inside `layout.woodlotEN`, clear of the pads, the patrol loops and the obstructed patch;
- a few shrubs in the meadow, and the refuge light over B00.

The ground textures are those of the valley: the sunlit refuge, the trodden path, meadow weeds and woodlot litter. The vertex tint is daylight, bright in the meadow and shaded in the woodlot. The map backdrop is `textures/datum/map_home.png`. The generator fails if any anchor is more than 0.1 m off its height. The engine probe checks the same anchors on the engine's land (`DATUM_TERRAIN_HOME`) and captures four views of the home field. The engine's mission loading, with its own time and weather, is [C1.3b](openmw.md#c13b-mission-loading-15-december-2026).

## Theory panels

A panel opens once, at its trigger, and pauses play until closed (Space or Esc). The journal keeps every panel shown so far under **Theory**, together with the **Sample report**. Each panel has a title and three labelled parts: **Real practice**, **Game fiction** and **Sources**, following the [real-versus-fiction rule](world-and-story.md#real-versus-fictional) (N09). The texts are in the string tables under `theory.<ID>`.

| Order | Panel | Trigger | Teaches |
| --- | --- | --- | --- |
| 1 | SATELLITES | Mission start | Satellites, their broadcast orbits and the ground control segment; why predictions age |
| 2 | BASE_ROVER | Within 6 m of B00 | A single fix against RTK: base over a known mark, rover relative to it |
| 3 | INITIALIZATION | Base installed | A base must stay still at a measured height; the solution needs time |
| 4 | BASELINE | E01 accepted | Precision falls as the baseline grows |
| 5 | CANOPY | Near E03 (attempting it) | Canopy blocks and reflects signals; a step towards open sky helps |
| 6 | REPORT | Report filed | What a survey report contains and why |

The triggers the domain knows are START, NEAR_BASE, BASE_DEPLOYED, BASE_ACTIVE, OBSERVATION_ACCEPTED (optionally for one point), NEAR_POINT (an attempt at a named point), REJECTED (optionally for one reason) and REPORT_READY. Validation rejects an unknown trigger, an unknown point, a repeated panel ID and a non-positive `nearBaseM`.

## Reports

**Sample report.** From the start the journal holds a sample report from the register, *East well plot* (`report.sample.SAMPLE_EAST_WELL`). It shows the layout the player's own report will follow: the reference used and antenna height, the method, each point with class, H, V and baseline (one of them under canopy), the fence line, and remarks on what H and V mean and on the reference the coordinates depend on.

**The filed report.** Submit at B00 files the player's report, the [debrief](field-mission.md#walkthrough-and-feature-acceptance) laid out as a survey report: points, precisions and baselines, the fence line with its worst horizontal precision, time and difficulty kept separate from precision, and the reference-bias note. The tutorial has no lost mark, so it has no planning comparison, and the report omits that line. It has no snares or clues either, so those rows are left out too. The report is the mission's own: titled *Survey report · Home field*, it names the fence line E02–E03, words the obstruction lesson for the woodlot's canopy, and closes with the White Dovers calling the Surveyor down to the basement (the campaign's `texts` for the mission, `domain/campaign.lua`).

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| TU01 · Start | A new game starts here, in daylight on the settlement path, with the kit and the briefing on the pack. The SATELLITES panel opens. | From a fresh profile, a new game starts at the spawn, not in Relay Valley. The briefing reads in both languages. SATELLITES is shown once and can be reread from the journal. |
| TU02 · Base | Walk to the gate, see BASE_ROVER, install the base on B00 and stay 30 s. | BASE_ROVER opens within 6 m of B00, INITIALIZATION on installation. Corrections become available at 30 s, with one active-base checkpoint. |
| TU03 · Baseline | Observe E01, then E02, both GOOD. | BASELINE opens after E01 is accepted. The pack shows E02 poorer than E01 and both GOOD. |
| TU04 · Canopy | At E03 the obstructed stance is rejected; one step aside is accepted as USABLE. | CANOPY opens at the first attempt at E03. The patch stance gives LOW_QUALITY and the mark gives USABLE. |
| TU05 · Perils | On Medium, one slow ant keeps to the woodlot. | The ant never enters the meadow or the refuge. Running into the meadow loses its pursuit. Easy has none. Complete the mission with zero shots. |
| TU06 · Report | Read the sample report before setting out, then file your own at B00. | The sample report opens from the journal before any point is observed. Submit files one report with three points, the 66.2 m fence line and no planning line. REPORT opens once. |
| TU07 · Panels | Every panel labels real practice, game fiction and sources. | Each of the six panels shows all three parts in both languages and is listed in the journal after it is shown. A panel shown before a knockout is not shown again after the restore. |
| TU08 · Handover | After the report, go down to the basement. | The first basement visit introduces the survivors' knowledge listed in [world and story](world-and-story.md#the-white-dovers-basement) and hands over the Relay Valley briefing. |
| TU09 · Spoilers | Nothing early is told. | No mission 1 text names the Surveyor or Kauê, and none explains the Waking or why sunlight works, in either language. |

## Delivery

The tutorial is built in milestone C1 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C1.1 (this spec):** the definition, shade regions, teaching triggers, the texts in both languages, and domain tests for TU03, TU04, the perils table, the panel order and the report.
- **C1.2:** campaign progression in the domain: the mission order, basement visits, the handover and the save fields.
- **C1.3a:** the home-field ground in the engine (above).
- **C1.3b:** the engine scripts loading the current mission's definition instead of Relay Valley's, with its own time and weather.
- **C1.4:** the theory panels, the sample report and the filed report in the engine, with mission-specific debrief consequences.
- **C1.5:** [the basement](basement.md) and hub, a new game starting in mission 1, the handover to Relay Valley, and the engine probe for TU01 and TU08 (`omw_probe.sh --campaign`). TU02–TU04, TU06 and TU07's panels are probed by `--mission1` since C1.4; TU09 is checked by the domain tests.
- **C1.6:** the remaining engine probes, `omw_probe.sh --mission1 --level medium`: TU05's slow ant on Medium, and TU07's panel not shown again after a knockout's restore. The creature rules first had to keep ants off all bright ground, not only the refuge ([results](openmw.md#c16-mission-1-on-medium-15-december-2026)).
