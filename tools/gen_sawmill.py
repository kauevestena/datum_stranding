"""The old sawmill of the open job (specs/sawmill.md): its land cells, props and
map backdrop, written into content/datum.omwaddon by tools/gen_valley.py.

The sawmill lies east of the divide, in its own block of exterior cells, with
its ENU origin (B111's mark, by the yard's gate) at E.SAWMILL_ORIGIN of
content/scripts/datum/enu.lua. That origin is off the middle of its cell, so
the whole yard lies in two cells by two: the creature's script runs only in
the cells round the player, and this one has to hear and come from anywhere.
The ground rises RISE_M from the gate to the yard's north side; the mission's
marks, clues and hiding places stand on the rise as it is:

1. the rise, met exactly at every anchor's height (inverse-distance weights
   on the anchors' difference from it, fading beyond RESIDUAL_REACH_M);
2. a little rough ground, away from the walked ground;
3. a flat pad at each anchor, and along the way in, the branch from the gate
   and the haul road round the yard, blended in over PAD_FADE_M;
4. the hill of rotted sawdust beside the mill (layout.lairM), horseshoe-shaped
   round the hollow in its west side where the creature sleeps (asleepM). Its
   slopes are too steep to walk.

Outside the yard the plantation is felled: rows of stumps low enough to step
over, and nothing that stops a look but the last standing rows by V03. Past
the map bounds the land rises into low hills with the few trees left.

Like gen_boundary.py: standard-library arithmetic and square roots only, so the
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
from gen_boundary import _in_poly
from gen_quarry import _bearing, _clue, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "sawmill-11.json")
MAP_REL = os.path.join("textures", "datum", "map_sawmill.png")

SEED = 11117  # change only on purpose: it reshapes the sawmill's ground
REGION = "old_sawmill"
CELLS_X = range(110, 116)  # west to east
CELLS_Y = range(-2, 4)     # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the rise fades out beyond this
# The rise (specs/sawmill.md#layout): level by the gate, rising RISE_M between RISE_N.
RISE_M, RISE_N = 3.0, (8.0, 112.0)
PAD_FADE_M = 12.0
ROUGH_M = 0.25             # small relief between the stumps, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILLS_M = 9.0              # height the hills reach past the map bounds
HILLS_FADE_M = 70.0
HAUL_HALF_M = 4.0          # half the haul road's width
WALK_HALF_M = 2.5          # and of the way in and the branch from the gate
# The hill of sawdust: its two arms round the hollow, (east, north, height,
# radius) from its middle, and the hollow's half width and how fast its walls rise.
ARMS = ((-6.0, 7.5, 0.72, 0.55), (-6.0, -7.5, 0.72, 0.55))
HOLLOW_M, HOLLOW_WALL_M = 2.4, 2.6
STUMP_ROW_M, STUMP_GAP_M = 5.0, 12.0   # between the plantation's rows, and a row's three stumps
STANDING_M = 5.0           # between the last standing trees
FENCE_SPACING_M = 8.0      # what is left of the fence's posts, V01 to V04
SCATTER_SPACING_M = 13.0
MAP_PX_PER_M = 1.5
CONTOUR_M = 0.5

# The clue props (specs/sawmill.md#clues): activators standing on the clues'
# positions, which is how the mission finds them (scripts/datum/mission.lua).
CLUE_PROPS = {
    "ds_sawmill_galleries": ("K111", "Galleries", "ds_sw_galleries"),
    "ds_sawmill_board": ("K112", "The mill's board", "ds_sw_board"),
}
STATICS = ("ds_sw_mill", "ds_sw_stumps", "ds_sw_trunk", "ds_sw_post", "ds_sw_gate")
# The uncle's things: scripts/datum/lastjob.lua stands them on V01 until they are taken along.
PLACED_LATER = ("ds_sw_tripod", "ds_sw_pouch")


class Sawmill:
    """The generated sawmill for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        # The pads kept level; the rest (patrol, spawn and retreat nodes, the
        # tracks' vertices) follow the rise.
        self.level = {"spawn", "checkpointSpawn", fx["base"]["id"], "asleep"} | \
            {p["id"] for p in fx["points"]} | {c["id"] for c in fx["clues"]}
        self._residual_base = {(pe, pn): self._rise(pe, pn) for _, pe, pn, _, _ in self.pads}
        self.lines = self._lines()
        self.legs = self._legs()
        self.hollow = self._hollow()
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
        """The way in, the branch from the gate and the haul road, a closed
        loop: (a, b, half width), whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for pts, half in ((lay["pathM"], WALK_HALF_M), (lay["gateM"], WALK_HALF_M),
                          (lay["haulM"] + [lay["haulM"][0]], HAUL_HALF_M)):
            out += [(a, b, half) for a, b in zip(pts, pts[1:])]
        return out

    def _legs(self):
        """The patrols' legs, closed loops."""
        out = []
        for p in self.fx["layout"]["patrols"]:
            nodes = p["nodesM"] + [p["nodesM"][0]]
            out += list(zip(nodes, nodes[1:]))
        return out

    def _hollow(self):
        """The hollow's floor: from where the creature sleeps to the nearest node of its round."""
        p = self.fx["layout"]["patrols"][0]
        a = p["asleepM"]
        return a, min(p["nodesM"], key=lambda n: (n[0] - a[0]) ** 2 + (n[1] - a[1]) ** 2)

    def _walked(self, e, n):
        """Metres from the nearest pad, a track or a patrol leg (0 on one)."""
        best = 1e9
        for _, pe, pn, _, r in self.pads:
            best = min(best, math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r)
        for a, b, half in self.lines:
            best = min(best, _seg_param(e, n, a, b)[0] - half)
        for a, b in self.legs:
            best = min(best, _seg_param(e, n, a, b)[0] - 2.5)
        return max(0.0, best)

    def _outside_bounds(self, e, n):
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        dx = max(e0 - e, 0.0, e - e1)
        dy = max(n0 - n, 0.0, n - n1)
        return math.sqrt(dx * dx + dy * dy)

    def _rise(self, e, n):
        """The rise alone: level by the gate, rising north to the yard's far side."""
        return RISE_M * smoothstep(RISE_N[0], RISE_N[1], n)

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
        return self._rise(e, n) + num / den

    def _pad_blend(self, e, n, ground):
        """Pads and the tracks take their own height exactly; around them the
        ground blends in over PAD_FADE_M."""
        wsum, hsum = 0.0, 0.0
        c = self.fx["clearing"]
        spots = [(c["centerM"][0], c["centerM"][1], c["centerM"][2], c["penumbraRadiusM"], True)]
        spots += [(pe, pn, pz, r, name in self.level) for name, pe, pn, pz, r in self.pads]
        for pe, pn, pz, r, level in spots:
            d = math.sqrt((e - pe) ** 2 + (n - pn) ** 2) - r
            if not level:
                # A walking pad on the slope tilts with the rise, so the
                # creature's legs climb no step at its edge.
                pz += self._rise(e, n) - self._rise(pe, pn)
            if d <= 0.0:
                return pz
            if d < PAD_FADE_M:
                w = (1.0 - smoothstep(0.0, PAD_FADE_M, d)) ** 2 / (d * d)
                wsum += w
                hsum += w * pz
        for a, b, half in self.lines:
            d, t = _seg_param(e, n, a, b)
            d -= half
            z = a[2] + (b[2] - a[2]) * t
            if d <= 0.0:
                return z
            if d < PAD_FADE_M:
                w = (1.0 - smoothstep(0.0, PAD_FADE_M, d)) ** 2 / (d * d)
                wsum += w
                hsum += w * z
        if wsum == 0.0:
            return ground
        wg = 1.0 / (PAD_FADE_M * PAD_FADE_M)
        return (hsum + wg * ground) / (wsum + wg)

    def sawdust(self, e, n):
        """The hill of sawdust over the ground: nothing on a pad, a track or in the hollow."""
        lair = self.fx["layout"]["lairM"]
        c, radius, height = lair["centerM"], lair["radiusM"], lair["heightM"]
        z = 0.0
        for de, dn, high, wide in ((0.0, 0.0, 1.0, 1.0),) + ARMS:
            d = math.sqrt((e - c[0] - de) ** 2 + (n - c[1] - dn) ** 2) / (radius * wide)
            z = max(z, height * high * (1.0 - smoothstep(0.22, 1.0, d)))
        if z == 0.0:
            return 0.0
        z *= 1.0 + 0.12 * fbm(e / 4.0, n / 4.0, SEED + 5, 3)
        z *= smoothstep(HOLLOW_M, HOLLOW_M + HOLLOW_WALL_M, _seg_param(e, n, *self.hollow)[0])
        for name, pe, pn, _, r in self.pads:
            if name != "asleep":
                z *= smoothstep(r - 1.0, r + 1.5, math.sqrt((e - pe) ** 2 + (n - pn) ** 2))
        for a, b, half in self.lines:
            z *= smoothstep(half, half + 2.0, _seg_param(e, n, a, b)[0])
        return z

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
                # 3. The pads, and 4. the sawdust.
                out[j * GRID + i] = self._pad_blend(e, n, g) + self.sawdust(e, n)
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

    def on_road(self, e, n, margin):
        """Within margin of the edge of a track or the haul road."""
        return any(_seg_param(e, n, a, b)[0] <= half + margin for a, b, half in self.lines)

    def in_mill(self, e, n, margin):
        m = self.fx["layout"]["millM"]
        return abs(e - m["centerM"][0]) <= m["sizeM"][0] / 2 + margin and \
            abs(n - m["centerM"][1]) <= m["sizeM"][1] / 2 + margin

    def in_yard(self, e, n):
        """Inside the ring of the haul road, its own width included."""
        es, ns = [p[0] for p in self.fx["layout"]["haulM"]], [p[1] for p in self.fx["layout"]["haulM"]]
        return min(es) - HAUL_HALF_M <= e <= max(es) + HAUL_HALF_M and min(ns) - HAUL_HALF_M <= n <= max(ns) + HAUL_HALF_M

    def out_of_yard(self, e, n):
        """Metres outside that ring, 0 within it."""
        es, ns = [p[0] for p in self.fx["layout"]["haulM"]], [p[1] for p in self.fx["layout"]["haulM"]]
        x = max(min(es) - HAUL_HALF_M - e, 0.0, e - max(es) - HAUL_HALF_M)
        y = max(min(ns) - HAUL_HALF_M - n, 0.0, n - max(ns) - HAUL_HALF_M)
        return math.sqrt(x * x + y * y)

    def from_mill(self, e, n):
        """Metres from the mill's floor or the lair's foot, whichever is nearer."""
        m, lair = self.fx["layout"]["millM"], self.fx["layout"]["lairM"]
        x = max(abs(e - m["centerM"][0]) - m["sizeM"][0] / 2, 0.0)
        y = max(abs(n - m["centerM"][1]) - m["sizeM"][1] / 2, 0.0)
        d = math.sqrt((e - lair["centerM"][0]) ** 2 + (n - lair["centerM"][1]) ** 2) - lair["radiusM"]
        return max(0.0, min(math.sqrt(x * x + y * y), d))

    def standing(self, e, n, margin=0.0):
        """In the last standing rows."""
        poly = self.fx["layout"]["standingEN"]
        es, ns = [p[0] for p in poly], [p[1] for p in poly]
        return min(es) - margin <= e <= max(es) + margin and min(ns) - margin <= n <= max(ns) + margin

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.sawdust(e, n) > 0.1 or self.in_mill(e, n, 3.0):
            return textures["sawdust"]
        if self.on_road(e, n, 0.3):
            return textures["road"]
        if self.standing(e, n, 3.0):
            return textures["litter"]
        if self.in_yard(e, n):
            # What the saws threw and the wind carried: pale, and thinner away from the mill.
            strewn = 0.75 - 0.012 * self.from_mill(e, n)
            return textures["sawdust"] if hash01(i // 4, j // 4, SEED + 7) < strewn else textures["mud"]
        return textures["litter"] if hash01(i, j, SEED + 8) < 0.35 else textures["weeds"]

    def colour_at(self, i, j):
        """An overcast late afternoon: the refuge warm, the felled ground brown
        and bare, the yard and its haul road pale with dust, so that what is
        black stands out on them, and the road's two ruts darker."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        sun = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        shade = 1.0
        if self.standing(e, n, 2.0):
            shade = 0.80
        pale = 0.18 * (1.0 - smoothstep(0.0, 6.0, self.out_of_yard(e, n)))
        for a, b, half in self.lines:
            if half == HAUL_HALF_M and _seg_param(e, n, a, b)[0] < HAUL_HALF_M:
                pale = 0.24
            if half == HAUL_HALF_M and abs(_seg_param(e, n, a, b)[0] - 1.6) < 0.9:
                shade = 0.80
        dust = min(1.0, self.sawdust(e, n) / 2.0)
        v = min(1.0, 0.80 + 0.20 * sun + 0.10 * dust + pale) * shade
        warm = 0.12 * sun + 0.02
        return (min(255, int(255 * v * 0.92 * (1.0 + warm))), min(255, int(255 * v * 0.90 * (1.0 + warm * 0.5))),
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

    def _on_ground(self, e, n):
        return [e, n, self.ground_m(e, n)]

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx, lay = self.fx, self.fx["layout"]
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", fx["base"]["markM"], 0.0, 1.0)]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        for pid, (cid, _, _) in sorted(CLUE_PROPS.items()):
            out.append((pid, _clue(fx, cid), 180.0, 1.0))   # both are read from the south
        r = fx["clearing"]["radiusM"]
        for k in range(24):
            a = 2 * mk.PI * k / 24
            out.append(("ds_stake", [centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a), centre[2]],
                        (360.0 * k / 24 + 90.0) % 360.0, 1.0))
        m = lay["millM"]["centerM"]
        out.append(("ds_sw_mill", self._on_ground(m[0], m[1]), 0.0, 1.0))
        for t in lay["trunks"]:
            out.append(("ds_sw_trunk", self._on_ground(t["positionM"][0], t["positionM"][1]), float(t["yawDeg"]), 1.0))
        # The gate: where the branch to the haul road leaves the light.
        a, b = lay["gateM"][0], lay["gateM"][1]
        t = 0.72
        out.append(("ds_sw_gate", self._on_ground(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), _bearing(a, b), 1.0))
        out += self._fence() + self._standing_rows() + self._stumps() + self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _fence(self):
        """What is left of the fence's posts along V01, V02, V03 and V04."""
        out = []
        marks = {p["id"]: p["markM"] for p in self.fx["points"]}
        line = [marks[i] for i in self.fx["boundaryLine"]["pointIds"]]
        gi = 0
        for a, b in zip(line, line[1:]):
            length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
            count = int(length // FENCE_SPACING_M)
            for k in range(1, count):
                gi += 1
                e, n = a[0] + (b[0] - a[0]) * k / count, a[1] + (b[1] - a[1]) * k / count
                if hash01(gi, 21, SEED) < 0.35 or self._keep_clear(e, n, 1.0):
                    continue
                out.append(("ds_sw_post", self._on_ground(e, n), round(hash01(gi, 22, SEED) * 360.0, 1), 1.0))
        return out

    def _standing_rows(self):
        """The last trees nobody came to fell, still in their rows."""
        out = []
        poly = self.fx["layout"]["standingEN"]
        es, ns = [p[0] for p in poly], [p[1] for p in poly]
        gi = 0
        e = min(es)
        while e <= max(es):
            n = min(ns)
            while n <= max(ns):
                gi += 1
                je, jn = e + (hash01(gi, 31, SEED) - 0.5) * 0.7, n + (hash01(gi, 32, SEED) - 0.5) * 0.7
                if not self._keep_clear(je, jn, 1.5):
                    model = ("ds_conifer_a", "ds_conifer_b", "ds_conifer_a", "ds_conifer_c")[int(hash01(gi, 33, SEED) * 4) % 4]
                    out.append((model, self._on_ground(je, jn), round(hash01(gi, 34, SEED) * 360.0, 1),
                                round(0.85 + 0.2 * hash01(gi, 35, SEED), 3)))
                n += STANDING_M
            e += STANDING_M
        return out

    def _stumps(self):
        """The felled plantation: rows of three stumps, all the way out to the hills, and none in the yard."""
        out = []
        (e0, n0), (e1, n1) = self.fx["layout"]["mapBoundsEN"]
        reach = 45.0
        gi = 0
        e = e0 - reach
        while e <= e1 + reach:
            n = n0 - reach + STUMP_GAP_M / 2
            while n <= n1 + reach:
                gi += 1
                mid = [(e, n + d) for d in (-4.0, 0.0, 4.0)]
                if hash01(gi, 41, SEED) < 0.88 and not any(
                        self.in_yard(*p) or self.standing(p[0], p[1], 1.5) or self._keep_clear(p[0], p[1], 0.8) for p in mid):
                    out.append(("ds_sw_stumps", self._on_ground(e, n), 180.0 if hash01(gi, 42, SEED) < 0.5 else 0.0, 1.0))
                n += STUMP_GAP_M
            e += STUMP_ROW_M
        return out

    def _scatter(self):
        """Shrubs and lopped logs between the stumps, and the few trees left on the hills."""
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
                roll, pick = hash01(gi, 13, SEED), hash01(gi, 14, SEED)
                yaw = round(hash01(gi, 15, SEED) * 360.0, 1)
                scale = round(0.85 + 0.35 * hash01(gi, 16, SEED), 3)
                out_m = self._outside_bounds(je, jn)
                if out_m > 48.0 and roll < 0.22:
                    model = ("ds_dead_tree_a", "ds_conifer_b", "ds_dead_tree_b", "ds_conifer_c")[int(pick * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.3], yaw, scale))
                elif out_m == 0.0 and roll < 0.30 and not self.standing(je, jn, 2.0) and not self._keep_clear(je, jn, 3.0):
                    # Nothing here is taller than the waist but the shrubs' tips.
                    model = "ds_log" if pick < 0.3 else "ds_shrub"
                    if model == "ds_shrub" or not self.in_yard(je, jn):
                        out.append((model, [je, jn, self.ground_m(je, jn) - 0.15], yaw, round(scale * 0.8, 3)))
                e += SCATTER_SPACING_M
            n += SCATTER_SPACING_M
        return out

    def _keep_clear(self, e, n, margin):
        """True where a prop would block a mark, a pad, a track, the creature's
        walk, the mill, the sawdust, a hiding place or a trunk to crouch behind."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, margin):
            return True
        if any(_seg_param(e, n, a, b)[0] < margin + 2.0 for a, b in self.legs):
            return True
        lay = self.fx["layout"]
        spots = [(h["positionM"], 4.5) for h in lay["hides"]] + [(t["positionM"], 4.0) for t in lay["trunks"]]
        if any((e - p[0]) ** 2 + (n - p[1]) ** 2 < (r + margin) ** 2 for p, r in spots):
            return True
        if self.in_mill(e, n, margin + 1.0) or self.sawdust(e, n) > 0.1:
            return True
        c = self.fx["clearing"]
        return (e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2 < (c["penumbraRadiusM"] + 2.0) ** 2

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
        """The sawmill's statics and clue props, the region, cells and land
        records, and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS + PLACED_LATER]
        recs += [esm3.acti(pid, model_path(mesh), name) for pid, (_, name, mesh) in sorted(CLUE_PROPS.items())]
        recs.append(esm3.regn(REGION, [0, 0, 0, 100, 0, 0, 0, 0, 0, 0], (104, 92, 74)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up: the way in, the haul
        road round the yard, the mill, the sawdust and the last standing rows."""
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
                t = smoothstep(-1.0, 5.0, z)
                base = (0.54 + 0.08 * t, 0.52 + 0.05 * t, 0.40 + 0.03 * t)
                k = 0.5 + 0.65 * shade
                # A contour every CONTOUR_M.
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.88
                if self.sawdust(e, n) > 0.2:
                    base = (0.70, 0.52, 0.30)
                if self.standing(e, n, 1.0):
                    base = (0.26, 0.38, 0.24)
                if self.on_road(e, n, 0.0):
                    base, k = (0.68, 0.60, 0.44), 0.6 + 0.4 * shade
                if self.in_mill(e, n, 0.0):
                    base, k = (0.40, 0.38, 0.36), 0.8
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def _along(self, a, b):
        """The ground every metre from a to b."""
        length = math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2)
        steps = max(2, int(length))
        return length / steps, [self.ground_m(a[0] + (b[0] - a[0]) * k / steps, a[1] + (b[1] - a[1]) * k / steps)
                                for k in range(steps + 1)]

    def steepest_walk(self):
        """The steepest ground on the creature's round and the tracks (rise over run), for the report."""
        worst, where = 0.0, "-"
        for name, legs in (("the round", self.legs), ("the tracks", [(a, b) for a, b, _ in self.lines])):
            for a, b in legs:
                step, zs = self._along(a, b)
                s = max(abs(q - p) / step for p, q in zip(zs, zs[1:]))
                if s > worst:
                    worst, where = s, name
        return worst, where

    def hollow_open(self):
        """True when the creature can walk out of its hollow, and the sawdust stands round it on the other sides."""
        a, b = self.hollow
        _, zs = self._along(a, b)
        if max(zs) - min(zs) > 0.6:
            return False
        dx, dy = a[0] - b[0], a[1] - b[1]
        d = math.sqrt(dx * dx + dy * dy)
        dx, dy = dx / d, dy / d
        return all(self.ground_m(a[0] + 5.5 * x, a[1] + 5.5 * y) - a[2] > 2.0 for x, y in ((dx, dy), (-dy, dx), (dy, -dx)))

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        count = {}
        for p in self.placements():
            count[p[0]] = count.get(p[0], 0) + 1
        return (f"sawmill: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"{3 * count.get('ds_sw_stumps', 0)} stumps, {count.get('ds_sw_post', 0)} fence posts, "
                f"{sum(v for k, v in count.items() if k.startswith('ds_conifer'))} conifers, {sum(count.values())} props, "
                f"the hollow {'open' if self.hollow_open() else 'NOT OPEN'}")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0), (fx["base"]["id"], fx["base"]["markM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(c["id"], c["positionM"], 2.5) for c in fx["clues"]]
    for p in lay["patrols"]:
        out += [(f"{p['id']}.{k + 1}", node, 3.0) for k, node in enumerate(p["nodesM"])]
        out.append(("asleep", p["asleepM"], 2.0))
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    for name in ("pathM", "gateM", "haulM"):
        out += [(f"{name}.{k + 1}", node, 3.0) for k, node in enumerate(lay[name])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

SEE = dict(collide=False)


def _log(m, mat, a, b, r, seed, sides=8, cut="wood"):
    """A lying or leaning log from a to b, its cut ends paler than its bark."""
    gen_kit.strut(m, mat, a, b, r, sides=sides)
    d = mk.normalize(mk.sub(b, a))
    for at, s in ((a, -1.0), (b, 1.0)):
        tip = tuple(at[i] + s * d[i] * 0.01 for i in range(3))
        gen_kit.strut(m, cut, at, tip, r * 0.96, sides=sides)
        ref = (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = mk.normalize(mk.cross(d, ref))
        v = mk.cross(d, u)
        ring = [tuple(tip[i] + r * 0.96 * (mk.dcos(2 * mk.PI * k / sides) * u[i] + mk.dsin(2 * mk.PI * k / sides) * v[i])
                      for i in range(3)) for k in range(sides)]
        for k in range(sides):
            p, q = ring[k], ring[(k + 1) % sides]
            m.tri(cut, tip, *((p, q) if s > 0 else (q, p)), None, False)


def mill():
    """The mill: a long roof on posts, half its sheets gone; plank walls between
    some of the posts, stacks of sawn boards and the saw's table with a log
    still on it. It stops a look from most sides, and a walk from none."""
    m = mk.Mesh()
    eaves, ridge, half_l, half_w, bay = 4.3, 5.4, 15.0, 6.0, 5.0
    xs = [-half_l + bay * k for k in range(7)]
    for i, x in enumerate(xs):                                                             # the posts and trusses
        for y in (-half_w, 0.0, half_w):
            top = eaves if y else ridge - 0.15
            if y == 0.0 and i in (2, 3, 4):
                continue                                                                   # the saw stands there
            m.box("wood", (x - 0.13, y - 0.13, -0.8), (x + 0.13, y + 0.13, top), tile=0.8, **SEE)
            m.merge_collision_box((x - 0.13, y - 0.13, -0.8), (x + 0.13, y + 0.13, top))
        m.box("wood", (x - 0.09, -half_w - 0.3, eaves - 0.12), (x + 0.09, half_w + 0.3, eaves + 0.08), tile=0.9, **SEE)
        for s in (-1.0, 1.0):
            gen_kit.strut(m, "wood", (x, s * (half_w + 0.3), eaves + 0.05), (x, 0.0, ridge), 0.09, sides=4)
            gen_kit.strut(m, "wood", (x, s * 2.6, eaves), (x, s * 2.6, eaves + 0.72), 0.06, sides=4)
    for y, z in ((-half_w, eaves + 0.12), (0.0, ridge), (half_w, eaves + 0.12), (-3.0, 4.93), (3.0, 4.93)):   # the purlins
        m.box("wood", (-half_l - 0.4, y - 0.06, z - 0.07), (half_l + 0.4, y + 0.06, z + 0.05), tile=0.9, **SEE)
    # The roof's sheets, a metre and a bit wide, half of them gone.
    sheets = 26
    for side in (-1.0, 1.0):
        for k in range(sheets):
            for part in (0, 1):
                if hash01(k * 2 + part, 121 + int(side), SEED) < 0.5:
                    continue
                x0 = -half_l - 0.4 + k * (2 * half_l + 0.8) / sheets
                x1 = x0 + (2 * half_l + 0.8) / sheets + 0.05
                y0, y1 = (half_w + 0.5) * (1.0 - 0.5 * part), (half_w + 0.5) * (0.5 - 0.5 * part)
                z0, z1 = (ridge + 0.1 - (ridge - eaves) * y / (half_w + 0.3) for y in (y0, y1))
                sag = 0.18 * hash01(k * 2 + part, 123 + int(side), SEED) if hash01(k, 125 + part, SEED) < 0.25 else 0.0
                p = [(x0, side * y0, z0 - sag), (x1, side * y0, z0), (x1, side * y1, z1), (x0, side * y1, z1)]
                if side > 0:
                    p = [p[1], p[0], p[3], p[2]]
                m.quad("rust", *p, tile=1.0, collide=False)
                m.quad("rust", *[(q[0], q[1], q[2] - 0.015) for q in (p[3], p[2], p[1], p[0])], tile=1.0, collide=False)

    def planks(x0, x1, y0, y1, seed):
        """A wall of upright boards along x (y0 = y1) or along y (x0 = x1), some short, none missing low down."""
        along_x = y0 == y1
        at, end, k = (x0, x1, 0) if along_x else (y0, y1, 0)
        while at < end - 0.02:
            w = min(0.22 + 0.08 * hash01(k, seed, SEED), end - at)
            top = 2.7 + 0.35 * hash01(k, seed + 1, SEED) - (0.5 if hash01(k, seed + 2, SEED) < 0.15 else 0.0)
            off = 0.02 * hash01(k, seed + 3, SEED)
            lo, hi = ((at + 0.004, y0 - 0.02 + off, -0.6), (at + w - 0.004, y0 + 0.02 + off, top)) if along_x else \
                ((x0 - 0.02 + off, at + 0.004, -0.6), (x0 + 0.02 + off, at + w - 0.004, top))
            m.box("wood", lo, hi, tile=0.9, **SEE)
            at, k = at + w, k + 1
        pad = (0.0, 0.05) if along_x else (0.05, 0.0)
        for z in (0.7, 2.2):                                                               # the rails
            m.box("wood", (x0 - pad[0], y0 - pad[1], z), (x1 + pad[0], y1 + pad[1], z + 0.12), tile=0.9, **SEE)
        m.merge_collision_box((x0 - pad[0], y0 - pad[1], -0.6), (x1 + pad[0], y1 + pad[1], 2.9))

    # South and north walls, their gaps never face to face; then the two ends.
    for k, (a, b) in enumerate(((-15.0, -10.0), (-5.0, 5.0), (10.0, 15.0))):
        planks(a, b, -half_w, -half_w, 131 + 5 * k)
    for k, (a, b) in enumerate(((-10.0, -5.0), (0.0, 10.0))):
        planks(a, b, half_w, half_w, 151 + 5 * k)
    planks(-half_l, -half_l, -half_w, -1.0, 171)
    planks(half_l, half_l, 1.0, half_w, 176)
    # The stacks of sawn boards, grey with years.
    for s, (cx, cy, length, layers) in enumerate(((-10.2, 0.0, 5.0, 9), (10.2, 0.6, 5.0, 8), (6.6, -3.4, 3.6, 7))):
        for lay in range(layers):
            z = 0.12 + lay * 0.24
            shift = 0.08 * (hash01(lay, 181 + s, SEED) - 0.5)
            for b in range(4):
                y0 = cy - 0.66 + 0.34 * b + shift
                cut = 0.3 * hash01(lay * 5 + b, 185 + s, SEED)
                m.box("wood", (cx - length / 2 + cut, y0, z), (cx + length / 2 - 0.1 * cut, y0 + 0.31, z + 0.18), tile=1.1, **SEE)
            for x in (-0.35, 0.0, 0.35):                                                   # the sticks that let them dry
                m.box("deadwood", (cx + x * length - 0.03, cy - 0.7, z - 0.06), (cx + x * length + 0.03, cy + 0.7, z), tile=0.4, **SEE)
        m.merge_collision_box((cx - length / 2, cy - 0.72, -0.3), (cx + length / 2, cy + 0.74, 0.12 + layers * 0.24))
    # The saw's table, its blade and the log it stopped in.
    m.box("wood", (-3.6, -0.62, 0.62), (2.6, 0.62, 0.74), tile=0.9, **SEE)
    for x in (-3.3, -1.2, 0.9, 2.3):
        for y in (-0.5, 0.5):
            m.box("wood", (x - 0.08, y - 0.08, -0.5), (x + 0.08, y + 0.08, 0.62), tile=0.7, **SEE)
    for y in (-0.3, 0.3):
        m.box("rust", (-3.6, y - 0.03, 0.74), (2.6, y + 0.03, 0.80), tile=0.6, **SEE)      # its rails
    m.merge_collision_box((-3.6, -0.62, -0.5), (2.6, 0.62, 0.8))
    blade = mk.Transform(at=(1.0, 0.02, 0.86), tilt=90.0)
    m.cylinder("rust", 0.62, -0.006, 0.006, blade, segments=20, tile=0.5, **SEE)
    for k in range(20):                                                                    # its teeth
        a = 2 * mk.PI * k / 20
        c, s = mk.dcos(a), mk.dsin(a)
        m.tri("rust", (1.0 + 0.61 * c, 0.02, 0.86 + 0.61 * s), (1.0 + 0.70 * mk.dcos(a + 0.1), 0.02, 0.86 + 0.70 * mk.dsin(a + 0.1)),
              (1.0 + 0.61 * mk.dcos(a + 0.2), 0.02, 0.86 + 0.61 * mk.dsin(a + 0.2)), None, False)
    _log(m, "bark", (-4.2, 0.02, 1.13), (0.75, 0.02, 1.10), 0.34, 1, sides=10)
    m.merge_collision_box((-4.2, -0.3, 0.8), (0.75, 0.34, 1.44))
    m.box("rust", (1.7, 0.75, -0.3), (2.6, 1.5, 0.75), tile=0.7)                           # the engine, seized
    m.cylinder("rust", 0.26, 0.0, 0.14, mk.Transform(at=(2.1, 0.7, 0.5), tilt=90.0), segments=12, tile=0.4, **SEE)
    m.cylinder("rust", 0.06, 0.75, 2.4, mk.Transform(at=(2.4, 1.3, 0.0)), segments=6, tile=0.4, **SEE)
    return m


def stumps():
    """Three stumps of one row, 4 m apart along local +Y: low enough to step over."""
    m = mk.Mesh()
    for k, y in enumerate((-4.0, 0.0, 4.0)):
        x, dy = 0.5 * (hash01(k, 191, SEED) - 0.5), 0.6 * (hash01(k, 192, SEED) - 0.5)
        r, h = 0.21 + 0.08 * hash01(k, 193, SEED), 0.22 + 0.09 * hash01(k, 194, SEED)
        tf = mk.Transform(at=(x, y + dy, 0.0), yaw=360.0 * hash01(k, 195, SEED))
        m.cylinder("bark", r * 1.35, -0.5, h, tf, segments=7, radius_top=r, tile=0.6, **SEE)
        m.cylinder("deadwood", r * 0.95, h, h + 0.012, tf, segments=7, tile=0.5, **SEE)
        m.merge_collision_box((x - r, y + dy - r, -0.4), (x + r, y + dy + r, h))
    return m


def trunk():
    """Low cover: a trunk felled and never hauled, 6 m along local +Y, its top over a metre high."""
    m = mk.Mesh()
    r = 0.60
    _log(m, "bark", (0.0, -3.0, 0.53), (0.05, 3.0, 0.50), r, 2, sides=11)
    for k, (y, side) in enumerate(((-1.7, 1.0), (0.4, -1.0), (1.9, 1.0))):                 # where its limbs were lopped
        _log(m, "bark", (side * 0.45, y, 0.75), (side * 0.78, y + 0.12, 0.98 + 0.06 * k), 0.09, 3 + k, sides=6)
    m.merge_collision_box((-0.5, -3.0, -0.3), (0.55, 3.0, 1.10))
    return m


def post():
    """A post of the old fence, leaning, a staple of wire on it."""
    m = mk.Mesh()
    tf = mk.Transform(tilt=5.0, roll=3.0)
    m.cylinder("deadwood", 0.075, -0.5, 1.15, tf, segments=6, radius_top=0.065, tile=0.6, **SEE)
    m.cylinder("rust", 0.085, 0.92, 0.95, tf, segments=6, tile=0.3, **SEE)
    m.merge_collision_box((-0.08, -0.16, -0.5), (0.12, 0.08, 1.15))
    return m


def gate():
    """The yard's gate across local X: two posts as tall as a loaded cart, the
    beam over them, one leaf hanging open and the other flat in the weeds."""
    m = mk.Mesh()
    for s in (-1.0, 1.0):
        x = s * 2.9
        m.box("wood", (x - 0.16, -0.16, -0.8), (x + 0.16, 0.16, 4.5), tile=0.9, **SEE)
        m.merge_collision_box((x - 0.16, -0.16, -0.8), (x + 0.16, 0.16, 4.5))
        gen_kit.strut(m, "wood", (x - s * 0.1, 0.0, 3.4), (x - s * 0.9, 0.0, 4.35), 0.07, sides=4)
    m.box("wood", (-3.6, -0.12, 4.3), (3.6, 0.12, 4.56), tile=0.9, **SEE)

    def leaf(tf, solid):
        for z in (0.25, 0.75, 1.25):
            m.box("wood", (0.0, -0.025, z), (2.6, 0.025, z + 0.13), tf, tile=0.9, **SEE)
        for x in (0.0, 2.5):
            m.box("wood", (x, -0.03, 0.15), (x + 0.1, 0.03, 1.5), tf, tile=0.8, **SEE)
        a, b = tf((0.1, 0.0, 0.3)), tf((2.5, 0.0, 1.35))
        gen_kit.strut(m, "wood", a, b, 0.045, sides=4)
        if solid:
            m.merge_collision_box((0.0, -0.05, 0.1), (2.6, 0.05, 1.5), tf)
    leaf(mk.Transform(at=(2.75, 0.1, 0.05), yaw=-80.0, roll=3.0), True)                    # open, along the way in
    leaf(mk.Transform(at=(-5.2, -1.6, 0.0), yaw=20.0, tilt=86.0), False)
    return m


def _sheet(m, mat, rows, uv, closed=False):
    """Rows of points as one smooth sheet, seen from where the rows go up and
    the columns to the right. closed: the last column meets the first."""
    a, b = len(rows), len(rows[0])

    def normal(i, j):
        up = mk.sub(rows[min(i + 1, a - 1)][j], rows[max(i - 1, 0)][j])
        if closed:
            on, back = (j + 1) % (b - 1), (j - 1) % (b - 1)
        else:
            on, back = min(j + 1, b - 1), max(j - 1, 0)
        n = mk.cross(up, mk.sub(rows[i][on], rows[i][back]))
        return mk.normalize(n) if sum(c * c for c in n) > 1e-12 else None
    n = [[normal(i, j) for j in range(b)] for i in range(a)]
    out = m.groups.setdefault(mat, [])
    for i in range(a - 1):
        for j in range(b - 1):
            for corners in (((i, j), (i + 1, j + 1), (i, j + 1)), ((i, j), (i + 1, j), (i + 1, j + 1))):
                pts = tuple(rows[x][y] for x, y in corners)
                flat = mk.cross(mk.sub(pts[1], pts[0]), mk.sub(pts[2], pts[0]))
                if sum(c * c for c in flat) > 1e-12:
                    flat = mk.normalize(flat)
                    out.append((pts, tuple(n[x][y] or flat for x, y in corners), tuple(uv[x][y] for x, y in corners)))


def galleries():
    """K111: a slump at the foot of the sawdust, read from local +Y: tunnels as
    wide as an arm in its face, each with a collar of what was dug out of it,
    and a drum of spray lying open beside it."""
    m = mk.Mesh()
    middle, wide, tall = (0.0, -2.1), 1.95, 1.62
    # From the foot to the crown: how far out of its width, how high.
    way = ((1.16, -0.25), (1.0, 0.0), (0.90, 0.24), (0.80, 0.52), (0.70, 0.82), (0.58, 1.10), (0.44, 1.33), (0.28, 1.49), (0.13, 1.58), (0.0, tall))

    def face(turn, k):
        """The slump's surface: turn in degrees clockwise from its front, k along `way`."""
        i = min(int(k), len(way) - 2)
        out, z = (way[i][q] + (way[i + 1][q] - way[i][q]) * (k - i) for q in (0, 1))
        a = turn * mk.PI / 180.0
        s, c = mk.dsin(a), mk.dcos(a)
        r = wide * out * (1.0 + 0.16 * fbm(2.0 + 1.3 * s, 2.0 + 1.3 * c, SEED + 60, 2) + 0.05 * fbm(4.0 * s + 9.0, 4.0 * c + 1.7 * k, SEED + 61, 2))
        return (middle[0] + r * s, middle[1] + r * c, z + (0.14 * out * fbm(3.0 * s + 5.0, 3.0 * c + k, SEED + 62, 2) if z > 0 else 0.0))
    turns = [-180.0 + 10.0 * k for k in range(37)]
    ks = [0.5 * k for k in range(2 * len(way) - 1)]
    rows = [[face(t, k) for t in turns] for k in ks]
    for row in rows:
        row[-1] = row[0]
    _sheet(m, "sawdust", rows, [[(t / 40.0, 0.24 * k) for t in turns] for k in ks], closed=True)
    m.merge_collision_box((-1.3, -3.4, -0.3), (1.3, -0.9, 1.0))
    # Across each mouth, in its own widths, and out of the face in metres.
    collar = ((2.15, -0.05), (1.80, 0.025), (1.42, 0.085), (1.14, 0.105), (1.0, 0.090), (0.93, 0.058))
    throat = ((0.93, 0.058), (0.84, 0.034), (0.0, 0.028))
    for n, (turn, k, r) in enumerate(((-3.0, 2.5, 0.125), (10.0, 5.0, 0.095), (31.0, 3.7, 0.115), (-29.0, 2.0, 0.105), (-24.0, 4.4, 0.12), (52.0, 2.4, 0.10))):
        at = face(turn, k)
        side = mk.normalize(mk.sub(face(turn + 6.0, k), face(turn - 6.0, k)))
        up = mk.sub(face(turn, k + 0.4), face(turn, k - 0.4))
        axis = mk.normalize(mk.cross(up, side))
        up = mk.cross(side, axis)
        for mat, profile in (("sawdust", collar), ("dark", throat)):
            rings, uv = [], []
            for w, out in profile:
                ring = []
                for j in range(17):
                    a = 2.0 * mk.PI * (j % 16) / 16
                    q = r * w * (1.0 + 0.10 * fbm(1.5 * mk.dcos(a) + n, 1.5 * mk.dsin(a), SEED + 63, 2))
                    lift = out * (1.0 + 0.5 * fbm(1.7 * mk.dcos(a) + n, 1.7 * mk.dsin(a), SEED + 64, 2)) if out > 0.05 else out
                    ring.append(tuple(at[i] + q * (mk.dcos(a) * side[i] + mk.dsin(a) * up[i]) + lift * axis[i] for i in range(3)))
                rings.append(ring)
                uv.append([(j / 16.0, 0.6 * r * w + out) for j in range(17)])
            _sheet(m, mat, rings, uv, closed=True)
    # The drum, on its side, its lid off, and what ran out of it.
    drum = mk.Transform(at=(1.75, -0.75, 0.29), yaw=65.0, tilt=90.0)
    m.cylinder("paint", 0.29, -0.44, 0.44, drum, segments=14, tile=0.8, **SEE)
    for z in (-0.44, -0.15, 0.15, 0.41):
        m.cylinder("rust", 0.30, z, z + 0.03, drum, segments=14, tile=0.5, **SEE)
    m.cylinder("dark", 0.26, 0.44, 0.446, drum, segments=14, tile=0.4, **SEE)
    m.cylinder("dark", 0.26, -0.447, -0.44, drum, segments=14, tile=0.4, **SEE)
    m.merge_collision_box((-0.29, -0.29, -0.44), (0.29, 0.29, 0.44), drum)
    m.cylinder("rust", 0.28, 0.0, 0.02, mk.Transform(at=(1.0, 0.0, 0.01), tilt=6.0), segments=14, tile=0.5, **SEE)
    m.cylinder("dark", 0.55, 0.0, 0.012, mk.Transform(at=(1.35, 0.1, 0.0)), segments=11, tile=0.6, **SEE)
    return m


def board():
    """K112: the mill's safety board on two posts, read from local +Y: a pale
    field, its line of letters gone to strokes, and the number on its three hooks."""
    m = mk.Mesh()
    for x in (-0.85, 0.85):
        m.box("wood", (x - 0.05, -0.09, -0.6), (x + 0.05, 0.0, 2.05), tile=0.8, **SEE)
    m.box("paint", (-0.95, 0.0, 0.95), (0.95, 0.04, 1.95), tile=1.0, **SEE)
    m.box("ribbon", (-0.88, 0.04, 1.02), (0.88, 0.05, 1.88), tile=1.0, **SEE)
    x = -0.78
    for k in range(17):                                                                    # what is left of the letters
        w = 0.045 + 0.03 * hash01(k, 201, SEED)
        if k not in (4, 8, 11):
            m.box("dark", (x, 0.05, 1.66), (x + w, 0.055, 1.78 - (0.05 if hash01(k, 202, SEED) < 0.3 else 0.0)), tile=0.3, **SEE)
        x += w + 0.03
    segs = {"top": (0.0, 0.24, 0.18, 0.28), "mid": (0.0, 0.12, 0.18, 0.16), "low": (0.0, 0.0, 0.18, 0.04),
            "ur": (0.14, 0.14, 0.18, 0.28), "ul": (0.0, 0.14, 0.04, 0.28), "lr": (0.14, 0.0, 0.18, 0.14), "ll": (0.0, 0.0, 0.04, 0.14)}
    digits = {"2": ("top", "ur", "mid", "ll", "low"), "1": ("ur", "lr")}
    for k, d in enumerate("212"):                                                          # 212, a card on each hook
        # +Y looks at the reader, whose left is +X.
        x0 = 0.36 - 0.36 * k
        m.box("paper", (x0 - 0.15, 0.05, 1.14), (x0 + 0.15, 0.065, 1.54), tile=0.5, **SEE)
        for s in digits[d]:
            a, z0, b, z1 = segs[s]
            m.box("dark", (x0 + 0.09 - b, 0.065, 1.2 + z0), (x0 + 0.09 - a, 0.07, 1.2 + z1), tile=0.3, **SEE)
        m.box("rust", (x0 - 0.01, 0.05, 1.54), (x0 + 0.01, 0.08, 1.58), tile=0.2, **SEE)
    m.merge_collision_box((-0.95, -0.1, -0.6), (0.95, 0.06, 2.05))
    return m


def tripod():
    """The uncle's tripod over its mark, old wood shod with brass, its plumb bob
    still hanging true, and his hat on its head. Nothing is stopped by it: the
    Surveyor's pole goes on the same mark."""
    m = mk.Mesh().passable()
    head = 1.46
    for k in range(3):
        a = 2 * mk.PI * (k / 3.0 + 0.08)
        c, s = mk.dcos(a), mk.dsin(a)
        for side in (-1.0, 1.0):                                                           # each leg's two bars, meeting at the shoe
            top = (0.09 * c - side * 0.045 * s, 0.09 * s + side * 0.045 * c, head - 0.03)
            gen_kit.strut(m, "wood", top, (0.40 * c, 0.40 * s, 0.62), 0.014, sides=5)
        gen_kit.strut(m, "wood", (0.37 * c, 0.37 * s, 0.70), (0.60 * c, 0.60 * s, 0.05), 0.017, sides=5)
        m.box("brass", (-0.03, -0.03, -0.03), (0.03, 0.03, 0.03), mk.Transform(at=(0.40 * c, 0.40 * s, 0.64)), tile=0.2, **SEE)
        gen_kit.strut(m, "brass", (0.595 * c, 0.595 * s, 0.09), (0.62 * c, 0.62 * s, -0.04), 0.021, sides=6)
    m.cylinder("wood", 0.105, head - 0.05, head, segments=12, tile=0.3, **SEE)
    m.cylinder("brass", 0.075, head, head + 0.03, segments=12, tile=0.3, **SEE)
    gen_kit.strut(m, "ribbon", (0.0, 0.0, head - 0.05), (0.0, 0.0, 0.19), 0.005, sides=4)   # the string and the bob
    m.cylinder("brass", 0.004, 0.08, 0.17, segments=8, radius_top=0.024, tile=0.2, **SEE)
    m.cylinder("brass", 0.024, 0.17, 0.20, segments=8, radius_top=0.008, tile=0.2, **SEE)
    # The hat: a wide straw brim that the rain has bent, a creased crown, its band.
    tf = mk.Transform(at=(0.0, 0.0, head + 0.02), yaw=25.0, tilt=7.0, roll=4.0)
    n = 16
    crown = [(0.094, 0.010), (0.092, 0.075), (0.078, 0.112), (0.045, 0.106), (0.0, 0.094)]
    ring = lambda r, z, wave=0.0: [tf((r * mk.dcos(2 * mk.PI * k / n) * 1.12, r * mk.dsin(2 * mk.PI * k / n),    # noqa: E731
                                       z + wave * mk.dcos(4 * mk.PI * k / n))) for k in range(n)]
    rims = [(ring(0.094, 0.010), "canvas"), (ring(0.150, 0.008, 0.006), "canvas"), (ring(0.205, 0.016, 0.026), "canvas")]
    for (a, mat), (b, _) in zip(rims, rims[1:]):
        for k in range(n):
            j = (k + 1) % n
            m.quad(mat, a[k], b[k], b[j], a[j], tile=0.3, collide=False)
            m.quad(mat, a[j], b[j], b[k], a[k], tile=0.3, collide=False)
    walls = [ring(r, z) for r, z in crown[:-1]]
    for i, (a, b) in enumerate(zip(walls, walls[1:])):
        for k in range(n):
            j = (k + 1) % n
            m.quad("canvas", a[k], a[j], b[j], b[k], tile=0.3, collide=False)
    top = tf((0.0, 0.0, crown[-1][1]))
    for k in range(n):
        m.tri("canvas", walls[-1][k], walls[-1][(k + 1) % n], top, None, False)
    a, b = ring(0.0965, 0.012), ring(0.0955, 0.036)
    for k in range(n):
        m.quad("dark", a[k], a[(k + 1) % n], b[(k + 1) % n], b[k], tile=0.3, collide=False)
    return m


def pouch():
    """His cartridge pouch at the tripod's feet: worn leather, the flap buckled, its strap fallen beside it."""
    m = mk.Mesh().passable()
    tf = mk.Transform(yaw=20.0, tilt=-8.0)
    m.box("bark", (-0.13, -0.05, -0.01), (0.13, 0.05, 0.15), tf, tile=0.25, **SEE)
    m.box("bark", (-0.135, -0.055, 0.145), (0.135, 0.062, 0.16), tf, tile=0.25, **SEE)
    m.box("bark", (-0.135, 0.05, 0.05), (0.135, 0.062, 0.155), tf, tile=0.25, **SEE)
    m.box("brass", (-0.018, 0.062, 0.05), (0.018, 0.070, 0.09), tf, tile=0.1, **SEE)
    pts = [(-0.13, 0.0, 0.13), (-0.24, 0.05, 0.02), (-0.20, 0.20, 0.012), (0.0, 0.27, 0.012), (0.20, 0.19, 0.012), (0.25, 0.04, 0.02), (0.13, 0.0, 0.13)]
    for a, b in zip(pts, pts[1:]):
        gen_kit.strut(m, "bark", a, b, 0.011, sides=4)
    return m


MESHES = {"ds_sw_mill": mill, "ds_sw_stumps": stumps, "ds_sw_trunk": trunk, "ds_sw_post": post, "ds_sw_gate": gate,
          "ds_sw_galleries": galleries, "ds_sw_board": board, "ds_sw_tripod": tripod, "ds_sw_pouch": pouch}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    mats.update({"dark": gen_kit.tex_path("dark"), "sawdust": "textures/datum/ground_sawdust.png"})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_sawmill.py")
            for mid, build in MESHES.items()}
