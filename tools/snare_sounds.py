"""The sounds of the four snares as they go off (C7.15, specs/difficulty.md,
"How a snare sounds"). Pure Python and no samples: each thing in a snare is a
few ringing filters (its modes), pushed by blows, and the air, the leaves and
the cloth are noise between two pitches.

Not in the game yet: the owner hears them first. Deterministic, like
tools/gen_audio.py. Each function returns its samples,
-1 to 1, at RATE.
"""
import math

RATE = 32000          # twice the other sounds': brass and tin ring high


def noise(n, seed):
    x, out = seed, []
    for _ in range(n):
        x = (1103515245 * x + 12345) & 0x7FFFFFFF
        out.append(x / 0x3FFFFFFF - 1.0)
    return out


def struck(push, modes):
    """What a thing does when pushed: its modes (Hz, loudness, seconds to die
    away), each a ringing filter on the push."""
    n = len(push)
    out = [0.0] * n
    for hz, much, dies in modes:
        w, r = 2 * math.pi * hz / RATE, math.exp(-1.0 / (dies * RATE))
        a, b, g = 2 * r * math.cos(w), r * r, much * math.sin(w)
        y1 = y2 = 0.0
        for i in range(n):
            y = a * y1 - b * y2 + g * push[i]
            y2, y1 = y1, y
            out[i] += y
    return out


def hits(n, blows, raw):
    """Blows as pushes: (at, how hard, how long the touch lasts). A short
    touch is bright, a long one dull."""
    push = [0.0] * n
    for at, hard, touch in blows:
        a, m = int(at * RATE), max(2, int(touch * RATE))
        for k in range(min(m, n - a)):
            push[a + k] += hard * math.sin(math.pi * (k + 0.5) / m) * (1.0 + 0.5 * raw[(a + k) % n]) * math.pi / (2 * m)
    return push


def band(raw, low, high):
    """Noise between two pitches, each a number or a function of time."""
    out, x, y, x2 = [], 0.0, 0.0, 0.0
    for i, v in enumerate(raw):
        t = i / RATE
        h = high(t) if callable(high) else high
        l = low(t) if callable(low) else low
        ah, al = 1 - math.exp(-2 * math.pi * h / RATE), 1 - math.exp(-2 * math.pi * l / RATE)
        x += ah * (v - x)
        x2 += ah * (x - x2)
        y += al * (x2 - y)
        out.append(x2 - y)
    return out


def level(s):
    top = max(abs(v) for v in s) or 1.0
    return [v / top for v in s]


def bump(t, at, rise, fall):
    u = t - at
    return math.exp(-(u / rise) ** 2) if u < 0 else math.exp(-u / fall)


def finish(s, seconds, loud, fade=0.08):
    """Level: the loudest moment at `loud`, soft at the top, silent at the end."""
    k = 1.25 / (max(abs(v) for v in s) or 1.0)
    out = []
    for i, v in enumerate(s):
        t = i / RATE
        v = math.tanh(k * v) / math.tanh(1.25)
        out.append(loud * v * min(1.0, t / 0.0015) * min(1.0, max(0.0, seconds - t) / fade))
    return out


def wire():
    """Steel wire running through its own loop until it bites, the twang of
    it, and the small bell: shaken by the stake, then torn off it, and choked
    by the ground."""
    sec, grip, fell = 1.6, 0.11, 0.56
    n = int(RATE * sec)
    raw = noise(n, 7151)
    run = band(raw, lambda t: 900 + 2600 * min(1, t / grip), lambda t: 2200 + 5200 * min(1, t / grip))
    twang = struck(hits(n, [(grip, 1.0, 0.0011)], raw),
                   [(196.0 * k * math.sqrt(1 + 0.0011 * k * k), 0.9 / k ** 0.75, 0.30 / k ** 0.55) for k in range(1, 15)])
    thud = struck(hits(n, [(grip, 1.0, 0.004), (fell, 0.55, 0.006)], raw), [(142.0, 1.0, 0.040), (318.0, 0.5, 0.022), (705.0, 0.25, 0.010)])
    # The clapper: hard at the jerk, then whenever the stake swings back; and
    # where the bell lands, rolls and lies.
    blows = [(0.118, 1.0), (0.178, 0.42), (0.262, 0.74), (0.330, 0.30), (0.418, 0.50), (fell, 0.66), (fell + 0.105, 0.34),
             (fell + 0.176, 0.20), (fell + 0.300, 0.09)]
    push = hits(n, [(a, h, 0.00016) for a, h in blows], raw)
    bell = struck(push, [(2093.0, 0.80, 0.36), (2100.0, 0.22, 0.30), (4060.0, 0.66, 0.24), (4079.0, 0.24, 0.20), (5480.0, 0.46, 0.15),
                         (6930.0, 0.44, 0.11), (9350.0, 0.32, 0.065), (12100.0, 0.20, 0.035)])
    bite = []
    for i in range(n):
        t = i / RATE
        z = run[i] * (min(1.0, t / 0.03) * (0.35 + 0.65 * min(1, t / grip)) if t < grip else math.exp(-(t - grip) / 0.008))
        bite.append(z)
        if t > fell:
            bell[i] *= 0.25 + 0.75 * math.exp(-(t - fell) / 0.030)
    bite, twang, thud, bell = map(level, (bite, twang, thud, bell))
    out = [0.34 * bite[i] + 0.40 * twang[i] + 0.34 * thud[i] + 0.80 * bell[i] for i in range(n)]
    return finish(out, sec, 0.86)


def sapling():
    """The peg goes, the young tree whips up through the air and its leaves,
    the cord snatches tight, and it sways to a stop."""
    sec = 2.2
    n = int(RATE * sec)
    raw, raw2 = noise(n, 7152), noise(n, 9157)
    peg = struck(hits(n, [(0.004, 1.0, 0.0008), (0.034, 0.35, 0.0012)], raw), [(640.0, 0.9, 0.018), (1180.0, 0.7, 0.012), (2260.0, 0.4, 0.007), (236.0, 0.6, 0.028)])
    up = 0.20            # when it stands again

    def sways(t):
        return math.exp(-(t - up) / 0.48) * abs(math.sin(2 * math.pi * 1.55 * (t - up))) ** 1.5 if t > up else 0.0

    air = band(raw, lambda t: 180 + 620 * bump(t, up, 0.085, 0.10) + 160 * sways(t), lambda t: 420 + 2500 * bump(t, up, 0.085, 0.11) + 1100 * sways(t))
    leaves = band(raw2, 2600, 9000)
    cord = struck(hits(n, [(up + 0.012, 1.0, 0.0045)], raw), [(96.0, 1.0, 0.070), (203.0, 0.6, 0.045), (431.0, 0.30, 0.022), (880.0, 0.14, 0.012)])
    # Green wood complaining as it bends: small slips, close together.
    slips, t, k = [], up + 0.05, 0
    while t < 1.35:
        sway = abs(math.cos(2 * math.pi * 1.55 * (t - up)))
        r = 0.5 * (raw[(k * 977) % n] + 1)
        if sway > 0.35 + 0.4 * r:
            slips.append((t, sway ** 2 * (0.35 + 0.65 * r) * math.exp(-(t - up) / 0.38), 0.0009 + 0.0008 * r))
        k += 1
        t += 0.013 + 0.030 * (1.0 - sway) + 0.016 * r
    creak = struck(hits(n, slips, raw2), [(520.0, 0.8, 0.010), (1010.0, 0.5, 0.007), (1720.0, 0.25, 0.004)])
    A, B, flake = [], [], 0.0
    for i in range(n):
        t = i / RATE
        # Each pass of the sway is a softer swish.
        u = t - up
        sway = sways(t)
        rush = bump(t, up, 0.085, 0.060)
        if i % 37 == 0:                                         # leaf by leaf
            flake = max(0.0, raw2[(i * 7 + 13) % n]) ** 3
        leaf = leaves[i] * (1.15 * bump(t, up + 0.015, 0.06, 0.13) + 1.00 * sway) * (0.30 + 1.9 * flake)
        A.append(air[i] * (rush + 0.62 * sway))
        B.append(leaf)
    A, B, peg, cord, creak = map(level, (A, B, peg, cord, creak))
    out = [0.55 * peg[i] + 0.85 * A[i] + 0.55 * B[i] + 0.50 * cord[i] + 0.20 * creak[i] for i in range(n)]
    return finish(out, sec, 0.84)


def cloth():
    """A rope of rags pulled tight, two cans, a big one and a small one,
    clattering on the branch, and the branch coming down with them."""
    sec = 1.5
    n = int(RATE * sec)
    raw, raw2 = noise(n, 7153), noise(n, 9167)
    flap = band(raw, 110, lambda t: 500 + 1500 * bump(t, 0.06, 0.03, 0.05))
    big = [(0.075, 1.0), (0.128, 0.55), (0.171, 0.80), (0.246, 0.45), (0.301, 0.66), (0.388, 0.36), (0.447, 0.45), (0.561, 0.30),
           (0.668, 0.20), (0.815, 0.13), (0.845, 0.08)]
    small = [(0.092, 0.9), (0.149, 0.75), (0.206, 0.50), (0.229, 0.62), (0.318, 0.52), (0.352, 0.28), (0.431, 0.40), (0.512, 0.33),
             (0.540, 0.18), (0.655, 0.22), (0.743, 0.15), (0.930, 0.10), (0.955, 0.06)]
    a = struck(hits(n, [(t, h, 0.0003) for t, h in big], raw),
               [(430.0, 0.40, 0.045), (1015.0, 0.80, 0.075), (1492.0, 0.65, 0.063), (2230.0, 0.55, 0.051), (3120.0, 0.42, 0.039), (4470.0, 0.30, 0.024), (6400.0, 0.20, 0.015)])
    b = struck(hits(n, [(t, h, 0.00025) for t, h in small], raw2),
               [(690.0, 0.35, 0.036), (1560.0, 0.75, 0.060), (2210.0, 0.60, 0.054), (3390.0, 0.50, 0.039), (4820.0, 0.38, 0.027), (7100.0, 0.24, 0.015)])
    # The branch: dry wood, a few slow slips.
    creak = struck(hits(n, [(0.10 + 0.019 * k + 0.0017 * k * (k % 3), 0.5 * math.exp(-k / 9.0), 0.0018) for k in range(20)], raw),
                   [(330.0, 0.9, 0.012), (742.0, 0.6, 0.008), (1290.0, 0.3, 0.005)])
    knock = struck(hits(n, [(0.066, 1.0, 0.005), (0.385, 0.85, 0.006), (0.452, 0.30, 0.006)], raw), [(118.0, 1.0, 0.045), (260.0, 0.5, 0.024)])
    F = []
    for i in range(n):
        t = i / RATE
        f = flap[i] * (bump(t, 0.06, 0.030, 0.045) + 0.35 * bump(t, 0.20, 0.03, 0.06))
        F.append(f)
    F, a, b, creak, knock = map(level, (F, a, b, creak, knock))
    out = [0.55 * F[i] + 0.80 * a[i] + 0.70 * b[i] + 0.22 * creak[i] + 0.45 * knock[i] for i in range(n)]
    return finish(out, sec, 0.84)


def scrap():
    """Two rake heads slammed together: a flat, ugly clang that chatters, the
    plank under it, the twigs over it."""
    sec = 1.8
    n = int(RATE * sec)
    raw, raw2 = noise(n, 7154), noise(n, 9177)
    shut = 0.055
    scrape = band(raw2, 1100, 5200)
    blows = [(shut, 1.0), (shut + 0.021, 0.40), (shut + 0.072, 0.55), (shut + 0.118, 0.30), (shut + 0.156, 0.22), (shut + 0.187, 0.16),
             (shut + 0.212, 0.11), (shut + 0.232, 0.08)]
    m1 = [(317.0, 0.42, 0.26), (541.0, 0.60, 0.27), (873.0, 0.72, 0.25), (1290.0, 0.74, 0.21), (1835.0, 0.70, 0.17), (2610.0, 0.62, 0.12),
          (3570.0, 0.54, 0.085), (4880.0, 0.44, 0.055), (6700.0, 0.32, 0.035), (9200.0, 0.20, 0.018)]
    push = hits(n, [(t, h, 0.0002) for t, h in blows], raw)
    a = struck(push, m1)
    b = struck(push, [(hz * 1.037 + 9, g * 0.7, d * 0.8) for hz, g, d in m1])          # the other head, a little smaller
    plank = struck(hits(n, [(shut, 1.0, 0.006), (shut + 0.072, 0.35, 0.006)], raw), [(88.0, 1.1, 0.060), (176.0, 0.7, 0.040), (345.0, 0.35, 0.020)])
    twigs = struck(hits(n, [(0.030, 0.6, 0.0004), (0.064, 0.9, 0.0004), (0.101, 0.45, 0.0003), (0.190, 0.5, 0.0004), (0.262, 0.25, 0.0003), (0.420, 0.18, 0.0003)], raw2),
                   [(1480.0, 0.7, 0.006), (2950.0, 0.6, 0.004), (5200.0, 0.4, 0.003)])
    S, C = [], []
    for i in range(n):
        t = i / RATE
        # Loose tines buzz against each other while the heads still ring.
        rough = 0.34 * math.exp(-t / 0.35)
        buzz = 1.0 - rough + rough * (1.0 if math.sin(2 * math.pi * 47.0 * t + 1.2 * math.sin(2 * math.pi * 7.3 * t)) > 0.1 else 0.0)
        s = scrape[i] * 0.9 * (t / shut) ** 2 if t < shut else scrape[i] * 0.30 * math.exp(-(t - shut) / 0.05)
        S.append(s)
        C.append((a[i] + 0.84 * b[i]) * buzz)
    S, C, plank, twigs = map(level, (S, C, plank, twigs))
    out = [0.22 * S[i] + 0.95 * C[i] + 0.55 * plank[i] + 0.30 * twigs[i] for i in range(n)]
    return finish(out, sec, 0.90)


SOUNDS = {"wire": wire, "sapling": sapling, "cloth": cloth, "scrap": scrap}   # by kind (domain/snares.lua)
