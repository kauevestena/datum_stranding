"""The divide of mission 10 (specs/divide.md): its land cells, props, meshes
and map backdrop, written into content/datum.omwaddon by tools/gen_valley.py.

The divide lies east of the lower quarter, in its own block of exterior
cells, with its ENU origin (B101's mark, by the crest's pillar) at
E.DIVIDE_ORIGIN of content/scripts/datum/enu.lua. The ground is built like
the watchpost's:

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the divide itself (a broad grass top from the
   pillar out to the crest's corners, falling west to the track up from the
   settlement and east, more steeply, to the outsiders' valley, PROFILE_EN),
   plus each anchor's difference from it spread by inverse-distance weights
   that fade to nothing RESIDUAL_REACH_M from the anchors;
2. a little relief on the grass, away from the walked ground (pads, the
   track up from the settlement and the valley track);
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
import gen_props
import meshkit as mk
from gen_quarry import _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "divide-10.json")
MAP_REL = os.path.join("textures", "datum", "map_divide.png")

SEED = 10101  # change only on purpose: it reshapes the divide
REGION = "the_divide"
CELLS_X = range(100, 106)  # west to east
CELLS_Y = range(-2, 4)     # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the divide fades out beyond this
# The divide across its width (east, height): the track up from the
# settlement in the west, the broad top from the pillar out to the crest's
# corners, then the fall to the valley floor in the east
# (specs/divide.md#layout), joined by a monotone cubic.
PROFILE_EN = ((-400.0, -12.0), (-110.0, -9.0), (-60.0, -6.0), (-30.0, -2.0), (-10.0, 0.0), (45.0, 1.2),
              (95.0, 2.5), (112.0, 1.0), (150.0, -6.0), (190.0, -12.0), (205.0, -14.0), (260.0, -17.0),
              (500.0, -18.0))
# The west shoulder under the cairn (D01): a broad swell of the ground that
# lifts the profile to D01's height there, fading over SHOULDER_M.
SHOULDER_M = 30.0
# Along the crest the top sinks a little towards its north and south ends.
CREST_DIP_M, CREST_DIP_FROM_M, CREST_DIP_TO_M = 1.5, 120.0, 220.0
PAD_FADE_M = 12.0
TRACK_HALF_M = 2.0         # the tracks' flat width either side of their line
ROUGH_M = 0.3              # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILL_M = 9.0               # height the hills reach past the map bounds
HILL_FADE_M = 70.0
SCRUB_SPACING_M = 3.0
TREE_SPACING_M = 12.0
ROCK_SPACING_M = 16.0
MAP_PX_PER_M = 1.5
CONTOUR_M = 1.0

# The divide's own statics (their meshes are built here). The crest's pillar
# is the monitor station's (tools/gen_station.py), placed again here.
STATICS = ("ds_dv_cairn",)
PILLAR = "ds_st_pillar"


class Divide:
    """The generated divide for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        d01 = next(p["markM"] for p in fx["points"] if p["id"] == "D01")
        self.shoulder = (d01[0], d01[1], d01[2] - self._profile(d01[0]))
        self._residual_base = {(pe, pn): self._divide(pe, pn) for _, pe, pn, _, _ in self.pads}
        self.lines = self._lines()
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
        """The track up from the settlement and the valley track: segments (a, b)
        whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for pts in (lay["pathM"], lay["valleyTrackM"]):
            out += list(zip(pts, pts[1:]))
        return out

    def _walked(self, e, n):
        """Metres from the nearest pad or track (0 on one)."""
        best = 1e9
        for _, pe, pn, _, r in self.pads:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if d < best:
                best = d
        for a, b in self.lines:
            d = _seg_param(e, n, a, b)[0] - TRACK_HALF_M
            if d < best:
                best = d
        return max(0.0, best)

    def _outside_bounds(self, e, n):
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        dx = max(e0 - e, 0.0, e - e1)
        dy = max(n0 - n, 0.0, n - n1)
        return math.sqrt(dx * dx + dy * dy)

    @staticmethod
    def _profile(e):
        """The profile's height at e: monotone cubic between the knots
        (Fritsch-Carlson), so that slopes run on through them without flats."""
        k = PROFILE_EN
        if e <= k[0][0]:
            return k[0][1]
        if e >= k[-1][0]:
            return k[-1][1]
        d = [(k[i + 1][1] - k[i][1]) / (k[i + 1][0] - k[i][0]) for i in range(len(k) - 1)]
        m = [d[0]] + [0.0 if d[i - 1] * d[i] <= 0.0 else (d[i - 1] + d[i]) / 2.0 for i in range(1, len(d))] + [d[-1]]
        for i in range(len(d)):
            if d[i] == 0.0:
                m[i] = m[i + 1] = 0.0
            else:
                a, b = m[i] / d[i], m[i + 1] / d[i]
                r = a * a + b * b
                if r > 9.0:
                    t = 3.0 / math.sqrt(r)
                    m[i], m[i + 1] = t * a * d[i], t * b * d[i]
        for i in range(len(d)):
            (e0, h0), (e1, h1) = k[i], k[i + 1]
            if e <= e1:
                w = e1 - e0
                t = (e - e0) / w
                t2, t3 = t * t, t * t * t
                return ((2 * t3 - 3 * t2 + 1) * h0 + (t3 - 2 * t2 + t) * w * m[i] + (-2 * t3 + 3 * t2) * h1
                        + (t3 - t2) * w * m[i + 1])
        return k[-1][1]

    def _divide(self, e, n):
        """The divide alone: its profile across, the west shoulder under the
        cairn, sinking a little along the crest towards its ends."""
        se, sn, sh = self.shoulder
        swell = sh * math.exp(-((e - se) ** 2 + (n - sn) ** 2) / (SHOULDER_M * SHOULDER_M))
        return self._profile(e) + swell - CREST_DIP_M * smoothstep(CREST_DIP_FROM_M, CREST_DIP_TO_M, abs(n))

    def _smooth(self, e, n):
        """The divide plus every anchor's difference from it, by inverse-distance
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
        return self._divide(e, n) + num / den

    def _pad_blend(self, e, n, ground):
        """Pads and the tracks take their own height exactly; around them the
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
            d -= TRACK_HALF_M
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

    def on_track(self, e, n, width):
        return any(_seg_param(e, n, a, b)[0] <= width for a, b in self.lines)

    def in_scrub(self, e, n):
        """Inside the crest's THORN_SCRUB cover region (even-odd rule)."""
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
        if self.on_track(e, n, 1.6):
            return textures["road"]
        if self.in_scrub(e, n):
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.45:
            return textures["rock"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Green grass in the early sun, warm on the top, cooler down in the valley."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        high = smoothstep(-12.0, 2.0, self.heights[j * GRID + i])
        v = (0.84 + 0.12 * sun) * (0.88 + 0.14 * high)
        warm = 0.08 * sun + 0.06 * high
        return (min(255, int(255 * v * 0.92 * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.5))),
                min(255, int(255 * v * 0.78)))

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

    def _on_ground(self, e, n):
        return [e, n, self.ground_m(e, n)]

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx = self.fx
        centre = fx["clearing"]["centerM"]
        b = fx["base"]["markM"]
        out = [("ds_benchmark", b, 0.0, 1.0)]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        # The crest's pillar beside B101, its mark at its foot, clear of the tripod.
        out.append((PILLAR, self._on_ground(b[0] + 1.6, b[1] + 1.2), 0.0, 1.0))
        # The old cairn on the west shoulder, beside D01.
        d01 = next(p["markM"] for p in fx["points"] if p["id"] == "D01")
        out.append(("ds_dv_cairn", self._on_ground(d01[0] - 1.8, d01[1] + 0.6), 25.0, 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        out += self._scrub()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _keep_clear(self, e, n, margin=3.0):
        """True where a prop would block a mark, a pad, a track or Kauê's way up."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_track(e, n, 4.0):
            return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        return False

    def _scrub(self):
        """Thorn shrubs at the crest's south corner, thick enough to read as the cover."""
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
                if self.in_scrub(je, jn) and hash01(gi, 3, SEED) < 0.6 and not self._keep_clear(je, jn, 1.5):
                    yaw = round(hash01(gi, 4, SEED) * 360.0, 1)
                    scale = round(0.6 + 0.5 * hash01(gi, 5, SEED), 3)
                    out.append(("ds_shrub", [je, jn, self.ground_m(je, jn) - 0.1], yaw, scale))
                e += SCRUB_SPACING_M
            n += SCRUB_SPACING_M
        return out

    def _scatter(self):
        """No trees on the crest: a few rocks in the grass, dead trees and shrubs
        down the valley side, conifers on the hills past the bounds."""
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
                elif out_m == 0.0 and je > 125.0 and roll < 0.12 and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_dead_tree_b", "ds_shrub", "ds_rock")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += TREE_SPACING_M
            n += TREE_SPACING_M
        # Rocks in the grass of the top, half sunk.
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        n = n0
        while n <= n1:
            e = e0
            while e <= min(e1, 120.0):
                gi += 1
                je = e + (hash01(gi, 21, SEED) - 0.5) * ROCK_SPACING_M * 0.8
                jn = n + (hash01(gi, 22, SEED) - 0.5) * ROCK_SPACING_M * 0.8
                if hash01(gi, 23, SEED) < 0.12 and not self.in_scrub(je, jn) and not self._keep_clear(je, jn, 5.0):
                    yaw = round(hash01(gi, 24, SEED) * 360.0, 1)
                    scale = round(0.5 + 0.5 * hash01(gi, 25, SEED), 3)
                    out.append(("ds_rock", [je, jn, self.ground_m(je, jn) - 0.25], yaw, scale))
                e += ROCK_SPACING_M
            n += ROCK_SPACING_M
        return out

    def cell_refs(self, refnum0, light_id, light_height_m):
        refs = {}
        c = self.fx["clearing"]["centerM"]
        places = self.placements() + [(light_id, (c[0], c[1], c[2] + light_height_m), 0.0, 1.0)]
        for k, (pid, (e, n, z), yaw, scale) in enumerate(places):
            x = self.origin[0] + e * self.u
            y = self.origin[1] + n * self.u
            cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
            rot = (0.0, 0.0, yaw * mk.PI / 180.0)
            refs.setdefault(cell, []).append((refnum0 + k, pid, (x, y, self.origin[2] + z * self.u), rot, scale))
        return refs, len(places)

    def records(self, textures, refnum0, light_id, light_height_m):
        """The divide's statics, the region, cells and land records, and the
        number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs.append(esm3.regn(REGION, [100, 0, 0, 0, 0, 0, 0, 0, 0, 0], (104, 128, 84)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, both tracks drawn in and
        the thorn scrub darker."""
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
                t = smoothstep(-14.0, 3.0, z)
                base = (0.40 + 0.20 * t, 0.50 + 0.12 * t, 0.34 + 0.06 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M, so the divide reads on the map.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_scrub(e, n):
                    base = (0.34, 0.40, 0.28)
                if self.on_track(e, n, 1.3):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each track, on Kauê's way up and from the
        pillar to each corner (rise over run), for the report."""
        worst, where = 0.0, "-"
        lay = self.fx["layout"]
        b = self.fx["base"]["markM"]
        legs = [("track", lay["pathM"]), ("valley track", lay["valleyTrackM"]),
                ("approach", self.fx["duel"]["approachM"] + [b])]
        legs += [(p["id"], [b, p["markM"]]) for p in self.fx["points"]]
        for name, nodes in legs:
            for a, c in zip(nodes, nodes[1:]):
                length = math.sqrt((c[0] - a[0]) ** 2 + (c[1] - a[1]) ** 2)
                steps = max(2, int(length / 1.0))
                prev = self.ground_m(a[0], a[1])
                for k in range(1, steps + 1):
                    t = k / steps
                    z = self.ground_m(a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t)
                    s = abs(z - prev) / (length / steps)
                    if s > worst:
                        worst, where = s, name
                    prev = z
        return worst, where

    def entry_hidden(self, eye_m=1.7, head_m=1.7):
        """True when the ground hides a man's head at Kauê's way in from a
        standing eye at B101: he walks up into sight."""
        b = self.fx["base"]["markM"]
        x = self.fx["duel"]["entryM"]
        z0, z1 = b[2] + eye_m, x[2] + head_m
        steps = 400
        for k in range(1, steps):
            t = k / steps
            e, n = b[0] + (x[0] - b[0]) * t, b[1] + (x[1] - b[1]) * t
            if self.ground_m(e, n) > z0 + (z1 - z0) * t:
                return True
        return False

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        return (f"divide: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"Kauê's way in {'below the skyline' if self.entry_hidden() else 'IN SIGHT'} from B101")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0),
           (fx["base"]["id"], fx["base"]["markM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    # The tracks' vertices: small pads, so that a track's slope runs through
    # them without a step.
    out += [(f"pathM.{k + 1}", node, 1.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"valleyTrackM.{k + 1}", node, 1.0) for k, node in enumerate(lay["valleyTrackM"])]
    seen, unique = set(), []
    for name, p, r in out:
        if name not in seen:
            seen.add(name)
            unique.append((name, float(p[0]), float(p[1]), float(p[2]), r))
    return unique


# ---------------------------------------------------------------- meshes (metres, origin at the foot)

def cairn():
    """The old cairn on the divide's west shoulder: field stones stacked waist
    high round a weathered post, a ring of fallen ones round its foot."""
    m = mk.Mesh()
    layers = ((0.0, 0.62, 9), (0.32, 0.5, 8), (0.6, 0.38, 7), (0.85, 0.26, 5))
    for li, (z, r, count) in enumerate(layers):
        for k in range(count):
            a = 2 * mk.PI * (k + 0.5 * li) / count
            s = 0.16 + 0.06 * hash01(li * 17 + k, 61, SEED)
            x, y = r * mk.dsin(a), r * mk.dcos(a)
            stone = mk.Transform(at=(x, y, z), yaw=hash01(li * 17 + k, 62, SEED) * 90.0)
            m.box("boulder", (-s, -s * 0.8, 0.0), (s, s * 0.8, 0.3), stone, tile=0.5, collide=False)
    m.cylinder("deadwood", 0.06, 0.0, 1.45, segments=6, tile=0.6, collide=False)              # the post
    for k in range(6):
        a = hash01(k, 63, SEED) * 360.0
        r = 0.9 + 0.5 * hash01(k, 64, SEED)
        x, y = r * mk.dsin(a * mk.PI / 180), r * mk.dcos(a * mk.PI / 180)
        m.box("boulder", (x - 0.14, y - 0.1, -0.08), (x + 0.14, y + 0.1, 0.14), mk.Transform(yaw=a), tile=0.5,
              collide=False)
    m.merge_collision_box((-0.75, -0.75, 0.0), (0.75, 0.75, 1.1))
    return m


MESHES = {"ds_dv_cairn": cairn}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_divide.py")
            for mid, build in MESHES.items()}
