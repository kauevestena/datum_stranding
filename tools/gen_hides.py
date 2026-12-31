"""The hiding places (C7.6, specs/encounter-tuning.md#crouching-and-hiding-places).

Called by tools/gen_valley.py. Four shelters on one plan, that of
domain/hide.lua: 4.8 by 2.6 m, a gap half a metre wide in each end wall, to
either side of the middle. The Surveyor (0.38 m wide) goes through a gap, no
creature (0.6 m or more) does. What is seen differs, what stops an actor does
not:

  ds_hide_store      a concrete store, its two sliding steel doors rusted ajar
  ds_hide_shed       a plank shed with a board or two gone at either end
  ds_hide_container  a steel container, a leaf of either door bent out
  ds_hide_logs       two log stacks with logs fallen across them (the open
                     job, specs/sawmill.md)

They stand on the ground as it is (`layout.hides` of each mission), so their
walls go down past it, and nothing on the map shows them. Where it rises, it
takes from the height of a gap: tools/check_patrols.py measures what is left.
"""
import gen_flora
import gen_kit
import gen_props
import meshkit as mk
from procnoise import hash01

SEED = 7609
# domain/hide.lua, which must match.
LENGTH, WIDTH, WALL, GAP, ASIDE = 4.8, 2.6, 0.15, 0.5, 0.85
MODELS = {"store": "ds_hide_store", "shed": "ds_hide_shed", "container": "ds_hide_container",
          "logs": "ds_hide_logs"}
L, W = LENGTH / 2, WIDTH / 2
G0, G1 = -ASIDE - GAP / 2, -ASIDE + GAP / 2      # the gap of the -x end, along y; the other end is this one turned
DOWN, HEAD, TOP = -0.6, 2.35, 2.75               # the walls' foot, the gap's head and the walls' top
ENDS = (mk.IDENTITY, mk.Transform(yaw=180.0))


def _shell(m):
    """What stops an actor: the same in every shelter."""
    for side in ENDS:
        m.merge_collision_box((-L, W - WALL, DOWN), (L, W, TOP), side)
        m.merge_collision_box((-L, -W, DOWN), (-L + WALL, G0, TOP), side)
        m.merge_collision_box((-L, G1, DOWN), (-L + WALL, W, TOP), side)
        m.merge_collision_box((-L, G0, HEAD), (-L + WALL, G1, TOP), side)
    m.merge_collision_box((-L, -W, TOP), (L, W, TOP + 0.12))
    return m


def store():
    m = _shell(mk.Mesh())
    see = dict(collide=False)
    for side in ENDS:
        m.box("concrete", (-L, W - WALL, DOWN), (L, W, TOP), side, tile=2.0, **see)                     # a long wall
        m.box("concrete", (-L, -W, DOWN), (-L + WALL, G0, TOP), side, tile=2.0, **see)                  # the jamb
        m.box("concrete", (-L, 0.05, DOWN), (-L + WALL, W - WALL, TOP), side, tile=2.0, **see)
        m.box("concrete", (-L, G0, HEAD), (-L + WALL, 0.05, TOP), side, tile=2.0, **see)                # the lintel
        # The door, rusted to its rail where it stopped.
        m.box("rust", (-L - 0.09, G1, DOWN), (-L - 0.03, G1 + 1.2, HEAD - 0.02), side, tile=1.0, **see)
        for z in (0.25, 1.05, 1.85):
            m.box("paint", (-L - 0.12, G1 + 0.05, z), (-L - 0.08, G1 + 1.15, z + 0.07), side, tile=0.6, **see)
        m.box("brass", (-L - 0.15, G1 + 0.1, 1.0), (-L - 0.09, G1 + 0.16, 1.3), side, tile=0.3, **see)  # its handle
        m.box("rust", (-L - 0.12, G0 - 0.05, HEAD), (-L - 0.02, W - 0.1, HEAD + 0.08), side, tile=0.8, **see)   # the rail
        # A vent high in the long wall, and what the rain left under it.
        m.box("rust", (-0.35, W - 0.01, 1.95), (0.35, W + 0.02, 2.25), side, tile=0.5, **see)
        for k in range(4):
            m.box("concrete", (-0.32, W + 0.01, 1.98 + 0.065 * k), (0.32, W + 0.035, 2.005 + 0.065 * k), side, tile=0.4, **see)
        # A shelf inside, under it, with nothing left worth taking.
        m.box("wood", (-1.3, W - WALL - 0.3, 1.28), (1.3, W - WALL, 1.32), side, tile=0.8, **see)
        m.box("paper", (0.5, W - WALL - 0.26, 1.32), (0.82, W - WALL - 0.06, 1.5), side, tile=0.3, **see)
    m.box("concrete", (-L - 0.18, -W - 0.12, TOP), (L + 0.18, W + 0.12, TOP + 0.12), tile=2.0, **see)
    return m


def shed():
    m = _shell(mk.Mesh())
    see = dict(collide=False)

    def boards(k0, along, lo, hi, z_top, gap=None, side=mk.IDENTITY):
        """Boards from lo to hi: along x at y = W ("x"), or along y at x = -L ("y")."""
        at, k = lo, k0
        while at < hi - 0.02:
            w = min(0.2 + 0.07 * hash01(k, 1, SEED), hi - at)
            top = z_top(at + w / 2) - 0.05 * hash01(k, 2, SEED)
            foot = DOWN if hash01(k, 3, SEED) < 0.8 else 0.04
            off = 0.012 * hash01(k, 4, SEED)
            for a, b, z0, z1 in ([(at, at + w, foot, top)] if gap is None or at + w <= gap[0] + 0.01 or at >= gap[1] - 0.01
                                 else [(max(at, gap[0]), min(at + w, gap[1]), HEAD, top)]):
                if b - a > 0.02:
                    if along == "x":
                        m.box("wood", (a + 0.004, W - 0.035 + off, z0), (b - 0.004, W + off, z1), side, tile=0.9, **see)
                    else:
                        m.box("wood", (-L - off, a + 0.004, z0), (-L - off + 0.035, b - 0.004, z1), side, tile=0.9, **see)
            at, k = at + w, k + 1
        return k

    k = 0
    for i, side in enumerate(ENDS):
        # The long wall: the low one and the high one of the roof's slope.
        height = TOP if i == 0 else TOP - 0.32
        k = boards(k, "x", -L, L, lambda _, h=height: h, side=side)
        s = 1 if i == 0 else -1
        slope = lambda y, s=s: TOP - 0.16 + s * 0.16 * y / W   # noqa: E731
        k = boards(k, "y", -W, G0, slope, side=side)
        k = boards(k, "y", G0, G1, slope, gap=(G0, G1), side=side)
        k = boards(k, "y", G1, W, slope, side=side)
        for x, y in ((-L + 0.09, W - 0.09), (0.0, W - 0.09), (L - 0.09, W - 0.09)):                      # the posts
            m.box("wood", (x - 0.06, y - 0.06, DOWN), (x + 0.06, y + 0.05, height - 0.04), side, tile=0.7, **see)
        m.box("wood", (-L + 0.03, W - 0.16, 1.1), (L - 0.03, W - 0.04, 1.2), side, tile=0.9, **see)       # the rails
        # The boards that came off lie by the gap.
        m.box("wood", (-L - 1.5, G0 - 0.5, -0.02), (-L - 0.1, G0 - 0.27, 0.03), side, tile=0.9, **see)
        # The gap's edge, splintered.
        for j in range(5):
            z = 0.25 + 0.38 * j
            m.box("wood", (-L, G1 - 0.05 - 0.05 * hash01(j, 7 + i, SEED), z), (-L + 0.03, G1 + 0.02, z + 0.12), side, tile=0.4, **see)
    # The roof: corrugated sheets, one of them lifted.
    for j in range(8):
        x0 = -L - 0.15 + j * (LENGTH + 0.3) / 8
        x1 = x0 + (LENGTH + 0.3) / 8 + 0.04
        lift = 0.10 if j == 5 else 0.0
        a, b = TOP - 0.34, TOP + 0.02
        m.quad("rust", (x0, -W - 0.2, a), (x1, -W - 0.2, a + lift), (x1, W + 0.2, b + lift), (x0, W + 0.2, b), tile=0.7, **see)
        m.quad("rust", (x0, -W - 0.2, a - 0.012), (x0, W + 0.2, b - 0.012), (x1, W + 0.2, b + lift - 0.012), (x1, -W - 0.2, a + lift - 0.012),
               tile=0.7, **see)
    return m


def container():
    m = _shell(mk.Mesh())
    see = dict(collide=False)
    for side in ENDS:
        m.box("paint", (-L, W - 0.05, DOWN), (L, W - 0.02, TOP), side, tile=1.4, **see)                  # a long side
        n = 16
        for k in range(n):                                                                              # its ribs
            x = -L + (k + 0.25) * LENGTH / n
            m.box("paint" if k % 5 else "rust", (x, W - 0.03, 0.05), (x + LENGTH / n / 2, W + 0.02, TOP - 0.1), side, tile=1.0, **see)
        for y0, y1 in ((-W, -W + 0.1), (W - 0.1, W)):                                                     # the corner posts
            m.box("rust", (-L - 0.02, y0, DOWN), (-L + 0.1, y1, TOP), side, tile=0.8, **see)
        m.box("rust", (-L - 0.02, -W, TOP - 0.16), (-L + 0.08, W, TOP), side, tile=0.8, **see)            # the header
        m.box("rust", (-L - 0.02, -W, HEAD), (-L + 0.05, G1, TOP - 0.16), side, tile=0.8, **see)
        # The leaf that stayed shut, with its bars, and the one bent out.
        m.box("paint", (-L, G1, DOWN), (-L + 0.05, W - 0.1, TOP - 0.16), side, tile=1.2, **see)
        for y in (G1 + 0.35, G1 + 1.05):
            m.box("rust", (-L - 0.05, y, 0.0), (-L - 0.01, y + 0.05, TOP - 0.2), side, tile=0.5, **see)
            m.box("rust", (-L - 0.08, y - 0.12, 1.1), (-L - 0.04, y + 0.17, 1.15), side, tile=0.4, **see)
        bent = mk.Transform(at=(-L, G0, 0.0), yaw=12.0)
        for x0, x1, z0, z1 in ((-0.42, 0.0, 0.0, HEAD - 0.1), (-0.62, -0.42, 0.1, HEAD - 0.35)):
            m.box("paint", (x0, -0.03, z0), (x1, 0.0, z1), lambda p, s=side, b=bent: s(b(p)), tile=1.0, **see)
        # The torn edge of the gap.
        for j in range(6):
            z = 0.12 + 0.33 * j
            m.box("rust", (-L - 0.03, G1 - 0.02 - 0.05 * hash01(j, 21, SEED), z), (-L + 0.03, G1 + 0.03, z + 0.16), side, tile=0.4, **see)
    m.box("paint", (-L, -W, TOP), (L, W, TOP + 0.05), tile=1.6, **see)
    m.box("rust", (-L, -W + 0.02, TOP - 0.04), (L, W - 0.02, TOP), tile=1.2, **see)
    # What was left behind: a pallet on its side against the wall.
    for k in range(4):
        m.box("wood", (-0.55, W - 0.2, 0.05 + 0.3 * k), (0.55, W - 0.12, 0.17 + 0.3 * k), tile=0.8, **see)
    return m


def logs():
    """Two stacks of logs that nobody came for: the top ones rolled across from
    one stack to the other, and the stakes that held them still stand at the
    ends, close enough to close them but for a gap."""
    m = _shell(mk.Mesh())
    see = dict(collide=False)

    def log(a, b, r, sides=8, mat="bark"):
        gen_kit.strut(m, mat, a, b, r, sides=sides)
        d = mk.normalize(mk.sub(b, a))
        ref = (0.0, 0.0, 1.0) if abs(d[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = mk.normalize(mk.cross(d, ref))
        v = mk.cross(d, u)
        for at, s in ((a, -1.0), (b, 1.0)):                                                              # its cut ends
            ring = [tuple(at[i] + r * (mk.dcos(2 * mk.PI * k / sides) * u[i] + mk.dsin(2 * mk.PI * k / sides) * v[i])
                          for i in range(3)) for k in range(sides)]
            for k in range(sides):
                p, q = ring[k], ring[(k + 1) % sides]
                m.tri("wood", at, *((p, q) if s > 0 else (q, p)), None, False)

    for i, side in enumerate(ENDS):
        z, k = -0.25, 0
        while z < TOP - 0.05:                                                                            # a stack
            r = 0.155 + 0.03 * hash01(k, 31 + i, SEED)
            out = 0.03 * hash01(k, 33 + i, SEED)
            x0, x1 = -L - 0.12 * hash01(k, 35 + i, SEED), L + 0.12 * hash01(k, 37 + i, SEED)
            log(side((x0, W - 0.13 + out, z)), side((x1, W - 0.13 + out, z + 0.02)), r)
            z, k = z + 1.86 * r, k + 1
        # A second row behind the first, lower, so the stack looks as thick as it is heavy.
        for k in range(3):
            r = 0.17 + 0.03 * hash01(k, 41 + i, SEED)
            log(side((-L + 0.3 * hash01(k, 43 + i, SEED), W + 0.20, 0.02 + 0.33 * k)),
                side((L - 0.3 * hash01(k, 45 + i, SEED), W + 0.20, 0.02 + 0.33 * k)), r)
        y, k = G1 + 0.13, 0
        while y < W - 0.25:                                                                              # the stakes at its end
            r = 0.115 + 0.025 * hash01(k, 51 + i, SEED)
            lean = 0.05 * (hash01(k, 53 + i, SEED) - 0.5)
            log(side((-L + 0.08, y, DOWN)), side((-L + 0.08 + lean, y, TOP + 0.25 * hash01(k, 55 + i, SEED))), r, sides=7)
            y, k = y + 1.8 * r, k + 1
        log(side((-L + 0.08, G0 - 0.12, DOWN)), side((-L + 0.08, G0 - 0.12, TOP + 0.1)), 0.11, sides=7)
        log(side((-L + 0.08, -W, HEAD + 0.13)), side((-L + 0.08, W, HEAD + 0.13)), 0.13)                 # over the gap
        # The bark that came off lies by the gap.
        m.box("bark", (-L - 1.2, G0 - 0.45, -0.02), (-L - 0.1, G0 - 0.2, 0.03), side, tile=0.7, **see)
    x, k = -L + 0.05, 0
    while x < L:                                                                                         # the ones fallen across
        r = 0.15 + 0.035 * hash01(k, 61, SEED)
        a, b = 0.35 * hash01(k, 63, SEED), 0.35 * hash01(k, 65, SEED)
        skew = 0.10 * (hash01(k, 67, SEED) - 0.5)
        log((x + r + skew, -W - a, TOP + 0.10), (x + r - skew, W + b, TOP + 0.14), r)
        x, k = x + 1.84 * r, k + 1
    return m


MESHES = {"ds_hide_store": store, "ds_hide_shed": shed, "ds_hide_container": container, "ds_hide_logs": logs}
STATICS = tuple(MESHES)


def model_path(mid):
    return f"datum/{mid}.dae"


def meshes(units_per_metre):
    mats = {m: gen_props.tex_path(m) for m in gen_props.MATERIALS}
    mats.update({m: gen_flora.tex_path(m) for m in gen_flora.MATERIALS})
    return {f"meshes/{model_path(mid)}": mk.collada(build(), mats, units_per_metre, mid, tool="tools/gen_hides.py")
            for mid, build in MESHES.items()}


def placements(fx, ground):
    """The mission's shelters: (id, (east, north, up), yaw degrees, scale), on the ground."""
    return [(MODELS[z["model"]], (float(z["positionM"][0]), float(z["positionM"][1]), float(ground(z["positionM"][0], z["positionM"][1]))),
             float(z["yawDeg"]), 1.0) for z in fx["layout"].get("hides", [])]
