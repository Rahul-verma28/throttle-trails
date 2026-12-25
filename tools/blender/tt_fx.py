"""Particle textures for scripts/game/fx.gd. Rendered WHITE / light grey so the
game's colour ramps tint them (dust, fire, smoke, sparks ...). One file each:
textured particles need a whole texture, not an atlas region."""
import math
import random
from tt_common import toon, extrude, sphere, decal, disc

PPU = 8
REG = (-9, -9, 9, 9)


def puff():
    P = "puff"
    for c, r in (((-2.5, 1.2), 4.4), ((2.6, 1.4), 4.0), ((0.2, -2.0), 4.8)):
        sphere(c, r, 0, toon("ffffff"), P)
    return [(P, REG, PPU)]


def spark():
    P = "spark"
    pts = []
    for i in range(8):
        a = -math.pi / 2 + i * math.pi / 4
        rr = 8.0 if i % 2 == 0 else 1.6
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    decal(pts, 0, toon("ffffff", "flat"), P)
    disc((0, 0), 2.6, -0.5, 0.2, toon("ffffff", "flat"), P, outline=False, segs=16)
    return [(P, REG, PPU)]


def chunk():
    P = "chunk"
    rnd = random.Random(5)
    pts = []
    for i in range(6):
        a = 2 * math.pi * i / 6 + rnd.uniform(-0.25, 0.25)
        rr = rnd.uniform(4.5, 7)
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    extrude(pts, 0, 5, toon("f2f2f2"), P, bevel=1.0)
    return [(P, REG, PPU)]


def paper():
    P = "paper"
    extrude([(-5, -3), (5, -3.6), (5.4, 3), (-4.6, 3.4)], 0, 0.8, toon("ffffff"), P, bevel=0.2, outline=False)
    return [(P, REG, PPU)]


def drop():
    P = "drop"
    pts = []
    for i in range(16):
        a = math.pi * 2 * i / 16
        r = 4.6
        x, y = math.cos(a) * r, math.sin(a) * r
        if y < 0:
            x *= (1 + y / 9.5)
            y *= 1.6
        pts.append((x, y + 1.5))
    extrude(pts, 0, 6, toon("f4fbff", "glass"), P, bevel=1.6, outline=False)
    return [(P, REG, PPU)]


def star():
    P = "star"
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = 7.2 if i % 2 == 0 else 3.0
        pts.append((math.cos(a) * rr, math.sin(a) * rr + 0.4))
    extrude(pts, 0, 2.5, toon("ffffff"), P, bevel=0.6)
    return [(P, REG, PPU)]


def build(group="fx"):
    out = []
    for fn in (puff, spark, chunk, paper, drop, star):
        out += fn()
    return out
