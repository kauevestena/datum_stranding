"""Generated cricket (C7.3, asset A09): the one risen insect that goes on six
legs, and leaps (specs/bestiary.md#the-cricket).

Its `leap` group must play over the walk that carries the creature while it is
in the air (scripts/datum/creature.lua), so it has to move the whole body and
yet leave the root alone. For COLLADA the engine sorts bones into its blend
masks by name (gen_winged.py), so every bone but the root bears a name of the
trunk's or the arms': spine1 the body, spine2 the abdomen, upperarm, forearm
and hand the leaping leg, pointer the foreleg, middle the middle leg and pinky
the feeler.

Groups: idle (with the scrape of its wing cases), walkforward, walkback, runforward,
attack1 (it gathers itself: its "hit" key is where the leap begins), leap,
hit1 and death1.

Its collision box is the other kinds', taller than itself: the engine builds a
navigation mesh for every size of creature there is, and in the air the body
rises while the box stays on the ground.
"""
import rigkit
import gen_creature as G
import gen_upright as U

MODEL_ID = "ds_cricket"
KIND = "cricket"
SCALES = (1.0,)
S, C, track, pulse, _set = G.S, G.C, G.track, G.pulse, G._set
BODY, ABDOMEN, NECK, HEAD = "bip01_spine1", "bip01_spine2", "bip01_neck", "bip01_head"
LEGS = ("upperarm", "forearm", "hand", "pointer1", "pointer2", "middle1", "middle2", "middle3", "pinky1", "pinky2")


def bone(s, part):
    return f"bip01_{s.lower()}_{part}"


def skeleton():
    b = [("Bip01", None, (0.0, 0.0, 0.0)), (BODY, "Bip01", (0.0, 0.02, 0.88)), (ABDOMEN, BODY, (0.0, -0.10, 0.80)),
         (NECK, BODY, (0.0, 0.28, 1.18)), (HEAD, NECK, (0.0, 0.38, 1.27))]
    for s, x in G._sides():
        for part, parent, h in (("upperarm", BODY, (0.12, -0.16, 0.66)), ("forearm", "upperarm", (0.34, -0.52, 1.36)), ("hand", "forearm", (0.30, -0.30, 0.15)),
                                ("pointer1", BODY, (0.16, 0.26, 1.10)), ("pointer2", "pointer1", (0.32, 0.40, 0.80)),
                                ("middle1", BODY, (0.14, 0.12, 0.90)), ("middle2", "middle1", (0.36, 0.22, 0.62)), ("middle3", "middle2", (0.32, 0.36, 0.08)),
                                ("pinky1", HEAD, (0.055, 0.565, 1.40)), ("pinky2", "pinky1", (0.44, 0.60, 2.00))):
            b.append((bone(s, part), parent if parent.startswith("bip01") else bone(s, parent), (h[0] * x, h[1], h[2])))
    return rigkit.Skeleton(b)


# ---------------------------------------------------------------- animation

def feelers(pose, t, sweep=1.0, back=0.0):
    for s, x in G._sides():
        ph = 0.0 if s == "L" else 0.41
        _set(pose, bone(s, "pinky1"), pitch=back + 7.0 * sweep * S(0.5 * t + ph), yaw=x * 9.0 * sweep * S(0.35 * t + ph), roll=x * 5.0 * sweep * S(0.7 * t + ph))
        _set(pose, bone(s, "pinky2"), pitch=6.0 * sweep * S(0.8 * t + ph + 0.2))
    return pose


def crouch(pose, k):
    """Gathered to leap (k 0 to 1): the body down between the folded legs."""
    for s, x in G._sides():
        _set(pose, bone(s, "upperarm"), pitch=-13.0 * k)
        _set(pose, bone(s, "forearm"), pitch=22.0 * k)
        _set(pose, bone(s, "hand"), pitch=-9.0 * k)
        _set(pose, bone(s, "middle1"), pitch=10.0 * k, roll=-x * 26.0 * k)
        _set(pose, bone(s, "middle2"), roll=x * 24.0 * k, pitch=-8.0 * k)
        _set(pose, bone(s, "pointer1"), pitch=22.0 * k)
        _set(pose, bone(s, "pointer2"), pitch=-10.0 * k)
    _set(pose, BODY, dy=-0.06 * k, pitch=-5.0 * k)
    return pose


def idle(t):
    p = t / 2.4
    pose = crouch({}, 0.06 + 0.05 * S(p))
    scrape = track(t, [(0.2, 0), (0.3, 1), (0.8, 1), (0.95, 0)])
    _set(pose, ABDOMEN, pitch=3.0 * S(p + 0.2) + 1.5 * scrape * S(8 * t))
    _set(pose, HEAD, pitch=2.0 * S(2 * p), yaw=7.0 * S(p + 0.3))
    for s, x in G._sides():
        _set(pose, bone(s, "pointer2"), pitch=10.0 * pulse(t, 1.5 + 0.3 * (x > 0), 0.2))
    return feelers(pose, t)


def gait(t, period, mps, stride, lift):
    """The middle legs carry it and the leaping legs push, crosswise; the
    forelegs reach for the ground in front."""
    p = t / period
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, BODY, pitch=2.0 * S(2 * p), roll=2.5 * S(p), yaw=3.0 * S(p))
    _set(pose, ABDOMEN, pitch=3.0 * S(2 * p + 0.2), yaw=-4.0 * S(p))
    _set(pose, HEAD, pitch=-2.0 * S(2 * p), yaw=-3.0 * S(p))
    for s, x in G._sides():
        ph = 0.0 if s == "L" else 0.5
        a, up = S(p + ph), max(0.0, C(p + ph))
        _set(pose, bone(s, "upperarm"), pitch=0.55 * stride * a - 0.3 * lift * up)
        _set(pose, bone(s, "forearm"), pitch=-0.35 * stride * a + 0.6 * lift * up)
        _set(pose, bone(s, "hand"), pitch=-0.2 * stride * a + 0.4 * lift * up)
        b, up2 = S(p + ph + 0.5), max(0.0, C(p + ph + 0.5))
        _set(pose, bone(s, "middle1"), pitch=0.8 * stride * b, roll=-x * 0.35 * lift * up2)
        _set(pose, bone(s, "middle2"), pitch=-0.3 * stride * b + 0.8 * lift * up2)
        _set(pose, bone(s, "pointer1"), pitch=8.0 + 0.7 * stride * S(p + ph + 0.15))
        _set(pose, bone(s, "pointer2"), pitch=0.5 * lift * max(0.0, C(p + ph + 0.15)))
    return feelers(pose, t, 0.7)


def walk(t, mps=2.0):
    return gait(t, 0.8, mps, 34.0, 34.0)


def run(t, mps=3.0):
    return gait(t, 0.5, mps, 44.0, 44.0)


GATHERED = 0.55       # attack1's "hit" key: the leap begins here


def gather(t):
    """Down between its knees, a tremble in the legs, the feelers laid back."""
    k = track(t, [(0, 0.05), (0.40, 1), (1.1, 1)])
    pose = crouch({}, k)
    shake = 1.6 * track(t, [(0.25, 0), (0.45, 1), (1.1, 1)])
    for s, x in G._sides():
        _set(pose, bone(s, "forearm"), pitch=22.0 * k + shake * S(11.0 * t))
    _set(pose, ABDOMEN, pitch=-6.0 * k)
    _set(pose, HEAD, pitch=8.0 * k)
    return feelers(pose, t, 1.0 - 0.8 * k, -30.0 * k)


LEAP_SECONDS = 0.7
_RIG = skeleton()
KNEE = -1             # the way the leaping leg bends: its knee behind and above


# The leaping leg's three bones, and where its ankle is, standing: y, z.
LEAPING = {s: [bone(s, part) for part in ("upperarm", "forearm", "hand")] for s in "LR"}
ANKLE = (-0.30, 0.18)
TRAILS_M = 1.55       # how far behind that it is in the air
TOE_M = 0.24          # how far its toes hang below it there


def leap(t):
    """Off its hind legs, long and low over the ground with its legs laid
    along it, and down on all six: the feet as high as G.leap_height says. The
    root stays: the creature's own walk carries it across the ground."""
    f = t / LEAP_SECONDS
    push = track(f, [(0, 0), (0.14, 1), (0.66, 1), (0.94, 0)])          # the leaping legs thrown out behind it
    down = track(f, [(0, 1), (0.14, 0), (0.72, 0), (0.95, 1), (1.0, 0.7)])
    tuck = track(f, [(0, 0), (0.16, 1), (0.62, 1), (0.90, 0)])          # the middle legs drawn up under it
    fold = track(f, [(0, 0), (0.05, 1), (0.12, 1), (0.22, 0), (0.60, 0), (0.74, 1), (0.84, 1), (0.97, 0)])
    pose = crouch({}, down)
    _set(pose, BODY, dz=track(f, [(0, -0.05), (0.06, 0.02), (0.5, 0.20), (0.94, 0.02), (1.0, -0.03)]), dy=-0.06 * down, pitch=track(f, [(0, -5), (0.14, -14), (0.45, -12), (0.78, -10), (1.0, -4)]))
    _set(pose, ABDOMEN, pitch=track(f, [(0, -10), (0.5, 6), (1.0, -8)]))
    _set(pose, HEAD, pitch=track(f, [(0, -14), (0.6, 10), (1.0, 4)]))
    for s, x in G._sides():
        U.planted(_RIG, pose, LEAPING[s], ANKLE[0] - TRAILS_M * push, ANKLE[1] + G.leap_height(f) + TOE_M * push, flat=1.0 - push, knee=KNEE, roll=x * 6.0 * push)
        _set(pose, bone(s, "middle1"), pitch=-62.0 * tuck + 10.0 * down, roll=x * (14.0 * tuck - 26.0 * down))
        _set(pose, bone(s, "middle2"), pitch=-34.0 * tuck - 8.0 * down - 40.0 * fold, roll=x * 24.0 * down)
        _set(pose, bone(s, "pointer1"), pitch=track(f, [(0, 10), (0.4, 54), (0.85, 40), (1.0, 14)]))
        _set(pose, bone(s, "pointer2"), pitch=track(f, [(0, 0), (0.4, 26), (1.0, 0)]))
    return feelers(pose, t, 0.2, -36.0 * push)


def hit(t):
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    pose = crouch({}, 0.5 * f)
    _set(pose, BODY, dy=-0.12 * f, pitch=12.0 * f, roll=8.0 * f)
    _set(pose, HEAD, pitch=14.0 * f, yaw=20.0 * f)
    return feelers(pose, t, 0.4, -20.0 * f)


def death(t):
    """Onto its side, the great legs kicking out and folding."""
    fall = track(t, [(0.1, 0), (0.8, 1)])
    curl = track(t, [(0.7, 0), (1.8, 1)])
    kick = track(t, [(0.15, 0), (0.35, 1), (0.6, 0.2), (0.8, 0.8), (1.1, 0)])
    pose = {}
    _set(pose, BODY, dx=0.10 * fall, roll=96.0 * fall, pitch=8.0 * kick)
    _set(pose, ABDOMEN, pitch=-18.0 * curl)
    _set(pose, HEAD, pitch=18.0 * curl, yaw=14.0 * fall)
    for s, x in G._sides():
        _set(pose, bone(s, "upperarm"), pitch=52.0 * kick - 16.0 * curl, roll=-x * 6.0 * curl)
        _set(pose, bone(s, "forearm"), pitch=-70.0 * kick + 26.0 * curl)
        _set(pose, bone(s, "hand"), pitch=-30.0 * curl)
        _set(pose, bone(s, "middle1"), pitch=20.0 * curl, roll=x * 20.0 * curl)
        _set(pose, bone(s, "middle2"), pitch=40.0 * curl)
        _set(pose, bone(s, "pointer1"), pitch=-26.0 * curl)
        _set(pose, bone(s, "pointer2"), pitch=-52.0 * curl)
        # It lies on its right side; that feeler lies along the ground.
        _set(pose, bone(s, "pinky1"), pitch=-24.0 * fall, roll=-60.0 * fall if s == "R" else 14.0 * fall)
        _set(pose, bone(s, "pinky2"), pitch=-20.0 * fall, roll=-40.0 * fall if s == "R" else 20.0 * fall)
    return pose


def poses(fx):
    """[(group, seconds, pose of t)]: on the ground, but for the leap."""
    sk = skeleton()
    walk_mps, run_mps = G.gait_speeds(fx, KIND)
    def stand(f):
        return lambda t: G.grounded(KIND, sk, f(t), BODY)
    return [("idle", 2.4, stand(idle)),
            ("walkforward", 0.8, stand(lambda t: walk(t, walk_mps))),
            ("walkback", 0.8, stand(G.backwards(walk, 0.8).pose)),
            ("runforward", 0.5, stand(lambda t: run(t, run_mps))),
            ("attack1", 1.1, stand(gather)),
            ("leap", LEAP_SECONDS, leap),
            ("hit1", 0.6, stand(hit)),
            ("death1", 1.8, stand(death))]


def clips(fx):
    return [rigkit.Clip(name, seconds, pose, events={"hit": GATHERED} if name == "attack1" else None) for name, seconds, pose in poses(fx)]


def meshes(units_per_metre, fx):
    return G.dressed(KIND, 0, skeleton(), clips(fx), units_per_metre, MODEL_ID, "tools/gen_cricket.py")


def records(fx, units_per_metre, esm3):
    return G.records(fx, units_per_metre, esm3, KIND, MODEL_ID, SCALES)


# What the engine counts as the trunk and the arms (components/resource/keyframemanager.cpp).
MASKED = {"bip01 spine1", "bip01 spine2", "bip01 neck", "bip01 head"} | {f"bip01 {s} {part}" for s in "lr" for part in (
    "clavicle", "upperarm", "forearm", "hand") + tuple(f + str(k) for f in ("pinky", "ring", "middle", "pointer", "thumb") for k in (1, 2, 3))}


def verify(fx):
    sk, cs = skeleton(), clips(fx)
    problems = G.contract(sk, cs, G.gait_speeds(fx, KIND)) + G.bones_there(KIND, sk)
    problems += [f"{b} is not a bone the leap's masks take" for b, _, _ in sk.bones[1:] if b.replace("_", " ") not in MASKED]
    if "leap" not in {c.name for c in cs}:
        problems.append("missing group leap")
    elif any("Bip01" in next(c for c in cs if c.name == "leap").pose(LEAP_SECONDS * k / 10) for k in range(11)):
        problems.append("the leap moves the root")
    else:
        problems += G.leap_problems(KIND, sk, next(c for c in cs if c.name == "leap"), BODY)
    return ["cricket: " + p for p in problems]
