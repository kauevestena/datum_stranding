"""Tiny procedural mesh kit and COLLADA 1.4.1 writer for the generated props.

Geometry is built in metres with Z up, then written in engine units, which is
what OpenMW 0.51.0 reads from COLLADA (the template's own meshes do the same).
A node named "collision" holds the collision shape and is not rendered.

Only arithmetic and square roots are used (sin and cos are evaluated here by
series), so the text output is identical on every IEEE-754 machine and CI can
compare it byte for byte.
"""

import math

PI = 3.14159265358979323846


def dsin(x):
    """Deterministic sine: range reduction then a Taylor series."""
    tau = 2.0 * PI
    x = x - tau * int(x / tau)
    if x > PI:
        x -= tau
    elif x < -PI:
        x += tau
    term, total, k = x, x, 1
    x2 = x * x
    while k < 30:
        term *= -x2 / ((2 * k) * (2 * k + 1))
        total += term
        k += 1
    return total


def dcos(x):
    return dsin(x + PI / 2.0)


def sqrt(x):
    return math.sqrt(x)  # correctly rounded IEEE-754, unlike pow


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def normalize(v):
    n = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    return (0.0, 0.0, 1.0) if n == 0 else (v[0] / n, v[1] / n, v[2] / n)


class Transform:
    """Yaw about Z (degrees, clockwise from north like a bearing), tilt about X, then translate."""

    def __init__(self, at=(0.0, 0.0, 0.0), yaw=0.0, tilt=0.0, roll=0.0):
        self.at = at
        a = -yaw * PI / 180.0
        self.cy, self.sy = dcos(a), dsin(a)
        t = tilt * PI / 180.0
        self.ct, self.st = dcos(t), dsin(t)
        r = roll * PI / 180.0
        self.cr, self.sr = dcos(r), dsin(r)

    def rot(self, p):
        x, y, z = p
        x, z = x * self.cr + z * self.sr, -x * self.sr + z * self.cr   # roll about Y
        y, z = y * self.ct - z * self.st, y * self.st + z * self.ct     # tilt about X
        x, y = x * self.cy - y * self.sy, x * self.sy + y * self.cy     # yaw about Z
        return (x, y, z)

    def __call__(self, p):
        x, y, z = self.rot(p)
        return (x + self.at[0], y + self.at[1], z + self.at[2])


IDENTITY = Transform()


class Mesh:
    """Flat-shaded triangles grouped by material. UVs are planar in metres / tile."""

    def __init__(self):
        self.groups = {}
        self.collision = []  # triangles (a, b, c) in metres

    def tri(self, mat, a, b, c, uv=None, collide=True):
        n = normalize(cross(sub(b, a), sub(c, a)))
        if uv is None:
            uv = planar_uv(n, (a, b, c), 1.0)
        self.groups.setdefault(mat, []).append(((a, b, c), n, uv))
        if collide:
            self.collision.append((a, b, c))

    def quad(self, mat, a, b, c, d, tile=1.0, collide=True):
        n = normalize(cross(sub(b, a), sub(c, a)))
        uv = planar_uv(n, (a, b, c, d), tile)
        self.tri(mat, a, b, c, (uv[0], uv[1], uv[2]), collide)
        self.tri(mat, a, c, d, (uv[0], uv[2], uv[3]), collide)

    def box(self, mat, lo, hi, tf=IDENTITY, tile=1.0, collide=True):
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        p = [tf((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        for f in faces:
            self.quad(mat, *(p[i] for i in f), tile=tile, collide=collide)

    def cylinder(self, mat, radius, z0, z1, tf=IDENTITY, segments=10, tile=1.0, collide=True,
                 caps=True, radius_top=None):
        rt = radius if radius_top is None else radius_top
        ring = [(dcos(2 * PI * k / segments), dsin(2 * PI * k / segments)) for k in range(segments)]
        circ = 2 * PI * radius
        for k in range(segments):
            (c0, s0), (c1, s1) = ring[k], ring[(k + 1) % segments]
            a = tf((radius * c0, radius * s0, z0))
            b = tf((radius * c1, radius * s1, z0))
            c = tf((rt * c1, rt * s1, z1))
            d = tf((rt * c0, rt * s0, z1))
            u0, u1 = circ * k / segments / tile, circ * (k + 1) / segments / tile
            v0, v1 = z0 / tile, z1 / tile
            self.tri(mat, a, b, c, ((u0, v0), (u1, v0), (u1, v1)), collide)
            self.tri(mat, a, c, d, ((u0, v0), (u1, v1), (u0, v1)), collide)
            if caps:
                top, bot = tf((0.0, 0.0, z1)), tf((0.0, 0.0, z0))
                self.tri(mat, top, d, c, None, collide)
                self.tri(mat, bot, b, a, None, collide)

    def passable(self):
        """Stops nobody. The engine gives a mesh with no collision node the
        shape of all it has, so this one gets a small box, underground."""
        self.merge_collision_box((-0.05, -0.05, -1.2), (0.05, 0.05, -1.1))
        return self

    def merge_collision_box(self, lo, hi, tf=IDENTITY):
        """Collision-only box (not rendered)."""
        x0, y0, z0 = lo
        x1, y1, z1 = hi
        p = [tf((x, y, z)) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
        for f in [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]:
            a, b, c, d = (p[i] for i in f)
            self.collision += [(a, b, c), (a, c, d)]


def corner_normals(n):
    """A triangle's normal for each corner: one for all three when it is flat,
    or the three it was given when it is shaded smooth (Kauê's head)."""
    return n if isinstance(n[0], tuple) else (n, n, n)


def planar_uv(n, pts, tile):
    ax = (abs(n[0]), abs(n[1]), abs(n[2]))
    if ax[2] >= ax[0] and ax[2] >= ax[1]:
        return [(p[0] / tile, p[1] / tile) for p in pts]
    if ax[0] >= ax[1]:
        return [(p[1] / tile, p[2] / tile) for p in pts]
    return [(p[0] / tile, p[2] / tile) for p in pts]


def icosphere(subdivisions):
    """Unit icosphere vertices and faces (deterministic)."""
    t = (1.0 + sqrt(5.0)) / 2.0
    verts = [normalize(v) for v in [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t),
                                    (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
             (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5),
             (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(subdivisions):
        cache, nf = {}, []

        def mid(i, j):
            key = (min(i, j), max(i, j))
            if key not in cache:
                a, b = verts[i], verts[j]
                verts.append(normalize(((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)))
                cache[key] = len(verts) - 1
            return cache[key]
        for a, b, c in faces:
            ab, bc, ca = mid(a, b), mid(b, c), mid(c, a)
            nf += [(a, ab, ca), (b, bc, ab), (c, ca, bc), (ab, bc, ca)]
        faces = nf
    return verts, faces


# ---------------------------------------------------------------- COLLADA

def _fmt(v):
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def _floats(values):
    return " ".join(_fmt(v) for v in values)


def collada(mesh, materials, units_per_metre, name, sockets=(), markers=(), tool="tools/gen_props.py"):
    """materials: {material name: texture path relative to the data directory}.
    sockets: [(name, (x, y, z) in metres)], written as empty nodes named
    socket_<name>: attachment points that belong to the asset interface.
    markers: [(name, (x, y, z))], empty nodes with exactly that name, for
    nodes the engine itself looks up (ArrowBone on a marksman weapon)."""
    u = units_per_metre
    images, effects, mats, geoms, nodes = [], [], [], [], []
    for mat in sorted(mesh.groups):
        tex = materials[mat]
        images.append(f'<image id="img-{mat}" name="{mat}"><init_from>{tex}</init_from></image>')
        effects.append(
            f'<effect id="fx-{mat}"><profile_COMMON>'
            f'<newparam sid="surf-{mat}"><surface type="2D"><init_from>img-{mat}</init_from></surface></newparam>'
            f'<newparam sid="samp-{mat}"><sampler2D><source>surf-{mat}</source></sampler2D></newparam>'
            f'<technique sid="common"><lambert><ambient><color>1 1 1 1</color></ambient><diffuse><texture texture="samp-{mat}" texcoord="UV0"/>'
            f'</diffuse></lambert></technique></profile_COMMON></effect>')
        mats.append(f'<material id="mat-{mat}" name="{mat}"><instance_effect url="#fx-{mat}"/></material>')
        tris = mesh.groups[mat]
        pos, nor, uvs = [], [], []
        for pts, n, uv in tris:
            for p, pn in zip(pts, corner_normals(n)):
                pos += [p[0] * u, p[1] * u, p[2] * u]
                nor += list(pn)
            for t in uv:
                uvs += [t[0], t[1]]
        count = len(tris) * 3
        idx = " ".join(str(i) for i in range(count))
        g = f"geo-{mat}"
        geoms.append(
            f'<geometry id="{g}" name="{name}-{mat}"><mesh>'
            f'<source id="{g}-p"><float_array id="{g}-pa" count="{len(pos)}">{_floats(pos)}</float_array>'
            f'<technique_common><accessor source="#{g}-pa" count="{count}" stride="3">'
            f'<param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>'
            f'</accessor></technique_common></source>'
            f'<source id="{g}-n"><float_array id="{g}-na" count="{len(nor)}">{_floats(nor)}</float_array>'
            f'<technique_common><accessor source="#{g}-na" count="{count}" stride="3">'
            f'<param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>'
            f'</accessor></technique_common></source>'
            f'<source id="{g}-t"><float_array id="{g}-ta" count="{len(uvs)}">{_floats(uvs)}</float_array>'
            f'<technique_common><accessor source="#{g}-ta" count="{count}" stride="2">'
            f'<param name="S" type="float"/><param name="T" type="float"/>'
            f'</accessor></technique_common></source>'
            f'<vertices id="{g}-v"><input semantic="POSITION" source="#{g}-p"/></vertices>'
            f'<triangles count="{len(tris)}" material="tm-{mat}">'
            f'<input semantic="VERTEX" source="#{g}-v" offset="0"/>'
            f'<input semantic="NORMAL" source="#{g}-n" offset="0"/>'
            f'<input semantic="TEXCOORD" source="#{g}-t" offset="0" set="0"/>'
            f'<p>{idx}</p></triangles></mesh></geometry>')
        nodes.append(
            f'<node id="node-{mat}" name="{name}-{mat}" type="NODE"><instance_geometry url="#{g}">'
            f'<bind_material><technique_common><instance_material symbol="tm-{mat}" target="#mat-{mat}">'
            f'<bind_vertex_input semantic="UV0" input_semantic="TEXCOORD" input_set="0"/>'
            f'</instance_material></technique_common></bind_material></instance_geometry></node>')
    if mesh.collision:
        pos = []
        for tri in mesh.collision:
            for p in tri:
                pos += [p[0] * u, p[1] * u, p[2] * u]
        count = len(mesh.collision) * 3
        geoms.append(
            f'<geometry id="geo-collision" name="{name}-collision"><mesh>'
            f'<source id="c-p"><float_array id="c-pa" count="{len(pos)}">{_floats(pos)}</float_array>'
            f'<technique_common><accessor source="#c-pa" count="{count}" stride="3">'
            f'<param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>'
            f'</accessor></technique_common></source>'
            f'<vertices id="c-v"><input semantic="POSITION" source="#c-p"/></vertices>'
            f'<triangles count="{len(mesh.collision)}"><input semantic="VERTEX" source="#c-v" offset="0"/>'
            f'<p>{" ".join(str(i) for i in range(count))}</p></triangles></mesh></geometry>')
        nodes.insert(0, '<node id="collision" name="collision" type="NODE">'
                        '<instance_geometry url="#geo-collision"/></node>')
    return ("<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
            '<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">\n'
            f'<asset><contributor><authoring_tool>{tool}</authoring_tool></contributor>'
            f'<unit meter="1.0" name="meter"/><up_axis>Z_UP</up_axis></asset>\n'
            f'<library_images>{"".join(images)}</library_images>\n'
            f'<library_effects>{"".join(effects)}</library_effects>\n'
            f'<library_materials>{"".join(mats)}</library_materials>\n'
            f'<library_geometries>{"".join(geoms)}</library_geometries>\n'
            f'<library_visual_scenes><visual_scene id="scene" name="{name}">{"".join(nodes)}'
            + "".join(f'<node id="socket_{sn}" name="socket_{sn}" type="NODE"><matrix sid="transform">'
                      f'1 0 0 {_fmt(p[0] * u)} 0 1 0 {_fmt(p[1] * u)} 0 0 1 {_fmt(p[2] * u)} 0 0 0 1</matrix></node>'
                      for sn, p in sockets)
            + "".join(f'<node id="{mn}" name="{mn}" type="NODE"><matrix sid="transform">'
                      f'1 0 0 {_fmt(p[0] * u)} 0 1 0 {_fmt(p[1] * u)} 0 0 1 {_fmt(p[2] * u)} 0 0 0 1</matrix></node>'
                      for mn, p in markers)
            + f'</visual_scene></library_visual_scenes>\n'
            '<scene><instance_visual_scene url="#scene"/></scene>\n</COLLADA>\n').encode("utf-8")
