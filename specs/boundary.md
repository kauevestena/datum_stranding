# The old boundary (mission 8)

The eighth mission of the [ten-mission campaign](world-and-story.md#campaign), and the last of the three **truth missions** (6, 7 and 8). The White Dovers send the Surveyor to fence the old stone wall east of a crossroads, which they say has always marked their land. Past the wall the Surveyor finds that it has not: the old register's line ran further out, beyond a hamlet on the rise, and someone moved it in. The Surveyor sees the stones that held the old line, the houses left outside it, and the board of the patrol post that kept the new one. Then the Surveyor cannot leave it alone, and goes out to measure the old line.

The definition is [specs/fixtures/boundary-08.json](fixtures/boundary-08.json). It uses the same schema and rules as [the monitor station](station.md), with two base candidates, patrol species and a `truths` section of kind `contradictions`. Its numbers are prototype defaults. "The old boundary" / "A divisa antiga" keeps its place and its name, and the Surveyor also measures the old line ([Q27](open-questions.md#decided)): see [the flea behind the ear](#the-flea-behind-the-ear).

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| The White Dovers' line was drawn to leave people outside. | The old line's numbered stones, dug up and tipped into the ditch past the wall; the holes they came from run out beyond the houses. |
| The people past the line were shut out. | The hamlet's houses, inside the old line and outside the new, doors open and gardens gone to seed; their well capped with fresh concrete and a white dove stencilled on the cap. |
| The White Dovers attacked them before. | The patrol post's board: a tally of "turned back" and "cleared", and an unsigned order saying that the families who would not go were driven out after dark. |

The debrief's last line is the Surveyor's own, and the lore entry says the basement calls it keeping the line. The mission does not reveal:
- who carried out the order: no soldier, patrol member or name is given;
- the Surveyor's name, the father, Kauê's part or the morning raid (mission 10);
- how the creatures set snares ([Q08](open-questions.md)).

## Layout

The boundary is an east-north-up frame (`boundary-enu`) centred on B81, the mark at the crossroads. A sunlit clearing round it is the refuge: full sunlight within 18 m of B81, penumbra to 22 m. A lane runs east from the crossroads to a gap in the old stone wall, which runs north to south about 100 m east of the crossroads. A hedgerow has grown over the wall; the fence goes along it, on the crossroads' side. Past the wall are the ditch, the hamlet on the rise to the north-east and the old patrol post by the south gap, and further out the old line's stones. The rest of the ground is at sun level 5. The ground rises about 4 m from the crossroads to the field past the wall.

| Place | Position (m, E N U) | Cover | From B81 (crossroads) | From B82 (boundary stone) |
| --- | --- | --- | --- | --- |
| Spawn on the west road | −50, 45, 0 | — | — | — |
| B81 crossroads mark (refuge centre) | 0, 0, 0 | — | — | — |
| B82 the old boundary stone | 160, 20, 4 | — | — | — |
| J01 control, the south-west road | −55, −35, 0 | 0 | GOOD · H 0.56 mm (65 m) | GOOD · H 0.93 mm (222 m) |
| J02 fence corner, the north end of the wall | 100, 90, 2.6 | 1 | USABLE · H 1.20 mm (135 m) | USABLE · H 1.10 mm (92 m) |
| J03 fence corner, the lane's gap | 118, 5, 3.5 | 1 | USABLE · H 1.16 mm (118 m) | GOOD · H 0.99 mm (45 m) |
| J04 fence corner, the south gap | 98, −75, 2.5 | 1 | USABLE · H 1.18 mm (123 m) | USABLE · H 1.15 mm (113 m) |
| J05 control, the north road | 25, 80, 0 | 0 | GOOD · H 0.60 mm (84 m) | GOOD · H 0.76 mm (148 m) |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE | OUT_OF_RANGE |

The hedgerow over the wall (the `HEDGEROW` cover region) is cover class 1: it hides part of the sky over J02 to J04. Both candidates stand in the open.

The fence line J02–J03–J04 is 169.35 m from reduced coordinates. The register gives B81 at (8100, 2600, 30) and B82 at (8260, 2620, 34), in one frame, so a point reduces to the same ground from either mark: J01 reduces to (8045, 2565, 30). These values are the definition's golden, reduction and base-choice cases, and the domain tests check them.

Every patrol node lies within a cell of the refuge's (an exterior cell is 117 m, and B81 will stand mid-cell), so the creatures walk while the Surveyor is at the crossroads, as at [the station](station.md#layout).

## The choice of base

The register lists two candidates (`BC.compare`), with the quarry's rules:
- the choice is made at the register and kept in the campaign record;
- the mission runs from the chosen mark;
- the stairs refuse without a choice.

| Mark | Setup | Grades | Fence worst H |
| --- | --- | --- | --- |
| B81 · the crossroads | In the light: installation, setup and submission inside the refuge. | 2 of 5 GOOD; the three fence corners USABLE | 1.20 mm |
| B82 · the old boundary stone | In the open past the wall, 139 m beyond the bright ring, where the ant walks. | 3 of 5 GOOD; J02 and J04 USABLE | 1.15 mm |

The boundary stone is one of the old register's own monuments, on the old line, its coordinates from before the Waking. It grades one more mark GOOD and tightens the fence's worst H by 0.05 mm, at the cost of a setup past the wall. Neither mark grades all five, because the hedgerow covers all three corners. The debrief names the other mark (`BC.unchosen`).

## The contradictions

The `truths` section has kind `contradictions`, sight radius 30 m and lore entry `OLD_LINES`. Each site lies within 30 m of a fence corner, past the wall, so measuring every mark always shows it, and the definition's validation checks that. The rules are [the far orchard's](orchard.md#the-truths) (`domain/truths.lua`).

| ID | Where | Nearest mark | What the Surveyor sees |
| --- | --- | --- | --- |
| S81 · The old line's stones | 138, 18, 4.0, in the ditch past the lane's gap | J03 (24 m) | A dozen boundary stones, dug up and tipped into the ditch, each cut with a number and the old register's mark. The holes they came from run out past the houses on the rise. |
| S82 · The houses outside | 120, 102, 3.6, the hamlet's well | J02 (23 m) | Houses inside the old line and outside the new, doors open, gardens gone to seed. Their well is capped with fresh concrete, a white dove stencilled on the cap. |
| S83 · The post's board | 120, −84, 3.6, the patrol post by the south gap | J04 (24 m) | A tally in two columns, turned back and cleared, years of strokes; pinned beneath it, an unsigned order: the families past the wall would not go, and were driven out after dark. "Keep the line." |

The debrief's last line is the Surveyor's own (`report.boundary.truth`), followed in the campaign by one on [the flash drive](basement.md#the-flash-drive). The next visit to the basement adds the lore entry “The old lines” (`lore.OLD_LINES`).

## The flea behind the ear

The Surveyor finishes the job they were sent for and cannot let it rest. Brazilians say someone is *com a pulga atrás da orelha*, with a flea behind the ear, when a suspicion will not leave them alone. So the Surveyor goes past the wall and measures the old line, which nobody asked for. It is a **mandatory** part of the mission (the owner's choice, 26 December 2026, [Q27](open-questions.md#decided)). Built in C6.7 ([results](openmw.md#c67-the-old-line-26-december-2026)).

**Two more marks.** They are two of the holes that the old line's stones came from, both under open sky. J07's hole is by the line's south end; for J06 the row of holes runs on to the north, so that the whole hamlet lies inside the old line.

| Place | Position (m, E N U) | Cover | From B81 (crossroads) | From B82 (boundary stone) |
| --- | --- | --- | --- | --- |
| J06 the old line, the north hole | 166, 132, 4 | 0 | GOOD · H 0.91 mm (212 m) | GOOD · H 0.67 mm (112 m) |
| J07 the old line, the south hole | 163, −90, 4 | 0 | GOOD · H 0.85 mm (186 m) | GOOD · H 0.66 mm (110 m) |

**How the suspicion grows.**

| Stage | What happens | English | Português |
| --- | --- | --- | --- |
| 1 · The briefing | The White Dovers claim it. | …the old stone wall that has always marked our land. | (as built) |
| 2 · Each site past the wall | Its HUD line, as built, and once each a short thought after it, in this order whichever site comes first. | *Always, they said.* · *Then why is all this out here?* · *Somebody moved this line.* | *Sempre, eles disseram.* · *Então por que tudo isto está aqui fora?* · *Alguém mexeu nesta linha.* |
| 3 · The flea | Once all three sites are seen and J01 to J05 are accepted, three short lines on the HUD. J06 and J07 join the map and the list of marks, with the objective “Measure the old line” / “Meça a linha antiga”. The journal gets the entry “A flea behind the ear” / “A pulga atrás da orelha”. | *The job is done. I should go back.* · *I can't. It itches, like a flea behind the ear.* · *I have to measure it.* | *O serviço está feito. Eu devia voltar.* · *Não dá. Estou com a pulga atrás da orelha.* · *Preciso medir.* |
| 4 · Trying to file the report | Refused until J06 and J07 are accepted. | *Not yet. I have to know where the line was.* | *Ainda não. Preciso saber por onde a linha passava.* |
| 5 · The answer | When the second one is accepted. | *There. The wall was never the line.* | *Pronto. O muro nunca foi a linha.* |

**Two results, and one is filed.** The survey report to the White Dovers is the same as today: the five marks, the fence's length and its precision. Under it the debrief adds a part of the Surveyor's own, headed “Not filed” / “Não entregue”:
- J06 and J07 with their grades;
- the old line's length, 222.20 m, from J06 by the old boundary stone at B82 to J07;
- the land between the old line and the wall, 1.12 ha (11,232.5 m²), by the wall's north end at (100, 110), J02, J03, J04, J07, B82 and J06;
- what stood on it: four houses and one well.

The two values are golden cases for the definition. The White Dovers' closing message does not mention the old line, because the Surveyor does not tell them. The debrief's last line and the lore entry “The old lines” gain the figures.

**The rules.**
- Before stage 3 the holes are only holes: E at one is refused like any place without a mark, and nothing on the map or the list gives them away.
- The Surveyor may measure J06 and J07 in either order, from the base already set up. Choosing B82 at the register makes this part shorter and the first part more exposed.
- The creatures are the level's own and none is added. A81's walk passes about 23 m from J06 and 14 m from J07, so on Medium and above the Surveyor has to time each one. Both have a way without a shot on every level, tested as in [C6.1](roadmap.md#campaign-after-the-slice).
- A save from before C6.7 with the job done and the report not filed gets the old line too. A report already filed stays as it is.
- There is no new checkpoint: a knockout restores as in any mission without a story. The suspicion, once raised, is knowledge, and a restore keeps it; the marks measured since the checkpoint are lost as usual.

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 8: a winged mutant (W81) along the wall, a second (W82) north of the crossroads, a [pack](bestiary.md#the-ant) of two ants (A81) on the old line past the wall, a [fly](bestiary.md#the-fly) (F81) in the empty hamlet's yards, two [termites](bestiary.md#the-termite), in the south field (U81) and past the wall by the south gap (U82), a [cockroach](bestiary.md#the-cockroach) (G81) south of the lane | ant 4.6 m/s, winged 4.0 m/s, fly 1.2 m/s, termite 3.0 m/s, cockroach 1.8 m/s | ant 15, winged 25, termite 30, cockroach 60, the fly's smell 5 a second | none |
| Hard | 11: those of Medium, a second pack of two ants (A82) by the south-west road, a third termite (U83) in the north-west field | ant 4.8 m/s, winged 4.5 m/s, fly 1.4 m/s, termite 3.4 m/s, cockroach 2.0 m/s | ant 20, winged 34, termite 40, cockroach 75, the fly's smell 5 a second | none |
| Survival | as Hard | as Hard | as Hard | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

On every level, Easy included, a [butterfly](bestiary.md#the-butterfly) (Y81) limps round a small loop in the field between the clearing and J05. It harms no one.

The levels' other values are the quarry's. W81 walks the crossroads' side of the wall, passing 25 m from J03. A81 walks the old line, round B82. The creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants).

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K81 · Honey at the shrine | mystery | 5, −7, 0, the crossroads shrine | A jar of honey from the last harvest, its seal unbroken; nobody has kept bees since. |
| K82 · Boundary notice | world | 70, −20, 0.9, by the lane | "The wall is the line. Past the wall: not our wire, not our light", painted over an older notice that welcomed all to the well. |

They follow the [clue-writing rule](world-and-story.md#the-mystery). Here the sites themselves tell the truth; the clues only point at it.

## Ground and engine placement

Built in C4.7a ([results](openmw.md#c47a-the-old-boundary-18-december-2026)).

- **Generation.** `tools/gen_boundary.py` (seed 8103) writes exterior cells x 80 to 85, y −2 to 3, into `content/datum.omwaddon` after the station, with B81 at `E.BOUNDARY_ORIGIN` (675840, 4096, 2048, the middle of cell (82, 0)). Every anchor's height lies on the rise of 4 m from the crossroads to the field past the wall (`4·smoothstep(40, 140, e)`). The marks, the clues and the sites stand on level pads; the creatures' nodes, the trap sites and the lane's vertices tilt with the rise.
- **Time.** The mission runs at 12:00, overcast (the region `old_boundary`).
- **Props.**
  - The old dry-stone wall, 1 m high, 1.8 m east of the fence's line (`layout.wallEN`), so the fence corners lie at its foot on the crossroads' side; gaps where the lane passes by J03 and the south path by J04.
  - The hedgerow's bushes over the wall and inside the `HEDGEROW` cover region, making the cover.
  - The lane (`layout.laneM`) from the crossroads to the gap and on to B82.
  - The ditch north of S81, along the lane, with the old line's stones tipped in; the holes they came from along `layout.oldLineEN`, none by B82.
  - The hamlet (`layout.hamletM`): four houses (the outsiders' house mesh) facing the well, and the capped well by S82 with the dove on its cap.
  - The patrol post (`layout.postM`), roof fallen in, its doorway facing S83 and the board on its back wall.
  - The old boundary stone beside B82 (1.2 m west and 1.2 m north, clear of the tripod and of A81's walk), the shrine at K81 and the notice at K82.
- **The map.** Its backdrop is `textures/datum/map_boundary.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| BD01 · Commission | After the station's debrief the basement hands over the boundary's briefing. | The briefing reads in both languages and names both candidate marks and the fence's corners. |
| BD02 · Choice | At the register the Surveyor compares the two marks and chooses one. | Two rows, as `BC.compare` gives them. Keys 1 and 2 pick them. The choice survives a reload. |
| BD03 · From the crossroads | Choose B81: install and set up in the refuge, measure the five marks. | J01 and J05 GOOD, J02 to J04 USABLE; the fence worst H is 1.20 mm. |
| BD04 · From the stone | Choose B82: set up past the wall, 139 m beyond the bright ring. | J01, J03 and J05 GOOD; the fence worst H is 1.15 mm. |
| BD05 · Unchosen mark | Read the debrief. | It names the other mark with its grades, as a choice and not a lost mark. |
| BD06 · The contradictions | Measure the fence corners. | At each, a site past the wall comes into sight: its HUD line once and its journal entry. Any complete survey shows all three; a restore or a load keeps them. |
| BD07 · Creatures | On Medium, W81 walks along the wall and A81's pack the old line. | All stay on the ground and out of the refuge, all walk while the Surveyor is at the crossroads, W81 rattles on sighting and in its wind-up, and both can be dodged. |
| BD08 · Clues | Find K81 and K82. | Each is added to the journal; the report shows clues found out of two. |
| BD09 · Basement | Close the debrief. | Its last line is the Surveyor's own; home in the basement the journal has the lore entry “The old lines”. |
| BD10 · Spoilers | Nothing more than this mission's truth is told. | No mission 8 text names the Surveyor or a soldier, or tells of the morning raid, in either language. |
| BD11 · The flea (C6.7) | Measure J01 to J05, then try to file. | The three thoughts, one at each site; the two lines and the journal's entry once; J06 and J07 on the map and the list only from then; filing refused with its line. The same after a load and a restore. Both languages. |
| BD12 · The old line (C6.7) | Measure J06 and J07 and file, from either base, on every level. | Both GOOD; the answer's line once; the debrief's “Not filed” part with 222.20 m, 1.12 ha, four houses and one well; the White Dovers' message and the fence's length as before. A way without a shot on Hard and Survival. |

## Delivery

Mission 8 is built in milestone C4 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C4.6 (this spec):** the definition with its two candidates, its species and its contradictions; the `contradictions` truth kind; the texts in both languages; and the domain tests (`tests/boundary_spec.lua`): the golden, reduction and base-choice cases, a complete run from each mark with all three sites seen, the sites' placement, the patrols within a cell of the refuge, and BD10. Mission 8 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry OLD_LINES.
- **C4.7:** the boundary's ground, props and map in the engine (C4.7a, [results](openmw.md#c47a-the-old-boundary-18-december-2026)); mission 8 joining the campaign after the station, with the probes for BD01 to BD09 (C4.7b, [results](openmw.md#c47b-along-the-wall-18-december-2026)). `tools/omw_probe.sh --boundary B81|B82 [--level medium]` runs BD03 to BD08, and the campaign probe BD01, BD02 and BD09.
- **C6.7:** [the flea behind the ear](#the-flea-behind-the-ear) ([results](openmw.md#c67-the-old-line-26-december-2026)): the definition's `suspicion` section and `domain/suspicion.lua`, J06 and J07 and the old line's figures in the definition and the domain, the row of holes to J06, the texts, the debrief's “Not filed” part, and the probes for BD11 and BD12, in the campaign too.
