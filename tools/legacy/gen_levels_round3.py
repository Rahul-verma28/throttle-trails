"""Generate scripts/levels/w2..w6.gd from bot-verified building blocks.

Each level is a list of chunk calls; every chunk is a pattern that passed the
QA bot in world 1, re-themed with the world's own hazards.
Run:  python tools/gen_levels.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def P(*a):
    return list(a)

# ---------------------------------------------------------------- chunks
def run(n=400, coins=0, h=50):
    out = [P("flat", n)]
    if coins:
        out.insert(0, P("coins", 60, h, coins, 70, 0))
    return out

def jump(h=110, coins=5):
    """ramp -> gap -> landing slope (lands lower than the lip)."""
    L = 200 + h
    gap = 120 + h
    return [P("flat", 250), P("ramp", L, h), P("coins", 120, h + 40, coins, 70, h * 0.5), P("gap", gap, -h * 0.5),
            P("line", 420, -h * 0.5 - 40), P("flat", 300)]

def big_jump(h=150, coins=6, slow=False):
    out = [P("slope", 300, 60), P("ramp", 320, h), P("coins", 150, h + 80, coins, 70, 80)]
    if slow:
        out.append(P("slowmo", 120, 0))  # cinematic slow motion over the final gap
    return out + [P("gap", 300, -(h * 0.6)), P("line", 600, -(h * 0.4 + 120)), P("flat", 300)]

def hill(h=90, coins=4):
    return [P("coins", 60, h + 50, coins, 70, h * 0.6), P("hill", 500, h), P("flat", 250)]

def bumps(n=3):
    return [P("bumps", n, 260, 36), P("flat", 300)]

def loop(r=190):
    return [P("flat", 600), P("loop", r), P("flat", 500)]

def tnt_jump(h=80):
    return [P("flat", 250), P("ramp", 240, 90), P("tnt", 200, 0), P("tnt", 250, 0),
            P("line", 480, -90), P("flat", 500)]

def spikes_jump(h=100):
    return [P("flat", 250), P("ramp", 260, h), P("wall", -h), P("spikes", 40, 0, 160), P("flat", 600)]

def crates(n=3):
    return [P("crates", 120, 0, n), P("flat", 500)]

def seesaw(l=400):
    return [P("seesaw", 300, 0, l), P("flat", 800)]

def saw_gate(period=2.6):
    return [P("saw", 260, 54, 44, 0, -220, period), P("flat", 600)]

def fall_plat():
    return [P("ramp", 240, 90), P("gap", 160, -30), P("plat", 420, 0, "fall"), P("gap", 220, -100),
            P("line", 200, -30), P("flat", 400)]

def move_plat(amp=24):
    return [P("ramp", 240, 90), P("gap", 180, -30), P("plat", 420, 0, "movey", amp), P("gap", 220, -100),
            P("line", 200, -30), P("flat", 400)]

def water_jump(h=110):
    L = 200 + h
    gap = 120 + h
    return [P("flat", 250), P("ramp", L, h), P("coins", 120, h + 40, 5, 70, h * 0.5), P("water", gap, h + 60),
            P("gap", 0, -h * 0.5), P("line", 420, -h * 0.5 - 40), P("flat", 300)]

def boost_jump(h=130):
    return [P("flat", 200), P("boost", 80, 0), P("flat", 300), P("ramp", 320, h),
            P("coins", 150, h + 90, 6, 80, 100), P("gap", 360, -(h * 0.6)), P("line", 600, -(h * 0.4 + 120)), P("flat", 300)]

def spring(power=1250):
    return [P("spring", 200, 0, power), P("coins", 230, 320, 5, 70, 60), P("flat", 1500)]

def snowballs():
    return [P("snowball", 600, 0, 46), P("flat", 900)]

def icicles():
    return [P("icicle", 200, 0, 240), P("icicle", 420, 0, 240), P("flat", 700)]

def ice(n=700):
    return [P("mat", "ice"), P("flat", n), P("mat", "ground"), P("flat", 200)]

def ghosts():
    return [P("ghost", 300, 140, 80, 2.0), P("flat", 800)]

def pumpkins(n=3):
    return [P("pumpkins", 150, 0, n), P("flat", 600)]

def belt(speed=300):
    return [P("belt", 100, 0, 500, speed), P("flat", 800)]

def breakwall():
    return [P("breakwall", 350, 0, 160), P("flat", 700)]

def stairs():
    return [P("stairs", 4, 100, 24), P("flat", 300)]

def bridge(l=420):
    return [P("flat", 300), P("bridge", l), P("flat", 500)]

def wheel(r=160):
    return [P("flat", 400), P("wheelgap", r), P("flat", 500)]

def cave(n=1400, torches=True):
    out = [P("cave", 0, 0, n, 290)]
    if torches:
        out += [P("torch", x, 0) for x in range(200, n - 100, 420)]
    return out + [P("flat", n)]

def chase(n=2400, r=110):
    """A giant boulder rolls after the rider: rolling hills, then it crumbles."""
    return [P("chase", 100, 0, r, n), P("flat", 400), P("coins", 60, 50, 5, 70, 0), P("hill", 500, 70),
            P("flat", 300), P("bumps", 2, 260, 30), P("flat", 300), P("slope", 400, -80), P("flat", 500)]

def rockfall(n=4):
    return [P("rockfall", 0, 0, n, 1000), P("flat", 1500)]

def blast(n=5):
    return [P("blast", 0, 0, n), P("coins", 300, 50, 5, 70, 0), P("flat", 1100)]

def cp():
    return [P("cp"), P("flat", 650)]

def finale():
    return [P("flat", 500)] + big_jump(150, slow=True) + [P("finish", 200), P("end")]

# ---------------------------------------------------------------- worlds
def level(name, t3, *chunks):
    pieces = [P("flat", 700)]
    for c in chunks:
        pieces += c
    pieces += finale()
    return {"name": name, "stars": [t3, round(t3 * 1.3, 0)], "pieces": pieces}

W2 = [  # Palm Bay: water gaps, boost pads, springs
    level("Beach Day", 18, run(300, 5), water_jump(100), hill(), cp(), water_jump(110), bumps()),
    level("Boost Pads", 20, boost_jump(), run(300, 5), cp(), jump(110), boost_jump(140)),
    level("Spring Break", 22, spring(), jump(100), cp(), spring(1300), water_jump(120)),
    level("Surf Loop", 22, loop(190), water_jump(110), cp(), boost_jump(), loop(200)),
    level("Crate Cove", 24, crates(3), water_jump(100), blast(), cp(), tnt_jump(80), crates(4), jump(120)),
    level("Pier Hopper", 26, fall_plat(), water_jump(110), bridge(), cp(), move_plat(), spring()),
    level("Tide Pool", 26, water_jump(90), water_jump(120), cp(), seesaw(), boost_jump(150)),
    level("Bay Finale", 34, boost_jump(), loop(190), cp(), chase(), tnt_jump(80), water_jump(120), cp(), fall_plat(), spring()),
]

W3 = [  # Frostbite Peaks: ice patches, snowballs, icicles
    level("First Frost", 18, run(300, 5), ice(600), jump(100), cp(), hill(), ice(800)),
    level("Snowball Run", 22, snowballs(), jump(100), cp(), snowballs(), hill(110)),
    level("Icicle Alley", 22, icicles(), ice(600), cp(), jump(120), icicles()),
    level("Frozen Loop", 24, ice(500), loop(190), cp(), jump(110), loop(200)),
    level("Avalanche", 26, snowballs(), tnt_jump(80), cp(), chase(), snowballs(), big_jump(140)),
    level("Glacier Steps", 26, stairs(), ice(600), cave(1200, False), cp(), fall_plat(), seesaw()),
    level("Blizzard", 28, icicles(), jump(110), rockfall(), cp(), ice(800), spikes_jump(), snowballs()),
    level("Peak Finale", 36, ice(600), loop(190), cp(), snowballs(), tnt_jump(80), cp(), icicles(), move_plat()),
]

W4 = [  # Spooky Hollow: ghosts, pumpkins, saws, break walls
    level("Night Ride", 18, run(300, 5), pumpkins(3), jump(100), cp(), hill(), pumpkins(4)),
    level("Ghost Lane", 22, ghosts(), jump(110), cp(), ghosts(), hill(100)),
    level("Grave Saws", 24, saw_gate(2.6), jump(100), cp(), saw_gate(2.2), spikes_jump()),
    level("Haunted Loop", 24, loop(190), pumpkins(3), cp(), loop(200), ghosts()),
    level("Boo Walls", 26, breakwall(), blast(), tnt_jump(80), cp(), breakwall(), jump(120)),
    level("Witch Seesaw", 26, seesaw(), ghosts(), bridge(460), cp(), fall_plat(), saw_gate()),
    level("Crypt Crawl", 28, cave(1600), stairs(), spikes_jump(), cp(), chase(), move_plat(), pumpkins(4)),
    level("Hollow Finale", 36, ghosts(), loop(190), wheel(), cp(), saw_gate(), tnt_jump(80), cp(), breakwall(), spikes_jump()),
]

W5 = [  # Neon Rooftops: belts, moving platforms, springs, boosts
    level("City Lights", 18, run(300, 5), belt(300), jump(100), cp(), boost_jump(), hill()),
    level("Rooftop Hop", 22, move_plat(), jump(110), cp(), move_plat(30), jump(120)),
    level("Spring City", 22, spring(), belt(), cp(), spring(1350), boost_jump()),
    level("Neon Loop", 24, boost_jump(), loop(190), cp(), loop(210), belt()),
    level("Fall Down", 26, fall_plat(), fall_plat(), cp(), blast(), tnt_jump(80), jump(120)),
    level("Saw Tower", 26, saw_gate(2.4), spikes_jump(), cp(), saw_gate(2.0), move_plat()),
    level("Night Express", 28, belt(400), bridge(), boost_jump(), cp(), crates(4), seesaw(), spring()),
    level("Neon Finale", 36, boost_jump(), loop(200), cp(), move_plat(), saw_gate(), blast(6), cp(), fall_plat(), tnt_jump(80)),
]

W6 = [  # Moon Base: low gravity (theme), long floaty jumps, craters
    level("Moon Walk", 20, run(300, 5), hill(120), jump(100), cp(), bumps(4), hill(140)),
    level("Low G Loop", 22, loop(200), jump(110), cp(), loop(220), hill()),
    level("Crater Hops", 24, jump(90), wheel(170), jump(110), cp(), jump(130), big_jump(150)),
    level("Space Saws", 26, saw_gate(2.8), jump(110), cp(), saw_gate(2.2), spikes_jump()),
    level("Boom Base", 26, tnt_jump(80), crates(4), blast(), cp(), tnt_jump(90), boost_jump()),
    level("Orbit Platforms", 28, move_plat(), fall_plat(), cp(), seesaw(), spring(1100)),
    level("Comet Run", 30, boost_jump(), loop(210), rockfall(5), cp(), spikes_jump(), saw_gate(), jump(130)),
    level("Moon Finale", 40, loop(200), tnt_jump(80), cp(), move_plat(), saw_gate(2.4), cp(), boost_jump(), fall_plat(), spring(1100)),
]

HEAD = '''extends RefCounted
## World %d: %s — generated by tools/gen_levels.py from bot-verified chunks.
## Edit the generator, not this file.

static func levels() -> Array:
\treturn %s
'''

def gd(v, ind=1):
    t = "\t"
    if isinstance(v, dict):
        return "{" + ", ".join('"%s": %s' % (k, gd(x, ind)) for k, x in v.items()) + "}"
    if isinstance(v, list):
        if v and isinstance(v[0], dict):
            return "[\n" + "".join(t * (ind + 1) + gd(x, ind + 1) + ",\n" for x in v) + t * ind + "]"
        if v and isinstance(v[0], list):
            return "[\n" + "".join(t * (ind + 1) + gd(x, ind + 1) + ",\n" for x in v) + t * ind + "]"
        return "[" + ", ".join(gd(x, ind) for x in v) + "]"
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, float):
        return "%.1f" % v
    return str(v)

import json
_stars_path = os.path.join(ROOT, "tools", "stars.json")
STARS = json.load(open(_stars_path)) if os.path.exists(_stars_path) else {}

# set-pieces added 2026-12-15 (cannon, switch gate, nitro cans), inserted just before each level's finish;
# scripts/levels/w1.gd (hand-written) has the same ones. Star times for these levels are in stars.json.
SET_PIECES = {
    2: [P("flat", 300), P("cannon", 460, -40), P("flat", 200)],
    5: [P("flat", 200), P("switchgate", 420), P("flat", 100)],
    3: [P("flat", 200), P("nitro", 150, 40), P("flat", 300)],
    6: [P("flat", 200), P("nitro", 150, 40), P("flat", 300)],
}

def add_set_pieces(lv):
    for i, l in enumerate(lv):
        extra = SET_PIECES.get(i + 1)
        if not extra:
            continue
        k = next(j for j, pc in enumerate(l["pieces"]) if pc[0] == "finish")
        l["pieces"][k:k] = [list(e) for e in extra]

for n, name, lv in [(2, "Palm Bay", W2), (3, "Frostbite Peaks", W3), (4, "Spooky Hollow", W4),
                    (5, "Neon Rooftops", W5), (6, "Moon Base", W6)]:
    add_set_pieces(lv)
    for i, l in enumerate(lv):
        l["stars"] = STARS.get("%d-%d" % (n, i + 1), [float(l["stars"][0]), float(l["stars"][1])])
    with open(os.path.join(ROOT, "scripts", "levels", "w%d.gd" % n), "w", encoding="utf-8") as f:
        f.write(HEAD % (n, name, gd(lv, 1)))
print("ok")
