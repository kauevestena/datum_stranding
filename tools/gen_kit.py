"""Generated survey kit (asset A06): the base station, the rover backpack and the
field controller, parametric and procedural.

Each model carries named sockets (empty nodes socket_<name>), which belong to
the asset interface, not the artwork (asset pipeline), so a replacement model
keeps them:

- ds_base_station, origin on the B01 mark: socket_mark (0, 0, 0) and
  socket_arp, the antenna reference point, rover.antennaHeightM above the mark.
- ds_rover_pack, in the wearer's space (origin between the feet, facing +Y),
  attached to the player's root bone Bip01 so the pack levels its antenna as
  the fiction says (survey model): socket_wearer (0, 0, 0) and socket_arp at
  rover.antennaHeightM, behind the left shoulder.
- ds_controller, the handheld field controller: socket_grip at its handle.

The base and rover antenna heights are equal, as the survey model assumes, and
verify() checks both sockets against the fixture. Called by tools/gen_valley.py.
"""
import meshkit as mk
from procnoise import fbm, smoothstep, value_noise

SEED = 5519
MATERIALS = ["alu", "yellow", "dark", "radome", "case", "screen"]


def tex_path(mat):
    return f"textures/datum/kit_{mat}.png"


def model_path(model_id):
    return f"datum/{model_id}.dae"


def material_rgb(mat, u, v):
    s = SEED + 61 * (MATERIALS.index(mat) + 1)
    base = fbm(u * 6.0, v * 6.0, s, 4, period=6) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 5, 64)
    scuff = smoothstep(0.7, 0.85, fbm(u * 10.0, v * 10.0, s + 9, 3, period=10) * 0.5 + 0.5)
    if mat == "alu":
        g = 0.52 + 0.10 * base + 0.06 * fine
        return g * 0.97, g, g * 1.03
    if mat == "yellow":   # instrument paint, worn
        g = 0.62 + 0.08 * base + 0.04 * fine - 0.25 * scuff
        return g * 1.08, g * 0.84, g * 0.22 + 0.1 * scuff
    if mat == "dark":     # rubber and plastic
        g = 0.10 + 0.05 * base + 0.03 * fine + 0.06 * scuff
        return g, g, g * 1.05
    if mat == "radome":
        g = 0.70 + 0.08 * base + 0.03 * fine - 0.12 * scuff
        return g, g * 0.99, g * 0.95
    if mat == "case":     # hard case, faded orange
        g = 0.50 + 0.10 * base + 0.04 * fine - 0.2 * scuff
        return g * 1.1, g * 0.55, g * 0.22
    # screen: dark glass with a faint green status glow at the top
    glow = smoothstep(0.75, 0.9, v) * 0.12
    g = 0.05 + 0.03 * base
    return g, g + glow, g + glow * 0.6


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


# ---------------------------------------------------------------- shapes (metres)

def strut(m, mat, a, b, r, sides=6, collide=False):
    """A thin round bar from a to b."""
    d = mk.normalize(mk.sub(b, a))
    ref = (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)
    u = mk.normalize(mk.cross(d, ref))
    v = mk.cross(d, u)
    ring = [(mk.dcos(2 * mk.PI * k / sides), mk.dsin(2 * mk.PI * k / sides)) for k in range(sides)]
    pa = [tuple(a[i] + r * (c * u[i] + s * v[i]) for i in range(3)) for c, s in ring]
    pb = [tuple(b[i] + r * (c * u[i] + s * v[i]) for i in range(3)) for c, s in ring]
    for k in range(sides):
        j = (k + 1) % sides
        m.quad(mat, pa[k], pa[j], pb[j], pb[k], tile=0.2, collide=collide)


def antenna(m, at):
    """A smart antenna: dark ground plane disc and a pale radome. at = ARP (its base)."""
    x, y, z = at
    m.cylinder("dark", 0.115, z, z + 0.03, tf=mk.Transform((x, y, 0.0)), segments=14, collide=False)
    m.cylinder("radome", 0.105, z + 0.03, z + 0.075, tf=mk.Transform((x, y, 0.0)), segments=14,
               radius_top=0.07, collide=False)


def base_station(h):
    m = mk.Mesh()
    head = 1.55
    # Tripod: three aluminium legs with yellow upper sections, from a head plate.
    for k in range(3):
        a = 2 * mk.PI * (k / 3.0 + 1.0 / 12.0)
        foot = (0.55 * mk.dcos(a), 0.55 * mk.dsin(a), 0.0)
        top = (0.07 * mk.dcos(a), 0.07 * mk.dsin(a), head - 0.02)
        knee = tuple(top[i] + 0.45 * (foot[i] - top[i]) for i in range(3))
        strut(m, "yellow", top, knee, 0.022)
        strut(m, "alu", knee, foot, 0.016)
        strut(m, "dark", foot, (foot[0], foot[1], -0.05), 0.008, sides=4)       # spike
    m.cylinder("yellow", 0.09, head - 0.03, head, segments=12, collide=False)        # head plate
    m.cylinder("dark", 0.06, head, head + 0.05, segments=3, collide=False)            # tribrach
    m.cylinder("alu", 0.018, head + 0.05, h, segments=8, caps=False, collide=False)   # adapter to the ARP
    antenna(m, (0.0, 0.0, h))
    # Battery case on the ground and its cable up a leg.
    m.box("case", (0.42, 0.10, 0.0), (0.80, 0.36, 0.22), tile=0.4, collide=True)
    m.box("dark", (0.56, 0.16, 0.22), (0.66, 0.30, 0.25), collide=False)                # handle
    cable = [(0.44, 0.23, 0.15), (0.30, 0.20, 0.05), (0.20, 0.12, 0.40), (0.10, 0.05, 1.0), (0.02, 0.02, h - 0.1)]
    for a, b in zip(cable, cable[1:]):
        strut(m, "dark", a, b, 0.006, sides=4)
    # Collision: a slim column at the centre only, so the mark stays reachable.
    m.merge_collision_box((-0.12, -0.12, 0.0), (0.12, 0.12, h))
    return m, [("mark", (0.0, 0.0, 0.0)), ("arp", (0.0, 0.0, h))]


ROVER_ARP_XY = (-0.28, -0.22)


def rover_pack(h):
    """Worn on the back of the template character (back at y = -0.11 m at chest height)."""
    m = mk.Mesh()
    m.box("dark", (-0.17, -0.30, 1.02), (0.17, -0.14, 1.52), tile=0.3, collide=False)     # frame and pack
    m.box("yellow", (-0.14, -0.33, 1.12), (0.14, -0.29, 1.44), tile=0.3, collide=False)   # receiver lid
    m.box("screen", (-0.08, -0.335, 1.36), (0.02, -0.33, 1.41), tile=0.1, collide=False)  # status window
    m.box("dark", (-0.15, -0.31, 0.98), (0.15, -0.16, 1.04), collide=False)              # battery
    for x in (-0.12, 0.12):                                                              # shoulder straps
        m.box("dark", (x - 0.025, -0.15, 1.50), (x + 0.025, 0.02, 1.56), collide=False)
    x, y = ROVER_ARP_XY
    strut(m, "alu", (x + 0.04, y + 0.03, 1.50), (x, y, h), 0.014)                         # levelling mast
    m.cylinder("dark", 0.03, 1.46, 1.54, tf=mk.Transform((x + 0.04, y + 0.03, 0.0)), segments=8, collide=False)
    antenna(m, (x, y, h))
    return m, [("wearer", (0.0, 0.0, 0.0)), ("arp", (x, y, h))]


def controller(_h):
    m = mk.Mesh()
    m.box("dark", (-0.11, -0.016, -0.07), (0.11, 0.016, 0.07), tile=0.2, collide=False)
    m.box("screen", (-0.09, 0.016, -0.055), (0.09, 0.019, 0.06), tile=0.2, collide=False)
    m.box("yellow", (-0.12, -0.02, -0.08), (-0.10, 0.02, 0.08), collide=False)           # bumpers
    m.box("yellow", (0.10, -0.02, -0.08), (0.12, 0.02, 0.08), collide=False)
    m.cylinder("dark", 0.018, -0.17, -0.07, segments=8, collide=False)                    # grip
    return m, [("grip", (0.0, 0.0, -0.12))]


MODELS = {"ds_base_station": base_station, "ds_rover_pack": rover_pack, "ds_controller": controller}


def antenna_height(fx):
    return fx["rover"]["antennaHeightM"]


def meshes(units_per_metre, fx):
    mats = {m: tex_path(m) for m in MATERIALS}
    out = {}
    for mid, build in MODELS.items():
        mesh, sockets = build(antenna_height(fx))
        out[f"meshes/{model_path(mid)}"] = mk.collada(mesh, mats, units_per_metre, mid, sockets)
    return out


def verify(fx):
    """Both antenna reference points sit at the fixture's antenna height."""
    h = antenna_height(fx)
    bad = []
    for mid in ("ds_base_station", "ds_rover_pack"):
        _, sockets = MODELS[mid](h)
        arp = dict(sockets)["arp"]
        if abs(arp[2] - h) > 1e-9:
            bad.append(mid)
    return bad
