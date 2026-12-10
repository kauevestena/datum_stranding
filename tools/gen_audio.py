"""Generated sound cues (M4b.3). Called by tools/gen_valley.py.

The hunch's directional hiss (specs/controls-and-hud.md#feedback-states): a
short breath of noise, pre-panned in HUNCH_DIRECTIONS directions, because a
player script's sounds play without position (openmw.ambient). Direction k
is k * 360 / HUNCH_DIRECTIONS degrees clockwise from straight ahead: an
equal-power pan by the sine of that angle, and darker (low-passed) from
behind, so ahead and behind differ too. The player script picks the file for
the trap's bearing (domain/hud.lua H.hunchSound).

Deterministic: its own linear congruential noise, no seed from the clock, so
tools/gen_valley.py --check compares the bytes.
"""
import math
import struct

RATE = 16000
SECONDS = 0.35
HUNCH_DIRECTIONS = 8


def sound_path(name):
    return f"sound/datum/{name}.wav"


def wav_stereo(left, right):
    frames = b"".join(struct.pack("<hh", l, r) for l, r in zip(left, right))
    fmt = struct.pack("<HHIIHH", 1, 2, RATE, RATE * 4, 4, 16)
    return (b"RIFF" + struct.pack("<I", 36 + len(frames)) + b"WAVE" + b"fmt " + struct.pack("<I", 16) + fmt
            + b"data" + struct.pack("<I", len(frames)) + frames)


def noise(n, seed=1907):
    x, out = seed, []
    for _ in range(n):
        x = (1103515245 * x + 12345) & 0x7FFFFFFF
        out.append(x / 0x3FFFFFFF - 1.0)
    return out


def hiss(k):
    n = int(RATE * SECONDS)
    a = math.radians(k * 360 / HUNCH_DIRECTIONS)
    raw = noise(n)
    # A hiss: the noise's difference (high-passed). From behind, a one-pole
    # low-pass over it, so it sounds muffled.
    hp = [raw[0]] + [raw[i] - raw[i - 1] for i in range(1, n)]
    behind = math.cos(a) < -1e-9
    if behind:
        y, lp = 0.0, []
        for v in hp:
            y += 0.35 * (v - y)
            lp.append(y * 2.2)
        hp = lp
    pan = math.sin(a)
    gl, gr = math.cos((pan + 1) * math.pi / 4), math.sin((pan + 1) * math.pi / 4)
    left, right = [], []
    for i, v in enumerate(hp):
        t = i / RATE
        env = min(1.0, t / 0.02) * math.exp(-t / 0.11)
        s = 0.42 * env * v
        left.append(max(-32767, min(32767, round(32767 * s * gl))))
        right.append(max(-32767, min(32767, round(32767 * s * gr))))
    return wav_stereo(left, right)


def sounds():
    return {sound_path(f"hunch_{k}"): hiss(k) for k in range(HUNCH_DIRECTIONS)}
