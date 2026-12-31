"""First rough sculpts of the risen insects that are not in the game yet
(specs/bestiary.md): still figures, for the wiki's concept pictures
(tools/gen_wiki_images.py) and for the owner to judge before each is built
(C7.3 to C7.7). Only the Rhinoceros Bug is left. Nothing here ships. When a kind is built, its sculpt goes from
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
from sculptkit import blob, foot, limb, rings, shell, spike, tube  # noqa: E402

SIDES = ((-1.0, "l"), (1.0, "r"))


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
