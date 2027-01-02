"""Generated sound cues (M4b.3, C2.4, C6.8, C6.9, C7.3, C7.4, C7.5, C7.15). Called by tools/gen_valley.py.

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

import snare_sounds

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


def wav_mono(samples, rate=RATE):
    frames = b"".join(struct.pack("<h", v) for v in samples)
    fmt = struct.pack("<HHIIHH", 1, 1, rate, rate * 2, 2, 16)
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


# C7.4: the termite's knocks on the ground and the cockroach's dragged legs,
# both heard from about 25 m, and its hiss, from 40 m. The two knocks come
# when the `knock` animation's head is down (tools/gen_upright.py KNOCKS).
KNOCK_RECORD, KNOCK_RANGE = "ds_termite_knock", (6, 35)
ROLL_RECORD, ROLL_RANGE = "ds_termite_roll", (8, 45)
DRAG_RECORD, DRAG_RANGE, DRAG_SECONDS = "ds_cockroach_drag", (6, 35), 2.4
HISS_RECORD, HISS_RANGE, HISS_SECONDS = "ds_cockroach_hiss", (10, 56), 1.8
KNOCK_AT = (0.24, 0.52)
ROLL_AT = (0.0, 0.15, 0.28, 0.39, 0.485, 0.57, 0.65, 0.725, 0.80, 0.875)
# A hard skull on packed earth: how deep, how loud, seconds to die away.
KNOCK_PARTIALS = ((68.0, 0.85, 0.075), (151.0, 0.45, 0.045), (327.0, 0.28, 0.022), (810.0, 0.12, 0.009))


def knocks(at, loud, seconds, seed):
    """Knocks at the times `at`, each as loud as `loud` says."""
    raw = noise(int(RATE * seconds), seed)
    out = []
    for i in range(len(raw)):
        t, s = i / RATE, 0.0
        for k, t0 in enumerate(at):
            u = t - t0
            if 0 <= u < 0.4:
                hz = 1.0 + 0.03 * math.sin(2.1 * k)                 # no two alike
                s += loud(k) * (sum(a * math.exp(-u / d) * math.sin(2 * math.pi * f * hz * u) for f, a, d in KNOCK_PARTIALS)
                                + 0.35 * raw[i] * math.exp(-u / 0.004))
        s *= min(1.0, (seconds - t) / 0.03)
        out.append(max(-32767, min(32767, round(32767 * 0.8 * s))))
    return wav_mono(out)


def dragged():
    """Two legs that no longer lift, drawn over dry ground one after the other:
    a scrape that swells and stops short, grit cracking under it."""
    raw = noise(int(RATE * (DRAG_SECONDS + 1)), 7401)
    state = {"low": 0.0, "deep": 0.0, "grit": 0.0}

    def sample(i, t):
        into = (t % 1.2) / 1.2                                       # a stride
        pull = math.sin(math.pi * min(1.0, into / 0.72)) ** 1.4 if into < 0.72 else 0.0
        half = 0.55 if int(t / 1.2) % 2 else 1.0                      # one leg is worse than the other
        state["low"] += 0.30 * (raw[i] - state["low"])
        state["deep"] += 0.035 * (raw[i] - state["deep"])
        if abs(raw[i]) > 0.9985:
            state["grit"] = raw[i]
        state["grit"] *= 0.985
        return pull * half * (0.55 * (state["low"] - state["deep"]) + 1.5 * state["deep"] + 0.45 * state["grit"] * raw[(i * 7) % len(raw)])
    return looped(sample, DRAG_SECONDS)


def breath_out():
    """Air driven through the holes in its sides: a long hiss that starts hard,
    holds with a flutter and runs out."""
    n = int(RATE * HISS_SECONDS)
    raw = noise(n, 7402)
    out, low, prev = [], 0.0, 0.0
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / 0.05) * (0.55 + 0.45 * math.exp(-t / 0.25)) * min(1.0, (HISS_SECONDS - t) / 0.7) ** 1.3
        flutter = 1.0 - 0.22 * (0.5 + 0.5 * math.sin(2 * math.pi * (17.0 - 4.0 * t) * t))
        low += (0.62 - 0.16 * t / HISS_SECONDS) * (raw[i] - low)     # it darkens as it empties
        s = 0.62 * env * flutter * (1.25 * (low - prev) + 0.25 * low)
        prev = low
        out.append(max(-32767, min(32767, round(32767 * s))))
    return wav_mono(out)


# C7.5, the harmless ones. The butterfly cries (specs/bestiary.md#the-butterfly):
# a small voice on a breath, heard from 40 m. One voice sings the lament and
# the last sound: a few partials of a gliding note under two of a throat's
# resonances, and air.
LAMENT_RECORD, LAST_RECORD, WHET_RECORD = "ds_butterfly_lament", "ds_butterfly_last", "ds_mantis_whet"
LAMENT_RANGE, LAST_RANGE, WHET_RANGE = (8, 56), (12, 56), (5, 28)
LAMENT_SECONDS, LAST_SECONDS, WHET_SECONDS = 3.4, 5.6, 2.4
# Three notes, each: when, for how long, the note it goes for, and how far
# under it the note ends (Hz).
LAMENT_NOTES = ((0.00, 0.95, 392.0, 26.0), (0.95, 0.95, 349.2, 30.0), (1.90, 1.40, 293.7, 44.0))
# The wings' last strokes, each later and weaker: when it is fullest, how long
# it swells and how long it dies away (s), and how strong. The butterfly's fall
# beats its wings on them (gen_harmless.butterfly_death).
LAST_STROKES = ((0.75, 0.30, 0.42, 0.60), (1.30, 0.28, 0.42, 0.52), (1.92, 0.28, 0.44, 0.42), (2.66, 0.30, 0.48, 0.31), (3.50, 0.40, 0.80, 0.22))


def _throat(hz):
    """How much of a partial at `hz` a small open throat lets through."""
    return 0.10 + math.exp(-((hz - 520.0) / 260.0) ** 2) + 0.38 * math.exp(-((hz - 1080.0) / 300.0) ** 2)


def _ease(x):
    x = max(0.0, min(1.0, x))
    return x * x * (3 - 2 * x)


def _track(t, keys):
    """The value at t through (time, value) keys, smoothly; held outside them."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (a, x), (b, y) in zip(keys, keys[1:]):
        if t <= b:
            return x + (y - x) * _ease((t - a) / (b - a))
    return keys[-1][1]


def voice(seconds, pitch, loud, air, seed, over=None, pure=1.0, drift=0.0, out_s=0.05):
    """A voice: its pitch (Hz), loudness and breath at a time, with `over` (of
    the time and the noise) added to it. pure: under 1, its upper partials are
    softer, and softer still the quieter it is. drift: how unsteady its pitch."""
    n = int(RATE * seconds)
    raw = noise(n, seed)
    wander = noise(n // 800 + 3, seed + 1) if drift else None
    out, phase, low, band = [], 0.0, 0.0, 0.0
    for i in range(n):
        t = i / RATE
        hz = pitch(t)
        if drift:
            j, f = i // 800, _ease(i % 800 / 800)
            hz *= 1.0 + drift * (wander[j] * (1 - f) + wander[j + 1] * f)
        phase += hz / RATE
        soft = 0.35 + 0.65 * min(1.0, loud(t) / 0.5) if pure < 1.0 else 1.0
        tone = sum(_throat(k * hz) / k ** 0.9 * (soft * pure ** (k - 1) if k > 1 else 1.0) * math.sin(2 * math.pi * k * phase)
                   for k in range(1, 7))
        low += 0.30 * (raw[i] - low)
        band += 0.10 * (low - band)
        s = 0.72 * loud(t) * tone + 1.6 * air(t) * (low - band)
        if over:
            s += over(t, raw[i])
        s *= min(1.0, t / 0.02) * min(1.0, (seconds - t) / out_s)
        out.append(max(-32767, min(32767, round(32767 * s))))
    return wav_mono(out)


def lament():
    """Three falling notes on a breath, each ending lower than it wanted to."""
    def note(t):
        k = max(j for j, x in enumerate(LAMENT_NOTES) if t >= x[0])
        at, long, hz, under = LAMENT_NOTES[k]
        return k, (t - at) / long, hz, under

    def pitch(t):
        k, u, hz, under = note(t)
        before = LAMENT_NOTES[k - 1] if k else (0, 0, 370.0, 0.0)
        start = before[2] - before[3]
        rise = 1.0 - math.exp(-u * 11.0)                               # it reaches up to the note, holds and sinks
        fall = max(0.0, u - 0.35) / 0.65
        shake = 1.0 + 0.012 * min(1.0, u * 2.0) * math.sin(2 * math.pi * 5.3 * t)
        return (start + (hz - start) * rise - under * fall ** 1.6) * shake

    def loud(t):
        k, u, _, _ = note(t)
        u = min(1.0, u)
        full = (0.62, 0.78, 0.70)
        rest = 0.28 * full[k - 1] / full[k] if k else 0.0               # it goes on from where the last one had sunk to
        return (full[k] * (rest + (1.0 - rest) * math.sin(math.pi / 2 * min(1.0, u / 0.18)) ** 2) * (1.0 - 0.72 * u ** 1.5)
                * (1.0 if u < 0.80 or k < 2 else (1.0 - u) / 0.20))

    return voice(LAMENT_SECONDS, pitch, loud, lambda t: 0.018 + 0.075 * loud(t) + 0.06 * max(0.0, 1.0 - abs(t - 1.88) / 0.14), 7501)


def last_breath():
    """The last sound: the voice lifts to a note it never reached in the lament
    and thins away there, under the last strokes of the wings, which are only
    air moved by something light. Then one breath."""
    def pitch(t):
        return (_track(t, [(0.0, 285.0), (0.35, 293.66), (1.25, 440.0)])
                * (1.0 + 0.006 * _track(t, [(1.4, 0.0), (2.4, 1.0)]) * math.sin(2 * math.pi * 4.0 * t)) * (1.0 - 0.020 * _ease((t - 2.6) / 2.4)))

    def loud(t):
        return _track(t, [(0.0, 0.0), (0.40, 0.30), (1.20, 0.50), (1.8, 0.40), (3.0, 0.17), (5.0, 0.0)])

    a = [0.0] * 4

    def wings(t, x):
        strong, moved = 0.0, 0.0
        for at, swells, dies, much in LAST_STROKES:
            u = (t - at) / (swells if t < at else dies)
            if -1.0 < u < 1.0:
                g = much * (0.5 + 0.5 * math.cos(math.pi * u)) ** 1.5
                strong, moved = max(strong, g), moved + 1.4 * g
        k = 0.22 + 0.16 * strong                                        # the stronger the stroke, the lighter the air
        a[0] += k * (x - a[0])
        a[1] += k * (a[0] - a[1])
        a[2] += 0.12 * (a[1] - a[2])
        a[3] += 0.12 * (a[1] - a[2] - a[3])
        moved += 0.17 * _track(t, [(2.2, 0.0), (3.7, 1.0), (5.5, 0.0)])       # the final breath
        return moved * 0.55 * (a[1] - a[2] - a[3])

    return voice(LAST_SECONDS, pitch, loud, lambda t: 0.012 + 0.05 * loud(t), 7514, wings, pure=0.62, drift=0.004, out_s=0.08)


def whet():
    """One toothed foreleg drawn along the other, back and forth: a long
    stroke, a short one and a wait, dry and unhurried."""
    strokes = ((0.05, 0.55, 46.0, 84.0, 0.85), (0.78, 0.34, 92.0, 58.0, 0.62), (1.30, 0.50, 50.0, 90.0, 0.75))
    raw = noise(int(RATE * (WHET_SECONDS + 1)), 7503)
    state = {"a": 0.0, "va": 0.0, "b": 0.0, "vb": 0.0, "teeth": 0.0}

    def sample(i, t):
        push = 0.0
        for at, long, slow, fast, loud in strokes:
            u = (t % WHET_SECONDS - at) / long
            if 0 <= u < 1:
                state["teeth"] += (slow + (fast - slow) * u) / RATE
                tooth = state["teeth"] % 1.0
                push = loud * math.sin(math.pi * u) ** 0.7 * (0.25 + math.exp(-tooth / 0.16)) * raw[i]
        out = 0.0
        for key, hz, ring in (("a", 1900.0, 0.965), ("b", 3300.0, 0.95)):           # the two edges ring a little
            w = 2 * math.pi * hz / RATE
            x = push + 2 * ring * math.cos(w) * state[key] - ring * ring * state["v" + key]
            state["v" + key], state[key] = state[key], x
            out += x * (0.12 if key == "a" else 0.085)
        return out + 0.16 * push
    return looped(sample, WHET_SECONDS)


# C7.7, the Rhinoceros Bug (specs/sawmill.md): its step, heard from 60 m; the
# roar with its wing cases open, from anywhere on its ground; its breath while
# it sleeps, from 15 m; and what a bullet or a blade does to its shell.
STEP_RECORD, ROAR_RECORD, BREATH_RECORD, RING_RECORD = "ds_rhino_step", "ds_rhino_roar", "ds_rhino_breath", "ds_rhino_ring"
STEP_RANGE, ROAR_RANGE, BREATH_RANGE, RING_RANGE = (14, 84), (40, 220), (4, 21), (10, 56)
STEP_SECONDS, ROAR_SECONDS, BREATH_SECONDS, RING_SECONDS = 1.1, 2.6, 4.0, 0.7
# The ground under a foot: how deep (Hz, at first and at last), how loud, seconds to die away.
STEP_PARTIALS = ((74.0, 41.0, 0.95, 0.16), (118.0, 86.0, 0.42, 0.07), (232.0, 176.0, 0.30, 0.045))


def footfall():
    """Weight coming down: a blow that the ground gives way to, then what it
    shook loose."""
    n = int(RATE * STEP_SECONDS)
    raw = noise(n, 7701)
    out, low, deep, phase = [], 0.0, 0.0, [0.0] * len(STEP_PARTIALS)
    for i in range(n):
        t = i / RATE
        s = 0.0
        for k, (a, b, much, dies) in enumerate(STEP_PARTIALS):
            phase[k] += (b + (a - b) * math.exp(-t / 0.045)) / RATE
            s += much * math.exp(-t / dies) * math.sin(2 * math.pi * phase[k])
        low += 0.16 * (raw[i] - low)
        deep += 0.05 * (low - deep)
        crumbs = 0.42 * math.exp(-t / 0.05) + 0.13 * math.exp(-((t - 0.20) / 0.13) ** 2) + 0.05 * math.exp(-((t - 0.50) / 0.22) ** 2)
        s = 0.80 * min(1.0, t / 0.003) * s + crumbs * 2.2 * (low - deep)
        s = math.tanh(1.25 * s)
        out.append(max(-32767, min(32767, round(32767 * 0.92 * s * min(1.0, (STEP_SECONDS - t) / 0.1)))))
    return wav_mono(out)


def roar():
    """Air forced through every hole in its sides at once, over the edge of its
    wing cases on its back: a groan that opens into a scraping bellow."""
    n = int(RATE * ROAR_SECONDS)
    raw = noise(n, 7702)
    out, phase, low, band, body = [], 0.0, 0.0, 0.0, [0.0, 0.0]
    for i in range(n):
        t = i / RATE
        loud = _track(t, [(0.0, 0.0), (0.16, 0.55), (0.55, 1.0), (1.35, 0.92), (ROAR_SECONDS, 0.0)])
        hz = _track(t, [(0.0, 44.0), (0.45, 71.0), (1.2, 64.0), (ROAR_SECONDS, 38.0)]) * (1.0 + 0.035 * math.sin(2 * math.pi * 6.1 * t))
        phase += hz / RATE
        grate = _track(t, [(0.0, 13.0), (0.6, 31.0), (ROAR_SECONDS, 15.0)])             # its cases, tooth by tooth
        body[0] += grate / RATE
        teeth = 0.35 + 0.65 * math.exp(-(body[0] % 1.0) / 0.28)
        tone = sum(_mouth(k * hz) / k ** 0.55 * math.sin(2 * math.pi * k * phase + 0.7 * k * k) for k in range(1, 19))
        low += 0.38 * (raw[i] - low)
        band += 0.07 * (low - band)
        air = (low - band) * (0.30 + 0.70 * teeth)
        s = loud * (0.50 * tone * (0.55 + 0.45 * teeth) + 1.05 * air)
        out.append(max(-32767, min(32767, round(32767 * 0.94 * math.tanh(1.5 * s)))))
    return wav_mono(out)


def _mouth(hz):
    """What a body the size of a cart lets through."""
    return math.exp(-((hz - 95.0) / 80.0) ** 2) + 0.62 * math.exp(-((hz - 330.0) / 150.0) ** 2) + 0.30 * math.exp(-((hz - 780.0) / 260.0) ** 2)


def breath():
    """Asleep: air in, a wait, air out with a rattle, a longer wait."""
    raw = noise(int(RATE * (BREATH_SECONDS + 1)), 7703)
    state = {"low": 0.0, "band": 0.0, "ph": 0.0}

    def sample(i, t):
        u = t % BREATH_SECONDS
        into = math.sin(math.pi * min(1.0, max(0.0, (u - 0.15) / 1.25))) ** 1.2 if 0.15 < u < 1.40 else 0.0
        away = math.sin(math.pi * min(1.0, ((u - 1.65) / 1.75) ** 0.6)) if 1.65 < u < 3.40 else 0.0
        state["low"] += (0.20 if into else 0.13) * (raw[i] - state["low"])
        state["band"] += 0.025 * (state["low"] - state["band"])
        state["ph"] += (31.0 - 5.0 * away) / RATE
        rattle = 0.45 + 0.55 * math.exp(-(state["ph"] % 1.0) / 0.22)
        air = state["low"] - state["band"]
        return 1.10 * into * air + away * rattle * (1.45 * air + 0.16 * math.sin(2 * math.pi * 2 * state["ph"]))
    return looped(sample, BREATH_SECONDS)


def ring():
    """Something hard on something harder: a flat clack, and the piece that
    flies off whining."""
    n = int(RATE * RING_SECONDS)
    raw = noise(n, 7704)
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        clack = sum(a * math.exp(-t / d) * math.sin(2 * math.pi * f * t) for f, a, d in ((410.0, 0.55, 0.030), (1130.0, 0.40, 0.022), (2350.0, 0.30, 0.012))) + 0.5 * raw[i] * math.exp(-t / 0.004)
        phase += (2900.0 * math.exp(-t / 0.55) + 40.0 * math.sin(2 * math.pi * 23.0 * t)) / RATE
        whine = 0.17 * math.sin(2 * math.pi * phase) * min(1.0, t / 0.02) * math.exp(-t / 0.17)
        out.append(max(-32767, min(32767, round(32767 * 0.85 * (clack + whine) * min(1.0, (RING_SECONDS - t) / 0.05)))))
    return wav_mono(out)


# C7.15, a snare going off (specs/difficulty.md#how-a-snare-sounds), one sound
# for each kind: tools/snare_sounds.py. Full to 5 m, and heard from 60 m: the
# farthest a shot is likely to spring one from.
SNARE_RANGE = (18, 84)


def snare(kind):
    return wav_mono([max(-32767, min(32767, round(32767 * v))) for v in snare_sounds.SOUNDS[kind]()], snare_sounds.RATE)


def sounds():
    out = {sound_path(f"hunch_{k}"): hiss(k) for k in range(HUNCH_DIRECTIONS)}
    out[sound_path("wing_rattle")] = rattle()
    out[sound_path("alarm_bell")] = bell()
    out[sound_path("soldier_shot")] = shot()
    out[sound_path("jam_burst")] = burst()
    out[sound_path("cricket_chirp")] = chirp()
    out[sound_path("bee_hum")] = hum()
    out[sound_path("fly_buzz")] = buzz()
    out[sound_path("termite_knock")] = knocks(KNOCK_AT, lambda k: 1.0 - 0.2 * k, 0.9, 7403)
    out[sound_path("termite_roll")] = knocks(ROLL_AT, lambda k: 0.45 + 0.055 * k, 1.2, 7404)
    out[sound_path("cockroach_drag")] = dragged()
    out[sound_path("cockroach_hiss")] = breath_out()
    out[sound_path("butterfly_lament")] = lament()
    out[sound_path("butterfly_last")] = last_breath()
    out[sound_path("mantis_whet")] = whet()
    out[sound_path("rhino_step")] = footfall()
    out[sound_path("rhino_roar")] = roar()
    out[sound_path("rhino_breath")] = breath()
    out[sound_path("rhino_ring")] = ring()
    for kind in snare_sounds.SOUNDS:
        out[sound_path(f"snare_{kind}")] = snare(kind)
    return out


def records(esm3):
    """The sound records of the rattle, the bell, the shot, the insects and the
    snares, for core.sound.playSound3d."""
    return [esm3.soun(RATTLE_RECORD, "datum/wing_rattle.wav", 255, *RATTLE_RANGE),
            esm3.soun(BELL_RECORD, "datum/alarm_bell.wav", 255, *BELL_RANGE),
            esm3.soun(SHOT_RECORD, "datum/soldier_shot.wav", 255, *SHOT_RANGE),
            esm3.soun(CHIRP_RECORD, "datum/cricket_chirp.wav", 255, *CHIRP_RANGE),
            esm3.soun(HUM_RECORD, "datum/bee_hum.wav", 230, *HUM_RANGE),
            esm3.soun(BUZZ_RECORD, "datum/fly_buzz.wav", 230, *BUZZ_RANGE),
            esm3.soun(KNOCK_RECORD, "datum/termite_knock.wav", 255, *KNOCK_RANGE),
            esm3.soun(ROLL_RECORD, "datum/termite_roll.wav", 255, *ROLL_RANGE),
            esm3.soun(DRAG_RECORD, "datum/cockroach_drag.wav", 255, *DRAG_RANGE),
            esm3.soun(HISS_RECORD, "datum/cockroach_hiss.wav", 255, *HISS_RANGE),
            esm3.soun(LAMENT_RECORD, "datum/butterfly_lament.wav", 255, *LAMENT_RANGE),
            esm3.soun(LAST_RECORD, "datum/butterfly_last.wav", 255, *LAST_RANGE),
            esm3.soun(WHET_RECORD, "datum/mantis_whet.wav", 255, *WHET_RANGE),
            esm3.soun(STEP_RECORD, "datum/rhino_step.wav", 255, *STEP_RANGE),
            esm3.soun(ROAR_RECORD, "datum/rhino_roar.wav", 255, *ROAR_RANGE),
            esm3.soun(BREATH_RECORD, "datum/rhino_breath.wav", 255, *BREATH_RANGE),
            esm3.soun(RING_RECORD, "datum/rhino_ring.wav", 255, *RING_RANGE),
            *[esm3.soun(f"ds_snare_{kind}_off", f"datum/snare_{kind}.wav", 255, *SNARE_RANGE) for kind in snare_sounds.SOUNDS]]
