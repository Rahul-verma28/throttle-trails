"""Generate scripts/levels/w1..w6.gd (round 4, 2026-12-19): world 1 has 40 levels, the others 12.

World 1 follows a curriculum (W1_PLAN): every level has a signature - one new obstacle per level
up to 26, then combinations of them, each level longer, tighter and harder than the one before,
ending in a finale that runs every obstacle in the game.

Every level is composed from building blocks ("chunks") that each passed the QA bots on
their own. A difficulty dial d (0..1) rises through every world and from world to world and
scales gap widths, hazard counts, timing windows and how little flat ground sits between
obstacles. Levels are composed with a seeded RNG, so the output is repeatable.

Run:  python tools/gen_levels.py            (writes the six world files)
      python tools/gen_levels.py --list     (prints a summary per level)
Star times come from tools/stars.json ("W-L": [3-star, 2-star]); tools/make_stars.py writes it
from QA results. Levels without an entry get an estimate from their length.
The round-3 generator and hand-written world 1 are kept in tools/legacy/ for reference.
"""
import os, sys, json, random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEVEL_COUNTS = [40, 35, 35, 30, 30, 30]


def P(*a):
    return list(a)


def lerp(a, b, t):
    return a + (b - a) * t


class Ctx:
    """Per-chunk context: difficulty d, rng, and the trailing-flat factor."""
    def __init__(self, d, rng, g=1.0):
        self.d = d
        self.rng = rng
        self.g = g                       # world gravity (Moon Base 0.55: everything flies higher)
        self.pad = lerp(1.0, 0.75, d)    # harder = less breathing room between obstacles

    def f(self, n):
        return P("flat", int(round(n * self.pad / 10.0) * 10))

    def r(self, a, b):
        return self.rng.uniform(a, b)

    def i(self, a, b):
        return self.rng.randint(a, b)


# ---------------------------------------------------------------- chunks
# each returns a list of pieces; c is a Ctx

def run(c, n=400, coins=5):
    return [P("coins", 60, 50, coins, 70, 0), P("flat", n)]

def jump(c, coins=5):
    """ramp -> gap -> landing slope (lands lower than the lip). Gap grows with difficulty."""
    h = int(lerp(90, 145, c.d) + c.r(-8, 8))
    gap = int((120 + h) * lerp(1.0, 1.18, c.d))
    drop = h * 0.5 + lerp(0, 50, c.d)
    return [P("flat", 350), P("ramp", 200 + h, h), P("coins", 120, h + 40, coins, 70, h * 0.5),
            P("gap", gap, -drop), P("line", 420, -40), c.f(300)]

def double_jump(c):
    """two jumps back to back, the second one longer."""
    out = jump(c, 4)
    out[-1] = P("flat", 300)   # 180 was too short to get back up to speed (QA round 4a)
    return out + jump(c, 5)[1:]

def big_jump(c, slow=False, coins=6):
    h = int(lerp(150, 175, c.d))
    gap = int(lerp(300, 380, c.d))
    # run-up first: arriving slow off the landing of the last jump left riders short (QA w1a)
    out = [P("flat", 350), P("slope", 300, 60), P("ramp", 320, h), P("coins", 150, h + 80, coins, 70, 80)]
    if slow:
        out.append(P("slowmo", 120, 0))  # cinematic slow motion over the final gap
    return out + [P("gap", gap, -(h * 0.6 + lerp(0, 60, c.d))), P("line", 600, -(h * 0.4 + 120)), c.f(300)]

def hill(c, coins=4):
    h = int(lerp(80, 130, c.d))
    return [P("coins", 60, h + 50, coins, 70, h * 0.6), P("hill", 500, h), c.f(250)]

def bumps(c):
    n = c.i(3, 3 + int(c.d * 3))
    return [P("bumps", n, 260, int(lerp(32, 46, c.d))), c.f(300)]

def loop(c):
    return [P("flat", 600), P("loop", int(lerp(185, 215, c.d))), c.f(500)]

def tnt_jump(c):
    """kicker, then TNT on the far slope: fly over all of it or go up in smoke."""
    # the two layouts round 3 proved (2 TNT on a 90 kicker, 3 TNT on a 120 kicker), with a
    # proper run-up: arriving slow off the last obstacle is what put riders on the TNT
    if c.d < 0.5:
        return [P("flat", 450), P("ramp", 240, 90), P("tnt", 200, 0), P("tnt", 250, 0), P("line", 480, -90), c.f(500)]
    return [P("flat", 500), P("ramp", 280, 120), P("tnt", 230, 0), P("tnt", 280, 0), P("tnt", 330, 0),
            P("line", 540, -120), c.f(400)]

def spikes_jump(c):
    h = int(lerp(100, 135, c.d))
    w = int(lerp(150, 185, c.d))
    return [P("flat", 400), P("ramp", 240 + h * 0.6, h), P("wall", -h), P("spikes", 40, 0, w), P("flat", w + 420), c.f(200)]

def crates(c):
    # at most 4: a taller pile reaches the rider's head at full speed (QA w1a, 1-40)
    return [P("crates", 120, 0, c.i(3, 3 + int(c.d * 1.5))), c.f(500)]

def seesaw(c):
    return [P("seesaw", 300, 0, int(lerp(380, 440, c.d))), c.f(800)]

def saw_gate(c):
    # fixed timing (round 5): watch it and go, like every saw on the ground
    return [P("flat", 500), P("saw", 260, 54, 44, 0, -220, round(lerp(2.6, 2.3, c.d), 2), 0, 0.45, 1), c.f(600)]

def saw_row(c):
    """two or three rising saws, each its own timing gate with room to stop in front of it.
    (A wave timed for full speed broke for anyone who stops and waits: QA r5b.)"""
    k = 2 + int(c.d > 0.85)
    per = round(lerp(2.6, 2.35, c.d), 2)
    out = [P("flat", 500)]
    for j in range(k):
        out += [P("saw", 300, 54, 44, 0, -220, per, round(c.r(0, 1), 2), 0.45, 1), P("flat", 950)]
    return out + [c.f(300)]

def fall_plat(c):
    return [P("flat", 350), P("ramp", 240, 90), P("gap", 160, -30), P("plat", 420, 0, "fall"), P("gap", 220, -100),
            P("line", 200, -30), c.f(400)]

def move_plat(c):
    return [P("flat", 350), P("ramp", 240, 90), P("gap", 180, -30), P("plat", 420, 0, "movey", 24), P("gap", 220, -100),
            P("line", 200, -30), c.f(400)]

def water_jump(c):
    h = int(lerp(95, 140, c.d))
    gap = int((120 + h) * lerp(1.0, 1.2, c.d))
    return [P("flat", 350), P("ramp", 200 + h, h), P("coins", 120, h + 40, 5, 70, h * 0.5), P("water", gap, h + 60),
            P("gap", 0, -h * 0.5 - lerp(0, 40, c.d)), P("line", 420, -40), c.f(300)]

def boost_jump(c):
    h = int(lerp(125, 150, c.d))
    gap = int(lerp(360, 385, c.d))
    return [P("flat", 200), P("boost", 80, 0), P("flat", 300), P("ramp", 320, h),
            P("coins", 150, h + 90, 6, 80, 100), P("gap", gap, -(h * 0.6)), P("line", 600, -(h * 0.4 + 120)), c.f(300)]

def spring(c):
    power = int(lerp(1250, 1300, c.d))
    # the spring throws the bike a long way: leave room to land before the next obstacle
    return [P("spring", 200, 0, power), P("coins", 230, 320, 5, 70, 60), P("flat", 2100)]

def snowballs(c):
    return [P("snowball", 600, 0, int(lerp(44, 54, c.d))), c.f(900)]

def icicles(c):
    n = 2 + int(c.d * 2)
    return [P("icicle", 200 + 220 * k, 0, 240) for k in range(n)] + [P("flat", 300 + 220 * n), c.f(400)]

def ice(c):
    n = int(lerp(600, 900, c.d))
    return [P("mat", "ice"), P("flat", n), P("mat", "ground"), c.f(200)]

def ghosts(c):
    # room in front of each ghost to stop and time it (round 5)
    out = [P("flat", 500), P("ghost", 300, 140, 80, 2.0), P("flat", 500)]
    if c.d > 0.75:
        out += [P("flat", 500), P("ghost", 300, 120, 80, 1.9), P("flat", 400)]
    return out + [c.f(400)]

def pumpkins(c):
    return [P("pumpkins", 150, 0, c.i(3, 3 + int(c.d * 3))), c.f(600)]

def belt(c):
    return [P("belt", 100, 0, 500, int(lerp(300, 420, c.d))), c.f(800)]

def breakwall(c):
    return [P("breakwall", 350, 0, 160), c.f(700)]

def stairs(c):
    return [P("stairs", 4, 100, 24), c.f(300)]

def bridge(c):
    return [P("flat", 300), P("bridge", int(lerp(420, 520, c.d))), c.f(500)]

def wheel(c):
    return [P("flat", 400), P("wheelgap", int(lerp(160, 175, c.d))), c.f(500)]

def cave(c):
    n = int(lerp(1200, 1700, c.d))
    return [P("cave", 0, 0, n, 290)] + [P("torch", x, 0) for x in range(200, n - 100, 420)] + [P("flat", n)]

def chase(c):
    """A giant boulder rolls after the rider: rolling hills, then it crumbles."""
    n = int(lerp(2300, 2600, c.d))
    return [P("chase", 100, 0, 110, n), P("flat", 400), P("coins", 60, 50, 5, 70, 0), P("hill", 500, 70),
            P("flat", 300), P("bumps", 2, 260, 30), P("flat", 300), P("slope", 400, -80), P("flat", 500)]

def rockfall(c):
    return [P("rockfall", 0, 0, 4 + int(c.d * 2), 1000), P("flat", 1500)]

def blast(c):
    return [P("blast", 0, 0, 5 + int(c.d * 2)), P("coins", 300, 50, 5, 70, 0), P("flat", 1100)]

def saw_pit(c):
    """from round-3 1-6: hop a spiked drop with a saw spinning over the lip."""
    # round 5: the saw guards the run-up (a timing gate you can stop for), then the spiked drop
    return [P("flat", 900), P("saw", 300, 46, 46, 0, -220, round(lerp(2.8, 2.5, c.d), 2), 0, 0.45, 1), P("flat", 700),
            P("ramp", 260, 100), P("wall", -100), P("spikes", 40, 0, 120), P("flat", 520), c.f(600)]


# ---------------------------------------------------------------- skill chunks (round 5)
# Holding gas does not get through these. A crusher is a timing gate: stop, watch it, go.
# A blade jump hangs a saw over the arc a full-speed jump flies: ease off before the kicker.
# Calibrated with the obstacle bench (gen_levels.py --test): gas-only dies, the QA pro bot
# (brakes to the botzone speed, waits at gates) gets through with no crash.

def crusher(c):
    shp = round(lerp(1.5, 2.2, c.d), 2)
    per = round(c.r(2.4, 2.9), 2)
    return [P("flat", 900), P("saw", 300, 54, 46, 0, -230, per, round(c.r(0, 1), 2), shp, 1), P("flat", 800)]

def crusher2(c):
    shp = round(lerp(1.5, 2.2, c.d), 2)
    return [P("flat", 900), P("saw", 300, 54, 46, 0, -230, round(c.r(2.4, 2.9), 2), round(c.r(0, 1), 2), shp, 1),
            P("flat", 1200), P("saw", 0, 54, 46, 0, -230, round(c.r(2.4, 2.9), 2), round(c.r(0, 1), 2), shp, 1),
            P("flat", 800)]

def saw_jump(c):
    gy = int(lerp(188, 170, c.d))
    return [P("flat", 300), P("botzone", 0, 0, 1100, 780), P("flat", 800), P("ramp", 160, 50),
            P("saw", 460, gy, 40, 0, 0, 2.0, 0, 1.0, 0), P("gap", 200, 0), P("flat", 700)]


CHUNKS = {f.__name__: f for f in [crusher, crusher2, saw_jump, jump, double_jump, big_jump, hill, bumps, loop, tnt_jump, spikes_jump, crates, seesaw,
                                  saw_gate, saw_row, fall_plat, move_plat, water_jump, boost_jump, spring,
                                  snowballs, icicles, ice, ghosts, pumpkins, belt, breakwall, stairs, bridge, wheel,
                                  cave, chase, rockfall, blast, saw_pit]}
# at most this many of a chunk in one level (anything not listed: 3)
CAP = {"loop": 2, "chase": 1, "cave": 1, "rockfall": 1, "blast": 1, "spring": 2, "seesaw": 2,
       "big_jump": 2, "ice": 2, "stairs": 1, "bridge": 2, "wheel": 1, "breakwall": 2, "belt": 2}
# chunks that only appear once the dial passes a value
MIN_D = {"double_jump": 0.3, "saw_row": 0.35, "saw_pit": 0.3, "chase": 0.25, "rockfall": 0.25,
         "blast": 0.2, "seesaw": 0.15, "loop": 0.1}

# ---------------------------------------------------------------- worlds
# (name, pool with weights). Pools re-theme the same tested blocks with each world's hazards.
WORLDS = [
    ("Sunrise Canyon", {"jump": 4, "double_jump": 2, "big_jump": 1, "hill": 2, "bumps": 2, "tnt_jump": 3, "spikes_jump": 2,
                        "saw_gate": 2, "saw_row": 1, "saw_pit": 2, "crates": 2, "seesaw": 1, "fall_plat": 1, "move_plat": 1,
                        "loop": 1, "wheel": 1, "chase": 1, "rockfall": 1, "blast": 1, "spring": 1, "bridge": 1,
                        "breakwall": 1, "stairs": 1}),
    ("Palm Bay", {"water_jump": 4, "boost_jump": 3, "jump": 2, "double_jump": 2, "spring": 2, "crates": 2, "tnt_jump": 2,
                  "loop": 1, "fall_plat": 2, "move_plat": 2, "bridge": 2, "seesaw": 1, "chase": 1,
                  "blast": 1, "hill": 1, "bumps": 1}),
    ("Frostbite Peaks", {"ice": 2, "snowballs": 3, "icicles": 3, "jump": 3, "double_jump": 2, "loop": 1, "tnt_jump": 2,
                         "chase": 1, "stairs": 1, "cave": 1, "fall_plat": 1, "seesaw": 1, "rockfall": 1,
                         "spikes_jump": 2, "hill": 1, "big_jump": 1}),
    ("Spooky Hollow", {"pumpkins": 3, "ghosts": 3, "saw_gate": 2, "saw_row": 2, "saw_pit": 2, "spikes_jump": 2,
                       "breakwall": 2, "blast": 1, "tnt_jump": 2, "seesaw": 1, "bridge": 1, "fall_plat": 1, "cave": 1,
                       "stairs": 1, "chase": 1, "move_plat": 1, "wheel": 1, "jump": 2, "loop": 1}),
    ("Neon Rooftops", {"belt": 2, "move_plat": 3, "spring": 2, "boost_jump": 3, "loop": 1, "fall_plat": 2,
                       "blast": 1, "tnt_jump": 2, "saw_gate": 2, "saw_row": 2, "spikes_jump": 2, "bridge": 1, "crates": 1,
                       "seesaw": 1, "double_jump": 2}),
    ("Moon Base", {"hill": 2, "jump": 3, "double_jump": 3, "bumps": 1, "loop": 1, "wheel": 1, "big_jump": 2, "saw_gate": 2,
                   "saw_row": 2, "spikes_jump": 2, "tnt_jump": 2, "crates": 1, "blast": 1, "boost_jump": 2, "move_plat": 1,
                   "fall_plat": 1, "seesaw": 1, "spring": 1, "rockfall": 1, "saw_pit": 1}),
]

NAMES = [
    ["First Ride", "Hop Along", "Loop-de-Loop", "Boom Valley", "Seesaw Mesa", "Saw Canyon", "Big Air", "Rattle Ridge",
     "Dust Devil", "Mesa Madness", "Red Rock Rush", "Canyon Finale"],
    ["Beach Day", "Boost Pads", "Spring Break", "Surf Loop", "Crate Cove", "Pier Hopper", "Tide Pool", "Coral Climb",
     "Riptide", "Lighthouse Leap", "Storm Surge", "Bay Finale"],
    ["First Frost", "Snowball Run", "Icicle Alley", "Frozen Loop", "Avalanche", "Glacier Steps", "Blizzard", "Frostbite",
     "Ice Palace", "Yeti Tracks", "Whiteout", "Peak Finale"],
    ["Night Ride", "Ghost Lane", "Grave Saws", "Haunted Loop", "Boo Walls", "Witch Seesaw", "Crypt Crawl", "Bat Cave",
     "Pumpkin Patch", "Graveyard Shift", "Midnight Mayhem", "Hollow Finale"],
    ["City Lights", "Rooftop Hop", "Spring City", "Neon Loop", "Fall Down", "Saw Tower", "Night Express", "Laser Lane",
     "Skyline Sprint", "Gridlock", "Blackout", "Neon Finale"],
    ["Moon Walk", "Low G Loop", "Crater Hops", "Space Saws", "Boom Base", "Orbit Platforms", "Comet Run", "Dark Side",
     "Meteor Shower", "Zero G", "Event Horizon", "Moon Finale"],
]

# set pieces (cannon, switch gate, nitro cans) placed at a checkpoint boundary
SET_PIECES = {
    3: [P("flat", 300), P("cannon", 460, -40), P("flat", 200)],
    8: [P("flat", 300), P("cannon", 500, -60), P("flat", 200)],
    6: [P("flat", 200), P("switchgate", 420), P("flat", 100)],
    11: [P("flat", 200), P("switchgate", 460), P("flat", 100)],
    4: [P("flat", 200), P("nitro", 150, 40), P("flat", 300)],
    9: [P("flat", 200), P("nitro", 150, 40), P("flat", 300)],
}


# ---------------------------------------------------------------- world 1: 40 levels
# (name, signature obstacles, set piece). The signature appears 2-3 times; the rest of the level
# draws from every obstacle introduced so far, with hazards taking a bigger share as d rises.
W1_PLAN = [
    # 1-10: the basics, one new idea per level
    ("First Ride", [], None),
    ("Hop Along", ["jump"], None),
    ("Rattle Road", ["bumps", "hill"], None),
    ("Crate Smash", ["crates"], None),
    ("Boom Valley", ["tnt_jump"], None),
    ("Plank Bridge", ["bridge"], None),
    ("Big Air", ["big_jump"], None),
    ("Stair Climb", ["stairs"], None),
    ("Cannonball", ["jump", "big_jump"], "cannon"),
    ("Loop-de-Loop", ["loop"], None),
    # 11-20
    ("Spike Pit", ["spikes_jump"], None),
    ("Nitro Run", ["boost_jump"], "nitro"),
    ("Seesaw Mesa", ["seesaw"], None),
    ("Saw Canyon", ["saw_gate"], None),
    ("Wall Breaker", ["breakwall"], None),
    ("Spring Fling", ["spring"], None),
    ("Switchback", ["double_jump"], "switchgate"),
    ("Crumble Ledge", ["fall_plat"], None),
    ("Rolling Stone", ["wheel"], None),
    ("Lift Off", ["move_plat", "saw_gate"], None),
    # 21-30: the big hazards
    ("Saw Mill", ["saw_row"], None),
    ("Rockslide", ["rockfall"], None),
    ("Dark Tunnel", ["cave"], None),
    ("Boulder Chase", ["chase"], None),
    ("Blast Zone", ["blast"], "cannon2"),
    ("Saw Pit", ["saw_pit"], None),
    ("TNT Gauntlet", ["tnt_jump", "spikes_jump"], None),
    ("Sky Ledges", ["fall_plat", "move_plat"], "nitro"),
    ("Demolition", ["breakwall", "blast", "crates"], None),
    ("Saw Storm", ["saw_gate", "saw_row", "saw_pit"], "switchgate2"),
    # 31-40: everything, longer and tighter
    ("Loop Frenzy", ["loop", "boost_jump", "big_jump"], None),
    ("Rock and Roll", ["rockfall", "chase", "wheel"], None),
    ("Spring Board", ["spring", "seesaw", "double_jump"], None),
    ("Deep Cavern", ["cave", "spikes_jump", "saw_pit"], None),
    ("Cannon Alley", ["big_jump", "tnt_jump"], "cannon2"),
    ("Dust Storm", ["double_jump", "saw_row", "fall_plat"], "nitro"),
    ("Devil's Spine", ["spikes_jump", "saw_gate", "tnt_jump"], None),
    ("Red Rock Rush", ["move_plat", "wheel", "saw_pit"], "switchgate2"),
    ("Mesa Madness", ["double_jump", "saw_row", "spikes_jump", "fall_plat"], None),
    ("Canyon Finale", None, None),
]
# the finale: every obstacle once, in an order that keeps springs off timed hazards
W1_FINALE = ["jump", "bumps", "tnt_jump", "bridge", "spikes_jump", "loop", "saw_gate", "crates", "fall_plat",
             "double_jump", "seesaw", "saw_row", "boost_jump", "breakwall", "move_plat", "wheel", "spring",
             "stairs", "saw_pit", "big_jump", "rockfall", "cave", "chase", "blast", "hill", "spikes_jump",
             "tnt_jump", "saw_row"]
HAZARDS = {"tnt_jump", "spikes_jump", "saw_gate", "saw_row", "saw_pit", "fall_plat", "move_plat", "wheel", "chase",
           "rockfall", "blast", "double_jump", "big_jump"}
# a signature never repeats more than this in one level (long set pieces)
SIG_MAX = {"chase": 1, "cave": 1, "rockfall": 2, "blast": 2, "stairs": 2}
TIMED = ("saw_gate", "saw_row", "saw_pit", "ghosts")
# obstacles that leave the bike slow or still in the air, and obstacles that need full speed or
# a clean landing first: between the two the composer adds run-up (QA w1b: 1-26, 2-12, 6-6, 6-12)
SLOW_EXIT = {"seesaw", "bridge", "spring", "boost_jump", "big_jump", "blast", "rockfall", "chase", "wheel", "double_jump"}
NEEDS_ROOM = {"tnt_jump", "spikes_jump", "saw_pit", "saw_row", "saw_gate", "ghosts", "big_jump", "fall_plat", "move_plat"}
GRAVITY = [1.0, 1.0, 1.0, 1.0, 1.0, 0.55]


# airborne obstacles: on the Moon (gravity 0.55) every one of them means 1.5 s+ of air
AIR = {"jump", "spikes_jump", "tnt_jump", "double_jump", "big_jump", "boost_jump", "water_jump", "spring",
       "fall_plat", "move_plat", "saw_gate"}
# timed saws you meet in mid-air: unfair with Moon airtime (QA w1c 6-5, 6-6), not used there
LOW_G_BANNED = {"saw_row", "saw_pit", "double_jump", "spikes_jump", "fall_plat", "tnt_jump", "boost_jump"}


def room(prev, k, c):
    if prev in SLOW_EXIT and k in NEEDS_ROOM:
        return [P("flat", 450 if c.g >= 1.0 else 750)]
    if c.g < 1.0 and prev in AIR and k in NEEDS_ROOM:
        return [P("flat", 750)]
    return []
SETS = {
    "cannon": [P("flat", 300), P("cannon", 460, -40), P("flat", 200)],
    "cannon2": [P("flat", 300), P("cannon", 500, -60), P("flat", 200)],
    "switchgate": [P("flat", 200), P("switchgate", 420), P("flat", 100)],
    "switchgate2": [P("flat", 200), P("switchgate", 460), P("flat", 100)],
    "nitro": [P("flat", 200), P("nitro", 150, 40), P("flat", 300)],
}


def w1_difficulty(i):
    return min(1.0, 0.08 + 0.92 * (i / 39.0) ** 0.85)


def _valid(seq):
    for a, b in zip(seq, seq[1:]):
        if a == b or (a == "spring" and b in TIMED):
            return False
    return True


def compose_w1(i):
    name, sig, setp = W1_PLAN[i]
    d = w1_difficulty(i)
    rng = random.Random("tt-r4b-w1-%d" % i)
    c = Ctx(d, rng)
    if i == 0:
        seq = ["hill", "jump", "bumps", "crates", "jump", "hill", "tnt_jump", "crates", "jump", "bumps"]
    elif sig is None:
        seq = list(W1_FINALE)
    else:
        n = int(round(9 + 17 * i / 39.0))
        intro = {"jump", "hill", "bumps"}
        recent = set()
        for j in range(i + 1):
            f = W1_PLAN[j][1] or []
            intro |= set(f)
            if j >= i - 5:
                recent |= set(f)
        copies = 3 if len(sig) == 1 else 2
        bag = []
        for k in sig:
            bag += [k] * min(copies, SIG_MAX.get(k, copies))
        used = {k: bag.count(k) for k in sig}
        # fill: hazards gain weight with d, fillers lose it; recent ideas come back more often
        while len(bag) < n:
            names = [k for k in sorted(intro) if used.get(k, 0) < CAP.get(k, 3) and k not in sig]
            if not names:   # early levels know few obstacles: let them repeat a little more
                names = [k for k in sorted(intro) if used.get(k, 0) < CAP.get(k, 3) + 2]
            wts = [((0.6 + 2.0 * d) if k in HAZARDS else (1.4 - 0.8 * d)) * (1.5 if k in recent else 1.0) for k in names]
            k = rng.choices(names, weights=wts)[0]
            used[k] = used.get(k, 0) + 1
            bag.append(k)
        for _ in range(400):
            rng.shuffle(bag)
            # the signature shows up early: it is what the level is about
            first = next(j for j, k in enumerate(bag) if k in sig)
            if first > 2:
                t = rng.randint(0, 2)
                bag[first], bag[t] = bag[t], bag[first]
            if _valid(bag):
                break
        seq = bag
    n = len(seq)
    ncp = max(2, n // 5)
    cut = [round(n * (j + 1) / (ncp + 1)) for j in range(ncp)]
    pieces = [P("flat", 700)]
    if i == 0:
        pieces = [P("hint", 260, 0, "gas"), P("flat", 700), P("coins", 100, 50, 5, 70, 0)]
    extra = SETS.get(setp) if setp else None
    warned = False
    for j, k in enumerate(seq):
        if j in cut:
            if extra and j == cut[len(cut) // 2]:
                pieces += [list(e) for e in extra]
            pieces += [P("cp"), P("flat", 650)]
        if i == 0 and j == 1:
            pieces.append(P("hint", 0, 0, "back"))
        pieces += room(seq[j - 1] if j else None, k, c)
        if sig and not warned and k in sig and (W1_PLAN[i - 1][1] is not None) and not (set(sig) & set(W1_PLAN[i - 1][1] or [])):
            pieces.append(P("sign", 60, 0, "!"))   # a warning sign before the new obstacle
            warned = True
        pieces += CHUNKS[k](c)
    if i == 0:
        pieces.append(P("hint", 80, 0, "flip"))
    pieces += [P("flat", 400)] + big_jump(c, slow=True) + [P("finish", 200), P("end")]
    return seq, pieces


TOTAL = sum(LEVEL_COUNTS)
SKILL = ("crusher", "crusher2", "saw_jump")
# extra level names: world word lists (the first 11 of NAMES stay, its "... Finale" closes the world)
NAME_WORDS = [
    None,
    (["Coral", "Tide", "Surf", "Reef", "Lagoon", "Harbor", "Dune", "Sunset", "Breaker", "Driftwood", "Shell", "Gull",
      "Palm", "Sandbar", "Pelican"], ["Run", "Rush", "Leap", "Dash", "Gauntlet", "Drop", "Ridge", "Alley", "Sprint",
                                       "Crossing", "Climb", "Chase"]),
    (["Glacier", "Snowdrift", "Frost", "Crystal", "Polar", "Tundra", "Iceberg", "Sleet", "Hailstone", "Cold Snap",
      "Permafrost", "North Wind", "Ice Fang", "Snowcap", "Rime"], ["Run", "Pass", "Leap", "Gauntlet", "Drop", "Ridge",
                                                                    "Alley", "Sprint", "Crossing", "Climb", "Descent"]),
    (["Coffin", "Phantom", "Crypt", "Raven", "Goblin", "Lantern", "Cauldron", "Skull", "Banshee", "Spider",
      "Tombstone", "Wraith", "Howl", "Grim"], ["Run", "Rush", "Leap", "Dash", "Gauntlet", "Drop", "Ridge", "Alley",
                                                "Crawl", "Crossing", "Climb"]),
    (["Laser", "Chrome", "Pixel", "Turbo", "Billboard", "Antenna", "Elevator", "Subway", "Glitch", "Voltage",
      "Synth", "Hologram", "Circuit", "Rooftop"], ["Run", "Rush", "Leap", "Dash", "Gauntlet", "Drop", "Ridge", "Alley",
                                                  "Sprint", "Crossing", "Climb"]),
    (["Crater", "Asteroid", "Orbit", "Nebula", "Rocket", "Lunar", "Comet", "Pulsar", "Satellite", "Quasar",
      "Starlight", "Gravity", "Eclipse", "Cosmic"], ["Run", "Rush", "Leap", "Dash", "Gauntlet", "Drop", "Ridge",
                                                    "Alley", "Sprint", "Crossing", "Hop"]),
]


def level_name(w, i):
    if w == 0:
        return W1_PLAN[i][0]
    n = LEVEL_COUNTS[w]
    if i == n - 1:
        return NAMES[w][11]
    if i < 11:
        return NAMES[w][i]
    a, b = NAME_WORDS[w]
    rng = random.Random("tt-names-%d" % w)
    pairs = [x + " " + y for x in a for y in b]
    rng.shuffle(pairs)
    used = set(NAMES[w])
    out = [q for q in pairs if q not in used]
    return out[i - 11]


def progress(w, i):
    """0..1 over the whole game: world 2 starts where world 1 ends, and so on."""
    return (sum(LEVEL_COUNTS[:w]) + i) / float(TOTAL - 1)


def difficulty(w, i):
    if w == 0 and i == 0:
        return 0.08
    return min(1.0, 0.2 + 1.05 * progress(w, i) ** 0.6)


def is_boss(w, i):
    return (i + 1) % 10 == 0 or i == LEVEL_COUNTS[w] - 1


def skill_plan(w, i, rng):
    """how many timing gates / blade jumps, growing level by level and world by world."""
    if w == 0 and i == 0:
        return []
    t = i / float(LEVEL_COUNTS[w] - 1)
    k = int(round(1 + 2.0 * w + 4.0 * t + (2 if is_boss(w, i) else 0)))
    if w == 0 and i >= 3:
        k = max(k, 2)
    kinds = ["crusher"]
    if not (w == 0 and i < 3) and GRAVITY[w] >= 1.0:
        kinds.append("saw_jump")
    if not (w == 0 and i < 11):
        kinds.append("crusher2")
    out = []
    for j in range(k):
        out.append(kinds[j % len(kinds)] if j < len(kinds) else rng.choice(kinds))
    return out


# (world, level, chunk): extra run-up, where a stop-and-go obstacle left too little speed for the next jump
LEAD = {(5, 21, 24): 500}


def compose(w, i):
    N = LEVEL_COUNTS[w]
    d = difficulty(w, i)
    g = progress(w, i)
    t = i / float(N - 1)
    rng = random.Random("tt-r5-%d-%d" % (w, i))
    c = Ctx(d, rng, GRAVITY[w])
    boss = is_boss(w, i)
    n = int(round(11 + 14 * t + 4 * w + (4 if boss else 0)))
    skills = skill_plan(w, i, rng)
    sig = []
    setp = None
    if w == 0:
        name, sig, setp = W1_PLAN[i]
        if sig is None:
            sig = []
    if w == 0 and i == 0:
        seq = ["hill", "jump", "bumps", "crates", "jump", "hill", "tnt_jump", "crates", "jump", "bumps"]
    else:
        if w == 0:
            intro = {"jump", "hill", "bumps"}
            recent = set()
            for j in range(i + 1):
                f = W1_PLAN[j][1] or []
                intro |= set(f)
                if j >= i - 5:
                    recent |= set(f)
            if W1_PLAN[i][1] is None:
                intro = set(CHUNKS) - set(SKILL) - {"snowballs", "icicles", "ice", "ghosts", "pumpkins", "belt", "water_jump"}
            pool = {k: 1.0 for k in intro}
        else:
            recent = set()
            pool = {k: float(v) for k, v in WORLDS[w][1].items() if d >= MIN_D.get(k, 0.0)
                    and not (GRAVITY[w] < 1.0 and k in LOW_G_BANNED)}
        bag = list(skills)
        for k in sig:
            bag += [k] * min(3 if len(sig) == 1 else 2, SIG_MAX.get(k, 3))
        used = {}
        for k in bag:
            used[k] = used.get(k, 0) + 1
        while len(bag) < n:
            names = [k for k in sorted(pool) if used.get(k, 0) < CAP.get(k, 3) + (1 if boss else 0)]
            if not names:
                names = [k for k in sorted(pool) if used.get(k, 0) < CAP.get(k, 3) + 3]
            # hazards take over as the game goes on; fillers fade out
            wts = [pool[k] * ((0.6 + 2.5 * g + 1.0 * d) if k in HAZARDS else max(0.2, 1.4 - 1.6 * g))
                   * (1.5 if k in recent else 1.0) for k in names]
            k = rng.choices(names, weights=wts)[0]
            used[k] = used.get(k, 0) + 1
            bag.append(k)
        for _ in range(600):
            rng.shuffle(bag)
            if sig:
                first = next(j for j, k in enumerate(bag) if k in sig)
                if first > 2:
                    tt = rng.randint(0, 2)
                    bag[first], bag[tt] = bag[tt], bag[first]
            if _valid(bag):
                break
        seq = bag
    n = len(seq)
    ncp = max(2, n // (5 if w == 0 else 6))
    cut = [round(n * (j + 1) / (ncp + 1)) for j in range(ncp)]
    pieces = [P("flat", 700)]
    if w == 0 and i == 0:
        pieces = [P("hint", 260, 0, "gas"), P("flat", 700), P("coins", 100, 50, 5, 70, 0)]
    if w > 0:
        setp = {3: "cannon", 8: "cannon2", 6: "switchgate", 1: "switchgate2", 4: "nitro", 9: "nitro"}.get((i + 1) % 10)
    extra = SETS.get(setp) if setp else None
    warned = set()
    prev_sig = set(W1_PLAN[i - 1][1] or []) if (w == 0 and i > 0) else set()
    for j, k in enumerate(seq):
        if j in cut:
            if extra and j == cut[len(cut) // 2]:
                pieces += [list(e) for e in extra]
            pieces += [P("cp"), P("flat", 650)]
        if (w, i, j) in LEAD:
            pieces.append(P("flat", LEAD[(w, i, j)]))
        if w == 0 and i == 0 and j == 1:
            pieces.append(P("hint", 0, 0, "back"))
        pieces += room(seq[j - 1] if j else None, k, c)
        if j == 0 and k in ("big_jump", "boost_jump", "double_jump"):
            pieces.append(P("flat", 500))
        # a warning sign the first time a level shows something new (or the first gate / blade jump ever)
        new_here = (w == 0 and k in sig and k not in prev_sig and W1_PLAN[i - 1][1] is not None)
        first_skill = k in SKILL and ((w == 0 and i == 1 and k == "crusher") or (w == 0 and i == 3 and k == "saw_jump")
                                      or (w == 0 and i == 11 and k == "crusher2"))
        if (new_here or first_skill) and k not in warned:
            pieces.append(P("sign", 60, 0, "!"))
            if first_skill and k in ("crusher", "saw_jump"):
                pieces.append(P("hint", 700, 0, "brake"))
            warned.add(k)
        pieces += CHUNKS[k](c)
    if w == 0 and i == 0:
        pieces.append(P("hint", 80, 0, "flip"))
    pieces += [P("flat", 400)] + big_jump(c, slow=True) + [P("finish", 200), P("end")]
    return seq, pieces


def length(pieces):
    x = 0.0
    for p in pieces:
        k = p[0]
        if k in ("flat", "slope", "line", "ramp", "hill", "valley", "gap", "plat", "water", "bridge"):
            x += float(p[1])
        elif k == "bumps":
            x += p[1] * p[2]
        elif k == "stairs":
            x += p[1] * p[2]
        elif k == "loop":
            x += p[1] * 1.5 * 3.0
        elif k == "wheelgap":
            x += p[1] * 2 + 20
        elif k == "cannon":
            x += 240 + p[1] + 800
        elif k == "switchgate":
            x += p[1] + 360
    return x


HEAD = '''extends RefCounted
## World %d: %s — generated by tools/gen_levels.py (round 4).
## Edit the generator, not this file.

static func levels() -> Array:
\treturn %s
'''


def gd(v, ind=1):
    t = "\t"
    if isinstance(v, dict):
        return "{" + ", ".join('"%s": %s' % (k, gd(x, ind)) for k, x in v.items()) + "}"
    if isinstance(v, list):
        if v and isinstance(v[0], (dict, list)):
            return "[\n" + "".join(t * (ind + 1) + gd(x, ind + 1) + ",\n" for x in v) + t * ind + "]"
        return "[" + ", ".join(gd(x, ind) for x in v) + "]"
    if isinstance(v, str):
        return '"%s"' % v
    if isinstance(v, float):
        return ("%.2f" % v).rstrip("0").rstrip(".") if v != int(v) else "%.1f" % v
    return str(v)


# ---------------------------------------------------------------- obstacle test bench
# python tools/gen_levels.py --test  -> scripts/levels/wtest.gd, one level per candidate, each
# repeated 3x behind checkpoints. Run with: --qa=1-N --test-levels (gas-only / lean-only / pro).
def T(*pieces):
    return [list(p) for p in pieces]

TESTS = [
    ('gate_1.8_2.4', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 2.4, 0.0, 1.8, 1], ['flat', 800]]),
    ('gate_1.8_3.0', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 3.0, 0.0, 1.8, 1], ['flat', 800]]),
    ('gate_2.2_2.4', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 2.4, 0.0, 2.2, 1], ['flat', 800]]),
    ('gate_2.2_3.0', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 3.0, 0.0, 2.2, 1], ['flat', 800]]),
    ('gate_2.6_2.4', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 2.4, 0.0, 2.6, 1], ['flat', 800]]),
    ('gate_2.6_3.0', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 3.0, 0.0, 2.6, 1], ['flat', 800]]),
    ('gate_dbl', [['flat', 300], ['saw', 420, 54, 46, 0, -230, 2.6, 0.0, 2.2, 1], ['flat', 650], ['saw', 0, 54, 46, 0, -230, 2.2, 0.4, 2.2, 1], ['flat', 800]]),
    ('gate_after_jump', [['flat', 300], ['ramp', 240, 90], ['gap', 260, 0], ['flat', 300], ['saw', 420, 54, 46, 0, -230, 2.6, 0.0, 2.2, 1], ['flat', 800]]),
]


def write_tests():
    lv = []
    for name, chunk in TESTS:
        pieces = [P("flat", 700)]
        for k in range(1 if name.startswith("cal") else 3):
            pieces += [P("cp"), P("flat", 500)] + [list(x) for x in chunk]
        pieces += [P("flat", 400), P("finish", 200), P("end")]
        lv.append({"name": name, "stars": [99.0, 120.0], "pieces": pieces})
    with open(os.path.join(ROOT, "scripts", "levels", "wtest.gd"), "w", encoding="utf-8") as f:
        f.write(HEAD % (0, "obstacle test bench", gd(lv, 1)))
    for i, (name, _) in enumerate(TESTS):
        print("1-%d %s" % (i + 1, name))


def main():
    if "--test" in sys.argv:
        return write_tests()
    sp = os.path.join(ROOT, "tools", "stars.json")
    stars = json.load(open(sp)) if os.path.exists(sp) else {}
    listing = "--list" in sys.argv
    for w, (wname, _) in enumerate(WORLDS):
        lv = []
        for i in range(LEVEL_COUNTS[w]):
            seq, pieces = compose(w, i)
            key = "%d-%d" % (w + 1, i + 1)
            L = length(pieces)
            est = round(L / 640.0 * 2) / 2.0
            st = stars.get(key, [est, round(est * 1.35, 1)])
            lv.append({"name": level_name(w, i), "stars": [float(st[0]), float(st[1])], "pieces": pieces})
            if listing:
                print("%-5s d=%.2f len=%6.0f est=%5.1fs  %s" % (key, difficulty(w, i), L, est, " ".join(seq)))
        with open(os.path.join(ROOT, "scripts", "levels", "w%d.gd" % (w + 1)), "w", encoding="utf-8") as f:
            f.write(HEAD % (w + 1, wname, gd(lv, 1)))
    print("ok")


if __name__ == "__main__":
    main()
