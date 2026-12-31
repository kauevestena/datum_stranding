"""The reed flats of mission 4 (specs/reed-flats.md): their land cells, props,
meshes and map backdrop, written into content/datum.omwaddon by
tools/gen_valley.py.

The flats lie east of the old quarry, in their own block of exterior cells,
with their ENU origin (B41's mark, by the fishing hut) at E.FLATS_ORIGIN of
content/scripts/datum/enu.lua. That origin stands only WATER_DEPTH_M above
the engine's water plane, so the open water of the flats is the water plane
itself, showing through wherever the ground dips under it. The ground:

1. a smooth surface through every anchor's height (inverse-distance weights
   on a coarse grid, interpolated to the vertices), all within two metres of
   the origin's height;
2. shallow pools sunk under the water away from the walked ground (pads,
   the levee road, the causeway and the patrols' legs), and the willow ditch
   cut along layout.ditchEN;
3. a flat pad at each anchor, and along the levee road and the causeway,
   blended into the marsh over PAD_FADE_M.

Past the map bounds the land rises into low, dry banks.

Like gen_valley.py: standard-library arithmetic and square roots only, so the
output is identical on every IEEE-754 machine.
"""
import math
import os

import esm3
import gen_flora
import gen_hides
import gen_props
import meshkit as mk
from gen_quarry import _bearing, _clue, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "flats-04.json")
MAP_REL = os.path.join("textures", "datum", "map_flats.png")

SEED = 4409  # change only on purpose: it reshapes the flats
REGION = "reed_flats"
CELLS_X = range(40, 46)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
PAD_FADE_M = 12.0
POOL_M = 1.9               # how far the pools sink below the smooth surface
POOL_CLEAR_M = (6.0, 18.0)  # pools fade in between these distances from the walked ground
DITCH_M = 1.1              # the willow ditch's depth
DITCH_HALF_M = (1.5, 4.5)  # its flat bottom and its banks' outer edge, from its line
ROUGH_M = 0.12             # small relief on the mud
BANK_M = 5.0               # height the banks reach past the map bounds
BANK_FADE_M = 60.0
WILLOW_SPACING_M = 7.0
REED_SPACING_M = 6.0
BANK_TREE_M = 14.0
MAP_PX_PER_M = 1.5

# The pump house by B42: (east, north, yaw), clear of marks, paths and patrols.
PUMP_HOUSE = (30.0, 50.0, 45.0)

# The clue props (specs/reed-flats.md#clues): activators standing on the
# clues' positions, which is how the mission finds them
# (scripts/datum/mission.lua). The tally board hangs on the fishing hut.
CLUE_PROPS = {
    "ds_flats_outfall": ("K41", "Drain outfall", "ds_culvert"),
    "ds_flats_duster": ("K42", "Duster wreck", "ds_duster_wreck"),
    "ds_flats_tally": ("K43", "Tally board", "ds_notice"),
}

# The flats' own statics (their meshes are built here).
STATICS = ("ds_fishing_hut", "ds_willow", "ds_reeds")


class Flats:
    """The generated flats for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.water_m = -origin[2] / units_per_metre
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        self.lines = self._lines()
        self.legs = self._legs()
        self.ditch = list(zip(fx["layout"]["ditchEN"], fx["layout"]["ditchEN"][1:]))
        self.hut = self._hut()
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
        """The levee road and the causeway: segments (a, b) whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for name in ("pathM", "causewayM"):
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

    def _hut(self):
        """The fishing hut (east, north, yaw): its front wall just behind the tally
        board, which faces the refuge's centre."""
        k = _clue(self.fx, "K43")
        c = self.fx["clearing"]["centerM"]
        de, dn = k[0] - c[0], k[1] - c[1]
        d = math.sqrt(de * de + dn * dn)
        back = HUT_HALF_DEPTH_M - 0.17
        return k[0] + de / d * back, k[1] + dn / d * back, _bearing(k, c)

    def _walked(self, e, n):
        """Metres from the nearest pad, road, causeway or patrol leg (0 on one)."""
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

    def _ditch_dist(self, e, n):
        return min(_seg_param(e, n, a, b)[0] for a, b in self.ditch)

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

    def _pad_blend(self, e, n, ground):
        """Pads and the road and causeway corridors take their own height exactly;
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
                g = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
                e, n = self.vertex_enu(i, j)
                # 2. Pools and the ditch, away from the walked ground, a little
                # relief, and the banks past the bounds.
                walked = self._walked(e, n)
                b_out = self._outside_bounds(e, n)
                inside = 1.0 - smoothstep(0.0, 25.0, b_out)
                pool = smoothstep(-0.15, 0.3, fbm(e / 34.0, n / 34.0, SEED, 3))
                g -= POOL_M * pool * smoothstep(POOL_CLEAR_M[0], POOL_CLEAR_M[1], walked) * inside
                cut = 1.0 - smoothstep(DITCH_HALF_M[0], DITCH_HALF_M[1], self._ditch_dist(e, n))
                g -= DITCH_M * cut * smoothstep(3.0, 6.0, walked)
                g += ROUGH_M * fbm(e / 9.0, n / 9.0, SEED + 1, 3)
                g += BANK_M * smoothstep(0.0, BANK_FADE_M, b_out) * (1.0 + 0.3 * fbm(e / 60.0, n / 60.0, SEED + 3, 3))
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
        if self.heights[j * GRID + i] < self.water_m + 0.45:
            return textures["mud"]
        if self._outside_bounds(e, n) > 20.0:
            return textures["litter"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Grey-green mud under the mist, the sandbank warm, the shallows darker."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        wet = 1.0 - smoothstep(self.water_m - 0.2, self.water_m + 0.6, self.heights[j * GRID + i])
        v = (0.80 + 0.20 * sun) * (1.0 - 0.3 * wet)
        warm = 0.12 * sun
        return (min(255, int(255 * v * 0.94 * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.6))),
                min(255, int(255 * v * 0.86)))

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
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", c["markM"], 0.0, 1.0) for c in fx["baseCandidates"]]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        for pid, (cid, _, _) in sorted(CLUE_PROPS.items()):
            k = _clue(fx, cid)
            out.append((pid, k, _bearing(k, centre), 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        e, n, yaw = self.hut
        out.append(("ds_fishing_hut", [e, n, self.ground_m(e, n)], yaw, 1.0))
        e, n, yaw = PUMP_HOUSE
        out.append(("ds_pump_house", [e, n, self.ground_m(e, n)], yaw, 1.0))
        # The reed beds that block the causeway until the facão cuts them.
        for p in fx["layout"]["brushPatches"]:
            out.append(("ds_brush_patch", p["centerM"], 0.0, 1.0))
        out += self._willows()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _keep_clear(self, e, n, margin=3.0):
        """True where a prop would block a mark, a pad, the road, the causeway or a patrol's walk."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        for a, b in self.legs:
            if _seg_param(e, n, a, b)[0] < margin:
                return True
        for p in self.fx["layout"]["brushPatches"]:
            if (e - p["centerM"][0]) ** 2 + (n - p["centerM"][1]) ** 2 < (p["radiusM"] + 3.0) ** 2:
                return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        for x in (PUMP_HOUSE, self.hut):
            if (e - x[0]) ** 2 + (n - x[1]) ** 2 < 64.0:
                return True
        return False

    def _willows(self):
        """Willows along both banks of the ditch, their crowns the WILLOWS cover."""
        out = []
        k = 0
        for a, b in self.ditch:
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            ue, un = (b[0] - a[0]) / length, (b[1] - a[1]) / length
            steps = max(1, int(length / WILLOW_SPACING_M))
            for s in range(steps):
                k += 1
                t = (s + 0.5) / steps
                side = 1.0 if k % 2 else -1.0
                off = side * (4.0 + 2.5 * hash01(k, 21, SEED))
                e = a[0] + (b[0] - a[0]) * t - un * off
                n = a[1] + (b[1] - a[1]) * t + ue * off
                if not self._keep_clear(e, n):
                    yaw = round(hash01(k, 22, SEED) * 360.0, 1)
                    scale = round(0.85 + 0.35 * hash01(k, 23, SEED), 3)
                    out.append(("ds_willow", [e, n, self.ground_m(e, n) - 0.2], yaw, scale))
        return out

    def _scatter(self):
        """Seeded reed tufts in the shallows, a few dead trees on the flats, willows
        and dead trees on the banks."""
        out = []
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        gi = 0
        n = n0
        while n <= n1:
            e = e0
            while e <= e1:
                gi += 1
                je = e + (hash01(gi, 1, SEED) - 0.5) * REED_SPACING_M * 0.8
                jn = n + (hash01(gi, 2, SEED) - 0.5) * REED_SPACING_M * 0.8
                roll = hash01(gi, 3, SEED)
                yaw = round(hash01(gi, 4, SEED) * 360.0, 1)
                scale = round(0.75 + 0.5 * hash01(gi, 5, SEED), 3)
                if not self._keep_clear(je, jn, margin=2.0):
                    z = self.ground_m(je, jn)
                    if z < self.water_m + 0.9 and roll < 0.38:
                        out.append(("ds_reeds", [je, jn, max(z, self.water_m - 0.6) - 0.1], yaw, scale))
                    elif z >= self.water_m + 0.9 and roll < 0.015:
                        model = ("ds_dead_tree_a", "ds_dead_tree_b")[int(hash01(gi, 6, SEED) * 2) % 2]
                        out.append((model, [je, jn, z - 0.2], yaw, scale))
                e += REED_SPACING_M
            n += REED_SPACING_M
        models = ("ds_willow", "ds_dead_tree_a", "ds_willow", "ds_dead_tree_b")
        lo_e, lo_n = self.vertex_enu(0, 0)
        hi_e, hi_n = self.vertex_enu(GRID - 1, GRID - 1)
        gi = 0
        n = lo_n + BANK_TREE_M
        while n < hi_n - BANK_TREE_M:
            e = lo_e + BANK_TREE_M
            while e < hi_e - BANK_TREE_M:
                gi += 1
                je = e + (hash01(gi, 11, SEED) - 0.5) * BANK_TREE_M * 0.8
                jn = n + (hash01(gi, 12, SEED) - 0.5) * BANK_TREE_M * 0.8
                if self._outside_bounds(je, jn) > 25.0 and hash01(gi, 13, SEED) < 0.2:
                    model = models[int(hash01(gi, 14, SEED) * 4) % 4]
                    yaw = round(hash01(gi, 15, SEED) * 360.0, 1)
                    scale = round(0.9 + 0.4 * hash01(gi, 16, SEED), 3)
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                e += BANK_TREE_M
            n += BANK_TREE_M
        return out

    def cell_refs(self, refnum0, light_id, light_height_m):
        refs = {}
        c = self.fx["clearing"]["centerM"]
        places = self.placements() + gen_hides.placements(self.fx, self.ground_m) + [(light_id, (c[0], c[1], c[2] + light_height_m), 0.0, 1.0)]
        for k, (pid, (e, n, z), yaw, scale) in enumerate(places):
            x = self.origin[0] + e * self.u
            y = self.origin[1] + n * self.u
            cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
            rot = (0.0, 0.0, yaw * mk.PI / 180.0)
            refs.setdefault(cell, []).append((refnum0 + k, pid, (x, y, self.origin[2] + z * self.u), rot, scale))
        return refs, len(places)

    def records(self, textures, refnum0, light_id, light_height_m):
        """The flats' statics and clue props, the region, cells and land records,
        and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs += [esm3.acti(pid, model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [0, 0, 100, 0, 0, 0, 0, 0, 0, 0], (92, 104, 96)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, open water drawn flat, the road
        and causeway drawn in."""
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
                t = smoothstep(self.water_m, self.water_m + 3.0, z)
                base = (0.44 + 0.10 * t, 0.50 + 0.06 * t, 0.40 + 0.02 * t)
                k = 0.45 + 0.7 * shade
                if z < self.water_m:
                    base, k = (0.36, 0.44, 0.46), 0.9
                if self.on_road(e, n, 1.3):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg and the causeway (rise over run), for the report."""
        worst, where = 0.0, "-"
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs.append(("causeway", self.fx["layout"]["causewayM"]))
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

    def wet_walk(self):
        """The lowest ground under water on any patrol leg, the road or the causeway (m, 0 if dry)."""
        worst = 0.0
        legs = [p["nodesM"] + [p["nodesM"][0]] for p in self.fx["layout"]["patrols"]]
        legs += [self.fx["layout"]["pathM"], self.fx["layout"]["causewayM"]]
        for nodes in legs:
            for a, b in zip(nodes, nodes[1:]):
                length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
                for k in range(max(2, int(length)) + 1):
                    t = k / max(2, int(length))
                    z = self.ground_m(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
                    worst = max(worst, self.water_m - z)
        return worst

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        inside = [self.heights[j * GRID + i] for j in range(GRID) for i in range(GRID)
                  if e0 <= self.vertex_enu(i, j)[0] <= e1 and n0 <= self.vertex_enu(i, j)[1] <= n1]
        under = sum(1 for z in inside if z < self.water_m) / len(inside)
        return (f"flats: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, water at "
                f"{self.water_m:.2f} m over {100 * under:.0f}% of the mapped ground, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"deepest walked water {self.wet_walk():.2f} m")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(c["id"], c["markM"], 4.0) for c in fx["baseCandidates"]]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(b["id"], b["centerM"], 3.0) for b in lay["brushPatches"]]
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"causewayM.{k + 1}", node, 3.0) for k, node in enumerate(lay["causewayM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

HUT_HALF_WIDTH_M, HUT_HALF_DEPTH_M = 2.2, 1.6


def fishing_hut():
    """The fishers' hut on the sandbank: plank walls 2.3 m high under a lean-to roof,
    its doorway in the front wall (local +Y) east of the tally board."""
    m = mk.Mesh()
    w, d, th = HUT_HALF_WIDTH_M, HUT_HALF_DEPTH_M, 0.12
    m.box("wood", (-w - 0.1, -d - 0.1, -0.3), (w + 0.1, d + 0.1, 0.1), tile=1.5)  # floor on stilts
    for x in (-w, w):
        for y in (-d, d):
            m.box("deadwood", (x - 0.09, y - 0.09, -0.6), (x + 0.09, y + 0.09, 0.1), collide=False)
    m.box("wood", (-w, -d, 0.1), (w, -d + th, 2.0), tile=1.2)                 # back wall
    for x0, x1 in ((-w, -w + th), (w - th, w)):                               # side walls
        m.box("wood", (x0, -d + th, 0.1), (x1, d - th, 2.3), tile=1.2)
    door0, door1 = 0.7, 1.6
    m.box("wood", (-w, d - th, 0.1), (door0, d, 2.3), tile=1.2)               # front wall, west of the door
    m.box("wood", (door1, d - th, 0.1), (w, d, 2.3), tile=1.2)
    m.box("wood", (door0, d - th, 1.95), (door1, d, 2.3), tile=1.2)           # lintel
    roof = mk.Transform(at=(0.0, 0.0, 2.15), tilt=8.0)
    m.box("deadwood", (-w - 0.35, -d - 0.45, 0.0), (w + 0.35, d + 0.45, 0.08), roof, tile=1.5, collide=False)
    # Nets drying on a rail by the back wall, and a beached skiff.
    m.box("deadwood", (-w + 0.3, -d - 0.6, 1.1), (w - 0.3, -d - 0.55, 1.15), collide=False)
    m.box("brush", (-w + 0.4, -d - 0.6, 0.35), (w - 0.6, -d - 0.57, 1.1), tile=0.6, collide=False)
    skiff = mk.Transform(at=(w + 1.4, 0.2, 0.05), yaw=12.0)
    m.box("wood", (-0.55, -1.9, 0.0), (0.55, 1.9, 0.35), skiff, tile=1.0)
    return m


def willow(seed):
    """A crack willow: a leaning, forked trunk and drooping curtains of leaves."""
    m = mk.Mesh()
    lean = 6.0 + 10.0 * hash01(seed, 1, SEED)
    trunk = mk.Transform(yaw=hash01(seed, 2, SEED) * 360.0, tilt=lean)
    m.cylinder("bark", 0.28, -0.4, 3.2, trunk, segments=7, radius_top=0.18, tile=1.5, collide=False)
    m.merge_collision_box((-0.25, -0.25, 0.0), (0.25, 0.25, 2.2))
    top = trunk((0.0, 0.0, 3.0))
    for k in range(3):
        fork = mk.Transform(at=top, yaw=120.0 * k + 40.0 * hash01(seed, 3 + k, SEED), tilt=28.0)
        m.cylinder("bark", 0.12, 0.0, 2.6, fork, segments=5, radius_top=0.05, tile=1.0, collide=False)
    for k in range(7):
        a = 2 * mk.PI * k / 7 + hash01(seed, 10 + k, SEED)
        d = 1.2 + 1.3 * hash01(seed, 20 + k, SEED)
        x, y = top[0] + d * mk.dsin(a), top[1] + d * mk.dcos(a)
        r = 1.3 + 0.7 * hash01(seed, 30 + k, SEED)
        z1 = top[2] + 2.2 + 0.8 * hash01(seed, 40 + k, SEED)
        curtain = mk.Transform(at=(x, y, 0.0))
        m.cylinder("needles", r, 1.4 + 0.8 * hash01(seed, 50 + k, SEED), z1, curtain, segments=7,
                   radius_top=r * 0.35, tile=1.0, collide=False)
    return m


def reeds(seed):
    """A tuft of reeds: thin stalks, some with dark seed heads. Not collidable."""
    m = mk.Mesh().passable()
    for k in range(18):
        a = hash01(k, seed, SEED + 60) * 360.0
        d = 0.7 * math.sqrt(hash01(k, seed, SEED + 61))
        x, y = d * mk.dsin(a * mk.PI / 180), d * mk.dcos(a * mk.PI / 180)
        h = 1.3 + 0.9 * hash01(k, seed, SEED + 62)
        tf = mk.Transform(at=(x, y, -0.1), yaw=a, tilt=(hash01(k, seed, SEED + 63) - 0.5) * 24)
        m.cylinder("brush", 0.02, 0.0, h, tf, segments=3, radius_top=0.006, tile=0.5, collide=False)
        if k % 3 == 0:
            m.cylinder("bark", 0.035, h - 0.25, h - 0.02, tf, segments=4, tile=0.3, collide=False)
    return m


def culvert():
    """K41: the plantation drain's outfall, a concrete pipe mouth in a headwall,
    facing local +Y, a pale stain in the mud below it."""
    m = mk.Mesh()
    m.box("concrete", (-1.3, -0.5, -0.4), (1.3, 0.0, 1.3), tile=1.5)
    pipe = mk.Transform(at=(0.0, -2.5, 0.45), tilt=-90.0)
    m.cylinder("concrete", 0.55, 0.0, 2.6, pipe, segments=12, tile=1.2, collide=False, caps=False)
    m.cylinder("rust", 0.42, 2.58, 2.62, pipe, segments=12, tile=0.6, collide=False)
    m.box("paper", (-0.9, 0.05, -0.05), (0.9, 2.4, -0.02), tile=1.0, collide=False)
    for k in range(5):
        m.box("deadwood", (-0.7 + 0.3 * k, 0.6 + 0.3 * k, -0.02), (-0.6 + 0.3 * k, 1.4 + 0.3 * k, 0.03),
              mk.Transform(yaw=20.0 * k), collide=False)
    return m


def duster_wreck():
    """K42: a crop-duster nose-down in the reeds, its spray booms snapped, along local +Y."""
    m = mk.Mesh()
    body = mk.Transform(at=(0.0, 0.0, -0.3), tilt=-62.0)
    m.cylinder("paint", 0.55, 0.0, 6.5, body, segments=10, radius_top=0.25, tile=1.5)
    m.cylinder("rust", 0.6, -0.4, 0.0, body, segments=10, tile=0.8, collide=False)      # engine
    wing = mk.Transform(at=body((0.0, 0.0, 1.6)), tilt=-62.0, roll=8.0)
    m.box("paint", (-5.0, -0.06, -0.9), (5.0, 0.06, 0.9), wing, tile=2.0, collide=False)
    tail = mk.Transform(at=body((0.0, 0.0, 6.3)), tilt=-62.0)
    m.box("paint", (-1.6, -0.04, -0.4), (1.6, 0.04, 0.4), tail, tile=1.0, collide=False)
    m.box("paint", (-0.04, -1.1, -0.4), (0.04, 0.4, 0.4), mk.Transform(at=body((0.0, 0.3, 6.1)), tilt=-62.0),
          tile=1.0, collide=False)
    for x, yaw in ((-3.5, 18.0), (3.2, -24.0)):
        boom = mk.Transform(at=(x, 1.2, 0.15), yaw=yaw, tilt=-90.0)
        m.cylinder("rust", 0.04, 0.0, 3.2, boom, segments=5, collide=False)
        m.box("deadwood", (-0.2, 0.4, -0.08), (0.2, 2.8, 0.08), boom, tile=0.4, collide=False)
    return m


MESHES = {"ds_fishing_hut": fishing_hut, "ds_willow": lambda: willow(3), "ds_reeds": lambda: reeds(5),
          "ds_culvert": culvert, "ds_duster_wreck": duster_wreck}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_flats.py")
            for mid, build in MESHES.items()}
