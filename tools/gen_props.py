"""Generated Relay Valley props: landmarks, monuments, refuge stakes and clue props.

Called by tools/gen_valley.py, which writes the files and places the props in
the addon. Each prop has a stable asset ID (specs/asset-pipeline.md); the ID is
the static record ID and the mesh name, so a replacement mesh only changes the
file behind it. Dimensions follow specs/world-layout.md. Collision is a separate
"collision" node: walls, the rock, the mast and the repeater block movement;
flush marks, stakes and small props do not, so the player can stand on a mark.
"""
import meshkit as mk
from procnoise import fbm, smoothstep, value_noise

SEED = 2203

# Material -> texture file under content/textures/datum/.
MATERIALS = ["concrete", "rust", "wood", "paint", "brass", "paper", "boulder", "ribbon", "canvas"]


def tex_path(mat):
    return f"textures/datum/prop_{mat}.png"


# ---------------------------------------------------------------- textures

def material_rgb(mat, u, v):
    s = SEED + 97 * (MATERIALS.index(mat) + 1)
    base = fbm(u * 8.0, v * 8.0, s, 5, period=8) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 5, 64)
    if mat == "concrete":
        stain = smoothstep(0.55, 0.8, fbm(u * 2.0, v * 4.0, s + 9, 3, period=2) * 0.5 + 0.5)
        g = 0.46 + 0.14 * base + 0.08 * fine - 0.16 * stain
        return g, g * 0.98, g * 0.94
    if mat == "rust":
        flake = smoothstep(0.45, 0.7, base)
        g = 0.22 + 0.12 * fine
        return g + 0.22 * flake, g * 0.8 + 0.08 * flake, g * 0.6
    if mat == "wood":
        grain = value_noise(u * 6.0, v * 96.0, s + 3, 6) * 0.6 + 0.4 * fine
        g = 0.24 + 0.16 * grain + 0.06 * base
        return g * 1.05, g * 0.9, g * 0.72
    if mat == "paint":
        chip = smoothstep(0.62, 0.75, base)
        g = 0.26 + 0.06 * fine
        return g * (0.85 - 0.2 * chip) + 0.12 * chip, g * (0.95 - 0.2 * chip) + 0.06 * chip, g * 0.7
    if mat == "brass":
        g = 0.48 + 0.18 * base + 0.08 * fine
        return g * 1.1, g * 0.86, g * 0.42
    if mat == "paper":
        g = 0.66 + 0.10 * base + 0.06 * fine
        return g, g * 0.95, g * 0.80
    if mat == "boulder":
        crack = smoothstep(0.9, 1.0, 1.0 - abs(fbm(u * 4.0, v * 4.0, s + 7, 4, period=4)))
        lichen = smoothstep(0.62, 0.72, fbm(u * 6.0, v * 6.0, s + 11, 3, period=6) * 0.5 + 0.5)
        g = 0.30 + 0.20 * base + 0.08 * fine - 0.14 * crack
        return g * 0.97 + 0.04 * lichen, g * 0.96 + 0.07 * lichen, g * 0.92
    if mat == "canvas":
        weave = 0.5 + 0.25 * (value_noise(u * 128.0, v * 16.0, s + 3, 16) + value_noise(u * 16.0, v * 128.0, s + 4, 16) - 1.0)
        damp = smoothstep(0.55, 0.85, fbm(u * 3.0, v * 3.0, s + 9, 3, period=3) * 0.5 + 0.5)
        g = 0.56 + 0.14 * weave + 0.12 * base - 0.20 * damp   # bleached: seen against the dark ground
        return g, g * 0.93, g * 0.72
    # ribbon: faded cloth
    g = 0.70 + 0.12 * fine
    return g, g * 0.96, g * 0.90


def textures(png, size=128):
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


# ---------------------------------------------------------------- props (metres, origin on the ground)

RETREAT_ROCK_M = 6.5


def rock(seed=0):
    """Boulder about 6 m across and 3.5 m high, sunk into the ground."""
    m = mk.Mesh()
    verts, faces = mk.icosphere(2)
    pts = []
    for x, y, z in verts:
        n = fbm(x * 1.7 + seed, y * 1.7, SEED + 31 + seed, 3) * 0.28 + value_noise(x * 5, y * 5 + z * 5, SEED + 33) * 0.1
        r = 1.0 + n
        pts.append((x * r * 3.0, y * r * 2.6, z * r * 2.3 + 1.0))
    for a, b, c in faces:
        pa, pb, pc = pts[a], pts[b], pts[c]
        if max(pa[2], pb[2], pc[2]) < -0.4:
            continue
        uv = [(p[0] / 2.0 + p[2] / 4.0, p[1] / 2.0 + p[2] / 4.0) for p in (pa, pb, pc)]
        m.tri("boulder", pa, pb, pc, uv)
    return m


def mast():
    """Broken utility mast: steel pole snapped at 6.5 m, the top hanging by a crossarm."""
    m = mk.Mesh()
    m.cylinder("concrete", 0.45, -0.3, 0.35, segments=10)
    m.cylinder("rust", 0.16, 0.35, 6.5, segments=10, radius_top=0.13, tile=2.0)
    top = mk.Transform(at=(0.0, 0.0, 6.4), tilt=-142.0)
    m.cylinder("rust", 0.13, 0.0, 3.6, top, segments=8, radius_top=0.11, tile=2.0, collide=False)
    arm = mk.Transform(at=(0.0, 0.0, 5.6), yaw=0.0, tilt=0.0, roll=12.0)
    m.box("rust", (-1.2, -0.05, -0.05), (1.2, 0.05, 0.05), arm, collide=False)
    for x in (-1.0, 1.0):
        m.cylinder("paint", 0.05, 0.0, 0.17, mk.Transform(at=arm((x, 0.0, 0.05)), roll=12.0), segments=6,
                   collide=False)
    return m


def notice():
    """K03 rationing notice: a board nailed to the mast, facing +Y (local north)."""
    m = mk.Mesh()
    t = mk.Transform(at=(0.0, 0.2, 0.0))
    m.box("wood", (-0.35, 0.0, 1.3), (0.35, 0.03, 1.85), t, tile=0.7, collide=False)
    m.box("paper", (-0.3, 0.031, 1.36), (0.3, 0.035, 1.8), t, tile=0.6, collide=False)
    return m


def pump_house():
    """Roofless ruin 6 x 4 m, walls 0.3 m thick and 2.6-4 m high, doorway in the south wall."""
    m = mk.Mesh()
    w, d, th = 3.0, 2.0, 0.3
    m.box("concrete", (-w - 0.2, -d - 0.2, -0.4), (w + 0.2, d + 0.2, 0.08), tile=2.0)  # slab
    # North wall with a jagged broken top.
    tops = [4.0, 3.7, 3.1, 3.4, 2.7, 3.0]
    seg = 2 * w / len(tops)
    for k, h in enumerate(tops):
        x0 = -w + k * seg
        m.box("concrete", (x0, d - th, 0.0), (x0 + seg, d, h), tile=2.0)
    for side in (-1, 1):  # east and west walls
        x0, x1 = (w - th, w) if side > 0 else (-w, -w + th)
        m.box("concrete", (x0, -d, 0.0), (x1, d - th, 3.6 if side < 0 else 2.6), tile=2.0)
    door = 0.6  # doorway 1.2 m wide, centred
    m.box("concrete", (-w + th, -d, 0.0), (-door, -d + th, 3.3), tile=2.0)
    m.box("concrete", (door, -d, 0.0), (w - th, -d + th, 2.9), tile=2.0)
    m.box("concrete", (-door, -d, 2.2), (door, -d + th, 2.5), tile=2.0)  # lintel
    # A rusted pump inside the east end and fallen roof beams.
    m.cylinder("rust", 0.45, 0.0, 1.2, mk.Transform(at=(1.8, 0.4, 0.0)), segments=10)
    m.box("wood", (-2.6, -0.1, 0.0), (0.8, 0.1, 0.2), mk.Transform(at=(0.0, 0.6, 0.6), tilt=0.0, roll=-14.0),
          collide=False)
    return m


def field_book():
    """K01: the old crew's field book on an upturned crate."""
    m = mk.Mesh()
    m.box("wood", (-0.25, -0.2, 0.0), (0.25, 0.2, 0.45), tile=0.5, collide=False)
    m.box("paint", (-0.1, -0.14, 0.45), (0.1, 0.14, 0.48), tile=0.3, collide=False)
    m.box("paper", (-0.095, -0.135, 0.481), (0.095, 0.135, 0.483), tile=0.3, collide=False)
    return m


def pipe_rack():
    """Fallen tank stand overhanging the east side of P04: pipes at 2.3 m, posts 1.6 m east."""
    m = mk.Mesh()
    for y in (-1.0, 1.0):
        m.cylinder("rust", 0.08, 0.0, 2.45, mk.Transform(at=(1.6, y, 0.0)), segments=6)
    for y in (-0.6, -0.2, 0.2, 0.6):
        m.cylinder("rust", 0.07, -0.4, 1.9, mk.Transform(at=(1.6, y, 2.3), roll=-90.0), segments=6,
                   collide=False)
    m.box("rust", (-0.3, -1.1, 2.38), (1.7, 1.1, 2.42), collide=False)
    return m


def repeater():
    """Broken relay repeater RV-2: a 3 m lattice stand, its cabinet and a fallen dish."""
    m = mk.Mesh()
    m.box("concrete", (-1.2, -1.2, -0.3), (1.2, 1.2, 0.2), tile=2.0)
    for x in (-0.9, 0.9):
        for y in (-0.9, 0.9):
            m.box("rust", (x - 0.06, y - 0.06, 0.2), (x + 0.06, y + 0.06, 3.0))
    for z in (1.0, 2.0, 3.0):
        m.box("rust", (-0.95, -0.95, z - 0.04), (0.95, 0.95, z + 0.04), collide=False)
    m.box("paint", (-0.5, -0.35, 3.0), (0.5, 0.35, 4.1), tile=1.0)
    m.cylinder("rust", 0.04, 4.1, 5.6, segments=6, collide=False)
    dish = mk.Transform(at=(1.6, 1.1, 0.25), tilt=70.0, yaw=30.0)
    m.cylinder("paint", 0.65, 0.0, 0.15, dish, segments=12, radius_top=0.2, collide=False)
    return m


def logger():
    """K02: relay logger box at the repeater's foot, its screen facing +Y."""
    m = mk.Mesh()
    m.box("paint", (-0.25, -0.15, 0.0), (0.25, 0.15, 0.4), tile=0.5, collide=False)
    m.box("concrete", (-0.18, 0.151, 0.18), (0.18, 0.155, 0.34), tile=0.4, collide=False)
    return m


def memorial():
    """K04: memorial plate on a squared stone, facing +Y."""
    m = mk.Mesh()
    m.box("boulder", (-0.45, -0.3, -0.2), (0.45, 0.3, 0.85), tile=1.0, collide=False)
    m.box("brass", (-0.32, 0.301, 0.25), (0.32, 0.305, 0.7), tile=0.7, collide=False)
    return m


def mark():
    """Survey mark: a flush concrete disk with a brass pin. Not collidable."""
    m = mk.Mesh().passable()
    m.cylinder("concrete", 0.15, -0.2, 0.03, segments=12, collide=False)
    m.cylinder("brass", 0.03, 0.03, 0.045, segments=8, collide=False)
    return m


def benchmark():
    """B01 benchmark: a 0.3 m square pillar 0.25 m high with a brass disk. Collidable."""
    m = mk.Mesh()
    m.box("concrete", (-0.15, -0.15, -0.2), (0.15, 0.15, 0.25), tile=0.5)
    m.cylinder("brass", 0.06, 0.25, 0.26, segments=10, collide=False)
    return m


def lost_mark():
    """A01: the destroyed monument, cracked chunks and bent rebar around an empty socket."""
    m = mk.Mesh().passable()
    m.cylinder("concrete", 0.2, -0.2, 0.02, segments=10, collide=False)
    for k, (x, y, yaw, tilt) in enumerate([(0.45, 0.1, 20, 25), (-0.35, 0.4, 110, -30), (0.05, -0.5, 200, 40)]):
        t = mk.Transform(at=(x, y, 0.05), yaw=yaw, tilt=tilt)
        m.box("concrete", (-0.12, -0.1, -0.08), (0.12, 0.1, 0.1), t, tile=0.4, collide=False)
    for yaw in (30, 150, 260):
        m.cylinder("rust", 0.01, 0.0, 0.45, mk.Transform(at=(0.0, 0.0, 0.0), yaw=yaw, tilt=35.0), segments=4,
                   collide=False)
    return m


def stake():
    """Refuge boundary stake, 1.2 m, with a pale ribbon. Not collidable."""
    m = mk.Mesh().passable()
    m.box("wood", (-0.03, -0.03, -0.2), (0.03, 0.03, 1.2), tile=0.6, collide=False)
    m.box("ribbon", (0.03, -0.012, 0.95), (0.3, 0.012, 1.12), mk.Transform(roll=-8.0), tile=0.3, collide=False)
    return m


def _patrol_bag(m):
    """A canvas field bag's body, slumped, its front (+Y) lower than its back."""
    b = [(-0.25, -0.13, 0.0), (0.25, -0.13, 0.0), (0.25, 0.13, 0.0), (-0.25, 0.13, 0.0)]
    t = [(-0.21, -0.10, 0.37), (0.23, -0.10, 0.35), (0.22, 0.09, 0.29), (-0.20, 0.09, 0.31)]
    for i, j in ((0, 1), (1, 2), (2, 3), (3, 0)):
        m.quad("canvas", b[i], b[j], t[j], t[i], tile=0.5, collide=False)
    m.box("canvas", (-0.15, 0.10, 0.03), (0.15, 0.165, 0.19), mk.Transform(tilt=-4.0), tile=0.4, collide=False)   # the pocket
    # The shoulder strap, off one side's top, down and over the ground in front.
    path = [(-0.22, -0.02, 0.33), (-0.30, 0.0, 0.24), (-0.36, 0.04, 0.10), (-0.43, 0.14, 0.05), (-0.40, 0.29, 0.05),
            (-0.24, 0.38, 0.05), (-0.03, 0.38, 0.05), (0.12, 0.30, 0.05)]
    for (x0, y0, z0), (x1, y1, z1) in zip(path, path[1:]):
        dx, dy = x1 - x0, y1 - y0
        d = mk.sqrt(dx * dx + dy * dy)
        nx, ny = -dy / d * 0.022, dx / d * 0.022
        a, b, c, e = (x0 - nx, y0 - ny, z0), (x1 - nx, y1 - ny, z1), (x1 + nx, y1 + ny, z1), (x0 + nx, y0 + ny, z0)
        m.quad("wood", a, b, c, e, tile=0.3, collide=False)
        m.quad("wood", e, c, b, a, tile=0.3, collide=False)
    return t


def patrol_bag():
    """C7.1b: a bag somebody left behind, its flap down and two rounds in the
    loops of its pocket, facing +Y. Not collidable."""
    m = mk.Mesh()
    t = _patrol_bag(m)
    lip = [(-0.23, 0.145, 0.17), (0.25, 0.145, 0.16)]
    m.quad("canvas", t[0], t[1], (0.25, 0.11, 0.33), (-0.23, 0.11, 0.35), tile=0.5, collide=False)
    m.quad("canvas", (-0.23, 0.11, 0.35), (0.25, 0.11, 0.33), lip[1], lip[0], tile=0.5, collide=False)
    for x in (-0.14, 0.14):
        m.box("wood", (x - 0.016, 0.112, 0.10), (x + 0.016, 0.172, 0.31), mk.Transform(tilt=-3.0), tile=0.3, collide=False)
        m.box("brass", (x - 0.024, 0.172, 0.13), (x + 0.024, 0.180, 0.17), collide=False)
    m.box("paper", (-0.035, 0.150, 0.215), (0.035, 0.156, 0.265), mk.Transform(roll=0.0), collide=False)      # a name's patch, washed out
    for x in (-0.045, 0.045):
        m.cylinder("brass", 0.018, 0.075, 0.150, mk.Transform(at=(x, 0.186, 0.0)), segments=8, collide=False)
        m.cylinder("brass", 0.014, 0.150, 0.185, mk.Transform(at=(x, 0.186, 0.0)), segments=8, radius_top=0.004, collide=False)
        m.box("wood", (x - 0.024, 0.165, 0.095), (x + 0.024, 0.208, 0.115), collide=False)
    return m


def patrol_bag_open():
    """The same bag searched: the flap thrown back, nothing in it."""
    m = mk.Mesh()
    t = _patrol_bag(m)
    inside = [(x * 0.86, y * 0.80, z - 0.17) for x, y, z in t]
    m.quad("wood", *inside, tile=0.5, collide=False)
    for i, j in ((0, 1), (1, 2), (2, 3), (3, 0)):
        m.quad("canvas", t[i], t[j], inside[j], inside[i], tile=0.5, collide=False)
    lip = [(-0.26, -0.27, 0.53), (0.21, -0.33, 0.45)]
    m.quad("canvas", t[0], t[1], lip[1], lip[0], tile=0.5, collide=False)
    m.quad("canvas", lip[0], lip[1], t[1], t[0], tile=0.5, collide=False)
    for x in (-0.045, 0.045):
        m.box("wood", (x - 0.024, 0.165, 0.095), (x + 0.024, 0.190, 0.115), collide=False)
    return m


PROPS = {
    "ds_rock": rock, "ds_mast": mast, "ds_notice": notice, "ds_pump_house": pump_house,
    "ds_field_book": field_book, "ds_pipe_rack": pipe_rack, "ds_repeater": repeater, "ds_logger": logger,
    "ds_memorial": memorial, "ds_mark": mark, "ds_benchmark": benchmark, "ds_lost_mark": lost_mark,
    "ds_stake": stake, "ds_patrol_bag": patrol_bag, "ds_patrol_bag_open": patrol_bag_open,
}


# M3.2: the clue props are activators, so E reads them (scripts/datum/mission.lua).
# Their record names show on the engine's tooltip and are not localized (M6).
CLUE_PROPS = {"ds_field_book": ("K01", "Field book"), "ds_logger": ("K02", "Relay logger"),
              "ds_notice": ("K03", "Rationing notice"), "ds_memorial": ("K04", "Memorial plate")}


def model_path(prop_id):
    return f"datum/{prop_id}.dae"


def meshes(units_per_metre):
    mats = {m: tex_path(m) for m in MATERIALS}
    return {f"meshes/{model_path(pid)}": mk.collada(build(), mats, units_per_metre, pid)
            for pid, build in PROPS.items()}


# ---------------------------------------------------------------- placement

def datan2(y, x):
    """Deterministic atan2 in radians: two argument halvings, then a series."""
    if x == 0 and y == 0:
        return 0.0
    if abs(x) >= abs(y):
        t = y / x
        a = _atan(t)
        if x < 0:
            a += mk.PI if y >= 0 else -mk.PI
    else:
        t = x / y
        a = (mk.PI / 2 if y > 0 else -mk.PI / 2) - _atan(t)
    return a


def _atan(t):
    for _ in range(2):
        t = t / (1.0 + mk.sqrt(1.0 + t * t))
    term, total, k, t2 = t, t, 1, t * t
    while k < 25:
        term *= -t2
        total += term / (2 * k + 1)
        k += 1
    return 4.0 * total


def bearing_deg(a, b):
    """Bearing from ENU point a to b, clockwise from north."""
    deg = datan2(b[0] - a[0], b[1] - a[1]) * 180.0 / mk.PI
    return deg + 360.0 if deg < 0 else deg


def placements(fx, ground):
    """(prop id, (east, north, up), yaw degrees) for every placed prop. ground(e, n) gives
    the generated land height, used for props that do not stand on a fixture pad."""
    lay = fx["layout"]
    pts = {p["id"]: p["markM"] for p in fx["points"]}
    clues = {c["id"]: c["positionM"] for c in fx["clues"]}
    centre = fx["clearing"]["centerM"]
    out = [("ds_rock", lay["rockM"]["centerM"], 0.0),
           ("ds_mast", lay["brokenMastM"], bearing_deg(lay["brokenMastM"], fx["spawnM"])),
           ("ds_notice", clues["K03"], bearing_deg(clues["K03"], fx["spawnM"])),
           ("ds_pump_house", lay["pumpHouse"]["centerM"], 0.0),
           ("ds_field_book", clues["K01"], 0.0),
           ("ds_pipe_rack", fx["obstructedPatch"]["centerM"][:2] + [pts["P04"][2]], 0.0),
           ("ds_repeater", fx["repeaterM"], bearing_deg(fx["repeaterM"], pts["P05"])),
           ("ds_logger", clues["K02"], bearing_deg(clues["K02"], pts["P05"])),
           ("ds_memorial", clues["K04"], bearing_deg(clues["K04"], centre)),
           ("ds_benchmark", fx["base"]["markM"], 0.0),
           ("ds_lost_mark", fx["planningAlternative"]["markM"], 0.0)]
    out += [("ds_mark", pts[pid], 0.0) for pid in sorted(pts)]
    r = fx["clearing"]["radiusM"]
    for k in range(24):
        a = 2 * mk.PI * k / 24
        e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
        out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0))
    # A boulder between each retreat node and the clearing hides it (world
    # layout), RETREAT_ROCK_M from the node: the boulder is up to about 4 m in
    # radius, and an ant that walked against one nearer stuck there for good.
    for node in lay["retreatNodesM"]:
        dx, dy = centre[0] - node[0], centre[1] - node[1]
        d = mk.sqrt(dx * dx + dy * dy)
        e, n = node[0] + dx / d * RETREAT_ROCK_M, node[1] + dy / d * RETREAT_ROCK_M
        out.append(("ds_rock", [e, n, ground(e, n) - 0.3], bearing_deg(node, centre)))
    return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw) for pid, p, yaw in out]
