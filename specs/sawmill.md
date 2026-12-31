# The open job (the side mission)

An optional job beside the [ten missions](world-and-story.md#campaign), on the basement's register from the visit after mission 7 until the Surveyor leaves for mission 9 ([Q41](open-questions.md#decided)). It is the last assignment that the White Dovers gave the Surveyor's uncle before he retired, and the only survey he never closed ([Q45](open-questions.md#decided)). He has been dead for some years, and the Surveyor closes it in his memory ([Q48](open-questions.md#decided)). Its ground is an old sawmill in a felled plantation ([Q44](open-questions.md#decided)), and it is where [the Rhinoceros Bug](bestiary.md#the-rhinoceros-bug) lives.

“The open job” / “O serviço em aberto” ([Q47](open-questions.md#decided)). The definition is [specs/fixtures/sawmill-11.json](fixtures/sawmill-11.json), with the schema and rules of [the old boundary](boundary.md). Its numbers are prototype defaults, for the first playtests.

## The idea

The Surveyor lives the uncle's last day of work, and ends it differently.

1. **The quiet.** Nothing moves at the sawmill. Even the ants have left. On the first mark stands the uncle's tripod, with his hat on it.
2. **The first reading wakes it.** His log says: *Measured V01. Something came down the haul road.* As soon as the Surveyor has a first mark, whichever it is, the creature rises in its lair and comes down the haul road to where that reading was taken.
3. **The rest is stealth.** Nothing in the pack hurts it. The Surveyor runs, breaks its sight, hides where it does not fit, and measures the other marks between its rounds.

## Layout

The sawmill is an east-north-up frame (`sawmill-enu`) centred on B111, the mark by the yard's gate. A sunlit clearing round it is the refuge: full sunlight within 18 m of B111, penumbra to 22 m. The yard lies north of it, 145 m wide and 80 m deep, with a haul road all the way round and the mill and the sawdust in the middle. Outside, the plantation is felled: rows of stumps and nothing taller than the Surveyor's waist, but for the last standing rows by the yard's far corner. The ground rises 3 m from the gate to the yard's north side. The rest of the ground is at sun level 5.

| Place | Position (m, E N U) | Cover | From B111 |
| --- | --- | --- | --- |
| Spawn on the track from the south | −20, −55, 0 | — | — |
| B111 the gate's mark (refuge centre) | 0, 0, 0 | — | — |
| V01 the yard's south-west corner, the uncle's mark | −48, 44, 0.8 | 0 | GOOD |
| V02 the north-west corner | −62, 126, 2.9 | 0 | GOOD |
| V03 the north-east corner, by the last standing rows | 84, 124, 2.9 | 1 | USABLE |
| V04 the south-east corner | 88, 42, 0.7 | 0 | GOOD |

The fence line is V01–V02–V03–V04. The register gives B111 at (6400, 3300, 45). There is one base mark: nothing is to be chosen here, as at [the watchpost](watchpost.md).

- **The haul road** (`layout.haulM`), 8 m wide, runs round the yard: along its south side at 62 m north, up the east side, along the north side at 108 m and down the west side. A branch goes to the gate.
- **The mill** (`layout.millM`), a long roof on posts with half its sheets gone, a saw table and a log still on it. It stops a look and not a walk.
- **The lair** (`layout.lairM`), a hill of rotted sawdust 6 m high beside the mill, with a hollow in its west side.
- **The hiding places**, six for one creature: a shed and two containers as in [the other missions](encounter-tuning.md#crouching-and-hiding-places), and a fourth kind on the same plan, **three log stacks**: walls of logs between posts, others laid across for a roof.
- **Low cover.** Fallen trunks a metre high along the road, for who crouches.
- **The uncle's things** on V01: the tripod over the mark, his hat on its head, and a pouch at its feet. They hinder no reading. The Surveyor takes them along with the reading of V01, so from then on they are not there.
- **Time.** 17:00, overcast (the region `old_sawmill`).

## The Rhinoceros Bug here

One creature (N111), on every level, Easy included: without it there would be no mission. As in [mission 9](breach.md), Easy only makes it slower and less watchful.

| | Easy | Medium | Hard | Survival |
| --- | --- | --- | --- | --- |
| Its round | 1.8 m/s | 2.0 m/s | 2.2 m/s | 2.2 m/s |
| The chase (the Surveyor runs at 5.0) | 3.8 m/s | 4.3 m/s | 4.6 m/s | 4.6 m/s |
| Sight | 22 m | 28 m | 36 m | 36 m |
| It gathers itself for a blow | 1.4 s | 1.2 s | 1.0 s | 1.0 s |
| It rests after one | 2.6 s | 2.2 s | 1.8 s | 1.8 s |
| It waits at a gap | 6 s | 8 s | 12 s | 12 s |
| It searches | 6 s | 10 s | 14 s | 14 s |

- **Asleep** in the hollow until the first reading. Who goes to look sees it there. A shot anywhere on the ground, a run within 15 m or a blow of the facão on it wakes it too.
- **Awake** it goes to where the reading, or the noise, was. Then it walks the haul road round the yard for good, now and then by its lair.
- **Its blow** brings the Surveyor down, whatever their health. It is slow, so a dodge or a step aside saves them.
- **It takes no harm.** Bullets and strikes ring off its shell, and it knows at once where the Surveyor is.
- **It loses them** as [every hunter does](encounter-tuning.md#crouching-and-hiding-places): out of its sight it runs on to where it last saw them, searches there and goes back to its round. At a hiding place it waits longer than the others, and gives up.
- **The light** of the refuge stops it, and nothing less: it endures very strong sun, as [the cockroach](bestiary.md#the-cockroach) does.
- **It is heard** before it is seen: each step is a thud that carries 60 m, asleep it breathes, and it roars when it wakes and when it sees the Surveyor.

Brought down, the Surveyor wakes at the last checkpoint, as in any mission without a story: with no mark measured, and so with the creature asleep again in its hollow. A save made in the refuge with a mark measured brings it back on its round.

There are no snares, on Survival either. Nothing else lives here to set them.

## What it is worth

[Q46](open-questions.md#decided). Reading V01 puts the pouch's 2 bullets in the pack. Closing the job puts 2 more bullets in the pack at the start of every mission played after it, sets the tripod and the hat in the basement, strikes the line through on the register, and adds the entry “The line is closed” to the journal. Leaving it aside changes nothing else, and no text mentions it.

## In the campaign

- **On the register.** On the visits after missions 7 and 8 the register's window offers two commissions: the next mission, and the open job. The stairs go to the one picked. Without a pick they go to the next mission, as always.
- **Once.** Taken after mission 7 and closed, it is not offered after mission 8. Left aside, it is offered again. Once the Surveyor leaves for mission 9 it is gone.
- **Then back.** Closing its debrief brings the Surveyor home to the same visit: the next mission is the one it was before.
- **Struck through.** On the visits after it is closed the window still shows the line, with the Surveyor's stroke through it. It cannot be picked.
- **The record.** `side` in the campaign's record: the job going on, and whether it is closed. A save from before it counts as the job not taken.

## The legend

The player hears of the creature before the register offers its ground.

| When | Where | What |
| --- | --- | --- |
| After mission 3 | The basement's journal | What people say at table: `lore.RHINOCEROS`. |
| Mission 6 | [Dalva](orchard.md#the-outsider) | Her mother met one, and lived because she hid. |
| Mission 7 | By the track to the station | A crushed cart, bark torn off higher than anyone reaches, a strip of flattened grass as wide as a road (K73). |
| After mission 7 | The basement's journal | The uncle's last page: `lore.UNCLES_JOB`. |

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K111 · Galleries | mystery | By the foot of the sawdust | Tunnels as wide as an arm, old and smooth, and an open drum: what grew there was sprayed. |
| K112 · The mill's board | world | On the mill's south side | The days without an accident, and nobody left to change them. |

They follow the [clue-writing rule](world-and-story.md#the-mystery).

## Texts

Approved by the owner on 31 December 2026, in both languages.

| Key | English | Português |
| --- | --- | --- |
| `mission.sawmill.name` | The open job | O serviço em aberto |
| `register.side` | An old line, still open (optional) | Uma linha antiga, ainda em aberto (opcional) |
| `lore.RHINOCEROS.title` | The Rhinoceros Bug | O besouro-rinoceronte |
| `lore.RHINOCEROS.text` | Every table has somebody who knows somebody who saw it: taller than a gate, with a horn that turns carts over. They say a bullet only makes it look your way, and that fire once drove one off, or was it a grenade. Nobody agrees on where. We do not put it on maps. | Em toda mesa há alguém que conhece alguém que viu: mais alto que uma porteira, com um chifre que vira carroças. Dizem que bala só serve para ele olhar para você, e que uma vez o fogo espantou um, ou foi uma granada. Ninguém concorda sobre onde. Nós não o pomos nos mapas. |
| Dalva, one more line | My mother met the big one, once. She had no gun, or I would not be here. She lay down in a ditch until it forgot her. | Minha mãe topou com o grandão, uma vez. Não tinha arma, senão eu não estaria aqui. Deitou numa vala até ele se esquecer dela. |
| `story.clue.K73` | A crushed cart: The axle is bent like wire. No teeth, no blood: something leaned on it in passing. The bark of the nearest tree is torn off higher than I can reach, and the grass lies flat in a strip as wide as a road. | Uma carroça esmagada: O eixo está torto como arame. Nem dentes, nem sangue: alguma coisa se apoiou nela ao passar. A casca da árvore mais próxima foi arrancada mais alto do que eu alcanço, e o capim está deitado numa faixa da largura de uma estrada. |
| `lore.UNCLES_JOB.title` | My uncle's last page | A última página do meu tio |
| `lore.UNCLES_JOB.text` | One line on the register is in my uncle's hand, and still open: the old sawmill, four marks. It was the last job they gave him. I found the day in his log. “Measured V01. Something came down the haul road. Left the tripod. Did not go back.” There is no page after it. He never spoke of it, and I never knew to ask. | Uma linha do registro tem a letra do meu tio e ainda está em aberto: a serraria velha, quatro marcos. Foi o último serviço que lhe deram. Achei o dia na caderneta dele. “Medi o V01. Alguma coisa desceu pela estrada das toras. Deixei o tripé. Não voltei.” Não há página depois dessa. Ele nunca falou disso, e eu nunca soube perguntar. |
| `story.sawmill.briefing.body` | This line has been open since before your time, and nobody will ask you for it. If you want to close it: the base goes on B111, by the yard's gate, in the light. Four marks, V01 to V04, round the yard. V01 was measured once, by the surveyor who had the job before you. Nothing has been seen out there for years. Not even ants. | Esta linha está em aberto desde antes do seu tempo, e ninguém vai cobrá-la de você. Se quiser fechá-la: a base vai no B111, junto à porteira do pátio, na luz. Quatro marcos, do V01 ao V04, em volta do pátio. O V01 foi medido uma vez, por quem teve o serviço antes de você. Faz anos que não se vê nada por lá. Nem formigas. |
| At V01, once | His tripod. His hat is still on it. | O tripé dele. O chapéu ainda está em cima. |
| V01 accepted, one after the other | His number was right, to the millimetre. I take his things with me. | O número dele estava certo, até o milímetro. Levo as coisas dele comigo. |
| The first mark accepted | Something is coming down the haul road. | Alguma coisa vem descendo a estrada das toras. |
| `story.clue.K111` | Galleries: Tunnels in the sawdust as wide as my arm, old and packed smooth. Something grew up in here, eating wood for years. The drum beside it is open, and still stinks of spray. | Galerias: Túneis na serragem, da largura do meu braço, antigos e lisos. Alguma coisa cresceu aqui dentro, comendo madeira por anos. O tambor ao lado está aberto e ainda fede a veneno. |
| `story.clue.K112` | The mill's board: DAYS WITHOUT AN ACCIDENT: 212. Nobody changed it after that. | O quadro da serraria: DIAS SEM ACIDENTES: 212. Depois disso ninguém mais trocou o número. |
| `report.sawmill.title` | Survey report · The open job | Relatório do levantamento · O serviço em aberto |
| The White Dovers' closing | The oldest open line on the register is closed. We had stopped reading it. | A linha mais antiga em aberto no registro está fechada. Já nem a líamos mais. |
| The Surveyor's own line | He wrote that something came down the haul road. Now I know what. | Ele escreveu que alguma coisa desceu pela estrada das toras. Agora eu sei o quê. |
| The pouch, in the debrief | His pouch stays with me: 2 more bullets in the pack from now on. | A bolsa dele fica comigo: mais 2 balas na mochila daqui em diante. |
| `lore.LINE_CLOSED.title` | The line is closed | A linha fechada |
| `lore.LINE_CLOSED.text` | I struck it through with my own hand. His V01 and mine agree to the millimetre, with all those years between them. The tripod stands down here now, with the hat on it, because there is nobody to give them back to. I told him anyway. | Risquei a linha com a minha própria mão. O V01 dele e o meu batem até o milímetro, com todos esses anos no meio. O tripé agora fica aqui embaixo, com o chapéu em cima, porque não há a quem devolver. Contei para ele mesmo assim. |
| The keepsake's name, in the basement | My uncle's tripod | O tripé do meu tio |

## Ground and engine placement

- **Generation.** `tools/gen_sawmill.py` (seed 11117) writes its own block of exterior cells into `content/datum.omwaddon` after the divide, with B111 at `E.SAWMILL_ORIGIN`. The origin is not the middle of its cell, unlike the other missions': the whole yard lies in two cells by two. A creature's script runs only in the cells round the player, and this one has to hear and come from anywhere in the yard.
- **The rise.** 3 m from the gate to the yard's north side. The marks, the clues, the hiding places and the walked ground stand on it as it is.
- **The yard's floor** is bare and pale with old sawdust round the mill, and gravel along the haul road, so that something black stands out against it.
- **The lair.** The hill of sawdust is part of the ground, a horseshoe round the hollow, too steep to climb. The creature sleeps there with the open side before it.
- **The uncle's things** (`scripts/datum/lastjob.lua`, global). The tripod with the hat and the pouch are in the world only while the mission's state says that they are there, so a restore to before the reading puts them back.
- **The keepsake.** The same tripod stands in [the basement](basement.md) between the register and the stairs, from the visit the job is closed on. E on it opens the journal at “The line is closed”. Its name is in the player's language.
- **The map.** Its backdrop is `textures/datum/map_sawmill.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| OJ01 · The register | After mission 7, and after mission 8 if it was left aside. | Two commissions in the window; the stairs go to the one picked, and to the next mission without a pick. The pick survives a reload. After mission 9 there is no such line. |
| OJ02 · Asleep | Walk round the yard before any reading. | The creature lies in its hollow and does not stir for a walk; a shot or a run beside it wakes it. |
| OJ03 · His mark | Go to V01 and measure it. | The two lines, once each; the pouch gives 2 bullets, once; tripod, hat and pouch are gone after the reading, and back after a restore to before it. |
| OJ04 · It comes | Any first mark accepted. | The roar and the line; it reaches where the reading was taken and then walks its round. |
| OJ05 · No harm | Shoot it and strike it. | Its health never changes, and each blow sets it after the Surveyor. |
| OJ06 · One blow | Stand in its way. | The Surveyor is brought down from full health, and wakes at the checkpoint. A dodge in its wind-up escapes. |
| OJ07 · Hidden | Break its sight and go into each kind of hiding place. | It comes to a gap if it saw them go in, waits its time, and leaves. It never reaches the middle. |
| OJ08 · The whole job | Measure all four and file, on every level. | A way without being caught or shooting exists on every level (`tests/hard_routes_spec.lua`), and one run is done in the engine. |
| OJ09 · Home | Close the debrief. | The basement's same visit, with the tripod and the hat, the line struck through, the entry, and the same next mission. |
| OJ10 · The edge | Play on. | 6 bullets at the start of mission 8, 14 of mission 9 and 8 of mission 10, and 4, 12 and 6 for who left the job aside. |
| OJ11 · The legend | Play missions 3 to 7. | Each of its four mentions, once, in both languages. |

## Delivery

- **C7.7a (done):** the Rhinoceros Bug itself: its model, its sounds and its conduct (`domain/creature.lua`), and the definition with its domain tests (`tests/sawmill_spec.lua`, the route search).
- **C7.7b (done):** the ground, its props and map in the engine (`tools/gen_sawmill.py`), and `tools/omw_probe.sh --sawmill B111 [--level LEVEL]`, which plays OJ02 to OJ08 ([results](openmw.md#c77-the-rhinoceros-bug-and-the-open-job-31-december-2026)).
- **C7.7c (done):** the campaign: the register's second line, the way back, the keepsake, the edge and the legend, with OJ01, OJ09, OJ10 and OJ11 in the campaign's, the orchard's and the station's probes.
