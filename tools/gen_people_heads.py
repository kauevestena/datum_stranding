"""The heads of the game's other people (C6.5): sculpted as Kauê's was
(tools/clip_face.py) and wrapped by the same tool (tools/gen_kaue_head.py) in
a mesh light enough to be drawn live, with their skin, lines, brows, eyes and
headcloth baked into one texture. Their figures (tools/gen_people.py) wear them.

Dalva (specs/orchard.md#the-outsider): in her sixties, brown skin lined by the
sun, thin grey brows, heavy lids, a narrow jaw, a faded blue headscarf with
small pale flowers tied under her chin.

The people of the lower quarter (specs/breach.md#the-people) share two heads,
seen at night and on the run: a man in a knitted cap with a grey moustache and
a woman in a plain ochre headscarf. None of them is a real person.

Usage: python3 tools/gen_people_heads.py [NAME ...] [--check]
"""
import functools
import os
import sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import clip_face as cf  # noqa: E402
import gen_kaue_head as gk  # noqa: E402
from clip_face import ball, bump, carve, join, line, rod, smooth, v  # noqa: E402
from gen_clip import fbm, noise  # noqa: E402

F = np.float32


class Old(cf.Face):
    """An old woman's face on the same frame: finer bones, the flesh fallen."""

    def lips(self, q, j):
        w = self.wide / 0.0240
        up = ball(q, (0.0084 * w, 0.0935, 1.6222), (0.0136 * w, 0.0056, 0.0025), (0, 9, -9))
        up = join(up, ball(q, (0, 0.0952, 1.6220), (0.0056, 0.0049, 0.0020)), 0.003)
        low = ball(j, (0, 0.0932, 1.6146), (0.0172 * w, 0.0066, 0.0036))
        return up, low

    def sdf(self, p):
        q = self.fold(p)
        j = q
        d = ball(q, (0, -0.012, 1.720), (0.0745, 0.0930, 0.0780))                       # the skull
        d = join(d, ball(q, (0, 0.034, 1.730), (0.0600, 0.0530, 0.0440)), 0.025)         # the forehead
        d = join(d, ball(q, (0, 0.026, 1.668), (0.0560, 0.0560, 0.0550)), 0.025)
        d = join(d, rod(q, (0, -0.012, 1.64), (0, -0.028, 1.50), 0.0440, 0.0470), 0.020)     # the neck
        d = join(d, ball(j, (0, 0.022, 1.619), (0.0460, 0.0560, 0.0325)), 0.022)         # the jaw
        d = join(d, ball(j, (0.0060, 0.0735, 1.5925), (0.0125, 0.0135, 0.0110)), 0.015)       # the chin
        d = join(d, ball(j, (0, 0.0420, 1.5920), (0.0380, 0.0420, 0.0180)), 0.022)
        d = join(d, ball(j, (0.0350, 0.0470, 1.6095), (0.0110, 0.0180, 0.0140)), 0.026)       # the jowls
        d = join(d, ball(q, (0.0450, 0.0450, 1.6720), (0.0180, 0.0210, 0.0125), (0, 14, -28)), 0.026)   # the cheekbone
        d = join(d, ball(q, (0.0335, 0.0625, 1.6480), (0.0165, 0.0155, 0.0180)), 0.018)
        d = carve(d, ball(q, (0.0840, 0.0670, 1.6380), (0.0230, 0.0300, 0.0190), (0, 0, -20)), 0.030)    # the hollow under it
        d = carve(d, ball(q, (0.0870, 0.0580, 1.7230), (0.0220, 0.0270, 0.0210)), 0.020)      # the temple
        d = join(d, ball(q, (0.0060, 0.0745, 1.6290), (0.0235, 0.0185, 0.0165)), 0.012)       # over the teeth
        d = join(d, rod(q, (0.0100, 0.0815, 1.7085), (0.0460, 0.0640, 1.7110), 0.0064, 0.0056), 0.014)
        d = carve(d, ball(q, (0.0315, 0.0945, 1.6900), (0.0190, 0.0195, 0.0120), (0, 0, -14)), 0.012)
        shell, opening = self.lids(q)
        d = join(d, shell, 0.0045)
        d = join(d, ball(q, (0.0360, 0.0755, 1.6995), (0.0175, 0.0068, 0.0046), (0, 14, -17)), 0.0060)   # the lids' heavy fold
        d = join(d, ball(q, (0.0300, 0.0735, 1.6765), (0.0140, 0.0056, 0.0048), (0, 6, -14)), 0.0070)       # the bags under them
        d = np.where(q[..., 1] > cf.EYE[1], carve(d, opening, 0.0012), d)
        n = rod(q, (0, 0.0815, 1.7010), (0, 0.1030, 1.6630), 0.0066, 0.0082)                  # the nose, its bridge a little high
        n = join(n, ball(q, (0, 0.0880, 1.6880), (0.0058, 0.0085, 0.0090)), 0.0060)
        n = join(n, ball(q, (0, 0.1055, 1.6530), (0.0098, 0.0098, 0.0084)), 0.0080)
        n = join(n, ball(q, (0.0122, 0.0935, 1.6505), (0.0062, 0.0110, 0.0066), (0, 0, 14)), 0.0080)
        n = carve(n, ball(q, (0.0074, 0.1000, 1.6430), (0.0034, 0.0062, 0.0038), (0, 0, 18)), 0.0022)
        d = join(d, n, 0.0080)
        d = carve(d, rod(q, (0, 0.1020, 1.6400), (0, 0.1030, 1.6300), 0.0020, 0.0024), 0.0060)
        up, low = self.lips(q, j)
        d = join(d, np.minimum(up, low), 0.0075)
        mz, mh = self.gap()
        corner = 0.0030 * (q[..., 0] / 0.024) ** 2                                         # the corners turned down
        m = q + np.stack([np.zeros_like(corner), np.zeros_like(corner), corner], -1)
        return carve(d, ball(m, (0, 0.0965, mz), (self.wide * 0.94, 0.0330, mh)), 0.0014)

    def crop(self, q):
        """The grey hair at the headscarf's edge, combed back."""
        a, y, z = q[..., 0], q[..., 1], q[..., 2]
        front = line(a, [0, 0.020, 0.036, 0.048, 0.058, 0.066, 0.08], [1.7285, 1.7300, 1.7275, 1.7190, 1.7050, 1.6900, 1.6780])
        return smooth(-0.0040, 0.0060, z - front) * smooth(0.0, 0.03, y)

    def beard(self, q, j):
        return np.zeros_like(q[..., 0])

    def brow(self, q):
        a, z = q[..., 0], q[..., 2]
        mid = line(a, [0.010, 0.022, 0.036, 0.047, 0.056], [1.7095, 1.7125, 1.7150, 1.7135, 1.7065])
        half = line(a, [0.010, 0.018, 0.034, 0.054], [0.0022, 0.0028, 0.0022, 0.0010])
        return 0.75 * smooth(half + 0.0022, half - 0.0022, np.abs(z - mid)) * smooth(0.0090, 0.0165, a) * smooth(0.0560, 0.0440, a) * smooth(0.04, 0.06, q[..., 1])

    def relief(self, p):
        q = self.fold(p)
        a, y, z = q[..., 0], q[..., 1], q[..., 2]
        x = p[..., 0]
        h = np.zeros_like(a)
        wander = 0.0026 * (self.noise(x * 55, z * 6 + 3, 171) - 0.5)
        for at, deep in ((1.7170, 0.6), (1.7225, 0.9), (1.7280, 0.8)):                          # across the forehead
            here = z - at - wander - 0.0020 * np.cos(x * 62)
            h -= deep * 0.00062 * bump(here, 0, 0.00105) * smooth(0.052, 0.028, a) * (0.45 + 0.9 * self.noise(x * 60 + at * 900, at * 50, 172))
        for at in (0.0044, 0.0085):                                                                          # between the brows
            h -= 0.00040 * bump(a - at - 0.10 * (z - 1.71), 0, 0.0010) * smooth(1.698, 1.704, z) * smooth(1.722, 1.710, z)
        for k, tilt in enumerate((0.85, 0.42, 0.02, -0.36, -0.70)):                                             # crow's feet
            r = a - 0.0480
            h -= 0.00052 * bump(z - 1.6895 - tilt * r - 0.0014 * (k - 2), 0, 0.0009) * smooth(0.0, 0.003, r) * smooth(0.021, 0.008, r)
        for at, deep, reach in ((1.6720, 0.00046, 0.014), (1.6680, 0.00034, 0.013), (1.6635, 0.00026, 0.012)):       # below the bags
            h -= deep * bump(z - at + 0.30 * (a - 0.030) - 14 * (a - 0.030) ** 2, 0, 0.0010) * smooth(reach + 0.004, reach - 0.004, np.abs(a - 0.031))
        h -= 0.00190 * bump(a - 0.0200 - 0.55 * (1.6560 - z) + 6 * (1.6560 - z) ** 2, 0, 0.0021) * smooth(1.614, 1.630, z) * smooth(1.662, 1.652, z)   # nose to mouth
        h -= 0.00120 * bump(a - 0.0235 - 0.10 * (1.6150 - z), 0, 0.0019) * smooth(1.590, 1.600, z) * smooth(1.618, 1.610, z) * smooth(0.05, 0.07, y)   # mouth to chin
        for k in range(3):                                                                                  # down the cheeks
            h -= 0.00036 * bump(a - 0.0420 - 0.0060 * k - 0.35 * (1.6500 - z), 0, 0.0011) * smooth(1.612, 1.626, z) * smooth(1.664, 1.650, z) * (0.4 + self.noise(x * 20 + k, z * 70, 173))
        lips = smooth(0.0022, 0.0004, np.minimum(*self.lips(q, q)))
        around = smooth(0.0120, 0.0040, np.abs(z - 1.6190)) * smooth(0.0230, 0.0150, a) * smooth(0.075, 0.085, y)
        h -= (0.00012 * lips + 0.00034 * around) * self.fbm(x * 560, z * 60, 174, 2)                          # fine ones round the lips
        rough = self.fbm(x * 330 + y * 170, z * 330, 175, 3) - 0.5
        lumps = self.fbm(x * 95 + y * 60, z * 95, 176, 3) - 0.5
        crop, brow = self.crop(q), self.brow(q)
        bare = 1 - np.clip(crop + brow, 0, 1)
        h += bare * (1 - 0.7 * lips) * (0.00036 * rough + 0.00080 * lumps)
        h += crop * 0.0010 * (self.fbm(x * 520, z * 160 + y * 160, 177, 2) - 0.5)
        h += brow * (0.0003 + 0.0008 * (self.fbm(a * 260 + z * 480, z * 700 - a * 420, 178, 2) - 0.5))
        return h

    def colour(self, p):
        q = self.fold(p)
        a, y, z, x = q[..., 0], q[..., 1], q[..., 2], p[..., 0]
        crop, brow = self.crop(q), self.brow(q)
        patch = self.fbm(x * 42 + 14, z * 42 + y * 20, 181, 4) - 0.5
        spots = smooth(0.74, 0.86, self.noise(x * 120 + 7, z * 120 + y * 60, 182))
        c = v(0.440, 0.275, 0.190) * (1 + 0.40 * patch)[..., None]
        red = 0.55 * bump(a, 0, 0.020) * bump(z, 1.653, 0.015) * smooth(0.085, 0.10, y) + 0.50 * bump(a, 0.044, 0.016) * bump(z, 1.662, 0.013)
        c = c * (1 + red[..., None] * v(0.16, -0.10, -0.12))
        shade = 0.42 * bump(a, 0.030, 0.019) * bump(z, 1.6860, 0.0125) * smooth(0.04, 0.06, y)
        c = c * (1 - shade[..., None] * v(0.75, 0.95, 0.95)) * (1 - 0.22 * spots * smooth(0.02, 0.05, y) * smooth(0.012, 0.030, a))[..., None]
        up, low = self.lips(q, q)
        lip = smooth(0.0018, 0.0002, np.minimum(up, low)) * smooth(0.080, 0.090, y)
        c = c * (1 - lip[..., None]) + v(0.330, 0.170, 0.138) * (0.9 + 0.35 * patch)[..., None] * lip[..., None]
        lash = smooth(0.0013, 0.0001, self.lids(q)[1]) * smooth(0.070, 0.074, y) * smooth(cf.EYE[2] - 0.0035, cf.EYE[2] + 0.0015, z)
        c = c * (1 - 0.60 * lash)[..., None]
        strand = self.fbm(x * 620, z * 160 + y * 160, 177, 2)
        fine = self.fbm(a * 260 + z * 480, z * 700 - a * 420, 178, 2)
        dark, silver = v(0.215, 0.200, 0.185), v(0.40, 0.385, 0.365)
        for cover, lie, most in ((crop, strand, 0.95), (brow, fine, 0.70)):
            k = most * smooth(0.16, 0.86, cover * (0.45 + 1.1 * lie))
            hairs = dark + (silver - dark) * smooth(0.30, 0.62, lie)[..., None]
            c = c * (1 - k[..., None]) + hairs * (0.75 + 0.5 * lie)[..., None] * k[..., None]
        return c, np.zeros_like(a), lip


class Young(Old):
    """A woman of thirty or so on the same frame: the flesh full, few lines."""

    def lips(self, q, j):
        w = self.wide / 0.0240
        up = ball(q, (0.0084 * w, 0.0950, 1.6226), (0.0138 * w, 0.0060, 0.0031), (0, 9, -9))
        up = join(up, ball(q, (0, 0.0968, 1.6224), (0.0058, 0.0054, 0.0027)), 0.003)
        low = ball(j, (0, 0.0950, 1.6138), (0.0178 * w, 0.0074, 0.0046))
        return up, low

    def sdf(self, p):
        q = self.fold(p)
        d = ball(q, (0, -0.012, 1.720), (0.0745, 0.0930, 0.0780))                       # the skull
        d = join(d, ball(q, (0, 0.034, 1.730), (0.0600, 0.0540, 0.0450)), 0.025)         # the forehead
        d = join(d, ball(q, (0, 0.026, 1.668), (0.0570, 0.0570, 0.0560)), 0.025)
        d = join(d, rod(q, (0, -0.012, 1.64), (0, -0.028, 1.50), 0.0450, 0.0480), 0.020)     # the neck
        d = join(d, ball(q, (0, 0.024, 1.620), (0.0480, 0.0570, 0.0330)), 0.024)         # the jaw
        d = join(d, ball(q, (0, 0.0760, 1.5930), (0.0170, 0.0140, 0.0115)), 0.017)           # the chin
        d = join(d, ball(q, (0, 0.0420, 1.5930), (0.0380, 0.0420, 0.0170)), 0.022)
        d = join(d, ball(q, (0.0440, 0.0470, 1.6690), (0.0200, 0.0225, 0.0165), (0, 14, -28)), 0.026)   # the cheeks
        d = join(d, ball(q, (0.0340, 0.0640, 1.6470), (0.0195, 0.0175, 0.0210)), 0.020)
        d = carve(d, ball(q, (0.0880, 0.0580, 1.7230), (0.0210, 0.0260, 0.0200)), 0.020)      # the temple
        d = join(d, ball(q, (0.0060, 0.0755, 1.6290), (0.0240, 0.0190, 0.0170)), 0.012)       # over the teeth
        d = join(d, rod(q, (0.0100, 0.0805, 1.7090), (0.0460, 0.0635, 1.7120), 0.0058, 0.0052), 0.014)
        d = carve(d, ball(q, (0.0315, 0.0945, 1.6900), (0.0190, 0.0190, 0.0118), (0, 0, -14)), 0.012)
        shell, opening = self.lids(q)
        d = join(d, shell, 0.0045)
        d = join(d, ball(q, (0.0350, 0.0750, 1.7015), (0.0165, 0.0062, 0.0036), (0, 10, -17)), 0.0060)   # the lids' fold
        d = np.where(q[..., 1] > cf.EYE[1], carve(d, opening, 0.0012), d)
        n = rod(q, (0, 0.0805, 1.7010), (0, 0.1000, 1.6620), 0.0066, 0.0082)                  # the nose
        n = join(n, ball(q, (0, 0.1025, 1.6555), (0.0100, 0.0096, 0.0084)), 0.0080)
        n = join(n, ball(q, (0.0120, 0.0925, 1.6520), (0.0060, 0.0105, 0.0062), (0, 0, 14)), 0.0080)
        n = carve(n, ball(q, (0.0072, 0.0985, 1.6448), (0.0032, 0.0060, 0.0036), (0, 0, 18)), 0.0022)
        d = join(d, n, 0.0080)
        d = carve(d, rod(q, (0, 0.1010, 1.6400), (0, 0.1025, 1.6310), 0.0022, 0.0026), 0.0060)
        up, low = self.lips(q, q)
        d = join(d, np.minimum(up, low), 0.0070)
        mz, mh = self.gap()
        return carve(d, ball(q, (0, 0.0975, mz), (self.wide * 0.94, 0.0330, mh)), 0.0014)

    def crop(self, q):
        a, y, z = q[..., 0], q[..., 1], q[..., 2]
        front = line(a, [0, 0.020, 0.036, 0.048, 0.058, 0.066, 0.08], [1.7265, 1.7285, 1.7255, 1.7160, 1.7010, 1.6860, 1.6740])
        return smooth(-0.0040, 0.0060, z - front) * smooth(0.0, 0.03, y)

    def brow(self, q):
        a, z = q[..., 0], q[..., 2]
        mid = line(a, [0.010, 0.022, 0.036, 0.047, 0.056], [1.7090, 1.7120, 1.7145, 1.7130, 1.7070])
        half = line(a, [0.010, 0.018, 0.034, 0.054], [0.0030, 0.0036, 0.0028, 0.0012])
        return smooth(half + 0.0022, half - 0.0022, np.abs(z - mid)) * smooth(0.0080, 0.0165, a) * smooth(0.0570, 0.0450, a) * smooth(0.04, 0.06, q[..., 1])

    def relief(self, p):
        q = self.fold(p)
        a, y, z, x = q[..., 0], q[..., 1], q[..., 2], p[..., 0]
        h = -0.00060 * bump(a - 0.0205 - 0.55 * (1.6560 - z) + 6 * (1.6560 - z) ** 2, 0, 0.0024) * smooth(1.620, 1.634, z) * smooth(1.662, 1.652, z)
        crop, brow = self.crop(q), self.brow(q)
        rough = self.fbm(x * 330 + y * 170, z * 330, 275, 3) - 0.5
        lumps = self.fbm(x * 95 + y * 60, z * 95, 276, 3) - 0.5
        h = h + (1 - np.clip(crop + brow, 0, 1)) * (0.00022 * rough + 0.00045 * lumps)
        h += crop * 0.0010 * (self.fbm(x * 520, z * 160 + y * 160, 277, 2) - 0.5)
        return h + brow * (0.0003 + 0.0008 * (self.fbm(a * 260 + z * 480, z * 700 - a * 420, 278, 2) - 0.5))

    HAIR = (0.050, 0.038, 0.030), (0.105, 0.078, 0.058)

    def colour(self, p):
        q = self.fold(p)
        a, y, z, x = q[..., 0], q[..., 1], q[..., 2], p[..., 0]
        crop, brow = self.crop(q), self.brow(q)
        patch = self.fbm(x * 42 + 24, z * 42 + y * 20, 281, 4) - 0.5
        c = v(0.440, 0.275, 0.190) * (1 + 0.24 * patch)[..., None]
        red = 0.40 * bump(a, 0, 0.018) * bump(z, 1.655, 0.014) * smooth(0.085, 0.10, y) + 0.60 * bump(a, 0.044, 0.018) * bump(z, 1.660, 0.015)
        c = c * (1 + red[..., None] * v(0.16, -0.10, -0.12))
        shade = 0.20 * bump(a, 0.030, 0.019) * bump(z, 1.6860, 0.0115) * smooth(0.04, 0.06, y)
        c = c * (1 - shade[..., None] * v(0.75, 0.95, 0.95))
        up, low = self.lips(q, q)
        lip = smooth(0.0018, 0.0002, np.minimum(up, low)) * smooth(0.080, 0.090, y)
        c = c * (1 - lip[..., None]) + v(0.340, 0.160, 0.130) * (0.9 + 0.35 * patch)[..., None] * lip[..., None]
        lash = smooth(0.0015, 0.0001, self.lids(q)[1]) * smooth(0.070, 0.074, y) * smooth(cf.EYE[2] - 0.0035, cf.EYE[2] + 0.0015, z)
        c = c * (1 - 0.78 * lash)[..., None]
        strand = self.fbm(x * 620, z * 160 + y * 160, 277, 2)
        fine = self.fbm(a * 260 + z * 480, z * 700 - a * 420, 278, 2)
        dark, light = v(*self.HAIR[0]), v(*self.HAIR[1])
        for cover, lie, most in ((crop, strand, 0.95), (brow, fine, 0.85)):
            k = most * smooth(0.16, 0.86, cover * (0.45 + 1.1 * lie))
            hairs = dark + (light - dark) * smooth(0.30, 0.62, lie)[..., None]
            c = c * (1 - k[..., None]) + hairs * k[..., None]
        return c, np.zeros_like(a), lip


class Man(cf.Face):
    """A man past fifty: Kauê's sculpture made another's, the face longer and
    softer, no beard but a grey moustache, the hair under his cap."""

    def fold(self, p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        # Narrower below, longer in the nose and the chin.
        k = 1 + 0.07 * smooth(1.70, 1.60, z)
        return np.stack([np.sqrt((x * k) ** 2 + 1e-8), y - 0.0030 * bump(z, 1.655, 0.014) * smooth(0.03, 0.0, np.abs(x)), z + 0.0040 * smooth(1.63, 1.59, z)], -1)

    def crop(self, q):
        return np.zeros_like(q[..., 0])

    def beard(self, q, j):
        a, y, z = q[..., 0], q[..., 1], q[..., 2]
        mid = 1.6315 - 8.0 * a * a
        return smooth(0.0086, 0.0040, np.abs(z - mid)) * smooth(0.0360, 0.0270, a) * smooth(0.06, 0.075, y)

    def colour(self, p):
        c, gloss, lip = super().colour(p)
        q = self.fold(p)
        # Kauê's black in the moustache and the brows goes grey, and his chin is a shade darker for the stubble.
        hair = np.clip(self.beard(q, q) + 0.7 * self.brow(q), 0, 1) * smooth(0.10, 0.04, c.max(-1))
        grey = v(0.235, 0.225, 0.210) * (0.6 + 0.8 * self.fbm(q[..., 0] * 700, q[..., 2] * 320, 291, 2))[..., None]
        c = c * (1 - 0.8 * hair)[..., None] + grey * (0.8 * hair)[..., None]
        stubble = 0.20 * smooth(1.640, 1.610, q[..., 2]) * smooth(1.55, 1.57, q[..., 2]) * smooth(0.0, 0.03, q[..., 1]) * (1 - lip)
        return c * (1 - stubble * (0.6 + 0.8 * self.noise(p[..., 0] * 900, p[..., 2] * 900, 292)))[..., None], gloss, lip


FACES = {"dalva": Old(noise, fbm, stern=0.10, lid=0.14), "townswoman": Young(noise, fbm, stern=0.0, lid=0.04),
         "townsman": Man(noise, fbm, stern=0.25, lid=0.10)}


# ---------------------------------------------------------------- Dalva's headscarf

def kerchief(p):
    """The headscarf over her hair and ears, open round the face and drawn
    together under the chin, a little fuller at the back."""
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    a, y, z = q[..., 0], q[..., 1], q[..., 2]
    d = ball(q, (0, -0.018, 1.716), (0.0850, 0.1010, 0.0880))
    d = join(d, ball(q, (0, -0.010, 1.655), (0.0790, 0.0840, 0.0800)), 0.030)
    d = join(d, ball(q, (0, 0.012, 1.600), (0.0600, 0.0660, 0.0460)), 0.030)
    # Folds run back from the brow and down to the knot.
    turn = np.arctan2(z - 1.665, a + 0.02)
    out = np.hypot(a, z - 1.665)
    folds = 0.0036 * (np.abs(((turn * 5.2 + 2.2 * noise(turn * 2.0 + 4, y * 9, 201)) % 1) - 0.5) * 2 - 0.5) * smooth(0.055, 0.085, out)
    egg = np.sqrt((a / (0.0600 - 0.10 * np.clip(1.668 - z, 0, 0.08))) ** 2 + ((z - 1.668) / np.where(z > 1.668, 0.0665, 0.0860)) ** 2)
    edge = (egg - 1) * 0.066
    folds = folds * np.where(y > 0, smooth(0.004, 0.030, edge), 1)
    d = d - folds - 0.0034 * (fbm(p[..., 0] * 26, z * 26 + y * 20, 202, 3) - 0.5) * np.where(y > 0, smooth(0.0, 0.020, edge), 1)
    # The face's opening, its edge a rolled hem.
    front = smooth(0.000, 0.022, y)
    hem = np.hypot(np.maximum(-edge - 0.0, 0) + np.maximum(edge - 0.005, 0), d) - 0.0022
    d = np.where(front > 0.5, np.maximum(d, -edge), d)
    return np.where(front > 0.5, join(d, hem, 0.003), d)


def under_chin(p):
    """The scarf's ends round her neck, and the knot under her chin."""
    x, y, z = p[..., 0], p[..., 1] + 0.006, p[..., 2]
    a, rho = np.arctan2(x, y), np.hypot(x, y * 0.95)
    d = np.full(x.shape, 1.0, F)
    for k, (at, big, small, tilt) in enumerate(((1.566, 0.0560, 0.0135, 0.05), (1.545, 0.0640, 0.0165, -0.08), (1.515, 0.0760, 0.0200, 0.05))):
        h = z - at - tilt * x - 0.004 * np.sin(a * 2 + 1.7 * k)
        fold = 0.0042 * (np.abs(((h / 0.0110 + 1.4 * noise(a * 1.7 + 9 * k, np.full_like(a, 3.0 * k), 203)) % 1) - 0.5) * 2 - 0.5)
        d = join(d, np.hypot(rho - big, h * 0.92) - small - fold, 0.0050)
    q = p
    knot = ball(q, (0.002, 0.0720, 1.5560), (0.0150, 0.0120, 0.0110), (0, 12, 0))
    ends = np.minimum(rod(q, (0.004, 0.0760, 1.5520), (0.0220, 0.0820, 1.5020), 0.0060, 0.0110),
                      rod(q, (0.000, 0.0760, 1.5520), (-0.0150, 0.0840, 1.5080), 0.0060, 0.0100))
    return join(d, join(knot, ends, 0.004), 0.004)


def cloth_colour(p):
    """Faded blue cotton, washed thin, with small pale flowers."""
    a = np.arctan2(p[..., 0], p[..., 1] + 0.01)
    s, t = a * 0.092, p[..., 2] + 0.35 * p[..., 1]
    weave = 0.5 + 0.5 * (fbm(a * 60, p[..., 2] * 900, 204, 2) - 0.5)
    worn = fbm(a * 5, p[..., 2] * 60, 205, 3)
    c = v(0.150, 0.215, 0.300) * (0.70 + 0.35 * weave + 0.7 * (worn - 0.35))[..., None]
    row = np.floor(t / 0.0150)
    u = s / 0.0165 + 0.5 * (row % 2)
    du, dt = (u % 1 - 0.5) * 0.0165, (t / 0.0150 % 1 - 0.5) * 0.0150
    keep = noise(np.floor(u) * 1.31 + 5, row * 1.73, 206) > 0.32
    r, w = np.hypot(du, dt), np.arctan2(dt, du)
    petals = smooth(0.0007, -0.0005, r - 0.0025 * (0.86 + 0.14 * np.cos(5 * w))) * keep
    heart = smooth(0.0011, 0.0006, r) * keep
    fade = 0.30 + 0.7 * worn
    c = c * (1 - 0.75 * (petals * fade)[..., None]) + v(0.56, 0.53, 0.46) * 0.75 * (petals * fade)[..., None]
    return c * (1 - heart[..., None]) + v(0.42, 0.27, 0.10) * heart[..., None]


def bare_dalva(p):
    face = FACES["dalva"]
    return np.minimum(face.sdf(p), gk.eyeball(p))


def surface_dalva(p):
    return np.minimum(bare_dalva(p), kerchief(p))


def head_dalva(p):
    face = FACES["dalva"]
    q = gk.straight_in(p, surface_dalva)
    cloth = kerchief(q) < bare_dalva(q)
    coarse, fine = gk.slope(surface_dalva, q, 0.0040), face.normal(q)
    c, _, _ = face.colour(q)
    c = gk.tone(c, (0.440, 0.275, 0.190), SKIN["dalva"], 0.80)
    a, z = np.abs(q[..., 0]), q[..., 2]
    mouth = smooth(0.0270, 0.0210, a) * smooth(1.6075, 1.6110, z) * smooth(1.6270, 1.6242, z) * smooth(0.078, 0.086, q[..., 1])
    sky = np.clip(face.open(q, coarse) - 0.55 * smooth(0.010, 0.0, kerchief(q)), 0.18, 1)
    c = gk.relit(c, coarse + (fine - coarse) * (1 - 0.85 * mouth)[..., None], coarse, sky + (0.86 - sky) * mouth, 0.62, 0.50)
    lip_line = 1.6181 - 0.0040 * (a / 0.024) ** 2
    c = c * (1 - 0.88 * mouth * bump(z, lip_line, 0.0021) - 0.12 * mouth * smooth(0, 0.0040, z - lip_line))[..., None]
    if cloth.any():
        w = q[cloth]
        f, g = gk.slope(kerchief, w, 0.0020), coarse[cloth]
        shut = 1.0
        for r, k in ((0.006, 0.5), (0.016, 0.45)):
            shut = shut - k * np.clip(r - kerchief(w + g * r), 0, r) / r
        c[cloth] = gk.relit(gk.tone(cloth_colour(w), (0.150, 0.215, 0.300), CLOTH["dalva"], 0.80), f, g, np.clip(shut, 0.1, 1), 0.45, 0.55)
    return eyes(c, p, q, face, cloth)


def eyes(c, p, q, face, cloth):
    """Her eyes under the lids' shade, with the sky's light in them, as Kauê's."""
    eye = (gk.eyeball(q) < face.sdf(q) - 0.0001) & ~cloth
    q = q[eye]
    side = np.sign(q[:, 0])[:, None]
    at = cf.EYE.astype(F) * np.concatenate([side, np.ones_like(side), np.ones_like(side)], 1) + np.concatenate([0 * side, 0 * side, -0.008 * F(cf.EYE[0]) * side], 1)
    n = q - at
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    e = np.zeros((len(q), 3), F)
    for s in (-1, 1):
        k = side[:, 0] == s
        look = np.array([-0.03 * s, 1.0, -0.01])
        e[k] = face.eye(n[k], s, look / np.linalg.norm(look))
    e = np.maximum(e, 0) ** 0.72 * (0.35 + 0.65 * face.open(at + n * cf.EYE_R, n))[:, None]
    glint = smooth(0.0015, 0.0007, np.hypot(n[:, 0] * cf.EYE_R + 0.0024, n[:, 2] * cf.EYE_R - 0.0026))
    c[eye] = e + 0.32 * glint[:, None]
    return c


def neck_dalva(p):
    q = gk.onto(under_chin, p)
    coarse, fine = gk.slope(under_chin, q, 0.0060), gk.slope(under_chin, q, 0.0022)
    c = gk.tone(cloth_colour(q), (0.150, 0.215, 0.300), CLOTH["dalva"], 0.80)
    sky = 1.0
    for r, w in ((0.006, 0.5), (0.016, 0.45)):
        sky = sky - w * np.clip(r - under_chin(q + coarse * r), 0, r) / r
    return gk.relit(c, fine, coarse, np.clip(sky, 0.1, 1), 0.32, 0.55)


# ---------------------------------------------------------------- the lower quarter's

def cap(p):
    """A knitted cap pulled down over the ears, its brim turned up."""
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    a, y, z = q[..., 0], q[..., 1], q[..., 2]
    low = line(y, [-0.10, -0.03, 0.020, 0.055, 0.075, 0.12], [1.6420, 1.6480, 1.6560, 1.7000, 1.7230, 1.7290])
    d = ball(q, (0, -0.012, 1.7180), (0.0900, 0.1065, 0.0960))
    d = np.minimum(d, ball(q, (0, -0.010, 1.6800), (0.0895, 0.1030, 0.0900)))
    turn = np.arctan2(p[..., 0], y + 0.01)
    ribs = 0.0013 * np.abs(np.sin(turn * 34 + 1.2 * noise(turn * 2, z * 30, 301))) * smooth(1.815, 1.790, z)
    brim = 0.0050 * smooth(0.0300, 0.0260, z - low)
    d = d - ribs - brim - 0.0030 * (fbm(p[..., 0] * 24, z * 24 + y * 18, 302, 3) - 0.5)
    return np.maximum(d, low - z)


def plain(p):
    """An ochre headscarf's colour, woven and worn, with a darker border."""
    a = np.arctan2(p[..., 0], p[..., 1] + 0.01)
    weave = 0.5 + 0.5 * (fbm(a * 60, p[..., 2] * 900, 311, 2) - 0.5)
    worn = fbm(a * 5, p[..., 2] * 60, 312, 3)
    return v(0.330, 0.200, 0.080) * (0.72 + 0.35 * weave + 0.6 * (worn - 0.35))[..., None]


def knit(p):
    """Blue-grey wool, row upon row."""
    a = np.arctan2(p[..., 0], p[..., 1] + 0.01)
    rows = 0.5 + 0.5 * np.sin(p[..., 2] * 2100 + 1.5 * np.sin(a * 68))
    worn = fbm(a * 6, p[..., 2] * 40, 313, 3)
    return v(0.110, 0.135, 0.170) * (0.62 + 0.40 * rows + 0.7 * (worn - 0.35))[..., None]


# Head: its cloth, the cloth's colour and that colour's middle, the neck's cloth.
TOWN = {"townswoman": dict(cloth=kerchief, colour=plain, like=(0.330, 0.200, 0.080), neck=under_chin),
        "townsman": dict(cloth=cap, colour=knit, like=(0.110, 0.135, 0.170), neck=cf.scarf(noise, fbm))}


def bare_town(name, p):
    return np.minimum(FACES[name].sdf(p), gk.eyeball(p))


def surface_town(name, p):
    return np.minimum(bare_town(name, p), TOWN[name]["cloth"](p))


def cloth_town(name, f, q, fine, depth):
    """A cloth's colour where it is, its folds in shade."""
    t = TOWN[name]
    coarse, small = gk.slope(f, q, 0.0060), gk.slope(f, q, fine)
    shut = 1.0
    for r, k in ((0.006, 0.5), (0.016, 0.45)):
        shut = shut - k * np.clip(r - f(q + coarse * r), 0, r) / r
    return gk.relit(gk.tone(t["colour"](q), t["like"], CLOTH[name], 0.80), small, coarse, np.clip(shut, 0.1, 1), depth, 0.55)


def head_town(name, p):
    face, cover = FACES[name], TOWN[name]["cloth"]
    q = gk.straight_in(p, functools.partial(surface_town, name))
    cloth = cover(q) < bare_town(name, q)
    coarse, fine = gk.slope(functools.partial(surface_town, name), q, 0.0040), face.normal(q)
    c, _, _ = face.colour(q)
    c = gk.tone(c, (0.440, 0.275, 0.190) if name == "townswoman" else (0.415, 0.258, 0.176), SKIN[name], 0.80)
    a, z = np.abs(q[..., 0]), q[..., 2]
    mouth = smooth(0.0280, 0.0220, a) * smooth(1.6070, 1.6105, z) * smooth(1.6280, 1.6252, z) * smooth(0.078, 0.086, q[..., 1])
    sky = np.clip(face.open(q, coarse) - 0.55 * smooth(0.010, 0.0, cover(q)), 0.18, 1)
    c = gk.relit(c, coarse + (fine - coarse) * (1 - 0.85 * mouth)[..., None], coarse, sky + (0.86 - sky) * mouth, 0.55, 0.50)
    lip_line = 1.6181 - 0.0024 * (a / 0.024) ** 2
    c = c * (1 - 0.88 * mouth * bump(z, lip_line, 0.0021) - 0.12 * mouth * smooth(0, 0.0040, z - lip_line))[..., None]
    if cloth.any():
        c[cloth] = cloth_town(name, cover, q[cloth], 0.0020, 0.45)
    return eyes(c, p, q, face, cloth)


def neck_town(name, p):
    f = TOWN[name]["neck"]
    return cloth_town(name, f, gk.onto(f, p), 0.0022, 0.32)


# The skin and the cloth as the engine's textures (sRGB), which the figures' hands and clothes match.
SKIN = {"dalva": (160, 114, 84), "townswoman": (168, 120, 90), "townsman": (150, 108, 82)}
CLOTH = {"dalva": (92, 108, 128), "townswoman": (124, 92, 54), "townsman": (74, 84, 98)}
HEADS = {"dalva": dict(surface=surface_dalva, paint_head=head_dalva, scarf=under_chin, paint_scarf=neck_dalva, with_ears=False)}
HEADS.update({name: dict(surface=functools.partial(surface_town, name), paint_head=functools.partial(head_town, name), scarf=t["neck"],
                         paint_scarf=functools.partial(neck_town, name), with_ears=False) for name, t in TOWN.items()})


def mesh_path(name):
    return os.path.join(ROOT, "tools", f"{name}_head.json")


def texture_path(name):
    return os.path.join(ROOT, "content", "textures", "datum", f"{name}_face.png")


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or list(HEADS)
    bad = 0
    for name in names:
        bad += gk.keep(f"gen_people_heads {name}", *gk.build(**HEADS[name]), mesh_path(name), texture_path(name), "--check" in sys.argv)
    return bad


if __name__ == "__main__":
    sys.exit(main())
