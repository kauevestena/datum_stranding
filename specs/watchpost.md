# The silent watchpost (mission 5)

The fifth mission of the [ten-mission campaign](world-and-story.md#campaign) and its midpoint: the first [story mission](world-and-story.md#canon-writers-only). The White Dovers send the Surveyor to mark out a fence line for their watchpost on the grass ridge at the edge of their land. The post's crew of five was to meet the Surveyor there. The crew is dead, shot, and one of them carries a flash drive whose video shows the bodies of people the White Dovers killed, and then Kauê.

The definition is [specs/fixtures/watchpost-05.json](fixtures/watchpost-05.json). It uses the same schema and rules as [Relay Valley](field-mission.md) and [the old quarry](quarry.md), plus the story stages and the extra checkpoints described here. Its numbers are prototype defaults. "The silent watchpost" / "O posto silencioso" is a working name, as is the place itself ([Q22](open-questions.md#pending)).

## What it reveals

| The Surveyor learns | How |
| --- | --- |
| Another human killed the crew. | The bodies carry gunshot wounds, spent cases lie in the grass, and nothing has fed on them. |
| The White Dovers have killed people. | The video's footage: the bodies of outsiders the White Dovers killed. |
| Kauê's face and name. | The video's end: he shows his face, names himself and says “I'm going to stop the White Dovers.” |

It does not reveal who shot the crew, where the recording came from, anything of the Surveyor's name or family, the morning raid, the cause of the Waking or why sunlight works. Those stay for later missions ([revelation rules](world-and-story.md#campaign)).

## Layout

The watchpost is an east-north-up frame (`watchpost-enu`) centred on B51, the post's benchmark at the foot of the ridge. A sunlit clearing round it is the refuge: full sunlight within 18 m of B51, penumbra to 22 m. North-east of it the ground climbs to a grass ridge about 9 m higher, crowned with scrub. The watchpost hut stands just over the ridge's crest, out of sight from B51. The rest of the ground is at sun level 5 in the late afternoon's overcast.

This mission offers one base mark, the watchpost's own: there is no choice of base ([Q22](open-questions.md#pending)).

| Place | Position (m, E N U) | Cover | From B51 |
| --- | --- | --- | --- |
| Spawn on the cart track | −30, −70, 0 | — | — |
| B51 post benchmark (refuge centre) | 0, 0, 0 | — | — |
| W01 control, west pasture | −70, 30, 2 | 0 | GOOD · H 14.6 mm (76 m) |
| W02 fence corner, the ridge's west end | 60, 90, 6 | 0 | GOOD · H 16.5 mm (108 m) |
| W03 fence corner, the scrub on the crest | 150, 110, 9 | 1 | USABLE · H 33.2 mm (186 m) |
| W04 fence corner, the ridge's east end | 175, 40, 7 | 0 | GOOD · H 20.8 mm (180 m) |
| W05 control, the track's ford | 40, −80, 1 | 0 | GOOD · H 15.4 mm (89 m) |
| The crew's bodies, D1 to D5 | 140, 118, 8.5 to 163, 138, 6.5 | — | — |
| The watchpost hut and its terminal | 168, 146, 6 | — | 223 m |
| Beyond the range | 251 m from the base | — | OUT_OF_RANGE |

The scrub on the crest (the `SCRUB` cover region) is cover class 1. The fence line W02–W03–W04 is 166.53 m from reduced coordinates. No patrol path, spawn node or trap site comes within 25 m of the bodies (`story.creatureClearM`), and the definition's validation checks it. The register gives B51 at (5100, 2300, 40), so W01 reduces to (5030, 2330, 42). These values are the definition's golden and reduction cases, and the domain tests check them.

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

The terminal shows the recording as a sequence of frames with subtitles in the player's language ([Q23](open-questions.md#decided); a short animated clip replaces the frames later), on a dark window over the game, closed by Space or Esc once it has ended:

1. Shaky footage of a burned settlement beyond a fence: houses without roofs, smoke.
2. The bodies of outsiders laid out in a row under sheets, a child's shoe in the mud. White armbands, seen from behind, walking away. Aftermath only: no killing is shown.
3. A title card: the date and the place, left unreadable.
4. Kauê, close to the camera, his face plain: “My name is Kauê. They call us outsiders. This is what the stewards of peace do to us. I'm going to stop the White Dovers.”

The footage's source is never stated. Kauê names himself freely: outside the fences the White Dovers' rule of “No names, no weaknesses” does not hold.

## After the mission

The debrief is a survey report like every mission's, its closing message the White Dovers' thanks for the fence line. They do not mention the crew. The Surveyor's own last line is that the crew is dead and the drive is in their pocket ([Q24](open-questions.md#pending)). The basement's next visit adds one lore entry, “The flash drive”: the inscription and what the video showed, in the Surveyor's words.

## Perils

| Level | Creatures | Pursuit | Hit | Snares |
| --- | --- | --- | --- | --- |
| Easy | none | — | — | none |
| Medium | 2: an ant (A51) in the west pasture, a winged mutant (W51) along the ridge | 4.0 m/s | 25 | none |
| Hard | 4: A51 and W51, a second ant (A52) by the ford, a second winged mutant (W52) behind the hut | 4.5 m/s | 34 | none |
| Survival | as Hard | 4.5 m/s | 34 | 4 of eight sites, out of sight ([Q09](open-questions.md)) |

The levels' other values are the quarry's. No creature walks within 25 m of the bodies: whatever killed the crew, the creatures have left it alone. The creatures follow [the quarry's rules](quarry.md#crooked-winged-mutants).

## Ground and engine placement

These are working values, to be confirmed in the engine.

- **Generation.** `tools/gen_watchpost.py` (seed 5101), exterior cells x 50 to 55, y −2 to 3 (region `watchpost_ridge`, overcast), written into `content/datum.omwaddon` after the flats, with B51 at `E.WATCHPOST_ORIGIN`. The ridge's crest runs from W02 past W03 to W04, and the upland beyond it, where the crew and the hut lie, stands at about 5 m. The build fails if the hut comes into sight from B51 ([results](openmw.md#c33a-the-watchpost-17-december-2026)).
- **Time.** The mission runs at 16:30, the light failing.
- **Props.**
  - The watchpost hut with its field terminal.
  - The five bodies, each a prop of its own (the crew's coats and kit over a posed body), with spent cases.
  - The cart track and the scrub on the crest.
- **Kauê's face.** The video's last frame is rendered from a head of its own, on the generic head proved in the [facial feasibility](openmw.md) work, captured once and kept as a texture: `tools/gen_kaue.py` builds the bust, `tools/omw_probe.sh --kaue` captures it, the capture is kept as `assets/kaue-frame.png`, and `tools/gen_video.py` grades it with the other three frames into `textures/datum/video_V1.png` to `video_V4.png`.
- **The map.** Its backdrop is `textures/datum/map_watchpost.png`, within `layout.mapBoundsEN`.

## Walkthrough and feature acceptance

Unless a row says otherwise, run its check on Medium.

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| WP01 · Commission | After the reed flats' debrief the basement hands over the watchpost's briefing. | The briefing reads in both languages, names B51 and says the crew will meet the Surveyor there. |
| WP02 · Survey | Set up at B51 and measure the five marks. | W03 USABLE, the others GOOD; the fence worst H is 33.2 mm. |
| WP03 · The crew | Cross the crest and find the five bodies. | Each found by E adds its HUD line in order; the fifth gives the drive. |
| WP04 · The video | Use the terminal in the hut. | The four frames and their subtitles show in both languages; the journal gains the flash drive and Kauê's name; the report can then be filed, and not before. |
| WP05 · Checkpoints | Be brought down after WEST_FENCE, and again after DRIVE. | Each restore puts the Surveyor at that checkpoint with its points (and the drive) kept. |
| WP06 · Creatures | On Medium, A51 and W51 patrol. | As the quarry's; neither comes within 25 m of the bodies. |
| WP07 · Basement | Close the debrief. | Home in the basement: the lore entry “The flash drive” in the journal. |
| WP08 · Spoilers | Nothing more than this mission's three revelations is told. | No mission 5 text names the Surveyor (Luan), the Surveyor's father or the morning raid, or explains the Waking or why sunlight works, in either language. Kauê is named only in the video's last frame and what follows it. |

## Delivery

Mission 5 is built in milestone C3 of the [roadmap](roadmap.md#campaign-after-the-slice):

- **C3.1 (this spec):** the definition with its stages, the texts in both languages and the domain tests: the golden and reduction cases and WP08. Mission 5 is listed in `Campaign.MISSIONS` with `built = false`.
- **C3.2:** the story stages and the extra checkpoints in the domain (`domain/story.lua`): the bodies, the drive, the video, the report's refusal before it, and WEST_FENCE and DRIVE keeping their points.
- **C3.3:** the watchpost's ground, props and map in the engine (C3.3a, done), and Kauê's frame with the video's four frames (C3.3b, done).
- **C3.4:** the bodies, the terminal and the video window in the engine; mission 5 joining the campaign; the probes for WP01 to WP07. C3.4a (done) is the story, WP01 to WP05 and WP07 on Easy; C3.4b (done) is WP06 on Medium.
