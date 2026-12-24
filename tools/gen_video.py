"""The final mission's last frame (specs/divide.md, stage 8; C5.8c): a still,
the divide's crest at sunrise, Luan kneeling in the grass with Kauê's body
across his arms, the shield's two halves beside them, all in silhouette
against the low sun. Its line is story.divide.end, drawn by the ending's
window (scripts/datum/ending.lua). The flash drive's video, whose four stills
were drawn here too, is an animated clip now (tools/gen_clip.py, C3.5).

Usage: python3 tools/gen_video.py           (writes content/textures/datum/divide_end.png)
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
LAST_FRAME = "content/textures/datum/divide_end.png"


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


def build():
    return {LAST_FRAME: grade_still(last_frame())}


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
        print("the last frame OK" if not bad else "the last frame differs")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
