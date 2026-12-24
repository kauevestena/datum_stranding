# Soundtrack

The game's original music: dark, heavy and modal, as the owner asked (24 December 2026), in the spirit of the industrial and orchestral action scores of the early 2000s, *Prince of Persia: Warrior Within* among them. That score is a reference for mood only: no melody, riff, rhythm or recording of it, or of any other work, is used.

## The sound

- **The weight.** Down-tuned guitars, one take on each side, a driven bass, a kick and a snare, struck iron (rails, tanks and sheet from the abandoned works) and deep impacts.
- **The place.** Where that style reaches for the Middle East, this one reaches for the Brazilian north-east: the zabumba and the maracatu's alfaias, the berimbau, the viola caipira, the rabeca, the pífano, and a wordless voice after the *aboio*, the cattle herder's call.
- **The dark.** The Phrygian dominant (D E♭ F♯ G A B♭ C) and its neighbours, a drone under everything, low strings and a low choir.
- **The theme.** “The bearing”: a semitone's rise that opens to the major third and falls back. The title states it whole; the field remembers it in fragments.

The voices sing vowels only, so no text needs translating and nothing is told that the story keeps back.

## Pieces

| File | Where | State |
| --- | --- | --- |
| `crepusculo` | The title screen | Draft, for the owner to hear |
| `casca` | A creature pursues the Surveyor | Draft, for the owner to hear |
| `nevoa` | In the field, outside the refuge | Draft, for the owner to hear |
| To write | The basement; the refuge; the breach; Kauê; his last account and the credits | Once the drafts are approved |

Nothing plays in the game yet. When it does, music is optional reinforcement like every sound ([feedback states](controls-and-hud.md#feedback-states)): it must never be the only sign of a creature, and it must not cover the hunch's hiss or the wing rattle.

## Production

`tools/gen_music.py` holds each piece as data and `tools/synth.py` its instruments, synthesised from nothing: no samples, no recordings, no generated audio from elsewhere, so the music is the project's own under CC-BY-4.0 like its other media. It needs numpy, and ffmpeg for the Ogg Vorbis files. The levels are set by measurement, each instrument brought to its loudness, and each piece to -16 LUFS (-20 for the field). Measurements do not tell whether music is good: the owner's ears accept or refuse each piece.
