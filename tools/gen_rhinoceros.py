"""Generated Rhinoceros Bug (C7.7, asset A09): the side mission's one creature,
3.6 m tall (specs/bestiary.md#the-rhinoceros-bug, specs/sawmill.md).

It has the ant's bones under the same names (gen_creature.py), at its own
proportions, and two pairs more: its wing cases and the torn wings under them.
It walks upright, slowly, its whole weight going over with each step, and
charges on all fours with its horn before it.

Groups: idle, walkforward, walkback, runforward, attack1, hit1 (it takes no
harm: what rings off its shell only turns it), death1 (there because every
creature has one), and its own: `sleep` in its lair, `wake` (it rises, throws
its wing cases open and roars), `roar` (when it sees the Surveyor) and `reach`
(at a gap it is too wide for).

tools/gen_bugs.py sculpts its body. Called by tools/gen_valley.py.
"""
import meshkit as mk
import rigkit
import gen_creature as G
from gen_upright import ARM, LEG, limbs, pairs, planted, step

KIND = "rhinoceros-bug"                        # its key in specs/fixtures/bestiary.json
BODY = "rhinoceros"                            # tools/bugs/rhinoceros.json
MODEL_ID = "ds_rhinoceros"
SCALES = (1.0,)
# Its collision box: no way in where the Surveyor fits, and no wider than the haul road's gaps.
BOX = ((-0.85, -0.85, 0.0), (0.85, 0.85, 3.40))
S, C, track, pulse, _set, _sides = G.S, G.C, G.track, G.pulse, G._set, G._sides
SOLE, PALM = 0.33, 0.38                        # how high its ankle and its wrist are on the ground
WAKE_SECONDS, ROAR_SECONDS, SLEEP_SECONDS, REACH_SECONDS = 3.2, 1.6, 4.0, 2.4
WAKE_ROAR = 1.75                               # when it throws its cases open: the roar's place in `wake`


def skeleton():
    return rigkit.Skeleton(
        [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, -0.08, 1.52)), ("Spine", "Pelvis", (0, 0.02, 1.62)), ("Neck", "Spine", (0, 0.52, 2.62)), ("Head", "Neck", (0, 0.78, 2.62))]
        + limbs((0.42, -0.10, 1.50), (0.68, 0.24, 0.92), (0.62, -0.10, 0.24), (0.66, 0.30, 2.50), (1.16, 0.52, 1.96), (0.98, 1.00, 1.32), (0.52, 0.40, 2.02), (0.80, 0.76, 1.64))
        + pairs([("Mandible_{s}", "Head", (0.13, 1.02, 2.42)), ("Antenna1_{s}", "Head", (0.25, 1.02, 2.50)),
                 ("Case_{s}", "Spine", (0.07, -0.52, 2.86)), ("Wing_{s}", "Spine", (0.10, -0.54, 2.72))]))


RIG = skeleton()


# ---------------------------------------------------------------- animation

def feet(pose, left, right):
    """Its ankles at (forward, above the ground) for each side."""
    for (s, _), (y, z) in zip(_sides(), (left, right)):
        planted(RIG, pose, [f"{n}_{s}" for n in LEG], y, SOLE + z)
    return pose


def hands(pose, left, right, flat=1.0):
    for (s, _), (y, z) in zip(_sides(), (left, right)):
        planted(RIG, pose, [f"{n}_{s}" for n in ARM], y, PALM + z, flat, -1)
    return pose


def cases(pose, lift, t=0.0, shiver=0.0):
    """Its wing cases thrown open (lift 0 to 1), and the dead wings after them."""
    for s, x in _sides():
        v = shiver * S(9.0 * t + (0.0 if s == "L" else 0.4))
        _set(pose, f"Case_{s}", pitch=-30.0 * lift + v, roll=30.0 * x * lift, yaw=26.0 * x * lift)
        _set(pose, f"Wing_{s}", pitch=-22.0 * lift + 1.6 * v, roll=44.0 * x * lift, yaw=12.0 * x * lift)
    return pose


def face(pose, t, jaw=6.0, much=1.0):
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.4
        _set(pose, f"Mandible_{s}", yaw=-x * (jaw + 5.0 * much * max(0.0, S(0.9 * t + ph))))
        _set(pose, f"Antenna1_{s}", pitch=9.0 * much * S(0.6 * t + ph), yaw=x * 12.0 * much * S(0.4 * t + ph))
    return pose


def arms(pose, at, small=0.0, t=0.0, apart=0.0):
    """Both great arms alike: (upper arm's, forearm's, claw's) pitch; the small pair's own."""
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.35
        _set(pose, f"UpperArm_{s}", pitch=at[0], roll=x * apart)
        _set(pose, f"Forearm_{s}", pitch=at[1])
        _set(pose, f"Claw_{s}", pitch=at[2])
        _set(pose, f"ExtraArm_{s}", pitch=small + 5.0 * S(0.5 * t + ph), roll=-x * 3.0)
        _set(pose, f"ExtraFore_{s}", yaw=x * 12.0 * S(0.7 * t + ph))
    return pose


def idle(t):
    """It breathes: slow, and with the whole of it."""
    p = t / 2.4
    pose, breath = {}, S(p)
    _set(pose, "Pelvis", dz=-0.06 + 0.018 * breath, dx=0.03 * S(p + 0.2), roll=1.2 * S(p + 0.2))
    _set(pose, "Spine", pitch=-6.0 + 1.8 * breath, yaw=2.0 * S(p + 0.1))
    _set(pose, "Neck", yaw=6.0 * S(p + 0.3))
    _set(pose, "Head", pitch=-6.0 - 2.5 * breath, yaw=8.0 * S(p + 0.3))
    arms(pose, (6.0 + 2.5 * S(p + 0.1), -3.0 + 3.0 * S(p + 0.3), 6.0 * S(p + 0.5)), 0.0, 2 * p, 2.0 - 1.5 * breath)
    feet(pose, (-0.02, 0.0), (-0.20, 0.0))
    return cases(face(pose, 2 * p), 0.03 + 0.03 * breath, t)


def walk(t, mps, period=1.5):
    """Upright, and in no hurry: each foot is lifted high, and lands."""
    p = t / period
    duty = 0.62
    travel = mps * period * duty
    fall = max(pulse(p % 0.5, 0.03, 0.12), pulse(p % 0.5, 0.53, 0.12))                              # when a foot takes the weight
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, "Pelvis", dz=-0.22 + 0.045 * C(2 * p + 0.75) - 0.02 * fall, dx=0.10 * S(p + 0.12), roll=5.0 * S(p + 0.12), yaw=7.0 * C(p))
    _set(pose, "Spine", pitch=-13.0 + 2.5 * C(2 * p + 0.6), roll=-3.0 * S(p + 0.12), yaw=-8.0 * C(p))
    _set(pose, "Neck", pitch=4.0, yaw=3.0 * S(p))
    _set(pose, "Head", pitch=2.0 + 3.5 * C(2 * p + 0.5), yaw=5.0 * S(p + 0.1))
    for s, x in _sides():
        sw = C(p + (0.5 if s == "L" else 0.0))
        ph = 0.0 if s == "L" else 0.5
        _set(pose, f"UpperArm_{s}", pitch=13.0 + 17.0 * sw, roll=x * 3.0)
        _set(pose, f"Forearm_{s}", pitch=4.0 + 9.0 * C(p + ph + 0.42))
        _set(pose, f"Claw_{s}", pitch=9.0 * C(p + ph + 0.34))
        _set(pose, f"ExtraArm_{s}", pitch=8.0 + 5.0 * S(2 * p + ph))
        _set(pose, f"ExtraFore_{s}", yaw=x * 10.0 * S(2 * p + ph))
    feet(pose, *(((y - 0.10), z) for y, z in (step(p, travel, duty, 0.30), step(p + 0.5, travel, duty, 0.30))))
    return cases(face(pose, 2 * p, 6.0, 0.6), 0.05 + 0.04 * fall, t)


# Down on its hands: how far its hips sink, its back tips forward and its head comes up again.
LOW = dict(hips=-0.38, fore=0.06, back=-64.0, neck=24.0, head=30.0)
HANDS_AT = 1.40                                # where its hands fall, ahead of it


def charge(t, mps, period=0.72):
    """On all fours, crosswise, in bounds: the horn low and before it."""
    p = t / period
    duty = 0.46
    travel = mps * period * duty
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, "Pelvis", dy=LOW["fore"], dz=LOW["hips"] + 0.06 * C(2 * p), roll=2.5 * S(p), pitch=-3.0 + 4.0 * S(2 * p + 0.1), yaw=3.0 * C(p))
    _set(pose, "Spine", pitch=LOW["back"] + 4.0 * S(2 * p + 0.35), yaw=-4.0 * C(p), roll=-2.0 * S(p))
    _set(pose, "Neck", pitch=LOW["neck"] + 3.0 * S(2 * p + 0.6))
    _set(pose, "Head", pitch=LOW["head"] - 5.0 * S(2 * p + 0.45), yaw=3.0 * S(p))
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.5
        _set(pose, f"ExtraArm_{s}", pitch=36.0 + 8.0 * S(2 * p + ph))
        _set(pose, f"ExtraFore_{s}", yaw=x * (14.0 + 10.0 * S(2 * p + ph)))
    hands(pose, *((HANDS_AT + y, z) for y, z in (step(p, travel, duty, 0.26), step(p + 0.5, travel, duty, 0.26))))
    feet(pose, *((0.02 + y, z) for y, z in (step(p + 0.5, travel, duty, 0.22), step(p, travel, duty, 0.22))))
    return cases(face(pose, 2 * p, 22.0, 0.6), 0.16 + 0.10 * S(2 * p + 0.2), t, 1.5)


def attack(t):
    """Its horn goes down beside its feet, and then up through whatever is there."""
    a = track(t, [(0, 0), (0.40, 1), (0.55, 0.15), (0.70, 0), (1.1, 0)])
    b = track(t, [(0, 0), (0.42, 0), (0.55, 1), (0.74, 0.9), (1.1, 0)])
    pose = {}
    _set(pose, "Pelvis", dy=-0.16 * a + 0.24 * b, dz=-0.06 - 0.26 * a - 0.02 * b, pitch=-4.0 * a + 6.0 * b)
    _set(pose, "Spine", pitch=-6.0 - 38.0 * a + 17.0 * b, yaw=9.0 * a - 7.0 * b)
    _set(pose, "Neck", pitch=-20.0 * a + 14.0 * b)
    _set(pose, "Head", pitch=-6.0 - 26.0 * a + 30.0 * b, yaw=-6.0 * a)
    arms(pose, (6.0 + 34.0 * a + 66.0 * b, -3.0 + 14.0 * a + 26.0 * b, 26.0 * a - 30.0 * b), 24.0 * a, 2 * t, 10.0 * a)
    feet(pose, (-0.02 + 0.16 * b, 0.0), (-0.20 - 0.06 * a, 0.0))
    return cases(face(pose, 2 * t, 6.0 + 24.0 * max(a, b)), 0.05 + 0.40 * b, t, 2.0 * b)


def hit(t):
    """It turns its head to see who that was."""
    f = track(t, [(0, 0), (0.14, 1), (0.6, 0)])
    pose = idle(0.0)
    _set(pose, "Spine", pitch=-6.0 + 2.0 * f, yaw=5.0 * f)
    _set(pose, "Neck", yaw=12.0 * f)
    _set(pose, "Head", pitch=-6.0 + 6.0 * f, yaw=20.0 * f)
    feet(pose, (-0.02, 0.0), (-0.20, 0.0))
    return cases(face(pose, 0.0, 6.0 + 16.0 * f), 0.04 + 0.05 * f, t, 3.0 * f)


def death(t):
    """Nobody has seen this: its legs fold and it settles where it stands."""
    sag, bow = track(t, [(0, 0), (1.1, 1)]), track(t, [(0.5, 0), (1.7, 1)])
    pose = {}
    _set(pose, "Pelvis", dz=-0.06 - 0.72 * sag, dy=-0.10 * sag, pitch=6.0 * sag)
    _set(pose, "Spine", pitch=-6.0 - 46.0 * bow)
    _set(pose, "Neck", pitch=-8.0 * bow)
    _set(pose, "Head", pitch=-6.0 - 8.0 * bow, yaw=12.0 * bow)
    arms(pose, (6.0 + 26.0 * bow, 14.0 * bow, 20.0 * bow), 20.0 * bow)
    for s, x in _sides():
        _set(pose, f"Thigh_{s}", pitch=62.0 * sag, roll=x * 10.0 * sag)
        _set(pose, f"Shin_{s}", pitch=-78.0 * sag)
        _set(pose, f"Foot_{s}", pitch=16.0 * sag)
    return cases(face(pose, 0.0, 14.0 * bow, 0.0), 0.04 + 0.08 * bow)


def lying(breath, up=0.0, t=0.0):
    """Curled over its knees in the sawdust, its horn on the ground; `up` (0 to
    1) is how far it has risen from there."""
    d = 1.0 - up
    pose = {}
    _set(pose, "Pelvis", dz=-0.06 - 0.62 * d + 0.012 * breath, dy=-0.06 * d, pitch=2.0 * d)
    _set(pose, "Spine", pitch=-6.0 * up - (58.0 - 1.8 * breath) * d)
    _set(pose, "Neck", pitch=6.0 * d)
    _set(pose, "Head", pitch=-6.0 * up + (4.0 - 1.5 * breath) * d)
    arms(pose, (6.0 * up + (70.0 - 1.8 * breath) * d, 26.0 * d, 10.0 * d), 26.0 * d, t, -4.0 * d)
    feet(pose, (-0.02 + 0.10 * d, 0.0), (-0.20 + 0.28 * d, 0.0))
    return pose


def sleep(t):
    p = t / SLEEP_SECONDS
    breath = S(p)
    return cases(face(lying(breath, 0.0, 0.0), 0.0, 3.0, 0.0), 0.05 + 0.05 * breath, t)


def roaring(pose, r, t):
    """Its cases flung open, its head back and its arms wide (r 0 to 1)."""
    e = lambda b: pose.get(b, (0.0,) * 6)
    shake = 1.6 * r * S(11.0 * t)
    for bone, pitch, yaw in (("Spine", 12.0 * r, 0.0), ("Neck", 12.0 * r, shake), ("Head", 26.0 * r, 1.5 * shake)):
        v = e(bone)
        _set(pose, bone, v[0], v[1], v[2], v[3] + pitch, v[4], v[5] + yaw)
    for s, x in _sides():
        for bone, pitch, roll in ((f"UpperArm_{s}", 26.0 * r, -x * 22.0 * r), (f"Forearm_{s}", 20.0 * r, 0.0), (f"Claw_{s}", 22.0 * r, 0.0), (f"ExtraArm_{s}", 20.0 * r, -x * 16.0 * r)):
            v = e(bone)
            _set(pose, bone, v[0], v[1], v[2], v[3] + pitch, v[4] + roll, v[5])
        _set(pose, f"Mandible_{s}", yaw=-x * (6.0 + 34.0 * r))
        _set(pose, f"Antenna1_{s}", pitch=-30.0 * r)
    return cases(pose, 0.05 + 0.95 * r, t, 3.0 * r)


def wake(t):
    """It lifts its horn off the ground, stands up out of its hill, and lets the
    whole plantation know."""
    look = track(t, [(0.0, 0), (0.5, 1), (0.9, 0.7), (1.4, 0)])
    up = track(t, [(0.45, 0), (1.55, 1)])
    r = track(t, [(1.40, 0), (WAKE_ROAR, 1), (2.65, 0.92), (WAKE_SECONDS, 0)])
    pose = lying(0.0, up, 0.0)
    v = pose["Head"]
    _set(pose, "Head", v[0], v[1], v[2], v[3] + 16.0 * look, 0.0, 14.0 * look)
    return roaring(face(pose, 0.0, 3.0 + 3.0 * up, 0.0), r, t)


def roar(t):
    r = track(t, [(0, 0), (0.30, 1), (1.10, 0.9), (ROAR_SECONDS, 0)])
    return roaring(idle(0.0), r, t)


def reach(t):
    """At a gap: down on one hand, its head to the opening, the other arm in it."""
    p = t / REACH_SECONDS
    q, sweep = S(p), S(p + 0.25)
    pose = {}
    _set(pose, "Pelvis", dz=-0.40 + 0.02 * q, dy=-0.10, pitch=-4.0, yaw=4.0 * q)
    _set(pose, "Spine", pitch=-54.0 + 3.0 * q, yaw=9.0 * q, roll=4.0 * q)
    _set(pose, "Neck", pitch=20.0, yaw=8.0 * sweep)
    _set(pose, "Head", pitch=22.0 + 5.0 * S(2 * p), yaw=14.0 * sweep, roll=9.0 * q)
    arms(pose, (70.0, 6.0, 0.0), 40.0 + 10.0 * q, 2 * p)
    hands(pose, (1.15, 0.0), (1.15, 0.0))
    _set(pose, "UpperArm_R", pitch=84.0 + 12.0 * q, roll=8.0 + 6.0 * sweep)
    _set(pose, "Forearm_R", pitch=34.0 - 20.0 * q)
    _set(pose, "Claw_R", pitch=22.0 * S(2 * p + 0.2))
    feet(pose, (0.06, 0.0), (-0.34, 0.0))
    return cases(face(pose, 2 * p, 16.0), 0.10 + 0.06 * q, t, 1.0)


def poses(fx):
    """[(group, seconds, pose of t)], each pose standing on the ground."""
    walk_mps, run_mps = G.gait_speeds(fx, KIND)
    def stand(f, lift_only=False):
        return lambda t: G.grounded(BODY, RIG, f(t), "Pelvis", lift_only)
    return [("idle", 2.4, stand(idle)),
            ("walkforward", 1.5, stand(lambda t: walk(t, walk_mps))),
            ("walkback", 1.5, stand(G.backwards(walk, 1.5).pose)),
            ("runforward", 0.72, stand(lambda t: charge(t, run_mps))),
            ("attack1", 1.1, stand(attack)),
            ("hit1", 0.6, stand(hit)),
            ("death1", 1.8, stand(death)),
            ("sleep", SLEEP_SECONDS, stand(sleep)),
            ("wake", WAKE_SECONDS, stand(wake)),
            ("roar", ROAR_SECONDS, stand(roar)),
            ("reach", REACH_SECONDS, stand(reach))]


# When its weight comes down, for its step's sound (scripts/datum/creature.lua
# hears the keys "left" and "right"): walking as each foot lands, charging as
# a hand and the other side's foot do.
FALLS = {"walkforward": (0.02, 0.77), "walkback": (0.70, 1.45), "runforward": (0.02, 0.38)}


def clips(fx):
    def events(name):
        if name == "attack1":
            return {"hit": G.ATTACK_HIT}
        return dict(zip(("left", "right"), FALLS[name])) if name in FALLS else None
    return [rigkit.Clip(name, seconds, pose, events=events(name)) for name, seconds, pose in poses(fx)]


def meshes(units_per_metre, fx):
    return G.dressed(BODY, 0, RIG, clips(fx), units_per_metre, MODEL_ID, "tools/gen_rhinoceros.py", BOX, own_head=True)


def records(fx, units_per_metre, esm3):
    return G.records(fx, units_per_metre, esm3, KIND, MODEL_ID, SCALES)


def verify(fx):
    cs = clips(fx)
    problems = G.contract(RIG, cs, G.gait_speeds(fx, KIND)) + G.bones_there(BODY, RIG)
    problems += [f"missing group {g}" for g in ("sleep", "wake", "roar", "reach") if g not in {c.name for c in cs}]
    return ["rhinoceros: " + p for p in problems]


def preview(png, only=(), size=(520, 560)):
    """Development aid: python3 tools/gen_rhinoceros.py SHEET.png, its groups side by side."""
    import numpy as np
    from PIL import Image

    import gen_bugs as B
    import sculptkit as sk
    body = B.sculpt(BODY)
    colours = {n: np.minimum(255, img.reshape(-1, 3).mean(0) * 2.6) for n, img in B.KINDS[BODY][1]().items()}
    run = lambda t: {**charge(t, 4.23), "Bip01": (0.0,) * 6}
    go = lambda t: {**walk(t, 2.0), "Bip01": (0.0,) * 6}
    shots = [(idle, 0.0, 32), (idle, 0.6, 150), (idle, 0.0, 90), (go, 0.0, 90), (go, 0.4, 90), (go, 0.75, 60), (run, 0.0, 90), (run, 0.18, 90), (run, 0.36, 40),
             (attack, 0.40, 90), (attack, 0.55, 90), (sleep, 0.0, 60), (wake, 0.8, 60), (wake, 2.0, 35), (wake, 2.0, 160), (reach, 0.6, 70), (reach, 1.8, 20), (death, 1.8, 60)]
    shots = [shots[int(k)] for k in only] if only else shots
    out = Image.new("RGB", (size[0] * min(6, len(shots)), size[1] * ((len(shots) + 5) // 6)))
    for k, (f, t, yaw) in enumerate(shots):
        skin = RIG.skin_matrices(G.grounded(BODY, RIG, f(t), "Pelvis"))
        mesh = body.mesh(0, skin)
        low = min(p[2] for q in mesh.groups.values() for tri in q for p in tri[0])
        print(f.__name__, t, "lowest", round(low, 3))
        out.paste(sk.preview(mesh, colours, size, 5.4, yaw, 6.0, (0, 0.3, 1.75)), (size[0] * (k % 6), size[1] * (k // 6)))
    out.save(png)


if __name__ == "__main__":
    import sys
    preview(sys.argv[1], sys.argv[2:])
