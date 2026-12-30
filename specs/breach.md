# The breach (mission 9)

The ninth mission of the [ten-mission campaign](world-and-story.md#campaign), and its second [story mission](world-and-story.md#canon-writers-only) after [the silent watchpost](watchpost.md). It is the night of [the breach](world-and-story.md#canon-writers-only). The White Dovers send the Surveyor, worn down by the conflict and by what missions 6 to 8 showed, to measure the corners of the Carbolife strip along the east fence of their lower quarter. Halfway through the job, Kauê brings down 10 m of that fence where an 8 m bridge crosses the ravine outside it. The groundbound creatures pour over the bridge into the quarter, where the families are asleep. The Surveyor has to survive [the attack](#the-attack) for three minutes, among people running for the hall, and then light an emergency beacon that brings the White Dovers' soldiers. When they have cleared the quarter, the Surveyor marks the gap's posts for the repair.

The definition is [specs/fixtures/breach-09.json](fixtures/breach-09.json). It uses the same schema and rules as [the silent watchpost](watchpost.md), with one base mark and, in place of the watchpost's `story`, an `attack` section of kind `breach` described here. Its numbers are prototype defaults. "The breach" / "A brecha" keeps its place and its name. It first played as a rescue of the households door by door (C5); [the attack](#the-attack) the owner asked for ([Q28](open-questions.md#decided)) has replaced it (C6.8).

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

The lower quarter is an east-north-up frame (`breach-enu`) centred on B91, the mark in the hall's yard. The hall's Carbolife lamps make the yard the refuge, until [they go out](#the-attack): full light within 18 m of B91, penumbra to 22 m. It is night: the rest of the ground is at sun level 0, and before the breach only the intact Carbolife fence (`layout.fenceEN`, north to south 140 m east of B91) keeps the creatures out. A lane (`layout.laneM`) runs east from the hall through the quarter to the fence. The ten houses stand along it. Past the fence is a ravine, crossed by a bridge 8 m long facing the lane's end. Every survey mark and house, the gap and the bridge stand within 175 m of the hall.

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
| The gap, `attack.breachEndsEN` | 140, 5 to 140, 15 | — | — |
| The fallen post with the inscription | 141, 9, 1 | — | — |
| The bridge, `attack.bridgeM` | 150, 10 to 142, 10 | — | — |
| The emergency beacon, `attack.beacon` | 84, 3, 0.5 | — | 84 m |
| Houses H90 to H99 | 28, −20 to 122, −22 | — | 34 to 124 m |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE |

The pear row by the fence's south end (the `PEAR_ROW` cover region) is cover class 1. The fence line for the report is the gap, R04 to R05, exactly 10.00 m: the length the White Dovers set back. R02 and R03 are the strip's corners, measured for the strip crews; they are boundary marks but not on the reported line. The register gives B91 at (9100, 2900, 20), so R01 reduces to (9040, 2925, 20). These values are the definition's golden and reduction cases, and the domain tests check them.

### The houses and the people

| House | Door (m, E N U) | Group | Adults | Children | They come out at |
| --- | --- | --- | --- | --- | --- |
| H91 by the bridge path | 118, 32, 0.8 | G01 | 4 | — | the fall, to look |
| H92 by the pump | 122, −22, 0.8 | G02 | 3 | — | the fall, to look |
| H93 the north cottage | 98, 58, 0.6 | G03 | 2 | — | the fall, to look |
| H94 the long house | 92, −48, 0.6 | G04 | 3 | 2 | 14 s |
| H95 on the lane | 70, 22, 0.4 | G05 | 2 | 1 | 24 s |
| H96 the weaver's | 64, −20, 0.4 | G06 | 2 | 1 | 36 s |
| H97 | 50, 28, 0.3 | G07 | 3 | 2 | 50 s |
| H98 | 46, −30, 0.3 | G08 | 3 | 2 | 66 s |
| H99 | 32, 18, 0.1 | G09 | 3 | 2 | 84 s |
| H90 | 28, −20, 0.1 | G10 | 4 | 1 | 104 s |

Forty people: 29 adults and 11 children. The doors stand outside the bright ring, inside the fence and clear of the survey marks, and the definition's validation checks it, as it checks that no child is in a group sent to the gap.

## The attack

The owner's direction (26 December 2026, [Q28](open-questions.md#decided)): more chaotic, with more monsters and more people, a sad part of the game that takes the Surveyor's fighting to its limits. The goal is to **survive the attack for three minutes, then light an emergency beacon**. Then White Dover soldiers come and kill the rest of the monsters, and the fence can be repaired. Every number here is a first value, to tune in playtests.

**The mood** is that of a settlement overrun, as in the attack on Jackson in the second episode of the second season of *The Last of Us*, the owner's reference. It is a reference for mood only: no scene, place, character, creature, shot, line or music of it, or of any other work, is used ([originality](world-and-story.md#characters)).

### Stage by stage

Mission 9 is one of the special missions with more checkpoints between its stages ([Q07](open-questions.md#decided)). Each checkpoint keeps what was measured before it, and what the attack has done.

| Stage | What happens | Checkpoint on reaching it |
| --- | --- | --- |
| 1 · The lane | The spawn on the lane from the upper settlement, at night. | `ENTRY` |
| 2 · The base | The base installed and set up at B91, under the hall's lamps. | `ACTIVE_BASE` |
| 3 · The strip | R01 to R03 accepted (`attack.afterPointIds`). | — |
| 4 · The fall | R03 is accepted and the fence goes dark at the gap. This time the dark runs back along the strip: the hall's Carbolife lamps are on the same line and go out too. A bell rings. **There is no refuge** until the quarter is clear again: nothing protects the Surveyor, nothing heals and the game cannot be saved by hand. The beacon starts to charge. | `BREACH`: the base and R01 to R03 kept |
| 5 · Three minutes | Creatures pour over the bridge without a pause and spread through the quarter. People run from the houses to the hall, up the lane and between the houses. The Surveyor fights to stay alive and to keep the creatures off them. The HUD shows the beacon charging, as a bar and the time left. | — |
| 6 · The beacon | The beacon is charged. The Surveyor has to reach it through the creatures, which go on coming, and light it: E, held for 2 s, which a hit interrupts. | `BEACON`, once it is charged: the people already in the hall, and everything so far, kept |
| 7 · The soldiers | A white light over the whole quarter. The creatures in it falter and slow down. White Dover soldiers come down the lane from the upper settlement in a line, shooting, and kill the rest. Nobody new comes over the bridge. | — |
| 8 · The gap | A moment of black, and then quiet. The bell has stopped and the hall's lamps are back. The soldiers stand at the gap with a cart and lamps, and people come out to look for their own. The Surveyor marks R04 and R05, then files the report at B91. | — |

### The numbers

| | Easy | Medium | Hard | Survival |
| --- | --- | --- | --- | --- |
| The beacon's charge (`attack.surviveSeconds`) | 180 s | 180 s | 180 s | 180 s |
| Creatures alive at once, at most | 5 | 8 | 10 | 12 |
| A new one over the bridge, on average every | 14 s | 8 s | 6 s | 5 s |
| Health · damage of a hit, the ants and the wasps | 25 · 15 | 50 · 20 | 75 · 25 | 75 · 34 |
| The first rush, one a second | 5 | 4 | 5 | 6 |
| Kinds, in turn (`attack.levels.*.stream`) | ants | ant, ant, wasp, ant, ladybug, wasp, ant, termite, wasp, bee | as Medium | as Medium |
| A [cockroach](bestiary.md#the-cockroach) over the bridge (`late`) | – | one, after 110 s | two, after 80 s and 130 s | as Hard |

- **People.** Forty in ten houses ([above](#the-houses-and-the-people)). They come out in groups over the first two minutes, and at most twelve are outside at once.
- **The beacon** stands on a mast by the lane at (84, 3, 0.5), in the middle of the quarter: 84 m from the hall and 56 m from the gap.
- **The soldiers** are six. They arrive 10 s after the light, and the last creature is dead within about 30 s more. They cannot be hurt, and the Surveyor's shots pass them by.
- **Rounds without a limit in practice** (the owner's direction). Ammunition boxes stand all over the quarter: twelve of them, so that from anywhere on the lane or by a house the nearest is within about 20 m, and within 25 m at the gap itself. E at a box fills the pack to 24 rounds at once, and a box never runs out. What limits the Surveyor is time, distance and being surrounded, not bullets. This holds for mission 9 only: everywhere else rounds stay scarce, as the [field mission](field-mission.md) has them.
- **Health.** Without the lamps nothing heals by itself. First-aid kits lie at three of the boxes, by the hall's door, by the beacon and by the pump: E gives 30 health, and again 45 s later.

- **The kinds** (C7.4). The ants and the wasps have the attack's own numbers and run at 4.6 m/s. Every other kind has [the bestiary's](bestiary.md#numbers-by-level) and comes at its own pace, so a termite and a cockroach never catch someone who runs.
  - The bee kills the one it reaches, and dies of it, as when it stings the Surveyor.
  - The termite goes for whoever is nearest as the others do: tonight the whole quarter is running. Once it is after the Surveyor, it goes by their steps alone.
  - The cockroach comes late, while the beacon still charges, and is the reason not to wait with the back to the gap. It turns back to the nearest person as the others do.
  - The cricket and the fly do not come (a working choice): they are met alone, in quiet places.

The caps on creatures and people hold the frame rate that [N03](acceptance.md) asks of the reference machine. They are measured there before the numbers are called final.

### The people

- Each group runs for the hall by itself: there is no door to open and nobody to escort. The hall's doors hold.
- A creature goes for whoever is nearest, a person or the Surveyor. Hitting it, or coming within 6 m of it, turns it on the Surveyor. One after the Surveyor turns back to a person nearer to it than they are, unless the Surveyor is within those 6 m or has hit it in the last 6 s (`creatures.grudgeSeconds`). That is how they protect people: by drawing the creatures off, and keeping them.
- A person whom a creature reaches is killed, and the Surveyor sees it happen, many times over (the owner's direction, [Q36](open-questions.md#decided)). The creature strikes, the person bleeds, falls and does not get up. Blood stays on the ground and on the sheets until the mission ends.
- **Some are out of reach on every level.** Three groups, nine people, come out of the houses nearest the gap the moment the strip goes dark, and walk towards it to see what has happened. They meet the first creatures there, in plain sight from R03 and too far to help. A Surveyor who runs straight at the gap may still save one or two of them. So nobody plays this mission without seeing people die.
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

Drafts:

| When | English | Português |
| --- | --- | --- |
| The fall | Fence down. Lamps out. They're coming. | A cerca caiu. As lâmpadas também. Eles estão vindo. |
| The objective | Survive until the beacon is charged | Sobreviva até o sinalizador carregar |
| Charged | The beacon! Light it! | O sinalizador! Acenda! |
| The objective | Light the emergency beacon | Acenda o sinalizador de emergência |
| Lit | Light. They'll see it from up there. | Luz. Lá de cima eles vão ver. |
| The soldiers | Soldiers. They're clearing the street. | Soldados. Estão limpando a rua. |
| The end | It's over. Mark the gap: R04 and R05. | Acabou. Marque a brecha: R04 e R05. |
| E too soon | It's still charging. | Ainda está carregando. |
| The gap too soon | Not now. They're still in the street. | Agora não. Eles ainda estão na rua. |
| The debrief | People who reached the hall: {saved} of {total}. | Pessoas que chegaram ao salão: {saved} de {total}. |
| The debrief's last line | I watched them die, one after another, and I couldn't reach them. Kauê pried that fence out with his own hands. I'm done being tired. | Eu vi gente morrer, um depois do outro, e não consegui chegar. O Kauê arrancou aquela cerca com as próprias mãos. Chega de cansaço. |

The post with Kauê's words, the gap of 10.00 m, the White Dovers' closing message, the lines about [the flash drive](basement.md#the-flash-drive) and the lore entry stay, with the lore entry telling of the attack. The soldiers say nothing. The Surveyor learns nothing here of where they were that morning, or that their own father was one ([revelation rules](world-and-story.md#campaign)).

### The rest of the rules

- **The post.** Once it is over, the first time the Surveyor comes within `attack.sightRadiusM` (20 m) of the fallen post, the HUD reads its inscription as Kauê's words (`story.breach.hud.sighted`). Both gap marks are within that distance of it, so every complete run sees it.
- **What waits.** The gap's marks and the report wait for the end (`story.breach.unfinished`). The houses, the people and the post are not clues: they belong to the story. The mission has no clue props.
- **The creatures** are the attack's, not patrols: none is inside the fence before it falls, on any level, and no level has snares. A lost Surveyor is searched for briefly, and then the creature goes back to whoever is nearest.
- **The Surveyor starts with twelve rounds**, the White Dovers' “extra rounds”, whatever the last mission left in the pack. The boxes stand by the lane from the start. The facão and the dodge work as everywhere.
- **A restore** from `BREACH` starts the attack again from the fall. One from `BEACON` starts with the beacon charged, the people where they were and a new rush over the bridge. The rage's lines are said once in a mission, whatever is restored.

### The rules in the domain

`domain/attack.lua` holds the attack's rules, which `domain/mission.lua` calls. It simulates everyone: the engine moves an actor only within about 100 m of the player, and the quarter is larger than that. The engine draws whoever is within reach of the Surveyor and tells the domain where they really are in each update (`attack`: people, creatures, and the creatures that are after the Surveyor). The rest walk in the domain at their speeds, along the same ways.

- **The fall.** The moment the last point of `attack.afterPointIds` is accepted, `ATTACK_STARTED`, and the BREACH checkpoint.
- **People** come out by group (`GROUP_OUT`) while there is room for them within `people.maxOutside`, and run to the lane, along it and in at the hall's door (`PERSON_SAVED`). Those sent to look turn and run once a creature is within `people.fleeM`.
- **Creatures** come over the bridge (`CREATURE_RELEASED`), first in a rush and then one at a time while fewer than `maxAlive` live. Each goes for the nearest adult outside whom no other has, or for the Surveyor when they are nearer. Within `creatures.catchM` it takes hold (`PERSON_CAUGHT`), and `creatures.strikeSeconds` later that person is dead (`PERSON_KILLED`), unless the creature is brought down (`BREACH_DOWN`) or turned on the Surveyor first (`PERSON_FREED`).
- **The beacon** is charged after `surviveSeconds` (`BEACON_CHARGED`). E beside it (`LIGHT_BEACON`) lights it after `beacon.lightSeconds`, unless a hit or walking away interrupts it.
- **The boxes.** E at one (`OPEN_BOX`) sets the pack to `packRounds`; a first-aid kit adds `kit.health`, and again after `kit.againSeconds`.
- **The soldiers** come `soldiers.afterSeconds` after the light, in a line down the lane, and shoot the nearest creature every `shotSeconds` (`SOLDIER_SHOT`). The last ones fall `clearSeconds` after they came at the latest.
- **The end** (`ATTACK_ENDED`) is when no creature lives and nobody is outside. A door that never opened hid its people to the end, and they count as saved.
- **The debrief** says how many of the forty reached the hall, and its last line is the Surveyor's own.

## After the mission

The debrief is a survey report like every mission's. The White Dovers thank the Surveyor for the gap's marks and for the beacon, and blame “one of the outsiders”: now the Surveyor sees why the line must hold. The Surveyor's own last line is rage at Kauê, and in the campaign one more says who knew his face and warned nobody ([the flash drive](basement.md#the-flash-drive)). The basement's next visit adds one lore entry, “The breach”, in the Surveyor's words.

## Ground and engine placement

The ground and the props stand in the engine ([C5.3](openmw.md#c53-the-lower-quarter-18-december-2026)); the props and lights that change during the attack switch with it ([C5.4a](openmw.md#c54a-into-the-breach-18-december-2026)).

- **Generation.** `tools/gen_breach.py` (seed 9101) writes exterior cells x 90 to 95, y −2 to 3, in the region `lower_quarter`, into `content/datum.omwaddon` after the boundary, with B91 at `E.BREACH_ORIGIN` (757760, 4096, 2048, the middle of cell (92, 0)). Every house, the gap and the bridge stand within 175 m of the hall, so the creatures of the breach move whichever corner the Surveyor is at.
- **The ground.** The quarter is level by the hall and rises 1 m to the fence (`1·smoothstep(20, 140, e)`), then runs level past it. The ravine cuts 3 m deep between east 143.5 and 148.5 m, so that both ends of the bridge (east 142 and 150 m) stand on 1.5 m of level lip at the quarter's height. The marks, the doors, the fallen post and the bridge's ends stand on level pads; the creatures' nodes and the lane's vertices tilt with the rise.
- **Time.** The mission runs at 22:00, under a clear night sky.
- **Props.**
  - The hall with its Carbolife lamps.
  - The ten houses, each with a lamp in the window.
  - The east fence with its glowing strip (`layout.fenceEN`), the gap with its fallen posts and the tools left there, the chalked post, and the cart and lamps the soldiers bring.
  - The ravine and the bridge, and the pear row.
  - The beacon on its mast, and the twelve ammunition boxes, three of them with a first-aid kit.
  - Ten oil lanterns on posts by the lane and the outer houses. They are not on the line and burn through the attack, so that the player can see it. Their light is ordinary and stops no creature.
- **What changes** (`scripts/datum/breach.lua`, global). Before the fall the fence stands whole. From the fall the gap is open, with its fallen posts, and the hall's lamps, the strip's glow and the windows are dark, until the moment of black at the end. The beacon shows a small red light while it charges, a steady green one once it is charged, and a white light over the quarter once it is lit. After the end the soldiers' cart and two lamps stand at the gap. Outside mission 9 the script does nothing.
- **The figures** (`scripts/datum/attack.lua`, global). The people, the creatures and the soldiers stand in the world while they are within about 90 m of the Surveyor, each where the domain has them, and are taken away beyond that, a creature with the health it had left. The people and soldiers walk by their own script (`scripts/datum/runner.lua`), and someone who cannot get past an obstacle is moved a few steps on; the creatures walk by `scripts/datum/creature.lua` in its `raid` mode: over the bridge, through the gap, never into the ravine or through the fence. A person killed bleeds, falls and stays there, with blood on the ground, until the moment of black at the end, when a sheet covers them and a few people kneel beside the lane.
- **The map.** Its backdrop is `textures/datum/map_breach.png`, within `layout.mapBoundsEN`, with the houses' doors marked.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| BR01 · Commission | After the old boundary's debrief the basement hands over the briefing. | The briefing reads in both languages, names B91 and R01 to R03, and says how tired the Surveyor is. |
| BR02 · The strip | Set up at B91 and measure R01 to R03. | R03 USABLE, the others GOOD. |
| BR03 · The fall | Accept R03. | The fence goes dark at the gap and the hall's lamps with it; the HUD line; the BREACH checkpoint; the first creature on the bridge. |
| BR04 · The post | Go to the gap once it is over. | Within 20 m of the post, its HUD line once, naming Kauê. |
| BR05 · Who is killed | Watch the people. | At least seven killed in sight of a Surveyor who holds the middle of the lane, all of them adults, with blood on them and on the ground; every child in the hall. A creature brought down in time leaves its person alive. |
| BR06 · No refuge | Stand in the hall's yard during the attack. | EXPOSED; a creature hits the Surveyor there; saving by hand is refused; all three back to normal after the end. |
| BR07 · Checkpoints | Be brought down after BREACH, and again after BEACON. | Each restore puts the Surveyor in the hall's yard with its points; BEACON's with the people saved and killed by then and the beacon charged. |
| BR08 · The gap | After the end, measure R04 and R05. | Both GOOD; the gap is 10.00 m; before the end both are refused. |
| BR09 · Basement | File the report and close the debrief. | The people saved out of 40, the Surveyor's own last line, and home in the basement the lore entry “The breach”. |
| BR10 · Spoilers | Nothing more than this mission's revelations is told. | No mission 9 text names the Surveyor or the father, or tells of the morning raid, in either language. Kauê is named only in the post's line, the Surveyor's last line and the lore entry. |
| BR11 · Three minutes | Accept R03 and stay alive. | The bar and the time left; creatures and people within the level's caps the whole time; a box fills the pack to 24 rounds every time it is used, with one within 25 m all along the lane; the first-aid kits; 180 s from the fall to the charged beacon. |
| BR12 · The beacon | Reach it and light it. | Refused before it is charged; interrupted by a hit; then the light, the soldiers within 10 s and no creature left within about 40 s; the lamps back. |
| BR13 · Who reached the hall | File the report. | The same count in the debrief as in the hall, over a restore from `BEACON` and a load in the middle of the attack; no failure for people killed. The rage's lines once each, at the first, eighth and fifteenth killed in sight. Both languages. |
| BR14 · The frame rate | Play the attack on Survival on the reference machine. | N03's frame rate, measured by the owner's run. |

## Delivery

Mission 9 is built in milestone C5 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C5.1:** the definition with its `rescue` section, which C6.8 replaced, and its validation, the texts in both languages and the domain tests (`tests/breach_spec.lua`): the golden and reduction cases, a complete survey with the gap at 10.00 m, the gap, the bridge, the households and the creatures by level, the refusals of a broken rescue, and BR10. Mission 9 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry THE_BREACH.
- **C5.2:** the rescue in the domain, which C6.8 replaced.
- **C5.3:** the lower quarter's ground, props and map in the engine. **Done.**
- **C5.4a:** the creatures of the breach and the doors in the engine, the props that change during the rescue, and the probe for BR02 to BR09 on Medium (`--breach B91`, in CI). **Done.**
- **C5.4b:** mission 9 joining the campaign after the old boundary (BR01, and BR09's basement). **Done.**
- **C6.8:** [the attack](#the-attack), in place of the rescue ([results](openmw.md#c68-the-attack-26-december-2026)): the waves, the beacon, the people and the soldiers in the domain; the people's and the soldiers' figures, four more houses, the beacon and the ammunition boxes; the engine's part; and the probes for BR03 to BR13, in the campaign too. **Done.** BR14 waits for the reference machine.
