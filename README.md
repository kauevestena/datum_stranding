# DS: Twilight of Surveying

A modern, third-person survival surveying game set in a dark post-apocalyptic world. Carry a GNSS base and rover through hostile terrain, bring a reference mark back online, then leave the light to survey five points. The job ends when you bring the observations home. Choose how dangerous the valley is, from a creature-free teaching run to Survival, where clever creatures set traps.

## Development specification

| Read | Use it to |
| --- | --- |
| [First field mission](specs/field-mission.md) | Build the world, field kit, encounters, mission flow and report. Includes feature acceptance criteria. |
| [Survey model and data contracts](specs/survey-model.md) | Implement and test the base, coverage and rover independently of the engine. |
| [Difficulty, traps and the hunch](specs/difficulty.md) | Implement the four difficulty levels, switching during play, Survival traps and their warning. |
| [Encounter tuning](specs/encounter-tuning.md) | Look up player, tool and creature starting values by level. |
| [World layout](specs/world-layout.md) | Place landmarks, paths, cover regions, patrols and trap sites in the greybox. |
| [Controls and HUD](specs/controls-and-hud.md) | Bind input, arbitrate survey and weapon actions, and show states and messages. |
| [First mission fixture](specs/fixtures/relay-01.json) | Load the reference layout and exercise its known survey, trap and reduction cases. |
| [OpenMW feasibility](specs/openmw.md) | Reproduce the engine probe and decide whether the standalone adapter can support the slice. |
| [Engineering conventions](specs/engineering.md) | Follow the repository layout, Lua runtime, test, CI, save and asset-ledger rules. |
| [Delivery roadmap](specs/roadmap.md) | Pick the next scoped PR, its prerequisites and the evidence required to finish it. |
| [Open questions](specs/open-questions.md) | See owner decisions still pending and their working defaults. |
| [Glossary](specs/glossary.md) | Use one term for each concept. |

The target is one complete, original mission. OpenMW is the preferred engine. Its production adoption depends on the runtime checks in the feasibility document. Values marked *(provisional)* are working defaults to be confirmed by the milestone that first exercises them.

## License

- Source code and machine-read data (Lua, JSON fixtures, `.omwscripts`, tools, tests and configuration): [MIT](LICENSE).
- Documentation and original media (these specs, art, audio, models and in-game text): [CC BY 4.0](LICENSES/CC-BY-4.0.txt).
- Third-party assets keep their own licenses, recorded per file in the asset ledger described in [engineering](specs/engineering.md#licensing).
