"""The flash drive's video as a short animated clip (specs/watchpost.md#the-video,
C3.5): 30 s at 10 frames a second, drawn by a small ray tracer written here.
OpenMW gives scripts no way to play a video file, so the frames are packed in
sheets (textures/datum/clip_watchpost_NN.jpg) and the video's window shows them
one after another (scripts/datum/video.lua, domain/clip.lua).

- V1: a burned settlement beyond a fence, seen by somebody walking along it.
- V2: the bodies in a row under sheets, a child's shoe in the mud, white
  armbands walking away. Aftermath only.
- V3: a title card, its date and place blurred past reading (no letters).
- V4: Kauê holding the camera, speaking to it: the head of tools/gen_kaue.py.

No subtitle is burned in: they are the string table's (story.watchpost.video.*).
The grain and the scan lines are one texture, clip_noise.png, which the window
lays over the frames at another place each time.

    python3 tools/gen_clip.py                       # content/textures/datum/clip_*
    python3 tools/gen_clip.py --preview DIR [--draft] [--scenes V1,V4]   # an MP4 and a contact sheet

It needs numpy, Pillow and, for the preview, ffmpeg.
"""
import argparse
import math
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import gen_creature as gc  # noqa: E402
import gen_kaue  # noqa: E402

W, H, FPS = 480, 270, 10
COLS, ROWS = 4, 7
# The same numbers as domain/clip.lua's (tests/clip_spec.lua compares them).
SCENES = (("V1", 65), ("V2", 80), ("V3", 55), ("V4", 105))
OUT = "content/textures/datum"
SEED = 5141
F = np.float32


# ---------------------------------------------------------------- numbers

def hashed(ix, iy, seed):
    n = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF).astype(F) / F(0xFFFFFF)


def noise(x, y, seed):
    """Value noise, 0 to 1."""
    x, y = np.asarray(x, F), np.asarray(y, F)
    x, y = np.broadcast_arrays(x, y)
    ix, iy = np.floor(x), np.floor(y)
    fx, fy = x - ix, y - iy
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = hashed(ix, iy, seed), hashed(ix + 1, iy, seed)
    c, d = hashed(ix, iy + 1, seed), hashed(ix + 1, iy + 1, seed)
    return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy


def fbm(x, y, seed, octaves=4):
    total, amp, size = 0.0, 0.5, 0.0
    for k in range(octaves):
        total = total + amp * noise(x * 2 ** k, y * 2 ** k, seed + 17 * k)
        size, amp = size + amp, amp / 2
    return total / size


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def track(t, keys):
    """Eased between (time, value) keys; values may be tuples."""
    if t <= keys[0][0]:
        return np.array(keys[0][1], float)
    for (ta, a), (tb, b) in zip(keys, keys[1:]):
        if t <= tb:
            k = smooth(ta, tb, t)
            return np.array(a, float) * (1 - k) + np.array(b, float) * k
    return np.array(keys[-1][1], float)


def shake(t, seed, rate=1.0):
    """A hand's unsteadiness: three slow numbers in -1..1."""
    return np.array([float(fbm(t * 1.3 * rate + 31 * k, 7.7 * k, seed + k, 3)) * 2 - 1 for k in range(3)])


def rgb(*c):
    return np.array(c, F)


# ---------------------------------------------------------------- the camera and what it sees

def rotation(yaw, pitch, roll):
    """Degrees. Camera axes as columns: right, forward, up; yaw 0 looks along +Y."""
    y, p, r = map(math.radians, (yaw, pitch, roll))
    fwd = np.array([math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p)])
    right = np.array([math.cos(y), -math.sin(y), 0.0])
    up = np.cross(right, fwd)
    return np.stack([right * math.cos(r) + up * math.sin(r), fwd, up * math.cos(r) - right * math.sin(r)], 1)


class View:
    """One frame: rays, a depth buffer and a colour buffer, supersampled."""

    def __init__(self, at, yaw, pitch, roll, fov, ss):
        self.w, self.h, self.at = int(W * ss), int(H * ss), np.array(at, F)
        self.axes = rotation(yaw, pitch, roll).astype(F)
        self.f = self.h / 2 / math.tan(math.radians(fov) / 2)
        x = (np.arange(self.w, dtype=F) + 0.5 - self.w / 2) / self.f
        z = (self.h / 2 - np.arange(self.h, dtype=F) - 0.5) / self.f
        d = np.stack([np.broadcast_to(x, (self.h, self.w)), np.ones((self.h, self.w), F),
                      np.broadcast_to(z[:, None], (self.h, self.w))], -1)
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        self.d = d @ self.axes.T
        self.t = np.full((self.h, self.w), 1e6, F)
        self.c = np.zeros((self.h, self.w, 3), F)

    def project(self, p):
        q = (np.asarray(p, F) - self.at) @ self.axes
        y = np.maximum(q[..., 1], 1e-3)
        return self.w / 2 + self.f * q[..., 0] / y, self.h / 2 - self.f * q[..., 2] / y, q[..., 1]

    def put(self, box, hit, t, colour):
        """Writes the pixels of `hit` in the window `box` nearer than what is there."""
        ys, xs = box
        near = hit & (t < self.t[ys, xs]) & (t > 0.02)
        self.t[ys, xs][near] = t[near]
        self.c[ys, xs][near] = colour[near] if colour.ndim == 3 else colour

    def window(self, c, r):
        """The pixels a ball at c with radius r can cover, or None."""
        x, y, depth = self.project(c)
        if depth < r * 0.5 + 0.05:
            return (slice(0, self.h), slice(0, self.w)) if depth > -r else None
        k = self.f * r / max(depth - r, 0.05) + 2
        x0, x1, y0, y1 = max(0, int(x - k)), min(self.w, int(x + k) + 1), max(0, int(y - k)), min(self.h, int(y + k) + 1)
        return (slice(y0, y1), slice(x0, x1)) if x0 < x1 and y0 < y1 else None

    def ellipsoid(self, c, radii, rot, shade):
        """shade(normal, point, local unit point) -> colour."""
        c, radii, rot = np.array(c, F), np.array(radii, F), np.array(rot, F)
        box = self.window(c, float(max(radii)))
        if not box:
            return
        d = (self.d[box] @ rot) / radii
        o = ((self.at - c) @ rot) / radii
        a, b = (d * d).sum(-1), d @ o
        disc = b * b - a * (float(o @ o) - 1)
        hit = disc > 0
        if not hit.any():
            return
        t = (-b - np.sqrt(np.maximum(disc, 0))) / a
        q = o + d * t[..., None]
        n = (q / radii) @ rot.T
        n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
        self.put(box, hit, t, shade(n, self.at + self.d[box] * t[..., None], q))

    def wall(self, origin, u, height, paint):
        """An upright wall from origin along u (its length is the wall's);
        paint(a, z, facing) -> (colour, solid), a in metres along it."""
        origin, u = np.array(origin, F), np.array(u, F)
        length = float(np.linalg.norm(u))
        u = u / length
        n = np.array([-u[1], u[0], 0], F)
        den = self.d @ n
        t = float((origin - self.at) @ n) / np.where(np.abs(den) < 1e-6, 1e-6, den)
        p = self.at + self.d * t[..., None]
        a, z = (p - origin) @ u, p[..., 2] - origin[2]
        inside = (t > 0) & (a >= 0) & (a <= length) & (z >= -0.2) & (z <= height)
        if not inside.any():
            return
        ys, xs = np.where(inside.any(1))[0], np.where(inside.any(0))[0]
        box = (slice(ys[0], ys[-1] + 1), slice(xs[0], xs[-1] + 1))
        colour, solid = paint(a[box], z[box], float(np.sign((self.at - origin) @ n)))
        self.put(box, inside[box] & solid, t[box], colour)

    def image(self, blur=0.0):
        im = to_image(self.c)
        return im.filter(ImageFilter.GaussianBlur(blur * self.h / H)) if blur > 0.05 else im


def to_image(c):
    return Image.fromarray((np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8))


def to_array(im):
    return np.asarray(im, F) / 255


class Ground:
    """A height field on a grid (metres), beyond it flat at 0."""

    def __init__(self, x0, y0, cell, h):
        self.x0, self.y0, self.cell = x0, y0, cell
        self.set(h)

    def set(self, h):
        self.h = h.astype(F)
        gy, gx = np.gradient(self.h, self.cell)
        self.gx, self.gy = gx.astype(F), gy.astype(F)
        self.hi, self.lo = float(self.h.max()), min(0.0, float(self.h.min()))

    def sample(self, grid, x, y):
        ny, nx = grid.shape
        fx, fy = (x - self.x0) / self.cell, (y - self.y0) / self.cell
        inside = (fx >= 0) & (fy >= 0) & (fx < nx - 1.001) & (fy < ny - 1.001)
        fx, fy = np.clip(fx, 0, nx - 1.001), np.clip(fy, 0, ny - 1.001)
        ix, iy = fx.astype(np.int32), fy.astype(np.int32)
        fx, fy = fx - ix, fy - iy
        a, b, c, d = grid[iy, ix], grid[iy, ix + 1], grid[iy + 1, ix], grid[iy + 1, ix + 1]
        return np.where(inside, (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy, 0)

    def draw(self, view, paint, steps=28):
        """paint(x, y, normal, distance, direction) -> colour, for the rays that reach the ground."""
        rows = np.where((view.d[..., 2] < -1e-3).any(1))[0]
        if not len(rows):
            return
        box = (slice(rows[0], view.h), slice(0, view.w))
        d = view.d[box]
        dz = np.minimum(d[..., 2], -1e-3)
        t0 = np.maximum((view.at[2] - self.hi - 0.01) / -dz, 0.02)
        t1 = (view.at[2] - self.lo + 0.01) / -dz
        def above(t):
            return view.at[2] + dz * t - self.sample(self.h, view.at[0] + d[..., 0] * t, view.at[1] + d[..., 1] * t)
        lo, hi, done = t0, t1, np.zeros(t0.shape, bool)
        for k in range(1, steps + 1):
            t = t0 + (t1 - t0) * k / steps
            under = above(t) <= 0
            hi = np.where(under & ~done, t, hi)
            done |= under
            lo = np.where(done, lo, t)
        for _ in range(6):
            t = (lo + hi) / 2
            under = above(t) <= 0
            lo, hi = np.where(under, lo, t), np.where(under, t, hi)
        x, y = view.at[0] + d[..., 0] * hi, view.at[1] + d[..., 1] * hi
        n = np.stack([-self.sample(self.gx, x, y), -self.sample(self.gy, x, y), np.ones_like(x)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        view.put(box, d[..., 2] < -1e-3, hi, paint(x, y, n, hi, d))


SUN = np.array([-0.55, 0.35, 0.62]) / np.linalg.norm([-0.55, 0.35, 0.62])


def light(n, key=0.55, sky=0.62, sun=SUN):
    """An overcast sky with a paler side."""
    return (sky * (0.62 + 0.38 * n[..., 2]) + key * np.clip((n @ sun.astype(F)) * 0.8 + 0.2, 0, 1))[..., None]


def haze(colour, t, tone, reach):
    k = (1 - np.exp(-np.maximum(t, 0) / reach))[..., None]
    return colour * (1 - k) + tone * k


# ---------------------------------------------------------------- V1: the settlement

SKY = rgb(0.70, 0.70, 0.67)


def v1_sky(view, t):
    d = view.d
    up = np.clip(d[..., 2], 0, 1)
    az = np.arctan2(d[..., 0], d[..., 1])
    cloud = fbm(az * 5 + t * 0.01, up * 14, SEED + 1, 4)
    c = SKY * (0.80 + 0.30 * cloud)[..., None] * (1 - 0.25 * smooth(0, 0.5, up))[..., None]
    # Bare hills and a line of trees, far off.
    for lift, rough, tone, s in ((0.050, 5, 0.60, 3), (0.030, 16, 0.47, 5)):
        edge = lift * fbm(az * rough, 0.5, SEED + s, 3) + (0.018 * noise(az * 170, 0.5, SEED + s) if s == 5 else 0)
        k = smooth(0, 0.002, edge - d[..., 2])[..., None]
        c = c * (1 - k) + SKY * tone * k
    view.c[:] = c


# x, y of the front left corner, width, depth, height, turn (degrees), embers
HOUSES = ((-15.5, 24, 6.5, 5, 3.1, 8, 0.0), (-6.6, 30, 5.5, 5, 2.7, -12, 1.0), (0.6, 22, 7.0, 6, 3.5, 5, 0.0),
          (11.0, 28, 5.5, 5, 2.6, -9, 0.6), (18.0, 21, 6.5, 5, 3.2, 14, 0.0), (6.6, 44, 6.0, 5, 3.0, 20, 0.0),
          (-12.5, 47, 7.0, 5, 3.2, -4, 0.0))


def house_wall(k, side, length, height, embers, t):
    seed = SEED + 100 + 10 * k + side
    # What the fire left: a broken top, lower somewhere in the middle.
    def paint(a, z, facing):
        gap = length * (0.3 + 0.4 * float(hashed(np.array(k), np.array(side), SEED + 9)))
        top = height * (0.72 + 0.30 * noise(a * 0.9, 0.3, seed)) + 0.28 * noise(a * 5.0, 0.7, seed) \
            - height * 0.42 * np.exp(-((a - gap) / 0.9) ** 2) * (side != 1)
        solid = z < top
        openings = ((0.22, 0.34, 0.9, 1.9), (0.62, 0.76, 0.9, 1.9)) if side in (0, 2) else ((0.4, 0.58, 1.0, 1.8),)
        if side == 0:
            openings += ((0.42, 0.55, -1, 2.05),)
        hole, soot = np.zeros_like(solid), np.zeros_like(a)
        for a0, a1, z0, z1 in openings:
            a0, a1 = a0 * length, a1 * length
            wob = 0.05 * (noise(z * 6, a0, seed + 3) - 0.5)
            hole |= (a > a0 + wob) & (a < a1 + wob) & (z > z0) & (z < z1)
            soot = np.maximum(soot, np.exp(-np.maximum(0, np.abs(a - (a0 + a1) / 2) - (a1 - a0) / 2) * 3.0)
                              * smooth(z0 - 0.1, z1, z) * np.exp(-np.maximum(0, z - z1) * 0.9))
        grain = 0.8 + 0.4 * fbm(a * 2.2, z * 2.2, seed + 1, 4)
        base = rgb(0.47, 0.43, 0.37) * grain[..., None]
        bare = smooth(0.60, 0.66, fbm(a * 0.8, z * 1.1, seed + 2, 4))[..., None]          # plaster gone
        brick = rgb(0.34, 0.24, 0.19) * (0.7 + 0.4 * ((z * 9) % 1 > 0.16) * (((a * 4.5 + (np.floor(z * 9) % 2) * 0.5) % 1) > 0.08))[..., None]
        c = base * (1 - bare) + brick * bare
        soot = np.clip(soot + 0.8 * smooth(0.9, 0.0, top - z) + 0.35 * smooth(0.5, 0.0, z), 0, 0.92)[..., None]
        c = c * (1 - soot) + rgb(0.05, 0.045, 0.04) * soot
        c = c * (0.95 if side == 0 else 0.62 if side == 1 else 0.72)
        if facing > 0 and side == 0 or side == 2 and facing < 0:                            # the inside, in shade
            c = c * 0.45
        if embers:
            pulse = 0.6 + 0.4 * float(noise(np.array(t * 3.1), np.array(float(k)), SEED + 40))
            glow = np.exp(-(((a - length * 0.7) / 1.0) ** 2 + ((z - 0.7) / 0.6) ** 2)) * embers * pulse * (side == 2)
            c = c + rgb(0.95, 0.38, 0.10) * glow[..., None]
        return haze(c, np.full_like(a, HOUSES[k][1]), SKY * 0.95, 75.0), solid & ~hole
    return paint


def smoke(view, colour, base, seed, t, lean, size, strength):
    """A column of smoke from a point, drifting; over what is drawn."""
    x0, y0, depth = view.project(np.array(base, F))
    if depth < 1:
        return colour
    m = view.f / depth                                                                       # pixels a metre
    ys, xs = np.mgrid[0:view.h, 0:view.w].astype(F)
    up = (y0 - ys) / m
    across = (xs - x0) / m - lean * up * (0.5 + up * 0.02) - 0.5 * np.sin(up * 0.35 - t * 0.5 + seed)
    half = size * (0.55 + 0.20 * np.maximum(up, 0))
    n = fbm(across / size * 0.8 + seed, (up - t * 1.5) / size * 0.55, SEED + seed, 5)
    swirl = fbm(across / size * 1.8 + n * 1.5, (up - t * 1.9) / size * 1.1, SEED + seed + 7, 4)
    a = np.exp(-(across / half) ** 2 * 1.6) * smooth(0.32, 0.62, n * 0.7 + swirl * 0.3) * smooth(-0.3, 0.8, up) * np.exp(-np.maximum(up, 0) / 26)
    a = np.clip(a * strength, 0, 0.93)[..., None]
    tone = rgb(0.16, 0.155, 0.15) + (0.30 * swirl + 0.012 * np.clip(up, 0, 16))[..., None]
    return colour * (1 - a) + tone * a


def fence(view, t, blur):
    """The barbed wire at arm's length, out of focus: RGBA."""
    im = Image.new("RGBA", (view.w, view.h), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    m = view.f
    def line(p, q, width, c):
        (x0, y0, d0), (x1, y1, d1) = view.project(np.array(p)), view.project(np.array(q))
        if d0 > 0.1 and d1 > 0.1:
            dr.line([(x0, y0), (x1, y1)], fill=c + (255,), width=max(1, int(round(width * m / ((d0 + d1) / 2)))))
    fy, dark = 2.3, (38, 33, 28)
    for k in range(-3, 6):
        x = k * 1.9 + 0.12 * math.sin(k * 5)
        lean = 0.05 * math.sin(k * 3.3)
        pts = []
        for z, r in ((0.2, 0.062), (1.2, 0.058), (2.02, 0.052)):
            sx, sy, dep = view.project(np.array([x + lean * z, fy, z]))
            pts.append((sx, sy, r * m / dep))
        dr.polygon([(x - r, y) for x, y, r in pts] + [(x + r, y) for x, y, r in pts[::-1]], fill=(50, 43, 36, 255))
        dr.polygon([(x - r, y) for x, y, r in pts] + [(x - r * 0.45, y) for x, y, r in pts[::-1]], fill=(88, 80, 69, 255))
    for w, z in enumerate((1.22, 1.55, 1.88)):
        n = 150
        def at(i):
            u = i / 15.0 - 3
            sag = 0.05 * math.sin(math.pi * (u % 1.0)) + 0.004 * math.sin(t * 5 + i * 0.4)
            return [u * 1.9, fy, z - sag]
        for i in range(n):
            line(at(i), at(i + 1), 0.0055, dark)
            if i % 3 == 0:
                x, y, zz = at(i)
                r = 0.022
                for ax, az in ((r, r), (r, -r), (0.004, r * 1.2)):
                    line([x - ax, y, zz - az], [x + ax, y, zz + az], 0.0045, dark)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(max(0.4, blur) * view.h / H)), F) / 255
    return a


def scene_v1(t, ss):
    s = shake(t, SEED + 60)
    step = abs(math.sin(t * 5.2))
    at = (-1.8 + 0.42 * t + 0.02 * s[0], 0.0, 1.62 + 0.022 * step + 0.02 * s[1])
    view = View(at, 3.0 + 1.6 * t * 0.3 + 2.2 * s[0], 2.9 + 1.4 * s[1], -2.0 + 1.8 * s[2], 31, ss)
    v1_sky(view, t)
    def soil(x, y, n, dist, d):
        g = fbm(x * 0.7, y * 0.7, SEED + 20, 5)
        blades = fbm(x * 9, y * 9, SEED + 21, 3)
        c = rgb(0.30, 0.28, 0.20) * (0.55 + 0.9 * g * blades * 1.6)[..., None]
        ash = smooth(0.50, 0.66, fbm(x * 0.16, y * 0.16, SEED + 22, 4) + 0.25 * smooth(14, 24, y))[..., None]
        c = c * (1 - ash * 0.8) + rgb(0.17, 0.165, 0.16) * ash * 0.8
        return haze(c, dist, SKY * 0.95, 75.0)
    Ground(0, 0, 1.0, np.zeros((3, 3))).draw(view, soil, 1)
    order = sorted(range(len(HOUSES)), key=lambda k: -HOUSES[k][1])
    for k in order:
        x, y, w, dep, h, turn, embers = HOUSES[k]
        a = math.radians(turn)
        u, v = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
        o = np.array([x, y, 0.0])
        for side, (p, q, length) in enumerate(((o, u, w), (o + u * w, v, dep), (o + v * dep, u, w), (o, v, dep))):
            view.wall(p, q * length, h * 1.4, house_wall(k, side, length, h, embers, t))
    c = view.c
    for base, seed, lean, size, strength in (((9.5, 47, 1.5), 3, 0.42, 3.4, 1.2), ((-4.2, 33, 1.2), 1, 0.36, 2.2, 1.45),
                                             ((13.6, 31, 1.0), 5, 0.40, 1.7, 1.3)):
        c = smoke(view, c, base, seed, t, lean, size, strength)
    # The camera finds its focus: on the wire first, then on the houses.
    f = float(track(t, [(0, 0.0), (0.9, 0.0), (1.7, 1.0)]))
    far = to_array(to_image(c).filter(ImageFilter.GaussianBlur((0.25 + 3.0 * (1 - f)) * view.h / H)))
    wire = fence(view, t, 0.3 + 1.9 * f)
    a = wire[..., 3:]
    c = far * (1 - a) + wire[..., :3] * a * (1 if a.max() == 0 else 1)
    # Ash in the air.
    im = to_image(c)
    dr = ImageDraw.Draw(im, "RGBA")
    for k in range(26):
        u, v, z = (float(hashed(np.array(k), np.array(j), SEED + 77)) for j in range(3))
        px = ((u + t * (0.05 + 0.10 * z)) % 1.1 - 0.05) * view.w
        py = ((v + t * (0.03 + 0.05 * z) + 0.02 * math.sin(t * 2 + k)) % 1.1 - 0.05) * view.h
        r = (0.5 + 1.3 * z) * view.h / H
        dr.ellipse([px - r, py - r * 0.7, px + r, py + r * 0.7], fill=(70, 68, 66, int(90 + 90 * u)))
    return to_array(im)


# ---------------------------------------------------------------- V2: the aftermath

CELL, GX, GY, GW, GD = 0.02, -3.2, 0.6, 9.6, 9.0
BODIES = tuple((-1.55 + 0.05 * math.sin(3 * k), 3.0 + 1.02 * k, 1.12 if k == 1 else 1.74 - 0.05 * (k % 3)) for k in range(5))
SHOE = (1.12, 2.62)


def box_blur(a, r):
    for axis in (0, 1):
        p = np.pad(a, [(r + 1, r) if k == axis else (0, 0) for k in range(2)], mode="edge").cumsum(axis, dtype=np.float64)
        n = a.shape[axis]
        a = (np.take(p, range(2 * r + 1, 2 * r + 1 + n), axis) - np.take(p, range(n), axis)) / (2 * r + 1)
    return a.astype(F)


_v2 = {}


def v2_ground():
    """The mud, the sheets over it and where each is; built once."""
    if _v2:
        return _v2
    x = (GX + np.arange(int(GW / CELL)) * CELL).astype(F)[None, :]
    y = (GY + np.arange(int(GD / CELL)) * CELL).astype(F)[:, None]
    mud = 0.09 * (fbm(x * 0.8, y * 0.8, SEED + 200, 3) - 0.5) + 0.05 * (fbm(x * 3.2, y * 3.2, SEED + 201, 4) - 0.5) \
        + 0.014 * (fbm(x * 13, y * 13, SEED + 202, 3) - 0.5)
    # Boot prints going off to the right.
    for k in range(16):
        fx, fy = 1.45 + 0.16 * k + 0.10 * (k % 2), 3.1 + 0.44 * k
        q = ((x - fx) / 0.055) ** 2 + ((y - fy) / 0.14) ** 2
        mud = mud - 0.030 * smooth(1.2, 0.7, q) + 0.010 * np.exp(-(q - 1.6) ** 2 * 3)
    cover, edge, height = np.zeros_like(mud), np.zeros_like(mud), mud.copy()
    for k, (hx, hy, length) in enumerate(BODIES):
        u, v = (x - hx) / length, (y - hy)                                # u: head 0 to feet 1
        s = length / 1.74
        def lump(cu, cv, ru, rv, h):
            q = ((u - cu) / ru) ** 2 + ((v / s - cv) / rv) ** 2
            return h * s * np.sqrt(np.maximum(0, 1 - q))
        body = np.maximum.reduce([lump(0.07, 0, 0.075, 0.095, 0.21), lump(0.29, 0, 0.19, 0.22, 0.20),
                                  lump(0.50, 0, 0.15, 0.19, 0.17), lump(0.70, 0.09, 0.27, 0.085, 0.13),
                                  lump(0.70, -0.09, 0.27, 0.085, 0.13), lump(0.965, 0.09, 0.03, 0.06, 0.22),
                                  lump(0.965, -0.10, 0.03, 0.06, 0.21), lump(0.36, 0.27, 0.16, 0.06, 0.09),
                                  lump(0.36, -0.27, 0.16, 0.06, 0.09)])
        # The cloth hangs from what it covers, at a slope.
        drape = body
        for _ in range(30):
            p = np.pad(drape, 1, mode="edge")
            drape = np.maximum.reduce([drape, p[:-2, 1:-1] - 0.0165, p[2:, 1:-1] - 0.0165, p[1:-1, :-2] - 0.0165, p[1:-1, 2:] - 0.0165])
        drape = box_blur(drape, 2)
        rag = 0.05 * (noise(x * 4 + k, y * 4, SEED + 210) - 0.5)
        inside = np.minimum(np.minimum(u * length + 0.13, length * 1.07 - u * length), 0.44 * s - np.abs(v)) + rag
        mask = smooth(0.0, 0.02, inside)
        folds = (0.009 * (np.abs(fbm(u * 4 + 2.5 * v, v * 5 + k * 3, SEED + 211 + k, 2) - 0.5) * 4 - 0.6)
                 + 0.005 * (np.abs(fbm(u * 14 - 3 * v, v * 5 + 2 * u, SEED + 221 + k, 2) - 0.5) * 4 - 0.6)) * smooth(0.0, 0.1, inside)
        cloth = np.maximum(mud, 0) * 0.5 + drape + 0.012 + folds
        height = np.where(mask > 0.5, np.maximum(height, cloth), height)
        cover = np.maximum(cover, mask)
        edge = np.maximum(edge, mask * np.exp(-((inside - 0.05) / 0.05) ** 2) * (drape < 0.05))
    occ = np.clip((box_blur(height, 9) - height) * 5.0, 0, 0.75) + np.clip((box_blur(height, 3) - height) * 9.0, 0, 0.35)
    _v2.update(x=x, y=y, height=height, cover=cover, edge=edge, occ=occ.astype(F))
    return _v2


def v2_sky(d, t):
    up = np.clip(d[..., 2], 0, 1)
    az = np.arctan2(d[..., 0], d[..., 1])
    c = rgb(0.69, 0.69, 0.665) * (0.82 + 0.26 * fbm(az * 4 + t * 0.01, up * 12, SEED + 230, 4))[..., None]
    edge = 0.045 * fbm(az * 5, 0.5, SEED + 231, 3) + 0.014 * noise(az * 90, 0.5, SEED + 232)
    k = smooth(0, 0.003, edge - d[..., 2])[..., None]
    return c * (1 - k) + rgb(0.44, 0.45, 0.43) * k


def turned(ax, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
                     "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[ax], float)


def cloth_shade(colour, reach=40.0, tone=None, rough=0.25, seed=0):
    colour = np.array(colour, F)
    tone = rgb(0.66, 0.66, 0.64) if tone is None else tone
    def shade(n, p, q):
        c = colour * (1 - rough / 2 + rough * fbm(p[..., 0] * 30, p[..., 2] * 22, SEED + 240 + seed, 3))[..., None] * light(n)
        return haze(c, np.full(p.shape[:-1], float(np.median(p[..., 1]))), tone, reach)
    return shade


def walker(view, x, y, height, phase, coat, rifle):
    """A guard from behind, walking away; a white band on each arm."""
    s = height / 1.76
    bob = 0.022 * abs(math.cos(phase))
    def part(c, r, rot=np.eye(3), colour=coat, rough=0.25):
        view.ellipsoid((x + c[0] * s, y + c[1] * s, (c[2] + bob) * s), [v * s for v in r], rot, cloth_shade(colour, rough=rough))
    trousers = [v * 0.8 for v in coat]
    for side in (-1, 1):
        sw = 27 * math.sin(phase + (0 if side > 0 else math.pi))
        bend = 34 * max(0.0, math.cos(phase + (0 if side > 0 else math.pi)))
        hip = np.array([0.095 * side, 0, 0.90])
        thigh = turned("x", sw)
        knee = hip + thigh @ np.array([0, 0, -0.44])
        part((hip + knee) / 2, (0.085, 0.095, 0.25), thigh, trousers)
        shin = turned("x", sw - bend)
        foot = knee + shin @ np.array([0, 0, -0.44])
        part((knee + foot) / 2, (0.062, 0.07, 0.25), shin, trousers)
        part(foot + np.array([0, 0.05, 0]), (0.05, 0.13, 0.05), shin, (0.05, 0.045, 0.04))
        arm = turned("x", -0.75 * sw) @ turned("y", -7 * side)
        shoulder = np.array([0.215 * side, 0, 1.43])
        elbow = shoulder + arm @ np.array([0, 0, -0.30])
        part((shoulder + elbow) / 2, (0.062, 0.066, 0.19), arm)
        part(shoulder + arm @ np.array([0, 0, -0.17]), (0.074, 0.078, 0.052), arm, (0.95, 0.95, 0.92), 0.05)      # the band
        fore = turned("x", -0.75 * sw + 14)
        part(elbow + fore @ np.array([0, 0, -0.13]), (0.050, 0.052, 0.16), fore)
    part((0, 0, 1.22), (0.20, 0.125, 0.30))
    part((0, 0, 1.40), (0.225, 0.12, 0.13))
    part((0, 0, 0.94), (0.185, 0.13, 0.20))                                                                      # the coat's skirt
    part((0, 0, 1.58), (0.055, 0.055, 0.09), colour=(0.36, 0.27, 0.22))
    part((0, 0.01, 1.68), (0.080, 0.098, 0.115), colour=(0.11, 0.10, 0.09))
    part((0, 0.01, 1.735), (0.092, 0.11, 0.055), colour=coat)                                                    # a cap
    if rifle:
        part((0.02, -0.15, 1.20), (0.022, 0.028, 0.50), turned("y", 24), (0.07, 0.065, 0.06))


def shoe(view):
    """A child's shoe on its side in the mud."""
    g = v2_ground()
    rest = float(Ground(GX, GY, CELL, g["height"]).sample(g["height"], np.array(SHOE[0], F), np.array(SHOE[1], F)))
    r = turned("z", -12) @ turned("y", 12) @ turned("x", -26)
    o = np.array([SHOE[0], SHOE[1], rest + 0.034])
    red, sole, dark = (0.60, 0.13, 0.11), (0.80, 0.76, 0.68), (0.10, 0.06, 0.05)
    for c, rad, colour in (((0, 0, -0.028), (0.090, 0.034, 0.011), sole), ((0.006, 0, -0.010), (0.082, 0.031, 0.022), red),
                           ((0.045, 0, -0.006), (0.040, 0.031, 0.024), red), ((-0.040, 0, 0.014), (0.042, 0.029, 0.036), red),
                           ((-0.040, 0, 0.040), (0.029, 0.019, 0.014), dark), ((0.012, 0, 0.022), (0.022, 0.013, 0.014), red),
                           ((0.016, 0.004, 0.032), (0.004, 0.019, 0.004), sole), ((0.028, 0.002, 0.026), (0.004, 0.019, 0.004), sole),
                           ((0.002, 0.012, 0.040), (0.022, 0.003, 0.003), sole), ((0.075, 0, -0.012), (0.016, 0.027, 0.014), sole)):
        view.ellipsoid(o + r @ np.array(c), rad, r, cloth_shade(colour, reach=1e4, rough=0.45, seed=3))


def scene_v2(t, ss):
    g = v2_ground()
    s = shake(t, SEED + 61)
    # Along the row; down to the shoe; up, to the three who leave.
    x, y, z, yaw, pitch, fov = track(t, [(0.0, (-1.55, 0.5, 1.55, 11, -15, 44)), (2.6, (-0.75, 0.6, 1.52, 7, -15, 44)),
                                         (4.0, (0.70, 1.55, 0.96, 21, -33, 31)), (5.1, (0.72, 1.62, 0.92, 21, -33, 28)),
                                         (6.5, (0.75, 1.0, 1.50, 21, -3.0, 32)), (8.0, (0.80, 1.0, 1.52, 21, -1.6, 24))])
    view = View((x + 0.02 * s[0], y, z + 0.02 * s[1]), yaw + 1.6 * s[0], pitch + 1.4 * s[1], 1.6 + 2.0 * s[2], fov, ss)
    view.c[:] = v2_sky(view.d, t)
    # The wind lifts the sheets' edges.
    wave = np.sin(g["x"] * 9 - t * 6.5) * np.sin(g["y"] * 5 + t * 3.1) + 0.6 * np.sin(g["x"] * 23 + g["y"] * 11 - t * 11)
    gust = 0.35 + 0.65 * float(noise(np.array(t * 0.8), np.array(0.0), SEED + 250))
    ground = Ground(GX, GY, CELL, g["height"] + g["edge"] * np.maximum(0, wave + 0.5) * 0.030 * gust)
    figures = [(2.62 + 0.20 * t * 0.4, 9.0 + 1.02 * t, 1.80, 4.9 * t, (0.13, 0.13, 0.115), True),
               (3.85 + 0.18 * t * 0.4, 9.5 + 1.00 * t, 1.72, 4.7 * t + 1.3, (0.16, 0.145, 0.12), False),
               (5.0 + 0.16 * t * 0.4, 8.8 + 1.05 * t, 1.76, 5.0 * t + 2.4, (0.115, 0.12, 0.12), True)]
    def paint(px, py, n, dist, d):
        cover, occ = ground.sample(g["cover"], px, py), ground.sample(g["occ"], px, py)
        tone = fbm(px * 2.4, py * 2.4, SEED + 203, 4)
        fine = fbm(px * 28, py * 28, SEED + 204, 3)
        c = rgb(0.255, 0.205, 0.150) * (0.55 + 0.55 * tone + 0.35 * fine)[..., None] * light(n)
        # Water in the low places, the sky in it.
        low = smooth(-0.018, -0.030, ground.sample(ground.h, px, py)) if ground.lo < -0.02 else 0
        far = smooth(0.63, 0.70, fbm(px * 0.35, py * 0.5, SEED + 205, 3)) * (py > GY + GD - 0.2) * smooth(60, 15, py)
        wet = np.maximum(low * (cover < 0.1), far)
        up = d * np.array([1, 1, -1], F)
        c = c * (1 - 0.8 * wet[..., None]) + v2_sky(up, t) * 0.75 * (0.8 * wet[..., None])
        c = c + (0.10 * np.clip(n @ SUN.astype(F), 0, 1) ** 12 * (1 - wet))[..., None]                                # wet mud's shine
        linen = rgb(0.74, 0.73, 0.69) * (0.88 + 0.16 * fbm(px * 5, py * 5, SEED + 206, 3))[..., None]
        dirt = smooth(0.52, 0.80, fbm(px * 3.3, py * 3.3, SEED + 207, 4) + 0.55 * smooth(0.055, 0.0, ground.sample(ground.h, px, py)))[..., None]
        linen = linen * (1 - 0.72 * dirt) + rgb(0.30, 0.25, 0.19) * 0.72 * dirt
        cloth = linen * (light(n, key=0.62, sky=0.48) ** 1.15)
        k = smooth(0.4, 0.6, cover)[..., None]
        c = (c * (1 - k) + cloth * k) * (1 - occ)[..., None]
        for fx, fy, fh, _, _, _ in figures:
            c = c * (1 - 0.45 * np.exp(-(((px - fx) / 0.34) ** 2 + ((py - fy) / 0.45) ** 2)))[..., None]
        q = ((px - SHOE[0]) / 0.12) ** 2 + ((py - SHOE[1]) / 0.075) ** 2
        c = c * (1 - 0.55 * np.exp(-q))[..., None]
        return haze(c, dist, rgb(0.66, 0.66, 0.64), 40.0)
    ground.draw(view, paint)
    for f in figures:
        walker(view, *f)
    shoe(view)
    # The focus hunts when the camera drops to the shoe and rises again.
    blur = float(track(t, [(0, 1.6), (0.5, 0.2), (3.0, 0.2), (3.7, 2.2), (4.3, 0.15), (5.3, 0.15), (6.2, 1.8), (6.9, 0.2)]))
    return to_array(view.image(blur))


# ---------------------------------------------------------------- V3: the card

def scene_v3(t, ss):
    w, h = int(W * ss), int(H * ss)
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    def rnd(*k):
        return float(hashed(np.array(k[0] * 31 + k[1]), np.array(k[2] if len(k) > 2 else 0), SEED + 300))
    # Strokes that stand where letters would: none is one.
    for row, (y, n, size) in enumerate(((112, 14, 17), (150, 19, 13))):
        x = (W - n * size * 0.78) / 2
        for k in range(n):
            if k not in ((3, 6), (4, 6, 12))[row]:
                for b in range(3):
                    bx, by = x + rnd(k, b, 2 + row) * size * 0.5, y - size + rnd(k, b, 5 + row) * size * 0.8
                    if rnd(k, b, 9 + row) > 0.45:
                        dr.rectangle([bx * ss, by * ss, (bx + 2.4) * ss, (by + 5 + size * 0.4 * rnd(k, b, 7)) * ss], fill=255)
                    else:
                        dr.rectangle([bx * ss, by * ss, (bx + size * 0.5) * ss, (by + 2.4) * ss], fill=255)
            x += size * 0.78
    breathe = 2.5 + 0.5 * math.sin(t * 2.1) + 0.5 * math.sin(t * 5.3)
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(breathe * ss)), F) / 255
    a = np.clip(a * 1.55, 0, 1)
    # A worn tape: the lines slip sideways, more where the band rolls past.
    ys = np.arange(h, dtype=F) / h
    band = np.exp(-(((ys - (t * 0.23) % 1.3 + 0.15) / 0.05) ** 2))
    slip = (1.6 * (noise(ys * 60, np.full(h, t * 9, F), SEED + 310) - 0.5) + 26 * band * (noise(ys * 90, np.full(h, t * 11, F), SEED + 311) - 0.4)) * ss
    cols = (np.arange(w)[None, :] - slip[:, None]).astype(int) % w
    a = np.take_along_axis(a, cols, 1)
    ghost = np.roll(a, int(5 * ss), 1) * 0.25
    c = np.stack([0.035 + 0.80 * a + ghost * 0.6, 0.036 + 0.80 * a + ghost * 0.5, 0.042 + 0.72 * a + ghost * 0.9], -1)
    snow = noise(np.arange(w, dtype=F)[None, :] / (5 * ss), (ys * 135 + math.floor(t * FPS) * 57)[:, None], SEED + 312)
    c += (band[:, None] * smooth(0.55, 0.95, snow) * 0.35)[..., None]
    c *= 1 + 0.06 * math.sin(t * 7.0)
    return np.clip(c * float(track(t, [(0, 0.0), (0.5, 1.0), (5.0, 1.0), (5.4, 0.0)])), 0, 1).astype(F)


# ---------------------------------------------------------------- V4: Kauê

def head_parts():
    """The ellipsoids of tools/gen_kaue.py's bust, as data: material, centre,
    radii, rotation."""
    parts, keep = [], gc.ellipsoid
    def record(m, mat, c, radii, tilt=0.0, sub=2):
        parts.append((mat, np.array(c, float), np.array(radii, float), turned("x", tilt)))
    gc.ellipsoid = record
    try:
        gen_kaue.bust()
    finally:
        gc.ellipsoid = keep
    return parts


def dist(p, c, radii, rot):
    """About how far points are from an ellipsoid's surface; inside, negative."""
    q = (p - np.asarray(c, F)) @ np.asarray(rot, F)
    r = np.asarray(radii, F)
    a, b = np.linalg.norm(q / r, axis=-1), np.linalg.norm(q / (r * r), axis=-1)
    return a * (a - 1) / np.maximum(b, 1e-6)


# His words, by the clock: when each phrase starts and ends, how open the
# mouth gets. The four sentences of story.watchpost.video.V4.
PHRASES = ((0.9, 2.1, 0.75), (2.7, 4.2, 0.8), (4.7, 5.6, 0.75), (5.75, 7.0, 0.9), (7.7, 9.3, 1.0))
BLINKS = (0.55, 2.4, 4.45, 7.35)


def mouth(t):
    for a, b, wide in PHRASES:
        if a <= t <= b:
            env = smooth(a, a + 0.1, t) * smooth(b, b - 0.12, t)
            syllable = 0.5 + 0.5 * math.sin((t - a) * 2 * math.pi * 3.7 + 0.8 * math.sin(t * 9))
            return float(env * wide * (0.18 + 0.82 * syllable * (0.55 + 0.45 * float(noise(np.array(t * 3.3), np.array(1.5), SEED + 400)))))
    return 0.0


def v4_back(yaw, pitch, w, h):
    """The hills behind him before the sun, out of focus."""
    xs = (np.arange(w, dtype=F) / w - 0.5) * 1.78 + yaw * 0.022
    ys = (0.5 - np.arange(h, dtype=F) / h) - pitch * 0.022
    x, y = np.meshgrid(xs, ys)
    c = rgb(0.47, 0.49, 0.49) * (0.80 + 0.30 * fbm(x * 1.6, y * 4, SEED + 410, 4))[..., None]
    c = c + rgb(0.24, 0.17, 0.09) * np.exp(-((y - 0.02) / 0.15) ** 2 - ((x + 0.9) / 0.7) ** 2)[..., None]
    for lift, rough, tone, s, tree in ((0.03, 1.6, 0.36, 1, 0.0), (-0.05, 2.4, 0.25, 2, 0.10), (-0.16, 3.0, 0.15, 3, 0.16)):
        edge = lift + 0.12 * (fbm(x * rough, 0.5, SEED + 411 + s, 3) - 0.5)
        if tree:
            saw = np.abs((x * 7 / s + noise(np.floor(x * 7 / s), 0.5, SEED + 420 + s)) % 1 - 0.5) * 2
            tall = noise(np.floor(x * 7 / s), 1.5, SEED + 430 + s)
            edge = edge + tree * np.maximum(0, tall - 0.35) * np.maximum(0, 1 - saw * 2.2)
        k = smooth(-0.004, 0.004, edge - y)[..., None]
        c = c * (1 - k) + rgb(0.92, 1.0, 0.96) * tone * k
    # What is left of a wall.
    wall = (np.abs(x - 0.66) < 0.16) & (y < 0.10 + 0.05 * noise(x * 14, 0.5, SEED + 440) - 0.12 * (x > 0.72))
    c[wall] = rgb(0.17, 0.155, 0.14)
    return c


KEY = np.array([-0.62, 0.62, 0.42]) / np.linalg.norm([-0.62, 0.62, 0.42])


def scene_v4(t, ss):
    s, still = shake(t, SEED + 62), shake(t + 50, SEED + 63, 0.7)
    turn = float(track(t, [(0.0, 1.0), (0.7, 0.0)]))                                   # the camera comes round to him
    yaw = 180 + 2.4 * s[0] + 34 * turn
    reach = float(track(t, [(0, 0.62), (7.2, 0.58), (9.0, 0.525), (10.5, 0.52)]))
    view = View((0.03 + 0.012 * s[0] + 0.02 * s[2], reach, 1.668 + 0.008 * s[1]), yaw, 1.0 + 1.5 * s[1], 1.5 + 2.4 * s[2], 33, ss)
    back = to_image(v4_back(yaw - 180, view_pitch(view), view.w, view.h)).filter(ImageFilter.GaussianBlur(3.2 * ss))
    view.c[:] = to_array(back)
    jaw = mouth(t)
    lid = max([max(0.0, 1 - abs(t - b) / 0.13) for b in BLINKS] + [0.0])
    stern = float(track(t, [(7.0, 0.0), (7.9, 1.0)]))
    look = float(track(t, [(2.2, 0), (2.5, 1), (3.0, 1), (3.3, 0), (5.6, 0), (5.8, -0.6), (6.3, -0.6), (6.6, 0)]))   # his eyes leave the lens
    nod = 2.4 * still[1] + 2.2 * jaw - 2.0 * stern + 1.5 * math.sin(t * 2.6) * (jaw > 0)
    r_head = turned("z", 4.0 * still[0] + 3.0 * look) @ turned("x", -nod) @ turned("y", 2.5 * still[2] + 1.5)
    pivot, hinge = np.array([0, -0.02, 1.56]), np.array([0, 0.005, 1.655])
    r_jaw = turned("x", -13.0 * jaw)
    breath = 0.004 * math.sin(t * 1.9)

    ex, ey, ez = gen_kaue.EYE_X, gen_kaue.EYE_Y, gen_kaue.EYE_Z
    skin, body = [], []                                             # (material, centre, radii, rotation, how softly it joins)
    for mat, c, radii, rot in head_parts():
        if c[2] < 1.56:
            if mat == "scarf" and abs(c[2] - 1.538) < 1e-6:                                                     # up to the jaw
                c, radii = c + [0, 0.002, 0.012], radii * [1.16, 1.16, 1.15]
            body.append((mat, c + [0, 0, breath], radii, rot))      # the shoulders and the scarf stay
            continue
        if mat in ("lip", "eye", "dark"):
            continue                                                # made below, with openings of their own
        if mat == "beard" and c[2] < 1.62 or mat == "skin" and abs(c[2] - 1.63) < 1e-6:
            rj = turned("x", -13.0 * jaw * (1.0 if mat == "beard" else 0.6))
            c, rot = rj @ (c - hinge) + hinge, rj @ rot
        if mat == "skin" and abs(c[2] - ez - 0.0085) < 1e-6:                                                    # the lid's fold
            c = c + [0, -0.001, 0.002 - 0.0030 * stern - 0.002 * lid]
        if mat == "hair" and abs(c[2] - 1.718) < 1e-6:                                                          # the brows
            c = c + [-0.0025 * stern * np.sign(c[0]), 0, 0.001 - 0.0050 * stern + 0.0025 * jaw]
            radii, rot = radii * [1.15, 0.8, 0.75], turned("y", 8.0 * stern * np.sign(c[0])) @ rot
        if mat == "skin" and max(radii) < 0.027 and abs(c[0]) > 0.04:                                           # softer cheekbones
            c, radii = c * [0.76, 0.86, 1.0] + [0, 0, 0.004], radii * [1.30, 0.95, 1.05]
        skin.append((mat, c, radii, rot))
    low = r_jaw @ (np.array([0, 0.0960, 1.6190]) - hinge) + hinge
    up = np.array([0, 0.0960, 1.6275])
    skin += [("lip", up, np.array([0.021, 0.0085, 0.0036]), np.eye(3)), ("lip", low, np.array([0.019, 0.0090, 0.0046]), np.eye(3))]
    small = np.array([max(r) < 0.03 for _, _, r, _ in skin])      # the cheekbones are over it
    tints = np.array([np.array(gen_kaue.COLOURS[m], F) / 255 * (0.62 if m == "grey" else 1) for m, *_ in skin]) ** 0.86
    hairy = np.array([m in ("hair", "beard", "grey") for m, *_ in skin])
    mid, gap = (low + up) / 2, max(0.0, (up[2] - low[2]) / 2 - 0.0036)

    def surface(p, colours=False):
        """The face as one surface: its parts run into each other, and the
        eyes and the mouth open in it. With their share in each point's colour."""
        d = np.stack([dist(p, c, r, m) for _, c, r, m in skin], -1)
        k = np.where(small, F(0.0022), F(0.0055))
        big = -0.0055 * np.log(np.exp(-np.clip(d[..., ~small], -0.05, 0.2) / 0.0055).sum(-1) + 1e-12)
        fine = -0.0022 * np.log(np.exp(-np.clip(d[..., small], -0.05, 0.1) / 0.0022).sum(-1) + 1e-12)
        h = np.clip(0.5 + (fine - big) / 0.007, 0, 1)
        out = fine * (1 - h) + big * h - 0.0035 * h * (1 - h)
        for side in (-1, 1):
            open_z = 0.0057 * (1 - 0.22 * stern) * (1 - lid) + 1e-4
            eye = dist(p, (ex * side, ey + 0.006, ez - 0.0008 - 0.003 * lid), (0.0145, 0.020, open_z), turned("y", -5 * side))
            out = np.maximum(out, -eye) if lid < 0.97 else out
        if gap > 0.0004:
            out = np.maximum(out, -dist(p, mid + [0, 0.004, 0], (0.0165 - 0.003 * jaw, 0.022, gap), np.eye(3)))
        if not colours:
            return out
        w = np.exp(-np.clip(d - d.min(-1, keepdims=True), 0, 0.05) / np.where(hairy, F(0.0016), F(0.0010)))
        return w / w.sum(-1, keepdims=True)

    # The rays that may meet it, in the head's own frame.
    ys, xs = view.window(r_head @ (np.array([0, 0.01, 1.68]) - pivot) + pivot, 0.17) or (slice(0, 1), slice(0, 1))
    world = view.d[ys, xs]
    d = world @ r_head.astype(F)
    o = ((view.at - pivot - [0, 0, breath]) @ r_head + pivot).astype(F)
    first = np.full(d.shape[:-1], 1e6, F)
    for _, c, r, m in skin:
        e, g, big = (d @ m.astype(F)) / (r + 0.006), ((o - c) @ m) / (r + 0.006), None
        a, b = (e * e).sum(-1), e @ g.astype(F)
        disc = b * b - a * (float(g @ g) - 1)
        first = np.where(disc > 0, np.minimum(first, (-b - np.sqrt(np.maximum(disc, 0))) / a), first)
    live = first < 1e5
    ray, dist_t = d[live], np.maximum(first[live], 0.02)
    for _ in range(18):
        dist_t = dist_t + np.clip(surface(o + ray * dist_t[:, None]), -0.01, 0.02) * 0.9
    p = (o + ray * dist_t[:, None]).astype(F)
    hit = np.abs(surface(p)) < 0.0012
    h = F(0.0006)
    n = np.stack([surface(p + h * np.eye(3, dtype=F)[k]) - surface(p - h * np.eye(3, dtype=F)[k]) for k in range(3)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    share = surface(p, True)
    hair = (share * hairy).sum(-1)
    strand = fbm(p[:, 0] * 520, p[:, 2] * 260 + p[:, 1] * 200, SEED + 450, 3)
    pore = fbm(p[:, 0] * 300 + 9, p[:, 2] * 300, SEED + 451, 3)
    blotch = fbm(p[:, 0] * 45 + 3, p[:, 2] * 45, SEED + 452, 3)
    # The beard and the hair thin out at their edges, and bristle.
    n = n + ((strand - 0.5) * 0.9 * hair)[:, None] * np.array([1, 0.2, 0.6], F) + ((pore - 0.5) * 0.16 * (1 - hair))[:, None]
    n /= np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9
    c = share @ tints.astype(F)
    c = c * (1 + (0.75 * (strand - 0.5)) * hair + (0.35 * (blotch - 0.5) + 0.2 * (pore - 0.5)) * (1 - hair))[:, None]
    # Lines of a life outdoors: across the brow, under the eyes, by the nose.
    x, z = np.abs(p[:, 0]), p[:, 2]
    front = smooth(0.03, 0.07, p[:, 1]) * (1 - hair)
    crease = sum(np.exp(-((z - zz - 0.004 * np.cos(x * 60)) / 0.0011) ** 2) * smooth(0.045, 0.02, x) for zz in (1.733, 1.7405)) * 0.22 * noise(p[:, 0] * 70, z * 200, SEED + 453)
    crease = crease + np.exp(-((z - 1.6845 + 0.10 * np.abs(x - ex)) / 0.0013) ** 2) * smooth(0.020, 0.010, np.abs(x - ex)) * 0.20
    crease = crease + np.exp(-((x - 0.021 - 0.45 * (1.660 - z)) / 0.0016) ** 2) * smooth(1.633, 1.642, z) * smooth(1.664, 1.655, z) * 0.30
    crease = crease + np.exp(-((x - 0.0065) / 0.0012) ** 2) * smooth(1.708, 1.714, z) * smooth(1.728, 1.722, z) * 0.10 * stern
    hollow = np.exp(-(((x - ex) / 0.020) ** 2 + ((z - ez - 0.002) / 0.013) ** 2)) * 0.30 * smooth(0.05, 0.07, p[:, 1])
    under = smooth(1.60, 1.57, z) * 0.55
    c = c * (1 - np.clip(crease * front + hollow + under, 0, 0.8))[:, None]
    wn = n @ r_head.T.astype(F)
    c = lit(wn, c, world[live], 0.10 * (1 - hair))
    view.put((ys, xs), hit_map(live, hit), fill(live, dist_t, 1e6), fill(live, c, 0))

    # The eyes, and the dark behind the lips.
    def eyeball(side):
        def f(n, p, q):
            fx, fz = q[..., 0] - 0.22 * look, q[..., 2] + 0.02
            r = np.sqrt(fx * fx + fz * fz) * (q[..., 1] > 0) + 9 * (q[..., 1] <= 0)
            c = rgb(0.56, 0.52, 0.47) * (1 - 0.35 * smooth(0.45, 1.0, np.abs(fx)))[..., None]
            iris = rgb(0.13, 0.075, 0.045) * (0.7 + 0.9 * smooth(0.18, 0.42, r))[..., None]
            k, pupil = smooth(0.50, 0.44, r)[..., None], smooth(0.21, 0.17, r)[..., None]
            c = (c * (1 - k) + iris * k) * (1 - 0.9 * pupil)
            shadow = 0.45 + 0.55 * smooth(0.50, 0.05, fz)                                                       # the lid's shadow
            c = c * ((0.42 + 0.75 * np.clip(n @ KEY.astype(F), 0, 1)) * shadow)[..., None]
            spark = np.exp(-(((q[..., 0] + 0.20) / 0.075) ** 2 + ((q[..., 2] - 0.20) / 0.075) ** 2)) * (q[..., 1] > 0)
            return c + (0.75 * spark)[..., None]
        return f
    def place(c, radii, f):
        view.ellipsoid(r_head @ (np.array(c) - pivot) + pivot + [0, 0, breath], radii, r_head, f)
    for side in (-1, 1):
        place((ex * side, ey - 0.0055, ez), (0.0128, 0.0128, 0.0128), eyeball(side))
    if gap > 0.0004:
        place(mid + [0, -0.004, 0], (0.022, 0.010, 0.012 + gap), lambda n, p, q: np.broadcast_to(rgb(0.045, 0.024, 0.022), n.shape))
        place(up + [0, -0.0015, -0.0030], (0.0145, 0.0085, 0.0040), lambda n, p, q: np.broadcast_to(rgb(0.36, 0.34, 0.30), n.shape)
              * (0.75 + 0.25 * (np.abs(((q[..., 0] * 3.2) % 1) - 0.5) < 0.44))[..., None])
    # The jacket and the scarf.
    def stuff(mat):
        base = (np.array(gen_kaue.COLOURS[mat], F) / 255) ** 0.86
        def f(n, p, q):
            weave = fbm(p[..., 0] * 160, p[..., 2] * 160 + p[..., 1] * 90, SEED + 455, 3)
            fold = fbm(p[..., 0] * 16 + 5, p[..., 2] * 75 + p[..., 0] * 30, SEED + 456, 3)
            m = n + ((fold - 0.5) * (2.6 if mat == "scarf" else 0.8))[..., None] * np.array([0.3, 0.2, 1.0], F)
            m = m / np.linalg.norm(m, axis=-1, keepdims=True)
            return lit(m, base * (0.62 + 0.45 * weave + 0.30 * fold)[..., None] * (0.80 if mat == "scarf" else 1), None, 0)
        return f
    for mat, c, radii, rot in body:
        view.ellipsoid(c, radii, rot, stuff(mat))
    blur = float(track(t, [(0, 5.0), (0.6, 3.0), (1.0, 0.15), (7.4, 0.15), (7.9, 1.0), (8.4, 0.12)]))
    c = to_array(view.image(blur))
    if turn > 0.02:                                                                                            # smeared by the turn
        n = int(26 * turn * ss)
        c = sum(np.roll(c, k, 1) for k in range(-n, n + 1, max(1, n // 6))) / len(range(-n, n + 1, max(1, n // 6)))
    return c


def lit(n, c, ray, gloss):
    """The low sun from his right, the grey sky over him and at his other side."""
    k = 0.30 * (0.62 + 0.38 * n[..., 2]) + 0.98 * np.clip((n @ KEY.astype(F)) * 0.88 + 0.12, 0, 1)
    c = c * k[..., None] * rgb(1.05, 1.0, 0.93)
    if ray is not None:
        rim = np.clip(1 + (n * ray).sum(-1), 0, 1) ** 3 * np.clip(n[..., 0] * 0.9 + 0.1, 0, 1)
        half = KEY + np.array([0, 1, 0])
        shine = np.clip(n @ (half / np.linalg.norm(half)).astype(F), 0, 1) ** 16
        c = c + rgb(0.30, 0.34, 0.37) * (0.40 * rim)[..., None] + (gloss * shine)[..., None]
    return c


def fill(where, values, other):
    out = np.full(where.shape + values.shape[1:], other, F)
    out[where] = values
    return out


def hit_map(where, hit):
    out = np.zeros(where.shape, bool)
    out[where] = hit
    return out


def view_pitch(view):
    return math.degrees(math.asin(float(view.axes[2, 1])))


DRAW = {"V1": scene_v1, "V2": scene_v2, "V3": scene_v3, "V4": scene_v4}


# ---------------------------------------------------------------- the recording's look, and the files

def grade(c, scene, i, n):
    """A cheap handheld recorder: washed toward green-grey, crushed blacks, a
    dark edge, colour that lags, and a torn line or two where the scenes join."""
    w, h = c.shape[1], c.shape[0]
    c = np.stack([np.roll(c[..., 0], 1, 1), c[..., 1], np.roll(c[..., 2], -1, 1)], -1)
    lum = c @ rgb(0.30, 0.59, 0.11)
    c = lum[..., None] + (c - lum[..., None]) * 0.58 + rgb(0.0, 0.012, -0.008)
    c = 0.035 + (c - 0.05) * 1.12
    y, x = np.mgrid[0:h, 0:w].astype(F)
    r = np.hypot((x - w / 2) / (w / 2), (y - h / 2) / (h / 2) * 0.9)
    c *= (1 - 0.50 * smooth(0.55, 1.45, r))[..., None]
    c *= 0.985 + 0.03 * float(noise(np.array(i * 0.9), np.array(0.5), SEED + 500))
    tear = max(0.0, 1 - i / 4)
    if tear > 0:
        ys = np.arange(h, dtype=F)
        off = (22 * tear * tear * (noise(ys / 4, np.full(h, i * 3.3, F), SEED + 510 + ord(scene[1])) - 0.5)).astype(int)
        c = np.take_along_axis(c, ((np.arange(w)[None, :] - off[:, None]) % w)[..., None].repeat(3, 2), 1)
    return np.clip(c, 0, 1)


def frame(job):
    scene, i, n, ss = job
    c = DRAW[scene](i / FPS, ss)
    if ss != 1:
        c = to_array(to_image(c).resize((W, H), Image.Resampling.LANCZOS))
    return (grade(c, scene, i, n) * 255 + 0.5).astype(np.uint8)


def noise_texture():
    """Grain and scan lines, RGBA, to lie over the frames at any even offset."""
    rng = np.random.default_rng(SEED)
    g = rng.normal(0, 1, (512, 1024))
    a = np.clip(np.abs(g) * 0.055, 0, 0.22)
    v = (g > 0).astype(float)
    lines = np.zeros_like(a)
    lines[1::2] = 0.07
    out_a = a + lines - a * lines
    out_v = np.where(out_a > 0, v * a / np.maximum(out_a, 1e-6), 0)
    return Image.fromarray((np.stack([out_v, out_v, out_v, out_a], -1) * 255 + 0.5).astype(np.uint8), "RGBA")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--preview", metavar="DIR", help="write DIR/clip.mp4 and DIR/contact.png instead")
    ap.add_argument("--draft", action="store_true", help="no supersampling: quick")
    ap.add_argument("--scenes", default="", help="only these, for a preview: V1,V4")
    ap.add_argument("--every", type=int, default=1, help="only every Nth frame, for a contact sheet")
    args = ap.parse_args()
    if not args.preview and (args.draft or args.scenes or args.every > 1):
        ap.error("--draft, --scenes and --every are for --preview")
    pick = set(args.scenes.split(",")) if args.scenes else {s for s, _ in SCENES}
    jobs = [(s, i, n, 1 if args.draft else 2) for s, n in SCENES if s in pick for i in range(0, n, args.every)]
    with ProcessPoolExecutor(os.cpu_count()) as ex:
        frames = list(ex.map(frame, jobs, chunksize=2))
    if args.preview:
        os.makedirs(args.preview, exist_ok=True)
        cols = 5
        step = max(1, len(frames) // 25)
        shown = frames[::step][:25]
        sheet = Image.new("RGB", (cols * W, -(-len(shown) // cols) * H))
        for k, f in enumerate(shown):
            sheet.paste(Image.fromarray(f), (k % cols * W, k // cols * H))
        sheet.save(os.path.join(args.preview, "contact.png"))
        if args.every == 1:
            grain, rng = noise_texture(), np.random.default_rng(1)
            p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "960x540", "-r", str(FPS), "-i", "-",
                                  "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", "-r", "30", os.path.join(args.preview, "clip.mp4")],
                                 stdin=subprocess.PIPE)
            for f in frames:
                x, y = int(rng.integers(0, 272)) * 2, int(rng.integers(0, 121)) * 2
                im = Image.fromarray(f).convert("RGBA")
                im.alpha_composite(grain.crop((x, y, x + W, y + H)))
                p.stdin.write(im.convert("RGB").resize((960, 540), Image.Resampling.BILINEAR).tobytes())
            p.stdin.close()
            p.wait()
        print("wrote", args.preview, len(frames), "frames")
        return 0
    per = COLS * ROWS
    for k in range(0, len(frames), per):
        sheet = Image.new("RGB", (COLS * W, ROWS * H))
        for j, f in enumerate(frames[k:k + per]):
            sheet.paste(Image.fromarray(f), (j % COLS * W, j // COLS * H))
        path = f"{OUT}/clip_watchpost_{k // per + 1:02d}.jpg"
        sheet.save(os.path.join(ROOT, path), quality=82, subsampling=0, optimize=True)
        print("wrote", path)
    noise_texture().save(os.path.join(ROOT, OUT, "clip_noise.png"), optimize=True)
    print("wrote", OUT + "/clip_noise.png")
    return 0


if __name__ == "__main__":
    sys.exit(main())
