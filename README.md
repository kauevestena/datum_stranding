# Datum Stranding

A modern, third-person survival surveying game set in a dark post-apocalyptic world. Carry a GNSS base and rover through hostile terrain, bring a reference mark back online, then leave the light to survey five points. The job ends when you bring the observations home.

## Development specification

| Read | Use it to |
| --- | --- |
| [First field mission](specs/field-mission.md) | Build the world, field kit, encounters, mission flow and report. Includes feature acceptance criteria. |
| [Survey model and data contracts](specs/survey-model.md) | Implement and test the base, coverage and rover independently of the engine. |
| [First mission fixture](specs/fixtures/relay-01.json) | Load the reference layout and exercise its known survey cases. |
| [OpenMW feasibility](specs/openmw.md) | Reproduce the engine probe and decide whether the standalone adapter can support the slice. |
| [Delivery roadmap](specs/roadmap.md) | Pick the next scoped PR, its prerequisites and the evidence required to finish it. |

The target is one complete, original mission. OpenMW is the preferred engine. Its production adoption depends on the runtime checks in the feasibility document.
