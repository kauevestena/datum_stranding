"""Generated field tools (asset pipeline A06, field kit; the cut brush is A04),
placeholders for M0b.2: the pistol, its rounds, the facão and the cut BR01
brush patch, parametric and procedural.

The pistol is a native marksman crossbow and its rounds are bolts (the first
candidate in the OpenMW feasibility table); the facão is a one-handed short
blade. Damage, rounds and reach come from the fixture's encounter block, but
the engine's damage rolls are not used: the creature script deals exactly the
fixture's damage for a hit by either tool (specs/encounter-tuning.md).

Weapon meshes are built in an aim frame: the grip at the origin, forward +Y,
up +Z. ORIENT turns that frame into the one the engine's weapon bone uses.
The pistol carries an ArrowBone node at its muzzle, where the engine shows
the loaded round. Called by tools/gen_valley.py.
"""
import meshkit as mk
from procnoise import fbm, smoothstep, value_noise
import gen_hud
import gen_kit

SEED = 6211
MATERIALS = ["gunmetal", "polymer", "blade", "grip", "brass", "stubble"]

# Weapon records: (id, model, name, Weapon.TYPE, weight, chop (min, max), reach).
PISTOL, ROUND, FACAO = "ds_pistol", "ds_pistol_round", "ds_facao"
TYPE_SHORT_BLADE, TYPE_CROSSBOW, TYPE_BOLT = 0, 10, 13
BRUSH_CUT = "ds_brush_cut"
BASE_ITEM = "ds_base_receiver"


def tex_path(mat):
    return f"textures/datum/tool_{mat}.png"


def model_path(model_id):
    return f"datum/{model_id}.dae"


def material_rgb(mat, u, v):
    s = SEED + 71 * (MATERIALS.index(mat) + 1)
    base = fbm(u * 6.0, v * 6.0, s, 4, period=6) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 5, 64)
    wear = smoothstep(0.68, 0.85, fbm(u * 9.0, v * 9.0, s + 9, 3, period=9) * 0.5 + 0.5)
    if mat == "gunmetal":   # blued steel worn bright at the edges
        g = 0.16 + 0.05 * base + 0.03 * fine + 0.22 * wear
        return g * 0.95, g, g * 1.08
    if mat == "polymer":    # dark grip with a stipple
        g = 0.09 + 0.04 * base + 0.05 * fine
        return g, g, g
    if mat == "blade":      # carbon steel, rust-flecked, bright along the edge (v near 0)
        rust = smoothstep(0.62, 0.8, base) * 0.5
        edge = smoothstep(0.25, 0.0, v) * 0.25
        g = 0.42 + 0.1 * base + 0.05 * fine + edge
        return g + rust * 0.25, g - rust * 0.05, g - rust * 0.25
    if mat == "grip":       # wrapped wooden handle
        band = 0.5 + 0.5 * mk.dsin(v * 40.0 * mk.PI)
        g = 0.22 + 0.06 * base + 0.04 * band
        return g * 1.25, g * 0.85, g * 0.55
    if mat == "brass":
        g = 0.55 + 0.1 * base + 0.05 * fine
        return g * 1.1, g * 0.85, g * 0.4
    # stubble: cut, dry stems over bare ground
    g = 0.20 + 0.10 * base + 0.08 * fine
    return g * 1.05, g * 0.95, g * 0.7


def textures(png, size=64):
    out = {}
    for mat in MATERIALS:
        rows = []
        for py in range(size):
            row = bytearray()
            for px in range(size):
                r, g, b = material_rgb(mat, px / size, py / size)
                row += bytes(max(0, min(255, int(c * 255))) for c in (r, g, b))
            rows.append(row)
        out[tex_path(mat)] = png(size, size, rows)
    return out


# The aim frame as seen from the engine's weapon bone (found in the probe).
ORIENT = mk.Transform()


def reorient(mesh, sockets, markers):
    """Apply ORIENT to a weapon built in the aim frame and to its points."""
    for mat, tris in mesh.groups.items():
        mesh.groups[mat] = [(tuple(ORIENT(p) for p in pts), ORIENT.rot(n), uv) for pts, n, uv in tris]
    mesh.collision = [tuple(ORIENT(p) for p in tri) for tri in mesh.collision]
    return ([(name, ORIENT(p)) for name, p in sockets], [(name, ORIENT(p)) for name, p in markers])


def pistol():
    m = mk.Mesh()
    tf = mk.IDENTITY
    m.box("gunmetal", (-0.014, -0.035, 0.030), (0.014, 0.165, 0.062), tf, tile=0.15, collide=False)   # slide
    m.box("polymer", (-0.015, -0.030, 0.000), (0.015, 0.130, 0.032), tf, tile=0.15, collide=False)    # frame
    m.box("polymer", (-0.014, -0.040, -0.095), (0.014, 0.010, 0.002), tf, tile=0.15, collide=False)   # grip
    m.box("polymer", (-0.004, 0.012, -0.030), (0.004, 0.060, -0.024), tf, collide=False)              # guard
    m.box("gunmetal", (-0.003, 0.020, -0.022), (0.003, 0.026, 0.000), tf, collide=False)              # trigger
    m.box("gunmetal", (-0.004, 0.150, 0.062), (0.004, 0.158, 0.070), tf, collide=False)               # sight
    muzzle = (0.0, 0.168, 0.046)
    return m, [("muzzle", muzzle)], [("ArrowBone", muzzle)]


def pistol_round():
    """A round as the engine fires it: along +Y from the muzzle."""
    m = mk.Mesh()
    rot = mk.Transform(tilt=-90.0)   # the cylinder's +Z to +Y
    m.cylinder("brass", 0.0047, 0.0, 0.019, rot, segments=8, collide=False)
    m.cylinder("gunmetal", 0.0047, 0.019, 0.029, rot, segments=8, radius_top=0.0015, collide=False)
    return m, [], []


def facao():
    m = mk.Mesh()
    tf = mk.IDENTITY
    rot = mk.Transform(tilt=-90.0)
    m.cylinder("grip", 0.016, -0.13, 0.0, rot, segments=8, tile=0.2, collide=False)                   # handle
    m.box("gunmetal", (-0.022, -0.004, -0.012), (0.022, 0.006, 0.030), tf, collide=False)             # bolster
    # Blade: a long, slightly widening machete with a clipped tip, edge down (-Z).
    stations = [(0.0, 0.012, 0.028), (0.15, 0.000, 0.038), (0.32, -0.006, 0.044), (0.42, 0.004, 0.040),
                (0.47, 0.030, 0.028)]   # (y, bottom z, top z)
    t = 0.0025
    for (y0, b0, h0), (y1, b1, h1) in zip(stations, stations[1:]):
        for x in (-t, t):
            m.quad("blade", tf((x, y0, b0)), tf((x, y1, b1)), tf((x, y1, h1)), tf((x, y0, h0)),
                   tile=0.5, collide=False)
        m.quad("blade", tf((-t, y0, h0)), tf((t, y0, h0)), tf((t, y1, h1)), tf((-t, y1, h1)), collide=False)
        m.quad("blade", tf((t, y0, b0)), tf((-t, y0, b0)), tf((-t, y1, b1)), tf((t, y1, b1)), collide=False)
    y, b, h = stations[-1]
    m.quad("blade", tf((-t, y, b)), tf((t, y, b)), tf((t, y, h)), tf((-t, y, h)), collide=False)
    return m, [("grip", (0.0, -0.06, 0.0))], []


def brush_cut(radius):
    """BR01 once cleared: low cut stems and a few thrown-aside branches. No collision."""
    from gen_flora import hash01
    m = mk.Mesh()
    for k in range(60):
        a = hash01(k, 9, SEED + 1) * 2 * mk.PI
        d = radius * mk.sqrt(hash01(k, 9, SEED + 2)) * 0.95
        tf = mk.Transform(at=(d * mk.dsin(a), d * mk.dcos(a), -0.05), yaw=hash01(k, 9, SEED + 3) * 360,
                          tilt=(hash01(k, 9, SEED + 4) - 0.5) * 30)
        m.cylinder("stubble", 0.02, 0.0, 0.12 + 0.15 * hash01(k, 9, SEED + 5), tf, segments=4, collide=False)
    for k in range(6):   # cut branches lying at the edge
        a = hash01(k, 10, SEED + 6) * 2 * mk.PI
        tf = mk.Transform(at=(radius * 1.05 * mk.dsin(a), radius * 1.05 * mk.dcos(a), 0.05),
                          yaw=hash01(k, 10, SEED + 7) * 360, tilt=88.0)
        m.cylinder("stubble", 0.03, 0.0, 1.2 + 0.6 * hash01(k, 10, SEED + 8), tf, segments=5, collide=False)
    # Without a collision node the engine collides with the drawn stems, so
    # give it one: a single tiny triangle buried a metre down.
    m.collision.append(((0.0, 0.0, -1.0), (0.01, 0.0, -1.0), (0.0, 0.01, -1.0)))
    return m, [], []


def builders(fx):
    radius = fx["layout"]["brushPatches"][0]["radiusM"]
    return {PISTOL: pistol, ROUND: pistol_round, FACAO: facao, BRUSH_CUT: lambda: brush_cut(radius)}


def meshes(units_per_metre, fx):
    mats = {m: tex_path(m) for m in MATERIALS}
    out = {}
    for mid, build in builders(fx).items():
        mesh, sockets, markers = build()
        if mid in (PISTOL, FACAO, ROUND):
            sockets, markers = reorient(mesh, sockets, markers)
        out[f"meshes/{model_path(mid)}"] = mk.collada(mesh, mats, units_per_metre, mid, sockets, markers,
                                                      tool="tools/gen_tools.py")
    return out


def records(fx, esm3):
    enc = fx["encounter"]
    pistol_dmg = int(enc["pistol"]["damage"])
    facao_dmg = enc["facao"]["damage"]
    lo, hi = int(facao_dmg), int(-(-facao_dmg // 1))
    return [
        esm3.weap(PISTOL, model_path(PISTOL), "Pistol", TYPE_CROSSBOW, weight=1.0,
                  chop=(pistol_dmg, pistol_dmg), reach=1.0, icon=gen_hud.icon_ref("pistol")),
        esm3.weap(ROUND, model_path(ROUND), "Pistol round", TYPE_BOLT, weight=0.01, chop=(0, 0), reach=1.0,
                  icon=gen_hud.icon_ref("pistol_round")),
        esm3.weap(FACAO, model_path(FACAO), "Facão", TYPE_SHORT_BLADE, weight=0.8,
                  chop=(lo, hi), slash=(lo, hi), thrust=(lo, hi), reach=1.0, icon=gen_hud.icon_ref("facao")),
        esm3.stat(BRUSH_CUT, model_path(BRUSH_CUT)),
        # M2.3: the base receiver in the pack, the deployed station's model when dropped.
        esm3.misc(BASE_ITEM, gen_kit.model_path("ds_base_station"), "Base receiver",
                  gen_hud.icon_ref("base_receiver"), weight=6.0),
    ]
