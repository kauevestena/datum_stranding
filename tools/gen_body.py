"""The two surveyors' bodies (asset pipeline A03, protagonist choice M5.2).

Both surveyors share one skeleton and animation set (specs/world-and-story.md
#characters). The template's player body (Example Suite game template,
BasicPlayerBody.dae, CC0 1.0) is a bare blue mannequin, a single skinned mesh
on that skeleton. This generator derives both surveyors from it, so they bind
to the same bones:

- field clothes: the atlas is repainted by body region, each triangle's
  region taken from its vertices' bone weights (skin on the head, neck and
  hands; a shirt over the torso and arms; trousers; boots), keeping the
  template's shading within each region;
- hair: a shell over the scalp on the scalp's own weights, short for the
  first surveyor, longer with a bun at the nape for the second, textured from
  a patch of the atlas the body's UVs do not use;
- the second surveyor's torso is reshaped by height band (narrower shoulders
  and waist, wider hips); her arms and legs follow the band they hang from,
  blended by the vertices' own weights.

Nothing else changes: joints, inverse bind matrices, the body's skin weights
and triangles are the template's. The game shows each body as a clothing body
part over the template's skin (scripts/datum/protagonist.lua, records in
tools/gen_valley.py), so the template's race and NPC records are untouched.

Usage: python3 tools/gen_body.py SUITE [--sheet PNG]
  SUITE  the Example Suite folder (the one holding game_template/)
  --sheet also renders front, side and back views of both
Writes content/meshes/datum/ds_surveyor_{a,b}.dae and
content/textures/datum/surveyor_{a,b}.png; run tools/check_assets.py after.
"""
import argparse
import math
import os
import re
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE_MESH = "game_template/data/meshes/BasicPlayerBody.dae"
TEMPLATE_TEX = "game_template/data/textures/BasicPlayer.dds"

# Joint indices in the template's skin (its Name_array order).
ROOT_JOINT, PELVIS, SPINE, SPINE1, SPINE2, NECK, HEAD, HEAD_END = 0, 1, 2, 3, 4, 5, 6, 7
R_ARM = range(8, 33)    # right clavicle to forearm twist
L_ARM = range(34, 59)
R_LEG = range(60, 69)   # thigh to toe, and the groin helper
L_LEG = range(69, 77)
TORSO = (PELVIS, SPINE, SPINE1, SPINE2)
# Regions for the clothes, by joint.
R_HAND, L_HAND = range(13, 32), range(39, 58)
FEET = tuple(range(64, 68)) + tuple(range(73, 77))
SKIN = (NECK, HEAD, HEAD_END, 33) + tuple(R_HAND) + tuple(L_HAND)
TROUSERS = (ROOT_JOINT, PELVIS, 60, 61, 62, 63, 68, 69, 70, 71, 72)
REGIONS = ("skin", "shirt", "trousers", "boots")

# Lateral (x) scale of the second surveyor's torso by height (z, template
# units; the feet at 0, the crown at 134): wider hips, narrower waist and shoulders.
TORSO_X = [(60.0, 1.06), (72.0, 1.09), (82.0, 1.04), (92.0, 0.88), (102.0, 0.93), (112.0, 0.91), (118.0, 0.96)]
# Depth (y) scale: a slightly slimmer waist.
TORSO_Y = [(80.0, 1.0), (92.0, 0.94), (102.0, 1.0)]
SHOULDER_Z, SHOULDER_X = 112.0, 17.0   # where the arms hang from, and its half width
HIP_Z, HIP_X, KNEE_Z = 72.0, 9.0, 40.0

# The hair's patch of the atlas (pixels, 1024 square), unused by the body.
HAIR_PATCH = (880, 560, 990, 690)
HAIR_LIFT = 0.55        # the shell's offset off the scalp along the normal

# The two surveyors. cut: see hair_region. Colours are sRGB at the template's
# mid shading.
LOOKS = {
    "a": dict(reshape=False, cut=(128.5, 122.5, 0.5, 125.5, 4.0), bun=None, hair=(34, 28, 24),
              skin=(158, 112, 84), shirt=(146, 132, 96), trousers=(70, 74, 56), boots=(54, 42, 32)),
    "b": dict(reshape=True, cut=(127.5, 119.0, 2.5, 123.5, 6.5), bun=((0.0, -6.6, 121.0), (3.4, 2.6, 3.2)),
              hair=(46, 32, 24), skin=(172, 122, 92), shirt=(48, 96, 98), trousers=(74, 66, 60),
              boots=(54, 42, 32)),
}


def out_paths(key):
    return (os.path.join(ROOT, "content", "meshes", "datum", "ds_surveyor_%s.dae" % key),
            os.path.join(ROOT, "content", "textures", "datum", "surveyor_%s.png" % key),
            "textures/datum/surveyor_%s.png" % key)


def interp(table, z):
    if z <= table[0][0]:
        return table[0][1]
    for (z0, a), (z1, b) in zip(table, table[1:]):
        if z <= z1:
            t = (z - z0) / (z1 - z0)
            t = t * t * (3 - 2 * t)
            return a + (b - a) * t
    return table[-1][1]


def floats(text, array_id):
    m = re.search(r'id="%s" count="\d+">([^<]*)<' % re.escape(array_id), text)
    return [float(x) for x in m.group(1).split()]


def ints(text, tag):
    m = re.search(r"<%s>([^<]*)</%s>" % (tag, tag), text)
    return [int(x) for x in m.group(1).split()]


class Body:
    def __init__(self, text):
        self.pos = floats(text, "id-mesh-85-positions-array")
        self.nrm = floats(text, "id-mesh-85-normals-array")
        self.uv = floats(text, "id-mesh-85-texcoord-0-array")
        self.weights = floats(text, "id-controller-87-skin_weights-array")
        self.vcount = ints(text, "vcount")
        self.v = ints(text, "v")
        self.p = ints(text, "p")
        self.n = len(self.pos) // 3
        # Per vertex: {joint: weight}.
        self.skin = []
        k = 0
        for c in self.vcount:
            d = {}
            for _ in range(c):
                j, w = self.v[k], self.weights[self.v[k + 1]]
                d[j] = d.get(j, 0.0) + w
                k += 2
            self.skin.append(d)

    def vertex(self, i):
        return self.pos[3 * i], self.pos[3 * i + 1], self.pos[3 * i + 2]

    def normal(self, i):
        return self.nrm[3 * i], self.nrm[3 * i + 1], self.nrm[3 * i + 2]


def share(skin, joints):
    return sum(w for j, w in skin.items() if j in joints)


def reshape(body):
    """New positions: the torso scaled by band, limbs moved with their root."""
    arm_dx = (interp(TORSO_X, SHOULDER_Z) - 1.0) * SHOULDER_X
    hip_dx = (interp(TORSO_X, HIP_Z) - 1.0) * HIP_X
    out = []
    for i in range(body.n):
        x, y, z = body.vertex(i)
        s = body.skin[i]
        wt = share(s, TORSO)
        wa = share(s, R_ARM) + share(s, L_ARM)
        wl = share(s, R_LEG) + share(s, L_LEG)
        side = 1.0 if x >= 0 else -1.0
        dx = wt * x * (interp(TORSO_X, z) - 1.0)
        dy = wt * y * (interp(TORSO_Y, z) - 1.0)
        dx += wa * side * arm_dx
        # The legs part at the hips and meet the template again at the knee.
        k = max(0.0, min(1.0, (z - KNEE_Z) / (HIP_Z - KNEE_Z)))
        dx += wl * side * hip_dx * (0.35 + 0.65 * k)
        out.append((x + dx, y + dy, z))
    return out


def hair_region(cut, x, y, z):
    """Whether the hair covers the scalp at a point: the crown, the back down
    to the cut's nape height and the sides above the ears. cut: (crown z,
    nape z, nape front y, side z, side front y)."""
    crown, nape, nape_y, side, side_y = cut
    if z >= crown:
        return True
    if z >= nape and y <= nape_y:
        return True
    return z >= side and y <= side_y and abs(x) >= 4.5


def hair(body, pos, look):
    """Hair vertices (position, normal, uv, skin) and triangles, indices from
    body.n. The shell follows the scalp's own weights; the bun the head's."""
    u0, v0, u1, v1 = HAIR_PATCH
    def uv_at(a, b):   # a, b in 0..1 inside the patch
        u = (u0 + 8 + a * (u1 - u0 - 16)) / 1024.0
        v = 1.0 - (v0 + 8 + b * (v1 - v0 - 16)) / 1024.0
        return u, v
    head = set(i for i in range(body.n)
                if share(body.skin[i], (HEAD, HEAD_END)) > 0.95 * sum(body.skin[i].values()))
    verts, tris, remap = [], [], {}
    for t in range(0, len(body.p), 3):
        tri = body.p[t:t + 3]
        if not all(i in head and hair_region(look["cut"], *pos[i]) for i in tri):
            continue
        out = []
        for i in tri:
            if i not in remap:
                x, y, z = pos[i]
                nx, ny, nz = body.normal(i)
                p = (x + nx * HAIR_LIFT, y + ny * HAIR_LIFT, z + nz * HAIR_LIFT)
                remap[i] = body.n + len(verts)
                verts.append((p, (nx, ny, nz), uv_at((x + 10.0) / 20.0, (z - 115.0) / 20.0), body.skin[i]))
            out.append(remap[i])
        tris.append(out)
    if not look["bun"]:
        return verts, tris
    # The bun: a squashed sphere at the nape, outward normals.
    (cx, cy, cz), (rx, ry, rz) = look["bun"]
    rings, segs = 7, 12
    base = body.n + len(verts)
    for r in range(rings + 1):
        th = math.pi * r / rings
        for s in range(segs):
            ph = 2 * math.pi * s / segs
            ux, uy, uz = math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), math.cos(th)
            nx, ny, nz = ux / rx, uy / ry, uz / rz
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            verts.append(((cx + rx * ux, cy + ry * uy, cz + rz * uz), (nx / ln, ny / ln, nz / ln),
                          uv_at(s / segs, r / rings), {HEAD: 1.0}))
    for r in range(rings):
        for s in range(segs):
            a = base + r * segs + s
            b = base + r * segs + (s + 1) % segs
            c = a + segs
            d = b + segs
            tris += [[a, c, b], [b, c, d]]
    return verts, tris


def fmt(values):
    return " ".join("%.6f" % v for v in values)


def write_mesh(text, body, pos, hverts, htris, tex_ref):
    allpos = [c for p in pos for c in p] + [c for v in hverts for c in v[0]]
    allnrm = body.nrm + [c for v in hverts for c in v[1]]
    alluv = body.uv + [c for v in hverts for c in v[2]]
    n = body.n + len(hverts)
    weights, vcount, v = list(body.weights), list(body.vcount), list(body.v)
    for hv in hverts:
        vcount.append(len(hv[3]))
        for j, w in sorted(hv[3].items()):
            v += [j, len(weights)]
            weights.append(w)
    p = body.p + [i for t in htris for i in t]
    ntri = len(p) // 3

    def put_array(t, array_id, values, count):
        return re.sub(r'(id="%s" count=")\d+(">)[^<]*(<)' % re.escape(array_id),
                      lambda m: m.group(1) + str(count) + m.group(2) + " " + values + " " + m.group(3), t)

    t = text
    t = put_array(t, "id-mesh-85-positions-array", fmt(allpos), 3 * n)
    t = put_array(t, "id-mesh-85-normals-array", fmt(allnrm), 3 * n)
    t = put_array(t, "id-mesh-85-texcoord-0-array", fmt(alluv), 2 * n)
    t = put_array(t, "id-controller-87-skin_weights-array", fmt(weights), len(weights))
    t = re.sub(r'(<accessor source="#id-mesh-85-(?:positions|normals|texcoord-0)-array" count=")\d+',
               lambda m: m.group(1) + str(n), t)
    t = re.sub(r'(<accessor source="#id-controller-87-skin_weights-array" count=")\d+',
               lambda m: m.group(1) + str(len(weights)), t)
    t = re.sub(r'<triangles count="\d+"', '<triangles count="%d"' % ntri, t)
    t = re.sub(r'<vertex_weights count="\d+"', '<vertex_weights count="%d"' % n, t)
    t = re.sub(r"<p>[^<]*</p>", "<p> %s </p>" % " ".join(map(str, p)), t)
    t = re.sub(r"<vcount>[^<]*</vcount>", "<vcount> %s </vcount>" % " ".join(map(str, vcount)), t)
    t = re.sub(r"<v>[^<]*</v>", "<v> %s </v>" % " ".join(map(str, v)), t)
    t = t.replace('name="BasicPlayer.dds"', 'name="%s"' % os.path.basename(tex_ref))
    t = t.replace("<init_from>textures/BasicPlayer.dds</init_from>", "<init_from>%s</init_from>" % tex_ref)
    t = re.sub(r"<author>[^<]*</author>", "<author>Datum Stranding contributors (tools/gen_body.py), "
               "from the Example Suite game template's BasicPlayerBody.dae (CC0 1.0)</author>", t)
    t = re.sub(r"<authoring_tool>[^<]*</authoring_tool>", "<authoring_tool>tools/gen_body.py</authoring_tool>", t)
    t = re.sub(r"<(created|modified)>[^<]*</", r"<\1>2026-12-13T00:00:00Z</", t)
    return t, n, ntri


def region_of(skin):
    w = {r: 0.0 for r in REGIONS}
    for j, x in skin.items():
        if j in SKIN:
            w["skin"] += x
        elif j in FEET:
            w["boots"] += x
        elif j in TROUSERS:
            w["trousers"] += x
        else:
            w["shirt"] += x
    return w


def triangle_regions(body):
    out = []
    for t in range(0, len(body.p), 3):
        w = {r: 0.0 for r in REGIONS}
        for i in body.p[t:t + 3]:
            for r, x in region_of(body.skin[i]).items():
                w[r] += x
        out.append(max(REGIONS, key=lambda r: (w[r], -REGIONS.index(r))))
    return out


def write_texture(src, body, look):
    """The atlas repainted by region: each region's colour, shaded by the
    template's luminance about that region's median, so its folds and
    highlights stay and its islands match."""
    shade_src = Image.open(src).convert("L")
    assert shade_src.size == (1024, 1024), shade_src.size
    size = shade_src.size
    # The region of every atlas pixel a triangle covers (index + 1; 0 unused),
    # painted with a small outline so seams do not show the background.
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    regions = triangle_regions(body)
    for k, r in enumerate(regions):
        tri = body.p[3 * k:3 * k + 3]
        poly = [(body.uv[2 * i] * size[0], (1.0 - body.uv[2 * i + 1]) * size[1]) for i in tri]
        d.polygon(poly, fill=REGIONS.index(r) + 1, outline=REGIONS.index(r) + 1, width=3)
    m, s = mask.load(), shade_src.load()
    hist = {r: [] for r in range(1, len(REGIONS) + 1)}
    for y in range(0, size[1], 2):
        for x in range(0, size[0], 2):
            if m[x, y]:
                hist[m[x, y]].append(s[x, y])
    median = {r: (sorted(v)[len(v) // 2] if v else 128) for r, v in hist.items()}
    out = Image.new("RGB", size, (0, 0, 0))
    q = out.load()
    colour = {k + 1: look[r] for k, r in enumerate(REGIONS)}
    for y in range(size[1]):
        for x in range(size[0]):
            r = m[x, y]
            if not r:
                continue
            k = max(0.55, min(1.2, 1.0 + 1.1 * (s[x, y] - median[r]) / 255.0))
            q[x, y] = tuple(min(255, int(round(c * k))) for c in colour[r])
    d = ImageDraw.Draw(out)
    u0, v0, u1, v1 = HAIR_PATCH
    hair = look["hair"]
    d.rectangle((u0, v0, u1, v1), fill=hair)
    for i in range(u0, u1 + 1, 3):     # strands
        shade = 10 if (i * 7) % 5 < 2 else -8
        d.line((i, v0, i + 6, v1), fill=tuple(max(0, c + shade) for c in hair))
    return out, regions


def render_sheet(rows, path):
    """Flat-shaded orthographic front, side and back views, one row per body,
    painter's order (the hair, a lift off the scalp, after the scalp under it)."""
    W, H, S = 300, 420, 2.9
    sheet = Image.new("RGB", (W * 3, H * len(rows)), (34, 36, 32))
    d = ImageDraw.Draw(sheet)
    # (screen right, toward the viewer) per view; z is up. The front is +y.
    views = [((-1, 0, 0), (0, 1, 0)), ((0, 1, 0), (1, 0, 0)), ((1, 0, 0), (0, -1, 0))]
    dot = lambda a, b: a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
    for row, (pos, tris, colours, first_hair) in enumerate(rows):
        for k, (right, toward) in enumerate(views):
            faces = []
            for t, c in zip(tris, colours):
                bias = HAIR_LIFT * 3 if t[0] >= first_hair else 0.0
                a, b, e = (pos[i] for i in t)
                u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
                v = (e[0] - a[0], e[1] - a[1], e[2] - a[2])
                n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
                ln = math.sqrt(dot(n, n)) or 1.0
                facing = dot(n, toward) / ln
                if facing <= 0:
                    continue
                shade = 0.4 + 0.45 * facing + 0.15 * max(0.0, n[2] / ln)
                poly = [(W * k + W / 2 + S * dot(p, right), H * (row + 1) - 20 - S * p[2]) for p in (a, b, e)]
                faces.append((sum(dot(p, toward) for p in (a, b, e)) + bias, poly,
                              tuple(int(ch * shade) for ch in c)))
            faces.sort(key=lambda f: f[0])
            for _, poly, col in faces:
                d.polygon(poly, fill=col)
    sheet.save(path)


def build(text, tex_src, key):
    look = LOOKS[key]
    body = Body(text)
    pos = reshape(body) if look["reshape"] else [body.vertex(i) for i in range(body.n)]
    hverts, htris = hair(body, pos, look)
    mesh_out, tex_out, tex_ref = out_paths(key)
    mesh, n, ntri = write_mesh(text, body, pos, hverts, htris, tex_ref)
    with open(mesh_out, "w", encoding="utf-8", newline="\n") as f:
        f.write(mesh)
    tex, regions = write_texture(tex_src, body, look)
    # Painted with the first row at v = 1, as the template's DDS reads; the
    # engine reads a PNG's first row at v = 0, so it is stored upside down.
    tex.transpose(Image.Transpose.FLIP_TOP_BOTTOM).save(tex_out, optimize=True)
    print("ds_surveyor_%s.dae: %d vertices (%d hair), %d triangles; surveyor_%s.png" % (key, n, len(hverts), ntri, key))
    tris = [body.p[i:i + 3] for i in range(0, len(body.p), 3)] + htris
    colours = [look[r] for r in regions] + [look["hair"]] * len(htris)
    return pos + [v[0] for v in hverts], tris, colours, body.n


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("suite")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    text = open(os.path.join(a.suite, TEMPLATE_MESH), encoding="utf-8").read()
    tex_src = os.path.join(a.suite, TEMPLATE_TEX)
    rows = [build(text, tex_src, key) for key in sorted(LOOKS)]
    if a.sheet:
        render_sheet(rows, a.sheet)


if __name__ == "__main__":
    sys.exit(main())
