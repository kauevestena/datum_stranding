#!/usr/bin/env python3
"""Generate the Relay Valley greybox from specs/fixtures/relay-01.json.

Writes COLLADA meshes to content/meshes/datum and the placement list to
content/scripts/datum/greybox.lua. Deterministic. Usage: tools/gen_greybox.py
"""
import json, math, pathlib, random

ROOT = pathlib.Path(__file__).resolve().parent.parent
D = json.loads((ROOT / "specs/fixtures/relay-01.json").read_text())
L = D["layout"]
U, CELL, SEG = 69.99125109, 8192.0, 32
OUT = ROOT / "content/meshes/datum"
COL = {"grass": (.36, .45, .24), "forest": (.17, .28, .15), "path": (.55, .45, .32), "refuge": (.80, .76, .45),
       "ring": (.60, .60, .34), "trunk": (.30, .20, .12), "leaf": (.13, .33, .14), "grey": (.5, .5, .52),
       "dark": (.25, .25, .27), "yellow": (.95, .80, .10), "red": (.8, .15, .1), "white": (.92, .92, .92)}

def dist(a, b): return math.hypot(a[0] - b[0], a[1] - b[1])

def lines():
    return [L[k] for k in ("roadM", "shelteredPathM", "weedCutPathM", "finalLegM", "repeaterPathM")]

def samples():
    out = []
    for ln in lines() + [L["ridgeM"]]:
        for a, b in zip(ln, ln[1:]):
            n = max(1, int(dist(a, b) / 5))
            out += [[a[k] + (b[k] - a[k]) * i / n for k in range(3)] for i in range(n + 1)]
    for p in L["patrols"]: out += p["nodesM"]
    return out + L["spawnNodesM"] + L["retreatNodesM"] + [t["centerM"] for t in L["trapSites"]]

SAMPLES = samples()
FLAT = [(p["markM"], 6) for p in D["points"]] + [(D["clearing"]["centerM"], 20), (D["spawnM"], 5),
       (D["repeaterM"], 6), (L["pumpHouse"]["centerM"], 4)]

def height(e, n):
    num = den = 0.0
    for s in SAMPLES:
        w = 1 / (dist(s, (e, n)) ** 2 + 4) ** 1.5
        num += w * s[2]; den += w
    z = num / den
    for c, r in FLAT:
        d = dist(c, (e, n))
        if d < 2 * r:
            t = min(1, max(0, (2 * r - d) / r)); t = t * t * (3 - 2 * t)
            z += (c[2] - z) * t
    return z

def seg_dist(p, a, b):
    vx, vy = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / (vx * vx + vy * vy or 1)))
    return dist(p, (a[0] + vx * t, a[1] + vy * t))

def path_dist(p): return min(seg_dist(p, a, b) for ln in lines() for a, b in zip(ln, ln[1:]))

def in_forest(p):
    xs = D["coverRegions"][0]["polygonEN"]
    return xs[0][0] <= p[0] <= xs[1][0] and xs[0][1] <= p[1] <= xs[2][1]

def kind(p):
    r = dist(p, D["clearing"]["centerM"])
    if r <= D["clearing"]["radiusM"]: return "refuge"
    if r <= D["clearing"]["penumbraRadiusM"]: return "ring"
    if path_dist(p) < 2.5: return "path"
    return "forest" if in_forest(p) else "grass"

def dae(name, verts, tris):
    """tris: {colour: [(i,j,k), ...]}; flat shaded."""
    pos, nor, groups = [], [], {}
    for c, ts in sorted(tris.items()):
        for t in ts:
            a, b, d = (verts[i] for i in t)
            u = [b[k] - a[k] for k in range(3)]; v = [d[k] - a[k] for k in range(3)]
            n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
            l = math.sqrt(sum(x * x for x in n)) or 1
            groups.setdefault(c, []).extend(range(len(pos), len(pos) + 3))
            pos += [a, b, d]; nor += [[x / l for x in n]] * 3
    def src(i, rows):
        return (f'<source id="{i}"><float_array id="{i}-a" count="{3*len(rows)}">' + " ".join(f"{x:.4g}" if abs(x) < 1 else f"{x:.2f}" for r in rows for x in r) +
                f'</float_array><technique_common><accessor source="#{i}-a" count="{len(rows)}" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>')
    fx = "".join(f'<effect id="fx-{c}"><profile_COMMON><technique sid="common"><lambert><ambient><color>{" ".join(map(str, COL[c]))} 1</color></ambient><diffuse><color>{" ".join(map(str, COL[c]))} 1</color></diffuse></lambert></technique></profile_COMMON></effect>' for c in groups)
    mt = "".join(f'<material id="m-{c}" name="m-{c}"><instance_effect url="#fx-{c}"/></material>' for c in groups)
    tr = "".join(f'<triangles count="{len(ix)//3}" material="s-{c}"><input semantic="VERTEX" source="#v" offset="0"/><p>{" ".join(map(str, ix))}</p></triangles>' for c, ix in groups.items())
    bd = "".join(f'<instance_material symbol="s-{c}" target="#m-{c}"/>' for c in groups)
    (OUT / f"{name}.dae").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1"><asset><created>2026-12-03T00:00:00</created><modified>2026-12-03T00:00:00</modified><unit meter="1.0" name="meter"/><up_axis>Z_UP</up_axis></asset>'
        f'<library_effects>{fx}</library_effects><library_materials>{mt}</library_materials><library_geometries><geometry id="g" name="{name}"><mesh>{src("p", pos)}{src("n", nor)}<vertices id="v"><input semantic="POSITION" source="#p"/><input semantic="NORMAL" source="#n"/></vertices>{tr}</mesh></geometry></library_geometries>'
        f'<library_visual_scenes><visual_scene id="s"><node id="{name}" name="{name}"><instance_geometry url="#g"><bind_material><technique_common>{bd}</technique_common></bind_material></instance_geometry></node></visual_scene></library_visual_scenes><scene><instance_visual_scene url="#s"/></scene></COLLADA>\n')

class Mesh:
    def __init__(s): s.v, s.t = [], {}
    def cone(s, c, x, y, z0, z1, r0, r1, n=8):
        b = len(s.v)
        for k in range(n):
            a = 2 * math.pi * k / n
            s.v += [(U * (x + r0 * math.cos(a)), U * (y + r0 * math.sin(a)), U * z0), (U * (x + r1 * math.cos(a)), U * (y + r1 * math.sin(a)), U * z1)]
        T = s.t.setdefault(c, [])
        for k in range(n):
            i, j = b + 2 * k, b + 2 * ((k + 1) % n)
            T += [(i, j, j + 1), (i, j + 1, i + 1)]
        for k in range(1, n - 1): T += [(b, b + 2 * k + 2, b + 2 * k), (b + 1, b + 2 * k + 1, b + 2 * k + 3)]
        return s
    def box(s, c, sx, sy, sz):
        b = len(s.v)
        s.v += [(U * x, U * y, U * z) for z in (0, sz) for x, y in ((-sx/2, -sy/2), (sx/2, -sy/2), (sx/2, sy/2), (-sx/2, sy/2))]
        s.t.setdefault(c, []).extend([tuple(b + i for i in f) for f in ((0,2,1),(0,3,2),(4,5,6),(4,6,7),(0,1,5),(0,5,4),(1,2,6),(1,6,5),(2,3,7),(2,7,6),(3,0,4),(3,4,7))])
        return s
    def save(s, name): dae(name, s.v, s.t)

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for f in OUT.glob("*.dae"): f.unlink()
    place = []
    def put(model, e, n, z=None):
        place.append((model, e, n, height(e, n) if z is None else z))
    for i in range(-1, 3):
        for j in range(-1, 3):
            v, t = [], {}
            for a in range(SEG + 1):
                for b in range(SEG + 1):
                    x, y = (a / SEG - .5) * CELL, (b / SEG - .5) * CELL
                    v.append((x, y, U * height((i * CELL + x) / U, (j * CELL + y) / U)))
            for a in range(SEG):
                for b in range(SEG):
                    q = a * (SEG + 1) + b; r = q + SEG + 1
                    for tri in ((q, r, r + 1), (q, r + 1, q + 1)):
                        c = [sum(v[k][m] for k in tri) / 3 for m in (0, 1)]
                        t.setdefault(kind(((i * CELL + c[0]) / U, (j * CELL + c[1]) / U)), []).append(tri)
            name = f"terrain_{i+1}_{j+1}"
            dae(name, v, t)
            put(name, i * CELL / U, j * CELL / U, 0)
    Mesh().cone("trunk", 0, 0, -1, 5.5, .25, .18, 6).cone("leaf", 0, 0, 5, 11, 1.9, .05, 7).save("tree")
    # Disc on the mark, pole 0.6 m to the north so a player can stand on it.
    Mesh().cone("yellow", 0, 0, 0, .03, .3, .3, 12).cone("white", 0, .6, -.3, 2.6, .04, .04, 6).cone("red", 0, .6, 2.6, 3.1, .2, .2, 8).save("mark")
    Mesh().cone("white", 0, 0, 0, .03, .5, .5, 16).cone("red", 0, 0, .03, .04, .12, .12, 8).save("benchmark")
    Mesh().cone("yellow", 0, .9, 0, 1.4, .25, .04, 3).cone("white", 0, .9, 1.4, 1.6, .15, .15, 10).save("base")
    Mesh().cone("grey", 0, 0, -1, 2, 3, 1.6, 9).save("rock")
    Mesh().cone("dark", 0, 0, -.5, 5, .15, .08, 6).save("mast")
    Mesh().cone("grey", 0, 0, -.5, 9, .4, .1, 4).save("repeater")
    h = L["pumpHouse"]["sizeM"]; Mesh().box("grey", *h).save("pumphouse")
    put("benchmark", *D["base"]["markM"])
    for p in D["points"]: put("mark", *p["markM"])
    put("rock", *L["rockM"]["centerM"][:2]); put("mast", *L["brokenMastM"][:2])
    put("repeater", *D["repeaterM"][:2]); put("pumphouse", *L["pumpHouse"]["centerM"])
    rng = random.Random(1009); trees = []
    keep = [p["markM"] for p in D["points"]] + [L["pumpHouse"]["centerM"]]
    for _ in range(4000):
        p = (rng.uniform(45, 170), rng.uniform(60, 140))
        if len(trees) >= 170: break
        if path_dist(p) < 4 or min(dist(p, k) for k in keep) < 8 or any(dist(p, q) < 4.5 for q in trees): continue
        trees.append(p); put("tree", *p)
    lua = ["-- Generated by tools/gen_greybox.py from specs/fixtures/relay-01.json. Do not edit.", "return {"]
    lua += [f'  {{ "{m}", {e:.4f}, {n:.4f}, {z:.4f} }},' for m, e, n, z in place]
    (ROOT / "content/scripts/datum/greybox.lua").write_text("\n".join(lua + ["}", ""]))
    print(f"{len(place)} objects, {len(trees)} trees")

main()
