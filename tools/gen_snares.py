"""The snares people set on the paths of Survival (C7.11): four hand-made kinds,
each as it is set and as it lies once it has gone off or been disarmed.

Called by tools/gen_valley.py, which writes the files and the static records;
scripts/datum/snares.lua draws one once its trap is spotted (specs/difficulty.md,
"How a snare looks"). Two are made with care, the wire and the sapling, and two
are not, the cloth and the scrap. None bears a sign. The middle of a snare is
the middle of its trap site, which is also what a shot has to pass near.
Nobody is stopped by one: what holds the Surveyor is the trap's rule.
"""
import meshkit as mk
from procnoise import fbm, hash01, smoothstep, value_noise

SEED = 7411
# Its own textures; the others are those of the props and of the plants.
OWN = ["steel", "peeled", "cord", "green", "leaf", "cable", "copper", "ochre", "slate", "iron"]
SHARED = {"rust": "prop_rust", "plank": "flora_deadwood", "brass": "prop_brass", "canvas": "prop_canvas",
          "bark": "flora_bark"}
KINDS = ("wire", "sapling", "cloth", "scrap")   # in the order that the trap sites take them


def tex_path(mat):
    return f"textures/datum/{SHARED[mat]}.png" if mat in SHARED else f"textures/datum/snare_{mat}.png"


def material_rgb(mat, u, v):
    s = SEED + 61 * (OWN.index(mat) + 1)
    base = fbm(u * 6.0, v * 6.0, s, 4, period=6) * 0.5 + 0.5
    fine = value_noise(u * 48.0, v * 48.0, s + 5, 48)
    grain = value_noise(u * 48.0, v * 4.0, s + 3, 48)
    if mat == "steel":        # new wire: it catches the light
        g = 0.70 + 0.18 * base + 0.08 * fine
        return g, g * 1.0, g * 1.02
    if mat == "peeled":       # a stake with the bark off, a few days old
        g = 0.62 + 0.16 * grain + 0.06 * base
        return g, g * 0.90, g * 0.68
    if mat == "cord":
        g = 0.58 + 0.20 * grain + 0.08 * fine
        return g, g * 0.93, g * 0.76
    if mat == "green":        # a young tree's bark
        g = 0.38 + 0.16 * grain + 0.08 * base
        return g * 0.94, g * 1.02, g * 0.60
    if mat == "leaf":
        g = 0.34 + 0.22 * base + 0.08 * fine
        return g * 1.10, g * 0.84, g * 0.46
    if mat == "cable":
        g = 0.09 + 0.05 * base + 0.03 * fine
        return g, g, g * 1.05
    if mat == "copper":
        g = 0.56 + 0.18 * base + 0.08 * fine
        return g * 1.12, g * 0.68, g * 0.42
    if mat == "iron":         # a tool left out for years: rust, and worn metal showing
        worn = smoothstep(0.52, 0.72, value_noise(u * 10.0, v * 10.0, s + 9, 10))
        g = 0.28 + 0.14 * base + 0.08 * fine
        return g * 1.26 + 0.10 * worn, g * 0.74 + 0.22 * worn, g * 0.42 + 0.28 * worn
    stain = smoothstep(0.5, 0.8, base)
    weave = 0.5 * (value_noise(u * 64.0, v * 12.0, s + 7, 12) + value_noise(u * 12.0, v * 64.0, s + 8, 12))
    g = 0.46 + 0.16 * weave + 0.06 * fine - 0.14 * stain
    if mat == "ochre":
        return g * 1.10, g * 0.90, g * 0.58
    return g * 0.80, g * 0.92, g * 1.04   # slate: a washed-out blue


def textures(png, size=64):
    out = {}
    for mat in OWN:
        rows = []
        for py in range(size):
            row = bytearray()
            for px in range(size):
                row += bytes(max(0, min(255, int(c * 255))) for c in material_rgb(mat, px / size, py / size))
            rows.append(row)
        out[tex_path(mat)] = png(size, size, rows)
    return out


# ---------------------------------------------------------------- pieces

def _h(k, salt, lo=0.0, hi=1.0):
    return lo + (hi - lo) * hash01(k, salt, SEED)


def _lerp(a, b, t):
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def _frame(a, b):
    """Two directions across the way from a to b."""
    d = mk.normalize(mk.sub(b, a))
    up = (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)
    s = mk.normalize(mk.cross(d, up))
    return s, mk.cross(s, d)


def rod(m, mat, a, b, r0, r1=None, segments=6, caps=True):
    """A round piece from a to b, r0 thick there and r1 here."""
    r1 = r0 if r1 is None else r1
    s, u = _frame(a, b)
    length = mk.sqrt(sum((q - p) ** 2 for p, q in zip(a, b)))
    at = lambda o, r, k: tuple(o[i] + r * (mk.dcos(2 * mk.PI * k / segments) * s[i] + mk.dsin(2 * mk.PI * k / segments) * u[i])
                               for i in range(3))
    for k in range(segments):
        p, q, t, v = at(a, r0, k), at(a, r0, k + 1), at(b, r1, k + 1), at(b, r1, k)
        uv = ((k / segments, 0.0), ((k + 1) / segments, 0.0), ((k + 1) / segments, length * 4), (k / segments, length * 4))
        m.tri(mat, p, t, q, (uv[0], uv[2], uv[1]), collide=False)
        m.tri(mat, p, v, t, (uv[0], uv[3], uv[2]), collide=False)
        if caps:
            m.tri(mat, a, p, q, None, collide=False)
            m.tri(mat, b, t, v, None, collide=False)


def line(m, mat, pts, r, r_end=None, segments=5):
    """A bent piece along the points, its thickness going from r to r_end."""
    r_end = r if r_end is None else r_end
    n = len(pts) - 1
    for k in range(n):
        rod(m, mat, pts[k], pts[k + 1], r + (r_end - r) * k / n, r + (r_end - r) * (k + 1) / n, segments)


def curve(pts, steps=6):
    """Points along a smooth way through the given ones."""
    out = []
    p = [pts[0]] + list(pts) + [pts[-1]]
    for i in range(1, len(p) - 2):
        for k in range(steps):
            t = k / steps
            out.append(tuple(0.5 * (2 * p[i][j] + (p[i + 1][j] - p[i - 1][j]) * t
                                    + (2 * p[i - 1][j] - 5 * p[i][j] + 4 * p[i + 1][j] - p[i + 2][j]) * t * t
                                    + (3 * p[i][j] - p[i - 1][j] - 3 * p[i + 1][j] + p[i + 2][j]) * t * t * t) for j in range(3)))
    return out + [tuple(pts[-1])]


def ring(radius, z, n=24, at=(0.0, 0.0), wobble=0.0, salt=0, start=0.0, turn=360.0):
    out = []
    for k in range(n + 1):
        a = (start + turn * k / n) * mk.PI / 180.0
        q = k % n if turn == 360.0 else k
        r = radius * (1.0 + wobble * (_h(q, salt) - 0.5) * 2)
        out.append((at[0] + r * mk.dsin(a), at[1] + r * mk.dcos(a), z + wobble * 0.10 * _h(q, salt + 1)))
    return out


def twist(m, mat, pts, r, apart, turns):
    """Two wires laid round each other, evenly, along the points."""
    fine = []
    for a, b in zip(pts, pts[1:]):
        fine += [_lerp(a, b, k / 8) for k in range(8)]
    fine.append(pts[-1])
    for side in (0.0, 180.0):
        strand = []
        for k, p in enumerate(fine):
            s, u = _frame(fine[max(0, k - 1)], fine[min(len(fine) - 1, k + 1)])
            a = (side + 360.0 * turns * k / (len(fine) - 1)) * mk.PI / 180.0
            strand.append(tuple(p[i] + apart * (mk.dcos(a) * s[i] + mk.dsin(a) * u[i]) for i in range(3)))
        line(m, mat, strand, r, segments=4)


def leaf(m, at, size, yaw, tilt, mat="leaf"):
    """One dry leaf, seen from both sides."""
    tf = mk.Transform(at=at, yaw=yaw, tilt=tilt)
    p = [tf(q) for q in ((0.0, -size, 0.0), (size * 0.5, 0.0, size * 0.12), (0.0, size, 0.0), (-size * 0.5, 0.0, size * 0.12))]
    m.quad(mat, *p, tile=0.2, collide=False)
    m.quad(mat, *reversed(p), tile=0.2, collide=False)


def lump(m, mat, at, r):
    """A knot."""
    verts, faces = mk.icosphere(1)
    p = [tuple(at[i] + r * v[i] * (0.9 if i == 2 else 1.0) for i in range(3)) for v in verts]
    for f in faces:
        a, b, c = (p[k] for k in f)
        m.tri(mat, a, b, c, tuple((verts[k][0], verts[k][1] + verts[k][2]) for k in f), collide=False)


def can(m, tf, mat, lid=True):
    """A tin can, its mouth at +Z, its lid bent back."""
    m.cylinder(mat, 0.040, 0.0, 0.105, tf, segments=10, tile=0.15, collide=False, caps=False)
    m.cylinder(mat, 0.043, 0.0, 0.006, tf, segments=10, tile=0.15, collide=False)
    m.cylinder(mat, 0.043, 0.099, 0.105, tf, segments=10, tile=0.15, collide=False, caps=False)
    m.cylinder("cable", 0.037, 0.090, 0.092, tf, segments=10, tile=0.15, collide=False)     # dark inside
    if lid:
        a, b, c, d = (tf(p) for p in ((-0.03, 0.040, 0.105), (0.03, 0.040, 0.105), (0.03, 0.065, 0.158), (-0.03, 0.065, 0.158)))
        m.quad(mat, a, b, c, d, tile=0.15, collide=False)
        m.quad(mat, d, c, b, a, tile=0.15, collide=False)


def stake(m, mat, foot, top, r):
    """A straight stake, its head cut to a point."""
    rod(m, mat, foot, top, r, r * 0.92, 7)
    d = mk.normalize(mk.sub(top, foot))
    rod(m, mat, top, tuple(p + q * r * 2.4 for p, q in zip(top, d)), r * 0.92, r * 0.15, 7)


def bell(m, mouth, tilt=0.0, yaw=0.0):
    tf = mk.Transform(at=mouth, tilt=tilt, yaw=yaw)
    m.cylinder("brass", 0.042, 0.0, 0.020, tf, segments=10, radius_top=0.032, tile=0.1, collide=False, caps=False)
    m.cylinder("brass", 0.032, 0.020, 0.062, tf, segments=10, radius_top=0.018, tile=0.1, collide=False)
    m.cylinder("brass", 0.006, 0.060, 0.080, tf, segments=6, tile=0.1, collide=False)
    m.cylinder("cable", 0.038, 0.004, 0.006, tf, segments=10, tile=0.1, collide=False)
    m.cylinder("steel", 0.009, -0.014, 0.006, tf, segments=6, tile=0.1, collide=False)


# ---------------------------------------------------------------- the four kinds

def wire(sprung):
    """With care: a twisted wire noose pegged to a peeled stake, and a bell."""
    m = mk.Mesh().passable()
    foot, top = (-0.62, 0.0, -0.25), (-0.62, 0.0, 0.52)
    if sprung:
        top = (-0.44, 0.16, 0.46)
    stake(m, "peeled", foot, top, 0.024)
    tie = _lerp(foot, top, 0.72)
    for k in range(4):   # the wire's four turns about the stake
        c = _lerp(foot, top, 0.70 + 0.012 * k)
        line(m, "steel", [(c[0] + 0.029 * mk.dsin(a * mk.PI / 4), c[1] + 0.029 * mk.dcos(a * mk.PI / 4), c[2] + 0.001 * a)
                          for a in range(9)], 0.0045, segments=4)
    if sprung:
        twist(m, "steel", curve([tie, (-0.40, 0.05, 0.12), (-0.18, -0.06, 0.035), (-0.02, 0.02, 0.03)], 4), 0.0045, 0.006, 16)
        line(m, "steel", ring(0.065, 0.035, 14, (0.055, 0.03), 0.25, 31), 0.0050, segments=5)
        line(m, "steel", curve([(0.02, 0.07, 0.03), (0.16, 0.16, 0.09), (0.25, 0.10, 0.04)], 4), 0.0045, segments=4)
        bell(m, (-0.34, 0.24, 0.045), tilt=82.0, yaw=35.0)
    else:
        z = 0.085
        line(m, "steel", ring(0.30, z, 32, start=-90.0), 0.0062, segments=6)
        line(m, "steel", [(x - 0.315, y, z + w) for x, y, w in ((0.0, -0.016, 0.0), (-0.018, 0.0, 0.010), (0.0, 0.016, 0.0),
                          (0.018, 0.0, -0.010), (0.0, -0.016, 0.0))], 0.0050, segments=5)     # the eye it runs through
        twist(m, "steel", curve([tie, (-0.52, 0.0, 0.20), (-0.34, 0.0, z)], 4), 0.0045, 0.006, 12)
        for a in (20.0, 140.0, 250.0):     # three forked twigs hold the noose off the ground
            x, y = 0.30 * mk.dsin(a * mk.PI / 180), 0.30 * mk.dcos(a * mk.PI / 180)
            rod(m, "peeled", (x, y, -0.06), (x, y, z - 0.020), 0.008)
            s = mk.Transform(at=(x, y, z - 0.022), yaw=a + 90.0)
            for d in (-1, 1):
                rod(m, "peeled", s((0.0, 0.0, 0.0)), s((0.0, 0.018 * d, 0.045)), 0.006, 0.004, 5)
        arm = _lerp(foot, top, 0.93)
        line(m, "steel", [arm, (arm[0] + 0.045, arm[1] + 0.035, arm[2] + 0.030), (arm[0] + 0.085, arm[1] + 0.065, arm[2] + 0.002)], 0.0045)
        bell(m, (arm[0] + 0.085, arm[1] + 0.065, arm[2] - 0.078))
    return m


def sapling(sprung):
    """With care: a green sapling bent down by a cord, held under a notched peg."""
    m = mk.Mesh().passable()
    root = (-1.05, 0.10, -0.15)
    if sprung:
        way = curve([root, (-1.04, 0.10, 0.45), (-0.97, 0.09, 1.05), (-0.83, 0.07, 1.60), (-0.62, 0.04, 2.02)], 4)
    else:
        way = curve([root, (-1.07, 0.10, 0.34), (-0.90, 0.09, 0.78), (-0.55, 0.06, 0.94), (-0.20, 0.02, 0.76), (-0.04, 0.0, 0.50)], 4)
    line(m, "green", way, 0.030, 0.009, 7)
    tip = way[-1]
    for k in range(9):       # its twigs, trimmed near the tip, and the leaves left on them
        q = way[6 + (k * 11) % (len(way) - 8)]
        a = 360.0 * _h(k, 41)
        d = (0.14 * mk.dsin(a * mk.PI / 180), 0.14 * mk.dcos(a * mk.PI / 180), 0.08)
        end = tuple(q[i] + d[i] * _h(k, 42, 0.7, 1.2) for i in range(3))
        rod(m, "green", q, end, 0.007, 0.003, 5)
        for j in range(2):
            leaf(m, _lerp(q, end, 0.65 + 0.35 * j), _h(2 * k + j, 43, 0.035, 0.055), a + 70.0 * j, _h(2 * k + j, 44, -60.0, 20.0), "green")
    for k in range(3):       # the cord's turns about the tip
        line(m, "cord", ring(0.013, tip[2] - 0.008 + 0.009 * k, 8, (tip[0], tip[1])), 0.0045, segments=4)
    if sprung:
        line(m, "cord", curve([tip, (tip[0] + 0.02, tip[1], 1.78), (tip[0] - 0.02, tip[1] + 0.03, 1.56)], 4), 0.0055)   # snapped off
        for k in range(3):
            rod(m, "cord", (tip[0] - 0.02, tip[1] + 0.03, 1.57), (tip[0] - 0.04 + 0.022 * k, tip[1] + 0.02 + 0.012 * k, 1.50 + 0.012 * k), 0.0028, 0.0012, 4)
        line(m, "cord", curve([(0.10, 0.24, 0.03), (0.02, 0.12, 0.05), (0.13, 0.03, 0.03), (0.02, -0.06, 0.05), (0.10, -0.15, 0.03),
                               (0.24, -0.10, 0.04), (0.20, 0.05, 0.03)], 4), 0.0060)     # the rest of it, in the leaves
        m.cylinder("peeled", 0.014, -0.07, 0.07, mk.Transform(at=(0.16, -0.10, 0.02), tilt=88.0, yaw=50.0), segments=6, collide=False)
    else:
        peg = (-0.03, 0.0)
        line(m, "cord", [tip, (peg[0], peg[1], 0.155)], 0.0055)
        line(m, "cord", curve([(peg[0], peg[1], 0.15), (0.05, 0.16, 0.06), (0.02, 0.27, 0.045)], 4), 0.0055)
        line(m, "cord", ring(0.27, 0.045, 28), 0.0065, segments=6)
        rod(m, "peeled", (-0.085, 0.0, 0.158), (0.040, 0.0, 0.150), 0.010)        # the toggle, under the notch
    stake(m, "peeled", (0.055, 0.0, -0.2), (0.055, 0.0, 0.20), 0.020)
    m.box("bark", (0.030, -0.016, 0.140), (0.046, 0.016, 0.168), collide=False)   # the notch
    for k in range(46):      # the ring of leaves the noose is laid in, or what is left of it
        a = (360.0 * k / 46 + _h(k, 51, -6.0, 6.0)) * mk.PI / 180.0
        r = _h(k, 52, 0.20, 0.36) * (1.0 + (_h(k, 53, 0.2, 1.3) if sprung else 0.0))
        leaf(m, (r * mk.dsin(a), r * mk.dcos(a), 0.018 + 0.022 * _h(k, 54)), _h(k, 55, 0.035, 0.065), 360.0 * _h(k, 56), _h(k, 57, -22.0, 22.0))
    return m


def _rag(m, pts, salt, r=0.016):
    """Strips of old cloth knotted into a rope: uneven, its ends hanging out."""
    mats = ("ochre", "slate", "canvas")
    n = len(pts) - 1
    each = 4
    for k in range(n):
        strip = k // each
        mat = mats[(strip + salt) % 3]
        w = 0.75 + 0.5 * _h(k, salt + 61)
        rod(m, mat, pts[k], pts[k + 1], r * w, r * (0.75 + 0.5 * _h(k + 1, salt + 61)), 5)
        if k and k % each == 0:     # a knot, and the two strips' loose ends
            p = pts[k]
            tf = mk.Transform(at=p, yaw=360.0 * _h(k, salt + 62), tilt=_h(k, salt + 63, -30.0, 30.0))
            lump(m, mat, p, r * 1.75)
            for d, other in ((-1, mat), (1, mats[(strip + salt + 2) % 3])):
                tail = [tf(q) for q in ((r * d, -0.012, 0.0), (r * d, 0.012, 0.0), (d * 0.085, 0.020, -0.012), (d * 0.075, -0.012, -0.016))]
                m.quad(other, *tail, tile=0.1, collide=False)
                m.quad(other, *reversed(tail), tile=0.1, collide=False)


def cloth(sprung):
    """Crudely: a rope of knotted cloth on a crooked branch, with two tin cans."""
    m = mk.Mesh().passable()
    if sprung:               # pulled over
        way = [(-0.66, -0.10, -0.12), (-0.60, -0.06, 0.06), (-0.42, -0.02, 0.13), (-0.24, 0.10, 0.09), (-0.05, 0.14, 0.15), (0.10, 0.25, 0.07)]
        side = (way[3], [(-0.24, 0.10, 0.09), (-0.20, 0.27, 0.13), (-0.26, 0.38, 0.05)])
    else:
        way = [(-0.66, -0.10, -0.15), (-0.63, -0.08, 0.16), (-0.70, -0.05, 0.38), (-0.57, -0.03, 0.58), (-0.60, 0.02, 0.76), (-0.48, 0.03, 0.92)]
        side = (way[3], [(-0.57, -0.03, 0.58), (-0.42, 0.06, 0.66), (-0.30, 0.05, 0.62)])
    line(m, "bark", way, 0.027, 0.011, 6)
    line(m, "bark", side[1], 0.015, 0.006, 5)
    rod(m, "bark", way[2], (way[2][0] - 0.08, way[2][1] - 0.07, way[2][2] + 0.05), 0.012, 0.007, 5)   # a snapped twig
    if sprung:
        _rag(m, curve([way[2], (-0.30, -0.16, 0.03), (-0.05, -0.10, 0.03), (0.13, -0.02, 0.05), (0.06, 0.07, 0.04), (-0.06, 0.0, 0.05),
                       (0.03, -0.08, 0.05), (0.22, -0.14, 0.03)], 4), 5)
        can(m, mk.Transform(at=(-0.16, 0.42, 0.045), tilt=86.0, yaw=130.0), "steel")
        can(m, mk.Transform(at=(0.16, 0.33, 0.045), tilt=92.0, yaw=20.0), "rust")
    else:
        _rag(m, curve([way[2], (-0.52, 0.02, 0.22), (-0.34, -0.02, 0.07)], 4)
             + ring(0.30, 0.055, 24, wobble=0.13, salt=71, start=-90.0)[1:], 5)
        for (x, y, z), drop, mat, yaw in ((side[1][2], 0.20, "steel", 40.0), (side[1][1], 0.13, "rust", 200.0)):
            mouth = (x, y, z - drop)
            line(m, "canvas", [(x, y, z), mouth], 0.004, segments=4)
            can(m, mk.Transform(at=(x, y, z - drop - 0.02), tilt=168.0, yaw=yaw), mat)
        for p in (way[2], side[1][2], side[1][1]):
            lump(m, "canvas", p, 0.019)
    for k in range(6):       # a little grass pulled over it, not enough
        a = 360.0 * _h(k, 81)
        leaf(m, (0.34 * mk.dsin(a * mk.PI / 180), 0.34 * mk.dcos(a * mk.PI / 180), 0.03), _h(k, 82, 0.05, 0.09), a, 10.0)
    return m


def _rake(m, tf, missing):
    """A rake's head: its bar along X, its teeth up (+Z) and curved to +Y."""
    m.box("iron", (-0.33, -0.015, -0.015), (0.33, 0.015, 0.015), tf, tile=0.3, collide=False)
    rod(m, "iron", tf((0.0, -0.10, -0.035)), tf((0.0, 0.0, 0.0)), 0.021, 0.019, 7)      # the socket its handle was in
    for k in range(11):
        if k in missing:
            continue
        x = -0.31 + 0.062 * k
        bent = 0.03 * (_h(k, 91 + missing[0]) - 0.5)
        mid, tip = tf((x + bent, 0.008, 0.115)), tf((x + 2 * bent, 0.050, 0.215))
        line(m, "iron", [tf((x, 0.0, 0.0)), mid, _lerp(mid, tip, 0.55)], 0.0115, 0.0070, 5)
        rod(m, "steel", _lerp(mid, tip, 0.50), tip, 0.0074, 0.0022, 5)                  # worn bright


def scrap(sprung):
    """Crudely: two rusted rake heads on a broken plank, bound with cable."""
    m = mk.Mesh().passable()
    m.box("plank", (-0.085, -0.52, 0.0), (0.085, 0.44, 0.028), mk.Transform(at=(0.0, 0.0, 0.012), yaw=4.0, tilt=1.5), tile=0.5, collide=False)
    for k, x in enumerate((-0.060, -0.020, 0.030, 0.068)):   # the end where it broke
        rod(m, "plank", (x, 0.42, 0.030), (x + 0.01 * (k - 1), 0.47 + 0.05 * _h(k, 95), 0.034), 0.016, 0.003, 4)
    if sprung:
        _rake(m, mk.Transform(at=(0.0, -0.075, 0.085), tilt=-8.0), (2,))
        _rake(m, mk.Transform(at=(0.030, 0.085, 0.080), yaw=184.0, tilt=-4.0), (4, 9))
    else:
        _rake(m, mk.Transform(at=(0.0, -0.29, 0.075), tilt=24.0, yaw=3.0), (2,))
        _rake(m, mk.Transform(at=(0.012, 0.28, 0.070), yaw=184.0, tilt=30.0), (4, 9))
    far = 0.08 if sprung else 0.28
    for side in (-1, 1):     # the cable's turns about the plank and each rake, not two alike
        for k in range(4):
            y = side * far + 0.020 * (k - 1.5)
            w = 0.094 + 0.012 * _h(k, 96 + side)
            line(m, "cable", [(-w, y, 0.0), (-w, y + 0.008, 0.045), (-0.04, y + 0.010 * (k % 2), 0.088), (0.04, y - 0.008, 0.090),
                              (w, y, 0.046), (w, y + 0.010, 0.0)], 0.0075, segments=5)
    line(m, "cable", curve([(0.09, -far, 0.04), (0.24, -0.20, 0.03), (0.33, -0.02, 0.04), (0.25, 0.10, 0.03), (0.42, 0.24, 0.03)], 4), 0.0075)
    for k in range(3):       # its bared ends
        rod(m, "copper", (0.42, 0.24, 0.03), (0.47 + 0.012 * k, 0.27 - 0.018 * k, 0.040 + 0.012 * k), 0.0035, segments=4)
    if not sprung:           # the bare wire drawn tight between the two
        for x in (-0.17, 0.19):
            rod(m, "copper", (x, -0.28, 0.135), (x + 0.012, 0.27, 0.140), 0.0062, segments=5)
    reach = 1.35 if sprung else 1.0
    for k, a in enumerate((52.0, 118.0, 236.0, 301.0)):       # torn branches pulled over its sides
        a += _h(k, 97, -8.0, 8.0)
        c = (0.34 * reach * mk.dsin(a * mk.PI / 180), 0.34 * reach * mk.dcos(a * mk.PI / 180), 0.05)
        tf = mk.Transform(at=c, yaw=a + _h(k, 98, 50.0, 110.0), tilt=_h(k, 99, -10.0, 10.0))
        l = _h(k, 100, 0.16, 0.27)
        line(m, "bark", [tf((0.0, -l, 0.0)), tf((0.02, 0.0, 0.012)), tf((-0.01, l, 0.0))], 0.009, 0.004, 5)
        for j in range(6):
            s = -0.6 * l + 0.30 * l * j
            leaf(m, tf((0.035 * (1 if j % 2 else -1), s, 0.008)), _h(7 * k + j, 101, 0.040, 0.062), a + 60.0 * (1 if j % 2 else -1) + 90.0,
                 _h(7 * k + j, 102, -25.0, 25.0))
    return m


BUILD = {"wire": wire, "sapling": sapling, "cloth": cloth, "scrap": scrap}
MODELS = {f"ds_snare_{kind}{'_sprung' if sprung else ''}": (kind, sprung) for kind in KINDS for sprung in (False, True)}


def model_path(sid):
    return f"datum/{sid}.dae"


def meshes(units_per_metre):
    out = {}
    for sid, (kind, sprung) in MODELS.items():
        m = BUILD[kind](sprung)
        mats = {mat: tex_path(mat) for mat in m.groups}
        out[f"meshes/{model_path(sid)}"] = mk.collada(m, mats, units_per_metre, sid, tool="tools/gen_snares.py")
    return out
