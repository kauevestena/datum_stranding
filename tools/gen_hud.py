"""Generated HUD icons and bar textures (M2.1), white on transparent so the
HUD tints them. One distinct shape per feedback state, so each reads
without color or sound (specs/controls-and-hud.md#feedback-states).

Each icon is a coverage function over [-1, 1] x [-1, 1] (y up), sampled 4 x 4
per pixel for smooth edges. Called by tools/gen_valley.py.
"""
import math
import struct
import zlib

from procnoise import value_noise

SIZE = 64
SS = 4          # samples per pixel, per axis
STROKE = 0.13   # outline half-width, in icon units

ICONS = ["protected", "exposed", "initializing", "no_corrections", "corrected", "marginal", "rejected",
         "accepted", "clue", "disarming", "disarmed", "chevron", "out_of_range", "obstructed", "jammed",
         "map_pending", "map_accepted", "map_base", "map_base_off", "map_you", "map_repeater", "map_spoofer",
         "smell"]


def tex_path(name):
    return f"textures/datum/hud_{name}.png"


def png_rgba(width, height, rows):
    raw = b"".join(b"\0" + bytes(row) for row in rows)

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def seg_dist(px, py, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - ax - t * dx, py - ay - t * dy)


def polyline(points, closed=False):
    segs = list(zip(points, points[1:])) + ([(points[-1], points[0])] if closed else [])
    return lambda x, y: min(seg_dist(x, y, *a, *b) for a, b in segs) <= STROKE


def inside(points):
    def test(x, y):
        hit = False
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            if (ay > y) != (by > y) and x < ax + (y - ay) * (bx - ax) / (by - ay):
                hit = not hit
        return hit
    return test


SHIELD = [(-0.7, 0.8), (0.7, 0.8), (0.7, 0.1), (0.0, -0.85), (-0.7, 0.1)]
DIAMOND = [(0.0, 0.85), (0.85, 0.0), (0.0, -0.85), (-0.85, 0.0)]
SQUARE = [(-0.65, 0.65), (0.65, 0.65), (0.65, -0.65), (-0.65, -0.65)]
TRIANGLE = [(0.0, 0.85), (0.8, -0.65), (-0.8, -0.65)]


def ring(r, gap=None, cx=0.0):
    """A circle outline of radius r centred at (cx, 0); gap: (start, end) angles in degrees left open."""
    def test(x, y):
        x -= cx
        if abs(math.hypot(x, y) - r) > STROKE:
            return False
        if gap is None:
            return True
        a = math.degrees(math.atan2(y, x)) % 360
        return not (gap[0] <= a <= gap[1])
    return test


def union(*fs):
    return lambda x, y: any(f(x, y) for f in fs)


def shapes():
    crack = [(-0.15, 0.85), (0.1, 0.35), (-0.12, 0.0), (0.12, -0.45)]
    broken_shield = lambda x, y: (polyline(SHIELD, closed=True)(x, y)
                                  and seg_dist(x, y, *crack[0], *crack[1]) > 0.12
                                  and seg_dist(x, y, *crack[1], *crack[2]) > 0.12
                                  and seg_dist(x, y, *crack[2], *crack[3]) > 0.12)
    hourglass = union(inside([(-0.6, 0.85), (0.6, 0.85), (0.0, 0.0)]), inside([(0.0, 0.0), (0.6, -0.85), (-0.6, -0.85)]),
                      polyline([(-0.7, 0.85), (0.7, 0.85)]), polyline([(-0.7, -0.85), (0.7, -0.85)]))
    book = union(polyline([(0.0, -0.6), (-0.85, -0.45), (-0.85, 0.65), (0.0, 0.5), (0.85, 0.65), (0.85, -0.45),
                           (0.0, -0.6), (0.0, 0.5)]))
    return {
        "protected": polyline(SHIELD, closed=True),
        "exposed": broken_shield,
        "initializing": hourglass,
        "no_corrections": ring(0.7),
        "corrected": inside(DIAMOND),
        "marginal": polyline(DIAMOND, closed=True),
        "rejected": union(polyline([(-0.7, -0.7), (0.7, 0.7)]), polyline([(-0.7, 0.7), (0.7, -0.7)])),
        "accepted": polyline([(-0.75, 0.0), (-0.2, -0.6), (0.8, 0.7)]),
        "clue": book,
        "disarming": ring(0.65, gap=(60, 120)),
        "disarmed": union(ring(0.65, gap=(45, 135)), polyline([(-0.25, 0.75), (-0.05, 0.45)]),
                          polyline([(0.25, 0.75), (0.05, 0.45)])),
        "chevron": polyline([(-0.7, 0.45), (0.0, -0.35), (0.7, 0.45)]),
        # The RTK panel's invalid states (M2.2): a small ring with an arrow
        # leaving it, a hollow diamond struck through, a lightning bolt.
        "out_of_range": union(ring(0.32, cx=-0.45), polyline([(-0.13, 0.0), (0.85, 0.0)]),
                              polyline([(0.5, 0.35), (0.85, 0.0), (0.5, -0.35)])),
        "obstructed": union(polyline(DIAMOND, closed=True), polyline([(-0.75, -0.75), (0.75, 0.75)])),
        "jammed": inside([(0.2, 0.9), (-0.5, -0.05), (-0.05, -0.05), (-0.25, -0.9), (0.5, 0.15), (0.05, 0.15)]),
        # Map symbols (M3.3): a mark pending is a hollow square, a recorded one
        # filled; the base a triangle, filled once online; the player a ringed
        # dot; the repeater a mast with its two arms.
        "map_pending": polyline(SQUARE, closed=True),
        "map_accepted": inside(SQUARE),
        "map_base": inside(TRIANGLE),
        "map_base_off": polyline(TRIANGLE, closed=True),
        "map_you": union(ring(0.75), lambda x, y: math.hypot(x, y) <= 0.38),
        "map_repeater": union(polyline([(0.0, -0.85), (0.0, 0.85)]), polyline([(-0.6, 0.35), (0.0, 0.85), (0.6, 0.35)]),
                              polyline([(-0.5, -0.85), (0.5, -0.85)])),
        # The planted spoofer (C5.11b): a box under an antenna, waves either side.
        "map_spoofer": union(inside([(-0.45, -0.85), (0.45, -0.85), (0.45, -0.25), (-0.45, -0.25)]),
                             polyline([(0.0, -0.25), (0.0, 0.5)]),
                             polyline([(-0.4, 0.15), (-0.62, 0.5), (-0.4, 0.85)]),
                             polyline([(0.4, 0.15), (0.62, 0.5), (0.4, 0.85)])),
        # A fly's smell (C7.3): three waves rising.
        "smell": union(*[polyline([(cx - 0.12, -0.85), (cx + 0.14, -0.45), (cx - 0.14, 0.0), (cx + 0.14, 0.45), (cx - 0.08, 0.85)])
                         for cx in (-0.62, 0.0, 0.62)]),
    }


# Inventory icons (M2.3), under icons/: the item records name them.
ITEM_ICONS = {
    # The base receiver: a disc on a tripod.
    "base_receiver": lambda: union(inside([(-0.45, 0.62), (0.45, 0.62), (0.38, 0.85), (-0.38, 0.85)]),
                                   polyline([(0.0, 0.55), (0.0, 0.3)]),
                                   polyline([(0.0, 0.3), (-0.7, -0.85)]), polyline([(0.0, 0.3), (0.7, -0.85)]),
                                   polyline([(0.0, 0.3), (0.0, -0.85)])),
    # The pistol, side on, muzzle left: slide, grip and trigger guard.
    "pistol": lambda: union(inside([(-0.85, 0.6), (0.7, 0.6), (0.7, 0.22), (-0.85, 0.22)]),
                            inside([(0.22, 0.24), (0.7, 0.24), (0.85, -0.8), (0.38, -0.8)]),
                            polyline([(-0.05, 0.22), (-0.05, -0.22), (0.26, -0.22)])),
    # Three rounds standing side by side.
    "pistol_round": lambda: union(*[union(inside([(cx - 0.17, 0.25), (cx + 0.17, 0.25), (cx + 0.17, -0.8),
                                                  (cx - 0.17, -0.8)]),
                                          inside([(cx - 0.17, 0.25), (cx + 0.17, 0.25), (cx, 0.75)]))
                                    for cx in (-0.5, 0.0, 0.5)]),
    # The facão: a long blade with a curved tip and a wrapped handle, diagonal.
    "facao": lambda: union(inside([(-0.9, 0.55), (-0.55, 0.9), (0.32, 0.05), (0.08, -0.22)]),
                           polyline([(0.0, -0.3), (0.4, 0.12)]),
                           polyline([(0.24, -0.06), (0.8, -0.72)])),
    # Field clothes (A03): a shirt.
    "field_clothes": lambda: inside([(-0.3, 0.8), (-0.85, 0.45), (-0.65, 0.1), (-0.45, 0.25), (-0.45, -0.8),
                                     (0.45, -0.8), (0.45, 0.25), (0.65, 0.1), (0.85, 0.45), (0.3, 0.8),
                                     (0.0, 0.6)]),
}


def icon_path(name):
    return f"icons/datum/{name}.png"


def icon_ref(name):
    """The ITEX value: the path the engine resolves under icons/."""
    return f"datum/{name}.png"


def icon(test):
    return png_rgba(SIZE, SIZE, icon_rows(test))


def icon_rows(test):
    rows = []
    for py in range(SIZE):
        row = bytearray()
        for px in range(SIZE):
            hits = 0
            for sy in range(SS):
                for sx in range(SS):
                    x = ((px + (sx + 0.5) / SS) / SIZE) * 2 - 1
                    y = 1 - ((py + (sy + 0.5) / SS) / SIZE) * 2
                    hits += test(x, y)
            row += bytes((255, 255, 255, round(255 * hits / (SS * SS))))
        rows.append(row)
    return rows


# The hunch (M4b.3): an atlas of HUNCH_CELLS directions, cell k pointing
# k * 360 / HUNCH_CELLS degrees clockwise from up. Row 0 is a segment of a
# ring, convex outward; row 1 a chevron pointing outward. The HUD cannot
# rotate an image, so it picks the cell (domain/hud.lua H.hunchCell).
HUNCH_CELLS = 24
HUNCH_ARC_HALF_DEG = 16


def hunch_arc(k):
    a = math.radians(k * 360 / HUNCH_CELLS)
    ux, uy = math.sin(a), math.cos(a)
    cx, cy, r = -2.4 * ux, -2.4 * uy, 2.4   # the apex on the cell centre
    lim = math.cos(math.radians(HUNCH_ARC_HALF_DEG))

    def test(x, y):
        dx, dy = x - cx, y - cy
        d = math.hypot(dx, dy)
        return abs(d - r) <= 0.16 and (dx * ux + dy * uy) / d >= lim
    return test


def hunch_chevron(k):
    a = math.radians(k * 360 / HUNCH_CELLS)
    ca, sa = math.cos(a), math.sin(a)
    pts = [(x * ca + y * sa, -x * sa + y * ca) for x, y in [(-0.6, -0.3), (0.0, 0.35), (0.6, -0.3)]]
    return lambda x, y: any(seg_dist(x, y, *p, *q) <= 0.17 for p, q in zip(pts, pts[1:]))


def hunch_atlas():
    rows = []
    for row_test in (hunch_arc, hunch_chevron):
        cells = [icon_rows(row_test(k)) for k in range(HUNCH_CELLS)]
        for py in range(SIZE):
            rows.append(b"".join(bytes(c[py]) for c in cells))
    return png_rgba(SIZE * HUNCH_CELLS, SIZE * 2, rows)


# The engine's inventory frames a worn item with this texture; the template
# has none, and each surveyor wears their body from the start (A03).
EQUIP_FRAME = "textures/menu_icon_equip.dds"


def dds_rgba(width, height, rows):
    """Uncompressed 32-bit DDS (BGRA, no mipmaps) from RGBA rows, top row first."""
    import struct
    pf = struct.pack("<II4sIIIII", 32, 0x41, b"\0\0\0\0", 32, 0x00FF0000, 0x0000FF00, 0x000000FF, 0xFF000000)
    head = struct.pack("<IIIIIII", 124, 0x100F, height, width, width * 4, 0, 0) + b"\0" * 44 + pf
    head += struct.pack("<IIIII", 0x1000, 0, 0, 0, 0)
    data = bytearray()
    for row in rows:
        for x in range(width):
            r, g, b, a = row[4 * x:4 * x + 4]
            data += bytes((b, g, r, a))
    return b"DDS " + head + bytes(data)


def equip_frame():
    """A thin amber border over a faint dark fill, the HUD's palette."""
    rows = []
    for y in range(SIZE):
        row = bytearray()
        for x in range(SIZE):
            edge = min(x, y, SIZE - 1 - x, SIZE - 1 - y)
            if edge < 2:
                row += bytes((222, 186, 92, 255))
            elif edge < 3:
                row += bytes((120, 98, 48, 200))
            else:
                row += bytes((222, 186, 92, 40))
        rows.append(bytes(row))
    return dds_rgba(SIZE, SIZE, rows)


# C6.9: the haze that closes in from the edges of the picture while the jam
# bursts into the pack (specs/divide.md#the-harder-fight), stretched over the
# whole screen by scripts/datum/interference.lua.
HAZE_SIZE = (256, 144)


def haze():
    """A soft grey-green veil, thick at the edges and corners and clear in the
    middle, in slow horizontal bands as a badly tuned picture has."""
    w, h = HAZE_SIZE

    rows = []
    for j in range(h):
        y = (j + 0.5) / h * 2 - 1
        row = bytearray()
        for i in range(w):
            x = (i + 0.5) / w * 2 - 1
            edge = (abs(x) ** 3.2 + abs(y) ** 3.2) ** (1 / 3.2)
            k = max(0.0, min(1.0, (edge - 0.52) / 0.48))
            k = k * k * (3 - 2 * k)
            n = 0.6 * value_noise(i / 40, j / 7, 6907) + 0.4 * value_noise(i / 13, j / 3, 6911)
            shade = round(118 + 90 * n)
            alpha = round(235 * k * (0.70 + 0.30 * n))
            row += bytes((round(shade * 0.93), shade, round(shade * 0.96), alpha))
        rows.append(row)
    return png_rgba(w, h, rows)


def smell():
    """A fly's smell (C7.3): a sick yellow-green over the whole picture, thin in
    the middle and thick at the edges, in slow wisps."""
    w, h = HAZE_SIZE
    rows = []
    for j in range(h):
        y = (j + 0.5) / h * 2 - 1
        row = bytearray()
        for i in range(w):
            x = (i + 0.5) / w * 2 - 1
            edge = min(1.0, (abs(x) ** 2.6 + abs(y) ** 2.6) ** (1 / 2.6))
            n = 0.6 * value_noise(i / 34, j / 24, 7304) + 0.4 * value_noise(i / 12, j / 9, 7305)
            k = 0.16 + 0.60 * edge * edge * (0.55 + 0.45 * n)
            row += bytes((round(96 + 44 * n), round(124 + 40 * n), round(34 + 22 * n), round(255 * min(0.8, k))))
        rows.append(row)
    return png_rgba(w, h, rows)


def textures():
    out = {tex_path(name): icon(test) for name, test in shapes().items()}
    out[EQUIP_FRAME] = equip_frame()
    out[tex_path("hunch")] = hunch_atlas()
    # A solid white square for bars and panels, tinted by the HUD.
    out[tex_path("white")] = png_rgba(4, 4, [bytes((255, 255, 255, 255)) * 4] * 4)
    for name, shape in ITEM_ICONS.items():
        out[icon_path(name)] = icon(shape())
    assert sorted(n for n in shapes()) == sorted(ICONS)
    out["textures/datum/jam_haze.png"] = haze()
    out["textures/datum/smell_haze.png"] = smell()
    return out
