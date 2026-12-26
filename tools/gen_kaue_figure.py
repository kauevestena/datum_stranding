"""Kauê's figure for mission 10 (C5.8a, specs/divide.md#ground-and-engine-placement):
a rigged, animated COLLADA creature, a man of his own.

Kauê comes up the divide from the outsiders' valley in their worn clothes:
a patched work jacket over a shirt, the scarf of his frame up round the neck,
patched trousers and old boots, a sling across his chest. His head and scarf
are the man's in the flash drive's video, wrapped in a light mesh
(tools/gen_kaue_head.py), on the head and neck bones. On his left forearm he carries a round
shield of riveted scrap plate with a dented rim and a boss, and on its back,
strapped against his arm, the box that jams the Surveyor's RTK solution.

He is two creatures that share the rig, the clothes and the face:

- ds_kaue, with the shield: he walks up with it, holds it in guard, talks,
  bashes with it and flinches behind it when it is struck;
- ds_kaue_bare, once it is broken: the strap is left on his forearm, his
  hands open, pleading; he backs away, staggers when wounded and falls.

The engine shows the shield's break by putting the second in the first's
place (scripts/datum/divide.lua), with the shield's two halves on the
ground where it broke (ds_dv_shield_broken, a static).

Animation groups, for both: idle, walkforward, walkback, runforward,
attack1 (the bash, with an "attack1: hit" key), hit1 (a flinch behind the
shield; bare, a stagger), talk (a gesture of the right arm, bare of both
arms: the arm bones carry the biped names, so it plays on the arm blend
masks while he walks) and death1 (he sinks to his knees and falls on his
side, and lies there). Root motion: the duel's walk speed (duel.walkMps).

Every part follows one bone (rigkit). Every material of his clothes is a cell
of one texture atlas, textures/datum/kaue_atlas.png; his head and scarf have
their own texture, textures/datum/kaue_face.png. The figure is two materials.
Called by tools/gen_valley.py with mission 10's definition.

Usage (development aid): python3 tools/gen_kaue_figure.py SHEET.png
writes the model sheet of both creatures.
"""
import json
import os

import meshkit as mk
import rigkit
import gen_creature as G
import gen_kaue as K
from procnoise import fbm, smoothstep, value_noise

SEED = 10103
MODEL_ID = "ds_kaue"
BARE_ID = "ds_kaue_bare"
SHIELD_BROKEN_ID = "ds_dv_shield_broken"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "divide-10.json")
ATLAS = "textures/datum/kaue_atlas.png"
TEXTURES = {"kaue": ATLAS, "face": K.FACE}

# The atlas: 4 x 4 cells of CELL pixels, one per material, each a base
# colour with a texture of its own (cloth, skin, metal).
CELL = 64
COLOURS = dict(K.COLOURS)
COLOURS.update({"shirt": (150, 138, 112), "trousers": (70, 62, 52), "leather": (74, 52, 36),
                "shield": (118, 116, 106), "rust": (112, 70, 44)})
MATERIALS = ["skin", "shade", "hair", "beard", "grey", "eye", "dark", "lip",
             "scarf", "jacket", "patch", "shirt", "trousers", "leather", "shield", "rust"]
assert len(MATERIALS) == 16 and set(MATERIALS) == set(COLOURS)
CLOTH = {"scarf", "jacket", "patch", "shirt", "trousers"}


def model_path(record_id=MODEL_ID):
    return f"datum/{record_id}.dae"


# ---------------------------------------------------------------- the atlas

class Palette:
    """A figure's materials, one cell each of a side x side atlas of CELL
    pixels a cell; `name` is the one material its triangles then share. Kauê's
    below, and the other people's (tools/gen_people.py)."""

    def __init__(self, name, path, materials, colours, cloth, seed, side=4):
        assert len(materials) <= side * side and set(materials) <= set(colours)
        self.name, self.path, self.materials, self.colours = name, path, materials, colours
        self.cloth, self.seed, self.side = cloth, seed, side

    def rgb(self, mat, u, v):
        """Colour at (u, v) in [0, 1) within a material's cell."""
        r, g, b = (c / 255.0 for c in self.colours[mat])
        s = self.seed + 37 * (self.materials.index(mat) + 1)
        base = fbm(u * 4.0, v * 4.0, s, 4, period=4) * 0.5 + 0.5
        fine = value_noise(u * 32.0, v * 32.0, s + 3, 32)
        if mat in self.cloth:
            # A coarse weave and worn, faded patches.
            weave = 0.5 + 0.5 * mk.dsin(2 * mk.PI * 16.0 * u) * mk.dsin(2 * mk.PI * 16.0 * v)
            k = 0.82 + 0.16 * base + 0.06 * weave + 0.04 * fine
        elif mat == "shield":
            # Scrap plate: dents, scratches and rust in the seams.
            scratch = smoothstep(0.93, 0.99, 1.0 - abs(fbm(u * 6.0, v * 1.5, s + 9, 3, period=6)))
            rust = smoothstep(0.62, 0.8, fbm(u * 3.0, v * 3.0, s + 13, 3, period=3) * 0.5 + 0.5)
            k = 0.78 + 0.22 * base + 0.08 * fine + 0.25 * scratch
            r, g, b = (r + (0.44 - r) * 0.6 * rust, g + (0.27 - g) * 0.6 * rust, b + (0.17 - b) * 0.6 * rust)
        elif mat in ("leather", "rust"):
            k = 0.78 + 0.26 * base + 0.10 * fine
        else:
            k = 0.92 + 0.10 * base + 0.03 * fine
        return min(1.0, r * k), min(1.0, g * k), min(1.0, b * k)

    def image(self, png):
        rows, n = [], self.side * CELL
        for py in range(n):
            row = bytearray()
            for px in range(n):
                k = (py // CELL) * self.side + px // CELL
                r, g, b = self.rgb(self.materials[min(k, len(self.materials) - 1)], (px % CELL) / CELL, (py % CELL) / CELL)
                row += bytes(max(0, min(255, int(c * 255))) for c in (r, g, b))
            rows.append(row)
        return {self.path: png(n, n, rows)}

    def apply(self, mesh):
        """The mesh with every triangle in the palette's one material, its UVs
        moved into its material's cell (a gutter of 4 pixels keeps the cells
        apart). The head's and the scarf's stay in "face", with their own."""
        out = mk.Mesh()
        gutter, side = 4.0 / CELL, float(self.side)
        for mat, tris in mesh.groups.items():
            if mat == "face":
                out.groups[mat] = list(tris)
                continue
            k = self.materials.index(mat)
            cu, cv = (k % self.side) / side, (k // self.side) / side
            for pts, n, uv in tris:
                u0 = min(t[0] for t in uv)
                v0 = min(t[1] for t in uv)
                fu, fv = u0 - int(u0 // 1), v0 - int(v0 // 1)
                new = []
                for t in uv:
                    a = min(1.0, max(0.0, fu * 0.5 + (t[0] - u0) * 0.5))
                    b = min(1.0, max(0.0, fv * 0.5 + (t[1] - v0) * 0.5))
                    # The engine reads v from the image's first row down, as it is stored.
                    new.append((cu + (gutter + a * (1.0 - 2.0 * gutter)) / side,
                                cv + (gutter + b * (1.0 - 2.0 * gutter)) / side))
                out.groups.setdefault(self.name, []).append((pts, n, tuple(new)))
        out.collision = list(mesh.collision)
        return out


PALETTE = Palette("kaue", ATLAS, MATERIALS, COLOURS, CLOTH, SEED)


def atlas(png):
    return PALETTE.image(png)


def _to_atlas(mesh):
    return PALETTE.apply(mesh)


# ---------------------------------------------------------------- skeleton (metres, facing +Y, feet at 0)

_sides = G._sides

# The arm bones carry the biped names the engine sorts into its arm blend
# masks for COLLADA (see tools/gen_winged.py), so `talk` plays on the arms
# alone while the legs walk. Each arm hangs from a clavicle bone of that
# name: the engine attaches an arm mask's channels from its root,
# "bip01 l clavicle" or "bip01 r clavicle", and without one the arms took
# no animation at all and hung in the bind pose (C5.8a, first build).
ENGINE_ARM_BONES = tuple(f"bip01 {s} {b}" for s in "lr" for b in ("clavicle", "upperarm", "forearm", "hand"))


def clavicle(s):
    return f"bip01_{s.lower()}_clavicle"


def upper(s):
    return f"bip01_{s.lower()}_upperarm"


def fore(s):
    return f"bip01_{s.lower()}_forearm"


def hand(s):
    return f"bip01_{s.lower()}_hand"


SHOULDER = (0.20, 0.0, 1.42)
ELBOW = (0.22, 0.0, 1.15)
WRIST = (0.23, 0.02, 0.92)


def skeleton():
    b = [("Bip01", None, (0.0, 0.0, 0.0)),
         ("Pelvis", "Bip01", (0.0, 0.0, 0.96))]
    for s, x in _sides():
        b += [(f"Thigh_{s}", "Pelvis", (0.10 * x, 0.0, 0.94)),
              (f"Shin_{s}", f"Thigh_{s}", (0.10 * x, 0.01, 0.52)),
              (f"Foot_{s}", f"Shin_{s}", (0.10 * x, -0.01, 0.09))]
    b += [("Spine", "Pelvis", (0.0, 0.0, 1.04)),
          ("Neck", "Spine", (0.0, 0.0, 1.46)),
          ("Head", "Neck", (0.0, 0.0, 1.58))]
    for s, x in _sides():
        b += [(clavicle(s), "Spine", (0.06 * x, 0.0, 1.44)),
              (upper(s), clavicle(s), (SHOULDER[0] * x, SHOULDER[1], SHOULDER[2])),
              (fore(s), upper(s), (ELBOW[0] * x, ELBOW[1], ELBOW[2])),
              (hand(s), fore(s), (WRIST[0] * x, WRIST[1], WRIST[2]))]
    return rigkit.Skeleton(b)


# ---------------------------------------------------------------- geometry

segment, chain, cone, ellipsoid = G.segment, G.chain, G.cone, G.ellipsoid

SHIELD_C = (-0.31, 0.0, 1.04)   # the disc's centre in the bind pose: outside the left forearm
SHIELD_R = 0.34


def disc(m, mat, c, r, normal_x, depth, segments=20, rings=3, dome=0.0):
    """A shallow dish in the YZ plane facing normal_x (-1 or 1), its centre
    raised by dome; depth is its thickness behind the face."""
    pts = []
    for i in range(rings + 1):
        t = i / rings
        h = dome * (1.0 - t * t)
        pts.append([(c[0] + normal_x * h, c[1] + r * t * mk.dcos(2 * mk.PI * k / segments),
                     c[2] + r * t * mk.dsin(2 * mk.PI * k / segments)) for k in range(segments)])
    for i in range(rings):
        for k in range(segments):
            a, b = pts[i][k], pts[i][(k + 1) % segments]
            cc, d = pts[i + 1][(k + 1) % segments], pts[i + 1][k]
            for tri in ((a, d, cc), (a, cc, b)):
                if normal_x < 0:
                    G._tri(m, mat, *tri)
                else:
                    G._tri(m, mat, tri[0], tri[2], tri[1])
    back = [(c[0] - normal_x * depth, p[1], p[2]) for p in pts[rings]]
    for k in range(segments):
        a, b = pts[rings][k], pts[rings][(k + 1) % segments]
        a2, b2 = back[k], back[(k + 1) % segments]
        if normal_x < 0:
            G._tri(m, mat, a, a2, b2)
            G._tri(m, mat, a, b2, b)
        else:
            G._tri(m, mat, a, b2, a2)
            G._tri(m, mat, a, b, b2)
    centre = (c[0] - normal_x * depth, c[1], c[2])
    for k in range(segments):
        a, b = back[k], back[(k + 1) % segments]
        if normal_x < 0:
            G._tri(m, mat, centre, b, a)
        else:
            G._tri(m, mat, centre, a, b)


def shield(m, c=SHIELD_C, r=SHIELD_R, half=None):
    """The round shield, its face towards -X in the bind pose (out from the
    left forearm): riveted plates, a rim, a boss; on its back the box and
    its coil. half: None for the whole, or +1/-1 for one half split along
    the forearm (the broken shield on the ground keeps both)."""
    face = mk.Mesh()
    disc(face, "shield", c, r, -1.0, 0.025, dome=0.04)
    for pts, n, uv in face.groups["shield"]:
        if half is None or all((p[1] - c[1]) * half >= -1e-9 for p in pts):
            m.groups.setdefault("shield", []).append((pts, n, uv))
    for k in range(20):
        a = 2 * mk.PI * (k + 0.5) / 20
        y, z = c[1] + (r - 0.01) * mk.dcos(a), c[2] + (r - 0.01) * mk.dsin(a)
        if half is not None and (y - c[1]) * half < 0:
            continue
        ellipsoid(m, "rust", (c[0] - 0.012, y, z), (0.018, 0.022, 0.022), sub=0, seed=k)      # the rim, dented
        if k % 2 == 0:
            ellipsoid(m, "dark", (c[0] - 0.02, c[1] + (r - 0.05) * mk.dcos(a), c[2] + (r - 0.05) * mk.dsin(a)),
                      (0.008, 0.009, 0.009), sub=0, seed=40 + k)                           # rivets
    for z in (-0.12, 0.12):                                                                   # the plates' seams
        seg_y = (c[1] - r * 0.85, c[1] + r * 0.85)
        if half is not None:
            seg_y = (c[1], seg_y[1]) if half > 0 else (seg_y[0], c[1])
        segment(m, "rust", (c[0] - 0.05, seg_y[0], c[2] + z), (c[0] - 0.05, seg_y[1], c[2] + z), 0.006, 0.006,
                sides=4, caps=False)
    if half is None:
        ellipsoid(m, "shield", (c[0] - 0.06, c[1], c[2]), (0.04, 0.07, 0.07), sub=2, seed=61)  # the boss
        # The box on its back, against the forearm, and its coil.
        m.box("dark", (c[0] + 0.03, c[1] - 0.05, c[2] - 0.08), (c[0] + 0.07, c[1] + 0.05, c[2] + 0.08),
              collide=False)
        for k in range(4):
            z = c[2] - 0.06 + 0.04 * k
            segment(m, "rust", (c[0] + 0.072, c[1] - 0.04, z), (c[0] + 0.072, c[1] + 0.04, z), 0.006, 0.006,
                    sides=4)


def body(bare):
    """[(bone, Mesh)] in the bind pose."""
    out = []

    def part(bone):
        mm = mk.Mesh()
        out.append((bone, mm))
        return mm

    m = part("Pelvis")
    ellipsoid(m, "trousers", (0.0, 0.0, 0.97), (0.165, 0.115, 0.11), sub=2, seed=1)
    segment(m, "leather", (0.0, 0.0, 1.035), (0.0, 0.0, 1.075), 0.165, 0.163, sides=12, caps=False)   # belt
    m.box("rust", (-0.03, 0.105, 1.035), (0.03, 0.125, 1.075), collide=False)                  # its buckle
    ellipsoid(m, "leather", (0.15, 0.03, 0.98), (0.04, 0.06, 0.08), sub=1, seed=2)             # a pouch

    m = part("Spine")
    ellipsoid(m, "shirt", (0.0, 0.0, 1.16), (0.165, 0.11, 0.14), sub=2, seed=3)
    ellipsoid(m, "jacket", (0.0, -0.005, 1.25), (0.19, 0.125, 0.20), sub=2, seed=4)
    ellipsoid(m, "jacket", (0.0, -0.01, 1.40), (0.24, 0.13, 0.10), sub=2, seed=5)               # the bust's shoulders
    ellipsoid(m, "jacket", (0.0, 0.02, 1.33), (0.20, 0.12, 0.10), sub=2, seed=6)
    ellipsoid(m, "patch", (-0.16, 0.05, 1.455), (0.05, 0.035, 0.03), sub=1, seed=7)
    ellipsoid(m, "patch", (0.10, -0.115, 1.22), (0.06, 0.02, 0.07), sub=1, seed=8)              # one on the back
    ellipsoid(m, "patch", (-0.12, 0.095, 1.12), (0.05, 0.03, 0.05), sub=1, seed=9)              # a pocket
    ellipsoid(m, "shirt", (0.0, 0.115, 1.36), (0.05, 0.02, 0.06), sub=1, seed=10)               # the open collar
    # The sling from the right shoulder down across the chest and back.
    chain(m, "leather", [(0.17, 0.02, 1.47), (0.07, 0.135, 1.30), (-0.10, 0.12, 1.12), (-0.17, 0.04, 1.06)],
          [0.016, 0.016, 0.016, 0.016], sides=5)
    chain(m, "leather", [(0.17, 0.02, 1.47), (0.07, -0.135, 1.30), (-0.10, -0.12, 1.12), (-0.17, 0.04, 1.06)],
          [0.016, 0.016, 0.016, 0.016], sides=5)

    K.neck(part("Neck"))
    K.head(part("Head"))

    for s, x in _sides():
        sh, el, wr = ((p[0] * x, p[1], p[2]) for p in (SHOULDER, ELBOW, WRIST))
        m = part(upper(s))
        segment(m, "jacket", sh, el, 0.062, 0.05, sides=8)
        ellipsoid(m, "jacket", sh, (0.07, 0.07, 0.07), sub=1, seed=11)
        m = part(fore(s))
        segment(m, "jacket", el, (wr[0], wr[1], wr[2] + 0.04), 0.05, 0.042, sides=8)
        segment(m, "shirt", (wr[0], wr[1], wr[2] + 0.05), (wr[0], wr[1], wr[2] + 0.01), 0.044, 0.04, sides=8)
        if s == "L":
            # The shield's straps round the forearm (left on it once it is broken).
            for z in (1.09, 0.99):
                segment(m, "leather", (wr[0] - 0.004, 0.0, z + 0.015), (wr[0] - 0.004, 0.0, z - 0.015), 0.052,
                        0.052, sides=8, caps=False)
            if not bare:
                shield(m)
        m = part(hand(s))
        ellipsoid(m, "skin", (wr[0], wr[1] + 0.01, wr[2] - 0.06), (0.03, 0.045, 0.065), sub=1, seed=12)
        segment(m, "skin", (wr[0] - 0.01 * x, wr[1] + 0.035, wr[2] - 0.03), (wr[0] - 0.02 * x, wr[1] + 0.06,
                wr[2] - 0.08), 0.013, 0.011, sides=5)                                          # the thumb

        m = part(f"Thigh_{s}")
        segment(m, "trousers", (0.10 * x, 0.0, 0.94), (0.10 * x, 0.01, 0.52), 0.078, 0.056, sides=9)
        if s == "R":
            ellipsoid(m, "patch", (0.10 * x, 0.075, 0.70), (0.05, 0.015, 0.06), sub=1, seed=13)  # a knee patch
        m = part(f"Shin_{s}")
        ellipsoid(m, "trousers", (0.10 * x, 0.01, 0.52), (0.058, 0.058, 0.058), sub=1, seed=14)
        segment(m, "trousers", (0.10 * x, 0.01, 0.52), (0.10 * x, -0.005, 0.26), 0.054, 0.048, sides=9)
        segment(m, "leather", (0.10 * x, -0.005, 0.28), (0.10 * x, -0.01, 0.09), 0.052, 0.05, sides=9)   # boot
        m = part(f"Foot_{s}")
        ellipsoid(m, "leather", (0.10 * x, 0.045, 0.05), (0.052, 0.125, 0.05), sub=1, seed=15)
        m.box("dark", (0.10 * x - 0.05, -0.07, 0.0), (0.10 * x + 0.05, 0.17, 0.012), collide=False)  # sole
    return out


def shield_broken():
    """The shield's two halves on the ground where it broke, face up, the
    box torn off beside them (a static, meshkit)."""
    m = mk.Mesh()
    for half, (dy, dz, yaw) in ((1, (0.10, 0.0, 18.0)), (-1, (-0.16, 0.05, -24.0))):
        h = mk.Mesh()
        shield(h, c=(0.0, 0.0, 0.0), half=half)
        rot = rigkit.mat_mul(rigkit.rotation(0.0, 0.0, yaw), rigkit.rotation(0.0, -90.0, 0.0))
        for mat, tris in h.groups.items():
            for pts, n, uv in tris:
                q = [rigkit.apply(rot, p) for p in pts]
                q = [(p[0] + dy * 0.3, p[1] + dy, p[2] + 0.04 + dz * 0.1) for p in q]
                m.tri(mat, *q, uv=uv, collide=False)
    m.box("dark", (0.24, 0.20, 0.0), (0.32, 0.30, 0.04), collide=False)
    m.merge_collision_box((-0.36, -0.5, 0.0), (0.36, 0.5, 0.05))
    return _to_atlas(m)


# ---------------------------------------------------------------- animation

S, C, track, pulse, _set = G.S, G.C, G.track, G.pulse, G._set


def upright(pose_at):
    """The poses are written with a positive pitch leaning the back, neck and
    head forward, but the rig's positive pitch swings a hanging limb forward,
    which tips the bones that point up backward: turned over here, once, for
    every clip. The arms hang from the back and keep the way they point."""
    def turned(t):
        pose = dict(pose_at(t))
        lean = pose.get("Spine", (0.0,) * 6)[3]
        for bone in ("Spine", "Neck", "Head"):
            if bone in pose:
                e = pose[bone]
                pose[bone] = (e[0], e[1], e[2], -e[3], e[4], e[5])
        for s in "LR":
            e = pose.get(upper(s), (0.0,) * 6)
            pose[upper(s)] = (e[0], e[1], e[2], e[3] + 2.0 * lean, e[4], e[5])
        return pose
    return turned


def Clip(name, duration, pose_at, **kw):
    return rigkit.Clip(name, duration, upright(pose_at), **kw)


def guard(pose, f=1.0, lift=0.0):
    """The shield held in guard on the left arm, by f (0: hanging, 1: up)."""
    # The forearm level across the body, the upper arm near upright: the
    # upper arm's pitch tilts the shield's face upwards, so it stays small.
    _set(pose, upper("L"), pitch=f * (25.0 + lift), roll=f * 8.0)
    _set(pose, fore("L"), pitch=f * 90.0, yaw=-f * 70.0)
    _set(pose, hand("L"), pitch=f * 10.0)


def legs_stand(pose, wide=1.0):
    for s, x in _sides():
        _set(pose, f"Thigh_{s}", pitch=3.0 * wide, roll=-x * 3.0 * wide)
        _set(pose, f"Shin_{s}", pitch=-6.0 * wide)
        _set(pose, f"Foot_{s}", pitch=3.0 * wide, roll=x * 3.0 * wide)


def idle(bare):
    def pose_at(t):
        p = t / 2.4
        pose = {}
        b = 1.6 if bare else 1.0      # wounded, he breathes harder
        _set(pose, "Pelvis", dz=-0.006 * b + 0.006 * b * S(p), yaw=2.0 * S(p + 0.1))
        _set(pose, "Spine", pitch=(8.0 if bare else 4.0) + 1.5 * b * S(p), yaw=-2.0 * S(p + 0.1))
        _set(pose, "Neck", pitch=-2.0)
        _set(pose, "Head", pitch=-2.0 + 2.0 * S(p), yaw=4.0 * S(p + 0.3))
        legs_stand(pose)
        if bare:
            # His hands open before him: not a threat.
            for s, x in _sides():
                _set(pose, upper(s), pitch=28.0 + 2.0 * S(p), roll=-x * 6.0)
                _set(pose, fore(s), pitch=38.0 + 3.0 * S(p + 0.2), yaw=x * 10.0)
                _set(pose, hand(s), pitch=-25.0, roll=x * 20.0)
        else:
            guard(pose, lift=2.0 * S(p))
            _set(pose, upper("R"), pitch=8.0 + 2.0 * S(p), roll=-6.0)
            _set(pose, fore("R"), pitch=12.0)
        return pose
    return pose_at


def gait(bare, mps, back=False):
    period = 1.05

    def pose_at(t):
        p = t / period
        q = -p if back else p
        pose = {}
        _set(pose, "Bip01", dy=(-mps if back else mps) * t)
        _set(pose, "Pelvis", dz=-0.012 + 0.012 * C(2 * q), roll=2.5 * S(q), yaw=4.0 * S(q))
        _set(pose, "Spine", pitch=(9.0 if bare else 5.0) + 1.5 * C(2 * q), yaw=-5.0 * S(q))
        _set(pose, "Head", pitch=-3.0 + 1.5 * S(2 * q), yaw=2.0 * S(q))
        stride = 18.0 if back else 24.0
        for s, x in _sides():
            ph = 0.0 if s == "L" else 0.5
            swing = S(q + ph)
            lift = max(0.0, C(q + ph))
            _set(pose, f"Thigh_{s}", pitch=stride * swing + 2.0, roll=-x * 1.5)
            _set(pose, f"Shin_{s}", pitch=-(5.0 + 40.0 * lift))
            _set(pose, f"Foot_{s}", pitch=-0.3 * stride * swing + 0.3 * 40.0 * lift)
        if bare:
            for s, x in _sides():
                _set(pose, upper(s), pitch=20.0 - 4.0 * S(q + (0.5 if s == "L" else 0.0)), roll=-x * 6.0)
                _set(pose, fore(s), pitch=34.0, yaw=x * 8.0)
                _set(pose, hand(s), pitch=-20.0, roll=x * 15.0)
        else:
            guard(pose, f=0.55, lift=-6.0 * S(q))
            _set(pose, upper("R"), pitch=-16.0 * S(q + 0.5) + 2.0, roll=-5.0)
            _set(pose, fore("R"), pitch=14.0 + 8.0 * max(0.0, S(q + 0.5)))
        return pose
    return pose_at


ATTACK_HIT = 0.55


def attack(bare):
    """The bash: the shield drawn back and the weight on the right foot, then
    driven forward off it at the hit key, and back to guard."""
    def pose_at(t):
        pose = {}
        coil = track(t, [(0.0, 0.0), (0.40, 1.0), (0.50, 1.0), (0.56, -1.0), (0.80, -0.6), (1.1, 0.0)])
        _set(pose, "Pelvis", dy=-0.08 * max(0.0, coil) + 0.28 * max(0.0, -coil), yaw=-14.0 * coil)
        _set(pose, "Spine", pitch=4.0 - 4.0 * coil + 8.0 * max(0.0, -coil), yaw=-18.0 * coil)
        _set(pose, "Head", pitch=6.0 * coil, yaw=14.0 * coil)
        legs_stand(pose)
        _set(pose, "Thigh_L", pitch=3.0 + 22.0 * max(0.0, -coil), roll=3.0)
        _set(pose, "Shin_L", pitch=-6.0 - 18.0 * max(0.0, -coil))
        _set(pose, "Thigh_R", pitch=3.0 - 16.0 * max(0.0, -coil), roll=-3.0)
        _set(pose, "Shin_R", pitch=-6.0 - 22.0 * max(0.0, coil))
        # The arm drawn back, then the body drives the shield out, its face
        # upright and leading.
        draw, push = max(0.0, coil), max(0.0, -coil)
        guard(pose)
        _set(pose, upper("L"), pitch=25.0 - 20.0 * draw - 14.0 * push, roll=8.0 + 10.0 * draw)
        _set(pose, fore("L"), pitch=90.0, yaw=-70.0 + 20.0 * draw)
        _set(pose, upper("R"), pitch=8.0 - 20.0 * coil, roll=-8.0)
        _set(pose, fore("R"), pitch=20.0 + 10.0 * abs(coil))
        if bare:
            for s, x in _sides():
                _set(pose, upper(s), pitch=28.0, roll=-x * 6.0)
                _set(pose, fore(s), pitch=38.0)
        return pose
    return pose_at


def hit(bare):
    """Shielded: a flinch behind the shield as it takes a round or a blow.
    Bare: a stagger back from a wound, a hand to it."""
    def pose_at(t):
        f = track(t, [(0.0, 0.0), (0.10, 1.0), (0.6, 0.0)])
        pose = {}
        legs_stand(pose)
        if bare:
            _set(pose, "Pelvis", dy=-0.12 * f, dz=-0.04 * f)
            _set(pose, "Spine", pitch=8.0 + 18.0 * f, roll=-8.0 * f)
            _set(pose, "Head", pitch=14.0 * f, yaw=-12.0 * f)
            _set(pose, "Thigh_L", pitch=3.0 - 12.0 * f)
            _set(pose, "Shin_R", pitch=-6.0 - 24.0 * f)
            _set(pose, upper("R"), pitch=34.0 * f + 20.0, roll=10.0 * f)
            _set(pose, fore("R"), pitch=90.0 * f + 30.0, yaw=50.0 * f)
            _set(pose, upper("L"), pitch=24.0 - 20.0 * f, roll=30.0 * f)
            _set(pose, fore("L"), pitch=30.0)
        else:
            _set(pose, "Pelvis", dy=-0.06 * f)
            _set(pose, "Spine", pitch=4.0 - 12.0 * f, yaw=8.0 * f)
            _set(pose, "Head", pitch=10.0 * f, yaw=-14.0 * f)
            guard(pose, lift=10.0 * f)
            _set(pose, upper("R"), pitch=8.0 + 20.0 * f, roll=-6.0 - 14.0 * f)
            _set(pose, fore("R"), pitch=12.0 + 20.0 * f)
        return pose
    return pose_at


# The charge (C6.9, specs/divide.md#the-harder-fight): he sinks behind the
# shield, runs with it before him, and stumbles when he meets nobody.
CROUCH_SECONDS, RUN_PERIOD, STUMBLE_SECONDS = 1.5, 0.62, 1.6


def sunk(pose, f):
    """The knees bent under him by f, the feet where they were: the thighs
    forward and the shins back by as much as lets the hips down."""
    for s, x in _sides():
        lead = 10.0 if s == "L" else -10.0
        _set(pose, f"Thigh_{s}", pitch=3.0 + (52.0 + lead) * f, roll=-x * (3.0 + 4.0 * f))
        _set(pose, f"Shin_{s}", pitch=-6.0 - 84.0 * f)
        _set(pose, f"Foot_{s}", pitch=3.0 + (32.0 - lead) * f, roll=x * (3.0 + 4.0 * f))


def crouch(bare):
    """He sinks behind the shield and stays down, his weight going back once
    before he goes: what the Surveyor reads before a charge."""
    def pose_at(t):
        f = track(t, [(0.0, 0.0), (0.30, 1.0), (CROUCH_SECONDS, 1.0)])
        back = track(t, [(0.30, 0.0), (0.75, 1.0), (CROUCH_SECONDS, 1.0)])
        pose = {}
        sunk(pose, f)
        _set(pose, "Pelvis", dz=-0.24 * f, dy=-0.07 * f - 0.05 * back, yaw=-10.0 * f)
        _set(pose, "Spine", pitch=4.0 + 26.0 * f, yaw=-8.0 * f)
        _set(pose, "Neck", pitch=-6.0 * f)
        _set(pose, "Head", pitch=-12.0 * f, yaw=14.0 * f)
        guard(pose, lift=-26.0 * f)         # the back's lean would lay the shield flat
        _set(pose, upper("R"), pitch=8.0 - 30.0 * f, roll=-8.0 - 8.0 * f)
        _set(pose, fore("R"), pitch=12.0 + 40.0 * f)
        return pose
    return pose_at


def dash(mps):
    """The charge: a hard run behind the shield, the back low."""
    def pose_at(t):
        p = t / RUN_PERIOD
        pose = {}
        _set(pose, "Bip01", dy=mps * t)
        _set(pose, "Pelvis", dz=-0.07 + 0.035 * C(2 * p), roll=3.0 * S(p), yaw=7.0 * S(p))
        _set(pose, "Spine", pitch=26.0 + 2.0 * C(2 * p), yaw=-9.0 * S(p))
        _set(pose, "Neck", pitch=-6.0)
        _set(pose, "Head", pitch=-12.0 + 1.5 * S(2 * p), yaw=3.0 * S(p))
        for s, x in _sides():
            ph = 0.0 if s == "L" else 0.5
            swing, lift = S(p + ph), max(0.0, C(p + ph))
            _set(pose, f"Thigh_{s}", pitch=16.0 + 42.0 * swing, roll=-x * 1.5)
            _set(pose, f"Shin_{s}", pitch=-(18.0 + 78.0 * lift))
            _set(pose, f"Foot_{s}", pitch=-10.0 * swing + 16.0 * lift)
        guard(pose, lift=-24.0)
        _set(pose, upper("R"), pitch=-42.0 * S(p + 0.5), roll=-8.0)
        _set(pose, fore("R"), pitch=70.0)
        return pose
    return pose_at


def stumble(bare):
    """The charge spent on nobody: he pitches over his own feet, the shield
    flung wide of him and his side open, and gathers himself."""
    def pose_at(t):
        f = track(t, [(0.0, 0.3), (0.18, 1.0), (0.75, 0.85), (1.15, 0.45), (STUMBLE_SECONDS, 0.0)])
        sway = S(t / 0.8) * f
        pose = {}
        sunk(pose, 0.55 * f)
        _set(pose, "Thigh_L", pitch=3.0 + 58.0 * f, roll=3.0)
        _set(pose, "Shin_L", pitch=-6.0 - 46.0 * f)
        _set(pose, "Foot_L", pitch=3.0 - 10.0 * f)
        _set(pose, "Pelvis", dz=-0.17 * f, dy=0.06 * f, roll=6.0 * sway, yaw=16.0 * f)
        _set(pose, "Spine", pitch=4.0 + 40.0 * f, roll=-6.0 * sway, yaw=14.0 * f)
        _set(pose, "Neck", pitch=-4.0 * f)
        _set(pose, "Head", pitch=-10.0 * f + 6.0 * sway, yaw=-10.0 * f)
        guard(pose, f=1.0 - f)
        _set(pose, upper("L"), pitch=25.0 * (1.0 - f) - 26.0 * f, roll=8.0 + 52.0 * f)
        _set(pose, upper("R"), pitch=8.0 + 34.0 * f, roll=-6.0 - 34.0 * f)
        _set(pose, fore("R"), pitch=12.0 + 30.0 * f)
        return pose
    return pose_at


TALK_SECONDS = 2.0


def talk(bare):
    """A gesture as he speaks: shielded, the right hand opens towards the
    Surveyor; bare, both hands, pleading."""
    def pose_at(t):
        f = track(t, [(0.0, 0.0), (0.35, 1.0), (1.4, 1.0), (TALK_SECONDS, 0.0)])
        beat = S(t / 0.7) * f
        pose = idle(bare)(t)
        if bare:
            for s, x in _sides():
                _set(pose, upper(s), pitch=28.0 + 18.0 * f + 4.0 * beat, roll=-x * (6.0 + 6.0 * f))
                _set(pose, fore(s), pitch=38.0 + 20.0 * f, yaw=x * (10.0 + 10.0 * f))
                _set(pose, hand(s), pitch=-40.0 * f, roll=x * 30.0)
        else:
            _set(pose, upper("R"), pitch=8.0 + 40.0 * f + 6.0 * beat, roll=-6.0 - 18.0 * f)
            _set(pose, fore("R"), pitch=12.0 + 40.0 * f, yaw=-20.0 * f)
            _set(pose, hand("R"), pitch=-40.0 * f, roll=30.0 * f)
        return pose
    return pose_at


def death(bare):
    """He sinks to his knees, then falls on his left side and lies there."""
    def pose_at(t):
        knees = track(t, [(0.0, 0.0), (0.25, 0.0), (0.9, 1.0)])
        fall = track(t, [(0.9, 0.0), (1.6, 1.0)])
        stagger = track(t, [(0.0, 0.0), (0.2, 1.0), (0.45, 0.0)])
        pose = {}
        _set(pose, "Pelvis", dy=-0.12 * stagger - 0.10 * knees, dx=-0.30 * fall, dz=-0.48 * knees - 0.30 * fall,
             roll=-78.0 * fall, pitch=-8.0 * knees)
        _set(pose, "Spine", pitch=8.0 + 14.0 * knees - 12.0 * fall, roll=10.0 * fall)
        _set(pose, "Head", pitch=16.0 * knees - 10.0 * fall, roll=24.0 * fall, yaw=10.0 * fall)
        for s, x in _sides():
            _set(pose, f"Thigh_{s}", pitch=3.0 + 80.0 * knees - 30.0 * fall, roll=-x * 6.0)
            _set(pose, f"Shin_{s}", pitch=-6.0 - 95.0 * knees + 20.0 * fall)
            _set(pose, f"Foot_{s}", pitch=40.0 * knees)
            _set(pose, upper(s), pitch=20.0 + 20.0 * stagger - 10.0 * fall, roll=-x * (8.0 + 20.0 * fall))
            _set(pose, fore(s), pitch=40.0 * knees + 20.0 * fall)
        if not bare:
            guard(pose, f=1.0 - knees)
        _set(pose, upper("R"), pitch=40.0 * knees, roll=-10.0)
        _set(pose, fore("R"), pitch=70.0 * knees, yaw=40.0 * knees)
        return pose
    return pose_at


FALL_SECONDS, BREATH_SECONDS = 1.6, 3.0


def fallen(bare):
    """The last blow (C6.9): he falls as `death` has him fall and lies there
    breathing, short and hard, a hand to the wound; from `loop start` on, for
    as long as his story takes."""
    fall = death(bare)

    def pose_at(t):
        pose = fall(min(t, FALL_SECONDS))
        p = max(0.0, t - FALL_SECONDS) / BREATH_SECONDS
        f = track(t, [(0.9, 0.0), (FALL_SECONDS, 1.0), (FALL_SECONDS + BREATH_SECONDS, 1.0)])
        breath = 0.5 - 0.5 * C(2 * p)       # two breaths a loop, none at its ends
        e = pose["Spine"]
        pose["Spine"] = (e[0], e[1], e[2], e[3] + 5.0 * breath, e[4] + 2.5 * breath, e[5])
        e = pose["Head"]
        pose["Head"] = (e[0], e[1], e[2], e[3] - 5.0 * breath, e[4], e[5] + 6.0 * S(p) * f)
        e = pose[upper("R")]
        pose[upper("R")] = (e[0], e[1], e[2], e[3] - 5.0 * breath, e[4], e[5])
        e = pose[fore("R")]
        pose[fore("R")] = (e[0], e[1], e[2], e[3] + 18.0 * f, e[4], e[5] + 12.0 * f)
        return pose
    return pose_at


def run(bare, mps):
    return gait(bare, mps)


def walk_mps(fx):
    return fx["duel"]["walkMps"]


def clips(fx, bare):
    mps = walk_mps(fx)
    # The runs differ: behind the shield, the charge; without it he never runs.
    fight = [Clip("fallen", FALL_SECONDS + BREATH_SECONDS, fallen(bare),
                  loop=(FALL_SECONDS, FALL_SECONDS + BREATH_SECONDS))] if bare else [
        Clip("crouch", CROUCH_SECONDS, crouch(bare)),
        Clip("stumble", STUMBLE_SECONDS, stumble(bare))]
    return [Clip("idle", 2.4, idle(bare)),
            Clip("walkforward", 1.05, gait(bare, mps)),
            Clip("walkback", 1.05, gait(bare, mps, back=True)),
            Clip("runforward", 1.05, gait(bare, mps)) if bare else
            Clip("runforward", RUN_PERIOD, dash(fx["duel"]["charge"]["mps"])),
            Clip("attack1", 1.1, attack(bare), events={"hit": ATTACK_HIT}),
            Clip("hit1", 0.6, hit(bare)),
            Clip("talk", TALK_SECONDS, talk(bare)),
            Clip("death1", 1.6, death(bare))] + fight


COLLISION_BOX = ((-0.30, -0.30, 0.0), (0.30, 0.30, 1.84))


def load_fixture():
    with open(FIXTURE, encoding="utf-8") as f:
        return json.load(f)


def parts(bare):
    return [(bone, _to_atlas(m)) for bone, m in body(bare)]


def meshes(units_per_metre, fx):
    out = {}
    for record_id, bare in ((MODEL_ID, False), (BARE_ID, True)):
        cs = clips(fx, bare)
        out[f"meshes/{model_path(record_id)}"] = rigkit.collada(
            skeleton(), parts(bare), cs, TEXTURES, units_per_metre, record_id, COLLISION_BOX,
            "tools/gen_kaue_figure.py")
        out[f"meshes/datum/{record_id}.txt"] = rigkit.text_keys(cs)
    out[f"meshes/{model_path(SHIELD_BROKEN_ID)}"] = mk.collada(
        shield_broken(), {"kaue": ATLAS}, units_per_metre, SHIELD_BROKEN_ID, tool="tools/gen_kaue_figure.py")
    return out


def records(fx, units_per_metre, esm3):
    """The two CREA records and the broken shield's STAT. He walks at the
    duel's speed; his health is the engine's, never brought down: the duel
    counts his wounds (domain/duel.lua) and the script lays him down."""
    lo, hi = G.CREATURE_WALK_UNITS
    speed = int((walk_mps(fx) * units_per_metre - lo) / (hi - lo) * 100.0 + 0.5)
    attrs = (50, 50, 50, 40, speed, 60, 50, 40)
    return [esm3.crea(rid, model_path(rid), attributes=attrs, health=1000, fatigue=300, combat=0, attack=(0, 0))
            for rid in (MODEL_ID, BARE_ID)] + [esm3.stat(SHIELD_BROKEN_ID, model_path(SHIELD_BROKEN_ID))]


REQUIRED_GROUPS = ("idle", "walkforward", "walkback", "runforward", "attack1", "hit1", "talk", "death1")


def verify(fx):
    """The figure's contract: the engine's root bone, every group the duel's
    script plays, the bash's hit key, root motion at the duel's walk speed
    (backwards in walkback), the arm bones named as the engine masks them,
    and the shield only on ds_kaue."""
    problems = []
    sk = skeleton()
    if sk.bones[0][0] != "Bip01":
        problems.append("root bone is not Bip01")
    for bare in (False, True):
        cs = {c.name: c for c in clips(fx, bare)}
        needed = REQUIRED_GROUPS + (("fallen",) if bare else ("crouch", "stumble"))
        problems += [f"missing group {g}" for g in needed if g not in cs]
        if bare and "fallen" in cs:
            a, b = (cs["fallen"].pose(t) for t in cs["fallen"].loop)
            if any(abs(x - y) > 1e-6 for bone in a for x, y in zip(a[bone], b[bone])):
                problems.append("fallen's breathing does not loop")
        if not bare:
            c = cs["crouch"]
            slowest = max(lv["windupSeconds"] for lv in fx["duel"]["levels"].values())
            if c.duration < slowest:
                problems.append("the crouch is shorter than the longest windup")
            moved = cs["runforward"].pose(cs["runforward"].duration)["Bip01"][1]
            if abs(moved / cs["runforward"].duration - fx["duel"]["charge"]["mps"]) > 1e-9:
                problems.append("runforward is not at the charge's speed")
        h = cs["attack1"].events.get("hit") if "attack1" in cs else None
        if h is None or not 0.0 < h < cs["attack1"].duration:
            problems.append("attack1 has no hit key inside it")
        for name, sign in (("walkforward", 1.0), ("walkback", -1.0)):
            c = cs.get(name)
            if c:
                moved = c.pose(c.duration)["Bip01"][1] - c.pose(0.0)["Bip01"][1]
                if abs(moved / c.duration - sign * walk_mps(fx)) > 1e-9:
                    problems.append(f"{name} root motion {moved / c.duration} m/s")
    for s, _ in _sides():
        for bone in (clavicle(s), upper(s), fore(s), hand(s)):
            if bone.replace("_", " ") not in ENGINE_ARM_BONES:
                problems.append(f"{bone} is not an arm bone name the engine masks")
        if sk.parent.get(upper(s)) != clavicle(s):
            problems.append(f"{upper(s)} does not hang from {clavicle(s)}")
    has = {bare: any("shield" in m.groups for _, m in body(bare)) for bare in (False, True)}
    if not has[False] or has[True]:
        problems.append("the shield must be on ds_kaue alone")
    return problems


def preview_sheet(png):
    """Development aid: both creatures, bind pose and key frames."""
    fx = load_fixture()
    sk = skeleton()
    rows_all = []
    for bare in (False, True):
        ps = body(bare)
        still = lambda pose: {b: e for b, e in pose.items() if b != "Bip01"}  # noqa: E731
        extra = [(fallen(bare)(1.6), 60.0), (fallen(bare)(2.35), 60.0), (fallen(bare)(2.35), 150.0)] if bare else [
            (crouch(bare)(0.8), 60.0), (crouch(bare)(0.8), 90.0), (still(dash(5.5)(0.15)), 90.0), (still(dash(5.5)(0.31)), 30.0),
            (stumble(bare)(0.3), 90.0), (stumble(bare)(0.3), 30.0)]
        frames = [({}, 30.0), (idle(bare)(0.6), 30.0), (idle(bare)(0.6), 150.0), (gait(bare, 1.4)(0.25), 90.0),
                  (attack(bare)(0.45), 60.0), (attack(bare)(0.6), 60.0), (talk(bare)(0.9), 20.0),
                  (death(bare)(1.6), 60.0)] + extra + [({}, 30.0)] * (6 - len(extra))
        tiles = [rigkit.preview(sk, ps, upright(lambda _t, q=pose: q)(0.0), {**COLOURS, "face": COLOURS["skin"]}, view_yaw=yaw) for pose, yaw in frames]
        rows_all += [b"".join(tile[r] for tile in tiles) for r in range(len(tiles[0]))]
    del fx
    return png(len(rows_all[0]) // 3, len(rows_all), rows_all)


if __name__ == "__main__":
    import sys
    import gen_valley
    with open(sys.argv[1], "wb") as f:
        f.write(preview_sheet(gen_valley.png))
