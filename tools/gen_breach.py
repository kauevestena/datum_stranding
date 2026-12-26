"""The lower quarter of mission 9 (specs/breach.md): its land cells, props,
lights, meshes and map backdrop, written into content/datum.omwaddon by
tools/gen_valley.py.

The quarter lies east of the old boundary, in its own block of exterior
cells, with its ENU origin (B91's mark, in the hall's yard) at
E.BREACH_ORIGIN of content/scripts/datum/enu.lua. The ground is built like
the boundary's:

1. a smooth surface through every anchor's height, on a coarse grid
   interpolated to the vertices: the quarter rising RISE_M from the hall
   towards the east fence, plus each anchor's difference from it spread by
   inverse-distance weights that fade to nothing RESIDUAL_REACH_M from the
   anchors;
2. a little relief on the grass, away from the walked ground (pads, the path
   in and the lane);
3. a flat pad at each anchor, and along the path and the lane, blended into
   the grass over PAD_FADE_M;
4. the ravine outside the east fence, RAVINE_DEPTH_M deep between
   RAVINE_E, which the bridge crosses.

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
from gen_boundary import _in_poly
from gen_quarry import _bearing, _seg_param
from procnoise import fbm, hash01, smoothstep

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FIXTURE = os.path.join(ROOT, "specs", "fixtures", "breach-09.json")
MAP_REL = os.path.join("textures", "datum", "map_breach.png")

SEED = 9101  # change only on purpose: it reshapes the quarter's ground
REGION = "lower_quarter"
CELLS_X = range(90, 96)   # west to east
CELLS_Y = range(-2, 4)    # south to north
N = esm3.LAND_SIZE - 1
GRID = len(CELLS_X) * N + 1
GRID_X0 = CELLS_X[0] * esm3.CELL_UNITS
GRID_Y0 = CELLS_Y[0] * esm3.CELL_UNITS
COARSE = 4                 # the smooth surface is computed every COARSE vertices
IDW_POWER = 2.0
RESIDUAL_REACH_M = 30.0    # an anchor's difference from the rise fades out beyond this
# The rise (specs/breach.md#layout): level by the hall, rising RISE_M between
# RISE_E towards the fence.
RISE_M, RISE_E = 1.0, (20.0, 140.0)
# The ravine outside the fence: its floor RAVINE_DEPTH_M below its lips
# between RAVINE_E, 1.5 m inside the bridge's two ends, which stand on level lips.
RAVINE_DEPTH_M, RAVINE_E, RAVINE_LIP_M = 3.0, (143.5, 148.5), 1.6
PAD_FADE_M = 12.0
ROUGH_M = 0.25             # small relief on the grass, away from the walked ground
ROUGH_CLEAR_M = (3.0, 12.0)
HILLS_M = 8.0              # height the hills reach past the map bounds
HILLS_FADE_M = 70.0
FENCE_BAY_M = 2.5          # one fence bay every FENCE_BAY_M along layout.fenceEN, none in the gap
GLOW_SPACING_M = 10.0      # a Carbolife glow every GLOW_SPACING_M along the fence, none in the gap
GLOW_HEIGHT_M = 1.0
TREE_SPACING_M = 5.0       # the pear row's trees inside its cover region
SCATTER_SPACING_M = 12.0
MAP_PX_PER_M = 1.5
CONTOUR_M = 0.5
YARD_LAMPS = 8             # the hall's lamp posts round the yard's edge

# The quarter's own lights: the fence's Carbolife glow and a lamp in each
# house's window. They are all on one line, and go out with it (C6.8).
GLOW_LIGHT = "ds_br_glow"
GLOW_RADIUS_M, GLOW_RGB = 7.0, (206, 236, 168)
WINDOW_LIGHT = "ds_br_window"
WINDOW_RADIUS_M, WINDOW_RGB = 5.0, (255, 196, 120)
LAMP_LIGHT = "ds_br_lamp_light"
LAMP_RADIUS_M, LAMP_RGB, LAMP_HEIGHT_M = 9.0, (226, 240, 190), 3.2

# The quarter's own statics (their meshes are built here). The pear row's
# trees are the orchard's (ds_fruit_tree, tools/gen_orchard.py defines it).
STATICS = ("ds_br_hall", "ds_br_house", "ds_br_fence", "ds_br_fallen", "ds_br_chalk", "ds_br_bridge",
           "ds_br_lamppost", "ds_br_cart", "ds_br_beacon", "ds_br_ammo", "ds_br_kit",
           "ds_br_lantern")

# C6.8: the attack's own (specs/breach.md#the-attack). The yard's great lamp
# goes out with the line, so it has a record of its own; the beacon shows a
# small red light while it charges, a green one once charged and, lit, a white
# one over the whole quarter. Blood, sheets and the wounds are placed by
# scripts/datum/attack.lua, never here.
YARD_LIGHT = "ds_br_yard_light"
YARD_RADIUS_M, YARD_RGB = 34.0, (255, 236, 196)   # as every refuge's
BEACON_LIGHTS = (("ds_br_beacon_red", 12.0, (255, 60, 34)), ("ds_br_beacon_green", 16.0, (90, 255, 120)),
                 ("ds_br_beacon_white", 90.0, (255, 250, 232)))
BEACON_LAMP_M = {"ds_br_beacon_red": 2.0, "ds_br_beacon_green": 2.0, "ds_br_beacon_white": 6.6}   # over the ground
BEACON_LAMP_SIDE_M = -0.7      # the small ones, west of the mast: towards the hall
# Oil lanterns on posts by the lane and the outer houses. They are not on the
# line and burn through the attack, so that it can be seen; their light is
# ordinary and stops no creature.
LANTERN_LIGHT = "ds_br_lantern_light"
LANTERN_RADIUS_M, LANTERN_RGB, LANTERN_HEIGHT_M = 19.0, (255, 164, 88), 2.05
LANTERNS_EN = ((17.0, 4.0), (34.0, -3.5), (52.0, 5.0), (70.0, -2.5), (87.0, 8.0), (103.0, 0.5), (118.0, 11.5),
               (132.0, 3.5), (112.0, -14.0), (108.0, 27.0))
PLACED_LATER = ("ds_br_blood", "ds_br_sheet")
OWN_MATERIALS = ("blood", "sheet", "blanket")

# C5.4: what the attack switches on and off (scripts/datum/breach.lua). The
# gap's own bays and glow, standing until the fence falls, under records of
# their own so the script can tell them from the rest of the fence; the
# fallen and chalked posts, there from the fall; and the guards' cart and
# two lamps at the gap, from the attack's end.
GAP_FENCE = "ds_br_gap_fence"       # the fence bay's mesh
GAP_GLOW = "ds_br_gap_glow"         # the glow's light
GUARD_LAMP = "ds_br_guard_lamp"     # the lamp post's mesh
GUARD_LIGHT = "ds_br_guard_light"   # the yard lamps' light
GUARD_LAMPS_EN = ((-5.0, -7.0), (-5.0, 7.0))   # east and north of the gap's middle
GUARD_CART_EN = (-4.0, 0.0)
HOUSE_DEPTH_M = 5.0        # a house stands behind its door, HOUSE_DEPTH_M deep


class Breach:
    """The generated lower quarter for one fixture, units and origin."""

    def __init__(self, fx, units_per_metre, origin):
        self.fx = fx
        self.u = units_per_metre
        self.origin = origin
        self.spacing = esm3.VERTEX_UNITS / units_per_metre
        self.pads = anchors(fx)
        # The pads kept level: the marks, the doors, the post and where the
        # Surveyor starts. The rest (spawn and retreat nodes, the bridge's
        # ends, the tracks' vertices) follow the rise.
        rs = fx["attack"]
        self.level = {"spawn", "checkpointSpawn", fx["base"]["id"], "fallenPost"} | \
            {p["id"] for p in fx["points"]} | {h["id"] for h in rs["houses"]} | {b["id"] for b in rs["boxes"]} | {"beacon"}
        self._residual_base = {(pe, pn): self._hill(pe, pn) for _, pe, pn, _, _ in self.pads}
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
        """The path in and the lane to the gap: segments (a, b) whose height runs a to b."""
        lay = self.fx["layout"]
        out = []
        for name in ("pathM", "laneM"):
            pts = lay[name]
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
        """The rise alone: level by the hall, rising gently east to the fence."""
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

    def ravine_depth(self, e, n):
        """How far the ravine cuts below the ground at (e, n): its floor between
        the lips, which stand at RAVINE_E with RAVINE_LIP_M of slope inside them."""
        a, b = RAVINE_E
        if e <= a or e >= b:
            return 0.0
        return RAVINE_DEPTH_M * smoothstep(a, a + RAVINE_LIP_M, e) * (1.0 - smoothstep(b - RAVINE_LIP_M, b, e))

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
                # 3. The pads; 4. the ravine, cut after them, under the bridge too.
                out[j * GRID + i] = self._pad_blend(e, n, g) - self.ravine_depth(e, n)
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
        """Inside a cover region, the pear row's."""
        return any(_in_poly(e, n, r["polygonEN"]) for r in self.fx["coverRegions"] if r.get("polygonEN"))

    def fence_e(self):
        return self.fx["layout"]["fenceEN"][0][0]

    def in_gap(self, n, margin=0.0):
        ends = self.fx["attack"]["breachEndsEN"]
        lo, hi = min(ends[0][1], ends[1][1]), max(ends[0][1], ends[1][1])
        return lo - margin < n < hi + margin

    def texture_at(self, textures, i, j):
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        if math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2) <= c["penumbraRadiusM"]:
            return textures["clearing"]
        if self.on_road(e, n, 1.8):
            return textures["road"]
        if self.ravine_depth(e, n) > 0.3:
            return textures["rock"]
        if self.in_cover(e, n) or abs(e - self.fence_e()) < 1.5:
            return textures["litter"]
        gx, gy = self.slope(i, j)
        if math.sqrt(gx * gx + gy * gy) > 0.5:
            return textures["rock"]
        return textures["weeds"]

    def colour_at(self, i, j):
        """The quarter's kept grass, the yard warm under the lamps, the pear row
        dark, the ravine's floor darker still."""
        e, n = self.vertex_enu(i, j)
        c = self.fx["clearing"]
        r = math.sqrt((e - c["centerM"][0]) ** 2 + (n - c["centerM"][1]) ** 2)
        lit = 1.0 - smoothstep(c["radiusM"] - 2.0, c["radiusM"] + 1.0, r)
        shade = 0.84 if self.in_cover(e, n) else (0.7 if self.ravine_depth(e, n) > 1.0 else 1.0)
        v = (0.86 + 0.14 * lit) * shade
        warm = 0.10 * lit + 0.02
        return (min(255, int(255 * v * 0.84 * (1.0 + warm))), min(255, int(255 * v * 0.95 * (1.0 + warm * 0.5))),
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

    def houses(self):
        """Each house: (id, east, north, yaw), its door (local +Y)
        on its doorM, facing the lane's nearest point."""
        out = []
        for h in self.fx["attack"]["houses"]:
            d = h["doorM"]
            best = None
            for a, b in self.lines:
                dist, t = _seg_param(d[0], d[1], a, b)
                if best is None or dist < best[0]:
                    best = (dist, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            yaw = _bearing(d, best[1])
            ux, uy = mk.dsin(yaw * mk.PI / 180.0), mk.dcos(yaw * mk.PI / 180.0)
            out.append((h["id"], d[0] - ux * HOUSE_DEPTH_M / 2.0, d[1] - uy * HOUSE_DEPTH_M / 2.0, yaw))
        return out

    def fence_bays(self):
        """(east, north) of each fence bay's middle along layout.fenceEN, none in the gap."""
        (e0, n0), (e1, n1) = self.fx["layout"]["fenceEN"]
        length = math.sqrt((e1 - e0) ** 2 + (n1 - n0) ** 2)
        bays = math.ceil(length / FENCE_BAY_M)
        out = []
        for k in range(bays):
            t = (k + 0.5) / bays
            e, n = e0 + (e1 - e0) * t, n0 + (n1 - n0) * t
            if self.in_gap(n, FENCE_BAY_M / 2.0):
                continue
            out.append((e, n))
        return out

    def gap_bays(self):
        """(east, north) of the bays that fill the gap until the fence falls."""
        (e0, n0), (e1, n1) = self.fx["layout"]["fenceEN"]
        length = math.sqrt((e1 - e0) ** 2 + (n1 - n0) ** 2)
        bays = math.ceil(length / FENCE_BAY_M)
        out = []
        for k in range(bays):
            t = (k + 0.5) / bays
            e, n = e0 + (e1 - e0) * t, n0 + (n1 - n0) * t
            if self.in_gap(n, FENCE_BAY_M / 2.0):
                out.append((e, n))
        return out

    def glows(self):
        """(east, north) of each Carbolife glow along the fence, none in the gap."""
        (e0, n0), (e1, n1) = self.fx["layout"]["fenceEN"]
        lo, hi = min(n0, n1), max(n0, n1)
        out = []
        n = lo + GLOW_SPACING_M / 2.0
        while n < hi:
            if not self.in_gap(n, 2.0):
                out.append((e0 - 0.3, n))
            n += GLOW_SPACING_M
        return out

    def pear_trees(self):
        """The pear row's trees inside its cover region, clear of R03 and the fence."""
        poly = next(r["polygonEN"] for r in self.fx["coverRegions"] if r["id"] == "PEAR_ROW")
        es, ns = [p[0] for p in poly], [p[1] for p in poly]
        out = []
        gi = 0
        n = min(ns) + TREE_SPACING_M / 2.0
        while n < max(ns):
            e = min(es) + TREE_SPACING_M / 2.0
            while e < max(es) - 2.0:
                gi += 1
                je = e + (hash01(gi, 71, SEED) - 0.5) * 1.0
                jn = n + (hash01(gi, 72, SEED) - 0.5) * 1.0
                if _in_poly(je, jn, poly) and not self._at_mark(je, jn, 3.0):
                    out.append((je, jn, round(hash01(gi, 73, SEED) * 360.0, 1), round(0.85 + 0.25 * hash01(gi, 74, SEED), 3)))
                e += TREE_SPACING_M
            n += TREE_SPACING_M
        return out

    def placements(self):
        """(object id, (east, north, up), yaw degrees, scale) for every placed object."""
        fx = self.fx
        lay = fx["layout"]
        rs = fx["attack"]
        centre = fx["clearing"]["centerM"]
        out = [("ds_benchmark", fx["base"]["markM"], 0.0, 1.0)]
        out += [("ds_mark", p["markM"], 0.0, 1.0) for p in fx["points"]]
        # The hall, its doorway (local -Y) to the yard, and the lamp posts round the yard.
        hall = lay["hallM"]
        out.append(("ds_br_hall", self._on_ground(hall[0], hall[1]), 0.0, 1.0))
        r = fx["clearing"]["radiusM"]
        for k in range(YARD_LAMPS):
            a = 2 * mk.PI * (k + 0.5) / YARD_LAMPS
            e, n = centre[0] + r * mk.dsin(a), centre[1] + r * mk.dcos(a)
            if abs(e - hall[0]) < 8.0 and n > hall[1] - 6.0:
                continue
            out.append(("ds_br_lamppost", self._on_ground(e, n), 0.0, 1.0))
            out.append((LAMP_LIGHT, [e, n, self.ground_m(e, n) + LAMP_HEIGHT_M], 0.0, 1.0))
        for _, e, n, yaw in self.houses():
            out.append(("ds_br_house", self._on_ground(e, n), yaw, 1.0))
            out.append((WINDOW_LIGHT, [e, n, self.ground_m(e, n) + 1.4], 0.0, 1.0))
        for e, n in self.fence_bays():
            out.append(("ds_br_fence", self._on_ground(e, n), 0.0, 1.0))
        for e, n in self.glows():
            out.append((GLOW_LIGHT, [e, n, self.ground_m(e, n) + GLOW_HEIGHT_M], 0.0, 1.0))
        # The gap: its own bays and glow until the fall (C5.4), the fallen
        # posts and the tools, and the chalked post.
        (ge0, gn0), (ge1, gn1) = rs["breachEndsEN"]
        ge, gn = (ge0 + ge1) / 2.0, (gn0 + gn1) / 2.0
        for e, n in self.gap_bays():
            out.append((GAP_FENCE, self._on_ground(e, n), 0.0, 1.0))
        out.append((GAP_GLOW, [ge - 0.3, gn, self.ground_m(ge - 0.3, gn) + GLOW_HEIGHT_M], 0.0, 1.0))
        # The guards' lamps and cart, from the attack's end (C5.4).
        for de, dn in GUARD_LAMPS_EN:
            e, n = ge + de, gn + dn
            out.append((GUARD_LAMP, self._on_ground(e, n), 0.0, 1.0))
            out.append((GUARD_LIGHT, [e, n, self.ground_m(e, n) + LAMP_HEIGHT_M], 0.0, 1.0))
        out.append(("ds_br_cart", self._on_ground(ge + GUARD_CART_EN[0], gn + GUARD_CART_EN[1]), 15.0, 1.0))
        out.append(("ds_br_fallen", [ge + 0.6, gn, self.ground_m(ge + 0.6, gn)], 0.0, 1.0))
        p = rs["fallenPostM"]
        out.append(("ds_br_chalk", self._on_ground(p[0], p[1]), 20.0, 1.0))
        # The bridge over the ravine, along local +Y from its far end to its near end.
        a, b = rs["bridgeM"]
        mid = [(a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0, (a[2] + b[2]) / 2.0]
        out.append(("ds_br_bridge", mid, _bearing(b, a), 1.0))
        # The beacon on its mast with its three lights, the ammunition boxes
        # and the first-aid kits on three of them (C6.8).
        b = rs["beacon"]["positionM"]
        out.append(("ds_br_beacon", self._on_ground(b[0], b[1]), 0.0, 1.0))
        for rid, _, _ in BEACON_LIGHTS:
            side = 0.0 if rid == "ds_br_beacon_white" else BEACON_LAMP_SIDE_M
            out.append((rid, [b[0] + side, b[1], self.ground_m(b[0], b[1]) + BEACON_LAMP_M[rid]], 0.0, 1.0))
        for k, x in enumerate(rs["boxes"]):
            q = x["positionM"]
            yaw = round(hash01(k, 141, SEED) * 60.0 - 30.0, 1)
            out.append(("ds_br_ammo", self._on_ground(q[0], q[1]), yaw, 1.0))
            if x.get("kit"):
                out.append(("ds_br_kit", self._on_ground(q[0], q[1]), yaw, 1.0))
        for e, n in LANTERNS_EN:
            out.append(("ds_br_lantern", self._on_ground(e, n), 0.0 if n > 0 else 180.0, 1.0))
            out.append((LANTERN_LIGHT, [e, n, self.ground_m(e, n) + LANTERN_HEIGHT_M], 0.0, 1.0))
        for e, n, yaw, scale in self.pear_trees():
            out.append(("ds_fruit_tree", [e, n, self.ground_m(e, n) - 0.1], yaw, scale))
        out += self._scatter()
        return [(pid, (float(p[0]), float(p[1]), float(p[2])), yaw, scale) for pid, p, yaw, scale in out]

    def _scatter(self):
        """A few shrubs past the ravine, conifers on the hills."""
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
                elif out_m == 0.0 and je > RAVINE_E[1] + 4.0 and roll < 0.12 and not self._keep_clear(je, jn, 4.0):
                    model = ("ds_shrub", "ds_rock", "ds_shrub", "ds_dead_tree_a")[int(hash01(gi, 14, SEED) * 4) % 4]
                    out.append((model, [je, jn, self.ground_m(je, jn) - 0.2], yaw, scale))
                e += SCATTER_SPACING_M
            n += SCATTER_SPACING_M
        return out

    def _at_mark(self, e, n, r):
        """Within r of a mark or the base."""
        marks = [p["markM"] for p in self.fx["points"]] + [self.fx["base"]["markM"]]
        return any((e - m[0]) ** 2 + (n - m[1]) ** 2 < r * r for m in marks)

    def _keep_clear(self, e, n, margin=3.0):
        """True where a prop would block a pad, the lane, the bridge's landing or the creatures' way in."""
        for _, pe, pn, _, r in self.pads:
            if (e - pe) ** 2 + (n - pn) ** 2 < (r + margin) ** 2:
                return True
        if self.on_road(e, n, 4.0):
            return True
        a, b = self.fx["attack"]["bridgeM"]
        far = self.fx["layout"]["spawnNodesM"] + self.fx["layout"]["retreatNodesM"]
        for p in far:
            if _seg_param(e, n, a, p)[0] < margin + 2.0:
                return True
        return False

    def cell_refs(self, refnum0, light_id, light_height_m):
        refs = {}
        c = self.fx["clearing"]["centerM"]
        places = self.placements() + [(YARD_LIGHT, (c[0], c[1], c[2] + light_height_m), 0.0, 1.0)]
        for k, (pid, (e, n, z), yaw, scale) in enumerate(places):
            x = self.origin[0] + e * self.u
            y = self.origin[1] + n * self.u
            cell = (math.floor(x / esm3.CELL_UNITS), math.floor(y / esm3.CELL_UNITS))
            rot = (0.0, 0.0, yaw * mk.PI / 180.0)
            refs.setdefault(cell, []).append((refnum0 + k, pid, (x, y, self.origin[2] + z * self.u), rot, scale))
        return refs, len(places)

    def records(self, textures, refnum0, light_id, light_height_m):
        """light_id is the other missions' great lamp; this yard's is its own.
        The quarter's statics and lights, the region, cells and land records,
        and the number of references used."""
        recs = [esm3.stat(sid, model_path(sid)) for sid in STATICS + PLACED_LATER]
        recs += [esm3.ligh(rid, int(radius * self.u), rgb) for rid, radius, rgb in BEACON_LIGHTS]
        recs.append(esm3.ligh(YARD_LIGHT, int(YARD_RADIUS_M * self.u), YARD_RGB))
        recs.append(esm3.ligh(LANTERN_LIGHT, int(LANTERN_RADIUS_M * self.u), LANTERN_RGB))
        recs.append(esm3.stat(GAP_FENCE, model_path("ds_br_fence")))
        recs.append(esm3.stat(GUARD_LAMP, model_path("ds_br_lamppost")))
        recs.append(esm3.ligh(GLOW_LIGHT, int(GLOW_RADIUS_M * self.u), GLOW_RGB))
        recs.append(esm3.ligh(GAP_GLOW, int(GLOW_RADIUS_M * self.u), GLOW_RGB))
        recs.append(esm3.ligh(GUARD_LIGHT, int(LAMP_RADIUS_M * self.u), LAMP_RGB))
        recs.append(esm3.ligh(WINDOW_LIGHT, int(WINDOW_RADIUS_M * self.u), WINDOW_RGB))
        recs.append(esm3.ligh(LAMP_LIGHT, int(LAMP_RADIUS_M * self.u), LAMP_RGB))
        recs.append(esm3.regn(REGION, [100, 0, 0, 0, 0, 0, 0, 0, 0, 0], (92, 100, 96)))
        refs, used = self.cell_refs(refnum0, light_id, light_height_m)
        for cy in CELLS_Y:
            for cx in CELLS_X:
                recs.append(esm3.cell(cx, cy, REGION, refs.get((cx, cy), [])))
                recs.append(self.land(textures, cx, cy))
        return recs, used

    # ---------------------------------------------------------------- map and checks

    def map_png(self, png):
        """Shaded relief over the map bounds, north up: the path and the lane,
        the hall and the houses, the fence with its gap, the ravine and the bridge."""
        lay = self.fx["layout"]
        rs = self.fx["attack"]
        (e0, n0), (e1, n1) = lay["mapBoundsEN"]
        w, h = round((e1 - e0) * MAP_PX_PER_M), round((n1 - n0) * MAP_PX_PER_M)
        step = 1.0 / MAP_PX_PER_M
        grid = [[self.ground_m(e0 + (px + 0.5) * step, n1 - (py + 0.5) * step) for px in range(w + 1)]
                for py in range(h + 1)]
        light = (-0.5, 0.5, 0.707)
        buildings = [((e, n), 2.6) for _, e, n, _ in self.houses()] + [((lay["hallM"][0], lay["hallM"][1]), 5.0)]
        doors = [h["doorM"] for h in rs["houses"]]
        fe = self.fence_e()
        (fn_lo, fn_hi) = sorted((lay["fenceEN"][0][1], lay["fenceEN"][1][1]))
        a, b = rs["bridgeM"]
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
                t = smoothstep(-3.0, 3.0, z)
                base = (0.48 + 0.10 * t, 0.54 + 0.07 * t, 0.40 + 0.04 * t)
                k = 0.5 + 0.65 * shade
                if math.floor(z / CONTOUR_M) != math.floor(grid[py][px + 1] / CONTOUR_M) or \
                        math.floor(z / CONTOUR_M) != math.floor(grid[py + 1][px] / CONTOUR_M):
                    k *= 0.86
                if self.in_cover(e, n):
                    base = (0.26, 0.38, 0.24)
                if self.ravine_depth(e, n) > 1.0:
                    base, k = (0.24, 0.24, 0.22), 0.7 + 0.3 * shade
                if any((e - p[0]) ** 2 + (n - p[1]) ** 2 <= r * r for p, r in buildings):
                    base, k = (0.40, 0.38, 0.36), 0.8
                if any((e - d[0]) ** 2 + (n - d[1]) ** 2 <= 1.0 for d in doors):
                    base, k = (0.92, 0.74, 0.40), 1.0
                if abs(e - fe) <= 0.5 and fn_lo <= n <= fn_hi and not self.in_gap(n):
                    base, k = (0.84, 0.92, 0.66), 1.0
                if _seg_param(e, n, a, b)[0] <= 1.1:
                    base, k = (0.58, 0.46, 0.32), 0.9
                if self.on_road(e, n, 1.3):
                    base, k = (0.68, 0.60, 0.44), 0.6 + 0.4 * shade
                row += bytes(max(0, min(255, int(c * k * 255))) for c in base)
            rows.append(row)
        return png(w, h, rows)

    def steepest_walk(self):
        """The steepest ground on the path, the lane and the creatures' way in
        (rise over run), for the report."""
        worst, where = 0.0, "-"
        rs = self.fx["attack"]
        legs = [("path in", self.fx["layout"]["pathM"]), ("lane", self.fx["layout"]["laneM"])]
        gap = [(rs["breachEndsEN"][0][0] - 1.0, (rs["breachEndsEN"][0][1] + rs["breachEndsEN"][1][1]) / 2.0)]
        for h in rs["houses"]:
            legs.append((f"way to {h['id']}", [rs["bridgeM"][1], gap[0], h["doorM"]]))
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

    def doors_inside(self):
        """True when every house's door stands inside the fence, on dry
        ground west of the ravine, out of the pear row, as the spec has them."""
        fe = self.fence_e()
        for h in self.fx["attack"]["houses"]:
            e, n = h["doorM"][0], h["doorM"][1]
            if e >= fe - 2.0 or self.in_cover(e, n) or self.ravine_depth(e, n) > 0.0:
                return False
        return True

    def report(self):
        lo, hi = min(self.heights), max(self.heights)
        worst, where = self.steepest_walk()
        places = self.placements()
        count = {}
        for p in places:
            count[p[0]] = count.get(p[0], 0) + 1
        a, b = self.fx["attack"]["bridgeM"]
        return (f"breach: seed {SEED}, {GRID}x{GRID} vertices, cells x {CELLS_X[0]}..{CELLS_X[-1]} "
                f"y {CELLS_Y[0]}..{CELLS_Y[-1]}, height range {lo:.1f} .. {hi:.1f} m, "
                f"steepest walk {math.degrees(math.atan(worst)):.0f} deg on {where}, "
                f"{count.get('ds_br_house', 0)} houses, {count.get('ds_br_fence', 0)} fence bays, "
                f"{count.get(GLOW_LIGHT, 0)} glows, {count.get('ds_fruit_tree', 0)} pear trees, "
                f"bridge {math.sqrt((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2):.1f} m, "
                f"doors {'inside the fence' if self.doors_inside() else 'NOT INSIDE THE FENCE'}")


def anchors(fx):
    """Named pads (id, east, north, height, radius): every position the mission uses."""
    lay = fx["layout"]
    rs = fx["attack"]
    out = [("spawn", fx["spawnM"], 3.0), ("checkpointSpawn", fx["checkpointSpawnM"], 3.0)]
    out += [(fx["base"]["id"], fx["base"]["markM"], 4.0)]
    out += [(p["id"], p["markM"], 3.5) for p in fx["points"]]
    out += [(h["id"], h["doorM"], 2.0) for h in rs["houses"]]
    out += [(b["id"], b["positionM"], 1.0) for b in rs["boxes"]]
    out += [("beacon", rs["beacon"]["positionM"], 1.5)]
    out += [("fallenPost", rs["fallenPostM"], 1.5)]
    out += [(f"bridge{k + 1}", p, 1.0) for k, p in enumerate(rs["bridgeM"])]
    out += [(f"spawnNode{k + 1}", node, 3.0) for k, node in enumerate(lay["spawnNodesM"])]
    out += [(f"retreat{k + 1}", node, 3.0) for k, node in enumerate(lay["retreatNodesM"])]
    out += [(f"pathM.{k + 1}", node, 3.0) for k, node in enumerate(lay["pathM"])]
    out += [(f"laneM.{k + 1}", node, 3.0) for k, node in enumerate(lay["laneM"])]
    return [(name, float(p[0]), float(p[1]), float(p[2]), r) for name, p, r in out]


# ---------------------------------------------------------------- meshes (metres, origin at the base)

def hall():
    """The quarter's hall: a long timber hall 14 m by 9 m under a pitched roof,
    its wide doorway (local -Y) open to the yard, a Carbolife lamp over it."""
    m = mk.Mesh()
    w, d, h = 7.0, 4.5, 3.4
    m.box("concrete", (-w, -d, -0.3), (w, d, 0.1), tile=1.5)                                 # floor
    m.box("wood", (-w, d - 0.25, 0.1), (w, d, h), tile=1.2)                                  # back wall
    for x in (-w, w - 0.25):
        m.box("wood", (x, -d, 0.1), (x + 0.25, d, h), tile=1.2)                              # end walls
    m.box("wood", (-w, -d, 0.1), (-1.6, -d + 0.25, h), tile=1.2)                             # front, with the doorway
    m.box("wood", (1.6, -d, 0.1), (w, -d + 0.25, h), tile=1.2)
    m.box("wood", (-1.6, -d, 2.6), (1.6, -d + 0.25, h), tile=1.0)
    for s in (-1.0, 1.0):                                                                    # the roof
        m.box("rust", (-w - 0.4, 0.0, -0.08), (w + 0.4, d + 0.6, 0.06),
              mk.Transform(at=(0.0, 0.0, h + 1.5), yaw=90.0 * (1 - s), tilt=-25.0), tile=1.6)
    m.box("paper", (-0.4, -d - 0.2, 2.75), (0.4, -d - 0.05, 3.05), collide=False)            # the lamp over the door
    # Blankets hung across the doorway against the light (C6.8): people run
    # in between them and are out of sight.
    for k in range(8):
        x = -1.6 + 0.4 * k
        y = -d + 0.34 + 0.07 * (k % 2)
        m.box("blanket", (x - 0.02, y, 0.16), (x + 0.42, y + 0.02, 2.62), tile=0.9, collide=False)
    return m


def house():
    """A family's cottage, 6 m by 5 m, its door in local +Y and a lit
    window beside it, a roof of corrugated iron."""
    m = mk.Mesh()
    w, d, h = 3.0, HOUSE_DEPTH_M / 2.0, 2.6
    m.box("concrete", (-w, -d, -0.3), (w, d, 0.1), tile=1.2)
    m.box("wood", (-w, -d, 0.1), (w, -d + 0.2, h), tile=1.0)                                 # back wall
    for x in (-w, w - 0.2):
        m.box("wood", (x, -d, 0.1), (x + 0.2, d, h), tile=1.0)
    m.box("wood", (-w, d - 0.2, 0.1), (-0.5, d, h), tile=1.0)                                # front, with the door
    m.box("wood", (0.5, d - 0.2, 0.1), (w, d, h), tile=1.0)
    m.box("wood", (-0.5, d - 0.2, 2.1), (0.5, d, h), tile=1.0)
    m.box("deadwood", (-0.48, d - 0.15, 0.1), (0.48, d - 0.08, 2.08), tile=0.6, collide=False)  # the door
    m.box("paper", (1.2, d + 0.001, 1.0), (2.2, d + 0.01, 1.7), collide=False)               # the lit window
    m.box("rust", (-w - 0.3, -d - 0.3, h), (w + 0.3, d + 0.4, h + 0.08),
          mk.Transform(tilt=6.0), tile=1.2)                                                  # the roof
    return m


def fence():
    """One FENCE_BAY_M bay of the Carbolife fence along local +Y: a concrete
    post, three wires and the narrow glowing strip at hip height."""
    m = mk.Mesh()
    half = FENCE_BAY_M / 2.0
    m.merge_collision_box((-0.08, -half, -0.2), (0.08, half, 1.9))
    m.box("concrete", (-0.08, -half, -0.3), (0.08, -half + 0.16, 1.9), tile=0.5, collide=False)
    for z in (0.45, 1.3, 1.8):
        m.box("rust", (-0.01, -half, z), (0.01, half, z + 0.02), collide=False)
    m.box("paper", (-0.025, -half, 0.86), (0.025, half, 0.98), collide=False)                # the strip
    return m


def fallen():
    """The gap (local Y across its 10 m): posts pried out of the ground and
    lying where they fell, the wire cut and curled, lengths of strip gone dark
    in the grass, and the tools left by them: a pry bar and wire cutters."""
    m = mk.Mesh()
    for k in range(4):
        y = -4.0 + 2.6 * k + 0.4 * (hash01(k, 121, SEED) - 0.5)
        tf = mk.Transform(at=(0.6 * (hash01(k, 122, SEED) - 0.5), y, 0.1), yaw=70.0 + 40.0 * hash01(k, 123, SEED),
                          tilt=88.0)
        m.box("concrete", (-0.08, -0.08, -0.9), (0.08, 0.08, 0.9), tf, tile=0.5, collide=False)
        m.cylinder("boulder", 0.25, -0.15, 0.05, mk.Transform(at=(-0.6, y, 0.0)), segments=8, tile=0.4,
                   collide=False)                                                             # the hole it left
    for k in range(6):
        y = -4.6 + 1.8 * k
        m.box("rust", (-0.6, y, 0.04), (0.8, y + 0.02, 0.06),
              mk.Transform(yaw=30.0 * (hash01(k, 124, SEED) - 0.5)), collide=False)          # cut wire
        m.box("paint", (-0.4, y + 0.3, 0.02), (0.5, y + 0.36, 0.05),
              mk.Transform(yaw=40.0 * (hash01(k, 125, SEED) - 0.5)), collide=False)          # dark strip
    m.box("rust", (0.9, -1.0, 0.03), (0.94, 0.2, 0.07), mk.Transform(yaw=12.0), collide=False)  # the pry bar
    m.box("rust", (0.6, 1.4, 0.02), (0.64, 1.75, 0.05), mk.Transform(yaw=-20.0), collide=False)  # the cutters
    m.box("rust", (0.66, 1.4, 0.02), (0.7, 1.75, 0.05), mk.Transform(yaw=-35.0), collide=False)
    return m


def chalk():
    """The last post, fallen across the gap's middle, chalked along its face:
    the drive's words, a long pale scrawl."""
    m = mk.Mesh()
    tf = mk.Transform(at=(0.0, 0.0, 0.12), tilt=90.0)
    m.box("concrete", (-0.09, -0.09, -1.0), (0.09, 0.09, 1.0), tf, tile=0.5, collide=False)
    for k in range(7):
        x = -0.75 + 0.22 * k
        m.box("paper", (x, 0.091, 0.18), (x + 0.16, 0.096, 0.24 + 0.03 * hash01(k, 131, SEED)),
              mk.Transform(at=(0.0, 0.0, 0.0), yaw=90.0), collide=False)
    return m


def bridge():
    """The bridge over the ravine: an 8 m plank deck along local +Y, 2.2 m
    wide, with a rail each side and a trestle at each lip."""
    m = mk.Mesh()
    half, w = 4.0, 1.1
    m.box("wood", (-w, -half, -0.12), (w, half, 0.0), tile=0.8)                              # the deck
    for x in (-w, w - 0.08):
        m.box("deadwood", (x, -half, 0.0), (x + 0.08, half, 0.08), tile=0.6, collide=False)
        for y in (-half, -half / 2.0, 0.0, half / 2.0, half - 0.08):
            m.box("deadwood", (x, y, 0.0), (x + 0.08, y + 0.08, 1.0), tile=0.5, collide=False)
        m.box("deadwood", (x, -half, 0.92), (x + 0.08, half, 1.0), tile=0.6)                 # the rail
    for y in (-half + 0.5, half - 0.5):
        for x in (-w + 0.1, w - 0.2):
            m.box("deadwood", (x, y - 0.06, -3.2), (x + 0.12, y + 0.06, -0.12), tile=0.6, collide=False)
    return m


def lamppost():
    """One of the hall's lamp posts round the yard: a 3.3 m post with a
    Carbolife lamp under a little hood."""
    m = mk.Mesh()
    m.box("wood", (-0.06, -0.06, -0.3), (0.06, 0.06, 3.3), tile=0.6)
    m.box("rust", (-0.22, -0.22, 3.3), (0.22, 0.22, 3.36), collide=False)
    m.box("paper", (-0.12, -0.12, 3.0), (0.12, 0.12, 3.3), collide=False)
    return m


def lantern():
    """An oil lantern hung from the arm of a low post, over the lane's side."""
    m = mk.Mesh()
    m.box("deadwood", (-0.05, -0.05, -0.3), (0.05, 0.05, 2.5), tile=0.6)
    m.box("deadwood", (-0.04, -0.62, 2.36), (0.04, 0.05, 2.44), tile=0.6, collide=False)
    m.box("rust", (-0.01, -0.56, 2.26), (0.01, -0.54, 2.36), collide=False)
    m.box("rust", (-0.1, -0.65, 2.2), (0.1, -0.45, 2.26), collide=False)
    m.box("paper", (-0.075, -0.625, 1.96), (0.075, -0.475, 2.2), collide=False)
    m.box("rust", (-0.1, -0.65, 1.9), (0.1, -0.45, 1.96), collide=False)
    return m


def cart():
    """The guards' handcart, dragged up to the gap at the attack's end: a
    plank bed on two wheels, its shafts on the ground, posts and wire on it.
    It blocks nothing: its only collision is a small box underground (a mesh
    with no collision node collides with its whole shape)."""
    m = mk.Mesh()
    m.merge_collision_box((-0.05, -0.05, -1.2), (0.05, 0.05, -1.1))
    m.box("wood", (-0.7, -1.1, 0.55), (0.7, 1.1, 0.65), tile=0.8, collide=False)             # the bed
    for x in (-0.7, 0.62):
        m.box("deadwood", (x, -1.1, 0.65), (x + 0.08, 1.1, 0.95), tile=0.6, collide=False)   # its sides
    for x in (-0.82, 0.74):
        m.cylinder("rust", 0.45, -0.04, 0.04, mk.Transform(at=(x, 0.0, 0.45), tilt=90.0, yaw=90.0), segments=12,
                   tile=0.4, collide=False)                                                   # the wheels
    for x in (-0.5, 0.42):
        m.box("deadwood", (x, 1.1, 0.0), (x + 0.08, 2.6, 0.08), mk.Transform(tilt=-12.0), tile=0.6, collide=False)
    for k in range(3):
        m.box("concrete", (-0.5 + 0.35 * k, -1.0, 0.65), (-0.36 + 0.35 * k, 1.0, 0.79), tile=0.5, collide=False)
    m.box("rust", (-0.3, -0.6, 0.79), (0.3, 0.2, 0.95), tile=0.4, collide=False)              # a coil of wire
    return m


def beacon():
    """The emergency beacon: a mast 7 m high with a caged lamp on top, its
    battery cabinet at the foot with the lever and the two small lamps (red
    while it charges, green once charged) on its west face, towards the hall."""
    m = mk.Mesh()
    m.cylinder("concrete", 0.5, -0.3, 0.15, segments=10, tile=0.8)
    m.cylinder("rust", 0.09, 0.15, 6.2, segments=8, radius_top=0.07, tile=1.5)
    for k in range(3):                                                                       # guys
        yaw = 120.0 * k + 30.0
        m.box("rust", (-0.01, 0.0, 0.0), (0.01, 0.02, 4.9), mk.Transform(at=(1.55 * mk.dsin(yaw * mk.PI / 180.0),
              1.55 * mk.dcos(yaw * mk.PI / 180.0), 0.0), yaw=yaw, tilt=18.0), collide=False)
    m.box("wood", (-0.42, -0.42, 6.2), (0.42, 0.42, 6.26), tile=0.6, collide=False)          # the head
    m.cylinder("paper", 0.26, 6.26, 6.86, segments=12, collide=False)
    for k in range(6):
        a = mk.PI * k / 3.0
        x, y = 0.33 * mk.dsin(a), 0.33 * mk.dcos(a)
        m.box("rust", (x - 0.015, y - 0.015, 6.26), (x + 0.015, y + 0.015, 6.9), collide=False)
    m.cylinder("rust", 0.42, 6.9, 7.0, segments=12, radius_top=0.1, collide=False)
    m.box("paint", (-0.55, -0.35, 0.15), (-0.1, 0.35, 1.35), tile=0.8)                        # the cabinet
    m.box("rust", (-0.58, -0.38, 1.35), (-0.07, 0.38, 1.40), collide=False)
    m.box("brass", (-0.60, -0.03, 0.85), (-0.55, 0.03, 1.2), collide=False)   # the lever
    m.box("ribbon", (-0.57, 0.14, 1.12), (-0.55, 0.22, 1.20), collide=False)
    m.box("paper", (-0.57, -0.24, 0.55), (-0.55, 0.24, 0.72), collide=False)                 # its label
    return m


def ammo():
    """An ammunition box: a painted crate, its lid thrown back, rounds in it."""
    m = mk.Mesh()
    w, d, h = 0.38, 0.22, 0.34
    m.merge_collision_box((-w, -d, 0.0), (w, d, h))
    m.box("wood", (-w, -d, 0.0), (w, d, 0.04), tile=0.5, collide=False)
    for y in (-d, d - 0.03):
        m.box("paint", (-w, y, 0.04), (w, y + 0.03, h), tile=0.5, collide=False)
    for x in (-w, w - 0.03):
        m.box("paint", (x, -d, 0.04), (x + 0.03, d, h), tile=0.5, collide=False)
    m.box("paint", (-w, d, h - 0.02), (w, d + 0.03, h + 0.38), tile=0.5, collide=False)
    m.box("paper", (-0.2, -d - 0.004, 0.12), (0.2, -d, 0.24), collide=False)                 # its label
    m.box("wood", (-w + 0.03, -d + 0.03, 0.2), (w - 0.03, d - 0.03, 0.24), tile=0.4, collide=False)
    for k in range(18):
        x = -0.31 + 0.077 * (k % 9)
        y = -0.12 + 0.12 * (k // 9) + 0.03 * hash01(k, 151, SEED)
        m.cylinder("brass", 0.016, 0.24, 0.30 + 0.02 * hash01(k, 152, SEED), mk.Transform(at=(x, y, 0.0)), segments=6,
                   radius_top=0.010, collide=False)
    return m


def kit():
    """A first-aid kit beside an ammunition box: a white case on a stool, its
    lid open against the box's, bandages rolled in it."""
    m = mk.Mesh()
    m.merge_collision_box((0.5, -0.2, 0.0), (0.95, 0.2, 0.62))
    for x in (0.52, 0.89):
        for y in (-0.16, 0.12):
            m.box("deadwood", (x, y, 0.0), (x + 0.04, y + 0.04, 0.42), tile=0.4, collide=False)
    m.box("wood", (0.5, -0.18, 0.42), (0.95, 0.18, 0.45), tile=0.4, collide=False)
    m.box("sheet", (0.53, -0.13, 0.45), (0.92, 0.13, 0.60), tile=0.5, collide=False)
    m.box("sheet", (0.53, 0.13, 0.58), (0.92, 0.16, 0.86), tile=0.5, collide=False)
    m.box("paint", (0.70, 0.125, 0.66), (0.75, 0.131, 0.80), collide=False)
    m.box("paint", (0.655, 0.125, 0.705), (0.795, 0.131, 0.755), collide=False)
    for k in range(4):
        m.cylinder("sheet", 0.035, 0.0, 0.09, mk.Transform(at=(0.585 + 0.09 * k, -0.02, 0.60)), segments=8, collide=False)
    return m


def _blot(m, mat, cx, cy, r, seed, z=0.012, points=16, uneven=0.45):
    """A flat, uneven blot facing up."""
    ring = []
    for k in range(points):
        a = 2 * mk.PI * k / points
        rr = r * (1.0 - uneven * hash01(k, seed, SEED))
        ring.append((cx + rr * mk.dcos(a), cy + rr * mk.dsin(a), z))
    pts = [(cx, cy, z + 0.004)] + ring
    for k in range(points):
        a, b, c = pts[0], pts[1 + k], pts[1 + (k + 1) % points]
        m.tri(mat, a, b, c, [(q[0], q[1] + q[2]) for q in (a, b, c)], collide=False)


def blood():
    """A pool on the ground, with what fell round it."""
    m = mk.Mesh()
    m.merge_collision_box((-0.05, -0.05, -1.2), (0.05, 0.05, -1.1))
    _blot(m, "blood", 0.0, 0.0, 0.62, 161)
    _blot(m, "blood", 0.42, 0.30, 0.36, 162, z=0.010)
    for k in range(9):
        a = 2 * mk.PI * hash01(k, 163, SEED)
        d = 0.7 + 0.6 * hash01(k, 164, SEED)
        _blot(m, "blood", d * mk.dcos(a), d * mk.dsin(a), 0.05 + 0.07 * hash01(k, 165, SEED), 170 + k, z=0.009, points=8)
    return m


def sheet():
    """One of the dead under a sheet: a body's length along local +Y, the
    cloth drawn over the head, the chest and the feet, stained."""
    m = mk.Mesh()
    m.merge_collision_box((-0.05, -0.05, -1.2), (0.05, 0.05, -1.1))
    nx, ny = 10, 22

    def h(u, v):
        """Height at u across (-1 to 1) and v along (0 feet to 1 head)."""
        body = 0.11 + 0.10 * _bump(v, 0.60, 0.20) + 0.09 * _bump(v, 0.93, 0.05) + 0.07 * _bump(v, 0.03, 0.05)
        side = max(0.0, 1.0 - (abs(u) / 0.86) ** 3)
        fold = 0.012 * hash01(int(v * 40), int(u * 9 + 20), SEED)
        return 0.012 + body * side + fold

    def at(i, j):
        u, v = 2.0 * i / nx - 1.0, j / ny
        wide = 0.40 + 0.03 * hash01(j, 201 + (i == 0), SEED)
        return (u * wide, (v - 0.5) * 1.95, h(u, v) if 0 < i < nx and 0 < j < ny else 0.006)

    for i in range(nx):
        for j in range(ny):
            a, b, c, d = at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)
            u, v = 2.0 * (i + 0.5) / nx - 1.0, (j + 0.5) / ny
            red = (u - 0.15) ** 2 / 0.20 + (v - 0.62) ** 2 / 0.012 < 0.75 + 0.5 * hash01(i * 31 + j, 211, SEED)
            mat = "blood" if red else "sheet"
            for tri in ((a, b, c), (a, c, d)):
                m.tri(mat, *tri, [(q[0] * 1.5, q[1] * 1.5) for q in tri], collide=False)
    return m


def _bump(x, at, width):
    """A hill of height 1 at `at`, from arithmetic alone."""
    t = (x - at) / width
    return 1.0 / (1.0 + t * t) ** 2


def material_rgb(mat, u, v):
    """The quarter's own textures: dried blood, linen and a woollen blanket."""
    s = SEED + 300 + 17 * OWN_MATERIALS.index(mat)
    base = fbm(u * 6.0, v * 6.0, s, 4, period=6) * 0.5 + 0.5
    if mat == "blood":
        return 0.20 + 0.16 * base, 0.016 + 0.02 * base, 0.014 + 0.014 * base
    weave = 0.5 + 0.5 * (((int(u * 128) + int(v * 128)) % 2) - 0.5)
    if mat == "sheet":
        g = 0.52 + 0.14 * base + 0.05 * weave
        return g, g * 0.97, g * 0.90
    stripe = 0.6 if int(v * 8) % 4 == 0 else 1.0
    g = (0.20 + 0.08 * base + 0.06 * weave) * stripe
    return g * 1.05, g * 0.92, g * 0.80


def tex_path(mat):
    return f"textures/datum/breach_{mat}.png"


def textures(png, size=128):
    out = {}
    for mat in OWN_MATERIALS:
        rows = [b"".join(bytes(max(0, min(255, int(c * 255))) for c in material_rgb(mat, px / size, py / size))
                         for px in range(size)) for py in range(size)]
        out[tex_path(mat)] = png(size, size, rows)
    return out


MESHES = {"ds_br_hall": hall, "ds_br_house": house, "ds_br_fence": fence, "ds_br_fallen": fallen,
          "ds_br_chalk": chalk, "ds_br_bridge": bridge, "ds_br_lamppost": lamppost, "ds_br_lantern": lantern, "ds_br_cart": cart,
          "ds_br_beacon": beacon, "ds_br_ammo": ammo, "ds_br_kit": kit, "ds_br_blood": blood, "ds_br_sheet": sheet}


def model_path(model_id):
    return f"datum/{model_id}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    mats.update({m: tex_path(m) for m in OWN_MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_breach.py")
            for mid, build in MESHES.items()}
