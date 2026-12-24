"""The instruments of the soundtrack (specs/soundtrack.md), synthesised from
nothing: no samples, no recordings. tools/gen_music.py plays them.

Everything is numpy arrays at SR, mono unless said. Strings are sums of
decaying partials; the lead guitar and the voices are sums of harmonics that
follow a gliding pitch, the voices through moving formants; the synthesisers
are harmonics under a moving filter; drums are swept tones, struck modes and
filtered noise. Filters are causal biquads applied by FFT,
and rooms are convolutions with decaying noise. Every random choice comes
from a generator the caller seeds.
"""
import numpy as np

SR = 44100
TAU = 2 * np.pi


def hz(midi):
    return 440.0 * 2.0 ** ((np.asarray(midi, dtype=float) - 69) / 12)


def note(name):
    """'D2', 'Eb4', 'F#3' to a MIDI number."""
    base = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}[name[0]]
    rest = name[1:]
    while rest[0] in "#b":
        base += 1 if rest[0] == "#" else -1
        rest = rest[1:]
    return base + 12 * (int(rest) + 1)


def secs(n):
    return np.arange(int(n * SR)) / SR


# ---------------------------------------------------------------- filters


def _biquad(kind, f0, q, gain_db, w):
    w0 = TAU * min(f0, SR * 0.49) / SR
    c, a = np.cos(w0), np.sin(w0) / (2 * q)
    A = 10 ** (gain_db / 40)
    if kind == "lp":
        b, d = ((1 - c) / 2, 1 - c, (1 - c) / 2), (1 + a, -2 * c, 1 - a)
    elif kind == "hp":
        b, d = ((1 + c) / 2, -(1 + c), (1 + c) / 2), (1 + a, -2 * c, 1 - a)
    elif kind == "bp":
        b, d = (a, 0, -a), (1 + a, -2 * c, 1 - a)
    elif kind == "pk":
        b, d = (1 + a * A, -2 * c, 1 - a * A), (1 + a / A, -2 * c, 1 - a / A)
    elif kind == "hs":
        s = 2 * np.sqrt(A) * a
        b = (A * ((A + 1) + (A - 1) * c + s), -2 * A * ((A - 1) + (A + 1) * c), A * ((A + 1) + (A - 1) * c - s))
        d = ((A + 1) - (A - 1) * c + s, 2 * ((A - 1) - (A + 1) * c), (A + 1) - (A - 1) * c - s)
    else:
        raise ValueError(kind)
    z = np.exp(-1j * w)
    return (b[0] + b[1] * z + b[2] * z * z) / (d[0] + d[1] * z + d[2] * z * z)


def fastlen(n):
    """The next length the FFT is quick at (2, 3 and 5 only)."""
    best = 1 << int(np.ceil(np.log2(max(n, 2))))
    for p3 in (1, 3, 9):
        for p5 in (1, 5, 25):
            m = p3 * p5
            k = m * (1 << max(0, int(np.ceil(np.log2(n / m)))))
            if n <= k < best:
                best = k
    return best


def eq(x, *bands, tail=0.25):
    """A chain of biquads: (kind, frequency, q[, gain in dB])."""
    x = np.asarray(x, dtype=float)
    n = fastlen(x.shape[-1] + int(tail * SR))
    w = np.linspace(0, np.pi, n // 2 + 1)
    H = np.ones_like(w, dtype=complex)
    for b in bands:
        H = H * _biquad(b[0], b[1], b[2] if len(b) > 2 else 0.707, b[3] if len(b) > 3 else 0.0, w)
    return np.fft.irfft(np.fft.rfft(x, n) * H, n)[..., :x.shape[-1]]


def sweep_lp(x, cutoff, order=4):
    """A low-pass whose cutoff moves (an array of Hz along x)."""
    size, hop = 2048, 512
    win = np.hanning(size + 1)[:-1]
    pad = np.concatenate([np.zeros(size), x, np.zeros(size * 2)])
    out = np.zeros(len(pad))
    f = np.fft.rfftfreq(size, 1 / SR)
    cutoff = np.broadcast_to(cutoff, (len(x),))
    for i in range(0, len(x) + size, hop):
        fc = cutoff[min(len(x) - 1, max(0, i - size // 2))]
        g = 1 / np.sqrt(1 + (f / fc) ** (2 * order))
        out[i:i + size] += np.fft.irfft(np.fft.rfft(pad[i:i + size] * win) * g, size)
    return out[size:size + len(x)] / 2.0


def drive(x, gain, bias=0.0, over=4):
    """A valve-like clip, run at four times the rate so it does not alias."""
    n = fastlen(len(x) + 64)
    X = np.fft.rfft(x, n)
    up = np.zeros(n * over // 2 + 1, dtype=complex)
    up[:len(X)] = X
    y = np.fft.irfft(up, n * over) * over
    y = np.tanh(gain * y + bias) - np.tanh(bias)
    Y = np.fft.rfft(y)[:n // 2 + 1]
    return np.fft.irfft(Y, n)[:len(x)] / over


# ---------------------------------------------------------------- envelopes and curves


def adsr(n, a, d, s, r):
    """Attack, decay to s, held, released over the last r seconds; n samples."""
    t = np.arange(n) / SR
    end = n / SR
    up = np.clip(t / max(a, 1e-4), 0, 1)
    env = np.where(t < a, up, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    return env * np.clip((end - t) / max(r, 1e-4), 0, 1)


def drift(n, rate, rng, amount=1.0):
    """A slow random curve of about `rate` turns a second, in -amount..amount."""
    k = max(4, int(n / SR * rate) + 4)
    pts = rng.uniform(-1, 1, k)
    x = np.linspace(0, k - 1.001, n)
    i = x.astype(int)
    u = x - i
    u = u * u * (3 - 2 * u)
    return amount * (pts[i] * (1 - u) + pts[np.minimum(i + 1, k - 1)] * u)


def noise(n, rng):
    return rng.uniform(-1, 1, n)


# ---------------------------------------------------------------- plucked strings


def string(midi, dur, rng, bright=1.0, decay=2.5, pluck=0.18, stiff=2e-5, damp=0.0, partials=50):
    """A plucked string: partials shaped by where it is plucked, the higher
    dying sooner; damp shortens it, as a palm on the bridge does."""
    f = float(hz(midi))
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    count = min(partials, int(15000 / f))
    for k in range(1, count + 1):
        fk = f * k * np.sqrt(1 + stiff * k * k)
        if fk > 15500:
            break
        amp = abs(np.sin(np.pi * k * pluck)) / k ** (2.0 - bright)
        tau = decay / (1 + 0.045 * k * k ** 0.5) / (1 + damp * (1 + 0.35 * k))
        m = min(n, int(tau * 9 * SR) + 1)
        out[:m] += amp * np.exp(-t[:m] / tau) * np.sin(TAU * fk * t[:m] + rng.uniform(0, 0.4))
    a = int(0.0015 * SR)
    out[:a] *= np.linspace(0, 1, a)
    e = min(n, int(0.012 * SR))
    out[-e:] *= np.linspace(1, 0, e)
    return out


def berimbau(midi, dur, rng, vel=1.0, opening=1.0, buzz=0.0):
    """The berimbau: a struck steel wire, the gourd against the belly opening
    and closing its resonance; buzz is the coin held loose on the wire."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = string(midi, dur, rng, 1.25, 1.1 if buzz == 0 else 0.25, 0.31, 6e-5)
    if buzz:
        x = x + buzz * eq(drive(x, 9.0), ("hp", 1200), ("lp", 6000)) * np.exp(-t / 0.10)
    tap = eq(noise(n, rng) * np.exp(-t / 0.006), ("bp", 1800, 1.0))
    gourd = eq(x, ("pk", 310, 3, 11), ("lp", 1900))
    wire = eq(x, ("hp", 500), ("pk", 1100, 2, 5))
    wah = opening * (0.5 - 0.5 * np.cos(TAU * np.clip(t / 0.55, 0, 1)))
    caxixi = eq(noise(n, rng) * np.exp(-((t - 0.02) / 0.03) ** 2), ("hp", 4500)) * 0.25
    return vel * (gourd * (0.45 + 0.55 * wah) + 0.5 * wire + 0.7 * tap + caxixi)


# ---------------------------------------------------------------- pitch lines: the lead guitar, voices


def line(notes, beat, rng, glide=0.05, vib=0.25, vib_hz=5.4, tail=0.6):
    """A melody as (frequency, loudness) curves. notes: (start beat, beats,
    midi, velocity[, ornament]), the ornament 'm' an upper mordent, 'u' a
    slide up from below, 'f' a fall at the end, 't' a shake."""
    end = max(s + d for s, d, *_ in notes) * beat + tail
    n = int(end * SR)
    pitch = np.zeros(n)
    amp = np.zeros(n)
    t = np.arange(n) / SR
    prev = None
    for s, d, m, v, *o in notes:
        o = o[0] if o else ""
        a, b = int(s * beat * SR), int((s + d) * beat * SR)
        u = t[a:] - t[a]
        target = np.full(n - a, float(m))
        dur = d * beat
        if "m" in o:
            target = target + 1.0 * ((u > 0.07) & (u < 0.15))
        if "t" in o:
            target = target + 0.5 * (1 + np.sign(np.sin(TAU * 7.5 * u))) * ((u > 0.12) & (u < dur - 0.1))
        if "u" in o:
            target = target - 2.0 * np.exp(-u / 0.09)
        if "f" in o:
            target = target - 3.0 * np.clip((u - dur * 0.7) / (dur * 0.3 + 1e-6), 0, 1) ** 2
        if prev is not None:
            target = target + (prev - m) * np.exp(-u / glide)
        depth = vib * np.clip((u - 0.22) / 0.5, 0, 1)
        pitch[a:] = target + depth * np.sin(TAU * vib_hz * u + 0.3 * np.sin(1.7 * u))
        prev = m
        e = max(1, b - a)
        k = np.arange(e) / SR
        shape = np.clip(k / 0.05, 0, 1) * (0.86 + 0.14 * np.sin(np.pi * np.linspace(0, 1, e))) * v
        seg = min(e, n - a)
        amp[a:a + seg] = np.maximum(amp[a:a + seg] * 0, shape[:seg])
    pitch[pitch == 0] = notes[0][2]
    k = int(0.035 * SR)
    amp = np.convolve(amp, np.hanning(k) / np.hanning(k).sum(), "same")
    pitch = pitch + drift(n, 3.0, rng, 0.05)
    return hz(pitch), amp


VOWELS = {  # formants: (Hz, width, gain)
    "a": ((700, 110, 1.0), (1150, 130, 0.55), (2600, 200, 0.22), (3300, 260, 0.14)),
    "o": ((450, 90, 1.0), (800, 100, 0.45), (2500, 200, 0.10), (3200, 260, 0.06)),
    "e": ((480, 90, 1.0), (1750, 150, 0.42), (2500, 200, 0.22), (3300, 260, 0.12)),
    "u": ((330, 70, 1.0), (700, 90, 0.25), (2300, 200, 0.05), (3000, 260, 0.03)),
}


def _formant(f, vowel, scale=1.0):
    g = np.full_like(f, 0.015)
    for fc, bw, a in VOWELS[vowel]:
        g += a / (1 + ((f - fc * scale) / bw) ** 2)
    return g


def voice(f, amp, rng, vowels="a", scale=1.0, harmonics=30, breath=0.05):
    """A sung line; vowels, spread evenly along it, melt into each other."""
    n = len(f)
    ph = TAU * np.cumsum(f * (1 + 0.002 * drift(n, 9, rng))) / SR
    pos = np.linspace(0, len(vowels) - 1.001, n) if len(vowels) > 1 else np.zeros(n)
    i = pos.astype(int)
    out = np.zeros(n)
    for k in range(1, harmonics + 1):
        fk = f * k
        if fk.min() > 5500:
            break
        g = 0.0
        for j, vw in enumerate(vowels):
            w = np.clip(1 - np.abs(pos - j), 0, 1) if len(vowels) > 1 else 1.0
            g = g + w * _formant(fk, vw, scale)
        out += g / k ** 0.75 * np.sin(k * ph)
    air = eq(noise(n, rng), ("bp", 1600, 0.6)) * breath
    return (out * (1 + 0.06 * drift(n, 6, rng)) + air) * amp


def choir(midis, dur, rng, vowel="o", voices=4, attack=0.7, release=1.0, scale=0.92):
    """A low choir on a chord, stereo (2, n)."""
    n = int(dur * SR)
    out = np.zeros((2, n))
    for m in midis:
        for _ in range(voices):
            f = hz(m + rng.normal(0, 0.07) + 0.12 * np.sin(TAU * rng.uniform(4.6, 5.6) * np.arange(n) / SR + rng.uniform(0, 6))
                   * np.clip(np.arange(n) / SR - 0.4, 0, 1) + drift(n, 1.5, rng, 0.06))
            env = adsr(n, attack * rng.uniform(0.7, 1.3), 1, 1, release)
            v = voice(f, env, rng, vowel, scale * rng.uniform(0.95, 1.05), 18, 0.03)
            p = rng.uniform(0.15, 0.85)
            out[0] += v * np.cos(p * np.pi / 2)
            out[1] += v * np.sin(p * np.pi / 2)
    return out / (len(midis) * voices) ** 0.6


def strings(midis, dur, rng, attack=0.08, release=0.25, players=5, bright=2600):
    """A low string section, stereo: several detuned players to a note."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros((2, n))
    env = adsr(n, attack, 0.5, 0.8, release)
    for m in midis:
        for _ in range(players):
            f = float(hz(m + rng.normal(0, 0.08)))
            vib = 0.004 * np.sin(TAU * rng.uniform(4.8, 6) * t + rng.uniform(0, 6)) * np.clip(t - 0.2, 0, 1)
            ph = TAU * f * t + TAU * f * np.cumsum(vib) / SR + rng.uniform(0, TAU)
            x = np.zeros(n)
            for k in range(1, min(28, int(9000 / f)) + 1):
                x += np.sin(k * ph) / k
            p = rng.uniform(0.2, 0.8)
            out[0] += x * np.cos(p * np.pi / 2)
            out[1] += x * np.sin(p * np.pi / 2)
    out = np.stack([eq(c, ("hp", 45), ("pk", 240, 1.5, 3), ("pk", 900, 1.5, 2), ("lp", bright)) for c in out])
    return out * env / (len(midis) * players) ** 0.6


def pad(midi, dur, rng, cutoff=500, detune=0.10, voices=7):
    """A dark synthetic drone, its low-pass drifting, stereo."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = []
    for _ in range(2):
        x = np.zeros(n)
        for _ in range(voices):
            f = float(hz(midi + rng.normal(0, detune)))
            ph = f * t + rng.uniform(0, 1)
            for k in range(1, min(24, int(4000 / f)) + 1):
                x += np.sin(TAU * k * ph) / k
        out.append(sweep_lp(x, cutoff * 2 ** drift(n, 0.18, rng, 0.9)))
    return np.stack(out) / voices ** 0.5


# ---------------------------------------------------------------- the machines


def _filtered(f, cutoff, res, n, rng, detune, voices):
    """Saws of frequency f, their harmonics shaped at every moment by a
    resonant low-pass at `cutoff` (an array of Hz)."""
    t = np.arange(n) / SR
    out = np.zeros(n)
    shifts = np.linspace(-detune, detune, voices) if voices > 1 else [0.0]
    phases = rng.uniform(0, 1, voices)
    top = min(13000.0, float(cutoff.max()) * 5)
    for k in range(1, int(top / f) + 1):
        r = np.log2(f * k / cutoff)
        g = (1 / np.sqrt(1 + 2.0 ** (8 * r)) + res * np.exp(-(r / 0.22) ** 2)) / k
        for d, p in zip(shifts, phases):
            out += g * np.sin(TAU * k * (f * 2 ** (d / 12) * t + p))
    return out / voices ** 0.5


def pulse(midi, dur, rng, cutoff=1800.0, env=0.07, res=0.9, grit=2.5):
    """One step of a sequencer: two saws and a square an octave down, the
    filter snapping shut, overdriven."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = float(hz(midi))
    fc = 110 + cutoff * np.exp(-t / env)
    x = _filtered(f, fc, res, n, rng, 0.09, 2)
    x += 0.5 * sum(np.sin(TAU * k * f / 2 * t) / k for k in (1, 3, 5))
    x *= np.exp(-t / (dur * 0.9)) * np.clip(t / 0.0015, 0, 1) * np.clip((dur - t) / 0.006, 0, 1)
    return drive(x, grit) * 0.6


def growl(midi, dur, rng, low=160, high=1500, rate=0.0, grit=3.5, fall=0.0):
    """A bass of detuned saws beating against each other, its filter swept
    `rate` times a second (or drifting, at 0); fall drops it that many
    semitones by the end."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    m = midi - fall * (t / dur) ** 2
    u = 0.5 - 0.5 * np.cos(TAU * rate * t) if rate else 0.5 + 0.5 * drift(n, 0.8, rng)
    fc = low * (high / low) ** u
    x = np.zeros(n)
    base = hz(m)
    for d in (-0.17, -0.06, 0.05, 0.18):
        ph = np.cumsum(base * 2 ** (d / 12)) / SR + rng.uniform(0, 1)
        for k in range(1, min(60, int(6000 / float(base.max()))) + 1):
            x += np.sin(TAU * k * ph) / k
    x = sweep_lp(x / 2, fc, 3)
    x = drive(x, grit, 0.1) + 0.8 * np.sin(TAU * np.cumsum(base) / SR)
    return x * np.clip(t / 0.01, 0, 1) * np.clip((dur - t) / 0.08, 0, 1)


def riser(dur, rng, midi=38, climb=12):
    """Noise and saws climbing into a downbeat, stereo."""
    n = int(dur * SR)
    u = np.arange(n) / n
    out = []
    for _ in range(2):
        air = eq(sweep_lp(noise(n, rng), 400 * 30 ** u, 3), ("hp", 300))
        ph = np.cumsum(hz(midi + climb * u ** 2 + rng.normal(0, 0.08))) / SR
        saws = sweep_lp(sum(np.sin(TAU * k * ph) / k for k in range(1, 24)), 300 * 16 ** u, 3)
        out.append((air + 0.5 * saws) * u ** 2.2)
    return np.stack(out)


def backwards(x):
    """A struck sound turned round, so it swells into the beat."""
    y = x[..., ::-1].copy()
    m = int(0.004 * SR)
    y[..., -m:] *= np.linspace(1, 0, m)
    return y


def echo(x, time, feedback=0.45, repeats=6, dark=2600):
    """Repeats going from side to side, each darker; stereo out, mono in."""
    step = int(time * SR)
    out = np.zeros((2, len(x) + step * repeats))
    out[:, :len(x)] += x
    y = x
    for k in range(1, repeats + 1):
        y = eq(y, ("lp", dark), ("hp", 180)) * feedback
        out[k % 2, k * step:k * step + len(x)] += 1.3 * y
        out[1 - k % 2, k * step:k * step + len(x)] += 0.35 * y
    return out


# ---------------------------------------------------------------- drums


def machine_kick(rng, vel=1.0, low=49, dur=0.36):
    """A kick through a distorted machine: a hard knock and a short tail."""
    t = secs(dur)
    f = low + 170 * np.exp(-t / 0.016) + 900 * np.exp(-t / 0.0022)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.11)
    x = drive(x, 5.0) + 0.45 * eq(noise(len(t), rng) * np.exp(-t / 0.003), ("bp", 4200, 0.7))
    x += 0.25 * eq(x, ("bp", 2200, 0.8))
    return vel * 0.8 * x * np.clip((dur - t) / 0.05, 0, 1)


def gated_snare(rng, vel=1.0, tone=172, gate=0.17, dur=0.32):
    """A snare with a burst of claps and a loud room cut short."""
    t = secs(dur)
    body = snare(rng, 1.0, tone, dur)
    claps = sum(np.exp(-np.clip(t - d, 0, 9) / 0.007) * (t >= d) for d in (0.0, 0.011, 0.021))
    claps = eq(noise(len(t), rng) * claps, ("bp", 1500, 0.8))
    tail = eq(noise(len(t), rng), ("hp", 350), ("pk", 900, 0.8, 5), ("lp", 7500)) * np.exp(-t / 0.35)
    tail *= np.clip((gate - t) / 0.02, 0, 1)
    return vel * np.tanh(1.4 * (body + 0.9 * claps + 0.5 * tail))


def tick(rng, vel=1.0, f=2100, dur=0.07):
    """A small machine noise: a tone bent hard by another."""
    t = secs(dur)
    f = f * rng.uniform(0.8, 1.25)
    x = np.sin(TAU * f * t + 5 * np.exp(-t / 0.012) * np.sin(TAU * f * 1.41 * t)) * np.exp(-t / 0.014)
    return vel * 0.5 * x * np.clip((dur - t) / 0.01, 0, 1)


def kick(rng, vel=1.0, low=46, click=1.0, dur=0.42):
    t = secs(dur)
    f = low + 130 * np.exp(-t / 0.022) + 300 * np.exp(-t / 0.004)
    x = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-t / 0.14)
    x += click * 0.5 * eq(noise(len(t), rng) * np.exp(-t / 0.004), ("bp", 3400, 0.8))
    return vel * np.tanh(2.2 * x) * np.clip((dur - t) / 0.05, 0, 1)


def snare(rng, vel=1.0, tone=185, dur=0.4):
    t = secs(dur)
    body = np.sin(TAU * np.cumsum(tone * (1 + 0.5 * np.exp(-t / 0.012))) / SR) * np.exp(-t / 0.07)
    body += 0.5 * np.sin(TAU * tone * 1.78 * t) * np.exp(-t / 0.045)
    wires = eq(noise(len(t), rng), ("hp", 1500), ("pk", 4200, 1, 5)) * np.exp(-t / 0.10)
    return vel * np.tanh(1.8 * (0.8 * body + 0.7 * wires)) * np.clip((dur - t) / 0.05, 0, 1)


def skin(rng, vel=1.0, f=70, ring=0.35, slap=0.3, dur=0.9):
    """A hand-made drum: the zabumba, the maracatu's alfaia, a frame drum, by
    its pitch, its ring and how much of the stick is heard."""
    t = secs(dur)
    x = np.zeros(len(t))
    for ratio, a, d in ((1, 1, 1), (1.59, 0.5, 0.6), (2.14, 0.32, 0.45), (2.65, 0.2, 0.35), (3.16, 0.12, 0.3)):
        ff = f * ratio * (1 + 0.35 * np.exp(-t / 0.018))
        x += a * np.sin(TAU * np.cumsum(ff) / SR + rng.uniform(0, 0.5)) * np.exp(-t / (ring * d))
    stick = eq(noise(len(t), rng) * np.exp(-t / 0.012), ("bp", 1500 + 8 * f, 0.7))
    return vel * np.tanh(1.3 * (x + 2.2 * slap * stick)) * np.clip((dur - t) / 0.1, 0, 1)


def metal(rng, vel=1.0, f=310, ring=0.5, dur=1.6, modes=14):
    """Struck iron: rails, tanks and sheet of the abandoned works."""
    t = secs(dur)
    x = np.zeros(len(t))
    for k in range(modes):
        ff = f * (1 + 0.92 * k + 0.31 * k ** 1.35) * rng.uniform(0.97, 1.03)
        if ff > 14000:
            break
        x += rng.uniform(0.4, 1.0) / (1 + 0.35 * k) * np.sin(TAU * ff * t + rng.uniform(0, 6)) \
            * np.exp(-t / (ring / (1 + 0.25 * k)))
    x += eq(noise(len(t), rng) * np.exp(-t / 0.008), ("hp", 1800)) * 1.2
    return vel * np.tanh(1.2 * x) * np.clip((dur - t) / 0.1, 0, 1) * 0.6


def hat(rng, vel=1.0, ring=0.035, dur=0.2):
    t = secs(dur)
    x = noise(len(t), rng) + sum(np.sign(np.sin(TAU * f * t)) for f in (5237, 6421, 7813, 9172)) * 0.25
    return vel * 0.5 * eq(x * np.exp(-t / ring), ("hp", 7000), ("lp", 13000)) * np.clip((dur - t) / 0.02, 0, 1)


def boom(rng, vel=1.0, low=31, dur=3.5):
    """A deep impact, felt more than heard."""
    t = secs(dur)
    x = np.sin(TAU * np.cumsum(low + 45 * np.exp(-t / 0.09)) / SR) * np.exp(-t / 0.9)
    x += 0.35 * eq(noise(len(t), rng) * np.exp(-t / 0.25), ("lp", 380))
    return vel * np.tanh(1.7 * x) * np.clip((dur - t) / 0.3, 0, 1)


# ---------------------------------------------------------------- the amplifier


def cabinet(x):
    return eq(x, ("hp", 72, 0.8), ("pk", 115, 1.3, 5), ("pk", 430, 0.9, -5), ("pk", 1600, 1.2, 2), ("pk", 3100, 1.1, 6),
              ("lp", 6000, 0.8), ("lp", 6400, 0.7))


def amplifier(x, gain=22.0):
    """A high-gain guitar amplifier into its cabinet, a clean string signal in."""
    x = x / (np.abs(x).max() + 1e-9)
    x = eq(x, ("hp", 110), ("pk", 850, 0.7, 6))
    x = drive(x, gain, 0.15)
    x = eq(x, ("hp", 60), ("lp", 8500))
    x = drive(x * 1.2, 2.5)
    return cabinet(x)


def lead_guitar(f, amp, rng, gain=13.0):
    """A sustained, overdriven guitar following a pitch line."""
    n = len(f)
    ph = TAU * np.cumsum(f) / SR
    x = np.zeros(n)
    for k in range(1, 30):
        fk = f * k
        if fk.min() > 9000:
            break
        x += abs(np.sin(np.pi * k * 0.14)) / k ** 1.05 * np.sin(k * ph) * (fk < 11000)
    x += eq(noise(n, rng), ("bp", 2500, 0.7)) * 0.03
    y = amplifier(x * (0.25 + 0.75 * amp / (amp.max() + 1e-9)) * (amp > 1e-4), gain)
    return eq(y, ("hp", 220), ("pk", 1100, 1.0, 3)) * np.clip(amp * 6, 0, 1) * (0.6 + 0.4 * amp)


# ---------------------------------------------------------------- rooms and the mix


def room(seconds, rng, damp=3000, predelay=0.02):
    """A stereo impulse response: noise dying over `seconds` (60 dB), the
    highs sooner."""
    n = int((seconds * 1.1 + predelay) * SR)
    t = np.arange(n) / SR
    k = 6.91 / seconds
    out = []
    for _ in range(2):
        low = eq(rng.normal(0, 1, n), ("lp", damp * 0.4)) * np.exp(-k * t)
        mid = eq(rng.normal(0, 1, n), ("hp", damp * 0.4), ("lp", damp)) * np.exp(-1.6 * k * t)
        high = eq(rng.normal(0, 1, n), ("hp", damp)) * np.exp(-3.2 * k * t) * 0.6
        x = low + mid + high
        x = np.concatenate([np.zeros(int(predelay * SR)), x])[:n]
        out.append(x / np.sqrt((x ** 2).sum()))
    return np.stack(out)


def reverb(x, ir):
    """x mono or stereo through a room, stereo, the same length."""
    if x.ndim == 1:
        x = np.stack([x, x])
    n = fastlen(x.shape[1] + ir.shape[1])
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:, :x.shape[1]]


class Mix:
    """A stereo piece of `length` seconds, in named buses."""

    def __init__(self, length):
        self.n = int(length * SR)
        self.bus = {}

    def add(self, bus, at, x, gain=1.0, pan=0.0):
        """x at `at` seconds; pan -1 (left) to 1 (right), for a mono x."""
        b = self.bus.setdefault(bus, np.zeros((2, self.n)))
        i = int(at * SR)
        if x.ndim == 1:
            p = (pan + 1) * np.pi / 4
            x = np.stack([x * np.cos(p), x * np.sin(p)]) * 1.2
        if i < 0:
            x, i = x[:, -i:], 0
        m = min(x.shape[1], self.n - i)
        if m > 0:
            b[:, i:i + m] += gain * x[:, :m]
