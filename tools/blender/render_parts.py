"""Renders Throttle Trails bike / wheel / rider parts with Blender (headless).

  blender -b --factory-startup -P tools/blender/render_parts.py -- <what> [<what> ...]

<what> is one of:  bike:<id>  wheel:<id>  rider:<id>  props:<group>  backdrop:<world>  ground:<world>
           bikes  wheels  riders  props  backdrops  grounds  all
Output: art_src/renders/<kind>.<id>/<part>.png plus region.json, then run
tools/blender/pack_atlas.py to crop, pack and write assets/art/.

Everything is read from assets/art/rig.json (written by scripts/tools/dump_rig.gd),
so the parts are modelled at exactly the game's joint and anchor positions.
"""
import os
import sys
import json

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))

import tt_common  # noqa: E402
import tt_bikes  # noqa: E402

RIG = json.load(open(os.path.join(ROOT, "assets", "art", "rig.json")))
PPU = RIG["px_per_unit"]
OUT = os.path.join(ROOT, "art_src", "renders")

# render regions in game units (x0, y0, x1, y1): fixed so pixel <-> game maps exactly
REGION_BIKE = (-92, -62, 78, 30)
REGION_WHEEL = (-27, -27, 27, 27)
REGION_RIDER = (-36, -110, 46, 24)


def _write_region(d, region, parts):
    with open(os.path.join(d, "region.json"), "w") as f:
        json.dump({"region": region, "ppu": PPU, "parts": parts}, f)


def do_bike(b):
    tt_common._mats.clear()
    tt_common.reset_scene(REGION_BIKE, PPU)
    parts = tt_bikes.build(b, RIG)
    d = os.path.join(OUT, "bike." + b["id"])
    tt_common.render_parts(d, parts)
    _write_region(d, REGION_BIKE, parts)


def wheel_def(b):
    rim = b["c3"] if b["style"] == "electric" else "c9ced9"
    return {"id": b["id"], "rim": rim, "hub": b["c1"], "studs": b["style"] == "snow"}


def do_wheel(b):
    w = wheel_def(b)
    tt_common._mats.clear()
    tt_common.reset_scene(REGION_WHEEL, PPU)
    parts = tt_bikes.build_wheel(w["rim"], w["hub"], w["studs"])
    d = os.path.join(OUT, "wheel." + b["id"])
    tt_common.render_parts(d, parts)
    _write_region(d, REGION_WHEEL, parts)


def do_rider(r):
    import tt_riders
    tt_common._mats.clear()
    tt_common.reset_scene(REGION_RIDER, PPU)
    parts = tt_riders.build(r, RIG)
    d = os.path.join(OUT, "rider." + r["id"])
    tt_common.render_parts(d, parts)
    _write_region(d, REGION_RIDER, parts)


def do_props(group):
    import tt_props
    import tt_deco
    import tt_fx
    tt_common._mats.clear()
    tt_common.reset_scene(REGION_WHEEL, PPU)
    if group == "deco":
        parts = tt_deco.build()
    elif group == "flip":
        import tt_flip
        parts = tt_flip.build()
    elif group == "fx":
        parts = tt_fx.build()
    else:
        parts = tt_props.build(group)
    d = os.path.join(OUT, "props." + group)
    tt_common.render_parts(d, parts)
    with open(os.path.join(d, "region.json"), "w") as f:
        json.dump({"parts": [p[0] for p in parts], "part_regions": {p[0]: [list(p[1]), p[2]] for p in parts}}, f)


def do_backdrop(wd):
    import tt_backdrop
    tt_common._mats.clear()
    tt_backdrop._bgm.clear()
    tt_common.reset_scene(tt_backdrop.region(0), 0.5)
    parts = tt_backdrop.build(wd)
    d = os.path.join(OUT, "backdrop." + wd["id"])
    tt_common.render_parts(d, parts)
    with open(os.path.join(d, "region.json"), "w") as f:
        json.dump({"parts": [p[0] for p in parts], "part_regions": {p[0]: [list(p[1]), p[2]] for p in parts}}, f)


def do_ground(wd):
    import tt_ground
    tt_common._mats.clear()
    tt_common.reset_scene(tt_ground.REGION, tt_ground.PPU)
    parts = tt_ground.build(wd)
    d = os.path.join(OUT, "ground." + wd["id"])
    tt_common.render_parts(d, parts)
    with open(os.path.join(d, "region.json"), "w") as f:
        json.dump({"parts": [p[0] for p in parts], "part_regions": {p[0]: [list(p[1]), p[2]] for p in parts}}, f)


def main(args):
    bikes = {b["id"]: b for b in RIG["bikes"]}
    riders = {r["id"]: r for r in RIG["riders"]}
    for a in args:
        if a in ("bikes", "all"):
            for b in RIG["bikes"]:
                do_bike(b)
        if a in ("wheels", "all"):
            for b in RIG["bikes"]:
                do_wheel(b)
        if a in ("riders", "all"):
            for r in RIG["riders"]:
                do_rider(r)
        if a in ("grounds", "all"):
            for wd in RIG["worlds"]:
                do_ground(wd)
        if a in ("backdrops", "all"):
            for wd in RIG["worlds"]:
                do_backdrop(wd)
        if a in ("props", "all"):
            for g in ("core", "big", "deco", "fx", "flip"):
                do_props(g)
        if ":" in a:
            k, i = a.split(":", 1)
            if k == "bike":
                do_bike(bikes[i])
            elif k == "wheel":
                do_wheel(bikes[i])
            elif k == "rider":
                do_rider(riders[i])
            elif k == "props":
                do_props(i)
            elif k == "ground":
                do_ground(next(w for w in RIG["worlds"] if w["id"] == i))
            elif k == "backdrop":
                do_backdrop(next(w for w in RIG["worlds"] if w["id"] == i))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv)
