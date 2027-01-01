# World and story

The setting, backstory and mystery of *DS: Twilight of Surveying*, and how they connect to the survey mechanics. Everything here is fiction layered on real GNSS practice. The [real versus fictional](#real-versus-fictional) table keeps the two apart, because the game teaches surveying (N05, N09). The draft texts are approved (Q14). Their Portuguese versions follow [localization](localization.md). The [canon](#canon-writers-only) section is for writers and contains spoilers.

## The world

Most of civilisation ended in a single catastrophe that survivors call **the Waking** / **o Despertar** ([Q17](open-questions.md)). In one moment, insects that had died across the world rose again as mutant, man-sized, zombie-like creatures and attacked people everywhere. Nobody alive knows why. Cities are empty, networks are dark and the survivors live in small, scattered communities behind fences.

Since the Waking the Earth also gives less. Harvests are thin, mines and factories are silent, and materials that were once cheap are now precious.

Two things kept working:

- **The satellites.** The navigation constellations still circle overhead and broadcast as they always did.
- **The land control centres.** Automated ground stations still track the satellites and upload fresh orbit and clock data to them. In this world they need no human operators, and none are left.

Neither will last. Real satellites wear out and real ground equipment fails without maintenance. Nobody knows how to launch a replacement or repair a control centre any more. Every season of working signals may be the last, and that is the *twilight* of the title. A receiver tracked more than 40 satellites in the time of the Surveyor's father; the campaign begins with 16 and [ends with 12](twilight.md).

What did not survive is everything local: the internet, the correction networks and the relay stations that once carried corrections to receivers in the field. Relay Valley is named after one of those dead relays.

## Why surveying matters

Communities survive behind fences. A fence keeps the creatures out, settles who may farm where, and prevents feuds between neighbours. Since the Waking, fence material is extremely expensive: wire, posts and the work of setting them. Communities cannot afford to guess a line, overlap a neighbour, or build a metre more than needed. Optimising every boundary is non-negotiable.

**Carbolife.** The main cost of a protective fence is Carbolife, a rare and precious material fitted as a narrow, flexible strip along the fence. It holds the sun's light indefinitely and glows even at night. Its light is weaker than direct sunlight and protects only the immediate perimeter. Every mutant insect stops at least **1 m** from an intact Carbolife fence. No creature withstands touching it, not even the [Rhinoceros Bug](bestiary.md#the-rhinoceros-bug), the strongest of them all ([Q52](open-questions.md#decided)). Survivors know the continuous fence is enough to keep creatures outside because all mutants are groundbound and none can get over it: none flies or climbs, and those that leap rise only about 30 cm off the ground, while the strip runs at hip height, about 0.9 m up. The strip must run continuously along the perimeter, so every extra metre of fence requires another metre of Carbolife.

**Handling Carbolife.** Bare contact with Carbolife severely burns human skin. Touching it with an unprotected hand can burn the hand so badly that it is unusable. Workers need specialized protective and handling equipment that is costly, rare and heavy. The handling requirements rule out a Carbolife vest or other wearable protection for Luan.

Only a surveyor can put a line on the ground that everyone accepts. Surveyors are therefore rare, valued and treated as heroes. The protagonist is one of the last surveyors on Earth. Without them, communities would fence blind, waste material they cannot replace, and fight over lines nobody can prove. Humanity would be doomed.

## How the fiction explains the mechanics

| Mechanic | Explanation in the world |
| --- | --- |
| Carrying a base receiver | The relay networks are dead, so no corrections arrive from outside. A surveyor must re-occupy an old mark with registered coordinates and run their own reference station. |
| Satellite-only positioning is not enough | Precise point positioning still works from the satellites alone (the field note's Galileo HAS reference), but it needs time to converge and reaches only decimetre level. A Carbolife fence line needs millimetres, so a short-baseline local base is required. |
| Millimetric precision | Carbolife is too scarce to waste: a fence placed to the millimetre uses no more of it than the boundary needs. The surveyors' kit is the most advanced technology the survivors keep: an RTK rover fused with an inertial unit (IMU) that tracks its tilt and motion and carries the solution through brief losses, and downward-pointed lasers that measure the antenna's exact offset over the mark and correct large positional errors. Every accepted reading is within 3 mm. |
| Boundary and control points | Boundary points (P02, P03, P05) define the valley's fence line. Control points (P01, P04) tie the survey to the reference. The debrief turns the boundary into a fence length. |
| Precision matters | Every millimetre of doubt along a boundary is wire a community must buy or a dispute it must settle. The debrief states the fence length the community can now order. |
| The old crew's register | The previous survey crew left the registered coordinates of B01 and the five marks before they disappeared. |
| The refuge | The mutants cannot stand plentiful direct sunlight. A clearing in full sun keeps them out, and they avoid even the bright ring around it unless they are strong. Survivors know the effect but not the cause. |
| The hunch | An expert tracker's instinct, earned by a lifetime of reading land, and, survivors say, the Earth speaking a little to those who read it carefully. |
| The creatures | Dead insects risen in the Waking. Why is the mystery. |

## Real versus fictional

Educational panels and the field note label each statement as real practice or game fiction.

| Real practice | Game fiction |
| --- | --- |
| Satellites broadcast orbit and clock predictions uploaded by a ground control segment. Without fresh uploads those predictions age and positioning gets worse. | The control centres run with no human operators. |
| Satellites have finite design lives and constellations are maintained by launching replacements. | Nobody can launch or repair anything any more. |
| A base on a known point sends corrections to a rover (RTK). Accuracy falls as the baseline grows. | The short ranges, precision bands, two-second dwell and longer readings under a [thinner sky](twilight.md) are authored game rules. |
| Precise point positioning reaches decimetre level after a convergence period. | The pack's IMU and downward lasers, its assistance under canopy, and a precision never worse than 3 mm. |
| RTK on a short baseline reaches about a centimetre horizontally and two vertically. Modern rovers use an IMU for tilt compensation. | A rover that holds every reading within 3 mm. |
| Tree canopy blocks and reflects satellite signals. | The sunlit refuge, the creatures, their traps and the hunch. |
| Insect populations have declined in many regions, with pollution and pesticides among the reported causes *(needs a citation before shipping, N09)*. | Dead insects rising as mutant creatures, and the Earth withdrawing its abundance. |
| A reference error shifts every coordinate surveyed from it. | Carbolife and the scarcity of protective fence material as the reason surveying decides survival. |
| A spoofer broadcasts counterfeit satellite signals, so a receiver reports a good fix at a false position; authentication and signal-quality monitoring defend against it. A jammer drowns the signals in noise until no position is possible, and operating one is illegal in most countries. | A battery spoofer planted on a fence line, a spoofer and a jammer carried in a shield, and the pack's one-key anti-spoofing filter. Spoofing appears in two missions only: the watchpost's planted spoofer (mission 5) and Kauê's (mission 10). |

Educational panel text must cite its sources when written (M5). The existing field-note references in the [survey model](survey-model.md#what-the-player-learns) are the starting point.

## Campaign

The campaign has ten missions ([Q18](open-questions.md), decided 14 December 2026). Mission 1 teaches the measurement in the field. Between missions the Surveyor returns to [the White Dovers' basement](#the-white-dovers-basement). Three missions are story missions tied directly to the [canon](#canon-writers-only): 5, 9 and 10. In missions 6, 7 and 8, parts of the truth appear to the Surveyor. Relay Valley, the slice built so far, is mission 2.

| Mission | Kind | What happens | What the Surveyor learns |
| --- | --- | --- | --- |
| 1 · First light (the measurement tutorial) | Teaching | A first measurement [in the field](#campaign-opening), with GNSS theory and technical reports. Ends with the first visit to the basement. | What survivors already know (see [the basement](#the-white-dovers-basement)). |
| 2 · Relay Valley | Survey | The [built slice](field-mission.md): the base on B01, five points and the debrief. | Hints that the creatures were dead insects before they walked and that the land was poisoned (the [clue-writing rule](#the-mystery)). |
| 3 · The old quarry | Survey | [Terraces to fence](quarry.md) in an abandoned quarry. From here the register offers candidate base marks to choose between, and mutants descended from winged insects appear. | Clues only: insects killed by spraying, poisoned water. |
| 4 · The reed flats | Survey | [A fence along a willow ditch](reed-flats.md) across marshy flats, with three candidate base marks and reed beds to cut. | Clues only: poisoned water, insects killed by spraying. |
| 5 · The dead White Dovers | Story | The [campaign midpoint](#canon-writers-only): [the silent watchpost](watchpost.md), its crew of five White Dovers shot dead, and the flash drive with Kauê's video. | Another human killed them. The White Dovers have killed people. Kauê's face and name. Someone planted a spoofer on the fence line: the anti-spoofing filter's tutorial. |
| 6 · The far orchard | Truth | [The east rows of an orchard](orchard.md) beyond a stream, with two candidate base marks; across the stream, the outsiders' broken fence, empty houses and shelter; and [one of them](orchard.md#the-outsider), who comes up to speak to the Surveyor. | What Kauê protects: the outsiders, whose ordinary fences the creatures overrun and who have no Carbolife. What a fence line can take from them. |
| 7 · The monitor station | Truth | [The panel field of an old satellite monitor station](station.md) on a hill, with two candidate base marks; on the crest, the station's and its field lab's records, which the player [puts in order](station.md#putting-it-together). | The cause, pieced together from records: pollution killed the insects that rose, and they are still dead, which is why plentiful sunlight drives them off. It never becomes common knowledge. |
| 8 · The old boundary | Truth | [A fence along an old stone wall](boundary.md) east of a crossroads, with two candidate base marks; past the wall, the old line's stones, a hamlet left outside and a patrol post. The Surveyor, growing more suspicious, [measures the old line](boundary.md#the-flea-behind-the-ear) too. | The White Dovers' contradictions: their line was moved in to leave people outside, by how much, and the post's board records the families driven out. No soldier is named. |
| 9 · The breach | Story | [The breach mission](#canon-writers-only): [the night Kauê brings down 10 m of the lower quarter's Carbolife fence](breach.md), [three minutes](breach.md#the-attack) among the people and the creatures that pour in, and the beacon that brings the White Dovers' soldiers. | Not yet why: the morning raid that drove Kauê to it stays unknown until mission 10. |
| 10 · The final confrontation | Story | [The final confrontation](#canon-writers-only) during a survey [on the divide](divide.md) ([Q29](open-questions.md#decided)), and Kauê's last account. | Everything left: the Surveyor's name, Kauê's friendship with Luan's father, the father's part in the genocide and the morning raid. |

**The side mission.** One more job, “The open job”, optional and not one of the ten, is on the register from the visit after mission 7 until the Surveyor leaves for mission 9: an old sawmill, the last job of the Surveyor's uncle and the ground of [the Rhinoceros Bug](bestiary.md#the-side-mission), a legend until then ([Q41](open-questions.md#decided), [Q44](open-questions.md#decided), [Q45](open-questions.md#decided)).

**Revelation rules.** The Surveyor's name, the friendship between Kauê and Luan's father, the father's part as a soldier and the morning raid are revealed only in mission 10, by Kauê. Who sets the snares is never told ([Q51](open-questions.md#decided)). The truths assigned to 6, 7 and 8 are decided ([Q20](open-questions.md)); the territories were working choices: mission 6 is [the far orchard](orchard.md) ([Q25](open-questions.md#decided)), mission 7 [the monitor station](station.md) ([Q26](open-questions.md#decided)), mission 8 [the old boundary](boundary.md) ([Q27](open-questions.md#decided)) and mission 9 [the breach](breach.md) in the lower quarter ([Q28](open-questions.md#decided)), all four confirmed by the owner.

**Checkpoints.** Most missions start over from their checkpoint when the Surveyor is brought down. Missions 5, 9 and 10 are the special missions with a few more checkpoints between their stages ([Q07](open-questions.md)).

## Campaign opening

The game starts in the field. Mission 1 is a measurement tutorial: a first, short survey job near the White Dovers' settlement, more teaching than danger. The Surveyor's commission is already given, so the player starts with the kit and the job, not in a room. Everyone addresses the protagonist as the Surveyor.

Have the player practise the controls they need to move, interact and handle the survey kit. Teach the base and rover, initialization on a known mark, occupation, precision and what counts as a completed job. Between the steps, short **GNSS theory** panels explain the satellites and the ground control segment, the base, the rover and RTK corrections, initialization, how precision falls as the baseline grows, and why canopy and obstruction matter. Each panel labels its statements as [real practice or game fiction](#real-versus-fictional) and cites its sources (N09). **Technical reports** frame the job: before setting out, the player reads a sample survey report from the register, and the mission ends with the player filing their own, the debrief laid out as a survey report.

Mission 1 takes place in daytime, on sunlit open ground near the settlement ([Q19](open-questions.md)). Its perils are very few creatures, all slow enough to outrun easily: they patrol and pursue well below the Surveyor's run, so running away always works (a working value for C1: pursuit no faster than 3.0 m/s, against the 5.0 m/s run). Easy has none, as on every mission. Its title is “First light” (“Primeira luz”; [Q21](open-questions.md)). The layout, panels, reports and feature checks are in the [measurement tutorial](measurement-tutorial.md) spec.

### The White Dovers' basement

After mission 1 the Surveyor goes down to the White Dovers' basement under their settlement, where the lore known so far is introduced: the Waking, the danger beyond the fence, the protection offered by sunlight and Carbolife, why fences and every metre of wire matter, the rule “No names, no weaknesses”, why surveyors are needed, and that the satellites still work but will not last. Keep the origin of the Waking, the reason sunlight affects the mutants, the Surveyor's personal name and Kauê out of this first visit. From then on the basement is the hub between missions: a protected place without combat where the Surveyor delivers the mission just finished, receives the next commission and briefing, and rereads the journal of what has been learned. Each visit adds only what the campaign has revealed up to that point. The room, the visit and the new game as built are in [the basement](basement.md).

**Basement lore.** Each visit adds entries to the journal's *What we know* section, in the White Dovers' voice (strings `lore.<ID>`). The first visit, after mission 1, adds seven: the Waking, sunlight, Carbolife, every metre, “No names, no weaknesses”, surveyors and the satellites' twilight. The visit after the watchpost also adds the Surveyor's entry on [what they did with the flash drive](basement.md#the-flash-drive), handed over or kept. The visit after Relay Valley adds none of its own: that mission's hints are its clues. While mission 3 is not built, the basement after Relay Valley offers no next commission. The journal also keeps the theory panels already seen and the sample report.

**Opening acceptance.** Start a new campaign in the field and complete mission 1. Check that the player can state the objective, recognise the base and rover, read each theory panel and the sample report, and file their own report. Check that the first basement visit introduces the survivors' knowledge above and that the briefing for Relay Valley follows it. Check both languages for early name or mystery spoilers.

## The mystery

Survivors know what happened but not why. Over the campaign, the Surveyor pieces together the truth behind the Waking and the creatures' aversion to sunlight, clue by clue and mission by mission. They know that plentiful sunlight keeps the creatures away, but not why, since the living insects never feared the sun. They also do not know what happened to the people who ran the control centres. And nobody knows who sets the snares on the paths ([Q51](open-questions.md#decided)). They are people's work, not the creatures': somebody sets them where no one is looking, among the many different people whom the White Dovers call outsiders, peaceful communities and bandits alike. The Surveyor does not know who, and the game never says, so no clue may name anyone.

**Clue-writing rule.** Every clue must be consistent with the [canon](#canon-writers-only) and reveal it gradually. In Relay Valley clues only hint that the creatures were dead insects before they walked and that the land was poisoned. No clue in the slice states the whole cause. No clue may contradict real GNSS science.

**Clue mechanics.** Clues are optional objects that the player activates. They never block progress or affect survey results. Each found clue is added to the pack's journal. Clues are kept on incapacitation and checkpoint restore, because knowledge is not rolled back, and the save stores their IDs. The report shows clues found out of the total. Clues stay at least 4 m from every mark, so they never compete with survey actions.

## Canon (writers only)

*Spoilers. Never show this section to players directly. It is revealed through clues across the campaign.*

For decades mankind abused the Earth. Nature grew tired of so much harm, and the planet severed the head of the cornucopia: the age of abundance ended. In the same event, insects that pollution had killed rose at once as mutant, anthropomorphic zombie creatures and attacked mankind. Ants, flying insects and even the once-loved ladybugs came back as killers.

**Theme.** Most people are innocent, but mankind as a whole is the true villain. The people the Surveyor protects are survivors of a species that wounded its own world. Writing should let this irony show without lecturing.

**The White Dovers' name.** The White Dovers call themselves the “stewards of peace” and invoke the dove of peace in their name. Leave open what led them to choose it. It could express a sincere commitment to keeping peace between neighbours or a claim to moral authority over them. They protect what remains of a humanity that helped bring about the Waking, and their claim takes on an uneasy meaning when protecting their own community means deciding where the fence goes and who stays outside.

**Sunlight.** The risen creatures cannot stand plentiful direct sunlight, although the insects they once were lived happily in it. Weak creatures endure only filtered or hazy light. The strongest endure strong sun, but nothing endures the full, plentiful sunlight of a refuge clearing. Before the Waking, the sun was a source of life for insects. Humanity's pollution killed them, and they remained dead for so long that the Waking could raise their bodies without restoring their life. They are still dead even as they walk. That is why they cannot withstand the full strength of the sunlight that once sustained them. Survivors know that direct sunlight keeps the creatures away. The cause is unknown to humanity at the start and never becomes common knowledge. Player-facing dialogue and records may describe what people have observed. Across the campaign, the Surveyor pieces together the cause from those observations and clues.

**No names, no weaknesses.** This is a White Dover rule and a philosophy taught from early childhood. People keep their given names private and address one another by role or title. Parents normally know the names of their own children because they named them. Outside that relationship, a person is expected to know only their own given name. The outsiders do not keep the rule: they write their names on their walls, and [Dalva](orchard.md#the-outsider) gives hers to the Surveyor in mission 6, the first person to do so.

**The Surveyor's name.** The Surveyor has always known their own name and keeps it private. Before the finale, the Surveyor believes only three people ever knew it: the Surveyor and their two parents, both now dead. The player knows the protagonist only as the Surveyor until Kauê says **Luan** during the final confrontation. The spelling echoes *lua*, Portuguese for “moon”, with a final **n**. Keep the name out of player-facing dialogue, subtitles, journal entries and interface text before that moment in both languages. That is the name with the masculine model. With the feminine model the Surveyor is called **Lua**, the word itself (the owner's choice, 26 December 2026, [Q30](open-questions.md#decided)). These specs write “Luan”, “he” and “son” for the Surveyor in either case; the game says the name and the forms of the model the player chose, in both languages.

**Kauê.** Kauê lives in a community beyond the White Dovers' fences. He has the means to combat the White Dovers and is willing to use them to defend his own community. He is a human antagonist whose idea of protecting his people can put others at risk. His grounds for opposing the White Dovers and his methods can be judged separately. Spell his name **Kauê** in both languages, with a circumflex on the final **ê**.

**Kauê and Luan's father.** Kauê and Luan's father were close friends. They met when a creature had Luan's father by the leg and Kauê had a shovel. When Kauê's roof fell, Luan's father came with the nails; when Luan's mother was ill, Kauê walked two days for the medicine; and Luan's father sewed up the cut on Kauê's brow, which left its scar. Luan's father trusted Kauê enough to break the White Dovers' rule of “No names, no weaknesses”: on the night Luan was born, he put the child in Kauê's arms and told him his own given name and his son's name, Luan. They parted ways after an earlier White Dover attack that was part of the genocide against the outsiders. Luan’s father took part as a White Dover soldier. He and Kauê never saw each other again. Kauê remained bitter toward Luan's father for years, always meaning to go and tell him so, and never stopped thinking of him as his best friend. Years later, Luan's father died of cancer, while Kauê lived on. Their friendship is the main part of the story that Kauê tells in the finale.

**Luan's father and uncle.** Luan grew up seeing his father's post-traumatic stress disorder (PTSD) through irritability, outbursts of shouting and bouts of crying. His father increasingly drank and smoked as his health deteriorated. Luan attributed the trauma entirely to his father's repeated encounters with the mutant insects, in which he lost several close friends. Luan learns only during the final confrontation that his father helped carry out the genocide. Growing up around his father's trauma made Luan fear that military service would leave him with PTSD too. He had always looked up to his uncle and admired the work of surveyors. He followed his uncle into surveying and inherited his RTK equipment when his uncle grew too old to keep working. The last assignment that the White Dovers gave his uncle was [an old sawmill](bestiary.md#the-side-mission), and it is the one survey he never closed. He died some years before the campaign begins.

**Field self-defense.** Surveying beyond the protected fences is inherently dangerous. Luan carries a pistol and a facão (machete) to defend himself from mutant insects while working. The dangers of the job are part of life in the field. He fights only creatures on survey assignments and has never killed another person before the final confrontation with Kauê.

**Campaign midpoint.** In mission 5, halfway through the campaign, the Surveyor finds four or five dead White Dovers. Each body has multiple gunshot wounds, and the Surveyor realises that another human being killed them. The Surveyor finds a flash drive in the pocket of one of the dead White Dovers. It bears the inscription “Death to the White Dovers” / “Morte às Pombas Brancas”. The drive contains a video showing the bodies of people killed by the White Dovers. After the footage ends, Kauê shows his face on camera and says, “I’m going to stop the White Dovers.” After watching the recording, the Surveyor starts to question what the self-proclaimed stewards of peace are really trying to protect. The discovery leads the Surveyor to hear Kauê's name for the first time. On the ridge's east end, a spoofer planted on the post's fence line counterfeits the satellites, so that the corners would be marked off their true places: the Surveyor checks the solution, locks the pack's anti-spoofing filter for the first time and finds the box in the scrub. Whoever shot the crew planted it. Leave the shooter's identity, the spoofer's planter and the source of the recording unconfirmed in this scene and after it: when Kauê spoofs the divide in mission 10, the Surveyor recognises the same trick, and the player may draw the link, but nothing confirms it. As the story continues, the Surveyor learns what Kauê is protecting and why he is prepared to fight the White Dovers.

**Outsiders.** “Outsiders” is what the White Dovers call everybody who lives beyond their borders, as Rome called everybody beyond its borders “barbarians” (the owner's decision, 1 January 2027, [Q51](open-questions.md#decided)). The word says where people live and nothing about who they are. They are very different peoples with no collective name for themselves: some are peaceful communities, some are bandits. Some of them set the snares of Survival, and nothing in the game says which. The Surveyor grew up with the word and does not know them well. The communities the campaign shows, such as Dalva's and Kauê's, are poor settlements. They lack the White Dovers' access to Carbolife and the security it brings. Their ordinary fences are repeatedly overrun or destroyed by mutants, forcing families to take shelter wherever they can.

**The morning raid.** The White Dovers raid Kauê's community and kill around 200 people. His community is poor and has spent years facing hardship and violence with little protection. Kauê retaliates that night because of what the White Dovers have done to his people over the years. The morning raid is what finally drives him to strike back. The Surveyor already has reasons to question the White Dovers, but knows nothing about this raid at the time of the breach.

**The breach mission.** Mission 9. The Surveyor is worn down by the conflict and the White Dovers' contradictions. On the night of the raid, before the final confrontation, Kauê uses tools to bring down a 10 m section of a Carbolife fence. Groundbound mutants cross an 8 m bridge and pour through the opening into inhabited sections of the settlement. The Surveyor fights to the limit of their strength among the people running for shelter, survives the attack for three minutes and lights an emergency beacon. White Dover soldiers answer it, kill the rest of the mutants and make the repair of the fence possible. Many people are saved and many are killed in front of the Surveyor. Each death adds to the Surveyor's rage at Kauê.

**Final confrontation.** Mission 10, the final mission, opens during a survey. Kauê's shield carries a spoofer and a jammer, and he hinders Luan's positioning twice before he shows himself. First, out of sight below the skyline, he spoofs the satellites, as the spoofer planted at the watchpost did: Luan's fix still looks good on the bottom-right RTK panel, but the position it gives drifts away from where Luan stands. Kauê's hope is that the outer line gets marked off the crest's true corners, a line the White Dovers could not build on. Luan notices, stops to check the solution and locks the pack's anti-spoofing filter on the true signals. Kauê then jams every signal: the satellites drop to none and nothing more can be measured. Only then does he walk up into sight. Kauê has been looking for Luan because he wants to intervene by showing him what the White Dovers have done and asking for his help in stopping them. Enraged by the breach, Luan tries to kill him. The player's objective is “Defeat Kauê” / “Derrote o Kauê”. The pistol and facão are the player's active combat tools, while GNSS solution updates run automatically. Kauê carries a shield that blocks bullets. He fights hard to stop Luan, charging with the shield and turning its jammer on Luan's pack, but once the shield breaks he does not fight back. Luan's final blow leaves him fatally wounded, with time to tell the story before he dies. Kauê calls the Surveyor “Luan” during the confrontation. This is the first time the player hears the name, and Luan asks how Kauê knows it.

**Kauê's last account.** Mortally wounded, Kauê tells Luan that his father trusted him with both their names. He tells above all of their friendship: how they met, the years together and the night Luan was born. Then come the White Dovers' genocide of the outsiders, which broke that friendship, and the part Luan's father played as a soldier. Kauê explains that refusal would have meant expulsion for Luan's father, his wife and Luan, which would have amounted to a death sentence for the family. He tells Luan about the later morning raid and why he retaliated that night. If the Surveyor spoke to [Dalva](orchard.md#the-outsider) at the orchard, he says that she was among its dead. Kauê lives long enough to finish telling the story and then dies. The game ends with Luan kneeling, crying and holding the body of his father's best friend.

**The hunch.** Surveyors spend their lives reading land carefully: disturbed soil, a path that has been walked too often, a line pulled too tight. The best of them become expert trackers, and the Surveyor is one of the best. Survivors also say the Earth “talks” a little to people who read it so closely, and that this is part of why surveyors are valued. Whether that is true stays ambiguous.

## Creatures

Mutant insect zombies: dead insects grown to human size, walking upright, driven to attack people. Relay Valley has **ants only**.

**Groundbound creatures.** The Waking twisted the wings of formerly flying insects until they were unusable. Some mutants try to take off, rattling or buzzing their crooked wings, but remain on the ground. This applies to every species and creature tier throughout the campaign.

**Sunlight tolerance.** Each creature tier endures light up to a certain level of the [sunlight scale](encounter-tuning.md#sunlight-scale) and never enters brighter ground. Weak creatures (tolerance 5) keep to haze, fog and shade. Strong creatures (tolerance 6) also cross strong sun. Elite creatures in later missions (6K) endure very strong sun. No creature enters a refuge (level 7). At a Carbolife fence, all creature tiers stop at the [one-metre boundary](#why-surveying-matters), including at night.

- **Mutant ant** (every level that has creatures). Bipedal, about 2 m tall, with a cracked exoskeleton and extra limbs. Medium has weak workers (tolerance 5) and Hard and Survival have strong ones (tolerance 6), using the same models. Workers patrol and hunt by sight and sound. Stats per level are in [encounter tuning](encounter-tuning.md). The same three looks ([the bestiary](bestiary.md#how-they-look)) and one animation set serve every level. Its upright posture suits a humanoid skeleton, with the extra limbs as secondary bones, to keep asset cost low.
- **The other kinds.** Ten more, from mission 3 on: the wasp (built), the ladybug, the bee, the termite, the cockroach, the cricket, the fly, the mantis, the butterfly and the Rhinoceros Bug. What each does, how many there are and what they are worth in bullets is in [the bestiary](bestiary.md) ([Q39](open-questions.md#decided)). Two of them harm nobody: the mantis mocks, and the butterfly mourns. Attempted takeoff can serve as a frightening sound and animation.

**Originality.** The creatures, their look, how they behave and how the outbreak spread must be designed for this game. Do not reuse names, characters, creature designs, infection imagery or other iconography from existing zombie games, series or films, including works that inspired the tone.

## Characters

**The Surveyor.** The protagonist keeps their personal name private and is known to the player as the Surveyor until the final confrontation. At a new game the player chooses one of two surveyor models, which share one skeleton and animation set. The choice also sets the grammatical gender of Portuguese text (o Agrimensor / a Agrimensora). It is stored in the save and can be changed only by starting a new game. The choice is in the game (M5.2). Each surveyor has a body of their own on that skeleton, in field clothes: generated substitutes until A03's acquired bodies (see [OpenMW](openmw.md#a03-the-surveyors-bodies-13-december-2026)). Before the finale, English text addresses the player as “you” and “Surveyor” regardless of model choice.

**The White Dovers** / **Pombas Brancas**. The small community that sent the Surveyor to Relay Valley. They have wire for one fence and no more. In the campaign the Surveyor meets them in [their basement](#the-white-dovers-basement) between missions. In the standalone slice they are only heard through messages. Their claim to be the “stewards of peace” shapes how they present themselves to the Surveyor.

**The old crew.** The survey crew who last worked the valley. They left the register and the field book (K01) and then vanished.

**Tone and rating.** Dark and quiet but hopeful: survival through knowledge and care. The target audience is 16 and over (most players are adult students). The targets are PEGI 16 and ClassInd 16; in the US this would likely be ESRB M. The rating bodies make the final call. Combat violence against creatures and creature gore (ichor, broken exoskeletons, severed limbs) are allowed. There is no sexual content. Harm to civilians is conveyed through aftermath and testimony, with one exception: in mission 9 the creatures kill adults in the Surveyor's sight, with blood, and never a child ([Q36](open-questions.md#decided)). Combat stays optional in Relay Valley (F07). The late campaign includes [the attack](breach.md#the-attack) after the breach, a sad mission where many people die, and the fatal confrontation with Kauê. Kauê’s final testimony carries the account of the genocide.

## Relay Valley story beats

| When | Beat |
| --- | --- |
| Spawn | The briefing appears on the pack. It can be reopened from the journal. |
| Approach | K03, the rationing notice at the broken mast, shows why wire matters. |
| Refuge | K04, the memorial plate at the refuge edge, shows what surveyors mean to people. |
| Forest | The broken A01 monument, which appears again in the debrief's planning comparison. |
| Pump house | K01, the old crew's field book, gives the first mystery clue. |
| Repeater | K02, the relay logger, shows the networks are dead while the control centres run on alone. |
| Report | The fence line, clues found and the White Dovers' closing message. |

## Draft texts (English source)

Portuguese drafts are in [localization](localization.md#draft-pt-br-story-texts). Placeholders in braces are filled at runtime.

**Briefing.**
> Surveyor,
> The White Dovers have wire for one fence across Relay Valley, and not a metre more. The old crew's register lists five marks there. Bring the base back online on B01, measure all five and bring the numbers home. Without them we fence blind, and a fence in the wrong place is worse than none.
> The satellites still answer. Nobody knows for how long.
> — The White Dovers

**K01 · Field book** (pump house).
> Day 3. Base on B01 again. Every satellite still sings: clean signals, fresh orbits. It's the ground that went quiet.
> Day 4. No answer on the relay. P04 logged. Something walked the ridge last night. At dawn I found what it had shed: the husk of an ant taller than me. Whatever is inside those things was dead long before it started walking. Leaving the register in the clearing. The light there still holds.

**K02 · Relay logger** (broken repeater).
> RELAY RV-2 · CORRECTION LINK: DOWN
> UPSTREAM: CONTROL CENTRE 7 · MODE: AUTONOMOUS · OPERATORS ON SITE: 0
> CONSTELLATION UPLOAD: OK
> LAST LOCAL USER SESSION: --:--:--

**K03 · Rationing notice** (broken mast).
> NOTICE. Wire is rationed. No post goes into the ground until a surveyor has marked the line. Every metre saved is a metre for the next family.
> — The White Dovers

**K04 · Memorial plate** (refuge edge).
> To the surveyors of the valley. They measured so that we could stay.
> R. Okafor · L. Brandão · M. Sato · J. Ferreira
> *(space left for more names)*

The names are invented and must not refer to real people.

**Debrief fence line.**
> Fence line P02–P03–P05: {length} m · worst horizontal precision {worstH} mm

**Debrief planning comparison.**
> Planning: from the lost mark {alt}, all {altGood} points would have been GOOD and your longest baseline {altLongest} m instead of {longest} m. But {alt}'s monument is gone, and its setup would have been in the open forest, outside the refuge. Choosing a base trades precision against safety.

**Closing message.**
> Surveyor, the numbers are in. The White Dovers can order {length} m of wire for the valley line, cut to the mark. The families start building at first light. Thank you. Again.

## Later ideas (not in the slice)

- **Winged mutants.** Groundbound descendants of winged insects, including ladybugs, appear from mission 3 on. Their crooked wings can be used for threat sounds and animations.
- **Choosing the base.** From mission 3, the register offers two or three candidate base marks. The player compares their coverage on the map before setting out, trading precision against a safe setup. The Relay Valley [planning comparison](field-mission.md#walkthrough-and-feature-acceptance) prepares this choice.
- **Visiting a control centre.** A mission at one of the automated centres, rich in clues: a candidate for mission 7.
- **More communities.** Each with its own boundary needs, choices about where to install bases, and disputes that only a survey can settle.
- **The reference registry.** Marks surveyed in one mission become permanent bases in the next (F12).
