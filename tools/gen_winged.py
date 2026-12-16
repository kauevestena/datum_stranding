"""Generated crooked-winged mutant (C2.4, asset A09): a rigged, animated COLLADA creature.

Mission 3's second creature (specs/quarry.md#crooked-winged-mutants): a
mutant descended from a wasp-like winged insect, man-sized and upright like
the ant, groundbound like every creature in the campaign. The Waking twisted
its two pairs of wings until they cannot fly: each forewing bends sharply at
a crook and hangs down, torn, and the hind wings droop behind. It walks and
climbs as the ant does, and it has the ant's bones under the same names, so
its gait, attack, hit and death follow gen_creature.py's poses, with
different proportions and a body of its own: a domed thorax, a narrow
waist, a long banded abdomen ending in a sting, huge compound eyes and
hooked raptorial forearms.

The wings are its threat cue. Their bones carry the biped arm names
(bip01_l_clavicle down to bip01_l_hand: see fore_wing below), so the
`rattle` group, a failed take-off with the wings buzzing, plays on the wings
alone (blend mask LeftArm + RightArm) while the creature keeps walking or
running. The attack's wind-up rattles them too. The sound is
tools/gen_audio.py's wing rattle, played by scripts/datum/creature.lua.

Animation groups: idle, walkforward, runforward, attack1 (with an
"attack1: hit" key), hit1, death1 and rattle. Root motion as the ant's: the
fixture's patrol speed and the mean pursuit speed.

Called by tools/gen_valley.py, like the ant.
"""
import meshkit as mk
import rigkit
import gen_creature as G
from procnoise import fbm, smoothstep, value_noise

SEED = 5323
MODEL_ID = "ds_winged_mutant"
# Its own carapace and wings; the ant's dark chitin for the abdomen's bands,
# its membrane for the joints and its eyes.
OWN = ["carapace", "wing"]
SHARED = {"chitin": G.tex_path("chitin"), "membrane": G.tex_path("membrane"), "eye": G.tex_path("eye")}
PREVIEW_COLOURS = {"carapace": (96, 84, 46), "wing": (150, 128, 92), "chitin": (52, 40, 34),
                   "membrane": (150, 132, 96), "eye": (24, 22, 26)}
RATTLE_HZ = 7.5      # the wings' buzz in the animation (four keys a beat at 30 fps)


def tex_path(mat):
    return f"textures/datum/winged_{mat}.png" if mat in OWN else SHARED[mat]


def model_path():
    return f"datum/{MODEL_ID}.dae"


# ---------------------------------------------------------------- textures

def material_rgb(mat, u, v):
    s = SEED + 131 * (OWN.index(mat) + 1)
    base = fbm(u * 6.0, v * 6.0, s, 5, period=6) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 5, 64)
    if mat == "carapace":
        # Dull olive bronze, pitted, with a faint oily sheen and dark scars.
        pit = smoothstep(0.80, 0.95, value_noise(u * 24.0, v * 24.0, s + 9, 24))
        scar = smoothstep(0.965, 0.995, 1.0 - abs(fbm(u * 5.0, v * 5.0, s + 7, 4, period=5)))
        sheen = smoothstep(0.62, 0.9, base) * 0.06
        g = 0.16 + 0.10 * base + 0.03 * fine + sheen - 0.07 * pit
        k = 1.0 - 0.6 * scar
        return g * 1.15 * k, g * 1.0 * k, g * 0.48 * k
    # wing: a dull, smoky amber membrane with a dark network of veins and
    # pale, frayed patches where it has worn through.
    vein = smoothstep(0.90, 0.985, 1.0 - abs(fbm(u * 7.0, v * 2.5, s + 3, 3, period=7)))
    cell = smoothstep(0.92, 0.99, 1.0 - abs(fbm(u * 18.0, v * 18.0, s + 11, 2, period=18)))
    worn = smoothstep(0.70, 0.85, fbm(u * 3.0, v * 3.0, s + 17, 3, period=3) * 0.5 + 0.5)
    g = 0.36 + 0.10 * base + 0.04 * fine + 0.18 * worn
    d = max(vein, 0.6 * cell)
    return g * 1.05 * (1 - 0.75 * d), g * 0.88 * (1 - 0.75 * d), g * 0.60 * (1 - 0.7 * d)


def textures(png, size=128):
    out = {}
    for mat in OWN:
        rows = []
        for py in range(size):
            row = bytearray()
            for px in range(size):
                r, g, b = material_rgb(mat, px / size, py / size)
                row += bytes(max(0, min(255, int(c * 255))) for c in (r, g, b))
            rows.append(row)
        out[tex_path(mat)] = png(size, size, rows)
    return out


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


# ---------------------------------------------------------------- geometry

segment, chain, cone, ellipsoid = G.segment, G.chain, G.cone, G.ellipsoid


def panel(m, mat, pts):
    """A thin membrane: a fan over the outline pts, drawn on both sides."""
    c = tuple(sum(p[i] for p in pts) / len(pts) for i in range(3))
    for k in range(len(pts)):
        a, b = pts[k], pts[(k + 1) % len(pts)]
        G._tri(m, mat, c, a, b)
        G._tri(m, mat, c, b, a)


def parts():
    """[(bone, Mesh)] in the bind pose."""
    out = []

    def part(bone):
        m = mk.Mesh()
        out.append((bone, m))
        return m

    m = part("Pelvis")
    ellipsoid(m, "carapace", (0.0, -0.04, 1.03), (0.10, 0.08, 0.07), sub=1, rough=0.15, seed=21)
    segment(m, "chitin", (0.0, -0.06, 1.02), (0.0, -0.13, 0.98), 0.035, 0.03, sides=6)       # the waist
    for _, x in _sides():
        ellipsoid(m, "membrane", (0.12 * x, 0.0, 1.02), (0.065, 0.065, 0.065), sub=1, seed=22)

    m = part("Gaster")
    # The long abdomen hangs down and back in banded segments, to the sting.
    rings = [((0.0, -0.17, 0.95), (0.15, 0.13, 0.12)), ((0.0, -0.27, 0.86), (0.17, 0.15, 0.14)),
             ((0.0, -0.35, 0.74), (0.16, 0.14, 0.13)), ((0.0, -0.40, 0.62), (0.13, 0.12, 0.11)),
             ((0.0, -0.43, 0.52), (0.09, 0.08, 0.08))]
    for k, (c, r) in enumerate(rings):
        ellipsoid(m, "carapace" if k % 2 == 0 else "chitin", c, r, tilt=-35.0, sub=2, rough=0.08, seed=23 + k)
    cone(m, "chitin", (0.0, -0.45, 0.46), (0.0, -0.47, 0.32), 0.03, sides=5)                 # the sting

    m = part("Spine")
    ellipsoid(m, "carapace", (0.0, 0.02, 1.36), (0.17, 0.19, 0.23), tilt=8.0, sub=2, rough=0.10, seed=31)
    ellipsoid(m, "carapace", (0.0, 0.07, 1.54), (0.20, 0.16, 0.09), sub=2, rough=0.10, seed=32)  # collar
    ellipsoid(m, "carapace", (0.0, -0.10, 1.50), (0.13, 0.10, 0.08), sub=1, rough=0.15, seed=33)  # scutum
    ellipsoid(m, "membrane", (0.0, 0.02, 1.36), (0.162, 0.18, 0.22), tilt=8.0, sub=2, seed=34)
    for _, x in _sides():
        ellipsoid(m, "membrane", (0.18 * x, 0.14, 1.50), (0.055, 0.055, 0.055), sub=1, seed=35)
        ellipsoid(m, "membrane", (0.15 * x, 0.04, 1.24), (0.045, 0.045, 0.045), sub=1, seed=36)
        ellipsoid(m, "chitin", (0.08 * x, -0.14, 1.52), (0.05, 0.05, 0.05), sub=1, rough=0.2, seed=37)  # wing socket

    m = part("Neck")
    segment(m, "membrane", (0.0, 0.10, 1.56), (0.0, 0.18, 1.70), 0.05, 0.045, sides=7)

    m = part("Head")
    ellipsoid(m, "carapace", (0.0, 0.25, 1.75), (0.13, 0.11, 0.12), sub=2, rough=0.08, seed=41)
    ellipsoid(m, "carapace", (0.0, 0.33, 1.69), (0.07, 0.05, 0.06), sub=1, seed=42)              # face plate
    for _, x in _sides():
        ellipsoid(m, "eye", (0.10 * x, 0.27, 1.77), (0.055, 0.085, 0.10), sub=2, seed=43)       # compound eyes
    for k in range(3):
        ellipsoid(m, "eye", ((k - 1) * 0.025, 0.27, 1.865), (0.012, 0.012, 0.012), sub=1, seed=44)  # ocelli

    for s, x in _sides():
        m = part(f"Mandible_{s}")
        chain(m, "chitin", [(0.05 * x, 0.33, 1.66), (0.07 * x, 0.40, 1.63), (0.02 * x, 0.44, 1.62)],
              [0.024, 0.016, 0.005], sides=5)

        m = part(f"Antenna1_{s}")
        segment(m, "chitin", (0.05 * x, 0.31, 1.84), (0.12 * x, 0.40, 1.96), 0.013, 0.011, sides=5)
        m = part(f"Antenna2_{s}")
        chain(m, "chitin", [(0.12 * x, 0.40, 1.96), (0.18 * x, 0.50, 1.93), (0.22 * x, 0.58, 1.86)],
              [0.011, 0.009, 0.006], sides=5)

        m = part(f"UpperArm_{s}")
        segment(m, "carapace", (0.18 * x, 0.14, 1.50), (0.27 * x, 0.18, 1.20), 0.045, 0.036)
        m = part(f"Forearm_{s}")
        ellipsoid(m, "membrane", (0.27 * x, 0.18, 1.20), (0.04, 0.04, 0.04), sub=1, seed=45)
        # Raptorial: the forearm folds forward and up, spined on its inner edge.
        segment(m, "carapace", (0.27 * x, 0.18, 1.20), (0.26 * x, 0.44, 1.30), 0.038, 0.028)
        for k in range(4):
            t = 0.2 + 0.2 * k
            p = (0.27 * x - 0.01 * x * t, 0.18 + 0.26 * t, 1.20 + 0.10 * t)
            cone(m, "chitin", (p[0] - 0.02 * x, p[1], p[2]), (p[0] - 0.06 * x, p[1] + 0.01, p[2] - 0.03), 0.01, 4)
        m = part(f"Claw_{s}")
        chain(m, "chitin", [(0.26 * x, 0.44, 1.30), (0.25 * x, 0.55, 1.25), (0.23 * x, 0.60, 1.14),
                            (0.22 * x, 0.57, 1.06)], [0.026, 0.018, 0.010, 0.003], sides=5)

        m = part(f"ExtraArm_{s}")
        segment(m, "carapace", (0.15 * x, 0.04, 1.24), (0.30 * x, 0.08, 1.08), 0.026, 0.02, sides=6)
        m = part(f"ExtraFore_{s}")
        chain(m, "chitin", [(0.30 * x, 0.08, 1.08), (0.34 * x, 0.12, 0.86), (0.33 * x, 0.18, 0.74)],
              [0.02, 0.013, 0.004], sides=5)

        m = part(f"Thigh_{s}")
        segment(m, "carapace", (0.12 * x, 0.0, 1.02), (0.18 * x, 0.14, 0.58), 0.058, 0.04)
        m = part(f"Shin_{s}")
        ellipsoid(m, "membrane", (0.18 * x, 0.14, 0.58), (0.048, 0.048, 0.048), sub=1, seed=46)
        segment(m, "carapace", (0.18 * x, 0.14, 0.58), (0.16 * x, -0.06, 0.10), 0.04, 0.026)
        for k in range(3):
            p = (0.17 * x, 0.08 - 0.06 * k, 0.44 - 0.11 * k)
            cone(m, "chitin", (p[0], p[1] - 0.02, p[2]), (p[0], p[1] - 0.08, p[2] + 0.02), 0.01, 4)
        m = part(f"Foot_{s}")
        chain(m, "chitin", [(0.16 * x, -0.06, 0.10), (0.16 * x, 0.04, 0.035), (0.17 * x, 0.16, 0.012),
                            (0.17 * x, 0.22, 0.006)], [0.026, 0.02, 0.014, 0.006], sides=6)
        cone(m, "chitin", (0.16 * x, -0.08, 0.08), (0.16 * x, -0.15, 0.006), 0.012, 4)        # heel spur

        # The wings, crooked: the forewing's inner panel out to the crook,
        # then its outer panel bent down, torn; the hind wing drooping behind.
        m = part(fore_wing(s))
        panel(m, "wing", [(0.08 * x, -0.14, 1.52), (0.20 * x, -0.13, 1.60), (0.34 * x, -0.20, 1.58),
                          (0.46 * x, -0.32, 1.40), (0.30 * x, -0.32, 1.30), (0.16 * x, -0.22, 1.38)])
        chain(m, "chitin", [(0.08 * x, -0.14, 1.52), (0.20 * x, -0.13, 1.60), (0.34 * x, -0.20, 1.58),
                            (0.46 * x, -0.32, 1.40)], [0.014, 0.011, 0.009, 0.008], sides=4)
        m = part(crook_wing(s))
        panel(m, "wing", [(0.46 * x, -0.32, 1.40), (0.55 * x, -0.27, 1.26), (0.53 * x, -0.33, 1.10),
                          (0.56 * x, -0.30, 0.96), (0.48 * x, -0.36, 0.90), (0.44 * x, -0.42, 1.04),
                          (0.40 * x, -0.38, 1.18)])
        chain(m, "chitin", [(0.46 * x, -0.32, 1.40), (0.55 * x, -0.27, 1.26), (0.53 * x, -0.33, 1.10),
                            (0.56 * x, -0.30, 0.96)], [0.009, 0.008, 0.007, 0.004], sides=4)
        ellipsoid(m, "chitin", (0.46 * x, -0.32, 1.40), (0.022, 0.022, 0.022), sub=1, seed=47)  # the crook
        m = part(hind_wing(s))
        panel(m, "wing", [(0.07 * x, -0.17, 1.42), (0.22 * x, -0.26, 1.36), (0.32 * x, -0.40, 1.14),
                          (0.24 * x, -0.44, 0.98), (0.16 * x, -0.36, 1.06), (0.10 * x, -0.28, 1.24)])
        chain(m, "chitin", [(0.07 * x, -0.17, 1.42), (0.22 * x, -0.26, 1.36), (0.32 * x, -0.40, 1.14)],
              [0.010, 0.008, 0.005], sides=4)
    return out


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
    walk_mps, run_mps = G.gait_speeds(fx)
    return [rigkit.Clip("idle", 2.4, idle),
            rigkit.Clip("walkforward", 1.0, lambda t: walk(t, walk_mps)),
            rigkit.Clip("runforward", 0.6, lambda t: run(t, run_mps)),
            rigkit.Clip("attack1", 1.1, attack, events={"hit": ATTACK_HIT}),
            rigkit.Clip("hit1", 0.6, hit),
            rigkit.Clip("death1", 1.8, death),
            rigkit.Clip("rattle", RATTLE_SECONDS, rattle)]


COLLISION_BOX = ((-0.30, -0.30, 0.0), (0.30, 0.30, 1.95))


def meshes(units_per_metre, fx):
    mats = {m: tex_path(m) for m in PREVIEW_COLOURS}
    dae = rigkit.collada(skeleton(), parts(), clips(fx), mats, units_per_metre, MODEL_ID, COLLISION_BOX,
                         "tools/gen_winged.py")
    return {f"meshes/{model_path()}": dae,
            f"meshes/datum/{MODEL_ID}.txt": rigkit.text_keys(clips(fx))}


def record(fx, units_per_metre, esm3):
    """The CREA record, as the ant's (gen_creature.record): the default level's
    stats, changed per level at runtime by the encounter scripts."""
    e = fx["encounter"]
    level = e["difficulties"][e["defaultDifficulty"]]
    lo, hi = G.CREATURE_WALK_UNITS
    speed = int((e["creatureCommon"]["patrolMps"] * units_per_metre - lo) / (hi - lo) * 100.0 + 0.5)
    attrs = (60, 10, 30, 50, speed, 60, 10, 30)
    dmg = int(level["hitDamage"])
    return esm3.crea(MODEL_ID, model_path(), attributes=attrs, health=int(level["creatureHealth"]),
                     fatigue=200, combat=50, attack=(dmg, dmg))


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
    for name, mps in zip(("walkforward", "runforward"), G.gait_speeds(fx)):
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
