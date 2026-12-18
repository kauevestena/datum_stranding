"""The flash drive's video (specs/watchpost.md#the-video, C3.3b): its four
frames as textures for the terminal's window, graded as a cheap handheld
recording (washed colour, grain, scan lines, a dark edge).

- V1: a burned settlement beyond a fence, houses without roofs, smoke; the
  frame tilted as if held by hand.
- V2: the bodies laid out in a row under sheets, a child's shoe in the mud,
  white armbands seen from behind walking away. Aftermath only.
- V3: a title card, its date and place blurred past reading (no letters at
  all, so the frame needs no translation).
- V4: Kauê close to the camera: the engine capture of his bust kept at
  assets/kaue-frame.png (tools/gen_kaue.py, tools/omw_probe.sh --kaue),
  cropped and graded like the rest.

The subtitles are the string table's (story.watchpost.video.*), drawn by the
window over the frame, not burned in.

C5.8c: the final mission's last frame (specs/divide.md, stage 8), drawn the
same way but as a still, not a recording: the divide's crest at sunrise,
Luan kneeling in the grass with Kauê's body across his arms, the shield's
two halves beside them, all in silhouette against the low sun. Its line is
story.divide.end, drawn by the ending's window (scripts/datum/ending.lua).

Usage: python3 tools/gen_video.py           (writes content/textures/datum/video_V*.png and divide_end.png)
       python3 tools/gen_video.py --check   (regenerates and compares, writes nothing)
"""
import argparse
import math
import os
import struct
import sys
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import gen_valley  # noqa: E402
from procnoise import fbm, hash01, smoothstep, value_noise  # noqa: E402

SEED = 5141
W, H = 480, 270
CAPTURE = "assets/kaue-frame.png"
CROP = (300, 140, 680, 383)   # x, y, width, height in the 1280x720 capture
FRAMES = ("V1", "V2", "V3", "V4")
LAST_FRAME = "content/textures/datum/divide_end.png"


def out_path(frame):
    return f"content/textures/datum/video_{frame}.png"


def decode_png(data):
    """Width, height and RGB rows of an 8-bit RGB or RGBA PNG, any filter."""
    assert data[:8] == b"\x89PNG\r\n\x1a\n", "not a PNG"
    pos, idat = 8, b""
    while pos < len(data):
        length, tag = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if tag == b"IHDR":
            w, h, depth, colour, _, _, interlace = struct.unpack(">IIBBBBB", body)
            assert depth == 8 and colour in (2, 6) and interlace == 0, "only 8-bit RGB(A), not interlaced"
            bpp = 3 if colour == 2 else 4
        elif tag == b"IDAT":
            idat += body
        pos += 12 + length
    raw, stride, rows, prev = zlib.decompress(idat), w * bpp, [], bytearray(w * bpp)
    for y in range(h):
        f, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b, c = prev[i], (prev[i - bpp] if i >= bpp else 0)
            if f == 1:
                line[i] = (line[i] + a) & 255
            elif f == 2:
                line[i] = (line[i] + b) & 255
            elif f == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(bytes(line) if bpp == 3 else bytes(v for k, v in enumerate(line) if k % 4 != 3))
        prev = line
    return w, h, rows


class Image:
    """RGB in 0..1, row-major, origin top left."""

    def __init__(self, fill=(0.0, 0.0, 0.0)):
        self.px = [list(fill) for _ in range(W * H)]

    def get(self, x, y):
        return self.px[min(H - 1, max(0, y)) * W + min(W - 1, max(0, x))]

    def blend(self, x, y, rgb, a):
        if 0 <= x < W and 0 <= y < H and a > 0.0:
            p = self.px[y * W + x]
            for k in range(3):
                p[k] += (rgb[k] - p[k]) * min(1.0, a)

    def polygon(self, pts, rgb, a=1.0):
        """Fills a polygon (even-odd rule), pixel centres inside."""
        y0, y1 = max(0, int(min(p[1] for p in pts))), min(H - 1, int(max(p[1] for p in pts)) + 1)
        for y in range(y0, y1 + 1):
            yc, xs = y + 0.5, []
            for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[:1]):
                if (ay <= yc) != (by <= yc):
                    xs.append(ax + (yc - ay) * (bx - ax) / (by - ay))
            xs.sort()
            for xa, xb in zip(xs[::2], xs[1::2]):
                for x in range(max(0, int(xa + 0.5)), min(W, int(xb + 0.5))):
                    self.blend(x, y, rgb, a)

    def ellipse(self, cx, cy, rx, ry, rgb, a=1.0, soft=1.0):
        for y in range(max(0, int(cy - ry - soft)), min(H, int(cy + ry + soft) + 1)):
            for x in range(max(0, int(cx - rx - soft)), min(W, int(cx + rx + soft) + 1)):
                d = math.hypot((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry)
                self.blend(x, y, rgb, a * (1.0 - smoothstep(1.0 - soft / max(rx, ry), 1.0, d)))

    def line(self, x0, y0, x1, y1, width, rgb, a=1.0):
        dx, dy = x1 - x0, y1 - y0
        n = math.hypot(dx, dy) or 1.0
        ox, oy = -dy / n * width / 2.0, dx / n * width / 2.0
        self.polygon([(x0 + ox, y0 + oy), (x1 + ox, y1 + oy), (x1 - ox, y1 - oy), (x0 - ox, y0 - oy)], rgb, a)


def mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def settlement():
    """V1: a burned settlement beyond a fence, smoke over it, held by hand."""
    img, s = Image(), SEED + 1
    horizon = 150
    for y in range(H):
        for x in range(W):
            if y < horizon:
                t = y / horizon
                c = mix((0.62, 0.63, 0.62), (0.74, 0.73, 0.70), t)
                cloud = fbm(x / 90.0, y / 40.0, s, 3) * 0.06
                img.px[y * W + x] = [v + cloud for v in c]
            else:
                t = (y - horizon) / (H - horizon)
                g = fbm(x / 30.0, y / 12.0, s + 5, 3) * 0.05
                img.px[y * W + x] = [v + g for v in mix((0.36, 0.34, 0.28), (0.24, 0.21, 0.16), t)]
    # The houses: walls without roofs, their tops broken, windows open.
    for i, (x0, w, h) in enumerate(((40, 70, 46), (128, 54, 38), (196, 92, 52), (306, 60, 34), (380, 78, 44))):
        top = []
        for k in range(9):
            jag = (hash01(i, k, s + 9) - 0.5) * 14.0 if 0 < k < 8 else 0.0
            top.append((x0 + w * k / 8.0, horizon - h + abs(jag) + (h * 0.25 if k in (3, 4, 5) and i % 2 else 0)))
        wall = (0.20, 0.18, 0.16) if i % 2 else (0.27, 0.24, 0.21)
        img.polygon([(x0, horizon + 4)] + top + [(x0 + w, horizon + 4)], wall)
        for k in range(2):
            wx = x0 + w * (0.22 + 0.42 * k)
            img.polygon([(wx, horizon - h * 0.55), (wx + w * 0.16, horizon - h * 0.55),
                         (wx + w * 0.16, horizon - h * 0.2), (wx, horizon - h * 0.2)], (0.07, 0.06, 0.06))
        img.polygon([(x0 - 4, horizon + 4), (x0 + w + 6, horizon + 4), (x0 + w + 2, horizon + 9),
                     (x0, horizon + 8)], (0.12, 0.11, 0.10), 0.8)                          # ash at the foot
    # Smoke rising from two of them and drifting right.
    for cx in (230.0, 70.0, 400.0):
        for y in range(0, horizon):
            rise = (horizon - y) / horizon
            centre, half = cx + rise * 60.0, 10.0 + rise * 46.0
            for x in range(max(0, int(centre - half)), min(W, int(centre + half))):
                d = abs(x - centre) / half
                n = fbm(x / 22.0, (y + rise * 30.0) / 18.0, s + 21 + int(cx), 3) * 0.5 + 0.5
                img.blend(x, y, (0.30, 0.30, 0.31), (1.0 - d * d) * smoothstep(0.35, 0.75, n) * 0.85 * (1.0 - rise * 0.4))
    # The fence in front: posts and three wires, close to the lens.
    for k in range(7):
        px = 12 + k * 78 + (hash01(k, 1, s + 30) - 0.5) * 10
        img.polygon([(px, 96), (px + 9, 98), (px + 11, H), (px - 2, H)], (0.16, 0.13, 0.10))
    for wy in (128.0, 168.0, 210.0):
        for k in range(6):
            x0, x1 = 12 + k * 78 + 6, 12 + (k + 1) * 78 + 6
            for i in range(24):
                t0, t1 = i / 24.0, (i + 1) / 24.0
                sag0, sag1 = 7.0 * math.sin(math.pi * t0), 7.0 * math.sin(math.pi * t1)
                img.line(x0 + (x1 - x0) * t0, wy + sag0, x0 + (x1 - x0) * t1, wy + sag1, 1.6, (0.12, 0.11, 0.10))
            for i in range(6):                                                              # barbs
                bx = x0 + (x1 - x0) * (i + 0.5) / 6.0
                by = wy + 7.0 * math.sin(math.pi * (i + 0.5) / 6.0)
                img.line(bx - 3, by - 3, bx + 3, by + 3, 1.2, (0.12, 0.11, 0.10))
                img.line(bx - 3, by + 3, bx + 3, by - 3, 1.2, (0.12, 0.11, 0.10))
    return tilt(img, -2.2, 0.0)


def figure(img, cx, base, height, rgb):
    """A person seen from behind: legs, coat, head; a white band on each arm."""
    u = height / 10.0
    img.polygon([(cx - 1.3 * u, base), (cx - 0.3 * u, base), (cx - 0.2 * u, base - 4.5 * u),
                 (cx - 1.2 * u, base - 4.5 * u)], rgb)
    img.polygon([(cx + 0.3 * u, base - 0.2 * u), (cx + 1.3 * u, base - 0.4 * u), (cx + 1.2 * u, base - 4.5 * u),
                 (cx + 0.2 * u, base - 4.5 * u)], rgb)
    img.polygon([(cx - 1.8 * u, base - 4.0 * u), (cx + 1.8 * u, base - 4.0 * u), (cx + 1.6 * u, base - 8.2 * u),
                 (cx - 1.6 * u, base - 8.2 * u)], rgb)
    for side in (-1.0, 1.0):
        x = cx + side * 2.15 * u
        img.polygon([(x - 0.5 * u, base - 4.4 * u), (x + 0.5 * u, base - 4.4 * u), (x + 0.4 * u, base - 8.0 * u),
                     (x - 0.4 * u, base - 8.0 * u)], rgb)
        img.polygon([(x - 0.55 * u, base - 6.4 * u), (x + 0.55 * u, base - 6.4 * u), (x + 0.5 * u, base - 7.1 * u),
                     (x - 0.5 * u, base - 7.1 * u)], (0.93, 0.93, 0.90))                         # the armband
    img.ellipse(cx, base - 9.0 * u, 0.95 * u, 1.05 * u, rgb)


def sheet(img, x0, x1, base, h, head_left):
    """A body under a sheet lying across the frame: a long low mound, the head
    a rounder rise at one end, the feet a smaller one, folds between."""
    pts, n = [], 28
    for i in range(n + 1):
        t = i / n
        u = t if head_left else 1.0 - t
        rise = 0.62 + 0.38 * smoothstep(0.0, 0.16, u) * (1.0 - smoothstep(0.16, 0.26, u))   # the head
        rise = max(rise, 0.78 * (1.0 - smoothstep(0.30, 0.60, abs(u - 0.45) * 2.0)))          # chest
        rise *= smoothstep(0.0, 0.05, t) * smoothstep(0.0, 0.05, 1.0 - t) * 0.85 + 0.15
        pts.append((x0 + (x1 - x0) * t, base - h * rise))
    img.ellipse((x0 + x1) / 2.0 + 4, base + 2, (x1 - x0) / 2.0 + 6, h * 0.30, (0.10, 0.08, 0.06), 0.75, soft=5.0)
    img.polygon([(x1 + 2, base + 1)] + pts[::-1] + [(x0 - 2, base + 1)], (0.58, 0.57, 0.54))   # in shade
    lit = [(x, base - (base - y) * 0.92 - h * 0.08) for x, y in pts[2:-2]]
    img.polygon([(lit[-1][0], base - h * 0.30)] + lit[::-1] + [(lit[0][0], base - h * 0.30)], (0.82, 0.81, 0.77))
    for f in range(3):
        fx = x0 + (x1 - x0) * (0.38 + 0.16 * f)
        img.line(fx, base - h * 0.55, fx + h * 0.25, base - h * 0.2, 1.2, (0.66, 0.65, 0.62), 0.6)


def aftermath():
    """V2: the bodies under sheets in a row, a child's shoe, armbands walking off."""
    img, s = Image(), SEED + 2
    horizon = 92
    for y in range(H):
        for x in range(W):
            if y < horizon:
                c = mix((0.66, 0.66, 0.64), (0.58, 0.58, 0.55), y / horizon)
            else:
                t = (y - horizon) / (H - horizon)
                c = mix((0.33, 0.29, 0.22), (0.22, 0.18, 0.13), t)
                puddle = smoothstep(0.66, 0.72, fbm(x / 46.0, y / 9.0, s, 3) * 0.5 + 0.5)
                c = mix(c, (0.44, 0.43, 0.40), puddle * 0.55)
                c = tuple(v + 0.05 * fbm(x / 9.0, y / 4.0, s + 3, 2) for v in c)
            img.px[y * W + x] = list(c)
    for k, (cx, h) in enumerate(((330, 52), (372, 48), (408, 45))):                         # walking away
        figure(img, cx + hash01(k, 0, s) * 8, horizon + 16 + 2 * k, h, (0.13, 0.13, 0.12))
    # The row: five bodies side by side, going away from the camera, one small.
    for k in range(5):
        d = 0.55 + 0.45 * k / 4.0                                                           # nearer, larger
        base = 140 + 30 * k
        length = (64 if k == 2 else 112) * d
        x0 = 150 - 120 * d
        sheet(img, x0, x0 + length * 2.0, base, 36 * d, True)
    # The child's shoe, close, in the mud by the frame's foot.
    img.ellipse(392, 246, 22, 7, (0.10, 0.09, 0.08), 0.5, soft=4.0)
    img.polygon([(372, 246), (410, 242), (414, 234), (402, 228), (390, 230), (376, 236)], (0.62, 0.20, 0.18))
    img.polygon([(390, 230), (402, 228), (400, 220), (391, 222)], (0.55, 0.17, 0.15))
    img.line(374, 246, 411, 242, 3.0, (0.85, 0.82, 0.75))                                  # its sole
    img.line(386, 232, 398, 236, 1.2, (0.85, 0.82, 0.75), 0.8)                             # laces
    return tilt(img, 1.4, 0.0)


def title_card():
    """V3: a dark card, two lines of white characters smeared past reading."""
    img, s = Image((0.03, 0.03, 0.035)), SEED + 3
    ink = Image((0.0, 0.0, 0.0))
    for row, (y, n) in enumerate(((112, 14), (146, 19))):
        x = (W - n * 13) / 2.0
        for k in range(n):
            if hash01(k, row, s) < 0.14:
                x += 13
                continue
            h = 14 + (4 if hash01(k, row, s + 1) < 0.3 else 0)
            for b in range(3):
                bx = x + hash01(k, b, s + 2 + row) * 6
                by = y - h + hash01(b, k, s + 5 + row) * h
                ink.polygon([(bx, by), (bx + 3.0, by), (bx + 3.0, by + 4 + 8 * hash01(k, b, s + 7)),
                             (bx, by + 4 + 8 * hash01(k, b, s + 7))], (1.0, 1.0, 1.0))
            x += 13
    ink = blur(blur(ink, 4), 4)                                                             # smeared
    for i, p in enumerate(ink.px):
        y, x = divmod(i, W)
        smear = 0.2 * value_noise(x / 3.0, y / 30.0, s + 11)
        img.blend(x, y, (0.86, 0.86, 0.80), min(1.0, p[0] * 2.2 + smear * p[0]))
    return img


def kaue(capture):
    """V4: the capture of Kauê's bust, cropped round his face (CROP, clear of
    the HUD's corners) and scaled to the frame."""
    cw, ch, rows = capture
    assert (cw, ch) == (1280, 720), f"the capture is {cw}x{ch}, not the probe's 1280x720"
    x0, y0, cwid, chei = CROP
    img = Image()
    for y in range(H):
        for x in range(W):
            r = rows[int(y0 + (y + 0.5) * chei / H)]
            i = 3 * int(x0 + (x + 0.5) * cwid / W)
            img.px[y * W + x] = [r[i] / 255.0, r[i + 1] / 255.0, r[i + 2] / 255.0]
    return tilt(img, 0.8, 0.0)


def last_frame():
    """The divide at sunrise: the crest's grass, the low sun to the right,
    and in silhouette against it Luan kneeling with Kauê's body across his
    arms, the shield's two halves in the grass beside them."""
    img, s = Image(), SEED + 7
    sun = (372.0, 150.0)
    def crest(x):
        return 168.0 + 10.0 * math.sin(x / 140.0 + 0.6) + 3.0 * value_noise(x / 25.0, 0.0, s)
    for y in range(H):
        for x in range(W):
            if y < crest(x):
                t = y / 170.0
                c = mix((0.36, 0.44, 0.58), (0.96, 0.74, 0.46), smoothstep(0.15, 1.0, t))
                glow = math.exp(-math.hypot(x - sun[0], (y - sun[1]) * 1.6) / 70.0)
                c = mix(c, (1.0, 0.90, 0.68), glow * 0.85)
                c = tuple(v + fbm(x / 120.0, y / 22.0, s + 1, 3) * 0.035 for v in c)
            else:
                t = (y - crest(x)) / (H - crest(x) + 1.0)
                c = mix((0.30, 0.27, 0.16), (0.12, 0.12, 0.08), smoothstep(0.0, 0.9, t))
                rim = math.exp(-(y - crest(x)) / 3.0) * math.exp(-abs(x - sun[0]) / 180.0)
                c = mix(c, (0.92, 0.70, 0.40), rim * 0.7)
                c = tuple(v + fbm(x / 14.0, y / 5.0, s + 2, 3) * 0.04 for v in c)
            img.px[y * W + x] = list(c)
    img.ellipse(sun[0], sun[1], 13, 13, (1.0, 0.97, 0.88), 1.0, soft=3.0)
    # The two figures, a warm rim on the sun's side first, then the dark shape.
    u, x0, g = 9.0, 196.0, 214.0
    def shapes(dx, dy, rgb, a):
        def limb(p, q, w):
            (px, py), (qx, qy) = (p[0] + dx, p[1] + dy), (q[0] + dx, q[1] + dy)
            img.line(px, py, qx, qy, w, rgb, a)
            img.ellipse(px, py, w / 2.0, w / 2.0, rgb, a)
            img.ellipse(qx, qy, w / 2.0, w / 2.0, rgb, a)
        def head(c, r):
            img.ellipse(c[0] + dx, c[1] + dy, r, r * 1.08, rgb, a)
        # Luan, sitting back on his heels, facing the sun, bent over him, the head bowed.
        knee, foot, hip = (x0, g - 0.6 * u), (x0 - 24, g - 0.5 * u), (x0 - 15, g - 2.7 * u)
        shoulder = (x0 - 3, g - 6.3 * u)
        limb(foot, knee, 1.2 * u)
        limb(knee, hip, 1.8 * u)
        limb(hip, shoulder, 2.5 * u)
        head((x0 + 5, g - 6.9 * u), 0.92 * u)
        # Kauê across his lap: the head held up in his arms, the body sloping to the grass, the legs along it.
        kh, ks, kp, kf = (x0 + 9, g - 3.5 * u), (x0 + 18, g - 2.6 * u), (x0 + 46, g - 1.0 * u), (x0 + 90, g - 0.55 * u)
        head(kh, 0.85 * u)
        limb(ks, kp, 2.1 * u)
        limb(kp, kf, 1.25 * u)
        limb((x0 + 24, g - 2.3 * u), (x0 + 29, g - 0.3 * u), 0.6 * u)                        # his arm, fallen
        # Luan's arms round him: under his shoulders and across his chest.
        limb((shoulder[0] + 2, shoulder[1] + 0.6 * u), (x0 + 13, g - 2.9 * u), 0.85 * u)
        limb((shoulder[0] - 2, shoulder[1] + 1.2 * u), (x0 + 24, g - 2.5 * u), 0.85 * u)
        # The shield's halves in the grass, past his feet.
        for k, (hx, tiltk) in enumerate(((x0 + 116, 0.25), (x0 + 134, -0.35))):
            pts = [(hx + 11 * math.cos(math.pi * i / 10.0 + tiltk), g - 0.3 * u - 6 * math.sin(math.pi * i / 10.0))
                   for i in range(11)]
            img.polygon([(x + dx, y + dy) for x, y in pts], rgb, a)
    shapes(1.5, -0.5, (1.0, 0.80, 0.52), 0.9)
    shapes(0.0, 0.0, (0.07, 0.06, 0.06), 1.0)
    # Grass blades in front, against the light.
    for k in range(140):
        bx = hash01(k, 1, s + 3) * W
        by = 226 + hash01(k, 2, s + 3) * 44
        h = 6 + hash01(k, 3, s + 3) * 16
        lean = (hash01(k, 4, s + 3) - 0.5) * 8
        img.line(bx, by, bx + lean, by - h, 1.1, (0.08, 0.08, 0.05), 0.85)
    return img


def grade_still(img):
    """The last frame's look: warm, a dark edge and light grain, no scan lines."""
    s = SEED + 60
    rows = []
    for y in range(H):
        row = bytearray()
        for x in range(W):
            r, g, b = img.px[y * W + x]
            dx, dy = (x - W / 2.0) / (W / 2.0), (y - H / 2.0) / (H / 2.0)
            edge = 1.0 - 0.45 * smoothstep(0.6, 1.5, math.hypot(dx, dy * 0.9))
            grain = (hash01(x, y, s) - 0.5) * 0.04
            row += bytes(max(0, min(255, int(round((v * edge + grain) * 255.0)))) for v in (r, g, b))
        rows.append(bytes(row))
    return gen_valley.png(W, H, rows)


def tilt(img, degrees, shift):
    """Rotates about the centre (nearest pixel), zoomed in to keep the edges filled."""
    a, out = math.radians(degrees), Image()
    zoom = 1.0 / (1.0 + abs(math.sin(a)) * 1.8)
    ca, sa = math.cos(a) * zoom, math.sin(a) * zoom
    for y in range(H):
        for x in range(W):
            dx, dy = x - W / 2.0, y - H / 2.0
            out.px[y * W + x] = list(img.get(int(W / 2.0 + ca * dx - sa * dy + shift), int(H / 2.0 + sa * dx + ca * dy)))
    return out


def blur(img, r):
    """A box blur of radius r, horizontal then vertical, edges clamped."""
    def run(get, n, put):
        acc = [sum(get(i)[k] for i in range(-r, r + 1)) for k in range(3)]
        for i in range(n):
            put(i, [v / (2 * r + 1) for v in acc])
            a, b = get(i + r + 1), get(i - r)
            for k in range(3):
                acc[k] += a[k] - b[k]
    mid, out = Image(), Image()
    for y in range(H):
        run(lambda i: img.get(i, y), W, lambda i, v: mid.px.__setitem__(y * W + i, v))
    for x in range(W):
        run(lambda i: mid.get(x, i), H, lambda i, v: out.px.__setitem__(i * W + x, v))
    return out


def grade(img, frame):
    """The recording's look: washed colour toward green-grey, crushed blacks,
    grain, scan lines, a dark edge; the same for every frame."""
    s = SEED + 50 + FRAMES.index(frame)
    rows = []
    for y in range(H):
        row = bytearray()
        scan = 0.94 if y % 2 else 1.0
        for x in range(W):
            r, g, b = img.px[y * W + x]
            lum = 0.3 * r + 0.59 * g + 0.11 * b
            r, g, b = (lum + (r - lum) * 0.45, lum + (g - lum) * 0.45 + 0.012, lum + (b - lum) * 0.45 - 0.01)
            dx, dy = (x - W / 2.0) / (W / 2.0), (y - H / 2.0) / (H / 2.0)
            edge = 1.0 - 0.55 * smoothstep(0.55, 1.45, math.hypot(dx, dy * 0.9))
            grain = (hash01(x, y, s) - 0.5) * 0.10
            out = []
            for v in (r, g, b):
                v = 0.04 + (v - 0.04) * 1.15                                               # contrast
                v = (v * edge + grain) * scan
                out.append(max(0, min(255, int(round(v * 255.0)))))
            row += bytes(out)
        rows.append(bytes(row))
    return gen_valley.png(W, H, rows)


def build():
    with open(os.path.join(ROOT, CAPTURE), "rb") as f:
        capture = decode_png(f.read())
    sources = {"V1": settlement, "V2": aftermath, "V3": title_card, "V4": lambda: kaue(capture)}
    files = {out_path(fr): grade(sources[fr](), fr) for fr in FRAMES}
    files[LAST_FRAME] = grade_still(last_frame())
    return files


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="regenerate and compare, write nothing")
    args = ap.parse_args()
    files, bad = build(), 0
    for rel, data in files.items():
        path = os.path.join(ROOT, rel)
        if args.check:
            with open(path, "rb") as f:
                if decode_png(f.read()) != decode_png(data):   # the pixels, whatever zlib packed them as
                    print("DIFFERS", rel)
                    bad += 1
        else:
            with open(path, "wb") as f:
                f.write(data)
            print("wrote", rel)
    if args.check:
        print("video frames OK" if not bad else f"{bad} video frame(s) differ")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
