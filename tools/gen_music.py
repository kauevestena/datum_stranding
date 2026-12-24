#!/usr/bin/env python3
"""The original soundtrack (specs/soundtrack.md), composed here as data and
played by the instruments of tools/synth.py: no samples and no recordings.

    python3 tools/gen_music.py [PIECE ...]            # content/music/datum/PIECE.ogg
    python3 tools/gen_music.py --out DIR --wav PIECE  # a WAV beside it, to listen to

Dark industrial metal: down-tuned guitars, distorted drums, sequencers and
struck iron under strings, a low choir and a wordless voice, in the Phrygian
dominant and its neighbours. The north-east is a colour in it: the maracatu's
alfaias for toms, and the berimbau's wire. Every melody, riff and rhythm is
this game's own.

Needs numpy, and ffmpeg for the Ogg Vorbis files. The samples are the same
on every run; the encoder's bytes may differ between versions, so the
committed files are pinned by assets/ledger.csv and not rebuilt in CI.
"""
import argparse
import os
import subprocess
import wave

import numpy as np

import synth as sy
from synth import SR, note

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "content", "music", "datum")
LOUDNESS = -16.0   # LUFS, integrated; the quiet pieces ask for less
CEILING = 10 ** (-1.2 / 20)

# ---------------------------------------------------------------- mixing by measurement


def weighted(x):
    """Roughly the ear's weighting of loudness (after ITU-R BS.1770)."""
    return np.stack([sy.eq(c, ("hp", 38, 0.5), ("hs", 1700, 0.7, 4.0)) for c in x])


def loudness(x):
    """Gated loudness in LUFS: 0.4 s blocks, the quiet ones left out."""
    y = weighted(x)
    b = int(0.4 * SR)
    k = y.shape[1] // b
    p = (y[:, :k * b].reshape(2, k, b) ** 2).mean(2).sum(0)
    p = p[p > 1e-7]
    if len(p) == 0:
        return -99.0
    p = p[p > 0.1 * p.mean()]
    return float(-0.691 + 10 * np.log10(p.mean()))


def duck(x, at, depth=0.45, hold=0.16):
    """x dips under each of the times `at`, so the kick has its room."""
    n = x.shape[1]
    g = np.ones(n)
    m = int(hold * 3 * SR)
    curve = 1 - depth * np.exp(-np.arange(m) / SR / hold)
    for s in at:
        i = int(s * SR)
        e = min(n, i + m)
        if i < n:
            g[i:e] = np.minimum(g[i:e], curve[:e - i])
    return x * g


def limit(x, ceiling=CEILING, window=0.004):
    """A look-ahead limiter: the gain falls before each peak arrives."""
    b = int(window * SR)
    k = x.shape[1] // b + 1
    pad = np.zeros((2, k * b))
    pad[:, :x.shape[1]] = x
    peak = np.abs(pad).max(0).reshape(k, b).max(1)
    need = np.minimum(1.0, ceiling / np.maximum(peak, 1e-9))
    wide = np.minimum.reduce([np.roll(need, s) for s in range(-3, 4)])
    g = wide.copy()
    for i in range(1, k):                       # recovers over about 80 ms
        g[i] = min(wide[i], g[i - 1] + (1 - g[i - 1]) * 0.05)
    c = (np.arange(k) + 0.5) * b
    y = x * np.interp(np.arange(x.shape[1]), c, g)
    return np.clip(y, -ceiling, ceiling)


DUCKED = {"bass": 0.5, "guitar": 0.18, "seq": 0.55, "growl": 0.55, "pad": 0.5, "strings": 0.3, "clean": 0.3}


def master(mix, levels, sends, rng, kicks=(), wet=2.6, fade=0.0, target=LOUDNESS, grit=()):
    """Every bus brought to its level (LUFS, relative to the piece), its send
    to the room added, then the whole made loud, limited and levelled. The
    buses in grit are crushed first, as a drum bus through a hot desk."""
    hall = sy.room(wet, rng)
    total, send = np.zeros((2, mix.n)), np.zeros((2, mix.n))
    for name, x in mix.bus.items():
        if name in grit:
            x = np.tanh(x * 10 ** ((-9 - loudness(x)) / 20))
        x = x * 10 ** ((levels[name] - loudness(x)) / 20)
        if name in DUCKED and len(kicks):
            x = duck(x, kicks, DUCKED[name])
        total += x
        send += x * sends.get(name, 0.0)
    total += sy.reverb(np.stack([sy.eq(c, ("hp", 130)) for c in send]), hall)
    total = np.stack([sy.eq(c, ("hp", 26), ("pk", 320, 0.8, -1.5), ("hs", 9000, 0.7, 1.5)) for c in total])
    for _ in range(3):                          # to the loudness, through the limiter
        total = total * 10 ** ((target - loudness(total)) / 20)
        total = limit(np.tanh(total * 0.9) / 0.9)
    if fade:
        m = int(fade * SR)
        total[:, -m:] *= np.linspace(1, 0, m) ** 1.5
    total[:, :64] *= np.linspace(0, 1, 64)
    return total


# ---------------------------------------------------------------- playing


class Band:
    """The players, on a grid of sixteenths."""

    def __init__(self, seed, bpm, bars, tail=4.0, beats=4):
        self.rng = np.random.default_rng(seed)
        self.beat = 60.0 / bpm
        self.six = self.beat / 4
        self.bar = self.beat * beats
        self.per = beats * 4
        self.mix = sy.Mix(bars * self.bar + tail)
        self.kicks = []
        self.cache = {}

    def at(self, bar, six=0.0):
        return bar * self.bar + six * self.six

    def human(self, ms=5):
        return self.rng.normal(0, ms / 1000)

    def one(self, key, make, takes=4):
        """One of a few takes of the same stroke, so none repeats exactly."""
        k = (key, int(self.rng.integers(takes)))
        if k not in self.cache:
            self.cache[k] = make()
        return self.cache[k]

    # drums: patterns are strings of sixteenths, X loud, x middling, o soft

    def drum(self, what, bar, pattern, bars=1, gain=1.0, pan=0.0):
        vel = {"X": 1.0, "x": 0.72, "o": 0.42}
        for b in range(bars):
            for i, c in enumerate(pattern):
                if c not in vel:
                    continue
                machine = what in ("kick", "snare", "tick", "hat")
                t = self.at(bar + b, i) + (0 if machine else self.human(3))
                v = vel[c] * gain * self.rng.uniform(0.93, 1.05)
                r = self.rng
                make = {
                    "kick": lambda: sy.machine_kick(r), "snare": lambda: sy.gated_snare(r), "tick": lambda: sy.tick(r),
                    "ghost": lambda: sy.snare(r, 1, 210, 0.16),
                    "alfaia": lambda: sy.skin(r, 1, 82, 0.42, 0.45), "alfaia2": lambda: sy.skin(r, 1, 64, 0.50, 0.40),
                    "hat": lambda: sy.hat(r), "open": lambda: sy.hat(r, 1, 0.16, 0.5),
                    "anvil": lambda: sy.metal(r, 1, 410, 0.35), "rail": lambda: sy.metal(r, 1, 170, 0.9, 2.4),
                    "sheet": lambda: sy.metal(r, 1, 95, 1.4, 3.0, 26), "boom": lambda: sy.boom(r),
                }[what]
                bus = {"kick": "kick", "snare": "snare", "ghost": "snare", "hat": "hat", "open": "hat", "tick": "tick",
                       "boom": "boom", "anvil": "metal", "rail": "metal", "sheet": "metal"}.get(what, "toms")
                if what == "kick":
                    self.kicks.append(t)
                self.mix.add(bus, t, self.one(what, make) * v, 1.0, pan)

    def riff(self, bar, notes, times=1, length=1, bass=True, gain=1.0, fifth=True):
        """Four guitars, two a side, each its own take, gated tight between
        the notes, and the bass.
        notes: (sixteenth, sixteenths, midi, 'm' muted, 'o' open or 's' single)."""
        end = length * self.per
        for take, (pan, amp) in enumerate(((-1.0, 26.0), (1.0, 26.0), (-0.75, 15.0), (0.75, 15.0))):
            n = int((end * self.six + 1.2) * SR)
            di, gate = np.zeros(n), np.zeros(n)
            for s, d, m, how in notes:
                x = self.string(m, d, how, fifth, take)
                i = int(max(0, s * self.six + self.human(3)) * SR)
                e = min(n, i + len(x))
                di[i:e] += x[:e - i]
                gate[i:min(n, i + int(d * self.six * (0.80 if how == "m" else 0.98) * SR))] = 1
            k = np.hanning(int(0.006 * SR))
            wet = sy.amplifier(di, amp) * np.convolve(gate, k / k.sum(), "same") * gain * (1.0 if take < 2 else 0.7)
            for k in range(times):
                self.mix.add("guitar", self.at(bar + k * length) + 0.004 * take, wet, 1.0, pan)
        if bass:
            di = np.zeros(int((end * self.six + 0.6) * SR))
            for s, d, m, how in notes:
                n = d * self.six * (0.55 if how == "m" else 0.95)
                x = self.one(("bass", m, d, how), lambda: sy.string(m - 12, n + 0.05, self.rng, 1.15, 1.8, 0.2), 1)
                i = int(s * self.six * SR)
                e = min(len(di), i + len(x))
                di[i:e] += x[:e - i]
            low = sy.eq(di, ("lp", 220)) * 1.4 + 0.5 * sy.eq(sy.drive(di * 0.8, 12), ("hp", 200), ("pk", 900, 1, 4), ("lp", 3800))
            for k in range(times):
                self.mix.add("bass", self.at(bar + k * length), low)

    def string(self, m, d, how, fifth, take):
        m = m + (-0.035, 0.03, 0.055, -0.05)[take]    # no two takes are tuned alike
        dur = d * self.six * (1.0 if how == "m" else 0.97)

        def make():
            damp = 3.2 if how == "m" else 0.0
            x = sy.string(m, dur, self.rng, 1.1, 3.0, 0.11, damp=damp)
            if fifth and how != "s":
                x = x + 0.85 * sy.string(m + 7.02, dur, self.rng, 1.1, 2.8, 0.12, damp=damp)
                x = x + 0.6 * sy.string(m + 12.04, dur, self.rng, 1.0, 2.5, 0.12, damp=damp)
            return x * (0.8 if how == "m" else 1.0)
        return self.one(("gtr", m, d, how, fifth, take), make, 3)

    def sing(self, how, bar, notes, bus="lead", gain=1.0, pan=0.0, up=0, echo=None, **kw):
        """A melody by the lead guitar or a voice. notes in beats; echo: the
        repeats' time in sixteenths."""
        notes = [(s, d, m + up, *r) for s, d, m, *r in notes]
        f, a = sy.line(notes, self.beat, self.rng, **{k: kw.pop(k) for k in ("glide", "vib", "vib_hz") if k in kw})
        x = {"lead": sy.lead_guitar, "voice": sy.voice}[how](f, a, self.rng, **kw)
        self.mix.add(bus, self.at(bar), x, gain, pan)
        if echo:
            self.mix.add(bus, self.at(bar), sy.echo(x, echo * self.six, 0.35, 4) - np.pad(np.stack([x, x]), ((0, 0),
                         (0, int(echo * self.six * SR) * 4))), 0.8 * gain)

    def wire(self, bar, notes, ring=0.7, buzz=0.5, gain=1.0, pan=0.0):
        """The berimbau. notes: (sixteenth, midi, velocity)."""
        for s, m, v in notes:
            x = self.one(("wire", m, ring), lambda: sy.berimbau(m, ring, self.rng, 1.0, buzz=buzz), 3)
            self.mix.add("wire", self.at(bar, s) + self.human(6), x, gain * v, pan)

    def clean(self, bar, notes, ring=3.0, gain=1.0, pan=0.0, echo=3):
        """An undistorted guitar with repeats. notes: (sixteenth, midi, velocity)."""
        for s, m, v in notes:
            def make():
                x = sy.string(m, ring, self.rng, 0.95, 3.2, 0.21) + 0.7 * sy.string(m + 0.07, ring, self.rng, 0.95, 3.0, 0.17)
                x = sy.eq(sy.drive(x * 0.5, 1.6), ("hp", 120), ("pk", 380, 1, -3), ("pk", 2400, 1, 4), ("lp", 5200))
                return sy.echo(x, echo * self.six, 0.42, 5)
            self.mix.add("clean", self.at(bar, s) + self.human(4), self.one(("clean", m, ring, echo), make, 2), gain * v)

    def seq(self, bar, steps, bars=1, opens=(1800, 1800), env=0.07, gain=1.0, pan=0.0, length=1.0, grit=2.5):
        """The sequencer: a note name a sixteenth, '.' a rest, '*' before a
        name an accent; the filter goes from opens[0] to opens[1] over the bars."""
        steps = steps.split()
        total = bars * self.per
        for i in range(total):
            what = steps[i % len(steps)]
            if what == ".":
                continue
            hard = what[0] == "*"
            m = note(what.lstrip("*"))
            fc = opens[0] * (opens[1] / opens[0]) ** (i / total) * (1.6 if hard else 1.0)
            fc = 2 ** (round(np.log2(fc) * 4) / 4)
            x = self.one(("seq", m, fc, env, length, grit), lambda: sy.pulse(m, self.six * length, self.rng, fc, env, 0.9, grit), 2)
            self.mix.add("seq", self.at(bar, i), x, gain * (1.0 if hard else 0.7), pan)

    def into(self, bar, bars=1.0, gain=1.0, midi=38):
        """A riser and a sheet of iron played backwards, ending on the bar."""
        x = sy.riser(bars * self.bar, self.rng, midi)
        self.mix.add("fx", self.at(bar) - bars * self.bar, x, gain)
        y = sy.backwards(sy.metal(self.rng, 1, 95, 1.0, 2.2, 26))
        self.mix.add("fx", self.at(bar) - 2.2, y, 0.8 * gain, 0.3)


def N(text):
    """A melody from text: 'beats:NOTE[/velocity][ornament]' in order, '-' a rest."""
    out, t = [], 0.0
    for tok in text.split():
        d, n = tok.split(":")
        d = float(d)
        orn = ""
        while n[-1] in "mutf" and n[0] != "-":
            orn, n = n[-1] + orn, n[:-1]
        if n[0] != "-":
            v = 0.85
            if "/" in n:
                n, v = n.split("/")
            out.append((t, d * 0.98, note(n), float(v), orn))
        t += d
    return out


def third(notes, root, scale=(0, 1, 4, 5, 7, 8, 10)):
    """The same melody a third higher in the mode on `root`."""
    out = []
    for s, d, m, *r in notes:
        o, k = divmod(m - root, 12)
        i = min(range(7), key=lambda j: abs(scale[j] - k)) + 2
        out.append((s, d, root + 12 * (o + i // 7) + scale[i % 7], *r))
    return out


def G(text):
    """A guitar line: 'start+length:NOTE.how' in sixteenths."""
    out = []
    for tok in text.split():
        when, what = tok.split(":")
        s, d = when.split("+")
        n, how = what.split(".")
        out.append((float(s), float(d), note(n), how))
    return out


# ---------------------------------------------------------------- the pieces

# The game's own theme: the bearing, a rise of a semitone that opens to the
# major third and falls back; first heard at the title, then under everything.
BEARING = ("1.5:D4/0.8 0.5:Eb4 1:F#4m 0.5:G4 0.5:F#4  1.5:Eb4 0.5:D4 0.5:C4 1.5:D4u"
           "  1.5:A4u 0.5:Bb4 0.5:A4 0.5:G4 1:F#4m  0.5:G4 0.5:F#4 1:Eb4 2:D4f")
ANSWER = ("1:A4u 0.5:C5 0.5:Bb4 1:A4m 0.5:G4 0.5:A4  1.5:Bb4 0.5:A4 0.5:G4 0.5:F#4 1:G4"
          "  1:F#4m 0.5:G4 0.5:A4 1:Eb4 0.5:F#4 0.5:Eb4  0.75:D4 0.25:C4 3:D4f")


# Kauê's: the bearing turned upside down, falling where it rises. The two are
# written to sound together, and do in the duel and at the end.
FALLING = ("1.5:D4 0.5:C4 1:Bb3m 0.5:A3 0.5:Bb3  1.5:C4 0.5:D4 0.5:Eb4 1.5:D4u"
           "  1.5:F#3u 0.5:G3 0.5:F#3 0.5:Eb3 1:D3m  0.5:Bb3 0.5:A3 1:C4 2:D4f")


# The four bars under either or both: (bar, bars, chord).
UNDER = [(0, 1, "D3 A3 D4"), (1, 0.5, "C3 G3 Eb4"), (1.5, 0.5, "D3 A3 D4"), (2, 1, "D3 A3 F#4"), (3, 0.5, "C3 G3 Eb4"), (3.5, 0.5, "D3 A3 D4")]


def slower(notes, k=2):
    return [(s * k, d * k, *r) for s, d, *r in notes]


def held(b, bus, chords, attack=0.3, release=0.8, vowel="o", bright=2600, gain=1.0):
    """Chords for the strings or the choir: (bar, bars, 'D2 A2 D3')."""
    for bar, bars, names in chords:
        ms, dur = [note(n) for n in names.split()], bars * b.bar + release * 0.6
        x = (sy.strings(ms, dur, b.rng, attack, release, 4, bright) if bus == "strings"
             else sy.choir(ms, dur, b.rng, vowel, 3, attack, release))
        b.mix.add(bus, b.at(bar), x, gain)


def drone(b, bars, notes, fade=5):
    for m, g, cutoff in notes:
        x = sy.pad(note(m), b.at(bars), b.rng, cutoff)
        b.mix.add("pad", 0, x * sy.adsr(x.shape[1], fade, 1, 1, fade + 1), g)


def crepusculo():
    """Crepúsculo (the title): dusk comes down on the last satellites."""
    b = Band(1101, 84, 36, 0.5)
    r, mix = b.rng, b.mix
    for m, g in ((26, 1.0), (38, 0.6), (45, 0.3)):
        x = sy.pad(m, b.at(35), r, 420)
        mix.add("pad", 0, x * sy.adsr(x.shape[1], 4, 1, 1, 6), g)
    # The machine wakes: one note, its filter opening, and a voice far off.
    low = "*D2 D2 D2 D2 *Eb2 D2 D2 D2 *D2 D2 D2 *C2 D2 D2 *Eb2 D2"
    b.seq(0, low, 6, (140, 700), gain=0.9)
    b.seq(6, low, 4, (700, 2600))
    b.drum("boom", 0, "X")
    b.drum("rail", 0, "X", pan=-0.4)
    b.sing("voice", 1, N("3:A3/0.6u 1:Bb3 2:A3m 1:G3 1:F#3  1:G3 0.5:F#3 0.5:Eb3 5:D3f"), "voice", 1.0, 0.0,
           echo=6, vowels="oaoe", vib=0.35, glide=0.09)
    arp = [(0, "D3", 1), (3, "A3", .7), (6, "Eb4", .8), (10, "F#3", .7)]
    arp2 = [(0, "C3", 1), (3, "G3", .7), (6, "Eb4", .8), (10, "Bb3", .7)]
    for bar in list(range(2, 10)) + list(range(28, 34)):
        b.clean(bar, [(s, note(n), v) for s, n, v in (arp2 if bar % 4 == 3 else arp)])
    for bar in range(4, 10):
        b.drum("kick", bar, "X.....x........." if bar < 8 else "X.....x...X..x..", gain=0.8)
        b.drum("tick", bar, "..o.o..o..o.o.oo", pan=0.5)
        if bar >= 6:
            b.drum("hat", bar, "x.o.x.o.x.o.x.oo", pan=0.15)
            b.drum("ghost", bar, "....x.......x..o", gain=0.6)
    b.sing("voice", 6, N(BEARING), "voice", 1.0, -0.1, echo=6, vowels="aoae", scale=1.05)
    b.into(10, 2)
    b.drum("alfaia", 9, "........x.xxXxXX", pan=-0.3)
    b.drum("alfaia2", 9, "........x.xxXxXX", pan=0.3)
    # The weight comes down.
    heavy = G("0+4:D2.o 4+1:D2.m 5+1:D2.m 6+2:D2.m 8+3:Eb2.o 11+1:D2.m 12+1:D2.m 13+1:D2.m 14+2:C2.o "
              "16+4:D2.o 20+1:D2.m 21+1:D2.m 22+2:D2.m 24+4:F#2.o 28+4:Eb2.o")
    turn = G("0+4:G2.o 4+1:G2.m 5+1:G2.m 6+2:G2.m 8+4:F#2.o 12+4:G2.o 16+4:Eb2.o 20+1:Eb2.m 21+1:Eb2.m 22+2:Eb2.m 24+8:D2.o")
    for bar in (10, 14, 18, 22):
        b.riff(bar, heavy, 1, 2)
        b.riff(bar + 2, turn, 1, 2)
        b.drum("boom", bar, "X")
        b.drum("sheet", bar, "x", pan=0.4)
    high = "D3 D3 *A3 D3 Eb3 D3 *Bb3 D3 D3 *F#3 D3 G3 *A3 D3 *Eb3 D3"
    for bar in range(10, 26):
        b.drum("kick", bar, "X...xxX.X..x..x." if bar % 2 == 0 else "X...xxX.X.......")
        b.drum("snare", bar, "....X.......X..." if bar < 18 else "....X..o....X.oo")
        b.drum("hat", bar, "x.xxx.xxx.xxx.xx", pan=0.15)
        b.drum("tick", bar, "o..o.oo.o..o.o.o", pan=-0.5)
        b.drum("anvil", bar, "............x..." if bar % 2 else "..........o.....", pan=-0.5)
        if bar % 4 == 3:
            b.drum("alfaia", bar, "........x.xxXxXX", pan=-0.35)
            b.drum("alfaia2", bar, "........x.x.X.XX", pan=0.35)
    b.seq(10, high, 8, (900, 2200), gain=0.8, pan=0.2)
    b.seq(18, high, 8, (2200, 4500), gain=0.9, pan=0.2)
    b.sing("lead", 10, N(BEARING), "lead", 1.0, 0.1, echo=6)
    b.sing("lead", 14, N(ANSWER), "lead", 1.0, 0.1, echo=6)
    for bar, tune in ((18, BEARING), (22, ANSWER)):
        b.sing("lead", bar, N(tune), "lead", 1.0, 0.35, echo=6)
        b.sing("lead", bar, third(N(tune), 62), "lead", 0.7, -0.35)
        b.sing("voice", bar, N(tune), "voice", 1.0, -0.05, vowels="aoae", scale=1.05)
    b.into(18, 1, 0.8)
    for bar, chord in ((10, "D2 A2 D3"), (12, "G2 D3 G3"), (13, "Eb2 Bb2 Eb3"), (14, "D2 A2 D3"), (16, "G2 D3 G3"),
                       (17, "Eb2 Bb2 D3"), (18, "D2 A2 F#3"), (20, "G2 D3 Bb3"), (21, "Eb2 Bb2 G3"),
                       (22, "D2 A2 F#3"), (24, "G2 D3 Bb3"), (25, "Eb2 Bb2 G3")):
        bars = 2 if bar in (10, 14, 18, 22) else 1
        names = [note(x) for x in chord.split()]
        mix.add("strings", b.at(bar), sy.strings([m + 12 for m in names[:2]] + names[2:], bars * b.bar, r, 0.10, 0.3), 1)
        if bar >= 14:
            mix.add("choir", b.at(bar), sy.choir([names[1], names[2]], bars * b.bar + 0.6, r, "o" if bar < 18 else "a", 3), 1)
    # What is left: the last chord, the growl falling, the machine closing.
    b.drum("boom", 26, "X")
    b.drum("sheet", 26, "X", pan=-0.3)
    b.drum("kick", 26, "X")
    b.riff(26, G("0+30:D2.o"), 1, 2)
    mix.add("growl", b.at(26), sy.growl(38, 2 * b.bar, r, 120, 1500, 0, 3.0, 12))
    b.seq(27, low, 7, (1600, 130), gain=0.8)
    mix.add("strings", b.at(26), sy.strings([note("D3"), note("A3"), note("Eb4")], 2.6 * b.bar, r, 0.3, 2.5, 4, 1500), 0.8)
    mix.add("choir", b.at(26), sy.choir([note("D3"), note("A3")], 2.6 * b.bar, r, "u", 4, 0.8, 2.5), 0.8)
    b.sing("voice", 29, N("2:F#3/0.6u 1:G3 1:F#3m 1:Eb3 1:C3 6:D3f"), "voice", 0.8, echo=6, vowels="oaou", vib=0.35, glide=0.09)
    levels = {"pad": -25, "clean": -22, "voice": -18, "lead": -16, "kick": -17, "snare": -16.5, "toms": -20, "hat": -28,
              "tick": -31, "metal": -25, "boom": -20, "guitar": -12, "bass": -17.5, "strings": -20.5, "choir": -21, "seq": -20,
              "growl": -21, "fx": -23}
    sends = {"voice": .7, "clean": .35, "lead": .22, "snare": .15, "toms": .2, "metal": .6, "choir": .6, "strings": .35,
             "boom": .3, "guitar": .03, "hat": .08, "tick": .4, "seq": .06, "fx": .3, "growl": .1}
    return master(mix, levels, sends, r, b.kicks, 3.0, fade=5.0, grit=("kick", "snare", "toms"))


def casca():
    """Casca (combat): the shell. The creatures have seen the Surveyor."""
    b = Band(2203, 138, 50, 3.0)
    r, mix = b.rng, b.mix
    A = G("0+1:B1.m 1+1:B1.m 2+2:C2.o 4+1:B1.m 6+1:B1.m 7+1:B1.m 8+2:D#2.o 10+1:B1.m 11+1:B1.m 12+3:C2.o 15+1:B1.m "
          "16+1:B1.m 17+1:B1.m 18+2:C2.o 20+1:B1.m 22+1:B1.m 23+1:B1.m 24+2:F#2.o 26+2:E2.o 28+2:D#2.o 30+2:C2.o")
    V = G("0+3:B1.o 3+1:B1.m 6+1:B1.m 7+1:B1.m 10+2:C2.o 14+1:B1.m 15+1:B1.m "
          "16+3:B1.o 19+1:B1.m 22+1:B1.m 23+1:B1.m 26+2:G2.o 28+4:F#2.o")
    H = G("0+6:B1.o 6+1:B1.m 7+1:B1.m 8+5:C2.o 13+1:B1.m 14+1:B1.m 15+1:B1.m 16+6:B1.o 22+2:G2.o 24+4:F#2.o 28+4:D#2.o")
    kickA = ("XX..X.XX..XXx..X", "XX..X.XX..X.x.X.")
    kickV = ("X..x..XX..X...XX", "X..x..XX..X.X...")
    double = ("XxxxXxxxXxxxXxxx", "XxxxXxxxXxXxXxXx")
    step = "*B2 B1 B1 *C3 B1 B1 *B2 B1 *D#3 B1 *C3 B1 B2 *A2 B1 *C3"
    step2 = "*B2 B1 *F#3 B1 *E3 B1 *D#3 B1 *C3 B1 *D#3 B1 *C3 B1 *B2 *A2"

    def groove(bar, bars, kick, snare="....X..o.o..X..o", ride="x.xxx.xxx.xxx.xx"):
        for i in range(bars):
            b.drum("kick", bar + i, kick[i % 2])
            b.drum("snare", bar + i, snare.replace("o", "."))
            b.drum("ghost", bar + i, "".join(c if c == "o" else "." for c in snare))
            b.drum("hat", bar + i, ride, pan=0.2, gain=0.8)
            b.drum("tick", bar + i, "o.oo.o.oo.oo.o.o", pan=-0.5)
            b.drum("anvil", bar + i, "......x...x....." if i % 2 else "......x.......x.", pan=0.55, gain=0.7)

    def fill(bar):
        b.drum("alfaia", bar, "........xxXxxXxX", pan=-0.5)
        b.drum("alfaia2", bar, "........X.xXX.XX", pan=0.5)
        b.drum("snare", bar, "..........x.xxXX", gain=0.9)

    # 0: seen. One blow, then the machine and the wire.
    b.riff(0, G("0+14:B1.o"), 1, 1)
    b.drum("boom", 0, "X")
    b.drum("sheet", 0, "X", pan=-0.4)
    b.drum("kick", 0, "X")
    b.seq(0, step, 4, (500, 2800))
    wire = [(0, note("B2"), 1), (3, note("C3"), .9), (6, note("B2"), .7), (8, note("B2"), .9), (11, note("C3"), .9)]
    for bar in (1, 2, 3, 24, 25, 26):
        b.wire(bar, wire, pan=-0.2)
    for bar in range(1, 4):
        b.drum("kick", bar, "X..x..X...X..x..")
        b.drum("ghost", bar, "....x..o.o..x..o")
        b.drum("hat", bar, "x.xxx.xxx.xxx.xx", pan=0.2, gain=0.8)
    b.into(4, 2)
    fill(3)
    # 4: the riff. 12: the lead over it, the strings running.
    b.riff(4, A, 8, 2)
    groove(4, 16, kickA)
    b.seq(4, step, 16, (1400, 2800), gain=0.8, pan=-0.15)
    THEME = ("1.5:F#4u 0.5:G4 1:F#4m 0.5:E4 0.5:D#4  2:E4 1:D#4 1:C4  1.5:D#4u 0.5:E4 1:F#4m 0.5:A4 0.5:G4  2.5:F#4t 1.5:B3")
    CLOSE = ("1:B4u 0.5:C5 0.5:B4 1:A4m 1:G4  1.5:A4 0.5:G4 1:F#4 1:E4  1:G4u 0.5:F#4 0.5:E4 1:D#4m 1:E4"
             "  0.5:F#4 0.5:E4 0.5:D#4 0.5:C4 2:B3f")
    b.sing("lead", 12, N(THEME), "lead", 1.0, 0.1, echo=3)
    b.sing("lead", 16, N(CLOSE), "lead", 1.0, 0.1, echo=3)
    for bar in (4, 12):
        b.drum("boom", bar, "X")
        b.drum("sheet", bar, "X", pan=0.4)
    fill(11)
    fill(19)
    run = "B2 B2 F#3 B2 C4 B2 F#3 B2 D#4 B2 C4 B2 F#3 B2 A3 B2".split()
    run2 = "B2 B2 G3 B2 C4 B2 G3 B2 E4 B2 D#4 B2 C4 B2 A3 B2".split()
    for bar in list(range(12, 20)) + list(range(36, 44)):
        for i, nm in enumerate(run if bar % 4 < 2 else run2):
            x = b.one(("run", nm), lambda: sy.strings([note(nm)], b.six * 1.05, r, 0.012, 0.03, 4, 3600), 2)
            mix.add("strings", b.at(bar, i) + b.human(3), x, 1.0 if i % 4 == 0 else 0.7)
    # 20: holes in the riff, the growl and the choir's blows in them.
    b.riff(20, V, 4, 2)
    groove(20, 8, kickV, "....X.....o.X.o.")
    b.seq(20, step2, 8, (1800, 5200))
    for bar in range(20, 28):
        for s, d, m in ((4, 2, 23), (8, 2, 24), (12, 2, 23)) if bar % 2 == 0 else ((4, 2, 23), (8, 2, 31)):
            x = b.one(("growl", m, d), lambda: sy.growl(m + 12, d * b.six, r, 250, 3200, 1 / (d * b.six), 4.0), 2)
            mix.add("growl", b.at(bar, s), x)
    for bar, chord in ((20, "B2 F#3"), (22, "C3 G3"), (24, "B2 F#3 D#4"), (26, "C3 E3 G3"), (27, "D#3 F#3 A3")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 1.3, r, "a", 4, 0.05, 0.5))
        b.drum("boom", bar, "x")
    b.drum("snare", 27, "x.x.x.x.xxxxXXXX", gain=0.8)
    b.into(28, 2)
    # 28: half the speed, twice the weight.
    b.riff(28, H, 4, 2)
    for bar in range(28, 36):
        b.drum("kick", bar, "X.....xxX....xxx" if bar % 2 == 0 else "X.....x.X...X...")
        b.drum("snare", bar, "........X.......")
        b.drum("open", bar, "x...x...x...x...", pan=0.2, gain=0.7)
        b.drum("rail", bar, "....x......." if bar % 2 else "............x...", pan=-0.5, gain=0.6)
        b.drum("tick", bar, "oo.o.oo.oo.o.ooo", pan=0.5)
    for bar in range(28, 36, 2):
        mix.add("growl", b.at(bar), sy.growl(35, 2 * b.bar, r, 140, 2600, 1 / b.beat if bar % 4 else 0.5 / b.beat, 3.5), 0.8)
    for bar, chord in ((28, "B2 F#3 B3"), (30, "B2 G3 B3"), (32, "C3 G3 C4"), (34, "B2 F#3 D#4")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 2 * b.bar + 0.4, r, "a", 4, 0.25, 0.6))
    b.drum("boom", 28, "X")
    b.drum("boom", 32, "X")
    b.sing("voice", 29, N("3:F#4u 1:G4 2:F#4m 1:E4 1:D#4  2:E4t 1:D#4 1:C4 4:B3f"), "voice", 1.0, 0.0, echo=6, vowels="aeoa", vib=0.4)
    fill(35)
    b.into(36, 1)
    # 36: everything.
    b.riff(36, A, 4, 2)
    groove(36, 8, double)
    b.seq(36, step2, 8, (2600, 6000), gain=0.8, pan=-0.15)
    b.drum("boom", 36, "X")
    b.drum("sheet", 36, "X", pan=-0.4)
    for bar, tune in ((36, THEME), (40, CLOSE)):
        b.sing("lead", bar, N(tune), "lead", 1.0, 0.35, up=0, echo=3)
        b.sing("lead", bar, third(N(tune), 59), "lead", 0.8, -0.35)
        b.sing("voice", bar, N(tune), "voice", 0.8, 0.0, vowels="aoea")
    fill(43)
    # 44: the blows it ends on.
    hits = G("0+3:B1.o 3+3:B1.o 6+2:C2.o 8+3:B1.o 11+3:B1.o 14+2:D#2.o 16+3:B1.o 19+3:B1.o 22+2:G2.o 24+4:F#2.o 28+4:C2.o")
    b.riff(44, hits, 2, 2)
    for bar in range(44, 48):
        b.drum("kick", bar, "X..X..X.X..X..X.")
        b.drum("snare", bar, "X..X..X.X..X..X.", gain=0.7)
        b.drum("alfaia", bar, "X..X..X.X..X..X.", pan=-0.4)
        b.drum("anvil", bar, "X..X..X.X..X..X.", pan=0.5)
    b.seq(44, step, 4, (6000, 1200), gain=0.8)
    b.riff(48, G("0+16:B1.o"), 1, 1)
    mix.add("growl", b.at(48), sy.growl(35, 2 * b.bar, r, 100, 1800, 0, 3.5, 12))
    for what in ("kick", "boom", "sheet"):
        b.drum(what, 48, "X")
    levels = {"wire": -21, "voice": -18, "lead": -15, "kick": -15.5, "snare": -15.5, "toms": -19, "hat": -27, "tick": -30,
              "metal": -24, "boom": -22, "guitar": -10.5, "bass": -17.5, "strings": -19, "choir": -19, "seq": -18.5,
              "growl": -17, "fx": -22}
    sends = {"voice": .45, "wire": .3, "lead": .15, "snare": .08, "toms": .12, "metal": .3, "choir": .35, "strings": .15,
             "boom": .2, "guitar": .02, "hat": .04, "tick": .2, "seq": .04, "fx": .2}
    return master(mix, levels, sends, r, b.kicks, 1.7, fade=2.5, target=-14.5,
                  grit=("kick", "snare", "toms", "metal"))


def nevoa():
    """Névoa (the field): fog between the marks, and something walking in it."""
    b = Band(3307, 60, 38, 0.5)
    r, mix = b.rng, b.mix
    L = b.at(38)
    for m, g, c in ((26, 1.0, 300), (33, 0.5, 380), (38, 0.5, 500), (39, 0.16, 700)):
        x = sy.pad(m, L, r, c)
        x *= sy.adsr(x.shape[1], 6, 1, 1, 7) * (0.7 + 0.3 * sy.drift(x.shape[1], 0.12, r))
        mix.add("pad", 0, x, g)
    # The wind: a band of noise that never settles.
    n = int(L * SR)
    for side in (-1, 1):
        w = sy.sweep_lp(sy.eq(sy.noise(n, r), ("hp", 180)), 420 * 2 ** sy.drift(n, 0.25, r, 1.3), 3)
        mix.add("wind", 0, w * (0.55 + 0.45 * sy.drift(n, 0.2, r)) * sy.adsr(n, 5, 1, 1, 6), 1, side * 0.8)
    # A machine left running somewhere, its heart and its relays.
    for bar in range(4, 34):
        if bar % 8 != 7:
            b.drum("kick", bar, "x..o............", gain=0.8)
        if bar % 4 != 1:
            b.drum("tick", bar, ("..o....o.o......", "......o....oo...", "o.........o..o..")[bar % 3], pan=0.6 if bar % 2 else -0.6)
    low = "D2 . D2 . . Eb2 . D2 . . D2 . C2 . . ."
    b.seq(10, low, 8, (130, 420), 0.10, grit=1.5)
    b.seq(18, low, 8, (420, 900), 0.10, grit=1.5)
    b.seq(26, low, 6, (900, 130), 0.10, grit=1.5)
    # Iron answering from the works, near and far, some of it backwards.
    for bar, s, what, p, v in ((2, 5, "rail", -.7, .5), (7, 9, "sheet", .6, .6), (11, 2, "anvil", .8, .3), (15, 6, "rail", .5, .6),
                               (19, 11, "sheet", -.6, .8), (22, 3, "anvil", -.8, .3), (26, 8, "rail", .7, .6), (31, 4, "sheet", -.4, .5)):
        b.drum(what, bar, "." * s + "x", gain=v, pan=p)
        y = sy.backwards(sy.metal(r, 1, 95, 1.4, 3.0, 26))
        mix.add("metal", b.at(bar, s) - 3.0, y, 0.5 * v, -p)
    # Guitars bowed by nothing: distorted chords turned round, swelling.
    for bar, name in ((8, "D2"), (13, "Eb2"), (21, "D2"), (24, "Bb1"), (29, "D2")):
        for p in (-0.8, 0.8):
            di = sy.string(note(name), 7.0, r, 1.0, 4.0, 0.13) + 0.8 * sy.string(note(name) + 7.02, 7.0, r, 1.0, 4.0, 0.12)
            mix.add("guitar", b.at(bar), sy.backwards(sy.amplifier(di, 16.0) * np.exp(-sy.secs(7.0) / 2.2)), 1, p)
    # The clean guitar: the theme in fragments, as if remembered.
    frag = {4: [(0, "D3", .9), (6, "Eb4", .7), (10, "D4", .6)], 6: [(0, "A2", .8), (5, "F#3", .6), (9, "G3", .6), (12, "F#3", .5)],
            9: [(0, "D3", .9), (4, "C4", .6), (8, "Bb3", .6), (12, "F#3", .7)], 13: [(0, "G2", .8), (6, "D4", .7), (9, "Eb4", .7), (14, "D4", .5)],
            17: [(0, "D3", .9), (3, "A3", .5), (6, "Eb4", .7), (10, "F#4", .7)], 20: [(0, "Bb2", .8), (6, "D4", .6), (11, "C4", .6)],
            24: [(0, "D3", .9), (6, "Eb4", .7), (10, "D4", .6)], 28: [(0, "A2", .8), (5, "F#3", .6), (9, "Eb3", .6)], 32: [(0, "D3", .8)]}
    for bar, notes in frag.items():
        b.clean(bar, [(s, note(m), v) for s, m, v in notes], 4.0)
    b.sing("voice", 18, N("3:D4/0.6u 1:Eb4 2:D4m 1:C4 1:Bb3  1:C4 1:Bb3 5:A3f"), "voice", 1.0, -0.2, echo=6, vowels="oaeo", vib=0.4, glide=0.1)
    # Low strings and a breath of choir as it nears.
    for bar, bars, chord in ((14, 4, "D2 A2"), (18, 4, "Bb1 F2 D3"), (22, 3, "Eb2 Bb2"), (25, 5, "D2 A2 Eb3")):
        mix.add("strings", b.at(bar), sy.strings([note(c) for c in chord.split()], bars * b.bar, r, 3.0, 3.0, 4, 1100))
    for bar, chord in ((16, "D3 Eb3"), (24, "D3 Ab3")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 9, r, "u", 4, 3.0, 4.0))
    b.drum("boom", 14, "x")
    b.drum("boom", 25, "x")
    levels = {"pad": -18, "wind": -28, "kick": -24, "tick": -33, "metal": -27, "clean": -20, "voice": -25, "strings": -22,
              "choir": -26, "boom": -23, "seq": -23, "guitar": -24}
    sends = {"pad": .1, "wind": .2, "kick": .3, "tick": 1.0, "metal": 1.0, "clean": .5, "voice": 1.0, "strings": .4,
             "choir": .8, "boom": .4, "seq": .25, "guitar": .6}
    return master(mix, levels, sends, r, b.kicks, 5.0, fade=5.0, target=-20.0)


def refugio():
    """Refúgio (the refuge): the clearing holds, for now."""
    b = Band(4409, 66, 34, 0.5)
    r = b.rng
    drone(b, 34, (("D2", 1.0, 340), ("A2", 0.5, 420), ("F#3", 0.22, 700)))
    chords = [[(0, "D3", 1), (3, "A3", .6), (6, "D4", .6), (8, "F#4", .8), (11, "D4", .5), (14, "A3", .5)],
              [(0, "D3", 1), (3, "A3", .6), (6, "G4", .6), (8, "F#4", .7), (12, "A3", .5)],
              [(0, "C3", 1), (3, "G3", .6), (6, "Eb4", .7), (8, "D4", .5), (11, "C4", .5), (14, "G3", .5)],
              [(0, "G2", 1), (3, "D3", .6), (6, "Bb3", .6), (8, "D4", .8), (11, "Bb3", .5), (14, "G3", .5)]]
    for bar in range(2, 31):
        b.clean(bar, [(s, note(n), v * 0.9) for s, n, v in chords[(bar - 2) % 4]], 3.4, echo=6)
    for bar in range(10, 30):
        b.drum("kick", bar, "x.......o.......", gain=0.7)
    b.seq(14, "D2 . . . . . D2 . . . . . C2 . . .", 14, (150, 380), 0.12, grit=1.3)
    loop = ("D2 A2 F#3", "D2 A2 F#3", "C2 G2 Eb3", "G2 D3 Bb3")
    held(b, "strings", [(6, 4, loop[0])] + [(10 + k, 1, loop[k % 4]) for k in range(12)] + [(22, 4, "D2 A2 D3"), (26, 5, loop[0])],
         1.4, 1.6, bright=1500)
    b.sing("voice", 14, slower(N("1.5:D4/0.7 0.5:Eb4 1:F#4m 0.5:G4 0.5:F#4  1.5:Eb4 0.5:D4 0.5:C4 1.5:D4f")), "voice", 1.0, -0.1,
           echo=6, vowels="ouao", vib=0.3, glide=0.09)
    held(b, "choir", ((18, 4, "D3 A3"), (26, 4, "A2 F#3")), 2.0, 3.0, "u")
    # The iron is still out there.
    for bar, p in ((9, .7), (23, -.7)):
        b.mix.add("metal", b.at(bar), sy.backwards(sy.metal(r, 1, 95, 1.4, 3.0, 26)), 0.6, p)
    levels = {"pad": -21, "clean": -18, "kick": -28, "seq": -28, "strings": -23, "voice": -22, "choir": -27, "metal": -34}
    sends = {"clean": .35, "kick": .3, "seq": .3, "strings": .5, "voice": .9, "choir": .8, "metal": 1.0}
    return master(b.mix, levels, sends, r, b.kicks, 4.2, fade=5.0, target=-21.0)


def porao():
    """Porão (the basement): the White Dovers, their lamp and their hymn."""
    b = Band(5507, 72, 36, 0.5)
    r = b.rng
    drone(b, 36, (("C2", 1.0, 260), ("G2", 0.4, 320), ("C4", 0.10, 1200), ("Db4", 0.04, 1400)))
    # The pumps behind the wall, and a relay.
    for bar in range(1, 35):
        b.drum("tick", bar, ("o.....o...o.....", "o.....o.....o.o.")[bar % 2], pan=0.6)
        if 4 <= bar < 32:
            b.drum("kick", bar, "x.....o........." if bar % 2 else "x.........o.....", gain=0.8)
    low = "C2 . C2 C2 . . Db2 . C2 . C2 . Bb1 . . ."
    b.seq(4, low, 12, (130, 500), 0.09, grit=1.6)
    b.seq(16, low, 12, (500, 1100), 0.09, grit=2.0)
    b.seq(28, low, 6, (900, 130), 0.09, grit=1.6)
    hymn = ("C3 G3", "Db3 Ab3", "Bb2 F3", "C3 G3", "C3 Ab3", "Db3 F3", "Bb2 Db3", "C3 G3")
    held(b, "choir", [(8 + k, 1, c) for k, c in enumerate(hymn)], 0.5, 0.9, "o")
    held(b, "choir", [(20 + k, 1, c + " " + top) for k, (c, top) in enumerate(zip(hymn, ("C4", "Db4", "Db4", "C4", "Eb4", "Db4", "F3", "Eb4")))],
         0.35, 0.8, "a")
    held(b, "strings", ((16, 2, "C2 G2"), (18, 2, "Db2 Ab2"), (20, 2, "C2 G2 C3"), (22, 2, "Bb1 F2 Db3"), (24, 2, "Ab1 Eb2 C3"),
                        (26, 2, "Bb1 F2 Db3"), (28, 5, "C2 G2")), 0.9, 1.5, bright=1300)
    for bar in range(20, 28):
        b.drum("alfaia2", bar, "x.....x...x.....", pan=0.3, gain=0.7)
        b.drum("alfaia", bar, "............o.xx" if bar % 4 == 3 else "..........o.....", pan=-0.3, gain=0.7)
    for bar, notes in {5: [(0, "C3", .8), (6, "Db4", .6), (10, "C4", .6)], 7: [(0, "Bb2", .8), (8, "Ab3", .6)],
                       17: [(0, "C3", .8), (6, "Eb4", .7), (10, "Db4", .6)], 19: [(0, "Db3", .8), (6, "F3", .6), (11, "C4", .5)],
                       29: [(0, "C3", .8), (6, "Db4", .6), (10, "C4", .6)], 32: [(0, "C3", .7)]}.items():
        b.clean(bar, [(s, note(n), v) for s, n, v in notes], 3.5, echo=6)
    for bar, s, what, p in ((3, 9, "rail", -.6), (14, 4, "anvil", .7), (19, 12, "rail", .5), (31, 6, "sheet", -.5)):
        b.drum(what, bar, "." * s + "x", gain=0.6, pan=p)
    b.drum("boom", 20, "x")
    b.drum("boom", 28, "x")
    levels = {"pad": -20, "tick": -33, "kick": -24, "seq": -23, "choir": -20, "strings": -22, "toms": -24, "clean": -23,
              "metal": -31, "boom": -26}
    sends = {"tick": .8, "kick": .25, "seq": .15, "choir": .7, "strings": .3, "toms": .4, "clean": .4, "metal": 1.0, "boom": .3}
    return master(b.mix, levels, sends, r, b.kicks, 2.8, fade=5.0, target=-20.5)


def brecha():
    """Brecha (mission 9): the fence is down, and the houses are full."""
    b = Band(6607, 150, 64, 3.0)
    r, mix = b.rng, b.mix
    R1 = G("0+1:C2.m 1+1:C2.m 2+1:C2.m 3+1:C2.m 4+2:Db2.o 6+1:C2.m 7+1:C2.m 8+1:C2.m 9+1:C2.m 10+2:G2.o 12+2:F2.o 14+2:E2.o "
           "16+1:C2.m 17+1:C2.m 18+1:C2.m 19+1:C2.m 20+2:Db2.o 22+1:C2.m 23+1:C2.m 24+2:Ab2.o 26+2:G2.o 28+2:E2.o 30+2:Db2.o")
    R2 = G("0+4:C2.o 4+1:C2.m 5+1:C2.m 6+1:C2.m 7+1:C2.m 8+4:Ab2.o 12+1:Ab2.m 13+1:Ab2.m 14+1:Ab2.m 15+1:Ab2.m "
           "16+4:Db2.o 20+1:Db2.m 21+1:Db2.m 22+1:Db2.m 23+1:Db2.m 24+4:Bb1.o 28+1:Bb1.m 29+1:Bb1.m 30+2:Db2.o")
    THEME = ("2:G4u 1:Ab4 1:G4  2:Db5m 1:Bb4 1:Ab4  2:C5u 1:Ab4 1:C5  1:Bb4 1:Ab4 2:G4t"
             "  2:G4u 1:Ab4 1:Bb4  1:Db5m 1:Eb5 1:Db5 1:Bb4  2:Bb4t 1:Ab4 1:G4  0.5:F4 0.5:G4 1:E4 2:C4f")
    CHORDS = ("C3 G3 C4", "Ab2 Eb3 C4", "Db3 Ab3 F4", "Bb2 F3 Bb3")
    step = "*C3 C2 C2 *Db3 C2 C2 *C3 C2 *E3 C2 *Db3 C2 *G3 C2 *F3 C2"

    def alarm(bar, bars, gain=1.0):
        """The settlement's alarm: two notes sliding into each other."""
        for i in range(bars):
            b.sing("lead", bar + i, [(0, 1.9, note("G4"), 0.8), (2, 1.9, note("Ab4"), 0.8)], "alarm", gain, 0.0, glide=0.22, vib=0)

    def groove(bar, bars, kick=("X.xxX.xxX.xxX.xx", "X.xxX.xxX.xxXxxx"), snare="....X.......X...", metal=True):
        for i in range(bars):
            b.drum("kick", bar + i, kick[i % 2])
            b.drum("snare", bar + i, snare)
            b.drum("hat", bar + i, "x.xxx.xxx.xxx.xx", pan=0.2, gain=0.8)
            b.drum("tick", bar + i, "o..o..o.o..o..o.", pan=-0.5)
            if metal:
                b.drum("anvil", bar + i, "..x...x...x....." if i % 2 else "..x.......x...x.", pan=0.55, gain=0.7)

    def fill(bar):
        b.drum("alfaia", bar, "x.x.x.xxXxxxXxXX", pan=-0.5)
        b.drum("alfaia2", bar, "X...X...X.X.XXXX", pan=0.5)

    b.drum("boom", 0, "X")
    b.drum("sheet", 0, "X", pan=0.4)
    alarm(0, 4)
    b.seq(0, step, 2, (400, 2500))
    b.drum("kick", 0, "X...X...X...X...", 2)
    b.into(2, 1)
    b.riff(2, R1, 8, 2)
    groove(2, 16)
    fill(9)
    run = "C3 G3 Db4 G3 C3 G3 E4 G3 C3 G3 F4 E4 Db4 G3 E4 Db4".split()
    for bar in list(range(10, 18)) + list(range(42, 50)):
        for i, nm in enumerate(run):
            x = b.one(("run", nm), lambda: sy.strings([note(nm)], b.six * 1.05, r, 0.012, 0.03, 4, 3800), 2)
            mix.add("strings", b.at(bar, i) + b.human(3), x, 1.0 if i % 4 == 0 else 0.7)
    for bar, chord in ((10, "C3 G3"), (12, "Db3 Ab3"), (14, "C3 G3 C4"), (16, "Db3 F3 Ab3")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 1.2, r, "a", 4, 0.05, 0.5))
        b.drum("boom", bar, "x")
    fill(17)
    # 18: the theme, over the falling chords.
    b.riff(18, R2, 4, 2)
    groove(18, 8)
    b.sing("lead", 18, N(THEME), "lead", 1.0, 0.1, echo=3)
    held(b, "strings", [(18 + k / 2, 0.5, CHORDS[k % 4]) for k in range(16)], 0.08, 0.3)
    b.drum("boom", 18, "X")
    # 26: the machine and the alarm, the guitars waiting.
    b.seq(26, step, 8, (900, 5500))
    alarm(26, 6, 0.8)
    for bar in range(26, 34):
        b.drum("kick", bar, "X..x..X...X..x..")
        b.drum("snare", bar, "....X..o....X.oo" if bar < 32 else "x.x.x.x.xxxxXXXX", gain=0.8)
        b.drum("hat", bar, "x.xxx.xxx.xxx.xx", pan=0.2, gain=0.8)
        for s, m in ((4, 24), (10, 25)) if bar % 2 else ((4, 24), (12, 31)):
            x = b.one(("growl", m), lambda: sy.growl(m + 12, 2 * b.six, r, 250, 3200, 1 / (2 * b.six), 4.0), 2)
            mix.add("growl", b.at(bar, s), x)
    b.into(34, 2)
    # 34: half the speed: a door held open, somebody led through the dark.
    b.riff(34, G("0+16:C2.o 16+16:Ab2.o 32+16:Db2.o 48+16:Bb1.o"), 2, 4)
    for bar in range(34, 42):
        b.drum("kick", bar, "X.....x...X....." if bar % 2 == 0 else "X.....x.X...X...")
        b.drum("snare", bar, "........X.......")
        b.drum("open", bar, "x...x...x...x...", pan=0.2, gain=0.7)
    b.drum("boom", 34, "X")
    b.drum("boom", 38, "X")
    held(b, "choir", [(34 + k, 1, CHORDS[k % 4]) for k in range(8)], 0.2, 0.4, "a")
    b.sing("voice", 34, slower(N(THEME)[:9]), "voice", 1.0, 0.0, echo=6, vowels="aoaeoa", vib=0.4)
    fill(41)
    b.into(42, 1)
    b.riff(42, R1, 4, 2)
    groove(42, 8, ("XxxxXxxxXxxxXxxx", "XxxxXxxxXxXxXxXx"))
    b.seq(42, step, 8, (2500, 5000), gain=0.8, pan=-0.15)
    alarm(42, 4, 0.7)
    fill(49)
    b.riff(50, R2, 6, 2)
    groove(50, 12, ("XxxxXxxxXxxxXxxx", "XxxxXxxxXxXxXxXx"))
    b.drum("boom", 50, "X")
    b.drum("sheet", 50, "X", pan=-0.4)
    b.sing("lead", 50, N(THEME), "lead", 1.0, 0.35, echo=3)
    b.sing("lead", 50, third(N(THEME), 60), "lead", 0.8, -0.35)
    b.sing("voice", 50, N(THEME), "voice", 0.8, 0.0, vowels="aoeaoa")
    held(b, "choir", [(50 + k / 2, 0.5, CHORDS[k % 4]) for k in range(24)], 0.1, 0.3, "a")
    alarm(58, 4)
    b.riff(62, G("0+16:C2.o"), 1, 1)
    mix.add("growl", b.at(62), sy.growl(36, 2 * b.bar, r, 100, 1800, 0, 3.5, 12))
    for what in ("kick", "boom", "sheet"):
        b.drum(what, 62, "X")
    levels = {"alarm": -21, "voice": -18, "lead": -15, "kick": -15.5, "snare": -15.5, "toms": -18, "hat": -27, "tick": -30,
              "metal": -25, "boom": -22, "guitar": -10.5, "bass": -17.5, "strings": -19, "choir": -18.5, "seq": -19, "growl": -18,
              "fx": -22}
    sends = {"alarm": .8, "voice": .45, "lead": .15, "snare": .08, "toms": .12, "metal": .3, "choir": .35, "strings": .15,
             "boom": .2, "guitar": .02, "hat": .04, "tick": .2, "seq": .04, "fx": .2}
    return master(mix, levels, sends, r, b.kicks, 2.0, fade=2.5, target=-14.5, grit=("kick", "snare", "toms", "metal"))


def kaue():
    """Kauê (mission 10): he comes alone, talks, and will not lower the shield."""
    b = Band(7703, 100, 50, 3.0)
    r, mix = b.rng, b.mix
    K = G("0+3:D2.o 4+1:D2.m 5+1:D2.m 7+1:D2.m 8+2:C2.o 10+1:D2.m 11+1:D2.m 12+4:Eb2.o "
          "16+3:D2.o 20+1:D2.m 21+1:D2.m 23+1:D2.m 24+3:Bb1.o 27+1:C2.m 28+4:C2.o")
    drone(b, 49, (("D2", 1.0, 320), ("Eb3", 0.12, 600)), 2)
    low = "*D2 . D2 D2 . D2 *C2 . D2 . D2 D2 *Eb2 . D2 ."
    high = "D3 A2 *D3 Eb3 A2 D3 *C3 A2 *Bb2 A2 D3 *Eb3 D3 A2 *C3 A2"

    def shield(bar, s=0, v=1.0):
        """A blow on the shield: sheet and rail together."""
        b.drum("sheet", bar, "." * s + "X", pan=-0.2, gain=v)
        b.drum("anvil", bar, "." * s + "X", pan=0.2, gain=v)

    # 0: he talks. The guitars wait.
    b.drum("boom", 0, "X")
    b.seq(0, low, 8, (200, 1100))
    for bar in range(0, 8):
        b.drum("kick", bar, "X.....x........." if bar < 6 else "X.....x...X..x..", gain=0.9)
        b.drum("tick", bar, "..o.o..o..o.o.oo", pan=0.5)
    b.clean(0, [(0, note("D3"), 1), (6, note("Bb3"), .7), (10, note("A3"), .7)], echo=3)
    b.clean(2, [(0, note("D3"), 1), (6, note("Eb4"), .7), (10, note("D4"), .7)], echo=3)
    b.sing("voice", 4, N(FALLING), "voice", 1.0, 0.0, echo=6, vowels="oaoo", vib=0.3, scale=0.92)
    b.into(8, 2)
    # 8: the riff, the shield struck in its holes. 16: his theme on the guitar.
    for bar, times in ((8, 8), (32, 8)):
        b.riff(bar, K, times, 2)
    for bar in list(range(8, 24)) + list(range(32, 40)):
        b.drum("kick", bar, "X...xx.xX.xxX..." if bar % 2 == 0 else "X...xx.xX..xX.x.")
        b.drum("snare", bar, "....X.......X..o" if bar % 4 != 3 else "....X.......X.xX")
        b.drum("hat", bar, "x.x.x.x.x.x.x.xx", pan=0.2)
        b.drum("tick", bar, "o..o.oo.o..o.o.o", pan=-0.5)
        if bar % 2:
            shield(bar, 14, 0.7)
    for bar in (8, 16, 32):
        shield(bar)
        b.drum("boom", bar, "X")
    b.seq(8, high, 16, (900, 2600), gain=0.8, pan=0.2)
    b.sing("lead", 16, N(FALLING), "lead", 1.0, 0.1, echo=3)
    b.sing("lead", 20, N(FALLING), "lead", 1.0, 0.1, up=12, echo=3)
    held(b, "strings", [(k + i, n, c) for k in (16, 20) for i, n, c in UNDER], 0.1, 0.3)
    # 24: what he says reaches: the machine alone, and the other's theme sung.
    b.seq(24, high, 8, (2600, 700), gain=0.9)
    for bar in range(24, 32):
        b.drum("kick", bar, "X.....x.......x.", gain=0.9)
        b.drum("ghost", bar, "....x..o....x..o")
        for s, m in ((8, 38), (12, 39)) if bar % 2 else ((8, 34),):
            x = b.one(("growl", m), lambda: sy.growl(m, 4 * b.six, r, 180, 2400, 1 / (2 * b.six), 3.5), 2)
            mix.add("growl", b.at(bar, s), x)
    b.sing("voice", 26, N(BEARING), "voice", 1.0, 0.0, echo=6, vowels="aoae", scale=1.05)
    held(b, "choir", ((24, 2, "D3 A3"), (26, 1, "D3 A3"), (27, 1, "C3 G3"), (28, 1, "D3 A3"), (29, 1, "Eb3 Bb3"), (30, 2, "D3 A3 Eb4")), 0.3, 0.6, "o")
    b.drum("alfaia", 31, "x.x.xxx.XxXxXXXX", pan=-0.4)
    b.drum("alfaia2", 31, "X...X...X.X.XXXX", pan=0.4)
    b.into(32, 2)
    # 32: the two themes at once. 40: neither gives way.
    for bar in (32, 36):
        b.sing("lead", bar, N(BEARING), "lead", 1.0, 0.45, echo=3)
        b.sing("lead", bar, N(FALLING), "lead", 1.0, -0.45, echo=3)
    held(b, "choir", [(k + i, n, c) for k in (32, 36) for i, n, c in UNDER],
         0.12, 0.4, "a")
    for bar in range(40, 48):
        b.drum("kick", bar, "XxxxXxxxXxxxXxxx")
        b.drum("snare", bar, "....X.......X..." if bar < 47 else "x.x.x.x.xxxxXXXX")
        b.drum("hat", bar, "x.xxx.xxx.xxx.xx", pan=0.2)
        shield(bar, 0 if bar % 2 == 0 else 8, 0.8)
        for i, nm in enumerate("D3 A3 Eb4 A3 D3 A3 F#4 A3 D3 A3 G4 F#4 Eb4 A3 D4 C4".split()):
            x = b.one(("run", nm), lambda: sy.strings([note(nm)], b.six * 1.05, r, 0.012, 0.03, 4, 3600), 2)
            mix.add("strings", b.at(bar, i) + b.human(3), x, 1.0 if i % 4 == 0 else 0.7)
    b.seq(32, high, 16, (2000, 5500), gain=0.8, pan=0.2)
    b.sing("lead", 40, N(FALLING), "lead", 1.0, 0.35, up=12)
    b.sing("lead", 40, N(FALLING), "lead", 0.9, -0.35)
    b.sing("lead", 44, N(ANSWER), "lead", 1.0, 0.1)
    held(b, "choir", ((44, 2, "D3 A3 D4"), (46, 2, "Eb3 Bb3 D4")), 0.12, 0.4, "a")
    b.riff(48, G("0+16:D2.o"), 1, 1)
    b.drum("kick", 48, "X")
    b.drum("boom", 48, "X")
    shield(48)
    levels = {"pad": -25, "clean": -21, "voice": -18, "lead": -15, "kick": -15.5, "snare": -15.5, "toms": -19, "hat": -28, "tick": -31,
              "metal": -21, "boom": -21, "guitar": -11, "bass": -17.5, "strings": -19, "choir": -19.5, "seq": -19, "growl": -18,
              "fx": -22}
    sends = {"clean": .35, "voice": .6, "lead": .18, "snare": .1, "toms": .15, "metal": .45, "choir": .4, "strings": .2,
             "boom": .25, "guitar": .02, "hat": .05, "tick": .3, "seq": .05, "fx": .25}
    return master(mix, levels, sends, r, b.kicks, 2.4, fade=2.5, target=-15.0, grit=("kick", "snare", "toms"))


def relato():
    """Relato (his last account): seven pages, and nobody left to fight."""
    b = Band(8807, 56, 34, 0.5)
    r = b.rng
    drone(b, 34, (("D2", 1.0, 260), ("A2", 0.4, 340)))
    under = ("D2 A2 F3", "D2 F#3 Bb3", "C2 G2 Eb3", "G2 D3 Bb3", "D2 A2 D3", "D2 A2 D3", "C2 G2 Eb3", "D2 A2 F#3")
    arps = [[(0, a[0], .9), (4, a[1], .6), (8, a[2], .7), (12, a[1], .5)] for a in (u.split() for u in under)]
    up = lambda n: n[:-1] + str(int(n[-1]) + 1)
    for bar in range(1, 33):
        if bar in (9, 26):
            continue
        k = (bar - 2) % 8
        b.clean(bar, [(s, note(up(n)), v) for s, n, v in arps[k]][:4 if bar > 2 else 1], 4.5, echo=6)
    held(b, "strings", [(10 + k, 1, c) for k, c in enumerate(under)], 0.9, 1.4, bright=1500)
    held(b, "strings", [(18 + k, 1, c) for k, c in enumerate(under)], 0.9, 1.4, bright=2200, gain=1.2)
    held(b, "strings", ((27, 5, "D2 A2 F#3"),), 2.0, 3.0, bright=1200)
    # His theme, as slow as he speaks; then, once, the other's under it.
    b.sing("voice", 10, slower(N(FALLING)), "voice", 1.0, 0.0, echo=6, vowels="ouoau", vib=0.35, glide=0.1, scale=0.92)
    b.sing("voice", 18, slower(N(FALLING)), "voice", 1.0, -0.3, echo=6, vowels="oaoau", vib=0.35, glide=0.1, scale=0.92)
    b.sing("voice", 18, slower(N(BEARING)), "voice", 0.8, 0.3, echo=6, vowels="uoaou", vib=0.35, glide=0.1, scale=1.08)
    held(b, "choir", ((18, 2, "D3 A3"), (20, 2, "G3 Bb3"), (22, 2, "D3 A3"), (24, 2, "D3 A3"), (28, 4, "D3 F#3")), 1.5, 2.5, "u")
    # A heart, slowing, that is not there at the end.
    for bar, pattern in [(k, "x..o............") for k in range(6, 20)] + [(21, "x..o"), (23, "x..o"), (25, "x..o"), (28, "o")]:
        b.drum("kick", bar, pattern, gain=0.8)
    b.drum("boom", 26, "o")
    levels = {"pad": -23, "clean": -19, "strings": -20, "voice": -18.5, "choir": -26, "kick": -27, "boom": -29}
    sends = {"clean": .4, "strings": .5, "voice": .9, "choir": .8, "kick": .3, "boom": .4}
    return master(b.mix, levels, sends, r, b.kicks, 4.8, fade=6.0, target=-20.5)


def creditos():
    """Créditos (the end): both bearings, carried on together."""
    b = Band(9901, 90, 60, 1.0)
    r, mix = b.rng, b.mix
    drone(b, 59, (("D2", 1.0, 380), ("A2", 0.4, 420)))
    arp = [[(0, "D3", 1), (3, "A3", .7), (6, "D4", .7), (10, "F#3", .7)], [(0, "C3", 1), (3, "G3", .7), (6, "Eb4", .8), (10, "C4", .6)],
           [(0, "D3", 1), (3, "A3", .7), (6, "F#4", .8), (10, "D4", .6)], [(0, "C3", 1), (3, "G3", .7), (6, "Eb4", .7), (8, "D3", .8), (11, "A3", .6)]]
    for bar in list(range(0, 16)) + list(range(56, 59)):
        b.clean(bar, [(s, note(n), v) for s, n, v in arp[bar % 4]], echo=3)
    b.sing("voice", 4, N(FALLING), "voice", 1.0, 0.0, echo=6, vowels="ouoa", vib=0.35, scale=0.92)
    low = "*D2 D2 D2 D2 *Eb2 D2 D2 D2 *D2 D2 D2 *C2 D2 D2 *Eb2 D2"
    high = "D3 A2 *A3 D3 Eb3 D3 *Bb3 D3 D3 *F#3 D3 G3 *A3 D3 *Eb3 D3"
    b.seq(8, low, 8, (180, 2400))
    for bar in range(8, 16):
        b.drum("kick", bar, "X.....x........." if bar < 12 else "X.....x...X..x..", gain=0.8)
        b.drum("tick", bar, "..o.o..o..o.o.oo", pan=0.5)
        if bar >= 12:
            b.drum("ghost", bar, "....x.......x..o", gain=0.6)
            b.drum("hat", bar, "x.o.x.o.x.o.x.oo", pan=0.15)
    held(b, "strings", ((8, 2, "D2 A2 D3"), (10, 1, "D2 A2 F#3"), (11, 1, "C2 G2 Eb3"), (12, 1, "D2 A2 D3"), (13, 0.5, "C2 G2 Eb3"),
                         (13.5, 0.5, "D2 A2 D3"), (14, 1, "D2 A2 F#3"), (15, 0.5, "C2 G2 Eb3"), (15.5, 0.5, "D2 A2 D3")), 0.5, 0.9, bright=1800)
    b.sing("lead", 12, N(BEARING), "lead", 0.7, 0.1, echo=3)
    b.into(16, 2)
    one = G("0+4:D2.o 4+1:D2.m 5+1:D2.m 6+2:D2.m 8+4:D2.o 12+1:D2.m 13+1:D2.m 14+2:D2.m 16+4:C2.o 20+1:C2.m 21+1:C2.m 22+2:C2.m 24+8:D2.o")
    two = G("0+4:D2.o 4+1:D2.m 5+1:D2.m 6+2:D2.m 8+4:D2.o 12+1:D2.m 13+1:D2.m 14+2:D2.m 16+4:Eb2.o 20+1:Eb2.m 21+1:Eb2.m 22+2:Eb2.m 24+8:D2.o")
    for start, end in ((16, 32), (40, 56)):
        last = start == 40
        for bar in range(start, end, 4):
            b.riff(bar, one, 1, 2)
            b.riff(bar + 2, two, 1, 2)
            b.drum("boom", bar, "X")
            b.drum("sheet", bar, "x", pan=0.4)
        for bar in range(start, end):
            b.drum("kick", bar, "XxxxXxxxXxxxXxxx" if last and bar >= 48 else ("X...xxX.X..x..x." if bar % 2 == 0 else "X...xxX.X...X.X."))
            b.drum("snare", bar, "....X.......X...")
            b.drum("hat", bar, "x.xxx.xxx.xxx.xx", pan=0.15)
            if bar % 4 == 3:
                b.drum("alfaia", bar, "........x.xxXxXX", pan=-0.35)
                b.drum("alfaia2", bar, "........x.x.X.XX", pan=0.35)
        b.seq(start, high, 16, (1200, 4500), gain=0.8, pan=0.2)
        held(b, "strings", [(k + i, n, c) for k in range(start, end, 4) for i, n, c in UNDER], 0.1, 0.3)
        held(b, "choir", [(k + i, n, c) for k in range(start + (0 if last else 8), end, 4) for i, n, c in UNDER], 0.12, 0.4, "a")
    b.sing("lead", 16, N(BEARING), "lead", 1.0, 0.1, echo=3)
    b.sing("lead", 20, N(FALLING), "lead", 1.0, -0.1, up=12, echo=3)
    b.sing("lead", 24, N(BEARING), "lead", 1.0, 0.4, echo=3)
    b.sing("lead", 24, N(FALLING), "lead", 1.0, -0.4, echo=3)
    b.sing("lead", 28, N(ANSWER), "lead", 1.0, 0.1, echo=3)
    # 32: the guitars let go; the choir, the voice and the machine.
    b.riff(32, G("0+30:D2.o"), 1, 2)
    held(b, "choir", [(k + i, n, c) for k in (32, 36) for i, n, c in UNDER], 0.4, 0.8, "o")
    held(b, "strings", ((32, 4, "D2 A2 D3"), (36, 4, "D2 A2 F#3")), 0.8, 1.0, bright=1600)
    b.seq(32, low, 8, (2000, 400), gain=0.8)
    for bar in range(33, 40):
        b.drum("kick", bar, "X.....x.........", gain=0.8)
    b.sing("voice", 34, N(ANSWER), "voice", 1.0, 0.0, echo=6, vowels="aoae", scale=1.05)
    b.into(40, 2)
    for bar in (40, 48):
        b.sing("lead", bar, N(BEARING), "lead", 1.0, 0.4, up=12)
        b.sing("lead", bar, N(FALLING), "lead", 1.0, -0.4)
        b.sing("voice", bar, N(BEARING), "voice", 0.9, 0.0, vowels="aoae", scale=1.05)
        b.sing("lead", bar + 4, N(ANSWER), "lead", 1.0, 0.3)
        b.sing("lead", bar + 4, third(N(ANSWER), 62), "lead", 0.7, -0.3)
    # 56: it ends on the major third the theme always reached for.
    b.riff(56, G("0+30:D2.o"), 1, 2)
    for what in ("kick", "boom", "sheet"):
        b.drum(what, 56, "X")
    held(b, "strings", ((56, 3, "D3 A3 F#4"),), 0.3, 2.5, bright=2000)
    held(b, "choir", ((56, 3, "D3 A3 F#4"),), 0.4, 2.5, "a")
    levels = {"pad": -25, "clean": -21, "voice": -18, "lead": -15.5, "kick": -16.5, "snare": -16.5, "toms": -20, "hat": -28,
              "tick": -31, "metal": -26, "boom": -21, "guitar": -12, "bass": -17.5, "strings": -19.5, "choir": -19.5, "seq": -20, "fx": -23}
    sends = {"voice": .6, "clean": .35, "lead": .2, "snare": .13, "toms": .2, "metal": .5, "choir": .5, "strings": .3,
             "boom": .3, "guitar": .03, "hat": .07, "tick": .4, "seq": .06, "fx": .3}
    return master(mix, levels, sends, r, b.kicks, 2.8, fade=5.0, grit=("kick", "snare", "toms"))


PIECES = {f.__name__: f for f in (crepusculo, casca, nevoa, refugio, porao, brecha, kaue, relato, creditos)}


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x.T, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("pieces", nargs="*", help="which pieces (default: all)")
    ap.add_argument("--out", default=OUT)
    ap.add_argument("--wav", action="store_true", help="keep a WAV beside each file")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    for name in args.pieces or PIECES:
        x = PIECES[name]()
        wav = os.path.join(args.out, name + ".wav")
        ogg = os.path.join(args.out, name + ".ogg")
        write_wav(wav, x)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True)
        if not args.wav:
            os.remove(wav)
        print(f"{name}: {x.shape[1] / SR:.1f} s, {loudness(x):.1f} LUFS, peak {20 * np.log10(np.abs(x).max()):.1f} dB, "
              f"{os.path.getsize(ogg) // 1024} KiB")


if __name__ == "__main__":
    main()
