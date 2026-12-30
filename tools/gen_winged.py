"""Generated crooked-winged mutant (C2.4, asset A09): a rigged, animated COLLADA creature.

Mission 3's second creature (specs/quarry.md#crooked-winged-mutants): a
mutant descended from a wasp-like winged insect, man-sized and upright like
the ant, groundbound like every creature in the campaign. The Waking twisted
its two pairs of wings until they cannot fly: each forewing bends sharply at
a crook and hangs down, torn, and the hind wings droop behind. It walks and
climbs as the ant does, and it has the ant's bones under the same names, so
its gait, attack, hit and death follow gen_creature.py's poses, with
different proportions and a body of its own, in three looks that
tools/gen_bugs.py sculpts: a domed thorax, a narrow waist, a long banded
abdomen ending in a sting, huge compound eyes and hooked forearms.

The wings are its threat cue. Their bones carry the biped arm names
(bip01_l_clavicle down to bip01_l_hand: see fore_wing below), so the
`rattle` group, a failed take-off with the wings buzzing, plays on the wings
alone (blend mask LeftArm + RightArm) while the creature keeps walking or
running. The attack's wind-up rattles them too. The sound is
tools/gen_audio.py's wing rattle, played by scripts/datum/creature.lua.

Animation groups: idle, walkforward, walkback, runforward, attack1 (with an
"attack1: hit" key), hit1, death1 and rattle. Root motion as the ant's: the
fixture's patrol speed and the mean pursuit speed.

Called by tools/gen_valley.py, like the ant.
"""
import rigkit
import gen_creature as G

MODEL_ID = "ds_winged_mutant"
SPECIES = "winged-mutant"
KIND = "wasp"                                  # tools/bugs/wasp.json
SCALES = (1.0, 1.04, 0.95)                     # the size of each look
PREVIEW_COLOURS = {"band": (150, 112, 40), "dark": (40, 34, 30), "wing": (128, 108, 80), "horn": (52, 34, 26),
                   "soft": (150, 128, 98), "hair": (128, 108, 78), "eye": (40, 26, 24)}
RATTLE_HZ = 7.5      # the wings' buzz in the animation (four keys a beat at 30 fps)


# ---------------------------------------------------------------- skeleton (metres, facing +Y, feet at 0)

_sides = G._sides


def clavicle(s):
    return f"bip01_{s.lower()}_clavicle"


# For COLLADA, OpenMW 0.51 sorts animation channels into its blend masks by
# bone name, not by hierarchy (components/resource/keyframemanager.cpp,
# belongsToLeftUpperExtremity): only the biped arm names count as an arm, in
# lower case, once the engine has read the underscores as spaces. So the
# wings borrow them: the forewing as the upper arm, its crooked outer panel
# as the forearm, the hind wing as the hand.
ENGINE_ARM_BONES = tuple(f"bip01 {s} {b}" for s in "lr" for b in ("clavicle", "upperarm", "forearm", "hand"))


def fore_wing(s):
    return f"bip01_{s.lower()}_upperarm"


def crook_wing(s):
    return f"bip01_{s.lower()}_forearm"


def hind_wing(s):
    return f"bip01_{s.lower()}_hand"


def skeleton():
    b = [("Bip01", None, (0.0, 0.0, 0.0)),
         ("Pelvis", "Bip01", (0.0, -0.02, 1.02)),
         ("Gaster", "Pelvis", (0.0, -0.10, 1.00))]
    for s, x in _sides():
        b += [(f"Thigh_{s}", "Pelvis", (0.12 * x, 0.0, 1.02)),
              (f"Shin_{s}", f"Thigh_{s}", (0.18 * x, 0.14, 0.58)),
              (f"Foot_{s}", f"Shin_{s}", (0.16 * x, -0.06, 0.10))]
    b += [("Spine", "Pelvis", (0.0, 0.02, 1.12)),
          ("Neck", "Spine", (0.0, 0.14, 1.62)),
          ("Head", "Neck", (0.0, 0.18, 1.70))]
    for s, x in _sides():
        b += [(f"Mandible_{s}", "Head", (0.05 * x, 0.33, 1.66)),
              (f"Antenna1_{s}", "Head", (0.05 * x, 0.31, 1.84)),
              (f"Antenna2_{s}", f"Antenna1_{s}", (0.12 * x, 0.40, 1.96)),
              (f"UpperArm_{s}", "Spine", (0.18 * x, 0.14, 1.50)),
              (f"Forearm_{s}", f"UpperArm_{s}", (0.27 * x, 0.18, 1.20)),
              (f"Claw_{s}", f"Forearm_{s}", (0.26 * x, 0.44, 1.30)),
              (f"ExtraArm_{s}", "Spine", (0.15 * x, 0.04, 1.24)),
              (f"ExtraFore_{s}", f"ExtraArm_{s}", (0.30 * x, 0.08, 1.08)),
              (clavicle(s), "Spine", (0.08 * x, -0.14, 1.52)),
              (fore_wing(s), clavicle(s), (0.08 * x, -0.14, 1.52)),
              (crook_wing(s), fore_wing(s), (0.46 * x, -0.32, 1.40)),
              (hind_wing(s), clavicle(s), (0.07 * x, -0.17, 1.42))]
    return rigkit.Skeleton(b)


def parts(look=0):
    return G.worn(KIND, look)


# ---------------------------------------------------------------- animation

S, C, track, pulse, _set = G.S, G.C, G.track, G.pulse, G._set


def wings(pose, lift=0.0, spread=0.0, crook=0.0, hind=0.0, buzz=0.0, t=0.0):
    """The wings' pose on top of a body pose. lift raises the forewings (degrees),
    spread sweeps them out and back, crook flexes the bent outer panel, hind
    lifts the hind wings; buzz is the rattle's amplitude (degrees) at time t."""
    v = S(RATTLE_HZ * t + 0.125) * buzz
    w = S(RATTLE_HZ * t + 0.625) * buzz
    for s, x in _sides():
        _set(pose, clavicle(s))
        _set(pose, fore_wing(s), roll=-x * (lift + v), yaw=-x * spread, pitch=0.4 * v)
        _set(pose, crook_wing(s), roll=-x * (crook + 1.4 * w), pitch=0.6 * w)
        _set(pose, hind_wing(s), roll=-x * (hind + 0.8 * w), yaw=-x * 0.5 * spread)
    return pose


def idle(t):
    pose = G.idle(t)
    p = t / 2.4
    twitch = pulse(t, 0.9, 0.08)
    return wings(pose, lift=-8.0 + 3.0 * S(p) + 14.0 * twitch, crook=-4.0, hind=-6.0, buzz=10.0 * twitch, t=t)


def walk(t, mps=2.0):
    pose = G.walk(t, mps)
    return wings(pose, lift=-10.0 + 3.0 * S(2.0 * t), crook=-6.0 + 4.0 * S(2.0 * t + 0.3), hind=-8.0)


def run(t, mps=4.25):
    pose = G.run(t, mps)
    p = t / 0.6
    return wings(pose, lift=-4.0 + 6.0 * S(2.0 * p), spread=6.0, crook=-10.0 + 8.0 * S(2.0 * p + 0.3),
                 hind=-2.0 + 4.0 * S(2.0 * p))


ATTACK_HIT = G.ATTACK_HIT


def attack(t):
    """The ant's lunge, the wings raised and rattling through the wind-up."""
    pose = G.attack(t)
    up = track(t, [(0, 0), (0.12, 1), (0.5, 1), (0.7, 0.3), (1.1, 0)])
    return wings(pose, lift=-8.0 + 58.0 * up, spread=20.0 * up, crook=-6.0 + 24.0 * up, hind=-6.0 + 30.0 * up,
                 buzz=22.0 * track(t, [(0, 0), (0.08, 1), (0.5, 1), (0.6, 0)]), t=t)


def hit(t):
    pose = G.hit(t)
    f = track(t, [(0, 0), (0.12, 1), (0.6, 0)])
    return wings(pose, lift=-8.0 + 30.0 * f, spread=-10.0 * f, crook=20.0 * f, hind=-6.0 + 20.0 * f,
                 buzz=12.0 * f, t=t)


def death(t):
    pose = G.death(t)
    f = track(t, [(0.2, 0), (1.1, 1)])
    return wings(pose, lift=-8.0 + 40.0 * f, spread=25.0 * f, crook=40.0 * f, hind=20.0 * f,
                 buzz=16.0 * track(t, [(0, 0), (0.2, 1), (1.0, 0)]), t=t)


RATTLE_SECONDS = 0.8


def rattle(t):
    """A failed take-off: the wings jerk up, buzz and drop back. Played with the
    arm blend mask, so only the bones under the clavicles take it."""
    up = track(t, [(0, 0), (0.10, 1), (0.6, 1), (RATTLE_SECONDS, 0)])
    return wings(G.idle(t), lift=-8.0 + 62.0 * up, spread=24.0 * up, crook=-6.0 + 30.0 * up,
                 hind=-6.0 + 34.0 * up, buzz=26.0 * track(t, [(0, 0), (0.06, 1), (0.65, 1), (RATTLE_SECONDS, 0)]),
                 t=t)


def clips(fx):
    walk_mps, run_mps = G.gait_speeds(fx, SPECIES)
    return [rigkit.Clip("idle", 2.4, idle),
            rigkit.Clip("walkforward", 1.0, lambda t: walk(t, walk_mps)),
            G.backwards(walk, 1.0),
            rigkit.Clip("runforward", 0.6, lambda t: run(t, run_mps)),
            rigkit.Clip("attack1", 1.1, attack, events={"hit": ATTACK_HIT}),
            rigkit.Clip("hit1", 0.6, hit),
            rigkit.Clip("death1", 1.8, death),
            rigkit.Clip("rattle", RATTLE_SECONDS, rattle)]


def meshes(units_per_metre, fx):
    files = {}
    for look in range(len(G.LOOKS)):
        files.update(G.dressed(KIND, look, skeleton(), clips(fx), units_per_metre, MODEL_ID, "tools/gen_winged.py"))
    return files


def records(fx, units_per_metre, esm3):
    """The CREA records, as the ant's (gen_creature.records) with this kind's numbers."""
    return G.records(fx, units_per_metre, esm3, SPECIES, MODEL_ID, SCALES)


def preview_sheet(png):
    """Development aid: bind pose and key frames, the rattle at its height."""
    sk, ps = skeleton(), parts()
    frames = [({}, 30.0), ({}, 150.0), (walk(0.25), 90.0), (run(0.15), 90.0), (attack(0.30), 60.0),
              (attack(ATTACK_HIT), 60.0), (rattle(0.35), 150.0), (death(1.8), 60.0)]
    tiles = [rigkit.preview(sk, ps, pose, PREVIEW_COLOURS, view_yaw=yaw) for pose, yaw in frames]
    rows = [b"".join(tile[r] for tile in tiles) for r in range(len(tiles[0]))]
    return png(len(rows[0]) // 3, len(rows), rows)


REQUIRED_GROUPS = G.REQUIRED_GROUPS + ("rattle",)
WING_BONES = tuple(f(s) for s, _ in _sides() for f in (fore_wing, crook_wing, hind_wing))


def verify(fx):
    """The ant's animation contract, the rattle group, and every wing bone
    an arm bone to the engine and under a clavicle (the arm blend masks the
    rattle plays on)."""
    problems = []
    sk = skeleton()
    if sk.bones[0][0] != "Bip01":
        problems.append("root bone is not Bip01")
    cs = {c.name: c for c in clips(fx)}
    problems += [f"missing group {g}" for g in REQUIRED_GROUPS if g not in cs]
    hit_t = cs["attack1"].events.get("hit") if "attack1" in cs else None
    if hit_t is None or not 0.0 < hit_t < cs["attack1"].duration:
        problems.append("attack1 has no hit key inside it")
    for name, mps in zip(("walkforward", "runforward", "walkback"), G.gait_speeds(fx, SPECIES) + (-G.BACK_MPS,)):
        c = cs.get(name)
        if c:
            moved = c.pose(c.duration)["Bip01"][1] - c.pose(0.0)["Bip01"][1]
            if abs(moved / c.duration - mps) > 1e-9:
                problems.append(f"{name} root motion {moved / c.duration} m/s, expected {mps}")
    for bone in WING_BONES + tuple(clavicle(s) for s, _ in _sides()):
        if bone.replace("_", " ") not in ENGINE_ARM_BONES:
            problems.append(f"{bone} is not an arm bone name the engine masks")
    for bone in WING_BONES:
        side = bone.split("_")[1].upper()
        b = sk.parent.get(bone)
        while b and b != clavicle(side):
            b = sk.parent.get(b)
        if b != clavicle(side):
            problems.append(f"{bone} is not under {clavicle(side)}")
    return problems


if __name__ == "__main__":
    # Development aid: python3 tools/gen_winged.py SHEET.png writes the model sheet.
    import sys
    import gen_valley
    with open(sys.argv[1], "wb") as f:
        f.write(preview_sheet(gen_valley.png))
