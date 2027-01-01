"""The risen insects of the game (specs/bestiary.md#how-they-look): each kind
sculpted on its own rig, in up to three looks that differ in colour and in
what they have lost.

The rigs and the animations belong to each kind's generator (gen_creature.py
for the ant, gen_winged.py for the wasp); this tool makes the body they wear.
It needs numpy and Pillow, so its results are kept: tools/bugs/<kind>.json
(every piece, its bone and the looks that have it) and the textures
textures/datum/bug_<kind>_<material>.png. tools/gen_valley.py, which has
neither, reads the first (gen_creature.worn).

Usage: python3 tools/gen_bugs.py [KIND ...]            writes them
       python3 tools/gen_bugs.py --check               builds them again and compares, to a hundredth
                                                       of a millimetre and two steps of colour in 255
       python3 tools/gen_bugs.py --preview SHEET.png [KIND ...]
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import meshkit as mk  # noqa: E402
import sculptkit as sk  # noqa: E402
from sculptkit import blob, bristles, foot, limb, rings, shell, spike, tube, wing  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEPT = os.path.join(ROOT, "tools", "bugs")
SIDES = (("L", -1.0), ("R", 1.0))
LEG = dict(sides=9, per=2, thorn=(4, 1))      # how finely a limb is cut
SMALL = dict(sides=7, per=2, thorn=(3, 1))


class Body:
    """A kind's pieces: body(bone) gives a mesh that follows that bone, in every
    look of the kind or only in those named."""

    def __init__(self):
        self.pieces = []

    def __call__(self, bone, looks=(0, 1, 2)):
        m = mk.Mesh()
        self.pieces.append((bone, tuple(looks), m))
        return m

    def mesh(self, look, skin=None):
        """One look as a single mesh, posed if given the bones' matrices."""
        out = mk.Mesh()
        for bone, looks, m in self.pieces:
            if look not in looks:
                continue
            s = np.eye(4) if skin is None else np.array(skin[bone]).reshape(4, 4)
            for mat, tris in m.groups.items():
                to = out.groups.setdefault(mat, [])
                for pts, n, uv in tris:
                    p = np.array(pts) @ s[:3, :3].T + s[:3, 3]
                    q = np.array(mk.corner_normals(n)) @ s[:3, :3].T
                    to.append((tuple(map(tuple, p)), tuple(map(tuple, q)), uv))
        return out


def beads(m, mat, points, r0, r1, n, sides=5):
    """The small round joints of an antenna, growing towards its tip, evenly
    along it so that each touches the next."""
    p = sk.spline(points, 12)
    along = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    at = np.interp(np.linspace(0, along[-1], n), along, np.arange(len(p)))
    d = along[-1] / (n - 1)
    for k, i in enumerate(at):
        r = r0 + (r1 - r0) * (k / (n - 1)) ** 1.6
        i0 = int(i)
        i1 = min(i0 + 1, len(p) - 1)
        q = p[i0] + (p[i1] - p[i0]) * (i - i0)
        t = sk._unit(p[min(i0 + 2, len(p) - 1)] - p[max(i0 - 2, 0)])
        tube(m, mat, [q - t * d * 0.52, q, q + t * d * 0.52], [r * 0.55, r, r * 0.6], sides, 1)


# ---------------------------------------------------------------- the ant

def ant(body):
    """A worker, upright: the heart-shaped head and its jaws are the largest
    thing about it, over a narrow, plated chest with a spined back."""
    m = body("Pelvis")
    tube(m, "soft", [(0, -0.01, 0.92), (0, 0.00, 1.02), (0, 0.02, 1.14)], [(0.075, 0.06), (0.105, 0.085), (0.085, 0.075)], 10, 2)
    shell(m, "shell", (0, -0.01, 1.02), (0.125, 0.105, 0.095), (-180, 180), (-35, 55), 0.010, rough=(0.006, 14, 3), rows=5, cols=14, fit=False)
    # The two knots of the waist, each with its blunt crest.
    for y, z, r in ((-0.085, 1.04, 0.060), (-0.150, 1.02, 0.050)):
        blob(m, "shell", (0, y, z), (r * 1.05, r * 0.70, r * 1.25), (18, 0, 0), rough=(0.006, 20, 5), rows=6, sides=9)
    for _, x in SIDES:
        blob(m, "shell", (0.112 * x, 0.005, 0.985), (0.060, 0.066, 0.076), rough=(0.006, 16, 8), rows=6, sides=10)

    # The gaster: five plates over grey-brown skin. The first look's has been broken open.
    line = [(0, -0.17, 1.00), (0, -0.33, 1.00), (0, -0.55, 0.90), (0, -0.74, 0.74), (0, -0.84, 0.60)]
    girth = [0.055, (0.235, 0.225), (0.275, 0.265), (0.185, 0.175), 0.040]
    for looks, broken, seed in (((0,), 0.52, 4), ((1, 2), 0.0, 6)):
        rings(body("Gaster", looks), "shell", line, girth, 5, lip=0.10, sides=16, rough=(0.007, 9, seed), broken=broken, seed=seed, per=3, core=8)
    m = body("Gaster", (0,))
    for k, (a, b) in enumerate((((-0.16, -0.36, 1.10), (-0.22, -0.60, 0.98)), ((-0.05, -0.42, 1.19), (-0.13, -0.66, 1.04)), ((-0.20, -0.42, 0.98), (-0.20, -0.62, 0.86)))):
        tube(m, "soft", [a, tuple((np.array(a) + b) / 2 + (0.02, 0, 0.03)), b], [0.010, 0.016, 0.008], 5, 2)       # what the plate covered
    m = body("Gaster")
    spike(m, "shell", (0, -0.82, 0.62), (0, -0.93, 0.50), 0.030, 6)
    bristles(m, "dark", (0, -0.52, 0.90), (0.27, 0.36, 0.27), 24, 0.050, 0.0035, seed=7, where=lambda d: d[2] > -0.5, lie=(0, -0.7, -0.1))

    m = body("Spine")
    trunk = [(0, 0.015, 1.07), (0, 0.02, 1.22), (0, 0.055, 1.38), (0, 0.09, 1.52), (0, 0.11, 1.61)]
    rings(m, "shell", trunk, [(0.075, 0.080), (0.100, 0.125), (0.128, 0.160), (0.135, 0.145), (0.080, 0.080)], 4, lip=0.14, sides=14,
          rough=(0.006, 11, 5), per=2, up=(0, 1, 0), core=8)
    # The great plate over its shoulders, and a second, split one under it, down the back.
    shell(m, "shell", (0, 0.030, 1.480), (0.172, 0.205, 0.175), (-155, 155), (-16, 84), 0.014, (-14, 0, 0), rough=(0.008, 10, 6), broken=0.055, seed=4, rows=8, cols=18, fit=False)
    shell(m, "shell", (0, 0.01, 1.35), (0.145, 0.190, 0.21), (112, 248), (-52, 48), 0.012, rough=(0.007, 10, 9), broken=0.075, seed=9, rows=8, cols=11, fit=False)
    for _, x in SIDES:
        spike(m, "shell", (0.075 * x, -0.105, 1.52), (0.135 * x, -0.285, 1.66), 0.030, 6, 2, bend=(0.01 * x, -0.01, -0.02))
        spike(m, "shell", (0.055 * x, -0.150, 1.36), (0.090 * x, -0.315, 1.42), 0.026, 6, 2, bend=(0, 0, -0.02))
        spike(m, "shell", (0.050 * x, -0.130, 1.22), (0.070 * x, -0.250, 1.23), 0.020, 5, 1)
        blob(m, "soft", (0.175 * x, 0.09, 1.475), (0.062, 0.052, 0.054), rough=(0.005, 22, 3), rows=5, sides=8)
        blob(m, "soft", (0.140 * x, 0.08, 1.26), (0.046, 0.042, 0.042), rows=5, sides=7)

    m = body("Neck")
    tube(m, "soft", [(0, 0.085, 1.55), (0, 0.125, 1.64), (0, 0.16, 1.73)], [0.068, 0.056, 0.062], 9, 2, rough=(0.004, 30, 2))

    # The head: broad behind with a notch between its lobes, narrower at the jaws.
    m = body("Head")
    at, tilt = np.array((0.0, 0.215, 1.815)), (-24.0, 0.0, 0.0)

    def heart(up, lon):
        back = np.cos(lon + math.pi)
        lobe = np.exp(-((np.abs(np.abs(lon - math.pi)) - 0.72) / 0.45) ** 2)
        return 1.0 + 0.20 * lobe - 0.10 * np.exp(-((lon - math.pi) / 0.34) ** 2) + 0.05 * np.maximum(0, -back) * (up < 0)
    blob(m, "head", at, (0.185, 0.215, 0.142), tilt, rough=(0.006, 11, 11), rows=12, sides=20, shape=heart)
    R = sk.rot(*tilt)

    def on(p):                                   # a point of the head, as first drawn 0.85 of this size
        return tuple(R @ (np.asarray(p, float) * 1.15) + at)
    # Between the jaws: a ridged face plate, the ridges its antennae stand by, a split along the crown.
    shell(m, "head", on((0, 0.105, -0.012)), (0.110, 0.115, 0.098), (-68, 68), (-30, 46), 0.010, tilt, rough=(0.004, 24, 3), broken=0.05, seed=3, rows=7, cols=12, fit=False)
    for _, x in SIDES:
        tube(m, "head", [on((0.030 * x, 0.165, 0.062)), on((0.050 * x, 0.090, 0.112)), on((0.072 * x, 0.000, 0.120))], [0.008, 0.014, 0.004], 5, 3)
        blob(m, "eye", on((0.141 * x, 0.058, 0.030)), (0.025, 0.044, 0.034), tilt, rows=7, sides=11, uv_m=0.07)
        blob(m, "head", on((0.136 * x, 0.050, 0.052)), (0.034, 0.064, 0.030), (tilt[0] - 8, 12 * x, 0), rows=5, sides=8)       # the ridge over it
        blob(m, "soft", on((0.080 * x, 0.155, -0.045)), (0.036, 0.034, 0.030), rows=5, sides=8)                          # where a jaw hangs
        blob(m, "soft", on((0.052 * x, 0.105, 0.100)), (0.022, 0.022, 0.016), rows=4, sides=7)
        tube(m, "dark", [on((0.030 * x, 0.170, -0.060)), on((0.038 * x, 0.225, -0.085)), on((0.024 * x, 0.245, -0.120))], [0.009, 0.007, 0.004], 5, 2)
    bristles(m, "dark", at, (0.180, 0.210, 0.140), 20, 0.034, 0.0028, seed=5, turn=tilt, where=lambda d: d[2] > 0.1, lie=(0, 0.2, 0.2))

    for s, x in SIDES:
        jaw = [(0.085 * x, 0.345, 1.705), (0.182 * x, 0.392, 1.662), (0.216 * x, 0.462, 1.602), (0.172 * x, 0.528, 1.548), (0.072 * x, 0.556, 1.520)]
        thick = [(0.034, 0.034), (0.052, 0.027), (0.046, 0.019), (0.032, 0.013), (0.004, 0.004)]
        whole = (0, 2) if s == "R" else (0, 1, 2)
        m = body(f"Mandible_{s}", whole)
        tube(m, "horn", jaw, thick, 10, 3, rough=(0.003, 30, 4))
        if s == "R":                          # the second look's is snapped off short
            m = body(f"Mandible_{s}", (1,))
            tube(m, "horn", jaw[:3] + [(0.204 * x, 0.488, 1.580)], thick[:3] + [(0.026, 0.006)], 10, 3, rough=(0.003, 30, 4))
            spike(m, "horn", (0.206 * x, 0.482, 1.584), (0.190 * x, 0.514, 1.556), 0.010, 5, 1)
        for k, t in enumerate((0.46, 0.58, 0.70, 0.81, 0.91)):
            m = body(f"Mandible_{s}", whole if t > 0.5 else (0, 1, 2))
            line = sk.spline(jaw, 10)
            c = line[int(t * (len(line) - 1))]
            w = np.interp(t, np.linspace(0, 1, 5), [q[0] for q in thick])
            d = sk._unit(line[int(t * (len(line) - 1)) + 1] - c)
            inward = sk._unit(np.cross(d, (0, 0, x)))
            spike(m, "horn", c + inward * w * 0.55, c + inward * (w + 0.034 - 0.012 * (k % 2)) + d * 0.010, 0.013, 5, 1)

        # Its antennae, bent like an elbow. The second look lost one below it.
        m = body(f"Antenna1_{s}")
        tube(m, "dark", [(0.055 * x, 0.345, 1.850), (0.140 * x, 0.395, 1.945), (0.200 * x, 0.420, 2.035)], [0.011, 0.013, 0.018], 7, 2)
        m = body(f"Antenna2_{s}", (0, 1, 2) if s == "R" else (0, 2))
        beads(m, "dark", [(0.200 * x, 0.420, 2.035), (0.232 * x, 0.520, 2.035), (0.262 * x, 0.620, 1.985), (0.275 * x, 0.690, 1.905)], 0.012, 0.021, 9)
        if s == "L":
            m = body(f"Antenna2_{s}", (1,))
            tube(m, "dark", [(0.200 * x, 0.420, 2.035), (0.212 * x, 0.452, 2.037)], [0.013, 0.006], 6, 2)

        m = body(f"UpperArm_{s}")
        limb(m, (0.20 * x, 0.10, 1.48), (0.30 * x, 0.12, 1.16), 0.046, 0.034, belly=1.10, **LEG)
        shell(m, "shell", (0.225 * x, 0.095, 1.445), (0.072, 0.076, 0.100), (90 * x - 100, 90 * x + 100), (-20, 82), 0.010, (0, -14 * x, 0), rough=(0.005, 16, 3), broken=0.08, seed=12 + int(x), rows=6, cols=10, fit=False)
        spike(m, "shell", (0.290 * x, 0.075, 1.33), (0.345 * x, 0.010, 1.375), 0.017, 5, 1)
        m = body(f"Forearm_{s}")
        limb(m, (0.30 * x, 0.12, 1.16), (0.30 * x, 0.37, 1.08), 0.044, 0.030, belly=1.20, spines=4, spine=0.055, down=(0.1 * x, -0.2, -1.0), **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.30 * x, 0.37, 1.08), (0.030, 0.034, 0.030), rows=5, sides=8)
        for a, b, c, r in (((0.312 * x, 0.375, 1.085), (0.322 * x, 0.480, 1.075), (0.300 * x, 0.560, 0.990), 0.024),
                           ((0.285 * x, 0.375, 1.075), (0.268 * x, 0.465, 1.050), (0.262 * x, 0.520, 0.970), 0.019),
                           ((0.300 * x, 0.370, 1.060), (0.298 * x, 0.410, 1.005), (0.292 * x, 0.460, 0.965), 0.015)):
            tube(m, "horn", [a, b, c], [r, r * 0.72, r * 0.10], 6, 3)

        # The small second pair. The third look has only one of them.
        both = (0, 1, 2) if s == "R" else (0, 1)
        m = body(f"ExtraArm_{s}")
        end = (0.33 * x, 0.16, 1.20)
        if s == "L":
            m = body(f"ExtraArm_{s}", (2,))
            blob(m, "soft", (0.18 * x, 0.085, 1.256), (0.030, 0.028, 0.028), rough=(0.006, 40, 3), rows=5, sides=8)
            m = body(f"ExtraArm_{s}", both)
        limb(m, (0.17 * x, 0.08, 1.26), end, 0.036, 0.027, **SMALL)
        m = body(f"ExtraFore_{s}", both)
        limb(m, end, (0.285 * x, 0.27, 1.28), 0.026, 0.017, **SMALL)
        for dx, dz in ((-0.020, 0.030), (0.012, 0.022)):
            spike(m, "horn", (0.285 * x, 0.265, 1.28), (0.255 * x + dx * x, 0.330, 1.285 + dz), 0.010, 4, 1)

        m = body(f"Thigh_{s}")
        limb(m, (0.13 * x, 0.0, 0.98), (0.16 * x, 0.10, 0.55), 0.058, 0.034, belly=1.22, spines=3, spine=0.045, down=(0, 1.0, 0.1), **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.16 * x, 0.10, 0.55), (0.16 * x, -0.04, 0.10), 0.043, 0.026, belly=1.00, spines=5, spine=0.055, down=(0, -1.0, 0.25), **LEG)
        shell(m, "shell", (0.16 * x, 0.105, 0.545), (0.054, 0.058, 0.070), (-88, 88), (-62, 70), 0.008, (10, 0, 0), rough=(0.004, 20, 6), broken=0.06, seed=20 + int(x), rows=5, cols=7, fit=False)     # the knee's cap
        spike(m, "horn", (0.16 * x, -0.055, 0.13), (0.16 * x, -0.135, 0.055), 0.013, 5, 1)
        m = body(f"Foot_{s}")
        foot(m, (0.16 * x, -0.04, 0.10), (0.172 * x, 0.19, 0.026), 0.034, "shell", "horn", sides=7, per=1)


# ---------------------------------------------------------------- the wasp

def wasp(body):
    """The crooked-winged mutant: a narrow face between huge eyes, a hump of a
    chest, a thread of a waist and a banded abdomen with its sting."""
    m = body("Pelvis")
    tube(m, "soft", [(0, 0.00, 0.95), (0, 0.01, 1.04), (0, 0.03, 1.16)], [(0.065, 0.055), (0.095, 0.080), (0.080, 0.080)], 10, 2)
    shell(m, "dark", (0, 0.0, 1.04), (0.112, 0.098, 0.090), (-180, 180), (-35, 55), 0.010, rough=(0.005, 14, 3), rows=5, cols=14, fit=False)
    tube(m, "dark", [(0, -0.07, 1.055), (0, -0.115, 1.06), (0, -0.16, 1.035), (0, -0.20, 0.99)], [0.030, 0.017, 0.018, 0.034], 8, 3)       # the waist
    for _, x in SIDES:
        blob(m, "dark", (0.102 * x, 0.005, 1.025), (0.052, 0.058, 0.070), rough=(0.005, 16, 8), rows=6, sides=10)

    m = body("Gaster")
    line = [(0, -0.185, 1.00), (0, -0.28, 0.955), (0, -0.40, 0.84), (0, -0.455, 0.66), (0, -0.44, 0.49), (0, -0.40, 0.385)]
    rings(m, ["band", "dark"], line, [0.040, (0.150, 0.145), (0.185, 0.178), (0.160, 0.155), (0.095, 0.092), 0.030], 7, lip=0.10, sides=15,
          rough=(0.006, 10, 4), per=2, core=8)
    tube(m, "horn", [(0, -0.405, 0.405), (0, -0.385, 0.32), (0, -0.335, 0.235)], [0.020, 0.012, 0.0015], 7, 3)                                     # the sting
    for _, x in SIDES:
        spike(m, "dark", (0.022 * x, -0.405, 0.400), (0.030 * x, -0.375, 0.345), 0.009, 5, 1)
    bristles(m, "dark", (0, -0.42, 0.70), (0.17, 0.16, 0.34), 20, 0.045, 0.003, seed=5, lie=(0, -0.2, -0.7))

    m = body("Spine")
    rings(m, ["dark", "band", "dark", "dark"], [(0, 0.02, 1.10), (0, 0.02, 1.25), (0, 0.045, 1.40), (0, 0.09, 1.53), (0, 0.13, 1.62)],
          [(0.070, 0.080), (0.098, 0.135), (0.122, 0.175), (0.126, 0.155), (0.066, 0.070)], 4, lip=0.13, sides=14, rough=(0.006, 11, 5), per=2, up=(0, 1, 0), core=8)
    shell(m, "band", (0, 0.075, 1.53), (0.155, 0.170, 0.120), (-140, 140), (-14, 80), 0.013, (-16, 0, 0), rough=(0.006, 12, 6), broken=0.05, seed=4, rows=7, cols=17, fit=False)    # the collar
    blob(m, "dark", (0, -0.055, 1.475), (0.140, 0.155, 0.135), (18, 0, 0), rough=(0.007, 11, 9), rows=8, sides=14)                                    # the hump the wings grow from
    shell(m, "band", (0, -0.075, 1.415), (0.125, 0.150, 0.115), (125, 235), (-30, 38), 0.011, rough=(0.006, 12, 2), broken=0.07, seed=6, rows=6, cols=10, fit=False)
    bristles(m, "hair", (0, -0.03, 1.50), (0.150, 0.175, 0.145), 52, 0.044, 0.0034, seed=9, where=lambda d: d[2] > 0.0, lie=(0, -0.3, 0.1))
    for _, x in SIDES:
        blob(m, "soft", (0.175 * x, 0.130, 1.495), (0.054, 0.046, 0.048), rows=5, sides=8)
        blob(m, "soft", (0.140 * x, 0.045, 1.24), (0.040, 0.040, 0.040), rows=5, sides=8)
        blob(m, "soft", (0.085 * x, -0.135, 1.515), (0.040, 0.044, 0.036), rough=(0.006, 30, 2), rows=6, sides=9)                                     # a wing's root

    m = body("Neck")
    tube(m, "soft", [(0, 0.11, 1.57), (0, 0.155, 1.655), (0, 0.19, 1.73)], [0.052, 0.040, 0.046], 9, 2)

    m = body("Head")
    c = np.array((0.0, 0.245, 1.755))
    blob(m, "dark", c, (0.118, 0.092, 0.118), (-8, 0, 0), rough=(0.004, 14, 3), rows=10, sides=18,
         shape=lambda up, lon: 1.0 + 0.16 * np.maximum(0, up) - 0.24 * np.maximum(0, -up))
    shell(m, "band", (0, 0.262, 1.735), (0.076, 0.094, 0.120), (-52, 52), (-58, 34), 0.009, rough=(0.003, 24, 3), broken=0.03, seed=2, rows=8, cols=10, fit=False)                  # its yellow face
    for _, x in SIDES:
        blob(m, "eye", (0.092 * x, 0.272, 1.778), (0.050, 0.074, 0.096), (0, 16 * x, 0), rows=11, sides=14, uv_m=0.10,
             shape=lambda up, lon, x=x: 1.0 - 0.16 * np.exp(-((up - 0.05) / 0.35) ** 2) * np.maximum(0, np.cos(lon + x * 0.9)))
        blob(m, "soft", (0.046 * x, 0.325, 1.660), (0.026, 0.026, 0.022), rows=4, sides=7)
        blob(m, "soft", (0.045 * x, 0.322, 1.822), (0.018, 0.016, 0.016), rows=4, sides=7)
        tube(m, "dark", [(0.018 * x, 0.335, 1.650), (0.022 * x, 0.350, 1.605), (0.012 * x, 0.345, 1.565)], [0.008, 0.006, 0.003], 5, 2)
    for k in (-1, 0, 1):
        blob(m, "eye", (0.022 * k, 0.262 + 0.012 * (k == 0), 1.873), (0.010, 0.010, 0.009), rows=4, sides=7)
    bristles(m, "hair", c, (0.118, 0.092, 0.118), 22, 0.030, 0.0026, seed=3, where=lambda d: d[2] > 0.25, lie=(0, 0, 0.4))

    for s, x in SIDES:
        m = body(f"Mandible_{s}")
        jaw = [(0.050 * x, 0.325, 1.665), (0.078 * x, 0.385, 1.632), (0.066 * x, 0.440, 1.612), (0.014 * x, 0.462, 1.605)]
        tube(m, "horn", jaw, [(0.022, 0.026), (0.027, 0.018), (0.020, 0.012), (0.004, 0.004)], 8, 3)
        for k, t in enumerate((0.0, 0.5)):
            q = np.array(jaw[2]) * (1 - t) + np.array(jaw[3]) * t
            spike(m, "horn", q, q + np.array((-0.022 * x, -0.012, 0.0)), 0.008, 4, 1)

        # Antennae: the third look has lost the left one.
        whole = (0, 1, 2) if s == "R" else (0, 1)
        m = body(f"Antenna1_{s}", whole)
        tube(m, "dark", [(0.045 * x, 0.325, 1.825), (0.085 * x, 0.375, 1.900), (0.120 * x, 0.405, 1.965)], [0.010, 0.011, 0.014], 6, 2)
        if s == "L":
            tube(body(f"Antenna1_{s}", (2,)), "dark", [(0.045 * x, 0.325, 1.825), (0.062 * x, 0.350, 1.860)], [0.010, 0.005], 6, 2)
        m = body(f"Antenna2_{s}", whole)
        beads(m, "dark", [(0.120 * x, 0.405, 1.965), (0.180 * x, 0.490, 1.965), (0.232 * x, 0.570, 1.890), (0.250 * x, 0.590, 1.800)], 0.012, 0.014, 9)

        m = body(f"UpperArm_{s}")
        limb(m, (0.18 * x, 0.14, 1.50), (0.27 * x, 0.18, 1.20), 0.042, 0.031, "dark", belly=1.05, **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.27 * x, 0.18, 1.20), (0.26 * x, 0.44, 1.30), 0.044, 0.030, "band", belly=1.20, spines=5, spine=0.060, down=(-0.5 * x, 0.1, -1.0), **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.26 * x, 0.44, 1.30), (0.028, 0.030, 0.028), rows=5, sides=8)
        tube(m, "horn", [(0.262 * x, 0.440, 1.305), (0.262 * x, 0.545, 1.275), (0.245 * x, 0.605, 1.170), (0.225 * x, 0.575, 1.055)], [0.026, 0.019, 0.012, 0.0015], 7, 3)
        spike(m, "horn", (0.250 * x, 0.460, 1.285), (0.225 * x, 0.520, 1.215), 0.012, 5, 2)

        # The small second pair, hanging. The third look has only one of them.
        both = (0, 1, 2) if s == "R" else (0, 1)
        if s == "L":
            blob(body(f"ExtraArm_{s}", (2,)), "soft", (0.155 * x, 0.045, 1.232), (0.026, 0.024, 0.026), rough=(0.006, 40, 3), rows=5, sides=8)
        limb(body(f"ExtraArm_{s}", both), (0.15 * x, 0.04, 1.24), (0.30 * x, 0.08, 1.08), 0.030, 0.021, "dark", **SMALL)
        m = body(f"ExtraFore_{s}", both)
        limb(m, (0.30 * x, 0.08, 1.08), (0.335 * x, 0.13, 0.84), 0.022, 0.014, "band", **SMALL)
        for dx in (-0.018, 0.014):
            spike(m, "horn", (0.335 * x, 0.13, 0.845), (0.335 * x + dx * x, 0.175, 0.765), 0.009, 4, 1)

        m = body(f"Thigh_{s}")
        limb(m, (0.12 * x, 0.0, 1.02), (0.18 * x, 0.14, 0.58), 0.045, 0.027, "dark", belly=1.24, spines=3, spine=0.040, down=(0, 1.0, 0.1), **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.18 * x, 0.14, 0.58), (0.16 * x, -0.06, 0.10), 0.037, 0.023, "band", spines=6, spine=0.050, down=(0, -1.0, 0.3), **LEG)
        spike(m, "horn", (0.16 * x, -0.070, 0.13), (0.16 * x, -0.150, 0.050), 0.011, 5, 1)
        m = body(f"Foot_{s}")
        foot(m, (0.16 * x, -0.06, 0.10), (0.172 * x, 0.20, 0.022), 0.027, "band", "horn", sides=7, per=1)

        # The wings: the forewing out to its crook, its torn outer half hanging
        # from there, and the hind wing drooping behind. The second look lost a hind wing.
        side = s.lower()
        m = body(f"bip01_{side}_upperarm")
        wing(m, "wing", [(0.08 * x, -0.14, 1.52), (0.21 * x, -0.13, 1.61), (0.35 * x, -0.20, 1.58), (0.47 * x, -0.32, 1.41)],
             [(0.09 * x, -0.17, 1.45), (0.17 * x, -0.25, 1.35), (0.29 * x, -0.33, 1.27), (0.42 * x, -0.37, 1.27)], 0.016, 3 + int(x), 0.13, 4, "dark", 0.0075, rows=10, cols=6)
        m = body(f"bip01_{side}_forearm")
        blob(m, "dark", (0.465 * x, -0.325, 1.395), (0.020, 0.022, 0.024), rows=5, sides=7)                                                                # the crook
        wing(m, "wing", [(0.47 * x, -0.32, 1.41), (0.56 * x, -0.27, 1.27), (0.55 * x, -0.32, 1.09), (0.57 * x, -0.30, 0.90)],
             [(0.42 * x, -0.37, 1.27), (0.41 * x, -0.40, 1.14), (0.43 * x, -0.41, 1.00), (0.50 * x, -0.35, 0.86)], 0.022, 7 + int(x), 0.30, 4, "dark", 0.006, rows=10, cols=6)
        m = body(f"bip01_{side}_hand", (0, 1, 2) if s == "R" else (0, 2))
        wing(m, "wing", [(0.07 * x, -0.17, 1.42), (0.21 * x, -0.27, 1.35), (0.33 * x, -0.40, 1.13), (0.29 * x, -0.45, 0.94)],
             [(0.07 * x, -0.20, 1.37), (0.10 * x, -0.31, 1.22), (0.16 * x, -0.40, 1.06), (0.24 * x, -0.45, 0.93)], 0.018, 11 + int(x), 0.24, 3, "dark", 0.006, rows=9, cols=6)
        if s == "L":
            m = body(f"bip01_{side}_hand", (1,))
            wing(m, "wing", [(0.07 * x, -0.17, 1.42), (0.13 * x, -0.22, 1.39), (0.17 * x, -0.25, 1.34)],
                 [(0.07 * x, -0.20, 1.37), (0.09 * x, -0.26, 1.29), (0.13 * x, -0.29, 1.27)], 0.014, 15, 0.20, 2, "dark", 0.006, rows=4, cols=5)


# ---------------------------------------------------------------- the ladybug

def ladybug(body):
    """All show: a dome of faded red over a soft back. The first look's right
    wing case hangs open, the second's are both shut, the third has lost one."""
    m = body("Pelvis")
    tube(m, "belly", [(0, 0.02, 0.70), (0, 0.03, 0.82), (0, 0.04, 0.96)], [(0.10, 0.09), (0.19, 0.16), (0.20, 0.17)], 14, 2)
    for _, x in SIDES:
        blob(m, "soft", (0.155 * x, -0.01, 0.865), (0.080, 0.080, 0.080), rough=(0.006, 18, 4), rows=6, sides=10)

    m = body("Spine")
    rings(m, "belly", [(0, 0.10, 1.42), (0, 0.10, 1.14), (0, 0.02, 0.86), (0, -0.06, 0.72)], [0.24, (0.33, 0.27), (0.27, 0.22), 0.10], 6, lip=0.09, sides=18,
          rough=(0.007, 10, 3), seed=3, up=(0, 1, 0), per=2, core=8)
    blob(m, "belly", (0, -0.16, 1.10), (0.36, 0.26, 0.46), rough=(0.020, 7, 4), rows=12, sides=18)
    shell(m, "shield", (0, 0.08, 1.52), (0.36, 0.30, 0.24), (-125, 125), (8, 86), 0.018, (-20, 0, 0), rough=(0.010, 9, 2), broken=0.06, seed=2, rows=8, cols=18, fit=False)
    blob(m, "dark", (0, 0.10, 1.50), (0.27, 0.23, 0.17), rough=(0.012, 9, 7), rows=9, sides=16)
    for _, x in SIDES:
        blob(m, "soft", (0.265 * x, 0.115, 1.365), (0.074, 0.066, 0.070), rough=(0.006, 20, 3), rows=5, sides=9)
        blob(m, "soft", (0.200 * x, 0.140, 1.105), (0.048, 0.046, 0.046), rows=5, sides=8)

    # The wing cases, half a dome each, hinged where they meet behind the shield.
    dome = dict(rough=(0.012, 6, 8), rows=13, cols=13, fit=True)
    m = body("Case_L")
    shell(m, "case", (0, -0.12, 1.12), (0.52, 0.50, 0.66), (182, 292), (-58, 74), 0.020, (10, 0, 0), broken=0.10, seed=5, **dome)
    m = body("Case_R", (0,))
    shell(m, "case", (0, -0.12, 1.12), (0.52, 0.50, 0.66), (178, 68), (-58, 74), 0.020, (10, 0, 0), pivot=(0.05, -0.10, 1.72), swing=(-26, 30, 26), broken=0.21, seed=8, **dome)
    m = body("Case_R", (1,))
    shell(m, "case", (0, -0.12, 1.12), (0.52, 0.50, 0.66), (178, 68), (-58, 74), 0.020, (10, 0, 0), broken=0.16, seed=11, **dome)
    m = body("Case_R", (2,))                     # the third's was torn off: a stub, and what it covered
    shell(m, "case", (0, -0.12, 1.12), (0.52, 0.50, 0.66), (178, 118), (48, 74), 0.020, (10, 0, 0), broken=0.30, seed=9, rows=5, cols=7, rough=(0.012, 6, 8), fit=False)
    m = body("Wing_R", (0, 2))
    wing(m, "wing", [(0.10, -0.30, 1.58), (0.34, -0.62, 1.40), (0.46, -0.74, 0.98), (0.40, -0.70, 0.52)],
         [(0.06, -0.34, 1.46), (0.12, -0.60, 1.14), (0.18, -0.66, 0.84), (0.34, -0.68, 0.50)], 0.05, 3, 0.36, 4, rows=11, cols=7)

    m = body("Neck")
    tube(m, "soft", [(0, 0.20, 1.53), (0, 0.28, 1.56), (0, 0.34, 1.58)], [0.125, 0.110, 0.100], 11, 2, rough=(0.005, 26, 2))
    head = body("Head")
    blob(head, "dark", (0, 0.37, 1.585), (0.145, 0.130, 0.120), rough=(0.008, 14, 6), rows=9, sides=16)
    for s, x in SIDES:
        blob(head, "pale", (0.072 * x, 0.455, 1.625), (0.030, 0.024, 0.030), rows=4, sides=8)                # the two pale marks of its face
        blob(head, "eye", (0.122 * x, 0.420, 1.605), (0.046, 0.058, 0.062), rows=8, sides=12)
        blob(head, "soft", (0.066 * x, 0.440, 1.672), (0.020, 0.018, 0.018), rows=4, sides=7)
        m2 = body(f"Mandible_{s}")
        tube(m2, "horn", [(0.055 * x, 0.460, 1.520), (0.078 * x, 0.535, 1.490), (0.020 * x, 0.580, 1.470)], [0.026, 0.020, 0.003], 7, 3)
        m2 = body(f"Antenna1_{s}")
        tube(m2, "dark", [(0.068 * x, 0.440, 1.675), (0.110 * x, 0.500, 1.735), (0.160 * x, 0.555, 1.762)], [0.012, 0.010, 0.010], 6, 2)
        m2 = body(f"Antenna2_{s}", (0, 1, 2) if s == "R" else (0, 1))
        tube(m2, "dark", [(0.160 * x, 0.555, 1.762), (0.200 * x, 0.610, 1.760), (0.228 * x, 0.658, 1.722)], [0.010, 0.010, 0.014], 6, 2)
        blob(m2, "dark", (0.232 * x, 0.668, 1.712), (0.018, 0.020, 0.032), rows=5, sides=8)

        m = body(f"UpperArm_{s}")
        limb(m, (0.27 * x, 0.12, 1.36), (0.41 * x, 0.20, 1.04), 0.066, 0.052, "dark", belly=1.05, **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.41 * x, 0.20, 1.04), (0.33 * x, 0.46, 0.98), 0.052, 0.036, "dark", belly=1.10, spines=3, spine=0.045, **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.33 * x, 0.455, 0.98), (0.034, 0.034, 0.032), rows=5, sides=8)
        for k in (-1, 0, 1):
            tube(m, "horn", [(0.33 * x + 0.020 * k, 0.460, 0.98), (0.325 * x + 0.038 * k, 0.545, 0.965), (0.31 * x + 0.044 * k, 0.600, 0.905)], [0.018, 0.012, 0.0015], 6, 3)
        m = body(f"ExtraArm_{s}")
        limb(m, (0.20 * x, 0.14, 1.10), (0.30 * x, 0.27, 0.92), 0.040, 0.030, "dark", **SMALL)
        m = body(f"ExtraFore_{s}", (0, 1, 2) if s == "L" else (0, 2))
        limb(m, (0.30 * x, 0.27, 0.92), (0.20 * x, 0.36, 0.83), 0.028, 0.014, "dark", **SMALL)

        m = body(f"Thigh_{s}")
        limb(m, (0.16 * x, -0.02, 0.86), (0.24 * x, 0.16, 0.50), 0.088, 0.066, "dark", belly=1.05, **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.24 * x, 0.16, 0.50), (0.22 * x, -0.03, 0.12), 0.066, 0.044, "dark", spines=2, spine=0.050, down=(0, -1.0, 0.2), **LEG)
        m = body(f"Foot_{s}")
        foot(m, (0.22 * x, -0.03, 0.11), (0.25 * x, 0.20, 0.03), 0.040, "dark", "horn", sides=7, per=1)


# ---------------------------------------------------------------- the bee

def bee(body):
    """Fur gone in patches, and the sting that will kill it. The second look is
    nearly bald, the third has lost a forewing."""
    m = body("Pelvis")
    blob(m, "dark", (0, -0.02, 1.07), (0.115, 0.100, 0.095), rough=(0.006, 14, 3), rows=7, sides=12)
    for _, x in SIDES:
        blob(m, "soft", (0.125 * x, 0.0, 1.02), (0.062, 0.062, 0.066), rough=(0.005, 20, 4), rows=5, sides=9)

    m = body("Gaster")
    blob(m, "dark", (0, -0.045, 1.125), (0.070, 0.070, 0.085), rows=6, sides=10)
    rings(m, ["band", "dark"], [(0, -0.03, 1.10), (0, -0.20, 1.00), (0, -0.36, 0.78), (0, -0.40, 0.53), (0, -0.33, 0.34)], [0.09, 0.235, 0.265, 0.19, 0.05], 7,
          lip=0.09, sides=17, broken=0.16, seed=6, up=(0, 1, 0), rough=(0.006, 12, 2), per=2, core=8)
    bristles(m, "hair", (0, -0.30, 0.86), (0.25, 0.25, 0.32), 60, 0.050, 0.0034, 9)
    blob(m, "soft", (0, -0.32, 0.335), (0.055, 0.060, 0.050), rough=(0.010, 30, 2), rows=6, sides=9)
    spike(m, "horn", (0, -0.325, 0.33), (0, -0.13, 0.05), 0.030, 8, 3, bend=(0, -0.045, -0.02))
    for k in range(4):                           # its barbs: it cannot be drawn out again
        t = 0.45 + 0.13 * k
        c = np.array((0, -0.325 + 0.195 * t, 0.33 - 0.28 * t)) + np.array((0, -0.045, -0.02)) * (1 - abs(2 * t - 1))
        for _, x in SIDES:
            spike(m, "horn", c, c + np.array((0.030 * x, -0.030, 0.035)), 0.007, 4, 1)

    m = body("Spine")
    blob(m, "fur", (0, 0.02, 1.43), (0.25, 0.235, 0.29), rough=(0.022, 10, 3), rows=12, sides=18)
    ragged = lambda d: sk.noise3(d * 2.2, 1.0, 5) > -0.38
    bristles(body("Spine", (0, 2)), "hair", (0, 0.02, 1.43), (0.25, 0.235, 0.29), 330, 0.085, 0.0058, 4, where=ragged)
    bristles(body("Spine", (1,)), "hair", (0, 0.02, 1.43), (0.25, 0.235, 0.29), 110, 0.060, 0.0058, 6, where=lambda d: sk.noise3(d * 2.2, 1.0, 9) > 0.18)
    m = body("Spine")
    for _, x in SIDES:
        blob(m, "soft", (0.225 * x, 0.115, 1.525), (0.058, 0.054, 0.056), rows=5, sides=8)
        blob(m, "soft", (0.180 * x, 0.145, 1.300), (0.042, 0.042, 0.042), rows=5, sides=8)

    m = body("Neck")
    tube(m, "soft", [(0, 0.12, 1.58), (0, 0.17, 1.64), (0, 0.21, 1.69)], [0.080, 0.066, 0.064], 9, 2)
    head = body("Head")
    blob(head, "fur", (0, 0.22, 1.70), (0.150, 0.115, 0.165), rough=(0.008, 14, 4), rows=10, sides=16)
    bristles(head, "hair", (0, 0.20, 1.72), (0.14, 0.11, 0.16), 60, 0.045, 0.0042, 7, where=lambda d: d[1] < 0.55)
    tube(head, "dark", [(0, 0.32, 1.575), (0, 0.35, 1.47), (0, 0.32, 1.39)], [0.022, 0.015, 0.006], 7, 3)
    for s, x in SIDES:
        blob(head, "eye", (0.125 * x, 0.245, 1.73), (0.050, 0.080, 0.125), (0, 12 * x, 0), rows=11, sides=14)
        tube(body(f"Mandible_{s}"), "horn", [(0.050 * x, 0.300, 1.590), (0.075 * x, 0.360, 1.545), (0.020 * x, 0.390, 1.530)], [0.026, 0.022, 0.004], 7, 3)
        tube(body(f"Antenna1_{s}"), "dark", [(0.045 * x, 0.320, 1.760), (0.075 * x, 0.385, 1.840), (0.105 * x, 0.445, 1.890)], [0.013, 0.011, 0.012], 6, 2)
        beads(body(f"Antenna2_{s}", (0, 1, 2) if s == "R" else (0, 2)), "dark", [(0.105 * x, 0.445, 1.890), (0.150 * x, 0.580, 1.860), (0.180 * x, 0.680, 1.750)], 0.012, 0.012, 8)

        m = body(f"UpperArm_{s}")
        limb(m, (0.23 * x, 0.12, 1.52), (0.42 * x, 0.20, 1.24), 0.058, 0.044, "dark", belly=1.05, **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.42 * x, 0.20, 1.24), (0.30 * x, 0.48, 1.34), 0.046, 0.032, "dark", belly=1.10, spines=3, spine=0.040, **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.30 * x, 0.475, 1.34), (0.030, 0.030, 0.028), rows=5, sides=8)
        for k in (-1, 1):
            tube(m, "horn", [(0.30 * x + 0.012 * k, 0.480, 1.34), (0.29 * x + 0.030 * k, 0.560, 1.335), (0.27 * x + 0.034 * k, 0.620, 1.275)], [0.018, 0.012, 0.0015], 6, 3)
        m = body(f"ExtraArm_{s}")
        limb(m, (0.18 * x, 0.15, 1.30), (0.31 * x, 0.30, 1.10), 0.038, 0.028, "dark", **SMALL)
        m = body(f"ExtraFore_{s}")
        limb(m, (0.31 * x, 0.30, 1.10), (0.19 * x, 0.42, 1.06), 0.028, 0.014, "dark", **SMALL)

        m = body(f"Thigh_{s}")
        limb(m, (0.13 * x, 0.00, 1.02), (0.21 * x, 0.18, 0.60), 0.080, 0.058, "dark", belly=1.05, **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.21 * x, 0.18, 0.60), (0.17 * x, -0.05, 0.13), 0.062, 0.050, "dark", belly=1.20, spines=4, spine=0.045, down=(0, -1.0, 0.2), **LEG)
        blob(m, "pollen", (0.235 * x, 0.035, 0.36), (0.040, 0.062, 0.085), (18, 0, 0), rough=(0.012, 24, 5), rows=6, sides=9)      # the load it never brought home
        m = body(f"Foot_{s}")
        foot(m, (0.17 * x, -0.05, 0.12), (0.20 * x, 0.19, 0.03), 0.038, "dark", "horn", sides=7, per=1)

        side = s.lower()
        m = body(f"bip01_{side}_upperarm", (0, 1, 2) if s == "R" else (0, 1))
        wing(m, "wing", [(0.10 * x, -0.14, 1.62), (0.36 * x, -0.34, 1.80), (0.62 * x, -0.50, 1.62), (0.66 * x, -0.60, 1.18)],
             [(0.09 * x, -0.18, 1.52), (0.24 * x, -0.42, 1.44), (0.40 * x, -0.56, 1.24), (0.60 * x, -0.62, 1.10)], 0.040, 4 + (x > 0), 0.30, 4, rows=11, cols=7)
        if s == "L":                             # the third's is a stump
            m = body(f"bip01_{side}_upperarm", (2,))
            wing(m, "wing", [(0.10 * x, -0.14, 1.62), (0.19 * x, -0.20, 1.69), (0.25 * x, -0.27, 1.70)], [(0.09 * x, -0.18, 1.52), (0.14 * x, -0.26, 1.50), (0.21 * x, -0.33, 1.53)], 0.03, 15, 0.20, 2, rows=4, cols=5)
        m = body(f"bip01_{side}_hand")
        wing(m, "wing", [(0.09 * x, -0.20, 1.46), (0.30 * x, -0.48, 1.26), (0.36 * x, -0.62, 0.86)],
             [(0.07 * x, -0.21, 1.38), (0.14 * x, -0.48, 1.06), (0.30 * x, -0.62, 0.82)], 0.040, 7 + (x > 0), 0.34, 3, rows=9, cols=6)


# ---------------------------------------------------------------- the fly

def fly(body):
    """Swollen and leaking, washing its hands."""
    m = body("Pelvis")
    blob(m, "dark", (0, -0.01, 0.97), (0.150, 0.110, 0.095), rough=(0.006, 14, 3), rows=7, sides=12)
    for _, x in SIDES:
        blob(m, "soft", (0.130 * x, -0.01, 0.94), (0.056, 0.056, 0.058), rows=5, sides=9)

    m = body("Gaster")
    rings(m, "belly", [(0, 0.00, 1.12), (0, -0.10, 0.98), (0, -0.26, 0.76), (0, -0.34, 0.50), (0, -0.30, 0.32)], [0.13, (0.31, 0.30), (0.40, 0.40), (0.31, 0.31), 0.08], 6,
          lip=0.05, broken=0.26, seed=3, sides=20, up=(0, 1, 0), rough=(0.018, 6, 8), per=3, core=8)
    bristles(m, "dark", (0, -0.24, 0.74), (0.37, 0.37, 0.40), 80, 0.10, 0.0048, 12)
    for x, y, z, h in ((0.17, 0.09, 0.80, 0.24), (-0.13, 0.115, 0.72, 0.30), (0.03, 0.065, 0.56, 0.20)):
        tube(m, "ooze", [(x, y, z), (x * 1.02, y + 0.02, z - h * 0.55), (x, y + 0.01, z - h)], [0.013, 0.006, 0.010], 6, 3)
        blob(m, "ooze", (x, y + 0.01, z - h), (0.012, 0.012, 0.018), rows=5, sides=7)

    m = body("Spine")
    blob(m, "thorax", (0, 0.02, 1.34), (0.27, 0.27, 0.28), rough=(0.014, 9, 3), rows=12, sides=20)
    bristles(m, "dark", (0, 0.02, 1.34), (0.27, 0.27, 0.28), 80, 0.13, 0.0052, 11, lie=(0, -0.5, 0.1), where=lambda d: d[1] < 0.5)
    for _, x in SIDES:
        blob(m, "soft", (0.235 * x, 0.175, 1.365), (0.050, 0.048, 0.050), rows=5, sides=8)
        blob(m, "soft", (0.200 * x, 0.180, 1.185), (0.038, 0.038, 0.038), rows=5, sides=8)
        tube(m, "pale", [(0.16 * x, -0.18, 1.34), (0.24 * x, -0.27, 1.32)], [0.009, 0.007], 6, 2)
        blob(m, "pale", (0.25 * x, -0.28, 1.32), (0.024,) * 3, rows=5, sides=8)

    m = body("Neck")
    tube(m, "soft", [(0, 0.17, 1.47), (0, 0.21, 1.53), (0, 0.24, 1.58)], [0.075, 0.056, 0.060], 9, 2)
    head = body("Head")
    blob(head, "dark", (0, 0.25, 1.62), (0.13, 0.10, 0.15), rough=(0.006, 14, 4), rows=9, sides=14)
    tube(head, "dark", [(0, 0.32, 1.53), (0, 0.42, 1.44), (0, 0.44, 1.33)], [0.040, 0.030, 0.032], 9, 3)
    blob(head, "soft", (0, 0.445, 1.315), (0.060, 0.050, 0.024), rows=6, sides=10)
    for s, x in SIDES:
        blob(head, "eye", (0.125 * x, 0.265, 1.665), (0.115, 0.125, 0.150), (0, 14 * x, 0), rough=(0.004, 8, 3), rows=13, sides=18)
        tube(body(f"Antenna1_{s}"), "dark", [(0.030 * x, 0.350, 1.620), (0.045 * x, 0.400, 1.590), (0.050 * x, 0.420, 1.530)], [0.015, 0.015, 0.007], 6, 3)

        m = body(f"UpperArm_{s}")
        limb(m, (0.24 * x, 0.18, 1.36), (0.38 * x, 0.36, 1.12), 0.048, 0.036, "dark", spines=2, spine=0.040, **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.38 * x, 0.36, 1.12), (0.07 * x, 0.58, 1.22), 0.036, 0.024, "dark", spines=4, spine=0.045, **LEG)
        m = body(f"Claw_{s}")
        foot(m, (0.07 * x, 0.58, 1.22), (-0.05 * x, 0.66, 1.33 + 0.03 * x), 0.022, "dark", "horn", sides=7, per=1)
        m = body(f"ExtraArm_{s}")
        limb(m, (0.20 * x, 0.18, 1.18), (0.34 * x, 0.32, 0.94), 0.034, 0.026, "dark", **SMALL)
        m = body(f"ExtraFore_{s}")
        limb(m, (0.34 * x, 0.32, 0.94), (0.22 * x, 0.42, 0.80), 0.024, 0.012, "dark", **SMALL)

        m = body(f"Thigh_{s}")
        limb(m, (0.13 * x, -0.02, 0.94), (0.26 * x, 0.18, 0.56), 0.060, 0.044, "dark", belly=1.10, **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.26 * x, 0.18, 0.56), (0.21 * x, -0.04, 0.11), 0.044, 0.030, "dark", spines=5, spine=0.055, down=(0, -1.0, 0.2), **LEG)
        m = body(f"Foot_{s}")
        foot(m, (0.21 * x, -0.04, 0.11), (0.24 * x, 0.18, 0.025), 0.028, "dark", "horn", sides=7, per=1)

        m = body(f"bip01_{s.lower()}_upperarm")
        wing(m, "wing", [(0.14 * x, -0.10, 1.52), (0.44 * x, -0.34, 1.62), (0.66 * x, -0.52, 1.34), (0.60 * x, -0.62, 0.84)],
             [(0.12 * x, -0.15, 1.42), (0.24 * x, -0.46, 1.24), (0.34 * x, -0.62, 1.00), (0.50 * x, -0.64, 0.78)], 0.045, 4 + (x > 0), 0.30, rows=13, cols=8)


# ---------------------------------------------------------------- the cricket

def cricket(body):
    """All leg: knees above its back, already bent to go. Its bones carry the
    engine's names for a trunk and arms (tools/gen_cricket.py)."""
    m = body("bip01_spine1")
    shell(m, "shield", (0, 0.24, 1.12), (0.215, 0.20, 0.215), (-180, 180), (-34, 88), 0.018, (42, 0, 0), rough=(0.010, 9, 5), broken=0.045, seed=7, rows=10, cols=20, fit=False)
    blob(m, "shell", (0, 0.24, 1.10), (0.185, 0.18, 0.185), rows=9, sides=14)
    rings(m, "belly", [(0, 0.20, 1.04), (0, 0.06, 0.92), (0, -0.12, 0.79)], [0.15, (0.195, 0.185), (0.200, 0.190)], 3, lip=0.08, sides=18, seed=8, rough=(0.006, 12, 4), per=3, core=8)
    m = body("bip01_spine2")
    rings(m, "belly", [(0, -0.08, 0.815), (0, -0.30, 0.66), (0, -0.62, 0.52), (0, -0.78, 0.48)], [(0.196, 0.186), (0.20, 0.19), 0.13, 0.05], 7, lip=0.08, sides=18, seed=9, rough=(0.006, 12, 4), per=3, core=8)
    for _, x in SIDES:
        tube(m, "shell", [(0.04 * x, -0.76, 0.49), (0.12 * x, -0.94, 0.56), (0.20 * x, -1.08, 0.74)], [0.018, 0.012, 0.003], 6, 4)
    m = body("bip01_spine1")
    for _, x in SIDES:                           # the wing cases it scrapes its chirp from
        wing(m, "case", [(0.02 * x, 0.10, 1.28), (0.20 * x, -0.08, 1.14), (0.24 * x, -0.32, 0.92), (0.16 * x, -0.60, 0.70)],
             [(0.00, 0.08, 1.25), (0.01 * x, -0.16, 1.14), (0.02 * x, -0.40, 0.94), (0.05 * x, -0.62, 0.72)], 0.020, 14 + (x > 0), 0.20, veins=6, vr=0.006, rows=12, cols=7, freq=8)

    m = body("bip01_neck")
    tube(m, "soft", [(0, 0.28, 1.18), (0, 0.36, 1.24), (0, 0.42, 1.29)], [0.120, 0.105, 0.110], 10, 2)
    m = body("bip01_head")
    blob(m, "shell", (0, 0.44, 1.30), (0.150, 0.135, 0.180), (-8, 0, 0), rough=(0.006, 12, 6), rows=11, sides=16)
    blob(m, "shell", (0, 0.545, 1.195), (0.080, 0.034, 0.062), rows=6, sides=10)
    for _, x in SIDES:
        blob(m, "eye", (0.130 * x, 0.475, 1.37), (0.046, 0.060, 0.070), rows=9, sides=12)
        tube(m, "horn", [(0.070 * x, 0.530, 1.150), (0.085 * x, 0.590, 1.090), (0.015 * x, 0.610, 1.070)], [0.030, 0.024, 0.005], 7, 3)
        tube(m, "shell", [(0.090 * x, 0.530, 1.160), (0.140 * x, 0.620, 1.080), (0.120 * x, 0.660, 0.980)], [0.014, 0.011, 0.007], 6, 3)
        blob(m, "soft", (0.055 * x, 0.555, 1.395), (0.022, 0.020, 0.022), rows=4, sides=7)
    for s, x in SIDES:
        side = f"bip01_{s.lower()}_"
        line = [(0.055 * x, 0.565, 1.40), (0.20 * x, 0.72, 1.74), (0.44 * x, 0.60, 2.00), (0.70 * x, 0.20, 2.04), (0.88 * x, -0.30, 1.82), (0.94 * x, -0.72, 1.46)]
        tube(body(side + "pinky1"), "shell", line[:3], [0.012, 0.010, 0.0085], 6, 5)
        tube(body(side + "pinky2", (0, 1, 2)), "shell", line[2:], [0.0085, 0.007, 0.0055, 0.004], 6, 5)

        # The leaping legs.
        m = body(side + "upperarm")
        limb(m, (0.12 * x, -0.16, 0.66), (0.34 * x, -0.52, 1.36), 0.125, 0.050, belly=1.25, rough=(0.006, 12, 3), sides=12, per=3, thorn=(4, 1))
        m = body(side + "forearm")
        limb(m, (0.34 * x, -0.52, 1.36), (0.30 * x, -0.30, 0.16), 0.046, 0.034, spines=8, spine=0.085, down=(0, -1, 0), sides=9, per=3, thorn=(4, 1))
        m = body(side + "hand")
        foot(m, (0.30 * x, -0.30, 0.15), (0.34 * x, -0.02, 0.03), 0.032, "shell", "horn", sides=7, per=1)
        # The forelegs, held out, and the middle pair that carries it.
        m = body(side + "pointer1")
        limb(m, (0.16 * x, 0.26, 1.10), (0.32 * x, 0.40, 0.80), 0.046, 0.036, spines=2, spine=0.03, **SMALL)
        m = body(side + "pointer2")
        limb(m, (0.32 * x, 0.40, 0.80), (0.24 * x, 0.66, 0.62), 0.034, 0.024, spines=3, spine=0.04, **SMALL)
        for k in (-1, 1):
            spike(m, "horn", (0.24 * x, 0.65, 0.62), (0.23 * x + 0.03 * k, 0.76, 0.52), 0.013, 5, 2, bend=(0, 0.02, 0.01))
        m = body(side + "middle1")
        limb(m, (0.14 * x, 0.12, 0.90), (0.36 * x, 0.22, 0.62), 0.040, 0.030, **SMALL)
        m = body(side + "middle2")
        limb(m, (0.36 * x, 0.22, 0.62), (0.32 * x, 0.36, 0.08), 0.028, 0.020, spines=3, spine=0.035, **SMALL)
        m = body(side + "middle3")
        foot(m, (0.32 * x, 0.36, 0.08), (0.36 * x, 0.52, 0.02), 0.022, "shell", "horn", sides=7, per=1)


# ---------------------------------------------------------------- the termite

def termite(body):
    """Blind: a smooth capsule of a head with no eyes, bent over two long arms
    whose hands feel the ground. The second look has snapped a jaw, the third
    is shrunken, its belly split and a feeler gone."""
    m = body("Pelvis")
    rings(m, "pale", [(0, 0.10, 0.96), (0, 0.00, 0.88), (0, -0.10, 0.80)], [(0.13, 0.12), (0.155, 0.14), (0.12, 0.12)], 2, lip=0.10, sides=14, seed=2, per=2, core=8)
    for _, x in SIDES:
        blob(m, "soft", (0.125 * x, -0.09, 0.755), (0.070, 0.074, 0.076), rough=(0.006, 18, 4), rows=6, sides=9)

    # The gut: skin so thin that what it holds shows dark, with small plates that no longer meet.
    line = [(0, 0.06, 0.92), (0, -0.14, 0.88), (0, -0.46, 0.80), (0, -0.74, 0.58), (0, -0.86, 0.40)]
    for looks, girth, split in (((0, 1), [0.13, (0.28, 0.26), (0.36, 0.34), (0.26, 0.26), 0.07], 0.0), ((2,), [0.12, (0.22, 0.20), (0.27, 0.25), (0.20, 0.20), 0.06], 0.44)):
        m = body("Gaster", looks)
        rings(m, "gut", line, girth, 8, lip=0.05, seed=5, rough=(0.022, 5, 6), sides=20, per=3, core=8, broken=split)
        if split:                                 # what dried inside it
            for k, (a, b, c) in enumerate((((-0.10, -0.24, 1.02), (0.02, -0.40, 1.02), (0.10, -0.58, 0.90)), ((0.12, -0.26, 1.00), (0.03, -0.44, 1.00), (-0.08, -0.62, 0.86)))):
                tube(m, "soft", [a, b, c], [0.014, 0.022, 0.010], 6, 3, rough=(0.006, 30, k))
        k = girth[2][0] / 0.36
        for j, (y, z, w, tilt) in enumerate(((-0.17, 0.885, 0.262, -6), (-0.33, 0.850, 0.325, -14), (-0.50, 0.770, 0.345, -28), (-0.66, 0.660, 0.300, -42))):
            shell(m, "pale", (0, y, z), (w * k, 0.13, w * 0.97 * k), (-68, 68), (22, 82), 0.007, (tilt, 0, 0), rough=(0.006, 14, 30 + j), broken=0.08, seed=30 + j, rows=4, cols=10, fit=False)
        bristles(m, "hair", (0, -0.44, 0.80), (0.33 * k, 0.42, 0.33 * k), 26, 0.050, 0.0032, seed=7, where=lambda d: d[2] > -0.4, lie=(0, -0.6, -0.1))

    m = body("Spine")
    rings(m, "pale", [(0, 0.38, 1.245), (0, 0.24, 1.145), (0, 0.08, 0.955)], [(0.150, 0.135), (0.215, 0.180), (0.150, 0.130)], 3, lip=0.10, seed=2, rough=(0.010, 9, 4), sides=16, per=3, core=8)
    # Two thin plates over its shoulders, edged brown, where wings once were in its kind.
    for y, z, w, tilt, s in ((0.285, 1.185, 0.225, 40, 3), (0.155, 1.075, 0.205, 50, 6)):
        shell(m, "pale", (0, y, z), (w, 0.155, 0.125), (90, 270), (-10, 80), 0.010, (tilt, 0, 0), rough=(0.006, 12, s), broken=0.05, seed=s, rows=6, cols=14, fit=False)
    for _, x in SIDES:
        blob(m, "soft", (0.170 * x, 0.285, 1.145), (0.068, 0.062, 0.066), rough=(0.006, 20, 3), rows=6, sides=9)
        blob(m, "soft", (0.145 * x, 0.215, 0.995), (0.044, 0.042, 0.042), rows=5, sides=8)
    bristles(m, "hair", (0, 0.22, 1.12), (0.21, 0.22, 0.19), 16, 0.045, 0.003, seed=11, where=lambda d: d[2] > 0.2, lie=(0, -0.4, 0.2))

    m = body("Neck")
    tube(m, "soft", [(0, 0.34, 1.215), (0, 0.41, 1.250), (0, 0.48, 1.270)], [0.115, 0.105, 0.105], 12, 2, rough=(0.005, 26, 2))

    # The head: a long amber capsule, and where eyes would be, nothing.
    m = body("Head")
    tilt = (-14, 0, 0)
    blob(m, "amber", (0, 0.62, 1.27), (0.190, 0.280, 0.172), tilt, rough=(0.005, 9, 3), rows=16, sides=24, shape=lambda z, a: 1.0 + 0.07 * np.cos(a) ** 2 - 0.05 * np.maximum(0, z))
    blob(m, "dark", (0, 0.842, 1.205), (0.128, 0.062, 0.066), tilt, rough=(0.005, 20, 4), rows=7, sides=14)     # the hard front it knocks with
    shell(m, "dark", (0, 0.86, 1.205), (0.075, 0.080, 0.045), (-70, 70), (8, 70), 0.008, (-26, 0, 0), rows=4, cols=8, fit=False)
    tube(m, "seam", [(0, 0.40, 1.415), (0, 0.55, 1.446), (0, 0.68, 1.420), (0, 0.78, 1.360)], [0.004, 0.007, 0.007, 0.004], 5, 4)     # the pale Y of its crown
    for _, x in SIDES:
        tube(m, "seam", [(0, 0.68, 1.420), (0.06 * x, 0.77, 1.352), (0.11 * x, 0.82, 1.290)], [0.006, 0.006, 0.003], 5, 3)
        blob(m, "soft", (0.132 * x, 0.795, 1.275), (0.026, 0.024, 0.026), rows=5, sides=8)
        blob(m, "soft", (0.098 * x, 0.845, 1.185), (0.042, 0.036, 0.036), rows=5, sides=9)
        tube(m, "pale", [(0.050 * x, 0.870, 1.150), (0.066 * x, 0.940, 1.110), (0.046 * x, 0.965, 1.065)], [0.011, 0.009, 0.005], 6, 3)
        spike(m, "dark", (0.028 * x, 0.880, 1.145), (0.024 * x, 0.950, 1.085), 0.012, 5, 1)
    bristles(m, "hair", (0, 0.62, 1.27), (0.188, 0.276, 0.170), 14, 0.040, 0.0028, seed=5, turn=tilt, where=lambda d: d[2] > -0.1, lie=(0, 0.3, 0.2))

    for s, x in SIDES:
        jaw = [(0.105 * x, 0.83, 1.190), (0.168 * x, 0.97, 1.155), (0.138 * x, 1.12, 1.120), (0.010 * x, 1.215, 1.105)]
        thick = [(0.050, 0.036), (0.042, 0.030), (0.028, 0.022), (0.003, 0.003)]
        whole = (0, 2) if s == "R" else (0, 1, 2)
        m = body(f"Mandible_{s}", whole)
        tube(m, "dark", jaw, thick, 10, 5, rough=(0.003, 30, 4))
        if s == "R":                              # the second look broke it on something harder than wood
            m = body(f"Mandible_{s}", (1,))
            tube(m, "dark", jaw[:2] + [(0.160 * x, 1.050, 1.136)], thick[:2] + [(0.030, 0.012)], 10, 4, rough=(0.004, 30, 4))
            spike(m, "dark", (0.166 * x, 1.040, 1.138), (0.140 * x, 1.085, 1.126), 0.010, 5, 1)
        m = body(f"Mandible_{s}")
        for (cx, cy, cz), r in (((0.150 * x, 0.955, 1.158), 0.022), ((0.158 * x, 1.010, 1.146), 0.017)):
            spike(m, "dark", (cx, cy, cz), (cx - 0.078 * x, cy + 0.022, cz - 0.002), r, 6, 1)
        elbow = (0.42 * x, 1.10, 1.18)
        m = body(f"Antenna1_{s}")
        beads(m, "amber", [(0.135 * x, 0.80, 1.28), (0.30 * x, 0.94, 1.32), elbow], 0.014, 0.018, 9, 6)
        m = body(f"Antenna2_{s}", (0, 1, 2) if s == "L" else (0, 1))
        beads(m, "amber", [elbow, (0.468 * x, 1.19, 1.02), (0.462 * x, 1.23, 0.88)], 0.018, 0.015, 8, 6)

        # The long arms, a hand flat on the ground at the end of each.
        m = body(f"UpperArm_{s}")
        limb(m, (0.19 * x, 0.30, 1.14), (0.37 * x, 0.44, 0.76), 0.062, 0.046, "pale", belly=1.08, spines=1, spine=0.04, **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.37 * x, 0.44, 0.76), (0.34 * x, 0.66, 0.10), 0.048, 0.029, "pale", belly=1.14, spines=4, spine=0.050, down=(0, -1, -0.2), **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.34 * x, 0.66, 0.095), (0.032, 0.034, 0.034), rows=5, sides=9)
        for k in (-1, 0, 1):
            tube(m, "pale", [(0.34 * x + 0.012 * k, 0.670, 0.090), (0.34 * x + 0.055 * k, 0.755, 0.050), (0.34 * x + 0.105 * k, 0.870 - 0.030 * abs(k), 0.014)], [0.023, 0.016, 0.009], 7, 3)
            spike(m, "dark", (0.34 * x + 0.103 * k, 0.860 - 0.030 * abs(k), 0.015), (0.34 * x + 0.120 * k, 0.905 - 0.034 * abs(k), 0.008), 0.009, 5, 1)

        m = body(f"ExtraArm_{s}")
        limb(m, (0.15 * x, 0.23, 0.99), (0.27 * x, 0.36, 0.80), 0.040, 0.029, "pale", **SMALL)
        m = body(f"ExtraFore_{s}", (0, 1, 2) if s == "L" else (0, 1))
        limb(m, (0.27 * x, 0.36, 0.80), (0.18 * x, 0.48, 0.74), 0.028, 0.013, "pale", **SMALL)

        m = body(f"Thigh_{s}")
        limb(m, (0.14 * x, -0.10, 0.74), (0.30 * x, 0.20, 0.58), 0.076, 0.055, "pale", belly=1.12, **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.30 * x, 0.20, 0.58), (0.27 * x, -0.02, 0.12), 0.054, 0.036, "pale", spines=3, spine=0.045, down=(0, -1, 0.2), **LEG)
        m = body(f"Foot_{s}")
        foot(m, (0.27 * x, -0.02, 0.11), (0.30 * x, 0.20, 0.026), 0.034, "pale", "dark", sides=7, per=1)


# ---------------------------------------------------------------- the cockroach

def cockroach(body):
    """A doorway of a creature under a shell that never stopped growing: a hood
    over its head, plates as wide as a door, wings too short to have ever
    lifted it. One side has been in the sun too long."""
    m = body("Pelvis")
    rings(m, "belly", [(0, 0.08, 1.12), (0, -0.04, 0.92), (0, -0.18, 0.74), (0, -0.30, 0.56)], [(0.43, 0.33), (0.38, 0.29), (0.27, 0.21), 0.09], 4, lip=0.08, seed=4, sides=18, up=(0, 1, 0), rough=(0.014, 7, 5), per=2, core=8)
    plate = dict(rough=(0.020, 5, 20), fit=True, rows=7, cols=18)
    for k, (z, y, w, d, h, t) in enumerate(((0.96, -0.30, 0.56, 0.34, 0.32, -5), (0.74, -0.32, 0.42, 0.26, 0.28, -12))):
        shell(m, "plate", (0, y, z), (w, d, h), (86, 274), (-46, 40), 0.032, (t, 0, 0), broken=0.07 + 0.03 * k, seed=34 + k, **plate)
    for _, x in SIDES:
        blob(m, "soft", (0.27 * x, -0.09, 1.00), (0.130, 0.130, 0.130), rough=(0.010, 14, 4), rows=7, sides=11)
        tube(m, "dark", [(0.11 * x, -0.42, 0.63), (0.20 * x, -0.62, 0.52), (0.31 * x, -0.80, 0.46)], [0.038, 0.028, 0.004], 8, 3, rough=(0.004, 30, 3))      # its feelers behind

    m = body("Spine")
    rings(m, "belly", [(0, 0.30, 1.82), (0, 0.26, 1.46), (0, 0.10, 1.08)], [(0.40, 0.30), (0.50, 0.36), (0.42, 0.32)], 4, lip=0.08, seed=8, sides=18, up=(0, 1, 0), rough=(0.014, 7, 5), per=2, core=8)
    for k, (z, y, w, d, h, t) in enumerate(((1.98, -0.02, 0.66, 0.46, 0.34, 30), (1.72, -0.12, 0.70, 0.46, 0.34, 20), (1.46, -0.20, 0.70, 0.44, 0.34, 11), (1.20, -0.26, 0.66, 0.40, 0.33, 3))):
        shell(m, "plate", (0, y, z), (w, d, h), (86, 274), (-46, 40 if k else 84), 0.034, (t, 0, 0), broken=0.05 + 0.03 * (k % 2), seed=30 + k, **plate)
    for s, x in SIDES:
        wing(m, "case", [(0.10 * x, -0.40, 2.10), (0.46 * x, -0.52, 1.86), (0.60 * x, -0.56, 1.32), (0.44 * x, -0.62, 0.92)],
             [(0.02 * x, -0.48, 2.02), (0.06 * x, -0.62, 1.60), (0.10 * x, -0.70, 1.16), (0.20 * x, -0.70, 0.94)], 0.035, 11 + (x > 0), 0.24, veins=5, vr=0.010, rows=13, cols=8, freq=3.0)
        blob(m, "soft", (0.44 * x, 0.21, 1.72), (0.135, 0.120, 0.130), rough=(0.010, 14, 3), rows=7, sides=11)
        blob(m, "soft", (0.35 * x, 0.29, 1.40), (0.084, 0.080, 0.080), rough=(0.006, 18, 3), rows=6, sides=9)
        for k in range(4):                        # the holes it hisses through
            z = 1.62 - 0.16 * k
            tube(m, "dark", [(0.485 * x, 0.12 - 0.03 * k, z), (0.520 * x, 0.12 - 0.03 * k, z)], [0.034, 0.020], 8, 1)
    # The hood over its head, grown too thick for it ever to look up: every
    # layer half over the one before, the edge chipped in front, one side bleached.
    for k, (mat, a, b, lo, hi, y, z, r, t) in enumerate((
            ("shield", -180, 58, 2, 88, 0.26, 1.96, 1.00, 0.055), ("scar", 52, 180, 2, 88, 0.26, 1.96, 1.012, 0.050),
            ("shell", -128, 128, 16, 88, 0.12, 2.01, 0.98, 0.046), ("shell", -122, 122, 18, 88, -0.02, 2.05, 0.93, 0.042))):
        shell(m, mat, (0.02 * (k % 2), y, z), (0.70 * r, 0.62 * r, 0.42 * r), (a, b), (lo, hi), t, (-26, 0, 0), rough=(0.026, 5, 3 + k), broken=(0.10, 0.12, 0.09, 0.10)[k], seed=12 + k,
              rows=11, cols=(24, 14, 24, 22)[k], fit=False)
    blob(m, "belly", (0, 0.24, 1.88), (0.44, 0.36, 0.28), rough=(0.020, 6, 9), rows=9, sides=16)

    m = body("Neck")
    tube(m, "soft", [(0, 0.38, 1.86), (0, 0.50, 1.85), (0, 0.60, 1.83)], [0.20, 0.17, 0.16], 12, 2, rough=(0.008, 20, 2))
    head = body("Head")
    blob(head, "shell", (0, 0.66, 1.80), (0.195, 0.165, 0.255), (18, 0, 0), rough=(0.010, 9, 2), rows=12, sides=18)
    shell(head, "shell", (0, 0.72, 1.70), (0.120, 0.120, 0.130), (-60, 60), (-40, 50), 0.012, (12, 0, 0), rough=(0.006, 18, 3), broken=0.06, seed=3, rows=5, cols=9, fit=False)
    for s, x in SIDES:
        blob(head, "eye", (0.158 * x, 0.72, 1.88), (0.060, 0.085, 0.120), (18, -10 * x, 0), rows=10, sides=14)
        blob(head, "soft", (0.088 * x, 0.79, 1.90), (0.030, 0.026, 0.030), rows=5, sides=8)
        tube(head, "shell", [(0.13 * x, 0.72, 1.60), (0.22 * x, 0.88, 1.54), (0.20 * x, 0.96, 1.40)], [0.028, 0.022, 0.012], 8, 3, rough=(0.004, 26, 3))
        tube(head, "shell", [(0.07 * x, 0.76, 1.56), (0.11 * x, 0.88, 1.46), (0.08 * x, 0.92, 1.36)], [0.022, 0.017, 0.009], 7, 3)
        m = body(f"Mandible_{s}")
        tube(m, "dark", [(0.095 * x, 0.72, 1.60), (0.125 * x, 0.81, 1.53), (0.015 * x, 0.88, 1.48)], [0.058, 0.048, 0.010], 9, 4, rough=(0.004, 26, 4))
        for a in (0.80, 0.84):
            spike(m, "dark", (0.085 * x, a, 1.525 - (a - 0.80)), (0.030 * x, a + 0.015, 1.505 - (a - 0.80)), 0.016, 5, 1)
        bend = (0.66 * x, 1.00, 2.36)
        m = body(f"Antenna1_{s}")
        beads(m, "dark", [(0.09 * x, 0.80, 1.90), (0.30 * x, 1.05, 2.12), bend], 0.022, 0.018, 12, 6)
        m = body(f"Antenna2_{s}")
        if s == "L":
            beads(m, "dark", [bend, (0.98 * x, 0.62, 2.40), (1.16 * x, 0.10, 2.18), (1.22 * x, -0.36, 1.80)], 0.018, 0.009, 18, 5)
        else:                                     # this one it lost by half
            beads(m, "dark", [bend, (0.90 * x, 0.76, 2.42), (0.99 * x, 0.60, 2.40)], 0.018, 0.014, 6, 5)

        m = body(f"UpperArm_{s}")
        limb(m, (0.46 * x, 0.22, 1.72), (0.80 * x, 0.36, 1.32), 0.140, 0.105, spines=3, spine=0.11, belly=1.06, rough=(0.012, 9, 5), **LEG)
        m = body(f"Forearm_{s}")
        limb(m, (0.80 * x, 0.36, 1.32), (0.70 * x, 0.66, 0.86), 0.108, 0.076, spines=6, spine=0.16, down=(0, -1, -0.2), rough=(0.010, 9, 6), **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.70 * x, 0.66, 0.86), (0.078, 0.078, 0.076), rows=6, sides=10)
        for k in (-1, 0, 1):
            tube(m, "dark", [(0.70 * x + 0.035 * k, 0.67, 0.86), (0.685 * x + 0.075 * k, 0.80, 0.80), (0.66 * x + 0.105 * k, 0.88, 0.67)], [0.042, 0.030, 0.003], 7, 3)
        m = body(f"ExtraArm_{s}")
        limb(m, (0.36 * x, 0.30, 1.40), (0.54 * x, 0.52, 1.12), 0.080, 0.060, spines=3, spine=0.08, **LEG)
        m = body(f"ExtraFore_{s}")
        limb(m, (0.54 * x, 0.52, 1.12), (0.34 * x, 0.72, 0.98), 0.058, 0.024, spines=3, spine=0.07, **LEG)

        m = body(f"Thigh_{s}")
        limb(m, (0.28 * x, -0.10, 1.02), (0.48 * x, 0.20, 0.66), 0.150, 0.110, belly=1.10, spines=4, spine=0.12, rough=(0.012, 9, 7), **LEG)
        m = body(f"Shin_{s}")
        limb(m, (0.48 * x, 0.20, 0.66), (0.44 * x, -0.14, 0.17), 0.108, 0.072, spines=6, spine=0.15, down=(0, -1, 0.25), rough=(0.010, 9, 8), **LEG)
        m = body(f"Foot_{s}")
        foot(m, (0.44 * x, -0.14, 0.16), (0.52 * x, 0.17, 0.045), 0.064, "shell", "dark", sides=8, per=2)


# ---------------------------------------------------------------- the Rhinoceros Bug

def rhinoceros(body):
    """3.6 metres, and older than anyone's map of where it lives. What was
    tried on it is still there: a crater in one wing case, a tine of its horn
    snapped off, a sawmill's steel cable that it walked away with. The wood it
    sleeps in has begun to grow on it."""
    m = body("Pelvis")
    rings(m, "belly", [(0, 0.24, 1.86), (0, 0.10, 1.58), (0, -0.14, 1.24), (0, -0.36, 0.98)], [(0.70, 0.52), (0.65, 0.49), (0.46, 0.37), 0.15], 4, lip=0.08, seed=6, sides=22, up=(0, 1, 0), rough=(0.022, 5, 5), per=2, core=8)
    for _, x in SIDES:
        blob(m, "soft", (0.42 * x, -0.09, 1.48), (0.21, 0.21, 0.22), rough=(0.016, 9, 4), rows=7, sides=12)
    bristles(m, "hair", (0, 0.06, 1.52), (0.63, 0.47, 0.50), 110, 0.13, 0.0065, 5, where=lambda d: d[1] > 0.1 and abs(d[0]) > 0.45, lie=(0, 0.1, -1.0))

    m = body("Spine")
    rings(m, "belly", [(0, 0.36, 2.68), (0, 0.33, 2.30), (0, 0.24, 1.90), (0, 0.10, 1.58)], [(0.54, 0.40), (0.70, 0.50), (0.72, 0.53), (0.60, 0.45)], 4, lip=0.08, seed=8, sides=24, up=(0, 1, 0), rough=(0.022, 5, 5), per=2, core=8)
    blob(m, "soft", (0, -0.10, 2.10), (0.76, 0.52, 0.86), rough=(0.030, 4, 7), rows=8, sides=14)                        # what is under the wing cases
    for k in range(6):                            # the holes it breathes through, loud enough to be heard
        for _, x in SIDES:
            z = 2.44 - 0.17 * k
            tube(m, "dark", [((0.655 - 0.005 * k) * x, 0.36 - 0.035 * k, z), ((0.715 - 0.006 * k) * x, 0.37 - 0.035 * k, z)], [0.050, 0.028], 9, 1)
    for _, x in SIDES:
        blob(m, "soft", (0.64 * x, 0.29, 2.50), (0.22, 0.20, 0.22), rough=(0.016, 9, 3), rows=7, sides=12)
        blob(m, "soft", (0.50 * x, 0.40, 2.03), (0.14, 0.13, 0.14), rough=(0.010, 12, 3), rows=6, sides=10)
    # The shield over chest and shoulders: two layers, the upper worn through at its edge.
    shell(m, "shield", (0, 0.14, 2.66), (0.90, 0.76, 0.64), (-180, 180), (-9, 88), 0.075, (-22, 0, 0), rough=(0.038, 3.2, 6), broken=0.05, seed=21, rows=13, cols=30)
    shell(m, "shell", (0.01, 0.12, 2.735), (0.80, 0.70, 0.60), (-168, 172), (10, 88), 0.050, (-22, 0, 0), rough=(0.034, 3.8, 9), broken=0.11, seed=25, rows=7, cols=22, fit=False)
    blob(m, "shell", (0, 0.18, 2.60), (0.76, 0.58, 0.46), rough=(0.030, 4, 4), rows=10, sides=22)
    bristles(m, "hair", (0, 0.24, 2.46), (0.80, 0.62, 0.32), 130, 0.15, 0.0070, 9, where=lambda d: d[2] < 0.1 and d[1] > -0.35, lie=(0, 0.25, -1.0))
    for _, x in SIDES:                            # knobs on the shield's brow, by the horn
        blob(m, "horn", (0.36 * x, 0.63, 2.93), (0.090, 0.110, 0.085), (30, 0, 0), rough=(0.012, 9, 3), rows=6, sides=10)
        spike(m, "horn", (0.56 * x, 0.44, 2.96), (0.70 * x, 0.68, 3.12), 0.070, 8, 3, bend=(0.03 * x, -0.02, -0.02))
    # The horn of the chest, over the head.
    tube(m, "horn", [(0, 0.34, 3.10), (0, 0.64, 3.36), (0, 1.02, 3.44), (0, 1.38, 3.31)], [(0.29, 0.21), (0.18, 0.15), (0.115, 0.105), (0.018, 0.018)], 16, 7, rough=(0.016, 7, 3))
    for k in range(4):                            # its growth rings
        a = k / 4.0
        blob(m, "horn", (0, 0.42 + 0.15 * k, 3.18 + 0.075 * k - 0.012 * k * k), (0.255 - 0.040 * k, 0.050, 0.185 - 0.026 * k), (-48 + 9 * k, 0, 0), rough=(0.008, 12, k), rows=6, sides=14)
    # Bracket fungus, where the rain stays.
    for x, y, z, r, turn in ((-0.52, -0.38, 2.98, 0.15, 215), (-0.64, -0.24, 2.87, 0.11, 235), (-0.42, -0.50, 2.87, 0.10, 205), (0.60, -0.36, 2.90, 0.12, 140)):
        shell(m, "fungus", (x, y, z), (r, r * 1.05, r * 0.42), (turn - 105, turn + 105), (4, 86), 0.022, (0, 0, 0), rough=(0.008, 22, 4), broken=0.02, seed=int(100 * r), rows=5, cols=12, fit=False)
    # The cable: twice round its chest, under the arms, and an end that hangs with its hook.
    loop = lambda lift, r: [(r * 0.94 * math.sin(a), 0.06 + r * 0.86 * math.cos(a), lift + 0.16 * math.cos(a) + 0.03 * math.sin(3 * a)) for a in np.radians(np.arange(0, 361, 30))]
    for lift, r in ((2.27, 0.885), (2.18, 0.900)):
        tube(m, "steel", loop(lift, r), [0.021] * 13, 6, 2, (False, False))
    tube(m, "steel", [(-0.30, 0.72, 2.40), (-0.36, 0.86, 2.24), (-0.34, 0.80, 1.84), (-0.31, 0.78, 1.56)], [0.021] * 4, 6, 4)
    tube(m, "steel", [(-0.31, 0.78, 1.57), (-0.31, 0.78, 1.46), (-0.25, 0.80, 1.38), (-0.18, 0.80, 1.43), (-0.19, 0.80, 1.50)], [0.032, 0.036, 0.040, 0.032, 0.008], 8, 4)

    for s, x in SIDES:
        # A wing case each, grooved, and what is left of the wing under it.
        m = body(f"Case_{s}")
        lo = (181, 292) if x < 0 else (179, 68)
        shell(m, "wingcase", (0, -0.16, 1.98), (0.99, 0.84, 1.12), lo, (-62, 72), 0.065, (12, 0, 0), rough=(0.036, 3.2, 14), broken=0.075 + 0.05 * (x > 0), seed=17 + int(x), rows=18, cols=15)
        for k in range(3):                        # ribs down it
            a = math.radians(180 + x * (-24 - 26 * k))
            line = [(1.005 * math.cos(la) * math.sin(a) * 0.99, -0.16 + 1.005 * math.cos(la) * math.cos(a) * 0.84, 1.98 + 1.005 * math.sin(la) * 1.12) for la in np.radians((54, 30, 6, -18, -42))]
            r = sk.rot(12, 0, 0)
            tube(m, "wingcase", [tuple(sk.turned(p, (0, -0.16, 1.98), r)) for p in line], [0.016, 0.036, 0.040, 0.034, 0.012], 7, 3, rough=(0.010, 9, k))
        if x > 0:                                 # what a grenade did, once
            c, out = np.array((0.60, -0.76, 2.16)), sk._unit(np.array((0.60, -0.72, 0.18)))
            u = sk._unit(np.cross(out, (0, 0, 1.0)))
            v = np.cross(out, u)
            for k in range(11):
                a = 2 * math.pi * k / 11
                r0, r1 = 0.17 + 0.03 * math.sin(5 * a), 0.30 + 0.06 * math.sin(3 * a + 1)
                d = math.cos(a) * u + math.sin(a) * v
                spike(m, "scar", c + d * r1 - out * 0.035, c + d * r0 + out * 0.060, 0.070, 6, 2)
            blob(m, "scar", c - out * 0.055, (0.19, 0.19, 0.19), rough=(0.024, 12, 5), rows=8, sides=12)
        else:
            for k, (z, y, w) in enumerate(((1.70, -0.99, 0.12), (1.58, -0.97, 0.09), (2.34, -0.90, 0.10))):
                shell(m, "fungus", (-0.36 - 0.05 * k, y + 0.02, z), (w, w * 1.15, w * 0.44), (95, 305), (4, 86), 0.020, rough=(0.008, 22, 6), broken=0.02, seed=8 + k, rows=5, cols=11, fit=False)
        m = body(f"Wing_{s}")
        wing(m, "wing", [(0.16 * x, -0.52, 2.74), (0.52 * x, -0.62, 2.42), (0.66 * x, -0.60, 1.84), (0.48 * x, -0.62, 1.32)],
             [(0.05 * x, -0.60, 2.64), (0.08 * x, -0.72, 2.20), (0.10 * x, -0.72, 1.66), (0.20 * x, -0.66, 1.26)], 0.045, 21 + (x > 0), 0.20, veins=5, vr=0.012, rows=13, cols=8, freq=2.6)

    m = body("Neck")
    tube(m, "soft", [(0, 0.44, 2.62), (0, 0.64, 2.62), (0, 0.80, 2.62)], [0.30, 0.255, 0.235], 13, 3, rough=(0.014, 12, 2))
    head = body("Head")
    blob(head, "shell", (0, 0.86, 2.62), (0.300, 0.290, 0.270), (-10, 0, 0), rough=(0.020, 6, 8), rows=12, sides=20)
    shell(head, "shell", (0, 0.95, 2.55), (0.235, 0.245, 0.200), (-66, 66), (-42, 44), 0.022, (-14, 0, 0), rough=(0.012, 12, 3), broken=0.06, seed=3, rows=6, cols=12, fit=False)
    horn = [(0, 0.98, 2.74), (0, 1.36, 2.80), (0, 1.74, 3.04), (0, 1.94, 3.40)]
    tube(head, "horn", horn, [(0.200, 0.200), (0.135, 0.145), (0.100, 0.108), (0.112, 0.076)], 16, 8, rough=(0.015, 7, 5))
    for k, (y, z, r) in enumerate(((1.10, 2.86, 0.105), (1.27, 2.895, 0.080), (1.44, 2.965, 0.065))):       # a saw's back along it
        spike(head, "horn", (0, y, z), (0, y - 0.09, z + 0.15 - 0.02 * k), r, 7, 2)
    tube(head, "horn", [(-0.02, 1.92, 3.36), (-0.17, 1.99, 3.52), (-0.30, 1.93, 3.68)], [0.074, 0.058, 0.008], 10, 6, rough=(0.008, 14, 2))
    tube(head, "horn", [(0.02, 1.92, 3.36), (0.13, 1.975, 3.48), (0.175, 1.985, 3.535)], [0.074, 0.064, 0.058], 10, 5, rough=(0.008, 14, 3))
    for k in range(5):                            # the snapped tine
        a = 2 * math.pi * k / 5
        spike(head, "scar", (0.172 + 0.030 * math.cos(a), 1.985 + 0.030 * math.sin(a), 3.530), (0.192 + 0.034 * math.cos(a), 1.99 + 0.034 * math.sin(a), 3.572 + 0.030 * (k % 2)), 0.024, 5, 1)
    for s, x in SIDES:
        shell(head, "shell", (0.262 * x, 0.97, 2.655), (0.080, 0.105, 0.105), (-180, 180), (24, 86), 0.018, (0, 30 * x, 0), rough=(0.006, 16, 3), rows=4, cols=12, fit=False)      # its brow
        blob(head, "eye", (0.268 * x, 0.98, 2.62), (0.062, 0.084, 0.084), rows=9, sides=14)
        blob(head, "soft", (0.255 * x, 0.96, 2.62), (0.066, 0.100, 0.100), rows=7, sides=12)
        tube(head, "shell", [(0.16 * x, 1.08, 2.42), (0.24 * x, 1.22, 2.34), (0.20 * x, 1.32, 2.22)], [0.034, 0.028, 0.014], 7, 3, rough=(0.005, 20, 3))
        m = body(f"Mandible_{s}")
        tube(m, "dark", [(0.13 * x, 1.02, 2.42), (0.19 * x, 1.19, 2.34), (0.03 * x, 1.29, 2.30)], [0.092, 0.072, 0.014], 10, 5, rough=(0.008, 18, 4))
        spike(m, "dark", (0.13 * x, 1.20, 2.345), (0.06 * x, 1.235, 2.40), 0.030, 6, 1)
        m = body(f"Antenna1_{s}")
        tube(m, "shell", [(0.25 * x, 1.02, 2.50), (0.43 * x, 1.18, 2.51), (0.52 * x, 1.26, 2.42)], [0.030, 0.025, 0.021], 7, 4)
        for k in (-1, 0, 1):                      # the leaves of its feeler
            blob(m, "shell", (0.54 * x + 0.036 * k, 1.29, 2.38 + 0.02 * k), (0.020, 0.062, 0.024), rows=5, sides=8)

        m = body(f"UpperArm_{s}")
        limb(m, (0.66 * x, 0.30, 2.50), (1.16 * x, 0.52, 1.96), 0.255, 0.195, spines=3, spine=0.20, belly=1.05, rough=(0.022, 6, 5), sides=14, per=3, thorn=(6, 2))
        m = body(f"Forearm_{s}")
        a, b = np.array((1.16 * x, 0.52, 1.96)), np.array((0.98 * x, 1.00, 1.32))
        limb(m, a, b, 0.195, 0.170, belly=1.18, rough=(0.018, 6, 6), sides=14, per=3)
        for k in range(4):                        # the digging teeth
            c = a + (b - a) * (0.32 + 0.21 * k)
            spike(m, "dark", c + np.array((0.10 * x, 0, 0)), c + np.array(((0.37 + 0.02 * k) * x, 0.10, -0.11)), 0.082, 8, 2, bend=(0, 0, 0.03))
        bristles(m, "hair", (a + b) / 2, (0.17, 0.20, 0.42), 40, 0.12, 0.0065, 11 + (x > 0), (35, 0, 0), where=lambda d: d[1] < 0.2, lie=(0, -0.4, -1.0))
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.98 * x, 1.00, 1.32), (0.128, 0.128, 0.126), rows=7, sides=11)
        limb(m, (0.98 * x, 1.01, 1.31), (0.95 * x, 1.12, 1.20), 0.130, 0.120, sides=11, per=2)
        for k in (-1, 0, 1):
            tube(m, "dark", [(0.95 * x + 0.065 * k, 1.12, 1.21), (0.935 * x + 0.130 * k, 1.29, 1.13), (0.92 * x + 0.170 * k, 1.36, 0.95)], [0.070, 0.050, 0.005], 8, 4, rough=(0.006, 18, 3))
        m = body(f"ExtraArm_{s}")
        limb(m, (0.52 * x, 0.40, 2.02), (0.80 * x, 0.76, 1.64), 0.145, 0.110, spines=3, spine=0.12, rough=(0.012, 9, 5), **LEG)
        m = body(f"ExtraFore_{s}")
        limb(m, (0.80 * x, 0.76, 1.64), (0.48 * x, 1.06, 1.46), 0.100, 0.042, spines=4, spine=0.12, rough=(0.010, 9, 5), **LEG)
        for k in (-1, 1):
            spike(m, "dark", (0.48 * x, 1.06, 1.46), (0.38 * x, 1.15 + 0.03 * k, 1.42 + 0.06 * k), 0.028, 5, 2)

        m = body(f"Thigh_{s}")
        limb(m, (0.42 * x, -0.10, 1.50), (0.68 * x, 0.24, 0.92), 0.275, 0.205, belly=1.10, spines=3, spine=0.20, rough=(0.022, 6, 7), sides=14, per=3, thorn=(6, 2))
        m = body(f"Shin_{s}")
        limb(m, (0.68 * x, 0.24, 0.92), (0.62 * x, -0.10, 0.24), 0.200, 0.140, spines=5, spine=0.24, down=(0.2 * x, -1, 0.1), rough=(0.018, 6, 8), sides=14, per=3, thorn=(6, 2))
        m = body(f"Foot_{s}")
        foot(m, (0.62 * x, -0.10, 0.23), (0.72 * x, 0.36, 0.075), 0.120, "shell", "dark", sides=8, per=1)
        spike(m, "dark", (0.62 * x, -0.16, 0.16), (0.62 * x, -0.36, 0.02), 0.060, 7, 2, bend=(0, 0, 0.03))


def _grooved(base, light, dark, seed, blows=5):
    """A wing case: grooved down its length, with old blows that did nothing."""
    n = 512
    s = np.mgrid[0:n, 0:n][1] / n
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3)) * (0.78 + 0.32 * np.abs(np.sin(s * math.pi * 7)) ** 0.5)[..., None]
    img = sk.chitin((0, 0, 0), light, dark, seed, img=img, cracks=20, crack=0.012, worn=0.38, stain=0.45)
    for k in range(blows):
        a = 0.6 + 0.35 * k
        y, x = np.mgrid[0:n, 0:n] / n
        cx, cy = (0.18 + 0.17 * k) % 1, (0.30 + 0.23 * k) % 1
        u, v = (x - cx) * math.cos(a) + (y - cy) * math.sin(a), -(x - cx) * math.sin(a) + (y - cy) * math.cos(a)
        img = sk.mix(img, np.asarray(light, float) * 1.15, np.minimum((0.10 - np.abs(u)) / 0.03, (0.006 - np.abs(v)) / 0.003))
    return _sawdust(img, seed)


def _sawdust(img, seed, much=0.55):
    """Pale dust, caked where nothing brushes it off."""
    n = len(img)
    k = np.clip((sk.cloud(n, 5, seed + 40) - 0.56) * 5.0, 0, 1) * np.clip((sk.cloud(n, 40, seed + 41) - 0.30) * 2.2, 0, 1)
    return sk.mix(img, np.array((176.0, 146.0, 100.0)), k * much)


# ---------------------------------------------------------------- the mantis

def mantis(body):
    """Long, thin and showing off: a chest like a neck, and two arms it would
    rather flourish than fold. Its bones bear the engine's names for a trunk and
    arms (tools/gen_harmless.py)."""
    m = body("bip01_spine1")
    tube(m, "shell", [(0, -0.03, 0.96), (0, -0.02, 1.04), (0, 0.00, 1.14), (0, 0.02, 1.22)], [(0.085, 0.080), (0.105, 0.095), (0.090, 0.080), (0.070, 0.062)], 15, 3, rough=(0.006, 13, 4))
    for _, x in SIDES:
        blob(m, "soft", (0.100 * x, -0.03, 1.02), (0.054, 0.056, 0.058), rough=(0.004, 20, 4), rows=5, sides=9)

    m = body("groin")
    rings(m, "belly", [(0, -0.03, 1.05), (0, -0.24, 0.93), (0, -0.56, 0.85), (0, -0.88, 0.91), (0, -1.06, 1.05)], [0.10, (0.15, 0.13), (0.18, 0.13), (0.12, 0.09), 0.03], 8,
          lip=0.08, sides=17, broken=0.10, seed=5, up=(0, 0, 1), rough=(0.005, 13, 2), per=2, core=8)
    for _, x in SIDES:
        tube(m, "dark", [(0.030 * x, -1.03, 1.02), (0.055 * x, -1.12, 1.07), (0.060 * x, -1.20, 1.15)], [0.012, 0.008, 0.002], 6, 3)

    m = body("bip01_spine2")
    long = [(0, 0.00, 1.14), (0, 0.05, 1.36), (0, 0.11, 1.60), (0, 0.145, 1.78), (0, 0.155, 1.88)]
    tube(m, "shell", long, [(0.084, 0.074), (0.062, 0.054), (0.066, 0.056), (0.108, 0.074), (0.058, 0.050)], 16, 7, rough=(0.006, 13, 5))
    for k in range(10):                          # a saw's edge down each side
        a = np.array((0, 0.04 + 0.0105 * k, 1.30 + 0.046 * k))
        w = 0.050 + 0.040 * max(0.0, (k - 5) / 4)
        for _, x in SIDES:
            spike(m, "shell", a + np.array((w * x, 0, 0)), a + np.array(((w + 0.040) * x, -0.012, 0.018)), 0.010, 4, 1)
    tube(m, "dark", [(0, -0.035, 1.24), (0, 0.015, 1.42), (0, 0.070, 1.66), (0, 0.085, 1.78)], [0.010, 0.009, 0.010, 0.004], 6, 4)
    for _, x in SIDES:
        blob(m, "soft", (0.078 * x, 0.170, 1.715), (0.044, 0.044, 0.050), rows=5, sides=8)
        blob(m, "soft", (0.080 * x, 0.045, 1.200), (0.034, 0.034, 0.036), rows=5, sides=8)

    m = body("bip01_neck")
    tube(m, "soft", [(0, 0.150, 1.85), (0, 0.175, 1.91), (0, 0.205, 1.98)], [0.050, 0.040, 0.044], 9, 2)
    head = body("bip01_head")
    blob(head, "shell", (0, 0.235, 2.015), (0.150, 0.075, 0.115), (-10, 0, 0), shape=lambda z, a: 0.62 + 0.42 * (z + 1) / 2 + 0.10 * z, rough=(0.003, 14, 3), rows=11, sides=17)
    for k in (-1, 0, 1):
        blob(head, "eye", (0.022 * k, 0.285, 2.100 + 0.010 * (k == 0)), (0.009, 0.009, 0.009), rows=4, sides=6)
    for s, x in SIDES:
        side = s.lower()
        bone = lambda part: body(f"bip01_{side}_{part}")
        blob(head, "eye", (0.145 * x, 0.255, 2.070), (0.056, 0.062, 0.086), (0, 24 * x, 0), rows=13, sides=16)
        tube(head, "dark", [(0.024 * x, 0.285, 1.965), (0.040 * x, 0.310, 1.925), (0.006 * x, 0.318, 1.900)], [0.022, 0.017, 0.003], 7, 3)
        tube(head, "shell", [(0.050 * x, 0.270, 1.950), (0.070 * x, 0.330, 1.890), (0.050 * x, 0.360, 1.850)], [0.008, 0.006, 0.004], 5, 2)
        tube(bone("pinky1"), "shell", [(0.035 * x, 0.285, 2.075), (0.11 * x, 0.350, 2.24), (0.20 * x, 0.360, 2.40)], [0.010, 0.007, 0.006], 6, 4)
        beads(bone("pinky2"), "shell", [(0.20 * x, 0.360, 2.40), (0.37 * x, 0.330, 2.55), (0.58 * x, 0.240, 2.60)], 0.006, 0.0022, 9)

        limb(bone("upperarm"), (0.10 * x, -0.03, 1.02), (0.25 * x, 0.16, 0.56), 0.052, 0.038, "shell", belly=1.05, **LEG)
        m = bone("forearm")
        limb(m, (0.25 * x, 0.16, 0.56), (0.20 * x, -0.05, 0.09), 0.038, 0.026, "shell", belly=1.02, spines=5, spine=0.034, down=(0, -1.0, 0.2), **LEG)
        m = bone("hand")
        foot(m, (0.20 * x, -0.05, 0.085), (0.235 * x, 0.19, 0.022), 0.026, "shell", "dark", sides=7, per=1)

        limb(bone("middle1"), (0.09 * x, 0.05, 1.20), (0.36 * x, 0.04, 1.03), 0.034, 0.026, "shell", **SMALL)
        m = bone("middle2")
        limb(m, (0.36 * x, 0.04, 1.03), (0.50 * x, 0.14, 1.30), 0.026, 0.014, "shell", spines=2, spine=0.025, down=(x, 0, 0), **SMALL)
        for k in (-1, 1):
            tube(m, "dark", [(0.50 * x, 0.14, 1.30), (0.53 * x + 0.012 * k, 0.17, 1.345), (0.56 * x + 0.020 * k, 0.20, 1.345)], [0.010, 0.007, 0.0015], 5, 2)

        # The arms: a long thigh with two rows of teeth, and the blade that shuts on them.
        limb(bone("pointer1"), (0.08 * x, 0.17, 1.72), (0.23 * x, 0.36, 1.45), 0.050, 0.042, "shell", belly=1.05, **LEG)
        m = bone("pointer2")
        a, b, c = np.array((0.23 * x, 0.36, 1.45)), np.array((0.20 * x, 0.49, 1.90)), np.array((0.17 * x, 0.575, 1.53))
        limb(m, a, b, 0.064, 0.042, "shell", belly=1.15, spines=8, spine=0.070, down=(0, 1.0, -0.3), **LEG)
        for k in range(6):
            p = a + (b - a) * (0.24 + 0.11 * k)
            for y in (-1, 1):
                spike(m, "dark", p + np.array((0.020 * y, 0.050, -0.012)), p + np.array((0.038 * y, 0.105, 0.000)), 0.008, 4, 1)
        blob(m, "dark", a + (b - a) * 0.62 + np.array((-0.052 * x, 0.004, 0)), (0.014, 0.032, 0.044), rows=6, sides=9)          # the mark it shows off
        m = bone("pointer3")
        tube(m, "shell", [b, (b + c) / 2 + np.array((0, 0.045, 0.02)), c], [0.036, 0.026, 0.004], 9, 5)
        for k in range(6):
            p = b + (c - b) * (0.16 + 0.12 * k) + np.array((0, 0.012, 0.0))
            spike(m, "dark", p, p + np.array((0, -0.048, -0.020)), 0.007, 4, 1)
        tube(m, "shell", [b, b + np.array((0.030 * x, 0.075, 0.030)), b + np.array((0.045 * x, 0.150, -0.030))], [0.014, 0.010, 0.004], 6, 3)

        wing(bone("ring1"), "case", [(0.05 * x, -0.02, 1.21), (0.19 * x, -0.24, 1.10), (0.25 * x, -0.60, 1.01), (0.22 * x, -0.98, 0.98)],
             [(0.01 * x, -0.06, 1.19), (0.015 * x, -0.34, 1.10), (0.03 * x, -0.66, 1.03), (0.11 * x, -1.02, 1.00)], 0.028, 5 + (x > 0), 0.20, veins=5, vr=0.006, rows=13, cols=7)


# ---------------------------------------------------------------- the butterfly

def butterfly(body):
    """Bowed under wings that never opened."""
    m = body("Pelvis")
    tube(m, "fur", [(0, -0.05, 0.80), (0, -0.05, 0.88), (0, -0.04, 0.98), (0, -0.03, 1.04)], [0.075, 0.102, (0.112, 0.104), (0.120, 0.110)], 13, 3, rough=(0.010, 12, 4))
    for _, x in SIDES:
        blob(m, "soft", (0.090 * x, -0.05, 0.86), (0.052, 0.054, 0.056), rough=(0.005, 20, 4), rows=5, sides=9)

    m = body("Gaster")
    rings(m, ["belly", "belly", "dark"], [(0, -0.06, 0.92), (0, -0.17, 0.79), (0, -0.26, 0.57), (0, -0.28, 0.37)], [0.09, 0.115, 0.095, 0.03], 7,
          lip=0.08, sides=15, broken=0.08, seed=3, up=(0, 1, 0), rough=(0.005, 12, 2), per=2, core=8)
    bristles(m, "hair", (0, -0.17, 0.78), (0.115, 0.11, 0.18), 45, 0.045, 0.0032, 5)

    m = body("Spine")
    tube(m, "fur", [(0, -0.04, 0.94), (0, -0.03, 1.06), (0, 0.02, 1.22), (0, 0.09, 1.37), (0, 0.15, 1.45)], [0.105, (0.140, 0.122), (0.175, 0.150), (0.135, 0.122), 0.070], 17, 5, rough=(0.012, 12, 4))
    bristles(m, "hair", (0, 0.03, 1.24), (0.172, 0.148, 0.225), 380, 0.078, 0.0050, 6)
    for _, x in SIDES:
        blob(m, "soft", (0.160 * x, 0.100, 1.300), (0.044, 0.044, 0.044), rows=5, sides=8)

    tube(body("Neck"), "soft", [(0, 0.14, 1.43), (0, 0.18, 1.45), (0, 0.23, 1.46)], [0.066, 0.056, 0.058], 9, 2)
    head = body("Head")
    blob(head, "fur", (0, 0.27, 1.44), (0.095, 0.095, 0.100), rough=(0.006, 14, 3), rows=9, sides=14)
    bristles(head, "hair", (0, 0.24, 1.47), (0.095, 0.09, 0.095), 110, 0.045, 0.0038, 8, where=lambda d: d[1] < 0.35)
    tube(head, "dark", [(0, 0.35, 1.38), (0.01, 0.40, 1.26), (0.04, 0.38, 1.13), (0.06, 0.42, 1.06), (0.03, 0.44, 1.09)], [0.012, 0.010, 0.008, 0.006, 0.004], 7, 5)      # its tongue, uncurled and forgotten
    for s, x in SIDES:
        blob(head, "eye", (0.082 * x, 0.320, 1.425), (0.056, 0.062, 0.072), rows=12, sides=16)
        tube(body(f"Antenna1_{s}"), "dark", [(0.035 * x, 0.32, 1.53), (0.11 * x, 0.47, 1.57), (0.20 * x, 0.60, 1.50)], [0.009, 0.007, 0.006], 6, 4)
        m = body(f"Antenna2_{s}")
        line = tube(m, "dark", [(0.20 * x, 0.60, 1.50), (0.25 * x, 0.67, 1.38), (0.26 * x, 0.69, 1.25)], [0.006, 0.005, 0.006], 6, 4)
        blob(m, "dark", line[-1], (0.014, 0.016, 0.030), rows=6, sides=8)

        # Its arms: the left hangs, the right is held to its chest by the pose.
        limb(body(f"UpperArm_{s}"), (0.16 * x, 0.10, 1.30), (0.29 * x, 0.20, 1.00), 0.044, 0.034, "fur", **LEG)
        limb(body(f"Forearm_{s}"), (0.29 * x, 0.20, 1.00), (0.20 * x, 0.36, 0.76), 0.032, 0.021, "dark", **LEG)
        m = body(f"Claw_{s}")
        blob(m, "soft", (0.20 * x, 0.357, 0.763), (0.021, 0.021, 0.021), rows=5, sides=7)
        for k in (-1, 0, 1):
            w = np.array((0.20 * x + 0.016 * k, 0.36, 0.76))
            tube(m, "dark", [w, w + np.array((-0.010 * x + 0.012 * k, 0.045, -0.060)), w + np.array((-0.022 * x + 0.020 * k, 0.050, -0.125 + 0.012 * abs(k)))], [0.013, 0.010, 0.004], 6, 3)
        limb(body(f"ExtraArm_{s}"), (0.12 * x, 0.12, 1.10), (0.22 * x, 0.22, 0.94), 0.027, 0.020, "dark", **SMALL)
        limb(body(f"ExtraFore_{s}"), (0.22 * x, 0.22, 0.94), (0.10 * x, 0.30, 0.90), 0.019, 0.008, "dark", **SMALL)

        limb(body(f"Thigh_{s}"), (0.09 * x, -0.05, 0.86), (0.16 * x, 0.13, 0.48), 0.052, 0.038, "fur", **LEG)
        limb(body(f"Shin_{s}"), (0.16 * x, 0.13, 0.48), (0.14 * x, -0.05, 0.08), 0.036, 0.025, "dark", **LEG)
        foot(body(f"Foot_{s}"), (0.14 * x, -0.05, 0.078), (0.155 * x, 0.15, 0.020), 0.025, "dark", "dark", sides=7, per=1)

        n = 3 + (x > 0)
        wing(body(f"Case_{s}"), "wing", [(0.07 * x, -0.06, 1.36), (0.38 * x, -0.20, 1.44), (0.66 * x, -0.38, 1.12), (0.70 * x, -0.62, 0.62), (0.62 * x, -0.86, 0.16)],
             [(0.06 * x, -0.12, 1.24), (0.14 * x, -0.34, 0.94), (0.20 * x, -0.52, 0.66), (0.30 * x, -0.74, 0.36), (0.46 * x, -0.96, 0.05)], 0.075, n, 0.26, veins=7, vr=0.007, rows=22, cols=13, freq=4.5, loose=False)
        wing(body(f"Wing_{s}"), "wing", [(0.06 * x, -0.14, 1.20), (0.22 * x, -0.42, 0.84), (0.30 * x, -0.72, 0.42), (0.34 * x, -1.08, 0.05)],
             [(0.04 * x, -0.15, 1.10), (0.05 * x, -0.44, 0.70), (0.04 * x, -0.78, 0.30), (0.08 * x, -1.18, 0.02)], 0.065, n + 4, 0.28, veins=5, vr=0.006, rows=18, cols=10, freq=5, loose=False)


# ---------------------------------------------------------------- colours

def _soft(seed, c):
    return sk.chitin(c, tuple(min(255, x * 1.25) for x in c), tuple(x * 0.42 for x in c), seed, cracks=0, pits=0.8, stain=0.7)


def _shell(base, seed, crack=0.012, worn=0.42, cracks=22, stain=0.6, dust=0.42):
    """A shell from one colour: worn paler, stained darker."""
    light = tuple(min(215, 44 + x * 1.30) for x in base)
    dark = tuple(x * 0.30 for x in base)
    img = sk.chitin(base, light, dark, seed, cracks=cracks, crack=crack, worn=worn, stain=stain)
    return sk.mix(img, np.array((112.0, 104.0, 92.0)), np.clip((sk.cloud(512, 7, seed + 91) - 0.46) * 2.6, 0, 1) * dust)      # years of dust


def _spots(base, worn, seed):
    """A ladybug's half shell: a faded colour with its black spots."""
    n = 512
    t, s = np.mgrid[0:n, 0:n] / n             # t down the picture, s from the seam outwards
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3))
    wob = 0.03 * (sk.cloud(n, 7, seed) - 0.5)
    for a, b, r in ((0.02, 0.26, 0.13), (0.42, 0.24, 0.12), (0.30, 0.52, 0.13), (0.74, 0.46, 0.11), (0.46, 0.78, 0.11)):
        img = sk.mix(img, np.array((20.0, 16.0, 15.0)), (r - np.hypot((s - a) * 0.95, t - b) + wob) / 0.014)
    return sk.chitin((0, 0, 0), worn, (34, 14, 12), seed, cracks=26, crack=0.012, worn=0.42, stain=0.42, img=img)


def pronotum(base, mark, seed):
    """A shield with a pale margin and two dark marks."""
    n = 512
    t, s = np.mgrid[0:n, 0:n] / n
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3))
    img = sk.mix(img, np.asarray(mark, float), (0.24 - t + 0.08 * (sk.cloud(n, 6, seed) - 0.5)) / 0.05)
    return sk.chitin((0, 0, 0), (190, 150, 104), (24, 14, 10), seed, img=img, cracks=24, worn=0.40)


def _burnt(img, pale, seed, side=0.0):
    """A plate that one side of has lain in the sun: bleached from one end."""
    n = img.shape[0]
    s = np.broadcast_to(np.linspace(0, 1, n)[None], (n, n))
    s = np.minimum(s, 1 - s + side) if side else s
    k = np.clip((0.34 - s + 0.34 * (sk.cloud(n, 5, seed) - 0.5)) / 0.12, 0, 1)
    return sk.mix(img, np.asarray(pale, float) * (0.72 + 0.5 * sk.cloud(n, 22, seed + 5))[..., None], k * 0.82)


# A kind's sculpt, its scale by look (gen_creature.SCALES), its textures, and which of
# them each look wears where the looks differ: {material: (first, second, third)}.
def _dusty():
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


KINDS = {
    "ant": (ant, lambda: {
        "shell_a": _shell((74, 42, 30), 3), "shell_b": _shell((42, 35, 34), 13, worn=0.34), "shell_c": _shell((126, 88, 52), 23, worn=0.36),
        "head_a": _shell((82, 44, 31), 5, cracks=16, crack=0.014), "head_b": _shell((46, 35, 33), 15, cracks=16, crack=0.014, worn=0.34),
        "head_c": _shell((134, 90, 52), 25, cracks=16, crack=0.014, worn=0.36),
        "soft": _soft(8, (142, 118, 94)), "dark": _shell((44, 28, 22), 9, cracks=0), "horn": _shell((48, 27, 20), 10, cracks=14, worn=0.55),
        "eye": sk.facets((52, 46, 42), (142, 132, 118), 3)},
        {"shell": ("shell_a", "shell_b", "shell_c"), "head": ("head_a", "head_b", "head_c")}),
    "wasp": (wasp, lambda: {
        "band_a": _shell((158, 114, 38), 4, crack=0.010, worn=0.34), "band_b": _shell((134, 66, 28), 14, crack=0.010, worn=0.36), "band_c": _shell((150, 136, 100), 24, crack=0.010, worn=0.30),
        "dark_a": _shell((40, 33, 29), 5, worn=0.36), "dark_b": _shell((34, 27, 26), 15, worn=0.34), "dark_c": _shell((78, 72, 66), 25, worn=0.36),
        "soft": _soft(8, (150, 128, 98)), "horn": _shell((50, 31, 21), 10, cracks=14, worn=0.55), "hair": _shell((128, 108, 78), 11, cracks=0),
        "eye": sk.facets((44, 24, 20), (138, 112, 92), 4), "wing": sk.membrane((126, 104, 74), (50, 36, 26), 8)},
        {"band": ("band_a", "band_b", "band_c"), "dark": ("dark_a", "dark_b", "dark_c")}),
    "ladybug": (ladybug, lambda: {
        "case_a": _spots((146, 34, 22), (206, 150, 118), 3), "case_b": _spots((158, 78, 24), (212, 166, 112), 13), "case_c": _spots((150, 122, 52), (206, 190, 138), 23),
        "shield": pronotum((26, 22, 21), (196, 184, 160), 5), "belly": sk.chitin((62, 42, 34), (128, 98, 76), (20, 12, 10), 9), "dark": _shell((40, 33, 29), 7, worn=0.36),
        "horn": _shell((50, 31, 21), 10, cracks=14, worn=0.55), "soft": _soft(11, (118, 74, 58)), "pale": _soft(12, (196, 184, 160)), "eye": sk.facets((26, 20, 22), (120, 112, 108), 3),
        "wing": sk.membrane((104, 82, 60), (44, 30, 22), 5)},
        {"case": ("case_a", "case_b", "case_c")}),
    "bee": (bee, lambda: {
        "band_a": _shell((170, 108, 34), 5, worn=0.34), "band_b": _shell((126, 66, 28), 15, worn=0.36), "band_c": _shell((168, 142, 92), 25, worn=0.30),
        "fur": sk.chitin((104, 74, 38), (168, 130, 74), (38, 26, 16), 3, cracks=0), "hair": sk.chitin((150, 108, 50), (206, 170, 104), (70, 46, 22), 4, cracks=0),
        "dark": _shell((40, 33, 29), 6, worn=0.36), "horn": _shell((50, 31, 21), 10, cracks=14, worn=0.55), "soft": _soft(7, (150, 84, 62)), "pollen": sk.chitin((150, 126, 44), (196, 176, 96), (84, 62, 22), 8, cracks=0),
        "eye": sk.facets((36, 26, 24), (140, 122, 104), 4), "wing": sk.membrane((118, 98, 70), (52, 36, 24), 8)},
        {"band": ("band_a", "band_b", "band_c")}),
    "fly": (fly, lambda: {
        "thorax": sk.chitin((64, 72, 72), (134, 142, 136), (20, 24, 26), 3), "belly": sk.chitin((38, 92, 78), (112, 168, 122), (14, 34, 40), 4, cracks=16, crack=0.014), "dark": _shell((40, 33, 29), 5, worn=0.36),
        "horn": _shell((50, 31, 21), 10, cracks=14, worn=0.55), "soft": _soft(6, (150, 142, 92)), "pale": _soft(9, (186, 176, 140)), "eye": sk.facets((112, 26, 18), (206, 110, 84), 7, across=30),
        "ooze": sk.chitin((132, 146, 62), (186, 196, 110), (78, 88, 34), 10, cracks=0), "wing": sk.membrane((106, 104, 92), (42, 42, 38), 8)}, {}),
    "cricket": (cricket, lambda: {
        "shell": sk.chitin((122, 88, 48), (184, 148, 96), (46, 28, 16), 3), "shield": pronotum((92, 62, 34), (166, 130, 82), 6), "belly": sk.chitin((134, 108, 68), (190, 166, 118), (56, 38, 22), 8),
        "dark": _shell((40, 33, 29), 9, worn=0.36), "horn": _shell((50, 31, 21), 10, cracks=14, worn=0.55), "soft": _soft(10, (164, 138, 98)), "eye": sk.facets((24, 18, 16), (120, 104, 88), 6),
        "case": sk.membrane((126, 98, 56), (58, 38, 20), 7)}, {}),
    "termite": (termite, lambda: {
        "pale_a": sk.chitin((192, 172, 134), (226, 212, 178), (112, 84, 56), 3, cracks=14, crack=0.008), "pale_b": sk.chitin((176, 138, 78), (214, 184, 124), (98, 64, 34), 13, cracks=14, crack=0.008),
        "pale_c": sk.chitin((132, 126, 116), (176, 170, 158), (66, 58, 52), 23, cracks=20, crack=0.010),
        "gut_a": sk.chitin((190, 166, 128), (226, 208, 174), (104, 70, 52), 4, cracks=0, stain=0.62), "gut_b": sk.chitin((172, 132, 80), (208, 176, 118), (92, 56, 34), 14, cracks=0, stain=0.62),
        "gut_c": sk.chitin((116, 106, 98), (158, 148, 136), (52, 42, 38), 24, cracks=16, stain=0.70),
        "amber_a": sk.chitin((160, 88, 30), (212, 148, 76), (76, 34, 14), 5, cracks=14, crack=0.007, worn=0.35), "amber_b": sk.chitin((138, 62, 24), (190, 112, 58), (62, 24, 12), 15, cracks=14, crack=0.007, worn=0.35),
        "amber_c": sk.chitin((122, 98, 66), (170, 148, 112), (56, 40, 26), 25, cracks=22, worn=0.40),
        "dark": _shell((58, 31, 20), 6, cracks=10, worn=0.45), "seam": _soft(9, (206, 170, 112)), "soft": _soft(7, (176, 146, 112)), "hair": _shell((150, 124, 84), 11, cracks=0)},
        {"pale": ("pale_a", "pale_b", "pale_c"), "gut": ("gut_a", "gut_b", "gut_c"), "amber": ("amber_a", "amber_b", "amber_c")}),
    "cockroach": (cockroach, lambda: {
        "shell": _shell((78, 38, 22), 3, crack=0.013, cracks=18, worn=0.40, dust=0.34), "plate": _burnt(_shell((78, 38, 22), 13, crack=0.013, cracks=18, worn=0.40, dust=0.30), (176, 148, 112), 2),
        "shield": pronotum((84, 40, 22), (166, 122, 72), 4), "scar": sk.chitin((158, 128, 92), (204, 184, 148), (74, 44, 28), 16, cracks=26, worn=0.55, stain=0.75), "case": sk.membrane((104, 58, 28), (42, 20, 12), 5),
        "belly": sk.chitin((94, 60, 38), (150, 110, 74), (34, 17, 11), 6), "dark": _shell((46, 25, 17), 7, cracks=12, worn=0.45), "soft": _soft(8, (142, 104, 72)),
        "eye": sk.facets((22, 16, 16), (104, 92, 84), 5, across=30)}, {}),
    "rhinoceros": (rhinoceros, lambda: {
        # Black is its main colour (the owner, 31 December 2026): what is worn, dusty or broken shows its form.
        "shell": sk.chitin((24, 24, 28), (104, 104, 113), (7, 7, 9), 3, cracks=16, crack=0.012, worn=0.40), "shield": _sawdust(sk.chitin((23, 23, 27), (92, 92, 100), (7, 7, 9), 5, cracks=30, crack=0.013, worn=0.36), 5, 0.40),
        "wingcase": _grooved((29, 29, 34), (98, 98, 107), (8, 8, 10), 4), "horn": sk.chitin((18, 18, 21), (104, 102, 104), (6, 6, 7), 6, worn=0.46, cracks=12), "belly": sk.chitin((44, 40, 39), (92, 84, 78), (14, 12, 12), 7),
        "dark": _shell((15, 15, 17), 8, cracks=26, worn=0.30, dust=0.16), "soft": _soft(9, (74, 62, 56)), "hair": sk.chitin((120, 64, 28), (176, 112, 58), (54, 26, 12), 11, cracks=0), "scar": sk.chitin((112, 88, 66), (176, 148, 116), (40, 26, 18), 16, cracks=26, worn=0.55, stain=0.75),
        "fungus": sk.chitin((158, 128, 88), (212, 190, 148), (92, 64, 40), 12, cracks=0, stain=0.7), "steel": sk.chitin((92, 74, 62), (134, 122, 112), (58, 32, 18), 13, cracks=0, pits=0.7, stain=0.85),
        "eye": sk.facets((18, 14, 14), (108, 96, 86), 9), "wing": sk.membrane((112, 78, 44), (48, 28, 16), 14)}, {}),
    "mantis": (mantis, lambda: {
        "shell": sk.chitin((104, 116, 54), (170, 172, 104), (54, 46, 24), 3, stain=0.7), "belly": sk.chitin((128, 122, 70), (186, 174, 112), (66, 48, 28), 4), "case": sk.membrane((98, 108, 52), (54, 48, 26), 5),
        "dark": sk.chitin((60, 44, 28), (126, 100, 64), (22, 15, 10), 6), "soft": _soft(7, (156, 146, 96)), "eye": sk.facets((150, 150, 88), (214, 210, 150), 8)}, {}),
    "butterfly": (butterfly, lambda: {
        "fur": sk.chitin((74, 66, 62), (138, 128, 120), (30, 25, 25), 3, cracks=0), "hair": sk.chitin((112, 100, 92), (170, 160, 148), (54, 46, 44), 4, cracks=0), "belly": sk.chitin((86, 72, 62), (146, 130, 114), (36, 28, 25), 5),
        "dark": _shell((40, 33, 29), 6, worn=0.36), "soft": _soft(7, (142, 124, 108)), "eye": sk.facets((26, 20, 26), (116, 108, 122), 9, across=34), "wing": _dusty()}, {}),
}


def sculpt(kind):
    body = Body()
    KINDS[kind][0](body)
    return body


def texture_path(kind, name):
    return f"textures/datum/bug_{kind}_{name}.png"


# ---------------------------------------------------------------- what is kept

def packed(body):
    """The pieces with their points shared, as whole numbers: positions in
    hundredths of a millimetre, normals in thousandths, texture coordinates in
    ten-thousandths."""
    out = []
    for bone, looks, m in body.pieces:
        for mat, tris in m.groups.items():
            index, points, faces = {}, [], []
            for pts, n, uv in tris:
                face = []
                for p, q, t in zip(pts, mk.corner_normals(n), uv):
                    key = tuple(int(round(v * 1e5)) for v in p) + tuple(int(round(v * 1e3)) for v in q) + tuple(int(round(v * 1e4)) for v in t)
                    if key not in index:
                        index[key] = len(points)
                        points.append(key)
                    face.append(index[key])
                if len({points[i][:3] for i in face}) == 3:
                    faces.append(face)
            out.append({"bone": bone, "looks": list(looks), "material": mat, "points": [list(p) for p in points], "faces": faces})
    return out


def same(a, b):
    """Two results of packed(), the last digits aside (numpy's differ between processors)."""
    if len(a) != len(b):
        return False
    for p, q in zip(a, b):
        if any(p[k] != q[k] for k in ("bone", "looks", "material")) or abs(len(p["faces"]) - len(q["faces"])) > 2:
            return False
        x, y = (np.array([r["points"][i][:3] for f in r["faces"] for i in f]).reshape(-1, 3) for r in (p, q))
        if len(x) != len(y) or (np.abs(x - y).max() if len(x) else 0) > 2:
            return False
    return True


def build(kind):
    _, colours, looks = KINDS[kind]
    return {"looks": looks, "pieces": packed(sculpt(kind))}, {n: sk.to_rgb(sk.dead(img, 0.68, 0.88)) for n, img in colours().items()}


def main():
    from PIL import Image
    args = sys.argv[1:]
    if args[:1] == ["--preview"]:
        sheet(args[2:] or list(KINDS)).save(args[1])
        return 0
    check = "--check" in args
    bad = 0
    os.makedirs(KEPT, exist_ok=True)
    for kind in [a for a in args if a != "--check"] or list(KINDS):
        mesh, textures = build(kind)
        path = os.path.join(KEPT, kind + ".json")
        if check:
            with open(path, encoding="utf-8") as f:
                kept = json.load(f)
            wrong = [] if same(mesh["pieces"], kept["pieces"]) and json.loads(json.dumps(mesh["looks"])) == kept["looks"] else ["the mesh"]
            for n, img in textures.items():
                old = np.asarray(Image.open(os.path.join(ROOT, "content", texture_path(kind, n))).convert("RGB")).astype(int)
                if old.shape != img.shape or (np.abs(old - img.astype(int)) > 2).mean() > 0.001:
                    wrong.append(n)
            print(f"gen_bugs: {kind}:", "matches" if not wrong else "differs: " + ", ".join(wrong))
            bad += bool(wrong)
            continue
        with open(path, "w", encoding="utf-8") as f:
            f.write('{"looks":' + json.dumps(mesh["looks"]) + ',"pieces":[\n' + ",\n".join(json.dumps(p, separators=(",", ":")) for p in mesh["pieces"]) + "\n]}\n")
        for n, img in textures.items():
            Image.fromarray(img).save(os.path.join(ROOT, "content", texture_path(kind, n)), optimize=True)
        for look in range(3):
            mine = [p for p in mesh["pieces"] if look in p["looks"]]
            print(f"gen_bugs: {kind} {'abc'[look]}: {sum(len(p['faces']) for p in mine)} triangles, {sum(len(p['points']) for p in mine)} points")
    return 1 if bad else 0


def sheet(kinds):
    """A quick look at each kind's three looks and a few of its poses."""
    from PIL import Image

    import types

    import gen_creature
    import gen_cricket
    import gen_upright as U
    import gen_winged
    rigs = {"ant": gen_creature, "wasp": gen_winged, "cricket": types.SimpleNamespace(**{**vars(gen_cricket), "attack": lambda t: gen_cricket.leap(0.3)})}
    for kind, k in U.KINDS.items():
        rigs[kind] = types.SimpleNamespace(skeleton=lambda kind=kind: U.skeleton(kind), idle=k["idle"], run=lambda t, k=k: k["run"][1](t, 0.0), attack=k["attack"], death=k["death"])
    w, h = 420, 560
    out = Image.new("RGB", (w * 7, h * len(kinds)))
    for row, kind in enumerate(kinds):
        body, g = sculpt(kind), rigs[kind]
        textures = {n: img.reshape(-1, 3).mean(0) for n, img in KINDS[kind][1]().items()}
        for k, (look, pose, yaw) in enumerate(((0, g.idle(0), 32), (1, g.idle(0.6), 32), (2, g.idle(1.55), 32), (0, g.idle(0), 150), (1, g.run(0.15), 90), (0, g.attack(0.55), 60), (2, g.death(1.8), 60))):
            colours = {m: textures[KINDS[kind][2].get(m, (m,) * 3)[look]] for m in {x for _, _, q in body.pieces for x in q.groups}}
            out.paste(sk.preview(body.mesh(look, g.skeleton().skin_matrices(pose)), colours, (w, h), 2.6, yaw), (w * k, h * row))
    return out


if __name__ == "__main__":
    sys.exit(main())
