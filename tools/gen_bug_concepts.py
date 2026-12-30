"""First rough sculpts of the risen insects that are not in the game yet
(specs/bestiary.md): still figures, for the wiki's concept pictures
(tools/gen_wiki_images.py) and for the owner to judge before each is built
(C7.3 to C7.7). Nothing here ships. When a kind is built, its sculpt goes from
here to its own generator.

    python3 tools/gen_bug_concepts.py --preview SHEET.png [KIND ...]

Metres; +Y is the front, +Z up. Needs numpy and Pillow.
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import meshkit as mk  # noqa: E402
import sculptkit as sk  # noqa: E402
from sculptkit import blob, bristles, foot, limb, rings, shell, spike, tube, wing  # noqa: E402

SIDES = ((-1.0, "l"), (1.0, "r"))


def antennae(m, root, points, r, mat="dark", club=0.0, beads=0, per=5):
    for x, _ in SIDES:
        p = [(root[0] * x, root[1], root[2])] + [(q[0] * x, q[1], q[2]) for q in points]
        n = len(p)
        line = tube(m, mat, p, [r * (1 - 0.65 * k / (n - 1)) for k in range(n)], 6, per)
        if club:
            blob(m, mat, line[-1], (club * 0.7, club * 0.8, club * 1.5), rows=6, sides=8)
        for q in line[:: max(1, len(line) // beads)] if beads else ():
            blob(m, mat, q, (r * 1.75,) * 3, rows=5, sides=7)


def termite(m):
    """Blind: a smooth head with no eyes, and one hand flat on the ground."""
    for x, _ in SIDES:
        limb(m, (0.14 * x, -0.10, 0.74), (0.30 * x, 0.20, 0.58), 0.070, 0.052, "pale")
        limb(m, (0.30 * x, 0.20, 0.58), (0.27 * x, -0.02, 0.12), 0.050, 0.036, "pale", spines=2, spine=0.03)
        foot(m, (0.27 * x, -0.02, 0.11), (0.30 * x, 0.20, 0.025), 0.032, "pale")
    limb(m, (-0.19, 0.30, 1.14), (-0.36, 0.46, 0.76), 0.058, 0.044, "pale")
    limb(m, (-0.36, 0.46, 0.76), (-0.34, 0.66, 0.10), 0.042, 0.028, "pale")
    for k in (-1, 0, 1):
        tube(m, "pale", [(-0.34, 0.66, 0.10), (-0.34 + 0.05 * k, 0.74, 0.05), (-0.34 + 0.10 * k, 0.86 - 0.03 * abs(k), 0.012)], [0.022, 0.015, 0.006], 7, 4)
    limb(m, (0.19, 0.30, 1.14), (0.38, 0.36, 0.86), 0.058, 0.044, "pale")
    limb(m, (0.38, 0.36, 0.86), (0.33, 0.64, 0.80), 0.042, 0.026, "pale")
    for k in (-1, 0, 1):
        tube(m, "pale", [(0.33, 0.63, 0.80), (0.33 + 0.03 * k, 0.72, 0.80), (0.33 + 0.05 * k, 0.79, 0.74)], [0.018, 0.013, 0.005], 7, 4)
    for x, _ in SIDES:
        limb(m, (0.16 * x, 0.22, 0.98), (0.27 * x, 0.36, 0.80), 0.036, 0.026, "pale")
        limb(m, (0.27 * x, 0.36, 0.80), (0.18 * x, 0.48, 0.74), 0.026, 0.010, "pale")
    rings(m, "pale", [(0, 0.38, 1.24), (0, 0.24, 1.14), (0, 0.06, 0.92)], [(0.17, 0.15), (0.24, 0.20), (0.15, 0.13)], 3, lip=0.10, seed=2, rough=(0.012, 9, 4))
    rings(m, "gut", [(0, 0.10, 0.94), (0, -0.14, 0.88), (0, -0.46, 0.80), (0, -0.74, 0.58), (0, -0.86, 0.40)], [0.13, (0.28, 0.26), (0.36, 0.34), (0.26, 0.26), 0.07], 9,
          lip=0.045, seed=5, rough=(0.022, 5, 6), sides=24)
    tube(m, "soft", [(0, 0.36, 1.22), (0, 0.46, 1.27)], [0.12, 0.11], 12, 2)
    # The head: a long amber capsule, and jaws made for wood.
    blob(m, "amber", (0, 0.62, 1.27), (0.185, 0.27, 0.170), (-14, 0, 0), rough=(0.006, 9, 3), rows=16, sides=24,
         shape=lambda z, a: 1.0 + 0.07 * np.cos(a) ** 2 - 0.05 * np.maximum(0, z))
    blob(m, "dark", (0, 0.86, 1.19), (0.12, 0.05, 0.055), (-14, 0, 0))
    for x, _ in SIDES:
        jaw = [(0.105 * x, 0.83, 1.19), (0.165 * x, 0.97, 1.15), (0.135 * x, 1.12, 1.115), (0.015 * x, 1.21, 1.10)]
        tube(m, "dark", jaw, [(0.050, 0.036), (0.042, 0.030), (0.028, 0.022), (0.003, 0.003)], 9, 5)
        for t, s in ((0, 0.045), (1, 0.035)):
            c = (np.array(jaw[1 + t]) + np.array(jaw[1])) / 2 if t else np.array(jaw[1])
            spike(m, "dark", c, c + np.array((-0.075 * x, 0.02, 0.0)), s * 0.42)
        spike(m, "dark", (0.06 * x, 0.88, 1.15), (0.05 * x, 0.96, 1.07), 0.014)
    antennae(m, (0.135, 0.80, 1.28), [(0.30, 0.94, 1.32), (0.42, 1.10, 1.18), (0.46, 1.22, 0.92)], 0.012, "amber", beads=14, per=9)


def cockroach(m):
    """A doorway of a creature under a shell that never stopped growing."""
    for x, _ in SIDES:
        limb(m, (0.28 * x, -0.10, 1.02), (0.48 * x, 0.20, 0.66), 0.150, 0.110, belly=1.1, spines=4, spine=0.12)
        limb(m, (0.48 * x, 0.20, 0.66), (0.44 * x, -0.12 - 0.10 * (x > 0), 0.17), 0.105, 0.070, spines=6, spine=0.15)
        foot(m, (0.44 * x, -0.12 - 0.10 * (x > 0), 0.16), (0.52 * x, 0.18 - 0.12 * (x > 0), 0.04), 0.062)
        limb(m, (0.46 * x, 0.22, 1.72), (0.80 * x, 0.36, 1.32), 0.140, 0.105, spines=3, spine=0.11)
        limb(m, (0.80 * x, 0.36, 1.32), (0.70 * x, 0.66, 0.86), 0.105, 0.075, spines=6, spine=0.16, down=(0, -1, -0.2))
        for k in (-1, 0, 1):
            spike(m, "dark", (0.70 * x + 0.03 * k, 0.67, 0.86), (0.66 * x + 0.10 * k, 0.86, 0.68), 0.034, bend=(0, 0.05, 0.03))
        limb(m, (0.36 * x, 0.30, 1.40), (0.54 * x, 0.52, 1.12), 0.080, 0.060, spines=3, spine=0.08)
        limb(m, (0.54 * x, 0.52, 1.12), (0.34 * x, 0.72, 0.98), 0.056, 0.022, spines=3, spine=0.07)
    rings(m, "belly", [(0, 0.30, 1.82), (0, 0.26, 1.46), (0, 0.06, 1.06), (0, -0.16, 0.76), (0, -0.30, 0.56)], [(0.40, 0.30), (0.50, 0.36), (0.42, 0.32), (0.28, 0.22), 0.09], 8,
          lip=0.08, seed=4, sides=24, up=(0, 1, 0), rough=(0.014, 7, 5))
    # The back: plates as wide as a door, each over the next.
    for k, (z, y, w, d, h, t) in enumerate(((1.98, -0.02, 0.66, 0.46, 0.34, 30), (1.72, -0.12, 0.70, 0.46, 0.34, 20), (1.46, -0.20, 0.70, 0.44, 0.34, 11),
                                            (1.20, -0.26, 0.66, 0.40, 0.33, 3), (0.96, -0.30, 0.56, 0.34, 0.32, -5), (0.74, -0.32, 0.42, 0.26, 0.28, -12))):
        shell(m, "shell", (0, y, z), (w, d, h), (86, 274), (-46, 40), 0.035, (t, 0, 0), rough=(0.022, 5, 20 + k), broken=0.055 + 0.03 * (k % 2), seed=30 + k, rows=10, cols=30, fit=False)
    for x, _ in SIDES:
        wing(m, "case", [(0.10 * x, -0.42, 2.10), (0.46 * x, -0.60, 1.86), (0.60 * x, -0.72, 1.32), (0.44 * x, -0.74, 0.72)],
             [(0.02 * x, -0.50, 2.02), (0.06 * x, -0.70, 1.60), (0.10 * x, -0.78, 1.16), (0.20 * x, -0.76, 0.76)], 0.035, 11 + (x > 0), 0.24, veins=6, vr=0.011, rows=20, cols=12, freq=3.0)
        spike(m, "shell", (0.12 * x, -0.42, 0.62), (0.30 * x, -0.78, 0.44), 0.040, bend=(0.02 * x, -0.04, -0.05))
    # The hood over the head, too thick for it to look up.
    shell(m, "shield", (0, 0.26, 1.96), (0.70, 0.62, 0.42), (-180, 180), (6, 88), 0.060, (-26, 0, 0), rough=(0.024, 5, 3), broken=0.045, seed=12, rows=14, cols=40)
    blob(m, "shell", (0, 0.24, 1.88), (0.44, 0.36, 0.28), rough=(0.02, 6, 9))
    blob(m, "shell", (0, 0.66, 1.80), (0.19, 0.16, 0.25), (18, 0, 0), rough=(0.012, 9, 2))
    for x, _ in SIDES:
        blob(m, "eye", (0.155 * x, 0.72, 1.88), (0.060, 0.085, 0.120), (18, -10 * x, 0))
        tube(m, "dark", [(0.09 * x, 0.72, 1.58), (0.12 * x, 0.80, 1.50), (0.02 * x, 0.85, 1.46)], [0.055, 0.045, 0.008], 8, 4)
        tube(m, "shell", [(0.13 * x, 0.72, 1.60), (0.22 * x, 0.88, 1.54), (0.20 * x, 0.96, 1.40)], [0.026, 0.020, 0.010], 7, 4)
    antennae(m, (0.09, 0.80, 1.90), [(0.30, 1.05, 2.12), (0.66, 1.00, 2.36), (0.98, 0.62, 2.40), (1.16, 0.10, 2.18), (1.22, -0.36, 1.80)], 0.020, per=6)


def mantis(m):
    """Long, thin, and showing off."""
    limb(m, (-0.10, -0.04, 1.02), (-0.26, 0.10, 0.56), 0.046, 0.034, sides=10)
    limb(m, (-0.26, 0.10, 0.56), (-0.20, -0.08, 0.08), 0.032, 0.022, spines=3, spine=0.03)
    foot(m, (-0.20, -0.08, 0.08), (-0.26, 0.14, 0.02), 0.022)
    limb(m, (0.10, -0.02, 1.02), (0.36, 0.26, 0.92), 0.046, 0.034, sides=10)                 # one leg up, mid-step
    limb(m, (0.36, 0.26, 0.92), (0.40, 0.22, 0.42), 0.032, 0.022, spines=3, spine=0.03)
    foot(m, (0.40, 0.22, 0.42), (0.47, 0.38, 0.30), 0.022)
    limb(m, (-0.10, 0.04, 1.14), (-0.42, -0.02, 1.02), 0.034, 0.026)
    limb(m, (-0.42, -0.02, 1.02), (-0.62, 0.08, 1.34), 0.024, 0.014, spines=2, spine=0.025)
    limb(m, (0.10, 0.04, 1.14), (0.40, -0.08, 1.16), 0.034, 0.026)
    limb(m, (0.40, -0.08, 1.16), (0.60, -0.04, 0.86), 0.024, 0.014, spines=2, spine=0.025)
    body = [(0, -0.02, 1.00), (0.03, 0.02, 1.22), (0.02, 0.09, 1.52), (-0.03, 0.14, 1.80), (-0.05, 0.16, 1.94)]
    tube(m, "shell", body, [(0.105, 0.095), (0.075, 0.065), (0.060, 0.052), (0.105, 0.070), (0.050, 0.045)], 16, 7, rough=(0.006, 13, 4))
    for k in range(9):
        t = 0.25 + 0.06 * k
        p = np.array(body[1]) + (np.array(body[3]) - np.array(body[1])) * (k / 8.0)
        for x, _ in SIDES:
            spike(m, "shell", p + np.array((0.055 * x, 0, 0)), p + np.array((0.095 * x, -0.01, 0.02)), 0.010, 4)
    rings(m, "belly", [(0, -0.02, 1.04), (0.02, -0.24, 0.92), (0.05, -0.56, 0.84), (0.09, -0.88, 0.90), (0.12, -1.06, 1.04)], [0.10, (0.15, 0.13), (0.18, 0.13), (0.12, 0.09), 0.03], 8, lip=0.08, seed=5)
    for x, _ in SIDES:
        wing(m, "case", [(0.05 * x, -0.02, 1.20), (0.20 * x, -0.24, 1.10), (0.27 * x, -0.60, 1.00), (0.24 * x, -0.98, 0.92)],
             [(0.00, -0.06, 1.16), (0.02 * x, -0.34, 1.08), (0.04 * x, -0.66, 1.00), (0.12 * x, -1.02, 0.94)], 0.030, 5 + (x > 0), 0.22, veins=5, vr=0.006)
    # The arms: one folded as if in prayer, one held out like a flourish.
    for x, sh, el, wr, tip in ((-1, (-0.10, 0.17, 1.72), (-0.24, 0.40, 1.46), (-0.20, 0.52, 1.92), (-0.15, 0.60, 1.52)),
                               (1, (0.02, 0.17, 1.72), (0.36, 0.30, 1.86), (0.70, 0.36, 2.16), (0.90, 0.44, 1.86))):
        limb(m, sh, el, 0.046, 0.040)
        a, b, c = np.array(el), np.array(wr), np.array(tip)
        limb(m, a, b, 0.062, 0.040, belly=1.15, spines=8, spine=0.075, down=tuple(c - b))
        tube(m, "shell", [b, (b + c) / 2 + np.array((0, 0.05, 0.02)), c], [0.036, 0.026, 0.004], 9, 5)
        for k in range(6):
            p = b + (c - b) * (0.18 + 0.12 * k) + np.array((0, 0.03, 0.01))
            spike(m, "dark", p, p + (a - b) * 0.10 + (c - b) * 0.04, 0.008, 4)
    # The head, cocked to one side.
    turn, at = sk.rot(-6, 22, -10), np.array((-0.06, 0.24, 2.02))
    q = lambda p: tuple(turn @ np.asarray(p, float) + at)
    blob(m, "shell", at, (0.150, 0.075, 0.115), (-6, 22, -10), shape=lambda z, a: 0.62 + 0.42 * (z + 1) / 2 + 0.10 * z)
    for x, _ in SIDES:
        blob(m, "eye", q((0.150 * x, 0.015, 0.062)), (0.056, 0.060, 0.084), (-6, 22 + 24 * x, -10))
        tube(m, "dark", [q((0.024 * x, 0.030, -0.048)), q((0.040 * x, 0.050, -0.085)), q((0.004 * x, 0.056, -0.108))], [0.022, 0.017, 0.003], 7, 4)
        tube(m, "shell", [q((0.035 * x, 0.065, 0.075)), q((0.12 * x, 0.16, 0.30)), q((0.34 * x, 0.16, 0.52)), q((0.60 * x, 0.06, 0.60))], [0.008, 0.006, 0.004, 0.002], 6, 7)


def butterfly(m):
    """Bowed under wings that never opened."""
    limb(m, (-0.09, -0.04, 0.86), (-0.15, 0.14, 0.48), 0.050, 0.036, "fur")
    limb(m, (-0.15, 0.14, 0.48), (-0.13, -0.04, 0.08), 0.034, 0.024, "dark")
    foot(m, (-0.13, -0.04, 0.08), (-0.14, 0.15, 0.02), 0.024, "dark")
    limb(m, (0.09, -0.06, 0.86), (0.17, -0.06, 0.46), 0.050, 0.036, "fur")                    # the leg it drags
    limb(m, (0.17, -0.06, 0.46), (0.22, -0.42, 0.10), 0.034, 0.024, "dark")
    foot(m, (0.22, -0.42, 0.10), (0.26, -0.62, 0.03), 0.024, "dark")
    for x, el, wr, tip in ((-1, (-0.30, 0.20, 0.98), (-0.20, 0.36, 0.72), (-0.17, 0.42, 0.60)), (1, (0.30, 0.22, 1.04), (0.06, 0.40, 1.10), (-0.05, 0.42, 1.17))):
        limb(m, (0.16 * x, 0.10, 1.30), el, 0.042, 0.032, "fur")
        limb(m, el, wr, 0.030, 0.020, "dark")
        for k in (-1, 0, 1):
            w = np.array(wr) + np.array((0.018 * k, 0, 0))
            tube(m, "dark", [w, (w + np.array(tip)) / 2 + np.array((0.01 * k, 0.015, 0)), np.array(tip) + np.array((0.035 * k, 0, 0.01 * abs(k)))], [0.013, 0.010, 0.004], 6, 4)
    for x, _ in SIDES:
        limb(m, (0.12 * x, 0.12, 1.10), (0.22 * x, 0.22, 0.94), 0.026, 0.020, "dark")
        limb(m, (0.22 * x, 0.22, 0.94), (0.10 * x, 0.30, 0.90), 0.019, 0.008, "dark")
    tube(m, "fur", [(0, -0.05, 0.84), (0, -0.04, 1.02), (0, 0.02, 1.22), (0, 0.10, 1.38), (0, 0.18, 1.46)], [0.10, (0.12, 0.11), (0.175, 0.15), (0.13, 0.12), 0.07], 18, 6, rough=(0.012, 12, 4))
    bristles(m, "hair", (0, 0.03, 1.24), (0.175, 0.15, 0.22), 520, 0.075, 0.0035, 6)
    rings(m, "belly", [(0, -0.05, 0.90), (0, -0.16, 0.78), (0, -0.26, 0.56), (0, -0.28, 0.36)], [0.09, 0.115, 0.095, 0.03], 7, lip=0.08, seed=3, up=(0, 1, 0))
    # The head, hung; the tongue uncurled and forgotten.
    blob(m, "fur", (0, 0.27, 1.44), (0.095, 0.095, 0.100), rough=(0.006, 14, 3))
    bristles(m, "hair", (0, 0.24, 1.47), (0.095, 0.09, 0.095), 150, 0.045, 0.003, 8, where=lambda d: d[1] < 0.35)
    for x, _ in SIDES:
        blob(m, "eye", (0.082 * x, 0.320, 1.425), (0.056, 0.062, 0.072), rows=14, sides=20)
    tube(m, "dark", [(0, 0.35, 1.38), (0.01, 0.40, 1.26), (0.04, 0.38, 1.13), (0.06, 0.42, 1.06), (0.03, 0.44, 1.09)], [0.012, 0.010, 0.008, 0.006, 0.004], 7, 6)
    antennae(m, (0.035, 0.33, 1.53), [(0.12, 0.50, 1.60), (0.22, 0.64, 1.46), (0.26, 0.70, 1.26)], 0.008, club=0.020)
    for x, _ in SIDES:
        s = 3 + (x > 0)
        wing(m, "wing", [(0.07 * x, -0.06, 1.36), (0.38 * x, -0.20, 1.44), (0.66 * x, -0.38, 1.12), (0.70 * x, -0.62, 0.62), (0.62 * x, -0.86, 0.16)],
             [(0.06 * x, -0.12, 1.24), (0.14 * x, -0.34, 0.94), (0.20 * x, -0.52, 0.66), (0.30 * x, -0.74, 0.36), (0.46 * x, -0.96, 0.05)], 0.075, s, 0.26, veins=7, vr=0.007, rows=26, cols=16, freq=4.5)
        wing(m, "wing", [(0.06 * x, -0.14, 1.20), (0.22 * x, -0.42, 0.84), (0.30 * x, -0.72, 0.42), (0.34 * x, -1.08, 0.05)],
             [(0.04 * x, -0.15, 1.10), (0.05 * x, -0.44, 0.70), (0.04 * x, -0.78, 0.30), (0.08 * x, -1.18, 0.02)], 0.065, s + 4, 0.28, veins=5, vr=0.006, rows=22, cols=12, freq=5)


def rhinoceros(m):
    """3.6 metres. What the old crews drew in the margins."""
    for x, _ in SIDES:
        limb(m, (0.42 * x, -0.10, 1.50), (0.68 * x, 0.24, 0.92), 0.27, 0.20, belly=1.08, spines=3, spine=0.20)
        limb(m, (0.68 * x, 0.24, 0.92), (0.62 * x, -0.10, 0.24), 0.19, 0.135, spines=5, spine=0.24)
        foot(m, (0.62 * x, -0.10, 0.23), (0.72 * x, 0.36, 0.07), 0.115)
        limb(m, (0.66 * x, 0.30, 2.50), (1.16 * x, 0.52, 1.96), 0.25, 0.19, spines=2, spine=0.18)
        limb(m, (1.16 * x, 0.52, 1.96), (0.98 * x, 1.00, 1.32), 0.19, 0.165, belly=1.15)
        for k in range(4):                                                                       # the digging teeth
            c = np.array((1.16 * x, 0.52, 1.96)) + (np.array((0.98 * x, 1.00, 1.32)) - np.array((1.16 * x, 0.52, 1.96))) * (0.35 + 0.20 * k)
            spike(m, "dark", c + np.array((0.10 * x, 0, 0)), c + np.array((0.36 * x, 0.10, -0.10)), 0.075, 7)
        for k in (-1, 0, 1):
            spike(m, "dark", (0.98 * x + 0.06 * k, 1.00, 1.32), (0.92 * x + 0.17 * k, 1.28, 1.02), 0.060, 7, bend=(0, 0.07, 0.05))
        limb(m, (0.52 * x, 0.40, 2.02), (0.80 * x, 0.76, 1.64), 0.145, 0.110, spines=2, spine=0.12)
        limb(m, (0.80 * x, 0.76, 1.64), (0.48 * x, 1.06, 1.46), 0.100, 0.040, spines=3, spine=0.12)
    rings(m, "belly", [(0, 0.34, 2.62), (0, 0.30, 2.14), (0, 0.06, 1.56), (0, -0.20, 1.18), (0, -0.36, 0.96)], [(0.54, 0.40), (0.72, 0.52), (0.64, 0.48), (0.42, 0.34), 0.14], 7,
          lip=0.07, seed=6, sides=26, up=(0, 1, 0), rough=(0.022, 4, 5))
    for x, lo in ((-1, (181, 292)), (1, (179, 68))):
        shell(m, "wingcase", (0, -0.16, 1.98), (0.98, 0.82, 1.10), lo, (-62, 70), 0.06, (12, 0, 0), rough=(0.034, 3.2, 14), broken=0.075 + 0.05 * (x > 0), seed=17 + x, rows=26, cols=24)
    shell(m, "shield", (0, 0.14, 2.68), (0.86, 0.72, 0.62), (-180, 180), (-6, 88), 0.07, (-22, 0, 0), rough=(0.034, 3.2, 6), broken=0.03, seed=21, rows=16, cols=40)
    blob(m, "shell", (0, 0.18, 2.62), (0.74, 0.58, 0.46), rough=(0.03, 4, 4))
    # The horn of the chest, over the head, and the horn of the head, forked.
    tube(m, "horn", [(0, 0.36, 3.14), (0, 0.66, 3.36), (0, 1.02, 3.42), (0, 1.36, 3.30)], [(0.26, 0.19), (0.17, 0.14), (0.11, 0.10), (0.015, 0.015)], 16, 8, rough=(0.012, 7, 3))
    blob(m, "shell", (0, 0.84, 2.62), (0.30, 0.28, 0.27), (-10, 0, 0), rough=(0.018, 6, 8))
    horn = [(0, 0.98, 2.74), (0, 1.36, 2.80), (0, 1.74, 3.04), (0, 1.94, 3.40)]
    tube(m, "horn", horn, [(0.18, 0.18), (0.125, 0.135), (0.095, 0.10), (0.105, 0.07)], 16, 8, rough=(0.012, 7, 5))
    for x, _ in SIDES:
        tube(m, "horn", [(0.02 * x, 1.92, 3.36), (0.17 * x, 1.99, 3.52), (0.30 * x, 1.93, 3.66)], [0.070, 0.055, 0.008], 10, 6)
        blob(m, "eye", (0.265 * x, 0.97, 2.62), (0.060, 0.080, 0.080))
        tube(m, "dark", [(0.13 * x, 1.02, 2.42), (0.18 * x, 1.18, 2.34), (0.03 * x, 1.26, 2.30)], [0.080, 0.062, 0.012], 9, 5)
        tube(m, "shell", [(0.24 * x, 1.00, 2.50), (0.42 * x, 1.16, 2.50), (0.50 * x, 1.24, 2.40)], [0.026, 0.022, 0.018], 7, 4)
        for k in (-1, 0, 1):
            blob(m, "shell", (0.52 * x + 0.03 * k, 1.27, 2.36 + 0.02 * k), (0.018, 0.050, 0.020), rows=6, sides=8)


# ---------------------------------------------------------------- textures

def _butterfly():
    """Orange and blue, gone to dust, with a dark hem."""
    n = 512
    t, s = np.mgrid[0:n, 0:n] / n             # s from the body to the tip, t from the leading edge
    one, two = sk.cells(n, 34, 5)
    img = np.broadcast_to(np.array((176.0, 92.0, 38.0)), (n, n, 3))
    img = sk.mix(img, np.array((92.0, 112.0, 142.0)), (0.34 - np.hypot(s - 0.30, t - 0.55)) / 0.10)
    img = sk.mix(img, np.array((40.0, 28.0, 26.0)), np.maximum((s - 0.80) / 0.05, (t - 0.84) / 0.05) + 1.4 * (sk.cloud(n, 9, 3) - 0.5))
    for k in range(6):
        c = 0.10 + 0.16 * k
        img = sk.mix(img, np.array((205.0, 196.0, 176.0)), (0.030 - np.hypot(s - 0.90, t - c)) / 0.008)
    for a, b, r in ((0.55, 0.30, 0.075), (0.60, 0.66, 0.060)):
        d = np.hypot(s - a, t - b)
        img = sk.mix(img, np.array((30.0, 22.0, 24.0)), (r - d) / 0.008)
        img = sk.mix(img, np.array((120.0, 142.0, 170.0)), (r * 0.52 - d) / 0.008)
    img = sk.mix(img, np.array((46.0, 32.0, 28.0)), 1 - (two - one) / 0.010)
    grey = img.mean(-1, keepdims=True)
    img = grey + (img - grey) * 0.78
    return sk.mix(img, np.array((150.0, 142.0, 128.0)), (sk.cloud(n, 6, 17) - 0.52) * 3.0)


def _pronotum(base, mark, seed):
    """A shield with a pale margin and two dark marks."""
    n = 512
    t, s = np.mgrid[0:n, 0:n] / n
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3))
    img = sk.mix(img, np.asarray(mark, float), (0.24 - t + 0.08 * (sk.cloud(n, 6, seed) - 0.5)) / 0.05)
    return sk.chitin((0, 0, 0), (190, 150, 104), (24, 14, 10), seed, img=img, cracks=24, worn=0.40)


def _grooved(base, light, dark, seed):
    n = 512
    s = np.mgrid[0:n, 0:n][1] / n
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3)) * (0.78 + 0.32 * np.abs(np.sin(s * math.pi * 7)) ** 0.5)[..., None]
    img = sk.chitin((0, 0, 0), light, dark, seed, img=img, cracks=20, crack=0.012, worn=0.38, stain=0.45)
    for k in range(5):                                                                           # old blows that did nothing
        a = 0.6 + 0.35 * k
        y, x = np.mgrid[0:n, 0:n] / n
        cx, cy = (0.18 + 0.17 * k) % 1, (0.30 + 0.23 * k) % 1
        u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
        img = sk.mix(img, np.asarray(light, float) * 1.15, np.minimum((0.10 - np.abs(u)) / 0.03, (0.006 - np.abs(v)) / 0.003))
    return img


DARK = lambda s: sk.chitin((40, 32, 29), (104, 90, 78), (12, 9, 9), s, cracks=26, worn=0.40)
SOFT = lambda s, c=(150, 128, 104): sk.chitin(c, tuple(min(255, x * 1.25) for x in c), tuple(x * 0.45 for x in c), s, cracks=0, pits=0.7, stain=0.6)

KINDS = {
    "termite": (termite, 1.6, lambda: {
        "pale": sk.chitin((190, 170, 132), (226, 212, 178), (112, 84, 56), 3, cracks=14), "gut": sk.chitin((178, 152, 118), (220, 202, 170), (84, 54, 42), 4, cracks=10, stain=0.95),
        "amber": sk.chitin((160, 88, 30), (212, 148, 76), (76, 34, 14), 5, cracks=18, worn=0.35), "dark": sk.chitin((46, 26, 18), (110, 74, 48), (16, 8, 6), 6), "soft": SOFT(7, (176, 146, 112))}),
    "cockroach": (cockroach, 2.4, lambda: {
        "shell": sk.chitin((70, 34, 20), (132, 84, 52), (22, 10, 8), 3, crack=0.013, cracks=18), "shield": _pronotum((78, 38, 22), (158, 116, 70), 4), "case": sk.membrane((98, 52, 26), (42, 20, 12), 5),
        "belly": sk.chitin((94, 60, 38), (150, 110, 74), (34, 17, 11), 6), "dark": sk.chitin((44, 22, 14), (104, 66, 42), (14, 7, 5), 7), "soft": SOFT(8, (142, 104, 72)), "eye": sk.facets((22, 16, 16), (104, 92, 84), 5)}),
    "mantis": (mantis, 2.3, lambda: {
        "shell": sk.chitin((104, 116, 54), (170, 172, 104), (54, 46, 24), 3, stain=0.7), "belly": sk.chitin((128, 122, 70), (186, 174, 112), (66, 48, 28), 4), "case": sk.membrane((98, 108, 52), (54, 48, 26), 5),
        "dark": sk.chitin((60, 44, 28), (126, 100, 64), (22, 15, 10), 6), "soft": SOFT(7, (156, 146, 96)), "eye": sk.facets((150, 150, 88), (214, 210, 150), 8)}),
    "butterfly": (butterfly, 1.7, lambda: {
        "fur": sk.chitin((74, 66, 62), (138, 128, 120), (30, 25, 25), 3, cracks=0), "hair": sk.chitin((112, 100, 92), (170, 160, 148), (54, 46, 44), 4, cracks=0), "belly": sk.chitin((86, 72, 62), (146, 130, 114), (36, 28, 25), 5),
        "dark": DARK(6), "soft": SOFT(7, (142, 124, 108)), "eye": sk.facets((26, 20, 26), (116, 108, 122), 9, across=34), "wing": _butterfly()}),
    "rhinoceros-bug": (rhinoceros, 3.7, lambda: {
        "shell": sk.chitin((58, 32, 22), (124, 84, 58), (16, 8, 7), 3, cracks=16, crack=0.012), "wingcase": _grooved((74, 36, 22), (140, 96, 66), (18, 9, 7), 4), "shield": sk.chitin((60, 31, 21), (130, 88, 60), (16, 8, 7), 5, cracks=30, crack=0.013),
        "horn": sk.chitin((44, 27, 20), (134, 100, 72), (12, 7, 6), 6, worn=0.55, cracks=12), "belly": sk.chitin((96, 58, 36), (150, 108, 74), (32, 17, 12), 7), "dark": DARK(8), "soft": SOFT(9, (120, 82, 58)), "eye": sk.facets((18, 14, 14), (108, 96, 86), 9)}),
}


def sculpt(kind):
    m = mk.Mesh()
    KINDS[kind][0](m)
    return m


def texture_path(kind, mat):
    return f"textures/datum/concept_{kind}_{mat}.png"


def preview(mesh, colours, size=(420, 560), metres=2.6, yaw=32.0, pitch=8.0, look=(0, 0, 0.95)):
    """A quick painter's view, to check a shape without the engine."""
    from PIL import Image, ImageDraw
    w, h = size
    cam = sk.rot(-pitch, 0, 0) @ sk.rot(0, 0, 180.0 - yaw)
    light = sk._unit(np.array((0.45, 0.65, 0.75)))
    faces = []
    for mat, tris in mesh.groups.items():
        p = np.array([t[0] for t in tris])
        n = np.array([mk.corner_normals(t[1]) for t in tris]).mean(1)
        c = (p - np.array(look)) @ cam.T
        depth = c[..., 1].mean(1)
        front = (np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])[:, 1]) < 0
        lit = 0.34 + 0.70 * np.maximum(0, n @ light) + 0.10 * np.maximum(0, n @ np.array((-0.8, 0.2, 0.3)))
        x, y = w / 2 + c[..., 0] * h / metres, h / 2 - c[..., 2] * h / metres
        for i in np.nonzero(front)[0]:
            faces.append((depth[i], [(x[i, k], y[i, k]) for k in range(3)], tuple(int(max(0, min(255, q * lit[i]))) for q in colours[mat])))
    faces.sort(key=lambda f: -f[0])
    img = Image.new("RGB", size, (58, 62, 64))
    d = ImageDraw.Draw(img)
    for _, pts, col in faces:
        d.polygon(pts, fill=col)
    return img


def main():
    from PIL import Image
    if len(sys.argv) < 3 or sys.argv[1] != "--preview":
        print(__doc__)
        return 2
    kinds = sys.argv[3:] or list(KINDS)
    views = (32.0, 118.0, 205.0)
    sheet = Image.new("RGB", (420 * len(views), 560 * len(kinds)))
    for r, kind in enumerate(kinds):
        m = sculpt(kind)
        colours = {k: v.reshape(-1, 3).mean(0) for k, v in KINDS[kind][2]().items()}
        missing = set(m.groups) - set(colours)
        if missing:
            raise SystemExit(f"{kind}: no texture for {sorted(missing)}")
        tall = KINDS[kind][1]
        top = max(p[2] for tris in m.groups.values() for t in tris for p in t[0])
        print(f"{kind}: {sum(len(t) for t in m.groups.values())} triangles, {top:.2f} m to its highest point")
        for c, yaw in enumerate(views):
            sheet.paste(preview(m, colours, metres=max(2.4, tall * 1.25), yaw=yaw, look=(0, 0, tall * 0.5)), (420 * c, 560 * r))
    sheet.save(sys.argv[2])
    return 0


if __name__ == "__main__":
    sys.exit(main())
