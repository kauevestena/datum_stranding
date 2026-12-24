#!/usr/bin/env python3
"""The first versions of the title's, the pursuit's and the field's pieces
(specs/soundtrack.md#in-the-game), kept with their own instruments (synth.py
beside this file) as they were: tools/gen_music.py has moved on since.

    python3 tools/music_first/gen_music.py [PIECE ...]            # content/music/datum/PIECE_first.ogg
    python3 tools/music_first/gen_music.py --out DIR --wav PIECE  # a WAV beside it, to listen to

Dark industrial metal over the music of the Brazilian north-east: down-tuned
guitars and struck iron with the zabumba and the maracatu's alfaias, the
berimbau, the viola caipira, the rabeca and a wordless voice after the
aboio, in the Phrygian dominant and its neighbours. Every melody, riff and
rhythm is this game's own.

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

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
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


def master(mix, levels, sends, rng, kicks=(), wet=2.6, fade=0.0, target=LOUDNESS):
    """Every bus brought to its level (LUFS, relative to the piece), its send
    to the room added, then the whole made loud, limited and levelled."""
    hall = sy.room(wet, rng)
    total, send = np.zeros((2, mix.n)), np.zeros((2, mix.n))
    for name, x in mix.bus.items():
        x = x * 10 ** ((levels[name] - loudness(x)) / 20)
        if name in ("bass", "pad", "strings", "guitar") and len(kicks):
            x = duck(x, kicks, {"bass": 0.5, "guitar": 0.18}.get(name, 0.35))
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
                t = self.at(bar + b, i) + (0 if what == "kick" else self.human(3))
                v = vel[c] * gain * self.rng.uniform(0.93, 1.05)
                r = self.rng
                make = {
                    "kick": lambda: sy.kick(r), "snare": lambda: sy.snare(r),
                    "zabumba": lambda: sy.skin(r, 1, 58, 0.30, 0.25), "bacalhau": lambda: sy.skin(r, 1, 240, 0.05, 1.1, 0.3),
                    "alfaia": lambda: sy.skin(r, 1, 82, 0.42, 0.45), "alfaia2": lambda: sy.skin(r, 1, 64, 0.50, 0.40),
                    "tek": lambda: sy.skin(r, 1, 330, 0.07, 0.8, 0.35), "hat": lambda: sy.hat(r),
                    "open": lambda: sy.hat(r, 1, 0.16, 0.5), "caxixi": lambda: sy.shaker(r),
                    "anvil": lambda: sy.metal(r, 1, 410, 0.35), "rail": lambda: sy.metal(r, 1, 170, 0.9, 2.4),
                    "sheet": lambda: sy.metal(r, 1, 95, 1.4, 3.0, 26), "boom": lambda: sy.boom(r),
                }[what]
                bus = {"kick": "kick", "snare": "snare", "hat": "hat", "open": "hat", "caxixi": "hat", "boom": "boom",
                       "anvil": "metal", "rail": "metal", "sheet": "metal"}.get(what, "drums")
                if what == "kick":
                    self.kicks.append(t)
                self.mix.add(bus, t, self.one(what, make) * v, 1.0, pan)

    def riff(self, bar, notes, times=1, length=1, bass=True, gain=1.0, fifth=True):
        """Two guitars, hard left and right, each its own take, and the bass.
        notes: (sixteenth, sixteenths, midi, 'm' muted, 'o' open or 's' single)."""
        end = length * self.per
        for side in (-1, 1):
            di = np.zeros(int((end * self.six + 1.2) * SR))
            for s, d, m, how in notes:
                x = self.string(m, d, how, fifth, side)
                i = int(max(0, s * self.six + self.human(4)) * SR)
                e = min(len(di), i + len(x))
                di[i:e] += x[:e - i]
            wet = sy.amplifier(di, 24.0) * gain
            for k in range(times):
                self.mix.add("guitar", self.at(bar + k * length) + (0.007 if side > 0 else 0), wet, 1.0, 0.92 * side)
        if bass:
            di = np.zeros(int((end * self.six + 0.6) * SR))
            for s, d, m, how in notes:
                n = d * self.six * (0.55 if how == "m" else 0.95)
                x = self.one(("bass", m, d, how), lambda: sy.string(m - 12, n + 0.05, self.rng, 1.15, 1.8, 0.2), 1)
                i = int(s * self.six * SR)
                e = min(len(di), i + len(x))
                di[i:e] += x[:e - i]
            low = sy.eq(di, ("lp", 220)) * 1.5 + 0.35 * sy.eq(sy.drive(di * 0.8, 7), ("hp", 250), ("lp", 2600))
            for k in range(times):
                self.mix.add("bass", self.at(bar + k * length), low)

    def string(self, m, d, how, fifth, side):
        dur = d * self.six * (1.0 if how == "m" else 0.97)

        def make():
            damp = 3.2 if how == "m" else 0.0
            x = sy.string(m, dur, self.rng, 1.1, 3.0, 0.11, damp=damp)
            if fifth and how != "s":
                x = x + 0.85 * sy.string(m + 7.02, dur, self.rng, 1.1, 2.8, 0.12, damp=damp)
                x = x + 0.6 * sy.string(m + 12.04, dur, self.rng, 1.0, 2.5, 0.12, damp=damp)
            return x * (0.8 if how == "m" else 1.0)
        return self.one(("gtr", m, d, how, fifth, side), make, 3)

    def sing(self, how, bar, notes, bus="lead", gain=1.0, pan=0.0, up=0, **kw):
        """A melody by the rabeca, a voice or the pífano. notes in beats."""
        notes = [(s, d, m + up, *r) for s, d, m, *r in notes]
        f, a = sy.line(notes, self.beat, self.rng, **{k: kw.pop(k) for k in ("glide", "vib", "vib_hz") if k in kw})
        x = {"rabeca": sy.bowed, "voice": sy.voice, "pifano": sy.flute}[how](f, a, self.rng, **kw)
        self.mix.add(bus, self.at(bar), x, gain, pan)

    def pluck(self, how, bar, notes, bus, gain=1.0, pan=0.0, ring=2.0, **kw):
        """notes: (sixteenth, midi, velocity) by the viola or the berimbau."""
        for s, m, v in notes:
            x = self.one((how, m, ring, tuple(kw.items())),
                         lambda: getattr(sy, how)(m, ring, self.rng, 1.0, **kw), 3)
            self.mix.add(bus, self.at(bar, s) + self.human(6), x, gain * v, pan)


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


def crepusculo():
    """Crepúsculo (the title): dusk comes down on the last satellites."""
    b = Band(1101, 76, 34, 0.5)
    r, mix = b.rng, b.mix
    # The drone, all through, and the wind of the valley.
    for m, g in ((26, 1.0), (38, 0.6), (45, 0.35)):
        x = sy.pad(m, b.at(33), r, 420)
        x *= sy.adsr(x.shape[1], 5, 1, 1, 6)
        mix.add("pad", 0, x, g)
    # Alone: the viola, the berimbau far off, the voice.
    arp = [(0, "D3", 1), (3, "A3", .7), (6, "Eb4", .8), (8, "D4", .7), (11, "F#3", .6), (14, "G3", .6)]
    arp2 = [(0, "C3", 1), (3, "G3", .7), (6, "Eb4", .8), (8, "D4", .7), (11, "Bb3", .6), (14, "F#3", .7)]
    for bar in list(range(0, 10)) + list(range(27, 33)):
        a = arp2 if bar % 4 == 3 else arp
        b.pluck("viola", bar, [(s, note(n), v) for s, n, v in a], "viola", pan=-0.25, ring=2.8)
    for bar in range(4, 10):
        b.pluck("berimbau", bar, [(0, note("D3"), .8), (3, note("D3"), .5), (4, note("Eb3"), .8), (10, note("D3"), .6)],
                "berimbau", pan=0.4, ring=1.2)
    b.sing("voice", 2, N("3:A3/0.5u 1:Bb3 2:A3m 1:G3 1:F#3  1:G3 0.5:F#3 0.5:Eb3 5:D3f"), "voice",
           vowels="oaoe", vib=0.35, glide=0.09)
    # The theme on the rabeca, over the zabumba.
    b.sing("rabeca", 6, N(BEARING), "lead", 0.8, 0.1)
    b.drum("boom", 0, "X", 1)
    for bar in range(6, 10):
        b.drum("zabumba", bar, "X.....x...X.....")
        b.drum("bacalhau", bar, "....o.......o..o", gain=0.6, pan=0.2)
    b.drum("alfaia", 9, "........x.xxXxXX", pan=-0.3)
    b.drum("alfaia2", 9, "........x.xxXxXX", pan=0.3)
    # The weight comes down.
    heavy = G("0+6:D2.o 6+2:D2.m 8+4:Eb2.o 12+2:D2.m 14+2:C2.o 16+6:D2.o 22+2:D2.m 24+4:F2.o 28+4:Eb2.o")
    turn = G("0+6:G2.o 6+2:G2.m 8+4:F#2.o 12+4:G2.o 16+6:Eb2.o 22+2:Eb2.m 24+8:D2.o")
    for bar in (10, 18):
        b.riff(bar, heavy, 1, 2)
        b.riff(bar + 2, turn, 1, 2)
        b.riff(bar + 4, heavy, 1, 2)
        b.riff(bar + 6, turn, 1, 2)
    for bar in range(10, 26):
        b.drum("kick", bar, "X.....X.X.....x." if bar % 2 == 0 else "X.....X.X..X..X.")
        b.drum("snare", bar, "....X.......X...")
        b.drum("alfaia", bar, "x..x..x.x..x..x.", pan=-0.35, gain=0.8)
        b.drum("alfaia2", bar, "X.....x...X..x..", pan=0.35, gain=0.8)
        b.drum("hat", bar, "x.o.x.o.x.o.x.oo", pan=0.15)
        b.drum("anvil", bar, "............x..." if bar % 2 else "..........o.....", pan=-0.5)
    for bar in (10, 14, 18, 22):
        b.drum("boom", bar, "X")
        b.drum("sheet", bar, "x", pan=0.4)
    b.sing("rabeca", 10, N(BEARING), "lead", 1.0, 0.12)
    b.sing("rabeca", 14, N(ANSWER), "lead", 1.0, 0.12)
    b.sing("rabeca", 18, N(BEARING), "lead", 0.9, 0.2, up=12)
    b.sing("voice", 18, N(BEARING), "voice", 1.0, -0.15, up=0, vowels="aoae", scale=1.05)
    b.sing("rabeca", 22, N(ANSWER), "lead", 0.9, 0.2, up=12)
    b.sing("voice", 22, N(ANSWER), "voice", 1.0, -0.15, vowels="aoae", scale=1.05)
    for bar, chord in ((10, "D2 A2 D3"), (12, "G2 D3 G3"), (13, "Eb2 Bb2 Eb3"), (14, "D2 A2 D3"), (16, "G2 D3 G3"),
                       (17, "Eb2 Bb2 D3"), (18, "D2 A2 F#3"), (20, "G2 D3 Bb3"), (21, "Eb2 Bb2 G3"),
                       (22, "D2 A2 F#3"), (24, "G2 D3 Bb3"), (25, "Eb2 Bb2 G3")):
        bars = 2 if bar in (10, 14, 18, 22) else 1
        names = [note(x) for x in chord.split()]
        mix.add("strings", b.at(bar), sy.strings([m + 12 for m in names[:2]] + names[2:], bars * b.bar, r, 0.12, 0.3), 1)
        if bar >= 14:
            mix.add("choir", b.at(bar), sy.choir([names[1], names[2]], bars * b.bar + 0.6, r, "o" if bar < 18 else "a", 3), 1)
    # What is left: the ring of the iron, the viola and the voice again.
    b.drum("boom", 26, "X")
    b.drum("rail", 26, "X", pan=-0.3)
    b.riff(26, G("0+30:D2.o"), 1, 2)
    mix.add("strings", b.at(26), sy.strings([note("D3"), note("A3"), note("Eb4")], 2.6 * b.bar, r, 0.3, 2.5, 4, 1500), 0.8)
    mix.add("choir", b.at(26), sy.choir([note("D3"), note("A3")], 2.6 * b.bar, r, "u", 4, 0.8, 2.5), 0.8)
    b.pluck("berimbau", 27, [(0, note("D3"), .8), (3, note("D3"), .5), (4, note("Eb3"), .8), (10, note("D3"), .6)],
            "berimbau", pan=0.4, ring=1.2)
    b.sing("voice", 28, N("2:F#3/0.5u 1:G3 1:F#3m 1:Eb3 1:C3 6:D3f"), "voice", 0.8, vowels="oaou", vib=0.35, glide=0.09)
    levels = {"pad": -25, "viola": -19, "berimbau": -23, "voice": -18, "lead": -16.5, "kick": -18, "snare": -18, "drums": -18,
              "hat": -29, "metal": -25, "boom": -20, "guitar": -15.5, "bass": -17.5, "strings": -21, "choir": -21}
    sends = {"voice": .8, "viola": .5, "berimbau": .8, "lead": .4, "snare": .25, "drums": .22, "metal": .7, "choir": .6,
             "strings": .35, "boom": .3, "guitar": .06, "hat": .1}
    return master(mix, levels, sends, r, b.kicks, 3.4, fade=4.0)


def casca():
    """Casca (combat): the shell. The creatures have seen the Surveyor."""
    b = Band(2203, 140, 50, 3.5)
    r, mix = b.rng, b.mix
    A = G("0+2:C2.o 2+1:C2.m 3+1:C2.m 5+1:C2.m 6+2:Db2.o 8+1:C2.m 9+1:C2.m 11+1:C2.m 12+2:E2.o 14+2:Db2.o "
          "16+2:C2.o 18+1:C2.m 19+1:C2.m 21+1:C2.m 22+2:Gb2.o 24+1:C2.m 25+1:C2.m 26+2:F2.o 28+2:E2.o 30+2:Db2.o")
    B = G("0+7:C2.o 7+1:C2.m 8+3:Gb2.o 11+3:F2.o 14+2:Db2.o 16+7:C2.o 23+1:C2.m 24+3:Ab2.o 27+3:G2.o 30+2:Db2.o")
    # The battery of the maracatu against iron.
    kick = ("X..x..X..x..X.x.", "X..x..X.X..x.xX.")
    fast = ("X.xxX.xxX.xxX.xx", "X.xxX.xxX.xxxxxx")
    snare = "....X.......X..o"
    baque = ("X..x..x.x..x..x.", "x..X..x.x.xx..x.")
    low = ("X.....X...X.....", "X.....X...X..X..")

    def groove(bar, bars, k=kick, sn=True, iron=True, g=1.0):
        for i in range(bars):
            j = i % 2
            if k:
                b.drum("kick", bar + i, k[j])
            if sn:
                b.drum("snare", bar + i, snare)
            b.drum("alfaia", bar + i, baque[j], pan=-0.4, gain=g)
            b.drum("alfaia2", bar + i, low[j], pan=0.4, gain=g)
            b.drum("hat", bar + i, "x.xxx.xxx.xxx.xx", pan=0.2, gain=0.8)
            b.drum("caxixi", bar + i, "oxoxoxoxoxoxoxox", pan=-0.3)
            if iron:
                b.drum("anvil", bar + i, "..x.....x..x...." if j == 0 else "..x...x....x..x.", pan=0.55, gain=0.8)

    def fill(bar):
        b.drum("alfaia", bar, "........xxXxxXxX", pan=-0.5)
        b.drum("alfaia2", bar, "........X.xXX.XX", pan=0.5)
        b.drum("snare", bar, "..........x.xxXX", gain=0.9)

    # 0: the wire, the iron, the drums closing in.
    wire = [(0, note("C3"), 1), (2, note("C3"), .5), (3, note("Db3"), .9), (6, note("C3"), .7), (8, note("C3"), .9),
            (11, note("Db3"), .9), (14, note("C3"), .6)]
    for bar in list(range(0, 4)) + list(range(20, 28)):
        b.pluck("berimbau", bar, wire, "berimbau", pan=-0.1, ring=0.7, buzz=0.5)
    b.drum("boom", 0, "X")
    b.drum("sheet", 0, "X", pan=-0.4)
    groove(0, 4, None, False)
    fill(3)
    # 4: the riff. 12: the rabeca over it.
    b.riff(4, A, 8, 2)
    groove(4, 16)
    THEME = ("1:C5u 0.5:Db5 0.5:E5 1:F5m 0.5:E5 0.5:Db5  1.5:E5 0.5:Db5 1:C5 1:Bb4  1:C5u 0.5:E5 0.5:F5 1:G5t 0.5:Ab5 0.5:G5"
             "  0.5:F5 0.5:E5 0.5:F5 0.5:E5 2:Db5f")
    CLOSE = ("1:G5u 0.5:Ab5 0.5:G5 1:F5m 0.5:E5 0.5:F5  1:E5 0.5:Db5 0.5:C5 2:Db5t  1:E5u 0.5:F5 0.5:E5 1:Db5m 0.5:Bb4 0.5:Db5"
             "  4:C5f")
    b.sing("rabeca", 12, N(THEME), "lead", 1.0, 0.1)
    b.sing("rabeca", 16, N(CLOSE), "lead", 1.0, 0.1)
    for bar in (4, 12):
        b.drum("boom", bar, "X")
        b.drum("sheet", bar, "X", pan=0.4)
    fill(11)
    fill(19)
    # 20: the guitars stop; the drums, the low strings running, the choir's blows.
    groove(20, 8, None, False, g=1.1)
    run = "C2 C2 G2 C2 Db3 C2 G2 C2 E3 C2 Db3 C2 G2 C2 Bb2 C2".split()
    run2 = "C2 C2 Ab2 C2 Db3 C2 Ab2 C2 F3 C2 E3 C2 Db3 C2 Bb2 C2".split()
    for bar in list(range(20, 28)) + list(range(36, 44)):
        for i, nm in enumerate(run if bar % 4 < 2 else run2):
            x = b.one(("run", nm), lambda: sy.strings([note(nm) + 12], b.six * 1.05, r, 0.012, 0.03, 4, 3400), 2)
            mix.add("strings", b.at(bar, i) + b.human(3), x, 1.0 if i % 4 == 0 else 0.7)
    for bar, chord in ((20, "C3 G3"), (22, "Db3 Ab3"), (24, "C3 G3 E4"), (26, "Db3 F3 Ab3"), (27, "E3 G3 Bb3")):
        x = sy.choir([note(c) for c in chord.split()], 1.5, r, "a", 4, 0.05, 0.6)
        mix.add("choir", b.at(bar), x)
        b.drum("boom", bar, "x")
    b.drum("snare", 26, "x...x...x...x...", gain=0.7)
    b.drum("snare", 27, "x.x.x.x.xxxxXXXX", gain=0.9)
    # 28: half the speed, twice the weight.
    b.riff(28, B, 4, 2)
    for bar in range(28, 36):
        b.drum("kick", bar, "X......xX..X..x." if bar % 2 == 0 else "X......xX..X..X.")
        b.drum("snare", bar, "........X.......")
        b.drum("alfaia", bar, "x..x..x.x..x..x.", pan=-0.4, gain=0.7)
        b.drum("alfaia2", bar, "X.......X..x..x.", pan=0.4, gain=0.8)
        b.drum("open", bar, "x...x...x...x...", pan=0.2, gain=0.7)
        b.drum("rail", bar, "....x......." if bar % 2 else "............x...", pan=-0.5, gain=0.6)
    for bar, chord in ((28, "C3 G3 C4"), (30, "C3 Ab3 C4"), (32, "Db3 Ab3 Db4"), (34, "C3 G3 E4")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 2 * b.bar + 0.4, r, "a", 4, 0.25, 0.6))
    b.drum("boom", 28, "X")
    b.sing("voice", 32, N("3:G4u 1:Ab4 2:G4m 1:F4 1:E4  2:F4 1:E4 1:Db4 4:C4f"), "voice", 1.0, 0.0, vowels="aeoa", vib=0.4)
    fill(35)
    # 36: everything.
    b.riff(36, A, 4, 2)
    groove(36, 8, fast)
    b.drum("boom", 36, "X")
    b.drum("sheet", 36, "X", pan=-0.4)
    b.sing("rabeca", 36, N(THEME), "lead", 1.0, 0.1)
    b.sing("rabeca", 40, N(CLOSE), "lead", 1.0, 0.1)
    b.sing("voice", 36, N(THEME), "voice", 0.8, -0.2, up=-12, vowels="aoea")
    # 44: the blows it ends on.
    hits = G("0+3:C2.o 3+3:C2.o 6+2:Db2.o 8+3:C2.o 11+3:C2.o 14+2:E2.o 16+3:C2.o 19+3:C2.o 22+2:Gb2.o 24+4:F2.o 28+4:Db2.o")
    b.riff(44, hits, 2, 2)
    for bar in range(44, 48):
        b.drum("kick", bar, "X..X..X.X..X..X.")
        b.drum("snare", bar, "X..X..X.X..X..X.", gain=0.7)
        b.drum("alfaia", bar, "X..X..X.X..X..X.", pan=-0.4)
        b.drum("anvil", bar, "X..X..X.X..X..X.", pan=0.5)
    b.riff(48, G("0+16:C2.o"), 1, 1)
    b.drum("kick", 48, "X")
    b.drum("boom", 48, "X")
    b.drum("sheet", 48, "X")
    levels = {"berimbau": -19, "voice": -18, "lead": -14.5, "kick": -17, "snare": -16.5, "drums": -17, "hat": -27, "metal": -23,
              "boom": -21, "guitar": -13, "bass": -18, "strings": -19, "choir": -19}
    sends = {"voice": .5, "berimbau": .4, "lead": .3, "snare": .18, "drums": .14, "metal": .4, "choir": .4, "strings": .2,
             "boom": .2, "guitar": .04, "hat": .06}
    return master(mix, levels, sends, r, b.kicks, 2.0, fade=2.5)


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
    # A slow heart under it.
    for bar in range(4, 34):
        if bar % 8 != 7:
            b.drum("zabumba", bar, "x..o............", gain=0.8)
    for bar in range(12, 32, 2):
        b.drum("alfaia2", bar, "..........o.....", pan=0.5, gain=0.7)
    # Iron answering from the works, near and far.
    for bar, s, what, p, v in ((2, 5, "rail", -.7, .5), (7, 9, "sheet", .6, .6), (11, 2, "anvil", .8, .3), (15, 6, "rail", .5, .6),
                               (19, 11, "sheet", -.6, .8), (22, 3, "anvil", -.8, .3), (26, 8, "rail", .7, .6), (31, 4, "sheet", -.4, .5)):
        b.drum(what, bar, "." * s + "x", gain=v, pan=p)
    # The viola: the theme in fragments, as if remembered.
    frag = {4: [(0, "D3", .9), (6, "Eb4", .7), (10, "D4", .6)], 6: [(0, "A2", .8), (5, "F#3", .6), (9, "G3", .6), (12, "F#3", .5)],
            9: [(0, "D3", .9), (4, "C4", .6), (8, "Bb3", .6), (12, "F#3", .7)], 13: [(0, "G2", .8), (6, "D4", .7), (9, "Eb4", .7), (14, "D4", .5)],
            17: [(0, "D3", .9), (3, "A3", .5), (6, "Eb4", .7), (10, "F#4", .7)], 20: [(0, "Bb2", .8), (6, "D4", .6), (11, "C4", .6)],
            24: [(0, "D3", .9), (6, "Eb4", .7), (10, "D4", .6)], 28: [(0, "A2", .8), (5, "F#3", .6), (9, "Eb3", .6)], 32: [(0, "D3", .8)]}
    for bar, notes in frag.items():
        b.pluck("viola", bar, [(s, note(m), v) for s, m, v in notes], "viola", pan=-0.3, ring=4.0)
    b.pluck("berimbau", 15, [(0, note("D3"), .7), (4, note("D3"), .4), (6, note("Eb3"), .7)], "berimbau", pan=.6, ring=1.6)
    b.pluck("berimbau", 23, [(0, note("D3"), .7), (4, note("D3"), .4), (6, note("Eb3"), .7), (14, note("D3"), .4)], "berimbau", pan=.6, ring=1.6)
    # The fife and the voice, each once, far away.
    b.sing("pifano", 10, N("2.5:A4/0.6u 0.5:Bb4 1.5:A4m 0.5:G4 3:F#4f"), "voice", 0.7, 0.45, vib=0.3, glide=0.08)
    b.sing("voice", 18, N("3:D4/0.6u 1:Eb4 2:D4m 1:C4 1:Bb3  1:C4 1:Bb3 5:A3f"), "voice", 1.0, -0.2, vowels="oaeo", vib=0.4, glide=0.1)
    b.sing("pifano", 27, N("2:D5/0.5u 0.5:Eb5 1.5:D5m 0.5:C5 0.5:Bb4 4:A4f"), "voice", 0.6, 0.5, vib=0.3, glide=0.08)
    # Low strings and a breath of choir as it nears.
    for bar, bars, chord in ((14, 4, "D2 A2"), (18, 4, "Bb1 F2 D3"), (22, 3, "Eb2 Bb2"), (25, 5, "D2 A2 Eb3")):
        x = sy.strings([note(c) for c in chord.split()], bars * b.bar, r, 3.0, 3.0, 4, 1100)
        mix.add("strings", b.at(bar), x)
    for bar, chord in ((16, "D3 Eb3"), (24, "D3 Ab3")):
        mix.add("choir", b.at(bar), sy.choir([note(c) for c in chord.split()], 9, r, "u", 4, 3.0, 4.0))
    b.drum("boom", 14, "x")
    b.drum("boom", 25, "x")
    levels = {"pad": -18, "wind": -27, "drums": -22, "metal": -27, "viola": -19, "berimbau": -25, "voice": -25, "strings": -22,
              "choir": -26, "boom": -23}
    sends = {"pad": .1, "wind": .2, "drums": .35, "metal": 1.2, "viola": .7, "berimbau": 1.0, "voice": 1.1, "strings": .4,
             "choir": .8, "boom": .4}
    return master(mix, levels, sends, r, (), 5.0, fade=5.0, target=-20.0)


PIECES = {"crepusculo": crepusculo, "casca": casca, "nevoa": nevoa}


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
        wav = os.path.join(args.out, name + "_first.wav")
        ogg = os.path.join(args.out, name + "_first.ogg")
        write_wav(wav, x)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True)
        if not args.wav:
            os.remove(wav)
        print(f"{name}: {x.shape[1] / SR:.1f} s, {loudness(x):.1f} LUFS, peak {20 * np.log10(np.abs(x).max()):.1f} dB, "
              f"{os.path.getsize(ogg) // 1024} KiB")


if __name__ == "__main__":
    main()
