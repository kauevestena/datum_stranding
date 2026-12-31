"""Generated ladybug, bee, fly, termite and cockroach (C7.3 and C7.4, asset
A09): risen insects on the ant's bones (specs/bestiary.md).

Each has the ant's bones under the same names (gen_creature.py), at its own
proportions, so it takes the ant's idle, gait, attack, hit and death, changed
to its own character:

- The ladybug waddles, throws its wing cases open when it strikes, and dies
  on its back.
- The bee's blow is its sting: the abdomen swings forward under it. Its wings
  stir on the engine's arm bones, as the wasp's do (gen_winged.py).
- The fly washes its hands and never strikes. attack1 is there because every
  creature has one.
- The termite goes on its feet and its two long hands, and knocks its head on
  the ground (the `knock` group).
- The cockroach drags a leg, and its whole weight goes over with each step.

The last two walk with their feet and hands planted where they fall (plant).

tools/gen_bugs.py sculpts their bodies. Called by tools/gen_valley.py.
"""
import math

import meshkit as mk
import rigkit
import gen_creature as G

S, C, track, pulse, _set = G.S, G.C, G.track, G.pulse, G._set
_sides = G._sides


def limbs(thigh, shin, foot, arm, fore, claw, extra, extra2):
    """The four pairs of limbs, given on the right side."""
    out = []
    for s, x in _sides():
        def at(p, x=x):
            return (p[0] * x, p[1], p[2])
        out += [(f"Thigh_{s}", "Pelvis", at(thigh)), (f"Shin_{s}", f"Thigh_{s}", at(shin)), (f"Foot_{s}", f"Shin_{s}", at(foot)),
                (f"UpperArm_{s}", "Spine", at(arm)), (f"Forearm_{s}", f"UpperArm_{s}", at(fore)), (f"Claw_{s}", f"Forearm_{s}", at(claw)),
                (f"ExtraArm_{s}", "Spine", at(extra)), (f"ExtraFore_{s}", f"ExtraArm_{s}", at(extra2))]
    return out


def pairs(bones):
    """Bones given on the right side: (name with {s} or {side}, parent, head)."""
    return [(n.format(s=s, side=s.lower()), p.format(s=s, side=s.lower()), (h[0] * x, h[1], h[2])) for n, p, h in bones for s, x in _sides()]


SKELETONS = {
    "ladybug": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, 0.0, 0.88)), ("Spine", "Pelvis", (0, 0.02, 0.95)),
                ("Neck", "Spine", (0, 0.20, 1.53)), ("Head", "Neck", (0, 0.32, 1.58))]
    + limbs((0.16, -0.02, 0.86), (0.24, 0.16, 0.50), (0.22, -0.03, 0.11), (0.27, 0.12, 1.36), (0.41, 0.20, 1.04), (0.33, 0.455, 0.98), (0.20, 0.14, 1.10), (0.30, 0.27, 0.92))
    + pairs([("Mandible_{s}", "Head", (0.055, 0.46, 1.52)), ("Antenna1_{s}", "Head", (0.068, 0.44, 1.675)), ("Antenna2_{s}", "Antenna1_{s}", (0.16, 0.555, 1.762)),
             ("Case_{s}", "Spine", (0.04, -0.10, 1.72))]) + [("Wing_R", "Spine", (0.08, -0.32, 1.52))],
    "bee": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, 0.0, 1.06)), ("Gaster", "Pelvis", (0, -0.04, 1.11)), ("Spine", "Pelvis", (0, 0.0, 1.16)),
            ("Neck", "Spine", (0, 0.14, 1.60)), ("Head", "Neck", (0, 0.20, 1.67))]
    + limbs((0.13, 0.0, 1.02), (0.21, 0.18, 0.60), (0.17, -0.05, 0.12), (0.23, 0.12, 1.52), (0.42, 0.20, 1.24), (0.30, 0.475, 1.34), (0.18, 0.15, 1.30), (0.31, 0.30, 1.10))
    + pairs([("Mandible_{s}", "Head", (0.05, 0.30, 1.59)), ("Antenna1_{s}", "Head", (0.045, 0.32, 1.76)), ("Antenna2_{s}", "Antenna1_{s}", (0.105, 0.445, 1.89)),
             ("bip01_{side}_clavicle", "Spine", (0.09, -0.15, 1.56)), ("bip01_{side}_upperarm", "bip01_{side}_clavicle", (0.09, -0.15, 1.57)),
             ("bip01_{side}_hand", "bip01_{side}_clavicle", (0.08, -0.20, 1.43))]),
    "fly": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, -0.02, 0.98)), ("Gaster", "Pelvis", (0, -0.02, 1.10)), ("Spine", "Pelvis", (0, 0.0, 1.14)),
            ("Neck", "Spine", (0, 0.18, 1.48)), ("Head", "Neck", (0, 0.24, 1.57))]
    + limbs((0.13, -0.02, 0.94), (0.26, 0.18, 0.56), (0.21, -0.04, 0.11), (0.24, 0.18, 1.36), (0.38, 0.36, 1.12), (0.07, 0.58, 1.22), (0.20, 0.18, 1.18), (0.34, 0.32, 0.94))
    + pairs([("Antenna1_{s}", "Head", (0.03, 0.35, 1.62)), ("bip01_{side}_clavicle", "Spine", (0.13, -0.12, 1.47)),
             ("bip01_{side}_upperarm", "bip01_{side}_clavicle", (0.13, -0.12, 1.47))]),
    "termite": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, -0.06, 0.80)), ("Gaster", "Pelvis", (0, 0.04, 0.92)), ("Spine", "Pelvis", (0, 0.06, 0.92)),
                ("Neck", "Spine", (0, 0.36, 1.22)), ("Head", "Neck", (0, 0.46, 1.27))]
    + limbs((0.14, -0.10, 0.74), (0.30, 0.20, 0.58), (0.27, -0.02, 0.11), (0.19, 0.30, 1.14), (0.37, 0.44, 0.76), (0.34, 0.66, 0.10), (0.15, 0.23, 0.99), (0.27, 0.36, 0.80))
    + pairs([("Mandible_{s}", "Head", (0.105, 0.83, 1.19)), ("Antenna1_{s}", "Head", (0.135, 0.80, 1.28)), ("Antenna2_{s}", "Antenna1_{s}", (0.42, 1.10, 1.18))]),
    "cockroach": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, -0.08, 1.02)), ("Spine", "Pelvis", (0, 0.02, 1.10)),
                  ("Neck", "Spine", (0, 0.42, 1.86)), ("Head", "Neck", (0, 0.58, 1.84))]
    + limbs((0.28, -0.10, 1.02), (0.48, 0.20, 0.66), (0.44, -0.14, 0.16), (0.46, 0.22, 1.72), (0.80, 0.36, 1.32), (0.70, 0.66, 0.86), (0.36, 0.30, 1.40), (0.54, 0.52, 1.12))
    + pairs([("Mandible_{s}", "Head", (0.095, 0.72, 1.60)), ("Antenna1_{s}", "Head", (0.09, 0.80, 1.90)), ("Antenna2_{s}", "Antenna1_{s}", (0.66, 1.00, 2.36))]),
}


# ---------------------------------------------------------------- the ladybug

def cases(pose, lift, shiver=0.0, t=0.0):
    """Its wing cases thrown open by `lift` (0 to 1), and the torn wing with them."""
    for s, x in _sides():
        v = shiver * S(9.0 * t + (0.0 if s == "L" else 0.4))
        _set(pose, f"Case_{s}", pitch=-24.0 * lift + v, roll=26.0 * x * lift, yaw=22.0 * x * lift)
    _set(pose, "Wing_R", pitch=-12.0 * lift, yaw=14.0 * lift + 4.0 * S(0.4 * t))
    return pose


def ladybug_idle(t):
    return cases(G.idle(t), 0.04 + 0.04 * S(t / 2.4), 2.0 * pulse(t, 1.55, 0.2), t)


def ladybug_gait(t, period, mps, k):
    """A waddle: its weight goes over from leg to leg."""
    pose = G.gait(t, period, mps, stride=20.0 + 9.0 * k, knee=36.0 + 16.0 * k, lean=5.0 + 9.0 * k, arm_lift=10.0 + 16.0 * k, arm_swing=16.0, bob=0.03, jaw=5.0 + 8.0 * k)
    p = t / period
    _set(pose, "Pelvis", dx=0.03 * S(p), dz=-0.015 + 0.03 * C(2 * p), roll=7.0 * S(p), yaw=6.0 * S(p))
    return cases(pose, 0.06 + 0.12 * k + 0.05 * S(2 * p), 1.5, t)


def ladybug_attack(t):
    return cases(G.attack(t), track(t, [(0, 0), (0.30, 1), (0.55, 0.75), (1.1, 0.05)]), 3.0, t)


def ladybug_hit(t):
    return cases(G.hit(t), 0.45 * track(t, [(0, 0), (0.12, 1), (0.6, 0)]), 4.0, t)


@G.upright
def ladybug_death(t):
    """Over backwards onto its dome, where a ladybug ends, the legs closing."""
    pose = {}
    stagger = track(t, [(0, 0), (0.25, 1), (0.5, 0.6), (0.9, 0)])
    fall = track(t, [(0.25, 0), (1.0, 1)])
    rock = track(t, [(1.0, 0), (1.15, 1), (1.4, -0.6), (1.65, 0)])
    curl = track(t, [(0.9, 0), (1.8, 1)])
    _set(pose, "Pelvis", dy=-0.42 * fall, dz=-0.24 * fall, pitch=92.0 * fall + 5.0 * rock, roll=6.0 * rock)
    _set(pose, "Spine", pitch=6.0 - 12.0 * stagger - 6.0 * fall)
    _set(pose, "Head", pitch=16.0 * stagger + 22.0 * fall, yaw=24.0 * fall)
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.3
        kick = 9.0 * S(4.0 * t + ph) * track(t, [(0.9, 0), (1.1, 1), (1.7, 0)])
        _set(pose, f"UpperArm_{s}", pitch=20.0 + 50.0 * stagger + 30.0 * curl + kick, roll=-x * (40.0 * stagger - 14.0 * curl))
        _set(pose, f"Forearm_{s}", pitch=40.0 * curl)
        _set(pose, f"Claw_{s}", pitch=30.0 * curl)
        _set(pose, f"Mandible_{s}", yaw=-x * 14.0 * fall)
        _set(pose, f"Antenna1_{s}", pitch=-40.0 * fall)
        _set(pose, f"ExtraArm_{s}", pitch=30.0 * curl - kick, roll=x * 10.0 * curl)
        _set(pose, f"ExtraFore_{s}", yaw=x * 36.0 * curl)
        _set(pose, f"Thigh_{s}", pitch=6.0 + 58.0 * curl + kick, roll=x * 8.0 * curl)
        _set(pose, f"Shin_{s}", pitch=-10.0 - 74.0 * curl)
        _set(pose, f"Foot_{s}", pitch=-36.0 * curl)
    cases(pose, 0.35 * stagger + 0.10 * fall, 2.0 * stagger, t)
    _set(pose, "Wing_R", pitch=30.0 * fall, yaw=70.0 * fall)
    return pose


# ---------------------------------------------------------------- the bee

HUM_HZ = 7.5     # its wings in the animation, four keys a beat


def wings(pose, lift, spread=0.0, buzz=0.0, t=0.0):
    v, w = S(HUM_HZ * t + 0.125) * buzz, S(HUM_HZ * t + 0.625) * buzz
    for s, x in _sides():
        b = f"bip01_{s.lower()}_"
        _set(pose, b + "clavicle")
        _set(pose, b + "upperarm", roll=-x * (lift + v), yaw=-x * spread)
        _set(pose, b + "hand", roll=-x * (0.6 * lift + w), yaw=-x * 0.6 * spread)
    return pose


def bee_idle(t):
    return wings(G.idle(t), 4.0 * S(t / 2.4), buzz=5.0 + 9.0 * pulse(t, 1.0, 0.4), t=t)


def bee_walk(t, mps):
    return wings(G.walk(t, mps), 3.0, buzz=6.0, t=t)


def bee_run(t, mps):
    return wings(G.run(t, mps), 16.0, spread=8.0, buzz=14.0, t=t)


@G.upright
def bee_attack(t):
    """The sting: it rears, and the abdomen swings forward between its legs."""
    pose = {}
    draw = [(0, 0), (0.35, 1), (0.55, 0), (1.1, 0)]
    stab = [(0, 0), (0.35, 0), (0.55, 1), (0.75, 0.9), (1.1, 0)]
    a, b = track(t, draw), track(t, stab)
    _set(pose, "Pelvis", dy=-0.08 * a + 0.20 * b, dz=0.03 * b, pitch=10.0 * b)
    _set(pose, "Spine", pitch=8.0 * (1 - b) - 8.0 * a + 16.0 * b)
    _set(pose, "Head", pitch=-6.0 + 8.0 * a - 22.0 * b)
    _set(pose, "Gaster", pitch=-14.0 * a + 62.0 * b)
    for s, x in _sides():
        front = s == "L"
        _set(pose, f"UpperArm_{s}", pitch=12.0 + 70.0 * a + 34.0 * b, roll=-x * (4.0 + 26.0 * a + 18.0 * b))
        _set(pose, f"Forearm_{s}", pitch=26.0 * a + 8.0 * b)
        _set(pose, f"Claw_{s}", pitch=20.0 * a - 24.0 * b)
        _set(pose, f"Mandible_{s}", yaw=-x * (6.0 + 20.0 * a))
        _set(pose, f"Antenna1_{s}", pitch=-20.0 * a + 8.0 * b)
        _set(pose, f"ExtraArm_{s}", pitch=30.0 * a, roll=-x * (8.0 + 20.0 * a))
        _set(pose, f"ExtraFore_{s}", yaw=x * 24.0 * a)
        _set(pose, f"Thigh_{s}", pitch=6.0 + (14.0 if front else -10.0) * b, roll=-x * 10.0 * b)
        _set(pose, f"Shin_{s}", pitch=-8.0 - (16.0 if front else 0.0) * b)
    return wings(pose, 10.0 + 30.0 * a + 16.0 * b, spread=14.0 * (a + b), buzz=20.0 * max(a, b), t=t)


def bee_hit(t):
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    return wings(G.hit(t), 24.0 * f, buzz=5.0 + 12.0 * f, t=t)


def bee_death(t):
    f = track(t, [(0.2, 0), (1.1, 1)])
    pose = G.death(t)
    _set(pose, "Gaster", pitch=40.0 * f)
    return wings(pose, 26.0 * f, spread=20.0 * f, buzz=16.0 * track(t, [(0, 0.3), (0.2, 1), (1.3, 0)]), t=t)


# ---------------------------------------------------------------- the fly

def washing(pose, t, much=1.0):
    """The forelegs rubbed over one another, the head bent to them."""
    p = 2.5 * t
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.5
        _set(pose, f"UpperArm_{s}", pitch=4.0 + 7.0 * much * S(p + ph), roll=-x * 2.0)
        _set(pose, f"Forearm_{s}", pitch=8.0 * much * S(p + ph + 0.2), yaw=x * 3.0 * much * C(p + ph))
        _set(pose, f"Claw_{s}", pitch=14.0 * much * S(p + ph + 0.35))
    _set(pose, "Head", pitch=-6.0 + 3.0 * S(0.5 * p), yaw=5.0 * S(0.25 * p))
    return pose


def fly_idle(t):
    flick = pulse(t, 1.9, 0.16)
    return wings(washing(G.idle(t), t), 8.0 * flick, buzz=10.0 * flick, t=t)


def fly_walk(t, mps, period=1.2):
    """A heavy shuffle, the belly swinging behind the step, the hands at their work."""
    pose = G.gait(t, period, mps, stride=16.0, knee=30.0, lean=6.0, arm_lift=8.0, arm_swing=0.0, bob=0.02, jaw=0.0)
    p = t / period
    _set(pose, "Gaster", pitch=5.0 * S(2 * p + 0.3), yaw=-9.0 * S(p + 0.1), roll=4.0 * S(p + 0.15))
    return wings(washing(pose, t, 0.6), 3.0 * S(2 * p), buzz=2.0, t=t)


def fly_attack(t):
    return wings(G.attack(t), 14.0 * track(t, [(0, 0), (0.35, 1), (1.1, 0)]), buzz=10.0, t=t)


def fly_hit(t):
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    return wings(G.hit(t), 26.0 * f, buzz=14.0 * f, t=t)


def fly_death(t):
    f = track(t, [(0.2, 0), (1.1, 1)])
    pose = G.death(t)
    _set(pose, "Gaster", pitch=44.0 * f)
    return wings(pose, 30.0 * f, spread=16.0 * f, buzz=18.0 * track(t, [(0, 0), (0.2, 1), (1.4, 0)]), t=t)


# ---------------------------------------------------------------- limbs planted on the ground

LEG, ARM = ("Thigh", "Shin", "Foot"), ("UpperArm", "Forearm", "Claw")


def plant(kind, pose, limb, side, y, z, flat=1.0):
    """The limb's pitches that put its foot or its hand at (y, z), in metres
    from the ground under the creature, however the body above it stands: a knee
    bends forward, an elbow back. flat: how level the foot or the hand is held."""
    return planted(skeleton(kind), pose, [f"{n}_{side}" for n in limb], y, z, flat, 1 if limb is LEG else -1)


def planted(sk, pose, names, y, z, flat=1.0, knee=1, roll=0.0):
    """plant() for any rig: `names` its limb's three bones from the body out,
    knee 1 or -1 the way its middle bends, roll the limb's own to the side."""
    a, b, c = (sk.head[n] for n in names)
    pose.pop(names[0], None)
    m = sk.skin_matrices(pose)[sk.parent[names[0]]]
    at = rigkit.apply(m, a)
    body = math.degrees(math.atan2(m[9], m[5]))                       # how far what it hangs on is tipped already
    ab, bc = (math.hypot(q[1] - p[1], q[2] - p[2]) for p, q in ((a, b), (b, c)))
    way = [math.degrees(math.atan2(q[1] - p[1], p[2] - q[2])) for p, q in ((a, b), (b, c))]       # from straight down, forwards
    dy, dz = y + pose.get("Bip01", (0.0,) * 6)[1] - at[1], at[2] - z
    d = min(max(math.hypot(dy, dz), abs(ab - bc) * 1.02), (ab + bc) * 0.998)
    turn = math.degrees(math.acos((ab * ab + d * d - bc * bc) / (2 * ab * d))) * knee
    bent = 180.0 - math.degrees(math.acos((ab * ab + bc * bc - d * d) / (2 * ab * bc)))
    upper = math.degrees(math.atan2(dy, dz)) + turn
    lower = upper - bent * knee
    old = pose.get(names[1], (0.0,) * 6)
    _set(pose, names[0], pitch=upper - way[0] - body, roll=roll)
    _set(pose, names[1], pitch=(lower - way[1]) - (upper - way[0]), roll=old[4], yaw=old[5])
    _set(pose, names[2], pitch=-(lower - way[1]) * flat)
    return pose


def step(p, travel, duty, lift):
    """A foot's way through one stride (phase p): on the ground from front to
    back for `duty` of it, then forward through the air."""
    p = p % 1.0
    if p < duty:
        return travel * (0.5 - p / duty), 0.0
    q = (p - duty) / (1.0 - duty)
    e = q * q * (3.0 - 2.0 * q)
    return travel * (e - 0.5), lift * mk.dsin(mk.PI * q)


# ---------------------------------------------------------------- the termite

HOLD, SOLE = 0.10, 0.11            # how high its wrist and its ankle are, standing


def feelers(pose, t, much=1.0, down=0.0):
    """Its antennae go over the ground before it, by turns."""
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.45
        _set(pose, f"Antenna1_{s}", pitch=-14.0 * down + 12.0 * much * S(0.9 * t + ph), yaw=-x * (4.0 + 12.0 * much * S(0.6 * t + ph)))
        _set(pose, f"Antenna2_{s}", pitch=-10.0 * down + 16.0 * much * S(1.5 * t + ph + 0.2))
        _set(pose, f"ExtraArm_{s}", pitch=8.0 * S(0.8 * t + ph), roll=-x * 4.0)
        _set(pose, f"ExtraFore_{s}", yaw=x * 14.0 * S(1.1 * t + ph))
    return pose


def termite_stance(pose, hands, feet):
    for (s, _), (hy, hz), (fy, fz) in zip(_sides(), hands, feet):
        plant("termite", pose, LEG, s, -0.02 + fy, SOLE + fz)
        plant("termite", pose, ARM, s, hy, HOLD + hz)
    return pose


def termite_idle(t):
    """Head low, turning from side to side; it lifts one hand and lays it down."""
    p = t / 2.4
    pose, look = {}, S(p)
    pat = pulse(t, 1.5, 0.32)
    _set(pose, "Pelvis", dz=-0.02 + 0.008 * S(2 * p), dx=0.012 * S(p))
    _set(pose, "Gaster", pitch=-2.0 + 2.5 * S(p + 0.25))
    _set(pose, "Spine", pitch=-6.0 + 1.5 * S(2 * p))
    _set(pose, "Head", pitch=-10.0 + 3.0 * S(2 * p + 0.3), yaw=15.0 * look, roll=6.0 * look)
    for s, x in _sides():
        _set(pose, f"Mandible_{s}", yaw=-x * (4.0 + 4.0 * max(0.0, S(2 * p + 0.2))))
    termite_stance(pose, ((0.66, 0.0), (0.62 + 0.10 * pat, 0.16 * pat)), ((0.0, 0.0), (0.05, 0.0)))
    return feelers(pose, 2.0 * p, down=0.6)


def termite_gait(t, period, mps, k):
    """On hands and feet, crosswise: by hand at a walk, in bounds at a run."""
    p = t / period
    duty = 0.60 - 0.14 * k
    travel = mps * period * duty
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, "Pelvis", dz=-0.05 - 0.02 * k + (0.012 + 0.030 * k) * C(2 * p), pitch=(1.0 + 3.0 * k) * S(2 * p))
    _set(pose, "Gaster", pitch=5.0 * k + (3.0 + 4.0 * k) * S(2 * p + 0.2), yaw=-6.0 * S(p))
    _set(pose, "Spine", pitch=-7.0 - 7.0 * k + (1.5 + 3.0 * k) * S(2 * p + 0.4))
    _set(pose, "Head", pitch=-4.0 + 12.0 * k + 3.0 * S(2 * p), yaw=(9.0 - 6.0 * k) * S(p))
    for s, x in _sides():
        _set(pose, f"Mandible_{s}", yaw=-x * (4.0 + 14.0 * k + 3.0 * S(2 * p)))
    hands = [step(p + ph, travel, duty, 0.14 + 0.06 * k) for ph in (0.0, 0.5)]
    feet = [step(p + ph, travel, duty, 0.12 + 0.05 * k) for ph in (0.5, 0.0)]
    termite_stance(pose, [(0.56 + 0.10 * k + y, z) for y, z in hands], [(-0.02 + y, z) for y, z in feet])
    return feelers(pose, 2.0 * p, 0.8, down=0.5 - 0.5 * k)


def termite_attack(t):
    """It rears off its hands, jaws wide, and comes down with all of it."""
    pose = {}
    a = track(t, [(0, 0), (0.35, 1), (0.55, 0), (1.1, 0)])
    b = track(t, [(0, 0), (0.35, 0), (0.55, 1), (0.75, 0.9), (1.1, 0)])
    _set(pose, "Pelvis", dy=-0.10 * a + 0.16 * b, dz=-0.02 - 0.05 * b, pitch=14.0 * a)
    _set(pose, "Gaster", pitch=-12.0 * a + 6.0 * b)
    _set(pose, "Spine", pitch=-6.0 + 34.0 * a - 12.0 * b)
    _set(pose, "Head", pitch=-10.0 - 6.0 * a + 16.0 * b)
    for s, x in _sides():
        front = 0.10 if s == "L" else -0.06
        plant("termite", pose, LEG, s, -0.02 + front * b, SOLE)
        _set(pose, f"UpperArm_{s}", pitch=16.0 * a + 26.0 * b, roll=-x * (20.0 * a + 4.0 * b))
        _set(pose, f"Forearm_{s}", pitch=34.0 * a + 14.0 * b)
        _set(pose, f"Claw_{s}", pitch=26.0 * a - 30.0 * b)
        _set(pose, f"Mandible_{s}", yaw=-x * (4.0 + 34.0 * a - 8.0 * b))
        _set(pose, f"Antenna1_{s}", pitch=30.0 * a)
        _set(pose, f"ExtraArm_{s}", pitch=34.0 * a, roll=-x * 24.0 * a)
    rest = 1.0 - max(a, b)
    if rest > 0.0:                                     # off its hands and back on them
        down = {k: v for k, v in pose.items() if not k.startswith(ARM)}
        for s, _ in _sides():
            plant("termite", down, ARM, s, 0.66, HOLD)
            for n in ARM:
                u, v = pose[f"{n}_{s}"], down[f"{n}_{s}"]
                pose[f"{n}_{s}"] = tuple(p * (1 - rest) + q * rest for p, q in zip(u, v))
    return pose


KNOCK_SECONDS = 0.9
KNOCKS = (0.24, 0.52)             # when its head meets the ground: the sound's two knocks


def termite_knock(t):
    """Its head struck on the ground, twice."""
    down = max(track(t, [(k - 0.16, 0), (k - 0.02, 1), (k + 0.02, 1), (k + 0.14, 0)]) for k in KNOCKS)
    low = track(t, [(0, 0), (0.16, 1), (0.66, 1), (KNOCK_SECONDS, 0)])
    pose = {}
    _set(pose, "Pelvis", dz=-0.02 - 0.06 * low, dy=0.02 * low, pitch=-4.0 * low)
    _set(pose, "Gaster", pitch=6.0 * low - 4.0 * down)
    _set(pose, "Spine", pitch=-6.0 - 20.0 * low - 19.0 * down)
    _set(pose, "Head", pitch=-10.0 + 4.0 * low - 31.0 * down)
    for s, x in _sides():
        _set(pose, f"Mandible_{s}", yaw=-x * 4.0)
    termite_stance(pose, ((0.74, 0.0),) * 2, ((0.0, 0.0), (0.05, 0.0)))
    for s, x in _sides():
        _set(pose, f"Antenna1_{s}", pitch=40.0 * low, yaw=-x * 30.0 * low)
        _set(pose, f"Antenna2_{s}", pitch=30.0 * low)
        _set(pose, f"ExtraArm_{s}", pitch=30.0 * low)
        _set(pose, f"ExtraFore_{s}", yaw=x * 20.0 * low)
    return pose


def termite_hit(t):
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    pose = {}
    _set(pose, "Pelvis", dy=-0.08 * f, dz=-0.02 - 0.05 * f, roll=5.0 * f)
    _set(pose, "Gaster", pitch=-8.0 * f)
    _set(pose, "Spine", pitch=-6.0 + 14.0 * f, roll=8.0 * f)
    _set(pose, "Head", pitch=-10.0 + 8.0 * f, yaw=30.0 * f, roll=14.0 * f)
    for s, x in _sides():
        _set(pose, f"Mandible_{s}", yaw=-x * (4.0 + 22.0 * f))
        _set(pose, f"Antenna1_{s}", pitch=34.0 * f)
        _set(pose, f"ExtraArm_{s}", pitch=26.0 * f, roll=-x * 26.0 * f)
    return termite_stance(pose, ((0.66, 0.0), (0.62 - 0.06 * f, 0.20 * f)), ((0.0, 0.0), (0.05, 0.0)))


def termite_death(t):
    """Its arms give way and it goes down on its side, hands and feet drawn in."""
    pose = {}
    give = track(t, [(0, 0), (0.45, 1)])
    fall = track(t, [(0.35, 0), (1.0, 1)])
    curl = track(t, [(0.8, 0), (1.8, 1)])
    _set(pose, "Pelvis", dy=-0.04 * give, dz=-0.02 - 0.16 * give - 0.20 * fall, dx=0.26 * fall, pitch=-6.0 * give, roll=74.0 * fall)
    _set(pose, "Gaster", pitch=8.0 * give + 20.0 * fall)
    _set(pose, "Spine", pitch=-6.0 - 22.0 * give + 8.0 * fall)
    _set(pose, "Head", pitch=-10.0 + 20.0 * give - 24.0 * fall, yaw=-12.0 * fall, roll=8.0 * fall)
    for s, x in _sides():
        kick = 8.0 * S(4.0 * t + (0.0 if s == "L" else 0.3)) * track(t, [(0.8, 0), (1.0, 1), (1.6, 0)])
        _set(pose, f"UpperArm_{s}", pitch=30.0 * give + 24.0 * curl + kick, roll=-x * 8.0 * give)
        _set(pose, f"Forearm_{s}", pitch=40.0 * give + 60.0 * curl)
        _set(pose, f"Claw_{s}", pitch=-30.0 * give - 40.0 * curl)
        _set(pose, f"Thigh_{s}", pitch=10.0 * give + 26.0 * curl - kick)
        _set(pose, f"Shin_{s}", pitch=-20.0 * give - 60.0 * curl)
        _set(pose, f"Foot_{s}", pitch=-30.0 * curl)
        _set(pose, f"Mandible_{s}", yaw=-x * (4.0 + 18.0 * fall))
        _set(pose, f"Antenna1_{s}", pitch=-30.0 * fall)
        _set(pose, f"Antenna2_{s}", pitch=-20.0 * fall)
        _set(pose, f"ExtraArm_{s}", pitch=40.0 * curl)
        _set(pose, f"ExtraFore_{s}", yaw=x * 40.0 * curl)
    return pose


# ---------------------------------------------------------------- the cockroach

ANKLE = 0.16


def roach(pose, t, much=1.0, arms=0.0):
    """What moves on it whatever it does: the long feelers sweep, the small arms pick at the air."""
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.4
        _set(pose, f"Antenna1_{s}", pitch=6.0 * much * S(0.5 * t + ph), yaw=-x * 10.0 * much * S(0.35 * t + ph))
        _set(pose, f"Antenna2_{s}", pitch=8.0 * much * S(0.8 * t + ph + 0.3), yaw=x * 8.0 * much * S(0.5 * t + ph))
        _set(pose, f"Mandible_{s}", yaw=-x * (5.0 + 7.0 * max(0.0, S(0.9 * t + ph))))
        _set(pose, f"ExtraArm_{s}", pitch=5.0 * S(0.7 * t + ph) + 14.0 * arms, roll=-x * 4.0)
        _set(pose, f"ExtraFore_{s}", yaw=x * 16.0 * S(0.9 * t + ph))
    return pose


def cockroach_idle(t):
    p = t / 2.4
    pose, breath = {}, S(p)
    _set(pose, "Pelvis", dz=-0.05 + 0.014 * breath, dx=0.02 * S(p + 0.2), roll=1.5 * S(p + 0.2))
    _set(pose, "Spine", pitch=-7.0 + 1.6 * breath, yaw=2.5 * S(p + 0.1))
    _set(pose, "Head", pitch=-3.0 - 2.0 * breath, yaw=9.0 * S(p + 0.3))
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.3
        _set(pose, f"UpperArm_{s}", pitch=6.0 + 2.0 * S(p + ph), roll=x * (4.0 - 1.5 * breath))
        _set(pose, f"Forearm_{s}", pitch=-4.0 + 3.0 * S(p + ph + 0.2))
        _set(pose, f"Claw_{s}", pitch=8.0 * S(2 * p + ph))
    for s, y in (("L", -0.10), ("R", -0.22)):
        plant("cockroach", pose, LEG, s, y, ANKLE)
    return roach(pose, 2.0 * p)


def cockroach_gait(t, period, mps, k):
    """One leg steps; the other never leaves the ground and is dragged up to it."""
    p = t / period
    duty = 0.58
    travel = mps * period * duty
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, "Pelvis", dz=-0.10 - 0.02 * k + 0.030 * C(2 * p + 0.1), dx=-0.07 * S(p + 0.06), roll=-(6.0 + 2.0 * k) * S(p + 0.06), yaw=(5.0 + 2.0 * k) * C(p))
    _set(pose, "Spine", pitch=-9.0 - 6.0 * k + 3.0 * C(2 * p + 0.1), roll=(3.0 + k) * S(p + 0.06), yaw=-(5.0 + 2.0 * k) * C(p))
    _set(pose, "Head", pitch=2.0 + 5.0 * k + 2.0 * S(2 * p), yaw=3.0 * S(p))
    for s, x in _sides():
        sw = C(p + (0.5 if s == "L" else 0.0))
        _set(pose, f"UpperArm_{s}", pitch=12.0 + 20.0 * k + (9.0 + 4.0 * k) * sw, roll=x * 3.0)
        _set(pose, f"Forearm_{s}", pitch=2.0 + 12.0 * k + 5.0 * sw)
        _set(pose, f"Claw_{s}", pitch=6.0 * S(2 * p))
    y, z = step(p, travel, duty, 0.17)
    plant("cockroach", pose, LEG, "L", -0.10 + y, ANKLE + z)
    y, z = step(p + 0.5, travel, duty, 0.0)
    drag = 1.0 if (p + 0.5) % 1.0 >= duty else 0.0
    q = ((p + 0.5) % 1.0 - duty) / (1.0 - duty) if drag else 0.0
    tip = mk.dsin(mk.PI * q) if drag else 0.0                          # on its toes while it is dragged
    plant("cockroach", pose, LEG, "R", -0.16 + y, ANKLE + 0.08 * tip)
    e = pose["Foot_R"]
    pose["Foot_R"] = (e[0], e[1], e[2], e[3] - 14.0 * tip, e[4], e[5])
    return roach(pose, 2.0 * p, 0.7, k)


def cockroach_attack(t):
    """Both great arms raised beyond its hood, and brought down."""
    pose = {}
    a = track(t, [(0, 0), (0.36, 1), (0.55, 0), (1.1, 0)])
    b = track(t, [(0, 0), (0.38, 0), (0.55, 1), (0.78, 0.92), (1.1, 0)])
    _set(pose, "Pelvis", dy=-0.08 * a + 0.12 * b, dz=-0.05 - 0.02 * a - 0.10 * b, pitch=4.0 * a - 5.0 * b)
    _set(pose, "Spine", pitch=-7.0 + 17.0 * a - 22.0 * b)
    _set(pose, "Head", pitch=-3.0 - 6.0 * a + 14.0 * b)
    for s, x in _sides():
        _set(pose, f"UpperArm_{s}", pitch=6.0 + 104.0 * a + 26.0 * b, roll=x * (4.0 - 22.0 * a + 10.0 * b))
        _set(pose, f"Forearm_{s}", pitch=-4.0 + 46.0 * a - 10.0 * b)
        _set(pose, f"Claw_{s}", pitch=30.0 * a - 26.0 * b)
        plant("cockroach", pose, LEG, s, (-0.10 + 0.14 * b) if s == "L" else -0.22, ANKLE)
    roach(pose, 2.0 * t, 1.0 - max(a, b))
    for s, x in _sides():
        _set(pose, f"Mandible_{s}", yaw=-x * (5.0 + 26.0 * a))
        _set(pose, f"Antenna1_{s}", pitch=-26.0 * a - 10.0 * b, yaw=x * 10.0 * a)
        _set(pose, f"ExtraArm_{s}", pitch=30.0 * a - 10.0 * b, roll=-x * 16.0 * a)
    return pose


def cockroach_hit(t):
    """It hardly notices."""
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    pose = cockroach_idle(0.0)
    _set(pose, "Pelvis", dy=-0.05 * f, dz=-0.05 - 0.02 * f, roll=3.0 * f)
    _set(pose, "Spine", pitch=-7.0 + 9.0 * f, yaw=9.0 * f)
    _set(pose, "Head", pitch=-3.0 - 8.0 * f, yaw=-14.0 * f)
    for s, y in (("L", -0.10), ("R", -0.22)):
        plant("cockroach", pose, LEG, s, y, ANKLE)
    return pose


def cockroach_death(t):
    """Its knees give, and all that weight comes down forward under the shell."""
    pose = {}
    sag = track(t, [(0, 0), (0.6, 1)])
    fall = track(t, [(0.55, 0), (1.15, 1)])
    jolt = track(t, [(1.1, 0), (1.2, 1), (1.45, 0)])
    curl = track(t, [(1.0, 0), (1.8, 1)])
    _set(pose, "Pelvis", dy=0.10 * sag + 0.40 * fall, dz=-0.05 - 0.34 * sag - 0.30 * fall + 0.03 * jolt, pitch=-6.0 * sag - 70.0 * fall, roll=5.0 * sag)
    _set(pose, "Spine", pitch=-7.0 - 8.0 * sag + 9.0 * fall)
    _set(pose, "Head", pitch=-3.0 - 8.0 * sag + 24.0 * fall, yaw=16.0 * fall)
    for s, x in _sides():
        _set(pose, f"UpperArm_{s}", pitch=6.0 + 26.0 * sag + 24.0 * fall, roll=x * (4.0 - 26.0 * fall))
        _set(pose, f"Forearm_{s}", pitch=20.0 * sag + 20.0 * curl)
        _set(pose, f"Claw_{s}", pitch=20.0 * curl)
        _set(pose, f"Thigh_{s}", pitch=34.0 * sag - 6.0 * fall + 12.0 * curl, roll=-x * 14.0 * fall)
        _set(pose, f"Shin_{s}", pitch=-62.0 * sag - 20.0 * curl)
        _set(pose, f"Foot_{s}", pitch=20.0 * sag - 40.0 * fall)
        _set(pose, f"Mandible_{s}", yaw=-x * (5.0 + 16.0 * fall))
        _set(pose, f"Antenna1_{s}", pitch=-40.0 * fall)
        _set(pose, f"Antenna2_{s}", pitch=-20.0 * fall)
        _set(pose, f"ExtraArm_{s}", pitch=40.0 * curl)
        _set(pose, f"ExtraFore_{s}", yaw=x * 30.0 * curl)
    return pose


# ---------------------------------------------------------------- the kinds

# A kind's model, its looks and their sizes, and its groups: seconds, pose.
KINDS = {
    "ladybug": dict(model="ds_ladybug", scales=(1.0, 0.95, 1.04), idle=ladybug_idle,
                    walk=(1.1, lambda t, v: ladybug_gait(t, 1.1, v, 0.0)), run=(0.7, lambda t, v: ladybug_gait(t, 0.7, v, 1.0)),
                    attack=ladybug_attack, hit=ladybug_hit, death=ladybug_death),
    "bee": dict(model="ds_bee", scales=(1.0, 0.95, 1.04), idle=bee_idle, walk=(1.0, bee_walk), run=(0.6, bee_run),
                attack=bee_attack, hit=bee_hit, death=bee_death),
    "fly": dict(model="ds_fly", scales=(1.0,), idle=fly_idle, walk=(1.2, fly_walk), run=(1.2, fly_walk),
                attack=fly_attack, hit=fly_hit, death=fly_death),
    "termite": dict(model="ds_termite", scales=(1.0, 1.05, 0.95), idle=termite_idle,
                    walk=(0.72, lambda t, v: termite_gait(t, 0.72, v, 0.0)), run=(0.52, lambda t, v: termite_gait(t, 0.52, v, 1.0)),
                    attack=termite_attack, hit=termite_hit, death=termite_death, more=(("knock", KNOCK_SECONDS, termite_knock),)),
    "cockroach": dict(model="ds_cockroach", scales=(1.0,), box=((-0.50, -0.50, 0.0), (0.50, 0.50, 2.20)), idle=cockroach_idle,
                      walk=(1.3, lambda t, v: cockroach_gait(t, 1.3, v, 0.0)), run=(0.95, lambda t, v: cockroach_gait(t, 0.95, v, 1.0)),
                      attack=cockroach_attack, hit=cockroach_hit, death=cockroach_death),
}


def skeleton(kind):
    return rigkit.Skeleton(SKELETONS[kind])


def poses(fx, kind):
    """[(group, seconds, pose of t)], each pose standing on the ground, or on
    the dome it falls back on."""
    k, sk = KINDS[kind], skeleton(kind)
    walk_mps, run_mps = G.gait_speeds(fx, kind)
    def stand(f):
        return lambda t: G.grounded(kind, sk, f(t), "Pelvis", light=tuple(n for n in G.LIGHT if n != "Case"))
    return [("idle", 2.4, stand(k["idle"])),
            ("walkforward", k["walk"][0], stand(lambda t: k["walk"][1](t, walk_mps))),
            ("walkback", k["walk"][0], stand(G.backwards(k["walk"][1], k["walk"][0]).pose)),
            ("runforward", k["run"][0], stand(lambda t: k["run"][1](t, run_mps))),
            ("attack1", 1.1, stand(k["attack"])),
            ("hit1", 0.6, stand(k["hit"])),
            ("death1", 1.8, stand(k["death"]))] + [(name, seconds, stand(f)) for name, seconds, f in k.get("more", ())]


def clips(fx, kind):
    return [rigkit.Clip(name, seconds, pose, events={"hit": G.ATTACK_HIT} if name == "attack1" else None) for name, seconds, pose in poses(fx, kind)]


def meshes(units_per_metre, fx):
    files = {}
    for kind, k in KINDS.items():
        for look in range(len(k["scales"])):
            files.update(G.dressed(kind, look, skeleton(kind), clips(fx, kind), units_per_metre, k["model"], "tools/gen_upright.py", k.get("box", G.COLLISION_BOX)))
    return files


def records(fx, units_per_metre, esm3):
    return [r for kind, k in KINDS.items() for r in G.records(fx, units_per_metre, esm3, kind, k["model"], k["scales"])]


def verify(fx):
    return [f"{kind}: {p}" for kind in KINDS for p in G.contract(skeleton(kind), clips(fx, kind), G.gait_speeds(fx, kind))
            + G.bones_there(kind, skeleton(kind))]
