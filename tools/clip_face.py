"""Kauê's face in the flash drive's video (specs/watchpost.md#the-video): a head
sculpted as one signed-distance surface, in metres, for tools/gen_clip.py's
camera. The man is tools/gen_kaue.py's (his figure's head, far coarser):
forties, weathered brown skin, cropped black hair grey at the temples, a short
beard, low brows and heavy lids.

Face(...) is one moment of him: how far his jaw is down, how round his lips
are, how far his lids are shut, how stern he looks and where his eyes point.
draw(view, face, ...) puts him in the picture. The head's own frame has x to
his left, y forward and z up; `a` below is the distance from its middle plane.
"""
import math

import numpy as np

F = np.float32
LIFT = 0.008                                       # from this file's heights to gen_kaue's (eyes at 1.698)
EYE = np.array([0.0320, 0.0660, 1.6900])           # the left eyeball's centre
EYE_R, IRIS_R = 0.0125, 0.0059
HINGE = np.array([0.0, 0.004, 1.668])              # the jaw's joint, below the ears
OUTER = (np.array([0, 0.004, 1.688]), np.array([0.096, 0.130, 0.132]))   # everything lies in it


def v(*c):
    return np.array(c, F)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(x, c, w):
    return np.exp(-((x - c) / w) ** 2)


def join(a, b, k):
    """The nearer of two surfaces, run together over k metres."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def carve(a, b, k):
    """Surface a with b taken out of it, the edge rounded over k metres."""
    return -join(-a, b, k)


def ball(p, c, r, tilt=None):
    """About how far p is from an ellipsoid. tilt: degrees about x, y, z."""
    q = p - v(*c)
    if tilt:
        q = q @ turn(*tilt).astype(F)
    r = v(*r)
    m = q / r
    k0 = np.sqrt((m * m).sum(-1))
    m = m / r
    return k0 * (k0 - 1) / np.maximum(np.sqrt((m * m).sum(-1)), 1e-6)


def rod(p, a, b, ra, rb):
    a, b = v(*a), v(*b)
    ab = b - a
    u = np.clip(((p - a) @ ab) / float(ab @ ab), 0, 1)
    q = p - a - u[..., None] * ab
    return np.sqrt((q * q).sum(-1)) - (ra + (rb - ra) * u)


def turn(x=0.0, y=0.0, z=0.0):
    x, y, z = map(math.radians, (x, y, z))
    rx = np.array([[1, 0, 0], [0, math.cos(x), -math.sin(x)], [0, math.sin(x), math.cos(x)]])
    ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    rz = np.array([[math.cos(z), -math.sin(z), 0], [math.sin(z), math.cos(z), 0], [0, 0, 1]])
    return rz @ ry @ rx


def line(x, xs, ys):
    return np.interp(x, xs, ys).astype(F)


class Face:
    def __init__(self, noise, fbm, jaw=0.0, round_=0.0, lid=0.0, stern=0.0, look=(0.0, 0.0), smile=0.0):
        self.noise, self.fbm = noise, fbm
        self.jaw, self.round, self.lid, self.stern, self.look = jaw, round_, lid, stern, look
        self.r_jaw = turn(x=-7.5 * jaw).astype(F)
        self.wide = 0.0240 * (1 - 0.26 * round_) - 0.0015 * jaw
        self.fore = 0.0035 * round_

    # ------------------------------------------------------------ the shape

    def fold(self, p):
        """p with its left half on its right one, a little uneven as faces are."""
        x = p[..., 0] - 0.0011 * bump(p[..., 2], 1.676, 0.016) * smooth(0.06, 0.09, p[..., 1])      # a nose once broken
        z = p[..., 2] + 0.010 * p[..., 0] * smooth(0.0, 0.03, np.abs(p[..., 0])) * 0.8
        return np.stack([np.sqrt(x * x + 1e-8), p[..., 1], z], -1)

    def down(self, q):
        """Points as the lowered jaw sees them."""
        h = HINGE.astype(F)
        return (q - h) @ self.r_jaw + h

    def lips(self, q, j):
        f, w = self.fore, self.wide / 0.0240
        up = ball(q, (0.0088 * w, 0.0950 + f, 1.6228), (0.0148 * w, 0.0062, 0.0031), (0, 9, -9))
        up = join(up, ball(q, (0, 0.0968 + f, 1.6224), (0.0060, 0.0056, 0.0029)), 0.003)
        low = ball(j, (0, 0.0946 + f, 1.6138), (0.0200 * w, 0.0074, 0.0041))
        return up, low

    def gap(self):
        """The middle and the half-height of the mouth's opening."""
        low = (np.array([0, 0.0958, 1.6186]) - HINGE) @ self.r_jaw.T + HINGE
        return (1.6190 + low[2]) / 2, max(0.0005, (1.6190 - low[2]) / 2 + 0.0004)

    def lids(self, q):
        """The lids over the eyeball, and the opening between them."""
        e = q - EYE.astype(F)
        x = e[..., 0]
        u = np.clip(1 - (x / 0.0152) ** 2, 0, 1)
        slope = -0.055 * x
        shut = self.lid
        hi = (0.0049 - 0.0009 * self.stern) * (1 - shut) - 0.0046 * shut
        top = hi * u ** 0.62 + slope + 0.0006 * bump(x, -0.004, 0.006)
        low = -0.0050 * u ** 0.75 + slope
        return ball(q, EYE, (EYE_R + 0.0014,) * 3), np.maximum(np.maximum(e[..., 2] - top, low - e[..., 2]), np.abs(x) - 0.0152)

    def sdf(self, p):
        q = self.fold(p)
        j = self.down(q)
        s = self.stern
        d = ball(q, (0, -0.012, 1.722), (0.0775, 0.0960, 0.0800))                       # the skull
        d = join(d, ball(q, (0, 0.032, 1.732), (0.0640, 0.0560, 0.0440)), 0.025)         # the forehead
        d = join(d, ball(q, (0, 0.026, 1.668), (0.0590, 0.0580, 0.0560)), 0.025)
        d = join(d, rod(q, (0, -0.012, 1.64), (0, -0.030, 1.50), 0.0520, 0.0560), 0.020)     # the neck
        d = join(d, ball(j, (0, 0.024, 1.616), (0.0560, 0.0590, 0.0345)), 0.022)         # the jaw
        d = join(d, ball(j, (0.0540, 0.000, 1.628), (0.0160, 0.0260, 0.0240)), 0.022)
        d = join(d, ball(j, (0.0100, 0.0760, 1.5900), (0.0170, 0.0165, 0.0130)), 0.016)       # the chin
        d = join(d, ball(j, (0, 0.0420, 1.5900), (0.0420, 0.0440, 0.0190)), 0.022)
        d = join(d, ball(q, (0.0505, 0.0450, 1.6735), (0.0210, 0.0240, 0.0125), (0, 14, -28)), 0.022)   # the cheekbone
        d = join(d, ball(q, (0.0345, 0.0630, 1.6480), (0.0185, 0.0170, 0.0200)), 0.018)
        d = carve(d, ball(q, (0.0860, 0.0640, 1.6430), (0.0220, 0.0320, 0.0190), (0, 0, -20)), 0.026)    # the hollow under it
        d = carve(d, ball(q, (0.0900, 0.0580, 1.7230), (0.0210, 0.0260, 0.0200)), 0.020)      # the temple
        d = join(d, ball(q, (0.0060, 0.0760, 1.6290), (0.0250, 0.0195, 0.0170)), 0.012)       # over the teeth
        # The brow's ridge, the sockets, the eyes in them.
        d = join(d, rod(q, (0.0100, 0.0830, 1.7090 - 0.0022 * s), (0.0490, 0.0630, 1.7110), 0.0082, 0.0070), 0.013)
        d = carve(d, ball(q, (0.0315, 0.0940, 1.6905), (0.0190, 0.0190, 0.0115), (0, 0, -14)), 0.011)
        shell, opening = self.lids(q)
        d = join(d, shell, 0.0045)
        d = join(d, ball(q, (0.0350, 0.0760, 1.7010 - 0.0016 * s - 0.0012 * self.lid), (0.0170, 0.0068, 0.0042), (0, 9, -17)), 0.0060)   # a heavy fold
        d = join(d, ball(q, (0.0300, 0.0735, 1.6775), (0.0135, 0.0052, 0.0040), (0, 6, -14)), 0.0080)       # tired under them
        d = np.where(q[..., 1] > EYE[1], carve(d, opening, 0.0012), d)
        # The nose: broad, its bridge flattened.
        n = rod(q, (0, 0.0810, 1.7020), (0, 0.1030, 1.6630), 0.0086, 0.0100)
        n = join(n, ball(q, (0, 0.1060, 1.6550), (0.0130, 0.0108, 0.0094)), 0.0080)
        n = join(n, ball(q, (0.0142, 0.0935, 1.6515), (0.0072, 0.0115, 0.0070), (0, 0, 14)), 0.0085)
        n = carve(n, ball(q, (0.0082, 0.1010, 1.6438), (0.0040, 0.0068, 0.0042), (0, 0, 18)), 0.0022)
        d = join(d, n, 0.0085)
        # The lips, and the mouth between them.
        d = carve(d, rod(q, (0, 0.1030, 1.6400), (0, 0.1045, 1.6300), 0.0024, 0.0030), 0.0060)
        up, low = self.lips(q, j)
        d = join(d, np.minimum(up, low), 0.0065)
        mz, mh = self.gap()
        corner = 0.0016 * (q[..., 0] / 0.024) ** 2 * (0.7 + 0.8 * s)
        m = q + np.stack([np.zeros_like(corner), np.zeros_like(corner), corner], -1)
        d = carve(d, ball(m, (0, 0.0980, mz), (self.wide, 0.0330, mh)), 0.0014)
        # The beard and the hair stand off the skin.
        off = np.maximum(0.0030 * self.crop(q), 0.0022 * self.beard(q, j))
        d = d - np.where(q[..., 2] > 1.55, off, 0)
        # The ears.
        ear = ball(q, (0.0770, -0.0060, 1.6830), (0.0050, 0.0160, 0.0290), (12, 10, 26))
        ear = carve(ear, ball(q, (0.0835, 0.0010, 1.6860), (0.0062, 0.0095, 0.0190), (12, 10, 26)), 0.0040)
        return join(d, ear, 0.0060)

    # ------------------------------------------------------------ where he is what

    def crop(self, q):
        """His cropped hair, 0 to 1."""
        a, y, z = q[..., 0], q[..., 1], q[..., 2]
        front = line(a, [0, 0.018, 0.034, 0.046, 0.056, 0.066, 0.08], [1.7630, 1.7640, 1.7715, 1.7660, 1.7530, 1.7340, 1.7180])
        side = line(z, [1.640, 1.668, 1.700, 1.722, 1.740, 1.760], [-0.034, 0.012, 0.018, 0.034, 0.030, 0.040])
        top = smooth(-0.0045, 0.0055, z - front)
        ear = ball(q, (0.0790, -0.0060, 1.6830), (0.0070, 0.0165, 0.0295), (12, 10, 26))
        return np.maximum(top, smooth(0.0005, 0.0045, ear) * smooth(0.0055, -0.0055, y - side) * smooth(0.046, 0.058, a + 9 * np.maximum(0, -y)) * smooth(1.625, 1.645, z))

    def beard(self, q, j):
        a, y, z = q[..., 0], q[..., 1], j[..., 2]
        edge = line(a, [0, 0.008, 0.016, 0.026, 0.040, 0.052, 0.061, 0.068, 0.075], [1.6050, 1.6060, 1.6110, 1.6260, 1.6300, 1.6400, 1.6560, 1.6800, 1.7000])
        full = smooth(0.0060, -0.0060, z - edge) * smooth(-0.006, 0.012, y) * (0.45 * smooth(1.545, 1.560, z) + 0.55 * smooth(1.572, 1.592, z))
        z = q[..., 2]
        mid = 1.6335 - 9.0 * a * a
        lip = smooth(0.0066, 0.0030, np.abs(z - mid)) * smooth(0.0345, 0.0250, a) * smooth(0.06, 0.075, y)
        return np.maximum(full, lip * (1 - 0.12 * bump(a, 0, 0.003)))

    def brow(self, q):
        a, z = q[..., 0], q[..., 2]
        mid = line(a, [0.008, 0.020, 0.036, 0.047, 0.059], [1.7100, 1.7125, 1.7150, 1.7145, 1.7085]) - 0.0045 * self.stern * smooth(0.034, 0.010, a)
        half = line(a, [0.008, 0.016, 0.034, 0.058], [0.0040, 0.0048, 0.0042, 0.0018])
        return smooth(half + 0.0026, half - 0.0030, np.abs(z - mid)) * smooth(0.0070, 0.0165, a) * smooth(0.0600, 0.0480, a) * smooth(0.04, 0.06, q[..., 1])

    def relief(self, p):
        """How far the skin stands up, in metres: lines, pores and hair."""
        q = self.fold(p)
        a, y, z, s = q[..., 0], q[..., 1], q[..., 2], self.stern
        j = self.down(q)
        beard, crop, brow = self.beard(q, j), self.crop(q), self.brow(q)
        x = p[..., 0]
        bare = 1 - np.clip(beard + crop + brow, 0, 1)
        wander = 0.0022 * (self.noise(x * 55, z * 6 + 3, 71) - 0.5)
        h = np.zeros_like(a)
        for at, deep in ((1.7335, 0.55), (1.7430, 0.75), (1.7525, 0.5)):                                     # across the forehead
            here = z - at - wander - 0.0022 * np.cos(x * 70)
            h -= deep * 0.00050 * bump(here, 0, 0.00110) * smooth(0.050, 0.026, a) * (0.45 + 0.9 * self.noise(x * 60 + at * 900, at * 50, 72))
        h -= (0.00018 + 0.00036 * s) * bump(a - 0.10 * (z - 1.71), 0.0062, 0.0011) * smooth(1.700, 1.706, z) * smooth(1.724, 1.712, z)   # between the brows
        for k, tilt in enumerate((0.55, 0.12, -0.32)):                                                     # crow's feet
            r = a - 0.0500
            h -= 0.00034 * bump(z - 1.6890 - tilt * r - 0.0018 * k + 0.0018, 0, 0.0009) * smooth(0.0, 0.003, r) * smooth(0.016, 0.006, r)
        for at, deep, reach in ((1.6715, 0.00036, 0.013), (1.6665, 0.00022, 0.011)):                         # below the bags
            h -= deep * bump(z - at + 0.30 * (a - 0.030) - 14 * (a - 0.030) ** 2, 0, 0.0011) * smooth(reach + 0.004, reach - 0.004, np.abs(a - 0.031))
        h -= 0.00130 * bump(a - 0.0215 - 0.52 * (1.6560 - z) + 6 * (1.6560 - z) ** 2, 0, 0.0023) * smooth(1.618, 1.632, z) * smooth(1.662, 1.652, z)   # nose to mouth
        lips = smooth(0.0022, 0.0004, np.minimum(*self.lips(q, j)))
        h -= 0.00016 * lips * self.fbm(x * 620, z * 110, 73, 2)
        rough = self.fbm(x * 330 + y * 170, z * 330, 74, 3) - 0.5
        lumps = self.fbm(x * 95 + y * 60, z * 95, 75, 3) - 0.5
        h += bare * (1 - 0.7 * lips) * (0.00034 * rough + 0.00075 * lumps)
        # Hair by its lie: the beard's down and out, the crop's back, the brows' outward.
        h += beard * 0.0010 * (self.fbm(x * 760 + 190 * z, z * 330 + y * 210, 76, 2) - 0.5)
        h += crop * 0.0012 * (self.fbm(x * 430, z * 260 + y * 260, 77, 2) - 0.5)
        h += brow * (0.0005 + 0.0014 * (self.fbm(a * 260 + z * 480, z * 700 - a * 420, 78, 2) - 0.5))
        return h

    def normal(self, p, relief=True):
        h = F(0.00045)
        def g(f):
            return np.stack([f(p + h * v(*k)) - f(p - h * v(*k)) for k in np.eye(3)], -1) / (2 * h)
        n = g(self.sdf)
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
        if relief:
            r = g(self.relief)
            n = n - (r - (r * n).sum(-1, keepdims=True) * n)
            n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
        return n

    def colour(self, p):
        """The skin's colour, and how far the light glances off it."""
        q = self.fold(p)
        a, y, z, x = q[..., 0], q[..., 1], q[..., 2], p[..., 0]
        j = self.down(q)
        beard, crop, brow = self.beard(q, j), self.crop(q), self.brow(q)
        patch = self.fbm(x * 42 + 4, z * 42 + y * 20, 81, 4) - 0.5
        spots = smooth(0.70, 0.86, self.noise(x * 210 + 7, z * 210 + y * 90, 82))
        c = v(0.415, 0.258, 0.176) * (1 + 0.42 * patch)[..., None]
        red = 0.75 * bump(a, 0, 0.022) * bump(z, 1.655, 0.017) * smooth(0.085, 0.10, y) + 0.45 * bump(a, 0.046, 0.017) * bump(z, 1.664, 0.014) + 0.8 * smooth(0.074, 0.080, a)
        c = c * (1 + red[..., None] * v(0.16, -0.10, -0.12))
        shade = 0.34 * bump(a, 0.030, 0.019) * bump(z, 1.6885, 0.0125) * smooth(0.04, 0.06, y) + 0.12 * smooth(1.745, 1.765, z)
        c = c * (1 - shade[..., None] * v(0.75, 0.95, 0.95)) * (1 - 0.07 * spots * smooth(0.02, 0.05, y))[..., None]
        up, low = self.lips(q, j)
        lip = smooth(0.0020, 0.0002, np.minimum(up, low)) * smooth(0.080, 0.090, y)
        c = c * (1 - lip[..., None]) + v(0.300, 0.158, 0.124) * (0.9 + 0.35 * patch)[..., None] * lip[..., None]
        lash = smooth(0.0015, 0.0001, self.lids(q)[1]) * smooth(0.070, 0.074, y) * smooth(EYE[2] - 0.0035, EYE[2] + 0.0015, z)
        c = c * (1 - 0.72 * lash)[..., None]
        # A scar through his right brow.
        scar = bump(x + 0.0405 - 0.35 * (z - 1.714), 0, 0.0010) * smooth(1.703, 1.707, z) * smooth(1.728, 1.723, z)
        # Hairs over the skin: dark, the greys among them, thinner at the edges.
        strand = self.fbm(x * 760 + 190 * z, z * 330 + y * 210, 76, 2)
        short = self.fbm(x * 430, z * 260 + y * 260, 77, 2)
        fine = self.fbm(a * 260 + z * 480, z * 700 - a * 420, 78, 2)
        grey = np.clip(smooth(0.052, 0.066, a) * smooth(1.752, 1.728, z) * crop * 0.85 + 0.34 * bump(a, 0.017, 0.010) * bump(j[..., 2], 1.590, 0.013) * beard + 0.12 * beard, 0, 1)
        black, silver = v(0.052, 0.041, 0.034), v(0.30, 0.285, 0.265)
        for cover, lie, most in ((beard, strand, 0.93), (crop, short, 0.97), (brow * (1 - 0.8 * scar), fine, 0.92)):
            k = most * smooth(0.16, 0.86, cover * (0.45 + 1.1 * lie))
            hairs = black + (silver - black) * (grey * smooth(0.42, 0.62, lie))[..., None]
            c = c * (1 - k[..., None]) + hairs * (0.75 + 0.6 * lie)[..., None] * k[..., None]
        hair = np.clip(beard + crop + brow, 0, 1)
        gloss = (0.34 + 0.30 * bump(a, 0, 0.022) * smooth(1.66, 1.70, z) + 0.45 * lip + 0.25 * bump(z, 1.655, 0.010) * bump(a, 0, 0.012)) * (1 - 0.75 * hair)
        return c, gloss, lip

    def eye(self, n, side, gaze):
        """The eyeball's colour where it faces n: side is -1 or 1, gaze where it looks."""
        rel = n - (n @ v(*gaze))[:, None] * v(*gaze)
        rr = np.sqrt((rel * rel).sum(-1)) * EYE_R * np.where(n @ v(*gaze) > 0, 1, 9)
        ang = np.arctan2(rel[:, 2], rel[:, 0])
        white = v(0.56, 0.50, 0.44) * (1 - 0.30 * smooth(0.006, 0.0125, np.abs(n[:, 0]) * EYE_R))[:, None]
        vein = smooth(0.60, 0.74, self.noise(ang * 9 + side, rr * 700, 91)) * smooth(0.0065, 0.010, rr)
        white = white * (1 - vein[:, None] * v(0.06, 0.34, 0.34))
        fibre = 0.72 + 0.6 * self.noise(ang * 13, rr * 420, 92)
        iris = v(0.165, 0.088, 0.044) * (fibre * (1.25 - 0.55 * smooth(0.0030, 0.0058, rr)))[:, None]
        iris = iris * (1 - 0.65 * smooth(IRIS_R - 0.0012, IRIS_R, rr))[:, None]
        k = smooth(IRIS_R + 0.0004, IRIS_R - 0.0004, rr)[:, None]
        return (white * (1 - k) + iris * k) * (1 - 0.95 * smooth(0.0026, 0.0021, rr))[:, None]

    # ------------------------------------------------------------ light

    def shadow(self, p, n, sun):
        """How much of the sun gets past his own face, 0 to 1."""
        out, t = np.ones(p.shape[:-1], F), 0.0028
        start = p + n * 0.0010
        for _ in range(13):
            d = self.sdf(start + v(*sun) * t)
            out = np.minimum(out, np.clip(0.5 + 6.5 * d / t, 0, 1))
            t *= 1.34
        return out

    def open(self, p, n):
        """How open the sky is over a point, 0 to 1."""
        lost, weight = 0.0, 1.0
        for r in (0.003, 0.008, 0.017, 0.032):
            lost = lost + weight * np.clip(r - self.sdf(p + n * r), 0, r) / r
            weight *= 0.75
        return np.clip(1 - 0.50 * lost, 0.25, 1)


SKY, SUN = v(0.40, 0.46, 0.50), v(1.75, 1.52, 1.22)


def light(c, n, ray, sun, up, seen, sky, gloss, blood=1.0):
    """Skin in a low sun and under a grey sky: the light's edge runs red."""
    k = n @ v(*sun)
    lit = np.stack([np.clip((k + w) / (1 + w), 0, 1) for w in (0.30 * blood + 0.02, 0.12 * blood + 0.02, 0.06 * blood + 0.02)], -1)
    past = seen[..., None] ** v(0.75, 1.0, 1.1)
    amb = (0.50 + 0.50 * (n @ v(*up)))[..., None] * SKY + v(0.075, 0.068, 0.055)
    # The red cloth under his chin throws some of the light back up.
    back = np.clip(-(n @ v(*up)), 0, 1)[..., None] * v(0.200, 0.085, 0.060) * (0.35 + 0.65 * sky[..., None])
    out = c * (SUN * lit * past + amb * sky[..., None] ** v(0.85, 1.0, 1.05) + back)
    half = v(*sun) - ray
    half /= np.linalg.norm(half, axis=-1, keepdims=True)
    nh, face = np.clip((n * half).sum(-1), 0, 1), np.clip(-(n * ray).sum(-1), 0, 1)
    fresnel = 0.04 + 0.96 * (1 - face) ** 5
    shine = (0.55 * nh ** 14 + 0.9 * nh ** 46) * np.clip(k * 4, 0, 1) * seen
    return out + (gloss * shine * 0.30)[..., None] * SUN * 0.6 + (np.minimum(fresnel, 0.45) * sky * 0.42 * np.minimum(1, gloss * 3))[..., None] * SKY


def march(f, o, d, t, far, steps, near=0.0004, pace=0.86):
    """Rays o + d t to the surface f = 0: (t, hit). Rays done drop out."""
    t, hit, live = t.copy(), np.zeros(t.shape, bool), np.arange(len(t))
    for _ in range(steps):
        s = f(o + d[live] * t[live][:, None])
        hit[live[s < near]] = True
        t[live] += np.clip(s, -0.004, 0.03) * pace
        live = live[(s >= near) & (t[live] < far[live])]
        if not len(live):
            break
    return t, hit


def cross(o, d, c, r):
    """Where rays enter and leave an ellipsoid; nan where they miss."""
    e, g = d / v(*r), (o - v(*c)) / v(*r)
    a, b = (e * e).sum(-1), (e * g).sum(-1)
    disc = b * b - a * ((g * g).sum(-1) - 1)
    root = np.sqrt(np.where(disc > 0, disc, np.nan))
    return (-b - root) / a, (-b + root) / a


def draw(view, face, r_head, pivot, breath, sun):
    """His head: r_head turns it about pivot, breath lifts it."""
    lift = np.array([0, 0, LIFT])
    move = pivot + [0, 0, breath]
    box = view.window(r_head @ (OUTER[0] + lift - pivot) + move, 0.150)
    if not box:
        return
    r = r_head.astype(F)
    d = view.d[box] @ r
    o = ((view.at - move) @ r_head + pivot - lift).astype(F)
    t0, t1 = cross(o, d, *OUTER)
    live = np.isfinite(t0)
    ray, start, far = d[live], np.maximum(t0[live], 0.02), t1[live]
    t, hit = march(face.sdf, o, ray, start, far, 90)
    key, up = (sun @ r_head).astype(F), (np.array([0, 0, 1.0]) @ r_head).astype(F)
    c = np.zeros((len(t), 3), F)
    p = o + ray[hit] * t[hit][:, None]
    n, smoothn = face.normal(p), face.normal(p, relief=False)
    seen, sky = face.shadow(p, smoothn, key), face.open(p, smoothn)
    base, gloss, lip = face.colour(p)
    mz, mh = face.gap()
    inside = (ball(p, (0, 0.0980, mz), (face.wide, 0.0330, mh)) < 0.0007) & (p[:, 1] < 0.0925) & (p[:, 1] > 0.05) & (mh > 0.0010)
    shade = light(base, n, ray[hit], key, up, seen, sky, gloss)
    c[hit] = np.where(inside[:, None], v(0.040, 0.018, 0.016) * (0.4 + sky)[:, None], shade)
    # The teeth, dim behind the upper lip.
    tt, _ = cross(o, ray, (0, 0.0745, 1.6235), (0.0215, 0.0165, 0.0062))
    show = np.isfinite(tt) & (tt < t) & (mh > 0.0012)
    if show.any():
        q = o + ray[show] * tt[show][:, None]
        between = np.abs(((q[:, 0] / 0.0076) % 1) - 0.5) > 0.44
        dim = np.clip(face.open(q, np.tile(v(0, 1, 0), (len(q), 1))), 0, 1) ** 1.5 * smooth(0.021, 0.008, np.abs(q[:, 0]))
        c[show], t[show] = v(0.50, 0.45, 0.36) * (dim * (1 - 0.45 * between) * 0.75)[:, None], tt[show]
        hit = hit | show
    # The eyeballs, wet, under the lids' shadow.
    for side in (-1, 1):
        at = EYE * [side, 1, 1] + [0, 0, -0.010 * EYE[0] * side * 0.8]
        te, _ = cross(o, ray, at, (EYE_R,) * 3)
        show = np.isfinite(te) & (te < t)
        if not show.any():
            continue
        q = o + ray[show] * te[show][:, None]
        n = (q - v(*at)) / EYE_R
        lx, lz = math.radians(face.look[0] - 1.5 * side), math.radians(face.look[1])
        gaze = np.array([math.sin(lx) * math.cos(lz), math.cos(lx) * math.cos(lz), math.sin(lz)])
        e = face.eye(n, side, gaze)
        seen, sky = face.shadow(q, n, key), face.open(q, n)
        e = light(e, n, ray[show], key, up, seen, np.clip(sky * 1.15, 0, 1), np.zeros(len(q), F), 0.4)
        # The sky and the sun in the wet of it.
        back = ray[show] - 2 * (ray[show] * n).sum(-1, keepdims=True) * n
        glint = smooth(0.945, 0.985, back @ key) * 1.0 * np.clip(seen * 2, 0.35, 1)
        e = e + (0.055 * smooth(0.1, 0.9, back @ up) * sky)[:, None] * SKY + glint[:, None] * v(0.85, 0.80, 0.70)
        c[show], t[show] = e, te[show]
        hit = hit | show
    full_hit, full_t, full_c = np.zeros(live.shape, bool), np.full(live.shape, 1e6, F), np.zeros(live.shape + (3,), F)
    full_hit[live], full_t[live], full_c[live] = hit, t, c
    view.put(box, full_hit, full_t, full_c)


# ---------------------------------------------------------------- what he wears

RINGS = ((1.5650, 0.0680, 0.0170, 0.10, 0.004), (1.5410, 0.0790, 0.0205, -0.16, 0.006), (1.5080, 0.0930, 0.0270, 0.10, 0.008))


def scarf(noise, fbm):
    """The scarf wound round his neck: three turns of cloth, folded."""
    def f(p):
        x, y, z = p[..., 0], p[..., 1] + 0.004, p[..., 2]
        a, rho = np.arctan2(x, y), np.hypot(x, y * 0.97)
        d = np.full(x.shape, 1.0, F)
        for k, (at, big, small, tilt, wave) in enumerate(RINGS):
            h = z - at - tilt * x - wave * np.sin(a * 2 + 1.7 * k)
            fold = 0.0060 * (np.abs(((h / (0.0105 + 0.002 * k) + 1.6 * noise(a * 1.7 + 9 * k, np.full_like(a, 3.0 * k), 101)) % 1) - 0.5) * 2 - 0.5)
            fold = fold + 0.0070 * (fbm(a * 2.6 + 11 * k, h * 45, 102, 3) - 0.5)
            d = join(d, np.hypot(rho - big, h * 0.92) - small - fold, 0.0040)
        return d
    return f


def scarf_colour(p, noise, fbm):
    """The red cloth's colour, its weave and where it is worn."""
    a = np.arctan2(p[..., 0], p[..., 1])
    weave = 0.5 + 0.5 * (fbm(a * 60, p[..., 2] * 900, 103, 2) - 0.5)
    worn = fbm(a * 5, p[..., 2] * 60, 104, 3)
    band = 0.6 * smooth(0.55, 0.75, fbm(a * 1.5, p[..., 2] * 30, 105, 2))
    return v(0.40, 0.140, 0.082) * (0.55 + 0.45 * weave + 0.5 * (worn - 0.35))[..., None] * (1 - 0.45 * band)[..., None]


def draw_scarf(view, face, r_head, pivot, breath, sun, noise, fbm):
    f = scarf(noise, fbm)
    centre, size = np.array([0, -0.004, 1.530 + breath]), np.array([0.130, 0.130, 0.078])
    box = view.window(centre, 0.15)
    if not box:
        return
    d, o = view.d[box], (view.at - np.array([0, 0, breath])).astype(F)
    t0, t1 = cross(o, d, centre - [0, 0, breath], size)
    live = np.isfinite(t0)
    ray = d[live]
    t, hit = march(f, o, ray, np.maximum(t0[live], 0.02), t1[live], 100, 0.0008, 0.55)
    p = o + ray[hit] * t[hit][:, None]
    h = F(0.0008)
    n = np.stack([f(p + h * v(*k)) - f(p - h * v(*k)) for k in np.eye(3)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    c = scarf_colour(p, noise, fbm)
    # His chin and jaw shade it.
    q = ((p + v(0, 0, breath) - (pivot + [0, 0, breath]).astype(F)) @ r_head.astype(F)) + (pivot - [0, 0, LIFT]).astype(F)
    m = n @ r_head.astype(F)
    seen = face.shadow(q, m, (sun @ r_head))
    sky = np.ones(len(p), F)
    for r, w in ((0.006, 0.5), (0.016, 0.45), (0.034, 0.5)):
        own = f(p + n * r)
        sky -= w * np.clip(r - np.minimum(own, face.sdf(q + m * r)), 0, r) / r
    reach, t2 = np.ones(len(p), F), 0.004
    for _ in range(8):
        reach = np.minimum(reach, np.clip(0.5 + 8 * f(p + n * 0.0015 + v(*sun) * t2) / t2, 0, 1))
        t2 *= 1.5
    c = light(c, n, ray[hit], sun, (0, 0, 1), seen * reach, np.clip(sky, 0.08, 1), np.zeros(len(p), F), 0.3)
    full_hit, full_t, full_c = np.zeros(live.shape, bool), np.full(live.shape, 1e6, F), np.zeros(live.shape + (3,), F)
    colours = np.zeros((len(t), 3), F)
    colours[hit] = c
    full_hit[live], full_t[live], full_c[live] = hit, t, colours
    view.put(box, full_hit, full_t, full_c)
