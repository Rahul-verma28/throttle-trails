"""Scenery (set dressing) planted along the track by scripts/game/deco.gd.
Each item stands on its origin (ground point), same shapes and sizes as the
classic draw code, rendered at 3 px/unit. Rocks render neutral: the game tints them.
"""
import math
import random
from tt_common import (toon, extrude, rrect, capsule, sphere, disc, torus, decal, line_decal,
                       text_mesh, shade)

PPU = 3


def _chain(pts, r, d, mat, P, r2=None):
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        ra = r if r2 is None else r + (r2 - r) * i / max(1, len(pts) - 2)
        rb = r if r2 is None else r + (r2 - r) * (i + 1) / max(1, len(pts) - 2)
        capsule(a, b, ra, rb, d, mat, P)


def _cone(base_c, w, h, d, mat, P, segs=20):
    """Cone standing on base_c (game coords), width 2w, height h, seen from the side."""
    import bmesh
    import tt_common
    from mathutils import Vector
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=w * tt_common.S, radius2=0.0, depth=h * tt_common.S)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((0, 0, h * tt_common.S * 0.5)))
    bmesh.ops.translate(bm, verts=bm.verts, vec=tt_common.G(base_c[0], base_c[1], d))
    return tt_common._obj_from_bm(bm, "cone", mat, P, True, True, 0, 40)


def cactus():
    P = "cactus"
    g = toon("4caf50")
    capsule((0, 0), (0, -90), 10, 9, 0, g, P)
    _chain([(0, -40), (-26, -40), (-26, -66)], 6, -2, g, P)
    _chain([(0, -55), (22, -55), (22, -78)], 6, -2, g, P)
    for x in (-4, 3):
        line_decal((x, -82), (x, -8), 1.4, -10.4, toon(shade("4caf50", -0.25), "flat"), P)
    for q in ((-6, -70), (5, -30), (-3, -50), (24, -70), (-26, -60)):
        disc(q, 0.9, -11, 0.3, toon("f5f0e1", "flat"), P, outline=False, segs=8)
    return [(P, (-40, -104, 36, 6), PPU)]


def rock():
    import bmesh
    import tt_common
    P = "deco_rock"
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=34 * tt_common.S)
    rnd = random.Random(11)
    for v in bm.verts:
        v.co.z = max(v.co.z, -0.2) * 1.0
        v.co = v.co * (1.0 + rnd.uniform(-0.06, 0.06))
    for v in bm.verts:
        v.co.z = v.co.z * 1.0 if v.co.z > 0 else 0.0
    bmesh.ops.translate(bm, verts=bm.verts, vec=tt_common.G(0, 2, 0))
    tt_common._obj_from_bm(bm, "rock", toon("e2d9cc"), P, True, True, 0, 30)
    return [(P, (-40, -40, 40, 6), PPU)]


def bush():
    P = "bush"
    for q, r in (((-16, -12), 14), ((16, -12), 14), ((0, -20), 15)):
        sphere(q, r, -1 if q[0] == 0 else 1, toon("8bc34a"), P)
    for q in ((-10, -18), (6, -24), (18, -14)):
        disc(q, 2.2, -15.5, 0.4, toon("ff4d6d", "flat"), P, outline=False, segs=10)
    return [(P, (-34, -40, 34, 4), PPU)]


def skull():
    P = "skull"
    sphere((0, -12), 11, 0, toon("f5f0e1"), P, scale=(1.1, 1, 0.95))
    capsule((-12, -18), (-22, -26), 2.4, 1.2, 2, toon("e8dcc0"), P)
    capsule((12, -18), (22, -26), 2.4, 1.2, 2, toon("e8dcc0"), P)
    for x in (-4, 4):
        disc((x, -13), 2.8, -11.5, 0.3, toon("17171f", "flat"), P, outline=False, segs=12)
    return [(P, (-28, -32, 28, 4), PPU)]


def palm():
    P = "palm"
    trunk = toon("a0703d")
    pts = [(0, 0), (8, -60), (20, -120), (30, -170)]
    _chain(pts, 7.5, 0, trunk, P, r2=6)
    for i in range(1, 12):
        t = i / 12.0
        seg = min(int(t * 3), 2)
        f = t * 3 - seg
        a, b = pts[seg], pts[seg + 1]
        c = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
        line_decal((c[0] - 6, c[1]), (c[0] + 6, c[1] - 1.5), 1.4, -7.6, toon(shade("a0703d", -0.3), "flat"), P)
    top = (30, -170)
    leaf = toon("2e9e4f")
    for a in (-2.8, -2.2, -1.5, -0.8, -0.2):
        d = (math.cos(a), math.sin(a))
        mid = (top[0] + d[0] * 50, top[1] + d[1] * 50 - 8)
        tip = (top[0] + d[0] * 95, top[1] + d[1] * 95 + 22)
        n = (-d[1], d[0])
        poly = [top, (mid[0] + n[0] * 10, mid[1] + n[1] * 10), tip, (mid[0] - n[0] * 6, mid[1] - n[1] * 6)]
        extrude(poly, -2, 5, leaf, P, bevel=1.2)
        line_decal(top, mid, 1.2, -4.8, toon(shade("2e9e4f", -0.3), "flat"), P)
    sphere((26, -164), 7, -6, toon("6b3f1d"), P)
    sphere((36, -162), 7, -5, toon("6b3f1d"), P)
    return [(P, (-72, -232, 130, 6), PPU)]


def umbrella():
    P = "umbrella"
    capsule((0, 0), (0, -96), 2.2, 2.2, 0, toon("e6e6ee", "metal"), P)
    cols = ["ff4d6d", "ffffff"]
    for i in range(6):
        a0 = math.pi + math.pi * i / 6
        a1 = math.pi + math.pi * (i + 1) / 6
        extrude([(0, -100), (math.cos(a0) * 70, -90 + math.sin(a0) * 0.45 * 70), (math.cos(a1) * 70, -90 + math.sin(a1) * 0.45 * 70)],
                0, 20, toon(cols[i % 2]), P, bevel=1.2)
    sphere((0, -101), 3, -2, toon("ffd23f"), P)
    return [(P, (-76, -126, 76, 6), PPU)]


def shell():
    P = "shell"
    extrude([(-14, 0), (0, -20), (14, 0)], 0, 10, toon("ffb3c1"), P, bevel=2)
    for x in (-7, 0, 7):
        line_decal((x * 0.4, -16), (x, -1), 1.2, -5.6, toon(shade("ffb3c1", -0.25), "flat"), P)
    return [(P, (-18, -24, 18, 4), PPU)]


def pine():
    P = "pine"
    rrect(-7, -22, 14, 24, 0, 14, toon("6b3f1d"), P, bevel=2)
    for i in range(3):
        w = 54.0 - i * 12.0
        y0 = -18.0 - i * 34.0
        _cone((0, y0), w, 56, 2 - i * 3, toon("2f6f4f"), P)
        _cone((0, y0 - 28), w * 0.5, 28.5, -6 - i * 3, toon("ffffff"), P)
    return [(P, (-60, -172, 60, 6), PPU)]


def snowman():
    P = "snowman"
    for c, r in (((0, -22), 24), ((0, -62), 18), ((0, -92), 13)):
        sphere(c, r, 0, toon("ffffff"), P)
    extrude([(4, -94.5), (22, -91), (4, -88)], -11, 5, toon("ff8a1a"), P, bevel=1.2)
    for x in (-4, 5):
        disc((x, -96), 2.4, -12.6, 0.3, toon("17171f", "flat"), P, outline=False, segs=10)
    for y in (-66, -56):
        disc((0, y), 2.2, -17.8, 0.6, toon("17171f", "flat"), P, outline=False, segs=10)
    rrect(-12, -118, 24, 14, 0, 22, toon("23252e"), P, bevel=1.5)
    rrect(-17, -106, 34, 4, 0, 28, toon("23252e"), P, bevel=1)
    capsule((-14, -64), (-30, -78), 1.6, 1.0, 2, toon("6b3f1d"), P)
    capsule((14, -64), (30, -76), 1.6, 1.0, 2, toon("6b3f1d"), P)
    capsule((-12, -78), (12, -76), 3.4, 3.4, -4, toon("e63946"), P)
    return [(P, (-36, -124, 36, 6), PPU)]


def deadtree():
    P = "deadtree"
    tc = toon("3b2a45")
    _chain([(0, 0), (4, -70), (-6, -140)], 8, 0, tc, P, r2=4)
    _chain([(2, -60), (36, -96), (50, -92)], 4, -1, tc, P, r2=2)
    _chain([(-2, -100), (-36, -128)], 3.5, -1, tc, P, r2=2)
    return [(P, (-46, -150, 58, 6), PPU)]


def tomb():
    P = "tomb"
    stone = toon("9aa3b2")
    rrect(-20, -50, 40, 52, 0, 14, stone, P, bevel=2)
    disc((0, -50), 20, 0, 14, stone, P, bevel=2)
    for a, b in (((-8, -42), (8, -42)), ((0, -50), (0, -30))):
        line_decal(a, b, 3, -7.6, toon("17171f", "flat"), P)
    rrect(-24, -2, 48, 6, 0, 18, toon(shade("9aa3b2", -0.2)), P, bevel=1.5)
    return [(P, (-30, -76, 30, 8), PPU)]


def deco_pumpkin():
    P = "deco_pumpkin"
    for dx, col in ((-8, "f07f12"), (8, "f07f12"), (0, "ff9e3d")):
        sphere((dx, -18), 15 if dx else 16, 1 if dx else -1, toon(col), P, scale=(1, 0.85, 0.95))
    capsule((0, -32), (2, -40), 2.4, 1.8, 0, toon("3f7f3a"), P)
    glow = toon("ffe066", "glow")
    decal([(-10, -24), (-4, -24), (-7, -18)], -16, glow, P)
    decal([(4, -24), (10, -24), (7, -18)], -16, glow, P)
    decal([(-8, -12), (8, -12), (5, -8), (2, -10), (-1, -8), (-4, -10)], -16, glow, P)
    return [(P, (-28, -46, 28, 4), PPU)]


def lamp():
    P = "lamp"
    capsule((0, 0), (0, -106), 2.6, 2.4, 0, toon("23252e", "metal"), P)
    rrect(-8, -124, 16, 4, 0, 16, toon("23252e", "metal"), P, bevel=1)
    sphere((0, -116), 8, 0, toon("ffe066", "glow"), P)
    rrect(-9, -110, 18, 4, 0, 16, toon("23252e", "metal"), P, bevel=1)
    rrect(-6, -4, 12, 6, 0, 12, toon("23252e", "metal"), P, bevel=1)
    return [(P, (-14, -130, 14, 6), PPU)]


def antenna():
    P = "antenna"
    m = toon("3a3f4b", "metal")
    capsule((0, 0), (0, -130), 2.4, 2.0, 0, m, P)
    capsule((-20, -90), (20, -90), 1.8, 1.8, 0, m, P)
    capsule((-14, -110), (14, -110), 1.8, 1.8, 0, m, P)
    sphere((0, -134), 5, -1, toon("ff3fd8", "glow"), P)
    return [(P, (-26, -144, 26, 6), PPU)]


def vent():
    P = "vent"
    rrect(-22, -40, 44, 42, 0, 30, toon("5a5f78", "metal"), P, bevel=2)
    for i in range(4):
        rrect(-16, -31 + i * 8, 32, 3, -15.4, 1.5, toon("2b2f3d", "metal"), P, bevel=0.3, outline=False)
    disc((0, -46), 6, 0, 3, toon("3a3f4b", "metal"), P)
    return [(P, (-28, -54, 28, 6), PPU)]


def billboard():
    P = "billboard"
    m = toon("3a3f4b", "metal")
    for x in (-30, 30):
        capsule((x, 0), (x, -78), 2.6, 2.6, 2, m, P)
    rrect(-60, -140, 120, 64, 0, 6, toon("ff3fd8"), P, bevel=2)
    rrect(-56, -136, 112, 56, -2.2, 2, toon(shade("ff3fd8", -0.25)), P, bevel=0.6, outline=False)
    text_mesh("ZOOM", (0, -108), 30, -3.6, toon("00f0ff", "glow"), P)
    for x in range(-50, 60, 20):
        sphere((x, -142), 2.2, -3, toon("ffe066", "glow"), P, outline=False)
    return [(P, (-66, -148, 66, 6), PPU)]


def tank():
    P = "tank"
    m = toon("3a3f4b", "metal")
    for x in (-24, 24):
        capsule((x, 0), (x, -12), 2.4, 2.4, 0, m, P)
    disc((0, -40), 30, 0, 40, toon("6b4f3a"), P, bevel=6)
    rrect(-30, -72, 60, 64, 0, 44, toon("6b4f3a"), P, bevel=6)
    for y in (-58, -40, -22):
        line_decal((-30, y), (30, y), 1.6, -22.6, toon(shade("6b4f3a", -0.35), "flat"), P)
    _cone((0, -72), 32, 12, 0, toon(shade("6b4f3a", -0.15)), P)
    return [(P, (-36, -90, 36, 6), PPU)]


def dish():
    P = "dish"
    m = toon("dfe6ee", "metal")
    capsule((0, 0), (0, -50), 3, 3, 2, toon("8a8f9c", "metal"), P)
    pts = []
    for i in range(17):
        a = math.pi * (0.1 + 0.8 * i / 16)
        pts.append((math.cos(a) * 34, -70 + math.sin(a) * 34))
    for i in range(16, -1, -1):
        a = math.pi * (0.1 + 0.8 * i / 16)
        pts.append((math.cos(a) * 28, -70 + math.sin(a) * 24))
    extrude(pts, 0, 30, m, P, bevel=1.5)
    capsule((0, -60), (0, -90), 1.4, 1.4, -2, toon("8a8f9c", "metal"), P)
    sphere((0, -91), 3, -2, toon("ff6b00"), P)
    return [(P, (-40, -98, 40, 6), PPU)]


def flag():
    P = "flag"
    capsule((0, 0), (0, -102), 1.8, 1.8, 0, toon("dfe6ee", "metal"), P)
    rrect(2, -100, 46, 28, 0, 2, toon("ff6b00"), P, bevel=0.6)
    disc((25, -86), 7, -1.4, 0.3, toon("ffffff", "flat"), P, outline=False, segs=20)
    return [(P, (-6, -108, 54, 6), PPU)]


def crystal():
    P = "crystal"
    extrude([(-10, 0), (-14, -30), (0, -56), (12, -28), (10, 0)], 0, 16, toon("7ad7ff", "glass"), P, bevel=1.2)
    line_decal((-6, -30), (0, -50), 2, -8.4, toon("ffffff", "flat"), P)
    extrude([(8, 0), (18, -22), (26, 0)], -4, 12, toon("b18cff", "glass"), P, bevel=1.2)
    return [(P, (-20, -62, 32, 4), PPU)]


ITEMS = [cactus, rock, bush, skull, palm, umbrella, shell, pine, snowman, deadtree, tomb, deco_pumpkin,
         lamp, antenna, vent, billboard, tank, dish, flag, crystal]


def build(group="deco"):
    out = []
    for fn in ITEMS:
        out += fn()
    return out
