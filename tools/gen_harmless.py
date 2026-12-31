"""Generated mantis and butterfly (C7.5, asset A09): the two risen insects
that harm nobody (specs/bestiary.md).

- The mantis is a trickster: it dances (the `dance` group), walks on rocking
  from side to side as a leaf does in the wind, and is gone in a `leap` when a
  blow comes. That group plays over the walk that carries it, on the trunk and
  the arms alone, so its bones bear the engine's names for those, as the
  cricket's do (gen_cricket.py).
- The butterfly limps, one leg dragging, under wings that never opened. Now
  and then it tries to lift them. When it is ended it tries again, on the
  strokes of its last sound (gen_audio.LAST_STROKES), and folds down under them.

Neither strikes. attack1 is there because every creature has one, and the
mantis's hit1 and death1 are never seen.

tools/gen_bugs.py sculpts their bodies. Called by tools/gen_valley.py.
"""
import json

import gen_audio
import rigkit
import gen_creature as G
import gen_cricket as K
import gen_upright as U

S, C, track, pulse, _set = G.S, G.C, G.track, G.pulse, G._set
_sides = G._sides
bone = K.bone

SCALES = (1.0,)
MODEL = {"mantis": "ds_mantis", "butterfly": "ds_butterfly"}
HIPS, CHEST, ABDOMEN, NECK, HEAD = "bip01_spine1", "bip01_spine2", "groin", "bip01_neck", "bip01_head"


def numbers(kind):
    with open(G.BESTIARY, encoding="utf-8") as f:
        return json.load(f)["harmless"][kind]


def speeds(kind):
    """Its two gaits' speeds in m/s."""
    n = numbers(kind)
    return (n["comeMps"], n["awayMps"]) if kind == "mantis" else (n["limpMps"], n["limpMps"])


def mantis_bones():
    b = [("Bip01", None, (0.0, 0.0, 0.0)), (HIPS, "Bip01", (0.0, -0.02, 1.02)), (ABDOMEN, HIPS, (0.0, -0.06, 1.02)),
         (CHEST, HIPS, (0.0, 0.0, 1.14)), (NECK, CHEST, (0.0, 0.15, 1.86)), (HEAD, NECK, (0.0, 0.20, 1.97))]
    for s, x in _sides():
        for part, parent, h in (("upperarm", HIPS, (0.10, -0.03, 1.02)), ("forearm", "upperarm", (0.25, 0.16, 0.56)), ("hand", "forearm", (0.20, -0.05, 0.09)),
                                ("middle1", CHEST, (0.09, 0.05, 1.20)), ("middle2", "middle1", (0.36, 0.04, 1.03)),
                                ("pointer1", CHEST, (0.08, 0.17, 1.72)), ("pointer2", "pointer1", (0.23, 0.36, 1.45)), ("pointer3", "pointer2", (0.20, 0.49, 1.90)),
                                ("pinky1", HEAD, (0.035, 0.28, 2.07)), ("pinky2", "pinky1", (0.20, 0.36, 2.40)),
                                ("ring1", CHEST, (0.05, -0.02, 1.22))):
            b.append((bone(s, part), parent if parent in (HIPS, CHEST, HEAD) else bone(s, parent), (h[0] * x, h[1], h[2])))
    return b


SKELETONS = {
    "mantis": mantis_bones(),
    "butterfly": [("Bip01", None, (0, 0, 0)), ("Pelvis", "Bip01", (0, -0.05, 0.86)), ("Gaster", "Pelvis", (0, -0.06, 0.90)), ("Spine", "Pelvis", (0, -0.04, 0.96)),
                  ("Neck", "Spine", (0, 0.17, 1.44)), ("Head", "Neck", (0, 0.22, 1.47))]
    + U.limbs((0.09, -0.05, 0.86), (0.16, 0.13, 0.48), (0.14, -0.05, 0.08), (0.16, 0.10, 1.30), (0.29, 0.20, 1.00), (0.20, 0.36, 0.76), (0.12, 0.12, 1.10), (0.22, 0.22, 0.94))
    + U.pairs([("Antenna1_{s}", "Head", (0.035, 0.32, 1.54)), ("Antenna2_{s}", "Antenna1_{s}", (0.20, 0.60, 1.50)),
               ("Case_{s}", "Spine", (0.07, -0.08, 1.32)), ("Wing_{s}", "Spine", (0.05, -0.14, 1.16))]),
}


def skeleton(kind):
    return rigkit.Skeleton(SKELETONS[kind])


_RIG = {}


def _rig(kind):
    if kind not in _RIG:
        _RIG[kind] = skeleton(kind)
    return _RIG[kind]


# ---------------------------------------------------------------- the mantis

SOLE = 0.09
LEG = {s: [bone(s, p) for p in ("upperarm", "forearm", "hand")] for s in "LR"}


def feet(pose, left, right, lean=0.0):
    """Its feet at (y, z) from where they stand, however the hips above lean."""
    for (s, _), (y, z) in zip(_sides(), (left, right)):
        U.planted(_rig("mantis"), pose, LEG[s], -0.05 + y, SOLE + z, roll=-lean)
    return pose


def folded(pose, u, left=0.0, right=0.0, beckon=0.0):
    """The forelegs, folded as in prayer; each opened by its share, out to the
    side and up, the blade unfolding; `beckon` curls the right one's tip. u: how
    much of the clip has gone, here and below, so whole turns of it close."""
    for (s, x), f in zip(_sides(), (left, right)):
        ph = 0.0 if s == "L" else 0.3
        _set(pose, bone(s, "pointer1"), pitch=2.0 * S(u + ph) + 34.0 * f, roll=-x * 40.0 * f, yaw=-x * 20.0 * f)
        _set(pose, bone(s, "pointer2"), pitch=-3.0 * S(u + 0.2) - 6.0 * f, roll=-x * 34.0 * f)
        _set(pose, bone(s, "pointer3"), pitch=4.0 * S(2 * u + ph) + 92.0 * f - (58.0 * beckon if s == "R" else 0.0))
    return pose


def about(pose, u, much=1.0, stir=0.0):
    """What is never still: the feelers, the middle legs, the wing cases."""
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.37
        _set(pose, bone(s, "pinky1"), pitch=10.0 * much * S(3 * u + ph), roll=x * 8.0 * much * S(2 * u + ph))
        _set(pose, bone(s, "pinky2"), pitch=14.0 * much * S(4 * u + ph + 0.2))
        _set(pose, bone(s, "middle1"), pitch=10.0 * much * S(2 * u + ph), roll=x * 7.0 * much * S(u + ph))
        _set(pose, bone(s, "middle2"), pitch=16.0 * much * S(3 * u + ph + 0.3))
        _set(pose, bone(s, "ring1"), pitch=-26.0 * stir, roll=-x * 30.0 * stir, yaw=-x * 14.0 * stir)
    return pose


IDLE_S, DANCE_S, LEAP_S, DEATH_S = 3.6, 4.8, 0.6, 4.6


def mantis_idle(t):
    """A leaf in a light wind, and a head that turns on its own."""
    u = t / IDLE_S
    lean = 3.0 * S(u) + 1.0 * S(3 * u)
    pose = {}
    _set(pose, HIPS, dx=-0.030 * S(u), dz=0.008 * S(2 * u), roll=lean)
    _set(pose, ABDOMEN, pitch=3.0 * S(u + 0.2), roll=-2.0 * lean)
    _set(pose, CHEST, pitch=-1.5 + 1.5 * S(2 * u), roll=0.9 * lean)
    _set(pose, HEAD, yaw=track(t, [(0.4, 0), (0.7, 24), (1.7, 24), (1.95, -14), (3.0, -14), (3.4, 0)]),
         roll=-2.0 * lean + track(t, [(1.7, 0), (1.95, 18), (3.0, 18), (3.4, 0)]))
    about(folded(pose, u), u)
    return feet(pose, (0.0, 0.0), (0.06, 0.0), lean)


def mantis_dance(t):
    """To the left with one arm flung out, to the right with the other, a bow
    too deep to be meant, and then: come here. Come here."""
    u = t / DANCE_S
    side = track(t, [(0, 0), (0.6, 1), (1.05, 1), (1.75, -1), (2.2, -1), (2.7, 0), (4.8, 0)])
    bow = track(t, [(2.25, 0), (2.85, 1), (3.15, 1), (3.6, 0)])
    call = track(t, [(3.4, 0), (3.7, 1), (4.5, 1), (4.8, 0)])
    curl = track(t, [(3.75, 0), (3.92, 1), (4.08, 0), (4.25, 1), (4.42, 0)])
    lift_l, lift_r = pulse(t, 1.35, 0.42), pulse(t, 0.25, 0.30) + pulse(t, 2.45, 0.35)
    lean = 11.0 * side
    pose = {}
    _set(pose, HIPS, dx=-0.10 * side, dy=-0.10 * bow, dz=-0.05 * abs(side) - 0.10 * bow, pitch=-16.0 * bow + 4.0 * call, roll=lean, yaw=-10.0 * side)
    _set(pose, ABDOMEN, pitch=14.0 * bow + 5.0 * S(2 * u), roll=-1.6 * lean, yaw=16.0 * side)
    _set(pose, CHEST, pitch=-34.0 * bow + 7.0 * call + 2.0 * S(4 * u), roll=8.0 * side, yaw=-8.0 * side)
    _set(pose, HEAD, pitch=26.0 * bow - 8.0 * call, roll=-24.0 * side + 26.0 * call, yaw=16.0 * side - 10.0 * call)
    folded(pose, u, max(bow, max(0.0, -side)), max(bow, max(0.0, side), 0.78 * call), curl)
    about(pose, u, 1.3, 0.8 * bow + 0.35 * pulse(t, 4.0, 0.3))
    return feet(pose, (0.05 + 0.10 * lift_l, 0.24 * lift_l), (0.05 + 0.16 * lift_r, 0.20 * lift_r), lean)


def mantis_gait(t, period, mps, k):
    """High steps, its body rocking over each."""
    p = t / period
    duty = 0.60 - 0.10 * k
    travel = mps * period * duty
    lean = (7.0 - 3.0 * k) * S(p)
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, HIPS, dx=-0.05 * S(p), dz=-0.06 - 0.02 * k + 0.025 * C(2 * p), pitch=-4.0 - 8.0 * k, roll=lean, yaw=6.0 * S(p))
    _set(pose, ABDOMEN, pitch=4.0 + 6.0 * k + 4.0 * S(2 * p + 0.2), roll=-1.5 * lean, yaw=-10.0 * S(p + 0.1))
    _set(pose, CHEST, pitch=-4.0 - 10.0 * k + 5.0 * S(2 * p + 0.35), roll=0.7 * lean)
    _set(pose, HEAD, pitch=6.0 + 12.0 * k - 4.0 * S(2 * p + 0.35), roll=-1.7 * lean, yaw=-6.0 * S(p))
    about(folded(pose, p, 0.10 * k, 0.10 * k), p, 0.8, 0.10 * k)
    return feet(pose, *(U.step(p + ph, travel, duty, 0.26 - 0.06 * k) for ph in (0.0, 0.5)), lean)


def mantis_leap(t):
    """Up from both feet with its cases thrown open, and down again as if
    nothing had been there. The root stays."""
    f = t / LEAP_S
    up = track(f, [(0, 0), (0.14, 1), (0.66, 1), (0.94, 0)])
    tuck = track(f, [(0.10, 0), (0.40, 1), (0.60, 1), (0.88, 0)])
    pose = {}
    _set(pose, HIPS, dz=1.05 * 4.0 * f * (1.0 - f) - 0.10 * pulse(f, 0.0, 0.16) - 0.10 * pulse(f, 1.0, 0.16), pitch=track(f, [(0, -14), (0.2, -26), (0.7, 6), (1.0, -8)]))
    _set(pose, ABDOMEN, pitch=track(f, [(0, 0), (0.4, 22), (0.85, -10), (1.0, 0)]))
    _set(pose, CHEST, pitch=track(f, [(0, -10), (0.35, -20), (0.8, 6), (1.0, -4)]))
    _set(pose, HEAD, pitch=track(f, [(0, 10), (0.35, 30), (1.0, 6)]))
    for s, x in _sides():
        late = 0.0 if s == "L" else 14.0
        _set(pose, bone(s, "upperarm"), pitch=-30.0 * up + (62.0 - late) * tuck, roll=-x * 6.0 * tuck)
        _set(pose, bone(s, "forearm"), pitch=-8.0 * up - (78.0 - late) * tuck)
        _set(pose, bone(s, "hand"), pitch=-34.0 * up + 10.0 * tuck)
    return about(folded(pose, f, 0.7 * tuck, 0.7 * tuck), f, 1.0, tuck)


def mantis_hit(t):
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    pose = {}
    _set(pose, HIPS, dy=-0.06 * f, pitch=8.0 * f)
    _set(pose, CHEST, pitch=10.0 * f, roll=8.0 * f)
    _set(pose, HEAD, pitch=12.0 * f, yaw=20.0 * f)
    about(folded(pose, t / 0.6, 0.4 * f, 0.4 * f), t / 0.6, 0.5, 0.6 * f)
    return feet(pose, (0.0, 0.0), (0.06, 0.0))


def mantis_death(t):
    f = track(t, [(0.2, 0), (1.3, 1)])
    pose = {}
    _set(pose, HIPS, dy=-0.2 * f, pitch=84.0 * f, roll=10.0 * f)
    _set(pose, HEAD, pitch=24.0 * f)
    for s, x in _sides():
        _set(pose, bone(s, "upperarm"), pitch=50.0 * f)
        _set(pose, bone(s, "forearm"), pitch=-80.0 * f)
    return about(folded(pose, f, 0.3 * f, 0.1 * f), f, 0.4, 0.5 * f)


# ---------------------------------------------------------------- the butterfly

def wings(pose, lift=0.0, u=0.0, sway=0.0):
    """The wings that never opened, dragged behind it; lift: how far it gets
    them off the ground when it tries (1: as far as it ever will)."""
    for s, x in _sides():
        ph = 0.0 if s == "L" else 0.5
        _set(pose, f"Case_{s}", pitch=-22.0 * lift + sway * S(u + ph), roll=-x * 20.0 * lift, yaw=x * (0.8 * sway * S(u + ph + 0.2) - 6.0 * lift))
        _set(pose, f"Wing_{s}", pitch=-12.0 * lift + 0.8 * sway * S(u + ph + 0.25), roll=-x * 10.0 * lift)
    return pose


def hung(pose, u, held=1.0, much=1.0):
    """One arm hanging, the other held to its chest; the feelers drooping."""
    for s, x in _sides():
        near = held if s == "R" else 0.0
        _set(pose, f"UpperArm_{s}", pitch=-6.0 + 3.0 * much * S(u + (x > 0) * 0.4) + 8.0 * near, roll=x * 6.0 * near)
        _set(pose, f"Forearm_{s}", pitch=52.0 * near + 3.0 * much * S(u + 0.3), yaw=x * 52.0 * near)
        _set(pose, f"Claw_{s}", pitch=10.0 * near)
        _set(pose, f"ExtraArm_{s}", pitch=5.0 * much * S(u + 0.2 + (x > 0) * 0.3))
        _set(pose, f"ExtraFore_{s}", yaw=x * 8.0 * much * S(u + 0.6))
        _set(pose, f"Antenna1_{s}", pitch=-8.0 + 4.0 * much * S(u + (x > 0) * 0.35))
        _set(pose, f"Antenna2_{s}", pitch=-12.0 + 5.0 * much * S(u + 0.15 + (x > 0) * 0.35))
    return pose


ANKLE = 0.08
LAME = "R"                              # the leg it drags


def legs(pose, good, lame, trail=1.0):
    """Its good foot and the lame one, whose toes drag when it trails."""
    U.planted(_rig("butterfly"), pose, [f"{n}_L" for n in U.LEG], -0.05 + good[0], ANKLE + good[1])
    return U.planted(_rig("butterfly"), pose, [f"{n}_{LAME}" for n in U.LEG], -0.05 + lame[0], ANKLE + 0.05 * trail + lame[1], flat=1.0 - 0.75 * trail)


REST_S = 4.8


def butterfly_idle(t):
    """It stands and trembles. Once in each turn it tries to lift its wings."""
    u = t / REST_S
    tries = track(t, [(1.5, 0), (2.4, 1), (2.8, 0.85), (3.1, 0.9), (3.9, 0)])
    shiver = 0.5 * S(31 * u) + 0.4 * S(43 * u + 0.3)
    pose = {}
    _set(pose, "Pelvis", dx=-0.035, dz=-0.03 - 0.008 * S(2 * u), roll=-3.0)
    _set(pose, "Gaster", pitch=2.0 * S(2 * u + 0.2))
    _set(pose, "Spine", pitch=-9.0 + 2.0 * S(2 * u) + 7.0 * tries + 0.5 * shiver, roll=4.0)
    _set(pose, "Head", pitch=-14.0 + 12.0 * tries + 2.0 * S(2 * u + 0.2) + 0.6 * shiver, yaw=7.0 * S(u), roll=6.0)
    hung(pose, u, 1.0 - 0.3 * tries)
    wings(pose, 0.6 * tries + 0.04 * shiver * (0.4 + tries), u, 1.0)
    return legs(pose, (0.06, 0.0), (-0.10, 0.0), 0.5)


def butterfly_limp(t, period, mps):
    """The good leg steps and the other is pulled up to it: the body sinks
    towards the lame side and is heaved up again."""
    p = (t / period) % 1.0
    duty = 0.62
    travel = mps * period * duty
    good = U.step(p, travel, duty, 0.09)
    # The lame one stands while the good one steps, and slides after it.
    q = (p - 0.55) % 1.0
    lame = (mps * period * (0.27 - q), 0.0) if q < 0.54 else (mps * period * (-0.27 + 0.54 * ((q - 0.54) / 0.46) ** 0.8), 0.0)
    sink = track(p, [(0.0, 0.2), (0.30, 0.0), (0.60, 0.4), (0.80, 1.0), (1.0, 0.2)])
    pose = {}
    _set(pose, "Bip01", dy=mps * t)
    _set(pose, "Pelvis", dx=-0.045 + 0.085 * sink, dz=-0.03 - 0.075 * sink, roll=-3.0 + 9.0 * sink, yaw=6.0 * C(p))
    _set(pose, "Gaster", pitch=3.0 * S(2 * p), roll=-5.0 * sink)
    _set(pose, "Spine", pitch=-12.0 - 7.0 * sink, roll=2.0 - 7.0 * sink, yaw=-5.0 * C(p))
    _set(pose, "Head", pitch=-12.0 - 7.0 * sink + 3.0 * S(p), roll=4.0, yaw=4.0 * S(p))
    hung(pose, p, 1.0, 1.6)
    wings(pose, 0.0, p, 3.0)
    return legs(pose, (0.04 + good[0], good[1]), (-0.08 + lame[0], 0.0))


def butterfly_hit(t):
    f = track(t, [(0, 0), (0.15, 1), (0.6, 0)])
    pose = {}
    _set(pose, "Pelvis", dz=-0.03 - 0.05 * f)
    _set(pose, "Spine", pitch=-9.0 - 14.0 * f)
    _set(pose, "Head", pitch=-14.0 - 12.0 * f)
    wings(hung(pose, 0.0), 0.3 * f)
    return legs(pose, (0.06, 0.0), (-0.10, 0.0), 0.5)


def last_strokes(t):
    """How far its wings are open as it tries, once and again, on the strokes
    of its last sound but the one that folds them: each time less, and never
    quite let down in between."""
    keys = [(0.20, 0.0)]
    strokes = gen_audio.LAST_STROKES[:-1]
    for k, (at, _, _, much) in enumerate(strokes):
        full = 2.1 * (much / strokes[0][3]) ** 0.8
        until = strokes[k + 1][0] if k + 1 < len(strokes) else at + 1.1
        keys += [(at + 0.08, full), (at + 0.08 + 0.62 * (until - at - 0.08), 0.22 * full)]
    return track(t, keys + [(gen_audio.LAST_STROKES[-1][0], 0.0)])


def butterfly_death(t):
    """The last effort before the final breath: it looks up, and its wings open
    farther than they ever would, and again, and again, each time less, while
    its knees give way. Then it folds down over them, the wings coming down on
    it, and is still."""
    effort = last_strokes(t)
    rise = track(t, [(0.0, 0), (0.75, 1), (1.5, 1), (2.9, 0)])
    down = track(t, [(1.35, 0), (2.60, 1)])                     # to its knees
    lie = track(t, [(2.75, 0), (4.30, 1)])                      # and over them
    pose = {}
    _set(pose, "Pelvis", dy=0.04 * down - 0.08 * lie, dz=0.02 * rise - 0.44 * down - 0.10 * lie, pitch=-10.0 * down - 34.0 * lie)
    _set(pose, "Gaster", pitch=6.0 * down - 8.0 * lie)
    _set(pose, "Spine", pitch=-9.0 + 10.0 * rise + 3.5 * effort - 21.0 * lie, roll=4.0 * (1.0 - lie))
    _set(pose, "Head", pitch=-14.0 + 28.0 * rise + 5.0 * effort - 12.0 * lie, yaw=16.0 * lie, roll=6.0 + 8.0 * lie)
    hung(pose, 0.0, (1.0 - 0.8 * rise) * (1.0 - lie), 0.0)
    for s, x in _sides():
        a = pose[f"UpperArm_{s}"]
        _set(pose, f"UpperArm_{s}", pitch=a[3] - (4.0 if s == "L" else 12.0) * lie, roll=a[4] + x * 14.0 * lie)
        b = pose[f"Forearm_{s}"]
        _set(pose, f"Forearm_{s}", pitch=b[3] - 36.0 * lie, yaw=b[5])
        _set(pose, f"ExtraArm_{s}", pitch=-24.0 * lie)
        _set(pose, f"ExtraFore_{s}", pitch=-20.0 * lie)
        _set(pose, f"Antenna1_{s}", pitch=-8.0 + 18.0 * rise + 88.0 * lie, yaw=-x * 14.0 * lie)
        _set(pose, f"Antenna2_{s}", pitch=-12.0 + 84.0 * lie)
        _set(pose, f"Thigh_{s}", pitch=40.0 * down + 52.0 * lie, roll=x * 5.0 * lie)
        _set(pose, f"Shin_{s}", pitch=-96.0 * down - 14.0 * lie)
        _set(pose, f"Foot_{s}", pitch=-40.0 * down - 34.0 * lie)
        lift = effort * (1.0 - lie)
        _set(pose, f"Case_{s}", pitch=-22.0 * lift + 34.0 * lie, roll=-x * (20.0 * lift - 4.0 * lie), yaw=-x * (6.0 * lift - 6.0 * lie))
        _set(pose, f"Wing_{s}", pitch=-12.0 * lift + 42.0 * lie, roll=-x * 10.0 * lift, yaw=-x * 6.0 * lie)
    return pose


# ---------------------------------------------------------------- their groups

LIGHT = {"mantis": ("pinky", "ring", "middle", "pointer"), "butterfly": ("Antenna", "Case", "Wing", "Extra")}


def poses(kind):
    """[(group, seconds, pose of t)]: on the ground, but for the leap, which only
    never goes under it."""
    sk, light = _rig(kind), LIGHT[kind]
    root = HIPS if kind == "mantis" else "Pelvis"
    walk_mps, run_mps = speeds(kind)

    def stand(f, lift_only=False):
        return lambda t: G.grounded(kind, sk, f(t), root, lift_only, light)
    if kind == "mantis":
        return [("idle", IDLE_S, stand(mantis_idle)),
                ("walkforward", 0.66, stand(lambda t: mantis_gait(t, 0.66, walk_mps, 0.0))),
                ("runforward", 0.40, stand(lambda t: mantis_gait(t, 0.40, run_mps, 1.0))),
                ("attack1", 1.1, stand(mantis_idle)),
                ("dance", DANCE_S, stand(mantis_dance)),
                ("leap", LEAP_S, stand(mantis_leap, True)),
                ("hit1", 0.6, stand(mantis_hit)),
                ("death1", 1.8, stand(mantis_death))]
    return [("idle", REST_S, stand(butterfly_idle)),
            ("walkforward", 1.7, stand(lambda t: butterfly_limp(t, 1.7, walk_mps))),
            ("runforward", 1.7, stand(lambda t: butterfly_limp(t, 1.7, run_mps))),
            ("attack1", 1.1, stand(butterfly_idle)),
            ("hit1", 0.6, stand(butterfly_hit)),
            ("death1", DEATH_S, stand(butterfly_death))]


def clips(kind):
    return [rigkit.Clip(name, seconds, pose, events={"hit": G.ATTACK_HIT} if name == "attack1" else None) for name, seconds, pose in poses(kind)]


def meshes(units_per_metre):
    files = {}
    for kind in SKELETONS:
        files.update(G.dressed(kind, 0, skeleton(kind), clips(kind), units_per_metre, MODEL[kind], "tools/gen_harmless.py"))
    return files


def records(units_per_metre, esm3):
    """The CREA records. The mantis has the health of a thing that is never
    hurt; scripts/datum/bystander.lua refuses every blow all the same."""
    lo, hi = G.CREATURE_WALK_UNITS
    out = []
    for kind, model in MODEL.items():
        speed = int((speeds(kind)[0] * units_per_metre - lo) / (hi - lo) * 100.0 + 0.5)
        out.append(esm3.crea(model, f"datum/{model}.dae", attributes=(60, 10, 30, 50, speed, 60, 10, 30), health=int(numbers(kind).get("creatureHealth", 100)),
                             fatigue=200, combat=0, attack=(0, 0), scale=1.0))
    return out


def verify():
    problems = []
    for kind in SKELETONS:
        sk, cs = skeleton(kind), clips(kind)
        bad = G.contract(sk, cs, speeds(kind), hunts=False) + G.bones_there(kind, sk)
        if kind == "mantis":
            masked = K.MASKED | {"groin"}
            bad += [f"{b} is not a bone the leap's masks take" for b, _, _ in sk.bones[1:] if b.replace("_", " ") not in masked]
            for name in ("leap", "dance"):
                c = next((c for c in cs if c.name == name), None)
                if not c or any("Bip01" in c.pose(c.duration * k / 10) for k in range(11)):
                    bad.append(f"{name} is missing or moves the root")
        problems += [f"{kind}: {p}" for p in bad]
    return problems
