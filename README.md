# DS: Twilight of Surveying

A modern, third-person survival surveying game set in a dark post-apocalyptic world. Carry a GNSS base and rover through hostile terrain, bring a reference mark back online, then leave the light to survey five points. The job ends when you bring the observations home. Choose how dangerous the valley is, from a creature-free teaching run to Survival, where somebody has set snares on the paths.

Civilisation ended the day dead insects rose as mutant, man-sized creatures, and nobody knows why. The Earth gives less since then. The satellites and their unmanned control centres still work, for now. Fence material is so scarce that every community boundary must be surveyed and optimised, so surveyors are the heroes humanity depends on, and you are one of the last. Along the way you learn real GNSS surveying and find clues about what happened. The game is bilingual, English (default) and Brazilian Portuguese, and is aimed at players aged 16 and over.

The game is played in third person only. From the first frame of a new game, a load or a checkpoint restore, the camera stays behind the surveyor, over the shoulder by default. There is no first-person view: the engine's view switch is off, and Tab opens the pack status. The over-the-shoulder view keeps the way ahead clear and shows the crosshair for the pistol. **Options › Camera** can centre the view behind the surveyor instead, and the game keeps that choice. See [controls and HUD](specs/controls-and-hud.md) and [third person in play](specs/openmw.md#m65-third-person-in-play-11-december-2026).

## Game wiki

Open [the wiki home page](docs/index.html) from a checkout, or browse [all articles](docs/articles.html) by subject. The wiki includes campaign spoilers. Update the specifications first and rebuild the HTML with `python3 tools/build_wiki.py`. See the [wiki synchronization rules](specs/engineering.md#wiki-synchronization) for the source review and CI checks.

Set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**. The **Publish wiki** workflow checks the generated HTML and publishes `docs/` on pushes to `main`. It can also be run manually from `main`. The deployment reports the published site URL.

## Development specification

| Read | Use it to |
| --- | --- |
| [First light: the measurement tutorial](specs/measurement-tutorial.md) | Build mission 1: the home field, its theory panels, the sample and filed reports. Includes feature acceptance criteria. |
| [The old quarry](specs/quarry.md) | Build mission 3: the choice between two candidate base marks, the terraces and the winged mutants. Includes feature acceptance criteria. |
| [The reed flats](specs/reed-flats.md) | Build mission 4: three candidate base marks from shelter to sky, the willow fence and the reed beds. Includes feature acceptance criteria. |
| [The silent watchpost](specs/watchpost.md) | Build mission 5, the campaign's midpoint: a story mission with the dead crew, the flash drive and Kauê's video, in stages with their own checkpoints. Includes feature acceptance criteria. |
| [The far orchard](specs/orchard.md) | Build mission 6, the first truth mission: two candidate base marks, the orchard's east fence, and the outsiders' broken fence, empty houses and shelter seen beyond it. Includes feature acceptance criteria. |
| [The monitor station](specs/station.md) | Build mission 7, the second truth mission: two candidate base marks, the panel field's fence along a windbreak, and the station's records of the Waking read on the crest. Includes feature acceptance criteria. |
| [The old boundary](specs/boundary.md) | Build mission 8, the last truth mission: two candidate base marks, a fence along an old stone wall, and past it the old line's stones, the houses left outside and the patrol post's board. Includes feature acceptance criteria. |
| [The open job](specs/sawmill.md) | Build the optional side mission: the uncle's last survey at an old sawmill, the Rhinoceros Bug that ended it, and what closing it is worth. Includes feature acceptance criteria. |
| [The breach](specs/breach.md) | Build mission 9, the second story mission: the night Kauê brings down 10 m of the lower quarter's Carbolife fence, the attack on its people by the creatures that come over the bridge, three minutes to survive until the beacon is lit, and the gap's marks for the repair. Includes feature acceptance criteria. |
| [The divide](specs/divide.md) | Build mission 10, the last story mission: the outer line on the crest between the White Dovers' land and the outsiders' valley, Kauê's coming and the jam of his shield, the fight to defeat him, his last account and the end of the game. Includes feature acceptance criteria. |
| [The White Dovers' basement](specs/basement.md) | Build the hub between missions: the hatch after mission 1, the way home after later missions, the lore, the next commission with its choice of base mark, and a new game starting the campaign. |
| [Relay Valley field mission](specs/field-mission.md) | Build the world, field kit, encounters, mission flow and report. Includes feature acceptance criteria. |
| [Survey model and data contracts](specs/survey-model.md) | Implement and test the base, coverage and rover independently of the engine. |
| [Difficulty, traps and the hunch](specs/difficulty.md) | Implement the four difficulty levels, switching during play, Survival traps and their warning. |
| [Encounter tuning](specs/encounter-tuning.md) | Look up player, tool and creature starting values by level. |
| [World layout](specs/world-layout.md) | Place landmarks, paths, cover regions, patrols and trap sites in the AI-agent-generated fictional landscape. |
| [Controls and HUD](specs/controls-and-hud.md) | Bind input, arbitrate survey and weapon actions, and show states and messages. |
| [World and story](specs/world-and-story.md) | Write the setting, the mystery and its clues, the briefing and the debrief, keeping real practice and fiction apart. |
| [The bestiary](specs/bestiary.md) | Build the eleven kinds of risen insects, how many each mission has and the bullets to find; the Rhinoceros Bug's side mission |
| [Soundtrack](specs/soundtrack.md) | Compose original dark, industrial metal with electronics, synthesised without samples; all nine pieces are in the game, three of them in two versions. |
| [Localization](specs/localization.md) | Ship every string in English and Brazilian Portuguese, including gendered forms, number formats and fonts. |
| [Relay Valley fixture](specs/fixtures/relay-01.json) | Load the reference layout and exercise its known survey, trap and reduction cases. |
| [OpenMW feasibility](specs/openmw.md) | Reproduce the engine probe and decide whether the standalone adapter can support the slice. |
| [Asset acquisition and production](specs/asset-pipeline.md) | Acquire open assets directly, use functional substitutes for bespoke assets, and replace them independently of gameplay. |
| [Engineering conventions](specs/engineering.md) | Follow the repository layout, Lua runtime, test, CI, save and asset-ledger rules. |
| [Slice acceptance matrix](specs/acceptance.md) | See where each feature and nonfunctional check is verified, and what is left for the sign-off runs. |
| [Delivery roadmap](specs/roadmap.md) | Pick the next scoped PR, its prerequisites and the evidence required to finish it. |
| [Open questions](specs/open-questions.md) | See the owner's decisions, and any still pending with their working defaults. |
| [Glossary](specs/glossary.md) | Use one term for each concept. |

The target is one complete, original mission. OpenMW is the preferred engine. Its production adoption depends on the runtime checks in the feasibility document. Values marked *(provisional)* are working defaults to be confirmed by the milestone that first exercises them.

## Running the domain tests

The survey, mission and peril rules in `domain/` are pure Lua and run without the engine. On Ubuntu:

```sh
sudo apt-get install luajit lua-busted lua-dkjson
busted                          # from the repository root
luajit tools/gen_fixture.lua    # after editing specs/fixtures/relay-01.json
luajit tools/check_l10n.lua     # after editing content/l10n/DS/*.yaml
python3 tools/gen_valley.py     # after editing the fixture layout: regenerates the valley land
python3 tools/check_assets.py   # content/ against the asset ledger
```

To boot the engine with the probe, see [reproduce the probe](specs/openmw.md#reproduce-the-probe).

To build the playable Linux package from the pinned engine and template, run `tools/package.sh ENGINE_DIR SUITE_DIR --tar`, then start `dist/datum-stranding/play.sh` (see [M6.1](specs/openmw.md#m61-package-and-standalone-check-11-december-2026)). With `--playtest` the package can also begin a new game at any mission (`playtest.sh N`) and lists what to judge (`PLAYTEST.txt`). The target minimum is a low-end modern Linux x86_64 machine: a 4-core CPU from about 2018 on, integrated graphics of the Intel Iris Xe or AMD Radeon 680M class with current drivers, and 8 GB of RAM ([Q06](specs/open-questions.md)).

## License

- Source code and machine-read data (Lua, JSON fixtures, `.omwscripts`, tools, tests and configuration): [MIT](LICENSE).
- Documentation and original media (these specs, art, audio, models and in-game text): [CC BY 4.0](LICENSES/CC-BY-4.0.txt).
- Personal likeness assets are excluded from the default media license unless explicitly approved and separately licensed (see [asset pipeline](specs/asset-pipeline.md)).
- Third-party assets keep their own licenses, recorded per file in the asset ledger described in [engineering](specs/engineering.md#licensing).
