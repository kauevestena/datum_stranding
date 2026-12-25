# The breach (mission 9)

The ninth mission of the [ten-mission campaign](world-and-story.md#campaign), and its second [story mission](world-and-story.md#canon-writers-only) after [the silent watchpost](watchpost.md). It is the night of [the breach](world-and-story.md#canon-writers-only). The White Dovers send the Surveyor, worn down by the conflict and by what missions 6 to 8 showed, to measure the corners of the Carbolife strip along the east fence of their lower quarter. Halfway through the job, Kauê brings down 10 m of that fence where an 8 m bridge crosses the ravine outside it. The groundbound creatures pour over the bridge into the quarter, where the families are asleep. The Surveyor fights them off and brings most of the households to the hall, under the lamps. Then they mark the gap's posts for the repair.

The definition is [specs/fixtures/breach-09.json](fixtures/breach-09.json). It uses the same schema and rules as [the silent watchpost](watchpost.md), with one base mark and, in place of the watchpost's `story`, a `rescue` section of kind `breach` described here. Its numbers are prototype defaults. "The breach" / "A brecha" is a working name, as are the lower quarter and the shape of the rescue ([Q28](open-questions.md#pending)).

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| Kauê brought the fence down, on purpose. | The gap was pried out post by post, with tools. On the last post, chalked, are the drive's words, “Death to the White Dovers”. |
| He left the White Dovers' families to the creatures. | The creatures come over the bridge into the houses where the families are asleep. |

The danger to the families turns the Surveyor's exhaustion into rage at Kauê: the debrief's last line is the Surveyor's own. The mission does not reveal:
- why Kauê did it: the morning raid stays unknown until mission 10 ([revelation rules](world-and-story.md#campaign));
- the Surveyor's name, the father or Kauê's friendship with him;
- how the creatures set snares ([Q08](open-questions.md)).

## Layout

The lower quarter is an east-north-up frame (`breach-enu`) centred on B91, the mark in the hall's yard. The hall's Carbolife lamps make the yard the refuge: full light within 18 m of B91, penumbra to 22 m. It is night: the rest of the ground is at sun level 0, and before the breach only the intact Carbolife fence (`layout.fenceEN`, north to south 140 m east of B91) keeps the creatures out. A lane (`layout.laneM`) runs east from the hall through the quarter to the fence. The households' houses stand along it. Past the fence is a ravine, crossed by a bridge 8 m long facing the lane's end. Every survey mark and household, the gap and the bridge stand within 175 m of the hall.

This mission offers one base mark, the hall's own: there is no choice of base.

| Place | Position (m, E N U) | Cover | From B91 |
| --- | --- | --- | --- |
| Spawn on the lane from the upper settlement | −45, −20, 0 | — | — |
| B91 the hall's yard (refuge centre) | 0, 0, 0 | — | — |
| R01 control, the west lane | −60, 25, 0 | 0 | GOOD · H 0.56 mm (65 m) |
| R02 strip corner, the fence's north end | 138, 105, 1 | 0 | GOOD · H 0.82 mm (173 m) |
| R03 strip corner, the fence's south end, under the pear row | 138, −85, 1 | 1 | USABLE · H 1.27 mm (162 m) |
| R04 the gap's south post | 139, 5, 1 | 0 | GOOD · H 0.73 mm (139 m) |
| R05 the gap's north post | 139, 15, 1 | 0 | GOOD · H 0.74 mm (140 m) |
| The gap, `rescue.breachEndsEN` | 140, 5 to 140, 15 | — | — |
| The fallen post with the inscription | 141, 9, 1 | — | — |
| The bridge, `rescue.bridgeM` | 150, 10 to 142, 10 | — | — |
| Households H91 to H96 | 64, −20 to 122, −22 | — | 67 to 124 m |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE |

The pear row by the fence's south end (the `PEAR_ROW` cover region) is cover class 1. The fence line for the report is the gap, R04 to R05, exactly 10.00 m: the length the White Dovers set back. R02 and R03 are the strip's corners, measured for the strip crews; they are boundary marks but not on the reported line. The register gives B91 at (9100, 2900, 20), so R01 reduces to (9040, 2925, 20). These values are the definition's golden and reduction cases, and the domain tests check them.

### The households

| Household | Door (m, E N U) | People | Hunted by |
| --- | --- | --- | --- |
| H91 by the bridge path | 118, 32, 0.8 | 4 | A91 |
| H92 by the pump | 122, −22, 0.8 | 3 | A94 |
| H93 the north cottage | 98, 58, 0.6 | 2 | A95 |
| H94 the long house | 92, −48, 0.6 | 5 | A92, A97 |
| H95 on the lane | 70, 22, 0.4 | 3 | A93 |
| H96 the weaver's | 64, −20, 0.4 | 3 | A96 |

Twenty people in six households. The rescue asks for “most of the people caught inside”, as at least four households (`rescue.saveAtLeast`). The households' doors stand outside the bright ring, inside the fence, clear of the survey marks, and the definition's validation checks it.

## Story stages and checkpoints

Mission 9 is one of the special missions with more checkpoints between its stages ([Q07](open-questions.md#decided)). As on the watchpost, each checkpoint keeps what was measured before it, and what the rescue has done.

| Stage | What happens | Checkpoint on reaching it |
| --- | --- | --- |
| 1 · The lane | The spawn on the lane from the upper settlement, at night. | `ENTRY` |
| 2 · The base | The base installed and set up at B91, under the hall's lamps. | `ACTIVE_BASE` |
| 3 · The strip | R01 to R03 accepted (`rescue.afterPointIds`). | — |
| 4 · The breach | The moment R03 (the last of them) is accepted, the fence falls: a crack of metal, the glow along it dark in one place, and the HUD line `story.breach.hud.started`. The creatures cross the bridge, one by one on their release times, each for its household. | `BREACH`: the base and R01 to R03 kept |
| 5 · The rescue | E at a household's door, while no creature of the breach is within `rescue.doorClearM` (8 m) of it, brings its people out, and they run for the hall. With a creature that close the HUD says so, and the Surveyor has to fight it off first. A creature that reaches an unsaved door (`rescue.reachM`, 2.5 m) loses that household. | `HALF`, once three households are in the hall: everything so far kept |
| 6 · The gap | When every household is saved or lost, the guards drag a cart and lamps across the gap and the creatures still alive go back over the bridge. The Surveyor marks the gap's posts, R04 and R05, then files the report at B91. | — |

The first time the Surveyor comes within `rescue.sightRadiusM` (20 m) of the fallen post, the HUD reads its inscription as Kauê's words (`story.breach.hud.sighted`). Both gap marks are within that distance of the post, so every complete run sees it.

The gap's marks and the report wait for the rescue (`story.breach.unfinished`). If more households are lost than the rescue allows, the HUD says too many doors were left open, and the Surveyor starts again from the latest checkpoint, as after a knockout. The households and the post are not clues: they belong to the story. The mission has no clue props.

### The creatures of the breach

The creatures of this mission are the breach's, not patrols: no creature is inside the fence before it falls, on any level. Each comes over the bridge at its release time, counted from the fall, heads through the gap for its household, then for the nearest household still inside, then for the Surveyor. All of them are groundbound mutant ants (`rescue.species`): the winged ones do not come.

| Level | Creatures | Strength | Snares |
| --- | --- | --- | --- |
| Easy | 3: A91 (10 s), A92 (35 s), A93 (60 s) | 50 health, 20 a hit, 3.5 m/s | none |
| Medium | 5: Easy's, A94 (20 s) and A95 (50 s) | Medium's: 50, 25, 4.0 m/s | none |
| Hard | 7: Medium's, A96 (15 s) and A97 (40 s) | Hard's: 100, 34, 4.5 m/s | none |
| Survival | as Hard | as Hard | none: nothing has had time to set a snare |

Unlike the other missions, Easy has creatures here: the fight is the story. The Surveyor carries twelve rounds, the White Dovers' “extra rounds”, not six: the pack is given them when the mission starts, whatever the last mission left in it. The facão and the dodge work as everywhere.

### The rules in the domain

`domain/rescue.lua` holds the rescue's rules, which `domain/mission.lua` calls (C5.2). The engine tells the domain where the live creatures of the breach are, by id, in each update (`breach`) and with E at a door, and reports their defeats (`BREACH_DOWN`):

- **The fall.** The moment the last point of `rescue.afterPointIds` is accepted, the breach begins (`BREACH_STARTED`, `story.breach.hud.started`) and the BREACH checkpoint is made.
- **The creatures.** Each creature of the current level is released once its time since the fall has passed (`CREATURE_RELEASED`, with its household and the bridge's far end). `Rs.target` says where it heads: its own household's door while that household is inside, then the nearest door still inside, then nowhere, which means the Surveyor.
- **The households.** E on a door within the rover's target radius saves its household (`SAVE_HOUSEHOLD`, `HOUSEHOLD_SAVED`), unless a live creature of the breach is within `doorClearM` (`CREATURE_AT_DOOR`, `story.breach.hud.door`). A creature not yet released, or defeated, does not count. A live creature within `reachM` of a door still inside loses that household (`HOUSEHOLD_LOST`), once.
- **The end.** The rescue ends when every household is saved or lost (`RESCUE_ENDED`, with the households and people saved and the creatures still alive, which go back over the bridge; `story.breach.hud.guards`). If more than `#households − saveAtLeast` are lost first, it fails (`RESCUE_FAILED`) and the latest checkpoint is restored. After the end, R04 and R05 can be measured (before it, `RESCUE_UNFINISHED`, `story.breach.unfinished`) and the report filed.
- **The post.** After the fall, the first time the Surveyor comes within `sightRadiusM` of the fallen post outdoors, `BREACH_SIGHTED` (`story.breach.hud.sighted`), once.
- **Checkpoints.** HALF is made when `afterRescued` households are saved. A checkpoint keeps the households saved or lost and the creatures defeated by then. Its restore, after a knockout or a failed rescue, goes back to them and sends the creatures not yet defeated back over the bridge (`CREATURES_WITHDRAWN`), released again on their times counted from the restore. Once the rescue has ended, a restore keeps its result: only the gap's marks measured since are lost. A save and a load keep everything.
- **The debrief.** It says how many households reached the hall out of six (`report.breach.households`), and its last line is the Surveyor's own (`report.breach.rage`), after the White Dovers' closing message.

## After the mission

The debrief is a survey report like every mission's. The White Dovers thank the Surveyor for the gap's marks and for the families, and blame “one of the outsiders”: now the Surveyor sees why the line must hold. The Surveyor's own last line is rage at Kauê, and in the campaign one more says who knew his face and warned nobody ([the flash drive](basement.md#the-flash-drive)). The basement's next visit adds one lore entry, “The breach”, in the Surveyor's words.

## Ground and engine placement

The ground and the props stand in the engine ([C5.3](openmw.md#c53-the-lower-quarter-18-december-2026)); the props and lights that change during the rescue switch with it ([C5.4a](openmw.md#c54a-into-the-breach-18-december-2026)).

- **Generation.** `tools/gen_breach.py` (seed 9101) writes exterior cells x 90 to 95, y −2 to 3, in the region `lower_quarter`, into `content/datum.omwaddon` after the boundary, with B91 at `E.BREACH_ORIGIN` (757760, 4096, 2048, the middle of cell (92, 0)). Every household, the gap and the bridge stand within 175 m of the hall, so the creatures of the breach move whichever corner the Surveyor is at.
- **The ground.** The quarter is level by the hall and rises 1 m to the fence (`1·smoothstep(20, 140, e)`), then runs level past it. The ravine cuts 3 m deep between east 143.5 and 148.5 m, so that both ends of the bridge (east 142 and 150 m) stand on 1.5 m of level lip at the quarter's height. The marks, the doors, the fallen post and the bridge's ends stand on level pads; the creatures' nodes and the lane's vertices tilt with the rise.
- **Time.** The mission runs at 22:00, under a clear night sky.
- **Props.**
  - The hall with its Carbolife lamps.
  - The six houses, each with a lamp in the window that goes out when the household is lost.
  - The east fence with its glowing strip (`layout.fenceEN`), the gap with its fallen posts and the tools left there, the chalked post, and the cart and lamps the guards bring.
  - The ravine and the bridge, and the pear row.
- **Harm to the families** is conveyed through aftermath only, as the [tone](world-and-story.md#characters) requires: a lost household's door left open and its lamp out, and nobody coming to the hall from it. There is no attack shown on a person.
- **During the rescue** (`scripts/datum/breach.lua`, global). Before the fall the fence stands whole across the gap; from the fall the gap is open, with its fallen posts; once the rescue has ended the guards' fence bays, lamps and cart close it. A household's window lamp goes out when it is lost and comes back with a restore that undoes the loss. Outside mission 9 the script does nothing.
- **The creatures in the engine.** Each creature of the breach is placed at the bridge's far end at its release (`scripts/datum/encounter.lua`), facing the bridge, and walks in the creature's `raid` mode (`domain/creature.lua`) towards the door `Rs.target` gives it, or the Surveyor when it has none. Its way is the bridge, then the gap, then the door: a creature never walks into the ravine or through the fence, and one knocked aside in the gap lines up with the bridge again before it crosses. Seeing the Surveyor it pursues and attacks like any creature; losing them it searches, then raids again. A restore withdraws the creatures not yet defeated; the rescue's end sends the living back over the bridge, and they are dismissed out of sight. A defeat is reported to the domain (`BREACH_DOWN`).
- **The map.** Its backdrop is `textures/datum/map_breach.png`, within `layout.mapBoundsEN`, with the households' doors marked.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| BR01 · Commission | After the old boundary's debrief the basement hands over the briefing. | The briefing reads in both languages, names B91 and R01 to R03, and says how tired the Surveyor is. |
| BR02 · The strip | Set up at B91 and measure R01 to R03. | R03 USABLE, the others GOOD. |
| BR03 · The fall | Accept R03. | The fence goes dark at the gap; the HUD line; the BREACH checkpoint; the first creature on the bridge at its release time. |
| BR04 · The post | Go to the gap. | Within 20 m of the post, its HUD line once, naming Kauê. |
| BR05 · The rescue | Save the households. | E at a clear door saves it; with a creature within 8 m it refuses; a creature at an unsaved door loses it. Every household saved or lost, with no more than two lost, ends the rescue. |
| BR06 · Too many lost | Let three households be lost. | The HUD line, then the restore of the latest checkpoint, with what it keeps. |
| BR07 · Checkpoints | Be brought down after BREACH, and again after HALF. | Each restore puts the Surveyor in the hall's yard with its points and households kept. |
| BR08 · The gap | After the rescue, measure R04 and R05. | Both GOOD; the gap is 10.00 m; before the rescue's end both are refused. |
| BR09 · Basement | File the report and close the debrief. | The households saved out of six, the Surveyor's own last line, and home in the basement the lore entry “The breach”. |
| BR10 · Spoilers | Nothing more than this mission's revelations is told. | No mission 9 text names the Surveyor, the father or a soldier, or tells of the morning raid, in either language. Kauê is named only in the post's line, the Surveyor's last line and the lore entry. |

## Delivery

Mission 9 is built in milestone C5 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C5.1 (this spec):** the definition with its `rescue` section and its validation, the texts in both languages and the domain tests (`tests/breach_spec.lua`): the golden and reduction cases, a complete survey with the gap at 10.00 m, the gap, the bridge, the households and the creatures by level, the refusals of a broken rescue, and BR10. Mission 9 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry THE_BREACH.
- **C5.2 (done):** the rescue in the domain (`domain/rescue.lua`): the fall, the creatures' releases and targets, the households, the end and its failure, the post, the gap's marks and the report waiting for the end, BREACH and HALF, and the debrief's households; tested in `tests/breach_spec.lua` (BR03 to BR09 in the domain).
- **C5.3:** the lower quarter's ground, props and map in the engine. **Done.**
- **C5.4a:** the creatures of the breach and the doors in the engine, the props that change during the rescue, and the probe for BR02 to BR09 on Medium (`--breach B91`, in CI). **Done.**
- **C5.4b:** mission 9 joining the campaign after the old boundary (BR01, and BR09's basement). **Done.**
