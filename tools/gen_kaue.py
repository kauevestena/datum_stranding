"""Kauê's palette, his head and scarf for the engine, and a bust to judge them
by. The head is the one tools/gen_kaue_head.py wraps round the man sculpted
for the flash drive's video (tools/clip_face.py), read from what it keeps
(tools/kaue_head.json). His figure (tools/gen_kaue_figure.py) wears it. The
bust is written to a scratch data directory so that tools/omw_probe.sh --kaue
captures it in the engine; the bust itself never ships.

Kauê: a man in his forties from outside the fences, weathered brown skin,
short black hair greying at the temples, a short beard, a cloth scarf over a
patched work jacket, looking straight into the camera.

Usage: python3 tools/gen_kaue.py OUT
Writes OUT/meshes/datum/ds_kaue_bust.dae, OUT/textures/datum/kaue_*.png and
OUT/kaue.omwaddon (a static for the bust, over template.omwgame).
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import esm3  # noqa: E402
import gen_creature as gc  # noqa: E402
import meshkit as mk  # noqa: E402

MODEL_ID = "ds_kaue_bust"
COLOURS = {"skin": (132, 92, 66), "shade": (104, 70, 50), "hair": (30, 25, 22), "beard": (50, 40, 34),
           "grey": (104, 100, 96), "eye": (206, 196, 180), "dark": (22, 15, 13), "lip": (110, 66, 54),
           "scarf": (128, 58, 40), "jacket": (64, 70, 56), "patch": (102, 90, 62)}
FACE = "textures/datum/kaue_face.png"          # shipped, from tools/gen_kaue_head.py
HEAD = os.path.join(ROOT, "tools", "kaue_head.json")
_KEPT = {}


def tex_path(mat):
    return f"textures/datum/kaue_{mat}.png"


def bust():
    """The bust, in one static mesh, its face toward local +Y."""
    m = mk.Mesh()
    e = gc.ellipsoid
    # Shoulders in the jacket, a patch on the left one; the scarf wound up to the jaw.
    e(m, "jacket", (0.0, -0.01, 1.40), (0.24, 0.13, 0.10), sub=3)
    e(m, "jacket", (0.0, 0.02, 1.33), (0.20, 0.12, 0.10), sub=2)
    e(m, "patch", (-0.16, 0.05, 1.455), (0.05, 0.035, 0.03), sub=1)
    neck(m)
    head(m)
    return m


def part(m, name, path=HEAD):
    """One part ("head" or "scarf") of a head that tools/gen_kaue_head.py or
    tools/gen_people_heads.py keeps, shaded smooth, in the material "face"."""
    if path not in _KEPT:
        with open(path, encoding="utf-8") as f:
            _KEPT[path] = json.load(f)
    k = _KEPT[path][name]
    points, normals, uv = ([tuple(x) for x in k[key]] for key in ("points", "normals", "uv"))
    for t in k["faces"]:
        m.groups.setdefault("face", []).append(tuple(tuple(of[i] for i in t) for of in (points, normals, uv)))


def neck(m):
    """The scarf wound up to the jaw, as on the bust and on his figure."""
    part(m, "scarf")


def head(m):
    """Kauê's head and his neck down into the scarf, as on the bust and on his figure."""
    part(m, "head")


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    import gen_valley  # here: gen_valley imports this module's figure (tools/gen_kaue_figure.py)
    out = sys.argv[1]
    units = gen_valley.UNITS_PER_METRE
    mats = {"face": FACE, **{m: tex_path(m) for m in COLOURS}}
    files = {f"meshes/datum/{MODEL_ID}.dae": mk.collada(bust(), mats, units, MODEL_ID, tool="tools/gen_kaue.py")}
    for mat, rgb in COLOURS.items():
        files[tex_path(mat)] = gen_valley.png(8, 8, [bytes(rgb) * 8 for _ in range(8)])
    records = [esm3.stat(MODEL_ID, f"datum/{MODEL_ID}.dae")]
    files["kaue.omwaddon"] = (esm3.header(len(records), [(gen_valley.MASTER, 0)], author="Datum Stranding",
                                          description="Kauê's bust for the video capture (not shipped)")
                              + b"".join(records))
    for rel, data in files.items():
        path = os.path.join(out, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w" if isinstance(data, str) else "wb") as f:
            f.write(data)
        print("wrote", path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
