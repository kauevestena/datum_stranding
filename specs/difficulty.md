# Difficulty, traps and the hunch

The player can change difficulty at any moment. Difficulty changes only the perils: creatures, their toughness and traps. Survey rules, precision, timers and the report's precision values are identical at every level (N05). All values here are *(provisional)* starting points for the M4 playtests and live in the fixture's `encounter` block. See [encounter tuning](encounter-tuning.md) for the full parameter table.

## Levels

Level names appear in English and pt-BR (see [localization](localization.md)).

| Level | Purpose | Perils |
| --- | --- | --- |
| Easy · Fácil | Teaching. Learn the kit, the refuge and the survey without pressure. | No creatures and no traps. Nothing can damage the player, so incapacitation cannot happen. Two missions are the exception, since there is no mission without them: [the breach](breach.md) and, for who takes it, [the open job](sawmill.md). Extra contextual prompts explain the base at B01, occupation at P01 and the obstruction at the P04 patch. |
| Medium · Médio (default) | The intended first run. | Weak ants (sunlight tolerance 5), in Relay Valley five in two [packs](bestiary.md#the-ant) (patrols C1 and C2), that stop at the bright ring and are easier to defeat: 1 pistol or 2 facão hits, 15 damage per hit (7 hits incapacitate), 25 m sight, 4.6 m/s pursuit, slower attacks and an 8 s search. |
| Hard · Difícil | More creatures, tougher. | Strong ants (sunlight tolerance 6), in Relay Valley eight (C1–C4), that cross the bright ring up to the refuge edge: 2 pistol or 4 facão hits, 20 damage per hit (5 hits incapacitate), 35 m sight, 4.8 m/s pursuit and a 12 s search. |
| Survival · Sobrevivência | Hard with a new peril. | Everything in Hard, plus four traps that people have set on the paths and the hunch that warns of them. |

All levels use the same original mutant-ant model and animations ([creatures](world-and-story.md#creatures)), so the asset-cost risk in the [roadmap](roadmap.md#prototype-decisions-to-revisit) is unchanged. “Tougher” means stats only. An optional tint may distinguish Hard creatures.

The zero-kill, zero-shot route (F07) must be completable at every level, including Survival. No survey objective or reward depends on the level.

## Changing level during play

The player changes level from the pause menu or settings at any time before the report. The change applies on the next unpaused update, all at once:

- Existing creatures take the new stats immediately. Current health keeps the same fraction of maximum.
- If the new level has fewer creatures, the surplus ones (highest patrol ID first) become non-hostile at once, walk away, and are removed when out of the player's line of sight. Easy makes every creature non-hostile at once. A non-hostile creature cannot damage the player, so a pending attack is cancelled.
- If the new level has more creatures, each added creature spawns at a spawn node that is out of line of sight (beyond the view distance, or with the line to it blocked) and at least 40 m from the player, the one nearest its patrol, then joins its patrol. If no node qualifies, it waits and retries each second.
- Leaving Survival disarms every trap at once and hides the hunch. Entering Survival selects traps by the rule below and arms each selected site only while the player cannot see it. A site the player can see is armed as soon as it leaves view, and stays armed after that. The player sees a site when it is within the camera's horizontal view (widened by 10° each side) or within 4 m, nearer than the view distance, with a clear line from the camera to 0.3 m above its centre. The engine checks this four times a second. Until a selected site is armed it cannot trigger, the hunch ignores it and it can't be spotted. No trap is ever set in view, in this mission or later ones ([Q08](open-questions.md)).
- A dwell or setup in progress continues. Only damage or the player's own actions interrupt it, as usual.

Difficulty is a setting, not checkpoint state. A checkpoint restore keeps the current level and spawns the population for that level at its canonical patrol start. The save stores the current level, its timeline, the selected trap IDs and which of them are still waiting to be armed.

The report shows active seconds at each level and the lowest level used. The territory unlock is granted at every level. This is an educational game, so learning on Easy is a complete result.

## Traps (Survival only)

**Fiction.** People set the snares, not the creatures: some of those beyond the White Dovers' borders, whom the White Dovers call [outsiders](world-and-story.md#the-mystery). The Surveyor does not know who, and the game never says ([Q51](open-questions.md#decided)).

**Placement.** The fixture lists authored candidate sites along the paths (`layout.trapSites`). Each site is at least 23 m from the clearing center (outside the refuge plus a margin), at least 6 m from every survey mark and B01, at least 3 m from any other site, clear of brush patches and has room to step around it. Content validation rejects a site that breaks these rules.

**Selection.** Traps are selected when Survival is first entered in an attempt and again on each checkpoint restore. Loading a save restores its armed trap IDs instead. Selection is deterministic so a replay trace (N02) reproduces it:

1. Let `x = ((seedSalt + epoch × epochMultiplier) mod 2147483646) + 1`, using the current attempt epoch.
2. Copy the candidate IDs in fixture order into `a[1..n]`.
3. For `i = 1..k` (k = traps for the level): set `x = (x × 16807) mod 2147483647`, `j = i + (x mod (n − i + 1))`, then swap `a[i]` and `a[j]`.
4. The selected traps are `a[1..k]`.

All intermediate values are below 2⁴⁷, so Lua doubles compute them exactly. `trapSelectionCases` in the fixture give the expected IDs for epochs 0–2.

**Effect.** A trap triggers when the player's horizontal distance to its center is ≤ 1.0 m. It deals 40 damage, immobilises the player for 5 s (no movement and no dodge, though the camera still turns), makes a 30 m noise that draws creatures, shows SNARED and is then spent until the next selection. Damage that would take the last health incapacitates, as a creature's blow does. Damage interrupts any timed action. A trap never fires while the player is protected (traps are never inside the refuge).

## The hunch

The player has an uncanny sense for snares: the hunch (*pressentimento* in Portuguese; the name is original to this game, [Q10](open-questions.md)). In the story it is an expert tracker's instinct, earned by a lifetime of reading land, and perhaps the Earth speaking a little to those who read it carefully (see [world and story](world-and-story.md#canon-writers-only)). It warns of a trap's direction and proximity just in time to react, never early enough to make traps trivial.

**When it fires.** For each armed trap let s be the horizontal distance from the player to the trigger radius edge (distance to center − 1.0 m), and v the player's horizontal speed toward the trap center (zero or negative when moving away or standing still). The hunch fires for that trap on the first update where s ≤ max(`minWarnDistanceM`, v × `warnSecondsAhead`), that is s ≤ max(1.5 m, v × 1.0 s). That is 1.6 m when walking and 5.0 m when running, leaving 1.0 s at the current speed either way. A slower player is warned at 1.5 m.

**Once per approach.** After firing, that trap's hunch stays lit and re-arms only once s exceeds both `rearmDistanceM` (3.0 m) and the current warning distance. At run speed the warning fires at 5 m, already beyond 3.0 m, so a running approach keeps it lit instead of re-arming and firing again on every update. Retreating gives a warning distance of 1.5 m, so moving out past 3.0 m re-arms it.

**What it shows.** A segment of a ring around the screen edge points toward the trap relative to the camera. Proximity is shown as 1–3 chevrons (s > 2 m, 1–2 m, < 1 m), not only as brightness, so it reads in monochrome. A short directional audio cue plays when it fires. With sound muted the visual cue alone is sufficient (N04). With several traps the closest one in s is shown. See [controls and HUD](controls-and-hud.md#hud-layout-at-1280720).

**Reaction margin.** Stopping or dodging away within 0.5 s of the warning must avoid the trigger at walk and run speed. At 5.0 m/s a player who reacts after 0.5 s has 2.5 m to spare. At 1.6 m/s they have 0.8 m.

## Disarming traps

A spotted trap can be disarmed by hand or with the pistol. Doing it by hand is silent but slow and leaves the player exposed. The pistol is instant but loud, and it spends a scarce round. All values are kept for the first playtests ([Q09](open-questions.md)), which may tune them.

**Spotting.** When the hunch fires for a trap, that trap is spotted: [the snare itself](#how-a-snare-looks) shows at the site for the rest of the attempt, even after the hunch re-arms. An unspotted trap stays invisible and can't be targeted by hand or by pistol. A checkpoint restore reselects traps, so nothing is spotted afterwards. Loading a save restores both the armed and the spotted sets.

**By hand.** Stand within `disarmReachM` of a spotted trap and press the survey action key (E). That is 2.0 m horizontally from its centre, just outside the 1.0 m trigger. Disarming takes `disarmSeconds` (5 s). As with a dwell, the weapon must be stowed and the player must stand still or walk. Damage, running, dodging, drawing a weapon or moving beyond reach interrupts it and clears its progress. Pressing E again cancels it, and pause freezes it. It makes no noise.

**By pistol.** One pistol round that hits a spotted trap disarms it at once, at any distance the pistol reaches. The engine reports hits on the living only, so the game follows the shot itself, along the line through the middle of the view: a round that passes within 0.35 m of a spotted snare, or of what holds it, with nothing solid and nobody in between, hits it. A miss changes nothing. Every shot, hit or miss, spends its round and makes the 60 m shot noise. A hit that arrives after a checkpoint restore belongs to the old attempt and is ignored. The facão does not disarm traps.

**Afterwards.** A disarmed trap is spent until the next selection, like a triggered one, and lies there sprung. The report counts traps triggered, disarmed by hand and disarmed by pistol over the whole mission, including failed attempts.

### How a snare looks

People make the snares by hand, and not all with the same hand ([Q51 and Q53](open-questions.md#decided)). There are four kinds, two made with care and two not, as if different people had set them:

| Kind | Made | What is seen |
| --- | --- | --- |
| Wire | With care | A noose of steel wire, evenly twisted, pegged to a straight, peeled stake. A small brass bell hangs from it. |
| Sapling | With care | A green sapling bent down to the ground by a cord and held under a notched peg, its noose laid in a ring of leaves. |
| Cloth | Crudely | Strips of old cloth knotted into a rope, tied to a crooked branch stuck in the ground, with two tin cans on it. |
| Scrap | Crudely | Two rusted rake heads facing each other on a broken plank like jaws, bound with electrical cable, between a few torn branches. |

- **Not a clue.** No kind stands for a people. None bears a sign or a word, and nothing else in the game is made like one of them.
- **Where.** A site has the same kind every time, and each kind has two of a mission's eight sites. Their order (`domain/snares.lua`) gives one of each kind in the first three attempts at a mission.
- **When.** Nothing is drawn until the snare is spotted, or has caught the Surveyor. Once it has gone off or been disarmed it lies there sprung, until the traps are selected again.
- **The same numbers.** The kinds differ in looks only: reach, damage, hold, noise and time to disarm are one snare's.
- **In the grey.** Each has something pale or bright that catches the light: wire, cord, cloth, the worn tips of the rakes.

### How a snare sounds

Each kind goes off with a sound of its own ([Q55](open-questions.md#decided)), made of what it is made of:

| Kind | What is heard |
| --- | --- |
| Wire | The wire runs tight and twangs. The small brass bell rings as the stake quivers, then falls and is choked by the ground. |
| Sapling | The peg pops out, the young tree whips up with its leaves, and sways until it is still. |
| Cloth | The rope of rags is pulled tight with a dull flap, and the two cans clatter as the branch comes down with them. |
| Scrap | The jaws clang shut on each other and chatter, over a knock of the plank and a crack of twigs. |

- **When.** As it catches the Surveyor, and as a shot springs it. Disarming it by hand makes no sound: that is what the 5 s are for.
- **For the ear only.** The noise that creatures hear is one snare's for every kind (30 m, [as before](#traps-survival-only)), whether or not the player's sound is on. The player hears it in full from 5 m and not at all past 60 m, from the side where the snare lies. What happened is also on the HUD, so nothing depends on hearing it.
- **Made, not recorded.** `tools/snare_sounds.py` makes the four from nothing, without a sample, like every sound of this game's own.

## Acceptance

| ID | What the player does or sees | Acceptance check |
| --- | --- | --- |
| F13 · Difficulty | Pick a level at mission start and change it at any time from the pause menu. Easy teaches without danger, Medium is the intended first run, Hard and Survival add more and tougher creatures. | Switch through every level in both directions during a pursuit and during a dwell. Easy removes all damage sources at once. Counts, stats and spawn positions follow the rules above. A checkpoint restore spawns the current level's population. The report's per-level seconds match the timeline. Survey results for an identical trace are identical at every level. |
| F14 · Traps and hunch | In Survival, snares wait on the paths. The hunch flashes a direction and a chevron count just before the player would step in. Stopping, sidestepping or dodging avoids it. A spotted trap shows, and can be disarmed by hand or shot with the pistol. | Walk and run straight at each selected trap. The hunch fires at 1.6 m and 5.0 m from the trigger edge respectively, points the right way and avoids the trigger when the player stops 0.5 s later. Standing still near a trap warns at 1.5 m. Leaving Survival disarms all traps. Selection after a restore matches `trapSelectionCases`. A load restores the saved armed and spotted sets. Muted and monochrome runs still allow avoidance. Disarm one spotted trap by hand in 5 s and another with one pistol hit. A hand disarm interrupted at 4.9 s leaves the trap armed. An unspotted trap can't be disarmed or shot. The report's trap counts match the run. |

## Domain tests

These run headless with the survey suite:

- Replay `trapSelectionCases` for epochs 0–2. Each epoch gives its listed set, and repeating an epoch reproduces it exactly.
- Hunch trigger: approach at 1.6 m/s and 5.0 m/s, at a standstill and moving away. Expect warnings at 1.6 m, 5.0 m, 1.5 m and none. After a warning, retreat beyond 3.0 m and return to get exactly one more.
- Difficulty timeline: change level at known times under 30 Hz and 120 Hz steps with a pause. Expect identical per-level seconds.
- Disarming: an unspotted trap gives NO_TARGET by hand and ignores a pistol hit. A spotted trap disarms after exactly 5 s at 30 Hz, and also on one pistol hit. Damage, running, a drawn weapon and stepping beyond 2.0 m each interrupt a hand disarm, and pause freezes it. A hit from a stale epoch is ignored. A restore clears the spotted set, and a load keeps it.
- Fixture validation rejects a trap site that breaks an exclusion rule, an unknown difficulty name and a patrol count that does not match a level's creature count.
