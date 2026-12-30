# The bestiary

Eleven risen insects, each with a way of its own to be met (the owner's decisions, 29 December 2026, [Q39](open-questions.md#decided) to [Q42](open-questions.md#decided)). This page says what each does, how many a mission has and how many bullets the Surveyor gets. It is milestones C7.1 to C7.7 of the [roadmap](roadmap.md). Today only the ant and the wasp are built, each with [its own numbers](#numbers-by-level), and two creatures on Medium and four on Hard; this page replaces those counts as it is built. The bullets are as it says.

Every number is the owner's for the first playtests, or a working value where it says so.

## What holds for all

- **They stay on the ground.** None flies, and none crosses an intact Carbolife fence or enters a refuge. A leap ([the cricket](#the-cricket)) never lands on ground brighter than its kind endures, so it does not cross them either.
- **They are dead insects**, twisted by the Waking ([creatures](world-and-story.md#creatures)). Why one kind behaves as it does may be guessed at, never explained.
- **Fighting stays a choice.** Every mission can be finished without a kill or a shot, on every level.
- **They are our own.** The owner's reference for how many monsters and bullets a fight has is *The Last of Us Part I*. It is a reference for that balance only: no creature, look, sound, name or infection of it is used ([originality](world-and-story.md#creatures)). There is no fungus and there are no spores.
- **No two alike.** The ant and the wasp are rebuilt with the rest: better surfaces, broken plates and missing pieces, and differences of size and colour from one to the next.

## The cast

Medium. A bullet does 25 and a facão strike 12.5, as everywhere. The Surveyor has 100 health, walks at 1.6 m/s and runs at 5.0 m/s.

| | Role | Bullets · strikes to kill | Chase | Damage (working values) |
| --- | --- | --- | --- | --- |
| **Ant** · formiga | Fast, in packs | 1 · 2 | 4.6 m/s | 15 |
| **Ladybug** · joaninha | In between. A beetle, but not an armoured one | 3 · 6 | 3.2 m/s | 25 |
| **Wasp** · vespa | In between. Scares with its crooked wings | 2 · 4 | 4.0 m/s | 25 |
| **Bee** · abelha | Stings once, and dies of it | 1 · 2 | 4.0 m/s | 45, once |
| **Termite** · cupim | Blind. Feels steps through the ground | 3 · 6 | 3.0 m/s | 30 |
| **Cockroach** · barata | Very strong and very slow. Nothing thrown | 12 · 24 | 1.8 m/s | 60 |
| **Cricket** · grilo | Rare. Leaps at the Surveyor, and is easy to hear | 1 · 1 | leaps | 25 |
| **Fly** · mosca | Its smell sickens whoever is near | 1 · 1 | 1.2 m/s | 5 a second, within 6 m |
| **Mantis** · louva-a-deus | A trickster. Never attacks, never hit | never | – | none |
| **Butterfly** · borboleta | Sad and harmless | 1 · 1 | – | none |
| **Rhinoceros Bug** · besouro-rinoceronte | [The legend](#the-rhinoceros-bug) | never, with what the Surveyor carries | below the run | brings the Surveyor down |

Nothing that hunts is faster than the Surveyor's run. In [mission 1](measurement-tutorial.md#perils) the ant stays slow, as [Q19](open-questions.md#decided) has it.

### Numbers by level

The kinds that are built, in missions 2 to 8 (`specs/fixtures/bestiary.json`). What a kind does not have of its own it shares with the others at that level: sight, wind-up, recovery, search and sunlight tolerance ([encounter tuning](encounter-tuning.md#creatures-by-level)). A mission may keep its own, as [mission 1](measurement-tutorial.md#perils)'s slow ant and [mission 9](breach.md#the-numbers)'s attack do.

| | Medium | Hard and Survival (working values) |
| --- | --- | --- |
| **Ant** | Health 25 (1 bullet, 2 strikes), blow 15, chase 4.6 m/s | Health 50 (2, 4), blow 20, chase 4.8 m/s |
| **Wasp** | Health 50 (2, 4), blow 25, chase 4.0 m/s | Health 100 (4, 8), blow 34, chase 4.5 m/s |

### The ant

The fast one. Alone it is weak: a bullet, or two strikes. It comes in packs of two to four that hear the same noise and arrive together. On Hard and Survival it still sets the snares.

**A pack** (working values, for the first playtests):

- It walks one patrol in formation, about 3 m between one ant and the next, so from afar it reads as one thing to watch and not as three.
- One that sees the Surveyor brings the others within 15 m: they run to where it saw them. Nothing else changes: each is lost, hidden from and outrun as a single ant is.
- Each comes at the Surveyor from its own side. Within 4 m, an ant that finds another of its pack in its way goes round until about 80° lie between them, and turns to face the Surveyor before it waits for its turn. They never stand in one another.
- They leave room. One that stands nearer than 0.9 m backs off a step, still facing the Surveyor, as soon as its blow is over. Between two that touch, the Surveyor could not move at all, not even to the open side. Every hunting creature does this, in a pack or alone.
- They do not strike at once. After one begins its blow, the next waits 1.0 s on Medium and 0.6 s on Hard and Survival, so each blow can be seen and dodged.
- After a chase they gather again on their patrol. Without its first ant the pack goes on.

### The cockroach

As tall as a doorway, about 2.4 m, and wide, hunched under a shell grown too thick, dragging its legs. It walks a little faster than the Surveyor's walk and never loses interest. It can always be outrun, and a mark cannot be read with it close behind: it has to be led away. It is the first of the elite creatures: it endures very strong sun (tolerance 6K), and only a full refuge or a Carbolife fence stops it. Never more than one in a mission, from mission 5 on, and one or two late in mission 9's attack.

### The termite

Most real termites are blind, and feel the ground tremble. This one does not see the Surveyor at all. A run draws it from far, a walk from near, and standing still from nowhere: reading a mark is the safest thing to do beside it, and getting there and away is the danger. A shot or a fall of anything heavy draws it too. Its look and its sounds have to be far from any other game's blind monster.

### The bee

It guards the hives of the [far orchard](orchard.md). It stings once, very hard, tears itself and dies, as a honeybee does.

### The cricket

Rare. It chirps, heard from about 40 m, and the chirp stops a moment before it leaps. The leap covers up to 8 m and comes down where the Surveyor was: a step or a dodge aside avoids it, and it needs a moment to gather itself for the next. One strike or one bullet ends it, on every level.

### The fly

It smells. Within about 6 m the screen turns greener and the Surveyor feels sick, and health drains for as long as they stay: the only harm in the game that comes from a distance. It does not strike, and wanders slowly. One strike or one bullet ends it, on every level, and the smell goes with it. The bullet can come from outside the smell, the facão cannot.

- The drain is damage, so it interrupts a reading, a setup or a disarming. A fly's round never keeps a mark inside its smell for good, so waiting is always a way out.
- The HUD says it with an icon and a word as well, so nothing depends on seeing the green ([N04](acceptance.md)). The green can be turned to low or off, as [the jam's haze](divide.md) can.
- The refuge's light protects from it, as from everything.

### The mantis

A trickster. It appears at the edge of sight, comes closer, sways and dances, mocking, and never attacks. No shot and no strike ever touches it: it is already elsewhere. It costs the Surveyor what they let it cost: bullets, and the noise of the shots, which brings the others. It never stands on a mark or closes a path. Ignoring it is the only answer.

### The butterfly

It limps, dragging wings that will never open, and pays no heed to anybody. It harms no one, and nothing it does can be a danger. It cries, a lament without words, heard before it is seen.

One blow or one bullet ends it. Its last sound is sad, and yet it sounds like relief: a long breath let go. Then there is silence.

**The game says nothing about it** (the owner's decision, 29 December 2026, [Q42](open-questions.md#decided)). To leave it be is neither a good deed nor a bad one: a surveyor cannot afford to lose bullets. To end its misery is understandable, and may even bring some peace. So nothing asks for it, thanks for it or blames for it: no line on the HUD or in the journal, no count in the report, no echo in the basement or in mission 10. What the player felt stays the player's.

### The Rhinoceros Bug

A legend, until it is not. About 3.6 m tall, one and a half times the cockroach. People say that only fire or grenades ever stopped one, and the Surveyor never has either.

- **The legend** is told over several missions: in the basement's journal, by an outsider, and by what it leaves behind, a gouged tree, a crushed cart, a trail as wide as a road.
- **[The side mission](#the-side-mission)** is the only place where it is met.
- **Meeting it.** Bullets and strikes do nothing but tell it where the Surveyor is. The Surveyor runs, breaks its sight and hides where it does not fit, and measures the marks between its rounds.

## How many

Medium, with the bullets for about half of them.

| Mission | Hunting creatures | Harmless ones besides | Bullets to kill them all | Bullets: in the pack + to find |
| --- | --- | --- | --- | --- |
| 1 · First light | 1 slow ant | – | 1 | 4 + 0 |
| 2 · Relay Valley | 5: ants | – | 5 | 4 + 2 |
| 3 · The old quarry | 6: 3 ants, 2 wasps, 1 cricket | 1 butterfly | 8 | 4 + 2 |
| 4 · The reed flats | 7: 3 ants, 1 wasp, 2 ladybugs, 1 fly | 1 mantis | 12 | 4 + 4 |
| 5 · The silent watchpost | 6: 3 ants, 1 wasp, 1 fly, 1 cockroach | – | 18 | 4 + 4 |
| 6 · The far orchard | 8: 2 ants, 3 bees, 2 ladybugs, 1 cricket | 1 butterfly | 12 | 4 + 4 |
| 7 · The monitor station | 7: 3 ants, 3 termites, 1 cockroach | 1 mantis | 24 | 4 + 6 |
| The side mission | The Rhinoceros Bug, alone | – | – | 4 + 0 |
| 8 · The old boundary | 8: 2 ants, 2 wasps, 2 termites, 1 fly, 1 cockroach | 1 butterfly | 25 | 4 + 6 |
| 9 · The breach | Up to 10 at once (8 [as built](breach.md#the-numbers)), every kind that hunts | – | – | no limit in practice |
| 10 · The divide | Kauê alone | – | – | 6 |

- **The totals and the bullets** are the owner's (29 December 2026). The cricket and the fly came after them, and each takes the place of an ant, which costs the same bullet: a working choice, as are the places of the harmless ones.
- **To find.** The other bullets lie where it is worth a risk, in [the bags](#the-bags).
- **Hard and Survival** have about half as many again, tougher, as now. The cricket, the fly and the butterfly still take one blow. Each mission has at most one cockroach on every level.
- **As built so far** (C7.1c), with the ants and the wasps only. The orchard's and the station's wasps are not in the table above: they stay until the bees and the termites take their places.

| Mission | Medium | Hard and Survival |
| --- | --- | --- |
| 2 · Relay Valley | 5: packs of 3 and 2 ants | 8: packs of 3, 2 and 2, and 1 alone |
| 3 · The old quarry | 5: a pack of 3 ants, 2 wasps | 8: 2 packs of 3 ants, 2 wasps |
| 4 · The reed flats | 4: a pack of 3 ants, 1 wasp | 6: a pack of 3 ants and 1 alone, 2 wasps |
| 5 · The silent watchpost | 4: a pack of 3 ants, 1 wasp | 6: a pack of 3 ants and 1 alone, 2 wasps |
| 6 · The far orchard | 3: a pack of 2 ants, 1 wasp | 5: a pack of 2 ants and 1 alone, 2 wasps |
| 7 · The monitor station | 4: a pack of 3 ants, 1 wasp | 6: a pack of 3 ants and 1 alone, 2 wasps |
| 8 · The old boundary | 4: a pack of 2 ants, 2 wasps | 6: 2 packs of 2 ants, 2 wasps |

- **Easy** has nothing that hunts, except in mission 9, as now. The butterfly and the mantis can be there: they cannot harm.
- **The frame rate.** More creatures cost more. The largest numbers wait for the measurement on the reference machine ([N03](acceptance.md)).

### The bags

A canvas bag that somebody left behind, two bullets in it. Each is off the way to the marks and by something that already stands there, and in most of them a creature walks near.

| Mission | Bag | Where (east, north) | By |
| --- | --- | --- | --- |
| 2 · Relay Valley | X21 | 198, 172 | The repeater, past the last mark |
| 3 · The old quarry | X31 | 143, −32 | The drums by the spoil heap |
| 4 · The reed flats | X41 | 156, 68 | The duster's wreck |
| | X42 | −50, 100 | The old outfall |
| 5 · The silent watchpost | X51 | 178, 150 | Behind the crew's hut |
| | X52 | 170, 102 | The scrub on the crest, at its far end from the wasp's round |
| 6 · The far orchard | X61 | 147, 113 | Behind the houses on the rise |
| | X62 | 32, 61 | The dead hives |
| 7 · The monitor station | X71 | 127, 103 | Behind the laboratory |
| | X72 | 133, −85 | The cages |
| | X73 | 178, 42 | The mast |
| 8 · The old boundary | X81 | 149, 121 | The empty hamlet |
| | X82 | 134, −93 | The patrol post |
| | X83 | 62, −27 | The boundary notice, off the lane |

- **E beside one** takes both bullets, and the HUD says how many the Surveyor has now, with the line that mission 9's boxes already use. The bag stays where it is, open and empty.
- **Until a restore.** A checkpoint keeps the bullets and the bags together. A restore gives back what the checkpoint had, so bullets found since are in their bag again.
- **The same on every level**, Easy included: the number of bullets is for Medium, and Hard and Survival have more to fear with no more to shoot.
- **Nothing points to them.** They are not on the map, not in the journal and not in the report. Finding one is the reward for looking round.
- Each bag is at least 6 m from every mark, clue, site and snare, so E never means two things at once, and outside every refuge.
- None sits where a creature that sees the Surveyor beside it would be drawn to the crew's bodies in mission 5 on Medium: [nothing has touched them](watchpost.md#perils).

## The side mission

An optional job on the basement's register, offered after mission 7 and gone once the Surveyor leaves for mission 9 (the owner's choice, [Q41](open-questions.md#decided)). It is not one of the ten missions, and leaving it aside costs nothing in the main story. It has ground of its own, marks to survey, and nothing else alive in it: when even the ants have left a place, something is wrong.

It needs two things that the game does not have: **crouching**, and **hiding** in a place too small for what follows. The other missions can use both.

## Still to decide

- The side mission's place, name and commission, and what it is worth.
- Every new line that the player reads: the legend, the found bullets, the sickness, the side mission's texts.

## Acceptance

| ID | Check |
| --- | --- |
| BE01 | Each mission has the kinds and the numbers of the table on Medium, and its bullets in the pack and in the places to find; none that hunts on Easy, except in mission 9. |
| BE02 | Each kind falls to its number of bullets and strikes, and none is faster than the Surveyor's run. |
| BE03 | No kind enters a refuge or comes within a metre of an intact Carbolife fence, the cricket's leap and the fly's smell included. |
| BE04 | The termite passes a Surveyor who stands still, and comes for one who runs. |
| BE05 | The bee stings once and dies. |
| BE06 | The cricket is heard before it is met, falls silent before it leaps, and misses a Surveyor who dodges. |
| BE07 | The fly's smell drains health only within its reach, shows by the icon and the word with the green turned off, and ends with the fly. |
| BE08 | The mantis is never hit and never harms, on no mark and across no path, however many bullets are spent. |
| BE09 | The butterfly never turns to the Surveyor and falls to one blow. Its lament gives way to its last sound, then silence. Ended or left alone, no message, journal entry or report line follows, and nothing about it is kept in the campaign. |
| BE10 | The cockroach can be led away and outrun, and stops only at a refuge or a Carbolife fence. |
| BE11 | The Rhinoceros Bug takes no harm, loses a Surveyor hidden out of its sight, and the side mission can be finished without being caught, on every level. |
| BE12 | The no-kill, no-shot way through every mission still passes on every level. |
| BE13 | Each bag gives its two bullets once. A restore puts back both the bullets and the bag as the checkpoint had them, and so does a save. |
| BE14 | A pack keeps together on its patrol, comes together when one of it sees the Surveyor, stands round them with no two in one place, and no two of it begin a blow within the pack's wait of each other. |
| BE18 | A Surveyor with a creature touching them on either side can run on: both back off between their blows. |

## Implementation notes

- `specs/fixtures/bestiary.json` gives each kind its health, speeds, senses and blow, and each patrol names its kind (`species`). `P.stat` (`domain/perils.lua`) reads one number: the mission's own if its level has one, else the kind's, else what the level's kinds share.
- A pack is written as patrols: the first ant's, and for each other ant one with `pack` naming the first and the same loop moved a few metres (`layout.patrols`). In the domain an ant of a pack walks its own round and takes its pace from the first one (`domain/creature.lua`); in the engine `scripts/datum/encounter.lua` tells each who that is, passes on the call, and gives those within reach their turns to strike, the one that has waited longest first (`C.packTurn`). The ground is shaped by the first ant's loop alone, so a pack can grow or shrink without a new valley.
- `supplies` in a mission's fixture lists its bags (`domain/supply.lua`), `encounter.pistol.rounds` what the pack starts with. The bags are placed when a mission is loaded (`scripts/datum/supply.lua`), so they need nothing in the generated ground.
- A creature's leap is new to the game. The first step is a trial in the engine, built as the Surveyor's dodge is.
- The mantis is not left to the engine's aim: a bullet or a strike on it is refused, as Kauê's shield refuses one.
- The Rhinoceros Bug's size asks for wide paths: the side mission's ground is laid out for it.
