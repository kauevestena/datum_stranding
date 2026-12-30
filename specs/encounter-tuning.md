# Encounter tuning

Starting values for the player, field tools and creatures. Every value is *(provisional)*. M4a tunes Medium and M4b tunes Hard and Survival against the zero-kill route, retries and travel time. The fixture's `encounter` block is normative. This page explains the values. Change both together.

## Player and locomotion

| Parameter | Value | Notes |
| --- | --- | --- |
| Health | 100 | Shown on the HUD. No regeneration outside the refuge. Inside it, 10 per second up to maximum (`M.heals`, built in C6.9). In mission 10 the light does not heal while [Kauê's shield holds](divide.md#the-harder-fight). A checkpoint restore sets health to maximum. |
| Walk / run speed | 1.6 / 5.0 m/s | No stamina in the slice. Running aborts a dwell. The template character measured 2.14 / 4.82 m/s in M0a ([calibration](openmw.md#enu-calibration)), so the generated addon sets them as game settings ([M0a.2d](openmw.md#m0a2d-font-and-locomotion-5-december-2026)). The hunch timing depends on them. |
| Dodge | 2.5 m over 0.35 s | Invulnerable for the first 0.25 s, 1.0 s cooldown, in the movement direction (backward if standing). Counts as a defensive action and aborts a dwell. The player script raises Speed for the dodge and lets the engine move the player, so collision stops it ([M0b.2](openmw.md#m0b2-field-tools-and-dodge-5-december-2026)). |
| Jump | Disabled | Removes an untested way to leave the setup radius and simplifies collision near marks. |

## Field tools

| Tool | Value | Notes |
| --- | --- | --- |
| Facão | 12.5 damage per hit | Cuts a tagged brush patch in one hit (`brushCutsToClear` = 1) when the patch's edge is within 1.5 m, and within 60° of the player's facing. Emergency melee defense. |
| Pistol | 4 rounds, 25 damage | Two more in each of the mission's [bags](bestiary.md#the-bags); mission 10 starts with 6 and [mission 9](breach.md) with 12 and its boxes. One valid action spends one round. An empty action spends nothing and causes no hit. Rounds are stored in checkpoints. |

## Noise

Creatures investigate noises within these radii (horizontal, metres): walk 5, run 15, dodge 8, facão cut 12, shot 60, trap trigger 30. Noises made inside the refuge are ignored. Footsteps count as a walk or a run by the player's speed, split halfway between the two, every 0.5 s. Both tools deal exactly their damage, without the engine's rolls.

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
