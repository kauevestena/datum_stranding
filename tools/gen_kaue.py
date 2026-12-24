"""Kauê's face for the flash drive's video (specs/watchpost.md#the-video, C3.3b):
a bust built on the generic head proved in the facial feasibility test
(tools/gen_face_test.py, A02), with Kauê's own palette and features, written
to a scratch data directory so that tools/omw_probe.sh --kaue captures it
once in the engine, to judge it by. Nothing written here ships: his figure
wears this head, and tools/clip_face.py sculpts the same man for the video.

Kauê: a man in his forties from outside the fences, weathered brown skin,
short black hair greying at the temples, a short beard, a cloth scarf over a
patched work jacket, looking straight into the camera.

Usage: python3 tools/gen_kaue.py OUT
Writes OUT/meshes/datum/ds_kaue_bust.dae, OUT/textures/datum/kaue_*.png and
OUT/kaue.omwaddon (a static for the bust, over template.omwgame).
"""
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
EYE_Z, EYE_Y, EYE_X, EYE_R = 1.698, 0.079, 0.032, 0.0115


def tex_path(mat):
    return f"textures/datum/kaue_{mat}.png"


def bust():
    """The bust in the generic head's proportions (tools/gen_face_test.py), in
    one static mesh, its face toward local +Y: eyes open under heavy lids,
    mouth closed in the beard, the scarf up round the neck."""
    m = mk.Mesh()
    e = gc.ellipsoid
    # Shoulders in the jacket, a patch on the left one; the scarf wound up to the jaw.
    e(m, "jacket", (0.0, -0.01, 1.40), (0.24, 0.13, 0.10), sub=3)
    e(m, "jacket", (0.0, 0.02, 1.33), (0.20, 0.12, 0.10), sub=2)
    e(m, "patch", (-0.16, 0.05, 1.455), (0.05, 0.035, 0.03), sub=1)
    neck(m)
    head(m)
    return m


def _ellipsoid(cap):
    """gen_creature's ellipsoid, its subdivision held to cap; below the
    bust's cap of 3, small ones get fewer still (under 4 cm across one, under
    1.5 cm none)."""
    def e(m, mat, c, radii, tilt=0.0, sub=2):
        s = min(sub, cap)
        if cap < 3:
            r = max(radii)
            s = min(s, 0 if r < 0.015 else 1 if r < 0.04 else 2)
        gc.ellipsoid(m, mat, c, radii, tilt=tilt, sub=s)
    return e


def neck(m, cap=3):
    """The neck and the scarf wound up to the jaw, as on the bust (C5.8a: also
    on Kauê's figure, tools/gen_kaue_figure.py, with fewer triangles: cap
    holds each ellipsoid's subdivision)."""
    e = _ellipsoid(cap)
    e(m, "skin", (0.0, 0.0, 1.52), (0.050, 0.050, 0.07), sub=2)                       # neck
    e(m, "scarf", (0.0, 0.0, 1.495), (0.088, 0.084, 0.045), sub=3)
    e(m, "scarf", (0.0, 0.006, 1.538), (0.070, 0.070, 0.034), sub=3)
    e(m, "scarf", (0.026, 0.084, 1.47), (0.026, 0.02, 0.045), tilt=-10.0, sub=2)       # its knot


def head(m, cap=3):
    """Kauê's head, as on the bust and on his figure (cap: as for neck)."""
    e = _ellipsoid(cap)
    # The head: a broad jaw and cheekbones, the hair short, grey at the temples.
    e(m, "skin", (0.0, 0.0, 1.69), (0.079, 0.091, 0.108), sub=3)
    e(m, "skin", (0.0, 0.018, 1.63), (0.071, 0.072, 0.058), sub=3)                    # jaw
    for _, x in gc._sides():
        e(m, "skin", (0.045 * x, 0.060, 1.674), (0.026, 0.02, 0.016), sub=2)          # cheekbone
        e(m, "shade", (0.083 * x, -0.004, 1.688), (0.011, 0.02, 0.025), sub=2)        # ear
    e(m, "hair", (0.0, -0.014, 1.728), (0.083, 0.091, 0.086), sub=3)
    e(m, "skin", (0.0, 0.05, 1.716), (0.066, 0.05, 0.034), sub=3)                     # forehead under it
    for _, x in gc._sides():
        e(m, "grey", (0.0745 * x, 0.022, 1.716), (0.0075, 0.024, 0.016), sub=2)        # grey temples
        e(m, "shade", (EYE_X * x, EYE_Y - 0.004, EYE_Z), (0.019, 0.010, 0.013), sub=2)  # the socket
        e(m, "eye", (EYE_X * x, EYE_Y, EYE_Z), (EYE_R, EYE_R * 0.7, EYE_R * 0.75), sub=2)
        e(m, "dark", (EYE_X * x, EYE_Y + 0.0075, EYE_Z - 0.0005), (0.0055, 0.002, 0.0055), sub=2)  # iris
        e(m, "skin", (EYE_X * x, EYE_Y + 0.0005, EYE_Z + 0.0085), (0.016, 0.0085, 0.0065), sub=2)  # heavy lid
        e(m, "hair", (0.034 * x, 0.088, 1.718), (0.02, 0.008, 0.0055), tilt=-4.0 * x, sub=2)  # brows, low
    # The nose: a ridge and a broad tip.
    e(m, "skin", (0.0, 0.088, 1.680), (0.011, 0.012, 0.026), tilt=12.0, sub=2)
    e(m, "skin", (0.0, 0.099, 1.656), (0.017, 0.014, 0.011), sub=2)
    for _, x in gc._sides():
        e(m, "shade", (0.011 * x, 0.097, 1.652), (0.007, 0.006, 0.004), sub=1)       # nostrils
    # The beard close over the jaw and chin, a moustache, the mouth closed in it.
    e(m, "beard", (0.0, 0.020, 1.608), (0.074, 0.076, 0.050), sub=3)
    e(m, "beard", (0.0, 0.074, 1.598), (0.034, 0.03, 0.03), sub=2)
    e(m, "beard", (0.0, 0.094, 1.637), (0.028, 0.011, 0.007), sub=2)                   # moustache
    e(m, "lip", (0.0, 0.0975, 1.624), (0.019, 0.006, 0.0045), sub=2)
    e(m, "dark", (0.0, 0.101, 1.6255), (0.017, 0.002, 0.0012), sub=1)


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    import gen_valley  # here: gen_valley imports this module's figure (tools/gen_kaue_figure.py)
    out = sys.argv[1]
    units = gen_valley.UNITS_PER_METRE
    mats = {m: tex_path(m) for m in COLOURS}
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
