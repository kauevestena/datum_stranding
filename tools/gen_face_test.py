"""The facial feasibility test (asset pipeline A02, "facial pipeline and
feasibility experiment"): a generic head with facial bones, and a morph-target
variant, written to a scratch data directory. Nothing here ships.

- ds_face_test: a bust (shoulders, neck, head) rigged through rigkit, as the
  mutant ant is, with bones for the head, the jaw, both upper eyelids, both
  brows and both mouth corners. Animation groups: idle (one blink, a slight
  sway), turn (the head turns left and right), talk (the jaw opens and closes)
  and smile (one expression: the mouth corners up and out, the brows up, a
  slight squint). A creature record carries it, so the engine animates it as
  an actor and a script can play each group.
- ds_face_morph: the same skull with a morph controller, a closed-eyelid
  target and an animation of its weight, the COLLADA way to animate a face
  without bones.

Usage: python3 tools/gen_face_test.py OUT
Writes OUT/meshes/datum/ds_face_test.{dae,txt}, OUT/meshes/datum/ds_face_morph.dae,
OUT/textures/datum/face_*.png and OUT/face_test.omwaddon (the creature and a
static for the morph model, over template.omwgame).
"""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import esm3  # noqa: E402
import gen_creature as gc  # noqa: E402
import gen_valley  # noqa: E402
import meshkit as mk  # noqa: E402
import rigkit  # noqa: E402

MODEL_ID = "ds_face_test"
MORPH_ID = "ds_face_morph"
COLOURS = {"skin": (176, 128, 98), "hair": (40, 30, 24), "eye": (236, 232, 224), "dark": (30, 22, 20),
           "cloth": (60, 92, 96)}
EYE_Z, EYE_Y, EYE_X, EYE_R = 1.70, 0.083, 0.033, 0.014


def tex_path(mat):
    return f"textures/datum/face_{mat}.png"


def skeleton():
    b = [("Bip01", None, (0.0, 0.0, 0.0)),
         ("Chest", "Bip01", (0.0, 0.0, 1.30)),
         ("Neck", "Chest", (0.0, 0.0, 1.47)),
         ("Skull", "Neck", (0.0, 0.0, 1.56)),
         ("Chin", "Skull", (0.0, 0.0, 1.635))]
    for s, x in gc._sides():
        b += [(f"Lid_{s}", "Skull", (EYE_X * x, EYE_Y, EYE_Z)),
              (f"Brow_{s}", "Skull", (0.036 * x, 0.093, 1.728)),
              (f"Corner_{s}", "Skull", (0.024 * x, 0.093, 1.613))]
    return rigkit.Skeleton(b)


def head_parts():
    out = []

    def part(bone):
        m = mk.Mesh()
        out.append((bone, m))
        return m

    m = part("Chest")
    gc.ellipsoid(m, "cloth", (0.0, 0.0, 1.33), (0.21, 0.11, 0.10), sub=2)
    m = part("Neck")
    gc.ellipsoid(m, "skin", (0.0, 0.0, 1.50), (0.045, 0.045, 0.07), sub=2)
    m = part("Skull")
    gc.ellipsoid(m, "skin", (0.0, 0.0, 1.685), (0.080, 0.095, 0.112), sub=3)               # skull
    gc.ellipsoid(m, "hair", (0.0, -0.012, 1.715), (0.084, 0.094, 0.092), sub=3)            # hair cap
    gc.cone(m, "skin", (0.0, 0.088, 1.680), (0.0, 0.112, 1.662), 0.016)                     # nose
    gc.ellipsoid(m, "dark", (0.0, 0.090, 1.613), (0.018, 0.006, 0.003), sub=1)             # lip line
    for _, x in gc._sides():
        gc.ellipsoid(m, "eye", (EYE_X * x, EYE_Y, EYE_Z), (EYE_R, EYE_R, EYE_R), sub=2)
        gc.ellipsoid(m, "dark", (EYE_X * x, EYE_Y + 0.011, EYE_Z), (0.006, 0.004, 0.006), sub=1)  # iris
        gc.ellipsoid(m, "skin", (0.086 * x, 0.0, 1.685), (0.012, 0.022, 0.026), sub=1)            # ear
    m = part("Chin")
    gc.ellipsoid(m, "skin", (0.0, 0.045, 1.590), (0.058, 0.055, 0.034), sub=2)             # chin
    gc.ellipsoid(m, "dark", (0.0, 0.070, 1.606), (0.022, 0.012, 0.004), sub=1)             # mouth inside
    for s, x in gc._sides():
        m = part(f"Lid_{s}")
        # The upper lid: a skin fold above the eye, tucked behind its front;
        # turning about the eye's centre swings it down in front of the eye.
        gc.ellipsoid(m, "skin", (EYE_X * x, EYE_Y - 0.002, EYE_Z + 0.027), (0.019, 0.007, 0.014), sub=2)
        m = part(f"Brow_{s}")
        gc.ellipsoid(m, "hair", (0.036 * x, 0.094, 1.728), (0.017, 0.006, 0.004), sub=1)
        m = part(f"Corner_{s}")
        gc.ellipsoid(m, "dark", (0.024 * x, 0.093, 1.613), (0.006, 0.004, 0.003), sub=1)
    return out


def blink(t, at, width=0.12):
    return gc.pulse(t, at, width)


def face(pose, lid=0.0, jaw=0.0, yaw=0.0, pitch=0.0, smile=0.0):
    """lid 0 open .. 1 closed; jaw 0 shut .. 1 open; smile 0 .. 1."""
    gc._set(pose, "Skull", pitch=pitch, yaw=yaw)
    gc._set(pose, "Chin", pitch=-22.0 * jaw)
    for s, x in gc._sides():
        gc._set(pose, f"Lid_{s}", pitch=-85.0 * max(lid, 0.2 * smile))
        gc._set(pose, f"Brow_{s}", dz=0.009 * smile)
        gc._set(pose, f"Corner_{s}", dx=0.006 * x * smile, dz=0.010 * smile, dy=-0.002 * smile)
    return pose


def idle(t):
    pose = {}
    gc._set(pose, "Chest", dz=0.003 * gc.S(t / 3.0))
    return face(pose, lid=blink(t, 1.2), pitch=1.5 * gc.S(t / 3.0), yaw=2.0 * gc.S(t / 3.0 + 0.2))


def turn(t):
    yaw = gc.track(t, [(0.0, 0.0), (0.6, 35.0), (1.2, 35.0), (1.8, -35.0), (2.4, 0.0)])
    return face({}, yaw=yaw, lid=blink(t, 0.9, 0.1))


def talk(t):
    jaw = max(0.0, gc.S(t / 0.4)) * (0.6 + 0.4 * max(0.0, gc.S(t / 1.6)))
    return face({}, jaw=jaw, pitch=2.0 * gc.S(t / 0.8))


def smile(t):
    s = gc.track(t, [(0.0, 0.0), (0.5, 1.0), (1.5, 1.0), (2.0, 0.0)])
    return face({}, smile=s, pitch=-3.0 * s)


def blinkonce(t):
    return face({}, lid=blink(t, 0.5, 0.25))


def clips():
    return [rigkit.Clip("idle", 3.0, idle), rigkit.Clip("blink", 1.0, blinkonce), rigkit.Clip("turn", 2.4, turn),
            rigkit.Clip("talk", 1.6, talk), rigkit.Clip("smile", 2.0, smile)]


# ---------------------------------------------------------------- the morph variant

def morph_collada(units):
    """A skull whose one morph target stretches it to 1.4 times its height, so
    any weight between 0 and 1 shows in its silhouette, and an animation of
    the weight, 0 to 1 and back over a second."""
    base = mk.Mesh()
    gc.ellipsoid(base, "skin", (0.0, 0.0, 1.685), (0.080, 0.095, 0.112), sub=2)
    for _, x in gc._sides():
        gc.ellipsoid(base, "eye", (EYE_X * x, EYE_Y, EYE_Z), (EYE_R, EYE_R, EYE_R), sub=1)
    skull = [pts for mat in sorted(base.groups) for pts, _, _ in base.groups[mat]]

    def positions(stretch):
        pts = [(p[0], p[1], 1.685 + (p[2] - 1.685) * stretch) for tri in skull for p in tri]
        return " ".join(mk._fmt(c * units) for p in pts for c in p), len(pts)
    base_pos, n = positions(1.0)
    shut_pos, _ = positions(1.4)
    idx = " ".join(str(i) for i in range(n))

    def geom(gid, pos):
        return (f'<geometry id="{gid}"><mesh>'
                f'<source id="{gid}-p"><float_array id="{gid}-pa" count="{n * 3}">{pos}</float_array>'
                f'<technique_common><accessor source="#{gid}-pa" count="{n}" stride="3">'
                f'<param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/>'
                f'</accessor></technique_common></source>'
                f'<vertices id="{gid}-v"><input semantic="POSITION" source="#{gid}-p"/></vertices>'
                f'<triangles count="{n // 3}" material="m"><input semantic="VERTEX" source="#{gid}-v" offset="0"/>'
                f'<p>{idx}</p></triangles></mesh></geometry>')
    frames = 31
    times = " ".join(mk._fmt(k / 30.0) for k in range(frames))
    weights = " ".join(mk._fmt(1.0 - abs(1.0 - 2.0 * k / (frames - 1))) for k in range(frames))
    return f'''<?xml version="1.0" encoding="utf-8"?>
<COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
<asset><contributor><authoring_tool>tools/gen_face_test.py</authoring_tool></contributor><unit name="unit" meter="{1.0 / units}"/><up_axis>Z_UP</up_axis></asset>
<library_effects><effect id="fx"><profile_COMMON><technique sid="t"><lambert><diffuse><color>0.69 0.5 0.38 1</color></diffuse></lambert></technique></profile_COMMON></effect></library_effects>
<library_materials><material id="mat"><instance_effect url="#fx"/></material></library_materials>
<library_geometries>{geom("g-base", base_pos)}{geom("g-shut", shut_pos)}</library_geometries>
<library_controllers><controller id="morph"><morph source="#g-base" method="NORMALIZED">
<source id="morph-t"><IDREF_array id="morph-ta" count="1">g-shut</IDREF_array><technique_common><accessor source="#morph-ta" count="1" stride="1"><param name="IDREF" type="IDREF"/></accessor></technique_common></source>
<source id="morph-w"><float_array id="morph-wa" count="1">0</float_array><technique_common><accessor source="#morph-wa" count="1" stride="1"><param name="MORPH_WEIGHT" type="float"/></accessor></technique_common></source>
<targets><input semantic="MORPH_TARGET" source="#morph-t"/><input semantic="MORPH_WEIGHT" source="#morph-w"/></targets>
</morph></controller></library_controllers>
<library_animations><animation id="blink">
<source id="blink-in"><float_array id="blink-ina" count="{frames}">{times}</float_array><technique_common><accessor source="#blink-ina" count="{frames}" stride="1"><param name="TIME" type="float"/></accessor></technique_common></source>
<source id="blink-out"><float_array id="blink-outa" count="{frames}">{weights}</float_array><technique_common><accessor source="#blink-outa" count="{frames}" stride="1"><param name="WEIGHT" type="float"/></accessor></technique_common></source>
<sampler id="blink-s"><input semantic="INPUT" source="#blink-in"/><input semantic="OUTPUT" source="#blink-out"/></sampler>
<channel source="#blink-s" target="morph-w(0)"/>
</animation></library_animations>
<library_visual_scenes><visual_scene id="scene"><node id="{MORPH_ID}" name="{MORPH_ID}">
<instance_controller url="#morph"><bind_material><technique_common><instance_material symbol="m" target="#mat"/></technique_common></bind_material></instance_controller>
</node></visual_scene></library_visual_scenes>
<scene><instance_visual_scene url="#scene"/></scene>
</COLLADA>
'''


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    out = sys.argv[1]
    units = gen_valley.UNITS_PER_METRE
    mats = {m: tex_path(m) for m in COLOURS}
    files = {
        f"meshes/datum/{MODEL_ID}.dae": rigkit.collada(skeleton(), head_parts(), clips(), mats, units, MODEL_ID,
                                                       ((-0.2, -0.15, 0.0), (0.2, 0.15, 1.85)),
                                                       "tools/gen_face_test.py"),
        f"meshes/datum/{MODEL_ID}.txt": rigkit.text_keys(clips()),
        f"meshes/datum/{MORPH_ID}.dae": morph_collada(units),
        # The morph model as an actor too: one group over its weight animation.
        f"meshes/datum/{MORPH_ID}.txt": b"idle: start 0.000000\nidle: stop 1.000000\n",
    }
    for mat, rgb in COLOURS.items():
        files[tex_path(mat)] = gen_valley.png(8, 8, [bytes(rgb) * 8 for _ in range(8)])
    records = [esm3.crea(MODEL_ID, f"datum/{MODEL_ID}.dae", flags=esm3.CREATURE_WALKS),
               esm3.stat(MORPH_ID, f"datum/{MORPH_ID}.dae"),
               esm3.crea(MORPH_ID + "_actor", f"datum/{MORPH_ID}.dae", flags=esm3.CREATURE_WALKS)]
    files["face_test.omwaddon"] = (esm3.header(len(records), [(gen_valley.MASTER, 0)], author="Datum Stranding",
                                               description="facial feasibility test (not shipped)")
                                   + b"".join(records))
    for rel, data in files.items():
        path = os.path.join(out, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w" if isinstance(data, str) else "wb") as f:
            f.write(data)
        print("wrote", path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
