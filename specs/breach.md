# The breach (mission 9)

The ninth mission of the [ten-mission campaign](world-and-story.md#campaign), and its second [story mission](world-and-story.md#canon-writers-only) after [the silent watchpost](watchpost.md). It is the night of [the breach](world-and-story.md#canon-writers-only). The White Dovers send the Surveyor, worn down by the conflict and by what missions 6 to 8 showed, to measure the corners of the Carbolife strip along the east fence of their lower quarter. Halfway through the job, Kauê brings down 10 m of that fence where an 8 m bridge crosses the ravine outside it. The groundbound creatures pour over the bridge into the quarter, where the families are asleep. The Surveyor has to survive [the attack](#the-attack) for three minutes, among people running for the hall, and then light an emergency beacon that brings the White Dovers' soldiers. When they have cleared the quarter, the Surveyor marks the gap's posts for the repair.

The definition is [specs/fixtures/breach-09.json](fixtures/breach-09.json). It uses the same schema and rules as [the silent watchpost](watchpost.md), with one base mark and, in place of the watchpost's `story`, a `rescue` section of kind `breach` described here. Its numbers are prototype defaults. "The breach" / "A brecha" keeps its place and its name. The owner has changed how it plays ([Q28](open-questions.md#decided)): [the attack](#the-attack) replaces the rescue of the households, and this spec describes both until it is built.

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| Kauê brought the fence down, on purpose. | The gap was pried out post by post, with tools. On the last post, chalked, are the drive's words, “Death to the White Dovers”. |
| He left the White Dovers' families to the creatures. | The creatures come over the bridge into the houses where the families are asleep. |

Watching many of them killed turns the Surveyor's exhaustion into rage at Kauê: the debrief's last line is the Surveyor's own. The mission does not reveal:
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

## The attack

The owner's direction (26 December 2026, [Q28](open-questions.md#decided)): more chaotic, with more monsters and more people, a sad part of the game that takes the Surveyor's fighting to its limits. The goal is to **survive the attack for three minutes, then light an emergency beacon**. Then White Dover soldiers come and kill the rest of the monsters, and the fence can be repaired. **Not built yet** ([C6.8](roadmap.md#campaign-after-the-slice)): until then the mission plays as the sections after this one say. Every number here is a first value, to tune in playtests.

**The mood** is that of a settlement overrun, as in the attack on Jackson in the second episode of the second season of *The Last of Us*, the owner's reference. It is a reference for mood only: no scene, place, character, creature, shot, line or music of it, or of any other work, is used ([originality](world-and-story.md#characters)).

### Stage by stage

Stages 1 to 3 and the marks stay as built. From the fall on:

| Stage | What happens | Checkpoint on reaching it |
| --- | --- | --- |
| 4 · The fall | R03 is accepted and the fence goes dark at the gap. This time the dark runs back along the strip: the hall's Carbolife lamps are on the same line and go out too. A bell rings. **There is no refuge** until the beacon is lit. The beacon starts to charge. | `BREACH`: the base and R01 to R03 kept |
| 5 · Three minutes | Creatures pour over the bridge without a pause and spread through the quarter. People run from the houses to the hall, up the lane and between the houses. The Surveyor fights to stay alive and to keep the creatures off them. The HUD shows the beacon charging, as a bar and the time left. | — |
| 6 · The beacon | The beacon is charged. The Surveyor has to reach it through the creatures, which go on coming, and light it: E, held for 2 s, which a hit interrupts. | `BEACON`, once it is charged: the people already in the hall, and everything so far, kept |
| 7 · The soldiers | A white light over the whole quarter. The creatures in it falter and slow down. White Dover soldiers come down the lane from the upper settlement in a line, shooting, and kill the rest. Nobody new comes over the bridge. | — |
| 8 · The gap | Quiet. The bell has stopped and the hall's lamps come back. The soldiers stand at the gap with a cart and lamps, and people come out to look for their own. The Surveyor marks R04 and R05, then files the report at B91. | — |

### The numbers

| | Easy | Medium | Hard | Survival |
| --- | --- | --- | --- | --- |
| The beacon's charge (`attack.surviveSeconds`) | 180 s | 180 s | 180 s | 180 s |
| Creatures alive at once, at most | 5 | 8 | 10 | 12 |
| A new one over the bridge, on average every | 14 s | 8 s | 6 s | 5 s |
| Health · damage of a hit | 25 · 15 | 50 · 20 | 75 · 25 | 75 · 34 |
| Species | ants | ants and winged mutants | as Medium | as Medium |

- **People.** Forty in ten houses: today's six and four more nearer the hall. They come out in groups over the first two minutes, and at most twelve are outside at once.
- **The beacon** stands on a mast by the lane at (84, 3, 0.5), in the middle of the quarter: 84 m from the hall and 56 m from the gap.
- **The soldiers** are six. They arrive 10 s after the light, and the last creature is dead within about 30 s more. They cannot be hurt, and the Surveyor's shots pass them by.
- **Rounds without a limit in practice** (the owner's direction). Ammunition boxes stand all over the quarter: twelve of them, so that from anywhere on the lane or by a house the nearest is within about 20 m. E at a box fills the pack to 24 rounds at once, and a box never runs out. What limits the Surveyor is time, distance and being surrounded, not bullets. This holds for mission 9 only: everywhere else rounds stay scarce, as the [field mission](field-mission.md) has them.
- **Health.** Without the lamps nothing heals by itself. First-aid kits lie at three of the boxes, by the hall's door, by the beacon and by the pump: E gives 30 health, and again 45 s later.

The caps on creatures and people hold the frame rate that [N03](acceptance.md) asks of the reference machine. They are measured there before the numbers are called final.

### The people

- Each group runs for the hall by itself: there is no door to open and nobody to escort. The hall's doors hold.
- A creature goes for whoever is nearest, a person or the Surveyor. Hitting it, or coming within 6 m of it, turns it on the Surveyor. That is how they protect people: by drawing the creatures off.
- A person whom a creature reaches is killed, and the Surveyor sees it happen, many times over (the owner's direction, [Q36](open-questions.md#decided)). The creature strikes, the person bleeds, falls and does not get up. Blood stays on the ground and on the sheets until the mission ends.
- **Some are out of reach on every level.** Three groups, nine people, come out of the houses nearest the gap in the first half minute, in plain sight from R03 and too far to help. So nobody plays this mission without seeing people die.
- **No child is killed**, on screen or off it (the owner's rule). Every child reaches the hall. The blood is the adults'. Torn bodies are left to the creatures: on people the game shows blood and not dismemberment (a working limit).
- **There is no count to reach.** The mission is lost only if the Surveyor is brought down; the restore is the latest checkpoint's. Not everyone can be saved on any level, and nothing tells the player that they failed for it.
- Afterwards the lane is not cleared away. The lost lie under sheets beside it, a few people kneel by them, and there is no music until the report is filed.

### The rage

Each death adds to the Surveyor's rage. It is told, not counted: no bar, and no bonus to the Surveyor's blows.

| When | English | Português |
| --- | --- | --- |
| The first killed in sight | No. No! | Não. Não! |
| The eighth | They were asleep. All of them were asleep. | Estavam dormindo. Todo mundo estava dormindo. |
| The fifteenth | Somebody opened that fence. Somebody did this. | Alguém abriu aquela cerca. Alguém fez isso. |
| At the post by the gap, once it is over | Kauê's words, chalked there, as built. Now the rage has a name. | (as built) |

From here it runs straight into [mission 10](divide.md), where the Surveyor attacks Kauê before hearing him out.

### The words

Drafts, in place of the rescue's lines:

| When | English | Português |
| --- | --- | --- |
| The fall | The fence is down. The lamps too. They're coming. | A cerca caiu. As lâmpadas também. Eles estão vindo. |
| The objective | Survive until the beacon is charged | Sobreviva até o sinalizador carregar |
| Charged | The beacon! Light it! | O sinalizador! Acenda! |
| The objective | Light the emergency beacon | Acenda o sinalizador de emergência |
| Lit | Light. They'll see it from up there. | Luz. Lá de cima eles vão ver. |
| The soldiers | Soldiers. They're clearing the street. | Soldados. Estão limpando a rua. |
| The end | It's over. Mark the gap: R04 and R05. | Acabou. Marque a brecha: R04 e R05. |
| The debrief | People who reached the hall: {saved} of {total}. | Pessoas que chegaram ao salão: {saved} de {total}. |
| The debrief's last line | I watched them die, one after another, and I couldn't reach them. Kauê pried that fence out with his own hands. I'm done being tired. | Eu vi gente morrer, um depois do outro, e não consegui chegar. O Kauê arrancou aquela cerca com as próprias mãos. Chega de cansaço. |

The post with Kauê's words, the gap of 10.00 m, the White Dovers' closing message, the lines about [the flash drive](basement.md#the-flash-drive) and the lore entry stay, with the lore entry telling of the attack. The soldiers say nothing. The Surveyor learns nothing here of where they were that morning, or that their own father was one ([revelation rules](world-and-story.md#campaign)).

## Story stages and checkpoints

This section and the rules after it describe the rescue as built. [The attack](#the-attack) replaces stages 4 to 6 in C6.8.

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
- **Harm to the families** in the rescue as built (the attack shows it, [above](#the-people)) is conveyed through aftermath only, as the [tone](world-and-story.md#characters) requires: a lost household's door left open and its lamp out, and nobody coming to the hall from it. There is no attack shown on a person.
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
| BR11 · Three minutes (C6.8) | Accept R03 and stay alive. | The lamps out and no refuge; the bar and the time left; creatures and people within the level's caps the whole time; a box fills the pack to 24 rounds every time it is used, with one within 20 m all along the lane; the first-aid kits; no more than 180 s from the fall to the charged beacon. BR05 and BR06 no longer apply. |
| BR12 · The beacon (C6.8) | Reach it and light it. | Refused before it is charged; interrupted by a hit; then the light, the soldiers within 10 s and no creature left within about 40 s; the lamps back; R04 and R05 refused before that and GOOD after it. |
| BR13 · Who reached the hall (C6.8) | File the report. | The same count in the debrief as in the hall, over a restore from `BEACON` and a load in the middle of the attack; no failure for people killed. The rage's lines once each, at the first, eighth and fifteenth killed in sight; at least nine killed on any level, all of them adults; blood on them and on the ground, and none on a child. Both languages. |
| BR14 · The frame rate (C6.8) | Play the attack on Survival on the reference machine. | N03's frame rate, measured by the owner's run. |

## Delivery

Mission 9 is built in milestone C5 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C5.1 (this spec):** the definition with its `rescue` section and its validation, the texts in both languages and the domain tests (`tests/breach_spec.lua`): the golden and reduction cases, a complete survey with the gap at 10.00 m, the gap, the bridge, the households and the creatures by level, the refusals of a broken rescue, and BR10. Mission 9 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry THE_BREACH.
- **C5.2 (done):** the rescue in the domain (`domain/rescue.lua`): the fall, the creatures' releases and targets, the households, the end and its failure, the post, the gap's marks and the report waiting for the end, BREACH and HALF, and the debrief's households; tested in `tests/breach_spec.lua` (BR03 to BR09 in the domain).
- **C5.3:** the lower quarter's ground, props and map in the engine. **Done.**
- **C5.4a:** the creatures of the breach and the doors in the engine, the props that change during the rescue, and the probe for BR02 to BR09 on Medium (`--breach B91`, in CI). **Done.**
- **C5.4b:** mission 9 joining the campaign after the old boundary (BR01, and BR09's basement). **Done.**
- **C6.8 (next, after [C6.7](roadmap.md#campaign-after-the-slice)):** [the attack](#the-attack), in place of the rescue: the waves, the beacon, the people and the soldiers in the domain; the people's and the soldiers' figures, four more houses, the beacon and the ammunition boxes; the engine's part; and the probes for BR11 to BR13, in the campaign too.
