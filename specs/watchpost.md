# The silent watchpost (mission 5)

The fifth mission of the [ten-mission campaign](world-and-story.md#campaign) and its midpoint: the first [story mission](world-and-story.md#canon-writers-only). The White Dovers send the Surveyor to mark out a fence line for their watchpost on the grass ridge at the edge of their land. The post's crew of five was to meet the Surveyor there. The crew is dead, shot, and one of them carries a flash drive whose video shows the bodies of people the White Dovers killed, and then Kauê. On the ridge's east end a spoofer planted on the fence line counterfeits the satellites: the mission teaches the solution check and the pack's anti-spoofing filter, as a tutorial, before the finale asks for them again ([the planted spoofer](#the-planted-spoofer); the owner's decision, 21 December 2026, [Q33](open-questions.md#decided)).

The definition is [specs/fixtures/watchpost-05.json](fixtures/watchpost-05.json). It uses the same schema and rules as [Relay Valley](field-mission.md) and [the old quarry](quarry.md), plus the story stages and the extra checkpoints described here. Its numbers are prototype defaults. "The silent watchpost" / "O posto silencioso" is a working name, as is the place itself ([Q22](open-questions.md#decided)).

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| Another human killed the crew. | The bodies carry gunshot wounds, spent cases lie in the grass, and nothing has fed on them. |
| The White Dovers have killed people. | The video's footage: the bodies of outsiders the White Dovers killed. |
| Kauê's face and name. | The video's end: he shows his face, names himself and says “I'm going to stop the White Dovers.” |
| Someone wanted this fence line marked wrong. | The spoof on the ridge's east end, the solution check that shows it, and the spoofer itself, wired to a battery in the scrub, once the filter has locked. |

It does not reveal who shot the crew, who planted the spoofer, where the recording came from, anything of the Surveyor's name or family, the morning raid, the cause of the Waking or why sunlight works. Those stay for later missions ([revelation rules](world-and-story.md#campaign)).

## Layout

The watchpost is an east-north-up frame (`watchpost-enu`) centred on B51, the post's benchmark at the foot of the ridge. A sunlit clearing round it is the refuge: full sunlight within 18 m of B51, penumbra to 22 m. North-east of it the ground climbs to a grass ridge about 9 m higher, crowned with scrub. The watchpost hut stands just over the ridge's crest, out of sight from B51. The rest of the ground is at sun level 5 in the late afternoon's overcast.

This mission offers one base mark, the watchpost's own: there is no choice of base ([Q22](open-questions.md#decided)).

| Place | Position (m, E N U) | Cover | From B51 |
| --- | --- | --- | --- |
| Spawn on the cart track | −30, −70, 0 | — | — |
| B51 post benchmark (refuge centre) | 0, 0, 0 | — | — |
| W01 control, west pasture | −70, 30, 2 | 0 | GOOD · H 0.58 mm (76 m) |
| W02 fence corner, the ridge's west end | 60, 90, 6 | 0 | GOOD · H 0.66 mm (108 m) |
| W03 fence corner, the scrub on the crest | 150, 110, 9 | 1 | USABLE · H 1.33 mm (186 m) |
| W04 fence corner, the ridge's east end | 175, 40, 7 | 0 | GOOD · H 0.83 mm (180 m) |
| W05 control, the track's ford | 40, −80, 1 | 0 | GOOD · H 0.62 mm (89 m) |
| The crew's bodies, D1 to D5 | 140, 118, 8.5 to 163, 138, 6.5 | — | — |
| The watchpost hut and its terminal | 168, 146, 6 | — | 223 m |
| The planted spoofer, S51, in the scrub of the ridge's east end | 186, 52, 6.5 | — | 193 m; its reach 45 m |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE |

The scrub on the crest (the `SCRUB` cover region) is cover class 1. The spoofer's reach (`story.spoofer.reachM`, 45 m, horizontal) covers W04 (16 m from it) and the ridge's east end, and nothing else: W03 is 68 m from it, the bodies and the hut more than 80 m, B51 and the other marks further. The fence line W02–W03–W04 is 166.53 m from reduced coordinates. No patrol path, spawn node or trap site comes within 25 m of the bodies (`story.creatureClearM`), and the definition's validation checks it. The register gives B51 at (5100, 2300, 40), so W01 reduces to (5030, 2330, 42). These values are the definition's golden and reduction cases, and the domain tests check them.

## Story stages and checkpoints

Mission 5 is one of the special missions with more checkpoints between its stages ([Q07](open-questions.md#decided)). Each checkpoint keeps what was measured before it: unlike an ordinary mission's active-base checkpoint, a surveyor brought down after one starts again from it with those points still recorded.

| Stage | What happens | Checkpoint on reaching it |
| --- | --- | --- |
| 1 · The track | The spawn on the cart track. The crew is not at B51. | `ENTRY` |
| 2 · The base | The base installed and set up at B51. | `ACTIVE_BASE` |
| 3 · The west fence | W01 and W02 accepted. | `WEST_FENCE`: the base and both points kept |
| 4 · The crew | Over the crest, within 15 m of the first body, the Surveyor finds the crew: five bodies (D1 to D5) along the path to the hut, each found by E. The fifth, at the hut's door, carries the flash drive. | `DRIVE`, when the drive is taken: the base, the points so far and the drive kept |
| 5 · The video | In the hut, the crew's field terminal plays the drive (E), in a window of its own. When it ends, the journal gains “The flash drive” and Kauê's name. | — |
| 6 · The rest | W03 to W05, then the report at B51. | — |

The report cannot be filed until the video has been watched (`story.watchpost.unfinished`). The bodies, the drive and the terminal are not clues: they belong to the story and are always found. The mission has no clue props.

### The rules in the domain

`domain/story.lua` holds the stage's rules, which `domain/mission.lua` calls (C3.2):

- **Sighting.** The first time the Surveyor comes within `story.discoverRadiusM` (15 m) of a body, the HUD says so once (`CREW_SIGHTED`, `story.watchpost.sighted`).
- **The bodies.** E on a body within the rover's target radius finds it (`FIND_BODY`, `BODY_FOUND`). The HUD lines go by the order the bodies are found, not by which body: the first found says D1's line, the second D2's, and so on, so the realisation builds whichever body the Surveyor reaches first. The carrier, D5, always says its own line, and finding it takes the drive (`DRIVE_TAKEN`, `story.watchpost.drive`).
- **The video.** E on the terminal plays the drive once it is taken (`PLAY_DRIVE`, `VIDEO_STARTED` with the frames); without it the HUD says there is nothing to play (`NO_DRIVE`, `story.watchpost.noDrive`). The engine reports the window closed after the last frame (`VIDEO_ENDED`): only then is the video watched, the journal gains the lore entry and the report can be filed. It can be watched again. A knockout or a load while it plays cuts it short (`VIDEO_INTERRUPTED`), and it has to be watched again from the start.
- **Checkpoints.** WEST_FENCE is made the moment W01 and W02 are both accepted, and DRIVE the moment the drive is taken, each once. Both restore in the clearing (`checkpointSpawnM`) with everything measured until then. What the story has shown (the bodies found, the drive, the video watched) is knowledge, like a clue: no restore takes it back.
- **The debrief.** Its last line is the Surveyor's own (`report.watchpost.crew`), after the White Dovers' closing message.

### The crew

The five lie where they fell, between the crest and the hut, face down or half covered by their coats, with dark stains and spent cases in the grass round them. There is no gore and no close view ([tone](world-and-story.md#characters)). Each body found by E adds a line to the HUD, in the Surveyor's words, building to the realisation: not claws, bullets; someone came here with guns. The last line names the drive's inscription, “Death to the White Dovers” / “Morte às Pombas Brancas”.

### The video

The terminal plays the recording as a short animated clip, 30.5 s in four scenes with subtitles in the player's language ([Q23](open-questions.md#decided)), on a dark window over the game, closed by Space or Esc once it has ended. It looks like a cheap handheld recorder's: unsteady, washed out, hunting for its focus. There is no recorded voice.

1. Shaky footage of a burned settlement beyond a fence, seen by somebody walking along the wire: houses without roofs, smoke, ash in the air.
2. The bodies of outsiders laid out in a row under sheets, a child's shoe in the mud. White armbands, seen from behind, walking away. Aftermath only: no killing is shown.
3. A title card: the date and the place, left unreadable.
4. Kauê, close to the camera, his face plain: “My name is Kauê. They call us outsiders. This is what the stewards of peace do to us. I'm going to stop the White Dovers.”

The footage's source is never stated. Kauê names himself freely: outside the fences the White Dovers' rule of “No names, no weaknesses” does not hold.

## The planted spoofer

The spoofer waits on the ridge's east end whatever order the marks are measured in: it is not one of the story's stages, and the bodies, the drive and the video do not depend on it. It plays as a tutorial: the first spoof of the campaign, with the SPOOFING theory panel and a solution check that names each step. [The divide](divide.md#kauê-and-the-duel) uses the same check later without the steps.

| Step | What happens |
| --- | --- |
| 1 · The spoof | The first time the Surveyor is within the spoofer's reach while the RTK panel reads a valid class, the fix turns false. The panel keeps a valid class and small H/V, but the reported position walks away from where the Surveyor stands, at `story.spoof.driftMps` towards `story.spoof.bearingDeg`, up to `story.spoof.maxOffsetM`: the map's position marker slides off and the base line's length changes while the Surveyor stands still. Every observation is refused (`SPOOFED`, `story.watchpost.spoofed`: the fix does not agree with the mark), and one in progress is interrupted. After `story.spoof.hintSeconds` the HUD reads the Surveyor's doubt (`story.watchpost.hud.spoofed`: the fix says they are walking, and they are standing still), then how to check it (`story.watchpost.hud.check`: stand still to check the solution). |
| 2 · The panel | Standing still for `story.spoof.stillSeconds` after the hint opens the SPOOFING theory panel, the first time; the check opens when it closes. |
| 3 · The check | The [solution check](divide.md#the-solution-check), over the paused game, with its three parts numbered and each explained in a line (`check.step.*`): the fix against the ground (so many metres off, and moving), the signals (every one at the same strength, stronger than the sky allows), the correlation (two peaks: the tall one is the counterfeit, the lower one the true signals). The hint reads “Space when the line crosses the true peak”. Space in the band locks the anti-spoofing filter (`FILTER_LOCKED`); a miss locks onto the counterfeit, the check says so (`check.missed`), and the sweep starts again after `story.filter.retrySeconds`. Esc closes the check, the spoof going on, and the HUD says again how to open it; standing still opens it again, without the panel. |
| 4 · The filter | When it locks, the fix snaps back to the Surveyor's true position and the HUD reads `story.watchpost.hud.filter`: the fix is theirs again, and the counterfeit comes from close by. The filter stays locked for the rest of the mission: W04 can be measured, and the spoof does not come back. |
| 5 · The spoofer | Once the filter has locked, the map marks where the counterfeit comes from, and E on the spoofer (within the rover's target radius) finds it (`SPOOFER_FOUND`): a small box with an antenna, wired to a battery and hidden in the scrub, on the fence line. The HUD reads the Surveyor's words (`story.watchpost.hud.spoofer`): someone planted it, to have the line marked off its corners. The Surveyor switches it off. Finding it is not needed to file the report. |

Before the filter locks, the spoofer is hidden in the scrub: it has no map mark, and E on it does nothing. The report's remarks name the counterfeit and that W04 was measured with the filter locked (`report.watchpost.spoofed`), and whether the spoofer was found and switched off (`report.watchpost.spoofer`). When it was found, the basement's next visit adds a lore entry, “The planted spoofer”, in the Surveyor's words.

**Knockouts and loads.** A knockout before the filter locks restores the checkpoint without the spoof: it starts again the next time the Surveyor comes within reach, and the SPOOFING panel does not open again. Once locked, the filter is part of the pack, like the story's knowledge: no restore takes it back, nor the spoofer found. A save and a load keep the spoof, its offset and the time left.

**By level.** The spoof is the same on every level: it drifts 0.8 m/s up to 20 m, its hint after 3 s, the check after 2 s standing still, a sweep of 3.0 s and 1.0 s before a retry. The true peak's band is wider than the divide's, as a tutorial's should be: 30 % of the sweep on Easy, 24 % on Medium, 18 % on Hard and 14 % on Survival. The owner keeps these values for the first playtests ([Q31](open-questions.md#decided)). The check pauses the game, so no creature reaches the Surveyor while it is open; between the spoof and the check, the level's creatures are as anywhere on the ridge.

### The rules for the domain

The spoof's rules are one module, `domain/spoof.lua`, which the watchpost's story and the divide's duel both call (C5.10):

- **The spoof.** `SPOOF_STARTED` the first time the Surveyor is within `story.spoofer.reachM` of `story.spoofer.positionM` (horizontal) with a valid class and no filter locked. While spoofed, `M.spoofed` is true: the reported position is the true one plus an offset that grows at `spoof.driftMps` towards `spoof.bearingDeg` up to `spoof.maxOffsetM`; the panel keeps the live class and H/V; an observation is refused (`SPOOFED`) and one in progress interrupted (`DWELL_INTERRUPTED`, cause `SPOOFED`). After `spoof.hintSeconds`, `SPOOF_HINT`; after it, standing still (under `spoof.stillMps`) for `spoof.stillSeconds` is `CHECK_OPENED`, once the SPOOFING panel (the definition's `teaching`, trigger `SPOOF_CHECK`) has been shown and closed. The engine reports the check's closing (`CHECK_CLOSED`) and each Space with where the sweep was (`FILTER_PRESS`, 0 to 1): inside the level's band around `filter.truePeak`, `FILTER_LOCKED`; outside it, `FILTER_MISSED`, and presses are refused for `filter.retrySeconds`.
- **The spoofer.** After `FILTER_LOCKED`, E on S51 within the target radius is `FIND_SPOOFER` (`SPOOFER_FOUND`, once); before it, the command is refused (`NOT_FOUND`, shown as nothing).
- **Leaving the reach.** Walking out of the reach before the lock does not end the spoof: a counterfeit, once locked onto, holds the receiver until the filter rejects it.
- **Checkpoints.** As above: a restore before the lock clears the spoof (`SPOOF_RESET`); the lock and the spoofer found are kept by every restore.
- **The report.** It records `spoof = { locked, misses, spooferFound }`, and the debrief's remarks are drawn from it.

## After the mission

The debrief is a survey report like every mission's, its closing message the White Dovers' thanks for the fence line. They do not mention the crew. The Surveyor's own last line is that the crew is dead and the drive is in their pocket ([Q24](open-questions.md#decided)). The basement's next visit adds one lore entry, “The flash drive”: the inscription and what the video showed, in the Surveyor's words. There the player decides whether to [hand the drive over or keep it](basement.md#the-flash-drive).

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 6: a [pack](bestiary.md#the-ant) of three ants (A51) in the west pasture, a winged mutant (W51) along the ridge, a [fly](bestiary.md#the-fly) (F51) on the slope between W03 and W04, a [cockroach](bestiary.md#the-cockroach) (G51) below the ridge, on the straight way from the base to W04 | ant 4.6 m/s, winged 4.0 m/s, fly 1.2 m/s, cockroach 1.8 m/s | ant 15, winged 25, cockroach 60, the fly's smell 5 a second | none |
| Hard | 8: those of Medium, an ant alone (A52) by the ford, a second winged mutant (W52) behind the hut | ant 4.8 m/s, winged 4.5 m/s, fly 1.4 m/s, cockroach 2.0 m/s | ant 20, winged 34, cockroach 75, the fly's smell 5 a second | none |
| Survival | as Hard | as Hard | as Hard | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

The levels' other values are the quarry's. No creature walks within 25 m of the bodies, the fly included: whatever killed the crew, the creatures have left it alone. The one exception is the cockroach's to make: once it has seen the Surveyor it follows them anywhere, there too. The creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants).

## Ground and engine placement

These are working values, to be confirmed in the engine.

- **Generation.** `tools/gen_watchpost.py` (seed 5101), exterior cells x 50 to 55, y −2 to 3 (region `watchpost_ridge`, overcast), written into `content/datum.omwaddon` after the flats, with B51 at `E.WATCHPOST_ORIGIN`. The ridge's crest runs from W02 past W03 to W04, and the upland beyond it, where the crew and the hut lie, stands at about 5 m. The build fails if the hut comes into sight from B51 ([results](openmw.md#c33a-the-watchpost-17-december-2026)).
- **Time.** The mission runs at 16:30, the light failing.
- **Props.**
  - The watchpost hut with its field terminal.
  - The five bodies, each a prop of its own (the crew's coats and kit over a posed body), with spent cases.
  - The cart track and the scrub on the crest.
- **The clip.** The engine plays no video file for a script, so `tools/gen_clip.py` draws the clip's 305 pictures (480 × 270, ten a second) with a small ray tracer of its own and packs them in the sheets `textures/datum/clip_watchpost_01.jpg` to `_11.jpg`. `domain/clip.lua` says which picture shows when, and the window shows it with a moving layer of grain and scan lines (`clip_noise.png`). Each scene lasts long enough to read its subtitle in both languages (`tests/clip_spec.lua`).
- **Kauê's face.** `tools/clip_face.py` sculpts his head for the clip as one smooth surface with its lids, nostrils, lips and ears, a cropped beard greying at the chin, a scar through his right brow, and the lines of a life outdoors, lit by a low sun that casts his own features' shadows. His figure in mission 10 wears the same head in a lighter mesh (`tools/gen_kaue_head.py`). He speaks, blinks and looks away from the lens. His lips follow the pace of the subtitle's four sentences, not the words of either language.
- **The map.** Its backdrop is `textures/datum/map_watchpost.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| WP01 · Commission | After the reed flats' debrief the basement hands over the watchpost's briefing. | The briefing reads in both languages, names B51 and says the crew will meet the Surveyor there. |
| WP02 · Survey | Set up at B51 and measure the five marks. | W03 USABLE, the others GOOD; the fence worst H is 1.33 mm. |
| WP03 · The crew | Cross the crest and find the five bodies. | Each found by E adds its HUD line in order; the fifth gives the drive. |
| WP04 · The video | Use the terminal in the hut. | The four scenes play in order with their subtitles in both languages; the journal gains the flash drive and Kauê's name; the report can then be filed, and not before. |
| WP05 · Checkpoints | Be brought down after WEST_FENCE, and again after DRIVE. | Each restore puts the Surveyor at that checkpoint with its points (and the drive) kept. |
| WP06 · Creatures | On Medium, A51's pack and W51 patrol. | As the quarry's; none comes within 25 m of the bodies, on its patrol or walking away from a refuge it cannot enter: of the retreat places it takes one whose straight way keeps that far from them. |
| WP07 · Basement | Close the debrief. | Home in the basement: the lore entry “The flash drive” in the journal, and the drive to be decided before the stairs ([BA09](basement.md#acceptance)). |
| WP08 · Spoilers | Nothing more than this mission's three revelations is told. | No mission 5 text names the Surveyor (Luan or Lua), the Surveyor's father or the morning raid, or explains the Waking or why sunlight works, in either language. Kauê is named only in the video's last frame and what follows it. The spoofer's texts name no one: who planted it is never told. |
| WP09 · The spoof | On Easy, come within the spoofer's reach with the base active, and stand still. | The panel keeps a valid class while the map marker and the base line drift; W04 refused as spoofed; the doubt and then the check's line on the HUD, once each; the SPOOFING panel once, then the check. |
| WP10 · The check | Miss once, then press Space in the band. | The check's three numbered steps in both languages; the miss said and the sweep restarted after 1 s; the lock snaps the fix back and the filter line shows; W04 then accepted. A knockout before the lock restores without the spoof, which comes back within reach without the panel; after the lock, no restore brings it back. |
| WP11 · The spoofer | After the lock, follow the map's mark and press E on the box. | The HUD line once; the report's remarks name the counterfeit and the spoofer switched off; the basement's next visit adds “The planted spoofer”. Without it, the report says the spoofer was left broadcasting, and the report can still be filed. |

## Delivery

Mission 5 is built in milestone C3 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C3.1 (this spec):** the definition with its stages, the texts in both languages and the domain tests: the golden and reduction cases and WP08. Mission 5 is listed in `Campaign.MISSIONS` with `built = false`.
- **C3.2:** the story stages and the extra checkpoints in the domain (`domain/story.lua`): the bodies, the drive, the video, the report's refusal before it, and WEST_FENCE and DRIVE keeping their points.
- **C3.3:** the watchpost's ground, props and map in the engine (C3.3a, done), and Kauê's frame with the video's four frames (C3.3b, done; the clip of C3.5 has replaced them).
- **C3.4:** the bodies, the terminal and the video window in the engine; mission 5 joining the campaign; the probes for WP01 to WP07. C3.4a (done) is the story, WP01 to WP05 and WP07 on Easy; C3.4b (done) is WP06 on Medium.
- **C3.5 (done):** the video as an animated clip (`domain/clip.lua`, `tools/gen_clip.py`).
- **The planted spoofer** is built with the divide's spoof, in [C5.10 and C5.11](roadmap.md#campaign-after-the-slice), since both missions share `domain/spoof.lua` and the check's window: `story.spoofer`, `story.spoof`, `story.filter` and the SPOOFING panel in the definition, the texts in both languages and the domain tests (C5.10); the check's window and the probe for WP09 and WP10 through it (C5.11a, done); S51's prop in its shrubs, its map mark and the false position on the map (C5.11b, done).
