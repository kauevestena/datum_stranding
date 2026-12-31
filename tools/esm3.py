"""Minimal TES3 (ESM3) writer for the generated game content.

Only the records the generated valley needs: the file header, game
settings, land textures, regions, creatures, weapons, clothing and its body
parts, exterior cells (with object references), land and statics. Pure standard-library Python, so CI regenerates the addon and
checks it byte for byte.

Layout as read by OpenMW 0.51.0 (components/esm3). Every record is
  name[4] size:u32 header1:u32 flags:u32, then subrecords name[4] size:u32 data.
"""
import struct

LAND_SIZE = 65          # vertices per cell side
LAND_TEXTURE_SIZE = 16  # texture grid per cell side
CELL_UNITS = 8192       # engine units per exterior cell side
HEIGHT_SCALE = 8        # VHGT stores heights in steps of 8 units
VERTEX_UNITS = CELL_UNITS // (LAND_SIZE - 1)  # 128


def zstr(s):
    return s.encode("utf-8") + b"\0"


def sub(name, data):
    assert len(name) == 4
    return name.encode("ascii") + struct.pack("<I", len(data)) + data


def record(name, subrecords, flags=0):
    body = b"".join(subrecords)
    return name.encode("ascii") + struct.pack("<III", len(body), 0, flags) + body


def header(records, masters, author="", description=""):
    """TES3 header. masters: list of (filename, size). OpenMW ignores the size."""
    hedr = struct.pack("<fI", 1.3, 0)
    hedr += author.encode("utf-8")[:31].ljust(32, b"\0")
    hedr += description.encode("utf-8")[:255].ljust(256, b"\0")
    hedr += struct.pack("<I", records)
    subs = [sub("HEDR", hedr)]
    for name, size in masters:
        subs += [sub("MAST", zstr(name)), sub("DATA", struct.pack("<Q", size))]
    return record("TES3", subs)


def gmst_float(name, value):
    """Game setting with a float value (FLTV). A later content file overrides the master's."""
    assert name.startswith("f")
    return record("GMST", [sub("NAME", zstr(name)), sub("FLTV", struct.pack("<f", value))])


def scpt(record_id, text):
    """MWScript from source only: the header counts no variables and the
    compiled data is empty, so the engine compiles the text on load (as the
    template's own scripts do). Overrides a master's script of the same id."""
    schd = record_id.encode("ascii")[:31].ljust(32, b"\0") + struct.pack("<5I", 0, 0, 0, 0, 0)
    return record("SCPT", [sub("SCHD", schd), sub("SCDT", b""), sub("SCTX", text.encode("ascii"))])


def ltex(record_id, index, texture):
    return record("LTEX", [sub("NAME", zstr(record_id)), sub("INTV", struct.pack("<I", index)),
                           sub("DATA", zstr(texture))])


def regn(record_id, weather, map_rgb):
    """weather: 10 chances (clear, cloudy, foggy, overcast, rain, thunder, ash,
    blight, snow, blizzard) summing to 100."""
    assert len(weather) == 10 and sum(weather) == 100
    r, g, b = map_rgb
    return record("REGN", [sub("NAME", zstr(record_id)), sub("WEAT", bytes(weather)),
                           sub("CNAM", bytes((r, g, b, 0)))])


def stat(record_id, model):
    return record("STAT", [sub("NAME", zstr(record_id)), sub("MODL", zstr(model))])


def acti(record_id, model, name):
    """Activator: a static the player can activate, by name."""
    return record("ACTI", [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr(name))])


def soun(record_id, sound_file, volume, min_range, max_range):
    """Sound: a file under sound/, its volume (0-255) and range (min, max: x20 and
    x50 engine units, the template's fAudioMinDistanceMult and fAudioMaxDistanceMult)."""
    return record("SOUN", [sub("NAME", zstr(record_id)), sub("FNAM", zstr(sound_file)),
                           sub("DATA", bytes((volume, min_range, max_range)))])


def ligh(record_id, radius_units, rgb, flags=0):
    """Invisible light (no model): LHDT weight, value, time, radius, colour, flags."""
    r, g, b = rgb
    lhdt = struct.pack("<fiiiBBBBi", 0.0, 0, -1, radius_units, r, g, b, 0, flags)
    return record("LIGH", [sub("NAME", zstr(record_id)), sub("LHDT", lhdt)])


def weap(record_id, model, name, weapon_type, weight=1.0, value=0, health=60000, speed=1.0, reach=1.0,
         chop=(0, 0), slash=(0, 0), thrust=(0, 0), flags=0, icon=None):
    """Weapon (and ammunition). WPDT: weight, value, type, health, speed, reach,
    enchantment, chop, slash and thrust (min, max), flags. Health is the
    condition, high so a field tool never breaks in the slice. icon: path
    under icons/ for the inventory (ITEX)."""
    wpdt = struct.pack("<fiHHffH6Bi", weight, value, weapon_type, health, speed, reach, 0,
                       *chop, *slash, *thrust, flags)
    assert len(wpdt) == 32
    subs = [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr(name)), sub("WPDT", wpdt)]
    if icon:
        subs.append(sub("ITEX", zstr(icon)))
    return record("WEAP", subs)


def misc(record_id, model, name, icon, weight=1.0, value=0):
    """Miscellaneous item. MCDT: weight, value, flags. icon: path under icons/."""
    return record("MISC", [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr(name)),
                           sub("MCDT", struct.pack("<fii", weight, value, 0)), sub("ITEX", zstr(icon))])


# Body part slots (BYDT part) and the clothing slots that cover them (INDX).
BODY_GROIN = 4
PART_GROIN = 4
BODY_TYPE_CLOTHING = 1
CLOTHING_PANTS = 0


def bodypart(record_id, model, part, part_type=BODY_TYPE_CLOTHING):
    """Body part: a mesh skinned to the actor's skeleton, worn in one slot.
    BYDT: part, vampire, flags, type; a clothing part names no race."""
    return record("BODY", [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr("")),
                           sub("BYDT", bytes((part, 0, 0, part_type)))])


def clot(record_id, model, name, clothing_type, parts, weight=0.0, value=0, icon=None):
    """Clothing. CTDT: type, weight, value, enchantment points. parts: the
    (INDX slot, male body part id) pairs it shows; a female wearer falls back
    to the male part. An empty name keeps it out of the engine's item lists."""
    subs = [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr(name)),
            sub("CTDT", struct.pack("<ifHH", clothing_type, weight, value, 0))]
    if icon:
        subs.append(sub("ITEX", zstr(icon)))
    for index, body in parts:
        subs += [sub("INDX", bytes((index,))), sub("BNAM", zstr(body))]
    return record("CLOT", subs)


# The Example Suite game template's own player (template.omwgame, CC0 1.0).
PLAYER = (("NAME", "506c6179657200"), ("MODL", None), ("RNAM", "44656661756c745261636500"), ("CNAM", "44656661756c74436c61737300"),
          ("ANAM", "00"), ("BNAM", "00"), ("KNAM", "00"),
          ("NPDT", "010019191919321919190a0a0a0a0a0a0a0a320a0a0a0a0a0a0a0a0a0a0a230a0a0a0a0a0a0023001900e8030000000000000000"),
          ("FLAG", "00000000"), ("NPCS", "49434f4e54455354" + "00" * 24), ("AIDT", "1e001e1e0000000000000000"))


def player(model):
    """The template's player, as it is, with a rig of its own: the engine takes
    from `model` the clips it has, and every other one from the template's."""
    return record("NPC_", [sub(n, zstr(model) if h is None else bytes.fromhex(h)) for n, h in PLAYER])


CREATURE_WALKS = 0x40


def crea(record_id, model, name="", level=1, attributes=(50,) * 8, health=50, fatigue=100,
         combat=50, attack=(1, 1), flags=CREATURE_WALKS, fight=0, flee=0, alarm=0, scale=1.0):
    """Creature. attributes: strength, intelligence, willpower, agility, speed,
    endurance, personality, luck. attack: (min, max) damage of all three attacks.
    AIDT: hello, fight, flee, alarm, three unused bytes, services."""
    assert len(attributes) == 8
    npdt = struct.pack("<2i8i7i6ii", 0, level, *attributes, health, 0, fatigue, 0, combat, 0, 0,
                       *(attack * 3), 0)
    aidt = struct.pack("<HBBB3sI", 0, fight, flee, alarm, b"\0\0\0", 0)
    size = [] if scale == 1.0 else [sub("XSCL", struct.pack("<f", scale))]
    return record("CREA", [sub("NAME", zstr(record_id)), sub("MODL", zstr(model)), sub("FNAM", zstr(name)),
                           sub("NPDT", npdt), sub("FLAG", struct.pack("<I", flags)), *size, sub("AIDT", aidt)])


def cell(grid_x, grid_y, region, refs=()):
    """Exterior cell. refs: list of (refnum, object_id, (x, y, z), (rx, ry, rz), scale)."""
    subs = [sub("NAME", zstr("")), sub("DATA", struct.pack("<Iii", 0, grid_x, grid_y)),
            sub("RGNN", zstr(region))]
    for refnum, object_id, pos, rot, scale in refs:
        subs.append(sub("FRMR", struct.pack("<I", refnum)))
        subs.append(sub("NAME", zstr(object_id)))
        if scale != 1.0:
            subs.append(sub("XSCL", struct.pack("<f", scale)))
        subs.append(sub("DATA", struct.pack("<6f", *pos, *rot)))
    return record("CELL", subs)


def interior_cell(cell_id, name, ambient, sunlight, fog, fog_density, refs=()):
    """Interior cell (DATA flag 0x01) with its lighting (AMBI: ambient, sunlight
    and fog colours as RGBA, then the fog density). refs as for cell(). The
    cell's id is its name in the file; `name` is unused by the engine for an
    interior and kept for the reader."""
    def rgba(c):
        return struct.pack("<BBBB", c[0], c[1], c[2], 0)
    subs = [sub("NAME", zstr(cell_id)), sub("DATA", struct.pack("<Iii", 0x01, 0, 0)),
            sub("AMBI", rgba(ambient) + rgba(sunlight) + rgba(fog) + struct.pack("<f", fog_density))]
    for refnum, object_id, pos, rot, scale in refs:
        subs.append(sub("FRMR", struct.pack("<I", refnum)))
        subs.append(sub("NAME", zstr(object_id)))
        if scale != 1.0:
            subs.append(sub("XSCL", struct.pack("<f", scale)))
        subs.append(sub("DATA", struct.pack("<6f", *pos, *rot)))
    return record("CELL", subs)


def transpose_textures(grid):
    """16x16 row-major (row = south to north) to the 4x4-block order ESM3 stores."""
    out = []
    for y1 in range(4):
        for x1 in range(4):
            for y2 in range(4):
                for x2 in range(4):
                    out.append(grid[(y1 * 4 + y2) * 16 + (x1 * 4 + x2)])
    return out


def land(grid_x, grid_y, heights_q, normals, colours, textures):
    """heights_q: 65*65 integers in steps of HEIGHT_SCALE units, row-major,
    row 0 = south edge, column 0 = west edge. normals/colours: 65*65 (a, b, c)
    byte triples. textures: 16*16 indices (0 = engine default, n = LTEX n-1)."""
    n = LAND_SIZE
    assert len(heights_q) == n * n and len(normals) == n * n and len(colours) == n * n
    deltas = bytearray()
    for y in range(n):
        for x in range(n):
            if x == 0:
                d = 0 if y == 0 else heights_q[y * n] - heights_q[(y - 1) * n]
            else:
                d = heights_q[y * n + x] - heights_q[y * n + x - 1]
            if not -128 <= d <= 127:
                raise ValueError(f"height step {d} out of range in cell ({grid_x}, {grid_y})")
            deltas += struct.pack("<b", d)
    vhgt = struct.pack("<f", float(heights_q[0])) + bytes(deltas) + b"\0\0\0"
    vnml = bytearray()
    for a, b, c in normals:
        vnml += struct.pack("<bbb", a, b, c)
    vclr = bytearray()
    for a, b, c in colours:
        vclr += bytes((a, b, c))
    wnam = bytearray()
    for wy in range(9):
        for wx in range(9):
            h = heights_q[(wy * 8) * n + wx * 8] * HEIGHT_SCALE
            wnam += struct.pack("<b", max(-128, min(127, int(h / 128))))
    vtex = struct.pack("<256H", *transpose_textures(textures))
    return record("LAND", [
        sub("INTV", struct.pack("<ii", grid_x, grid_y)),
        sub("DATA", struct.pack("<I", 0x1 | 0x2 | 0x4)),
        sub("VNML", bytes(vnml)),
        sub("VHGT", vhgt),
        sub("WNAM", bytes(wnam)),
        sub("VCLR", bytes(vclr)),
        sub("VTEX", vtex),
    ])


def read_records(data):
    """Yield (name, flags, [(subname, bytes)]) for a TES3 file. Used by tests and tools."""
    pos = 0
    while pos < len(data):
        name, size, _, flags = struct.unpack_from("<4sIII", data, pos)
        body = data[pos + 16:pos + 16 + size]
        subs, p = [], 0
        while p < len(body):
            sn, ss = struct.unpack_from("<4sI", body, p)
            subs.append((sn.decode("ascii"), body[p + 8:p + 8 + ss]))
            p += 8 + ss
        yield name.decode("ascii"), flags, subs
        pos += 16 + size


def decode_heights(vhgt):
    """Inverse of land(): VHGT bytes to absolute heights in engine units (row-major)."""
    n = LAND_SIZE
    offset = struct.unpack_from("<f", vhgt, 0)[0]
    d = struct.unpack_from(f"<{n * n}b", vhgt, 4)
    out = [0.0] * (n * n)
    row = offset
    for y in range(n):
        row += d[y * n]
        col = row
        out[y * n] = row * HEIGHT_SCALE
        for x in range(1, n):
            col += d[y * n + x]
            out[y * n + x] = col * HEIGHT_SCALE
    return out
