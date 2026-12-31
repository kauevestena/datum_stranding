"""The silent watchpost of mission 5 (specs/watchpost.md): its land cells, props,
meshes and map backdrop, written into content/datum.omwaddon by
tools/gen_valley.py.

The watchpost lies east of the reed flats, in its own block of exterior cells,
with its ENU origin (B51's mark, the post's benchmark) at E.WATCHPOST_ORIGIN
of content/scripts/datum/enu.lua. The ground is built like the flats':

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the grass ridge itself (its crest along
   CREST_EN, falling gently toward B51 and more steeply beyond, where the hut
   stands), plus each anchor's difference from it spread by inverse-distance
   weights that fade to nothing RESIDUAL_REACH_M from the anchors;
2. a little relief on the grass, away from the walked ground (pads, the
   cart track and the patrols' legs);
3. a flat pad at each anchor, and along the cart track, blended into the
   grass over PAD_FADE_M.

Past the map bounds the land rises into low hills.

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
from gen_quarry import _bearing, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "watchpost-05.json")
MAP_REL = os.path.join("textures", "datum", "map_watchpost.png")

SEED = 5101  # change only on purpose: it reshapes the ridge
REGION = "watchpost_ridge"
CELLS_X = range(50, 56)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the ridge fades out beyond this
# The ridge (specs/watchpost.md#layout): its crest (east, north, height) from
# the ridge's west end by W02, highest at W03, round to its east end by W04.
# It falls on a bell curve over CREST_NEAR_M toward B51, to the pasture's
# level, and over CREST_FAR_M beyond, to the upland's FAR_M (PASTURE_M past
# the crest's west and south ends).
CREST_EN = ((40.0, 88.0, 5.5), (95.0, 104.0, 8.0), (150.0, 112.0, 9.2), (186.0, 84.0, 8.0), (196.0, 20.0, 6.0))
CREST_NEAR_M, CREST_FAR_M = 55.0, 40.0
FAR_M = 5.0
PASTURE_M, UPLAND_WEST_E, UPLAND_SOUTH_N = 2.0, (-20.0, 60.0), (-10.0, 50.0)
SIDE_BLEND_M = 12.0
PAD_FADE_M = 12.0
ROUGH_M = 0.35             # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILL_M = 9.0               # height the hills reach past the map bounds
HILL_FADE_M = 70.0
SCRUB_SPACING_M = 4.0
TREE_SPACING_M = 12.0
MAP_PX_PER_M = 1.5
CONTOUR_M = 1.0

# The story's props (specs/watchpost.md#the-crew): activators on the bodies'
# positions and the terminal's, which is how the mission finds them
# (scripts/datum/mission.lua, C3.4). Record names show on the engine's
# tooltip and are not localized (M6).
CREW_PROP = "ds_wp_crew_{id}"
CREW_NAME = "Watchpost crew"
TERMINAL_PROP = "ds_wp_terminal"
TERMINAL_NAME = "Field terminal"
# The planted spoofer (specs/watchpost.md#the-planted-spoofer), a static: E
# finds it by where it stands (domain/spoof.lua), and with no tooltip nothing
# gives it away before the filter locks. Shrubs hide it, but for the side
# facing the mark it was planted against.
SPOOFER_PROP = "ds_wp_spoofer"
SPOOFER_SHRUBS, SPOOFER_SHRUB_M = 7, 1.7

# The watchpost's own statics (their meshes are built here).
STATICS = ("ds_watchpost_hut", SPOOFER_PROP)


class Watchpost:
    """The generated watchpost for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        self._residual_base = {(pe, pn): self._ridge(pe, pn) for _, pe, pn, _, _ in self.pads}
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
        """The cart track: segments (a, b) whose height runs a to b."""
        pts = self.fx["layout"]["pathM"]
        return list(zip(pts, pts[1:]))

    def _legs(self):
        """The patrols' legs, closed loops."""
        out = []
        for p in self.fx["layout"]["patrols"]:
            nodes = p["nodesM"] + [p["nodesM"][0]]
            out += list(zip(nodes, nodes[1:]))
        return out

    def _walked(self, e, n):
        """Metres from the nearest pad, the track or a patrol leg (0 on one)."""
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

    def _ridge(self, e, n):
        """The ridge alone: the crest's height on it, falling to the pasture on
        B51's side and to the upland beyond, the two sides blended over
        SIDE_BLEND_M either side of the crest's line so that past its ends the
        ground stays smooth."""
        best, signed, top = 1e9, 0.0, 0.0
        b = self.fx["base"]["markM"]
        for a, c in zip(CREST_EN, CREST_EN[1:]):
            d, t = _seg_param(e, n, a, c)
            if d < best:
                length = math.sqrt((c[0] - a[0]) ** 2 + (c[1] - a[1]) ** 2)
                cross = ((c[0] - a[0]) * (n - a[1]) - (c[1] - a[1]) * (e - a[0])) / length
                cross_b = (c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])
                best, signed, top = d, (cross if cross_b > 0.0 else -cross), a[2] + (c[2] - a[2]) * t
        near = top * math.exp(-(best / CREST_NEAR_M) ** 2)
        # The upland behind the crest sinks to the pasture's level west of its end.
        level = PASTURE_M + (FAR_M - PASTURE_M) * (smoothstep(UPLAND_WEST_E[0], UPLAND_WEST_E[1], e)
                                                   * smoothstep(UPLAND_SOUTH_N[0], UPLAND_SOUTH_N[1], n))
        far = level + (top - level) * math.exp(-(best / CREST_FAR_M) ** 2)
        w = smoothstep(-SIDE_BLEND_M, SIDE_BLEND_M, signed)
        return far + (near - far) * w

    def _smooth(self, e, n):
        """The ridge plus every anchor's difference from it, by inverse-distance
        weights that fade beyond RESIDUAL_REACH_M, so each anchor's height is met."""
        num = 0.0
        den = 1.0 / RESIDUAL_REACH_M ** IDW_POWER
        for _, pe, pn, pz, _ in self.pads:
            d2 = (e - pe) ** 2 + (n - pn) ** 2
            if d2 < 1e-6:
                return pz
            w = 1.0 / d2 ** (IDW_POWER / 2.0)
            num += w * (pz - self._residual_base[(pe, pn)])
            den += w
        return self._ridge(e, n) + num / den

    def _pad_blend(self, e, n, ground):
        """Pads and the track take their own height exactly; around them the
        ground blends in over PAD_FADE_M."""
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
                # 2. Relief away from the walked ground, and the hills past the bounds.
                walked = self._walked(e, n)
                b_out = self._outside_bounds(e, n)
                g += ROUGH_M * fbm(e / 14.0, n / 14.0, SEED + 1, 3) * smoothstep(ROUGH_CLEAR_M[0], ROUGH_CLEAR_M[1],
                                                                                 walked)
                g += HILL_M * smoothstep(0.0, HILL_FADE_M, b_out) * (1.0 + 0.4 * fbm(e / 70.0, n / 70.0, SEED + 3, 3))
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

    def in_scrub(self, e, n):
        """Inside the crest's SCRUB cover region (even-odd rule)."""
        for r in self.fx["coverRegions"]:
            poly = r.get("polygonEN")
            if not poly:
                continue
            inside = False
            for k in range(len(poly)):
                (x0, y0), (x1, y1) = poly[k], poly[(k + 1) % len(poly)]
                if (y0 > n) != (y1 > n) and e < x0 + (n - y0) * (x1 - x0) / (y1 - y0):
                    inside = not inside
            if inside:
                return True
        return False

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        if self.in_scrub(e, n):
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.5:
            return textures["rock"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Dry grass under an overcast sky, the refuge warm, the ridge paler."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        high = smoothstep(2.0, 9.0, self.heights[j * GRID + i])
        v = (0.82 + 0.18 * sun) * (0.94 + 0.08 * high)
        warm = 0.12 * sun
        return (min(255, int(255 * v * 0.97 * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.6))),
                min(255, int(255 * v * 0.82)))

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

    def hut(self):
        """The hut (east, north, yaw): its door (local +Y) facing the last body."""
        st = self.fx["story"]
        h = st["hutM"]
        carrier = next(c for c in st["crew"] if c["id"] == st["driveCarrierId"])
        return h[0], h[1], _bearing(h, carrier["positionM"])

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx = self.fx
        st = fx["story"]
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", fx["base"]["markM"], 0.0, 1.0)]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        e, n, yaw = self.hut()
        out.append(("ds_watchpost_hut", [e, n, st["hutM"][2]], yaw, 1.0))
        out.append((TERMINAL_PROP, st["terminalM"], yaw, 1.0))
        out += self._spoofer()
        # The crew where they fell, heads toward the hut, as if they ran for it.
        for k, c in enumerate(st["crew"]):
            p = c["positionM"]
            heading = _bearing(p, st["hutM"]) + (hash01(k, 31, SEED) - 0.5) * 50.0
            out.append((CREW_PROP.format(id=c["id"]), p, round(heading % 360.0, 1), 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        out += self._scrub()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _spoofer(self):
        """The planted spoofer, its antenna toward the nearest mark, in its shrubs."""
        s = self.fx["story"]["spoofer"]["positionM"]
        mark = min((p["markM"] for p in self.fx["points"]), key=lambda m: (m[0] - s[0]) ** 2 + (m[1] - s[1]) ** 2)
        facing = _bearing(s, mark)
        out = [(SPOOFER_PROP, s, facing, 1.0)]
        for k in range(SPOOFER_SHRUBS):
            a = (facing + 360.0 * (k + 1) / (SPOOFER_SHRUBS + 1)) * mk.PI / 180.0
            r = SPOOFER_SHRUB_M * (0.85 + 0.4 * hash01(k, 51, SEED))
            e, n = s[0] + r * mk.dsin(a), s[1] + r * mk.dcos(a)
            out.append(("ds_shrub", [e, n, self.ground_m(e, n) - 0.1], round(hash01(k, 52, SEED) * 360.0, 1),
                        round(0.8 + 0.3 * hash01(k, 53, SEED), 3)))
        return out

    def _keep_clear(self, e, n, margin=3.0):
        """True where a prop would block a mark, a pad, the track or a patrol's walk."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        for a, b in self.legs:
            if _seg_param(e, n, a, b)[0] < margin:
                return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        h = self.fx["story"]["hutM"]
        if (e - h[0]) ** 2 + (n - h[1]) ** 2 < 49.0:
            return True
        return False

    def _scrub(self):
        """Shrubs on the crest, thick enough to read as the SCRUB cover."""
        out = []
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        gi = 0
        n = n0
        while n <= n1:
            e = e0
            while e <= e1:
                gi += 1
                je = e + (hash01(gi, 1, SEED) - 0.5) * SCRUB_SPACING_M * 0.8
                jn = n + (hash01(gi, 2, SEED) - 0.5) * SCRUB_SPACING_M * 0.8
                if self.in_scrub(je, jn) and hash01(gi, 3, SEED) < 0.55 and not self._keep_clear(je, jn, 1.5):
                    yaw = round(hash01(gi, 4, SEED) * 360.0, 1)
                    scale = round(0.7 + 0.5 * hash01(gi, 5, SEED), 3)
                    out.append(("ds_shrub", [je, jn, self.ground_m(je, jn) - 0.1], yaw, scale))
                e += SCRUB_SPACING_M
            n += SCRUB_SPACING_M
        return out

    def _scatter(self):
        """A few shrubs and dead trees on the pasture, conifers on the hills."""
        out = []
        lo_e, lo_n = self.vertex_enu(0, 0)
        hi_e, hi_n = self.vertex_enu(GRID - 1, GRID - 1)
        gi = 0
        n = lo_n + TREE_SPACING_M
        while n < hi_n - TREE_SPACING_M:
            e = lo_e + TREE_SPACING_M
            while e < hi_e - TREE_SPACING_M:
                gi += 1
                je = e + (hash01(gi, 11, SEED) - 0.5) * TREE_SPACING_M * 0.8
                jn = n + (hash01(gi, 12, SEED) - 0.5) * TREE_SPACING_M * 0.8
                roll = hash01(gi, 13, SEED)
                yaw = round(hash01(gi, 15, SEED) * 360.0, 1)
                scale = round(0.85 + 0.4 * hash01(gi, 16, SEED), 3)
                out_m = self._outside_bounds(je, jn)
                if out_m > 25.0 and roll < 0.3:
                    model = ("ds_conifer_a", "ds_conifer_b", "ds_dead_tree_a", "ds_conifer_c")[
                        int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                elif out_m == 0.0 and roll < 0.06 and not self.in_scrub(je, jn) and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_dead_tree_b", "ds_shrub", "ds_rock")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += TREE_SPACING_M
            n += TREE_SPACING_M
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
        """The watchpost's statics and story props, the region, cells and land
        records, and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs += [esm3.acti(CREW_PROP.format(id=c["id"]), model_path("ds_wp_body"), CREW_NAME)
                 for c in self.fx["story"]["crew"]]
        recs.append(esm3.acti(TERMINAL_PROP, model_path(TERMINAL_PROP), TERMINAL_NAME))
        recs.append(esm3.regn(REGION, [0, 0, 0, 100, 0, 0, 0, 0, 0, 0], (98, 104, 84)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, the cart track drawn in and the
        crest's scrub darker."""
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
                t = smoothstep(0.0, 10.0, z)
                base = (0.46 + 0.20 * t, 0.52 + 0.10 * t, 0.36 + 0.06 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M, so the ridge reads on the map.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_scrub(e, n):
                    base = (0.36, 0.42, 0.30)
                if self.on_road(e, n, 1.3):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg, the track and the way over the
        crest to the hut (rise over run), for the report."""
        worst, where = 0.0, "-"
        st = self.fx["story"]
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs.append(("track", self.fx["layout"]["pathM"]))
        crest = [p["markM"] for p in self.fx["points"] if p["id"] == "W03"]
        legs.append(("crew", crest + [c["positionM"] for c in st["crew"]] + [st["hutM"]]))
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

    def hut_hidden(self, eye_m=1.7, roof_m=2.5):
        """True when the ground hides the hut's roof from a standing eye at B51."""
        b = self.fx["base"]["markM"]
        h = self.fx["story"]["hutM"]
        z0, z1 = b[2] + eye_m, h[2] + roof_m
        steps = 400
        for k in range(1, steps):
            t = k / steps
            e, n = b[0] + (h[0] - b[0]) * t, b[1] + (h[1] - b[1]) * t
            if self.ground_m(e, n) > z0 + (z1 - z0) * t:
                return True
        return False

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        return (f"watchpost: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"hut {'hidden' if self.hut_hidden() else 'IN SIGHT'} from B51")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    st = fx["story"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0),
           (fx["base"]["id"], fx["base"]["markM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 2.5) for c in st["crew"]]
    out += [("hut", st["hutM"], HUT_PAD_M), ("terminal", st["terminalM"], 0.5)]
    out.append((st["spoofer"]["id"], st["spoofer"]["positionM"], 2.5))
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

HUT_HALF_WIDTH_M, HUT_HALF_DEPTH_M = 2.4, 2.0
HUT_PAD_M = 4.5


def watchpost_hut():
    """The watchpost hut: a plank room on a low stone footing under a pitched
    roof, its doorway in the front wall (local +Y), a lookout window facing
    south-west, the crew's cots and kit along the back wall."""
    m = mk.Mesh()
    w, d, th = HUT_HALF_WIDTH_M, HUT_HALF_DEPTH_M, 0.12
    m.box("concrete", (-w - 0.15, -d - 0.15, -0.5), (w + 0.15, d + 0.15, 0.0), tile=1.5)    # footing
    m.box("wood", (-w, -d, 0.0), (w, d, 0.05), tile=1.5, collide=False)                     # floor boards
    m.box("wood", (-w, -d, 0.0), (w, -d + th, 2.4), tile=1.2)                               # back wall
    m.box("wood", (-w, -d + th, 0.0), (-w + th, d - th, 2.4), tile=1.2)                     # west wall
    m.box("wood", (w - th, -d + th, 0.0), (w, d - th, 0.9), tile=1.2)                       # east wall, below the window
    m.box("wood", (w - th, -d + th, 1.7), (w, d - th, 2.4), tile=1.2)
    for y in (-d + th, d - th - 0.4):
        m.box("wood", (w - th, y, 0.9), (w, y + 0.4, 1.7), tile=1.2)
    door0, door1 = -0.5, 0.5
    m.box("wood", (-w, d - th, 0.0), (door0, d, 2.4), tile=1.2)                             # front wall
    m.box("wood", (door1, d - th, 0.0), (w, d, 2.4), tile=1.2)
    m.box("wood", (door0, d - th, 2.0), (door1, d, 2.4), tile=1.2)                          # lintel
    m.box("deadwood", (door1 + 0.05, d + 0.02, 0.0), (door1 + 0.9, d + 0.08, 2.0),
          mk.Transform(at=(door1, d, 0.0), yaw=-70.0), tile=1.0, collide=False)             # door hanging open
    for side in (-1.0, 1.0):                                                                 # pitched roof
        roof = mk.Transform(at=(0.0, 0.0, 2.4), roll=side * 24.0)
        m.box("rust", (min(0.0, side * (w + 0.4)), -d - 0.4, 0.0), (max(0.0, side * (w + 0.4)), d + 0.4, 0.06),
              roof, tile=1.5, collide=False)
    m.box("wood", (-w + th, -d + th, 2.35), (w - th, d - th, 2.4), tile=1.5, collide=False)  # ceiling
    # Two cots along the back wall and a kit crate, an upturned stool.
    for x in (-1.6, -0.4):
        m.box("paint", (x - 0.4, -d + th + 0.05, 0.3), (x + 0.4, -d + th + 1.0, 0.42), tile=0.8, collide=False)
        m.box("deadwood", (x - 0.4, -d + th + 0.05, 0.0), (x + 0.4, -d + th + 1.0, 0.3), tile=0.8)
    m.box("wood", (1.2, -d + th + 0.1, 0.0), (2.1, -d + th + 0.7, 0.55), tile=0.8)
    m.cylinder("deadwood", 0.18, 0.0, 0.45, mk.Transform(at=(0.2, 0.9, 0.18), tilt=90.0), segments=6, collide=False)
    # A Carbolife strip round the lookout window, dulled (the post was no refuge).
    m.box("ribbon", (w + 0.01, -d + th, 1.72), (w + 0.03, d - th, 1.78), collide=False)
    return m


def crew_body():
    """A crew member face down in the grass under a long field coat, along local
    +Y (head forward), one arm reaching ahead, spent cases scattered round."""
    m = mk.Mesh()
    m.box("paint", (-0.28, -0.85, 0.0), (0.28, 0.55, 0.26), tile=0.8, collide=False)        # coat over the body
    m.box("paint", (-0.34, -1.05, 0.0), (0.34, -0.45, 0.12), tile=0.8, collide=False)       # the coat's skirt
    m.cylinder("deadwood", 0.12, 0.0, 0.24, mk.Transform(at=(0.0, 0.72, 0.0)), segments=8, collide=False)  # head, hooded
    reach = mk.Transform(at=(0.22, 0.5, 0.06), tilt=-90.0, yaw=-12.0)
    m.cylinder("paint", 0.05, 0.0, 0.62, reach, segments=6, collide=False)                  # arm reaching ahead
    m.box("deadwood", (-0.22, -1.6, 0.0), (-0.08, -1.0, 0.1), tile=0.5, collide=False)      # legs from under the coat
    m.box("deadwood", (0.06, -1.55, 0.0), (0.2, -1.0, 0.1), tile=0.5, collide=False)
    m.box("ribbon", (-0.3, 0.1, 0.24), (-0.26, 0.3, 0.27), collide=False)                   # the white armband
    m.box("paper", (-0.5, -0.4, 0.002), (0.6, 0.4, 0.006), tile=1.0, collide=False)         # dark stain under it
    for k in range(7):
        a = hash01(k, 41, SEED) * 360.0
        r = 0.9 + 1.6 * hash01(k, 42, SEED)
        x, y = r * mk.dsin(a * mk.PI / 180), r * mk.dcos(a * mk.PI / 180)
        case = mk.Transform(at=(x, y, 0.012), yaw=a, tilt=90.0)
        m.cylinder("brass", 0.006, -0.025, 0.025, case, segments=5, collide=False)
    m.merge_collision_box((-0.3, -1.1, 0.0), (0.3, 0.85, 0.25))
    return m


def field_terminal():
    """The crew's field terminal: a rugged case open on a crate, its screen dark,
    a cable running to a battery. It faces local +Y."""
    m = mk.Mesh()
    m.box("wood", (-0.4, -0.3, 0.0), (0.4, 0.3, 0.7), tile=0.8)                             # crate
    m.box("paint", (-0.25, -0.18, 0.7), (0.25, 0.18, 0.76), tile=0.5)                       # case base
    lid = mk.Transform(at=(0.0, -0.18, 0.76), tilt=-15.0)
    m.box("paint", (-0.25, -0.03, 0.0), (0.25, 0.0, 0.34), lid, tile=0.5, collide=False)
    m.box("concrete", (-0.21, 0.001, 0.04), (0.21, 0.004, 0.3), lid, tile=0.3, collide=False)  # screen
    m.box("rust", (0.45, -0.15, 0.0), (0.75, 0.1, 0.22), tile=0.4, collide=False)           # battery
    m.cylinder("deadwood", 0.01, 0.0, 0.5, mk.Transform(at=(0.25, 0.0, 0.3), tilt=60.0, yaw=90.0), segments=4,
               collide=False)
    return m


def planted_spoofer():
    """The planted spoofer: a small box on the ground, its flat antenna on a
    short mast tilted toward local +Y, a cable running to a battery behind it."""
    m = mk.Mesh()
    m.box("paint", (-0.2, -0.13, 0.0), (0.2, 0.13, 0.24), tile=0.4)                         # box
    m.box("rust", (-0.21, -0.14, 0.24), (0.21, 0.14, 0.26), tile=0.4, collide=False)        # its lid
    m.box("ribbon", (0.12, 0.131, 0.16), (0.15, 0.135, 0.19), collide=False)                # a lamp, lit
    m.cylinder("concrete", 0.015, 0.26, 0.85, segments=6, collide=False)                    # mast
    head = mk.Transform(at=(0.0, 0.0, 0.85), tilt=-20.0)
    m.box("concrete", (-0.14, -0.015, -0.1), (0.14, 0.015, 0.1), head, tile=0.3, collide=False)  # flat antenna
    m.box("rust", (-0.16, -0.62, 0.0), (0.16, -0.36, 0.2), tile=0.4)                        # battery
    m.cylinder("brass", 0.02, 0.2, 0.23, mk.Transform(at=(-0.08, -0.49, 0.0)), segments=6, collide=False)
    m.cylinder("brass", 0.02, 0.2, 0.23, mk.Transform(at=(0.08, -0.49, 0.0)), segments=6, collide=False)
    m.box("deadwood", (0.07, -0.49, 0.225), (0.09, -0.13, 0.245), collide=False)            # cable
    return m


MESHES = {"ds_watchpost_hut": watchpost_hut, "ds_wp_body": crew_body, TERMINAL_PROP: field_terminal,
          SPOOFER_PROP: planted_spoofer}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_watchpost.py")
            for mid, build in MESHES.items()}
