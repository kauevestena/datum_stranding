"""Generated mutant ant (asset A09): a rigged, animated COLLADA creature.

The only creature in Relay Valley (world and story, creatures): a man-sized
worker ant walking upright, about 2 m tall, with a cracked exoskeleton, a
heavy gaster, hooked mandibles, elbowed antennae, a forward-reaching main
pair of arms and a smaller second pair that twitches. One animation set
serves every difficulty level and each of its three looks
(specs/bestiary.md#how-they-look), whose bodies tools/gen_bugs.py sculpts.

The skeleton is humanoid in layout (pelvis, spine, neck, head, two arms, two
legs) with the extra limbs, mandibles, antennae and gaster as secondary bones.
Every plate is rigid on its bone. Animation groups: idle, walkforward, walkback,
runforward, attack1 (with an "attack1: hit" key), hit1 and death1. Bip01
carries the forward root motion of the walk (the fixture's patrol speed) and
the run (the mean of the pursuit speeds), so the engine can match the stride
to the actual speed, and backward root motion in walkback: the engine moves a
creature by its animation alone, and one without that group cannot step back.

Called by tools/gen_valley.py, like the props and the vegetation.
"""
import functools
import json
import os

import meshkit as mk
import rigkit
from procnoise import hash01

SEED = 4409
MODEL_ID = "ds_mutant_ant"
KIND = "ant"                                   # tools/bugs/ant.json
SCALES = (1.0, 1.05, 0.94)                     # the size of each look
PREVIEW_COLOURS = {"shell": (82, 44, 30), "head": (90, 46, 30), "horn": (52, 32, 24), "dark": (44, 30, 24),
                   "soft": (142, 118, 94), "eye": (24, 22, 26)}


# ---------------------------------------------------------------- skeleton (metres, facing +Y, feet at 0)

def _sides():
    return (("L", -1.0), ("R", 1.0))


def skeleton():
    b = [("Bip01", None, (0.0, 0.0, 0.0)),
         ("Pelvis", "Bip01", (0.0, -0.02, 0.98)),
         ("Gaster", "Pelvis", (0.0, -0.14, 0.98))]
    for s, x in _sides():
        b += [(f"Thigh_{s}", "Pelvis", (0.13 * x, 0.0, 0.98)),
              (f"Shin_{s}", f"Thigh_{s}", (0.16 * x, 0.10, 0.55)),
              (f"Foot_{s}", f"Shin_{s}", (0.16 * x, -0.04, 0.10))]
    b += [("Spine", "Pelvis", (0.0, 0.02, 1.08)),
          ("Neck", "Spine", (0.0, 0.10, 1.60)),
          ("Head", "Neck", (0.0, 0.14, 1.68))]
    for s, x in _sides():
        b += [(f"Mandible_{s}", "Head", (0.07 * x, 0.35, 1.71)),
              (f"Antenna1_{s}", "Head", (0.06 * x, 0.33, 1.86)),
              (f"Antenna2_{s}", f"Antenna1_{s}", (0.20 * x, 0.40, 2.02)),
              (f"UpperArm_{s}", "Spine", (0.20 * x, 0.10, 1.48)),
              (f"Forearm_{s}", f"UpperArm_{s}", (0.30 * x, 0.12, 1.16)),
              (f"Claw_{s}", f"Forearm_{s}", (0.30 * x, 0.36, 1.08)),
              (f"ExtraArm_{s}", "Spine", (0.17 * x, 0.08, 1.26)),
              (f"ExtraFore_{s}", f"ExtraArm_{s}", (0.33 * x, 0.16, 1.20))]
    return rigkit.Skeleton(b)


# ---------------------------------------------------------------- geometry

TILE = 0.6


def _tri(m, mat, a, b, c):
    n = mk.normalize(mk.cross(mk.sub(b, a), mk.sub(c, a)))
    m.tri(mat, a, b, c, mk.planar_uv(n, (a, b, c), TILE), collide=False)


def _frame(d):
    ref = (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)
    u = mk.normalize(mk.cross(d, ref))
    return u, mk.cross(d, u)


def segment(m, mat, a, b, r0, r1, sides=8, bulge=0.12, caps=True):
    """A tapered limb segment from a to b, slightly swollen in the middle."""
    d = mk.normalize(mk.sub(b, a))
    u, v = _frame(d)
    ring = [(mk.dcos(2 * mk.PI * k / sides), mk.dsin(2 * mk.PI * k / sides)) for k in range(sides)]
    rm = (r0 + r1) / 2.0 * (1.0 + bulge)
    mid = tuple((a[i] + b[i]) / 2.0 for i in range(3))
    rings = []
    for c, r in ((a, r0), (mid, rm), (b, r1)):
        rings.append([tuple(c[i] + r * (cs * u[i] + sn * v[i]) for i in range(3)) for cs, sn in ring])
    for k in range(2):
        for j in range(sides):
            p0, p1 = rings[k][j], rings[k][(j + 1) % sides]
            q0, q1 = rings[k + 1][j], rings[k + 1][(j + 1) % sides]
            _tri(m, mat, p0, p1, q1)
            _tri(m, mat, p0, q1, q0)
    if caps:
        for j in range(sides):
            _tri(m, mat, a, rings[0][(j + 1) % sides], rings[0][j])
            _tri(m, mat, b, rings[2][j], rings[2][(j + 1) % sides])


def chain(m, mat, points, radii, sides=8):
    for k in range(len(points) - 1):
        segment(m, mat, points[k], points[k + 1], radii[k], radii[k + 1], sides, bulge=0.0)


def cone(m, mat, base, tip, r, sides=5):
    d = mk.normalize(mk.sub(tip, base))
    u, v = _frame(d)
    ring = [tuple(base[i] + r * (mk.dcos(2 * mk.PI * k / sides) * u[i] + mk.dsin(2 * mk.PI * k / sides) * v[i])
                  for i in range(3)) for k in range(sides)]
    for k in range(sides):
        _tri(m, mat, ring[k], ring[(k + 1) % sides], tip)
        _tri(m, mat, base, ring[(k + 1) % sides], ring[k])


_SPHERE = {}


def ellipsoid(m, mat, c, radii, tilt=0.0, sub=2, rough=0.0, seed=0):
    """Ellipsoid tilted about X (degrees, positive lifts its +Y end). rough
    displaces each vertex along its radius, for an uneven, plated surface."""
    if sub not in _SPHERE:
        _SPHERE[sub] = mk.icosphere(sub)
    verts, faces = _SPHERE[sub]
    rot = rigkit.rotation(tilt, 0.0, 0.0)
    pts = []
    for i, p in enumerate(verts):
        k = 1.0 + rough * (hash01(i, seed, SEED) - 0.5)
        q = rigkit.apply(rot, (p[0] * radii[0] * k, p[1] * radii[1] * k, p[2] * radii[2] * k))
        pts.append((q[0] + c[0], q[1] + c[1], q[2] + c[2]))
    for a, b, d in faces:
        _tri(m, mat, pts[a], pts[b], pts[d])


# ---------------------------------------------------------------- the bodies (tools/gen_bugs.py)

KEPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bugs")
LOOKS = ("", "_b", "_c")                       # what each look adds to the model's name
_KEPT = {}


def kept(kind):
    if kind not in _KEPT:
        with open(os.path.join(KEPT, kind + ".json"), encoding="utf-8") as f:
            _KEPT[kind] = json.load(f)
    return _KEPT[kind]


def worn(kind, look):
    """[(bone, Mesh)] in the bind pose: the pieces of a sculpted body that one
    of its looks has."""
    out = []
    for piece in kept(kind)["pieces"]:
        if look not in piece["looks"]:
            continue
        m = mk.Mesh()
        points = [(tuple(v * 1e-5 for v in p[:3]), tuple(v * 1e-3 for v in p[3:6]), (p[6] * 1e-4, p[7] * 1e-4)) for p in piece["points"]]
        m.groups[piece["material"]] = [tuple(tuple(points[i][k] for i in f) for k in range(3)) for f in piece["faces"]]
        out.append((piece["bone"], m))
    return out


def wears(kind, look):
    """{material: texture path} of one look of a kind."""
    data = kept(kind)
    mats = sorted({p["material"] for p in data["pieces"]})
    return {m: f"textures/datum/bug_{kind}_{data['looks'][m][look] if m in data['looks'] else m}.png" for m in mats}


def parts(look=0):
    return worn(KIND, look)


# ---------------------------------------------------------------- animation

def S(phase):
    return mk.dsin(2.0 * mk.PI * phase)


def C(phase):
    return mk.dcos(2.0 * mk.PI * phase)


def track(t, keys):
    """Smoothly interpolated value through (time, value) keys; held outside them."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            f = (t - t0) / (t1 - t0)
            f = f * f * (3.0 - 2.0 * f)
            return v0 + (v1 - v0) * f
    return keys[-1][1]


def pulse(t, at, width):
    """A sharp 0..1..0 bump centred on `at`, zero outside at ± width."""
    d = abs(t - at) / width
    return 0.0 if d >= 1.0 else (1.0 - d) * (1.0 - d) * (1.0 + 2.0 * d)


def _set(pose, bone, dx=0.0, dy=0.0, dz=0.0, pitch=0.0, roll=0.0, yaw=0.0):
    pose[bone] = (dx, dy, dz, pitch, roll, yaw)


HANGING = tuple(f"{b}_{s}" for b in ("UpperArm", "ExtraArm") for s in "LR")


def upright(pose_at, hanging=HANGING):
    """The poses are written with a positive pitch leaning the back, neck and
    head forward, but the rig's positive pitch swings a hanging limb forward,
    which tips the bones that point up backward: turned over here, for every
    pose it wraps. The arms hang from the back and keep the way they point."""
    @functools.wraps(pose_at)
    def turned(*args, **kw):
        pose = dict(pose_at(*args, **kw))
        lean = pose.get("Spine", (0.0,) * 6)[3]
        for bone in ("Spine", "Neck", "Head"):
            if bone in pose:
                e = pose[bone]
                pose[bone] = (e[0], e[1], e[2], -e[3], e[4], e[5])
        for bone in hanging:
            e = pose.get(bone, (0.0,) * 6)
            pose[bone] = (e[0], e[1], e[2], e[3] + 2.0 * lean, e[4], e[5])
        return pose
    return turned


@upright
def idle(t):
    T = 2.4
    p = t / T
    pose = {}
    jerk = pulse(t, 1.55, 0.14)
    _set(pose, "Pelvis", dz=0.012 * S(p))
    _set(pose, "Gaster", pitch=3.0 * S(p + 0.25), yaw=2.0 * S(2 * p))
    _set(pose, "Spine", pitch=4.0 + 2.0 * S(p), yaw=2.0 * S(p + 0.1))
    _set(pose, "Neck", pitch=-2.0)
    _set(pose, "Head", pitch=3.0 * S(2 * p), yaw=6.0 * S(p + 0.2) + 16.0 * jerk, roll=8.0 * jerk)
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.37
        _set(pose, f"Mandible_{s}", yaw=-x * (5.0 + 6.0 * max(0.0, S(3 * p + ph))))
        _set(pose, f"Antenna1_{s}", pitch=8.0 * S(2 * p + ph), yaw=-x * 8.0 * S(p + ph))
        _set(pose, f"Antenna2_{s}", pitch=-10.0 * S(2 * p + ph + 0.2))
        _set(pose, f"UpperArm_{s}", pitch=10.0 + 3.0 * S(p + ph), roll=-x * 4.0)
        _set(pose, f"Forearm_{s}", pitch=4.0 * S(p + ph + 0.3))
        _set(pose, f"Claw_{s}", pitch=10.0 * S(2 * p + ph) * S(2 * p + ph))
        tw = S(4 * p + ph)
        _set(pose, f"ExtraArm_{s}", pitch=6.0 * tw * tw * tw, roll=-x * 14.0 * tw * tw * tw)
        _set(pose, f"ExtraFore_{s}", yaw=x * 20.0 * pulse(t, 0.6 + 0.9 * ph, 0.12))
        _set(pose, f"Thigh_{s}", pitch=4.0, roll=-x * 3.0)
        _set(pose, f"Shin_{s}", pitch=-6.0)
        _set(pose, f"Foot_{s}", pitch=2.0)
    return pose


@upright
def gait(t, period, speed, stride, knee, lean, arm_lift, arm_swing, bob, jaw):
    p = t / period
    pose = {}
    _set(pose, "Bip01", dy=speed * t)
    _set(pose, "Pelvis", dz=-bob * 0.5 + bob * C(2 * p), roll=4.0 * S(p), yaw=5.0 * S(p))
    _set(pose, "Gaster", pitch=4.0 * S(2 * p + 0.2), yaw=-5.0 * S(p))
    _set(pose, "Spine", pitch=lean + 2.0 * C(2 * p), yaw=-6.0 * S(p))
    _set(pose, "Head", pitch=-lean * 0.7 + 3.0 * S(2 * p), yaw=4.0 * S(p) + 3.0 * S(5 * p))
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.5
        swing = S(p + ph)
        lift = max(0.0, C(p + ph))
        _set(pose, f"Thigh_{s}", pitch=stride * swing + 6.0, roll=-x * 2.0)
        _set(pose, f"Shin_{s}", pitch=-(8.0 + knee * lift))
        _set(pose, f"Foot_{s}", pitch=0.5 * (stride * swing) * -0.6 + 0.4 * knee * lift)
        _set(pose, f"UpperArm_{s}", pitch=arm_lift - arm_swing * swing, roll=-x * 6.0)
        _set(pose, f"Forearm_{s}", pitch=5.0 + 6.0 * lift)
        _set(pose, f"Claw_{s}", pitch=8.0 * S(2 * p + ph))
        _set(pose, f"Mandible_{s}", yaw=-x * (jaw + 4.0 * S(2 * p + ph)))
        _set(pose, f"Antenna1_{s}", pitch=-6.0 + 8.0 * S(p + ph), yaw=-x * 6.0 * C(p + ph))
        _set(pose, f"Antenna2_{s}", pitch=-8.0 * S(2 * p + ph))
        tw = S(3 * p + ph)
        _set(pose, f"ExtraArm_{s}", pitch=10.0 * tw * tw * tw, roll=-x * (8.0 + 10.0 * tw * tw * tw))
        _set(pose, f"ExtraFore_{s}", yaw=x * 12.0 * S(2 * p + ph))
    return pose


BESTIARY = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "specs", "fixtures", "bestiary.json")


def kind(name):
    """A kind's numbers by level (specs/bestiary.md)."""
    with open(BESTIARY, encoding="utf-8") as f:
        return json.load(f)["kinds"][name]


def crouch(key):
    """What crouching changes for the Surveyor (C7.6)."""
    with open(BESTIARY, encoding="utf-8") as f:
        return json.load(f)["crouch"][key]


def gait_speeds(fx, species="mutant-ant"):
    """Root-motion speeds in m/s: the patrol speed, its own or every kind's, and
    the kind's mean pursuit speed."""
    levels = kind(species)
    pursue = [level["pursueMps"] for level in levels.values()]
    own = levels[fx["encounter"]["defaultDifficulty"]].get("patrolMps")
    return own or fx["encounter"]["creatureCommon"]["patrolMps"], sum(pursue) / len(pursue)


def walk(t, mps=2.0):
    return gait(t, 1.0, mps, stride=26.0, knee=42.0, lean=8.0, arm_lift=14.0, arm_swing=14.0, bob=0.025, jaw=5.0)


def run(t, mps=4.25):
    return gait(t, 0.6, mps, stride=40.0, knee=70.0, lean=22.0, arm_lift=48.0, arm_swing=20.0, bob=0.04, jaw=16.0)


BACK_MPS = 1.5   # the step back that leaves the Surveyor room (C.BACK_MPS in domain/creature.lua)


def backwards(walk, seconds):
    """A walk's stride in reverse, its root motion backwards."""
    def pose_at(t):
        pose = walk(seconds - t, 0.0)
        _set(pose, "Bip01", dy=-BACK_MPS * t)
        return pose
    return rigkit.Clip("walkback", seconds, pose_at)


ATTACK_HIT = 0.55


@upright
def attack(t):
    pose = {}
    _set(pose, "Pelvis", dy=track(t, [(0, 0), (0.35, -0.08), (0.55, 0.18), (1.1, 0)]))
    _set(pose, "Spine", pitch=track(t, [(0, 8), (0.35, -14), (0.55, 28), (0.8, 20), (1.1, 8)]))
    _set(pose, "Head", pitch=track(t, [(0, -6), (0.35, 10), (0.55, -22), (1.1, -6)]))
    _set(pose, "Gaster", pitch=track(t, [(0, 0), (0.35, 10), (0.55, -12), (1.1, 0)]))
    for s, x in _sides():
        _set(pose, f"UpperArm_{s}", pitch=track(t, [(0, 12), (0.35, 125), (0.55, 40), (0.8, 30), (1.1, 12)]),
             roll=-x * track(t, [(0, 4), (0.35, 25), (0.55, 4)]))
        _set(pose, f"Forearm_{s}", pitch=track(t, [(0, 0), (0.35, 40), (0.55, -10), (1.1, 0)]))
        _set(pose, f"Claw_{s}", pitch=track(t, [(0, 0), (0.35, 30), (0.55, -30), (1.1, 0)]))
        _set(pose, f"Mandible_{s}", yaw=-x * track(t, [(0, 6), (0.35, 35), (0.55, -6), (1.1, 6)]))
        _set(pose, f"ExtraArm_{s}", pitch=track(t, [(0, 0), (0.35, 40), (0.55, -20), (1.1, 0)]),
             roll=-x * track(t, [(0, 8), (0.35, 30), (0.55, 10), (1.1, 8)]))
        _set(pose, f"ExtraFore_{s}", yaw=x * track(t, [(0, 0), (0.35, 30), (0.55, -10), (1.1, 0)]))
        _set(pose, f"Antenna1_{s}", pitch=track(t, [(0, 0), (0.35, -25), (0.55, 10), (1.1, 0)]))
        front = s == "L"
        _set(pose, f"Thigh_{s}", pitch=track(t, [(0, 6), (0.55, 22 if front else -12), (1.1, 6)]))
        _set(pose, f"Shin_{s}", pitch=track(t, [(0, -8), (0.55, -30 if front else -6), (1.1, -8)]))
    return pose


@upright
def hit(t):
    pose = {}
    k = [(0, 0), (0.12, 1), (0.6, 0)]
    f = track(t, k)
    _set(pose, "Pelvis", dy=-0.10 * f)
    _set(pose, "Spine", pitch=8.0 - 30.0 * f, roll=8.0 * f)
    _set(pose, "Head", pitch=-6.0 + 20.0 * f, yaw=25.0 * f)
    _set(pose, "Gaster", pitch=-15.0 * f)
    for s, x in _sides():
        _set(pose, f"UpperArm_{s}", pitch=12.0 + 45.0 * f, roll=-x * 20.0 * f)
        _set(pose, f"Forearm_{s}", pitch=30.0 * f)
        _set(pose, f"Mandible_{s}", yaw=-x * (6.0 + 30.0 * f))
        _set(pose, f"Antenna1_{s}", pitch=-20.0 * f)
        _set(pose, f"ExtraArm_{s}", roll=-x * 35.0 * f, pitch=25.0 * f)
        _set(pose, f"Thigh_{s}", pitch=6.0 - 10.0 * f)
        _set(pose, f"Shin_{s}", pitch=-8.0 - 14.0 * f)
    return pose


@upright
def death(t):
    """Stagger, then collapse face down; the legs curl like a dead insect's."""
    pose = {}
    fall = track(t, [(0, 0), (0.3, 0), (1.05, 1)])
    curl = track(t, [(0.8, 0), (1.8, 1)])
    stagger = track(t, [(0, 0), (0.25, 1), (0.5, 0)])
    _set(pose, "Pelvis", dy=0.35 * fall, dz=-0.70 * fall, pitch=-80.0 * fall, roll=6.0 * stagger)
    _set(pose, "Gaster", pitch=72.0 * fall)
    _set(pose, "Spine", pitch=8.0 - 22.0 * stagger - 6.0 * fall)
    _set(pose, "Head", pitch=-6.0 + 25.0 * stagger - 18.0 * fall, yaw=40.0 * fall, roll=25.0 * fall)
    for s, x in _sides():
        _set(pose, f"UpperArm_{s}", pitch=12.0 + 60.0 * stagger - 20.0 * fall, roll=-x * 70.0 * fall)
        _set(pose, f"Forearm_{s}", pitch=-20.0 * fall)
        _set(pose, f"Claw_{s}", pitch=-40.0 * fall)
        _set(pose, f"Mandible_{s}", yaw=-x * (6.0 + 18.0 * fall))
        _set(pose, f"Antenna1_{s}", pitch=-45.0 * fall)
        _set(pose, f"Antenna2_{s}", pitch=-30.0 * fall)
        _set(pose, f"ExtraArm_{s}", roll=-x * (8.0 + 40.0 * curl), pitch=-50.0 * curl)
        _set(pose, f"ExtraFore_{s}", yaw=x * 40.0 * curl)
        _set(pose, f"Thigh_{s}", pitch=6.0 + 10.0 * stagger + 25.0 * curl, roll=-x * 20.0 * fall)
        _set(pose, f"Shin_{s}", pitch=-8.0 - 40.0 * fall - 50.0 * curl)
        _set(pose, f"Foot_{s}", pitch=-40.0 * curl)
    return pose


def clips(fx):
    walk_mps, run_mps = gait_speeds(fx)
    return [rigkit.Clip("idle", 2.4, idle),
            rigkit.Clip("walkforward", 1.0, lambda t: walk(t, walk_mps)),
            backwards(walk, 1.0),
            rigkit.Clip("runforward", 0.6, lambda t: run(t, run_mps)),
            rigkit.Clip("attack1", 1.1, attack, events={"hit": ATTACK_HIT}),
            rigkit.Clip("hit1", 0.6, hit),
            rigkit.Clip("death1", 1.8, death)]


COLLISION_BOX = ((-0.30, -0.30, 0.0), (0.30, 0.30, 1.95))


def dressed(kind, look, sk, cs, units_per_metre, model_id, tool, box=COLLISION_BOX):
    """One look's model and its text keys, by file."""
    rid = model_id + LOOKS[look]
    dae = rigkit.collada(sk, worn(kind, look), cs, wears(kind, look), units_per_metre, rid, box, tool, shared=True)
    return {f"meshes/datum/{rid}.dae": dae, f"meshes/datum/{rid}.txt": rigkit.text_keys(cs)}


def meshes(units_per_metre, fx):
    files = {}
    for look in range(len(LOOKS)):
        files.update(dressed(KIND, look, skeleton(), clips(fx), units_per_metre, MODEL_ID, "tools/gen_creature.py"))
    return files


_REACH = {}
# What may pass through the ground: feelers, jaws, wings and wing cases.
LIGHT = ("Antenna", "Mandible", "Wing", "Case", "pinky", "clavicle")


def reach(kind, light=LIGHT):
    """The outermost points of each piece of a kind's body, by bone."""
    if (kind, light) not in _REACH:
        ways = [(x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if x or y or z]
        out = {}
        for piece in kept(kind)["pieces"]:
            if any(part in piece["bone"] for part in light):
                continue
            pts = [tuple(v * 1e-5 for v in p[:3]) for p in piece["points"]]
            out.setdefault(piece["bone"], set()).update(max(pts, key=lambda p: p[0] * w[0] + p[1] * w[1] + p[2] * w[2]) for w in ways)
        _REACH[(kind, light)] = {b: sorted(p) for b, p in out.items()}
    return _REACH[(kind, light)]


# A leap is long and low (specs/bestiary.md, Q52): the feet rise no higher than
# this, about a third of the height of a Carbolife fence's strip.
LEAP_RISE_M = 0.3


def leap_height(f):
    """How high over the ground the feet are, a share f of the way through a leap."""
    return LEAP_RISE_M * 4.0 * f * (1.0 - f)


def lowest(kind, sk, pose, light=LIGHT):
    """How high over the ground the pose's lowest point is."""
    skin = sk.skin_matrices(pose)
    return min(rigkit.apply(skin[b], p)[2] for b, pts in reach(kind, light).items() for p in pts)


def leap_problems(kind, sk, clip, root, light=LIGHT):
    """A leap's feet leave the ground and rise no higher than LEAP_RISE_M, nor
    does the body rise more than that over where it stands."""
    poses = [clip.pose(clip.duration * k / 40) for k in range(41)]
    feet, body = [lowest(kind, sk, p, light) for p in poses], max(p.get(root, (0.0,) * 6)[2] for p in poses)
    out = []
    if not (-0.06 < min(feet) and 0.8 * LEAP_RISE_M < max(feet) < LEAP_RISE_M + 0.01):
        out.append(f"the leap's feet go from {min(feet):.2f} to {max(feet):.2f} m over the ground")
    if body > LEAP_RISE_M + 0.01:
        out.append(f"the leap lifts the body {body:.2f} m")
    return out


def grounded(kind, sk, pose, root, light=LIGHT):
    """The pose with `root` raised or lowered until its lowest point stands on
    the ground."""
    low = lowest(kind, sk, pose, light)
    dx, dy, dz, pitch, roll, yaw = pose.get(root, (0.0,) * 6)
    pose[root] = (dx, dy, dz - low, pitch, roll, yaw)
    return pose


# The template's creature walk settings (fMinWalkSpeedCreature, fMaxWalkSpeedCreature),
# which the addon leaves alone: walk = min + Speed / 100 * (max - min) units/s.
CREATURE_WALK_UNITS = (5.0, 300.0)


def records(fx, units_per_metre, esm3, species="mutant-ant", model_id=MODEL_ID, scales=SCALES):
    """The CREA records, one for each look. Base stats are the default difficulty's; the
    encounter scripts (M0b) change health, damage and speed per level at runtime. The
    creature is not hostile and has no engine name: player-facing names come from l10n."""
    e = fx["encounter"]
    level = kind(species)[e["defaultDifficulty"]]
    lo, hi = CREATURE_WALK_UNITS
    speed = int((gait_speeds(fx, species)[0] * units_per_metre - lo) / (hi - lo) * 100.0 + 0.5)
    attrs = (60, 10, 30, 50, speed, 60, 10, 30)
    dmg = int(level["hitDamage"])
    return [esm3.crea(model_id + end, f"datum/{model_id}{end}.dae", attributes=attrs, health=int(level["creatureHealth"]),
                      fatigue=200, combat=50, attack=(dmg, dmg), scale=scale) for end, scale in zip(LOOKS, scales)]


def preview_sheet(png, path_rows=None):
    """Development aid: the bind pose and key frames of every clip, three views."""
    sk, ps = skeleton(), parts()
    frames = [({}, 30.0), (idle(1.55), 30.0), (walk(0.25), 90.0), (run(0.15), 90.0), (attack(0.35), 60.0),
              (attack(ATTACK_HIT), 60.0), (hit(0.12), 30.0), (death(1.8), 60.0)]
    tiles = [rigkit.preview(sk, ps, pose, PREVIEW_COLOURS, view_yaw=yaw) for pose, yaw in frames]
    rows = [b"".join(tile[r] for tile in tiles) for r in range(len(tiles[0]))]
    return png(len(rows[0]) // 3, len(rows), rows)


REQUIRED_GROUPS = ("idle", "walkforward", "walkback", "runforward", "attack1", "hit1", "death1")


def bones_there(kind, sk):
    """Every piece of a sculpted body hangs on a bone the skeleton has."""
    return [f"no bone {b} for the body" for b in sorted({p["bone"] for p in kept(kind)["pieces"]} - set(sk.head))]


def verify(fx):
    return contract(skeleton(), clips(fx), gait_speeds(fx))


def contract(sk, cs, speeds, hunts=True):
    """The animation contract: the engine's root bone, every group the encounter
    needs, an attack hit inside its group, and root motion at the kind's speeds."""
    problems = []
    if sk.bones[0][0] != "Bip01":
        problems.append("root bone is not Bip01")
    cs = {c.name: c for c in cs}
    # Who harms nobody never has to leave the Surveyor room.
    problems += [f"missing group {g}" for g in REQUIRED_GROUPS if g not in cs and (hunts or g != "walkback")]
    hit_t = cs["attack1"].events.get("hit") if "attack1" in cs else None
    if hit_t is None or not 0.0 < hit_t < cs["attack1"].duration:
        problems.append("attack1 has no hit key inside it")
    for name, mps in zip(("walkforward", "runforward", "walkback"), tuple(speeds) + (-BACK_MPS,)):
        c = cs.get(name)
        if c:
            moved = c.pose(c.duration)["Bip01"][1] - c.pose(0.0)["Bip01"][1]
            if abs(moved / c.duration - mps) > 1e-9:
                problems.append(f"{name} root motion {moved / c.duration} m/s, expected {mps}")
    return problems


if __name__ == "__main__":
    # Development aid: python3 tools/gen_creature.py SHEET.png writes the model sheet
    # (bind pose, idle, walk, run, attack wind-up and strike, hit, death).
    import sys
    import gen_valley
    with open(sys.argv[1], "wb") as f:
        f.write(preview_sheet(gen_valley.png))
