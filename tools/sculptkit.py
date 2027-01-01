"""Sculpting for the risen insects (specs/bestiary.md): smooth-shaded tubes,
jointed limbs, plates with thickness and broken edges, crumpled wings, bristles,
and the textures of dead chitin. The surfaces go into a meshkit Mesh, with a
normal for each corner. A development tool: it needs numpy, and nothing at run
time does. Metres; +Y is the creature's front, +Z up, X its right.
"""
import math

import numpy as np

import meshkit as mk
import rigkit

UV_M = 0.6     # one repeat of a chitin texture, metres


def rot(pitch=0.0, roll=0.0, yaw=0.0):
    m = rigkit.rotation(pitch, roll, yaw)
    return np.array([rigkit.apply(m, e) for e in ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0), (0.0, 0.0, 1.0))], float).T


def turned(p, pivot, r):
    pivot = np.asarray(pivot, float)
    return (np.asarray(p, float) - pivot) @ r.T + pivot


# ---------------------------------------------------------------- noise

def _hash(ix, iy, iz, seed):
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def noise3(p, freq, seed=0):
    """Value noise in [-1, 1] at points p (..., 3)."""
    q = np.asarray(p, float) * freq
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = ((f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1])
                     * (f[..., 2] if dz else 1 - f[..., 2]))
                out = out + w * _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
    return 2.0 * out - 1.0


# ---------------------------------------------------------------- surfaces

def spline(points, per=5):
    """Catmull-Rom through the points, `per` samples between two of them."""
    p = np.asarray(points, float)
    if len(p) == 2:
        return p[0] + (p[1] - p[0]) * np.linspace(0, 1, per + 1)[:, None]
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, 1, per, endpoint=False)[:, None]
    out = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)
           for a, b, c, d in zip(q, q[1:], q[2:], q[3:])]
    return np.vstack(out + [p[-1:]])


def _unit(v):
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.where(n < 1e-9, 1.0, n)


def surf(m, mat, g, uv, away, wrap=False, rough=None, keep=None, both=False):
    """A grid of points (a, b, 3) as smooth triangles. away: a point, or a grid
    of them, that the surface faces away from. rough: (height m, per metre,
    seed). keep: (i, j) booleans of the cells that are there. both: seen from
    both sides."""
    def normals(g):
        du = np.gradient(g, axis=0)
        if wrap:
            closed = g[:, :-1]
            dv = np.roll(closed, -1, 1) - np.roll(closed, 1, 1)
            dv = np.concatenate([dv, dv[:, :1]], 1)
        else:
            dv = np.gradient(g, axis=1)
        n = np.cross(du, dv)
        out = g - away
        flat = np.linalg.norm(n, axis=-1) < 1e-9
        n = np.where(flat[..., None], out, n)
        s = 1.0 if np.sum(n * out) >= 0 else -1.0
        return _unit(n) * np.where(flat, 1.0, s)[..., None], s
    n, sign = normals(g)
    if rough:
        amount, freq, seed = rough
        g = g + n * (amount * noise3(g, freq, seed))[..., None]
        n, sign = normals(g)
    out = m.groups.setdefault(mat, [])
    a, b = g.shape[:2]
    G, N, T = g.tolist(), n.tolist(), uv.tolist()

    def tri(p, q, r):
        A, B, C = (tuple(G[i][j]) for i, j in (p, q, r))
        if A == B or B == C or A == C:
            return
        out.append(((A, B, C), tuple(tuple(N[i][j]) for i, j in (p, q, r)), tuple(tuple(T[i][j]) for i, j in (p, q, r))))
        if both:
            out.append(((A, C, B), tuple(tuple(-x for x in N[i][j]) for i, j in (p, r, q)),
                        tuple(tuple(T[i][j]) for i, j in (p, r, q))))
    for i in range(a - 1):
        for j in range(b - 1):
            if keep is not None and not keep[i][j]:
                continue
            p, q, r, s = (i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)
            if sign > 0:
                tri(p, q, r), tri(p, r, s)
            else:
                tri(p, r, q), tri(p, s, r)
    return g


def tube(m, mat, points, radii, sides=14, per=5, caps=(True, True), up=(0.0, 0.0, 1.0), rough=None, keep=None, uv_m=UV_M):
    """A tube through the points; each radius a number or (sideways, along up)."""
    p = spline(points, per)
    r = spline([(q, q) if np.isscalar(q) else q for q in radii], per)
    r = np.maximum(r, 0.0005)
    t = _unit(np.gradient(p, axis=0))
    for end in (0, 1):
        if caps[end]:
            k = 0 if end == 0 else -1
            d, w = (-t[k] if end == 0 else t[k]), r[k].mean()
            add = [p[k] + d * w * 0.32, p[k] + d * w * 0.46]
            rad = [r[k] * 0.72, r[k] * 0.02]
            if end == 0:
                p, r, t = np.vstack([add[::-1], p]), np.vstack([rad[::-1], r]), np.vstack([t[:1], t[:1], t])
            else:
                p, r, t = np.vstack([p, add]), np.vstack([r, rad]), np.vstack([t, t[-1:], t[-1:]])
    u = np.asarray(up, float)
    if abs(np.dot(_unit(u), t[0])) > 0.95:
        u = np.array((0.0, 1.0, 0.0)) if abs(t[0][1]) < 0.95 else np.array((1.0, 0.0, 0.0))
    ups = []
    for d in t:
        u = _unit(u - d * np.dot(u, d))
        ups.append(u)
    ups = np.array(ups)
    side = np.cross(t, ups)
    a = np.linspace(0, 2 * math.pi, sides + 1)
    g = p[:, None] + r[:, None, :1] * np.sin(a)[None, :, None] * side[:, None] + r[:, None, 1:] * np.cos(a)[None, :, None] * ups[:, None]
    g[:, -1] = g[:, 0]
    along = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    around = np.linspace(0, max(1, round(2 * math.pi * r.mean() / uv_m)), sides + 1)
    uv = np.stack(np.broadcast_arrays(around[None, :], along[:, None] / uv_m), -1)
    k = None if keep is None else keep(np.linspace(0, 1, len(p) - 1)[:, None], np.linspace(0, 1, sides)[None, :])
    surf(m, mat, g, uv, p[:, None], True, rough, k)
    return p


def blob(m, mat, at, radii, turn=(0.0, 0.0, 0.0), rough=None, rows=12, sides=18, shape=None, uv_m=UV_M):
    """An ellipsoid; shape(up in [-1, 1], turn in radians) scales it."""
    lat = np.linspace(-math.pi / 2, math.pi / 2, rows + 1)
    lon = np.linspace(0, 2 * math.pi, sides + 1)
    d = np.stack(np.broadcast_arrays(np.cos(lat)[:, None] * np.sin(lon)[None], np.cos(lat)[:, None] * np.cos(lon)[None],
                                     np.sin(lat)[:, None]), -1)
    if shape:
        d = d * shape(np.sin(lat)[:, None], lon[None])[..., None]
    g = (d * np.asarray(radii, float)) @ rot(*turn).T + np.asarray(at, float)
    g[:, -1] = g[:, 0]
    w, h = 2 * math.pi * (radii[0] + radii[1]) / 2, math.pi * radii[2]
    uv = np.stack(np.broadcast_arrays(lon[None] / (2 * math.pi) * max(1, round(w / uv_m)), (lat[:, None] + math.pi / 2) / math.pi * h / uv_m), -1)
    surf(m, mat, g, uv, np.asarray(at, float), True, rough)


def shell(m, mat, at, radii, lon, lat, thick=0.012, turn=(0.0, 0.0, 0.0), pivot=None, swing=(0.0, 0.0, 0.0), under="soft",
          rough=None, broken=0.0, seed=0, rows=16, cols=16, fit=True, uv_m=UV_M):
    """A plate cut from an ellipsoid: lon degrees round Z from +Y towards +X,
    lat degrees up; turned about its centre, then swung about a pivot. It has
    a thickness, an underside and, with `broken`, bites out of its edges.
    fit: its texture covers it once."""
    lo, la = np.radians(np.linspace(lon[0], lon[1], cols + 1)), np.radians(np.linspace(lat[0], lat[1], rows + 1))
    d = np.stack(np.broadcast_arrays(np.cos(la)[:, None] * np.sin(lo)[None], np.cos(la)[:, None] * np.cos(lo)[None], np.sin(la)[:, None]), -1)
    r, at = np.asarray(radii, float), np.asarray(at, float)

    def place(k):
        g = (d * (r + k)) @ rot(*turn).T + at
        return g if pivot is None else turned(g, pivot, rot(*swing))
    centre = place(-r.min() * 0.98).mean((0, 1)) if pivot is None else turned(at, pivot, rot(*swing))
    s, t = np.linspace(0, 1, cols + 1), np.linspace(0, 1, rows + 1)
    if fit:
        uv = np.stack(np.broadcast_arrays(s[None], t[:, None]), -1)
    else:
        w, h = np.radians(abs(lon[1] - lon[0])) * r[:2].mean(), np.radians(abs(lat[1] - lat[0])) * r[2]
        uv = np.stack(np.broadcast_arrays(s[None] * w / uv_m, t[:, None] * h / uv_m), -1)
    keep = np.ones((rows, cols), bool)
    if broken:
        si, ti = (s[:-1] + 0.5 / cols)[None], (t[:-1] + 0.5 / rows)[:, None]
        edge = np.minimum(np.minimum(si, 1 - si), np.minimum(ti, 1 - ti))
        q = np.stack(np.broadcast_arrays(si * 5, ti * 5, np.full((1, 1), float(seed))), -1)
        keep = edge + 0.30 * (noise3(q, 1.0, seed) + 1) / 2 > broken
    outer, inner = place(0.0), place(-thick)
    if rough:
        n = _unit(outer - centre)
        lift = n * (rough[0] * noise3(outer, rough[1], rough[2]))[..., None]
        outer, inner = outer + lift, inner + lift
    surf(m, mat, outer, uv, centre, keep=keep)
    into = 2 * inner - centre                                   # the underside faces the body
    surf(m, under, inner, uv, into, keep=keep)
    # The broken edge itself: a strip wherever a cell has no neighbour.
    rim = m.groups.setdefault(under, [])
    O, I, T = outer.tolist(), inner.tolist(), uv.tolist()

    def strip(p, q):
        a, b, c, e = (tuple(x) for x in (O[p[0]][p[1]], O[q[0]][q[1]], I[q[0]][q[1]], I[p[0]][p[1]]))
        if a == b:
            return
        n = mk.normalize(mk.cross(mk.sub(b, a), mk.sub(e, a)))
        back = tuple(-x for x in n)
        ta, tb = tuple(T[p[0]][p[1]]), tuple(T[q[0]][q[1]])
        rim.extend([((a, b, c), n, (ta, tb, tb)), ((a, c, e), n, (ta, tb, ta)), ((a, c, b), back, (ta, tb, tb)), ((a, e, c), back, (ta, ta, tb))])
    for i in range(rows):
        for j in range(cols):
            if keep[i][j]:
                if i == 0 or not keep[i - 1][j]:
                    strip((i, j), (i, j + 1))
                if i == rows - 1 or not keep[i + 1][j]:
                    strip((i + 1, j), (i + 1, j + 1))
                if j == 0 or not keep[i][j - 1]:
                    strip((i, j), (i + 1, j))
                if j == cols - 1 or not keep[i][j + 1]:
                    strip((i, j + 1), (i + 1, j + 1))


def spike(m, mat, base, tip, r, sides=6, per=2, bend=(0.0, 0.0, 0.0)):
    b, t = np.asarray(base, float), np.asarray(tip, float)
    tube(m, mat, [b, (b + t) / 2 + np.asarray(bend, float), t], [r, r * 0.62, r * 0.06], sides, per, (False, False))


def limb(m, a, b, r0, r1, mat="shell", joint="soft", belly=1.0, spines=0, spine=0.05, down=(0.0, -0.4, -1.0), dark="dark", rough=None, sides=12,
         per=3, thorn=(5, 2)):
    """One segment of an insect's leg: narrow at its joint, full, narrow again,
    out of a softer joint, with spines along its underside. per, thorn: how
    finely the limb and its spines are cut."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    blob(m, joint, a, (r0 * 0.74,) * 3, rows=6 if per > 2 else 5, sides=10 if per > 2 else 7)
    at = [a + d * t for t in (0.02, 0.12, 0.38, 0.74, 0.93, 1.0)]
    tube(m, mat, at, [r0 * 0.56, r0 * 0.98, r0 * belly * 1.08, r1 * 1.12, r1 * 1.0, r1 * 0.72], sides, per, rough=rough or (r0 * 0.10, 14.0, 5))
    q = np.asarray(down, float)
    q = _unit(q - _unit(d) * np.dot(q, _unit(d)))
    for k in range(spines):
        t = 0.22 + 0.66 * k / max(1, spines - 1)
        r = r0 + (r1 - r0) * t
        c = a + d * t + q * r * 0.85
        spike(m, dark, c, c + q * spine * (1.15 - 0.4 * t) + _unit(d) * spine * 0.55, r * 0.24, *thorn)


def foot(m, ankle, toe, r, mat="shell", dark="dark", sides=8, per=3):
    """The small segments under a shin, and two hooks."""
    a, t = np.asarray(ankle, float), np.asarray(toe, float)
    for k in range(3):
        p, q = a + (t - a) * k / 3.0, a + (t - a) * (k + 1) / 3.0
        limb(m, p, q, r * (1 - 0.18 * k), r * (0.86 - 0.18 * k), mat, sides=sides, per=per)
    d = _unit(t - a)
    side = _unit(np.cross(d, (0.0, 0.0, 1.0)))
    for s in (-1, 1):
        spike(m, dark, t, t + d * r * 2.4 + side * s * r * 1.5 - np.array((0, 0, min(t[2], r * 0.9))), r * 0.42, 5, bend=d * r * 0.3 + np.array((0, 0, r * 0.6)))


def rings(m, mats, points, radii, n, lip=0.06, sides=20, rough=None, soft="soft", broken=0.0, seed=0, per=4, up=(0.0, 0.0, 1.0),
          core=4):
    """A body of n overlapping rings, as an abdomen: each starts under the one
    before and stands a little proud at its hinder edge. mats: one material,
    or as many as there are to take turns. core: how coarse the skin under
    them is."""
    mats = [mats] if isinstance(mats, str) else mats
    p = spline(points, 12)
    r = spline([(q, q) if np.isscalar(q) else q for q in radii], 12)
    tube(m, soft, p[::core], [tuple(x * (0.93 if core == 4 else 0.86)) for x in r[::core]], sides, 2 if core == 4 else 1, up=up)
    f = np.linspace(0, len(p) - 1, n * per + 1)

    def at(x, a):
        i = np.clip(np.floor(x).astype(int), 0, len(p) - 2)
        k = (x - i)[:, None]
        return a[i] * (1 - k) + a[i + 1] * k
    for s in range(n):
        x = f[s * per: (s + 1) * per + 1]
        x = np.concatenate([x, [min(x[-1] + (x[-1] - x[0]) * 0.16, len(p) - 1.0)]]) if s < n - 1 else x
        t = np.linspace(0, 1, len(x))[:, None]
        c, w = at(x, p), at(x, r) * (0.955 + lip * t ** 1.5)
        keep = None
        if broken:
            def keep(i, j, s=s):
                q = np.stack(np.broadcast_arrays(i * 2.0, j * 9.0, np.full((1, 1), s * 3.7 + seed)), -1)
                return (noise3(q, 1.0, seed) + 1) / 2 + 0.55 * (1 - i) > broken
        tube(m, mats[s % len(mats)], c, [tuple(v) for v in w], sides, 1, (s == 0, s == n - 1), up, rough, keep)


def wing(m, mat, lead, trail, crumple=0.03, seed=0, holes=0.0, veins=5, vein="dark", vr=0.007, rows=16, cols=9, freq=5.0, loose=True):
    """A dead wing between its leading and its trailing edge, creased and torn,
    with its veins. loose: False leaves no scrap that hangs from neither its
    root nor its leading edge."""
    a, b = spline(lead, 8), spline(trail, 8)
    k = lambda c: np.stack([np.interp(np.linspace(0, 1, rows + 1), np.linspace(0, 1, len(c)), c[:, i]) for i in range(3)], -1)
    a, b = k(a), k(b)
    t = np.linspace(0, 1, cols + 1)
    g = a[:, None] * (1 - t)[None, :, None] + b[:, None] * t[None, :, None]
    n = _unit(np.cross(np.gradient(g, axis=0), np.gradient(g, axis=1)))
    s = np.linspace(0, 1, rows + 1)[:, None]
    fold = noise3(g, freq, seed) + 0.6 * np.sin(t[None] * math.pi * 5 + 4 * s)
    g = g + n * (crumple * fold * np.minimum(1.0, 3.0 * s))[..., None]
    keep = None
    if holes:
        q = np.stack(np.broadcast_arrays(s[:-1] * 7, t[None, :-1] * 5, np.full((1, 1), float(seed))), -1)
        keep = (noise3(q, 1.0, seed + 9) + 1) / 2 - 0.35 * s[:-1] * t[None, :-1] > holes
        keep |= np.broadcast_to(t[None, :-1] < 0.15, keep.shape)
        if not loose:
            held = np.zeros_like(keep)
            held[0], held[:, 0] = keep[0], keep[:, 0]
            while True:
                more = held.copy()
                more[1:] |= held[:-1]
                more[:-1] |= held[1:]
                more[:, 1:] |= held[:, :-1]
                more[:, :-1] |= held[:, 1:]
                more &= keep
                if (more == held).all():
                    break
                held = more
            keep = held
    uv = np.stack(np.broadcast_arrays(s, t[None]), -1)
    surf(m, mat, g, uv, g + n, keep=keep, both=True)
    for v in range(veins):
        j = round(cols * (v / max(1, veins - 1)) ** 1.3 * 0.92)
        line = g[:: 2, j]
        cut = len(line) if v == 0 else max(3, int(len(line) * (0.95 - 0.09 * v)))
        tube(m, vein, line[:cut], [vr * (1.6 if v == 0 else 1.0) * (1 - 0.6 * x) for x in np.linspace(0, 1, cut)], 5, 2)


def bristles(m, mat, at, radii, n, length, r=0.004, seed=0, turn=(0.0, 0.0, 0.0), where=None, lie=(0.0, -0.3, -0.5), sides=3):
    """Hairs on an ellipsoid, each leaning along `lie`."""
    R, at = rot(*turn), np.asarray(at, float)
    lie = np.asarray(lie, float)
    k = 0
    for i in range(n * 3):
        if k >= n:
            break
        z = 2 * _hash(i, 1, 0, seed) - 1
        a = 2 * math.pi * _hash(i, 2, 0, seed)
        w = math.sqrt(1 - z * z)
        d = np.array((w * math.cos(a), w * math.sin(a), z))
        if where and not where(d):
            continue
        k += 1
        b = R @ (d * np.asarray(radii)) + at
        out = _unit(R @ d + lie * (0.6 + 0.6 * _hash(i, 3, 0, seed)))
        q = length * (0.6 + 0.8 * _hash(i, 4, 0, seed))
        tube(m, mat, [b - out * 0.004, b + out * q], [r, r * 0.1], sides, 1, (False, False))


# ---------------------------------------------------------------- textures

def _tiled(n, cells, seed):
    """Value noise in [0, 1] that repeats at its edges."""
    x = np.arange(n) / n * cells
    i = np.floor(x).astype(np.int64)
    f = x - i
    f = f * f * (3 - 2 * f)
    v = lambda a, b: _hash(a[None, :] % cells, b[:, None] % cells, np.zeros((1, 1), np.int64), seed)
    top = v(i, i) * (1 - f)[None] + v(i + 1, i) * f[None]
    low = v(i, i + 1) * (1 - f)[None] + v(i + 1, i + 1) * f[None]
    return top * (1 - f)[:, None] + low * f[:, None]


def cloud(n, cells, seed, octaves=4):
    out, w = np.zeros((n, n)), 0.0
    for k in range(octaves):
        out += _tiled(n, cells * 2 ** k, seed + k) * 0.5 ** k
        w += 0.5 ** k
    return out / w


def cells(n, count, seed):
    """Distances to the nearest and the second nearest of `count` points that
    repeat at the edges: cracks run where they are the same."""
    i = np.arange(count)
    px, py = _hash(i, 5 * i + 1, 0 * i, seed), _hash(i, 7 * i + 3, 0 * i + 1, seed)
    y, x = np.mgrid[0:n, 0:n] / n
    one, two = np.full((n, n), 9.0), np.full((n, n), 9.0)
    for a, b in zip(px, py):
        dx, dy = np.abs(x - a), np.abs(y - b)
        d = np.hypot(np.minimum(dx, 1 - dx), np.minimum(dy, 1 - dy))
        two = np.where(d < one, one, np.minimum(two, d))
        one = np.minimum(one, d)
    return one, two


def mix(a, b, k):
    k = np.clip(k, 0, 1)[..., None]
    return a * (1 - k) + b * k


def chitin(base, light, dark, seed, n=512, cracks=22, crack=0.010, pits=0.5, worn=0.45, stain=0.5, img=None):
    """Dead shell: mottled, pitted, worn pale on its high places, stained and
    cracked. base, light, dark: RGB. img: a painted base instead of a colour."""
    base, light, dark = (np.asarray(c, float) for c in (base, light, dark))
    img = np.broadcast_to(base, (n, n, 3)).astype(float) if img is None else img.astype(float)
    a, b, c = cloud(n, 4, seed), cloud(n, 9, seed + 11), cloud(n, 48, seed + 23, 2)
    img = img * (0.72 + 0.56 * a)[..., None]
    img = mix(img, light, (b - (1 - worn) + 0.10) * 3.0 * worn)
    img = mix(img, dark, (cloud(n, 5, seed + 31) - (1 - stain * 0.75)) * 4.0)
    img = img * (1 - pits * 0.5 * np.clip((c - 0.62) * 5, 0, 1))[..., None]
    img = img * (0.93 + 0.14 * _tiled(n, 128, seed + 41))[..., None]
    if cracks:
        one, two = cells(n, cracks, seed + 51)
        edge = two - one + 0.020 * (cloud(n, 24, seed + 61, 3) - 0.5)
        where = np.clip((cloud(n, 5, seed + 71) - 0.53) * 7, 0, 1)      # here and there, not a net of tiles
        img = mix(img, dark * 0.35, (1 - edge / crack) * where)
        img = mix(img, light, np.clip(1 - np.abs(edge - crack * 1.7) / (crack * 0.8), 0, 1) * 0.35 * where)
    return img


def facets(base, shine, seed, n=256, across=22):
    """A compound eye: rows of facets, dull with dust."""
    y, x = np.mgrid[0:n, 0:n] / n * across
    x = x + 0.5 * (np.floor(y) % 2)
    d = np.hypot(x - np.floor(x) - 0.5, y - np.floor(y) - 0.5)
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3)) * (0.75 + 0.5 * cloud(n, 3, seed))[..., None]
    img = mix(img, np.asarray(shine, float), np.clip(1 - d / 0.30, 0, 1) * 0.55)
    return img * (1 - 0.55 * np.clip((d - 0.38) * 8, 0, 1))[..., None]


def membrane(base, dark, seed, n=512, veins=26, dust=(150, 140, 120)):
    """A wing's smoky skin with its net of fine veins."""
    one, two = cells(n, veins * 6, seed)
    img = np.broadcast_to(np.asarray(base, float), (n, n, 3)) * (0.70 + 0.6 * cloud(n, 4, seed + 3))[..., None]
    img = mix(img, np.asarray(dust, float), (cloud(n, 6, seed + 7) - 0.55) * 2)
    return mix(img, np.asarray(dark, float), 1 - (two - one) / 0.007)


def dead(img, colour=0.74, light=0.88):
    """The colours of something that has been dead for years."""
    grey = img.mean(-1, keepdims=True)
    return (grey + (img - grey) * colour) * light


def to_rgb(img):
    return np.clip(img, 0, 255).astype(np.uint8)


def preview(mesh, colours, size=(420, 560), metres=2.6, yaw=32.0, pitch=8.0, look=(0, 0, 0.95)):
    """A quick painter's view, to check a shape without the engine."""
    from PIL import Image, ImageDraw
    w, h = size
    cam = rot(-pitch, 0, 0) @ rot(0, 0, 180.0 - yaw)
    light = _unit(np.array((0.45, 0.65, 0.75)))
    faces = []
    for mat, tris in mesh.groups.items():
        p = np.array([t[0] for t in tris])
        n = np.array([mk.corner_normals(t[1]) for t in tris]).mean(1)
        c = (p - np.array(look)) @ cam.T
        depth = c[..., 1].mean(1)
        front = (np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])[:, 1]) < 0
        lit = 0.34 + 0.70 * np.maximum(0, n @ light) + 0.10 * np.maximum(0, n @ np.array((-0.8, 0.2, 0.3)))
        x, y = w / 2 + c[..., 0] * h / metres, h / 2 - c[..., 2] * h / metres
        for i in np.nonzero(front)[0]:
            faces.append((depth[i], [(x[i, k], y[i, k]) for k in range(3)], tuple(int(max(0, min(255, q * lit[i]))) for q in colours[mat])))
    faces.sort(key=lambda f: -f[0])
    img = Image.new("RGB", size, (58, 62, 64))
    d = ImageDraw.Draw(img)
    for _, pts, col in faces:
        d.polygon(pts, fill=col)
    return img
