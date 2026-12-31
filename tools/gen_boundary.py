"""The old boundary of mission 8 (specs/boundary.md): its land cells, props,
meshes and map backdrop, written into content/datum.omwaddon by
tools/gen_valley.py.

The boundary lies east of the monitor station, in its own block of exterior
cells, with its ENU origin (B81's mark, at the crossroads) at
E.BOUNDARY_ORIGIN of content/scripts/datum/enu.lua. The ground is built like
the station's:

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the ground rising RISE_M from the
   crossroads (RISE_E) to the field past the wall and level beyond, plus each
   anchor's difference from it spread by inverse-distance weights that fade
   to nothing RESIDUAL_REACH_M from the anchors;
2. a little relief on the grass, away from the walked ground (pads, the
   path in, the lane and the patrols' legs);
3. a flat pad at each anchor, and along the path and the lane, blended into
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
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "boundary-08.json")
MAP_REL = os.path.join("textures", "datum", "map_boundary.png")

SEED = 8103  # change only on purpose: it reshapes the boundary's ground
REGION = "old_boundary"
CELLS_X = range(80, 86)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the rise fades out beyond this
# The rise (specs/boundary.md#layout): level by the crossroads, rising RISE_M
# between RISE_E, then level past the wall.
RISE_M, RISE_E = 4.0, (40.0, 140.0)
PAD_FADE_M = 12.0
ROUGH_M = 0.3              # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILLS_M = 9.0              # height the hills reach past the map bounds
HILLS_FADE_M = 70.0
# The old stone wall (layout.wallEN) stands WALL_OFFSET_M east of the fence's
# line, so the fence corners lie at its foot on the crossroads' side. A bay
# every WALL_BAY_M, with gaps for the lane (J03) and the south path (J04).
WALL_OFFSET_M, WALL_BAY_M, WALL_GAP_M = 1.8, 3.0, 3.2
HEDGE_SPACING_M = 2.6      # the hedgerow's bushes along the wall, and a few more in its cover region
HOLE_SPACING_M = 9.0       # the holes the old line's stones came from, along layout.oldLineEN
SCATTER_SPACING_M = 12.0
MAP_PX_PER_M = 1.5
CONTOUR_M = 0.5

# The clue props (specs/boundary.md#clues): activators standing on the clues'
# positions, which is how the mission finds them (scripts/datum/mission.lua).
# Record names show on the engine's tooltip and are not localized (M6).
CLUE_PROPS = {
    "ds_boundary_shrine": ("K81", "Shrine", "ds_bd_shrine"),
    "ds_boundary_notice": ("K82", "Boundary notice", "ds_notice"),
}

# The boundary's own statics (their meshes are built here). The hamlet's
# houses are the outsiders' (ds_or_shack, tools/gen_orchard.py defines it).
STATICS = ("ds_bd_wall", "ds_bd_hedge", "ds_bd_ditch", "ds_bd_well", "ds_bd_post", "ds_bd_hole", "ds_bd_stone")


def _in_poly(e, n, poly):
    """Even-odd rule."""
    inside = False
    for k in range(len(poly)):
        (x0, y0), (x1, y1) = poly[k], poly[(k + 1) % len(poly)]
        if (y0 > n) != (y1 > n) and e < x0 + (n - y0) * (x1 - x0) / (y1 - y0):
            inside = not inside
    return inside


class Boundary:
    """The generated boundary for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        # The pads kept level: the marks, the clues, the sites and where the
        # Surveyor starts. The rest (patrol, spawn, retreat and trap nodes, the
        # tracks' vertices) follow the rise.
        self.level = {"spawn", "checkpointSpawn"} | {c["id"] for c in fx["baseCandidates"]} | \
            {p["id"] for p in fx["points"] + fx["suspicion"]["points"]} | {c["id"] for c in fx["clues"]} | {s["id"] for s in fx["truths"]["sites"]}
        self._residual_base = {(pe, pn): self._hill(pe, pn) for _, pe, pn, _, _ in self.pads}
        self.lines = self._lines()
        self.legs = self._legs()
        self.walls = self.wall_segments()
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
        """The path in and the lane to the wall: segments (a, b) whose height runs a to b."""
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
        """The rise alone: level by the crossroads, rising east to the field past the wall."""
        return RISE_M * smoothstep(RISE_E[0], RISE_E[1], e)

    def _smooth(self, e, n):
        """The rise plus every anchor's difference from it, by inverse-distance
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
                # A walking pad on the slope tilts with the rise, so the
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
        """Inside a cover region, the hedgerow's."""
        return any(_in_poly(e, n, r["polygonEN"]) for r in self.fx["coverRegions"] if r.get("polygonEN"))

    def wall_segments(self):
        """The wall's line, WALL_OFFSET_M east of layout.wallEN: segments (a, b)."""
        out = []
        pts = self.fx["layout"]["wallEN"]
        for a, b in zip(pts, pts[1:]):
            dx, dy = b[0] - a[0], b[1] - a[1]
            length = math.sqrt(dx * dx + dy * dy)
            ox, oy = -dy / length * WALL_OFFSET_M, dx / length * WALL_OFFSET_M
            assert ox > 0.0, "layout.wallEN must run north to south"
            out.append(((a[0] + ox, a[1] + oy), (b[0] + ox, b[1] + oy)))
        return out

    def near_wall(self, e, n, width):
        return any(_seg_param(e, n, a, b)[0] <= width for a, b in self.walls)

    def wall_east_at(self, n):
        """The wall's east coordinate at northing n (None beyond its ends)."""
        for a, b in self.walls:
            lo, hi = min(a[1], b[1]), max(a[1], b[1])
            if lo <= n <= hi:
                t = (n - a[1]) / (b[1] - a[1])
                return a[0] + (b[0] - a[0]) * t
        return None

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        if self.in_cover(e, n) or self.near_wall(e, n, 2.0):
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.5:
            return textures["rock"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """Grass under a noon overcast, the refuge warm, the hedgerow's foot dark,
        the hamlet's yards gone to seed."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        h = self.fx["layout"]["hamletM"]
        yard = math.sqrt((e - h[0]) ** 2 + (n - h[1]) ** 2) < 16.0
        shade = 0.84 if self.in_cover(e, n) else (1.05 if yard else 1.0)
        v = (0.84 + 0.16 * sun) * shade
        warm = 0.12 * sun + 0.02
        return (min(255, int(255 * v * 0.86 * (1.0 + warm))), min(255, int(255 * v * 0.96 * (1.0 + warm * 0.5))),
                min(255, int(255 * v * 0.72)))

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

    def _point(self, pid):
        return next(p["markM"] for p in self.fx["points"] if p["id"] == pid)

    def _on_ground(self, e, n):
        return [e, n, self.ground_m(e, n)]

    def ditch_at(self):
        """The ditch's centre and its bearing: north of S81, along the lane."""
        s81 = self._site("S81")
        lane = self.fx["layout"]["laneM"]
        a, b = lane[-2], lane[-1]
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.sqrt(dx * dx + dy * dy)
        ux, uy = dx / length, dy / length
        return (s81[0] - uy * 4.0, s81[1] + ux * 4.0), _bearing(a, b)

    def houses(self):
        """The hamlet's houses round its well, each facing the well."""
        h = self.fx["layout"]["hamletM"]
        well = self.well_at()
        out = []
        for de, dn in ((-3.0, 9.0), (6.0, 8.5), (10.0, -1.5), (14.0, 9.0)):
            e, n = h[0] + de, h[1] + dn
            out.append((e, n, _bearing((e, n), well)))
        return out

    def well_at(self):
        s82 = self._site("S82")
        return (s82[0] + 2.6, s82[1] + 0.8)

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
            a = 2 * mk.PI * k / 24
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            out.append(("ds_stake", [e, n, centre[2]], (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        # The old boundary stone beside B82, clear of the receiver's tripod and of A81's walk.
        b = next(c["markM"] for c in fx["baseCandidates"] if c["id"] == "B82")
        out.append(("ds_bd_stone", self._on_ground(b[0] - 1.2, b[1] + 1.2), 15.0, 1.0))
        out += self._truth_props()
        out += self._wall()
        out += self._hedgerow()
        out += self._holes()
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _truth_props(self):
        """The sites' own props (specs/boundary.md#the-contradictions): the ditch
        with the old line's stones by S81, the hamlet's houses and its capped
        well by S82, and the patrol post whose board S83 reads."""
        out = []
        (e, n), yaw = self.ditch_at()
        out.append(("ds_bd_ditch", self._on_ground(e, n), yaw, 1.0))
        for e, n, yaw in self.houses():
            out.append(("ds_or_shack", self._on_ground(e, n), yaw, 1.0))
        e, n = self.well_at()
        out.append(("ds_bd_well", self._on_ground(e, n), 20.0, 1.0))
        # The post's doorway (its local +Y side) faces S83, where the Surveyor reads the board.
        p, s83 = self.fx["layout"]["postM"], self._site("S83")
        out.append(("ds_bd_post", self._on_ground(p[0], p[1]), _bearing(p, s83), 1.0))
        return out

    def _wall(self):
        """One bay every WALL_BAY_M along the wall, a gap where the lane and the
        south path go through it (by J03 and J04)."""
        out = []
        gaps = [self._point("J04")]
        for a, b in self.walls:
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            yaw = _bearing(a, b)
            bays = math.ceil(length / WALL_BAY_M)
            for k in range(bays):
                t = (k + 0.5) / bays
                e, n = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if self.on_road(e, n, WALL_GAP_M) or \
                        any((e - g[0]) ** 2 + (n - g[1]) ** 2 < (WALL_GAP_M + WALL_OFFSET_M) ** 2 for g in gaps):
                    continue
                out.append(("ds_bd_wall", self._on_ground(e, n), yaw, 1.0))
        return out

    def _hedgerow(self):
        """The hedgerow grown over the wall, and a few bushes more inside its cover region."""
        out = []
        gi = 0
        for a, b in self.walls:
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            steps = int(length // HEDGE_SPACING_M)
            for k in range(steps):
                gi += 1
                t = (k + 0.5) / steps
                e = a[0] + (b[0] - a[0]) * t + (hash01(gi, 51, SEED) - 0.3) * 1.2
                n = a[1] + (b[1] - a[1]) * t + (hash01(gi, 52, SEED) - 0.5) * 1.0
                if self.on_road(e, n, WALL_GAP_M) or self._at_mark(e, n, 1.6):
                    continue
                if any((e - g[0]) ** 2 + (n - g[1]) ** 2 < (WALL_GAP_M + WALL_OFFSET_M) ** 2
                       for g in [self._point("J04")]):
                    continue
                scale = round(0.85 + 0.35 * hash01(gi, 53, SEED), 3)
                out.append(("ds_bd_hedge", [e, n, self.ground_m(e, n) - 0.1], round(hash01(gi, 54, SEED) * 360.0, 1),
                            scale))
        poly = next(r["polygonEN"] for r in self.fx["coverRegions"] if r["id"] == "HEDGEROW")
        es, ns = [p[0] for p in poly], [p[1] for p in poly]
        n = min(ns)
        while n <= max(ns):
            e = min(es)
            while e <= max(es):
                gi += 1
                je = e + (hash01(gi, 55, SEED) - 0.5) * 3.0
                jn = n + (hash01(gi, 56, SEED) - 0.5) * 3.0
                if _in_poly(je, jn, poly) and hash01(gi, 57, SEED) < 0.3 and not self.near_wall(je, jn, 1.5) \
                        and not self._keep_clear(je, jn, 2.0):
                    scale = round(0.7 + 0.3 * hash01(gi, 58, SEED), 3)
                    out.append(("ds_bd_hedge", [je, jn, self.ground_m(je, jn) - 0.1],
                                round(hash01(gi, 59, SEED) * 360.0, 1), scale))
                e += HEDGE_SPACING_M * 2.0
            n += HEDGE_SPACING_M * 2.0
        return out

    def _holes(self):
        """The holes the old line's stones were dug from, along layout.oldLineEN,
        none by B82, whose stone still stands."""
        out = []
        b82 = next(c["markM"] for c in self.fx["baseCandidates"] if c["id"] == "B82")
        pts = self.fx["layout"]["oldLineEN"]
        gi = 0
        for a, b in zip(pts, pts[1:]):
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            for k in range(int(length // HOLE_SPACING_M)):
                gi += 1
                t = (k + 0.5) * HOLE_SPACING_M / length
                e, n = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if (e - b82[0]) ** 2 + (n - b82[1]) ** 2 < 8.0 ** 2 or self._at_mark(e, n, 4.0):
                    continue
                out.append(("ds_bd_hole", [e, n, self.ground_m(e, n)], round(hash01(gi, 61, SEED) * 360.0, 1), 1.0))
        # The two the Surveyor comes back to measure (specs/boundary.md, C6.7),
        # as bare as the rest: no mark gives them away.
        for k, p in enumerate(self.fx["suspicion"]["points"]):
            out.append(("ds_bd_hole", p["markM"], round(hash01(k, 62, SEED) * 360.0, 1), 1.0))
        return out

    def _scatter(self):
        """A few shrubs and rocks in the fields, conifers on the hills."""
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
                    model = ("ds_conifer_a", "ds_conifer_b", "ds_dead_tree_b", "ds_conifer_c")[
                        int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                elif out_m == 0.0 and roll < 0.06 and not self.in_cover(je, jn) and not self.near_wall(je, jn, 3.0) \
                        and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_rock", "ds_shrub", "ds_dead_tree_a")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += SCATTER_SPACING_M
            n += SCATTER_SPACING_M
        return out

    def _at_mark(self, e, n, r):
        """Within r of a mark or a candidate."""
        marks = [p["markM"] for p in self.fx["points"] + self.fx["suspicion"]["points"]] + [c["markM"] for c in self.fx["baseCandidates"]]
        return any((e - m[0]) ** 2 + (n - m[1]) ** 2 < r * r for m in marks)

    def _keep_clear(self, e, n, margin=3.0, legs=True):
        """True where a prop would block a mark, a pad, the lane, a patrol's walk or the sites' props."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        if legs:
            for a, b in self.legs:
                if _seg_param(e, n, a, b)[0] < margin:
                    return True
        (de, dn), _ = self.ditch_at()
        spots = [((de, dn), 5.0), (self.well_at(), 2.0), (self.fx["layout"]["postM"], 3.0)]
        spots += [((h[0], h[1]), 3.0) for h in self.houses()]
        for p, r in spots:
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
        """The boundary's statics and clue props, the region, cells and land
        records, and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS]
        recs += [esm3.acti(pid, model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [0, 0, 0, 100, 0, 0, 0, 0, 0, 0], (100, 106, 92)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up: the path and the lane,
        the hedgerow dark over the wall, the hamlet, the post and the old line's holes."""
        lay = self.fx["layout"]
        (e0, n0), (e1, n1) = lay["mapBoundsEN"]
        w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
        step = 1.0 / MAP_PX_PER_M
        grid = [[self.ground_m(e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
                for py in range(h + 1)]
        light = (-0.5, 0.5, 0.707)
        buildings = [((e, n), 2.0) for e, n, _ in self.houses()] + [(lay["postM"], 1.8), (self.well_at(), 0.9)]
        holes = [p[1] for p in self._holes()]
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
                base = (0.50 + 0.10 * t, 0.56 + 0.06 * t, 0.40 + 0.04 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_cover(e, n):
                    base = (0.26, 0.38, 0.24)
                if self.near_wall(e, n, 0.6):
                    base, k = (0.44, 0.42, 0.38), 0.7
                if any((e - p[0]) ** 2 + (n - p[1]) ** 2 <= r * r for p, r in buildings):
                    base, k = (0.40, 0.38, 0.36), 0.8
                if any((e - p[0]) ** 2 + (n - p[1]) ** 2 <= 0.8 for p in holes):
                    base, k = (0.30, 0.26, 0.22), 0.8
                if self.on_road(e, n, 1.3):
                    base, k = (0.68, 0.60, 0.44), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on each patrol leg, the path and the lane (rise over run), for the report."""
        worst, where = 0.0, "-"
        legs = [(p["id"], p["nodesM"] + [p["nodesM"][0]]) for p in self.fx["layout"]["patrols"]]
        legs += [("path in", self.fx["layout"]["pathM"]), ("lane", self.fx["layout"]["laneM"])]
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

    def sites_past_wall(self):
        """True when every site stands past the wall, in the open (out of the
        hedgerow's cover), as the spec has them."""
        for s in self.fx["truths"]["sites"]:
            e, n = s["positionM"][0], s["positionM"][1]
            w = self.wall_east_at(n)
            if self.in_cover(e, n) or (w is not None and e <= w):
                return False
        return True

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        places = self.placements()
        count = {}
        for p in places:
            count[p[0]] = count.get(p[0], 0) + 1
        return (f"boundary: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"{count.get('ds_bd_wall', 0)} wall bays, {count.get('ds_bd_hedge', 0)} hedge bushes, "
                f"{count.get('ds_or_shack', 0)} houses, {count.get('ds_bd_hole', 0)} holes on the old line, "
                f"sites {'past the wall' if self.sites_past_wall() else 'NOT PAST THE WALL'}")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(c["id"], c["markM"], 4.0) for c in fx["baseCandidates"]]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"] + fx["suspicion"]["points"]]
    out += [(c["id"], c["positionM"], 3.0) for c in fx["clues"]]
    out += [(s["id"], s["positionM"], 3.0) for s in fx["truths"]["sites"]]
    out += [(t["id"], t["centerM"], 3.0) for t in lay["trapSites"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"laneM.{k + 1}", node, 3.0) for k, node in enumerate(lay["laneM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

def wall_bay():
    """One WALL_BAY_M bay of the old dry-stone wall along local +Y: two faces of
    rough stones battered in towards a row of coping stones on edge, 1.0 m high."""
    m = mk.Mesh()
    half = WALL_BAY_M / 2.0
    m.merge_collision_box((-0.4, -half, -0.2), (0.4, half, 1.0))
    for course in range(4):
        z0 = -0.2 + 0.26 * course
        w = 0.42 - 0.05 * course
        y = -half
        k = 0
        while y < half - 0.05:
            length = min(0.35 + 0.35 * hash01(course * 31 + k, 101, SEED), half - y)
            for side in (-1.0, 1.0):
                jut = 0.03 * hash01(course * 31 + k, 102 + int(side), SEED)
                x0, x1 = (w - 0.16 + jut, w + jut) if side > 0 else (-w - jut, -w + 0.16 - jut)
                m.box("boulder", (x0, y + 0.01, z0), (x1, y + length - 0.01, z0 + 0.25), tile=0.4, collide=False)
            m.box("boulder", (-w + 0.16, y, z0), (w - 0.16, y + length, z0 + 0.25), tile=0.4, collide=False)
            y += length
            k += 1
    y = -half
    k = 0
    while y < half - 0.05:                                                                   # the coping
        t = min(0.18 + 0.1 * hash01(k, 104, SEED), half - y)
        m.box("boulder", (-0.2, y, 0.84), (0.2, y + t - 0.02, 1.0 + 0.06 * hash01(k, 105, SEED)),
              mk.Transform(roll=4.0 * (hash01(k, 106, SEED) - 0.5)), tile=0.3, collide=False)
        y += t
        k += 1
    return m


def hedge():
    """A bush of the hedgerow grown over the wall: a few woody stems under a
    dense, ragged crown 2.6 m high that hides part of the sky."""
    m = mk.Mesh()
    for k in range(3):
        a = 2 * mk.PI * k / 3
        m.cylinder("bark", 0.06, -0.2, 1.2, mk.Transform(at=(0.3 * mk.dsin(a), 0.3 * mk.dcos(a), 0.0)), segments=5,
                   collide=False)
    m.cylinder("brush", 1.1, 0.4, 1.4, segments=9, radius_top=1.35, tile=1.0, collide=False)
    m.cylinder("brush", 1.35, 1.4, 2.2, segments=9, radius_top=1.1, tile=1.0, collide=False)
    m.cylinder("brush", 1.1, 2.2, 2.6, segments=9, radius_top=0.4, tile=1.0, collide=False)
    return m


def ditch():
    """S81: an 8 m stretch of the ditch along local +Y, its two banks of turned
    earth, and the old line's boundary stones tipped in: a dozen, each cut with
    a number and the register's mark, the earth still on their feet."""
    m = mk.Mesh()
    half = 4.0
    for x in (-1.0, 1.0):                                                                    # the banks
        m.box("boulder", (x - 0.45, -half, -0.3), (x + 0.45, half, 0.25),
              mk.Transform(roll=10.0 * x), tile=1.0, collide=False)
    m.box("paint", (-0.6, -half, -0.02), (0.6, half, 0.0), tile=1.0, collide=False)          # the wet floor
    m.merge_collision_box((-1.5, -half, -0.3), (1.5, half, 0.3))
    for k in range(12):
        y = -3.4 + 0.6 * k + 0.2 * (hash01(k, 111, SEED) - 0.5)
        x = 0.4 * (hash01(k, 112, SEED) - 0.5)
        tf = mk.Transform(at=(x, y, 0.15), yaw=50.0 * (hash01(k, 113, SEED) - 0.5),
                          tilt=60.0 + 25.0 * hash01(k, 114, SEED), roll=20.0 * (hash01(k, 115, SEED) - 0.5))
        m.box("concrete", (-0.14, -0.1, -0.45), (0.14, 0.1, 0.45), tf, tile=0.4, collide=False)
        m.box("paint", (-0.08, 0.101, 0.1), (0.08, 0.105, 0.3), tf, collide=False)            # the number
        m.box("boulder", (-0.16, -0.12, -0.5), (0.16, 0.12, -0.3), tf, tile=0.3, collide=False)  # earth on its foot
    return m


def well():
    """S82: the hamlet's well, a ring of stone capped with fresh concrete, a
    white dove stencilled on the cap; its winch frame stands over it, the rope cut."""
    m = mk.Mesh()
    m.cylinder("boulder", 0.85, -0.2, 0.7, segments=14, tile=0.8)
    m.cylinder("concrete", 0.92, 0.7, 0.82, segments=14, tile=0.6)                          # the cap
    # The dove, wings up, facing local +X: pale strokes on the cap.
    for lo, hi, yaw in (((-0.28, -0.05), (0.22, 0.05), 0.0),                                  # body
                        ((0.18, -0.04), (0.32, 0.04), 20.0),                                  # head
                        ((-0.05, 0.02), (0.12, 0.36), -25.0),                                 # wings
                        ((-0.05, -0.36), (0.12, -0.02), 25.0),
                        ((-0.46, -0.08), (-0.26, 0.08), 0.0)):                                # tail
        m.box("paper", (lo[0], lo[1], 0.821), (hi[0], hi[1], 0.826), mk.Transform(yaw=yaw), collide=False)
    for x in (-0.95, 0.95):                                                                   # the winch frame
        m.box("deadwood", (x - 0.06, -0.06, 0.0), (x + 0.06, 0.06, 1.9), tile=0.5, collide=False)
    m.cylinder("deadwood", 0.07, -1.0, 1.0, mk.Transform(at=(0.0, 0.0, 1.75), tilt=90.0, yaw=90.0), segments=6,
               collide=False)
    m.box("ribbon", (-0.01, -0.01, 1.1), (0.01, 0.01, 1.72), collide=False)                   # the cut rope
    return m


def post():
    """The old patrol post by the south gap: block walls, the roof fallen in
    across the floor, its doorway in local +Y, and through it the board on the
    back wall: two columns of strokes and the typed order pinned beneath."""
    m = mk.Mesh()
    w, d, h, th = 1.8, 1.6, 2.3, 0.2
    m.box("concrete", (-w, -d, -0.2), (w, d, 0.05), tile=1.2)                                 # floor
    m.box("concrete", (-w, -d, 0.05), (w, -d + th, h), tile=1.2)                              # back wall
    m.box("concrete", (-w, -d, 0.05), (-w + th, d, h), tile=1.2)                              # side walls
    m.box("concrete", (w - th, -d, 0.05), (w, d, h - 0.5), tile=1.2)                          # broken down
    m.box("concrete", (-w, d - th, 0.05), (-0.6, d, h), tile=1.0)                             # front, with the doorway
    m.box("concrete", (0.6, d - th, 0.05), (w, d, h - 0.3), tile=1.0)
    roof = mk.Transform(at=(0.0, -0.2, 0.05), tilt=28.0)                                       # the roof, fallen in
    m.box("rust", (-w - 0.1, -d, 0.0), (w + 0.1, d + 0.2, 0.06), roof, tile=1.5, collide=False)
    m.box("wood", (-1.2, -0.06, 0.0), (1.2, 0.06, 0.14), mk.Transform(at=(0.3, 0.8, 0.05), yaw=20.0),
          tile=0.8, collide=False)                                                            # a beam
    board = mk.Transform(at=(0.0, -d + th, 0.0))
    m.box("wood", (-0.7, 0.0, 1.0), (0.7, 0.04, 1.9), board, tile=0.6, collide=False)
    for col, x0 in enumerate((-0.6, 0.05)):                                                    # the tally
        for row in range(7):
            for k in range(5 if row < 6 else 2 + col):
                x = x0 + 0.07 * k
                m.box("paint", (x, 0.041, 1.75 - 0.08 * row), (x + 0.012, 0.045, 1.81 - 0.08 * row), board,
                      collide=False)
    m.box("paper", (-0.3, 0.041, 1.02), (0.3, 0.046, 1.3), board, collide=False)                # the order
    return m


def hole():
    """A hole on the old line where one of its stones was dug out: a dark pit
    in a ring of thrown-up earth."""
    m = mk.Mesh()
    m.cylinder("boulder", 0.55, -0.1, 0.1, segments=10, radius_top=0.42, tile=0.5, collide=False)
    m.cylinder("paint", 0.3, 0.0, 0.11, segments=10, tile=0.4, collide=False)
    return m


def boundary_stone():
    """B82's old boundary stone: a dressed block 1.0 m tall, its number cut on
    its face (local +Y) and the old register's brass mark on its head."""
    m = mk.Mesh()
    m.box("concrete", (-0.18, -0.13, -0.3), (0.18, 0.13, 1.0), tile=0.5)
    m.box("paint", (-0.1, 0.131, 0.55), (0.1, 0.135, 0.8), collide=False)
    m.cylinder("brass", 0.05, 1.0, 1.02, segments=8, collide=False)
    return m


def shrine():
    """K81: the crossroads shrine on its post, a little roofed niche facing
    local +Y, a jar of honey sealed with wax on its shelf, dry flowers by it."""
    m = mk.Mesh()
    m.box("wood", (-0.07, -0.07, 0.0), (0.07, 0.07, 1.2), tile=0.5)
    m.box("wood", (-0.35, -0.25, 1.2), (0.35, 0.25, 1.24), tile=0.4)                          # shelf
    m.box("wood", (-0.35, -0.25, 1.24), (0.35, -0.21, 1.75), tile=0.4)                        # back
    for x in (-0.35, 0.31):
        m.box("wood", (x, -0.25, 1.24), (x + 0.04, 0.25, 1.75), tile=0.4)
    for s in (-1.0, 1.0):
        m.box("wood", (-0.02, -0.3, 0.0), (0.42, 0.3, 0.03),
              mk.Transform(at=(0.0, 0.0, 1.95), yaw=90.0 * (1 - s), roll=-35.0), tile=0.4, collide=False)
    m.cylinder("brass", 0.07, 1.24, 1.42, mk.Transform(at=(0.0, 0.02, 0.0)), segments=10, collide=False)  # the jar
    m.cylinder("paint", 0.072, 1.42, 1.45, mk.Transform(at=(0.0, 0.02, 0.0)), segments=10, collide=False)  # its wax
    for k in range(3):
        m.box("paper", (0.15 + 0.03 * k, 0.0, 1.24), (0.17 + 0.03 * k, 0.02, 1.5 - 0.05 * k), collide=False)
    return m


MESHES = {"ds_bd_wall": wall_bay, "ds_bd_hedge": hedge, "ds_bd_ditch": ditch, "ds_bd_well": well,
          "ds_bd_post": post, "ds_bd_hole": hole, "ds_bd_stone": boundary_stone, "ds_bd_shrine": shrine}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_boundary.py")
            for mid, build in MESHES.items()}
