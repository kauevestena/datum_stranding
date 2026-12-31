"""The White Dovers' basement (specs/basement.md): the hub's interior cell,
its room, register table, stairs and the hatch in the home field's yard, as
COLLADA meshes on the props' textures, ACTI/STAT/LIGH records and an
interior CELL. tools/gen_valley.py writes it into content/datum.omwaddon and
writes the layout the engine scripts read (scripts/datum/basement_layout.lua).

Coordinates inside the cell are metres from the room's centre at floor
level, x east and y north; one metre is UNITS_PER_METRE engine units.
"""
import gen_props

mk = gen_props.mk

CELL_ID = "ds_basement"
# The engine shows the cell's name on the map; like the props' tooltips it is
# not localized (M6).
CELL_NAME = "The White Dovers' basement"

ROOM_W, ROOM_D, ROOM_H = 10.0, 8.0, 3.0   # east-west, north-south, height
WALL = 0.3

# What stands where in the room (x, y, z), yaw in degrees clockwise from north.
LAYOUT = {
    # The Surveyor arrives at the foot of the stairs, facing the room.
    "arrival": {"at": [-3.2, -0.6, 0.0], "yawDeg": 90.0},
    "stairs": {"at": [-4.2, 1.2, 0.0], "yawDeg": 0.0},
    "register": {"at": [1.5, -0.4, 0.0], "yawDeg": 0.0},
    "lamp": {"at": [0.5, 0.0, 2.6]},
    # Where the uncle's tripod stands once the open job is closed
    # (specs/sawmill.md, scripts/datum/lastjob.lua), in sight of the stairs.
    "keepsake": {"at": [3.9, -2.4, 0.0], "yawDeg": 300.0},
    # The hatch in the home field's yard, in the mission's ENU metres.
    "hatchM": [-5.0, 0.0, 0.0],
    "hatchYawDeg": 90.0,
    # Within this many metres of an activator the action key uses it.
    "reachM": 2.0,
}

LAMP_ID = "ds_basement_lamp"
LAMP_RADIUS_M = 9.0
LAMP_RGB = (255, 214, 160)
# Ambient, "sunlight" (directional; none underground) and fog colours, and
# the fog density, of the interior.
AMBIENT_RGB = (52, 46, 40)
SUNLIGHT_RGB = (0, 0, 0)
FOG_RGB = (20, 18, 16)
FOG_DENSITY = 0.4

# Records: (id, kind, name). The names show on the engine's tooltip.
OBJECTS = [
    ("ds_basement_room", "STAT", None),
    ("ds_basement_hatch", "ACTI", "Basement hatch"),
    ("ds_basement_register", "ACTI", "Survey register"),
    ("ds_basement_stairs", "ACTI", "Stairs up"),
]
# The keepsake's record, on the tripod that tools/gen_sawmill.py builds; the
# engine script gives it its name in the player's language.
KEEPSAKE_ID, KEEPSAKE_MODEL, KEEPSAKE_NAME = "ds_basement_keepsake", "ds_sw_tripod", "My uncle's tripod"


LAYOUT_REL = "scripts/datum/basement_layout.lua"


def model_path(object_id):
    return f"datum/{object_id}.dae"


def room():
    """Stone walls, a plank floor, a low ceiling, and shelves of wire and
    Carbolife strips under cloth along the north wall."""
    m = mk.Mesh()
    hw, hd = ROOM_W / 2, ROOM_D / 2
    m.box("wood", (-hw - WALL, -hd - WALL, -0.2), (hw + WALL, hd + WALL, 0.0), tile=1.2)
    m.box("concrete", (-hw - WALL, -hd - WALL, ROOM_H), (hw + WALL, hd + WALL, ROOM_H + 0.2), tile=2.0)
    m.box("concrete", (-hw - WALL, hd, 0.0), (hw + WALL, hd + WALL, ROOM_H), tile=2.0)
    m.box("concrete", (-hw - WALL, -hd - WALL, 0.0), (hw + WALL, -hd, ROOM_H), tile=2.0)
    m.box("concrete", (hw, -hd, 0.0), (hw + WALL, hd, ROOM_H), tile=2.0)
    m.box("concrete", (-hw - WALL, -hd, 0.0), (-hw, hd, ROOM_H), tile=2.0)
    # Beams under the ceiling.
    for x in (-3.0, 0.0, 3.0):
        m.box("wood", (x - 0.12, -hd, ROOM_H - 0.25), (x + 0.12, hd, ROOM_H), tile=0.8, collide=False)
    # Shelves along the north wall: two boards on posts.
    y0, y1 = hd - 0.6, hd - 0.05
    for x in (-2.0, 0.5, 3.0, 4.6):
        m.box("wood", (x - 0.05, y0, 0.0), (x + 0.05, y1, 1.9), tile=0.6)
    for z in (0.7, 1.4):
        m.box("wood", (-2.1, y0, z), (4.7, y1, z + 0.05), tile=0.8)
    # Wire coils on the lower board, Carbolife strips under cloth on the upper.
    for k, x in enumerate((-1.5, -0.8, -0.1, 1.0, 1.7)):
        m.cylinder("rust", 0.22, 0.75, 0.75 + 0.18 + 0.04 * (k % 2), mk.Transform(at=(x, (y0 + y1) / 2, 0.0)),
                   segments=12, tile=0.5, collide=False)
    m.box("paint", (2.0, y0 + 0.05, 1.45), (4.4, y1 - 0.05, 1.53), tile=0.5, collide=False)
    m.box("paper", (1.9, y0, 1.53), (4.5, y1, 1.58), tile=0.6, collide=False)
    return m


def hatch():
    """A plank hatch in a timber frame, flush with the yard."""
    m = mk.Mesh()
    m.box("wood", (-0.75, -0.6, -0.05), (0.75, 0.6, 0.08), tile=0.8)
    for x in (-0.45, 0.0, 0.45):
        m.box("rust", (x - 0.03, -0.62, 0.08), (x + 0.03, 0.62, 0.1), tile=0.3, collide=False)
    m.box("rust", (0.5, -0.12, 0.1), (0.6, 0.12, 0.18), tile=0.2, collide=False)
    return m


def register():
    """The register table: a plank table with the survey register open on it."""
    m = mk.Mesh()
    m.box("wood", (-0.9, -0.5, 0.74), (0.9, 0.5, 0.8), tile=0.8)
    for x in (-0.82, 0.82):
        for y in (-0.42, 0.42):
            m.box("wood", (x - 0.04, y - 0.04, 0.0), (x + 0.04, y + 0.04, 0.74), tile=0.6)
    m.box("paper", (-0.35, -0.22, 0.8), (0.35, 0.22, 0.84), mk.Transform(yaw=8.0), tile=0.4, collide=False)
    m.box("rust", (0.45, 0.1, 0.8), (0.55, 0.2, 0.95), tile=0.2, collide=False)
    return m


def stairs():
    """Plank stairs up the west wall to the hatch in the ceiling."""
    m = mk.Mesh()
    steps = 10
    rise, run = ROOM_H / steps, 0.32
    for k in range(steps):
        y0 = -0.5 + k * run
        m.box("wood", (-0.55, y0, 0.0), (0.55, y0 + run, rise * (k + 1)), tile=0.6)
    m.box("wood", (-0.65, -0.5 + steps * run - 0.2, ROOM_H - 0.02), (0.65, -0.5 + steps * run + 0.9, ROOM_H + 0.02),
          tile=0.6, collide=False)
    return m


BUILDERS = {"ds_basement_room": room, "ds_basement_hatch": hatch, "ds_basement_register": register,
            "ds_basement_stairs": stairs}


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    return {f"meshes/{model_path(oid)}": mk.collada(BUILDERS[oid](), mats, units_per_metre, oid,
                                                     tool="tools/gen_basement.py")
            for oid, _, _ in OBJECTS}


def records(esm3, units_per_metre, refnum0):
    """The basement's object and light records and its interior cell (the
    hatch is placed by the home field). Returns (records, references used)."""
    u = units_per_metre
    recs = []
    for oid, kind, name in OBJECTS:
        recs.append(esm3.acti(oid, model_path(oid), name) if kind == "ACTI" else esm3.stat(oid, model_path(oid)))
    recs.append(esm3.acti(KEEPSAKE_ID, model_path(KEEPSAKE_MODEL), KEEPSAKE_NAME))
    recs.append(esm3.ligh(LAMP_ID, int(LAMP_RADIUS_M * u), LAMP_RGB))

    def ref(n, oid, at, yaw_deg=0.0):
        return (refnum0 + n, oid, (at[0] * u, at[1] * u, at[2] * u), (0.0, 0.0, yaw_deg * mk.PI / 180.0), 1.0)

    refs = [ref(0, "ds_basement_room", [0.0, 0.0, 0.0]),
            ref(1, "ds_basement_register", LAYOUT["register"]["at"], LAYOUT["register"]["yawDeg"]),
            ref(2, "ds_basement_stairs", LAYOUT["stairs"]["at"], LAYOUT["stairs"]["yawDeg"]),
            ref(3, LAMP_ID, LAYOUT["lamp"]["at"])]
    recs.append(esm3.interior_cell(CELL_ID, CELL_NAME, AMBIENT_RGB, SUNLIGHT_RGB, FOG_RGB, FOG_DENSITY, refs))
    return recs, len(refs)


def layout_lua():
    """scripts/datum/basement_layout.lua: what the engine scripts need."""
    def vec(v):
        return "{ " + ", ".join(repr(float(x)) for x in v) + " }"
    lay = LAYOUT
    lines = [
        "-- Generated by tools/gen_basement.py (specs/basement.md): do not edit.",
        "return {",
        f"  cellId = {CELL_ID!r},",
        f"  arrival = {vec(lay['arrival']['at'])}, arrivalYawDeg = {lay['arrival']['yawDeg']!r},",
        f"  stairs = {vec(lay['stairs']['at'])},",
        f"  register = {vec(lay['register']['at'])},",
        f"  keepsake = {vec(lay['keepsake']['at'])}, keepsakeYawDeg = {lay['keepsake']['yawDeg']!r}, keepsakeId = {KEEPSAKE_ID!r},",
        f"  hatchM = {vec(lay['hatchM'])}, hatchYawDeg = {lay['hatchYawDeg']!r},",
        f"  reachM = {lay['reachM']!r},",
        "  hatchId = 'ds_basement_hatch', registerId = 'ds_basement_register', stairsId = 'ds_basement_stairs',",
        "}",
        "",
    ]
    return "\n".join(lines).encode("utf-8")
