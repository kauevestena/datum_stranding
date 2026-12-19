# The divide (mission 10)

The last mission of the [ten-mission campaign](world-and-story.md#campaign), and its third [story mission](world-and-story.md#canon-writers-only) after [the silent watchpost](watchpost.md) and [the breach](breach.md). It is the morning after the breach. The White Dovers send the Surveyor up the divide, the bare ridge above the upper settlement between their land and the outsiders' valley, to mark the crest's corners for an outer line. Halfway through the job, Kauê walks up from the valley, alone. His shield jams the Surveyor's RTK solution. He has come to talk. Enraged by the breach, the Surveyor tries to kill him. In the fight Kauê says the Surveyor's name, and when he falls, mortally wounded, he tells the rest: the friendship with the Surveyor's father, the father's part in the White Dovers' killings, and the morning raid. Then he dies, and the game ends.

The definition is [specs/fixtures/divide-10.json](fixtures/divide-10.json). It uses the same schema and rules as [the breach](breach.md), with one base mark and, in place of the breach's `rescue`, a `duel` section of kind `divide` described here. Its numbers are prototype defaults. "The divide" / "O divisor" is a working name, as are the place and the shape of the duel ([Q29](open-questions.md#pending)). What the Surveyor is called when the player chose the feminine model is pending too ([Q30](open-questions.md#pending)).

## What it reveals

Everything the [revelation rules](world-and-story.md#campaign) kept for mission 10, from Kauê:

| The Surveyor learns | How |
| --- | --- |
| The Surveyor's name, Luan, and how Kauê knows it. | Kauê says it in the fight, as his shield breaks (`story.divide.hud.name`); the Surveyor asks how he knows it. The account's first page answers: the father told him both their names. |
| Kauê and the father were best friends. | The account's second page. |
| The White Dovers killed the outsiders in their camps, and the father went with them as a soldier, because refusing meant his family put outside, a death sentence. | The account's third and fourth pages. |
| The morning raid: the White Dovers killed around two hundred of Kauê's people the morning before the breach, and that is why he opened the fence. | The account's fifth and sixth pages. |

How the creatures set snares is never answered ([Q08](open-questions.md)). The account tells of the killings without showing them, as the [tone](world-and-story.md#characters) requires: no attack on a person is shown, in the account or on the divide.

## Layout

The divide is an east-north-up frame (`divide-enu`) centred on B101, the survey pillar on the crest's west shoulder. It is morning and the ridge is open grass: the whole crest is at sun level 6, and within 18 m of the pillar, level 7. No creature comes onto the divide in that light, on any level: this mission has no patrols, no snares and no creatures of its own. The crest runs north to south through the pillar (`layout.crestM`). East of it the ground falls to the valley, and a track (`layout.valleyTrackM`) climbs from the valley to the crest: Kauê's way up.

This mission offers one base mark, the pillar: there is no choice of base.

| Place | Position (m, E N U) | Cover | From B101 |
| --- | --- | --- | --- |
| Spawn on the track up from the settlement | −60, −10, −6 | — | — |
| B101 the crest's pillar (refuge centre) | 0, 0, 0 | — | — |
| D01 control, the old cairn on the west shoulder | −55, 30, −4 | 0 | GOOD · H 13.8 mm (63 m) |
| D02 the crest's north corner | 90, 80, 3 | 0 | GOOD · H 17.2 mm (120 m) |
| D03 the crest's south corner, in the thorn scrub | 95, −70, 2 | 1 | USABLE · H 29.1 mm (118 m) |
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
| 4 · Kauê | The moment D02 (the last of them) is accepted, Kauê appears at `duel.entryM` and walks up the valley track (`duel.approachM`) towards the Surveyor at `duel.walkMps`. The HUD reads `story.divide.hud.approach`. Within `duel.jamRadiusM` (60 m) of him, while his shield holds, the RTK panel reads RTK JAMMED ([controls and HUD](controls-and-hud.md#feedback-states)), live H/V clears, an occupation in progress is interrupted and every observation is refused (`story.divide.unfinished`). The first time the jam reaches the Surveyor, the HUD reads `story.divide.hud.jammed`, then the objective, “Defeat Kauê” / “Derrote o Kauê” (`story.divide.hud.objective`). | `KAUE`: the base, D01 and D02 kept, Kauê at his way in |
| 5 · The shield | Kauê stops `duel.holdM` (6 m) from the Surveyor and talks: within `duel.speakRadiusM` (20 m), one of his lines (`duel.lineIds`) every `duel.speakSeconds`. He never shoots. His shield blocks every round while it holds (`story.divide.hud.blocked`). A facão strike on it counts towards its break (`shieldStrikes` by level). When the Surveyor comes within `duel.bashReachM` (2.5 m), he bashes with the shield, after a windup the dodge can escape, and steps back to his hold. When the shield breaks, the jam ends and the fix comes back (`story.divide.hud.shield`), and Kauê cries out the Surveyor's name (`story.divide.hud.name`); the Surveyor asks how he knows it (`story.divide.hud.ask`). | `SHIELD`: Kauê's shield broken, his health whole |
| 6 · The wound | With the shield broken, rounds and facão strikes wound him, as they do a creature. He no longer bashes: he backs away, pleading. When his health (by level) runs out he falls, mortally wounded, and does not get up (`story.divide.hud.down`). | — |
| 7 · The account | E within `duel.kneelReachM` (2 m) of him kneels by him and opens his last account: `duel.accountPages` (7) pages in his words, read one after another as the video's frames are. When the last page is closed, he dies. | — |
| 8 · The end | The last frame: Luan kneels in the grass of the divide and weeps, holding the body of his father's best friend (`story.divide.end`). Then the credits roll and the game returns to the title screen. | — |

A knockout before the shield breaks restores `KAUE`: the Surveyor by the pillar with D01 and D02 kept, Kauê back at his way in with his shield whole, coming again. After it breaks, it restores `SHIELD`: Kauê at his hold with his shield broken and his health whole. D03 can be measured once the jam has ended, but nothing waits for it: the outer line is never filed.

### By level

| Level | Shield (facão strikes) | Health once broken | Bash | Windup · recovery |
| --- | --- | --- | --- | --- |
| Easy | 3 | 50 | 15 | 1.4 s · 2.4 s |
| Medium | 4 | 75 | 20 | 1.1 s · 2.0 s |
| Hard | 5 | 100 | 30 | 0.9 s · 1.6 s |
| Survival | 6 | 100 | 34 | 0.8 s · 1.4 s |

The pistol's six rounds do 25 each and the facão 12.5 a strike, as everywhere: on Medium three rounds, or six strikes, after the shield. No bash brings the Surveyor down alone; three in a row on Survival do.

### The rules for the domain

`domain/duel.lua` holds the duel's rules, which `domain/mission.lua` calls (C5.6). The engine tells the domain where Kauê is in each update (`kaue`) and reports the Surveyor's hits on him (`KAUE_HIT`, with the tool as its target):

- **His coming.** The moment the last point of `duel.afterPointIds` is accepted, Kauê comes (`KAUE_CAME`, at `duel.entryM`) and the KAUE checkpoint is made. D03 alone does not bring him.
- **The jam.** While his shield holds and the Surveyor is within `jamRadiusM` of him, `M.jammed` is true and the RTK panel reads `JAMMED`, with no H/V and no base line: an observation is refused (`JAMMED`, shown as `story.divide.unfinished`), and one in progress is interrupted (`DWELL_INTERRUPTED`, cause `JAMMED`). The first time, `KAUE_JAMMED` and then `DUEL_OBJECTIVE`. The refuge does not keep him off: he is a man, not a creature.
- **His lines.** Within `speakRadiusM`, until he falls, `KAUE_SPOKE` with the next of `lineIds`: the first at once, then one every `speakSeconds`, in order, then from the start again. The clock stops while the Surveyor is beyond the radius.
- **The shield.** A pistol hit while it holds is blocked (`KAUE_BLOCKED`). A facão hit counts (`SHIELD_STRUCK`); at the level's `shieldStrikes`, `SHIELD_BROKEN`, `NAME_SPOKEN` and `NAME_ASKED`, the jam ends, and the SHIELD checkpoint is made.
- **His conduct.** `Du.step` is Kauê's own conduct, which the engine runs for him as it runs a creature's (`domain/creature.lua`). While the shield holds, he walks `approachM`, joining it where he stands (a node he is already nearer the next than it is counts as passed, so he never turns back to it), then closes to `holdM` from the Surveyor, at once if they are within `speakRadiusM`, and holds there. Within `bashReachM` he bashes: after the level's `windupSeconds` the bash lands only if the Surveyor is still within reach, so a dodge escapes it, as a creature's attack; then he steps back to his hold for `recoverySeconds`. Once the shield is broken he never bashes and only backs away to his hold; once down, he does nothing.
- **The wound.** After the break, every hit takes its tool's damage from his health (`KAUE_WOUNDED`); at none, `KAUE_DOWN`, once. Hits before he comes, after he is down, or with an unknown tool are ignored.
- **The account.** Once he is down, E within `kneelReachM` of him is `KNEEL` (target `KAUE`): `ACCOUNT_STARTED`, with `accountPages`. `ACCOUNT_ENDED` from the engine when the last page closes: `KAUE_DIED` and `FINALE`. The mission's phase is then `FINALE`: nothing more runs, the RTK panel hides, and `state.finale` keeps the level, the knockouts, the active time and the points measured.
- **Checkpoints.** As in the table above. A restore before the break brings him back to his way in, his shield whole and his strikes uncounted; after it, to his hold `holdM` off the checkpoint's spawn, the shield broken and his health whole (`KAUE_RESET`, with where and whether broken). A checkpoint made before he came sends him away (`KAUE_WITHDRAWN`). A save and a load keep everything.
- **The objectives.** The pack's objectives are the base and the points; once he has come, “Defeat Kauê” comes before the points left, done when he is down. There is no submit.
- **The end.** Mission 10 files no report: E at the base never submits, and a submit is refused (`NO_REPORT`, shown as nothing). `Campaign.finish` after `FINALE` ends the campaign (`CAMPAIGN_ENDED`): the record's stage is `ENDED`, with the missions delivered, the finale and the level, and a load of a save made after it goes to the title screen (C5.9).

## Ground and engine placement

The ground is built (C5.7), Kauê's figure (C5.8a), his place in the mission (C5.8b), and the account and the end (C5.8c):

- **The ground (C5.7, done).** `tools/gen_divide.py` (seed 10101) builds the divide in cells of its own, x 100 to 105, with B101 at `E.DIVIDE_ORIGIN`. A broad grass top runs from the pillar out to the crest's corners at D02 and D03 and sinks a little towards the crest's ends. West, the ground falls past the cairn at D01 to the track up from the settlement. East, it falls more steeply to the valley floor, about 14 m below, where the valley track climbs to the crest. The crest has open grass, rocks half sunk in it, the station's old survey pillar beside B101, the cairn beside D01 and thorn scrub at D03, and no trees. Dead trees and shrubs grow down the valley side, conifers on the hills past the map. Seen from the pillar, Kauê's way in is below the skyline, so he walks up into sight.
- **Time.** The mission runs at 07:30, under a clear sky.
- **Kauê (his figure: C5.8a, done).** A man of his own, in the outsiders' worn clothes, with the face of [his frame](watchpost.md) and a round shield on his left arm. He walks, stops, talks, bashes, staggers and falls. The engine never lets him shoot. He is two creatures, `ds_kaue` with the shield and `ds_kaue_bare` without it: at the break the second takes the first's place, with the shield's two halves (`ds_dv_shield_broken`) on the ground where it broke.
- **Kauê in the mission (C5.8b, done).** His own script (`scripts/datum/kaue.lua`) runs `Du.step` by his own controls, with the engine's AI off: he walks his way up, closes and holds facing the Surveyor, steps back and backs away facing them, bashes over the level's windup and talks on his arms. The Surveyor's hits never take his engine health; each one goes to the mission as `KAUE_HIT`. `scripts/datum/divide.lua` puts his figure where the duel's events say, swaps it at the break and fells it at `KAUE_DOWN`. While the engine does not move him (his cell not loaded, or the Surveyor beyond its processing range), it walks him up the track itself. His bash reaches the Surveyor in the refuge too, and his body cannot be looted. [Results](openmw.md#c58b-kauê-in-the-mission-18-december-2026).
- **The RTK panel (C5.8b, done).** RTK JAMMED with its lightning bolt, as [controls and HUD](controls-and-hud.md#feedback-states) gives it, and the fix's return.
- **The account (C5.8c, done).** `scripts/datum/account.lua`: a window of seven pages over the paused game, under his name, with the page's number, each page in his words in the player's language. After two seconds on a page it says how to go on; Space reads on, and on the last page Space closes it, and the mission runs `ACCOUNT_ENDED`. Esc does not close it. A load while it is open opens it again at its first page. [Results](openmw.md#c58c-the-account-and-the-end-18-december-2026).
- **The end (C5.8c, done).** `scripts/datum/ending.lua`, once the mission is in `FINALE`:
  - **The last frame.** A still drawn as the video's frames are (`textures/datum/divide_end.png`, `tools/gen_video.py`): the Surveyor kneeling in the grass at sunrise with Kauê across their lap and the shield's halves beside them, and `story.divide.end` under it, in the Surveyor's gender form. It shows for nine seconds.
  - **The credits.** The same roll as the menu's Credits, scrolled over black from the lines of `scripts/datum/credits_roll.lua`, which `tools/gen_menu.py` writes from its roll in each language's menu directory. Space skips it.
  - **The title screen.** The engine's main menu over the end's own title art (`textures/datum/title_end.dds`, the title in the top band, clear of the six buttons the engine centres in the game). Return opens the menu again: the game is over, and New game, Load, Options and Exit are what remain.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| DV01 · Commission | After the breach's debrief the basement hands over the briefing. | The briefing reads in both languages and names B101 and D01 to D03, and not Kauê. |
| DV02 · The crest | Set up at B101 and measure D01 and D02. | Both GOOD. |
| DV03 · Kauê comes | Accept D02. | The HUD line; the KAUE checkpoint; Kauê on the valley track. |
| DV04 · The jam | Let him come within 60 m. | RTK JAMMED with no H/V; an occupation interrupted; D03 refused; the HUD line once, then “Defeat Kauê” / “Derrote o Kauê”. |
| DV05 · He talks | Stay within 20 m. | His three lines, in order, every 6 s; he holds at 6 m and never shoots. |
| DV06 · The shield | Shoot him; then strike the shield with the facão. | Each round blocked, with its line; the shield breaks at the fourth strike; the fix returns; his cry of the name and the Surveyor's question. |
| DV07 · The bash | Close in while the shield holds. | The bash after its windup, its damage; a dodge in the window escapes it. |
| DV08 · Checkpoints | Be brought down before the break, and again after it. | Each restore puts the Surveyor by the pillar with D01 and D02 kept; Kauê at his way in with his shield whole, then at his hold with it broken. |
| DV09 · The account | Bring him down and kneel by him. | Seven pages in both languages; he dies when the last closes; the last frame; the credits; the title screen. |
| DV10 · Spoilers | Nothing is told before its time. | The name Luan appears in no text of the game but Kauê's cry, the account and the last frame, in either language. The father, the camps and the raid appear only in the account and the last frame. |

## Delivery

Mission 10 is built in milestone C5 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C5.5 (done):** the definition with its `duel` section and its validation, the texts in both languages and the domain tests (`tests/divide_spec.lua`): the golden and reduction cases, the grades, the duel's data by level, the refusals of a broken duel, and DV10's spoiler rules. Mission 10 is listed in `Campaign.MISSIONS` with `built = false` (until C5.9), last, and no lore entry after it.
- **C5.6 (done):** the duel in the domain (`domain/duel.lua`): his coming, the jam, his lines, the shield, his conduct and the bash, the wound, the account and the end, KAUE and SHIELD, the objectives and the campaign's end, with their tests in `tests/duel_spec.lua` (DV03 to DV09 in the domain).
- **C5.7 (done):** the divide's ground, props and map in the engine ([results](openmw.md#c57-the-divide-18-december-2026)).
- **C5.8a (done):** Kauê's figure: with his shield and without it, the shield's broken halves, his groups, driven by his own controls ([results](openmw.md#c58a-kauês-figure-18-december-2026)).
- **C5.8b (done):** Kauê in the mission (his script, his coming, the shield's break and his fall), the jam on the RTK panel, and the probe for DV02 to DV08 ([results](openmw.md#c58b-kauê-in-the-mission-18-december-2026)).
- **C5.8c (done):** the account window, the last frame, the credits and the title screen, and the probe for DV09 in both languages ([results](openmw.md#c58c-the-account-and-the-end-18-december-2026)).
- **C5.9 (done):** mission 10 joining the campaign after the breach (DV01), the end's save (`ENDED`), whose load goes to the title screen, and the campaign probe to the end in both languages ([results](openmw.md#c59-mission-10-in-the-campaign-19-december-2026)).
