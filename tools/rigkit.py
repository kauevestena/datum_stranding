"""Rigged, animated COLLADA 1.4.1 for generated creatures (OpenMW 0.51.0).

The layout follows the engine's own example creature (example-suite,
example_animated_creature):

- a "collision" node, then a "rig" node holding the joint hierarchy, whose
  root joint is Bip01 (the engine reads the creature's movement from its
  translation), and a node with the skinned mesh bound to it;
- one <animation_clip> per animation group, its channels timed from 0, and
  every joint keyed with full matrices in each clip;
- a text-key file beside the mesh (<name>.txt) giving each group's start and
  stop on one timeline, plus event keys such as "attack1: hit".

Geometry is rigid: every triangle follows one bone with weight 1, which suits
an exoskeleton made of hard plates. The bind pose has no rotations, so each
inverse bind matrix is a translation.

As in meshkit, only arithmetic, square roots and series sin/cos are used, so
the output is identical on every machine and CI compares it byte for byte.
"""

import meshkit as mk

FPS = 30


# ---------------------------------------------------------------- matrices (row-major 4x4)

def mat_mul(a, b):
    return [sum(a[r * 4 + k] * b[k * 4 + c] for k in range(4)) for r in range(4) for c in range(4)]


def translation(t):
    return [1.0, 0.0, 0.0, t[0], 0.0, 1.0, 0.0, t[1], 0.0, 0.0, 1.0, t[2], 0.0, 0.0, 0.0, 1.0]


def rotation(pitch, roll, yaw):
    """Degrees. Roll about Y first, then pitch about X, then yaw about Z. Positive
    pitch turns +Y towards +Z (a hanging limb swings forward)."""
    d = mk.PI / 180.0
    cp, sp = mk.dcos(pitch * d), mk.dsin(pitch * d)
    cr, sr = mk.dcos(roll * d), mk.dsin(roll * d)
    cy, sy = mk.dcos(yaw * d), mk.dsin(yaw * d)
    rx = [1.0, 0.0, 0.0, 0.0, 0.0, cp, -sp, 0.0, 0.0, sp, cp, 0.0, 0.0, 0.0, 0.0, 1.0]
    ry = [cr, 0.0, sr, 0.0, 0.0, 1.0, 0.0, 0.0, -sr, 0.0, cr, 0.0, 0.0, 0.0, 0.0, 1.0]
    rz = [cy, -sy, 0.0, 0.0, sy, cy, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0]
    return mat_mul(rz, mat_mul(rx, ry))


def apply(m, p):
    return (m[0] * p[0] + m[1] * p[1] + m[2] * p[2] + m[3],
            m[4] * p[0] + m[5] * p[1] + m[6] * p[2] + m[7],
            m[8] * p[0] + m[9] * p[1] + m[10] * p[2] + m[11])


# ---------------------------------------------------------------- skeleton and clips

class Skeleton:
    """bones: [(name, parent name or None, head position in metres at bind)].
    Parents come before children. The first bone is the root (Bip01)."""

    def __init__(self, bones):
        self.bones = bones
        self.index = {name: i for i, (name, _, _) in enumerate(bones)}
        self.head = {name: head for name, _, head in bones}
        self.parent = {name: parent for name, parent, _ in bones}

    def offset(self, name):
        """Bind translation relative to the parent, metres."""
        p = self.parent[name]
        h = self.head[name]
        return h if p is None else mk.sub(h, self.head[p])

    def local(self, name, pose, units=1.0):
        """Local matrix for a pose entry (dx, dy, dz, pitch, roll, yaw)."""
        dx, dy, dz, pitch, roll, yaw = pose.get(name, (0.0, 0.0, 0.0, 0.0, 0.0, 0.0))
        o = self.offset(name)
        t = ((o[0] + dx) * units, (o[1] + dy) * units, (o[2] + dz) * units)
        return mat_mul(translation(t), rotation(pitch, roll, yaw))

    def skin_matrices(self, pose):
        """Per bone: world(pose) x inverse bind, metres. Used by the preview."""
        world, out = {}, {}
        for name, parent, head in self.bones:
            m = self.local(name, pose)
            world[name] = m if parent is None else mat_mul(world[parent], m)
            out[name] = mat_mul(world[name], translation((-head[0], -head[1], -head[2])))
        return out


class Clip:
    """An animation group. pose(t) returns {bone: (dx, dy, dz, pitch, roll, yaw)}
    for t in [0, duration]; events are extra text keys {name: time from start}."""

    def __init__(self, name, duration, pose, events=None, loop=None):
        self.name, self.duration, self.pose = name, duration, pose
        self.events = events or {}
        self.loop = loop  # (loop start, loop stop) from the clip start, or None

    def times(self):
        n = max(1, int(self.duration * FPS + 0.5))
        return [self.duration * k / n for k in range(n + 1)]


def timeline(clips):
    """Clips laid end to end with one frame between them, like the example."""
    out, t = [], 1.0 / FPS
    for c in clips:
        out.append((c, t, t + c.duration))
        t += c.duration + 1.0 / FPS
    return out


# How long before the end of its clip a group's last key lies. The engine reads
# a clip only up to its start plus its length, added up in single precision:
# a key a digit past that has no pose and no place, and a creature there is
# thrown back by the whole length of its stride (tools/check_assets.py).
INSIDE_S = 0.0005


def text_keys(clips):
    lines = []
    for c, start, stop in timeline(clips):
        keys = [(start, "start")]
        if c.loop:
            keys += [(start + c.loop[0], "loop start"), (min(start + c.loop[1], stop - INSIDE_S), "loop stop")]
        keys += [(start + t, name) for name, t in c.events.items()]
        keys.append((stop - INSIDE_S, "stop"))
        lines += [f"{c.name}: {name} {t:.6f}" for t, name in sorted(keys)]
    return ("\n".join(lines) + "\n").encode("ascii")


# ---------------------------------------------------------------- COLLADA

_f = mk._fmt


def _floats(values):
    return " ".join(_f(v) for v in values)


def _matrix(m):
    return " ".join(_f(v) for v in m)


# Bones the engine gives to the torso's blend mask by name alone (OpenMW 0.51,
# components/resource/keyframemanager.cpp). It moves that mask from a bone
# called "Bip01 Spine1": in a skeleton without one, a neck and a head of these
# names stay in the bind pose whatever the animation says, so they get an id
# of their own there (C7.8).
TORSO_NAMES = ("neck", "head", "chest", "groin")
TORSO_ROOT = "bip01_spine1"


def collada(skeleton, parts, clips, materials, units_per_metre, name, collision_box, tool, shared=False):
    """parts: [(bone name, meshkit.Mesh in bind-pose metres)]. materials: {name:
    texture path}. collision_box: ((x0, y0, z0), (x1, y1, z1)) in metres.
    shared: triangles share the points they have in common, which a smooth body
    has many of (the engine moves every point of a rigged mesh each frame)."""
    u = units_per_metre
    mats = sorted({m for _, mesh in parts for m in mesh.groups})
    pos, nor, uvs, weights_v, tri_blocks = [], [], [], [], []
    for mat in mats:
        start = len(pos) // 3
        at, corners = {}, []
        for bone, mesh in parts:
            j = skeleton.index[bone]
            for pts, n, uv in mesh.groups.get(mat, []):
                for p, pn, t in zip(pts, mk.corner_normals(n), uv):
                    key = (j, p, pn, t) if shared else len(corners)
                    if key not in at:
                        at[key] = start + len(at)
                        pos += [p[0] * u, p[1] * u, p[2] * u]
                        nor += list(pn)
                        weights_v.append(j)
                        uvs += [t[0], t[1]]
                    corners.append(at[key])
        count = len(corners)
        idx = " ".join(str(i) for i in corners)
        tri_blocks.append(
            f'<triangles count="{count // 3}" material="tm-{mat}">'
            f'<input semantic="VERTEX" source="#skin-v" offset="0"/>'
            f'<input semantic="NORMAL" source="#skin-n" offset="0"/>'
            f'<input semantic="TEXCOORD" source="#skin-t" offset="0" set="0"/>'
            f'<p>{idx}</p></triangles>')
    nv = len(pos) // 3

    images = "".join(f'<image id="img-{m}" name="{m}"><init_from>{materials[m]}</init_from></image>' for m in mats)
    effects = "".join(
        f'<effect id="fx-{m}"><profile_COMMON>'
        f'<newparam sid="surf-{m}"><surface type="2D"><init_from>img-{m}</init_from></surface></newparam>'
        f'<newparam sid="samp-{m}"><sampler2D><source>surf-{m}</source></sampler2D></newparam>'
        f'<technique sid="common"><lambert><ambient><color>1 1 1 1</color></ambient>'
        f'<diffuse><texture texture="samp-{m}" texcoord="UV0"/></diffuse></lambert></technique>'
        f'</profile_COMMON></effect>' for m in mats)
    materials_xml = "".join(f'<material id="mat-{m}" name="{m}"><instance_effect url="#fx-{m}"/></material>'
                            for m in mats)

    def source3(sid, values, count, names="XYZ"):
        params = "".join(f'<param name="{c}" type="float"/>' for c in names)
        return (f'<source id="{sid}"><float_array id="{sid}-a" count="{len(values)}">{_floats(values)}</float_array>'
                f'<technique_common><accessor source="#{sid}-a" count="{count}" stride="{len(names)}">{params}'
                f'</accessor></technique_common></source>')

    geometry = (f'<geometry id="skin" name="{name}"><mesh>'
                + source3("skin-p", pos, nv) + source3("skin-n", nor, nv) + source3("skin-t", uvs, nv, "ST")
                + '<vertices id="skin-v"><input semantic="POSITION" source="#skin-p"/></vertices>'
                + "".join(tri_blocks) + '</mesh></geometry>')

    (x0, y0, z0), (x1, y1, z1) = collision_box
    box = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    cpos = [c * u for p in box for c in p]
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    cidx = " ".join(str(i) for a, b, c, d in faces for i in (a, b, c, a, c, d))
    collision = (f'<geometry id="collision-mesh" name="{name}-collision"><mesh>' + source3("col-p", cpos, 8)
                 + '<vertices id="col-v"><input semantic="POSITION" source="#col-p"/></vertices>'
                 f'<triangles count="12"><input semantic="VERTEX" source="#col-v" offset="0"/><p>{cidx}</p>'
                 '</triangles></mesh></geometry>')

    sids = [f"j{i}" for i in range(len(skeleton.bones))]
    inv_bind = []
    for bname, _, head in skeleton.bones:
        inv_bind += translation((-head[0] * u, -head[1] * u, -head[2] * u))
    controller = (
        f'<controller id="skin-ctrl"><skin source="#skin">'
        f'<bind_shape_matrix>{_matrix(translation((0.0, 0.0, 0.0)))}</bind_shape_matrix>'
        f'<source id="ctrl-j"><Name_array id="ctrl-j-a" count="{len(sids)}">{" ".join(sids)}</Name_array>'
        f'<technique_common><accessor source="#ctrl-j-a" count="{len(sids)}" stride="1">'
        f'<param name="JOINT" type="Name"/></accessor></technique_common></source>'
        f'<source id="ctrl-b"><float_array id="ctrl-b-a" count="{len(inv_bind)}">{_floats(inv_bind)}</float_array>'
        f'<technique_common><accessor source="#ctrl-b-a" count="{len(sids)}" stride="16">'
        f'<param name="TRANSFORM" type="float4x4"/></accessor></technique_common></source>'
        f'<source id="ctrl-w"><float_array id="ctrl-w-a" count="1">1</float_array>'
        f'<technique_common><accessor source="#ctrl-w-a" count="1" stride="1">'
        f'<param name="WEIGHT" type="float"/></accessor></technique_common></source>'
        f'<joints><input semantic="JOINT" source="#ctrl-j"/><input semantic="INV_BIND_MATRIX" source="#ctrl-b"/></joints>'
        f'<vertex_weights count="{nv}"><input semantic="JOINT" source="#ctrl-j" offset="0"/>'
        f'<input semantic="WEIGHT" source="#ctrl-w" offset="1"/>'
        f'<vcount>{" ".join("1" for _ in range(nv))}</vcount>'
        f'<v>{" ".join(f"{j} 0" for j in weights_v)}</v></vertex_weights></skin></controller>')

    masked = any(b.lower() == TORSO_ROOT for b, _, _ in skeleton.bones)

    def node_id(bname):
        bid = bname.lower()
        return "own_" + bid if bid in TORSO_NAMES and not masked else bid

    anims, clip_xml = [], []
    for clip, start, stop in timeline(clips):
        times = clip.times()
        poses = [clip.pose(t) for t in times]
        refs = []
        for bname, _, _ in skeleton.bones:
            aid = f"a-{clip.name}-{node_id(bname)}"
            out = []
            for pose in poses:
                out += skeleton.local(bname, pose, u)
            anims.append(
                f'<animation id="{aid}">'
                f'<source id="{aid}-i"><float_array id="{aid}-ia" count="{len(times)}">{_floats(times)}</float_array>'
                f'<technique_common><accessor source="#{aid}-ia" count="{len(times)}" stride="1">'
                f'<param name="TIME" type="float"/></accessor></technique_common></source>'
                f'<source id="{aid}-o"><float_array id="{aid}-oa" count="{len(out)}">{_floats(out)}</float_array>'
                f'<technique_common><accessor source="#{aid}-oa" count="{len(times)}" stride="16">'
                f'<param name="TRANSFORM" type="float4x4"/></accessor></technique_common></source>'
                f'<source id="{aid}-l"><Name_array id="{aid}-la" count="{len(times)}">'
                f'{" ".join("LINEAR" for _ in times)}</Name_array>'
                f'<technique_common><accessor source="#{aid}-la" count="{len(times)}" stride="1">'
                f'<param name="INTERPOLATION" type="Name"/></accessor></technique_common></source>'
                f'<sampler id="{aid}-s"><input semantic="INPUT" source="#{aid}-i"/>'
                f'<input semantic="OUTPUT" source="#{aid}-o"/><input semantic="INTERPOLATION" source="#{aid}-l"/>'
                f'</sampler><channel source="#{aid}-s" target="{node_id(bname)}/transform"/></animation>')
            refs.append(f'<instance_animation url="#{aid}"/>')
        clip_xml.append(f'<animation_clip id="{clip.name}" start="{start:.6f}" end="{stop:.6f}">'
                        + "".join(refs) + '</animation_clip>')

    def joint(i):
        bname = skeleton.bones[i][0]
        kids = [k for k, (_, p, _) in enumerate(skeleton.bones) if p == bname]
        return (f'<node id="{node_id(bname)}" sid="{sids[i]}" name="{bname}" type="JOINT">'
                f'<matrix sid="transform">{_matrix(skeleton.local(bname, {}, u))}</matrix>'
                + "".join(joint(k) for k in kids) + '</node>')

    bind = "".join(f'<instance_material symbol="tm-{m}" target="#mat-{m}">'
                   f'<bind_vertex_input semantic="UV0" input_semantic="TEXCOORD" input_set="0"/>'
                   f'</instance_material>' for m in mats)
    scene = (f'<node id="collision" name="collision" type="NODE"><instance_geometry url="#collision-mesh"/></node>'
             f'<node id="rig" name="rig" type="NODE"><matrix sid="transform">{_matrix(translation((0, 0, 0)))}</matrix>'
             + joint(0)
             + f'<node id="{name}" name="{name}" type="NODE"><instance_controller url="#skin-ctrl">'
             f'<skeleton>#{node_id(skeleton.bones[0][0])}</skeleton>'
             f'<bind_material><technique_common>{bind}</technique_common></bind_material>'
             '</instance_controller></node></node>')

    return ("<?xml version=\"1.0\" encoding=\"utf-8\"?>\n"
            '<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">\n'
            f'<asset><contributor><authoring_tool>{tool}</authoring_tool></contributor>'
            '<unit meter="1.0" name="meter"/><up_axis>Z_UP</up_axis></asset>\n'
            f'<library_images>{images}</library_images>\n'
            f'<library_effects>{effects}</library_effects>\n'
            f'<library_materials>{materials_xml}</library_materials>\n'
            f'<library_geometries>{geometry}{collision}</library_geometries>\n'
            f'<library_controllers>{controller}</library_controllers>\n'
            f'<library_animations>{"".join(anims)}</library_animations>\n'
            f'<library_animation_clips>{"".join(clip_xml)}</library_animation_clips>\n'
            f'<library_visual_scenes><visual_scene id="scene" name="{name}">{scene}</visual_scene>'
            '</library_visual_scenes>\n'
            '<scene><instance_visual_scene url="#scene"/></scene>\n</COLLADA>\n').encode("utf-8")


# ---------------------------------------------------------------- preview (development aid)

def preview(skeleton, parts, pose, colours, size=(240, 300), metres=2.6, view_yaw=30.0, view_pitch=12.0,
            centre=(0.0, 0.0, 1.0)):
    """Flat-shaded orthographic render of one pose to RGB rows, for checking
    poses without the engine. view_yaw: degrees, the camera circles from the
    front (+Y) towards +X."""
    w, h = size
    s = h / metres
    skin = skeleton.skin_matrices(pose)
    cam = rotation(-view_pitch, 0.0, 0.0)
    cam = mat_mul(cam, rotation(0.0, 0.0, 180.0 - view_yaw))
    light = mk.normalize((0.4, -0.5, 0.8))
    zbuf = [[-1e9] * w for _ in range(h)]
    img = [[(26, 28, 30)] * w for _ in range(h)]
    for bone, mesh in parts:
        m = skin[bone]
        for mat, tris in mesh.groups.items():
            base = colours[mat]
            for pts, _, _ in tris:
                wp = [apply(m, p) for p in pts]
                n = mk.normalize(mk.cross(mk.sub(wp[1], wp[0]), mk.sub(wp[2], wp[0])))
                lit = 0.35 + 0.65 * max(0.0, n[0] * light[0] + n[1] * light[1] + n[2] * light[2])
                col = tuple(max(0, min(255, int(c * lit))) for c in base)
                sp = []
                for p in wp:
                    q = apply(cam, mk.sub(p, centre))
                    sp.append((w / 2 + q[0] * s, h / 2 - q[2] * s, q[1]))
                (ax, ay, az), (bx, by, bz), (cx, cy, cz) = sp
                det = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
                if det == 0:
                    continue
                for py in range(max(0, int(min(ay, by, cy))), min(h, int(max(ay, by, cy)) + 1)):
                    for px in range(max(0, int(min(ax, bx, cx))), min(w, int(max(ax, bx, cx)) + 1)):
                        l1 = ((bx - px) * (cy - py) - (cx - px) * (by - py)) / det
                        l2 = ((cx - px) * (ay - py) - (ax - px) * (cy - py)) / det
                        l3 = 1.0 - l1 - l2
                        if l1 < 0 or l2 < 0 or l3 < 0:
                            continue
                        z = -(l1 * az + l2 * bz + l3 * cz)
                        if z > zbuf[py][px]:
                            zbuf[py][px] = z
                            img[py][px] = col
    return [bytearray(c for p in row for c in p) for row in img]
