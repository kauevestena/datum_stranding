# Controls and HUD

Default bindings, input arbitration, the feedback states and message text in both languages. Everything here is *(provisional)* until the M2–M4 playtests. Bindings can be remapped, and the pause menu always shows the current ones (N04). English is the source text. pt-BR follows [localization](localization.md), and `{…}` marks runtime placeholders.

## Default bindings (keyboard and mouse)

| Action (en / pt-BR) | Key | Notes |
| --- | --- | --- |
| Move / Mover | W A S D | Walk by default. |
| Run / Correr | Hold Left Shift | Aborts a dwell. |
| Crouch / Agachar | Hold Left Ctrl | Lower, slower and quieter ([crouching](encounter-tuning.md#crouching-and-hiding-places)). The engine's own “sneak”, with its own setting to press once instead of holding. A dwell goes on crouched. |
| Dodge / Esquivar | Space | Jump is disabled. Aborts a dwell. |
| Look / Olhar | Mouse | Third person only, over the shoulder by default: the game holds the camera behind the surveyor from the first frame of a new game or a load, and there is no first-person view (the engine's view switch is off; Tab is the pack status). The crosshair shows in the over-the-shoulder view for the pistol. Options › Camera can centre the view behind the surveyor instead; the game keeps that choice. |
| Survey action / Ação de levantamento | E | Install, Observe, cancel Observe or Submit, depending on context (see below). Near a spotted trap it starts or cancels Disarm. Elsewhere it performs the native activation, including reading a clue. |
| Use weapon / Usar arma | Left mouse | Facão strike or pistol shot when a weapon is drawn. Does nothing when stowed. A pistol hit on a spotted trap disarms it. |
| Draw facão / Sacar facão | 1 | Drawing a weapon aborts a dwell. |
| Draw pistol / Sacar pistola | 2 | |
| Stow / Guardar | X | Toggles the last weapon. |
| Pack status / Painel da mochila | Tab | The base and its state, the baseline to it, whether corrections reach the player, accepted points with their class and precision, pending IDs and the worst values. Pauses. Tab or Esc closes it. |
| Journal / Diário | J | The briefing, the field note, the clues found and, in [groups that fold](#the-journals-list), what is known, the theory read and what the Surveyor saw. Pauses. |
| Map / Mapa | M or right mouse | The valley's relief with the refuge, the coverage boundary, B01, the marks with their status, the repeater and the player, and the objectives with their status. Pauses. M or Esc closes it; Tab and M switch between the map and the pack status. |
| Pause, settings / Pausa, configurações | Esc | Pauses. Includes language, difficulty, bindings and save. |
| Quick save / Salvamento rápido | F5 | Accepted only while protected. |

**Where they come from.** The engine's own defaults are the other way round: it activates with Space and jumps with E. A fresh profile therefore starts from the game's own binding file, `tools/input_v3.xml` (the engine's defaults with those two exchanged), which `play.sh` copies in once and the player can then change. The weapon keys are the game's (`scripts/datum/weapons.lua`), since the engine's quick keys need its inventory window, which never opens here. [Results](openmw.md#k1-the-documented-keys-24-december-2026).

The slice has no rest. The engine's rest key (T) and its rest window do nothing: the window closes as it opens, so no time passes and nothing is saved. The right mouse button opens the engine's interface mode, which shows the map alone: the engine's own inventory and spell windows never open (the pack status lists what the surveyor carries).

## Input arbitration

**Survey context.** The player is in survey context when within the target radius (3 m) of B01 or of a required point. In survey context, E always means the survey action for that site and never a native activation or weapon action:
- **Install:** carrying the base, at B01, in the Approach phase.
- **Observe or cancel:** at a point.
- **Submit:** at B01 in Survey or Return.

An invalid action shows its reason instead of doing something else. Clues are always placed outside survey context. In OpenMW (M2.1) E also reaches the engine's own activation, which a script cannot cancel. Survey sites hold nothing activatable, so in survey context it does nothing.

**Trap context.** Within 2.0 m of a spotted, armed trap, E starts or cancels Disarm. Trap sites are at least 6 m from every mark and at least 4 m from every clue, so trap context never overlaps survey context or a clue. Disarm has its own reasons, listed below, because the survey reason texts say “to observe”.

**Weapons.** Left mouse acts only with a weapon drawn, and never in the same update as a survey action. One press produces at most one action. Holding the button or a repeated event does not spend a second round.

**Returning from menus.** Closing the map, pack status, journal or pause menu consumes the closing key press. No survey or weapon action fires from the press that closed it (F11).

## Feedback states

Each state has distinct text and a distinct symbol shape, so it reads without color or sound. Sounds and animation are optional reinforcement. pt-BR labels avoid gendered adjectives about the player.

| State | Symbol | Text (en) | Text (pt-BR) | Optional cue |
| --- | --- | --- | --- | --- |
| Protected | Shield outline | PROTECTED | NO REFÚGIO | Birdsong swells |
| Exposed | Broken shield | EXPOSED | SEM PROTEÇÃO | Wind rises |
| Initializing | Hourglass | INITIALIZING {t} / 30 s | INICIALIZANDO {t} / 30 s | Slow tick |
| Observing | Bar only, with the point | OBSERVING {point} {t} / {total} s | OBSERVANDO {point} {t} / {total} s | Soft hum |
| No corrections | Hollow circle | NO CORRECTIONS | SEM CORREÇÕES | Low tone |
| Corrected | Filled diamond | FIX · H {h} mm V {v} mm | FIXA · H {h} mm V {v} mm | Soft chime |
| Marginal | Hollow diamond | USABLE · H {h} mm V {v} mm | UTILIZÁVEL · H {h} mm V {v} mm | Two-note chime |
| Out of range | Small ring with an arrow leaving it | OUT OF RANGE | FORA DO ALCANCE | Low tone |
| Obstructed | Hollow diamond struck through | OBSTRUCTED · NO FIX | OBSTRUÍDO · SEM FIXA | Low tone |
| RTK jammed | Lightning bolt | RTK JAMMED | RTK SOB INTERFERÊNCIA | Static |
| Rejected | Cross | REJECTED · {reason} | REJEITADA · {reason} | Buzz |
| Accepted | Check mark | {point} ACCEPTED | {point} ACEITO | Confirm chord |
| Clue found | Open book | CLUE {id} ADDED TO JOURNAL | PISTA {id} NO DIÁRIO | Page turn |
| Disarming | Open loop | DISARMING {t} / 5 s | DESARMANDO {t} / 5 s | Fibres creaking |
| Snared | Closed loop | SNARED | PRESO NA ARMADILHA | Snap and a grunt |
| Trap disarmed | Cut loop | SNARE DISARMED | ARMADILHA DESARMADA | Snap |
| In a fly's smell | Three rising waves, under the health bar | FOUL SMELL | MAU CHEIRO | The fly's buzz |
| Hunch | Edge arc with 1–3 chevrons | none | none | Directional hiss |

## Reason messages

One line, at most 48 characters in English and 60 in pt-BR, shown for 3 s or until the next action. The keys and every other string are in `content/l10n/DS/en.yaml` and `pt_BR.yaml`, which are the normative copies. Each checkpoint has its own restore message because pt-BR needs the contraction “à”, which a `{checkpoint}` placeholder can't supply. Interruption causes (`{cause}`) are short labels under `hud.cause.*`.

| Code | English | pt-BR |
| --- | --- | --- |
| INCAPACITATED | You are down. | Você caiu. |
| WRONG_PHASE | The base is not online yet. | A base ainda não está em operação. |
| NO_TARGET | No survey mark within reach. | Nenhum marco ao alcance. |
| ALREADY_RECORDED | {point} is already recorded. | {point} já foi registrado. |
| HANDS_BUSY | Stow your weapon to observe. | Guarde a arma para observar. |
| RUNNING | Stand still or walk to observe. | Pare ou caminhe para observar. |
| OUTSIDE_TOLERANCE | Step onto {point}'s mark. | Posicione-se sobre o marco {point}. |
| NO_BASE | No active base. | Nenhuma base ativa. |
| OUT_OF_RANGE | Out of range of {base}. Move closer. | Fora do alcance de {base}. Aproxime-se. |
| LOW_QUALITY | Obstructed. Change your stance. | Obstruído. Mude de posição. |
| Dwell interrupted | Observation interrupted: {cause}. Retry. | Observação interrompida: {cause}. Tente de novo. |
| Dwell cancelled | Observation of {point} cancelled. | Observação de {point} cancelada. |
| Return objective | All points recorded. Submit at {base}. | Todos os pontos registrados. Entregue no {base}. |
| Install, wrong place | Install only at the benchmark. | Instale apenas no marco de referência. |
| Setup reset | Left the setup radius. Setup reset. | Saiu do raio de inicialização. Contagem reiniciada. |
| Submit, missing points | Missing: {ids}. | Faltam: {ids}. |
| Submit, wrong place | Submit at the benchmark. | Entregue no marco de referência. |
| Save refused | You can only save inside the refuge. | Só é possível salvar dentro do refúgio. |
| Checkpoint restored, entry | Back at the road. Observations lost: {n}. | De volta à estrada. Observações perdidas: {n}. |
| Checkpoint restored, clearing | Back in the clearing. Observations lost: {n}. | De volta à clareira. Observações perdidas: {n}. |
| Disarm, weapon drawn | Stow your weapon to disarm. | Guarde a arma para desarmar. |
| Disarm, running | Stand still or walk to disarm. | Pare ou caminhe para desarmar. |
| Disarm interrupted | Disarm interrupted: {cause}. Retry. | Desarme interrompido: {cause}. Tente de novo. |
| Unsupported save | This save is from an unsupported version ({v}). | Este jogo salvo é de uma versão não suportada ({v}). |

## RTK solution panel

The RTK solution panel is a required part of the bottom-right HUD throughout every surveying gameplay phase. The panel is visible while walking between points and when an RTK solution is unavailable. Hide it during non-survey scenes, including the closing cinematic. Restore it on return to surveying gameplay.

The panel updates automatically from the current GNSS solution state. Show correction status, active base and baseline when available, and live H/V precision for a valid solution. Timed point logging keeps the survey action defined above. The silent watchpost (mission 5) teaches the spoof first, with a spoofer planted on its fence line and a solution check that names its steps ([the watchpost](watchpost.md#the-planted-spoofer)). The final mission opens in survey context. Kauê's shield first spoofs the solution, then jams it ([the divide](divide.md#kauê-and-the-duel)). No other mission spoofs. While spoofed, the panel deliberately keeps a valid class and live H/V, as a deceived receiver does, but the position behind it is false: the map's position marker slides away and the base line's length changes while the Surveyor stands still. Those are the cues the player learns to read; standing still then opens the solution check, a window of its own over the paused game, where Space locks the anti-spoofing filter. When the jam begins, the base line counts the satellites tracked down to none (“Satellites: {n}” / “Satélites: {n}”, then “No satellites” / “Nenhum satélite”), and the encounter script sets the RTK solution to `JAMMED`. Use “RTK JAMMED” in English and “RTK SOB INTERFERÊNCIA” in pt-BR, with a distinct symbol. Clear live H/V when the fix is lost and reject observations for the duration of the interruption. Keep the loss visible during the opening survey beat before the encounter moves out of survey context.

The panel has three lines: the title (RTK), the solution state with its symbol, and the base line. The base line reads “Base B01 · 12.3 m” with a valid or obstructed solution, “No active base” before activation, and “B01 is beyond 250 m” out of range. Live H/V shows only with a valid solution (fixed or usable). While jammed, the base line shows only the satellite count falling to none, then “No satellites”, and the bars go out with it. The number and the bars say the same, so neither depends on colour.

**The satellites (C6.10).** The title's row always shows 16 bars, one for each satellite of mission 1's sky: lit while tracked, grey once lost for good ([satellites' twilight](twilight.md)) or drowned by the jam. A reading's total is 2 s in the open and up to 4 s under trees, with one decimal where it has one.

The map puts the player where the pack says they are: at the false position while spoofed, and once jammed at the IMU's own estimate, labelled “You (IMU, no fix)” / “Você (IMU, sem fixa)” in grey. After the filter locks at the watchpost, it marks where the counterfeit comes from.

## HUD layout at 1280×720

Regions do not overlap in either language. Text is at least 18 px high.

| Region | Content |
| --- | --- |
| Top left | Protection state. Health bar with its number (a project texture: the template's bar textures are missing). |
| Top center | Reason or event message line. |
| Top right | Pending point IDs. |
| Bottom right | RTK solution panel during surveying. |
| Bottom center | Progress bar with seconds, only during setup, a dwell or a disarm. |
| Bottom left | Drawn weapon and rounds left, or “stowed” / “guardada”. |
| Screen edge | The hunch arc. It never covers the other regions. |

## The journal's list

The journal lists its pages on the left and shows the selected one on the right. By mission 10 there are about 30 pages. The list used to shrink until all of them fitted, down to letters about 13 px high, below the 18 px that this document asks for. Since [Q54](open-questions.md#decided) it folds instead, and its letters never change size.

- **Always in view:** the briefing, the field note, in the basement the commission, the clues found, and the headings of the groups.
- **Groups.** *What we know*, *Theory* and *What I saw* are headings. Each shows a plus or a minus sign and how many pages it holds. A click on a heading opens its group and folds the one that was open; a click on the open one folds it. One group at most is open.
- **The page on the right stays** when its group is folded, and the heading then takes the colour of the selected page, so it is clear where that page is.
- **Opening at a page** (a clue or a stone read with E, a new entry in the basement, a theory panel just read) opens its group and shows its row. Otherwise J finds the list as it was left.
- **A new mission** starts with the groups folded, unless there is only one: a lone group starts open, so that mission 1's sample report is seen without a click.
- **A group too long for the window** scrolls in place with the mouse wheel, and a thin bar beside it shows where. A click on the bar, above or below its grip, moves one windowful, for a mouse without a wheel. The headings and the other rows stay where they are.

Every row is 30 px high with letters of 20 px. The journal's rules are in `domain/journal.lua`, and `scripts/datum/journal.lua` draws them.

## Accessibility checks

- Complete setup and diagnose an out-of-range and an obstructed reading with sound muted and colors removed.
- In Survival, avoid a trap from the hunch alone with sound muted and in monochrome. Then find the spotted snare and disarm it the same way.
- Every binding shown in the pause menu matches the active binding after remapping.
- Repeat the layout check in pt-BR.
- Verify the RTK panel stays bottom right during live surveying, remains visible through a simulated jam, clears stale H/V, and hides in non-survey scenes. Verify visibility is restored when surveying resumes.
