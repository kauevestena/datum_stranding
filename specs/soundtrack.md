# Soundtrack

The game's original music: dark, heavy and modal, as the owner asked (24 December 2026), in the spirit of the industrial and orchestral action scores of the early 2000s, *Prince of Persia: Warrior Within* among them. That score is a reference for mood only: no melody, riff, rhythm or recording of it, or of any other work, is used.

## The sound

After hearing the first three drafts, the owner chose to bring the music closer to that model: more metal and electronics, less Brazilian folk (24 December 2026).

- **The weight.** Four rhythm guitars tuned down to C and B, gated tight, a driven bass, a distorted kick, a gated snare, struck iron (rails, tanks and sheet from the abandoned works) and deep impacts.
- **The machine.** Sequencers under a moving filter, a growling bass of detuned saws, relays ticking, risers and iron played backwards.
- **The voices.** An overdriven lead guitar, low strings, a low choir and a wordless voice.
- **The dark.** The Phrygian dominant (D E♭ F♯ G A B♭ C) and its neighbours, a drone under everything.
- **The place, a colour only.** The maracatu's alfaias stand in for toms, and the berimbau's buzzing wire is heard in the combat.
- **The theme.** “The bearing”: a semitone's rise that opens to the major third and falls back. The title states it whole; the field remembers it in fragments.
- **Kauê's theme.** “The bearing” turned upside down: it falls where the other rises. The two are written to sound together, and do for the first time in the duel, then in his account and at the end.

The voices sing vowels only, so no text needs translating and nothing is told that the story keeps back.

## Pieces

| File | Where | State |
| --- | --- | --- |
| `crepusculo` | The title screen | **In the game**, approved by the owner on 24 December 2026 (second draft, with the first as its other version) |
| `casca` | A creature pursues the Surveyor | **In the game**, approved by the owner on 24 December 2026 (second draft, with the first as its other version) |
| `nevoa` | In the field, outside the refuge | **In the game**, approved by the owner on 24 December 2026 (second draft, with the first as its other version) |
| `refugio` | The refuge | **In the game**, approved by the owner on 24 December 2026 |
| `porao` | The White Dovers' basement | **In the game**, approved by the owner on 24 December 2026 |
| `brecha` | Mission 9, while the breach lasts | **In the game**, approved by the owner on 24 December 2026 |
| `kaue` | Mission 10, while Kauê is there | **In the game**, approved by the owner on 24 December 2026 |
| `relato` | His last account | **In the game**, approved by the owner on 24 December 2026 |
| `creditos` | The end | **In the game**, approved by the owner on 24 December 2026 |

Music is optional reinforcement like every sound ([feedback states](controls-and-hud.md#feedback-states)): it must never be the only sign of a creature, and it must not cover the hunch's hiss or the wing rattle.

## In the game

The game chooses the music (S2, [results](openmw.md#s2-the-soundtracks-cues-24-december-2026)), and no piece ships until the owner approves it. All nine are approved (24 December 2026). A moment whose file is missing is silent, and a new piece needs only its file, `content/music/datum/<piece>.ogg`, its ledger row and its cue.

`domain/music.lua` names the cue of each moment. The first that holds wins:

| Moment | Cue | Piece |
| --- | --- | --- |
| The title screen, before a game | `title` | `crepusculo` |
| The game's end | `credits` | `creditos` |
| The basement | `basement` | `porao` |
| Mission 10: the Surveyor kneels by Kauê | `account` | `relato` |
| Kauê has fallen, until they kneel | silence | |
| Kauê is there | `kaue` | `kaue` |
| The jam, until he comes: the music goes with the satellites | silence | |
| Mission 9: the breach, while it lasts | `breach` | `brecha` |
| A creature pursues or attacks, and 6 s after the last gives up | `pursuit` | `casca` |
| In the refuge | `refuge` | `refugio` |
| Anywhere else in the field | `field` | `nevoa` |

- **It tells nothing early.** Only a creature that has seen the Surveyor changes the music, not one that searches or listens, and the spoof changes nothing.
- **Changes.** The piece before fades over 2 s, or 0.5 s into a pursuit or Kauê's coming. A restored checkpoint ends the pursuit's music at once. Between the field and the refuge the music follows only after 3 s on the other side, so walking along the edge does not keep changing it.
- **Repeats.** The field's and the refuge's pieces rest 45 s before they start again and the basement's 20 s; the others start again at once.
- **Two versions.** The title, the field and the pursuit keep their first drafts, with more of the north-east in them (the viola caipira, the rabeca, the pífano), as `<piece>_first`. The owner asked for them to play after the main ones, for the player to notice the differences. Each cue starts with its main version. Once that has been heard for 20 s, or to its end, the cue's next play takes the other, and so on in turn; a play cut short does not count. A load starts again from the main versions.
- **Volume.** The engine's Audio options have the music's own slider. These times are prototype values, to be tuned by ear.

## Production

`tools/music_first/` keeps the generator of the three first versions as it was, with its instruments. `tools/gen_music.py` holds each other piece as data and `tools/synth.py` its instruments, synthesised from nothing: no samples, no recordings, no generated audio from elsewhere, so the music is the project's own under CC-BY-4.0 like its other media. It needs numpy, and ffmpeg for the Ogg Vorbis files. The levels are set by measurement, each instrument brought to its loudness, and each piece to -16 LUFS (about -20 for the quiet ones, -14.5 for combat and the breach). Measurements do not tell whether music is good: the owner's ears accept or refuse each piece.

The warnings stay audible: at the engine's default volumes the hunch's hiss and the wing rattle hold at least 7 dB over `casca`'s loudest tenth in their own band (4 to 8 kHz), `brecha`'s and `kaue`'s, and 20 dB over the quiet pieces'. A new piece is measured the same way.
