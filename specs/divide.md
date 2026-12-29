# The divide (mission 10)

The last mission of the [ten-mission campaign](world-and-story.md#campaign), and its third [story mission](world-and-story.md#canon-writers-only) after [the silent watchpost](watchpost.md) and [the breach](breach.md). It is the morning after the breach. The White Dovers send the Surveyor up the divide, the bare ridge above the upper settlement between their land and the outsiders' valley, to mark the crest's corners for an outer line. Halfway through the job the Surveyor's fix turns false: someone is spoofing the satellites, as the spoofer planted at [the watchpost](watchpost.md#the-planted-spoofer) did. The Surveyor stops, checks the solution and locks the pack's anti-spoofing filter on the true signals. Then every signal is drowned: a jammer. A few seconds later Kauê walks up from the valley, alone, the spoofer and jammer in his shield. He has come to talk. Enraged by the breach, the Surveyor tries to kill him. In the fight Kauê says the Surveyor's name, and when he falls, mortally wounded, he tells the rest: the friendship with the Surveyor's father, the father's part in the White Dovers' killings, and the morning raid. Then he dies, and the game ends.

The definition is [specs/fixtures/divide-10.json](fixtures/divide-10.json). It uses the same schema and rules as [the breach](breach.md), with one base mark and, in place of the breach's `attack`, a `duel` section of kind `divide` described here. Its numbers are prototype defaults. "The divide" / "O divisor" keeps its place and its name; the owner has made [the fight harder](#the-harder-fight) and [the friendship](#the-friendship) the main part of the story ([Q29](open-questions.md#decided)). The Surveyor is called Luan or Lua, by the model the player chose ([the name](#the-name)).

## What it reveals

Everything the [revelation rules](world-and-story.md#campaign) kept for mission 10, from Kauê:

| The Surveyor learns | How |
| --- | --- |
| The Surveyor's name, [Luan or Lua](#the-name), and how Kauê knows it. | Kauê says it in the fight, as his shield breaks (`story.divide.hud.name`); the Surveyor asks how he knows it. The account's first page answers: the father told him both their names. |
| Kauê and the father were best friends: **the main part of the story**. | The account's second page; from C6.9, [four pages of ten](#the-friendship) and two lines after the shield breaks. |
| The White Dovers killed the outsiders in their camps, and the father went with them as a soldier, because refusing meant his family put outside, a death sentence. | The account's third and fourth pages. |
| The morning raid: the White Dovers killed around two hundred of Kauê's people the morning before the breach, and that is why he opened the fence. | The account's fifth and sixth pages. |
| Dalva, whom the Surveyor met at [the orchard](orchard.md#the-outsider), died in that raid. | [Her page](#dalvas-page), only if they spoke. |

How the creatures set snares is never answered ([Q08](open-questions.md)). The account tells of the killings without showing them, as the [tone](world-and-story.md#characters) requires: no attack on a person is shown, in the account or on the divide.

## Layout

The divide is an east-north-up frame (`divide-enu`) centred on B101, the survey pillar on the crest's west shoulder. It is morning and the ridge is open grass: the whole crest is at sun level 6, and within 18 m of the pillar, level 7. No creature comes onto the divide in that light, on any level: this mission has no patrols, no snares and no creatures of its own. The crest runs north to south through the pillar (`layout.crestM`). East of it the ground falls to the valley, and a track (`layout.valleyTrackM`) climbs from the valley to the crest: Kauê's way up.

This mission offers one base mark, the pillar: there is no choice of base.

| Place | Position (m, E N U) | Cover | From B101 |
| --- | --- | --- | --- |
| Spawn on the track up from the settlement | −60, −10, −6 | — | — |
| B101 the crest's pillar (refuge centre) | 0, 0, 0 | — | — |
| D01 control, the old cairn on the west shoulder | −55, 30, −4 | 0 | GOOD · H 0.55 mm (63 m) |
| D02 the crest's north corner | 90, 80, 3 | 0 | GOOD · H 0.69 mm (120 m) |
| D03 the crest's south corner, in the thorn scrub | 95, −70, 2 | 1 | USABLE · H 1.16 mm (118 m) |
| Kauê's way in, `duel.entryM` | 200, −20, −14 | — | 201 m |
| Beyond the range | 252 m from the base | — | OUT_OF_RANGE |

The thorn scrub at the crest's south corner (the `THORN_SCRUB` cover region) is cover class 1. The outer line for the report is D02 to D03, 150.08 m. The register gives B101 at (10100, 3100, 240), so D01 reduces to (10045, 3130, 236). These values are the definition's golden and reduction cases, and the domain tests check them.

## Kauê and the duel

Mission 10 is one of the special missions with more checkpoints between its stages ([Q07](open-questions.md#decided)). Each checkpoint keeps what was measured before it, and what the duel has done.

| Stage | What happens | Checkpoint on reaching it |
| --- | --- | --- |
| 1 · The track | The spawn on the track up from the settlement, in the early sun. | `ENTRY` |
| 2 · The base | The base installed and set up at B101, by the pillar. | `ACTIVE_BASE` |
| 3 · The crest | D01 and D02 accepted (`duel.afterPointIds`). | — |
| 4a · The spoof | The moment D02 (the last of them) is accepted, the fix turns false, with Kauê out of sight below the skyline at his way in (`duel.entryM`). The RTK panel still reads a valid class with small H/V, as a spoofed receiver does, but the position it reports walks away from where the Surveyor stands, at `duel.spoof.driftMps` towards the valley, up to `duel.spoof.maxOffsetM`: the map's position marker slides off and the panel's baseline length changes while the Surveyor stands still. Every observation is refused (`SPOOFED`, `story.divide.spoofed`: the fix does not agree with the mark). After `duel.spoof.hintSeconds` the HUD reads the Surveyor's doubt (`story.divide.hud.spoofed`: the fix walking off again, as at the watchpost), then how to check it (`story.divide.hud.check`). | — |
| 4b · The check | Standing still for `duel.spoof.stillSeconds` after the hint opens the solution check ([below](#the-solution-check)), over the paused game, without the steps it named at the watchpost and with no theory panel: the SPOOFING panel was taught there. In the check, Space when its sweep crosses the true signals' peak locks the anti-spoofing filter (`FILTER_LOCKED`); a miss locks onto the counterfeit, and the sweep starts again after `duel.filter.retrySeconds`. Esc closes the check, the spoof going on; standing still opens it again. When the filter locks, the fix snaps back to the Surveyor's true position and the HUD reads `story.divide.hud.filter`. | — |
| 4c · The jam | At once, every signal is drowned. Over `duel.jam.lessonSeconds` the panel's satellite count falls to none; then the RTK panel reads RTK JAMMED with no satellites ([controls and HUD](controls-and-hud.md#feedback-states)), live H/V and the base line clear, and every observation is refused (`JAMMED`, `story.divide.unfinished`), anywhere on the divide. The HUD reads `story.divide.hud.jammed`, and the JAMMING theory panel opens. | — |
| 4d · Kauê | `duel.revealSeconds` after the JAMMING panel closes, Kauê shows himself: he comes over the ground `duel.comesAtM` (30 m) from the Surveyor, on the valley's side of them (towards `duel.entryM`), wherever on the divide they are, and walks straight to them at `duel.walkMps`. He is put there while the JAMMING panel covers the game, so nobody sees him appear, and speaks within about ten seconds of the panel's close. The HUD reads `story.divide.hud.approach`, then the objective, “Defeat Kauê” / “Derrote o Kauê” (`story.divide.hud.objective`). The jam holds while his shield does. | `KAUE`: the base, D01 and D02 kept, the filter locked, the jam on, Kauê at his way in |
| 5 · The shield | Kauê stops `duel.holdM` (6 m) from the Surveyor and talks: within `duel.speakRadiusM` (20 m), one of his lines (`duel.lineIds`) every `duel.speakSeconds`, the first of them [in close-up](#the-close-up) as he walks up. He never shoots. His shield blocks every round while it holds (`story.divide.hud.blocked`). A facão strike on it counts towards its break (`shieldStrikes` by level). When the Surveyor comes within `duel.bashReachM` (2.5 m), he bashes with the shield, after a windup the dodge can escape, and steps back to his hold. From further off he charges, and twice on the way the jam bursts into the pack ([the harder fight](#the-harder-fight)). When the shield breaks, the jam ends and the fix comes back (`story.divide.hud.shield`), and Kauê cries out the Surveyor's name (`story.divide.hud.name`); the Surveyor asks how he knows it (`story.divide.hud.ask`). | `SHIELD`: Kauê's shield broken, his health whole |
| 6 · The wound | With the shield broken, rounds and facão strikes wound him, as they do a creature. He never attacks again: he backs away, pleading, with two lines of his own. When his health (by level) runs out he falls, fatally wounded and still breathing, and does not get up (`story.divide.hud.down`). | — |
| 7 · The account | E within `duel.kneelReachM` (2 m) of him kneels by him and opens his last account: `duel.accountPages` (10) pages in his words, read one after another as the video's frames are. When the last page is closed, he dies. | — |
| 8 · The end | The last frame: Luan kneels in the grass of the divide and weeps, holding the body of his father's best friend (`story.divide.end`). Then the credits roll and the game returns to the title screen. | — |

Nothing can bring the Surveyor down before Kauê shows himself: the divide has no creatures, and he is not in the world until the jam's lesson ends. A save and a load during the spoof, the check or the jam's lesson keep the stage, the false position and the time left. A knockout before the shield breaks restores `KAUE`: the Surveyor by the pillar with D01 and D02 kept, the filter locked and the jam on, Kauê back at his way in with his shield whole, coming again; neither theory panel opens again, and the spoof does not come back. After it breaks, it restores `SHIELD`: Kauê at his hold with his shield broken and his health whole. D03 can be measured once the jam has ended, but nothing waits for it: the outer line is never filed.

### The harder fight

The owner's choice (26 December 2026, [Q29](open-questions.md#decided)): the story stays, and the fight is harder. C6.9 built it ([results](openmw.md#c69-the-last-fight-and-the-friendship-26-december-2026)). The numbers are first values (`duel.charge`, `duel.burst`, `duel.levels`).

Kauê still wants to talk, and he still never shoots. But the Surveyor has come from [the attack](breach.md#the-attack) and will not stop, so he fights to stop them: to knock them down and make them listen.

- **The charge.** From 4 to 12 m away he sinks behind the shield, for the level's windup, and runs at the Surveyor at 5.5 m/s in a straight line, 3 m past where they stood and at most 10 m. If it lands (within 1.3 m) it knocks them down for 1 s. A dodge to the side escapes it, and then he stumbles for 1.6 s with his side open: that is the moment to strike. He charges about every 7 s while the Surveyor is within 12 m, and closer in he bashes as before. The first time, the HUD says how to meet it (`story.divide.hud.charge`).
- **More blows.** The shield takes twice the facão strikes to break. Rounds still do nothing to it.
- **The jam turned on the Surveyor.** Each time a third of the shield is gone, its jammer bursts into the pack, twice in the fight: for 3 s the panel and the map read nonsense, the earpiece shrieks and a haze closes in from the edges of the picture. Kauê uses it to run round the Surveyor and charge from another side. The keys never change what they do. The burst has no flashes, and the Options menu can turn its haze and its noise down or off, each on its own.
- **No rest in the light.** While the shield holds, the full light by the pillar does not heal the Surveyor, as [it does everywhere else](encounter-tuning.md).

| Level | Shield (facão strikes) | Bash | Charge | Health once broken |
| --- | --- | --- | --- | --- |
| Easy | 6 | 15 | 20 | 50 |
| Medium | 8 | 20 | 30 | 75 |
| Hard | 10 | 30 | 40 | 100 |
| Survival | 12 | 34 | 45 | 100 |

No single hit brings the Surveyor down from full health. The windups, the recoveries and the checkpoints stay: `KAUE` before the break and `SHIELD` after it.

**When the shield breaks, he stops fighting.** He says the name, he does not bash or charge again, and he backs away with his hands open. The player has to go on alone. Every `duel.pleaSeconds` (9 s) he says one of two lines that the player cannot place yet (`duel.pleaIds`):

| English | Português |
| --- | --- |
| Kauê: You fight the way he did. | Kauê: Você luta do jeito que ele lutava. |
| Kauê: I held you once. You were this small. | Kauê: Eu já te peguei no colo. Você era deste tamanho. |

**The final blow does not kill him.** Whatever tool it comes from, it leaves him fatally wounded: he falls, still breathing, and lives as long as the story takes. He dies when he has finished telling it.

### The name

**Luan** for the man, **Lua** for the woman (the owner's choice, 26 December 2026, [Q30](open-questions.md#decided)). C6.9 built it. This spec writes “Luan” for either. Each text that says the name takes it from the save's protagonist, in English too:

| Text | Man | Woman |
| --- | --- | --- |
| Kauê's cry (`story.divide.hud.name`) | Kauê: Luan. Luan, stop! · Kauê: Luan. Luan, pare! | Kauê: Lua. Lua, stop! · Kauê: Lua. Lua, pare! |
| The account, every page that says the name | Luan | Lua |
| The last frame (`story.divide.end`) | Luan kneels… · Luan se ajoelha… abraçado… | Lua kneels… · Lua se ajoelha… abraçada… |

- The account has no other word that depends on the Surveyor's gender.
- “Lua” is as much a secret before the cry as “Luan” is. In Portuguese it is also the moon, so no text of missions 1 to 9 may use the word in a way that points at the name. No text uses it today.

### The friendship

The friendship between Kauê and Luan's father is the main part of the mission's story (the owner's words, 26 December 2026, [Q29](open-questions.md#decided)). The White Dovers' killings, the raid and the fence are what was done to that friendship. So Kauê's account grows from seven pages to ten, and four of them are about the two men alone. C6.9 built them. The owner approved pages 2, 3 and 4 as written, and chose a quieter page 7, bitter and not full of hate (26 December 2026, [Q37](open-questions.md#decided)). Their small events are canon.

| Page | About | English | Português |
| --- | --- | --- | --- |
| 1 | The names | Luan. Your father told me that name, and his own with it. No names, no weaknesses, they say: he gave me both. Let me tell you about him. I have a little time. | Luan. Foi seu pai quem me disse esse nome, e o dele junto. Sem nomes, sem fraquezas, é o que dizem: ele me deu os dois. Deixe eu falar dele. Ainda tenho um pouco de tempo. |
| 2 | How they met | The first time I saw him, a creature had him by the leg. I had a shovel. He laughed all the way home, bleeding, and said that now I would have to put up with him. | Na primeira vez que eu o vi, uma criatura o tinha pela perna. Eu tinha uma pá. Ele riu o caminho inteiro de volta, sangrando, e disse que agora eu ia ter que aguentar ele. |
| 3 | The years together | When my roof fell, he came with the nails. When your mother was ill, I walked two days for the medicine. This scar on my brow, he sewed it himself. Badly. He said it made me handsome. | Quando o meu telhado caiu, ele veio com os pregos. Quando sua mãe adoeceu, eu andei dois dias atrás do remédio. Esta cicatriz na sobrancelha, foi ele quem costurou. Mal. Disse que eu fiquei bonito. |
| 4 | The day Luan was born | The night you were born he put you in my arms. That was when he told me the names. He said a name is no use if nobody who loves you can call you by it. | Na noite em que você nasceu, ele pôs você no meu colo. Foi aí que me disse os nomes. Disse que um nome não serve para nada se quem gosta de você não pode te chamar por ele. |
| 5 | The killings | Then the White Dovers decided who would stay inside. (As C5.8c wrote it.) | (como está) |
| 6 | Why he went | He did not choose it. (As C5.8c wrote it, to “After that day I never saw him again.”) | (como está) |
| 7 | What was left | I was bitter for years. I kept thinking that one day I would go and tell him so. Then I heard that he had died, sick, in a bed, and there was nobody left to be angry with. He was my best friend, Luan. He never stopped being that. | Fiquei anos amargurado. Sempre achei que um dia ia lá dizer isso a ele. Aí soube que ele tinha morrido, doente, numa cama, e não sobrou ninguém para eu ter raiva. Ele era o meu melhor amigo, Luan. Nunca deixou de ser. |
| 8 | The raid | (As C5.8c wrote it.) Then [Dalva's page](#dalvas-page), if they spoke. | (como está) |
| 9 | The fence | That night I opened their fence. I did to your people what they did to mine. The families inside paid for it. I know that now. I knew it then. Then the page on the flash drive, in the campaign. | Naquela noite eu abri a cerca deles. Fiz com a sua gente o que fizeram com a minha. As famílias lá dentro pagaram por isso. Eu sei agora. Eu sabia naquela hora. |
| 10 | What he asks | You look at a line the way he looked at people, as if it could be put right. Tell them the truth about this one. And say his name sometimes, Luan. Say mine. | Você olha uma linha do jeito que ele olhava as pessoas, como se desse para consertar. Conte a eles a verdade sobre esta. E diga o nome dele de vez em quando, Luan. Diga o meu. |

The campaign's account then has eleven pages, or twelve with Dalva's. The father's own name is never told to the player. The last frame and its line stay: Luan weeps, holding the body of Dad's best friend.

### Dalva's page

If the Surveyor finished the talk with [Dalva](orchard.md#the-outsider) in mission 6, Kauê's account has a page about her, straight after the one on the raid (the owner's choice, 26 December 2026, [Q35](open-questions.md#decided)). C6.5 built it. The words are a draft:

| English | Português |
| --- | --- |
| Dalva was among them. You met her by the orchard. She told me that one of theirs had stopped and listened to her, and I did not believe it. | A Dalva estava entre eles. Você a conheceu perto do pomar. Ela me contou que alguém de lá tinha parado para ouvir o que ela dizia, e eu não acreditei. |

It says that she died and nothing of how. If they did not speak, or the mission is played outside the campaign, the page is not there and nothing says that one is missing. The campaign's account has eleven pages without her and twelve with her.

### The close-up

When Kauê says his first line, the camera shows his face for `duel.closeUpSeconds` (3 s), so that the player knows the man of the flash drive's video (the owner's choice, 25 December 2026). At the distance he speaks from he is a small figure against the dawn.

- **The picture.** His head and scarf, a little from one side, against the sky. The camera goes with him as he walks on. His line stands under him, in the lower of two black bars, in the player's language. A soft light on his face, for these seconds only.
- **The Surveyor stands.** No key moves, turns, arms or opens the map until it ends. Nothing can hurt them: Kauê is too far off to bash, and the divide has no creatures.
- **Afterwards** the view is where it was, behind the Surveyor. The HUD, away meanwhile, comes back with the lines it held, but not with the one that someone is walking up: the player has seen who.
- **Once a mission.** After a knockout his lines start again, without the close-up.

### The solution check

A window of its own over the paused game, as the theory panels are, in the player's language. It shows what a surveyor would look at:

- **The fix against the ground.** How far the reported position is from where the Surveyor stands (from the mark, when they stand on one), and that it moves while they stand still.
- **The signals.** One bar per satellite tracked: every one at the same strength, and stronger than the sky allows, which real signals never are.
- **The correlation.** A scale with two peaks: the counterfeit's, tall, and the true signals', lower and a little apart from it. A line sweeps across the scale in `duel.filter.sweepSeconds`, and a band marks the true peak, its width the level's share of the sweep. Space while the line is in the band locks the filter; Space outside it is a miss. The hint reads “Space when the line crosses the true peak”.

The check is a game's simplification of signal-quality monitoring and authentication, labelled as such in the SPOOFING panel (N09). Missing has no cost but time: the check sweeps again, as often as needed.

### The theory panels

The spoof and the jam come with two theory panels of [mission 1's kind](measurement-tutorial.md#theory-panels) (`teaching`, with real practice, game fiction and sources), each shown once and kept in the journal under **Theory**:

| Panel | Trigger | Teaches |
| --- | --- | --- |
| SPOOFING | Mission 5's: the first time the solution check opens at [the watchpost](watchpost.md#the-planted-spoofer); mission 10 does not show it again | A spoofer broadcasts counterfeit satellite signals, usually stronger than the real ones, so a receiver reports a good fix at a false position or time. The signs: a position that drifts or jumps while the antenna stands still, signals all at one unusual strength, a clock that jumps. The defences: signal authentication (Galileo's OSNMA), cross-checks between constellations and sensors, and watching the correlation, where a counterfeit shows as a second peak. Fiction: the pack's one-key filter, and a spoofer planted on a fence line (at the watchpost) or carried in a shield (on the divide). |
| JAMMING | When the satellite count reaches none | A jammer drowns the satellites' faint signals in noise on their frequencies: a receiver tracks fewer and fewer satellites, then none, and has no position at all. Unlike a spoof it is plain to see, but nothing can be measured until it stops or the receiver leaves its reach. Operating one is illegal in most countries. Fiction: a jammer carried in a shield, whose reach covers the whole crest. |

Their sources are real ones (EUSPA on Galileo OSNMA; Humphreys and others, *Assessing the spoofing threat*, ION GNSS 2008; GPS.gov on GPS jamming; the FCC on jammer enforcement), named in each panel's Sources part. The texts are `theory.SPOOFING.*` and `theory.JAMMING.*`.

### By level

| Level | Shield (facão strikes) | Bursts at strike | Health once broken | Bash · charge | Windup · recovery | Filter band (share of the sweep) |
| --- | --- | --- | --- | --- | --- | --- |
| Easy | 6 | 2, 4 | 50 | 15 · 20 | 1.4 s · 2.4 s | 20 % |
| Medium | 8 | 3, 6 | 75 | 20 · 30 | 1.1 s · 2.0 s | 14 % |
| Hard | 10 | 4, 7 | 100 | 30 · 40 | 0.9 s · 1.6 s | 10 % |
| Survival | 12 | 4, 8 | 100 | 34 · 45 | 0.8 s · 1.4 s | 8 % |

The spoof and the jam are otherwise the same on every level: the spoof drifts 1.0 m/s up to 35 m, its hint after 4 s, the check after 2 s standing still, a sweep of 2.5 s with 1.0 s before a retry, the jam's lesson over 3 s and Kauê 2 s after its panel closes. The owner keeps these values for the first playtests ([Q31](open-questions.md#decided)).

The pistol's six rounds do 25 each and the facão 12.5 a strike, as everywhere: on Medium three rounds, or six strikes, after the shield. No blow brings the Surveyor down alone; three bashes in a row on Survival do.

### The rules for the domain

`domain/duel.lua` holds the duel's rules, which `domain/mission.lua` calls (C5.6). The engine tells the domain where Kauê is in each update (`kaue`) and reports the Surveyor's hits on him (`KAUE_HIT`, with the tool as its target):

- **The spoof.** The rules are `domain/spoof.lua`'s, shared with [the watchpost](watchpost.md#the-rules-for-the-domain); only what starts the spoof and the missing panel differ. The moment the last point of `duel.afterPointIds` is accepted, `SPOOF_STARTED`, with Kauê not yet in the world. D03 alone does not start it. While spoofed, `M.spoofed` is true: the reported position is the true one plus an offset that grows at `spoof.driftMps` towards `spoof.bearingDeg` up to `spoof.maxOffsetM`, the panel keeps the live class and H/V, and an observation is refused (`SPOOFED`, shown as `story.divide.spoofed`). After `spoof.hintSeconds`, `SPOOF_HINT`. After the hint, the Surveyor standing still (moving under `spoof.stillMps`) for `spoof.stillSeconds` is `CHECK_OPENED`, with no panel before it; the engine reports the check's closing (`CHECK_CLOSED`) and each press of Space with where the sweep was (`FILTER_PRESS`, its position from 0 to 1). A press inside the level's band around `filter.truePeak` is `FILTER_LOCKED`: the spoof ends, the offset is gone. Outside it, `FILTER_MISSED`, and the domain refuses presses for `filter.retrySeconds`.
- **The jam.** From `FILTER_LOCKED` until the shield breaks, `M.jammed` is true anywhere on the divide (his shield's jammer covers the crest; `jamRadiusM` is retired): `JAM_STARTED`, then the satellite count falls from the tracked number to none over `jam.lessonSeconds`, and at none `KAUE_JAMMED`. The RTK panel reads `JAMMED`, with no H/V and no base line: an observation is refused (`JAMMED`, shown as `story.divide.unfinished`), and one in progress is interrupted (`DWELL_INTERRUPTED`, cause `JAMMED`). The refuge does not keep it off: he is a man, not a creature.
- **His coming.** `revealSeconds` after the JAMMING panel's close (reported by the engine as a theory panel's is), Kauê comes (`KAUE_CAME`), then `DUEL_OBJECTIVE`, and the KAUE checkpoint is made. `KAUE_JAMMED` gives where the engine puts his figure (`Du.comingPoint`: `comesAtM` from the Surveyor towards `entryM`, or `entryM` itself when that is nearer), and he walks from the moment the panel closes.
- **His lines.** Within `speakRadiusM`, until he falls, `KAUE_SPOKE` with the next of `lineIds`: the first at once, then one every `speakSeconds`, in order, then from the start again. The mission's first line of all carries `closeUp`, its seconds ([the close-up](#the-close-up)); a restore starts his lines again and keeps the close-up shown. The clock stops while the Surveyor is beyond the radius. Once the shield is broken, the next of `pleaIds` every `pleaSeconds` instead (`plea`), the first after as long.
- **The shield.** A pistol hit while it holds is blocked (`KAUE_BLOCKED`). A facão hit counts (`SHIELD_STRUCK`); at the level's `shieldStrikes`, `SHIELD_BROKEN`, `NAME_SPOKEN` and `NAME_ASKED`, the jam ends, and the SHIELD checkpoint is made.
- **The bursts.** At a third and at two thirds of the level's strikes, rounded up (`Du.burstStrikes`), `JAM_BURST` with its `seconds`, then `JAM_BURST_ENDED`. Meanwhile `Du.nonsense` gives the panel and the map their numbers, new ones every 0.2 s: a class, H/V, a base line, a satellite count and a false position. An observation is still refused as `JAMMED`. A restore forgets them with the strikes; the break ends one.
- **The light.** `M.heals`: the refuge heals where it protects, but not from Kauê's coming until the break.
- **His conduct.** `Du.step` is Kauê's own conduct, which the engine runs for him as it runs a creature's (`domain/creature.lua`). While the shield holds, he closes to `holdM` from the Surveyor, wherever they go, and holds there. Within `bashReachM` he bashes: after the level's `windupSeconds` the bash lands only if the Surveyor is still within reach, so a dodge escapes it, as a creature's attack; then he steps back to his hold for `recoverySeconds`. With the Surveyor between `charge.minM` and `charge.maxM`, once `charge.everySeconds` have passed with them within `maxM`, he crouches for `windupSeconds`, then charges where they stand at that moment, `charge.pastM` beyond and at most `charge.lengthM`: within `charge.hitM` it lands, with the level's `chargeDamage` and the knockdown (`knockSeconds`), unless the Surveyor is in a dodge, on which their own script has the last word (`Du.slipped`); otherwise he stumbles for `stumbleSeconds`, without turning. In a burst he runs round them at `burst.circleMps`, the other way each time and back if something stops him, and charges when it ends. Once the shield is broken he never attacks and only backs away to his hold; once down, he does nothing.
- **The wound.** After the break, every hit takes its tool's damage from his health (`KAUE_WOUNDED`); at none, `KAUE_DOWN`, once, whatever the tool; he is not dead until `KAUE_DIED`. Hits before he comes, after he is down, or with an unknown tool are ignored.
- **The account.** Once he is down, E within `kneelReachM` of him is `KNEEL` (target `KAUE`): `ACCOUNT_STARTED`, with `accountPages`. `ACCOUNT_ENDED` from the engine when the last page closes: `KAUE_DIED` and `FINALE`. The mission's phase is then `FINALE`: nothing more runs, the RTK panel hides, and `state.finale` keeps the level, the knockouts, the active time and the points measured.
- **Checkpoints.** As in the table above. A restore before the break brings him back to `comesAtM` off the checkpoint's spawn, on the valley's side, his shield whole and his strikes uncounted; after it, to his hold `holdM` off the checkpoint's spawn, the shield broken and his health whole (`KAUE_RESET`, with where and whether broken). A checkpoint made before he came sends him away (`KAUE_WITHDRAWN`). A save and a load keep everything.
- **The objectives.** The pack's objectives are the base and the points; once he has come, “Defeat Kauê” comes before the points left, done when he is down. There is no submit.
- **The end.** Mission 10 files no report: E at the base never submits, and a submit is refused (`NO_REPORT`, shown as nothing). `Campaign.finish` after `FINALE` ends the campaign (`CAMPAIGN_ENDED`): the record's stage is `ENDED`, with the missions delivered, the finale and the level, and a load of a save made after it goes to the title screen (C5.9).

## Ground and engine placement

The ground is built (C5.7), Kauê's figure (C5.8a), his place in the mission (C5.8b), and the account and the end (C5.8c):

- **The ground (C5.7, done).** `tools/gen_divide.py` (seed 10101) builds the divide in cells of its own, x 100 to 105, with B101 at `E.DIVIDE_ORIGIN`. A broad grass top runs from the pillar out to the crest's corners at D02 and D03 and sinks a little towards the crest's ends. West, the ground falls past the cairn at D01 to the track up from the settlement. East, it falls more steeply to the valley floor, about 14 m below, where the valley track climbs to the crest. The crest has open grass, rocks half sunk in it, the station's old survey pillar beside B101, the cairn beside D01 and thorn scrub at D03, and no trees. Dead trees and shrubs grow down the valley side, conifers on the hills past the map. Seen from the pillar, Kauê's way in is below the skyline, so he walks up into sight.
- **Time.** The mission runs at 07:30, under a clear sky.
- **Kauê (his figure: C5.8a, done).** A man of his own, in the outsiders' worn clothes, with the face of [the man in the flash drive's clip](watchpost.md) ([C6.2](openmw.md#c62-kauês-face-in-mission-10-25-december-2026)) and a round shield on his left arm. He walks, stops, talks, bashes, staggers and falls; since C6.9 he also sinks behind the shield, runs with it before him, stumbles, and lies on the ground breathing. The engine never lets him shoot. He is two creatures, `ds_kaue` with the shield and `ds_kaue_bare` without it: at the break the second takes the first's place, with the shield's two halves (`ds_dv_shield_broken`) on the ground where it broke.
- **Kauê in the mission (C5.8b, done).** His own script (`scripts/datum/kaue.lua`) runs `Du.step` by his own controls, with the engine's AI off: he walks his way up, closes and holds facing the Surveyor, steps back and backs away facing them, bashes over the level's windup and talks on his arms. The Surveyor's hits never take his engine health; each one goes to the mission as `KAUE_HIT`. `scripts/datum/divide.lua` puts his figure where the duel's events say, swaps it at the break and lays it down at `KAUE_DOWN`: since C6.9 by his own group, which goes on breathing, not by the engine's death. While the engine does not move him (his cell not loaded, or the Surveyor beyond its processing range), it walks him up the track itself. His bash reaches the Surveyor in the refuge too, and his body cannot be looted. [Results](openmw.md#c58b-kauê-in-the-mission-18-december-2026).
- **The RTK panel (C5.8b, done).** RTK JAMMED with its lightning bolt, as [controls and HUD](controls-and-hud.md#feedback-states) gives it, and the fix's return. Since C5.10 its base line follows the spoof's false position and then counts the satellites down to none. Since C5.11b the count is drawn too, a bar for each satellite going out one by one (12 of the panel's 16 since [C6.10](twilight.md)), and the map puts the Surveyor at the false position, then at the IMU's once jammed.
- **The solution check (C5.11a, done).** A window of its own (`scripts/datum/check.lua`), opened while the mission says the check is open, its sweep in real time over the paused game, sending each press of Space to the mission. [Results](openmw.md#c511a-the-solution-check-24-december-2026).
- **The close-up (C6.3, done).** `scripts/datum/closeup.lua`, a static camera with a long lens that follows his figure, over the running game. [Results](openmw.md#c63-kauês-close-up-25-december-2026).
- **The account (C5.8c, done).** `scripts/datum/talk.lua` (`account.lua` until C6.5, when Dalva's talk came to share it): a window of ten pages (seven until C6.9) over the paused game, under his name, with the page's number, each page in his words in the player's language. In the campaign one more, before the last, is about [the flash drive](basement.md#the-flash-drive) and what the Surveyor did with it (`Campaign.accountKeys`). After two seconds on a page it says how to go on; Space reads on, and on the last page Space closes it, and the mission runs `ACCOUNT_ENDED`. Esc does not close it. A load while it is open opens it again at its first page. [Results](openmw.md#c58c-the-account-and-the-end-18-december-2026).
- **The burst (C6.9, done).** `scripts/datum/interference.lua`: the haze (`textures/datum/jam_haze.png`), which comes in over half a second, sways slowly and goes, and the shriek (`sound/datum/jam_burst.wav`). Each is full, low or off on the game's page in Options, Scripts, kept for every save.
- **The end (C5.8c, done).** `scripts/datum/ending.lua`, once the mission is in `FINALE`:
  - **The last frame.** A drawn still (`textures/datum/divide_end.png`, `tools/gen_video.py`): the Surveyor kneeling in the grass at sunrise with Kauê across their lap and the shield's halves beside them, and `story.divide.end` under it, in the Surveyor's gender form. It shows for nine seconds.
  - **The credits.** The same roll as the menu's Credits, scrolled over black from the lines of `scripts/datum/credits_roll.lua`, which `tools/gen_menu.py` writes from its roll in each language's menu directory. Space skips it.
  - **The title screen.** The engine's main menu over the end's own title art (`textures/datum/title_end.dds`, the title in the top band, clear of the six buttons the engine centres in the game). Return opens the menu again: the game is over, and New game, Load, Options and Exit are what remain.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| DV01 · Commission | After the breach's debrief the basement hands over the briefing. | The briefing reads in both languages and names B101 and D01 to D03, and not Kauê. |
| DV02 · The crest | Set up at B101 and measure D01 and D02. | Both GOOD. |
| DV03 · Kauê comes | Wait out the jam's lesson. | 2 s after the JAMMING panel closes: the HUD line, then “Defeat Kauê” / “Derrote o Kauê”; the KAUE checkpoint; Kauê about 27 m off on the valley's side, in plain sight, walking to a Surveyor who only waits; his first line within 12 s of his coming. |
| DV04 · The jam | Lock the filter. | The satellite count falls to none over 3 s; RTK JAMMED with no satellites and no H/V, anywhere on the divide, before Kauê is seen; an occupation interrupted; D03 refused; the HUD line once; the JAMMING panel once. |
| DV05 · He talks | Stay within 20 m. | His three lines, in order, every 6 s; he closes to 6 m and never shoots. |
| DV06 · The shield | Shoot him; then strike the shield with the facão. | Each round blocked, with its line; the shield breaks at the eighth strike; the fix returns; his cry of the name and the Surveyor's question. |
| DV07 · The bash | Close in while the shield holds. | The bash after its windup, its damage; a dodge in the window escapes it. |
| DV08 · Checkpoints | Be brought down before the break, and again after it. | Each restore puts the Surveyor by the pillar with D01 and D02 kept; Kauê 30 m off on the valley's side with his shield whole, then at his hold with it broken. |
| DV09 · The account | Bring him down and kneel by him. | Ten pages in both languages, eleven in the campaign, twelve if the Surveyor spoke to Dalva (C6.5); he dies when the last closes; the last frame; the credits; the title screen. |
| DV11 · The spoof | Accept D02 and stand still. | No Kauê in the world. The panel keeps a valid class while the reported position drifts towards the valley, 1.0 m/s up to 35 m, and the map's marker with it; D03 refused as spoofed; after 4 s the Surveyor's doubt, then how to check. |
| DV12 · The check | Stand still after the hint; miss once, then press Space in the band. | No theory panel: the check opens at once over the paused game, with its three parts and without the watchpost's numbered steps, in both languages. The miss locks onto the counterfeit and the sweep restarts after 1 s; the press in the band locks the filter, the fix snaps back and the HUD says so. Esc closes the check with the spoof still on, and standing still opens it again. |
| DV13 · Checkpoints after the jam | Be brought down before the break. | The restore keeps the filter locked and the jam on; neither panel opens again; no spoof. |
| DV14 · The close-up | Wait for him; press the dodge and map keys and move the mouse while his face is shown. | His face for 3 s with his first line under it, the HUD away, no key answered; then the view behind the Surveyor, who has not moved, and the HUD. Not again after a knockout. |
| DV10 · Spoilers | Nothing is told before its time. | The name, Luan or Lua, appears in no text of the game but Kauê's cry, the account and the last frame, in either language. The father, the camps and the raid appear only in the account and the last frame; Kauê's two lines after the break speak of a “he” without saying who. No line before he shows himself speaks of him: the spoof's and the jam's lines and refusals say only that the fix is false or that something is drowning the signals (C5.10 rewrites `story.divide.hud.jammed` and `story.divide.unfinished`, which say “he”). |
| DV15 · The harder fight (C6.9) | Fight him from the first charge to the break, on every level. | The charge read, dodged and punished; its damage and its knockdown; two bursts of the jam, 3 s each, with no key changed, the haze and the noise obeying their options; the shield breaking at the level's count; no healing in the light until then. A tested way through on every level. |
| DV16 · The final blow (C6.9) | Break the shield, then wait; then strike until he falls, with each tool. | He never attacks once it is broken, however long the player waits, and says his two lines. The last blow leaves him breathing, and he dies only when the account ends. |
| DV17 · The friendship (C6.9) | Kneel by him. | Ten pages in both languages, eleven in the campaign, twelve with Dalva's; the order of the table. |
| DV18 · The name (C6.9) | Play the end with each model, in both languages. | The cry, the account and the last frame say Luan with the man and Lua with the woman, and never the other. |

## Delivery

Mission 10 is built in milestone C5 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C5.5 (done):** the definition with its `duel` section and its validation, the texts in both languages and the domain tests (`tests/divide_spec.lua`): the golden and reduction cases, the grades, the duel's data by level, the refusals of a broken duel, and DV10's spoiler rules. Mission 10 is listed in `Campaign.MISSIONS` with `built = false` (until C5.9), last, and no lore entry after it.
- **C5.6 (done):** the duel in the domain (`domain/duel.lua`): his coming, the jam, his lines, the shield, his conduct and the bash, the wound, the account and the end, KAUE and SHIELD, the objectives and the campaign's end, with their tests in `tests/duel_spec.lua` (DV03 to DV09 in the domain).
- **C5.7 (done):** the divide's ground, props and map in the engine ([results](openmw.md#c57-the-divide-18-december-2026)).
- **C5.8a (done):** Kauê's figure: with his shield and without it, the shield's broken halves, his groups, driven by his own controls ([results](openmw.md#c58a-kauês-figure-18-december-2026)).
- **C5.8b (done):** Kauê in the mission (his script, his coming, the shield's break and his fall), the jam on the RTK panel, and the probe for DV02 to DV08 ([results](openmw.md#c58b-kauê-in-the-mission-18-december-2026)).
- **C5.8c (done):** the account window, the last frame, the credits and the title screen, and the probe for DV09 in both languages ([results](openmw.md#c58c-the-account-and-the-end-18-december-2026)).
- **C5.9 (done):** mission 10 joining the campaign after the breach (DV01), the end's save (`ENDED`), whose load goes to the title screen, and the campaign probe to the end in both languages ([results](openmw.md#c59-mission-10-in-the-campaign-19-december-2026)).
- **C5.10 (done):** the spoof and the jam in the definition and the domain (the owner's expansion, 19 December 2026): `duel.spoof`, `duel.filter`, `duel.jam` and `revealSeconds` with their validation, the spoof's rules in `domain/spoof.lua` shared with [the watchpost's planted spoofer](watchpost.md#the-planted-spoofer) (built in the same milestones, with the SPOOFING panel in mission 5's `teaching`), the JAMMING panel in `teaching`, the texts in both languages, and the domain tests for DV03, DV04 and DV11 to DV13.
- **C5.11a (done):** the solution check's window in both missions, and the divide, watchpost and campaign probes through it ([results](openmw.md#c511a-the-solution-check-24-december-2026)).
- **C5.11b (done):** the false position on the map, the satellite count drawn, and the watchpost's spoofer: its prop, its map mark and its probe ([results](openmw.md#c511b-the-spoof-and-the-jam-on-the-pack-and-the-map-24-december-2026)).
- **C5.12 (done):** Kauê's reveal, in plain sight a few seconds after the jam's lesson ([results](openmw.md#c512-kauês-reveal-24-december-2026)).
- **C6.3 (done):** his close-up at his first line ([results](openmw.md#c63-kauês-close-up-25-december-2026)).
- **C6.9 (done, [results](openmw.md#c69-the-last-fight-and-the-friendship-26-december-2026)):** [the harder fight](#the-harder-fight) and [the friendship](#the-friendship): the charge, the bursts of the jam and the new numbers in the domain; his charge and his stumble in his figure; the account's ten pages; [the name](#the-name) by the model; and the probes for DV15 to DV18, in the campaign too.
