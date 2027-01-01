"""The monitor station of mission 7 (specs/station.md): its land cells, props,
meshes and map backdrop, written into content/datum.omwaddon by
tools/gen_valley.py.

The station lies east of the far orchard, in its own block of exterior cells,
with its ENU origin (B71's mark, at the hill's lower gate) at
E.STATION_ORIGIN of content/scripts/datum/enu.lua. The ground is built like
the orchard's:

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the hill rising HILL_RISE_M from the gate
   (HILL_E) to the crest and level along it, plus each anchor's difference
   from it spread by inverse-distance weights that fade to nothing
   RESIDUAL_REACH_M from the anchors;
2. a little relief on the grass, away from the walked ground (pads, the
   track in, the track up the hill and the patrols' legs);
3. a flat pad at each anchor, and along both tracks, blended into the grass
   over PAD_FADE_M.

Past the map bounds the land rises into low hills.

Like gen_valley.py: standard-library arithmetic and square roots only, so the
output is identical on every IEEE-754 machine.
"""
import math
import os

import esm3
import gen_flora
import gen_hides
import gen_kit
import gen_props
import meshkit as mk
from gen_quarry import _bearing, _clue, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "station-07.json")
MAP_REL = os.path.join("textures", "datum", "map_station.png")

SEED = 7103  # change only on purpose: it reshapes the station's hill
REGION = "monitor_station"
CELLS_X = range(70, 76)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the hill fades out beyond this
# The hill (specs/station.md#layout): level by the gate, rising HILL_RISE_M
# between HILL_E, then level along the crest.
HILL_RISE_M, HILL_E = 14.0, (20.0, 150.0)
PAD_FADE_M = 12.0
ROUGH_M = 0.3              # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILLS_M = 9.0              # height the hills reach past the map bounds
HILLS_FADE_M = 70.0
# The panel field's rows (west to east, PANEL_ROW_M apart, a panel every
# PANEL_STEP_M), inside layout.panelFieldEN.
PANEL_ROW_M, PANEL_STEP_M = 6.0, 2.4
CYPRESS_SPACING_M = 4.5    # the windbreak's trees, on a jittered grid inside its cover region
SCATTER_SPACING_M = 12.0
CREST_M = 11.0             # the records stand on the crest, this high or higher
MAP_PX_PER_M = 1.5
CONTOUR_M = 1.0

# The clue props (specs/station.md#clues): activators standing on the clues'
# positions, which is how the mission finds them (scripts/datum/mission.lua).
# The work order hangs on the gate post. Record names show on the engine's
# tooltip and are not localized (M6).
CLUE_PROPS = {
    "ds_station_tank": ("K71", "Water tank", "ds_st_tank"),
    "ds_station_order": ("K72", "Work order", "ds_notice"),
    "ds_station_cart": ("K73", "Crushed cart", "ds_st_cart"),
}

# The station's own statics (their meshes are built here). The lower gate is
# the orchard's gate (tools/gen_orchard.py), which defines its record.
STATICS = ("ds_st_panel", "ds_cypress", "ds_st_mast", "ds_st_cabinet", "ds_st_lab", "ds_st_cages", "ds_st_pillar",
           "ds_st_torn_tree")
# K73, what the Rhinoceros Bug left on its way past (specs/sawmill.md#the-legend):
# a strip of grass lying flat, by the cart and the tree it leaned on.
PASSAGE_EN, PASSAGE_HALF_M = ((-84.0, 14.0), (-41.5, -34.0), (-22.0, -78.0)), 1.9
TORN_TREE_EN = (-43.8, -37.6)


def _in_poly(e, n, poly):
    """Even-odd rule."""
    inside = False
    for k in range(len(poly)):
        (x0, y0), (x1, y1) = poly[k], poly[(k + 1) % len(poly)]
        if (y0 > n) != (y1 > n) and e < x0 + (n - y0) * (x1 - x0) / (y1 - y0):
            inside = not inside
    return inside


class Station:
    """The generated station for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        # The pads kept level: the marks, the clues, the records and where the
        # Surveyor starts. The rest (patrol, spawn, retreat and trap nodes, the
        # tracks' vertices) follow the hill.
        self.level = {"spawn", "checkpointSpawn"} | {c["id"] for c in fx["baseCandidates"]} | \
            {p["id"] for p in fx["points"]} | {c["id"] for c in fx["clues"]} | {s["id"] for s in fx["truths"]["sites"]}
        self._residual_base = {(pe, pn): self._hill(pe, pn) for _, pe, pn, _, _ in self.pads}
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
        """The track in and the track up the hill: segments (a, b) whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for name in ("pathM", "trackM"):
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
        """Metres from the nearest pad, a track or a patrol leg (0 on one)."""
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

    def _hill(self, e, n):
        """The hill alone: level by the gate, rising east to the crest."""
        return HILL_RISE_M * smoothstep(HILL_E[0], HILL_E[1], e)

    def _smooth(self, e, n):
        """The hill plus every anchor's difference from it, by inverse-distance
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
        return self._hill(e, n) + num / den

    def _pad_blend(self, e, n, ground):
        """Pads and the tracks take their own height exactly; around them the
        ground blends in over PAD_FADE_M."""
        wsum, hsum = 0.0, 0.0
        for name, pe, pn, pz, r in self.pads:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if name not in self.level:
                # A walking pad on the slope tilts with the hill, so the
                # creatures' legs climb no step at its edge.
                pz += self._hill(e, n) - self._hill(pe, pn)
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
                calm = smoothstep(ROUGH_CLEAR_M[0], ROUGH_CLEAR_M[1], self._walked(e, n))
                g += ROUGH_M * fbm(e / 14.0, n / 14.0, SEED + 1, 3) * calm
                b_out = self._outside_bounds(e, n)
                g += HILLS_M * smoothstep(0.0, HILLS_FADE_M, b_out) * (1.0 + 0.4 * fbm(e / 70.0, n / 70.0, SEED + 3, 3))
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

    def in_cover(self, e, n):
        """Inside a cover region, the windbreak's."""
        return any(_in_poly(e, n, r["polygonEN"]) for r in self.fx["coverRegions"] if r.get("polygonEN"))

    def in_field(self, e, n):
        """Inside the panel field."""
        return _in_poly(e, n, self.fx["layout"]["panelFieldEN"])

    def passage(self, e, n):
        """Metres from the middle of the strip where the grass lies flat (K73)."""
        return min(_seg_param(e, n, a, b)[0] for a, b in zip(PASSAGE_EN, PASSAGE_EN[1:]))

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        if self.in_cover(e, n):
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.5:
            return textures["rock"]
        if self.passage(e, n) <= PASSAGE_HALF_M:
            return textures["clearing"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Dry grass in the afternoon sun, the refuge warm, the windbreak's
        floor dark under the cypresses, the panel field's grass trampled pale."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        shade = 0.82 if self.in_cover(e, n) else (1.04 if self.in_field(e, n) else 1.0)
        if self.passage(e, n) <= PASSAGE_HALF_M:
            shade = 1.13
        v = (0.86 + 0.14 * sun) * shade
        warm = 0.12 * sun + 0.05
        return (min(255, int(255 * v * 0.94 * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.5))),
                min(255, int(255 * v * 0.74)))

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

    def _site(self, sid):
        return next(s["positionM"] for s in self.fx["truths"]["sites"] if s["id"] == sid)

    def _on_ground(self, e, n):
        return [e, n, self.ground_m(e, n)]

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
        # The lower gate beside the work order, facing the track in.
        k = _clue(fx, "K72")
        out.append(("ds_or_gate", [k[0], k[1] - 0.4, k[2]], _bearing(k, fx["spawnM"]), 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        # The station's pillar beside B72, its mark at its foot, clear of the
        # receiver's tripod on the mark.
        b = next(c["markM"] for c in fx["baseCandidates"] if c["id"] == "B72")
        out.append(("ds_st_pillar", self._on_ground(b[0] + 1.6, b[1] + 1.2), 0.0, 1.0))
        # The tree by the crushed cart, its bark torn off higher than anyone reaches.
        out.append(("ds_st_torn_tree", self._on_ground(*TORN_TREE_EN), _bearing(TORN_TREE_EN, _clue(fx, "K73")), 1.0))
        # The mast, and the station's buildings on the crest.
        m = lay["mastM"]
        out.append(("ds_st_mast", self._on_ground(m[0], m[1]), 0.0, 1.0))
        out += self._truth_props()
        out += self._panels()
        out += self._windbreak()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _truth_props(self):
        """The records' own props (specs/station.md#the-records): the air
        logger's cabinet at the mast's foot (S71), the field lab whose window
        looks onto S72, and the light cages with their board (S73)."""
        out = []
        s71 = self._site("S71")
        out.append(("ds_st_cabinet", s71, _bearing(s71, self._point("H03")), 1.0))
        # The lab's window (its local +Y side) faces S72, where the Surveyor reads it.
        lab, s72 = self.fx["layout"]["labM"], self._site("S72")
        out.append(("ds_st_lab", self._on_ground(lab[0], lab[1]), _bearing(lab, s72), 1.0))
        cages, s73 = self.fx["layout"]["cagesM"], self._site("S73")
        out.append(("ds_st_cages", self._on_ground(cages[0], cages[1]), _bearing(cages, s73), 1.0))
        return out

    def _point(self, pid):
        return next(p["markM"] for p in self.fx["points"] if p["id"] == pid)

    def _panels(self):
        """The panel field: rows north to south, each panel facing north to the
        sun (the station is in the south), the track left clear through them."""
        out = []
        poly = self.fx["layout"]["panelFieldEN"]
        es = [p[0] for p in poly]
        ns = [p[1] for p in poly]
        gi = 0
        e = min(es) + PANEL_ROW_M / 2.0
        while e < max(es):
            n = min(ns) + PANEL_STEP_M / 2.0
            while n < max(ns):
                gi += 1
                if self.in_field(e, n) and not self._keep_clear(e, n, 1.5) and hash01(gi, 31, SEED) < 0.93:
                    yaw = round((hash01(gi, 32, SEED) - 0.5) * 4.0, 1) % 360.0
                    out.append(("ds_st_panel", self._on_ground(e, n), yaw, 1.0))
                n += PANEL_STEP_M
            e += PANEL_ROW_M
        return out

    def _windbreak(self):
        """The windbreak's cypresses, on a jittered grid inside its cover region."""
        out = []
        poly = next(r["polygonEN"] for r in self.fx["coverRegions"] if r["id"] == "WINDBREAK")
        es = [p[0] for p in poly]
        ns = [p[1] for p in poly]
        gi = 0
        n = min(ns)
        while n <= max(ns):
            e = min(es)
            while e <= max(es):
                gi += 1
                je = e + (hash01(gi, 41, SEED) - 0.5) * CYPRESS_SPACING_M * 0.6
                jn = n + (hash01(gi, 42, SEED) - 0.5) * CYPRESS_SPACING_M * 0.6
                if _in_poly(je, jn, poly) and not self._keep_clear(je, jn, 2.0) and hash01(gi, 43, SEED) < 0.85:
                    scale = round(0.8 + 0.4 * hash01(gi, 44, SEED), 3)
                    yaw = round(hash01(gi, 45, SEED) * 360.0, 1)
                    out.append(("ds_cypress", [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += CYPRESS_SPACING_M
            n += CYPRESS_SPACING_M
        return out

    def _scatter(self):
        """A few shrubs and rocks on the slopes, conifers on the hills."""
        out = []
        lo_e, lo_n = self.vertex_enu(0, 0)
        hi_e, hi_n = self.vertex_enu(GRID - 1, GRID - 1)
        gi = 0
        n = lo_n + SCATTER_SPACING_M
        while n < hi_n - SCATTER_SPACING_M:
            e = lo_e + SCATTER_SPACING_M
            while e < hi_e - SCATTER_SPACING_M:
                gi += 1
                je = e + (hash01(gi, 11, SEED) - 0.5) * SCATTER_SPACING_M * 0.8
                jn = n + (hash01(gi, 12, SEED) - 0.5) * SCATTER_SPACING_M * 0.8
                roll = hash01(gi, 13, SEED)
                yaw = round(hash01(gi, 15, SEED) * 360.0, 1)
                scale = round(0.85 + 0.4 * hash01(gi, 16, SEED), 3)
                out_m = self._outside_bounds(je, jn)
                if out_m > 25.0 and roll < 0.3:
                    model = ("ds_conifer_a", "ds_conifer_b", "ds_cypress", "ds_conifer_c")[
                        int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                elif out_m == 0.0 and roll < 0.06 and not self.in_field(je, jn) and not self.in_cover(je, jn) \
                        and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_rock", "ds_shrub", "ds_dead_tree_a")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += SCATTER_SPACING_M
            n += SCATTER_SPACING_M
        return out

    def _keep_clear(self, e, n, margin=3.0, legs=True):
        """True where a prop would block a mark, a pad, a track, a patrol's walk or the crest's buildings."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0) or self.passage(e, n) < PASSAGE_HALF_M + 1.0:
            return True
        if (e - TORN_TREE_EN[0]) ** 2 + (n - TORN_TREE_EN[1]) ** 2 < (2.0 + margin) ** 2:
            return True
        if legs:
            for a, b in self.legs:
                if _seg_param(e, n, a, b)[0] < margin:
                    return True
        lay = self.fx["layout"]
        for key, r in (("mastM", 4.0), ("labM", 6.0), ("cagesM", 5.0)):
            p = lay[key]
            if (e - p[0]) ** 2 + (n - p[1]) ** 2 < (r + margin) ** 2:
                return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        return False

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
        """The station's statics and clue props, the region, cells and land
        records, and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs += [esm3.acti(pid, model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [100, 0, 0, 0, 0, 0, 0, 0, 0, 0], (120, 116, 84)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, both tracks drawn in, the
        windbreak dark, the panel field's rows and the crest's buildings."""
        lay = self.fx["layout"]
        (e0, n0), (e1, n1) = lay["mapBoundsEN"]
        w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
        step = 1.0 / MAP_PX_PER_M
        grid = [[self.ground_m(e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
                for py in range(h + 1)]
        light = (-0.5, 0.5, 0.707)
        buildings = [(lay["mastM"], 1.5), (lay["labM"], 3.2), (lay["cagesM"], 2.5)]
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
                t = smoothstep(-1.0, 16.0, z)
                base = (0.52 + 0.14 * t, 0.56 + 0.08 * t, 0.36 + 0.04 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_cover(e, n):
                    base = (0.24, 0.36, 0.22)
                if self.in_field(e, n) and (e - lay["panelFieldEN"][0][0]) % PANEL_ROW_M < 1.6:
                    base = (0.26, 0.30, 0.34)
                if any((e - p[0]) ** 2 + (n - p[1]) ** 2 <= r * r for p, r in buildings):
                    base, k = (0.40, 0.38, 0.36), 0.8
                if self.on_road(e, n, 1.3):
                    base, k = (0.68, 0.60, 0.44), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg and both tracks (rise over run), for the report."""
        worst, where = 0.0, "-"
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs += [("track in", self.fx["layout"]["pathM"]), ("hill track", self.fx["layout"]["trackM"])]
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

    def records_on_crest(self):
        """True when every record stands on the crest, beyond the windbreak's
        cypresses (in the open, CREST_M high or higher), as the spec has them."""
        for s in self.fx["truths"]["sites"]:
            e, n = s["positionM"][0], s["positionM"][1]
            if self.in_cover(e, n) or self.ground_m(e, n) < CREST_M:
                return False
        return True

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        places = self.placements()
        panels = sum(1 for p in places if p[0] == "ds_st_panel")
        cypresses = sum(1 for p in places if p[0] == "ds_cypress" and self.in_cover(p[1][0], p[1][1]))
        return (f"station: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, {panels} panels, "
                f"{cypresses} cypresses in the windbreak, "
                f"records {'on the crest' if self.records_on_crest() else 'OFF THE CREST'}")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(c["id"], c["markM"], 4.0) for c in fx["baseCandidates"]]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(s["id"], s["positionM"], 3.0) for s in fx["truths"]["sites"]]
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"trackM.{k + 1}", node, 3.0) for k, node in enumerate(lay["trackM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

def panel():
    """One solar panel of the field: a dark cell plate 2.0 x 1.0 m on a steel
    frame, tilted 25 degrees to face local +Y (north, to the sun), its cable
    cut and hanging from the junction box."""
    m = mk.Mesh()
    for x in (-0.85, 0.85):
        m.box("rust", (x - 0.04, -0.35, 0.0), (x + 0.04, -0.27, 1.25), tile=0.5, collide=False)   # back legs
        m.box("rust", (x - 0.04, 0.27, 0.0), (x + 0.04, 0.35, 0.8), tile=0.5, collide=False)      # front legs
    m.merge_collision_box((-1.0, -0.45, 0.0), (1.0, 0.45, 1.3))
    plate = mk.Transform(at=(0.0, 0.0, 1.02), tilt=-25.0)
    m.box("rust", (-1.02, -0.52, -0.05), (1.02, 0.52, -0.01), plate, tile=0.8, collide=False)   # frame
    m.box("paint", (-1.0, -0.5, -0.01), (1.0, 0.5, 0.02), plate, tile=0.6, collide=False)       # cells
    m.box("concrete", (-0.12, -0.42, -0.12), (0.12, -0.28, -0.05), plate, tile=0.3, collide=False)   # junction box
    m.box("paint", (-0.02, -0.38, 0.0), (0.02, -0.34, 0.95), mk.Transform(at=(0.05, 0.0, 0.0), roll=8.0),
          collide=False)                                                                     # the cut cable
    return m


def cypress():
    """An old cypress of the windbreak: a straight trunk and a tall, narrow
    column of foliage, dense enough to hide the sky over the marks below."""
    m = mk.Mesh()
    m.cylinder("bark", 0.22, -0.3, 2.0, segments=7, radius_top=0.16, tile=1.0, collide=False)
    m.merge_collision_box((-0.22, -0.22, 0.0), (0.22, 0.22, 2.0))
    m.cylinder("needles", 0.9, 1.0, 4.0, segments=8, radius_top=1.3, tile=1.0, collide=False)
    m.cylinder("needles", 1.3, 4.0, 8.5, segments=8, radius_top=1.1, tile=1.0, collide=False)
    m.cylinder("needles", 1.1, 8.5, 12.0, segments=8, radius_top=0.2, tile=1.0, collide=False)
    return m


def station_mast():
    """The monitor station's mast: a three-legged lattice tower 18 m tall with
    its sampler heads and antennas, a concrete footing and a ladder."""
    m = mk.Mesh()
    h, w0, w1 = 18.0, 1.2, 0.3
    m.box("concrete", (-1.6, -1.6, -0.3), (1.6, 1.6, 0.25), tile=1.2)
    legs = []
    for k in range(3):
        a = 2 * mk.PI * k / 3
        legs.append(((w0 * mk.dsin(a), w0 * mk.dcos(a), 0.25), (w1 * mk.dsin(a), w1 * mk.dcos(a), h)))
    for a, b in legs:
        length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + (b[2] - a[2]) ** 2)
        tilt = math.degrees(math.acos((b[2] - a[2]) / length))
        yaw = math.degrees(math.atan2(-(b[0] - a[0]), -(b[1] - a[1])))
        m.cylinder("rust", 0.06, 0.0, length, mk.Transform(at=a, yaw=yaw, tilt=tilt), segments=5, collide=False)
    m.merge_collision_box((-1.0, -1.0, 0.25), (1.0, 1.0, 2.5))
    for z in (3.0, 6.0, 9.0, 12.0, 15.0):
        r = w0 + (w1 - w0) * z / h
        for k in range(3):
            m.box("rust", (-r * 0.85, -0.03, z), (r * 0.85, 0.03, z + 0.05),
                  mk.Transform(yaw=120.0 * k + 60.0, at=(0.0, 0.0, 0.0)), collide=False)
    for z in (6.0, 12.0):                                                                    # the sampler heads
        m.cylinder("concrete", 0.18, z, z + 0.5, mk.Transform(at=(0.7, 0.0, 0.0)), segments=8, tile=0.4,
                   collide=False)
        m.box("rust", (0.15, -0.03, z + 0.2), (0.6, 0.03, z + 0.25), collide=False)
    m.cylinder("rust", 0.03, h, h + 3.0, segments=5, collide=False)                          # the antenna
    m.box("rust", (-0.6, -0.02, h + 1.0), (0.6, 0.02, h + 1.05), collide=False)
    return m


def cabinet():
    """S71: the air logger's cabinet at the mast's foot, its door hanging open
    (local +Y the front), the logger inside and the printout's heap spilling
    from its slot onto the ground."""
    m = mk.Mesh()
    w, d, h = 0.45, 0.3, 1.5
    m.box("concrete", (-0.6, -0.45, -0.2), (0.6, 0.45, 0.1), tile=0.6)                        # plinth
    m.box("paint", (-w, -d, 0.1), (w, -d + 0.04, h), tile=0.5)                                # back
    m.box("paint", (-w, -d, 0.1), (-w + 0.04, d, h), tile=0.5)                                # sides
    m.box("paint", (w - 0.04, -d, 0.1), (w, d, h), tile=0.5)
    m.box("paint", (-w, -d, h), (w, d, h + 0.05), tile=0.5)                                   # top
    door = mk.Transform(at=(w, d, 0.0), yaw=110.0)
    m.box("paint", (-2 * w, -0.02, 0.12), (0.0, 0.02, h - 0.02), door, tile=0.5, collide=False)
    m.box("concrete", (-w + 0.06, -d + 0.05, 0.8), (w - 0.06, d - 0.05, 1.1), tile=0.4, collide=False)  # logger
    m.box("paper", (-0.12, d - 0.06, 0.9), (0.12, d + 0.02, 0.92), collide=False)             # the slot's tongue
    for k in range(6):                                                                       # the heap
        x = -0.3 + 0.12 * k
        y = d + 0.2 + 0.18 * hash01(k, 81, SEED)
        m.box("paper", (x - 0.15, y - 0.12, 0.1 + 0.02 * k), (x + 0.15, y + 0.12, 0.12 + 0.02 * k),
              mk.Transform(yaw=25.0 * k), tile=0.3, collide=False)
    return m


def lab():
    """The field lab: a shipping container on blocks, painted dark, its door welded shut,
    one window in its long side (local +Y) unbroken in its frame, and inside
    it the bench with the logbook open on it, lit by the window."""
    m = mk.Mesh()
    w, d, h, th = 3.0, 1.2, 2.6, 0.06
    for x in (-2.6, 2.6):
        m.box("concrete", (x - 0.25, -1.2, -0.3), (x + 0.25, 1.2, 0.2), tile=0.5)               # blocks
    m.box("rust", (-w, -d, 0.2), (w, d, 0.26), tile=1.5)                                     # floor
    m.box("rust", (-w, -d, h), (w, d, h + th), tile=1.5)                                     # roof
    m.box("paint", (-w, -d, 0.26), (w, -d + th, h), tile=1.0)                                 # back wall
    m.box("paint", (-w, -d, 0.26), (-w + th, d, h), tile=0.8)                                 # the welded doors
    m.box("paint", (w - th, -d, 0.26), (w, d, h), tile=0.8)
    m.box("concrete", (-w - 0.01, -0.5, 0.9), (-w + 0.08, 0.5, 2.0), tile=0.3, collide=False)  # the weld seam
    # The front wall, with the window from x -0.8 to 0.8, sill 1.1 to head 2.0.
    m.box("paint", (-w, d - th, 0.26), (-0.8, d, h), tile=1.2)
    m.box("paint", (0.8, d - th, 0.26), (w, d, h), tile=1.2)
    m.box("paint", (-0.8, d - th, 0.26), (0.8, d, 1.1), tile=0.8)
    m.box("paint", (-0.8, d - th, 2.0), (0.8, d, h), tile=0.8)
    m.box("concrete", (-0.8, d - 0.02, 1.1), (0.8, d + 0.02, 1.16), collide=False)               # the window's frame
    m.box("concrete", (-0.8, d - 0.02, 1.94), (0.8, d + 0.02, 2.0), collide=False)
    m.box("concrete", (-0.03, d - 0.02, 1.1), (0.03, d + 0.02, 2.0), collide=False)
    m.merge_collision_box((-0.8, d - th, 1.1), (0.8, d, 2.0))                                 # the pane, unbroken
    m.box("wood", (-1.2, 0.2, 0.26), (1.2, d - 0.1, 0.95), tile=0.8, collide=False)           # the bench
    m.box("paper", (-0.35, 0.5, 0.95), (0.35, 0.95, 0.97), tile=0.3, collide=False)           # the logbook, open
    m.box("paint", (-0.02, 0.5, 0.97), (0.02, 0.95, 0.98), collide=False)                     # its spine
    for k in range(4):                                                                       # the specimen jars
        m.cylinder("paper", 0.07, 0.95, 1.2, mk.Transform(at=(-1.0 + 0.15 * k, 0.6, 0.0)), segments=8, tile=0.2,
                   collide=False)
    return m


def cages():
    """S73: the light cages below the south slope: a row of wire cages on a
    trestle, the south half under a sheet on a frame, the north half in the
    sun, and the scoring board facing local +Y."""
    m = mk.Mesh()
    m.box("wood", (-2.4, -0.4, 0.7), (2.4, 0.4, 0.76), tile=1.0)                              # trestle top
    for x in (-2.2, 2.2):
        m.box("wood", (x - 0.05, -0.35, 0.0), (x + 0.05, 0.35, 0.7), tile=0.5)
    for k in range(6):
        x = -1.9 + 0.76 * k
        for x0, x1 in ((x - 0.3, x - 0.28), (x + 0.28, x + 0.3)):
            m.box("rust", (x0, -0.3, 0.76), (x1, 0.3, 1.3), collide=False)
        for y0, y1 in ((-0.3, -0.28), (0.28, 0.3)):
            m.box("rust", (x - 0.3, y0, 0.76), (x + 0.3, y1, 1.3), collide=False)
        m.box("rust", (x - 0.3, -0.3, 1.29), (x + 0.3, 0.3, 1.31), collide=False)
        m.box("paint", (x - 0.12, -0.1, 0.76), (x + 0.12, 0.1, 0.8), tile=0.2, collide=False)  # what is left inside
    for x in (-2.4, -0.1):                                                                    # the sheet's frame
        m.box("wood", (x - 0.04, -0.6, 0.0), (x + 0.04, -0.52, 1.9), collide=False)
        m.box("wood", (x - 0.04, 0.52, 0.0), (x + 0.04, 0.6, 1.9), collide=False)
    m.box("ribbon", (-2.5, -0.7, 1.9), (0.0, 0.7, 1.93), tile=0.8, collide=False)             # the sheet
    m.box("ribbon", (-2.5, -0.72, 0.9), (0.0, -0.69, 1.9), tile=0.8, collide=False)
    board = mk.Transform(at=(1.0, 1.1, 0.0))
    for x in (-0.7, 0.7):
        m.box("wood", (x - 0.05, -0.05, 0.0), (x + 0.05, 0.05, 1.7), board, tile=0.5)
    m.box("wood", (-0.8, -0.03, 0.9), (0.8, 0.03, 1.6), board, tile=0.7, collide=False)
    m.box("paper", (-0.72, 0.031, 0.96), (0.72, 0.035, 1.54), board, tile=0.6, collide=False)
    return m


def pillar():
    """The station's own survey pillar from before the Waking: a concrete
    column 1.3 m tall, its forced-centring plate gone, the bolts left."""
    m = mk.Mesh()
    m.box("concrete", (-0.45, -0.45, -0.3), (0.45, 0.45, 0.15), tile=0.8)
    m.cylinder("concrete", 0.2, 0.15, 1.3, segments=10, tile=0.6)
    for k in range(3):
        a = 2 * mk.PI * k / 3
        m.cylinder("rust", 0.015, 1.3, 1.34, mk.Transform(at=(0.1 * mk.dsin(a), 0.1 * mk.dcos(a), 0.0)), segments=5,
                   collide=False)
    return m


def tank():
    """K71: a round water tank below the panels, open-topped, its water skinned
    with the dead dragonflies (pale flecks all aligned), and the panels' wash
    hose over its rim. Faces local +Y."""
    m = mk.Mesh()
    r = 1.1
    m.cylinder("concrete", r, 0.0, 1.0, segments=14, tile=1.0, caps=False)
    m.merge_collision_box((-r, -r, 0.0), (r, r, 1.0))
    m.cylinder("paint", r - 0.05, 0.0, 0.85, segments=14, tile=0.8, collide=False)            # the water
    for k in range(14):
        x = (hash01(k, 91, SEED) - 0.5) * 1.4
        y = (hash01(k, 92, SEED) - 0.5) * 1.4
        m.box("paper", (x - 0.05, y - 0.012, 0.851), (x + 0.05, y + 0.012, 0.856), mk.Transform(yaw=35.0),
              collide=False)
    m.cylinder("paint", 0.03, 0.0, 1.6, mk.Transform(at=(0.2, r + 0.3, 0.0), tilt=50.0), segments=5,
               collide=False)                                                                # the hose
    return m


def crushed_cart():
    """K73: a farm cart that something leaned on in passing: the bed broken in
    the middle and driven into the ground, a wheel flat under it and the other
    folded, the axle bent like wire. Faces local +Y."""
    m = mk.Mesh()
    see = dict(collide=False)
    for side, roll, x in ((-1.0, 16.0, -0.72), (1.0, -23.0, 0.70)):                              # the bed's two halves
        tf = mk.Transform(at=(x, 0.1 * side, 0.26 if side < 0 else 0.33), roll=roll, yaw=5.0 * side)
        for k in range(5):
            cut = 0.35 * hash01(k, 121 + int(side), SEED)
            lo, hi = (-0.75, 0.72 - cut) if side < 0 else (-0.72 + cut, 0.75)
            m.box("wood", (lo, -0.62 + 0.25 * k, -0.03), (hi, -0.40 + 0.25 * k, 0.03), tf, tile=0.8, **see)
        for y in (-0.62, 0.56):                                                                  # its sides, splayed
            m.box("wood", (-0.7, y, 0.03), (0.7, y + 0.05, 0.30), mk.Transform(at=(x, 0.1 * side, 0.26), roll=roll, yaw=5.0 * side, tilt=9.0 * side),
                  tile=0.8, **see)
    for k in range(9):                                                                           # splinters where it broke
        yaw = 360.0 * hash01(k, 131, SEED)
        at = (0.5 * (hash01(k, 132, SEED) - 0.5), 1.3 * (hash01(k, 133, SEED) - 0.5), 0.08)
        m.box("wood", (-0.02, -0.02, 0.0), (0.02, 0.02, 0.35 + 0.35 * hash01(k, 134, SEED)),
              mk.Transform(at=at, yaw=yaw, tilt=55.0 * hash01(k, 135, SEED)), tile=0.5, **see)
    for tf, squash in ((mk.Transform(at=(-1.25, -0.35, 0.10), tilt=8.0, roll=-7.0), 1.0),
                       (mk.Transform(at=(1.35, 0.30, 0.36), tilt=62.0, yaw=70.0), 0.72)):        # the wheels
        n = 14
        ring = [(0.55 * mk.dcos(2 * mk.PI * k / n), 0.55 * squash * mk.dsin(2 * mk.PI * k / n), 0.0) for k in range(n)]
        for k in range(n):
            gen_kit.strut(m, "rust", tf(ring[k]), tf(ring[(k + 1) % n]), 0.035, sides=5)
        for k in range(0, n, 2):
            if hash01(k, 141, SEED) < 0.75:
                gen_kit.strut(m, "wood", tf((0.0, 0.0, 0.0)), tf(ring[k]), 0.025, sides=4)
        m.cylinder("wood", 0.10, -0.10, 0.10, tf, segments=8, tile=0.4, **see)
    axle = [(-1.5, -0.55, 0.12), (-0.7, -0.30, 0.42), (-0.1, -0.05, 0.16), (0.45, -0.25, 0.09), (0.9, 0.10, 0.52), (1.45, 0.35, 0.40)]
    for a, b in zip(axle, axle[1:]):
        gen_kit.strut(m, "rust", a, b, 0.035, sides=6)
    for x, yaw in ((-0.3, 14.0), (0.25, -31.0)):                                                 # the shafts, one snapped
        m.box("wood", (-0.035, 0.0, 0.0), (0.035, 1.9 if x < 0 else 0.9, 0.07), mk.Transform(at=(x, 0.6, 0.06), yaw=yaw), tile=0.8, **see)
    m.merge_collision_box((-1.35, -0.7, 0.0), (1.35, 0.75, 0.5))
    return m


def torn_tree():
    """The tree beside it, half dead and leafless, its trunk scraped bare from
    over two metres up to where the Rhinoceros Bug's shoulder and horn reach.
    Faces local +Y."""
    m = mk.Mesh()
    height, r = 9.5, 0.30
    m.cylinder("bark", r, -0.4, height * 0.9, segments=9, radius_top=0.05, tile=1.2, collide=False)
    m.merge_collision_box((-0.27, -0.27, 0.0), (0.27, 0.27, 2.5))
    for k, yaw in enumerate((-38.0, -2.0, 33.0)):                                                # the scrape, in three ragged strips
        z0, z1 = 2.05 + 0.25 * hash01(k, 151, SEED), 3.35 + 0.35 * hash01(k, 152, SEED)
        at = r * (1.0 - 0.75 * (z0 + z1) / 2 / (height * 0.9))
        m.box("deadwood", (-0.085, at - 0.03, z0), (0.085, at + 0.025, z1), mk.Transform(yaw=yaw), tile=0.5, collide=False)
        m.box("bark", (-0.07, at + 0.02, z0 - 0.42), (0.05, at + 0.05, z0 + 0.03), mk.Transform(yaw=yaw + 4.0), tile=0.4, collide=False)
    for k in range(9):                                                                           # its limbs, each forked twice
        z = height * (0.40 + 0.055 * k)
        length = height * 0.30 * (1.0 - 0.075 * k) * (0.8 + 0.4 * hash01(k, 154, SEED))
        yaw, tilt = 137.5 * k, 62.0 - 3.5 * k + 12.0 * hash01(k, 155, SEED)
        limb = mk.Transform(at=(0.0, 0.0, z), yaw=yaw, tilt=-tilt)
        m.cylinder("bark", 0.075 - 0.004 * k, 0.0, length, limb, segments=5, radius_top=0.014, tile=0.6, collide=False)
        for i, (part, side) in enumerate(((0.45, -1.0), (0.68, 1.0))):
            turn = side * (34.0 + 22.0 * hash01(k, 156 + i, SEED))
            twig = mk.Transform(at=limb((0.0, 0.0, length * part)), yaw=yaw + turn, tilt=-(tilt - 26.0 * hash01(k, 158 + i, SEED)))
            m.cylinder("bark", 0.034, 0.0, length * (0.62 - 0.16 * i), twig, segments=4, radius_top=0.007, tile=0.5, collide=False)
    return m


MESHES = {"ds_st_cart": crushed_cart, "ds_st_torn_tree": torn_tree, "ds_st_panel": panel, "ds_cypress": cypress, "ds_st_mast": station_mast, "ds_st_cabinet": cabinet,
          "ds_st_lab": lab, "ds_st_cages": cages, "ds_st_pillar": pillar, "ds_st_tank": tank}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_station.py")
            for mid, build in MESHES.items()}
