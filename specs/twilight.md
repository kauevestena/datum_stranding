# The satellites' twilight (constellation decay)

Satellites fall silent one by one while the campaign goes on, and nobody can launch another. This page says when, what it costs the player and how the player learns of it (the owner's decisions, 28 December 2026, [Q38](open-questions.md#decided)). It is milestone C6.10 of the [roadmap](roadmap.md).

## The sky and the calendar

The decay is realistically slow. About six months pass between each of missions 1 to 5, two years in all, and one satellite is lost in each gap. From mission 5 the events follow each other quickly, and no other satellite fails until the end of the game.

| Mission | Season | Satellites tracked |
| --- | --- | --- |
| 1 · First light | Autumn | 16 |
| 2 · Relay Valley | Spring | 15 |
| 3 · The old quarry | Autumn | 14 |
| 4 · The reed flats | Spring | 13 |
| 5 · The silent watchpost | Autumn | 12 |
| 6 to 10 | The same autumn, into the winter | 12 |

- **The seasons** fit what the briefings already say: a fence before the rains (3), before the dark months (5), before the harvest (6) and before the winter (8). The ground looks the same in every season; the slice has no seasonal foliage.
- **The count** is what the pack tracks under an open sky. It is a property of the mission, the same on every level and in a mission run on its own.
- **In the time of the Surveyor's father** a receiver tracked more than 40. From there to 16 took some fifteen to twenty years, a little over one a year; the last ones age together, so they now go faster. The Surveyor knows it from the log of their uncle, whose kit they carry.

## What it costs

Only readings under trees take longer. The canopy hides part of a sky that is already thinner, so the pack needs more time to be sure.

- **Open sky** (cover class 0): 2 s, always.
- **Under canopy** (cover class 1): 2 s, and half a second more for each satellite lost since mission 1.

| Mission | 1 | 2 | 3 | 4 | 5 to 10 |
| --- | --- | --- | --- | --- | --- |
| Reading under canopy | 2.0 s | 2.5 s | 3.0 s | 3.5 s | 4.0 s |

- The cover that counts is the mark's, as it is for precision: the [obstructed patch](survey-model.md#geometry-and-decision-rules) is refused as before, and the clear stance beside it reads as the mark's own class.
- **Precision does not change.** H, V, the grades and the 3 mm limit ([Q32](open-questions.md#decided)) are as they were, and no mark becomes impossible.
- The HUD's OBSERVING line shows the reading's own total.

## How the player learns of it

1. **The RTK panel** shows one bar for each of the 16 satellites of mission 1, all the time: lit while tracked, dark once lost. Kauê's jam puts out the ones still lit, from 12 to none, and the solution check draws as many bars as the pack tracks.
2. **A title card** as each of missions 2 to 5 starts in the campaign: two lines on a black screen, held for 3 s with the game paused, then faded off the mission's ground in 1 s. Space, E, Enter, Esc or a click ends it early. It shows once, not after a load or a restored checkpoint, nor in a mission run on its own.
3. **The Surveyor's journal**, under What we know. Each visit to the basement after missions 1 to 4 adds an entry, last among that visit's.

The owner approved the words (29 December 2026).

| String | English | Português |
| --- | --- | --- |
| Card, mission 2 | Six months later · Spring / 15 satellites | Seis meses depois · Primavera / 15 satélites |
| Card, mission 3 | Six months later · Autumn / 14 satellites | Seis meses depois · Outono / 14 satélites |
| Card, mission 4 | Six months later · Spring / 13 satellites | Seis meses depois · Primavera / 13 satélites |
| Card, mission 5 | Six months later · Autumn / 12 satellites | Seis meses depois · Outono / 12 satélites |

| Entry | English | Português |
| --- | --- | --- |
| After mission 1 · Fifteen | The winter went by in garden fences. One morning the pack found fifteen satellites where there had always been sixteen. I waited an hour for the last one. It did not come back. | O inverno passou em cercas de horta. Uma manhã a mochila achou quinze satélites onde sempre houve dezesseis. Esperei uma hora pelo último. Ele não voltou. |
| After mission 2 · My uncle's log | Fourteen now. My uncle's kit came with his log, and I looked up a page from my father's time: forty-three satellites, before breakfast. He had underlined nothing. To him it was a day like any other. | Agora são catorze. O equipamento do meu tio veio com a caderneta dele, e procurei uma página do tempo do meu pai: quarenta e três satélites, antes do café. Ele não sublinhou nada. Para ele era um dia como outro qualquer. |
| After mission 3 · Under the trees | Thirteen. In the open I notice nothing. Under the trees the pack thinks for longer before it trusts itself, and I stand there and listen. | Treze. Em campo aberto não noto nada. Debaixo das árvores a mochila pensa mais antes de confiar em si mesma, e eu fico ali parado, escutando. |
| After mission 4 · Twelve | Twelve. Two years, four satellites. I told them in the basement, and they asked me how many we need. Fewer than twelve, I said. Nobody asked what happens after that. | Doze. Dois anos, quatro satélites. Contei no porão, e me perguntaram de quantos precisamos. Menos de doze, eu disse. Ninguém perguntou o que acontece depois. |

The pt-BR entry on the trees takes the protagonist's gender (parado, parada).

## Real and fictional

| Real | Game fiction |
| --- | --- |
| Satellites have finite lives, and a constellation shrinks if none is replaced. A receiver that uses GPS, Galileo, GLONASS and BeiDou together can track 40 or more under an open sky. Fewer satellites and blocked sky make a solution slower to trust. | The counts, one loss every six months, and half a second a satellite. |

## Acceptance

| ID | Check |
| --- | --- |
| TW01 | Each definition names its satellites as in the table above, and validation refuses a count above 16, below 5 or missing. |
| TW02 | A reading in the open completes at 2 s in every mission; under canopy at the table's time, and not a tenth before. |
| TW03 | Every H, V and grade is as before. |
| TW04 | The no-kill routes of every mission still pass on every level they passed on, with the longer readings. |
| TW05 | The panel shows 16 bars with the mission's count lit; in mission 10 the jam takes them from 12 to none and they come back after it. |
| TW06 | The card shows once at the start of missions 2 to 5 in the campaign, in both languages, and never after a load, a restore or in a mission run on its own. |
| TW07 | Each visit after missions 1 to 4 adds its entry once, and a campaign taken up later holds the ones before it. |
| TW08 | An older save loads, with the count of its mission and no card. |

## Implementation notes

- `sky.satellites` in each fixture, checked by `domain/validate.lua`; `domain/sky.lua` holds the full count (16), the seconds a loss costs and `Sky.dwellSeconds(def, coverClass)`, which the mission, the HUD and the route planner all use in place of `rover.dwellSeconds`.
- `sky.season` (`spring` or `autumn`) is there only in missions 2 to 5: it is what makes the campaign show a card.
- Mission 10's jam and the solution check count from `sky.satellites`; `duel.jam.satellites` is gone.
- The route planner takes each mark's own time (`R.dwellNear`).
- The entries are `C.LORE` rows (`SKY_15` to `SKY_12`); the card is `scripts/datum/titlecard.lua`. The screen goes black as the stairs are taken, and the lines come once the ground has loaded; the briefing opens after the black has faded.
