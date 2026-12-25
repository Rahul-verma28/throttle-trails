"""Obstacle and set-piece models. Each part is centred on its node origin in the
game (same coordinates as the classic draw code in scripts/game/props.gd), so
the collision shapes there stay exactly where they are.

Groups:
  core  small props at 4 px/unit (one atlas)
  big   finish gate, stone wheel, boulder at 2 px/unit
Animated bits (flags, flames, boost arrows, spring coil, text) stay live in the game.
"""
import math
import random
from tt_common import (toon, extrude, rrect, capsule, sphere, disc, torus, decal, line_decal,
                       text_mesh, shade)

OUT = "17171f"


def _reg(r, extra=4):
    return (-r - extra, -r - extra, r + extra, r + extra)


def tnt():
    P = "tnt"
    rrect(-22, -22, 44, 44, 0, 40, toon("e8352e"), P, bevel=3)
    rrect(-22.8, -8, 45.6, 16, 0, 41.5, toon("f5f0e1"), P, bevel=1.2)
    text_mesh("TNT", (0, 0.4), 15, -21.4, toon("1d1d24", "flat"), P)
    for x in (-15, 15):
        line_decal((x, -20), (x, -9), 2.2, -20.6, toon("b72a24", "flat"), P)
        line_decal((x, 9), (x, 20), 2.2, -20.6, toon("b72a24", "flat"), P)
    return [(P, _reg(26), 4)]


def crate():
    P = "crate"
    wood, dark = "c98b4a", shade("c98b4a", -0.18)
    rrect(-20, -20, 40, 40, 0, 36, toon(wood), P, bevel=1.5)
    for x, y, w, h in ((-20, -20, 40, 6), (-20, 14, 40, 6), (-20, -20, 6, 40), (14, -20, 6, 40)):
        rrect(x, y, w, h, -17, 4, toon(dark), P, bevel=0.8, outline=False)
    extrude([(-14, -10), (-10, -14), (14, 10), (10, 14)], -17, 4, toon(shade(wood, -0.28)), P, bevel=0.8, outline=False)
    for y in (-5, 5):
        line_decal((-14, y), (14, y), 0.8, -16.2, toon(shade(wood, -0.35), "flat"), P)
    for x, y in ((-17, -17), (17, -17), (-17, 17), (17, 17)):
        disc((x, y), 1.1, -19.4, 0.4, toon("6b7280", "metal"), P, outline=False, segs=8)
    return [(P, _reg(24), 4)]


def barrel():
    P = "barrel"
    disc((0, 0), 24, 0, 30, toon("2f8fff"), P, bevel=3)
    torus((0, 0), 21.5, 2.0, -15, toon("1d5fb0"), P, major=48, minor=10)
    torus((0, 0), 15, 1.6, -15, toon("1d5fb0"), P, major=40, minor=8)
    disc((0, 0), 6, -15.5, 2, toon("1d5fb0"), P)
    disc((0, 0), 2.4, -17, 0.4, toon(OUT, "flat"), P, outline=False, segs=12)
    decal([(-4, -12), (4, -12), (0, -5)], -16.6, toon("ffd23f", "flat"), P)
    return [(P, _reg(28), 4)]


def pumpkin():
    P = "pumpkin"
    for dx, col in ((-7, "f07f12"), (7, "f07f12"), (0, "ff9e3d")):
        sphere((dx, 0), 15 if dx else 16, 1 if dx else -1, toon(col), P, scale=(1, 0.85, 0.95))
    capsule((0, -15), (1.5, -25), 2.6, 2.0, 0, toon("3f7f3a"), P)
    face = toon("2a1600", "flat")
    decal([(-10, -6), (-4, -6), (-7, -1)], -16, face, P)
    decal([(4, -6), (10, -6), (7, -1)], -16, face, P)
    pts = []
    for i in range(9):
        a = 0.2 + (math.pi - 0.4) * i / 8
        pts.append((math.cos(a) * 9, 3 + math.sin(a) * 9))
    for i in range(8, -1, -1):
        a = 0.2 + (math.pi - 0.4) * i / 8
        pts.append((math.cos(a) * 6, 3 + math.sin(a) * 5.5))
    decal(pts, -16, face, P)
    return [(P, _reg(28), 4)]


def saw():
    P = "saw"
    R = 40.0
    pts = []
    for i in range(28):
        a = 2 * math.pi * i / 28 + (0.12 if i % 2 == 0 else 0.0)
        rr = R if i % 2 == 0 else R * 0.8
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    extrude(pts, 0, 3, toon("aeb5c1", "metal"), P, bevel=0.4)
    disc((0, 0), R * 0.78, -1.2, 2.2, toon("d5dae3", "metal"), P, outline=False, segs=48)
    torus((0, 0), R * 0.6, 0.8, -2.4, toon("8d95a3", "metal"), P, major=48, minor=6, outline=False)
    for i in range(14):
        if i % 3 == 0:
            a = 2 * math.pi * (i * 2) / 28 + 0.12
            disc((math.cos(a) * R * 0.88, math.sin(a) * R * 0.88), R * 0.07, -1.8, 0.3, toon("8c3a1f", "flat"), P, outline=False, segs=10)
    disc((0, 0), R * 0.27, -3, 5, toon("e8352e"), P)
    disc((0, 0), R * 0.1, -5.8, 1, toon(OUT, "flat"), P, outline=False, segs=14)
    for i in range(3):
        a = 2 * math.pi * i / 3
        line_decal((math.cos(a) * R * 0.13, math.sin(a) * R * 0.13), (math.cos(a) * R * 0.24, math.sin(a) * R * 0.24), 2.5, -5.7, toon("ffcc00", "flat"), P)
    return [(P, _reg(R + 2), 4)]


def wreck():
    B = "wreck_ball"
    sphere((0, 0), 39, 0, toon("3a3f4b", "metal"), B)
    for a in (0.0, math.pi / 2, math.pi, math.pi * 1.5):
        d = (math.cos(a), math.sin(a))
        capsule((d[0] * 34, d[1] * 34), (d[0] * 52, d[1] * 52), 8, 0.6, 0, toon("c9ced9", "metal"), B, segs=16)
    for a in (math.pi / 4, 3 * math.pi / 4, 5 * math.pi / 4, 7 * math.pi / 4):
        d = (math.cos(a), math.sin(a))
        capsule((d[0] * 34, d[1] * 34), (d[0] * 45, d[1] * 45), 5, 0.6, 3, toon("aab3bf", "metal"), B, segs=12)
    T = "wreck_beam"
    rrect(-60, -14, 120, 14, 0, 16, toon("6b7280", "metal"), T, bevel=1.5)
    rrect(-60, -11, 120, 8, -8.6, 1, toon("525866", "metal"), T, bevel=0.3, outline=False)
    for x in range(-52, 60, 13):
        disc((x, -7), 1.4, -9.6, 0.5, toon("c9ced9", "metal"), T, outline=False, segs=8)
    rrect(-7, -4, 14, 10, -2, 12, toon("3a3f4b", "metal"), T, bevel=2)
    return [(B, _reg(56), 4), (T, (-64, -18, 64, 10), 4)]


def snowball():
    P = "snowball"
    R = 46.0
    sphere((0, 0), R, 0, toon("f4fbff"), P)
    rnd = random.Random(3)
    for i in range(9):
        a = rnd.uniform(0, 2 * math.pi)
        rr = rnd.uniform(0.35, 0.85) * R
        sphere((math.cos(a) * rr, math.sin(a) * rr), rnd.uniform(5, 9), -math.sqrt(max(R * R - rr * rr, 1)) * 0.8,
               toon("e3f1ff"), P, scale=(1, 0.5, 1), outline=False)
    for a0 in (0.5, 2.6, 4.3):
        line_decal((math.cos(a0) * R * 0.62, math.sin(a0) * R * 0.62), (math.cos(a0 + 0.7) * R * 0.66, math.sin(a0 + 0.7) * R * 0.66), 2.2, -R - 1, toon("cfe6ff", "flat"), P)
    return [(P, _reg(R + 2), 3)]


def coin():
    P = "coin"
    disc((0, 0), 15, 0, 4, toon("ffc107", "metal"), P, bevel=1.4, segs=48)
    torus((0, 0), 12.6, 1.0, -2.4, toon("ffe07a", "metal"), P, major=40, minor=6, outline=False)
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = 7.5 if i % 2 == 0 else 3.3
        pts.append((math.cos(a) * rr, math.sin(a) * rr + 0.5))
    extrude(pts, -2.6, 1.4, toon("e0a000", "metal"), P, bevel=0.4, outline=False)
    return [(P, _reg(18), 4)]


def spike():
    P = "spike"
    extrude([(0, 0), (10, -26), (20, 0)], 0, 12, toon("c9ced9", "metal"), P, bevel=1.0)
    line_decal((10, -24), (10, -2), 1.2, -6.6, toon("ffffff", "flat"), P)
    return [(P, (-3, -30, 23, 3), 4)]


def icicle():
    P = "icicle"
    extrude([(-12, 0), (12, 0), (0, 64)], 0, 16, toon("bfe8ff", "glass"), P, bevel=2.5)
    line_decal((-4, 4), (-1, 44), 2, -8.4, toon("ffffff", "flat"), P)
    return [(P, (-16, -4, 16, 68), 4)]


def boost():
    P = "boost"
    rrect(-62, -9, 124, 11, 0, 34, toon("2b3546", "metal"), P, bevel=2)
    rrect(-58, -8.5, 116, 4, -1, 30, toon("1b2a44", "glass"), P, bevel=1, outline=False)
    for x in (-62, 56):
        rrect(x, -10, 6, 12, 0, 36, toon("ffcc00"), P, bevel=1.2)
    return [(P, (-66, -14, 66, 6), 4)]


def spring():
    B = "spring_base"
    rrect(-38, -8, 76, 8, 0, 30, toon("3a3f4b", "metal"), B, bevel=1.6)
    T = "spring_top"
    rrect(-40, -6, 80, 12, 0, 30, toon("ffd23f"), T, bevel=2)
    for i in range(8):
        x = -40 + i * 10
        decal([(x, -6), (x + 5, -6), (x + 1, 6), (x - 4, 6)], -15.4, toon("1d1d24", "flat"), T)
    return [(B, (-42, -12, 42, 4), 4), (T, (-44, -10, 44, 10), 4)]


def checkpoint():
    P = "checkpoint"
    capsule((0, -2), (0, -140), 2.6, 2.4, 0, toon("e6e6ee", "metal"), P)
    sphere((0, -143), 6, -1, toon("ffd23f", "metal"), P)
    rrect(-14, -6, 28, 8, 0, 20, toon("3a3f4b", "metal"), P, bevel=1.5)
    return [(P, (-20, -154, 20, 6), 3)]


def sign():
    P = "sign"
    capsule((0, 0), (0, -72), 2.6, 2.4, 2, toon("8f5f2f"), P)
    rrect(-34, -110, 68, 44, 0, 6, toon("ffd23f"), P, bevel=1.8)
    rrect(-36, -112, 72, 48, 3.4, 2, toon("8f5f2f"), P, bevel=0.8)
    for x, y in ((-29, -105), (29, -105), (-29, -71), (29, -71)):
        disc((x, y), 1.3, -3.4, 0.4, toon("8a8f9c", "metal"), P, outline=False, segs=8)
    return [(P, (-42, -118, 42, 4), 3)]


def torch():
    P = "torch"
    capsule((0, 0), (0, -146), 3.4, 2.8, 0, toon("6b4a2b"), P)
    for y in (-40, -90):
        torus((0, y), 3.2, 1.0, 0, toon("8a8f9c", "metal"), P, axis=(0, 0, 1), major=20, minor=6)
    rrect(-9, -152, 18, 10, 0, 16, toon("8a8f9c", "metal"), P, bevel=2)
    return [(P, (-14, -158, 14, 4), 3)]


def finish():
    P = "finish"
    h = 230.0
    for sx in (-110.0, 110.0):
        capsule((sx, 0), (sx, -h), 10, 10, 0, toon("f2f2f7"), P, segs=24)
        for i in range(6):
            y0 = -h + i * 38
            capsule((sx, y0 + 1), (sx, y0 + 18), 10.6, 10.6, 0, toon("ff4d6d"), P, outline=False, segs=24)
        disc((sx, 0), 14, 0, 6, toon("3a3f4b", "metal"), P)
    bx, by, bw, bh = -130, -h - 10, 260, 56
    rrect(bx, by, bw, bh, 0, 10, toon("ffffff"), P, bevel=2)
    s = 14.0
    for i in range(int(bw / s)):
        for j in range(int(bh / s)):
            if (i + j) % 2 == 1:
                rrect(bx + i * s, by + j * s, s, s, -5.3, 0.4, toon("1d1d24", "flat"), P, bevel=0, outline=False)
    rrect(-74, -h + 2, 148, 32, -6, 3, toon("ffd23f"), P, bevel=1.5)
    text_mesh("FINISH", (0, -h + 18.5), 24, -8.2, toon("1d1d24", "flat"), P)
    return [(P, (-146, -h - 18, 146, 12), 2)]


def stonewheel():
    P = "stonewheel"
    R = 170.0
    disc((0, 0), R, 0, 50, toon("8a8f9c"), P, bevel=10, segs=72)
    disc((0, 0), R * 0.82, -24, 3, toon(shade("8a8f9c", -0.12)), P, bevel=2, outline=False, segs=64)
    for i in range(10):
        a = 2 * math.pi * i / 10
        line_decal((math.cos(a) * R * 0.83, math.sin(a) * R * 0.83), (math.cos(a) * R * 0.99, math.sin(a) * R * 0.99), 4, -26, toon(OUT, "flat"), P)
    for i in range(6):
        a2 = 2 * math.pi * i / 6 + 0.3
        disc((math.cos(a2) * R * 0.5, math.sin(a2) * R * 0.5), R * 0.13, -25.6, 1, toon(shade("8a8f9c", -0.3)), P, outline=False, segs=28)
    disc((0, 0), R * 0.16, -26, 8, toon("4a4f5c", "metal"), P)
    disc((0, 0), R * 0.11, -30.5, 2, toon("c9a227", "metal"), P)
    return [(P, _reg(R + 6), 2)]


def boulder():
    """Light neutral rock: the game tints it with the theme colour (modulate)."""
    import bmesh
    import bpy
    from mathutils import Vector
    import tt_common
    P = "rock"
    R = 60.0
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=R * tt_common.S)
    rnd = random.Random(7)
    for v in bm.verts:
        n = v.co.normalized()
        k = 1.0 + 0.07 * math.sin(n.x * 5.1 + 1.3) * math.cos(n.z * 4.3) + rnd.uniform(-0.035, 0.035)
        v.co = v.co * k
    bmesh.ops.translate(bm, verts=bm.verts, vec=tt_common.G(0, 0, 0))
    tt_common._obj_from_bm(bm, "rock", toon("e2d9cc"), P, True, True, 0, 28)
    for pts in ([(-36, -6), (-12, 3), (6, -15), (30, -9)], [(-6, 21), (12, 33)]):
        for a, b in zip(pts, pts[1:]):
            line_decal(a, b, 3.2, -R * 0.93, toon("8c7f70", "flat"), P)
    for q in ((21, 18), (-27, 24), (3, -33)):
        disc(q, 5.4, -R * 0.9, 0.5, toon("b3a796", "flat"), P, outline=False, segs=16)
    return [(P, _reg(R + 8), 4)]


def cannon():
    """Launch cannon. cannon_base: wooden carriage, origin on the ground under the pivot.
    cannon_barrel: points right (+x) from its pivot at the origin; the game rotates it to aim."""
    B = "cannon_base"
    wood = "a0612f"
    extrude([(-46, 0), (40, 0), (30, -26), (6, -40), (-14, -40), (-38, -22)], 0, 34, toon(wood), B, bevel=2.5)
    for x in (-24, 22):
        disc((x, -12), 15, -20, 8, toon(shade(wood, -0.2)), B, bevel=1.5)
        disc((x, -12), 5, -24.5, 2, toon("8a8f99", "metal"), B, outline=False, segs=16)
        for k in range(6):
            a = math.tau * k / 6
            line_decal((x, -12), (x + math.cos(a) * 12, -12 + math.sin(a) * 12), 2, -24.2, toon(shade(wood, -0.35), "flat"), B)
    disc((0, -36), 9, -21, 6, toon("8a8f99", "metal"), B, outline=False, segs=20)
    T = "cannon_barrel"
    capsule((-22, 0), (92, 0), 23, 18, 0, toon("3a3f4b", "metal"), T, segs=28)
    torus((98, 0), 17, 5, 0, toon("2b2f38", "metal"), T, axis=(1, 0, 0), major=32, minor=10)
    for x in (-6, 40, 78):
        torus((x, 0), 22 - (x + 22) * 0.04, 3.2, 0, toon("ffcc33", "metal"), T, axis=(1, 0, 0), major=32, minor=8)
    disc((104, 0), 11, -0.5, 1, toon("101014", "flat"), T, outline=False, segs=20)
    sphere((-26, 0), 10, 0, toon("2b2f38", "metal"), T, segs=20)
    # stars painted on the side for the kids
    for x in (16, 58):
        pts = []
        for k in range(10):
            a = -math.pi / 2 + math.tau * k / 10
            rr = 7.5 if k % 2 == 0 else 3.2
            pts.append((x + math.cos(a) * rr, math.sin(a) * rr))
        decal(pts, -21.5, toon("ff4d6d", "flat"), T)
    return [(B, (-50, -56, 44, 4), 4), (T, (-54, -30, 114, 30), 4)]


def nitro_can():
    P = "nitro_can"
    rrect(-15, -22, 30, 42, 0, 26, toon("ff5a1f", "metal"), P, bevel=5)
    rrect(-16, -6, 32, 12, 0, 28, toon("1d1d24", "metal"), P, bevel=1.2)
    rrect(-7, -30, 14, 9, 0, 14, toon("c9ccd4", "metal"), P, bevel=1.5)
    disc((0, -32), 4, -1, 6, toon("ff3b3b"), P, segs=16)
    pts = [(0, -5), (4, 0), (3, 4), (0, 5.5), (-3, 4), (-4, 0), (-1, -2)]
    decal([(x * 1.0, y + 0.0) for x, y in pts], -14.6, toon("ffd23f", "flat"), P)
    line_decal((-12, -15), (12, -15), 2.2, -13.2, toon("ffffff", "flat"), P)
    line_decal((-12, 13), (12, 13), 2.2, -13.2, toon("ffffff", "flat"), P)
    return [(P, (-20, -40, 20, 24), 4)]


def gate():
    """Switch gate panel: origin at the bottom centre; 30 wide, 230 tall."""
    P = "gate"
    rrect(-15, -230, 30, 230, 0, 26, toon("5a6272", "metal"), P, bevel=2.5)
    for i in range(8):
        y = -222 + i * 28
        extrude([(-14, y), (-4, y), (14, y + 12), (14, y + 22), (4, y + 22), (-14, y + 10)], -13.4, 0.6, toon("ffcc00", "flat"), P, bevel=0, outline=False)
    for y in (-226, -4):
        rrect(-17, y - 3, 34, 6, 0, 30, toon("2b2f38", "metal"), P, bevel=1.2)
    return [(P, (-20, -236, 20, 4), 3)]


def switch():
    B = "switch_base"
    rrect(-34, -8, 68, 10, 0, 34, toon("3a3f4b", "metal"), B, bevel=2)
    for x in (-34, 28):
        rrect(x, -9, 6, 11, -1, 36, toon("ffcc00"), B, bevel=1)
    C = "switch_cap"
    sphere((0, 0), 20, 0, toon("ff3b3b"), C, scale=(1.25, 1, 0.55), segs=28)
    return [(B, (-38, -12, 38, 6), 4), (C, (-28, -14, 28, 14), 4)]


GROUPS = {
    "core": [tnt, crate, barrel, pumpkin, saw, wreck, snowball, coin, spike, icicle, boost, spring, checkpoint, sign, torch, boulder,
             cannon, nitro_can, gate, switch],
    "big": [finish, stonewheel],
}


def build(group):
    out = []
    for fn in GROUPS[group]:
        out += fn()
    return out
