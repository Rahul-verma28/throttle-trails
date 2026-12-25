"""Bike models for the part renderer. One builder per style, modelled on the
same anchor points as the classic BikeArt (see scripts/game/art_rig.gd).

Parts (each rendered to its own image):
  frame       everything fixed to the chassis
  swingarm    pivots at swing_pivot, follows the rear hub
  shock       stretches between shock_bottom and shock_top (only some styles)
  fork_upper  fixed tube from fork_top along the fork axis
  fork_lower  sliding leg anchored at the front hub
"""
import math
from tt_common import (toon, extrude, rrect, capsule, sphere, disc, torus, decal,
                       line_decal, lerp, add, shade)

METAL = "b9c0cc"
CHROME = "e9edf3"
DARK = "2b2d36"
SEAT = "1f2229"
ENGINE = "3a3f4b"
FIN = "5d6576"

REAR = (-46.0, 18.0)
FRONT = (46.0, 18.0)


def _dir(a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    ln = math.hypot(dx, dy)
    return (dx / ln, dy / ln), ln


# ------------------------------------------------------------ moving parts (shared)
def swingarm(rig, col, beefy=True):
    p = rig["swing_pivot"]
    capsule(REAR, p, 4.2 if beefy else 3.4, 3.6 if beefy else 3.0, -8, toon(col), "swingarm")
    # chain guard / brace
    if beefy:
        line_decal(lerp(REAR, p, 0.15), lerp(REAR, p, 0.85), 1.6, -12.6, toon(shade(col, 0.35), "flat"), "swingarm")
    disc(REAR, 3.4, -12.5, 2, toon(METAL, "metal"), "swingarm")
    disc(p, 2.8, -12.0, 2, toon(METAL, "metal"), "swingarm")


def shock(rig, spring_col):
    a = tuple(rig["shock_bottom"])
    b = tuple(rig["shock_top"])
    capsule(a, b, 2.0, 2.0, -6, toon("c9ced9", "metal"), "shock")
    (dx, dy), ln = _dir(a, b)
    import tt_common
    axis = tt_common.G(b[0], b[1]) - tt_common.G(a[0], a[1])
    for i in range(7):
        f = 0.18 + 0.64 * i / 6.0
        c = lerp(a, b, f)
        torus(c, 4.2, 1.15, -6, toon(spring_col), "shock", axis=tuple(axis), major=24, minor=8)
    disc(a, 2.6, -9, 2, toon(DARK), "shock")
    disc(b, 2.6, -9, 2, toon(DARK), "shock")


def fork(rig, col):
    top = tuple(rig["fork_top"])
    (dx, dy), ln = _dir(top, FRONT)
    upper_end = (top[0] + dx * min(26.0, ln - 6.0), top[1] + dy * min(26.0, ln - 6.0))
    capsule(top, upper_end, 4.2, 4.0, -9, toon(col, "metal"), "fork_upper")
    # triple clamp
    rrect(top[0] - 5, top[1] - 3, 9, 6, -9, 10, toon(DARK), "fork_upper", bevel=1.5)
    low_top = (FRONT[0] - dx * 24.0, FRONT[1] - dy * 24.0)
    capsule(FRONT, low_top, 2.7, 2.7, -9, toon(CHROME, "metal"), "fork_lower")
    disc(FRONT, 4.0, -12, 2.5, toon("9aa3b2", "metal"), "fork_lower")
    disc(FRONT, 1.6, -13.5, 1, toon(DARK), "fork_lower", outline=False)


def handlebar(top, grip, col=DARK):
    capsule(top, grip, 2.2, 2.0, -6, toon(col, "metal"), "frame")
    sphere(grip, 3.6, -8, toon(col, "rubber"), "frame")


def engine(x, y, w, h):
    rrect(x, y, w, h, 0, 14, toon(ENGINE), "frame", bevel=3)
    for i in range(4):
        yy = y + 4 + i * (h - 6) / 4.0
        rrect(x + 3, yy - 0.8, w - 7, 1.6, -7.6, 1, toon(FIN, "metal"), "frame", bevel=0.3, outline=False)
    c = (x + w * 0.38, y + h * 0.72)
    disc(c, h * 0.3, -7.5, 3, toon(METAL, "metal"), "frame")
    disc(c, h * 0.12, -9.2, 1, toon(ENGINE), "frame", outline=False)


def exhaust(header_a, header_b, muffler, tip):
    capsule(header_a, header_b, 2.5, 2.5, -9, toon("c9ced9", "metal"), "frame")
    mx, my, mw, mh = muffler
    rrect(mx, my, mw, mh, -9, 10, toon("8b93a3", "metal"), "frame", bevel=4)
    tx, ty, tw, th = tip
    rrect(tx, ty, tw, th, -9, 8, toon("4a5a7a", "metal"), "frame", bevel=2.5)


# ------------------------------------------------------------------- bike styles
def build_dirt(b, rig):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, c3)
    shock(rig, "ffcc00")
    fork(rig, "f2b318")
    handlebar(tuple(rig["fork_top"]), (20, -32))
    # frame tubes (cradle) behind the bodywork
    tube = toon(c3, "metal")
    capsule((30, -22), (12, 14), 2.2, 2.2, 4, tube, "frame")
    capsule((12, 14), (-10, 14), 2.2, 2.2, 4, tube, "frame")
    capsule((-10, 14), (-14, -12), 2.2, 2.2, 4, tube, "frame")
    capsule((-14, -12), (-46, -8), 1.8, 1.8, 4, tube, "frame")
    exhaust((4, 12), (-26, -2), (-48, -10, 26, 12), (-54, -8, 8, 8))
    engine(-12, -2, 26, 20)
    # tank + radiator shrouds
    extrude([(-30, -12), (-4, -16), (22, -22), (32, -14), (18, -2), (-10, 0)], 0, 20, toon(c1), "frame", bevel=3.5)
    line_decal((-2, -12), (22, -17), 4, -10.6, toon(c2, "flat"), "frame")
    extrude([(4, -6), (16, -8), (14, -3), (6, -2)], -10.5, 1.5, toon(DARK), "frame", bevel=0.3, outline=False)
    # side number board under the seat
    extrude([(-38, -11), (-16, -13), (-14, -3), (-32, -3)], -6, 3, toon(c2), "frame", bevel=1)
    # rear fender, seat, front fender, number plate
    extrude([(-30, -12), (-74, -6), (-72, -1), (-28, -4)], 0, 12, toon(c1), "frame", bevel=2)
    extrude([(-44, -16), (-6, -19), (-4, -13), (-40, -10)], 0, 15, toon(SEAT, "rubber"), "frame", bevel=3)
    extrude([(34, -6), (62, -2), (60, 3), (36, 0)], 0, 11, toon(c1), "frame", bevel=2)
    extrude([(24, -30), (36, -26), (34, -12), (24, -14)], -2, 14, toon(c2), "frame", bevel=2)
    disc((30, -21), 3.5, -9.6, 1, toon(c3), "frame", outline=False)


def build_scooter(b, rig, pizza=False):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, c3, beefy=False)
    fork(rig, METAL)
    handlebar(tuple(rig["fork_top"]), (22, -34), c3)
    body = [(-62, -2), (-56, -18), (-30, -22), (-14, -10), (10, -8), (22, -34), (32, -30), (26, 8), (-10, 10), (-50, 8)]
    extrude(body, 0, 22, toon(c1), "frame", bevel=4)
    line_decal((-54, -10), (-24, -14), 4, -11.6, toon(c2, "flat"), "frame")
    # floorboard
    extrude([(-14, 4), (20, 2), (20, 8), (-14, 9)], -3, 18, toon(DARK, "rubber"), "frame", bevel=1)
    extrude([(-50, -20), (-14, -22), (-14, -16), (-48, -14)], 0, 16, toon(SEAT, "rubber"), "frame", bevel=3)
    extrude([(34, -8), (58, -4), (56, 1), (34, -2)], 0, 11, toon(c1), "frame", bevel=2)
    disc((30, -26), 4.2, -6, 3, toon("fff6c4", "glow"), "frame")
    disc((-60, -8), 2.6, -6, 2, toon("ff3b30", "glow"), "frame")
    if pizza:
        rrect(-74, -50, 36, 30, 0, 26, toon(c2), "frame", bevel=3.5)
        disc((-56, -35), 9, -13.4, 0.6, toon("e8352e", "flat"), "frame", outline=False)
        disc((-56, -35), 6.5, -13.8, 0.6, toon("ffcf6e", "flat"), "frame", outline=False)
        for p in [(-59, -37), (-53, -33), (-55, -39)]:
            disc(p, 1.8, -14.2, 0.4, toon("c0281f", "flat"), "frame", outline=False)
        capsule((-56, -20), (-56, -14), 1.5, 1.5, 0, toon(DARK, "metal"), "frame")


def build_chopper(b, rig):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, METAL, beefy=False)
    fork(rig, METAL)
    handlebar(tuple(rig["fork_top"]), (6, -44), METAL)
    capsule((2, 14), (-56, 6), 3, 3, -9, toon(METAL, "metal"), "frame")  # long pipe
    disc((-56, 6), 3.2, -9, 4, toon("4a4f5c", "metal"), "frame")
    # V-twin
    rrect(-14, -2, 30, 20, 0, 16, toon("4a4f5c"), "frame", bevel=4)
    for ang in (-0.5, 0.5):
        cx = 1 + ang * 14
        capsule((cx, 8), (cx + ang * 8, -4), 5, 4.2, -2, toon("5d6576", "metal"), "frame")
    disc((1, 8), 7, -8.5, 3, toon(METAL, "metal"), "frame")
    extrude([(-14, -10), (4, -22), (22, -20), (20, -8), (-4, -2)], 0, 20, toon(c1), "frame", bevel=4)
    line_decal((2, -18), (18, -16), 3, -10.6, toon(c3, "flat"), "frame")
    extrude([(-44, -4), (-14, -12), (-10, -6), (-40, 2)], 0, 16, toon("2a1d16", "rubber"), "frame", bevel=3)
    extrude([(-38, -8), (-70, -2), (-68, 4), (-36, 0)], 0, 12, toon(c1), "frame", bevel=2)
    capsule((-44, -6), (-48, -28), 1.6, 1.6, 2, toon(METAL, "metal"), "frame")  # sissy bar
    disc((24, -30), 4, -6, 3, toon("fff6c4", "glow"), "frame")


def build_racer(b, rig):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, c3)
    shock(rig, "ffcc00")
    fork(rig, "e0b000")
    handlebar(tuple(rig["fork_top"]), (24, -26))
    rrect(-10, -4, 26, 18, 0, 14, toon(ENGINE), "frame", bevel=3)
    capsule((6, 14), (-46, -8), 2.6, 2.6, -9, toon(METAL, "metal"), "frame")
    rrect(-58, -14, 14, 9, -9, 9, toon("8b93a3", "metal"), "frame", bevel=3)
    fairing = [(-60, -16), (-26, -14), (0, -24), (26, -30), (46, -16), (40, 4), (16, 10), (-6, 6), (-36, -6)]
    extrude(fairing, 0, 22, toon(c1), "frame", bevel=4)
    extrude([(22, -30), (36, -34), (42, -22), (30, -22)], -1, 16, toon("99d9ff", "glass"), "frame", bevel=1.5)
    line_decal((-50, -12), (34, -20), 4, -11.6, toon(c3, "flat"), "frame")
    line_decal((-6, 0), (30, -4), 3, -11.6, toon(c2, "flat"), "frame")
    # race number "7"
    decal([(4, -16), (14, -17), (14, -14.5), (9, -6), (6, -6), (10.5, -14), (4, -13.6)], -11.8, toon(c2, "flat"), "frame")
    extrude([(-48, -20), (-20, -20), (-22, -14), (-46, -14)], 0, 14, toon(SEAT, "rubber"), "frame", bevel=3)
    disc((42, -14), 3, -9, 2, toon("fff6c4", "glow"), "frame")


def build_electric(b, rig):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, c2)
    shock(rig, c3)
    fork(rig, c2)
    handlebar(tuple(rig["fork_top"]), (18, -32), c2)
    rrect(-18, -6, 34, 20, 0, 16, toon(c2), "frame", bevel=4)
    # glowing cells are drawn live by the game (they pulse), slots are modelled here
    for i in range(4):
        rrect(-13 + i * 7, 0, 5, 8, -8.2, 1, toon(shade(c3, -0.55), "flat"), "frame", bevel=0, outline=False)
    extrude([(-50, -16), (-4, -18), (24, -26), (32, -18), (14, -6), (-24, -8)], 0, 20, toon(c1), "frame", bevel=3.5)
    line_decal((-40, -13), (24, -21), 3, -10.6, toon(c3, "flat"), "frame")
    extrude([(-48, -19), (-10, -21), (-8, -16), (-44, -14)], 0, 15, toon(SEAT, "rubber"), "frame", bevel=3)
    extrude([(-36, -12), (-70, -8), (-68, -3), (-34, -6)], 0, 12, toon(c1), "frame", bevel=2)
    disc((30, -22), 3, -9, 2, toon(c3, "glow"), "frame")


def build_lunar(b, rig):
    c1, c2, c3 = b["c1"], b["c2"], b["c3"]
    swingarm(rig, c3)
    shock(rig, "ff7a1a")
    fork(rig, c3)
    handlebar(tuple(rig["fork_top"]), (18, -32), c3)
    # thruster nozzle (flame is drawn live by the game)
    rrect(-64, -18, 18, 18, 0, 16, toon(METAL, "metal"), "frame", bevel=5)
    disc((-64, -9), 5, -1, 6, toon("4a4f5c", "metal"), "frame")
    extrude([(-48, -14), (-4, -20), (24, -24), (34, -14), (16, 2), (-20, 0)], 0, 20, toon(c1), "frame", bevel=4)
    line_decal((-40, -10), (26, -18), 4, -10.6, toon(c2, "flat"), "frame")
    for p in [(-14, -6), (0, -8), (14, -10)]:
        disc(p, 1.6, -10.4, 0.5, toon(shade(c1, -0.35), "flat"), "frame", outline=False)
    extrude([(-44, -18), (-8, -22), (-6, -16), (-40, -13)], 0, 15, toon(SEAT, "rubber"), "frame", bevel=3)
    capsule((-30, -14), (-36, -44), 1.1, 1.1, 2, toon(METAL, "metal"), "frame")  # antenna (light drawn live)


def build(b, rig_all):
    rig = rig_all["styles"][b["style"]]
    st = b["style"]
    if st in ("dirt", "snow"):
        build_dirt(b, rig)
    elif st in ("scooter", "pizza"):
        build_scooter(b, rig, st == "pizza")
    elif st == "chopper":
        build_chopper(b, rig)
    elif st == "racer":
        build_racer(b, rig)
    elif st == "electric":
        build_electric(b, rig)
    elif st == "lunar":
        build_lunar(b, rig)
    parts = ["frame", "swingarm", "fork_upper", "fork_lower"]
    if "shock_top" in rig:
        parts.append("shock")
    return parts


# ------------------------------------------------------------------------ wheels
def build_wheel(rim_col, hub_col, studs=False):
    R = 21.0
    tyre = toon("1d1e25", "rubber")
    torus((0, 0), R - 3.6, 3.6, 0, tyre, "wheel", major=56, minor=14)
    knob = toon("dfe8f5" if studs else "1d1e25", "metal" if studs else "rubber")
    for i in range(18):
        a = 2 * math.pi * i / 18.0
        c = (math.cos(a) * (R + 0.6), math.sin(a) * (R + 0.6))
        w = 3.2 if i % 2 == 0 else 2.4
        t = (-math.sin(a), math.cos(a))
        d = (math.cos(a), math.sin(a))
        pts = [(c[0] - t[0] * w - d[0] * 2, c[1] - t[1] * w - d[1] * 2), (c[0] + t[0] * w - d[0] * 2, c[1] + t[1] * w - d[1] * 2),
               (c[0] + t[0] * (w - 0.6) + d[0] * 2.6, c[1] + t[1] * (w - 0.6) + d[1] * 2.6),
               (c[0] - t[0] * (w - 0.6) + d[0] * 2.6, c[1] - t[1] * (w - 0.6) + d[1] * 2.6)]
        extrude(pts, 0, 7.5, knob, "wheel", bevel=0.6)
    torus((0, 0), 13.6, 1.5, 0, toon(rim_col, "metal"), "wheel", major=48, minor=10)
    spoke = toon("d5dae3", "metal")
    for i in range(12):
        a = 2 * math.pi * i / 12.0
        a2 = a + (0.35 if i % 2 == 0 else -0.35)
        capsule((math.cos(a2) * 4.5, math.sin(a2) * 4.5), (math.cos(a) * 13, math.sin(a) * 13), 0.5, 0.5,
                -1.5 if i % 2 == 0 else 1.5, spoke, "wheel", outline=False, segs=8)
    disc((0, 0), 7.5, -3, 0.8, toon("8b93a3", "metal"), "wheel")
    for i in range(6):
        a = 2 * math.pi * i / 6.0
        disc((math.cos(a) * 5.4, math.sin(a) * 5.4), 1.1, -3.6, 0.3, toon("1a1a22", "flat"), "wheel", outline=False, segs=10)
    disc((0, 0), 4.0, -4.5, 2, toon(hub_col), "wheel")
    disc((0, 0), 1.6, -5.8, 0.5, toon("1a1a22", "flat"), "wheel", outline=False, segs=12)
    return ["wheel"]
