# Survey model v1

## What the player learns

A reference station occupies a monument with registered coordinates. It supplies a rover with corrections. A short, clear baseline scores better than a long or obstructed one. A precise relative observation still inherits a mistake in the reference coordinates. The clearing, installation circle and correction footprint serve three different purposes.

**Field note shown on the backpack.** “Your base anchors this survey. This fictional pack levels its antenna and can maintain a corrected solution under trees. Real canopy can block or reflect satellite signals. Galileo HAS delivers corrections for precise point positioning (PPP) over E6-B or the internet. Our local base supplies the RTK link in this mission.”

The short ranges, precision bands, rapid dwell and canopy assistance are authored game rules. The game simulates the outcome of a relative measurement without solving carrier-phase ambiguities. References for the field note: [European GNSS Service Centre, Galileo HAS](https://www.gsc-europa.eu/galileo/services/galileo-high-accuracy-service-has) and [NOAA NGS, single-base real-time guidelines](https://www.ngs.noaa.gov/PUBS_LIB/NGSRealTimeUserGuidelines.v2.1.pdf).

## Geometry and decision rules

The [reference fixture](fixtures/relay-01.json) is normative for default parameters. All offsets are local east, north, up in metres. Registered coordinates are in the same axes with a survey-grid translation. Heights are local up. An OpenMW adapter must establish axis order, handedness, scale and origin using three independent displacements, including a vertical one. The core never receives OpenMW units, rendered sunlight or camera position.

1. **Deployment.** Install only at B01 within its 3D install radius. Setup advances while the player stays within its 3D setup radius and gameplay is running. Use unpaused play seconds at normal simulation speed, independent of frame rate and in-world calendar. Exiting resets to zero. Treat all radius bounds as inclusive. A save resumes the stored elapsed time, with no credit for time offline.
2. **Control and coverage.** Let B be the physical base mark, X the pack’s ground position, and b = X − B. Model baseline length d = √(bE² + bN² + bU²) in metres. Use matched effective antenna heights for the link-distance approximation. A base must be active and d ≤ rangeM. Return NO_BASE if none are active and OUT_OF_RANGE if none reach X. With overlapping active bases choose the shortest eligible baseline, breaking equal distances by ascending base ID. Keep this base for one occupation. Losing it aborts the dwell.
3. **Occupation.** Stow the weapon and stand within occupyRadiusM in 3D of a required point. Start a two-second dwell. The fictional pack centers the reading on the marked monument within this small tolerance. Compute live coverage and quality at X. Sample every simulation update, including completion. Leaving tolerance, running, damage, defensive action, or losing quality/coverage aborts and clears elapsed dwell. An accepted point remains immutable on revisit. Pause freezes the dwell. Loading discards only the in-flight occupation and prompts a retry.
4. **Precision estimate.** Let c be authored cover class 0 (open), 1 (forest with assistance) or 2 (severe obstruction). Inside the P04 patch, its class overrides the point default, including its horizontal boundary within occupation tolerance. For the rover HUD outside a point use the terrain cover tag, defaulting to open in untagged terrain. Horizontal estimate H = 10 + 0.06d + 12c mm. Vertical estimate V = 18 + 0.10d + 20c mm. GOOD requires H ≤ 25 and V ≤ 45. Otherwise USABLE requires H ≤ 40 and V ≤ 70. Otherwise LOW_QUALITY rejects the observation. Use full precision for comparisons, rounding only for display. GOOD and USABLE both count. Display the poorer estimate from the dwell for each component. Reject if either limit was exceeded at any sample.
5. **Coordinate reduction.** Let M be the occupied ground mark, h the pack antenna height, and R the registered base ground coordinate. Model the rover antenna A = M + (0,0,h). Reduce to the ground as G = R + (A − B) − (0,0,h). The base antenna offset is already reduced to its monument. This first slice deliberately uses a noiseless coordinate and a separate modeled precision indicator. Rounding or drawing fresh noise to improve a grade on retry would undermine the exercise.

At P01 a rover centered on the mark has d = 50 m, H = 13 mm and V = 23 mm. It records G = [1030, 2040, 100] m. If the registered base east coordinate changes by +2 m before a fresh mission, every reported east coordinate shifts by +2 m while the baseline and precision stay identical. This is the debrief example for reference bias. “Precision estimate” on the HUD means the model’s expected spread, not measured absolute error or a confidence interval.

## Data and integration contract

| Record | Required fields and invariants |
| --- | --- |
| Mission definition | Version, stable mission/frame IDs, spawn, clearing, base, rover settings, thresholds, five uniquely named points and any cover overrides as in the fixture. Validate finite triples, positive durations/radii, recognized cover classes and an accepted, reachable stance per point. Fail on invalid input before the mission starts, naming the field. |
| Command | Mission ID, attempt epoch, unique command ID, action and optional target ID. Validate phase, position, inventory and protection at execution. Reject stale epochs after restore and ignore replayed commands. |
| Observation | Mission/point/base/frame IDs, ground ENU metres, antenna height, 3D baseline metres at completion, H/V in mm (worst over dwell), derived class and mission time at commit. Key by mission and point. Commit observation and updated count together. |
| Runtime save v1 | Version, mission, active phase, placed bases and timers, observations, elapsed active time, retry count, player and field-kit state, checkpoint snapshot, cleared brush IDs, current enemy state, progression flag and finalized report. A normal save restores its own timeline. An unsupported version gives an actionable load error and preserves the file. |
| Report | Completion = 100 × unique accepted required points / required count. Show each accepted observation, largest H and V, longest baseline, play seconds from entry to delivery including failed excursions, incapacitations and returned kit flags. With no observations use “no observations” for quality statistics. Freeze the report on delivery. |

For observation input, surface one reason in this order: incapacitated, wrong phase, no valid target, already recorded, hands busy, outside occupation tolerance, no base, out of range, low quality. A passive coverage HUD works in every live phase, including before activation. Successful observations and interruptions emit distinct feedback. A delayed combat or input event must never add an observation to a restored attempt.

## Contract tests for the first domain PR

- Replay all golden cases in the fixture using raw metres and millimetres. An exact quality or range boundary passes. An epsilon above a limiting value takes the next class or fails. A purely vertical baseline counts toward range.
- Replay the 30 s setup with 30 Hz and 120 Hz steps, a pause, a radius exit at 29.9 s and save/load. Expect the same transition, no duplicate base and no progress during pause.
- Occupy each of the five nominal marks. Expect GOOD, USABLE, USABLE, GOOD, USABLE in point order. At P04 move to the obstructed patch within tolerance. Get LOW_QUALITY, step back to the mark and succeed. One poor intermediate sample aborts even if the final sample is clear.
- Check P01’s coordinate example, a +2 m reference error and a change in antenna height. Changing height consistently in the antenna observation and reduction leaves the ground result unchanged.
- Add a second permanent base at [300,0,0] with the same range, registered consistently. At [280,0,0] only that base qualifies. At [150,0,0] equal distances select B01 when both are active and the second is B02. Old ledger entries keep their original reference.
- Submit out of order, double-tap Observe and Submit, restore after a failed trip, and reload a finished mission. Each point, activation, report and unlock is committed at most once in the resulting timeline.
