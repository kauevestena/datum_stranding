"""No creature starts or turns inside something solid, nothing is solid by
accident, and the Surveyor goes upright through every gap of a hiding place.

Every node of every patrol (`layout.patrols` of the missions' fixtures) must
have CLEAR_M of free ground around it (LARGE's own for its kinds), at a creature's height, on the ground as
it is built (content/datum.omwaddon with the collision shapes of its meshes).
The engine walks a creature round what stands on its way, but one put down
inside a wall never leaves it (specs/openmw.md, C7.4).

The engine stops an actor at every triangle of a mesh that has no `collision`
node. So whatever stands on the ground has one, except the meshes of WHOLE,
which are meant to be solid all over.

A shelter (`layout.hides`) stands level on ground that is not. Under the head of
each gap there must be HEAD_ROOM_M over the highest ground that the Surveyor's
box, 1.98 m tall, stands on while it passes.

Usage: python3 tools/check_patrols.py
"""
import glob
import json
import math
import os
import re
import struct
import sys

import esm3
import gen_hides as H
import gen_valley as V

ROOT = V.ROOT
CLEAR_M = 1.0                 # the largest walker's box is a metre wide
LOW_M, HIGH_M = 0.35, 1.9     # what is lower is stepped over, what is higher walked under
# The Rhinoceros Bug (specs/sawmill.md) is wider and taller than the rest: the
# free ground round its nodes and its sleeping place, and what it walks under.
LARGE = {"rhinoceros-bug": (1.6, 3.5)}
FAR_M = 40.0                  # no mesh reaches farther from its place
ORIGINS = {"tutorial": V.HOME_ORIGIN, "relay": V.ORIGIN, "quarry": V.QUARRY_ORIGIN, "flats": V.FLATS_ORIGIN,
           "watchpost": V.WATCHPOST_ORIGIN, "orchard": V.ORCHARD_ORIGIN, "station": V.STATION_ORIGIN,
           "boundary": V.BOUNDARY_ORIGIN, "breach": V.BREACH_ORIGIN, "divide": V.DIVIDE_ORIGIN, "sawmill": V.SAWMILL_ORIGIN}
HEAD_ROOM_M = 2.1
FULL = "<6f"
WHOLE = {"ds_bd_hedge", "ds_bd_hole", "ds_br_chalk", "ds_br_fallen", "ds_field_book", "ds_logger", "ds_memorial",
         "ds_notice", "ds_or_fence", "ds_or_fence_down"}


def shape(path):
    """The triangles a mesh stops an actor with, in engine units: those of its
    `collision` node, or all it has."""
    with open(path, encoding="utf-8") as f:
        t = f.read()
    m = re.search(r'<node id="collision".*?url="#([^"]+)"', t, re.S)
    out = []
    for gid, body in re.findall(r'<geometry id="([^"]+)"[^>]*>(.*?)</geometry>', t, re.S):
        if m and gid != m.group(1):
            continue
        arrays = {i: [float(x) for x in v.split()] for i, v in re.findall(r'<float_array id="([^"]+)"[^>]*>([^<]*)<', body)}
        sources = {i: a for i, a in re.findall(r'<source id="([^"]+)">\s*<float_array id="([^"]+)"', body)}
        at = arrays[sources[re.search(r'semantic="POSITION" source="#([^"]+)"', body).group(1)]]
        for tri in re.findall(r"<triangles.*?</triangles>", body, re.S):
            stride = 1 + max(int(o) for o in re.findall(r'offset="(\d+)"', tri))
            first = int(re.search(r'semantic="VERTEX"[^>]*offset="(\d+)"', tri).group(1))
            index = [int(x) for x in re.search(r"<p>([^<]*)</p>", tri).group(1).split()][first::stride]
            points = [tuple(at[3 * i:3 * i + 3]) for i in index]
            out += [points[k:k + 3] for k in range(0, len(points), 3)]
    return out


def placed(addon):
    """What stands on the ground: (mesh, position, rotation, scale)."""
    models, refs = {}, []
    for name, _, subs in esm3.read_records(addon):
        if name in ("STAT", "ACTI"):
            d = dict(subs)
            models[d["NAME"].rstrip(b"\0").decode()] = d["MODL"].rstrip(b"\0").decode().replace("\\", "/")
        elif name == "CELL":
            if struct.unpack("<I", next(d for tag, d in subs if tag == "DATA")[:4])[0] & 1:
                continue
            ref = None
            for tag, data in subs:
                if tag == "FRMR":
                    ref = {"scale": 1.0}
                    refs.append(ref)
                elif ref is not None and tag == "NAME":
                    ref["id"] = data.rstrip(b"\0").decode()
                elif ref is not None and tag == "XSCL":
                    ref["scale"] = struct.unpack("<f", data)[0]
                elif ref is not None and tag == "DATA":
                    ref["at"] = struct.unpack(FULL, data)
    return [(r["id"], models[r["id"]], r["at"][:3], r["at"][3:], r["scale"]) for r in refs if r["id"] in models]


def turned(p, rot, scale):
    """As the engine turns a static: about x, then y, then z, clockwise."""
    x, y, z = (c * scale for c in p)
    for (a, b), angle in (((1, 2), rot[0]), ((2, 0), rot[1]), ((0, 1), rot[2])):
        v = [x, y, z]
        c, s = math.cos(-angle), math.sin(-angle)
        v[a], v[b] = v[a] * c - v[b] * s, v[a] * s + v[b] * c
        x, y, z = v
    return x, y, z


def clipped(poly, low, high):
    for sign, limit in ((1, low), (-1, -high)):
        out = []
        for i, p in enumerate(poly):
            q = poly[i - 1]
            a, b = sign * q[2] - limit, sign * p[2] - limit
            if (a < 0) != (b < 0):
                k = a / (a - b)
                out.append(tuple(q[j] + (p[j] - q[j]) * k for j in range(3)))
            if b >= 0:
                out.append(p)
        poly = out
    return poly


def distance(poly):
    """From the origin to a polygon seen from above."""
    inside, best = [], math.inf
    for i, p in enumerate(poly):
        q = poly[i - 1]
        dx, dy = p[0] - q[0], p[1] - q[1]
        n = dx * dx + dy * dy
        k = 0.0 if n == 0 else min(max(-(q[0] * dx + q[1] * dy) / n, 0.0), 1.0)
        best = min(best, math.hypot(q[0] + dx * k, q[1] + dy * k))
        inside.append(q[0] * dy - q[1] * dx)
    if len(poly) > 2 and (min(inside) > 0 or max(inside) < 0):
        return 0.0
    return best


def closest(points, statics, shapes):
    """For each (name, x, y, z, height) in units, the nearest solid thing: (metres, id)."""
    u = V.UNITS_PER_METRE
    for name, x, y, z, high in points:
        best = (math.inf, None)
        for sid, model, at, rot, scale in statics:
            if math.hypot(at[0] - x, at[1] - y) > FAR_M * u:
                continue
            if model not in shapes:
                shapes[model] = shape(os.path.join(ROOT, "content", "meshes", model))
            for tri in shapes[model]:
                w = [tuple(a + b for a, b in zip(turned(p, rot, scale), at)) for p in tri]
                w = [(p[0] - x, p[1] - y, p[2] - z) for p in w]
                if min(math.hypot(p[0], p[1]) for p in w) > 30 * u:
                    continue
                poly = clipped(w, LOW_M * u, high)
                if poly:
                    d = distance(poly) / u
                    if d < best[0]:
                        best = (d, sid)
        yield name, best


def head_room(hide, origin, statics, lands):
    """The least height under the head of either gap, over the ground there."""
    c, s = {0: (1, 0), 90: (0, 1), 180: (-1, 0), 270: (0, -1)}[hide["yawDeg"]]
    e0, n0, _ = hide["positionM"]
    x0, y0 = origin[0] + e0 * V.UNITS_PER_METRE, origin[1] + n0 * V.UNITS_PER_METRE
    foot = next(at[2] for sid, _, at, _, _ in statics
                if sid == H.MODELS[hide["model"]] and math.hypot(at[0] - x0, at[1] - y0) < V.UNITS_PER_METRE)
    least = math.inf
    for side in (-1, 1):
        for i in range(-9, 10):
            for across in (-H.GAP / 2, 0, H.GAP / 2):
                x, y = side * (H.L - H.WALL / 2) + i * 0.05, side * H.ASIDE + across
                ground = V.terrain_height_m(lands, e0 + x * c + y * s, n0 - x * s + y * c, origin)
                least = min(least, H.HEAD - (ground - (foot - origin[2]) / V.UNITS_PER_METRE))
    return least


def main():
    with open(os.path.join(ROOT, "content", "datum.omwaddon"), "rb") as f:
        addon = f.read()
    statics, lands, shapes = placed(addon), V.land_heights(addon), {}
    bad, count, low, hides = [], 0, [], 0
    for path in sorted(glob.glob(os.path.join(ROOT, "specs", "fixtures", "*.json"))):
        with open(path, encoding="utf-8") as f:
            fx = json.load(f)
        patrols = fx.get("layout", {}).get("patrols") if isinstance(fx.get("layout"), dict) else None
        if not patrols:
            continue
        name = os.path.basename(path)[:-5]
        origin = next(o for k, o in ORIGINS.items() if name.startswith(k))
        for hide in fx["layout"].get("hides", []):
            hides += 1
            room = head_room(hide, origin, statics, lands)
            if room < HEAD_ROOM_M:
                low.append(f"{name} {hide['id']}: {room:.2f} m under the head of a gap")
        points, clear = [], {}
        for p in patrols:
            room, high = LARGE.get(p.get("species"), (CLEAR_M, HIGH_M))
            for i, n in enumerate(p["nodesM"] + ([p["asleepM"]] if "asleepM" in p else [])):
                e, m = n[0], n[1]
                who = f"{name} {p['id']} node {i + 1} ({e:g}, {m:g})"
                clear[who] = room
                points.append((who, origin[0] + e * V.UNITS_PER_METRE, origin[1] + m * V.UNITS_PER_METRE,
                               origin[2] + V.terrain_height_m(lands, e, m, origin) * V.UNITS_PER_METRE, high * V.UNITS_PER_METRE))
        for who, (d, sid) in closest(points, statics, shapes):
            count += 1
            if d < clear[who]:
                bad.append(f"{who}: {d:.2f} m from {sid}")
    meshes = {os.path.basename(model)[:-4]: model for _, model, *_ in statics}
    solid = []
    for name, model in sorted(meshes.items()):
        with open(os.path.join(ROOT, "content", "meshes", model), encoding="utf-8") as f:
            if ('<node id="collision"' not in f.read()) != (name in WHOLE):
                solid.append(f"{name}: " + ("has a collision node and is in WHOLE" if name in WHOLE else
                                            "solid all over, with no collision node (Mesh.passable, or WHOLE)"))
    for line in bad + solid + low:
        print("check_patrols:", line)
    print(f"check_patrols: {count} patrol nodes, {len(bad)} with less free ground than their kind needs; "
          f"{len(meshes)} meshes on the ground, {len(solid)} solid by accident; "
          f"{hides} shelters, {len(low)} with a gap lower than {HEAD_ROOM_M:g} m")
    return 1 if bad or solid or low else 0


if __name__ == "__main__":
    sys.exit(main())
