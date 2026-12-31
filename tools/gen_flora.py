"""Generated Relay Valley vegetation: conifers, dead trees, shrubs, fallen logs and
the BR01 brush patch (asset A04, procedural fallback: the open asset hosts are not
reachable from the build environment, and generated variants may be final).

Called by tools/gen_valley.py. Placement is a seeded jittered grid: dense conifers
in the FOREST region, sparse dead trees and shrubs on the open valley sides, and
nothing on the road, the paths, the clearing, the marks or any fixture node.
Trunks and logs collide; foliage does not.
"""
import meshkit as mk
from procnoise import fbm, hash01, smoothstep, value_noise

SEED = 3301
MATERIALS = ["needles", "bark", "deadwood", "brush"]


def tex_path(mat):
    return f"textures/datum/flora_{mat}.png"


def material_rgb(mat, u, v):
    s = SEED + 53 * (MATERIALS.index(mat) + 1)
    base = fbm(u * 8.0, v * 8.0, s, 5, period=8) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 5, 64)
    if mat == "needles":
        tuft = value_noise(u * 48.0, v * 96.0, s + 9, 48)
        g = 0.10 + 0.08 * base + 0.08 * tuft * fine
        return g * 0.80, g * 1.05, g * 0.85
    if mat == "bark":
        ridge = value_noise(u * 12.0, v * 2.0, s + 3, 12)
        g = 0.16 + 0.10 * ridge + 0.06 * fine
        return g * 1.05, g * 0.88, g * 0.74
    if mat == "deadwood":
        grain = value_noise(u * 6.0, v * 64.0, s + 7, 6)
        g = 0.34 + 0.14 * grain + 0.08 * base
        return g * 0.98, g * 0.95, g * 0.90
    # brush: dry, thorny tangle
    thorn = smoothstep(0.55, 0.75, value_noise(u * 80.0, v * 80.0, s + 13, 80))
    g = 0.16 + 0.12 * base + 0.06 * fine
    return g * 1.0 + 0.10 * thorn, g * 0.92 + 0.06 * thorn, g * 0.62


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


# ---------------------------------------------------------------- models (metres, origin at the trunk base)

def conifer(height, layers, seed):
    """Dark spruce-like tree: a tapering trunk and drooping, irregular foliage tiers."""
    m = mk.Mesh()
    m.cylinder("bark", 0.022 * height, -0.4, height * 0.92, segments=7, radius_top=0.004 * height, tile=1.5,
               collide=False)
    c = 0.018 * height
    m.merge_collision_box((-c, -c, 0.0), (c, c, 2.5))
    for k in range(layers):
        t = k / layers
        z0 = height * (0.32 + 0.62 * t)
        r = height * 0.2 * (1.0 - 0.75 * t) * (0.85 + 0.3 * hash01(k, seed, SEED))
        lean = (hash01(k, seed, SEED + 1) - 0.5) * 12.0
        tf = mk.Transform(at=(0.0, 0.0, z0), yaw=hash01(k, seed, SEED + 2) * 360.0, tilt=lean)
        m.cylinder("needles", r, -height * 0.05, height * 0.2, tf, segments=7, radius_top=r * 0.08, tile=1.2,
                   collide=False)
    return m


def dead_tree(height, seed):
    """Bare, bleached trunk with a few broken limbs."""
    m = mk.Mesh()
    m.cylinder("deadwood", 0.03 * height, -0.4, height, segments=7, radius_top=0.006 * height, tile=1.5,
               collide=False)
    c = 0.024 * height
    m.merge_collision_box((-c, -c, 0.0), (c, c, 2.5))
    for k in range(5):
        z = height * (0.35 + 0.12 * k)
        length = height * (0.35 - 0.05 * k) * (0.6 + 0.6 * hash01(k, seed, SEED + 5))
        tf = mk.Transform(at=(0.0, 0.0, z), yaw=hash01(k, seed, SEED + 6) * 360.0,
                          tilt=-(50.0 + 30.0 * hash01(k, seed, SEED + 7)))
        m.cylinder("deadwood", 0.012 * height, 0.0, length, tf, segments=5, radius_top=0.002 * height,
                   tile=1.0, collide=False)
    return m


def shrub(seed):
    """Low, dark shrub. Not collidable."""
    m = mk.Mesh().passable()
    for k in range(6):
        a = hash01(k, seed, SEED + 9) * 360.0
        d = 0.5 * hash01(k, seed, SEED + 10)
        x, y = d * mk.dsin(a * mk.PI / 180), d * mk.dcos(a * mk.PI / 180)
        r = 0.35 + 0.3 * hash01(k, seed, SEED + 11)
        tf = mk.Transform(at=(x, y, -0.1), yaw=a, tilt=(hash01(k, seed, SEED + 12) - 0.5) * 30)
        m.cylinder("brush", r, 0.0, 0.6 + 0.5 * hash01(k, seed, SEED + 13), tf, segments=6, radius_top=r * 0.2,
                   tile=0.8, collide=False)
    return m


def brush_patch(radius):
    """BR01: a dense thorny tangle that blocks the weed cut until it is cleared (F06)."""
    m = mk.Mesh()
    for k in range(40):
        a = hash01(k, 7, SEED + 20) * 2 * mk.PI
        d = radius * mk.sqrt(hash01(k, 7, SEED + 21)) * 0.95
        x, y = d * mk.dsin(a), d * mk.dcos(a)
        tf = mk.Transform(at=(x, y, -0.1), yaw=hash01(k, 7, SEED + 22) * 360,
                          tilt=(hash01(k, 7, SEED + 23) - 0.5) * 50)
        m.cylinder("brush", 0.025, 0.0, 1.0 + 0.8 * hash01(k, 7, SEED + 24), tf, segments=4, radius_top=0.005,
                   tile=0.5, collide=False)
    for k in range(9):
        a = hash01(k, 8, SEED + 25) * 2 * mk.PI
        d = radius * 0.7 * hash01(k, 8, SEED + 26)
        tf = mk.Transform(at=(d * mk.dsin(a), d * mk.dcos(a), -0.1))
        r = 0.7 + 0.5 * hash01(k, 8, SEED + 27)
        m.cylinder("brush", r, 0.0, 1.1, tf, segments=7, radius_top=r * 0.4, tile=0.8, collide=False)
    # Collision: an octagonal prism of the patch radius, 1.4 m tall.
    ring = [(radius * mk.dcos(2 * mk.PI * k / 8), radius * mk.dsin(2 * mk.PI * k / 8)) for k in range(8)]
    for k in range(8):
        (x0, y0), (x1, y1) = ring[k], ring[(k + 1) % 8]
        a, b, c, d = (x0, y0, 0.0), (x1, y1, 0.0), (x1, y1, 1.4), (x0, y0, 1.4)
        m.collision += [(a, b, c), (a, c, d), ((0.0, 0.0, 1.4), d, c)]
    return m


def log(length, seed):
    """Fallen, rotting trunk lying along local Y. Collidable."""
    m = mk.Mesh()
    tf = mk.Transform(at=(0.0, -length / 2, 0.2), tilt=90.0)
    m.cylinder("deadwood", 0.28, 0.0, length, tf, segments=7, radius_top=0.2, tile=1.2)
    return m


MODELS = {
    "ds_conifer_a": lambda: conifer(14.0, 7, 1), "ds_conifer_b": lambda: conifer(10.0, 6, 2),
    "ds_conifer_c": lambda: conifer(17.0, 8, 3), "ds_dead_tree_a": lambda: dead_tree(9.0, 4),
    "ds_dead_tree_b": lambda: dead_tree(6.5, 5), "ds_shrub": lambda: shrub(6),
    "ds_brush_patch": None, "ds_log": lambda: log(5.0, 8),
}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre, fx):
    mats = {m: tex_path(m) for m in MATERIALS}
    radius = fx["layout"]["brushPatches"][0]["radiusM"]
    builders = dict(MODELS, ds_brush_patch=lambda: brush_patch(radius))
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid)
            for mid, build in builders.items()}


# ---------------------------------------------------------------- placement

def _seg_dist(e, n, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    ll = dx * dx + dy * dy
    t = 0.0 if ll == 0 else max(0.0, min(1.0, ((e - a[0]) * dx + (n - a[1]) * dy) / ll))
    ex, ny = e - a[0] - t * dx, n - a[1] - t * dy
    return mk.sqrt(ex * ex + ny * ny)


def cover_class(fx, e, n):
    """The cover class at a point, as the domain reads the regions: last listed wins."""
    cls = 0
    for r in fx["coverRegions"]:
        if "circleEN" in r:
            c = r["circleEN"]
            dx, dy = e - c["center"][0], n - c["center"][1]
            inside = dx * dx + dy * dy <= c["radiusM"] * c["radiusM"]
        else:
            poly, inside = r["polygonEN"], False
            for k in range(len(poly)):
                (x0, y0), (x1, y1) = poly[k], poly[k - 1]
                if (y0 > n) != (y1 > n) and e < x0 + (n - y0) * (x1 - x0) / (y1 - y0):
                    inside = not inside
        if inside:
            cls = r["coverClass"]
    return cls


def placements(fx, ground, slope, keep_out):
    """(model id, (e, n, up), yaw, scale). ground(e, n) and slope(e, n) read the generated
    land; keep_out is a list of (e, n, radius) circles to leave free (props, anchors)."""
    lay = fx["layout"]
    paths = [lay[k] for k in ("roadM", "shelteredPathM", "weedCutPathM", "finalLegM", "repeaterPathM")]
    forest = next(r for r in fx["coverRegions"] if r["id"] == "FOREST")["polygonEN"]
    fe0, fe1 = min(p[0] for p in forest), max(p[0] for p in forest)
    fn0, fn1 = min(p[1] for p in forest), max(p[1] for p in forest)
    centre = fx["clearing"]["centerM"]
    brush = lay["brushPatches"][0]
    out = [("ds_brush_patch", (float(brush["centerM"][0]), float(brush["centerM"][1]),
                               float(brush["centerM"][2])), 0.0, 1.0)]
    step = 4.0
    e = -150.0
    i = 0
    while e < 260.0:
        n = -90.0
        j = 0
        while n < 220.0:
            h = hash01(i, j, SEED)
            pe = e + (hash01(i, j, SEED + 1) - 0.5) * step * 0.9
            pn = n + (hash01(i, j, SEED + 2) - 0.5) * step * 0.9
            yaw = hash01(i, j, SEED + 3) * 360.0
            scale = 0.8 + 0.45 * hash01(i, j, SEED + 4)
            in_forest = fe0 <= pe <= fe1 and fn0 <= pn <= fn1 and cover_class(fx, pe, pn) > 0
            open_yard = not in_forest and fe0 <= pe <= fe1 and fn0 <= pn <= fn1
            r_centre = mk.sqrt((pe - centre[0]) * (pe - centre[0]) + (pn - centre[1]) * (pn - centre[1]))
            d_path = min(_seg_dist(pe, pn, a, b) for line in paths for a, b in zip(line, line[1:]))
            blocked = r_centre < 27.0 or any((pe - x) * (pe - x) + (pn - y) * (pn - y) < r * r for x, y, r in keep_out)
            kind = None
            if open_yard:
                if not blocked and d_path > 3.0 and h < 0.05:
                    kind = "ds_shrub"
            elif not blocked and slope(pe, pn) < 0.9:
                clump = fbm(pe / 40.0, pn / 40.0, SEED + 8, 3) * 0.5 + 0.5
                if in_forest:
                    if d_path > 4.2:
                        if h < 0.50 + 0.25 * clump:
                            kind = ("ds_conifer_a", "ds_conifer_b", "ds_conifer_c")[int(hash01(i, j, SEED + 5) * 3)]
                        elif h < 0.82:
                            kind = "ds_dead_tree_b" if hash01(i, j, SEED + 6) < 0.5 else "ds_log"
                    elif d_path > 2.8 and h < 0.18:
                        kind = "ds_shrub"
                elif d_path > 5.0:
                    rise = smoothstep(0.0, 6.0, ground(pe, pn) - 8.0)
                    if h < 0.05 + 0.22 * clump * rise:
                        kind = ("ds_conifer_b", "ds_conifer_a")[int(hash01(i, j, SEED + 5) * 2)]
                    elif h < 0.11 + 0.22 * clump * rise:
                        kind = "ds_dead_tree_a" if hash01(i, j, SEED + 6) < 0.6 else "ds_dead_tree_b"
                    elif h < 0.20:
                        kind = "ds_shrub"
                elif d_path > 2.5 and h < 0.06:
                    kind = "ds_shrub"
            if kind:
                out.append((kind, (pe, pn, ground(pe, pn) - 0.15), yaw, scale if kind != "ds_log" else 1.0))
            n += step
            j += 1
        e += step
        i += 1
    return out
