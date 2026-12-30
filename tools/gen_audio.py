"""Generated sound cues (M4b.3, C2.4, C6.8, C6.9, C7.3). Called by tools/gen_valley.py.

C2.4: the crooked-winged mutant's wing rattle (specs/quarry.md#crooked-winged-mutants),
mono, played on the creature in 3D through its sound record (RATTLE_RECORD),
whose range carries it farther than the creatures see.

The hunch's directional hiss (specs/controls-and-hud.md#feedback-states): a
short breath of noise, pre-panned in HUNCH_DIRECTIONS directions, because a
player script's sounds play without position (openmw.ambient). Direction k
is k * 360 / HUNCH_DIRECTIONS degrees clockwise from straight ahead: an
equal-power pan by the sine of that angle, and darker (low-passed) from
behind, so ahead and behind differ too. The player script picks the file for
the trap's bearing (domain/hud.lua H.hunchSound).

Deterministic: its own linear congruential noise, no seed from the clock, so
tools/gen_valley.py --check compares the bytes.
"""
import math
import struct

RATE = 16000
SECONDS = 0.35
HUNCH_DIRECTIONS = 8


def sound_path(name):
    return f"sound/datum/{name}.wav"


def wav_stereo(left, right):
    frames = b"".join(struct.pack("<hh", l, r) for l, r in zip(left, right))
    fmt = struct.pack("<HHIIHH", 1, 2, RATE, RATE * 4, 4, 16)
    return (b"RIFF" + struct.pack("<I", 36 + len(frames)) + b"WAVE" + b"fmt " + struct.pack("<I", 16) + fmt
            + b"data" + struct.pack("<I", len(frames)) + frames)


def noise(n, seed=1907):
    x, out = seed, []
    for _ in range(n):
        x = (1103515245 * x + 12345) & 0x7FFFFFFF
        out.append(x / 0x3FFFFFFF - 1.0)
    return out


def hiss(k):
    n = int(RATE * SECONDS)
    a = math.radians(k * 360 / HUNCH_DIRECTIONS)
    raw = noise(n)
    # A hiss: the noise's difference (high-passed). From behind, a one-pole
    # low-pass over it, so it sounds muffled.
    hp = [raw[0]] + [raw[i] - raw[i - 1] for i in range(1, n)]
    behind = math.cos(a) < -1e-9
    if behind:
        y, lp = 0.0, []
        for v in hp:
            y += 0.35 * (v - y)
            lp.append(y * 2.2)
        hp = lp
    pan = math.sin(a)
    gl, gr = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
    left, right = [], []
    for i, v in enumerate(hp):
        t = i / RATE
        env = min(1.0, t / 0.02) * math.exp(-t / 0.11)
        s = 0.42 * env * v
        left.append(max(-32767, min(32767, round(32767 * s * gl))))
        right.append(max(-32767, min(32767, round(32767 * s * gr))))
    return wav_stereo(left, right)


def wav_mono(samples):
    frames = b"".join(struct.pack("<h", v) for v in samples)
    fmt = struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)
    return (b"RIFF" + struct.pack("<I", 36 + len(frames)) + b"WAVE" + b"fmt " + struct.pack("<I", 16) + fmt
            + b"data" + struct.pack("<I", len(frames)) + frames)


RATTLE_SECONDS = 0.8
RATTLE_HZ = 7.5          # the wings' beat: each beat a burst of clatter
BUZZ_HZ = 118.0          # the strained buzz under it
RATTLE_RECORD = "ds_wing_rattle"
# The sound record's ranges, in the engine's sound units: full volume within
# min * fAudioMinDistanceMult (20 units), silent beyond max *
# fAudioMaxDistanceMult (50 units), so 200 units (2.9 m) and 3000 units (43 m),
# past the creatures' sight (25 m on Medium, 35 m on Hard).
RATTLE_RANGE = (10, 60)


def rattle():
    """A failed take-off: a strained, rasping buzz under bursts of dry clatter,
    one each wing beat, swelling in and dying away."""
    n = int(RATE * RATTLE_SECONDS)
    raw = noise(n, seed=5323)
    out, ph, y = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.06) * min(1.0, (RATTLE_SECONDS - t) / 0.18)
        # The buzz: a sawtooth wobbling in pitch as the wings strain.
        ph += (BUZZ_HZ + 14.0 * math.sin(2 * math.pi * 3.0 * t)) / RATE
        saw = 2.0 * (ph - math.floor(ph)) - 1.0
        # The clatter: high-passed noise gated by each beat's sharp attack.
        beat = (t * RATTLE_HZ) % 1.0
        gate = math.exp(-beat / 0.06)
        hp = raw[i] - (raw[i - 1] if i else 0.0)
        y += 0.5 * (saw - y)            # soften the sawtooth's edge
        s = env * (0.30 * y * (0.6 + 0.4 * gate) + 0.45 * hp * gate)
        out.append(max(-32767, min(32767, round(32767 * s))))
    return wav_mono(out)


# C6.8: the attack's bell and the soldiers' rifles (specs/breach.md#the-attack).
# The bell carries over the whole quarter; the shots to about 100 m.
BELL_RECORD, BELL_RANGE, BELL_SECONDS = "ds_alarm_bell", (40, 255), 1.6
SHOT_RECORD, SHOT_RANGE, SHOT_SECONDS = "ds_soldier_shot", (30, 160), 0.9
BELL_HZ = 523.0
BELL_PARTIALS = ((0.5, 0.35, 1.4), (1.0, 0.8, 1.1), (1.19, 0.5, 0.8), (1.51, 0.35, 0.6), (2.0, 0.45, 0.45), (2.74, 0.25, 0.25),
                 (3.76, 0.15, 0.15))     # times the note, loudness, seconds to die away


def bell():
    """One stroke of a hand-swung iron bell, hard and a little cracked."""
    n = int(RATE * BELL_SECONDS)
    raw = noise(n, seed=6801)
    out = []
    for i in range(n):
        t = i / RATE
        s = sum(a * math.exp(-t / d) * math.sin(2 * math.pi * BELL_HZ * k * t) for k, a, d in BELL_PARTIALS)
        s = 0.23 * s * min(1.0, (BELL_SECONDS - t) / 0.2) + 0.25 * raw[i] * math.exp(-t / 0.006)
        s += 0.05 * math.exp(-t / 0.5) * math.sin(2 * math.pi * 1371.0 * t) * (1.0 if math.sin(2 * math.pi * 61.0 * t) > 0 else 0.2)
        out.append(max(-32767, min(32767, round(32767 * s))))
    return wav_mono(out)


def shot():
    """A rifle down the street: the crack, the low thump under it and its
    echo off the houses."""
    n = int(RATE * SHOT_SECONDS)
    raw = noise(n, seed=6802)
    out, low, dry = [], 0.0, []
    for i in range(n):
        t = i / RATE
        low += 0.10 * (raw[i] - low)
        dry.append(0.75 * raw[i] * math.exp(-t / 0.018) + 1.5 * low * math.exp(-t / 0.09)
                   + 0.45 * math.sin(2 * math.pi * (95.0 - 60.0 * t) * t) * math.exp(-t / 0.07))
    a, b = int(0.13 * RATE), int(0.24 * RATE)
    y = 0.0
    for i in range(n):
        echo = (0.30 * dry[i - a] if i >= a else 0.0) + (0.18 * dry[i - b] if i >= b else 0.0)
        y += 0.25 * (echo - y)
        s = 0.8 * (dry[i] + y) * min(1.0, (n - i) / (0.1 * RATE))
        out.append(max(-32767, min(32767, round(32767 * s))))
    return wav_mono(out)


# C6.9: the jam turned on the Surveyor (specs/divide.md#the-harder-fight), in
# the earpiece: no position, so no record; a file the player's script plays.
BURST_SECONDS = 3.0


def burst():
    """A receiver driven past its limits: two whistles sliding against each
    other, chopped by the jammer's sweep, over a wash of static. No sudden
    start: it swells in over a quarter of a second."""
    n = int(RATE * BURST_SECONDS)
    raw = noise(n, seed=6901)
    out, a, b, low = [], 0.0, 0.0, 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.25) * min(1.0, (BURST_SECONDS - t) / 0.4)
        slide = math.sin(2 * math.pi * 0.71 * t) + 0.4 * math.sin(2 * math.pi * 1.9 * t + 1.0)
        a += (1650.0 + 420.0 * slide) / RATE
        b += (1710.0 - 330.0 * slide + 60.0 * math.sin(2 * math.pi * 11.0 * t)) / RATE
        chop = 0.62 + 0.38 * math.sin(2 * math.pi * (17.0 + 5.0 * math.sin(2 * math.pi * 0.5 * t)) * t)
        low += 0.45 * (raw[i] - low)
        whistle = 0.30 * math.sin(2 * math.pi * a) + 0.24 * math.sin(2 * math.pi * b) + 0.10 * math.sin(4 * math.pi * a)
        s = env * (chop * whistle + 0.20 * low)
        out.append(max(-32767, min(32767, round(32767 * 0.8 * s))))
    return wav_mono(out)


# C7.3: what the bee, the cricket and the fly are heard by (specs/bestiary.md),
# mono, played on the creature through their records. The chirp carries to
# about 40 m, the hum and the buzz to 15 m, which is past the smell's 6 m.
CHIRP_RECORD, CHIRP_RANGE, CHIRP_SECONDS = "ds_cricket_chirp", (10, 56), 0.55
HUM_RECORD, HUM_RANGE, HUM_SECONDS = "ds_bee_hum", (4, 21), 2.0
BUZZ_RECORD, BUZZ_RANGE, BUZZ_SECONDS = "ds_fly_buzz", (4, 21), 2.0
CHIRP_HZ = 2350.0


def chirp():
    """A wing case drawn over the other three times: a dry, reedy trill, low for
    a cricket, as one of its size would have it."""
    n = int(RATE * CHIRP_SECONDS)
    raw = noise(n, seed=7301)
    out, ph, low = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        stroke, into = divmod(t, 0.17)
        teeth = 0.5 + 0.5 * math.sin(2 * math.pi * 74.0 * into)              # the teeth of the scraper
        env = math.sin(math.pi * min(1.0, into / 0.13)) ** 0.7 if into < 0.13 and stroke < 3 else 0.0
        ph += CHIRP_HZ * (1.0 + 0.05 * into / 0.13 - 0.012 * stroke) / RATE
        low += 0.5 * (raw[i] - low)
        s = env * (0.25 + 0.75 * teeth) * (0.55 * math.sin(2 * math.pi * ph) + 0.16 * math.sin(4 * math.pi * ph) + 0.16 * low)
        out.append(max(-32767, min(32767, round(32767 * 0.85 * s))))
    return wav_mono(out)


def looped(sample, seconds, fade=0.25):
    """`seconds` of sample(i, t) whose end runs into its beginning."""
    n, f = int(RATE * seconds), int(RATE * fade)
    raw = [sample(i, i / RATE) for i in range(n + f)]
    out = raw[f:n] + [raw[n + i] * math.cos(math.pi / 2 * i / f) + raw[i] * math.sin(math.pi / 2 * i / f) for i in range(f)]
    return wav_mono([max(-32767, min(32767, round(32767 * v))) for v in out])


def wings_of(hz, wander, partials, breath, seed, seconds):
    """Wings that beat without lifting anything: `partials` of a low note that
    wanders and catches, over `breath` of soft noise."""
    raw = noise(int(RATE * (seconds + 1)), seed)
    state = {"ph": 0.0, "low": 0.0}

    def sample(i, t):
        drift = wander * (math.sin(2 * math.pi * 0.63 * t) + 0.5 * math.sin(2 * math.pi * 1.7 * t + 0.8) + 0.25 * math.sin(2 * math.pi * 5.3 * t))
        state["ph"] += (hz + drift) / RATE
        state["low"] += 0.22 * (raw[i] - state["low"])
        catch = 1.0 - 0.45 * max(0.0, math.sin(2 * math.pi * 0.9 * t + 0.4) * math.sin(2 * math.pi * 2.3 * t)) ** 2
        return catch * (sum(a * math.sin(2 * math.pi * k * state["ph"] + k * k) for k, a in partials) + breath * state["low"])
    return looped(sample, seconds)


def hum():
    """The bee: low, round and even, with a rasp of torn wing on top."""
    return wings_of(148.0, 9.0, ((1, 0.34), (2, 0.22), (3, 0.10), (5, 0.05), (8, 0.03)), 0.30, 7302, HUM_SECONDS)


def buzz():
    """The fly: thinner and higher, whining, never quite steady."""
    return wings_of(196.0, 26.0, ((1, 0.18), (2, 0.20), (3, 0.17), (4, 0.12), (6, 0.08), (9, 0.05)), 0.22, 7303, BUZZ_SECONDS)


def sounds():
    out = {sound_path(f"hunch_{k}"): hiss(k) for k in range(HUNCH_DIRECTIONS)}
    out[sound_path("wing_rattle")] = rattle()
    out[sound_path("alarm_bell")] = bell()
    out[sound_path("soldier_shot")] = shot()
    out[sound_path("jam_burst")] = burst()
    out[sound_path("cricket_chirp")] = chirp()
    out[sound_path("bee_hum")] = hum()
    out[sound_path("fly_buzz")] = buzz()
    return out


def records(esm3):
    """The sound records of the rattle, the bell, the shot and the insects, for
    core.sound.playSound3d."""
    return [esm3.soun(RATTLE_RECORD, "datum/wing_rattle.wav", 255, *RATTLE_RANGE),
            esm3.soun(BELL_RECORD, "datum/alarm_bell.wav", 255, *BELL_RANGE),
            esm3.soun(SHOT_RECORD, "datum/soldier_shot.wav", 255, *SHOT_RANGE),
            esm3.soun(CHIRP_RECORD, "datum/cricket_chirp.wav", 255, *CHIRP_RANGE),
            esm3.soun(HUM_RECORD, "datum/bee_hum.wav", 230, *HUM_RANGE),
            esm3.soun(BUZZ_RECORD, "datum/fly_buzz.wav", 230, *BUZZ_RANGE)]
