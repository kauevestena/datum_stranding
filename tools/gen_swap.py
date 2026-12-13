"""The asset swap check (asset pipeline, acceptance): replacement models for a
generic head and one piece of survey equipment, written to a data directory
that the engine loads after the game's own.

- The head: the second surveyor's body (ds_surveyor_b.dae, head and hair
  included) replaced by the first surveyor's mesh. The record ID and the
  item the mission equips stay ds_surveyor_b.
- The equipment: the base station (ds_base_station.dae) replaced by another
  model: a fixed-height pole on a bipod instead of the tripod, with no
  battery case. It keeps the asset interface of tools/gen_kit.py: socket_mark
  at the origin on the B01 mark and socket_arp at the fixture's antenna
  height above it, and a slim collision column at the centre.

Nothing in the mission, the domain, the records or the saves changes. Run the
Easy route with the directory as extra data and compare its survey results
with a route on the game's own models:

  python3 tools/gen_swap.py OUT
  tools/omw_probe.sh ENGINE SUITE --route easy --display xvfb --seconds 600 \
      --extra-data OUT

Usage: python3 tools/gen_swap.py OUT   (writes OUT/meshes/datum/...)
       python3 tools/gen_swap.py --check   (sockets only, writes nothing)
"""
import argparse
import json
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))

import gen_kit  # noqa: E402
import gen_valley  # noqa: E402
import meshkit as mk  # noqa: E402

HEAD_FROM = "content/meshes/datum/ds_surveyor_a.dae"
HEAD_TO = "meshes/datum/ds_surveyor_b.dae"
BASE_TO = f"meshes/{gen_kit.model_path('ds_base_station')}"


def pole_base(h):
    """The base receiver on a fixed-height pole held by a bipod."""
    m = mk.Mesh()
    gen_kit.strut(m, "alu", (0.0, 0.0, -0.05), (0.0, 0.0, h), 0.02, sides=8)     # pole, its point in the mark
    gen_kit.strut(m, "yellow", (0.0, 0.0, 0.9), (0.0, 0.0, 1.1), 0.026, sides=8)  # bipod clamp
    for side in (-1.0, 1.0):
        foot = (-0.55, side * 0.45, 0.0)
        gen_kit.strut(m, "dark", (0.0, 0.0, 1.0), foot, 0.012)
        gen_kit.strut(m, "dark", foot, (foot[0], foot[1], -0.04), 0.008, sides=4)
    m.box("dark", (-0.05, -0.05, 1.2), (0.05, 0.05, 1.26), collide=False)          # bubble level
    gen_kit.antenna(m, (0.0, 0.0, h))
    m.merge_collision_box((-0.12, -0.12, 0.0), (0.12, 0.12, h))
    return m, [("mark", (0.0, 0.0, 0.0)), ("arp", (0.0, 0.0, h))]


def check(fx):
    """The replacement keeps the asset interface: the same sockets at the same
    places as the game's own base station."""
    h = gen_kit.antenna_height(fx)
    _, own = gen_kit.MODELS["ds_base_station"](h)
    _, new = pole_base(h)
    return [] if dict(own) == dict(new) else [f"sockets {dict(new)} differ from {dict(own)}"]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("out", nargs="?", help="data directory to write")
    ap.add_argument("--check", action="store_true", help="check the sockets only")
    args = ap.parse_args()
    if not args.out and not args.check:
        ap.error("give OUT or --check")
    with open(gen_valley.FIXTURE, encoding="utf-8") as f:
        fx = json.load(f)
    bad = check(fx)
    if bad:
        print("gen_swap:", "; ".join(bad))
        return 1
    print("gen_swap: the replacement base station keeps socket_mark and socket_arp")
    if args.check:
        return 0
    mats = {m: gen_kit.tex_path(m) for m in gen_kit.MATERIALS}
    mesh, sockets = pole_base(gen_kit.antenna_height(fx))
    base = mk.collada(mesh, mats, gen_valley.UNITS_PER_METRE, "ds_base_station", sockets, tool="tools/gen_swap.py")
    os.makedirs(os.path.join(args.out, os.path.dirname(BASE_TO)), exist_ok=True)
    with open(os.path.join(args.out, BASE_TO), "w" if isinstance(base, str) else "wb") as f:
        f.write(base)
    shutil.copyfile(os.path.join(ROOT, HEAD_FROM), os.path.join(args.out, HEAD_TO))
    print("wrote", os.path.join(args.out, BASE_TO))
    print("wrote", os.path.join(args.out, HEAD_TO))
    return 0


if __name__ == "__main__":
    sys.exit(main())
