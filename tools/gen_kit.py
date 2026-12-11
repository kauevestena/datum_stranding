"""Generated survey kit (asset A06): the base station, the rover backpack and the
field controller, parametric and procedural.

Each model carries named sockets (empty nodes socket_<name>), which belong to
the asset interface, not the artwork (asset pipeline), so a replacement model
keeps them:

- ds_base_station, origin on the B01 mark: socket_mark (0, 0, 0) and
  socket_arp, the antenna reference point, rover.antennaHeightM above the mark.
- ds_rover_pack, in the template Chest bone's space: socket_wearer marks the
  feet in bind pose and socket_arp is the gimbal on the centered mast.
  ds_rover_head shares that pivot and levels its ground plane in world space.
- ds_controller, the handheld field controller: socket_grip at its handle.

The base and rover antenna heights are equal, as the survey model assumes, and
verify() checks both sockets against the fixture. Called by tools/gen_valley.py.
"""
from pathlib import Path
from string import Template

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


# Template Chest has wearer-aligned axes in bind pose. Its origin in metres
# is (0, 3.4321, 78.9981) engine units divided by the project's scale.
CHEST_Y = 0.04904
CHEST_Z = 1.12869
PACK_REAR, PACK_FRONT = -0.305, -0.145  # chest-local metres


def rover_arp(h):
    return (0.0, (PACK_REAR + PACK_FRONT) / 2, h - CHEST_Z)


def shoulder_strap(mesh, side):
    # Outer surface in Chest space, fitted over the animated shoulder. The
    # padded crown narrows into webbing where the strap wraps under the arm.
    # Each station gives lateral distance, depth, height, half width and padding.
    path = [
        (0.116, -0.190, 0.355, 0.022, 0.014),
        (0.116, -0.177, 0.437, 0.023, 0.020),
        (0.116, -0.130, 0.490, 0.026, 0.025),
        (0.116, -0.075, 0.514, 0.027, 0.026),
        (0.116, -0.022, 0.522, 0.027, 0.026),
        (0.116,  0.032, 0.516, 0.027, 0.026),
        (0.116,  0.093, 0.477, 0.027, 0.025),
        (0.116,  0.138, 0.417, 0.026, 0.024),
        (0.116,  0.159, 0.351, 0.024, 0.023),
        (0.125,  0.148, 0.285, 0.022, 0.023),
        (0.138,  0.120, 0.211, 0.020, 0.018),
        (0.153,  0.093, 0.147, 0.018, 0.015),
        (0.178,  0.040, 0.075, 0.016, 0.012),
        (0.181, -0.055, 0.002, 0.016, 0.012),
        (0.153, -0.168, -0.084, 0.016, 0.012),
    ]
    rings = []
    for i, (x, y, z, width, depth) in enumerate(path):
        # Face the padding away from the wearer all the way around the loop.
        previous = path[max(0, i - 1)]
        following = path[min(i + 1, len(path) - 1)]
        _, ny, nz = mk.normalize((0, previous[2] - following[2], following[1] - previous[1]))
        bevel = 0.004
        section = [(-width + bevel, 0), (width - bevel, 0),
                   (width, bevel), (width, depth), (-width, depth), (-width, bevel)]
        rings.append([(side * x + dx, y - inset * ny, z - inset * nz) for dx, inset in section])
    # Both ends terminate inside the hard case and can stay open.
    for start, end in zip(rings, rings[1:]):
        for i in range(len(start)):
            j = (i + 1) % len(start)
            mesh.quad("dark", start[i], start[j], end[j], end[i], collide=False)


def rover_pack(h):
    m = mk.Mesh()
    m.box("dark", (-0.17, PACK_REAR, -0.11), (0.17, PACK_FRONT, 0.39), tile=0.3, collide=False)
    m.box("yellow", (-0.14, PACK_REAR - 0.03, -0.01), (0.14, PACK_REAR, 0.31), tile=0.3, collide=False)
    m.box("screen", (-0.08, PACK_REAR - 0.035, 0.23), (0.02, PACK_REAR - 0.03, 0.28), collide=False)
    m.box("dark", (-0.15, PACK_REAR - 0.01, -0.15), (0.15, PACK_FRONT, -0.09), collide=False)
    # Two back pads fill the curve between the rigid case and the spine.
    for x in (-0.082, 0.082):
        m.box("dark", (x - 0.043, PACK_FRONT - 0.005, -0.065),
              (x + 0.043, PACK_FRONT + 0.048, 0.30), collide=False)
    for side in (-1, 1):
        shoulder_strap(m, side)
    x, y, z = rover_arp(h)
    mast = mk.Transform((x, y, 0))
    m.cylinder("dark", 0.042, 0.38, 0.42, tf=mast, collide=False)
    m.cylinder("alu", 0.014, 0.41, z, tf=mast, collide=False)
    m.cylinder("dark", 0.026, z - 0.028, z, tf=mast, radius_top=0.019, collide=False)
    return m, [("wearer", (0, -CHEST_Y, -CHEST_Z)), ("arp", (x, y, z))]


def rover_head(units, h):
    """Write the antenna as an OSG drawable with a model-local leveling shader."""
    mesh = mk.Mesh()
    pivot = rover_arp(h)
    antenna(mesh, pivot)
    positions, normals, colors = [], [], []
    for mat, tris in mesh.groups.items():
        for points, normal, uvs in tris:
            for point, (u, v) in zip(points, uvs):
                positions.append(mk._floats(coord * units for coord in point))
                normals.append(mk._floats(normal))
                colors.append(mk._floats((*material_rgb(mat, u, v), 1.0)))
    # A separate drawable StateSet receives OpenMW's generated object shader.
    # The parent program can then override it for the head alone.
    template = Path(__file__).with_name("rover_head.osgt.in").read_text(encoding="utf-8")
    return Template(template).substitute(
        pivot=", ".join(f"{v * units:.5f}" for v in pivot), count=len(positions),
        positions="\n".join(positions), normals="\n".join(normals), colors="\n".join(colors),
    ).encode("utf-8")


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
    out["meshes/datum/ds_rover_head.osgt"] = rover_head(units_per_metre, antenna_height(fx))
    return out


def verify(fx):
    """Both antenna reference points sit at the fixture's antenna height."""
    h = antenna_height(fx)
    bad = []
    for mid in ("ds_base_station", "ds_rover_pack"):
        _, sockets = MODELS[mid](h)
        arp = dict(sockets)["arp"]
        origin = dict(sockets).get("wearer", (0, 0, 0))
        if arp[0] != 0 or abs(arp[2] - origin[2] - h) > 1e-9:
            bad.append(mid)
    return bad
