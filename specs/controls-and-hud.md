# Controls and HUD

Default bindings, input arbitration, the feedback states and message text. Everything here is *(provisional)* until the M2–M4 playtests. Bindings are remappable and the current bindings are always shown in the pause menu (N04).

## Default bindings (keyboard and mouse)

| Action | Key | Notes |
| --- | --- | --- |
| Move | W A S D | Walk by default. |
| Run | Hold Left Shift | Aborts a dwell. |
| Dodge | Space | Jump is disabled. Aborts a dwell. |
| Look / camera | Mouse | Third person only. |
| Survey action | E | Install, Observe, cancel Observe or Submit, by context (see below). Outside survey context it performs the native activation. |
| Use weapon | Left mouse | Facão strike or pistol shot when a weapon is drawn. Does nothing when stowed. |
| Draw facão | 1 | Drawing a weapon aborts a dwell. |
| Draw pistol | 2 | |
| Stow | X | Toggles the last weapon. |
| Pack status | Tab | Accepted points, pending IDs, worst values, active base. Pauses. |
| Map | M | Pauses. |
| Pause / settings | Esc | Pauses. Includes difficulty, bindings and save. |
| Quick save | F5 | Accepted only while protected. |

## Input arbitration

**Survey context.** The player is in survey context when within the target radius (3 m) of B01 or of a required point. In survey context E always means the survey action for that site and never a native activation or weapon action. The action is Install (carrying the base, at B01, Approach phase), Observe or cancel (at a point) or Submit (at B01 in Survey or Return). An invalid action shows its reason instead of doing something else.

**Weapons.** Left mouse acts only with a weapon drawn, and never in the same update as a survey action. One press produces at most one action. Holding the button or a repeated event does not spend a second round.

**Returning from menus.** Closing the map, pack status or pause menu consumes the closing key press. No survey or weapon action fires from the press that closed it (F11).

## Feedback states

Each state has distinct text and a distinct symbol shape, so it reads without color or sound. Sounds and animation are optional reinforcement.

| State | Symbol | Text | Optional cue |
| --- | --- | --- | --- |
| Protected | Shield outline | PROTECTED | Birdsong swells |
| Exposed | Broken shield | EXPOSED | Wind rises |
| Initializing | Hourglass | INITIALIZING 12 / 30 s | Slow tick |
| No corrections | Hollow circle | NO CORRECTIONS (no base or out of range) | Low tone |
| Corrected | Filled diamond | FIX · H 13 mm V 23 mm | Soft chime |
| Marginal | Hollow diamond | USABLE · H 31 mm V 53 mm | Two-note chime |
| Rejected | Cross | REJECTED · reason | Buzz |
| Accepted | Check mark | P03 ACCEPTED | Confirm chord |
| Hunch | Edge arc with 1–3 chevrons | none | Directional hiss |

## Reason messages

One line, at most 48 characters, shown for 3 s or until the next action.

| Code | Message |
| --- | --- |
| INCAPACITATED | You are down. |
| WRONG_PHASE | The base is not online yet. |
| NO_TARGET | No survey mark within reach. |
| ALREADY_RECORDED | {point} is already recorded. |
| HANDS_BUSY | Stow your weapon to observe. |
| RUNNING | Stand still or walk to observe. |
| OUTSIDE_TOLERANCE | Step onto {point}'s mark. |
| NO_BASE | No active base. |
| OUT_OF_RANGE | Out of range of {base}. Move closer. |
| LOW_QUALITY | Obstructed. Change your stance. |
| Dwell interrupted | Observation interrupted: {cause}. Retry. |
| Install, wrong place | Install only at the benchmark. |
| Setup reset | Left the setup radius. Setup reset. |
| Submit, missing points | Missing: {ids}. |
| Submit, wrong place | Submit at the benchmark. |
| Save refused | You can only save inside the refuge. |
| Checkpoint restored | Back at {checkpoint}. Lost {n} observations. |
| Unsupported save | This save is from an unsupported version ({v}). |

## HUD layout at 1280×720

Regions do not overlap. Text is at least 18 px high.

| Region | Content |
| --- | --- |
| Top left | Protection state. Health bar with its number (a project texture: the template's bar textures are missing). |
| Top center | Reason or event message line. |
| Top right | Correction state, active base, baseline length and live H/V. Pending point IDs beneath. |
| Bottom center | Progress bar with seconds, only during setup or a dwell. |
| Bottom left | Drawn weapon and rounds left, or “stowed”. |
| Screen edge | The hunch arc. It never covers the other regions. |

## Accessibility checks

- Complete setup and diagnose an out-of-range and an obstructed reading with sound muted and colors removed.
- In Survival, avoid a trap from the hunch alone with sound muted and in monochrome.
- Every binding shown in the pause menu matches the active binding after remapping.
