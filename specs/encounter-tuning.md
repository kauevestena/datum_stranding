# Encounter tuning

Starting values for the player, field tools and creatures. Every value is *(provisional)*. M4a tunes Medium and M4b tunes Hard and Survival against the zero-kill route, retries and travel time. The fixture's `encounter` block is normative. This page explains the values. Change both together.

## Player and locomotion

| Parameter | Value | Notes |
| --- | --- | --- |
| Health | 100 | Shown on the HUD. No regeneration outside the refuge. Inside it, 10 per second up to maximum (`M.heals`, built in C6.9). In mission 10 the light does not heal while [Kauê's shield holds](divide.md#the-harder-fight). A checkpoint restore sets health to maximum. |
| Walk / run speed | 1.6 / 5.0 m/s | No stamina in the slice. Running aborts a dwell. The template character measured 2.14 / 4.82 m/s in M0a ([calibration](openmw.md#enu-calibration)), so the generated addon sets them as game settings ([M0a.2d](openmw.md#m0a2d-font-and-locomotion-5-december-2026)). The hunch timing depends on them. |
| Dodge | 2.5 m over 0.35 s | Invulnerable for the first 0.25 s, 1.0 s cooldown, in the movement direction (backward if standing). Counts as a defensive action and aborts a dwell. The player script raises Speed for the dodge and lets the engine move the player, so collision stops it ([M0b.2](openmw.md#m0b2-field-tools-and-dodge-5-december-2026)). The distance is the same at any frame rate and from any gait ([Q50](open-questions.md#decided), [C7.9](openmw.md#c79-the-dodge-at-any-frame-rate-1-january-2027)). |
| Crouched walk | 1.0 m/s | [Crouching](#crouching-and-hiding-places) (C7.6). Running, dodging or letting go of the key stands the Surveyor up. |
| Jump | Disabled | Removes an untested way to leave the setup radius and simplifies collision near marks. |

## Field tools

| Tool | Value | Notes |
| --- | --- | --- |
| Facão | 12.5 damage per hit | Cuts a tagged brush patch in one hit (`brushCutsToClear` = 1) when the patch's edge is within 1.5 m, and within 60° of the player's facing. Emergency melee defense. |
| Pistol | 4 rounds, 25 damage | Two more in each of the mission's [bags](bestiary.md#the-bags); mission 10 starts with 6 and [mission 9](breach.md) with 12 and its boxes. One valid action spends one round. An empty action spends nothing and causes no hit. Rounds are stored in checkpoints. |

## Noise

Creatures investigate noises within these radii (horizontal, metres): crouched step 1.5, walk 5, run 15, dodge 8, facão cut 12, shot 60, trap trigger 30. Noises made inside the refuge are ignored. Footsteps count as a walk or a run by the player's speed, split halfway between the two, every 0.5 s. Both tools deal exactly their damage, without the engine's rolls.

## Crouching and hiding places

C7.6. The side mission of the [Rhinoceros Bug](bestiary.md#the-side-mission) needs both, and every mission can use them. Working values, for the first playtests, the same on every level.

**Crouching**, for as long as the key is held:

- **Slower and quieter.** 1.0 m/s, and a step is heard from 1.5 m instead of 5. The [termite](bestiary.md#the-termite) feels it from 3 m on Medium and 4 m on Hard and Survival.
- **Low.** Whatever is a metre high hides a crouched Surveyor from what stands behind it: a creature looks for their eyes, 0.9 m above the ground instead of 1.6 m.
- **Harder to make out.** With nothing between them, a creature sees a crouched Surveyor from 0.6 of its sight range. One that is already after them sees as far as ever: crouching in the open does not end a chase.
- **A reading goes on** crouched. The receiver is on its pole and the pole on the mark, so nothing changes for it, and a low wall by a mark is worth finding.
- **The weapons work** as they do upright.

**A hiding place** is a shelter with two ways in, each a gap half a metre wide: a concrete store whose sliding doors have rusted ajar, a plank shed with boards gone, a steel container with a leaf of each door bent out, and at [the old sawmill](sawmill.md) a log stack. The four share one plan, 4.8 by 2.6 m, with a gap in each end wall, and stand on the bare ground. The Surveyor goes through a gap. Nothing that hunts can, since the smallest of them is 0.6 m wide.

- **What follows** comes to the gap nearer to the Surveyor and tries to reach in. Its blow reaches 2 m and never through a wall, so the middle is out of its reach. After 4 s at the gap it gives up as at the refuge's edge: it searches round about, then goes back to its round. Of a pack, every second one goes to the other gap.
- **Unseen, unknown.** One that did not see the Surveyor go in does not know where they are. One on its round takes no notice of whoever is inside, unless they shoot at it from there or stand within its reach.
- **The [cockroach](bestiary.md#the-cockroach) does not give up.** It stands at the gap nearer to the Surveyor, and goes round when they move over to the other. That is what the other gap is for.
- **The [fly's](bestiary.md#the-fly) smell** comes in with the air.
- **No refuge.** Nothing heals there, no game can be saved there, and no satellite is seen through the roof, so no reading is taken.
- **Where.** One in each of missions 2 to 4, two in each of 5 to 8 and six at the old sawmill, near a round and off the direct way, at least 10 m from every mark, clue, bag, site and snare, and from a fly's round, and outside the refuge and its rings. As with [the bullets to find](bestiary.md#the-bags), nothing points to them.

## Creatures by level

Every creature in Relay Valley is a mutant ant (see [world and story](world-and-story.md#creatures)). This table is the ant's, as built. [The bestiary](bestiary.md#numbers-by-level) has every kind's numbers, which are shared by missions 2 to 8 (`specs/fixtures/bestiary.json`), and how many creatures and bullets each mission will have ([Q40](open-questions.md#decided)).

| Parameter | Easy | Medium | Hard | Survival |
| --- | --- | --- | --- | --- |
| Creatures, in [packs](bestiary.md#the-ant) (patrols) | 0 | 5: 3 (C1), 2 (C2) | 8: 3 (C1), 2 (C2), 1 (C3), 2 (C4) | 8, as Hard |
| Between two blows of a pack | – | 1.0 s | 0.6 s | 0.6 s |
| Health | – | 25 (1 pistol / 2 facão) | 50 (2 pistol / 4 facão) | 50 |
| Damage per hit | – | 15 (7 hits incapacitate) | 20 (5 hits) | 20 |
| Sight range | – | 25 m | 35 m | 35 m |
| Pursue speed | – | 4.6 m/s | 4.8 m/s | 4.8 m/s |
| Attack windup / recovery | – | 0.8 / 1.5 s | 0.6 / 1.2 s | 0.6 / 1.2 s |
| Search before patrol | – | 8 s | 12 s | 12 s |
| Traps | 0 | 0 | 0 | 4 |
| Sunlight tolerance | – | 5 (weak) | 6 (strong) | 6 (strong) |

Shared by every level: patrol speed 2.0 m/s, field of view 110°, attack reach 2 m, retreat at least 25 m from the clearing center, spawn at least 40 m from the player. Creature pursuit stays below the player's run speed, so running opens distance but does not break sight. One that loses sight runs on to where it last saw the player and searches there; held short of it for 3 s, by another of its pack or by anything else, it searches from where it stands. The engine runs creatures at their walk speed, so the encounter scripts raise a creature's Speed while it pursues ([M0a.2e](openmw.md#m0a2e-creature-and-kit-5-december-2026)). A creature's hit on the player deals exactly the listed damage: armor and the engine's difficulty slider do not apply ([M0b.1](openmw.md#m0b1-encounter-5-december-2026)). Cover breaks sight and dodging avoids a committed attack. A pursuer that loses sight runs on to where it last saw the player at its pursue speed, then searches there; it starts a pursuit only towards a player it can reach. It stops for an attack within reach and strikes at the end of the windup only if the player is still within reach and unprotected. A creature counts a goal as reached within 1 m of it, or once it has walked towards it for 3 s without moving 0.25 m: the engine's walk can stop short of a goal or against an obstacle, and a creature never waits there for good.

## Sunlight scale

A design scale for light, used for tuning and never shown to players. It borrows the second digit of the IP code for water resistance (IEC 60529, with 6K from ISO 20653) as an analogy: a creature with tolerance 5 is like a housing rated for water jets, and full sunlight is like immersion. Levels are ordered 0–5 < 6 < 6K < 7.

| Level | Light | Who endures it |
| --- | --- | --- |
| 7 | Plentiful direct sunlight: a refuge clearing | No creature |
| 6K | Very strong sun | Elite creatures (later missions) |
| 6 | Strong sun: the bright ring around a refuge | Strong creatures |
| 0–5 | Haze, fog, canopy, dusk, night | Every creature |

In Relay Valley the refuge (≤ 18 m) is level 7, the bright ring (18–22 m) is level 6 and the rest of the valley is level 5 or below. A creature never enters ground brighter than its tolerance. It stops at that edge and treats a target beyond it as unreachable, then searches and returns to patrol. The rule holds for every bright ground, not only the refuge: in [mission 1](measurement-tutorial.md#perils) the open meadow is level 6 and only the woodlot's shade is level 5, so its weak ants stop at the woodlot's edge, 0.5 m inside it (`domain/creature.lua`, C1.6).

## Creature behavior near the refuge

A creature never damages a protected player. On Medium, ants stop at the 22 m ring edge. On Hard and Survival they can reach the 18 m refuge edge. When its target becomes protected it clears attack intent, walks to the nearest retreat node (`layout.retreatNodesM`) that is outside the player's line of sight, waits there for its search time and returns to patrol. The player may still shoot or strike a creature from inside the refuge, but a retreating creature ignores damage and noise from protected players until it reaches its node, so there is nothing to farm: it takes no damage from them either. A creature defeated in the field stays down until the next checkpoint restore.

## Traps and the hunch

See [difficulty](difficulty.md#traps-survival-only): 1.0 m trigger radius, 40 damage, 5 s immobilisation ([Q09](open-questions.md)), 30 m noise. The hunch warns at max(1.5 m, 1.0 s × approach speed) from the trigger edge and re-arms once s exceeds both 3.0 m and the current warning distance. Once the hunch has spotted a trap, it can be disarmed by hand in 5 s from within 2.0 m of its centre, or at once by one pistol hit ([disarming](difficulty.md#disarming-traps)).

## Tuning checks

- On every level, record a zero-kill, zero-shot route from the clearing through all five points and back.
- On Medium, a first-time tester should complete the mission in 8–15 minutes (see the roadmap). Log retries, lost points and travel time.
- On Hard and Survival, record at least one escape using cover, one using a dodge and one trap avoided after the hunch.
- If a value changes, update the fixture (or `specs/fixtures/bestiary.json` for a kind's own), this table and any affected acceptance row together.
