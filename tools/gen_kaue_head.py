"""Kauê's head for the game (C6.2, specs/divide.md#ground-and-engine-placement):
the man sculpted for the flash drive's video (tools/clip_face.py), wrapped in a
mesh light enough to be drawn live, with his skin, beard, hair and eyes baked
into one texture. His figure (tools/gen_kaue_figure.py) and the bust to judge
him by (tools/gen_kaue.py) wear it.

The wrap is a grid of meridians and parallels round his head, closer together
over the face, let down onto the sculpted surface from outside; the ears are
two small shells of their own, and the scarf is wound from the clip's three
turns. Every texel then looks up the sculpture's own colour where it lies,
with what a mesh this coarse cannot carry: the shade in the folds, and the
relief of the lines, the beard and the cloth.

It needs numpy and Pillow, so its results are kept: tools/kaue_head.json (the
mesh, in metres in the figure's bind pose) and textures/datum/kaue_face.png.
tools/gen_valley.py, which has neither, only reads the first.

Usage: python3 tools/gen_kaue_head.py [--check]
--check builds it again and compares, to a hundredth of a millimetre and one
step of colour in 255 (numpy's last digits differ between processors).
"""
import json
import math
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import clip_face as cf  # noqa: E402
import gen_kaue  # noqa: E402
from gen_clip import fbm, noise  # noqa: E402

F = np.float32
MESH = os.path.join(ROOT, "tools", "kaue_head.json")
TEXTURE = os.path.join(ROOT, "content", "textures", "datum", "kaue_face.png")
SIZE = 1024
# The texture's parts: (left, top, width, height) in pixels.
HEAD, SCARF, EAR = (0, 0, 1024, 672), (0, 672, 768, 352), (768, 672, 256, 352)
CENTRE = np.array([0, 0.0, 1.672])
SKIN = np.array([0.415, 0.258, 0.176])       # the sculpture's bare skin, which the figure's hands must match
FACE = cf.Face(noise, fbm, stern=0.35)


# ---------------------------------------------------------------- the surface

def bald(p):
    """The head without its ears, the eyeballs in it."""
    q = FACE.fold(p)
    d = FACE.sdf(p)
    ear = cf.ball(q, (0.0770, -0.0060, 1.6830), (0.0050, 0.0160, 0.0290), (12, 10, 26))
    # Where the ear is what is near, the side of the skull behind it.
    side = cf.ball(q, (0, -0.012, 1.690), (0.0745, 0.0930, 0.0900))
    d = np.where(ear < d + 0.004, np.maximum(d, side), d)
    # The cheekbones end in a ledge below the temples, which the video's light
    # hides and the open sky does not: planed off.
    cheek = cf.ball(q, (0, 0, 1.670), (0.0735, 0.1060, 0.1600)) - 0.02 * (cf.smooth(1.688, 1.716, p[..., 2]) + cf.smooth(1.646, 1.626, p[..., 2]) + 2 * cf.smooth(0.062, 0.036, q[..., 0]))
    d = -cf.join(-d, -cheek, 0.012)
    return np.minimum(d, eyeball(p))


def eyeball(p):
    return np.minimum(*(np.linalg.norm(p - (cf.EYE * [s, 1, 1] + [0, 0, -0.008 * cf.EYE[0] * s]).astype(F), axis=-1) - cf.EYE_R
                        for s in (-1, 1)))


def ears(p):
    """The ears, thicker inward than the sculpture's: no sky shows behind them."""
    q = FACE.fold(p)
    ear = cf.ball(q, (0.0735, -0.0060, 1.6830), (0.0095, 0.0160, 0.0290), (12, 10, 26))
    return cf.carve(ear, cf.ball(q, (0.0835, 0.0010, 1.6860), (0.0062, 0.0095, 0.0190), (12, 10, 26)), 0.0040)


def slope(f, p, h):
    h = F(h)
    n = np.stack([f(p + h * cf.v(*k)) - f(p - h * cf.v(*k)) for k in np.eye(3)], -1)
    return n / (np.linalg.norm(n, axis=-1, keepdims=True) + 1e-9)


def let_down(f, o, d, far):
    """From far out along each ray back to its origin: the outermost surface."""
    t = np.full(o.shape[:-1], far, F)
    for _ in range(90):
        t = t - np.clip(f(o + d * t[..., None]), -0.002, 0.02) * 0.7
    return o + d * t[..., None]


def spread(keys, n):
    """n + 1 angles between the first and last key, by how many fall in each span."""
    at = [k[0] for k in keys]
    share = np.cumsum([0] + [k[1] for k in keys[:-1]])
    return np.interp(np.linspace(0, share[-1], n + 1), share, at)


def settle(f, p, rounds, wrap):
    """Even the grid out along the surface a little, and hold it to it."""
    for _ in range(rounds):
        q = p.copy()
        across = (np.roll(p[:, :-1], 1, 1) + np.roll(p[:, :-1], -1, 1)) / 2 if wrap else None
        q[1:-1, :-1] += 0.35 * ((across[1:-1] + (p[:-2, :-1] + p[2:, :-1]) / 2) / 2 - p[1:-1, :-1])
        q[:, -1] = q[:, 0]
        n = slope(f, q, 0.0015)
        p = q - n * f(q)[..., None]
    return p


def head_grid(f=None):
    f = f or bald
    half = spread([(0, 11), (32, 8), (62, 5), (105, 5), (180, 0)], 29)
    yaw = np.radians(np.concatenate([-half[::-1], half[1:]]))
    pitch = np.radians(spread([(88, 6), (40, 9), (12, 20), (-32, 6), (-58, 0)], 41))[:, None]
    d = np.stack(np.broadcast_arrays(np.sin(yaw) * np.cos(pitch), np.cos(yaw) * np.cos(pitch), np.sin(pitch)), -1).astype(F)
    p = settle(f, let_down(f, np.broadcast_to(CENTRE.astype(F), d.shape), d, 0.19), 3, True)
    # Down inside the scarf, on the neck.
    neck = [np.stack([r * np.sin(yaw), r * np.cos(yaw) - 0.012, np.full_like(yaw, z)], -1).astype(F) for r, z in ((0.053, 1.565), (0.055, 1.520))]
    return np.concatenate([p, np.stack(neck)])


def scarf_grid(f=None):
    f = f or cf.scarf(noise, fbm)
    a = np.linspace(-math.pi, math.pi, 41)
    s = np.radians(np.linspace(112, -100, 15))[:, None]
    out = np.stack(np.broadcast_arrays(np.sin(a) * np.cos(s), np.cos(a) * np.cos(s), np.sin(s)), -1).astype(F)
    o = np.stack(np.broadcast_arrays(0.062 * np.sin(a), 0.062 * np.cos(a) - 0.004, np.full_like(s, 1.532)), -1).astype(F)
    p = let_down(f, o, out, 0.085)
    # Where one turn rides over the next the rays jump: eased, or it tears.
    for _ in range(3):
        across = (np.roll(p[:, :-1], 1, 1) + np.roll(p[:, :-1], -1, 1)) / 2
        q = p.copy()
        q[1:-1, :-1] += 0.40 * ((across[1:-1] + (p[:-2, :-1] + p[2:, :-1]) / 2) / 2 - p[1:-1, :-1])
        q[:, -1] = q[:, 0]
        p = q
    return p


def ear_grid(side):
    a = np.linspace(0, 2 * math.pi, 17)
    b = np.radians(np.linspace(-90, 90, 8))[:, None]
    d = np.stack(np.broadcast_arrays(np.sin(b), np.cos(b) * np.cos(a), np.cos(b) * np.sin(a)), -1).astype(F)
    o = np.broadcast_to(np.array([0.0730, -0.0060, 1.6830], F), d.shape)
    p = let_down(ears, o, d, 0.034)
    return p * np.array([side, 1, 1], F) + np.array([0, 0, -0.008 * 0.077 * side], F)


# ---------------------------------------------------------------- the texture

def texels(grid, box):
    """A point for every pixel of a grid's part of the texture. Half a pixel
    in, so that a triangle's corners take their own colour."""
    rows, cols = grid.shape[:2]
    y, x = np.meshgrid((np.arange(box[3]) - 0.5) / (box[3] - 2) * (rows - 1), (np.arange(box[2]) - 0.5) / (box[2] - 2) * (cols - 1), indexing="ij")
    y, x = np.clip(y, 0, rows - 1.0001), np.clip(x, 0, cols - 1.0001)
    i, j = y.astype(int), x.astype(int)
    v, u = (y - i)[..., None], (x - j)[..., None]
    return ((grid[i, j] * (1 - u) + grid[i, j + 1] * u) * (1 - v) + (grid[i + 1, j] * (1 - u) + grid[i + 1, j + 1] * u) * v).astype(F)


def onto(f, p, rounds=4):
    for _ in range(rounds):
        p = p - slope(f, p, 0.0006) * np.clip(f(p), -0.004, 0.004)[..., None]
    return p


def straight_in(p, f=None):
    """Points of the wrap, each let down on its own ray from the head's middle:
    the nearest point of the surface can be inside the mouth or a nostril.
    The neck in the scarf, below the rays, goes to the nearest."""
    f = f or bald
    d = p - CENTRE.astype(F)
    d = d / np.linalg.norm(d, axis=-1, keepdims=True)
    q = let_down(f, np.broadcast_to(CENTRE.astype(F), d.shape), d, 0.19)
    return np.where((d[..., 2] < math.sin(math.radians(-57)))[..., None], onto(f, p), q)


UP = np.array([0.0, 0.45, 0.89], F)       # the sky, and what he faces


def tone(c, like, target, power):
    """The sculpture's light as the engine's texture: `like` becomes `target`."""
    return (np.array(target) / 255 * (np.maximum(c, 0) / np.array(like)) ** power).astype(F)


def relit(c, fine, coarse, sky, depth, dark=0.42):
    """What the mesh's own normals cannot show: folds in shade, lines in relief."""
    return c * (dark + (1 - dark) * sky ** 1.2)[..., None] * np.clip(1 + depth * ((fine - coarse) @ UP), 0.45, 1.5)[..., None]


def head_colour(p):
    p = q = straight_in(p)
    eye = eyeball(p) < FACE.sdf(p) - 0.0001
    coarse, fine = slope(bald, q, 0.0040), FACE.normal(q)
    c, _, _ = FACE.colour(q)
    c = tone(c, SKIN, gen_kaue.COLOURS["skin"], 0.80)
    # The mouth is too small for the mesh: two lips in an even light, and the
    # line between them, instead of its folds in relief.
    a, z = np.abs(q[..., 0]), q[..., 2]
    mouth = cf.smooth(0.0290, 0.0230, a) * cf.smooth(1.6065, 1.6100, z) * cf.smooth(1.6290, 1.6262, z) * cf.smooth(0.080, 0.088, q[..., 1])
    sky = FACE.open(q, coarse)
    c = relit(c, coarse + (fine - coarse) * (1 - 0.85 * mouth)[..., None], coarse, sky + (0.86 - sky) * mouth, 0.55, 0.50)
    line = 1.6181 - 0.0022 * (a / 0.024) ** 2
    c = c * (1 - 0.90 * mouth * cf.bump(z, line, 0.0023) - 0.14 * mouth * cf.smooth(0, 0.0040, z - line))[..., None]
    # The eyes, under the lids' shade, with the sky's light in them.
    q = p[eye]
    side = np.sign(q[:, 0])[:, None]
    at = cf.EYE.astype(F) * np.concatenate([side, np.ones_like(side), np.ones_like(side)], 1) + np.concatenate([0 * side, 0 * side, -0.008 * F(cf.EYE[0]) * side], 1)
    n = q - at
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    e = np.zeros((len(q), 3), F)
    for s in (-1, 1):
        k = side[:, 0] == s
        look = np.array([-0.03 * s, 1.0, -0.01])
        e[k] = FACE.eye(n[k], s, look / np.linalg.norm(look))
    e = np.maximum(e, 0) ** 0.72 * (0.35 + 0.65 * FACE.open(at + n * cf.EYE_R, n))[:, None]
    glint = cf.smooth(0.0015, 0.0007, np.hypot(n[:, 0] * cf.EYE_R + 0.0024, n[:, 2] * cf.EYE_R - 0.0026))
    c[eye] = e + 0.32 * glint[:, None]
    return c


def ear_colour(p):
    q = onto(ears, p)
    coarse, fine = slope(ears, q, 0.0040), slope(ears, q, 0.0006)
    c = tone(np.broadcast_to(SKIN * [1.10, 0.92, 0.90], q.shape), SKIN, gen_kaue.COLOURS["skin"], 0.80)
    return relit(c, fine, coarse, np.clip(0.4 + FACE.open(q + coarse * 0.002, coarse), 0, 1), 0.6)


def scarf_colour(p):
    f = cf.scarf(noise, fbm)
    q = onto(f, p)
    coarse, fine = slope(f, q, 0.0060), slope(f, q, 0.0022)
    c = tone(cf.scarf_colour(q, noise, fbm), (0.40, 0.14, 0.082), np.array(gen_kaue.COLOURS["scarf"]) * 1.15, 0.80)
    sky = 1.0
    for r, w in ((0.006, 0.5), (0.016, 0.45)):
        sky = sky - w * np.clip(r - f(q + coarse * r), 0, r) / r
    return relit(c, fine, coarse, np.clip(sky, 0.1, 1), 0.32, 0.55)


# ---------------------------------------------------------------- the two together

def build(surface=bald, paint_head=head_colour, scarf=cf.scarf(noise, fbm), paint_scarf=scarf_colour, with_ears=True):
    """The mesh's parts and the texture: Kauê's, or another's (tools/gen_people_heads.py)
    whose surface, colours and neck cloth are given."""
    lift = np.array([0, 0, cf.LIFT], F)
    picture = np.zeros((SIZE, SIZE, 3), F)
    parts = {}

    def add(part, f, grid, box):
        n = slope(f, grid, 0.0030)
        if f is surface:
            # Round the mouth, the face's own roundness: the gap between the
            # lips would turn a whole row of the mesh dark.
            near = (cf.smooth(0.034, 0.024, np.abs(grid[..., 0])) * cf.smooth(1.600, 1.608, grid[..., 2]) * cf.smooth(1.636, 1.628, grid[..., 2])
                    * cf.smooth(0.075, 0.085, grid[..., 1]))[..., None]
            round_ = grid - np.array([0, 0.030, 1.620], F)
            n = n * (1 - 0.85 * near) + round_ / np.linalg.norm(round_, axis=-1, keepdims=True) * 0.85 * near
            n /= np.linalg.norm(n, axis=-1, keepdims=True)
        rows, cols = grid.shape[:2]
        # Split along the shorter diagonal; triangles of no size (the poles) go.
        at, flat, faces = grid.reshape(-1, 3), n.reshape(-1, 3), []
        for i in range(rows - 1):
            for j in range(cols - 1):
                a, b, c, d = (r * cols + s for r, s in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)))
                faces += [(a, b, c), (a, c, d)] if np.linalg.norm(at[a] - at[c]) < np.linalg.norm(at[b] - at[d]) else [(a, b, d), (b, c, d)]
        faces = np.array(faces)
        face = np.cross(at[faces[:, 1]] - at[faces[:, 0]], at[faces[:, 2]] - at[faces[:, 0]])
        some = np.linalg.norm(face, axis=1) >= 1e-8
        faces, face = faces[some], face[some]
        # A grid has one winding: outward, by most of its normals. Judged one by
        # one, a face in a deep fold, where they point in, would be a hole.
        if (face * flat[faces].sum(1)).sum() < 0:
            faces, face = faces[:, ::-1], -face
        own = np.zeros_like(flat)
        for corner in range(3):
            np.add.at(own, faces[:, corner], face)
        own /= np.maximum(np.linalg.norm(own, axis=1, keepdims=True), 1e-12)
        inward = (own * flat).sum(1) < 0
        flat[inward] = own[inward]
        left, top, w, h = box
        k = parts.setdefault(part, {"points": [], "normals": [], "uv": [], "faces": []})
        base = len(k["points"])
        for i in range(rows):
            for j in range(cols):
                k["points"].append([round(float(x), 5) for x in grid[i, j] + lift])
                k["normals"].append([round(float(x), 3) for x in n[i, j]])
                k["uv"].append([round((left + 1 + (w - 2) * j / (cols - 1)) / SIZE, 5), round((top + 1 + (h - 2) * i / (rows - 1)) / SIZE, 5)])
        k["faces"] += (faces + base).tolist()
        return texels(grid, box)

    work = ProcessPoolExecutor(os.cpu_count())

    def paint(box, colour, p):
        left, top, w, h = box
        picture[top:top + h, left:left + w] = np.concatenate(list(work.map(colour, np.array_split(p, 24))))

    p = add("head", surface, head_grid(surface), HEAD)
    paint(HEAD, paint_head, p)
    if with_ears:
        right = ear_grid(1)
        p = add("head", ears, right, EAR)
        paint(EAR, ear_colour, p)
        add("head", ears, ear_grid(-1), EAR)
    p = add("scarf", scarf, scarf_grid(scarf), SCARF)
    paint(SCARF, paint_scarf, p)
    work.shutdown()
    return parts, (np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8)


def keep(name, parts, picture, mesh, texture, check):
    """Write a head's mesh and texture, or compare them with what is kept."""
    if check:
        with open(mesh, encoding="utf-8") as f:
            kept = json.load(f)
        bad = [n for n in parts if n not in kept or parts[n]["faces"] != kept[n]["faces"]
               or np.abs(np.array(parts[n]["points"]) - np.array(kept[n]["points"])).max() > 1.5e-5]
        off = np.abs(np.asarray(Image.open(texture).convert("RGB")).astype(int) - picture.astype(int))
        if bad or (off > 1).mean() > 0.001:
            print(f"{name}: differs: {bad}, {(off > 1).mean():.4%} of the texture")
            return 1
        print(f"{name}: the mesh and the texture match")
        return 0
    with open(mesh, "w", encoding="utf-8") as f:
        json.dump(parts, f, separators=(",", ":"))
        f.write("\n")
    Image.fromarray(picture).save(texture, optimize=True)
    for n, k in parts.items():
        print(n, len(k["points"]), "points", len(k["faces"]), "triangles")
    print(os.path.getsize(mesh), "bytes of mesh,", os.path.getsize(texture), "of texture")
    return 0


def main():
    return keep("gen_kaue_head", *build(), MESH, TEXTURE, "--check" in sys.argv)


if __name__ == "__main__":
    sys.exit(main())
