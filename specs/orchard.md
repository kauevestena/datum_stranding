# The far orchard (mission 6)

The sixth mission of the [ten-mission campaign](world-and-story.md#campaign), and the first of the three **truth missions** (6, 7 and 8), each a survey job that shows the Surveyor part of the truth. The White Dovers send the Surveyor to fence the east rows of an old orchard beyond a stream, so their pickers can work it before the harvest. The orchard's east edge looks across the stream to the people the White Dovers call outsiders. Their fence lies flattened, their houses stand empty, and their families shelter in a culvert under the track. One of them comes up to speak to the Surveyor.

The definition is [specs/fixtures/orchard-06.json](fixtures/orchard-06.json). It uses the same schema and rules as [the old quarry](quarry.md), with its two base candidates and patrol species, plus a `truths` section described here. Its numbers are prototype defaults. The name and the place are the owner's choice ([Q25](open-questions.md#decided)), and so is [the outsider the Surveyor meets](#the-outsider) there.

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| What Kauê protects: the outsiders. | The shelter's chalked note: Kauê brought the families water, and they wait for his word. |
| Their ordinary fences, which the creatures overrun. | The outsiders' fence across the stream: wire and wooden posts, flattened inward for thirty metres, mended before with three kinds of wire. |
| That they have no Carbolife and shelter where they can. | No glowing strip on their fence; houses barred from inside and broken in; families living in a culvert. |
| What a survey line means to them. | [Dalva](#the-outsider) picks the east rows at night, the ones the Surveyor is measuring a fence for. |

It reveals the outsiders as they are now, and nothing of why. It does not reveal the cause of the Waking or why sunlight works (mission 7), the White Dovers' own lines and earlier attacks on outsiders (mission 8), the Surveyor's name, the father or the morning raid (mission 10). The names on the houses' wall are the outsiders' own: outside the fences the White Dovers' rule of “No names, no weaknesses” does not hold.

## Layout

The orchard is an east-north-up frame (`orchard-enu`) centred on B61, the mark at the orchard's gate. A sunlit clearing round it is the refuge: full sunlight within 18 m of B61, penumbra to 22 m. East of the gate the orchard's rows run about 140 m to a stream; the fence goes along the last rows, on this bank. Beyond the stream the ground rises to the outsiders' land. A track comes in from the south-west, and the south lane crosses the stream on a culvert. The rest of the ground is at sun level 5, in the morning haze off the stream.

| Place | Position (m, E N U) | Cover | From B61 (gate) | From B62 (windmill) |
| --- | --- | --- | --- | --- |
| Spawn on the track | −40, −60, 0 | — | — | — |
| B61 gate mark (refuge centre) | 0, 0, 0 | — | — | — |
| B62 windmill mark | 145, 60, 5 | — | — | — |
| G01 control, the west track | −70, 20, 1 | 0 | GOOD · H 0.58 mm (73 m) | GOOD · H 0.92 mm (219 m) |
| G02 fence corner, the north-east rows | 110, 90, 3 | 1 | USABLE · H 1.22 mm (142 m) | GOOD · H 0.99 mm (46 m) |
| G03 fence corner, the stream bend | 140, 20, 4 | 1 | USABLE · H 1.22 mm (141 m) | GOOD · H 0.98 mm (40 m) |
| G04 fence corner, the south-east rows | 110, −60, 3 | 1 | USABLE · H 1.18 mm (125 m) | USABLE · H 1.18 mm (125 m) |
| G05 control, the south lane | 20, −90, 0 | 0 | GOOD · H 0.62 mm (92 m) | GOOD · H 0.87 mm (195 m) |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE | OUT_OF_RANGE |

The last rows of trees along the east edge (the `ORCHARD_EDGE` cover region) are cover class 1: their crowns hide part of the sky over G02 to G04. Both candidates stand in the open. The fence line G02–G03–G04 is 161.60 m from reduced coordinates. The register gives B61 at (6100, 2600, 30) and B62 at (6245, 2660, 35), in one frame, so a point reduces to the same ground from either mark: G01 reduces to (6030, 2620, 31). These values are the definition's golden, reduction and base-choice cases, and the domain tests check them.

## The choice of base

The register lists two candidates (`BC.compare`), with the quarry's rules:
- the choice is made at the register and kept in the campaign record;
- the mission runs from the chosen mark;
- the stairs refuse without a choice.

| Mark | Setup | Grades | Fence worst H |
| --- | --- | --- | --- |
| B61 · the orchard gate | In the light: installation, setup and submission inside the refuge. | 2 of 5 GOOD; the three fence corners USABLE | 1.22 mm |
| B62 · the old windmill | In the open, 134 m beyond the bright ring, by the east rows where a bee keeps watch. | 4 of 5 GOOD; G04 USABLE | 1.18 mm |

The windmill grades two more marks GOOD, at the cost of a setup far from the light; neither grades all five, because G04 lies 125 m from both. The debrief names the other mark (`BC.unchosen`).

## The truths

A truth mission's `truths` section lists **truth sites**: places the Surveyor sees on the job, beyond the fence. Unlike a clue, a truth site is not looked for: each lies within the section's sight radius (`truths.sightRadiusM`, 30 m) of a survey mark, so measuring every mark always shows it, and the definition's validation checks that. Like a clue, it stays 4 m from every mark and trap site.

| ID | Where | Nearest mark | What the Surveyor sees |
| --- | --- | --- | --- |
| S61 · The outsiders' fence | 165, 28, 3, on the stream's far bank | G03 (26 m) | Wire and wooden posts with no glowing strip, flattened inward for thirty metres, mended before with three kinds of wire. |
| S62 · The empty houses | 128, 112, 3, on the rise past the stream | G02 (28 m) | Houses built from whatever was to hand, their doors barred from inside and broken in, a pot on a cold fire, names painted on the wall and some crossed out. |
| S63 · The shelter | 128, −73, 2, at the culvert's mouth under the south lane | G04 (22 m) | Blankets, a water drum, a child's drawing of a fence that glows all the way round, and a chalked note: the fence down for the third time since the rains, Kauê brought water, they stay until he says. |

### The rules in the domain

`domain/truths.lua` holds them, which `domain/mission.lua` calls (C4.2):

- **Sighting.** The first time the Surveyor comes within the sight radius of a site (horizontal distance), the domain reports it (`TRUTH_SEEN`) and the HUD says the site's line once (`story.truth.<ID>.seen`, in the Surveyor's words) and the journal gains its entry (`story.truth.<ID>.title` and `.text`), in its own group after the clues. The report keeps how many were seen (`report.truths`).
- **Knowledge.** What has been seen is kept over a checkpoint's restore and a load, like a clue.
- **Never in the way.** A truth site never blocks a survey action or the report, and it never changes a grade.
- **The debrief.** Its last line is the Surveyor's own (`report.orchard.truth`), about one of the many peoples the White Dovers call outsiders, after the White Dovers' closing message, once every site has been seen, which a complete survey ensures.
- **The basement.** The next visit adds the lore entry “The outsiders” (`lore.OUTSIDERS`), in the Surveyor's words. It says that the White Dovers use the word for everyone beyond their borders, as if they were one people, and that the Surveyor does not know how many peoples there are, or what most of them are like ([Q51](open-questions.md#decided)). So it speaks only for those past the stream, and nothing in it hints at who sets the snares.

The same section serves missions 7 and 8, each with a truth kind of its own.

## The outsider

The Surveyor meets one outsider face to face (the owner's choice, 25 December 2026, [Q25](open-questions.md#decided)): the first person beyond the fences to speak to them. C6.5 built the meeting ([results](openmw.md#c65-dalva-26-december-2026)); the positions and distances are working values, in the definition's `outsider` section.

**Who she is.** Dalva, in her sixties, lives in the culvert with the other families. She wears a faded headscarf, a mended cardigan and a man's rubber boots, and carries an empty fruit sack. She is tired, dry and not afraid. She gives her name at once and does not ask for one: outside the fences nobody hides a name, and she knows the White Dovers do. Her name is a working name and refers to no real person.

**Where.** On this side of the stream, on the orchard's edge between G04 and the south lane, about 11 m from each and in sight of the culvert. She stands in plain sight there from the start of the mission, so every complete survey passes her.

**The meeting.**

1. **She calls.** The first time the Surveyor comes within 15 m, the HUD shows her line, once.
2. **E within 2.5 m** opens the talk: a window over the paused game, like [Kauê's account](divide.md#kauê-and-the-duel), with her words one page at a time. Space reads on. Esc leaves, and E starts it again.
3. **After the last page** the talk is over. E by her again shows one short line. Once the Surveyor is more than 40 m away she has gone back down to the culvert.

**What she says** (drafts; the pt-BR goes through the owner's review like every text):

| | English | Português |
| --- | --- | --- |
| Call | You, with the antenna. Come closer. | Você aí, da antena. Chega mais perto. |
| Page 1 | I'm Dalva. We still say our names out here. You don't have to tell me yours. I know the rule. | Eu sou a Dalva. Aqui fora a gente ainda diz o nome. Não precisa me dizer o seu. Eu conheço a regra. |
| Page 2 | We're thirty-one down there. The fence fell again and the houses are no good now. Kauê brings the water. He says to wait, so we wait. | Somos trinta e um lá embaixo. A cerca caiu de novo e as casas não prestam mais. O Kauê traz a água. Ele diz para esperar, então a gente espera. |
| Page 3 | That line you're measuring. We pick those rows too, at night, when your people have gone home. It's most of what the children eat. | Essa linha que você está medindo. A gente também colhe nessas fileiras, de noite, quando a sua gente já foi embora. É quase tudo o que as crianças comem. |
| Page 4 (C7.7, [the legend](sawmill.md#the-legend)) | My mother met the big one, once. She had no gun, or I would not be here. She lay down in a ditch until it forgot her. | Minha mãe topou com o grandão, uma vez. Não tinha arma, senão eu não estaria aqui. Deitou numa vala até ele se esquecer dela. |
| Page 5 | You don't have to answer. I know, you only measure. Go on, finish. It's better for us both if nobody saw us talking. | Não precisa responder. Eu sei, você só mede. Vai, termina. É melhor para nós dois que ninguém tenha visto a gente conversar. |
| Again | Go on. Before they come looking for you. | Vai. Antes que venham te procurar. |
| A creature near | Not now! Run! | Agora não! Corre! |

The Surveyor says nothing, as the rule taught them. There is no choice to make here: the line gets measured either way, and that is the point.

**The rules.**

- **Never in the way.** She is optional, like a clue. Not speaking to her never blocks a survey action or the report, and speaking to her changes no grade. No survey action is within reach of her, so E there is always hers.
- **While a creature is after the Surveyor** she does not talk: E shows her warning instead, at once, over any line still being read, which comes back after it.
- **Nothing hurts her.** The Surveyor's tools and the creatures do not affect her, and she cannot be robbed.
- **What is kept.** A finished talk is knowledge, like a truth: a restore and a load keep it. The report tells whether they spoke.
- **Afterwards.** The debrief gains the Surveyor's own line after the mission's last one: *Her name is Dalva. She told me without my asking.* / *O nome dela é Dalva. Ela me disse sem eu perguntar.* The next visit to the basement adds the entry “Dalva” in the Surveyor's words, which also says that they told nobody. Neither appears if they did not speak.
- **For the campaign.** Mission 6's result keeps whether the talk was finished, for the end of her story.

**The end of her story** (the owner's choice, 26 December 2026, [Q35](open-questions.md#decided)). Dalva dies in the morning raid, and the player learns it from Kauê in his [last account](divide.md#dalvas-page), only if the Surveyor finished the talk here. Nothing before that says or hints at it: missions 7 to 9 do not mention her.

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 8: a [pack](bestiary.md#the-ant) of two ants (A61) along the stream's far bank; three [bees](bestiary.md#the-bee), at the dead hives (H62), north of the gate (H63) and in the east rows (H61); two [ladybugs](bestiary.md#the-ladybug), by the south lane (L61) and round the west field (L62); a [cricket](bestiary.md#the-cricket) (C61) in the young rows south-east of the gate | ant 4.6 m/s, bee 4.0 m/s, ladybug 3.2 m/s, the cricket in leaps of 8 m | ant 15, ladybug and cricket 25, a bee's one sting 45 | none |
| Hard | 12: those of Medium, an ant alone (A62) by the track, two more bees, in the north rows (H64) and by the stream (H65), a third ladybug (L63) in the south-east | ant 4.8 m/s, bee 4.5 m/s, ladybug 3.6 m/s, the cricket in leaps of 8 m | ant 20, ladybug and cricket 34, a bee's one sting 60 | none |
| Survival | as Hard | as Hard | as Hard | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

On every level, Easy included, a [butterfly](bestiary.md#the-butterfly) (Y61) limps round a small loop in the open field north of the clearing, beside the way from G01 to G02. It harms no one.

The levels' other values are the quarry's. H61's walk passes within 25 m of G02, G03 and G04. A61 walks the far bank among the outsiders' ruins, past the broken fence. The creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants).

## Clues

| ID | Kind | Where | What it hints |
| --- | --- | --- | --- |
| K61 · Dead hives | mystery | 40, 60, 1, at the foot of the orchard | Insects killed by spraying: every hive full of dead bees, packed in as if they all came home at once, empty sprayer drums behind them. |
| K62 · Pickers' board | world | −6, 8, 0, on the gate post | The rows and their fruit, the gate shut at dusk, nobody alone in the east rows; and in another hand, that the rows used to hum in spring. |

They follow the [clue-writing rule](world-and-story.md#the-mystery): the bees died of what was sprayed, and the orchard went quiet. The whole cause is mission 7's.

## Ground and engine placement

C4.3a built the ground in the engine ([results](openmw.md#c43a-the-far-orchard-18-december-2026)) with these values.

- **Generation.** A `tools/gen_orchard.py` (seed 6101) with a block of exterior cells of its own, x 60 to 65 and y −2 to 3 (region `far_orchard`, cloudy), written into `content/datum.omwaddon` after the watchpost, with B61 at `E.ORCHARD_ORIGIN`.
- **Time.** The mission runs at 09:00.
- **The stream.** Its bed (`layout.streamEN`) runs north to south 13 to 24 m east of the fence corners, running low between stones and reeds, with the culvert where the south lane (`layout.laneM`) crosses it. The outsiders' fence (`layout.outsidersFenceEN`) follows its far bank.
- **Props.**
  - The orchard's rows: apple and pear trees, their crowns over the east rows making the cover.
  - The gate, with the pickers' board on its post.
  - The old windmill beside B62.
  - The hives and the sprayer drums.
  - Beyond the stream, the outsiders' fence along `layout.outsidersFenceEN`, flattened at S61, and the houses on the rise.
  - The culvert, with the shelter's blankets and drum.
- **The map.** Its backdrop is `textures/datum/map_orchard.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| OR01 · Commission | After the watchpost's debrief the basement hands over the orchard's briefing. | The briefing reads in both languages and names both candidate marks and the fence's corners. In the campaign it ends with a line on [the flash drive](basement.md#the-flash-drive). |
| OR02 · Choice | At the register the Surveyor compares the two marks and chooses one. | Two rows, as `BC.compare` gives them. Keys 1 and 2 pick them. The choice survives a reload. |
| OR03 · From the gate | Choose B61: install and set up in the refuge, measure the five marks. | G01 and G05 GOOD, G02 to G04 USABLE; the fence worst H is 1.22 mm. |
| OR04 · From the windmill | Choose B62: set up 134 m beyond the bright ring. | All but G04 GOOD; the fence worst H is 1.18 mm. |
| OR05 · Unchosen mark | Read the debrief. | It names the other mark with its grades, as a choice and not a lost mark. |
| OR06 · The truths | Measure the fence corners. | At each, the truth site beyond the stream comes into sight: its HUD line once and its journal entry. Any complete survey shows all three; a restore or a load keeps them. |
| OR07 · Creatures | On Medium, H61 walks the east rows and A61's pack the far bank. | All stay on the ground and out of the refuge. The bee hums, its sting can be dodged, and once it lands the bee dies; the ants can be dodged. |
| OR08 · Clues | Find K61 and K62. | Each is added to the journal; the report shows clues found out of two. |
| OR09 · Basement | Close the debrief. | Its last line is the Surveyor's own; home in the basement the journal has the lore entry “The outsiders”. |
| OR10 · Spoilers | Nothing more than this mission's truth is told. | No mission 6 text names the Surveyor, explains the Waking or why sunlight works, or tells of White Dover attacks, soldiers or raids, in either language. Kauê may be named. |
| OR11 · The outsider (C6.5) | Walk to G04, then to the woman on the lane, and press E. | Her call shows once within 15 m; five pages in both languages; the game is paused; Esc leaves and E starts again. Afterwards the debrief's line and the lore entry “Dalva” are there, over a restore and a load too. |
| OR12 · Passing by (C6.5) | Survey the five marks without speaking to her. | The report is the same but for her line, and the basement has no entry on her. With a creature in pursuit, E shows her warning and opens nothing. |

## Delivery

Mission 6 is built in milestone C4 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C4.1 (this spec):** the definition with its two candidates, its species and its truth sites; the validation of a `truths` section; the texts in both languages; and the domain tests (`tests/orchard_spec.lua`: the golden, reduction and base-choice cases, a complete run from each mark, the truth sites' placement and validation, and OR10). Mission 6 is listed in `Campaign.MISSIONS` with `built = false` and its lore entry OUTSIDERS.
- **C4.2 (done):** the truths in the domain (`domain/truths.lua`): sighting, the HUD line, the journal's entries, keeping them over a restore and a load, the report's count and the debrief's last line, with their tests in `tests/orchard_spec.lua`.
- **C4.3:** the orchard's ground, props and map in the engine (C4.3a, done: [results](openmw.md#c43a-the-far-orchard-18-december-2026)); mission 6 joining the campaign, the truth sites in the engine and the probes for OR01 to OR09 (C4.3b, done: [results](openmw.md#c43b-into-the-orchard-18-december-2026)).
- **C6.5 (done):** [the outsider](#the-outsider): her place, her talk and what is kept in the domain (`domain/outsider.lua`); her figure (`tools/gen_people.py`), with a face made as Kauê's was (`tools/gen_people_heads.py`); the talk's window, which the account's became (`scripts/datum/talk.lua`); and the probes for OR11 and OR12 ([results](openmw.md#c65-dalva-26-december-2026)).
