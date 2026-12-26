"""The game's other people (C6.5): rigged, animated COLLADA figures on Kauê's
skeleton (tools/gen_kaue_figure.py), each with a head of their own
(tools/gen_people_heads.py) and clothes from one shared atlas,
textures/datum/people_atlas.png.

PEOPLE describes each one: their head, how tall they are, the clothes they
wear and what they carry. Dalva (specs/orchard.md#the-outsider): a mended
cardigan over a pale blouse, a long skirt, a man's rubber boots and an empty
fruit sack in her left hand.

The people of the lower quarter (specs/breach.md#the-people): four adults on
two heads, a child hooded in the same scarf, and a White Dover soldier behind
a helmet, goggles and a scarf, with a rifle. They only ever run, so their walk
is a run; the adults also kneel, and the soldier's idle is his aim. Each adult has a
second figure with a wound on the chest, for those the creatures kill.

Animation groups: idle, walkforward, walkback, runforward, talk (on the arms),
hit1 and death1; the runners have kneel instead of talk, the soldier shoot.
The same standard-library arithmetic as every figure, so tools/gen_valley.py
writes identical files everywhere.

Usage (development aid): python3 tools/gen_people.py SHEET.png
writes a model sheet of everyone.
"""
import os

import meshkit as mk
import rigkit
import gen_creature as G
import gen_kaue as K
import gen_kaue_figure as KF

SEED = 10207
ATLAS = "textures/datum/people_atlas.png"
ROOT = KF.ROOT
WALK_MPS, RUN_MPS = 1.2, 3.6
RUNNER_MPS = 3.2           # the lower quarter's people (attack.people.runMps); the soldiers a little faster

COLOURS = {
    "dark": (22, 16, 14), "leather": (74, 54, 40), "rubber": (40, 44, 42), "sole": (24, 24, 24), "button": (150, 138, 112),
    "sack": (142, 122, 86), "sack_dark": (96, 80, 54), "wool": (92, 84, 78),
    "dalva_skin": (160, 114, 84), "dalva_cardigan": (124, 84, 74), "dalva_patch": (126, 112, 88),
    "dalva_blouse": (170, 160, 138), "dalva_skirt": (74, 68, 82), "dalva_cloth": (92, 108, 128),
    "man_skin": (150, 108, 82), "woman_skin": (168, 120, 90), "brown_coat": (86, 66, 50), "green_coat": (70, 78, 58),
    "red_coat": (112, 58, 50), "blue_coat": (62, 74, 92), "child_coat": (134, 104, 66), "shirt": (150, 142, 126),
    "trousers": (62, 58, 56), "grey_skirt": (84, 78, 76), "mend": (120, 108, 90),
    "uniform": (74, 78, 74), "vest": (52, 54, 50), "helmet": (86, 90, 86), "glass": (30, 36, 40), "mask": (118, 114, 104),
    "gun": (38, 38, 40), "dove": (196, 194, 186), "blood": (84, 14, 14),
}
MATERIALS = ["dark", "leather", "rubber", "sole", "button", "sack", "sack_dark", "wool",
             "dalva_skin", "dalva_cardigan", "dalva_patch", "dalva_blouse", "dalva_skirt", "dalva_cloth",
             "man_skin", "woman_skin", "brown_coat", "green_coat", "red_coat", "blue_coat", "child_coat", "shirt",
             "trousers", "grey_skirt", "mend", "uniform", "vest", "helmet", "glass", "mask", "gun", "dove", "blood"]
CLOTH = {"sack", "sack_dark", "wool", "dalva_cardigan", "dalva_patch", "dalva_blouse", "dalva_skirt", "dalva_cloth",
         "brown_coat", "green_coat", "red_coat", "blue_coat", "child_coat", "shirt", "trousers", "grey_skirt", "mend",
         "uniform", "vest", "mask"}
PALETTE = KF.Palette("people", ATLAS, MATERIALS, COLOURS, CLOTH, SEED, side=8)

# Each person by their record ID.
PEOPLE = {
    "ds_dalva": dict(name="Dalva", head="dalva", scale=0.90, skin="dalva_skin", coat="dalva_cardigan", patch="dalva_patch",
                     shirt="dalva_blouse", legs="dalva_skirt", skirt=True, boots="rubber", stockings="wool", sack=True),
    "ds_townsman_a": dict(name="A man", head="townsman", scale=0.99, skin="man_skin", coat="brown_coat", patch="mend", shirt="shirt",
                          legs="trousers", boots="leather", kind="runner"),
    "ds_townsman_b": dict(name="A man", head="townsman", scale=0.95, skin="man_skin", coat="green_coat", patch="wool", shirt="wool",
                          legs="trousers", boots="rubber", kind="runner"),
    "ds_townswoman_a": dict(name="A woman", head="townswoman", scale=0.92, skin="woman_skin", coat="red_coat", patch="mend", shirt="shirt",
                            legs="grey_skirt", skirt=True, boots="leather", stockings="wool", kind="runner"),
    "ds_townswoman_b": dict(name="A woman", head="townswoman", scale=0.95, skin="woman_skin", coat="blue_coat", patch="wool", shirt="shirt",
                            legs="trousers", boots="rubber", kind="runner"),
    "ds_child": dict(name="A child", head="townswoman", scale=0.63, head_scale=1.34, skin="woman_skin", coat="child_coat", patch="mend",
                     shirt="wool", legs="trousers", boots="rubber", kind="runner"),
    "ds_soldier": dict(name="A soldier", scale=1.02, skin="leather", coat="uniform", patch="vest", shirt="uniform",
                       legs="uniform", boots="leather", kind="soldier"),
}
# Each grown-up of the quarter once a creature has killed them: the same
# figure with the wound in the mesh. The engine takes a wound worn as an
# effect (anim.addVfx) only once at a time: it writes to the render state that
# every copy of an effect's mesh shares, while the copies are being drawn.
HURT = "_hurt"
PEOPLE.update({rid + HURT: {**p, "kind": "hurt"} for rid, p in list(PEOPLE.items())
               if p.get("kind") == "runner" and rid != "ds_child"})

segment, chain, ellipsoid = KF.segment, KF.chain, KF.ellipsoid
S, C, track, _set, _sides = KF.S, KF.C, KF.track, KF._set, KF._sides
upper, fore, hand = KF.upper, KF.fore, KF.hand


def model_path(record_id):
    return f"datum/{record_id}.dae"


def head_path(name):
    return os.path.join(ROOT, "tools", f"{name}_head.json")


def face_path(name):
    return f"textures/datum/{name}_face.png"


# ---------------------------------------------------------------- geometry

def body(p):
    """[(bone, Mesh)] in the bind pose, in Kauê's proportions (the whole
    figure is scaled by the person's own height)."""
    out = []

    def part(bone):
        mm = mk.Mesh()
        out.append((bone, mm))
        return mm

    coat, shirt, legs, patch = p["coat"], p["shirt"], p["legs"], p["patch"]
    m = part("Pelvis")
    if p.get("skirt"):
        segment(m, legs, (0.0, -0.005, 0.98), (0.0, 0.0, 0.60), 0.170, 0.176, sides=16, bulge=0.0, caps=False)   # between the legs
    ellipsoid(m, legs, (0.0, -0.005, 0.95), (0.165, 0.125, 0.10), sub=2, seed=1)
    loft(m, coat, HEM, 1.0, opening=0.13)

    m = part("Spine")
    loft(m, shirt, TORSO, 0.965)
    loft(m, coat, TORSO[:-2], 1.0, opening=0.09)
    ellipsoid(m, patch, (0.108, 0.100, 1.13), (0.036, 0.020, 0.040), sub=1, seed=10)               # a pocket, mended
    ellipsoid(m, patch, (-0.080, -0.112, 1.25), (0.045, 0.014, 0.050), sub=1, seed=11)
    for k, (y, z) in enumerate(((0.128, 1.33), (0.139, 1.26), (0.130, 1.19))):
        ellipsoid(m, "button", (0.012, y, z), (0.008, 0.005, 0.008), sub=0, seed=12 + k)

    if p.get("kind") == "hurt":
        wound(m)

    if p.get("head"):
        path = head_path(p["head"])
        for bone, name in (("Neck", "scarf"), ("Head", "head")):
            m = part(bone)
            K.part(m, name, path)
            if p.get("head_scale"):
                grown(m, p["head_scale"])
    else:
        soldier_head(part("Neck"), part("Head"))
        soldier_vest(part("Spine"))

    for s, x in _sides():
        sh, el, wr = ((q[0] * x, q[1], q[2]) for q in (KF.SHOULDER, KF.ELBOW, KF.WRIST))
        m = part(upper(s))
        segment(m, coat, sh, el, 0.058, 0.050, sides=9)
        ellipsoid(m, coat, (sh[0] - 0.014 * x, sh[1], sh[2] - 0.012), (0.056, 0.060, 0.052), sub=2, seed=15)
        m = part(fore(s))
        ellipsoid(m, coat, el, (0.050, 0.050, 0.050), sub=1, seed=16)
        segment(m, coat, el, (wr[0], wr[1], wr[2] + 0.05), 0.050, 0.043, sides=9)
        if s == "R":
            ellipsoid(m, patch, (el[0] + 0.010, el[1] - 0.030, el[2] - 0.02), (0.036, 0.028, 0.045), sub=1, seed=17)   # the elbow
        segment(m, p["skin"], (wr[0], wr[1], wr[2] + 0.06), (wr[0], wr[1], wr[2] - 0.01), 0.030, 0.027, sides=8)
        m = part(hand(s))
        ellipsoid(m, p["skin"], (wr[0], wr[1] + 0.008, wr[2] - 0.045), (0.024, 0.040, 0.046), sub=1, seed=18)
        for k in range(4):                                                                       # fingers, half closed
            y = wr[1] + 0.034 - 0.018 * k
            chain(m, p["skin"], [(wr[0], y, wr[2] - 0.075), (wr[0] - 0.006 * x, y, wr[2] - 0.108),
                                 (wr[0] - 0.024 * x, y, wr[2] - 0.124)], [0.0105, 0.0095, 0.0080], sides=5)
        segment(m, p["skin"], (wr[0] - 0.012 * x, wr[1] + 0.036, wr[2] - 0.025), (wr[0] - 0.028 * x, wr[1] + 0.054, wr[2] - 0.075),
                0.012, 0.010, sides=5)
        if s == "R" and p.get("kind") == "soldier":
            rifle(m, wr)
        if s == "L" and p.get("sack"):
            sack(m, (wr[0] - 0.012, wr[1], wr[2] - 0.110))

        hip, knee = (0.10 * x, 0.0, 0.94), (0.10 * x, 0.01, 0.52)
        m = part(f"Thigh_{s}")
        if p.get("skirt"):
            segment(m, legs, (0.075 * x, -0.005, 0.97), (0.085 * x, 0.005, 0.50), 0.108, 0.138, sides=12, bulge=0.02, caps=False)
        else:
            segment(m, legs, hip, knee, 0.080, 0.058, sides=9)
        m = part(f"Shin_{s}")
        if p.get("skirt"):
            segment(m, legs, (0.085 * x, 0.005, 0.56), (0.088 * x, 0.0, 0.30), 0.134, 0.150, sides=12, bulge=0.0, caps=False)
            segment(m, "dark", (0.088 * x, 0.0, 0.315), (0.088 * x, 0.0, 0.31), 0.146, 0.010, sides=12, bulge=-0.4, caps=False)   # in its shade
            segment(m, p["stockings"], (0.10 * x, 0.0, 0.45), (0.10 * x, -0.005, 0.24), 0.048, 0.044, sides=8)
        else:
            ellipsoid(m, legs, knee, (0.058, 0.058, 0.058), sub=1, seed=19)
            segment(m, legs, knee, (0.10 * x, -0.005, 0.26), 0.055, 0.049, sides=9)
        segment(m, p["boots"], (0.10 * x, -0.005, 0.30), (0.10 * x, -0.01, 0.09), 0.062, 0.054, sides=10)
        m = part(f"Foot_{s}")
        ellipsoid(m, p["boots"], (0.10 * x, 0.040, 0.055), (0.056, 0.130, 0.056), sub=2, seed=20)
        ellipsoid(m, p["boots"], (0.10 * x, -0.015, 0.10), (0.054, 0.062, 0.060), sub=1, seed=21)
        m.box("sole", (0.10 * x - 0.052, -0.080, 0.0), (0.10 * x + 0.052, 0.165, 0.016), collide=False)
    return out


def wound(m):
    """What a creature's strike leaves on a coat, over the front of the chest."""
    for k in range(10):
        x = -0.13 + 0.27 * G.hash01(k, 181, SEED)
        z = 1.06 + 0.32 * G.hash01(k, 182, SEED)
        r = 0.035 + 0.045 * G.hash01(k, 183, SEED)
        y = 0.150 - 1.6 * x * x
        pts = []
        for j in range(8):
            a = 2 * mk.PI * j / 8
            rr = r * (1.0 - 0.4 * G.hash01(j, 190 + k, SEED))
            pts.append((x + rr * mk.dcos(a), y - 0.4 * abs(rr * mk.dcos(a)), z + 1.25 * rr * mk.dsin(a)))
        c = (x, y + 0.012, z)
        for j in range(8):
            a, b = pts[j], pts[(j + 1) % 8]
            m.tri("blood", c, b, a, [(q[0] * 2, q[2] * 2) for q in (c, b, a)], collide=False)


# The torso's outline: (height, half its width, its depth in front and behind).
HEM = [(0.85, 0.218, 0.176, 0.192), (0.92, 0.210, 0.170, 0.184), (0.99, 0.186, 0.146, 0.152), (1.07, 0.162, 0.126, 0.127)]
TORSO = [(1.04, 0.160, 0.124, 0.126), (1.10, 0.157, 0.124, 0.122), (1.18, 0.162, 0.132, 0.122), (1.26, 0.172, 0.142, 0.126),
         (1.33, 0.180, 0.134, 0.128), (1.39, 0.186, 0.114, 0.122), (1.43, 0.176, 0.098, 0.112), (1.465, 0.130, 0.084, 0.098),
         (1.495, 0.086, 0.074, 0.084), (1.53, 0.060, 0.062, 0.064), (1.56, 0.052, 0.056, 0.056)]


def loft(m, mat, rings, k=1.0, opening=0.0, sides=24):
    """Cloth round the body through `rings`, each scaled by k; with an
    `opening` (a part of the turn) down its front, as an unbuttoned coat."""
    def at(ring, j):
        z, w, front, back = ring
        c, s = mk.dcos(2 * mk.PI * j / sides), mk.dsin(2 * mk.PI * j / sides)
        # A little squarer than an ellipse.
        q = 1.0 + 0.10 * (2.0 * s * c) * (2.0 * s * c)
        return (k * w * q * s, k * q * (front if c > 0 else back) * c, z)

    for r0, r1 in zip(rings, rings[1:]):
        for j in range(sides):
            turn = (j + 0.5) / sides
            if min(turn, 1.0 - turn) < opening / 2.0:
                continue
            a, b, c, d = at(r0, j), at(r0, j + 1), at(r1, j + 1), at(r1, j)
            G._tri(m, mat, a, c, b)
            G._tri(m, mat, a, d, c)


def grown(m, k, at=(0.0, 0.0, 1.50)):
    """A head k times its size about the neck: a child's, on a small body."""
    for mat, tris in m.groups.items():
        m.groups[mat] = [(tuple(tuple(at[i] + (q[i] - at[i]) * k for i in range(3)) for q in pts), n, uv) for pts, n, uv in tris]


def soldier_head(neck, m):
    """No face to see: a scarf up over the nose, goggles, a steel helmet with
    a white dove's mark on its front."""
    segment(neck, "mask", (0.0, -0.005, 1.46), (0.0, 0.004, 1.60), 0.082, 0.070, sides=14, bulge=0.12)
    ellipsoid(m, "mask", (0.0, 0.012, 1.655), (0.082, 0.100, 0.085), sub=2, seed=31)
    ellipsoid(m, "mask", (0.0, 0.088, 1.640), (0.034, 0.030, 0.040), sub=1, seed=32)
    segment(m, "leather", (-0.088, 0.0, 1.705), (0.088, 0.0, 1.705), 0.018, 0.018, sides=6)
    for x in (-0.034, 0.034):
        ellipsoid(m, "vest", (x, 0.090, 1.705), (0.036, 0.022, 0.026), sub=1, seed=33)
        ellipsoid(m, "glass", (x, 0.101, 1.705), (0.028, 0.018, 0.020), sub=2, seed=34)
    ellipsoid(m, "helmet", (0.0, -0.012, 1.752), (0.108, 0.128, 0.088), sub=3, seed=35)
    segment(m, "helmet", (0.0, -0.012, 1.745), (0.0, -0.012, 1.728), 0.112, 0.128, sides=20)
    ellipsoid(m, "dove", (0.0, 0.112, 1.778), (0.018, 0.010, 0.010), sub=1, seed=36)
    for x in (-1.0, 1.0):
        segment(m, "dove", (0.008 * x, 0.114, 1.782), (0.034 * x, 0.104, 1.800), 0.008, 0.003, sides=5)


def soldier_vest(m):
    """A padded vest over the jacket, pouches across it."""
    loft(m, "vest", TORSO[1:6], 1.10)
    for x in (-0.085, 0.0, 0.085):
        m.box("vest", (x - 0.034, 0.142, 1.10), (x + 0.034, 0.178, 1.20), collide=False)
    m.box("dove", (-0.115, 0.148, 1.305), (-0.060, 0.160, 1.335), collide=False)


def rifle(m, wr):
    """A rifle in the right hand, its barrel along the forearm (down in the
    bind pose, forward once the arm is raised), its sights to local +Y."""
    x, y, z = wr[0] - 0.012, wr[1] + 0.030, wr[2] - 0.075
    m.box("leather", (x - 0.018, y - 0.012, z + 0.02), (x + 0.018, y + 0.045, z + 0.34), collide=False)     # the stock, along the arm
    m.box("gun", (x - 0.020, y + 0.005, z - 0.26), (x + 0.020, y + 0.060, z + 0.05), collide=False)
    m.box("gun", (x - 0.013, y - 0.120, z - 0.17), (x + 0.013, y + 0.010, z - 0.12), collide=False)       # the magazine
    segment(m, "leather", (x, y + 0.030, z - 0.25), (x, y + 0.030, z - 0.46), 0.026, 0.022, sides=8)
    segment(m, "gun", (x, y + 0.036, z - 0.45), (x, y + 0.036, z - 0.68), 0.011, 0.011, sides=6)
    m.box("gun", (x - 0.004, y + 0.045, z - 0.66), (x + 0.004, y + 0.075, z - 0.64), collide=False)


def smooth(mesh, sharpest=0.35):
    """Corner normals averaged where triangles of one material meet, unless
    they meet at an edge (their normals' product under `sharpest`): cloth and
    skin read as round. The heads keep their own."""
    for mat, tris in mesh.groups.items():
        if mat in ("face", "sole", "button"):
            continue
        at = {}
        for pts, n, _ in tris:
            for q in pts:
                at.setdefault(tuple(int(c * 20000.0 + 1000000.5) for c in q), []).append(n)
        for i, (pts, n, uv) in enumerate(tris):
            corner = []
            for q in pts:
                near = [o for o in at[tuple(int(c * 20000.0 + 1000000.5) for c in q)]
                        if o[0] * n[0] + o[1] * n[1] + o[2] * n[2] > sharpest]
                corner.append(mk.normalize(tuple(sum(o[k] for o in near) for k in range(3))))
            tris[i] = (pts, tuple(corner), uv)
    return mesh


def sack(m, at):
    """An empty jute sack held by its gathered neck."""
    x, y, z = at
    segment(m, "sack", (x, y, z + 0.05), (x, y, z - 0.03), 0.030, 0.026, sides=8)
    segment(m, "sack_dark", (x, y, z - 0.020), (x, y, z - 0.034), 0.030, 0.030, sides=8)
    ellipsoid(m, "sack", (x - 0.012, y - 0.005, z - 0.17), (0.046, 0.090, 0.16), sub=2, rough=0.20, seed=22)
    ellipsoid(m, "sack", (x + 0.004, y + 0.020, z - 0.29), (0.040, 0.105, 0.09), sub=2, rough=0.25, seed=23)


# ---------------------------------------------------------------- animation

def arms(pose, p, swing=0.0, lift=0.0):
    for s, x in _sides():
        k = swing if s == "L" else -swing
        heavy = 0.6 if s == "L" and p.get("sack") else 1.0
        _set(pose, upper(s), pitch=6.0 + k * heavy + lift, roll=-x * 7.0)
        _set(pose, fore(s), pitch=16.0 + 0.4 * max(0.0, k) + lift, yaw=x * 6.0)
        _set(pose, hand(s), pitch=4.0, roll=-x * 2.0)


def idle(p):
    """She stands, her weight on one leg, and breathes."""
    def pose_at(t):
        q = t / 4.0
        pose = {}
        _set(pose, "Pelvis", dz=-0.004 + 0.003 * S(q), roll=1.5, yaw=1.5 * S(q))
        _set(pose, "Spine", pitch=5.0 + 1.2 * S(q), roll=-1.5, yaw=-1.5 * S(q))
        _set(pose, "Neck", pitch=2.0)
        _set(pose, "Head", pitch=-4.0 + 1.0 * S(q), yaw=2.5 * S(q + 0.3), roll=1.0)
        for s, x in _sides():
            _set(pose, f"Thigh_{s}", pitch=2.0 if s == "R" else 6.0, roll=-x * 1.5)
            _set(pose, f"Shin_{s}", pitch=-3.0 if s == "R" else -11.0)
            _set(pose, f"Foot_{s}", pitch=1.0 if s == "R" else 5.0, roll=x * 1.5)
        arms(pose, p, swing=0.8 * S(q))
        return pose
    return pose_at


def gait(p, mps, period, stride, back=False):
    run = mps > 2.0

    def pose_at(t):
        q = t / period * (-1.0 if back else 1.0)
        pose = {}
        _set(pose, "Bip01", dy=(-mps if back else mps) * t)
        bob = 0.030 if run else 0.012
        _set(pose, "Pelvis", dz=-bob + bob * C(2 * q), roll=2.0 * S(q), yaw=4.0 * S(q))
        _set(pose, "Spine", pitch=(16.0 if run else 6.0) + 1.5 * C(2 * q), yaw=-6.0 * S(q))
        _set(pose, "Head", pitch=(-12.0 if run else -4.0) + 1.5 * S(2 * q), yaw=2.0 * S(q))
        for s, x in _sides():
            ph = 0.0 if s == "L" else 0.5
            lift = max(0.0, C(q + ph))
            knee = 70.0 if run else 38.0
            _set(pose, f"Thigh_{s}", pitch=stride * S(q + ph) + (8.0 if run else 2.0), roll=-x * 1.5)
            _set(pose, f"Shin_{s}", pitch=-(8.0 + knee * lift))
            _set(pose, f"Foot_{s}", pitch=-0.3 * stride * S(q + ph) + 0.3 * knee * lift)
        arms(pose, p, swing=(-34.0 if run else -14.0) * S(q))
        if run:
            for s, x in _sides():
                _set(pose, fore(s), pitch=78.0, yaw=x * 12.0)
        return pose
    return pose_at


TALK_SECONDS = 2.4


def talk(p):
    """The right hand rises, open, towards the one she speaks to."""
    def pose_at(t):
        f = track(t, [(0.0, 0.0), (0.45, 1.0), (1.7, 1.0), (TALK_SECONDS, 0.0)])
        beat = S(t / 0.8) * f
        pose = idle(p)(t)
        _set(pose, upper("R"), pitch=6.0 + 34.0 * f + 5.0 * beat, roll=-7.0 - 8.0 * f)
        _set(pose, fore("R"), pitch=16.0 + 52.0 * f, yaw=6.0 - 20.0 * f)
        _set(pose, hand("R"), pitch=4.0 - 30.0 * f, roll=-2.0 + 35.0 * f)
        return pose
    return pose_at


def kneel(p):
    """On both knees by someone, bent over them."""
    def pose_at(t):
        q = t / 4.0
        pose = {}
        _set(pose, "Pelvis", dz=-0.47, dy=-0.06, pitch=-4.0)
        _set(pose, "Spine", pitch=38.0 + 3.0 * S(q))
        _set(pose, "Neck", pitch=8.0)
        _set(pose, "Head", pitch=20.0 + 3.0 * S(q + 0.2), yaw=4.0 * S(q))
        for s, x in _sides():
            _set(pose, f"Thigh_{s}", pitch=16.0, roll=-x * 5.0)
            _set(pose, f"Shin_{s}", pitch=-104.0)
            _set(pose, f"Foot_{s}", pitch=-38.0)
            _set(pose, upper(s), pitch=4.0 + 4.0 * S(q), roll=-x * 6.0)
            _set(pose, fore(s), pitch=26.0, yaw=x * 16.0)
            _set(pose, hand(s), pitch=-20.0)
        return pose
    return pose_at


# Both arms on the rifle, solved so that the barrel points the way it should
# and the left hand holds the fore-end: aimed level ahead, and carried across
# the body on the run. Right upper arm (pitch, roll, yaw), forearm (pitch,
# yaw) and hand (pitch, yaw), then the left's, its hand (pitch, roll).
RIFLE_AIMED = (30, 3, 18, 125, 31, -84, 32, 76, 24, -39, 17, -45, 19, -15)
RIFLE_CARRIED = (-56, -13, 20, 111, 5, -6, 4, 15, -30, 9, 15, -35, -10, 0)


def rifle_arms(pose, arms, kick=0.0):
    a = [float(x) for x in arms]
    _set(pose, upper("R"), pitch=a[0] - 5.0 * kick, roll=a[1], yaw=a[2])
    _set(pose, fore("R"), pitch=a[3] + 3.0 * kick, yaw=a[4])
    _set(pose, hand("R"), pitch=a[5] + 6.0 * kick, yaw=a[6])
    _set(pose, upper("L"), pitch=a[7] - 3.0 * kick, roll=a[8], yaw=a[9])
    _set(pose, fore("L"), pitch=a[10] + 6.0 * kick, yaw=a[11])
    _set(pose, hand("L"), pitch=a[12], roll=a[13])


def aim(p, kicks=False):
    """A soldier's stance, the rifle at the shoulder; with kicks, one shot."""
    def pose_at(t):
        q, kick = t / 4.0, track(t, [(0.0, 0.0), (0.05, 1.0), (0.4, 0.0)]) if kicks else 0.0
        pose = {}
        _set(pose, "Pelvis", dz=-0.03, yaw=-14.0, dy=-0.02 * kick)
        _set(pose, "Spine", pitch=10.0 + 0.8 * S(q) - 3.0 * kick, yaw=4.0)
        _set(pose, "Head", pitch=2.0, yaw=8.0, roll=-6.0)
        for s, x in _sides():
            _set(pose, f"Thigh_{s}", pitch=20.0 if s == "L" else -10.0, roll=-x * 4.0)
            _set(pose, f"Shin_{s}", pitch=-20.0 if s == "L" else -14.0)
            _set(pose, f"Foot_{s}", pitch=2.0 if s == "L" else 22.0)
        rifle_arms(pose, RIFLE_AIMED, kick)
        return pose
    return pose_at


def jog(p, mps, period, stride):
    """A soldier's run, the rifle carried low in both hands."""
    base = gait(p, mps, period, stride)

    def pose_at(t):
        pose = base(t)
        rifle_arms(pose, RIFLE_CARRIED)
        return pose
    return pose_at


def clips(p):
    if p.get("kind") == "hurt":
        # They only fall; the engine asks for the rest.
        return [KF.Clip("idle", 1.0, idle(p)),
                KF.Clip("walkforward", 0.62, gait(p, RUNNER_MPS, 0.62, 38.0)),
                KF.Clip("walkback", 1.1, gait(p, WALK_MPS, 1.1, 16.0, back=True)),
                KF.Clip("runforward", 0.62, gait(p, RUNNER_MPS, 0.62, 38.0)),
                KF.Clip("hit1", 0.6, KF.hit(True)),
                KF.Clip("death1", 1.6, KF.death(True))]
    if p.get("kind") == "runner":
        # They only run: the group the engine walks them with is their run.
        return [KF.Clip("idle", 4.0, idle(p)),
                KF.Clip("walkforward", 0.62, gait(p, RUNNER_MPS, 0.62, 38.0)),
                KF.Clip("walkback", 1.1, gait(p, WALK_MPS, 1.1, 16.0, back=True)),
                KF.Clip("runforward", 0.62, gait(p, RUNNER_MPS, 0.62, 38.0)),
                KF.Clip("hit1", 0.6, KF.hit(True)),
                KF.Clip("kneel", 4.0, kneel(p)),
                KF.Clip("death1", 1.6, KF.death(True))]
    if p.get("kind") == "soldier":
        return [KF.Clip("idle", 4.0, aim(p)),
                KF.Clip("walkforward", 0.66, jog(p, RUN_MPS, 0.66, 38.0)),
                KF.Clip("walkback", 1.1, gait(p, WALK_MPS, 1.1, 16.0, back=True)),
                KF.Clip("runforward", 0.66, jog(p, RUN_MPS, 0.66, 38.0)),
                KF.Clip("hit1", 0.6, KF.hit(True)),
                KF.Clip("shoot", 0.5, aim(p, kicks=True)),
                KF.Clip("death1", 1.6, KF.death(True))]
    return [KF.Clip("idle", 4.0, idle(p)),
            KF.Clip("walkforward", 1.1, gait(p, WALK_MPS, 1.1, 21.0)),
            KF.Clip("walkback", 1.1, gait(p, WALK_MPS, 1.1, 16.0, back=True)),
            KF.Clip("runforward", 0.66, gait(p, RUN_MPS, 0.66, 40.0)),
            KF.Clip("hit1", 0.6, KF.hit(True)),
            KF.Clip("talk", TALK_SECONDS, talk(p)),
            KF.Clip("death1", 1.6, KF.death(True))]


REQUIRED_GROUPS = ("idle", "walkforward", "walkback", "runforward", "hit1", "death1")
OWN_GROUP = {"runner": "kneel", "soldier": "shoot", "hurt": "death1", None: "talk"}


def speeds(p):
    """Metres per second of the walk and run clips' root motion."""
    return {"runner": (RUNNER_MPS, RUNNER_MPS), "hurt": (RUNNER_MPS, RUNNER_MPS), "soldier": (RUN_MPS, RUN_MPS)}.get(p.get("kind"), (WALK_MPS, RUN_MPS))


# ---------------------------------------------------------------- output

def meshes(units_per_metre):
    out = {}
    for rid, p in sorted(PEOPLE.items()):
        cs = clips(p)
        parts = [(bone, PALETTE.apply(smooth(m))) for bone, m in body(p)]
        h = p["scale"]
        # Metres times the units per metre times her own height; root motion
        # is drawn with it, so the clips' speeds are divided by it (records).
        out[f"meshes/{model_path(rid)}"] = rigkit.collada(
            KF.skeleton(), parts, cs, {"people": ATLAS, **({"face": face_path(p["head"])} if p.get("head") else {})}, units_per_metre * h, rid,
            KF.COLLISION_BOX, "tools/gen_people.py")
        out[f"meshes/datum/{rid}.txt"] = rigkit.text_keys(cs)
    return out


def atlas(png):
    return PALETTE.image(png)


def records(units_per_metre, esm3):
    """One CREA record each; health is the engine's, never brought down by it."""
    lo, hi = G.CREATURE_WALK_UNITS
    out = []
    for rid, p in sorted(PEOPLE.items()):
        # A runner's is their own speed, whatever their height; the rest walk with their legs' length.
        mps = speeds(p)[0] if p.get("kind") else WALK_MPS * p["scale"]
        speed = int((mps * units_per_metre - lo) / (hi - lo) * 100.0 + 0.5)
        out.append(esm3.crea(rid, model_path(rid), attributes=(50, 50, 50, 40, speed, 60, 50, 40), health=1000, fatigue=300,
                             combat=0, attack=(0, 0)))
    return out


def verify():
    """The figures' contract: every group, the heads kept, the walk's root motion."""
    problems = []
    for rid, p in PEOPLE.items():
        cs = {c.name: c for c in clips(p)}
        problems += [f"{rid}: missing group {g}" for g in (*REQUIRED_GROUPS, OWN_GROUP[p.get("kind")]) if g not in cs]
        for name, want in (("walkforward", speeds(p)[0]), ("walkback", -WALK_MPS), ("runforward", speeds(p)[1])):
            c = cs[name]
            moved = c.pose(c.duration)["Bip01"][1] - c.pose(0.0)["Bip01"][1]
            if abs(moved / c.duration - want) > 1e-9:
                problems.append(f"{rid}: {name} root motion {moved / c.duration} m/s")
        if p.get("head") and not os.path.exists(head_path(p["head"])):
            problems.append(f"{rid}: no head {head_path(p['head'])} (tools/gen_people_heads.py)")
    return problems


def preview_sheet(png):
    rows_all = []
    for _, p in sorted(PEOPLE.items()):
        ps = body(p)
        frames = [(idle(p)(0.6), 25.0), (idle(p)(0.6), 100.0), (idle(p)(0.6), 200.0), (gait(p, WALK_MPS, 1.1, 21.0)(0.25), 80.0),
                  (gait(p, RUN_MPS, 0.66, 40.0)(0.16), 80.0), (talk(p)(1.0), 20.0)]
        if p.get("kind") == "runner":
            frames = [(idle(p)(0.6), 25.0), (idle(p)(0.6), 200.0), (gait(p, RUNNER_MPS, 0.62, 38.0)(0.16), 80.0), (kneel(p)(0.5), 60.0),
                      (kneel(p)(0.5), 20.0), (KF.death(True)(1.6), 60.0)]
        elif p.get("kind") == "hurt":
            frames = [(idle(p)(0.6), 25.0), (idle(p)(0.6), 340.0), (KF.hit(True)(0.2), 25.0)] + [(KF.death(True)(t), 40.0) for t in (0.4, 0.8, 1.6)]
        elif p.get("kind") == "soldier":
            frames = [(aim(p)(0.6), 25.0), (aim(p)(0.6), 90.0), (aim(p)(0.6), 200.0), (aim(p, True)(0.05), 60.0),
                      (jog(p, RUN_MPS, 0.66, 38.0)(0.16), 80.0), (jog(p, RUN_MPS, 0.66, 38.0)(0.3), 30.0)]
        tiles = [rigkit.preview(KF.skeleton(), ps, KF.upright(lambda _t, q=pose: q)(0.0), {**COLOURS, "face": COLOURS[p["skin"]]}, view_yaw=yaw, metres=2.1)
                 for pose, yaw in frames]
        rows_all += [b"".join(tile[r] for tile in tiles) for r in range(len(tiles[0]))]
    return png(len(rows_all[0]) // 3, len(rows_all), rows_all)


if __name__ == "__main__":
    import sys
    import gen_valley
    with open(sys.argv[1], "wb") as f:
        f.write(preview_sheet(gen_valley.png))
