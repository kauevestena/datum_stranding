# The bestiary

Eleven risen insects, each with a way of its own to be met (the owner's decisions, 29 December 2026, [Q39](open-questions.md#decided) to [Q42](open-questions.md#decided)). This page says what each does, how many a mission has and how many bullets the Surveyor gets. It is milestones C7.1 to C7.7 of the [roadmap](roadmap.md), all built, each kind with [its own numbers](#numbers-by-level).

Every number is the owner's for the first playtests, or a working value where it says so.

## What holds for all

- **They stay on the ground.** None flies, and none crosses an intact Carbolife fence or enters a refuge. A leap ([the cricket](#the-cricket)'s, [the mantis](#the-mantis)'s) is long and low: about 30 cm off the ground at its highest, a third of the height of a fence's strip, so it goes over no fence. Nor does it land on ground brighter than its kind endures.
- **None withstands touching Carbolife**, whatever its size: the [Rhinoceros Bug](#the-rhinoceros-bug) no more than the others ([Q52](open-questions.md#decided)).
- **They are dead insects**, twisted by the Waking ([creatures](world-and-story.md#creatures)). Why one kind behaves as it does may be guessed at, never explained.
- **Fighting stays a choice.** Every mission can be finished without a kill or a shot, on every level.
- **They are our own.** The owner's reference for how many monsters and bullets a fight has is *The Last of Us Part I*. It is a reference for that balance only: no creature, look, sound, name or infection of it is used ([originality](world-and-story.md#creatures)). There is no fungus and there are no spores.
- **No two alike.** Broken plates, missing pieces, and differences of size and colour from one to the next: [how they look](#how-they-look).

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
| **Ladybug** | Health 75 (3, 6), blow 25, chase 3.2 m/s | Health 125 (5, 10), blow 34, chase 3.6 m/s |
| **Bee** | Health 25 (1, 2), sting 45, chase 4.0 m/s | Health 50 (2, 4), sting 60, chase 4.5 m/s |
| **Cricket** | One blow, landing 25, gathers 0.8 s, rests 2.0 s | One blow, landing 34, gathers 0.6 s, rests 1.4 s |
| **Fly** | One blow, smell 5 a second within 6 m, 1.2 m/s | One blow, smell 5 a second within 6 m, 1.4 m/s |
| **Termite** | Health 75 (3, 6), blow 30, chase 3.0 m/s, feels a run within 25 m and a walk within 8 m | Health 125 (5, 10), blow 40, chase 3.4 m/s, feels a run within 30 m and a walk within 10 m |
| **Cockroach** | Health 300 (12, 24), blow 60, chase 1.8 m/s, winds up 1.2 s, rests 2.0 s, tolerance 6K | Health 400 (16, 32), blow 75, chase 2.0 m/s, winds up 1.0 s, rests 1.6 s, tolerance 6K |

### The ant

The fast one. Alone it is weak: a bullet, or two strikes. It comes in packs of two to four that hear the same noise and arrive together.

**A pack** (working values, for the first playtests):

- It walks one patrol in formation, about 3 m between one ant and the next, so from afar it reads as one thing to watch and not as three.
- One that sees the Surveyor brings the others within 15 m: they run to where it saw them. Each blow calls them again, so none stands with its back turned while another strikes. Nothing else changes: each is lost, hidden from and outrun as a single ant is.
- Each comes at the Surveyor from its own side. Within 4 m, an ant that finds another of its pack in its way goes round until about 80° lie between them, and turns to face the Surveyor before it waits for its turn. They never stand in one another.
- They leave room. One that stands nearer than 0.9 m backs off a step, still facing the Surveyor, as soon as its blow is over. Between two that touch, the Surveyor could not move at all, not even to the open side. Every hunting creature does this, in a pack or alone.
- They do not strike at once. After one begins its blow, the next waits 1.0 s on Medium and 0.6 s on Hard and Survival, so each blow can be seen and dodged.
- After a chase they gather again on their patrol. Without its first ant the pack goes on.

### The ladybug

In between, and the plainest of them: it comes on at an even pace, takes three bullets and hits as the wasp does. A beetle, though not an armoured one. Its round shell looks like armour and is not: half of it hangs open over the soft back, and a bullet or a strike counts the same from every side. It is slower than the wasp, so it can be left behind, and alone, so it can be waited out. What it costs is bullets.

### The cockroach

As tall as a doorway, about 2.4 m, and wide, hunched under a shell grown too thick, dragging its legs. It walks a little faster than the Surveyor's walk and never loses interest. It can always be outrun, and a mark cannot be read with it close behind: it has to be led away. It is the first of the elite creatures: it endures very strong sun (tolerance 6K), and only a full refuge or a Carbolife fence stops it. Never more than one in a mission, from mission 5 on, and one or two late in mission 9's attack.

Working values, for the first playtests:

- **On its round** it goes at 1.2 m/s, slower than a walk. Until it has seen the Surveyor it is hidden from as any other is: it sees and hears as they do.
- **Once it has seen them** it comes at 1.8 m/s and always knows where they are. Hiding does not shake it, nor does distance: at a [hiding place](encounter-tuning.md#crouching-and-hiding-places) it stands at the gap nearer to them and waits. At a run the Surveyor gains 3.2 m every second, so ten seconds of running buy time for a reading, and it is still coming.
- **What stops it** is the refuge's full light. It stands in the bright ring that stops the others on Medium, and 18 m from the base mark it goes no farther: it turns away, and has lost them.
- **Its blow** is slow, 1.2 s from the first sign to the hit, and it stands 2.0 s after it. Two such blows bring the Surveyor down.
- **It is heard**: legs dragged over the ground, from about 25 m, and a long hiss through the holes in its sides when it finds the Surveyor and each time it winds up.
- **It is wide.** It cannot follow through a door or a gap narrower than itself, about a metre.

### The termite

Most real termites are blind, and feel the ground tremble. This one does not see the Surveyor at all. A run draws it from far, a walk from near, and standing still from nowhere: reading a mark is the safest thing to do beside it, and getting there and away is the danger. A shot or a fall of anything heavy draws it too. Its look and its sounds have to be far from any other game's blind monster.

Working values, for the first playtests:

- **What it feels**, on Medium: a run within 25 m, a walk within 8 m, a [crouched](encounter-tuning.md#crouching-and-hiding-places) step within 3 m, a dodge or a blow of the facão within 12 m, a snare that goes off within 30 m, a shot within 60 m. Walls and brush hide nothing from it. Light, colour and movement mean nothing to it.
- **It goes to the step, not to the Surveyor.** It comes at 3.0 m/s to where the last step fell. Each new one within its reach corrects it. So whoever runs away and then walks on, more than 8 m from it, leaves it going to an empty place.
- **There it feels about** for 8 s, and goes back to its round. What it touches, within 1.5 m of it, it strikes, as the others do. The rest it passes: a Surveyor who stands still two metres off is not there.
- **It is heard before it is felt.** On its round it stops now and then and knocks its hard head on the ground twice, as the soldiers of the real ones do in their nests, heard from about 25 m. When it has felt a step it answers with a fast roll of knocks, and then goes silent and comes.
- The refuge's ground carries no step to it, as no noise made there is heard by any of them.

### The bee

It guards the hives of the [far orchard](orchard.md). It stings once, very hard, its abdomen swung forward under it, tears itself and dies, as a honeybee does.

- It winds up as the ant does, so the sting can be seen and dodged. One that meets nothing does not kill it: it draws back and tries again.
- Once the sting has landed the bee falls, on every level. That death is its own: nothing counts it as the Surveyor's.
- It hums, heard from about 15 m.

### The cricket

Rare. It chirps, heard from about 40 m, and the chirp stops a moment before it leaps. The leap covers up to 8 m, about 30 cm off the ground, and comes down where the Surveyor was: a step or a dodge aside avoids it, and it needs a moment to gather itself for the next. One strike or one bullet ends it, on every level.

- **On its round** it walks and chirps, once every 1.5 s or so.
- **When it sees the Surveyor** it does not run. It turns to them, falls silent and gathers itself, 0.8 s on Medium. Then it leaps to where they stand at that moment, in the air for 0.7 s whatever the distance.
- **Where it comes down** is just in front of where they stood, 0.9 m short of it, never inside them. It hurts whoever is then within 1.4 m of it. A Surveyor who keeps walking has left that reach by then, unless they walk towards it.
- **After a leap** it rests 2.0 s on Medium, and chirps again. It turns to them as it rests, if they are within a leap of it and nothing stands between: a step aside avoids the blow, not the cricket. If the Surveyor is farther off than 8 m it leaps towards them, as far as it can, and so it comes on in leaps, slower than a run.
- **What stops it** is what stops a walk: walls, fences, trees and steep ground. A leap that would end on ground too bright for it, or pass over the refuge, stops short of the edge.

### The fly

It smells. Within about 6 m the screen turns greener and the Surveyor feels sick, and health drains for as long as they stay: the only harm in the game that comes from a distance. It does not strike, and wanders slowly. One strike or one bullet ends it, on every level, and the smell goes with it. The bullet can come from outside the smell, the facão cannot.

- The smell takes effect after a second inside it and then every second, 5 health each time. Two flies near do not make it worse.
- It wanders at 1.2 m/s, slower than the Surveyor's walk. When it sees them it comes after them at that pace, to 1.5 m, and does no more than smell. Whoever walks away loses it.
- It buzzes, heard from about 15 m: more than twice as far as it smells.
- The drain is damage, so it interrupts a reading, a setup or a disarming. A fly's round never keeps a mark inside its smell for good, so waiting is always a way out.
- The HUD says it with an icon and a word as well, under the health bar, so nothing depends on seeing the green ([N04](acceptance.md)). The green can be turned to low or off, as [the jam's haze](divide.md) can.
- The refuge's light protects from it, as from everything.

### The mantis

A trickster. It appears at the edge of sight, comes closer, sways and dances, mocking, and never attacks. No shot and no strike ever touches it: it is already elsewhere. It costs the Surveyor what they let it cost: bullets, and the noise of the shots, which brings the others. It never stands on a mark or closes a path. Ignoring it is the only answer.

Working values, for the first playtests, the same on every level, Easy included:

- **A patch of its own**, 20 to 40 m across, beside the way and never on it. It has eight spots there, each at least 10 m from a mark, a clue, a bag and the refuge, and at least 6 m from the straight way between two marks and from the paths. It dances only on those.
- **It shows itself** when the Surveyor comes within 50 m, and comes nearer from spot to spot at 2.5 m/s, stopping on each to sway. It comes as near as 9 m and dances there, always facing them. Whoever walks on loses it: it does not leave its patch.
- **It is already elsewhere.** Someone within 6 m of it, a shot that comes near it or a strike finds it leaping to another spot, 0.6 s in the air and as low as the cricket, and dancing again. No bullet and no blade takes anything from it, and there is no blood.
- **The shots are the cost.** Each is as loud as any other, and what hunts comes to it.
- **It is heard** as it dances: one foreleg whetted on the other, dry and unhurried, from about 20 m.

### The butterfly

It limps, dragging wings that will never open, and pays no heed to anybody. It harms no one, and nothing it does can be a danger. It cries, a lament without words, heard before it is seen.

One blow or one bullet ends it. Its last sound is sad, and yet it sounds like relief: one last effort of the wings that never opened, and then the final breath. Then there is silence.

Working values, the same on every level, Easy included:

- **It limps** at 0.5 m/s round a small loop, one leg dragging, its wings trailing behind it, and at each corner it stands and trembles for 8 s.
- **The lament** is three falling notes on a breath, each a little lower than it wanted to be, every 9 s, heard from about 40 m: farther than it can be seen through the fog.
- **Nothing makes it turn**: not the Surveyor, not a shot beside it, not what hunts. Nothing hunts it either.
- **Its last sound** (chosen by the owner on 31 December 2026, who heard in it "that last effort before the final breath") is the lament's own voice, 5.6 s. It lifts to a note it never reached in the lament and thins away there, over five slow strokes of the wings, each later and weaker. Then one breath of air. The strokes are soft, as silk is in the air: quick ones sounded like a fly.
- **Its fall** goes with the sound: it looks up, and its wings open farther than they ever would, then again and again, each time less, while it sinks to its knees. On the last stroke they come down over it with the breath, and it lies there. After a restore it limps again, as every creature does.

**The game says nothing about it** (the owner's decision, 29 December 2026, [Q42](open-questions.md#decided)). To leave it be is neither a good deed nor a bad one: a surveyor cannot afford to lose bullets. To end its misery is understandable, and may even bring some peace. So nothing asks for it, thanks for it or blames for it: no line on the HUD or in the journal, no count in the report, no echo in the basement or in mission 10. What the player felt stays the player's.

### The Rhinoceros Bug

A legend, until it is not. About 3.6 m tall, one and a half times the cockroach. People say that only fire or grenades ever stopped one, and the Surveyor never has either.

- **The legend** is told over several missions: in the basement's journal, by an outsider, and by what it leaves behind, a gouged tree, a crushed cart, a trail as wide as a road.
- **Carbolife** stops it as it stops the smallest. Nothing that a surveyor carries harms it, but it does not withstand touching an intact strip, and keeps its metre from a fence.
- **[The side mission](#the-side-mission)** is the only place where it is met.
- **Meeting it.** Bullets and strikes do nothing but tell it where the Surveyor is. The Surveyor runs, breaks its sight and hides where it does not fit, and measures the marks between its rounds.

## How they look

Each kind is sculpted for this game and nothing else (`tools/gen_bugs.py`), at the size the table's creature needs: a figure to be read from 25 m off in fog, and looked at from an arm's length.

- **One surface, not beads.** Only a feeler is a string of small joints, each one touching the next. A limb narrows at its joint, swells and narrows again, out of softer skin. The body is plates that overlap, each a little proud of the next, with the pale skin showing between them.
- **Dead for years.** The shell is cracked, pitted and worn pale on its high places, its colours gone dull. Plates are broken, and what is under them is dry and grey-brown. No wet gore, no growths, nothing that spreads from one to another.
- **The head is its own.** It sways while the creature stands and walks, stays on whom it strikes while the body bends into the blow, is thrown back by a hit and falls last. The people's heads move too, less: a few degrees as they stand, walk and speak, more when they are hit or fall.
- **Three of each** of the kinds that come often. The three differ in colour, in size and in what they have lost, never in strength: nothing about a creature's look says how hard it hits.

| | The ant | The wasp |
| --- | --- | --- |
| Shape | A heavy, heart-shaped head with broad toothed jaws, elbowed antennae, a spined back, a round gaster in plates. | A narrow face between two huge eyes, a humped thorax, a thread of a waist, a long banded abdomen and its sting; two pairs of crooked, torn wings. |
| First | Dark red-brown, a plate of its gaster broken open. | Faded yellow and black. |
| Second | Nearly black and larger (1.05), one antenna broken off at the elbow, a jaw chipped. | Rust and black and larger (1.04), a hind wing gone. |
| Third | Pale amber, as an ant that died young, and smaller (0.94), one of its small arms gone. | Pale straw and grey and smaller (0.95), an antenna and a small arm gone. |

| | The ladybug | The bee |
| --- | --- | --- |
| Shape | A dome of faded red with black spots over a soft, ringed, dark belly; a small head with two pale marks; clubbed feelers. It waddles. | A round chest in a coat of dead fur, a fat banded abdomen, a barbed sting as long as a hand, the last pollen dry on its shins. |
| First | Red, the right wing case hanging open over the torn wing under it. | Amber and black, its fur gone in patches. |
| Second | Orange and smaller (0.95), both cases shut and cracked. | Rust and black and smaller (0.95), nearly bald, a feeler broken. |
| Third | Straw yellow and larger (1.04), the right case torn off and the back bare. | Pale straw and black and larger (1.04), a forewing gone. |

| | The termite |
| --- | --- |
| Shape | A soft, pale, ringed body too long for its legs, bent under a head like a block of old wood: dark, smooth, longer than its chest, with no eyes at all, and two black jaws like shears in front. Short feelers in beads that sweep the ground. |
| First | Wax white, its head a dark red-brown. |
| Second | Yellowed and larger (1.05), its head nearly black, a jaw broken off short. |
| Third | Grey and shrunken and smaller (0.95), its body split along the side, a feeler gone. |

The cricket, the fly, the cockroach and the Rhinoceros Bug come alone, so each has one look.

- **The cockroach** is a door that walks: a wide, flat, oiled-brown back in heavy plates grown one over another until it cannot straighten under them, a shield over its head that hides all but the feelers and the jaws, spines as long as fingers down its shins. The front edge of the shield is chipped, and one side of the shell has been burnt pale by the light and healed wrong.

- **The cricket** is dry straw, all leg: it goes on six, its knees stand higher than its back, and its feelers sweep back over it, longer than itself. When it gathers to leap it sinks between its knees and lays the feelers back.
- **The fly** is swollen: a green belly, gone matt, split and leaking, under a grey hunched chest, two great dull red eyes, black bristles. It rubs its forelegs together, standing and walking, as flies do.
- **The Rhinoceros Bug** is black: that is its main colour (the owner's choice, 31 December 2026), and only what is worn, dusty or broken shows its shape. A forked horn as long as an arm rises from its head, and a second one leans over it from its back. Its wing cases are closed like a hull, scored by blows that did nothing, with one pale, healed star where something once went in, sawdust and pale brackets of fungus in its seams, rust-red bristles under its shield. It stands upright and charges on all fours, and it sleeps curled over its own horn.

Which of the three a creature is follows from its patrol, so it is the same one after a save, a restore or a return, and the ants of a pack are not two of the same side by side.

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
| The side mission | The Rhinoceros Bug, alone | – | – | 4 + 2, in [the uncle's pouch](#the-side-mission) |
| 8 · The old boundary | 8: 2 ants, 2 wasps, 2 termites, 1 fly, 1 cockroach | 1 butterfly | 25 | 4 + 6 |
| 9 · The breach | Up to 10 at once (8 [as built](breach.md#the-numbers)): ants, wasps, ladybugs, termites and bees, and a cockroach late | – | – | no limit in practice |
| 10 · The divide | Kauê alone | – | – | 6 |

- **The totals and the bullets** are the owner's (29 December 2026). The cricket and the fly came after them, and each takes the place of an ant, which costs the same bullet: a working choice, as are the places of the harmless ones.
- **To find.** The other bullets lie where it is worth a risk, in [the bags](#the-bags).
- **Hard and Survival** have about half as many again, tougher, as now. The cricket, the fly and the butterfly still take one blow. Each mission has at most one cockroach on every level.
- **As built.** The harmless ones, below the table, are the same on every level.

| Mission | Medium | Hard and Survival |
| --- | --- | --- |
| 2 · Relay Valley | 5: packs of 3 and 2 ants | 8: packs of 3, 2 and 2, and 1 alone |
| 3 · The old quarry | 6: a pack of 3 ants, 2 wasps, 1 cricket | 9: 2 packs of 3 ants, 2 wasps, 1 cricket |
| 4 · The reed flats | 7: a pack of 3 ants, 1 wasp, 2 ladybugs, 1 fly | 10: a pack of 3 ants and 1 alone, 2 wasps, 3 ladybugs, 1 fly |
| 5 · The silent watchpost | 6: a pack of 3 ants, 1 wasp, 1 fly, 1 cockroach | 8: a pack of 3 ants and 1 alone, 2 wasps, 1 fly, 1 cockroach |
| 6 · The far orchard | 8: a pack of 2 ants, 3 bees, 2 ladybugs, 1 cricket | 12: a pack of 2 ants and 1 alone, 5 bees, 3 ladybugs, 1 cricket |
| 7 · The monitor station | 7: a pack of 3 ants, 3 termites, 1 cockroach | 10: a pack of 3 ants and 1 alone, 5 termites, 1 cockroach |
| 8 · The old boundary | 8: a pack of 2 ants, 2 wasps, 2 termites, 1 fly, 1 cockroach | 11: 2 packs of 2 ants, 2 wasps, 3 termites, 1 fly, 1 cockroach |

| Harmless | Mission | Where |
| --- | --- | --- |
| Y31, a butterfly | 3 · The old quarry | On the quarry's floor, 20 m west of Q01 |
| M41, a mantis | 4 · The reed flats | North of the clearing, between M01 and M02 |
| Y61, a butterfly | 6 · The far orchard | In the open field north of the clearing, beside the way from G01 to G02 |
| M71, a mantis | 7 · The monitor station | On the slope below H03, where a shot brings the termites and the crest's ants |
| Y81, a butterfly | 8 · The old boundary | In the field between the clearing and J05 |

- **Easy** has nothing that hunts, except in mission 9 and in the side mission. The butterfly and the mantis can be there: they cannot harm.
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

[**The open job**](sawmill.md) / *O serviço em aberto* ([Q47](open-questions.md#decided)): an optional job on the basement's register, offered after mission 7 and gone once the Surveyor leaves for mission 9 (the owner's choice, [Q41](open-questions.md#decided)). It is not one of the ten missions, and leaving it aside costs nothing in the main story. It has ground of its own, marks to survey, and nothing else alive in it: when even the ants have left a place, something is wrong.

**Its place is an old sawmill** in a felled plantation (the owner's choice, 31 December 2026, [Q44](open-questions.md#decided)). Rhinoceros beetles raise their young in rotting wood, so the place says by itself why the creature is there.

- **Its lair** is the sawdust: a hill of it beside the mill, rotted dark, with a hollow where the creature sleeps.
- **Its rounds** follow the haul roads, wide enough for something 3.6 m tall, past the log stacks.
- **Where it does not fit:** the gaps of three log stacks, and of a shed and two containers as [the other missions'](encounter-tuning.md#crouching-and-hiding-places). Stumps in rows hide only who crouches.
- **Long views.** The plantation is felled, so it is seen from far off, and so is the Surveyor.

**It is the uncle's open job** (the owner's choice, 31 December 2026, [Q45](open-questions.md#decided)): the last assignment that the White Dovers gave him before he retired, and the only survey he never closed.

- **He has been dead for some years** ([Q48](open-questions.md#decided)). The Surveyor closes the job in his memory.
- **On the register** its line is the oldest one still open, in his hand. Nobody else takes it.
- **In his log**, which came to the Surveyor with [the kit](twilight.md), he says only that he measured one mark, that something came down the haul road, and that he left.
- **The work** is to measure the marks of the sawmill's yard, between the creature's rounds, and close the line for him.

**What it is worth** (the owner's choice, 31 December 2026, [Q46](open-questions.md#decided)): something of his, and a small edge.

- **What he left.** He fled in a hurry. His old tripod still stands on the one mark he measured, with his hat on it, and a pouch of his by its feet.
- **The keepsake.** Once the job is closed, tripod and hat stand in the basement, because there is nobody to give them back to. His line on the register is struck through, and the journal has one entry in the Surveyor's words.
- **The edge.** The pouch holds 2 bullets, and from then on the pack starts every mission with 2 more than it would: 6 in [mission 8](boundary.md), 14 in [mission 9](breach.md) and 8 in [mission 10](divide.md). It counts for the missions played after it, and only once the job is closed. To be judged at the first playtests.
- **Who skips it** has each mission as it is balanced now, and the story says nothing about it.

It needs two things that the other missions use as well: [crouching, and hiding](encounter-tuning.md#crouching-and-hiding-places) in a place too small for what follows.

## Texts

The lines of the legend and of the side mission are [the open job's](sawmill.md#texts), approved by the owner on 31 December 2026. The smell's four texts are the owner's choice (30 December 2026), and the found bullets use a line of mission 9's.

## Acceptance

| ID | Check |
| --- | --- |
| BE01 | Each mission has the kinds and the numbers of the table on Medium, and its bullets in the pack and in the places to find; none that hunts on Easy, except in mission 9 and the side mission. |
| BE02 | Each kind falls to its number of bullets and strikes, and none is faster than the Surveyor's run. |
| BE03 | No kind enters a refuge or comes within a metre of an intact Carbolife fence, the cricket's leap and the fly's smell included. No leap lifts a creature's feet more than 30 cm off the ground. |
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
| BE15 | The ants of a pack differ in look, a patrol's creature looks the same after a restore, and a look changes no number: health, blow, speed and reach are its kind's. |
| BE16 | A crouched Surveyor behind something a metre high is not seen where a standing one is, is heard from 1.5 m, and takes a reading. |
| BE17 | No creature goes into a hiding place or strikes who stands at its far end. One that followed gives up, but for the cockroach, which waits at the nearer gap. The Surveyor can leave by the other. |
| BE18 | A Surveyor with a creature touching them on either side can run on: both back off between their blows. |

## Implementation notes

- `specs/fixtures/bestiary.json` gives each kind its health, speeds, senses and blow, and each patrol names its kind (`species`). `P.stat` (`domain/perils.lua`) reads one number: the mission's own if its level has one, else the kind's, else what the level's kinds share.
- A pack is written as patrols: the first ant's, and for each other ant one with `pack` naming the first and the same loop moved a few metres (`layout.patrols`). In the domain an ant of a pack walks its own round and takes its pace from the first one (`domain/creature.lua`); in the engine `scripts/datum/encounter.lua` tells each who that is, passes on the call, and gives those within reach their turns to strike, the one that has waited longest first (`C.packTurn`). The ground is shaped by the first ant's loop alone, so a pack can grow or shrink without a new valley.
- `supplies` in a mission's fixture lists its bags (`domain/supply.lua`), `encounter.pistol.rounds` what the pack starts with. The bags are placed when a mission is loaded (`scripts/datum/supply.lua`), so they need nothing in the generated ground.
- A creature's leap is built as the Surveyor's dodge is: for its 0.7 s the creature runs straight ahead at the speed that covers the distance, by its own controls with the engine's AI off, and the animation lifts the body off the ground. To the engine it never leaves the ground, so what stops a walk stops a leap. No animation at the engine's scripted priority may play meanwhile, or the creature stands: the one it gathers itself with is ended first, and the leap's own plays on the body alone, over the walk that carries it.
- The smell: each living fly tells the Surveyor's script while they are within its reach (`C.smell`), and that script does the harm, once a second whoever tells it, by the way of a snare's damage. The picture's green and the HUD's icon and word come as soon as they step in, a second before the first harm.
- The mantis is not left to the engine's aim: a bullet or a strike on it is refused, as Kauê's shield refuses one.
- The harmless ones are a list of their own (`layout.harmless`), with their numbers under `harmless` in `bestiary.json`. They are not among a level's creatures, so no level's count, no pursuit music and no route search has them, and they need no height: they stand on the ground as it is, so they shape none of it. `domain/harmless.lua` says what each does.
- Nothing about a butterfly is sent to the mission, so there is nothing that a journal, a report or the campaign could keep.
- The Rhinoceros Bug's size asks for wide paths: the side mission's ground is laid out for it, and `tools/check_patrols.py` holds that ground to it. `UNHARMED` in `domain/creature.lua` names the kinds that take no harm, and `asleepM` in a patrol says where its creature sleeps until something wakes it.
