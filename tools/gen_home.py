"""The home field of mission 1 (specs/measurement-tutorial.md): its land cells,
props and map backdrop, written into content/datum.omwaddon by tools/gen_valley.py.

The home field lies far east of Relay Valley, in its own block of exterior
cells, with its ENU origin (B00's mark) at E.HOME_ORIGIN of
content/scripts/datum/enu.lua. Every fixture anchor is at height 0, so the
meadow is flat pads joined by a gentle seeded undulation, the woodlot keeps
the same ground, and the land rises into low hills past the map bounds.

Like gen_valley.py: standard-library arithmetic and square roots only, so the
output is identical on every IEEE-754 machine.
"""
import math
import os

import esm3
import gen_basement
import gen_flora
import gen_props
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "tutorial-01.json")
MAP_REL = os.path.join("textures", "datum", "map_home.png")

SEED = 2611  # change only on purpose: it reshapes the home field
REGION = "home_field"
CELLS_X = range(18, 24)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
PAD_FADE_M = 14.0          # undulation fades in over this distance from a pad
UNDULATION_M = 1.6         # meadow relief, peak to peak about twice this
HILL_M = 55.0              # height the land reaches past the map bounds
HILL_FADE_M = 120.0
TREE_SPACING_M = 7.0
HILL_TREE_M = 14.0
SHED_POSITIONS = ((-60.0, 2.0, 90.0), (-62.0, 30.0, 90.0))   # (east, north, yaw) behind the fence
FENCE_STAKE_M = 3.0
MAP_PX_PER_M = 1.5


class Home:
    """The generated home field for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        self.heights = self._heights()

    # ---------------------------------------------------------------- frame

    def vertex_enu(self, i, j):
        x = GRID_X0 + i * esm3.VERTEX_UNITS
        y = GRID_Y0 + j * esm3.VERTEX_UNITS
        return (x - self.origin[0]) / self.u, (y - self.origin[1]) / self.u

    def enu_to_vertex(self, e, n):
        x = self.origin[0] + e * self.u
        y = self.origin[1] + n * self.u
        return (x - GRID_X0) / esm3.VERTEX_UNITS, (y - GRID_Y0) / esm3.VERTEX_UNITS

    # ---------------------------------------------------------------- heights

    def _pad_distance(self, e, n):
        """Metres outside the nearest pad (0 inside one); the path is a corridor."""
        best = 1e9
        for _, pe, pn, _, r in self.pads:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if d < best:
                best = d
        path = self.fx["layout"]["pathM"]
        for a, b in zip(path, path[1:]):
            d = gen_flora._seg_dist(e, n, a, b) - 2.5
            if d < best:
                best = d
        return max(0.0, best)

    def _outside_bounds(self, e, n):
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        dx = max(e0 - e, 0.0, e - e1)
        dy = max(n0 - n, 0.0, n - n1)
        return math.sqrt(dx * dx + dy * dy)

    def _heights(self):
        out = [0.0] * (GRID * GRID)
        for j in range(GRID):
            for i in range(GRID):
                e, n = self.vertex_enu(i, j)
                d = self._pad_distance(e, n)
                if d <= 0.0:
                    continue
                mask = smoothstep(0.0, PAD_FADE_M, d)
                wave = UNDULATION_M * fbm(e / 50.0, n / 50.0, SEED, 4)
                b = self._outside_bounds(e, n)
                hill = HILL_M * smoothstep(0.0, HILL_FADE_M, b) * (1.0 + 0.3 * fbm(e / 90.0, n / 90.0, SEED + 3, 3))
                out[j * GRID + i] = mask * wave + hill
        return out

    def ground_m(self, e, n):
        fi, fj = self.enu_to_vertex(e, n)
        i0, j0 = min(max(int(fi), 0), GRID - 2), min(max(int(fj), 0), GRID - 2)
        tx, ty = fi - i0, fj - j0
        h = self.heights
        a, b = h[j0 * GRID + i0], h[j0 * GRID + i0 + 1]
        c, d = h[(j0 + 1) * GRID + i0], h[(j0 + 1) * GRID + i0 + 1]
        return (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty

    def slope(self, i, j):
        i0, i1 = max(i - 1, 0), min(i + 1, GRID - 1)
        j0, j1 = max(j - 1, 0), min(j + 1, GRID - 1)
        h = self.heights
        gx = (h[j * GRID + i1] - h[j * GRID + i0]) / ((i1 - i0) * self.spacing)
        gy = (h[j1 * GRID + i] - h[j0 * GRID + i]) / ((j1 - j0) * self.spacing)
        return gx, gy

    # ---------------------------------------------------------------- surface

    def in_woodlot(self, e, n):
        return point_in_polygon(e, n, self.fx["layout"]["woodlotEN"])

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        path = self.fx["layout"]["pathM"]
        if any(gen_flora._seg_dist(e, n, a, b) <= 1.6 for a, b in zip(path, path[1:])):
            return textures["road"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.62:
            return textures["rock"]
        if self.in_woodlot(e, n):
            return textures["litter"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Daylight: the meadow is bright, the woodlot shaded, the refuge warm."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        v = 0.88 + 0.12 * sun
        if self.in_woodlot(e, n):
            v *= 0.72
        v *= 1.0 - 0.38 * smoothstep(4.0, 45.0, self.heights[j * GRID + i])   # darker, wooded hills
        warm = 0.10 * sun
        return (min(255, int(255 * v * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.6))),
                min(255, int(255 * v * 0.96)))

    def land(self, textures, cx, cy):
        gi0 = (cx - CELLS_X[0]) * N
        gj0 = (cy - CELLS_Y[0]) * N
        q, normals, colours = [], [], []
        for y in range(N + 1):
            for x in range(N + 1):
                i, j = gi0 + x, gj0 + y
                z = self.origin[2] + self.heights[j * GRID + i] * self.u
                q.append(int(math.floor(z / esm3.HEIGHT_SCALE + 0.5)))
                gx, gy = self.slope(i, j)
                norm = math.sqrt(gx * gx + gy * gy + 1.0)
                normals.append((int(round(-gx / norm * 127)), int(round(-gy / norm * 127)),
                                int(round(1.0 / norm * 127))))
                colours.append(self.colour_at(i, j))
        tex = [self.texture_at(textures, gi0 + tx * 4 + 2, gj0 + ty * 4 + 2) for ty in range(16) for tx in range(16)]
        return esm3.land(cx, cy, q, normals, colours, tex)

    # ---------------------------------------------------------------- props

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx = self.fx
        lay = fx["layout"]
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", fx["base"]["markM"], 0.0, 1.0)]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * gen_props.mk.PI * k / 24
            e, n = centre[0] + r * gen_props.mk.dsin(a), centre[1] + r * gen_props.mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        # The settlement fence: a stake every FENCE_STAKE_M along its line.
        fence = lay["settlementFenceM"]
        for a, b in zip(fence, fence[1:]):
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            steps = max(1, int(length / FENCE_STAKE_M))
            for k in range(steps):
                t = k / steps
                e, n = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                out.append(("ds_stake", [e, n, self.ground_m(e, n)], 0.0, 1.0))
        last = fence[-1]
        out.append(("ds_stake", [last[0], last[1], self.ground_m(last[0], last[1])], 0.0, 1.0))
        for e, n, yaw in SHED_POSITIONS:
            out.append(("ds_pump_house", [e, n, self.ground_m(e, n)], yaw, 1.0))
        # The hatch down to the White Dovers' basement (tools/gen_basement.py).
        h = gen_basement.LAYOUT["hatchM"]
        out.append(("ds_basement_hatch", [h[0], h[1], self.ground_m(h[0], h[1])], gen_basement.LAYOUT["hatchYawDeg"], 1.0))
        out += self._trees()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _keep_clear(self, e, n):
        """True where a tree would block a mark, a pad or a patrol's walk."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + 3.0) ** 2:
                return True
        for p in self.fx["layout"]["patrols"]:
            nodes = p["nodesM"] + [p["nodesM"][0]]
            for a, b in zip(nodes, nodes[1:]):
                if gen_flora._seg_dist(e, n, a, b) < 3.0:
                    return True
        patch = self.fx["obstructedPatch"]["centerM"]
        return (e - patch[0]) ** 2 + (n - patch[1]) ** 2 < 36.0

    def _trees(self):
        """Seeded woodlot trees on a jittered grid, and a few shrubs in the meadow."""
        out = []
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        models = ("ds_conifer_a", "ds_conifer_b", "ds_conifer_c", "ds_dead_tree_a")
        gi = 0
        n = n0
        while n <= n1:
            e = e0
            while e <= e1:
                gi += 1
                je = e + (hash01(gi, 1, SEED) - 0.5) * TREE_SPACING_M * 0.8
                jn = n + (hash01(gi, 2, SEED) - 0.5) * TREE_SPACING_M * 0.8
                roll = hash01(gi, 3, SEED)
                yaw = round(hash01(gi, 4, SEED) * 360.0, 1)
                scale = round(0.85 + 0.3 * hash01(gi, 5, SEED), 3)
                if self.in_woodlot(je, jn):
                    if roll < 0.82 and not self._keep_clear(je, jn):
                        model = models[int(hash01(gi, 6, SEED) * len(models)) % len(models)]
                        out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                elif roll < 0.035 and not self._keep_clear(je, jn) and self._pad_distance(je, jn) > 6.0:
                    out.append(("ds_shrub", [je, jn, self.ground_m(je, jn)], yaw, scale))
                e += TREE_SPACING_M
            n += TREE_SPACING_M
        # Scattered conifers on the hills past the map bounds break their outline.
        lo_e, lo_n = self.vertex_enu(0, 0)
        hi_e, hi_n = self.vertex_enu(GRID - 1, GRID - 1)
        gi = 0
        n = lo_n + HILL_TREE_M
        while n < hi_n - HILL_TREE_M:
            e = lo_e + HILL_TREE_M
            while e < hi_e - HILL_TREE_M:
                gi += 1
                je = e + (hash01(gi, 11, SEED) - 0.5) * HILL_TREE_M * 0.8
                jn = n + (hash01(gi, 12, SEED) - 0.5) * HILL_TREE_M * 0.8
                if self._outside_bounds(je, jn) > 12.0 and hash01(gi, 13, SEED) < 0.3:
                    model = models[int(hash01(gi, 14, SEED) * 3) % 3]
                    yaw = round(hash01(gi, 15, SEED) * 360.0, 1)
                    scale = round(0.9 + 0.4 * hash01(gi, 16, SEED), 3)
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                e += HILL_TREE_M
            n += HILL_TREE_M
        return out

    def cell_refs(self, refnum0, light_id, light_height_m):
        refs = {}
        c = self.fx["clearing"]["centerM"]
        places = self.placements() + [(light_id, (c[0], c[1], c[2] + light_height_m), 0.0, 1.0)]
        for k, (pid, (e, n, z), yaw, scale) in enumerate(places):
            x = self.origin[0] + e * self.u
            y = self.origin[1] + n * self.u
            cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
            rot = (0.0, 0.0, yaw * gen_props.mk.PI / 180.0)
            refs.setdefault(cell, []).append((refnum0 + k, pid, (x, y, self.origin[2] + z * self.u), rot, scale))
        return refs, len(places)

    def records(self, textures, refnum0, light_id, light_height_m):
        """The region, cells and land records, and the number of references used."""
        recs = [esm3.regn(REGION, [100, 0, 0, 0, 0, 0, 0, 0, 0, 0], (96, 128, 72))]
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, with the woodlot and the path drawn in."""
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
        step = 1.0 / MAP_PX_PER_M
        grid = [[self.ground_m(e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
                for py in range(h + 1)]
        path = self.fx["layout"]["pathM"]
        light = (-0.5, 0.5, 0.707)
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
                base = (0.26, 0.36, 0.22) if self.in_woodlot(e, n) else (0.46, 0.54, 0.34)
                k = 0.45 + 0.7 * shade
                if any(gen_flora._seg_dist(e, n, a, b) <= 1.3 for a, b in zip(path, path[1:])):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        return (f"home field: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m")


def point_in_polygon(e, n, poly):
    inside = False
    j = len(poly) - 1
    for i in range(len(poly)):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if (yi > n) != (yj > n) and e < (xj - xi) * (n - yi) / (yj - yi) + xi:
            inside = not inside
        j = i
    return inside


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0),
           (fx["base"]["id"], fx["base"]["markM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]
