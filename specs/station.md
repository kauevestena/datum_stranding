# The monitor station (mission 7)

The seventh mission of the [ten-mission campaign](world-and-story.md#campaign), and the second of the three **truth missions** (6, 7 and 8). The White Dovers send the Surveyor to fence the panel field of an old monitor station on a hill. It is one of the stations that watched the satellites ([the control segment](measurement-tutorial.md)), and its panels still make power. On the crest above the field, the station and the field lab that shared its hill kept their own record of the years before the Waking. The Surveyor reads it through an open cabinet, a lab's window and a board beside some cages.

The definition is [specs/fixtures/station-07.json](fixtures/station-07.json). It uses the same schema and rules as [the far orchard](orchard.md), with two base candidates, patrol species and a `truths` section of kind `waking`. Its numbers are prototype defaults. "The monitor station" / "A estação de monitoramento" keeps its place and its name, and the player works out its truth ([Q26](open-questions.md#decided)): see [putting it together](#putting-it-together).

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| Pollution killed the insects that rose. | The station's air sampler: years of readings for things sprayed and burned, climbing every season, and the pollinator traps' counts falling to zero the spring before the Waking. |
| They are still dead. | The field lab's logbook: the specimens from the traps moving, with no heartbeat, no breath and the body at air temperature. "Everything we sprayed is in them." |
| Why plentiful sunlight drives them off. | The light cages: in full sun the dead tissue blisters in minutes and they claw to the shade; under a sheet they last for days. "The sun does not kill them. It finishes what killed them." |

The truth is pieced together from records, and it never becomes common knowledge. The debrief's last line and the lore entry say that nobody in the basement knows. The mission does not reveal:
- how the dead rose, or how the creatures set snares ([Q08](open-questions.md));
- the White Dovers' own lines and earlier attacks on outsiders (mission 8);
- the Surveyor's name, the father or the morning raid (mission 10).

## Layout

The station is an east-north-up frame (`station-enu`) centred on B71, the mark at the hill's lower gate. A sunlit clearing round it is the refuge: full sunlight within 18 m of B71, penumbra to 22 m. East of the gate a track climbs the hill past the panel field. A windbreak of old cypresses runs along the crest below the station; the fence goes along it, on the field's side. On the crest stand the mast and its cabinet, the field lab and the light cages. The rest of the ground is at sun level 5. The hill rises about 14 m from the gate to the crest.

| Place | Position (m, E N U) | Cover | From B71 (lower gate) | From B72 (pillar) |
| --- | --- | --- | --- | --- |
| Spawn on the track | −45, −55, 0 | — | — | — |
| B71 lower gate mark (refuge centre) | 0, 0, 0 | — | — | — |
| B72 the station's pillar | 150, −15, 14 | — | — | — |
| H01 control, the west road | −60, 30, 0 | 0 | GOOD · H 0.56 mm (67 m) | GOOD · H 0.92 mm (215 m) |
| H02 fence corner, the north windbreak | 100, 70, 9.4 | 1 | USABLE · H 1.17 mm (122 m) | USABLE · H 1.12 mm (99 m) |
| H03 fence corner, below the mast | 150, 15, 14 | 1 | USABLE · H 1.24 mm (151 m) | GOOD · H 0.95 mm (30 m) |
| H04 fence corner, the south windbreak | 105, −55, 10.1 | 1 | USABLE · H 1.16 mm (119 m) | USABLE · H 1.02 mm (60 m) |
| H05 control, the lower track | 30, −80, 0.2 | 0 | GOOD · H 0.60 mm (85 m) | GOOD · H 0.73 mm (137 m) |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE | OUT_OF_RANGE |

The windbreak along the crest (the `WINDBREAK` cover region) is cover class 1: its cypresses hide part of the sky over H02 to H04. Both candidates stand in the open.

The fence line H02–H03–H04 is 157.55 m from reduced coordinates. The register gives B71 at (7100, 3400, 40) and B72 at (7250, 3385, 54), in one frame, so a point reduces to the same ground from either mark: H01 reduces to (7040, 3430, 40). These values are the definition's golden, reduction and base-choice cases, and the domain tests check them.

Every patrol node lies within a cell of the refuge's (an exterior cell is 117 m, and B71 stands mid-cell). The engine moves actors only in the cells around the player's ([results](openmw.md#c43b-into-the-orchard-18-december-2026)), so the creatures walk while the Surveyor is at the gate, unlike the far orchard's A61.

## The choice of base

The register lists two candidates (`BC.compare`), with the quarry's rules:
- the choice is made at the register and kept in the campaign record;
- the mission runs from the chosen mark;
- the stairs refuse without a choice.

| Mark | Setup | Grades | Fence worst H |
| --- | --- | --- | --- |
| B71 · the lower gate | In the light: installation, setup and submission inside the refuge. | 2 of 5 GOOD; the three fence corners USABLE | 1.24 mm |
| B72 · the station's pillar | In the open on the crest, 129 m beyond the bright ring, where the ant walks. | 3 of 5 GOOD; H02 and H04 USABLE | 1.12 mm |

The pillar is the station's own monument, its coordinates in the register from before the Waking. It grades one more mark GOOD and tightens the fence's worst H by 0.12 mm, at the cost of a setup on the crest. Neither mark grades all five, because the windbreak covers all three corners. The debrief names the other mark (`BC.unchosen`).

## The records

The `truths` section has kind `waking`, sight radius 30 m and lore entry `STATION_RECORDS`. Each site lies within 30 m of a fence corner, so measuring every mark always shows it, and the definition's validation checks that. The rules are [the far orchard's](orchard.md#the-truths) (`domain/truths.lua`).

| ID | Where | Nearest mark | What the Surveyor reads |
| --- | --- | --- | --- |
| S71 · The air logger | 171, 30, 14, the cabinet at the foot of the mast | H03 (26 m) | The air sampler's printout, one line a day for years: things sprayed and burned, climbing every season. Beside it, the pollinator traps' weekly counts, falling to zero the spring before the date everyone knows. |
| S72 · The field log | 118, 91, 11.9, through the field lab's window | H02 (28 m) | The lab's logbook, open on the bench. The specimens from the traps are moving, with no heartbeat, no breath and the body at air temperature: "They are not alive." Underlined: everything we sprayed is in them. |
| S73 · The light cages | 121, −76, 12.2, below the south slope | H04 (26 m) | Wire cages, some in full sun, some under a sheet, with a board keeping score: in full sun the dead tissue blisters in minutes; under the sheet they last for days. "The sun does not kill them. It finishes what killed them." |

The debrief's last line is the Surveyor's own (`report.station.truth`). The next visit to the basement adds the lore entry “The station's records” (`lore.STATION_RECORDS`).

## Putting it together

The records give the evidence, and the player draws the conclusion (the owner's choice, 26 December 2026, [Q26](open-questions.md#decided)). Built in C6.6 ([results](openmw.md#c66-the-records-put-together-26-december-2026)).

**When.** Once the third record is seen, the HUD says once: *Three records. They belong together.* / *Três registros. Eles se completam.* From then on the journal offers it under each of the three records, and once the mission is over under the lore entry “The station's records”: *Space: put them together* / *Espaço: juntar as peças*. It opens in the field, in the basement and in every later mission, until it is done.

**The window.** The three records as cards, always in the same mixed order, and three questions under them. Keys 1 to 3, or a click on the card, put it at the next question, Backspace takes the last one back, and Esc closes the window. The game is paused, as with the journal.

| Question | Pergunta | Its record |
| --- | --- | --- |
| What killed them? | O que os matou? | S71 · The air logger |
| What are they now? | O que eles são agora? | S72 · The field log |
| Why does the sun drive them off? | Por que o sol os afasta? | S73 · The light cages |

**A wrong order** costs nothing and can be tried again at once. The cards that are right stay, the others come back, and the first wrong question gives its hint:

| Question | Hint | Dica |
| --- | --- | --- |
| What killed them? | Look for what changed before any of them rose. | Procure o que mudou antes de qualquer um se levantar. |
| What are they now? | Somebody examined them, afterwards. | Alguém os examinou, depois. |
| Why does the sun drive them off? | Somebody tried the light on them. | Alguém testou a luz neles. |

**The right order** shows the Surveyor's conclusion, which is today's `report.station.truth` without its last sentence: *The insects that rose had been killed by what was sprayed and burned. They are still dead, and that is why the sun drives them off.*

**What the game says before and after.**

| Where | Before it is put together | After |
| --- | --- | --- |
| The records and their HUD lines | Evidence only. S72 loses "They are not alive…", S73 loses "The sun does not kill them. It finishes what killed them", and their HUD lines lose the same conclusions. | The same texts, with the conclusion under them in the journal. |
| The debrief's last line | *Three records on that hill. I have not put them together yet.* / *Três registros naquele morro. Ainda não juntei as peças.* | `report.station.truth`, as now. |
| The lore entry “The station's records” | What the three records say, and that they belong together. | As now, with the conclusion. Solved later, the entry changes then. |

**The rules.** It is never in the way: no survey action, report, grade or later mission waits for it. No text in missions 8 to 10 may take for granted that the player has solved it. Solving it is knowledge, like a truth: a restore and a load keep it. Nobody in the basement ever learns it. A save made after mission 7 before C6.6 counts as solved: that player has read the conclusion.

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 7: a [pack](bestiary.md#the-ant) of three ants (A71) on the crest by the station; three [termites](bestiary.md#the-termite), below the windbreak (U71), north of the gate (U72) and south of the track (U73); a [cockroach](bestiary.md#the-cockroach) (G71) below the cages | ant 4.6 m/s, termite 3.0 m/s, cockroach 1.8 m/s | ant 15, termite 30, cockroach 60 | none |
| Hard | 10: those of Medium, an ant alone (A72) by the west road, two termites more, by H01 (U74) and by the laboratory (U75) | ant 4.8 m/s, termite 3.4 m/s, cockroach 2.0 m/s | ant 20, termite 40, cockroach 75 | none |
| Survival | as Hard | as Hard | as Hard | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

On every level, Easy included, a [mantis](bestiary.md#the-mantis) (M71) dances on the slope below H03. It harms no one, but a shot at it brings the termites and the crest's ants.

The levels' other values are the quarry's. The termites took the place of the station's two winged mutants in C7.4, U71 and U72 on their very rounds. U71 walks the field's side of the windbreak, passing 17 m from H02. A71 walks the crest between the mast and the cages, round B72. G71 goes round below H04, so whoever measures the south corner in its sight has it behind them for the rest of the survey, or until the gate's light. The creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants).

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K71 · Dragonflies in the tank | mystery | 45, 50, 1.4, below the panels | A water tank skinned with dead dragonflies, all facing the same way, smelling of the solvent the panels were washed with. |
| K72 · Work order | world | −6, 8, 0, on the gate post | Fence the panel field before the cables are run; the station's doors were welded before the Waking and stay welded; and in another hand, who welded them? |
| K73 · A crushed cart | mystery | −37, −38, 0, by the track up from the spawn | Something leaned on it in passing, and it was taller than a gate: [the legend](sawmill.md#the-legend) of the Rhinoceros Bug (C7.7). |

They follow the [clue-writing rule](world-and-story.md#the-mystery). Here the records themselves tell the cause.

## Ground and engine placement

Built in C4.5a ([results](openmw.md#c45a-the-monitor-station-18-december-2026)).

- **Generation.** `tools/gen_station.py` (seed 7103) writes exterior cells x 70 to 75, y −2 to 3, into `content/datum.omwaddon` after the orchard, with B71 at `E.STATION_ORIGIN` (593920, 4096, 2048, the middle of cell (72, 0)). Every anchor's height lies on the hill's rise of 14 m from the gate to the crest. The marks, the clues and the records stand on level pads; the creatures' nodes, the trap sites and the tracks' vertices tilt with the hill.
- **Time.** The mission runs at 14:00, in clear weather (the region `monitor_station`).
- **Props.**
  - The panel field (`layout.panelFieldEN`): rows of solar panels on frames, the cables cut.
  - The windbreak's cypresses along the crest, making the cover.
  - The mast (`layout.mastM`) with its open cabinet and the printout's heap.
  - The field lab's container (`layout.labM`), its window unbroken.
  - The light cages and their board (`layout.cagesM`).
  - The station's pillar beside B72 (1.6 m east and 1.2 m north, so the receiver's tripod stands clear of it on the mark), and the water tank at K71.
  - The lower gate, by the work order at K72.
  - The crushed cart at K73, the tree beside it with its bark torn off between 2 and 3.5 m up, and a strip of flattened grass 4 m wide across the track.
  - The track (`layout.trackM`) up from the gate past the field to the mast.
- **The map.** Its backdrop is `textures/datum/map_station.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| MS01 · Commission | After the orchard's debrief the basement hands over the station's briefing. | The briefing reads in both languages and names both candidate marks and the fence's corners. |
| MS02 · Choice | At the register the Surveyor compares the two marks and chooses one. | Two rows, as `BC.compare` gives them. Keys 1 and 2 pick them. The choice survives a reload. |
| MS03 · From the lower gate | Choose B71: install and set up in the refuge, measure the five marks. | H01 and H05 GOOD, H02 to H04 USABLE; the fence worst H is 1.24 mm. |
| MS04 · From the pillar | Choose B72: set up on the crest, 129 m beyond the bright ring. | H01, H03 and H05 GOOD; the fence worst H is 1.12 mm. |
| MS05 · Unchosen mark | Read the debrief. | It names the other mark with its grades, as a choice and not a lost mark. |
| MS06 · The records | Measure the fence corners. | At each, a record on the crest comes into sight: its HUD line once and its journal entry. Any complete survey shows all three; a restore or a load keeps them. |
| MS07 · Creatures | On Medium, A71's pack walks the crest, three termites the slopes, a cockroach below the cages. | All stay on the ground and out of the refuge, and all walk while the Surveyor is at the gate. U71 passes a Surveyor who stands still and comes for one who runs ([BE04](bestiary.md#acceptance)). G71 hisses on sighting and in its wind-up, follows once it has seen them, can be dodged and outrun, and stops at the refuge (BE10). |
| MS08 · Clues | Find K71, K72 and K73. | Each is added to the journal; the report shows clues found out of three. |
| MS09 · Basement | Close the debrief. | Its last line is the Surveyor's own; home in the basement the journal has the lore entry “The station's records”. |
| MS10 · Spoilers | Nothing more than this mission's truth is told. | No mission 7 text names the Surveyor, or tells of White Dover attacks, outsiders, soldiers or raids, in either language. |
| MS11 · Putting it together (C6.6) | See the three records, open the journal, give a wrong order and then the right one. | The offer is not there with two records. The wrong order keeps the right cards and shows one hint; the right one shows the conclusion. The debrief and the lore entry then say it, over a restore and a load too. Both languages. |
| MS12 · Left undone (C6.6) | File the report without it, and do it later in the basement. | The debrief and the lore entry state no conclusion; the report's grades are the same; the entry changes once it is done. No record or HUD line states the conclusion. |

## Delivery

Mission 7 is built in milestone C4 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C4.4 (this spec):** the definition with its two candidates, its species and its records; the `waking` truth kind; the texts in both languages; and the domain tests (`tests/station_spec.lua`): the golden, reduction and base-choice cases, a complete run from each mark with all three records seen, the records' placement, the patrols within a cell of the refuge, and MS10. Mission 7 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry STATION_RECORDS.
- **C4.5:** the station's ground, props and map in the engine (C4.5a, [results](openmw.md#c45a-the-monitor-station-18-december-2026)); mission 7 joining the campaign after the orchard and the probes for MS01 to MS09 (C4.5b, [results](openmw.md#c45b-up-to-the-station-18-december-2026)). `tools/omw_probe.sh --station B71|B72 [--level medium]` runs MS03 to MS08, and the campaign probe MS01, MS02 and MS09.
- **C6.6:** [putting it together](#putting-it-together): the texts without their conclusions, the order and its hints (`domain/puzzle.lua`), the window in the journal, and the probes for MS11 and MS12 ([results](openmw.md#c66-the-records-put-together-26-december-2026)). `--station B71` puts the records together, `--station B72` and the campaign leave them, and the campaign does it in the basement.
