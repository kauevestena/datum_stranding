"""The old quarry of mission 3 (specs/quarry.md): its land cells, props and map
backdrop, written into content/datum.omwaddon by tools/gen_valley.py.

The quarry lies east of the home field, in its own block of exterior cells,
with its ENU origin (B31's mark, the yard) at E.QUARRY_ORIGIN of
content/scripts/datum/enu.lua. Its anchors stand at many heights, from the
yard at 0 m to the rim at 22 m, so the ground is built in three layers:

1. a smooth surface through every anchor's height (inverse-distance weights
   on a coarse grid, interpolated to the vertices);
2. quarry terraces cut into it: benches every TERRACE_M with steep risers,
   only away from the anchors, the road, the ramp and the patrols' legs,
   which keep the smooth surface and so stay walkable;
3. a flat pad at each anchor, and along the haul road and the ramp, blended
   into the terraced ground over PAD_FADE_M.

Past the map bounds the land rises into the quarry's outer walls.

Like gen_valley.py: standard-library arithmetic and square roots only, so the
output is identical on every IEEE-754 machine.
"""
import math
import os

import esm3
import gen_flora
import gen_hides
import gen_props
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "quarry-03.json")
MAP_REL = os.path.join("textures", "datum", "map_quarry.png")

SEED = 3307  # change only on purpose: it reshapes the quarry
REGION = "old_quarry"
CELLS_X = range(30, 36)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
TERRACE_M = 4.0            # bench height
RISER = 0.35               # share of each bench step taken by its riser
PAD_FADE_M = 12.0
TERRACE_CLEAR_M = (6.0, 24.0)   # terraces fade in between these distances from the walked ground
ROUGH_M = 0.5              # small relief on benches and floor
WALL_M = 38.0              # height the outer walls reach past the map bounds
WALL_FADE_M = 70.0
TREE_SPACING_M = 9.0
HILL_TREE_M = 14.0
FENCE_STAKE_M = 3.0
MAP_PX_PER_M = 1.5

# The crusher housing by the yard and the sprayers' drums by the settling
# pond: (east, north, yaw), clear of marks, clues and patrols.
CRUSHER = (-46.0, 30.0, 90.0)
DRUMS = (138.0, -27.0, 30.0)

# The clue props (specs/quarry.md#clues): activators standing on the clues'
# positions, which is how the mission finds them (scripts/datum/mission.lua).
CLUE_PROPS = {
    "ds_quarry_pond": ("K31", "Settling pond", "ds_notice"),
    "ds_quarry_log": ("K32", "Foreman's log", "ds_field_book"),
    "ds_register_stub": ("K33", "Register stub", "ds_field_book"),
}


class Quarry:
    """The generated quarry for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        self.lines = self._lines()
        self.legs = self._legs()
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

    def _lines(self):
        """The haul road and the ramp: segments (a, b) whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for name in ("pathM", "rampM"):
            pts = lay[name]
            out += list(zip(pts, pts[1:]))
        return out

    def _legs(self):
        """The patrols' legs, closed loops."""
        out = []
        for p in self.fx["layout"]["patrols"]:
            nodes = p["nodesM"] + [p["nodesM"][0]]
            out += list(zip(nodes, nodes[1:]))
        return out

    def _walked(self, e, n):
        """Metres from the nearest pad, road, ramp or patrol leg (0 on one)."""
        best = 1e9
        for _, pe, pn, _, r in self.pads:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if d < best:
                best = d
        for a, b in self.lines + self.legs:
            d = _seg_param(e, n, a, b)[0] - 2.5
            if d < best:
                best = d
        return max(0.0, best)

    def _outside_bounds(self, e, n):
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        dx = max(e0 - e, 0.0, e - e1)
        dy = max(n0 - n, 0.0, n - n1)
        return math.sqrt(dx * dx + dy * dy)

    def _smooth(self, e, n):
        """Inverse-distance surface through every anchor's height."""
        num = den = 0.0
        for _, pe, pn, pz, _ in self.pads:
            d2 = (e - pe) ** 2 + (n - pn) ** 2
            if d2 < 1e-6:
                return pz
            w = 1.0 / d2 ** (IDW_POWER / 2.0)
            num += w * pz
            den += w
        return num / den

    def _terrace(self, h):
        """Benches every TERRACE_M with a riser over RISER of each step."""
        if h <= 0.0:
            return h
        f = h / TERRACE_M
        k = math.floor(f)
        t = f - k
        return (k + smoothstep(1.0 - RISER, 1.0, t)) * TERRACE_M

    def _pad_blend(self, e, n, ground):
        """Pads and the road and ramp corridors take their own height exactly;
        around them the ground blends in over PAD_FADE_M."""
        wsum, hsum = 0.0, 0.0
        for _, pe, pn, pz, r in self.pads:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if d <= 0.0:
                return pz
            if d < PAD_FADE_M:
                w = (1.0 - smoothstep(0.0, PAD_FADE_M, d)) ** 2 / (d * d)
                wsum += w
                hsum += w * pz
        for a, b in self.lines:
            d, t = _seg_param(e, n, a, b)
            d -= 2.5
            z = a[2] + (b[2] - a[2]) * t
            if d <= 0.0:
                return z
            if d < PAD_FADE_M:
                w = (1.0 - smoothstep(0.0, PAD_FADE_M, d)) ** 2 / (d * d)
                wsum += w
                hsum += w * z
        c = self.fx["clearing"]
        d = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) - c["penumbraRadiusM"]
        if d <= 0.0:
            return c["centerM"][2]
        if d < PAD_FADE_M:
            w = (1.0 - smoothstep(0.0, PAD_FADE_M, d)) ** 2 / (d * d)
            wsum += w
            hsum += w * c["centerM"][2]
        if wsum == 0.0:
            return ground
        wg = 1.0 / (PAD_FADE_M * PAD_FADE_M)
        return (hsum + wg * ground) / (wsum + wg)

    def _heights(self):
        # 1. The smooth surface on a coarse grid.
        cg = (GRID - 1) // COARSE + 1
        coarse = [0.0] * (cg * cg)
        for cj in range(cg):
            for ci in range(cg):
                e, n = self.vertex_enu(ci * COARSE, cj * COARSE)
                coarse[cj * cg + ci] = self._smooth(e, n)
        out = [0.0] * (GRID * GRID)
        for j in range(GRID):
            cj0 = min(j // COARSE, cg - 2)
            ty = (j - cj0 * COARSE) / COARSE
            for i in range(GRID):
                ci0 = min(i // COARSE, cg - 2)
                tx = (i - ci0 * COARSE) / COARSE
                a, b = coarse[cj0 * cg + ci0], coarse[cj0 * cg + ci0 + 1]
                c, d = coarse[(cj0 + 1) * cg + ci0], coarse[(cj0 + 1) * cg + ci0 + 1]
                smooth = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
                e, n = self.vertex_enu(i, j)
                # 2. Terraces, with a little relief, and the outer walls.
                mask = smoothstep(TERRACE_CLEAR_M[0], TERRACE_CLEAR_M[1], self._walked(e, n))
                g = smooth + mask * (self._terrace(smooth) - smooth) + ROUGH_M * fbm(e / 18.0, n / 18.0, SEED, 3)
                b_out = self._outside_bounds(e, n)
                g += WALL_M * smoothstep(0.0, WALL_FADE_M, b_out) * (1.0 + 0.3 * fbm(e / 70.0, n / 70.0, SEED + 3, 3))
                # 3. The pads.
                out[j * GRID + i] = self._pad_blend(e, n, g)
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

    def on_road(self, e, n, width):
        return any(_seg_param(e, n, a, b)[0] <= width for a, b in self.lines)

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        pond = _clue(self.fx, "K31")
        if (e - pond[0]) ** 2 + (n - pond[1]) ** 2 < 14.0 ** 2:
            return textures["mud"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.45:
            return textures["rock"]
        if self._outside_bounds(e, n) > 20.0:
            return textures["litter"]
        return textures["weeds"] if self.heights[j * GRID + i] > 9.0 else textures["road"]

    def colour_at(self, i, j):
        """Pale stone under a grey sky, the refuge warm, the risers darker."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        gx, gy = self.slope(i, j)
        steep = smoothstep(0.3, 0.9, math.sqrt(gx * gx + gy * gy))
        v = (0.86 + 0.14 * sun) * (1.0 - 0.25 * steep)
        warm = 0.12 * sun
        return (min(255, int(255 * v * (1.0 + warm))), min(255, int(255 * v * 0.97 * (1.0 + warm * 0.6))),
                min(255, int(255 * v * 0.90)))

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
        out = [("ds_benchmark", c["markM"], 0.0, 1.0) for c in fx["baseCandidates"]]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        for pid, (cid, _, _) in sorted(CLUE_PROPS.items()):
            k = _clue(fx, cid)
            out.append((pid, k, _bearing(k, centre), 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * gen_props.mk.PI * k / 24
            e, n = centre[0] + r * gen_props.mk.dsin(a), centre[1] + r * gen_props.mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        e, n, yaw = CRUSHER
        out.append(("ds_pump_house", [e, n, self.ground_m(e, n)], yaw, 1.0))
        e, n, yaw = DRUMS
        out.append(("ds_pipe_rack", [e, n, self.ground_m(e, n)], yaw, 1.0))
        # Stakes along the rim's edge, where the old crew fenced the drop.
        rim = lay["rimEN"]
        for a, b in zip(rim, rim[1:]):
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            steps = max(1, int(length / (FENCE_STAKE_M * 4)))
            for k in range(steps):
                t = k / steps
                e, n = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if not self._keep_clear(e, n):
                    out.append(("ds_stake", [e, n, self.ground_m(e, n)], 0.0, 1.0))
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _keep_clear(self, e, n):
        """True where a prop would block a mark, a pad, the road or a patrol's walk."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + 3.0) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        for p in self.fx["layout"]["patrols"]:
            nodes = p["nodesM"] + [p["nodesM"][0]]
            for a, b in zip(nodes, nodes[1:]):
                if gen_flora._seg_dist(e, n, a, b) < 3.0:
                    return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        for x in (CRUSHER, DRUMS):
            if (e - x[0]) ** 2 + (n - x[1]) ** 2 < 64.0:
                return True
        return False

    def _scatter(self):
        """Seeded boulders and a few dead trees and shrubs in the pit, conifers on the walls."""
        out = []
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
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
                scale = round(0.7 + 0.5 * hash01(gi, 5, SEED), 3)
                if not self._keep_clear(je, jn):
                    if roll < 0.07:
                        out.append(("ds_rock", [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                    elif roll < 0.10:
                        model = ("ds_dead_tree_a", "ds_dead_tree_b")[int(hash01(gi, 6, SEED) * 2) % 2]
                        out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                    elif roll < 0.14:
                        out.append(("ds_shrub", [je, jn, self.ground_m(je, jn)], yaw, scale))
                e += TREE_SPACING_M
            n += TREE_SPACING_M
        models = ("ds_conifer_a", "ds_conifer_b", "ds_dead_tree_a")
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
                if self._outside_bounds(je, jn) > 25.0 and hash01(gi, 13, SEED) < 0.22:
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
        places = self.placements() + gen_hides.placements(self.fx, self.ground_m) + [(light_id, (c[0], c[1], c[2] + light_height_m), 0.0, 1.0)]
        for k, (pid, (e, n, z), yaw, scale) in enumerate(places):
            x = self.origin[0] + e * self.u
            y = self.origin[1] + n * self.u
            cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
            rot = (0.0, 0.0, yaw * gen_props.mk.PI / 180.0)
            refs.setdefault(cell, []).append((refnum0 + k, pid, (x, y, self.origin[2] + z * self.u), rot, scale))
        return refs, len(places)

    def records(self, textures, refnum0, light_id, light_height_m):
        """The clue props, the region, cells and land records, and the number of references used."""
        recs = [esm3.acti(pid, gen_props.model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [0, 100, 0, 0, 0, 0, 0, 0, 0, 0], (120, 116, 104)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, benches by height, the road and ramp drawn in."""
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
        step = 1.0 / MAP_PX_PER_M
        grid = [[self.ground_m(e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
                for py in range(h + 1)]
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
                t = smoothstep(0.0, 24.0, z)
                base = (0.50 + 0.12 * t, 0.48 + 0.10 * t, 0.42 + 0.04 * t)
                k = 0.40 + 0.75 * shade
                if self.on_road(e, n, 1.3):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg and the ramp (rise over run), for the report."""
        worst, where = 0.0, "-"
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs.append(("ramp", self.fx["layout"]["rampM"]))
        for name, nodes in legs:
            for a, b in zip(nodes, nodes[1:]):
                length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
                steps = max(2, int(length / 1.0))
                prev = self.ground_m(a[0], a[1])
                for k in range(1, steps + 1):
                    t = k / steps
                    z = self.ground_m(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                    s = abs(z - prev) / (length / steps)
                    if s > worst:
                        worst, where = s, name
                    prev = z
        return worst, where

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        return (f"quarry: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}")


def _seg_param(e, n, a, b):
    """Distance from (e, n) to segment a-b, and the parameter of the nearest point."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dy * dy
    t = 0.0 if l2 == 0.0 else max(0.0, min(1.0, ((e - a[0]) * dx + (n - a[1]) * dy) / l2))
    px, py = a[0] + dx * t, a[1] + dy * t
    return math.sqrt((e - px) ** 2 + (n - py) ** 2), t


def _clue(fx, cid):
    for c in fx["clues"]:
        if c["id"] == cid:
            return c["positionM"]
    raise KeyError(cid)


def _bearing(a, b):
    """Yaw (degrees, clockwise from north) from a towards b."""
    return round(math.degrees(math.atan2(b[0] - a[0], b[1] - a[1])) % 360.0, 1)


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(c["id"], c["markM"], 4.0) for c in fx["baseCandidates"]]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"rampM.{k + 1}", node, 3.0) for k, node in enumerate(lay["rampM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]
