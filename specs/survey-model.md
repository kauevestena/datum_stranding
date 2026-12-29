# Survey model v1

## What the player learns

A reference station occupies a monument with registered coordinates. It supplies a rover with corrections. A short, clear baseline scores better than a long or obstructed one. A precise relative observation still inherits a mistake in the reference coordinates. The refuge, setup radius and correction footprint serve three different purposes. Terms follow the [glossary](glossary.md).

**Field note in the pack journal.** Each statement is labelled real practice or game fiction (N09): “Real practice: a base on a known mark anchors a survey, and every point is measured from it. Real tree canopy can block or reflect satellite signals. Galileo HAS delivers corrections for precise point positioning (PPP) over the E6-B signal or the internet. Game fiction: this pack fuses its RTK solution with an inertial unit (IMU), which tracks its tilt and motion and carries the solution through a brief loss under trees, and its downward-pointed lasers measure the antenna's exact offset over the mark, so every reading reaches the millimetre: never worse than 3 mm. The short ranges, the precision bands and the quick occupations are game rules. In this mission our local base supplies the RTK link.” The note names its sources below.

**Why a local base, in the story.** The relay networks that once carried corrections died with the rest of civilisation, while the satellites still broadcast. Satellite-only positioning converges slowly and reaches decimetres, and a Carbolife fence line needs millimetres, so a surveyor brings their own base and a kit that holds every reading within 3 mm. See [world and story](world-and-story.md#how-the-fiction-explains-the-mechanics). Educational panels label what is real and what is fiction (N09).

The short ranges, precision bands, rapid dwell, canopy assistance and the 3 mm ceiling are authored game rules. Real RTK on a short baseline reaches about a centimetre horizontally and two vertically; real rovers do carry IMUs for tilt compensation, but none holds every reading within 3 mm. The game simulates the outcome of a relative measurement without solving carrier-phase ambiguities. References for the field note: [European GNSS Service Centre, Galileo HAS](https://www.gsc-europa.eu/galileo/services/galileo-high-accuracy-service-has) and [NOAA NGS, single-base real-time guidelines](https://www.ngs.noaa.gov/PUBS_LIB/NGSRealTimeUserGuidelines.v2.1.pdf).

## Geometry and decision rules

The [reference fixture](fixtures/relay-01.json) is normative for default parameters. All offsets are local east, north, up in metres. Registered coordinates are in the same axes with a survey-grid translation. Heights are local up. An OpenMW adapter must establish axis order, handedness, scale and origin using three independent displacements, including a vertical one. The core never receives OpenMW units, rendered sunlight or camera position.

**Distances.** “3D” means Euclidean distance over east, north and up. “Horizontal” ignores up. The refuge, cover regions and the obstructed patch use horizontal distance. Install, setup, submit, target and occupation radii are 3D. All radius bounds are inclusive.

**Player position X.** X is the player actor's foot position reported by the engine, converted to ENU metres. The core treats it as the ground position of the pack. No other body point is used.

**Timers.** Setup, dwell and every other timed action accumulate unpaused simulation seconds in double precision. Each update contributes its step `dt`, clamped to `timing.maxStepSeconds` (0.25 s) so a stall cannot complete an action. An action completes on the first update where elapsed ≥ duration − `timing.completionEpsilonSeconds`. Conditions are sampled at the end of each update. When an interruption and a completion fall in the same update, the interruption wins (see [state and event ownership](field-mission.md#state-and-event-ownership)). The map, inventory, pause menu and settings pause the simulation, so timers and creatures freeze. A save stores elapsed time with no credit for time offline.

1. **Deployment.** Install only at B01 within its 3D install radius. Setup advances while the player stays within its 3D setup radius and gameplay is running. Exiting resets to zero.
2. **Control and coverage.** Let B be the physical base mark, X the player position, and b = X − B. Model baseline length d = √(bE² + bN² + bU²) in metres. Base and rover antenna heights are assumed equal, so they cancel and d is measured mark to ground. A base must be active and d ≤ rangeM. Return NO_BASE if none are active and OUT_OF_RANGE if none reach X. With overlapping active bases choose the shortest eligible baseline, breaking equal distances by ascending base ID. Keep this base for one occupation. Losing it aborts the dwell, even if another base would qualify.
3. **Occupation.** Observe targets the nearest required point within `rover.targetRadiusM` (3 m, 3D). If that point is already accepted, Observe reports ALREADY_RECORDED rather than reaching past it to a farther pending point. Stow the weapon, stand still or walk, and stand within occupyRadiusM in 3D of that point. Start a two-second dwell, longer under canopy as the campaign's [satellites are lost](twilight.md#what-it-costs). The fictional pack centers the reading on the marked monument within this small tolerance. Compute live coverage and quality at X. Sample every simulation update, including completion. Leaving tolerance, running, dodging, damage, drawing a weapon, or losing quality or coverage aborts and clears the elapsed dwell. Pressing Observe again cancels it. An accepted point remains immutable on revisit. Pause freezes the dwell. Loading discards only the in-flight occupation and prompts a retry.
4. **Precision estimate.** Let c be authored cover class 0 (open), 1 (forest with assistance) or 2 (severe obstruction). Within occupation tolerance of a point, the point's coverClass applies. Inside the P04 patch (horizontal distance ≤ its radius, boundary included) the patch class overrides it. Elsewhere the rover HUD uses the cover regions: the last listed region containing X wins and untagged terrain is open. Horizontal estimate H = 0.4 + 0.0024d + 0.48c mm. Vertical estimate V = 0.72 + 0.004d + 0.8c mm. GOOD requires H ≤ 1.0 and V ≤ 1.8. Otherwise USABLE requires H ≤ 1.6 and V ≤ 2.8. Otherwise LOW_QUALITY rejects the observation. So no accepted observation is worse than 3 mm, horizontal or vertical: the premise of the game is millimetric positioning, to spend no more scarce Carbolife than a boundary needs (the owner's decision, 19 December 2026, [Q32](open-questions.md#decided)). The model is the earlier one (H = 10 + 0.06d + 12c, V = 18 + 0.10d + 20c, GOOD 25/45, USABLE 40/70) scaled by 1/25, so every class, range and boundary falls where it did; only the millimetres change. The fixtures, their golden cases, the missions' tables and the texts took the new values in milestone P1 ([roadmap](roadmap.md#campaign-after-the-slice)), and every H and V is shown to a hundredth of a millimetre ([L06](localization.md)). Use full precision for comparisons, rounding only for display. GOOD and USABLE both count. Record the poorest H and V seen during the dwell. Both grow with d and c, so they always come from the same sample and the recorded class is that sample's class. Reject if either limit was exceeded at any sample.
5. **Coordinate reduction.** Let M be the occupied ground mark, h the pack antenna height, and R the registered base ground coordinate. Model the rover antenna A = M + (0,0,h). Reduce to the ground as G = R + (A − B) − (0,0,h). The base antenna offset is already reduced to its monument. The reported coordinate uses M, not X. The baseline and precision use X. This first slice deliberately uses a noiseless coordinate and a separate modeled precision indicator. Rounding or drawing fresh noise to improve a grade on retry would undermine the exercise.

At P01 a rover centered on the mark has d = 50 m, H = 0.52 mm and V = 0.92 mm (13 mm and 23 mm before P1). It records G = [1030, 2040, 100] m. If the registered base east coordinate changes by +2 m before a fresh mission, every reported east coordinate shifts by +2 m while the baseline and precision stay identical. This is the debrief example for reference bias. The reference-shift fixture checks it over a whole survey (`tests/reference_shift_spec.lua`). “Precision estimate” on the HUD means the model’s expected spread, not measured absolute error or a confidence interval.

Point `kind` (control or boundary) is a map symbol and report label only. It changes no rule.

Difficulty never changes these rules. Creature count, trap placement and damage values come from the [difficulty specification](difficulty.md) and stay outside the survey core.

## Data and integration contract

| Record | Required fields and invariants |
| --- | --- |
| Mission definition | Version, stable mission/frame IDs, spawn and checkpoint spawn, clearing, base, rover settings, timing, thresholds, five uniquely named points, cover regions and overrides, layout and encounter blocks as in the fixture. Validate finite triples, positive durations/radii, recognized cover classes and difficulty names, unique IDs and the trap exclusion rules. Fail on invalid input before the mission starts, naming the field. Reachability of each stance is an engine content check, run by walking a test actor to every mark in the M3 greybox. |
| Command | Mission ID, attempt epoch, unique command ID, action and optional target ID. Validate phase, position, inventory and protection at execution. Reject stale epochs after restore and ignore replayed commands. The attempt epoch increases on every checkpoint restore and every load. |
| Observation | Mission/point/base/frame IDs, ground ENU metres, antenna height, 3D baseline B→X in metres at the completion sample, H/V in mm (worst over dwell), derived class and mission time at commit. Key by mission and point. Commit observation and updated count together. |
| Runtime save v1 | Version, mission, active phase, placed bases and timers, observations, elapsed active time, retry count, attempt epoch, current difficulty and difficulty timeline, player and field-kit state, checkpoint snapshot, cleared brush IDs, current enemy state, armed trap IDs, progression flag, finalized report, protagonist choice and found clue IDs. Only codes and numbers are stored, never rendered text (L04). A manual save is accepted only while the player is protected. A normal save restores its own timeline. An unsupported version gives an actionable load error and preserves the file. |
| Report | Completion = 100 × unique accepted required points / required count. Delivery requires every required point, so Relay Valley always reports 100 %. The formula stays for later missions with optional points. Show each accepted observation, largest H and V, longest baseline and its base ID, play seconds from entry to delivery including failed excursions, incapacitations, seconds at each difficulty, the lowest difficulty used, returned kit flags, clues found out of the total, and the fence line: the summed horizontal length between consecutive boundary points in ID order, from their reduced coordinates, with the worst horizontal precision among them. Add the planning comparison: for each accepted point, the baseline from `planningAlternative` to the occupied mark and the H, V and class it would give with the point's cover class, plus the alternative's longest baseline and GOOD count beside the run's own. Freeze the report data on delivery and render it in the current language. |

The pack's status page, available at any time, shows accepted points, pending IDs and the worst values so far. With no observations it shows “no observations”.

### Observation reasons

Observe surfaces exactly one reason, the first that applies in this order. Message text is in [controls and HUD](controls-and-hud.md#reason-messages).

| Code | Condition |
| --- | --- |
| INCAPACITATED | The player is incapacitated. |
| WRONG_PHASE | The mission is not in Survey or Return. On the approach and during commissioning the rover alone cannot log a point. A mission whose only base is permanent starts in Survey. |
| NO_TARGET | No required point within the target radius. |
| ALREADY_RECORDED | The targeted point is already accepted. |
| HANDS_BUSY | A weapon is drawn. |
| RUNNING | The player is running or dodging. |
| OUTSIDE_TOLERANCE | The targeted point is within the target radius but farther than occupyRadiusM. |
| NO_BASE | No base is active. |
| OUT_OF_RANGE | No active base reaches X. |
| LOW_QUALITY | The estimate exceeds the usable limits. |

The bottom-right RTK panel updates automatically in live survey phases, including before activation, and shows NO_BASE, OUT_OF_RANGE or the live class. Campaign-scripted spoofing (the watchpost's planted spoofer in mission 5, and the final mission) keeps a plausible live class while offsetting the reported position, and observations are refused as SPOOFED until the anti-spoofing filter locks. Campaign-scripted jamming invalidates the live solution and displays JAMMED. Any active observation ends without a ledger entry and new observations remain unavailable while jammed. The Relay Valley fixture is unaffected by the finale event. Successful observations and interruptions emit distinct feedback. A delayed combat or input event must never add an observation to a restored attempt.

## Implementation constraints

The survey core and mission rules are one pure Lua module set that runs unchanged inside OpenMW and headless under LuaJIT 2.1. See [engineering](engineering.md) for layout and tooling.

- Use the Lua 5.1 language subset that LuaJIT and OpenMW share. Do not use `goto`, integer division, the `bit` library, `math.random` or `os.time` in rule code.
- Return codes and numbers, never player-facing text (see [localization](localization.md), L03).
- Do not require any `openmw.*` package. The engine adapter passes positions, time steps and events in as plain tables and numbers.
- Do not use globals or hidden state. Every function takes and returns plain data that serializes with `onSave`.
- Iterate ordered data with `ipairs` or numeric loops wherever order affects a result.
- The JSON fixture is the source of truth. A build step generates a Lua table from it for the engine, and a test asserts both are equal.

## Contract tests for the first domain PR

- Replay all `goldenCases` using raw metres and millimetres, within 0.001 m and 0.001 mm (0.01 mm before P1). An exact quality or range boundary passes. An epsilon above a limiting value takes the next class or fails. A purely vertical baseline counts toward range.
- Replay the 30 s setup with 30 Hz and 120 Hz steps, a pause, a radius exit at 29.9 s, a single 5 s step (clamped) and save/load. Expect the same transition, no duplicate base and no progress during pause.
- Occupy each of the five nominal marks. Expect GOOD, USABLE, USABLE, GOOD, USABLE in point order. At P04 move to the obstructed patch within tolerance. Get LOW_QUALITY, step back to the mark and succeed. One poor intermediate sample aborts even if the final sample is clear.
- Replay `reductionCases`: P01's coordinate, a +2 m reference error and a change in antenna height. Changing height consistently in the antenna observation and reduction leaves the ground result unchanged.
- Replay `twoBaseCases`. At [280,0,0] only B02 qualifies. At [150,0,0] equal distances select B01. Old ledger entries keep their original reference.
- Compute the fence line from the five accepted observations and expect `boundaryLine.expectedLengthM` (110 m). Shifting the reference by +2 m east leaves it unchanged.
- Replay `planningCases`: from A01 every point is GOOD (P02 by 0.0012 mm) with a 96.177 m longest baseline, while from B01 two are GOOD with a 192.354 m longest baseline.
- Produce each observation reason from its condition, and check the precedence order with two conditions true at once.
- Submit out of order, double-tap Observe and Submit, restore after a failed trip, and reload a finished mission. Each point, activation, report and unlock is committed at most once in the resulting timeline.
- Replay `trapSelectionCases` and the hunch timing tests in [difficulty](difficulty.md#domain-tests). They belong to the same headless suite even though they are not survey rules.
