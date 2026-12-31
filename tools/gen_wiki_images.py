"""The wiki's portraits (specs/engineering.md#creature-and-character-pages).

    python3 tools/gen_wiki_images.py --studio DIR
        a portrait studio as an addon that never ships: an interior cell with
        a plain backdrop and three lamps, a two-metre ranging pole, and the
        concept sculpts of tools/gen_bug_concepts.py. Then
        tools/omw_probe.sh ENGINE SUITE --out CAP --display xvfb --studio DIR [--surveyor fem]
        photographs in it, with the game's own engine, everyone the wiki shows.
    python3 tools/gen_wiki_images.py --pick CAP [CAP ...]
        crops those captures into docs/images/ and draws the silhouettes of the
        people who are never seen in the game.

Needs numpy and Pillow.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import esm3  # noqa: E402
import gen_bug_concepts as bugs  # noqa: E402
import gen_valley  # noqa: E402
import meshkit as mk  # noqa: E402
import sculptkit as sk  # noqa: E402

CELL = "ds_studio"
OUT = os.path.join(ROOT, "docs", "images")
SIZE = (540, 720)            # the sidebar shows them at half this
AMBIENT, SUN = (74, 76, 80), (92, 88, 80)
# (id, radius m, colour, (x, y, z) m): the key light in front to one side, the
# fill, and one behind that draws the edges.
LAMPS = (("ds_studio_key", 16.0, (255, 240, 214), (-3.6, 5.2, 4.6)),
         ("ds_studio_fill", 14.0, (112, 124, 142), (4.6, 4.4, 2.2)),
         ("ds_studio_rim", 11.0, (150, 160, 170), (2.6, -2.2, 4.4)))


def backdrop():
    """A floor that curves up into a wall behind the sitter."""
    m = mk.Mesh()
    line = [(9.0 - 1.0 * k, 0.0) for k in range(13)]
    line += [(-3.0 - 3.0 * math.sin(a), 3.0 - 3.0 * math.cos(a)) for a in np.linspace(0.1, math.pi / 2, 12)] + [(-6.0, 5.0), (-6.0, 9.0), (-6.0, 14.0)]
    x = np.linspace(-14, 14, 29)
    g = np.array([[(q, y, z) for q in x] for y, z in line])
    uv = np.stack(np.broadcast_arrays(np.linspace(0, 1, len(x))[None], np.linspace(1, 0, len(line))[:, None]), -1)
    sk.surf(m, "backdrop", g, uv, np.array((0.0, -40.0, -40.0)))
    m.merge_collision_box((-14, -8, -0.4), (14, 10, 0.0))
    return m


def pole():
    """A surveyor's ranging pole: two metres, in half-metre bands."""
    m = mk.Mesh()
    for k in range(4):
        sk.tube(m, "red" if k % 2 else "white", [(0, 0, 0.5 * k + (0.06 if k == 0 else 0)), (0, 0, 0.5 * k + 0.5)], [0.016, 0.016], 12, 2, (False, k == 3))
    sk.spike(m, "steel", (0, 0, 0.07), (0, 0, 0.0), 0.016, 10)
    return m


def png(path, img):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    Image.fromarray(sk.to_rgb(img)).save(path)


def studio(out):
    units = gen_valley.UNITS_PER_METRE
    statics = {"ds_studio_backdrop": (backdrop(), {"backdrop": "textures/datum/studio_backdrop.png"}),
               "ds_studio_pole": (pole(), {c: f"textures/datum/studio_{c}.png" for c in ("red", "white", "steel")})}
    n = 512
    y, x = np.mgrid[0:n, 0:n] / n
    base = sk.mix(np.broadcast_to(np.array((104.0, 108.0, 100.0)), (n, n, 3)), np.array((62.0, 68.0, 64.0)), np.hypot((x - 0.5) * 1.8, (y - 0.42) * 1.2) * 1.3)
    png(f"{out}/textures/datum/studio_backdrop.png", base * (0.96 + 0.08 * sk.cloud(n, 6, 3))[..., None])
    for name, rgb in (("red", (168, 40, 30)), ("white", (214, 212, 204)), ("steel", (120, 122, 126))):
        png(f"{out}/textures/datum/studio_{name}.png", np.broadcast_to(np.array(rgb, float), (8, 8, 3)))
    for kind, (_, _, textures) in bugs.KINDS.items():
        for mat, img in textures().items():
            png(f"{out}/{bugs.texture_path(kind, mat)}", sk.dead(img))
        mesh = bugs.sculpt(kind)
        statics[f"ds_concept_{kind}"] = (mesh, {mat: bugs.texture_path(kind, mat) for mat in mesh.groups})
    records = []
    os.makedirs(f"{out}/meshes/datum", exist_ok=True)
    for rid, (mesh, mats) in statics.items():
        with open(f"{out}/meshes/datum/{rid}.dae", "wb") as f:
            f.write(mk.collada(mesh, mats, units, rid, tool="tools/gen_wiki_images.py"))
        records.append(esm3.stat(rid, f"datum/{rid}.dae"))
    refs = [(1, "ds_studio_backdrop", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), 1.0)]
    for k, (rid, radius, rgb, at) in enumerate(LAMPS):
        records.append(esm3.ligh(rid, int(radius * units), rgb))
        refs.append((k + 2, rid, tuple(c * units for c in at), (0.0, 0.0, 0.0), 1.0))
    records.append(esm3.interior_cell(CELL, "Portrait studio", AMBIENT, SUN, (60, 64, 62), 0.0, refs))
    with open(f"{out}/studio.omwaddon", "wb") as f:
        f.write(esm3.header(len(records), [(gen_valley.MASTER, 0)], author="Datum Stranding", description="the wiki's portrait studio (not shipped)") + b"".join(records))
    print("wrote", out)


# ---------------------------------------------------------------- pictures

def silhouette(shape):
    """A plain figure against the light, for someone never seen in the game."""
    k = 2
    w, h = SIZE[0] * k, SIZE[1] * k
    y, x = np.mgrid[0:h, 0:w]
    g = np.clip(1 - np.hypot((x / w - 0.5) * 1.3, y / h - 0.42), 0, 1)[..., None]
    img = Image.fromarray(sk.to_rgb(np.array((84.0, 92.0, 86.0)) * g + np.array((150.0, 156.0, 146.0)) * g ** 3 * 0.55))
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)

    def person(cx, foot, s, hat=None, stoop=0.0):
        def e(ax, ay, rx, ry):
            d.ellipse([cx + (ax - rx) * s, foot + (ay - ry) * s, cx + (ax + rx) * s, foot + (ay + ry) * s], fill=255)

        def p(*pts):
            d.polygon([(cx + a * s, foot + b * s) for a, b in pts], fill=255)
        e(stoop, -1.62, 0.105, 0.135)
        p((stoop - 0.055, -1.55), (stoop + 0.055, -1.55), (0.075 + stoop * 0.6, -1.40), (-0.075 + stoop * 0.6, -1.40))
        p((-0.24, -1.30), (-0.17, -1.40), (-0.06, -1.44), (0.06, -1.44), (0.17, -1.40), (0.24, -1.30), (0.23, -0.72), (0.21, 0.4), (-0.21, 0.4), (-0.23, -0.72))
        e(-0.19, -1.31, 0.075, 0.09), e(0.19, -1.31, 0.075, 0.09)
        p((-0.265, -1.31), (-0.17, -1.33), (-0.19, -0.70), (-0.30, -0.70)), p((0.265, -1.31), (0.17, -1.33), (0.19, -0.70), (0.30, -0.70))
        if hat == "helmet":
            e(stoop, -1.69, 0.135, 0.105)
            p((stoop - 0.16, -1.655), (stoop + 0.16, -1.655), (stoop + 0.145, -1.63), (stoop - 0.145, -1.63))
            d.line([(cx + 0.33 * s, foot - 1.62 * s), (cx + 0.16 * s, foot - 0.55 * s)], fill=255, width=int(0.045 * s))
        if hat == "brim":
            p((stoop - 0.21, -1.690), (stoop + 0.21, -1.690), (stoop + 0.19, -1.665), (stoop - 0.19, -1.665))
            p((stoop - 0.105, -1.69), (stoop - 0.09, -1.80), (stoop + 0.09, -1.80), (stoop + 0.105, -1.69))

    def tripod(cx, foot, s):
        d.ellipse([cx - 0.10 * s, foot - 1.60 * s, cx + 0.10 * s, foot - 1.52 * s], fill=255)
        d.rectangle([cx - 0.035 * s, foot - 1.54 * s, cx + 0.035 * s, foot - 1.30 * s], fill=255)
        for q in (-0.36, 0.02, 0.38):
            d.line([(cx, foot - 1.32 * s), (cx + q * s, foot + 0.1 * s)], fill=255, width=int(0.034 * s))
    if shape == "soldier":
        person(w * 0.50, h * 1.34, h * 0.70, "helmet")
    elif shape == "surveyor":
        person(w * 0.36, h * 1.12, h * 0.56, "brim", 0.03)
        tripod(w * 0.74, h * 1.06, h * 0.50)
    elif shape == "crew":
        for a, b, c, q in ((0.17, 0.93, 0.36, None), (0.40, 0.95, 0.39, "brim"), (0.60, 0.93, 0.35, None)):
            person(w * a, h * b, h * c, q)
        tripod(w * 0.84, h * 0.95, h * 0.38)
        d.rectangle([0, h * 0.94, w, h], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(2.2 * k))
    dark = Image.fromarray(np.broadcast_to(np.array((26, 32, 30), np.uint8), (h, w, 3)).copy())
    return Image.composite(dark, img, mask).resize(SIZE, Image.LANCZOS)


TOGETHER = ("townsman-a", "townswoman-a", "townswoman-b", "townsman-b")      # the four of the lower quarter
SILHOUETTES = {"luans-father": "soldier", "luans-uncle": "surveyor", "old-survey-crew": "crew"}


CONCEPT = b"concept"         # in the file of a picture of a kind not built yet (tools/build_wiki.py --check)


def save(name, img):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".jpg")
    img.convert("RGB").save(path, quality=88, optimize=True, progressive=True, **({"comment": CONCEPT} if name in bugs.KINDS else {}))
    print(f"{os.path.relpath(path, ROOT)}: {img.size[0]}x{img.size[1]}, {os.path.getsize(path) // 1024} KB")


def pick(captures):
    taken = {}
    for folder in captures:
        for f in sorted(os.listdir(folder)):
            if f.startswith("wiki-") and f.endswith(".png"):
                img = Image.open(os.path.join(folder, f)).convert("RGB")
                w, h = img.size
                half = h * SIZE[0] / SIZE[1] / 2
                taken[f[5:-4]] = img.crop((int(w / 2 - half), 0, int(w / 2 + half), h)).resize(SIZE, Image.LANCZOS)
    four = [taken.pop(n) for n in TOGETHER if n in taken]
    if len(four) == 4:
        w, h = SIZE[0] // 2, SIZE[1] // 2
        all4 = Image.new("RGB", SIZE)
        for k, img in enumerate(four):
            all4.paste(img.resize((w, h), Image.LANCZOS), (w * (k % 2), h * (k // 2)))
        taken["lower-quarter"] = all4
    for name, img in taken.items():
        save(name, img)
    for name, shape in SILHOUETTES.items():
        save(name, silhouette(shape))


def main():
    if len(sys.argv) >= 3 and sys.argv[1] == "--studio":
        studio(sys.argv[2])
    elif len(sys.argv) >= 3 and sys.argv[1] == "--pick":
        pick(sys.argv[2:])
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
