"""The far orchard of mission 6 (specs/orchard.md): its land cells, props, meshes
and map backdrop, written into content/datum.omwaddon by tools/gen_valley.py.

The orchard lies east of the watchpost, in its own block of exterior cells,
with its ENU origin (B61's mark, at the orchard's gate) at E.ORCHARD_ORIGIN of
content/scripts/datum/enu.lua. The ground is built like the watchpost's:

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the orchard's plain rising gently east from
   the gate to the fence corners, the stream's bed along STREAM (layout's
   streamEN) a little below its banks, and the outsiders' rise beyond it,
   plus each anchor's difference from it spread by inverse-distance weights
   that fade to nothing RESIDUAL_REACH_M from the anchors;
2. a little relief on the grass, away from the walked ground (pads, the
   track, the south lane and the patrols' legs);
3. a flat pad at each anchor, and along the track and the lane, blended into
   the grass over PAD_FADE_M.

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
from gen_quarry import _bearing, _clue, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "orchard-06.json")
MAP_REL = os.path.join("textures", "datum", "map_orchard.png")

SEED = 6101  # change only on purpose: it reshapes the orchard
REGION = "far_orchard"
CELLS_X = range(60, 66)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the plain fades out beyond this
# The plain (specs/orchard.md#layout): level by the gate, rising over the
# orchard to PLAIN_RISE_M by the east rows, and beyond the stream to the
# outsiders' rise, RISE_M higher.
PLAIN_RISE_M, PLAIN_RISE_E = 3.2, (10.0, 130.0)
RISE_M, RISE_E = 1.5, (165.0, 225.0)
STREAM_DEPTH_M, STREAM_HALF_M = 1.1, 3.5   # the bed below its banks, and its half width
PAD_FADE_M = 12.0
ROUGH_M = 0.3              # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILL_M = 9.0               # height the hills reach past the map bounds
HILL_FADE_M = 70.0
# The orchard's rows (north to south, ROW_SPACING_M apart, a tree every
# TREE_SPACING_M), between the gate and the fence line, ORCHARD_E_M east of
# the gate onwards.
ROW_SPACING_M, TREE_SPACING_M, ORCHARD_E_M = 8.0, 6.0, 28.0
ORCHARD_N = (-75.0, 102.0)
SCATTER_SPACING_M = 12.0
FENCE_BAY_M = 3.0          # one bay of the outsiders' fence, post to post
FENCE_DOWN_M = 15.0        # the fence lies flattened this far either side of S61
MAP_PX_PER_M = 1.5
CONTOUR_M = 1.0

# The clue props (specs/orchard.md#clues): activators standing on the clues'
# positions, which is how the mission finds them (scripts/datum/mission.lua).
# The pickers' board hangs on the gate post. Record names show on the
# engine's tooltip and are not localized (M6).
CLUE_PROPS = {
    "ds_orchard_hives": ("K61", "Dead hives", "ds_or_hives"),
    "ds_orchard_board": ("K62", "Pickers' board", "ds_notice"),
}

# The orchard's own statics (their meshes are built here).
STATICS = ("ds_fruit_tree", "ds_windmill", "ds_or_gate", "ds_or_fence", "ds_or_fence_down", "ds_or_shack",
           "ds_or_shelter", "ds_or_names")


class Orchard:
    """The generated orchard for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        lay = fx["layout"]
        self.stream = list(zip(lay["streamEN"], lay["streamEN"][1:]))
        self.fence = list(zip(lay["outsidersFenceEN"], lay["outsidersFenceEN"][1:]))
        self._residual_base = {(pe, pn): self._plain(pe, pn) for _, pe, pn, _, _ in self.pads}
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
        """The track and the south lane: segments (a, b) whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for name in ("pathM", "laneM"):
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

    def stream_m(self, e, n):
        """Metres from the stream's line."""
        return min(_seg_param(e, n, a, b)[0] for a, b in self.stream)

    def _walked(self, e, n):
        """Metres from the nearest pad, the track, the lane or a patrol leg (0 on one)."""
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

    def _plain(self, e, n):
        """The plain alone: rising east over the orchard, the stream's bed cut
        into it, and the outsiders' rise beyond."""
        z = PLAIN_RISE_M * smoothstep(PLAIN_RISE_E[0], PLAIN_RISE_E[1], e)
        z += RISE_M * smoothstep(RISE_E[0], RISE_E[1], e)
        d = self.stream_m(e, n)
        return z - STREAM_DEPTH_M * math.exp(-(d / STREAM_HALF_M) ** 2)

    def _smooth(self, e, n):
        """The plain plus every anchor's difference from it, by inverse-distance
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
        return self._plain(e, n) + num / den

    def _pad_blend(self, e, n, ground):
        """Pads, the track and the lane take their own height exactly; around
        them the ground blends in over PAD_FADE_M."""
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
                # 2. Relief away from the walked ground and the stream, and the hills past the bounds.
                walked = self._walked(e, n)
                b_out = self._outside_bounds(e, n)
                calm = smoothstep(ROUGH_CLEAR_M[0], ROUGH_CLEAR_M[1], walked) * \
                    smoothstep(STREAM_HALF_M, 3.0 * STREAM_HALF_M, self.stream_m(e, n))
                g += ROUGH_M * fbm(e / 14.0, n / 14.0, SEED + 1, 3) * calm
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

    def in_cover(self, e, n):
        """Inside a cover region, the east rows' (even-odd rule)."""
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

    def inside_fence(self, e, n):
        """West of the fence's line (the corners, extended north and south): the orchard."""
        pts = [self._point(pid) for pid in self.fx["boundaryLine"]["pointIds"]]
        if n >= pts[0][1]:
            return e < pts[0][0]
        if n <= pts[-1][1]:
            return e < pts[-1][0]
        for a, b in zip(pts, pts[1:]):
            lo, hi = min(a[1], b[1]), max(a[1], b[1])
            if lo <= n <= hi:
                t = (n - a[1]) / (b[1] - a[1])
                return e < a[0] + (b[0] - a[0]) * t
        return False

    def _point(self, pid):
        return next(p["markM"] for p in self.fx["points"] if p["id"] == pid)

    def in_orchard(self, e, n):
        return ORCHARD_E_M <= e and ORCHARD_N[0] <= n <= ORCHARD_N[1] and self.inside_fence(e, n)

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        if self.stream_m(e, n) <= STREAM_HALF_M * 0.8:
            return textures["mud"]
        if self.in_orchard(e, n):
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.5:
            return textures["rock"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Green grass in the morning haze, the refuge warm, the orchard's floor
        darker under the trees, the stream's bed wet."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        wet = 1.0 - smoothstep(STREAM_HALF_M * 0.6, STREAM_HALF_M * 1.6, self.stream_m(e, n))
        shade = 0.9 if self.in_orchard(e, n) else 1.0
        v = (0.84 + 0.16 * sun) * shade * (1.0 - 0.18 * wet)
        warm = 0.12 * sun
        return (min(255, int(255 * v * 0.92 * (1.0 + warm))), min(255, int(255 * v * (1.0 + warm * 0.6))),
                min(255, int(255 * v * 0.80)))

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

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx = self.fx
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", c["markM"], 0.0, 1.0) for c in fx["baseCandidates"]]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        for pid, (cid, _, _) in sorted(CLUE_PROPS.items()):
            k = _clue(fx, cid)
            out.append((pid, k, _bearing(k, centre), 1.0))
        # The gate beside the board, facing the track in.
        k = _clue(fx, "K62")
        out.append(("ds_or_gate", [k[0], k[1] - 0.4, k[2]], _bearing(k, fx["spawnM"]), 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        # The windmill a few metres north-east of B62, clear of its pad.
        b = next(c["markM"] for c in fx["baseCandidates"] if c["id"] == "B62")
        out.append(("ds_windmill", [b[0] + 4.5, b[1] + 4.5, self.ground_m(b[0] + 4.5, b[1] + 4.5)], 225.0, 1.0))
        out += self._truth_props()
        out += self._outsiders_fence()
        out += self._rows()
        out += self._stream_banks()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _truth_props(self):
        """The truth sites' own props (specs/orchard.md#the-truths): the houses on
        the rise round S62, the wall of names, and the shelter at the culvert's
        mouth by S63 under the lane. S61 is the fence's flattened stretch."""
        out = []
        s62 = self._site("S62")
        for k, (de, dn, yaw) in enumerate(((4.0, 3.0, 250.0), (11.0, -4.0, 270.0), (9.0, 9.0, 230.0))):
            e, n = s62[0] + de, s62[1] + dn
            out.append(("ds_or_shack", [e, n, self.ground_m(e, n)], yaw, 1.0))
        e, n = s62[0] + 2.0, s62[1] - 1.5
        out.append(("ds_or_names", [e, n, self.ground_m(e, n)], 255.0, 1.0))
        # The culvert's mouth opens north on the stream's bed at S63; its back
        # runs into the lane's embankment, the lane on its roof.
        s63 = self._site("S63")
        out.append(("ds_or_shelter", [s63[0], s63[1] - 1.5, s63[2]], 0.0, 1.0))
        return out

    def _outsiders_fence(self):
        """One bay every FENCE_BAY_M along the outsiders' fence, flattened within
        FENCE_DOWN_M of S61 (the creatures went through there)."""
        out = []
        s61 = self._site("S61")
        for a, b in self.fence:
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            yaw = _bearing(a, b)
            for k in range(int(length // FENCE_BAY_M)):
                t = (k + 0.5) * FENCE_BAY_M / length
                e, n = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                down = math.sqrt((e - s61[0]) ** 2 + (n - s61[1]) ** 2) <= FENCE_DOWN_M
                if self._keep_clear(e, n, 1.0, legs=False):
                    continue
                out.append(("ds_or_fence_down" if down else "ds_or_fence", [e, n, self.ground_m(e, n)], yaw, 1.0))
        return out

    def _keep_clear(self, e, n, margin=3.0, legs=True):
        """True where a prop would block a mark, a pad, the track, the lane or a patrol's walk."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        if legs:
            for a, b in self.legs:
                if _seg_param(e, n, a, b)[0] < margin:
                    return True
        c = self.fx["clearing"]
        if (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 3.0) ** 2:
            return True
        return False

    def _rows(self):
        """The orchard's fruit trees in rows, north to south, inside the fence
        line, thick under the east rows' cover."""
        out = []
        gi = 0
        e = ORCHARD_E_M
        while e < 160.0:
            n = ORCHARD_N[0]
            while n <= ORCHARD_N[1]:
                gi += 1
                je = e + (hash01(gi, 1, SEED) - 0.5) * 0.8
                jn = n + (hash01(gi, 2, SEED) - 0.5) * 0.8
                if self.in_orchard(je, jn) and not self._keep_clear(je, jn, 2.0) and hash01(gi, 3, SEED) < 0.9 \
                        and self.stream_m(je, jn) > STREAM_HALF_M + 2.0:
                    yaw = round(hash01(gi, 4, SEED) * 360.0, 1)
                    scale = round(0.85 + 0.3 * hash01(gi, 5, SEED), 3)
                    out.append(("ds_fruit_tree", [je, jn, self.ground_m(je, jn) - 0.1], yaw, scale))
                n += TREE_SPACING_M
            e += ROW_SPACING_M
        return out

    def _stream_banks(self):
        """Reeds and stones along the stream's banks."""
        out = []
        gi = 0
        for a, b in self.stream:
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            for k in range(int(length // 5.0)):
                gi += 1
                t = (k + hash01(gi, 21, SEED)) * 5.0 / length
                side = 1.0 if hash01(gi, 22, SEED) < 0.5 else -1.0
                off = side * (STREAM_HALF_M + 0.5 * hash01(gi, 23, SEED))
                de, dn = (b[1] - a[1]) / length, -(b[0] - a[0]) / length
                e, n = a[0] + (b[0] - a[0]) * t + de * off, a[1] + (b[1] - a[1]) * t + dn * off
                if self._keep_clear(e, n, 1.5):
                    continue
                model = "ds_reeds" if hash01(gi, 24, SEED) < 0.7 else "ds_rock"
                scale = round(0.6 + 0.4 * hash01(gi, 25, SEED), 3) if model == "ds_rock" else 1.0
                out.append((model, [e, n, self.ground_m(e, n) - 0.1], round(hash01(gi, 26, SEED) * 360.0, 1), scale))
        return out

    def _scatter(self):
        """A few shrubs on the pasture outside the orchard, conifers on the hills."""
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
                    model = ("ds_conifer_a", "ds_conifer_b", "ds_dead_tree_a", "ds_conifer_c")[
                        int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                elif out_m == 0.0 and roll < 0.06 and not self.in_orchard(je, jn) and \
                        self.stream_m(je, jn) > 8.0 and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_fruit_tree", "ds_shrub", "ds_rock")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += SCATTER_SPACING_M
            n += SCATTER_SPACING_M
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
        """The orchard's statics and clue props, the region, cells and land
        records, and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs += [esm3.acti(pid, model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [0, 100, 0, 0, 0, 0, 0, 0, 0, 0], (92, 110, 80)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up, the track and the lane
        drawn in, the orchard darker, the stream and the outsiders' fence."""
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
                t = smoothstep(-1.0, 6.0, z)
                base = (0.44 + 0.16 * t, 0.54 + 0.10 * t, 0.34 + 0.06 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_orchard(e, n):
                    base = (0.34, 0.46, 0.28)
                    if self.in_cover(e, n):
                        base = (0.28, 0.40, 0.24)
                if self.stream_m(e, n) <= 1.6:
                    base, k = (0.36, 0.48, 0.58), 0.7 + 0.3 * shade
                if any(_seg_param(e, n, a, b)[0] <= 0.5 for a, b in self.fence):
                    base, k = (0.30, 0.24, 0.18), 0.8
                if self.on_road(e, n, 1.3):
                    base, k = (0.66, 0.58, 0.42), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg, the track and the lane (rise over run), for the report."""
        worst, where = 0.0, "-"
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs += [("track", self.fx["layout"]["pathM"]), ("lane", self.fx["layout"]["laneM"])]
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

    def sites_beyond(self):
        """True when every truth site lies beyond the stream (east of it, and
        so outside the orchard), as the spec has them."""
        for s in self.fx["truths"]["sites"]:
            e, n = s["positionM"][0], s["positionM"][1]
            if self.in_orchard(e, n) or self.inside_fence(e, n):
                return False
        return True

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        trees = sum(1 for p in self.placements() if p[0] == "ds_fruit_tree")
        return (f"orchard: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, {trees} fruit trees, "
                f"truth sites {'beyond the fence' if self.sites_beyond() else 'INSIDE THE ORCHARD'}")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(c["id"], c["markM"], 4.0) for c in fx["baseCandidates"]]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(s["id"], s["positionM"], 3.0) for s in fx["truths"]["sites"]]
    out.append((fx["outsider"]["id"], fx["outsider"]["positionM"], 3.0))
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"laneM.{k + 1}", node, 3.0) for k, node in enumerate(lay["laneM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

def fruit_tree():
    """An old apple tree: a short, leaning trunk, three limbs and a broad,
    rounded crown low enough to shade the ground under it."""
    m = mk.Mesh()
    trunk = mk.Transform(tilt=6.0)
    m.cylinder("bark", 0.2, -0.3, 1.5, trunk, segments=7, radius_top=0.15, tile=1.0, collide=False)
    m.merge_collision_box((-0.2, -0.2, 0.0), (0.2, 0.2, 1.4))
    top = trunk((0.0, 0.0, 1.4))
    for k in range(3):
        limb = mk.Transform(at=top, yaw=120.0 * k + 20.0, tilt=40.0)
        m.cylinder("bark", 0.09, 0.0, 1.5, limb, segments=5, radius_top=0.04, tile=0.8, collide=False)
    for k in range(5):
        a = 2 * mk.PI * k / 5
        d = 0.0 if k == 0 else 1.0
        x, y = top[0] + d * mk.dsin(a), top[1] + d * mk.dcos(a)
        r = 1.7 if k == 0 else 1.2
        crown = mk.Transform(at=(x, y, 0.0))
        m.cylinder("needles", r * 0.7, 1.7, 2.4, crown, segments=8, radius_top=r, tile=1.0, collide=False)
        m.cylinder("needles", r, 2.4, 3.6 + 0.3 * (k % 2), crown, segments=8, radius_top=r * 0.35, tile=1.0,
                   collide=False)
    return m


def windmill():
    """The old water-pumping windmill by B62: a four-legged lattice tower, its
    fan of blades turned to the wind, a tail vane and a tank beside it."""
    m = mk.Mesh()
    h, w0, w1 = 8.0, 1.4, 0.35
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            a, b = (sx * w0, sy * w0, 0.0), (sx * w1, sy * w1, h)
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2 + h * h)
            tilt = math.degrees(math.acos(h / length))
            yaw = math.degrees(math.atan2(-(b[0] - a[0]), -(b[1] - a[1])))
            leg = mk.Transform(at=a, yaw=yaw, tilt=tilt)
            m.cylinder("rust", 0.05, 0.0, length, leg, segments=4, collide=False)
    for z in (2.0, 4.5, 6.5):
        r = w0 + (w1 - w0) * z / h
        for x0, y0, x1, y1 in ((-r, -r, r, -r + 0.06), (-r, r - 0.06, r, r), (-r, -r, -r + 0.06, r), (r - 0.06, -r, r, r)):
            m.box("rust", (x0, y0, z), (x1, y1, z + 0.06), collide=False)
    m.merge_collision_box((-w0, -w0, 0.0), (w0, w0, 2.0))
    m.box("rust", (-0.4, -0.4, h), (0.4, 0.4, h + 0.3), collide=False)                       # head
    hub = (0.0, 0.7, h + 0.4)
    for k in range(12):
        blade = mk.Transform(at=hub, yaw=0.0, roll=30.0 * k)
        m.box("paint", (-0.12, -0.02, 0.3), (0.12, 0.02, 1.8), blade, tile=0.5, collide=False)
    m.box("paint", (-0.04, -2.6, h + 0.2), (0.04, -0.4, h + 0.6), collide=False)              # tail vane
    m.box("paint", (-0.05, -3.4, h - 0.2), (0.05, -2.6, h + 1.0), collide=False)
    m.cylinder("rust", 1.0, 0.0, 1.3, mk.Transform(at=(2.6, 0.0, 0.0)), segments=12, tile=1.0)   # tank
    return m


def gate():
    """The orchard's gate: two posts and a field gate swung open, a bar of
    Carbolife-free timber. The pickers' board hangs on the west post."""
    m = mk.Mesh()
    for x in (-1.9, 1.9):
        m.box("wood", (x - 0.1, -0.1, 0.0), (x + 0.1, 0.1, 1.6), tile=0.8)
    swing = mk.Transform(at=(1.9, 0.0, 0.0), yaw=-75.0)
    for z in (0.3, 0.7, 1.1):
        m.box("deadwood", (-3.6, -0.03, z), (0.0, 0.03, z + 0.1), swing, tile=1.0, collide=False)
    m.box("deadwood", (-3.6, -0.03, 0.3), (-3.5, 0.03, 1.2), swing, collide=False)
    m.box("deadwood", (-0.15, -0.03, 0.3), (-0.05, 0.03, 1.2), swing, collide=False)
    return m


def hives():
    """K61: a row of hive boxes on a plank at the orchard's foot, lids off, and
    the empty sprayer drums stacked behind them. Faces local +Y."""
    m = mk.Mesh()
    m.box("deadwood", (-2.2, -0.3, 0.2), (2.2, 0.3, 0.28), tile=1.0)
    for k in range(5):
        x = -1.8 + 0.9 * k
        m.box("paint", (x - 0.25, -0.22, 0.28), (x + 0.25, 0.22, 0.78), tile=0.5)
        if k % 2 == 0:
            m.box("paint", (x - 0.3, 0.3, 0.0), (x + 0.3, 0.36, 0.5),
                  mk.Transform(at=(0.0, 0.35, 0.0), tilt=-70.0), tile=0.5, collide=False)    # a lid in the grass
        m.box("paper", (x - 0.2, -0.18, 0.775), (x + 0.2, 0.18, 0.78), tile=0.4, collide=False)  # the dead, dry layer
    for k, (x, y, z) in enumerate(((-1.4, -1.0, 0.0), (-0.6, -1.0, 0.0), (0.2, -1.0, 0.0), (-1.0, -1.0, 0.9))):
        m.cylinder("rust", 0.29, z, z + 0.88, mk.Transform(at=(x, y, 0.0)), segments=10, tile=0.6)
    m.cylinder("rust", 0.29, 0.0, 0.88, mk.Transform(at=(1.3, -1.2, 0.3), tilt=90.0, yaw=60.0), segments=10,
               tile=0.6, collide=False)
    return m


def fence_bay(down):
    """One FENCE_BAY_M bay of the outsiders' fence along local +Y: two wooden
    posts and three strands of wire, no glowing strip. Flattened: the posts
    snapped and lying inward (local +X), the wire trodden into the mud."""
    m = mk.Mesh()
    half = FENCE_BAY_M / 2.0
    for k, y in enumerate((-half, half)):
        if down:
            post = mk.Transform(at=(0.1, y, 0.06), tilt=90.0, yaw=-90.0 + 18.0 * (k - 0.5))
            m.box("deadwood", (-0.06, -0.06, 0.0), (0.06, 0.06, 1.3), post, tile=0.6, collide=False)
            m.box("deadwood", (-0.07, y - 0.07, 0.0), (0.07, y + 0.07, 0.2), collide=False)   # the stump
        else:
            m.box("deadwood", (-0.06, y - 0.06, 0.0), (0.06, y + 0.06, 1.4), tile=0.6, collide=False)
    for z in (0.35, 0.75, 1.15):
        if down:
            m.box("rust", (0.2 + 0.25 * z, -half, 0.02), (0.22 + 0.25 * z, half, 0.04), collide=False)
        else:
            m.box("rust", (-0.01, -half, z), (0.01, half, z + 0.015), collide=False)
    return m


def shack():
    """An outsider's house on the rise: walls of mismatched boards and sheet
    metal, a lean-to roof, its door barred from inside and broken in (the
    door lies inward, local +Y the front)."""
    m = mk.Mesh()
    w, d, th = 2.0, 1.7, 0.1
    m.box("wood", (-w, -d, 0.0), (w, -d + th, 2.1), tile=1.2)                                # back wall
    m.box("rust", (-w, -d + th, 0.0), (-w + th, d - th, 2.1), tile=1.0)                      # side walls, sheet metal
    m.box("wood", (w - th, -d + th, 0.0), (w, d - th, 2.4), tile=1.2)
    m.box("rust", (-w, d - th, 0.0), (-0.45, d, 2.4), tile=1.0)                              # front wall
    m.box("wood", (0.45, d - th, 0.0), (w, d, 2.4), tile=1.2)
    m.box("wood", (-0.45, d - th, 2.0), (0.45, d, 2.4), tile=1.2)
    m.box("deadwood", (-0.45, d - 0.9, 0.02), (0.45, d - 0.85, 0.06), collide=False)        # the door, broken in
    m.box("deadwood", (-0.4, d - 1.0, 0.06), (0.4, d - 0.2, 0.1), mk.Transform(yaw=8.0), collide=False)
    m.box("deadwood", (-0.6, d - 0.2, 0.9), (0.6, d - 0.14, 1.0), mk.Transform(at=(0.0, 0.0, 0.0), roll=35.0),
          collide=False)                                                                     # the bar, split
    roof = mk.Transform(at=(0.0, 0.0, 2.25), tilt=-8.0)
    m.box("rust", (-w - 0.3, -d - 0.3, 0.0), (w + 0.3, d + 0.4, 0.05), roof, tile=1.5, collide=False)
    # Inside: a cold fire ring and a pot on it.
    m.cylinder("boulder", 0.4, 0.0, 0.15, mk.Transform(at=(0.6, -0.6, 0.0)), segments=8, tile=0.5, collide=False)
    m.cylinder("rust", 0.18, 0.15, 0.4, mk.Transform(at=(0.6, -0.6, 0.0)), segments=8, tile=0.4, collide=False)
    return m


def names_wall():
    """The wall by the door with names painted on it, one under another, some
    crossed out: pale painted strokes on boards, darker strikes through some."""
    m = mk.Mesh()
    m.box("wood", (-1.5, -0.08, 0.0), (1.5, 0.08, 2.0), tile=1.2)
    for k in range(9):
        z = 1.75 - 0.18 * k
        length = 0.5 + 0.6 * hash01(k, 71, SEED)
        x0 = -1.2 + 0.25 * hash01(k, 72, SEED)
        m.box("paper", (x0, 0.081, z), (x0 + length, 0.085, z + 0.07), tile=0.3, collide=False)
        if hash01(k, 73, SEED) < 0.4:
            m.box("paint", (x0 - 0.05, 0.086, z + 0.025), (x0 + length + 0.05, 0.09, z + 0.045), tile=0.3,
                  collide=False)
    return m


def shelter():
    """The culvert under the south lane, where families shelter (S63): a
    concrete box culvert tall enough to stand in, along local +Y, its mouth
    open at local +Y with blankets, a water drum and a child's drawing inside."""
    m = mk.Mesh()
    w, h, d = 1.3, 2.0, 3.0
    m.box("concrete", (-w - 0.2, -d, -0.2), (w + 0.2, d, 0.0), tile=1.5)                     # floor
    m.box("concrete", (-w - 0.2, -d, h), (w + 0.2, d, h + 0.3), tile=1.5)                    # roof, the lane on it
    for x0, x1 in ((-w - 0.2, -w), (w, w + 0.2)):
        m.box("concrete", (x0, -d, 0.0), (x1, d, h), tile=1.5)
    for k, (x, y) in enumerate(((-0.6, 1.5), (0.3, 0.6), (-0.5, -0.6))):
        m.box("paint", (x - 0.45, y - 0.9, 0.0), (x + 0.45, y + 0.9, 0.12), mk.Transform(yaw=10.0 * k),
              tile=0.6, collide=False)                                                       # blankets
    m.cylinder("rust", 0.29, 0.0, 0.88, mk.Transform(at=(0.85, -1.6, 0.0)), segments=10, tile=0.6)  # water drum
    m.box("paper", (-w + 0.01, 0.4, 0.9), (-w + 0.02, 0.9, 1.3), collide=False)              # the drawing
    m.box("ribbon", (-w + 0.021, 0.45, 1.0), (-w + 0.025, 0.85, 1.02), collide=False)        # its glowing fence
    m.box("paper", (w - 0.02, -0.5, 1.2), (w - 0.01, 0.8, 1.6), collide=False)               # the chalked note
    return m


MESHES = {"ds_fruit_tree": fruit_tree, "ds_windmill": windmill, "ds_or_gate": gate, "ds_or_hives": hives,
          "ds_or_fence": lambda: fence_bay(False), "ds_or_fence_down": lambda: fence_bay(True),
          "ds_or_shack": shack, "ds_or_names": names_wall, "ds_or_shelter": shelter}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_orchard.py")
            for mid, build in MESHES.items()}
