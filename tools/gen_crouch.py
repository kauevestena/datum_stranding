"""The Surveyor's crouch (C7.6, asset A03): a rig for the player with the
crouched clips alone.

The template's own `sneak` clips (Example Suite game template,
BasicPlayer.dae, CC0 1.0) hardly bend the knees. This generator takes its
skeleton as it is, keeps what the arms and hands do in those clips (nothing,
the facao, the pistol), and makes the rest anew: the hips lowered, the back
leaning, the eyes ahead, and the legs solved to feet that stand on the ground
and step as far as the crouched walk goes (specs/fixtures/bestiary.json).

The player's record names this rig (tools/gen_valley.py). Every other clip the
engine takes from the template's file, as before.

Usage: python3 tools/gen_crouch.py SUITE
  SUITE  the Example Suite folder (the one holding game_template/)
Writes content/meshes/datum/ds_player.dae and its .txt; run
tools/check_assets.py after.
"""
import math
import os
import re
import sys

import numpy as np

import gen_creature
import rigkit

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEMPLATE = "game_template/data/meshes/BasicPlayer.dae"
OUT = os.path.join(ROOT, "content", "meshes", "datum", "ds_player")
U = 69.99125109            # engine units per metre (tools/gen_valley.py)
FPS = 15.0
GAP = 1.0 / 30.0

DROP = 33.0                # how far the hips come down, of 65 or so
BACK = 5.0                 # and back, over the heels
LEAN = {"bip01_pelvis": 20.0, "bip01_spine": 12.0, "bip01_spine1": 9.0, "bip01_spine2": 0.0}
LOOK = {"bip01_neck": -17.0, "bip01_head": -20.0}
WIDE = 10.0                # each foot from the middle
KNEES_OUT = 0.42           # how far the knees point outward, of forward
STANCE = 0.62              # share of a step's cycle a foot is on the ground
LIFT = 7.0                 # how high a foot goes over the ground

WEAPONS = ("", "1h", "2c")     # bare hands, the facao, the pistol
WAYS = {"forward": (0.0, 1.0), "back": (0.0, -1.0), "left": (-1.0, 0.0), "right": (1.0, 0.0)}
SIDEWAYS = 0.75                # the engine's own pace sideways, of forward
SECONDS = {"forward": 0.96, "back": 0.96, "left": 0.60, "right": 0.60}
LEGS = (("r", 1.0, "bip01_r_thigh", "bip01_r_calf", "bip01_r_foot"),
        ("l", -1.0, "bip01_l_thigh", "bip01_l_calf", "bip01_l_foot"))


def rot(axis, degrees):
    a = np.asarray(axis, float) / np.linalg.norm(axis)
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    x, y, z = a
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) * c + s * k + (1 - c) * np.outer(a, a)


def unit(v):
    return np.asarray(v, float) / np.linalg.norm(v)


class Template:
    """The skeleton and the clips of the template's player."""

    def __init__(self, path):
        with open(path, encoding="utf-8") as f:
            self.text = f.read()
        t = self.text
        self.nodes, stack = [], []
        scene = t[t.index("<library_visual_scenes"):]
        for m in re.finditer(r'<node ([^>]*)>|</node>|<matrix[^>]*>([^<]*)</matrix>', scene):
            if m.group(0).startswith("<node"):
                a = dict(re.findall(r'(\w+)="([^"]*)"', m.group(1)))
                self.nodes.append({"id": a["id"], "name": a["name"], "joint": a["type"] == "JOINT",
                                   "parent": stack[-1] if stack else None, "rest": np.eye(4)})
                stack.append(a["id"])
            elif m.group(0) == "</node>":
                stack.pop()
            else:
                self.node(stack[-1])["rest"] = np.array([float(v) for v in m.group(2).split()]).reshape(4, 4)
        self.bones = [n for n in self.nodes if n["joint"]]
        self.rest = {n["id"]: n["rest"] for n in self.bones}
        self.parent = {n["id"]: n["parent"] if n["parent"] in self.rest else None for n in self.bones}
        box = t[t.index('id="id-mesh-2-positions-array"'):]
        v = [float(x) for x in box[box.index(">") + 1:box.index("<")].split()]
        self.box = tuple(tuple(f(v[i::3]) / U for i in range(3)) for f in (min, max))

    def node(self, name):
        return next(n for n in self.nodes if n["id"] == name)

    def clip(self, name):
        """The clip's local bone matrices at a share 0 to 1 of its length."""
        t = self.text
        head = re.search(r'<animation_clip id="%s"[^>]*>(.*?)</animation_clip>' % re.escape(name), t, re.S)
        tracks = {}
        for aid in re.findall(r'url="#([^"]+)"', head.group(1)):
            i = t.index('<animation id="%s">' % aid)
            block = t[i:t.index("</animation>", i)]
            bone = re.search(r'target="([^/"]+)/', block).group(1)
            if bone in self.rest:
                out = re.search(r'output-array"[^>]*>([^<]*)<', block).group(1)
                tracks[bone] = np.array([float(x) for x in out.split()]).reshape(-1, 4, 4)

        def at(share):
            pose = {}
            for bone, rest in self.rest.items():
                k = tracks.get(bone)
                if k is None:
                    pose[bone] = rest.copy()
                    continue
                x = min(max(share, 0.0), 1.0) * (len(k) - 1)
                a, b = int(math.floor(x)), min(int(math.floor(x)) + 1, len(k) - 1)
                m = k[a] * (1 - (x - a)) + k[b] * (x - a)
                q, r = np.linalg.qr(m[:3, :3])
                pose[bone] = m
                pose[bone][:3, :3] = q @ np.diag(np.sign(np.diag(r)))
            return pose
        return at

    def world(self, pose):
        out = {}
        for n in self.bones:
            p = self.parent[n["id"]]
            out[n["id"]] = (out[p] if p else np.eye(4)) @ pose[n["id"]]
        return out


def turned(tpl, pose, bone, r):
    """`pose` with `bone` turned by r about its own joint, as the world sees it."""
    w = tpl.world(pose)
    p = tpl.parent[bone]
    m = w[bone].copy()
    m[:3, :3] = r @ m[:3, :3]
    pose[bone] = np.linalg.inv(w[p] if p else np.eye(4)) @ m


def solve_leg(tpl, pose, rest_world, leg, ankle, foot_turn):
    _, side, thigh, calf, foot = leg
    w = tpl.world(pose)
    hip = w[thigh][:3, 3]
    r0 = {b: rest_world[b][:3, 3] for b in (thigh, calf, foot)}
    a, b = np.linalg.norm(r0[calf] - r0[thigh]), np.linalg.norm(r0[foot] - r0[calf])
    d = ankle - hip
    dist = min(np.linalg.norm(d), (a + b) * 0.995)
    d = unit(d)
    pole = unit([side * KNEES_OUT, 1.0, 0.0])
    normal = unit(np.cross(d, pole))
    bend = unit(np.cross(normal, d))
    along = (a * a - b * b + dist * dist) / (2 * dist)
    knee = hip + d * along + bend * math.sqrt(max(a * a - along * along, 0.0))
    ankle = hip + d * dist

    def frame(v, n):
        v = unit(v)
        n = unit(n - v * np.dot(n, v))
        return np.column_stack([v, n, np.cross(v, n)])

    n0 = np.array([1.0, 0.0, 0.0])
    for bone, v0, v1 in ((thigh, r0[calf] - r0[thigh], knee - hip), (calf, r0[foot] - r0[calf], ankle - knee)):
        r = frame(v1, normal) @ frame(v0, n0).T
        m = np.eye(4)
        m[:3, :3] = r @ rest_world[bone][:3, :3]
        m[:3, 3] = hip if bone == thigh else knee
        pose[bone] = np.linalg.inv(w[tpl.parent[bone]] if bone == thigh else placed) @ m
        placed = m
    m = np.eye(4)
    m[:3, :3] = foot_turn @ rest_world[foot][:3, :3]
    m[:3, 3] = ankle
    pose[foot] = np.linalg.inv(placed) @ m


def crouched(tpl, rest_world, upper, share, way, travel, seconds, armed):
    """One moment of a clip. upper: the template's pose for the arms. way: the
    direction it walks, None standing. travel: engine units a second."""
    pose = {b: m.copy() for b, m in upper.items()}
    breath = math.sin(2 * math.pi * share)
    if way is None:
        bob, sway = 0.6 * breath, 0.0
    else:
        bob, sway = 1.0 * math.cos(4 * math.pi * share), 1.4 * math.sin(2 * math.pi * share)
    # The hips: level and square, the template's sway left out.
    for b in ("bip01", "bip01_pelvis", "bip01_spine", "bip01_spine1", "bip01_spine2", "bip01_neck", "bip01_head"):
        pose[b] = tpl.rest[b].copy()
    w = tpl.world(pose)
    hips = w["bip01_pelvis"].copy()
    hips[:3, 3] += (sway, -BACK, -DROP + bob)
    pose["bip01_pelvis"] = np.linalg.inv(w["bip01"]) @ hips
    side = np.array([1.0, 0.0, 0.0])
    lean = 0.0
    for b, deg in LEAN.items():
        turned(tpl, pose, b, rot(side, -deg))
        lean += deg
    for b, deg in LOOK.items():
        turned(tpl, pose, b, rot(side, -deg - (0.8 * breath if way is None else 0.0)))
    # The hands stay where they would be on a straight back: all the way with
    # a weapon in them, half of it without.
    for b in ("bip01_r_upperarm", "bip01_l_upperarm"):
        turned(tpl, pose, b, rot(side, lean * (0.85 if armed else 0.35)))
    if way is not None:
        for b in ("bip01_spine1",):
            turned(tpl, pose, b, rot([0, 0, 1], 3.0 * math.sin(2 * math.pi * share)))
    for leg in LEGS:
        s = leg[1]
        ankle = rest_world[leg[4]][:3, 3].copy()
        tilt = 0.0
        if way is None:
            # At rest: the left foot ahead, the right one back on its toes.
            ankle[0] = s * WIDE
            ankle[1] += 9.0 if s < 0 else -11.0
            if s > 0:
                tilt = 34.0
        else:
            p = (share + (0.0 if s > 0 else 0.5)) % 1.0
            reach = travel * seconds * STANCE / 2
            if p < STANCE:
                q = p / STANCE
                x, z = reach * (1 - 2 * q), 0.0
                tilt = 26.0 * max(0.0, (q - 0.7) / 0.3) * max(way[1], 0.0)
            else:
                q = (p - STANCE) / (1 - STANCE)
                e = q * q * (3 - 2 * q)
                x, z = reach * (2 * e - 1), LIFT * math.sin(math.pi * q)
                tilt = 26.0 * (1 - q) * max(way[1], 0.0)
            ankle[0] = s * (WIDE + (3.0 if way[0] else 0.0)) + way[0] * x
            ankle[1] += way[1] * x
            ankle[2] += z
        # Up on the toes: the ankle rises over the ball of the foot.
        r = rot(side, -tilt)
        ball = rest_world[leg[4].replace("foot", "toe0")][:3, 3] - rest_world[leg[4]][:3, 3]
        ankle += ball - r @ ball
        turn = rot([0, 0, 1], -s * 12.0) @ r
        solve_leg(tpl, pose, rest_world, leg, ankle, turn)
        toe = leg[4].replace("foot", "toe0")
        w = tpl.world(pose)
        m = np.eye(4)
        m[:3, :3] = rot([0, 0, 1], -s * 12.0) @ rest_world[toe][:3, :3]
        m[:3, 3] = w[toe][:3, 3]
        pose[toe] = np.linalg.inv(w[leg[4]]) @ m
    if way is not None:
        # The walk itself: the engine takes it off again and moves the actor.
        pose["bip01"][:3, 3] += np.array([way[0], way[1], 0.0]) * travel * seconds * share
    return pose


def clips(tpl):
    rest_world = tpl.world(tpl.rest)
    pace = gen_creature.crouch("walkMps") * U
    out = [("idlesneak", 3.0, None, tpl.clip("idle_sneak"), 0.0, False, 2)]
    prefix = {"": "", "1h": "1h_", "2c": "2hc_"}
    for weapon in WEAPONS:
        for name, way in WAYS.items():
            travel = pace * (SIDEWAYS if way[0] else 1.0)
            out.append((f"sneak{name}{weapon}", SECONDS[name], way, tpl.clip(f"{prefix[weapon]}sneak{name}"), travel, weapon != "", 1))
    made = []
    for name, seconds, way, upper, travel, armed, times in out:
        n = int(round(seconds * FPS))
        poses = [crouched(tpl, rest_world, upper((k / n * times) % 1.0 if k < n else 1.0), k / n, way, travel, seconds, armed)
                 for k in range(n + 1)]
        made.append((name, seconds, [seconds * k / n for k in range(n + 1)], poses, way))
    return made


def write(tpl, made):
    f = rigkit._floats
    geometry = ('<geometry id="skin" name="ds_player"><mesh><source id="skin-p"><float_array id="skin-p-a" count="9">0 0 60 0.1 0 60 0 0.1 60'
                '</float_array><technique_common><accessor source="#skin-p-a" count="3" stride="3"><param name="X" type="float"/>'
                '<param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>'
                '<vertices id="skin-v"><input semantic="POSITION" source="#skin-p"/></vertices>'
                '<triangles count="1"><input semantic="VERTEX" source="#skin-v" offset="0"/><p>0 1 2</p></triangles></mesh></geometry>')
    (x0, y0, z0), (x1, y1, z1) = tpl.box
    box = [(x, y, z) for z in (z0, z1) for y in (y0, y1) for x in (x0, x1)]
    faces = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
    collision = (f'<geometry id="collision-mesh" name="collision"><mesh><source id="col-p"><float_array id="col-p-a" count="24">'
                 f'{f(c * U for p in box for c in p)}</float_array><technique_common><accessor source="#col-p-a" count="8" stride="3">'
                 '<param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>'
                 '<vertices id="col-v"><input semantic="POSITION" source="#col-p"/></vertices><triangles count="12">'
                 f'<input semantic="VERTEX" source="#col-v" offset="0"/><p>{" ".join(str(i) for a, b, c, d in faces for i in (a, b, c, a, c, d))}'
                 '</p></triangles></mesh></geometry>')
    world = tpl.world(tpl.rest)
    sids = [f"j{i}" for i in range(len(tpl.bones))]
    inverse = np.concatenate([np.linalg.inv(world[b["id"]]).ravel() for b in tpl.bones])
    controller = (
        '<controller id="skin-ctrl"><skin source="#skin"><bind_shape_matrix>1 0 0 0 0 1 0 0 0 0 1 0 0 0 0 1</bind_shape_matrix>'
        f'<source id="ctrl-j"><Name_array id="ctrl-j-a" count="{len(sids)}">{" ".join(sids)}</Name_array><technique_common>'
        f'<accessor source="#ctrl-j-a" count="{len(sids)}" stride="1"><param name="JOINT" type="Name"/></accessor></technique_common></source>'
        f'<source id="ctrl-b"><float_array id="ctrl-b-a" count="{len(inverse)}">{f(inverse)}</float_array><technique_common>'
        f'<accessor source="#ctrl-b-a" count="{len(sids)}" stride="16"><param name="TRANSFORM" type="float4x4"/></accessor></technique_common></source>'
        '<source id="ctrl-w"><float_array id="ctrl-w-a" count="1">1</float_array><technique_common>'
        '<accessor source="#ctrl-w-a" count="1" stride="1"><param name="WEIGHT" type="float"/></accessor></technique_common></source>'
        '<joints><input semantic="JOINT" source="#ctrl-j"/><input semantic="INV_BIND_MATRIX" source="#ctrl-b"/></joints>'
        '<vertex_weights count="3"><input semantic="JOINT" source="#ctrl-j" offset="0"/><input semantic="WEIGHT" source="#ctrl-w" offset="1"/>'
        '<vcount>1 1 1</vcount><v>1 0 1 0 1 0</v></vertex_weights></skin></controller>')
    anims, clip_xml, keys, start = [], [], [], GAP
    for name, seconds, times, poses, way in made:
        refs = []
        for b in tpl.bones:
            bone = b["id"]
            track = np.array([p[bone] for p in poses])
            still = np.abs(track - track[0]).max() < 1e-4
            ts, track = ((times[0], times[-1]), track[[0, -1]]) if still else (times, track)
            aid = f"a-{name}-{bone}"
            anims.append(
                f'<animation id="{aid}"><source id="{aid}-i"><float_array id="{aid}-ia" count="{len(ts)}">{f(ts)}</float_array>'
                f'<technique_common><accessor source="#{aid}-ia" count="{len(ts)}" stride="1"><param name="TIME" type="float"/></accessor>'
                f'</technique_common></source><source id="{aid}-o"><float_array id="{aid}-oa" count="{track.size}">{f(track.ravel())}</float_array>'
                f'<technique_common><accessor source="#{aid}-oa" count="{len(ts)}" stride="16"><param name="TRANSFORM" type="float4x4"/></accessor>'
                f'</technique_common></source><source id="{aid}-l"><Name_array id="{aid}-la" count="{len(ts)}">{" ".join("LINEAR" for _ in ts)}'
                f'</Name_array><technique_common><accessor source="#{aid}-la" count="{len(ts)}" stride="1"><param name="INTERPOLATION" type="Name"/>'
                f'</accessor></technique_common></source><sampler id="{aid}-s"><input semantic="INPUT" source="#{aid}-i"/>'
                f'<input semantic="OUTPUT" source="#{aid}-o"/><input semantic="INTERPOLATION" source="#{aid}-l"/></sampler>'
                f'<channel source="#{aid}-s" target="{bone}/transform"/></animation>')
            refs.append(f'<instance_animation url="#{aid}"/>')
        clip_xml.append(f'<animation_clip id="{name}" start="{start:.6f}" end="{start + seconds:.6f}">{"".join(refs)}</animation_clip>')
        keys += [f"{name}: start {start:.6f}", f"{name}: loop start {start:.6f}"]
        if way is not None:
            # The right foot comes down as the cycle begins, the left half way.
            keys += [f"soundgen: right {start + 0.02:.6f}", f"soundgen: left {start + seconds / 2:.6f}"]
        end = start + seconds - rigkit.INSIDE_S
        keys += [f"{name}: loop stop {end:.6f}", f"{name}: stop {end:.6f}"]
        start += seconds + GAP

    def joint(b):
        i = tpl.bones.index(b)
        kids = [k for k in tpl.bones if tpl.parent[k["id"]] == b["id"]]
        return (f'<node id="{b["id"]}" sid="{sids[i]}" name="{b["name"]}" type="JOINT"><matrix sid="transform">{f(b["rest"].ravel())}</matrix>'
                + "".join(joint(k) for k in kids) + "</node>")

    scene = ('<node id="collision" name="Collision" type="NODE"><instance_geometry url="#collision-mesh"/></node>'
             '<node id="rig" name="rig" type="NODE"><matrix sid="transform">1 0 0 0 0 1 0 0 0 0 1 0 0 0 0 1</matrix>' + joint(tpl.bones[0])
             + f'<node id="Body" name="Body" type="NODE"><instance_controller url="#skin-ctrl"><skeleton>#{tpl.bones[0]["id"]}</skeleton>'
             '</instance_controller></node></node>')
    xml = ('<?xml version="1.0" encoding="utf-8"?>\n<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">\n'
           '<asset><contributor><author>Datum Stranding contributors; skeleton and arms from the Example Suite game template\'s BasicPlayer.dae '
           '(CC0 1.0)</author><authoring_tool>tools/gen_crouch.py</authoring_tool></contributor><unit meter="1.0" name="meter"/>'
           '<up_axis>Z_UP</up_axis></asset>\n'
           f'<library_geometries>{geometry}{collision}</library_geometries>\n<library_controllers>{controller}</library_controllers>\n'
           f'<library_animations>{"".join(anims)}</library_animations>\n<library_animation_clips>{"".join(clip_xml)}</library_animation_clips>\n'
           f'<library_visual_scenes><visual_scene id="scene" name="ds_player">{scene}</visual_scene></library_visual_scenes>\n'
           '<scene><instance_visual_scene url="#scene"/></scene>\n</COLLADA>\n')
    with open(OUT + ".dae", "w", encoding="utf-8") as h:
        h.write(xml)
    with open(OUT + ".txt", "w", encoding="ascii") as h:
        h.write("\n".join(keys) + "\n")


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    tpl = Template(os.path.join(sys.argv[1], TEMPLATE))
    made = clips(tpl)
    write(tpl, made)
    for name, seconds, _, poses, _ in made[:3]:
        w = tpl.world(poses[0])
        print(f"{name}: {seconds} s, head at {w['bip01_head'][2, 3] / U:.2f} m, hips {w['bip01_pelvis'][2, 3] / U:.2f} m, "
              f"right foot {w['bip01_r_foot'][2, 3] / U:.2f} m, left {w['bip01_l_foot'][2, 3] / U:.2f} m")
    print(f"wrote ds_player.dae: {os.path.getsize(OUT + '.dae') // 1024} KB, {len(made)} clips")
    return 0


if __name__ == "__main__":
    sys.exit(main())
