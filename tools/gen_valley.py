#!/usr/bin/env python3
"""Generate the Relay Valley landscape: content/datum.omwaddon and its ground textures.

    python3 tools/gen_valley.py           # write the addon and textures
    python3 tools/gen_valley.py --check   # regenerate in memory and compare with the repository

The landscape is fictional and seeded (asset A07, specs/asset-pipeline.md). Every
position and height in the mission fixture is a hard constraint: marks, landmarks,
patrol, spawn, retreat and trap nodes sit on flat pads at their fixture height, and
the road, paths, final leg, repeater path and ridge are corridors at the heights of
their polylines. A harmonic surface fills the space between them, then seeded fBm
and ridged noise roughen everything away from the constraints, and the land rises
into steep silhouette mountains outside the playable area.

Pure standard-library Python with arithmetic and square roots only (no libm
transcendental functions), so the output is identical on every IEEE-754 machine.
"""
import argparse
import json
import math
import os
import struct
import sys
import zlib
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import esm3  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "relay-01.json")
ADDON = os.path.join(ROOT, "content", "datum.omwaddon")
TEXTURE_DIR = os.path.join(ROOT, "content", "textures", "datum")

SEED = 1907  # change only on purpose: it reshapes the whole valley
REFUGE_LIGHT = "ds_refuge_sun"   # the warm light that marks the refuge (F02)
REFUGE_LIGHT_RADIUS_M = 34.0
REFUGE_LIGHT_HEIGHT_M = 9.0
MASTER = "template.omwgame"
REGION = "relay_valley"
SURVEYORS = ("a", "b")   # A03: each surveyor's body (tools/gen_body.py), worn as clothing



def _enu_constants():
    """The ENU scale and valley origin, read from the Lua module the engine uses."""
    import re
    with open(os.path.join(ROOT, "content", "scripts", "datum", "enu.lua"), encoding="utf-8") as f:
        text = f.read()
    scale = float(re.search(r"E\.UNITS_PER_METRE = ([0-9.]+)", text).group(1))
    def origin(name):
        m = re.search(r"E\." + name + r" = \{ *([-0-9.]+), *([-0-9.]+), *([-0-9.]+) *\}", text)
        return tuple(float(v) for v in m.groups())
    return (scale, origin("VALLEY_ORIGIN"), origin("HOME_ORIGIN"), origin("QUARRY_ORIGIN"), origin("FLATS_ORIGIN"),
            origin("WATCHPOST_ORIGIN"), origin("ORCHARD_ORIGIN"), origin("STATION_ORIGIN"),
            origin("BOUNDARY_ORIGIN"), origin("BREACH_ORIGIN"), origin("DIVIDE_ORIGIN"), origin("SAWMILL_ORIGIN"))


# ORIGIN: engine position of B01's mark; HOME_ORIGIN: B00's, in the home field
# (mission 1); QUARRY_ORIGIN: B31's, in the old quarry (mission 3);
# FLATS_ORIGIN: B41's, in the reed flats (mission 4); WATCHPOST_ORIGIN: B51's,
# at the watchpost (mission 5); ORCHARD_ORIGIN: B61's, at the far orchard's
# gate (mission 6); STATION_ORIGIN: B71's, at the monitor station's lower
# gate (mission 7); BOUNDARY_ORIGIN: B81's, at the old boundary's crossroads
# (mission 8); BREACH_ORIGIN: B91's, in the lower quarter's hall yard
# (mission 9); DIVIDE_ORIGIN: B101's, by the divide's pillar (mission 10);
# SAWMILL_ORIGIN: B111's, by the old sawmill's gate (the open job)
(UNITS_PER_METRE, ORIGIN, HOME_ORIGIN, QUARRY_ORIGIN, FLATS_ORIGIN, WATCHPOST_ORIGIN,
 ORCHARD_ORIGIN, STATION_ORIGIN, BOUNDARY_ORIGIN, BREACH_ORIGIN, DIVIDE_ORIGIN, SAWMILL_ORIGIN) = _enu_constants()

CELLS_X = range(-2, 4)   # exterior cells written, west to east
CELLS_Y = range(-2, 4)   # south to north
MIN_HEIGHT_M = -25.0

N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1          # vertices per side of the whole landscape
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
SPACING_M = esm3.VERTEX_UNITS / UNITS_PER_METRE  # 1.8288 m

# Land textures, in LTEX index order. VTEX stores index + 1.
TEXTURES = ["rock", "litter", "weeds", "road", "clearing", "mud", "sawdust"]
T = {name: i + 1 for i, name in enumerate(TEXTURES)}
TEXTURE_SIZE = 256


import gen_creature  # noqa: E402
import gen_winged  # noqa: E402
import gen_upright  # noqa: E402
import gen_cricket  # noqa: E402
import gen_rhinoceros  # noqa: E402
import gen_harmless  # noqa: E402
import gen_hides  # noqa: E402
import gen_flora  # noqa: E402
import gen_audio  # noqa: E402
import gen_hud  # noqa: E402
import gen_kit  # noqa: E402
import gen_tools  # noqa: E402
import gen_props  # noqa: E402
import gen_snares  # noqa: E402
import gen_home  # noqa: E402
import gen_quarry  # noqa: E402
import gen_flats  # noqa: E402
import gen_watchpost  # noqa: E402
import gen_orchard  # noqa: E402
import gen_station  # noqa: E402
import gen_boundary  # noqa: E402
import gen_breach  # noqa: E402
import gen_divide  # noqa: E402
import gen_sawmill  # noqa: E402
import gen_kaue_figure  # noqa: E402
import gen_people  # noqa: E402
import gen_basement  # noqa: E402
from procnoise import fbm, ridged, smoothstep, value_noise  # noqa: E402


# ---------------------------------------------------------------- constraints

def vertex_enu(i, j):
    """ENU metres (east, north) of global vertex (i, j)."""
    x = GRID_X0 + i * esm3.VERTEX_UNITS
    y = GRID_Y0 + j * esm3.VERTEX_UNITS
    return (x - ORIGIN[0]) / UNITS_PER_METRE, (y - ORIGIN[1]) / UNITS_PER_METRE


def enu_to_vertex(e, n):
    """Fractional global vertex coordinates of an ENU position."""
    x = ORIGIN[0] + e * UNITS_PER_METRE
    y = ORIGIN[1] + n * UNITS_PER_METRE
    return (x - GRID_X0) / esm3.VERTEX_UNITS, (y - GRID_Y0) / esm3.VERTEX_UNITS


def anchors(fx):
    """Named point anchors (id, east, north, height, pad radius) from the fixture."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0),
           ("B01", fx["base"]["markM"], 4.0), ("A01", fx["planningAlternative"]["markM"], 3.5),
           ("repeater", fx["repeaterM"], 5.0), ("rock", lay["rockM"]["centerM"], 4.5),
           ("mast", lay["brokenMastM"], 3.0), ("rejoin", lay["rejoinM"], 3.0),
           ("pumpHouse", lay["pumpHouse"]["centerM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(b["id"], b["centerM"], b["radiusM"] + 1.0) for b in lay["brushPatches"]]
    out += [(t["id"], t["centerM"], 1.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    # Path vertices are pads too, so a bend in a sloping path is flat where it is checked.
    for cid, line, w in corridors(fx):
        if cid != "ridge":
            out += [(f"{cid}.{k + 1}", node, max(3.0, w)) for k, node in enumerate(line)]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


def corridors(fx):
    """Polylines (id, [(e, n, z)], half width)."""
    lay = fx["layout"]
    return [("road", lay["roadM"], 3.5), ("sheltered", lay["shelteredPathM"], 2.0),
            ("weedCut", lay["weedCutPathM"], 2.5), ("finalLeg", lay["finalLegM"], 2.5),
            ("repeaterPath", lay["repeaterPathM"], 3.0), ("ridge", lay["ridgeM"], 4.0)]


def segment_query(e, n, a, b, ra=0.0, rb=0.0):
    """Distance from (e, n) to segment ab and the height there. The height
    climbs between the edges of the flat pads of radius ra and rb at the ends,
    so a sloping path leaves a pad without a step."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    ll = dx * dx + dy * dy
    t = 0.0 if ll == 0 else max(0.0, min(1.0, ((e - a[0]) * dx + (n - a[1]) * dy) / ll))
    px, py = a[0] + t * dx, a[1] + t * dy
    length = math.sqrt(ll)
    run = length - ra - rb
    u = t if run <= 0 else max(0.0, min(1.0, (t * length - ra) / run))
    return math.sqrt((e - px) ** 2 + (n - py) ** 2), a[2] + u * (b[2] - a[2])


def pad_radius(pads, p):
    """The widest flat pad centred on the path vertex p (within 0.5 m)."""
    r = 0.0
    for _, e, n, _, pr in pads:
        if (e - p[0]) ** 2 + (n - p[1]) ** 2 <= 0.25:
            r = max(r, pr)
    return r


class Constraints:
    """For every vertex: the constrained height (or None) and the distance to the
    nearest constraint edge, which fades the noise in."""

    FADE_M = 16.0

    def __init__(self, fx):
        size = GRID * GRID
        self.height = [None] * size
        self.rank = [math.inf] * size   # pads beat corridors; nearer centres win
        self.dist = [math.inf] * size
        self.clearing = fx["clearing"]
        clearing = self.clearing["centerM"]
        pads = anchors(fx) + [("clearing", clearing[0], clearing[1], clearing[2],
                               self.clearing["penumbraRadiusM"] + 2.0)]
        for _, e, n, z, r in pads:
            self._stamp(e - r, e + r, n - r, n + r, lambda ve, vn: (
                math.sqrt((ve - e) ** 2 + (vn - n) ** 2) - r, z))
        for cid, line, w in corridors(fx):
            for a, b in zip(line, line[1:]):
                lo_e, hi_e = min(a[0], b[0]) - w, max(a[0], b[0]) + w
                lo_n, hi_n = min(a[1], b[1]) - w, max(a[1], b[1]) + w
                ra, rb = pad_radius(pads, a), pad_radius(pads, b)
                self._stamp(lo_e, hi_e, lo_n, hi_n, lambda ve, vn, a=a, b=b, w=w, ra=ra, rb=rb: (
                    (lambda d, z: (d - w, z))(*segment_query(ve, vn, a, b, ra, rb))),
                    corridor=2 if cid == "ridge" else 1)

    def _stamp(self, lo_e, hi_e, lo_n, hi_n, query, corridor=0):
        f = self.FADE_M
        i0, j0 = enu_to_vertex(lo_e - f, lo_n - f)
        i1, j1 = enu_to_vertex(hi_e + f, hi_n + f)
        for j in range(max(0, math.floor(j0)), min(GRID - 1, math.ceil(j1)) + 1):
            for i in range(max(0, math.floor(i0)), min(GRID - 1, math.ceil(i1)) + 1):
                ve, vn = vertex_enu(i, j)
                d, z = query(ve, vn)
                k = j * GRID + i
                if d < self.dist[k]:
                    self.dist[k] = max(0.0, d)
                if d <= 0:
                    rank = corridor * 1e6 + d  # pads, then paths, then the ridge
                    if rank < self.rank[k]:
                        self.rank[k], self.height[k] = rank, z


# ---------------------------------------------------------------- terrain

def spine_distance(con):
    """Metres from every vertex to the nearest constrained vertex (8-neighbour chamfer)."""
    d = [0.0 if h is not None else math.inf for h in con.height]
    a, b = SPACING_M, SPACING_M * math.sqrt(2.0)
    for j in range(GRID):
        for i in range(GRID):
            k = j * GRID + i
            v = d[k]
            if i > 0:
                v = min(v, d[k - 1] + a)
            if j > 0:
                v = min(v, d[k - GRID] + a)
                if i > 0:
                    v = min(v, d[k - GRID - 1] + b)
                if i < GRID - 1:
                    v = min(v, d[k - GRID + 1] + b)
            d[k] = v
    for j in range(GRID - 1, -1, -1):
        for i in range(GRID - 1, -1, -1):
            k = j * GRID + i
            v = d[k]
            if i < GRID - 1:
                v = min(v, d[k + 1] + a)
            if j < GRID - 1:
                v = min(v, d[k + GRID] + a)
                if i < GRID - 1:
                    v = min(v, d[k + GRID + 1] + b)
                if i > 0:
                    v = min(v, d[k + GRID - 1] + b)
            d[k] = v
    return d


def border_height(e, n):
    """Boundary condition of the harmonic fill. The valley walls come from rise()."""
    return 8.0


def rise(e, n, d):
    """Valley walls: gentle near the route, then steep into silhouette mountains."""
    x = max(0.0, d - 8.0)
    k = 0.35 + 0.45 * value_noise(e / 80.0, n / 80.0, SEED + 3)
    return k * x * x / (x + 30.0)


def harmonic(con, step, guess=None, iterations=400):
    """Over-relaxed Gauss-Seidel solution of Laplace's equation on every step-th vertex,
    with the constraints and the landscape border held fixed. Returns the coarse grid."""
    m = (GRID - 1) // step + 1
    fixed = [None] * (m * m)
    h = [0.0] * (m * m)
    for cj in range(m):
        for ci in range(m):
            k = cj * m + ci
            i, j = ci * step, cj * step
            # A coarse node is held when a constraint covers any vertex it stands for.
            z = None
            best = math.inf
            r = step // 2
            for jj in range(max(0, j - r), min(GRID - 1, j + r) + 1):
                for ii in range(max(0, i - r), min(GRID - 1, i + r) + 1):
                    kk = jj * GRID + ii
                    if con.height[kk] is not None:
                        dd = (ii - i) ** 2 + (jj - j) ** 2 + (1e3 if con.rank[kk] >= 1e5 else 0)
                        if dd < best:
                            best, z = dd, con.height[kk]
            if z is None and (ci in (0, m - 1) or cj in (0, m - 1)):
                z = border_height(*vertex_enu(i, j))
            fixed[k] = z
            if z is not None:
                h[k] = z
            elif guess is not None:
                h[k] = guess(i, j)
            else:
                h[k] = 12.0
    omega = 1.9
    free = [k for k in range(m * m) if fixed[k] is None]
    for _ in range(iterations):
        for k in free:
            avg = 0.25 * (h[k - 1] + h[k + 1] + h[k - m] + h[k + m])
            h[k] += omega * (avg - h[k])
    return h, m, step


def sample(coarse, i, j):
    h, m, step = coarse
    x, y = i / step, j / step
    x0, y0 = min(int(x), m - 2), min(int(y), m - 2)
    fx, fy = x - x0, y - y0
    a = h[y0 * m + x0]
    b = h[y0 * m + x0 + 1]
    c = h[(y0 + 1) * m + x0]
    d = h[(y0 + 1) * m + x0 + 1]
    return (a + (b - a) * fx) + ((c + (d - c) * fx) - (a + (b - a) * fx)) * fy


def build_heights(fx):
    con = Constraints(fx)
    coarse = harmonic(con, 4, iterations=500)
    fine = harmonic(con, 2, guess=lambda i, j: sample(coarse, i, j), iterations=120)
    spine = spine_distance(con)
    heights = [0.0] * (GRID * GRID)
    detail = [0.0] * (GRID * GRID)
    for j in range(GRID):
        for i in range(GRID):
            k = j * GRID + i
            if con.height[k] is not None:
                heights[k] = con.height[k]
                continue
            e, n = vertex_enu(i, j)
            mask = smoothstep(0.0, con.FADE_M, con.dist[k])
            rough = 1.0 + 1.5 * smoothstep(20.0, 120.0, spine[k])
            noise = (5.0 * fbm(e / 60.0, n / 60.0, SEED, 5)
                     + 6.0 * ridged(e / 40.0, n / 40.0, SEED + 7, 4) - 2.5)
            detail[k] = mask * noise * rough
            heights[k] = max(MIN_HEIGHT_M, sample(fine, i, j) + detail[k] + mask * rise(e, n, spine[k]))
    return con, heights, detail, spine


# ---------------------------------------------------------------- surface

def slope_deg_tan(heights, i, j):
    """tan of the terrain slope at vertex (i, j)."""
    i0, i1 = max(i - 1, 0), min(i + 1, GRID - 1)
    j0, j1 = max(j - 1, 0), min(j + 1, GRID - 1)
    gx = (heights[j * GRID + i1] - heights[j * GRID + i0]) / ((i1 - i0) * SPACING_M)
    gy = (heights[j1 * GRID + i] - heights[j0 * GRID + i]) / ((j1 - j0) * SPACING_M)
    return math.sqrt(gx * gx + gy * gy)


def in_forest(fx, e, n):
    for r in fx["coverRegions"]:
        if r["id"] == "FOREST":
            xs = [p[0] for p in r["polygonEN"]]
            ys = [p[1] for p in r["polygonEN"]]
            return min(xs) <= e <= max(xs) and min(ys) <= n <= max(ys)
    return False


def texture_at(fx, con, heights, detail, spine, i, j):
    k = j * GRID + i
    e, n = vertex_enu(i, j)
    c = fx["clearing"]["centerM"]
    r = math.sqrt((e - c[0]) ** 2 + (n - c[1]) ** 2)
    if r <= fx["clearing"]["penumbraRadiusM"]:
        return T["clearing"]
    if 5e5 <= con.rank[k] < 1.5e6 and con.height[k] is not None:
        return T["road"]
    if slope_deg_tan(heights, i, j) > 0.62 or spine[k] > 70.0:
        return T["rock"]
    if in_forest(fx, e, n):
        return T["litter"]
    if detail[k] < -1.5:
        return T["mud"]
    return T["weeds"]


def colour_at(fx, heights, detail, i, j):
    """Vertex tint that multiplies the textures: the refuge glows, the valley is dim."""
    e, n = vertex_enu(i, j)
    c = fx["clearing"]
    r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
    sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)          # refuge 1.0
    ring = 1.0 - smoothstep(c["penumbraRadiusM"], c["penumbraRadiusM"] + 6.0, r)  # bright ring
    light = 0.60 + 0.15 * ring + 0.25 * sun
    shade = 0.82 + 0.18 * smoothstep(-4.0, 4.0, detail[j * GRID + i])          # hollows darker
    if in_forest(fx, e, n):
        shade *= 0.85
    v = light * shade
    warm = sun * 0.12
    return (min(255, int(255 * v * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.6))),
            min(255, int(255 * v * (1.0 - warm * 0.4) * 1.04)))


def cell_land(fx, con, heights, detail, spine, cx, cy):
    gi0 = (cx - CELLS_X[0]) * N
    gj0 = (cy - CELLS_Y[0]) * N
    q, normals, colours = [], [], []
    for y in range(N + 1):
        for x in range(N + 1):
            i, j = gi0 + x, gj0 + y
            z = ORIGIN[2] + heights[j * GRID + i] * UNITS_PER_METRE
            q.append(int(math.floor(z / esm3.HEIGHT_SCALE + 0.5)))
            i0, i1 = max(i - 1, 0), min(i + 1, GRID - 1)
            j0, j1 = max(j - 1, 0), min(j + 1, GRID - 1)
            gx = (heights[j * GRID + i1] - heights[j * GRID + i0]) / ((i1 - i0) * SPACING_M)
            gy = (heights[j1 * GRID + i] - heights[j0 * GRID + i]) / ((j1 - j0) * SPACING_M)
            norm = math.sqrt(gx * gx + gy * gy + 1.0)
            normals.append((int(round(-gx / norm * 127)), int(round(-gy / norm * 127)),
                            int(round(1.0 / norm * 127))))
            colours.append(colour_at(fx, heights, detail, i, j))
    textures = []
    for ty in range(16):
        for tx in range(16):
            textures.append(texture_at(fx, con, heights, detail, spine, gi0 + tx * 4 + 2, gj0 + ty * 4 + 2))
    return esm3.land(cx, cy, q, normals, colours, textures)


def ground_m(heights, e, n):
    """Bilinear height of the generated surface in ENU metres."""
    fi, fj = enu_to_vertex(e, n)
    i0, j0 = min(max(int(fi), 0), GRID - 2), min(max(int(fj), 0), GRID - 2)
    tx, ty = fi - i0, fj - j0
    a, b = heights[j0 * GRID + i0], heights[j0 * GRID + i0 + 1]
    c, d = heights[(j0 + 1) * GRID + i0], heights[(j0 + 1) * GRID + i0 + 1]
    return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty


def slope_m(heights, e, n):
    fi, fj = enu_to_vertex(e, n)
    i, j = min(max(int(fi + 0.5), 1), GRID - 2), min(max(int(fj + 0.5), 1), GRID - 2)
    return slope_deg_tan(heights, i, j)


def keep_out(fx, props):
    """Circles (e, n, radius) that vegetation leaves free: anchors and the props."""
    clear = {"ds_pump_house": 7.5, "ds_repeater": 5.0, "ds_rock": 5.0, "ds_mast": 3.5, "ds_memorial": 2.5,
             "ds_lost_mark": 3.0, "ds_benchmark": 3.0, "ds_mark": 4.5, "ds_pipe_rack": 3.0, "ds_logger": 2.0,
             "ds_field_book": 2.0, "ds_notice": 1.0, "ds_stake": 1.0}
    out = [(e, n, clear[pid]) for pid, (e, n, _), _ in props]
    out += [(e, n, 2.5) for _, e, n, _, _ in anchors(fx)]
    return out


def cell_refs(fx, heights):
    """Object references per exterior cell: {(cx, cy): [(refnum, id, pos, rot, scale)]}."""
    refs = {}
    ground = lambda e, n: ground_m(heights, e, n)  # noqa: E731
    props = gen_props.placements(fx, ground)
    flora = gen_flora.placements(fx, ground, lambda e, n: slope_m(heights, e, n), keep_out(fx, props))
    c = fx["clearing"]["centerM"]
    light = (REFUGE_LIGHT, (float(c[0]), float(c[1]), float(c[2]) + REFUGE_LIGHT_HEIGHT_M), 0.0, 1.0)
    places = [(pid, pos, yaw, 1.0) for pid, pos, yaw in props] + [light] + flora + gen_hides.placements(fx, ground)
    for refnum, (prop_id, (e, n, z), yaw, scale) in enumerate(places, start=1):
        x = ORIGIN[0] + e * UNITS_PER_METRE
        y = ORIGIN[1] + n * UNITS_PER_METRE
        cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
        rot = (0.0, 0.0, yaw * gen_props.mk.PI / 180.0)
        refs.setdefault(cell, []).append((refnum, prop_id, (x, y, ORIGIN[2] + z * UNITS_PER_METRE), rot, scale))
    return refs


# Walk speed at Speed 100 over walk speed at Speed 0. The player's Speed stays
# 0, so walk and run are the fixture's; a dodge raises Speed for its 0.35 s
# (domain/field.lua MAX_WALK_FACTOR, which must match).
MAX_WALK_FACTOR = 2


def game_settings(fx):
    """Player locomotion from the fixture (encounter tuning). Walk is
    fMinWalkSpeed + Speed/100 * (fMaxWalkSpeed - fMinWalkSpeed), and run is walk
    * (Athletics/100 * fAthleticsRunBonus + fBaseRunMultiplier). With the
    player's Speed held at 0 (scripts/datum/player.lua) walk is fMinWalkSpeed,
    and Athletics never matters. The slice has no encumbrance: the engine
    slows walk by fEncumberedMoveEffect times the carried share of capacity,
    and the base receiver in the pack took 1.5 % off it (M2.3), so that
    setting is 0. The engine's sneak is the game's crouching (C7.6), as slow as
    the bestiary's `crouch` says. Creatures keep their own settings."""
    p = fx["encounter"]["player"]
    walk = p["walkMps"] * UNITS_PER_METRE
    return [("fMinWalkSpeed", walk), ("fMaxWalkSpeed", walk * MAX_WALK_FACTOR), ("fAthleticsRunBonus", 0.0),
            ("fBaseRunMultiplier", p["runMps"] / p["walkMps"]), ("fEncumberedMoveEffect", 0.0),
            ("fSneakSpeedMultiplier", gen_creature.crouch("walkMps") / p["walkMps"])]


# The template's start script runs EnableMenus while CharGenState is not -1,
# and EnableMenus sets it to -1. The engine refuses every save while
# CharGenState is not -1, so the slice's persistence script
# (scripts/datum/mission.lua) owns that value: this override enables the same
# menus and leaves CharGenState alone.
ENABLE_MENUS = """Begin EnableMenus

;Enables all menus visible during normal gameplay. CharGenState belongs to
;scripts/datum/mission.lua, which refuses saves outside the refuge with it.

EnableMagicMenu
EnableInventoryMenu
EnableMapMenu
EnableStatsMenu
EnableRest

stopscript EnableMenus

End EnableMenus
"""


def build_addon(fx, home, quarry, flats, watchpost, orchard, station, boundary, breach, divide, sawmill):
    con, heights, detail, spine = build_heights(fx)
    records = [esm3.gmst_float(name, value) for name, value in game_settings(fx)]
    records.append(esm3.regn(REGION, [0, 10, 55, 35, 0, 0, 0, 0, 0, 0], (60, 64, 58)))
    records += [esm3.ltex(f"datum_{name}", i, f"datum/ground_{name}.png") for i, name in enumerate(TEXTURES)]
    records += [esm3.acti(pid, gen_props.model_path(pid), gen_props.CLUE_PROPS[pid][1]) if pid in gen_props.CLUE_PROPS
                else esm3.stat(pid, gen_props.model_path(pid)) for pid in gen_props.PROPS]
    records += [esm3.stat(mid, gen_flora.model_path(mid)) for mid in gen_flora.MODELS]
    records += [esm3.stat(kid, gen_kit.model_path(kid)) for kid in gen_kit.MODELS]
    records += [esm3.stat(hid, gen_hides.model_path(hid)) for hid in gen_hides.STATICS]   # C7.6
    records += [esm3.stat(sid, gen_snares.model_path(sid)) for sid in gen_snares.MODELS]   # C7.11
    records += gen_creature.records(fx, UNITS_PER_METRE, esm3)
    records += gen_winged.records(quarry.fx, UNITS_PER_METRE, esm3)
    # C7.3: the ladybug, the bee, the fly and the cricket (specs/bestiary.md).
    records += gen_upright.records(fx, UNITS_PER_METRE, esm3)
    records += gen_cricket.records(fx, UNITS_PER_METRE, esm3)
    records += gen_rhinoceros.records(fx, UNITS_PER_METRE, esm3)
    records += gen_harmless.records(UNITS_PER_METRE, esm3)  # C7.5: the mantis and the butterfly
    records.append(esm3.player("datum/ds_player.dae"))      # C7.6: the crouch (tools/gen_crouch.py)
    # C5.8a: Kauê, with his shield and without it, and its broken halves
    # (tools/gen_kaue_figure.py, from mission 10's definition).
    records += gen_kaue_figure.records(divide.fx, UNITS_PER_METRE, esm3)
    # C6.5: the other people (tools/gen_people.py).
    records += gen_people.records(UNITS_PER_METRE, esm3)
    records += gen_audio.records(esm3)
    records += gen_tools.records(fx, esm3)
    # A03: the surveyors' bodies (tools/gen_body.py), each worn as clothing
    # over the template's skin once chosen (scripts/datum/protagonist.lua).
    for key in SURVEYORS:
        model = f"datum/ds_surveyor_{key}.dae"
        records.append(esm3.bodypart(f"ds_surveyor_{key}_body", model, esm3.BODY_GROIN))
        records.append(esm3.clot(f"ds_surveyor_{key}", model, "", esm3.CLOTHING_PANTS,
                                 [(esm3.PART_GROIN, f"ds_surveyor_{key}_body")],
                                 icon=gen_hud.icon_ref("field_clothes")))
    records.append(esm3.scpt("EnableMenus", ENABLE_MENUS))
    records.append(esm3.ligh(REFUGE_LIGHT, int(REFUGE_LIGHT_RADIUS_M * UNITS_PER_METRE), (255, 236, 196)))
    refs = cell_refs(fx, heights)
    for cy in CELLS_Y:
        for cx in CELLS_X:
            records.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
            records.append(cell_land(fx, con, heights, detail, spine, cx, cy))
    # Mission 1's home field, in its own cells (tools/gen_home.py), its
    # references numbered after the valley's.
    used = sum(len(v) for v in refs.values())
    home_records, home_used = home.records(T, used + 1, REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += home_records
    # The White Dovers' basement (tools/gen_basement.py), an interior cell;
    # its hatch stands in the home field.
    basement_records, basement_used = gen_basement.records(esm3, UNITS_PER_METRE, used + home_used + 1)
    records += basement_records
    # Mission 3's old quarry, in its own cells (tools/gen_quarry.py).
    before = used + home_used + basement_used
    quarry_records, quarry_used = quarry.records(T, before + 1, REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += quarry_records
    # Mission 4's reed flats, in their own cells (tools/gen_flats.py).
    flats_records, flats_used = flats.records(T, before + quarry_used + 1, REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += flats_records
    # Mission 5's watchpost, in its own cells (tools/gen_watchpost.py).
    watchpost_records, watchpost_used = watchpost.records(T, before + quarry_used + flats_used + 1, REFUGE_LIGHT,
                                                          REFUGE_LIGHT_HEIGHT_M)
    records += watchpost_records
    # Mission 6's far orchard, in its own cells (tools/gen_orchard.py).
    orchard_records, orchard_used = orchard.records(T, before + quarry_used + flats_used + watchpost_used + 1,
                                                    REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += orchard_records
    # Mission 7's monitor station, in its own cells (tools/gen_station.py).
    station_records, station_used = station.records(T, before + quarry_used + flats_used + watchpost_used +
                                                    orchard_used + 1,
                                         REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += station_records
    # Mission 8's old boundary, in its own cells (tools/gen_boundary.py).
    boundary_records, boundary_used = boundary.records(T, before + quarry_used + flats_used + watchpost_used +
                                                       orchard_used + station_used + 1, REFUGE_LIGHT,
                                                       REFUGE_LIGHT_HEIGHT_M)
    records += boundary_records
    # Mission 9's lower quarter, in its own cells (tools/gen_breach.py).
    breach_records, breach_used = breach.records(T, before + quarry_used + flats_used + watchpost_used + orchard_used +
                                                 station_used + boundary_used + 1, REFUGE_LIGHT, REFUGE_LIGHT_HEIGHT_M)
    records += breach_records
    # Mission 10's divide, in its own cells (tools/gen_divide.py).
    divide_records, divide_used = divide.records(T, before + quarry_used + flats_used + watchpost_used + orchard_used +
                                       station_used + boundary_used + breach_used + 1, REFUGE_LIGHT,
                                       REFUGE_LIGHT_HEIGHT_M)
    records += divide_records
    # The open job's old sawmill, in its own cells (tools/gen_sawmill.py).
    sawmill_records, _ = sawmill.records(T, before + quarry_used + flats_used + watchpost_used + orchard_used +
                                         station_used + boundary_used + breach_used + divide_used + 1, REFUGE_LIGHT,
                                         REFUGE_LIGHT_HEIGHT_M)
    records += sawmill_records
    head = esm3.header(len(records), [(MASTER, 0)], author="Datum Stranding",
                       description=f"Relay Valley, the home field, the old quarry, the reed flats, the watchpost, "
                                   f"the far orchard, the monitor station, the old boundary, the lower quarter, "
                                   f"the divide and the old sawmill, "
                                   f"generated by tools/gen_valley.py "
                                   f"(seeds {SEED}, {gen_home.SEED}, {gen_quarry.SEED}, {gen_flats.SEED}, "
                                   f"{gen_watchpost.SEED}, {gen_orchard.SEED}, {gen_station.SEED}, {gen_boundary.SEED}, "
                                   f"{gen_breach.SEED}, {gen_divide.SEED}, {gen_sawmill.SEED})")
    return head + b"".join(records), con, heights


# ---------------------------------------------------------------- textures

def png(width, height, rgb_rows):
    raw = b"".join(b"\0" + bytes(row) for row in rgb_rows)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def png_pixels(data):
    """Decode the 8-bit RGB, filter-0 PNGs this tool writes back to raw rows."""
    pos, idat, width = 8, b"", 0
    while pos < len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        body = data[pos + 8:pos + 8 + length]
        if tag == b"IHDR":
            width = struct.unpack(">I", body[:4])[0]
        elif tag == b"IDAT":
            idat += body
        pos += 12 + length
    return width, zlib.decompress(idat)


def material(name, u, v):
    """RGB in 0..1 for texture coordinates u, v in [0, 1). Tiles seamlessly."""
    s = SEED + 1000 * (TEXTURES.index(name) + 1)
    x, y = u * 8.0, v * 8.0
    base = fbm(x, y, s, 5, period=8) * 0.5 + 0.5
    fine = value_noise(u * 64.0, v * 64.0, s + 50, 64)
    if name == "rock":
        crack = 1.0 - abs(fbm(x * 0.5, y * 0.5, s + 9, 4, period=4))
        crack = smoothstep(0.88, 1.0, crack)
        g = 0.30 + 0.28 * base + 0.08 * fine - 0.18 * crack
        return g * 0.98, g * 0.96, g * 0.92
    if name == "litter":
        needles = smoothstep(0.62, 0.8, value_noise(u * 96.0, v * 24.0, s + 77, 96) * fine)
        g = 0.17 + 0.15 * base + 0.06 * fine
        return g * 1.05 + 0.08 * needles, g * 0.92 + 0.05 * needles, g * 0.70
    if name == "weeds":
        blades = value_noise(u * 96.0, v * 48.0, s + 31, 96)
        g = 0.24 + 0.16 * base + 0.12 * blades
        return g * 1.02, g * 0.98, g * 0.70
    if name == "road":
        pebble = smoothstep(0.7, 0.85, value_noise(u * 48.0, v * 48.0, s + 13, 48))
        g = 0.30 + 0.16 * base + 0.06 * fine + 0.10 * pebble
        return g * 1.0, g * 0.95, g * 0.86
    if name == "clearing":
        blades = value_noise(u * 96.0, v * 48.0, s + 17, 96)
        g = 0.34 + 0.16 * base + 0.14 * blades
        return g * 1.0, g * 1.02, g * 0.60
    if name == "sawdust":
        chip = smoothstep(0.66, 0.84, value_noise(u * 96.0, v * 64.0, s + 23, 32) * (0.6 + 0.4 * fine))
        damp = smoothstep(0.55, 0.8, fbm(x * 0.5, y * 0.5, s + 9, 4, period=4) * 0.5 + 0.5)
        g = 0.40 + 0.14 * base + 0.07 * fine + 0.12 * chip - 0.14 * damp
        return g * 1.06, g * 0.82, g * 0.54
    # mud
    wet = smoothstep(0.55, 0.75, base)
    g = 0.14 + 0.10 * base + 0.04 * fine
    return g * 1.0 + 0.04 * wet, g * 0.86 + 0.04 * wet, g * 0.70 + 0.05 * wet


def build_texture(name):
    size = TEXTURE_SIZE
    rows = []
    for py in range(size):
        row = bytearray()
        for px in range(size):
            r, g, b = material(name, px / size, py / size)
            row += bytes((max(0, min(255, int(r * 255))), max(0, min(255, int(g * 255))),
                          max(0, min(255, int(b * 255)))))
        rows.append(row)
    return png(size, size, rows)


# ---------------------------------------------------------------- the map (M3.3)

MAP_PX_PER_M = 1.5
MAP_PATH = os.path.join(TEXTURE_DIR, "map_relay.png")


def build_map(fx, heights):
    """The map's backdrop: the generated land as shaded relief over the fixture's
    map bounds (layout.mapBoundsEN), north up, with the road and paths drawn in. The map window draws the live features over it."""
    (e0, n0), (e1, n1) = fx["layout"]["mapBoundsEN"]
    w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
    step = 1.0 / MAP_PX_PER_M
    grid = [[ground_m(heights, e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
            for py in range(h + 1)]
    lay = fx["layout"]
    lines = [(lay["roadM"], 2.2)] + [(lay[k], 1.3) for k in ("shelteredPathM", "weedCutPathM", "finalLegM",
                                                             "repeaterPathM")]
    segs = [(a, b, r) for line, r in lines for a, b in zip(line, line[1:])]
    light = (-0.5, 0.5, 0.707)  # from the north-west, 45 degrees up
    rows = []
    for py in range(h):
        row = bytearray()
        n = n1 - (py + 0.5) * step
        for px in range(w):
            e = e0 + (px + 0.5) * step
            z = grid[py][px]
            dzdx = (grid[py][px + 1] - z) / step
            dzdy = (z - grid[py + 1][px]) / step
            norm = math.sqrt(dzdx * dzdx + dzdy * dzdy + 1.0)
            shade = max(0.0, (-dzdx * light[0] - dzdy * light[1] + light[2]) / norm)
            t = max(0.0, min(1.0, z / 40.0))
            base = (0.30 + 0.16 * t, 0.34 + 0.08 * t, 0.27 + 0.10 * t)
            k = 0.35 + 0.85 * shade
            for (a, b, r) in segs:
                if abs(e - a[0]) > 60 and abs(e - b[0]) > 60:
                    continue
                if gen_flora._seg_dist(e, n, a, b) <= r:
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                    break
            row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
        rows.append(row)
    return png(w, h, rows)


# ---------------------------------------------------------------- report and main

def report(fx, con, heights):
    """Largest corridor slope and the generated height at every anchor."""
    worst = 0.0
    for k in range(GRID * GRID):
        i, j = k % GRID, k // GRID
        if 5e5 <= con.rank[k] < 1.5e6 and 0 < i < GRID - 1 and 0 < j < GRID - 1 and all(
                5e5 <= con.rank[kk] < 1.5e6 for kk in (k - 1, k + 1, k - GRID, k + GRID)):
            worst = max(worst, slope_deg_tan(heights, i, j))
    lines = [f"seed {SEED}, {GRID}x{GRID} vertices, {SPACING_M:.4f} m spacing",
             f"steepest vertex inside a path or the road: {math.degrees(math.atan(worst)):.1f} deg"]
    lo, hi = min(heights), max(heights)
    lines.append(f"height range {lo:.1f} .. {hi:.1f} m (engine z {ORIGIN[2] + lo * UNITS_PER_METRE:.0f} .. "
                 f"{ORIGIN[2] + hi * UNITS_PER_METRE:.0f})")
    return "\n".join(lines)


TOLERANCE_M = 0.1


def land_heights(addon):
    """{(cell x, cell y): absolute heights in units} decoded from the addon bytes."""
    out = {}
    for name, _, subs in esm3.read_records(addon):
        if name == "LAND":
            d = dict(subs)
            out[struct.unpack("<ii", d["INTV"])] = esm3.decode_heights(d["VHGT"])
    return out


def terrain_height_m(lands, e, n, origin=ORIGIN):
    """Bilinear terrain height in ENU metres, as the engine interpolates a land cell."""
    x = origin[0] + e * UNITS_PER_METRE
    y = origin[1] + n * UNITS_PER_METRE
    cx, cy = math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS)
    h = lands[(cx, cy)]
    fx = (x - cx * esm3.CELL_UNITS) / esm3.VERTEX_UNITS
    fy = (y - cy * esm3.CELL_UNITS) / esm3.VERTEX_UNITS
    x0, y0 = min(int(fx), N - 1), min(int(fy), N - 1)
    tx, ty = fx - x0, fy - y0
    s = esm3.LAND_SIZE
    a, b = h[y0 * s + x0], h[y0 * s + x0 + 1]
    c, d = h[(y0 + 1) * s + x0], h[(y0 + 1) * s + x0 + 1]
    # The engine splits each quad into two triangles; take every plausible
    # split and return the reading furthest from the bilinear one.
    bil = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
    tri1 = a + (b - a) * tx + (d - b) * ty if tx >= ty else a + (c - a) * ty + (d - c) * tx
    tri2 = (a + (b - a) * tx + (c - a) * ty if tx + ty <= 1
            else d + (c - d) * (1 - tx) + (b - d) * (1 - ty))
    z = max((bil, tri1, tri2), key=lambda v: abs(v - bil))
    return (z - origin[2]) / UNITS_PER_METRE


def verify(fx, addon, pads=None, origin=ORIGIN):
    """Height error at every fixture anchor and path vertex (content check, world layout)."""
    lands = land_heights(addon)
    points = [(name, e, n, z) for name, e, n, z, _ in (pads if pads is not None else anchors(fx))]
    errors = [(abs(terrain_height_m(lands, e, n, origin) - z), name) for name, e, n, z in points]
    return len(points), max(errors), [name for err, name in errors if err > TOLERANCE_M]


def mission(path):
    """A mission's fixture as the ground needs it. The creatures that follow
    another in a pack (`pack`, specs/bestiary.md) walk by their first one, whose
    loop shapes the ground, so theirs are left out."""
    with open(path, encoding="utf-8") as f:
        fx = json.load(f)
    fx["layout"]["patrols"] = [p for p in fx["layout"]["patrols"] if "pack" not in p]
    return fx


# The other grounds: module, class and origin, built side by side (each depends on its own fixture alone).
GROUNDS = ((gen_home, "Home", HOME_ORIGIN), (gen_quarry, "Quarry", QUARRY_ORIGIN), (gen_flats, "Flats", FLATS_ORIGIN),
           (gen_watchpost, "Watchpost", WATCHPOST_ORIGIN), (gen_orchard, "Orchard", ORCHARD_ORIGIN),
           (gen_station, "Station", STATION_ORIGIN), (gen_boundary, "Boundary", BOUNDARY_ORIGIN),
           (gen_breach, "Breach", BREACH_ORIGIN), (gen_divide, "Divide", DIVIDE_ORIGIN),
           (gen_sawmill, "Sawmill", SAWMILL_ORIGIN))


def ground(k):
    """The k-th of GROUNDS and its map."""
    module, name, origin = GROUNDS[k]
    built = getattr(module, name)(mission(module.FIXTURE), UNITS_PER_METRE, origin)
    return built, built.map_png(png)


def made(job):
    """The files one part of the game's art makes: path under content/ -> its bytes."""
    u, fx = UNITS_PER_METRE, mission(FIXTURE)
    if job == "ground textures":
        return {os.path.join("textures", "datum", f"ground_{name}.png"): build_texture(name) for name in TEXTURES}
    if job == "props":
        return {**gen_props.meshes(u), **gen_props.textures(png), **gen_flora.meshes(u, fx), **gen_flora.textures(png),
                **gen_snares.meshes(u), **gen_snares.textures(png)}
    if job == "creatures":
        return {**gen_creature.meshes(u, fx), **gen_winged.meshes(u, mission(gen_quarry.FIXTURE)), **gen_upright.meshes(u, fx),
                **gen_cricket.meshes(u, fx), **gen_rhinoceros.meshes(u, fx), **gen_harmless.meshes(u)}
    if job == "kit":
        return {**gen_kit.meshes(u, fx), **gen_kit.textures(png), **gen_tools.meshes(u, fx), **gen_tools.textures(png)}
    if job == "places":
        return {**gen_hides.meshes(u), **gen_flats.meshes(u), **gen_watchpost.meshes(u), **gen_orchard.meshes(u),
                **gen_station.meshes(u), **gen_boundary.meshes(u), **gen_breach.meshes(u), **gen_breach.textures(png),
                **gen_divide.meshes(u), **gen_sawmill.meshes(u), **gen_basement.meshes(u)}
    if job == "people":
        return {**gen_kaue_figure.meshes(u, mission(gen_divide.FIXTURE)), **gen_kaue_figure.atlas(png),
                **gen_people.meshes(u), **gen_people.atlas(png)}
    if job == "hud":
        return gen_hud.textures()
    return gen_audio.sounds()


JOBS = ("people", "hud", "ground textures", "props", "creatures", "kit", "places", "sounds")


def outputs(fx):
    # A process for each core: the parts are independent, so what they make is
    # the same in any order.
    with ProcessPoolExecutor() as pool:
        grounds = [pool.submit(ground, k) for k in range(len(GROUNDS))]
        jobs = [pool.submit(made, job) for job in JOBS]
        built = [g.result() for g in grounds]
        content = os.path.join(ROOT, "content")
        files = {os.path.join(content, rel): data for job in jobs for rel, data in job.result().items()}
    (home, quarry, flats, watchpost, orchard, station, boundary, breach, divide, sawmill) = (g for g, _ in built)
    addon, con, heights = build_addon(fx, home, quarry, flats, watchpost, orchard, station, boundary, breach, divide, sawmill)
    files[ADDON] = addon
    for (module, _, _), (_, drawn) in zip(GROUNDS, built):
        files[os.path.join(content, module.MAP_REL)] = drawn
    files[os.path.join(content, gen_basement.LAYOUT_REL)] = gen_basement.layout_lua()
    files[MAP_PATH] = build_map(fx, heights)
    if gen_creature.verify(fx):
        raise SystemExit(f"gen_valley: creature contract: {'; '.join(gen_creature.verify(fx))}")
    if gen_winged.verify(quarry.fx):
        raise SystemExit(f"gen_valley: winged mutant contract: {'; '.join(gen_winged.verify(quarry.fx))}")
    wrong = gen_upright.verify(fx) + gen_cricket.verify(fx) + gen_rhinoceros.verify(fx) + gen_harmless.verify()
    if wrong:
        raise SystemExit(f"gen_valley: risen insects: {'; '.join(wrong)}")
    if gen_kaue_figure.verify(divide.fx):
        raise SystemExit(f"gen_valley: Kauê's figure contract: {'; '.join(gen_kaue_figure.verify(divide.fx))}")
    if gen_people.verify():
        raise SystemExit(f"gen_valley: the people's figures: {'; '.join(gen_people.verify())}")
    if gen_kit.verify(fx):
        raise SystemExit(f"gen_valley: antenna reference point off the fixture height in {gen_kit.verify(fx)}")
    count, (worst, worst_id), bad = verify(fx, addon)
    text = report(fx, con, heights) + (f"\n{count} anchors and path vertices on the ground, "
                                         f"worst {worst:.3f} m at {worst_id}")
    if bad:
        raise SystemExit(f"gen_valley: terrain misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    count, (worst, worst_id), bad = verify(home.fx, addon, gen_home.anchors(home.fx), HOME_ORIGIN)
    text += f"\n{home.report()}\n{count} home field anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: home field misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    count, (worst, worst_id), bad = verify(quarry.fx, addon, gen_quarry.anchors(quarry.fx), QUARRY_ORIGIN)
    text += f"\n{quarry.report()}\n{count} quarry anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: quarry misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    count, (worst, worst_id), bad = verify(flats.fx, addon, gen_flats.anchors(flats.fx), FLATS_ORIGIN)
    text += f"\n{flats.report()}\n{count} reed flats anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: reed flats miss the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    count, (worst, worst_id), bad = verify(watchpost.fx, addon, gen_watchpost.anchors(watchpost.fx), WATCHPOST_ORIGIN)
    text += f"\n{watchpost.report()}\n{count} watchpost anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the watchpost misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not watchpost.hut_hidden():
        raise SystemExit("gen_valley: the watchpost hut is in sight from B51 (specs/watchpost.md#layout)")
    count, (worst, worst_id), bad = verify(orchard.fx, addon, gen_orchard.anchors(orchard.fx), ORCHARD_ORIGIN)
    text += f"\n{orchard.report()}\n{count} orchard anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the orchard misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not orchard.sites_beyond():
        raise SystemExit("gen_valley: a truth site is inside the orchard's fence (specs/orchard.md#the-truths)")
    count, (worst, worst_id), bad = verify(station.fx, addon, gen_station.anchors(station.fx), STATION_ORIGIN)
    text += f"\n{station.report()}\n{count} station anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the station misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not station.records_on_crest():
        raise SystemExit("gen_valley: a record is off the station's crest (specs/station.md#the-records)")
    count, (worst, worst_id), bad = verify(boundary.fx, addon, gen_boundary.anchors(boundary.fx), BOUNDARY_ORIGIN)
    text += f"\n{boundary.report()}\n{count} boundary anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the boundary misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not boundary.sites_past_wall():
        raise SystemExit("gen_valley: a site is not past the old wall (specs/boundary.md#the-contradictions)")
    count, (worst, worst_id), bad = verify(breach.fx, addon, gen_breach.anchors(breach.fx), BREACH_ORIGIN)
    text += f"\n{breach.report()}\n{count} lower quarter anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the lower quarter misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not breach.doors_inside():
        raise SystemExit("gen_valley: a door is not inside the quarter's fence (specs/breach.md#layout)")
    count, (worst, worst_id), bad = verify(divide.fx, addon, gen_divide.anchors(divide.fx), DIVIDE_ORIGIN)
    text += f"\n{divide.report()}\n{count} divide anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the divide misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    count, (worst, worst_id), bad = verify(sawmill.fx, addon, gen_sawmill.anchors(sawmill.fx), SAWMILL_ORIGIN)
    text += f"\n{sawmill.report()}\n{count} sawmill anchors on the ground, worst {worst:.3f} m at {worst_id}"
    if bad:
        raise SystemExit(f"gen_valley: the sawmill misses the fixture height by more than "
                         f"{TOLERANCE_M} m at {', '.join(bad)}")
    if not sawmill.hollow_open():
        raise SystemExit("gen_valley: the sleeper's hollow is not one (specs/sawmill.md#layout)")
    return files, text


def same(path, data):
    if not os.path.exists(path):
        return False
    with open(path, "rb") as f:
        old = f.read()
    if path.endswith(".png"):  # compare pixels: zlib builds may compress differently
        return png_pixels(old) == png_pixels(data)
    return old == data


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--check", action="store_true", help="fail if the committed output differs")
    args = ap.parse_args()
    files, text = outputs(mission(FIXTURE))
    print(text)
    if args.check:
        stale = [os.path.relpath(p, ROOT) for p, d in files.items() if not same(p, d)]
        if stale:
            print("gen_valley: regenerate with python3 tools/gen_valley.py:", ", ".join(stale))
            return 1
        print(f"gen_valley: {len(files)} files match")
        return 0
    for path, data in files.items():
        os.makedirs(os.path.dirname(path), exist_ok=True)
        if not same(path, data):
            with open(path, "wb") as f:
                f.write(data)
            print("wrote", os.path.relpath(path, ROOT))
    return 0


if __name__ == "__main__":
    sys.exit(main())
