# Open questions

Decisions that belong to the project owner. Each pending question has a working default so implementation can proceed, and a point at which it should be settled. Gaps resolved by a provisional default live in the relevant spec instead.

## Pending

| ID | Question | Working default | Decide by |
| --- | --- | --- | --- |
| Q21 | What is mission 1, the measurement tutorial, called? | No title yet; “Measurement tutorial” describes it in the specs. | Before C1 starts |
| Q22 | Where is mission 5, what is it called, and does it offer a choice of base? | [The silent watchpost](watchpost.md) / O posto silencioso: a White Dover watchpost on a grass ridge at the edge of their land, late afternoon and overcast. One base mark, the post's own (B51), so that nothing distracts from the story. | Before C3.3 (its ground) |
| Q24 | What does the Surveyor do with the drive after the mission? | Keeps it and tells the White Dovers only that the crew is dead. Their thanks for the fence line do not mention the crew, and the drive's lore entry is in the Surveyor's own words. | Before C3.2 (the story stages) |

## Decided

| ID | Question | Decision |
| --- | --- | --- |
| Q01 | What is the “planning comparison” in M5? | A debrief panel showing the run's points as measured from A01, a lost mark in the register, with its trade-off: better precision but a setup outside the refuge. From mission 3 the player chooses between candidate base marks before setting out. |
| Q02 | Does the territory unlock live in the save or in the player profile across new games? | In the save, as the mission's `progression` flag, kept over a reload. A new game starts without it (decided 13 December 2026). |
| Q03 | Should finishing on Easy grant the territory unlock? | Yes. This is an educational game, so completing the survey on Easy counts. The report still records the lowest level used. |
| Q04 | Under what licence is the project released? | MIT for code and machine-read data ([LICENSE](../LICENSE)). CC BY 4.0 for documentation and original media ([LICENSES/CC-BY-4.0.txt](../LICENSES/CC-BY-4.0.txt)). Third-party assets keep their own licences, per the asset ledger. |
| Q05 | What is the official title? | **DS: Twilight of Surveying.** The pt-BR version is localized (Q13). |
| Q10 | What should the hunch be called in game? | **The hunch** / **pressentimento** (decided 13 December 2026). The name stays original to this game. |
| Q06 | Which machine is the reference hardware for N03? | The owner's own desktop runs the N03 measurement and the sign-off runs; `perf-report.txt` records what it is. The stated minimum is a low-end modern Linux machine: x86_64, a 4-core CPU from about 2018 on, integrated graphics of the Intel Iris Xe or AMD Radeon 680M class with current drivers, and 8 GB of RAM. The owner's desktop is well above it, so a pass there does not prove the minimum (decided 13 December 2026). |
| Q07 | Should incapacitation after activation keep losing every observation (the active-base checkpoint is never updated)? | Yes. In most missions a surveyor brought down mid-mission starts it over from its checkpoint, and every point recorded since is lost (F08). Relay Valley is such a mission and keeps its two checkpoints: the road entry and the active base. Special missions, the final one among them, get a few more checkpoints between their stages, placed when each is designed (decided 13 December 2026). |
| Q08 | Should creatures later set traps live, in view of the player, rather than only at the start of an attempt? | No. Creatures always set traps out of the player's sight, in every mission. Nobody ever sees a snare being made, so how such seemingly mindless creatures manage it is part of [the mystery](world-and-story.md#the-mystery) (decided 13 December 2026). |
| Q09 | Are trap damage (40), immobilisation (2 s), the hunch timing (1.0 s ahead, 1.5 m minimum) and disarming (5 s by hand within 2.0 m, one pistol hit) right? | Kept for the first playtests, as in [encounter tuning](encounter-tuning.md), except the snare's hold: raised from 2 s to 5 s, to make a snare more punishing (decided 13 December 2026). The playtests may still tune them by the rules in the [roadmap](roadmap.md). |
| Q11 | What caused the catastrophe? | Mankind's abuse of the Earth. Nature grew tired, the planet severed the head of the cornucopia, and insects killed by pollution rose at once as mutant zombie creatures. Full text and theme in the [canon](world-and-story.md#canon-writers-only), revealed to players only through clues. |
| Q12 | What is the first community called? | **The White Dovers** / **Pombas Brancas**. The name is ironic: they protect mankind, and most people are innocent, but mankind as a whole is the villain. |
| Q13 | What is the pt-BR title? | **DS: Crepúsculo da Agrimensura.** |
| Q14 | Are the drafted briefing, clue and closing texts approved? | Yes. The K01 Day 4 entry was later revised to hint at the canon. |
| Q15 | What age rating is targeted? | 16+ (PEGI 16, ClassInd 16). Most students are adults, and all-ages surveying games already exist, so this one can be more violent. See [tone and rating](world-and-story.md#characters). |
| Q16 | Why do refuges protect people, and what is the hunch? | The mutants cannot stand plentiful direct sunlight, though nobody knows why. Weak creatures endure up to sunlight level 5, strong ones 6 or 6K, and nothing endures a refuge's level 7. A bright ring (18–22 m) keeps weak ants out. The hunch is an expert tracker's instinct from a lifetime of reading land, and perhaps the Earth speaking a little to surveyors. See the [canon](world-and-story.md#canon-writers-only). |
| Q17 | What is the catastrophe called in game? | **The Waking** / **o Despertar** (decided 13 December 2026). |
| Q18 | How is the campaign shaped? | Ten missions (decided 14 December 2026). Mission 1 is a measurement tutorial in the field, with GNSS theory and technical reports. After it the Surveyor goes to the White Dovers' basement, where the lore known so far is introduced, and the basement is the hub between missions. Relay Valley is mission 2. Missions 5 (the dead White Dovers and the flash drive), 9 (the breach) and 10 (the final confrontation) are story missions. In missions 6, 7 and 8 parts of the truth appear. See the [campaign](world-and-story.md#campaign). |
| Q19 | Where is mission 1, the measurement tutorial, and what perils does it have? | Daytime, on sunlit open ground near the White Dovers' settlement, with very few creatures, all of which the Surveyor can easily outrun (decided 15 December 2026). Easy has none, as on every mission. Its title is [Q21](#pending). |
| Q20 | Which territories do missions 3 to 8 survey, and which truths does each of 6, 7 and 8 reveal? | Missions 3 and 4 are survey jobs with clues only. Mission 6 reveals the outsiders, 7 the cause of the Waking and the reason sunlight works, 8 the White Dovers' contradictions (decided 16 December 2026, the working defaults kept; [campaign](world-and-story.md#campaign)). The territories are working choices to change at will: mission 3 is [the old quarry](quarry.md), mission 4 the reed flats; those of 6 to 8 are named when C4 starts. |
| Q23 | How does the flash drive's video play? | Four still frames with subtitles in the player's language, as built (C3.3b, C3.4a): a burned settlement, the outsiders' bodies laid out under sheets, a title card, then Kauê's face and his words, on the crew's field terminal in a window of its own, with no recorded voice. Later the video shall become a short animated clip (decided 18 December 2026). |

Relay Valley has mutant ants only. Groundbound mutants descended from winged insects, including ladybugs, come in later missions ([creatures](world-and-story.md#creatures)).
