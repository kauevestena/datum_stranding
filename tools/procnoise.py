"""Seeded noise for the generated content. Arithmetic only, so every IEEE-754
machine produces identical output (see tools/gen_valley.py)."""
import math


def hash01(ix, iy, seed):
    h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h ^= h >> 16
    return h / 4294967296.0


def fade(t):
    return t * t * (3.0 - 2.0 * t)


def value_noise(x, y, seed, period=0):
    """Smooth value noise in [0, 1). period > 0 tiles with that lattice period."""
    x0, y0 = math.floor(x), math.floor(y)
    fx, fy = fade(x - x0), fade(y - y0)
    x1, y1 = x0 + 1, y0 + 1
    if period:
        x0, x1, y0, y1 = x0 % period, x1 % period, y0 % period, y1 % period
    a = hash01(x0, y0, seed)
    b = hash01(x1, y0, seed)
    c = hash01(x0, y1, seed)
    d = hash01(x1, y1, seed)
    top = a + (b - a) * fx
    bottom = c + (d - c) * fx
    return top + (bottom - top) * fy


def fbm(x, y, seed, octaves, period=0):
    """Fractal sum in [-1, 1]."""
    total, amp, norm, freq = 0.0, 1.0, 0.0, 1.0
    for o in range(octaves):
        p = period * int(freq) if period else 0
        total += amp * (value_noise(x * freq, y * freq, seed + o * 101, p) * 2.0 - 1.0)
        norm += amp
        amp *= 0.5
        freq *= 2.0
    return total / norm


def ridged(x, y, seed, octaves):
    """Ridged noise in [0, 1]: sharp crests for rocky crags."""
    total, amp, norm, freq = 0.0, 1.0, 0.0, 1.0
    for o in range(octaves):
        n = 1.0 - abs(value_noise(x * freq, y * freq, seed + o * 211) * 2.0 - 1.0)
        total += amp * n * n
        norm += amp
        amp *= 0.5
        freq *= 2.0
    return total / norm


def smoothstep(a, b, x):
    if x <= a:
        return 0.0
    if x >= b:
        return 1.0
    t = (x - a) / (b - a)
    return t * t * (3.0 - 2.0 * t)
