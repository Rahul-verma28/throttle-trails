"""Rendered ground detail tiles (one per world) for shaders/ground.gdshader.

A square, seamlessly tiling transparent image of things embedded in the ground body:
rocks, shells, ice chunks, bones, bolts, crystals. The shader samples it by world
position and lays it over the procedural pattern, so the ground keeps its colours and
depth shading and gains lit, outlined 3D detail. Objects crossing an edge are built
again one tile over (in x and y) so the tile repeats without seams.
"""
import math
import random
import bmesh
from mathutils import Vector, Matrix
import tt_common
from tt_common import G, shade, S

T = 640.0     # tile size in game units
PPU = 0.8     # -> 512 px
REGION = (0.0, 0.0, T, T)
PART = "tile"


def _wraps(x, y, r):
    xs = [0.0] + ([T] if x - r < 0 else []) + ([-T] if x + r > T else [])
    ys = [0.0] + ([T] if y - r < 0 else []) + ([-T] if y + r > T else [])
    return [(a, b) for a in xs for b in ys]


def _mesh_obj(bm, mat, outline=True, smooth=True):
    return tt_common._obj_from_bm(bm, "g", mat, PART, outline=outline, smooth=smooth)


def rock(x, y, r, col, rng, sx=1.0, sy=0.8, flat_shade=True, kind="paint"):
    rot = rng.uniform(0, math.tau)
    seed = rng.random()
    for ox, oy in _wraps(x, y, r * max(sx, sy) + 4):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1 if flat_shade else 2, radius=1.0)
        r2 = random.Random(seed)
        for v in bm.verts:
            k = 1.0 + r2.uniform(-0.18, 0.18)
            v.co = Vector((v.co.x * r * sx * k * S, v.co.y * r * 0.6 * S, v.co.z * r * sy * k * S))
        bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector(), matrix=Matrix.Rotation(rot, 3, "Y"))
        bmesh.ops.translate(bm, verts=bm.verts, vec=G(x + ox, y + oy, 0))
        _mesh_obj(bm, tt_common.toon(col, kind), smooth=not flat_shade)


def pebble(x, y, r, col, rng):
    rock(x, y, r, col, rng, sx=rng.uniform(1.0, 1.5), sy=rng.uniform(0.6, 0.9), flat_shade=False)


def shell(x, y, s, col, rng):
    """Fan seashell: ribbed half-disc."""
    rot = rng.uniform(-0.6, 0.6)
    for ox, oy in _wraps(x, y, 18 * s):
        pts = []
        for i in range(13):
            a = math.pi * i / 12.0
            rr = 16 * s * (1.0 if i % 2 == 0 else 0.9)
            pts.append((math.cos(a) * rr, -math.sin(a) * rr))
        pts.append((3 * s, 6 * s))
        pts.append((-3 * s, 6 * s))
        c, sn = math.cos(rot), math.sin(rot)
        P = [(x + ox + px * c - py * sn, y + oy + px * sn + py * c) for px, py in pts]
        tt_common.extrude(P, 0, 6, tt_common.toon(col), PART, bevel=1.5)
        for i in range(0, 13, 2):
            a = math.pi * i / 12.0
            e = (math.cos(a) * 14 * s, -math.sin(a) * 14 * s)
            a1 = (x + ox, y + oy + 3 * s)
            b1 = (x + ox + e[0] * c - e[1] * sn, y + oy + e[0] * sn + e[1] * c)
            tt_common.line_decal(a1, b1, 1.4 * s, -5.5, tt_common.toon(shade(col, -0.18), "flat"), PART)


def starfish(x, y, s, col, rng):
    rot = rng.uniform(0, math.tau)
    for ox, oy in _wraps(x, y, 20 * s):
        pts = []
        for i in range(10):
            a = rot + math.tau * i / 10.0 - math.pi / 2
            rr = (18 if i % 2 == 0 else 7.5) * s
            pts.append((x + ox + math.cos(a) * rr, y + oy + math.sin(a) * rr))
        tt_common.extrude(pts, 0, 6, tt_common.toon(col), PART, bevel=2.0)


def crystal(x, y, s, col, rng):
    for ox, oy in _wraps(x, y, 22 * s):
        for k in range(3):
            a = -math.pi / 2 + (k - 1) * 0.45 + rng.uniform(-0.1, 0.1)
            h = (22 if k == 1 else 15) * s
            w = (5 if k == 1 else 4) * s
            d = (math.cos(a), math.sin(a))
            n = (-d[1], d[0])
            b = (x + ox, y + oy)
            pts = [(b[0] + n[0] * w, b[1] + n[1] * w), (b[0] + d[0] * h * 0.8 + n[0] * w, b[1] + d[1] * h * 0.8 + n[1] * w),
                   (b[0] + d[0] * h, b[1] + d[1] * h), (b[0] + d[0] * h * 0.8 - n[0] * w, b[1] + d[1] * h * 0.8 - n[1] * w),
                   (b[0] - n[0] * w, b[1] - n[1] * w)]
            tt_common.extrude(pts, -k * 0.5, 7, tt_common.toon(col, "glass"), PART, bevel=0.8)


def bone(x, y, s, col, rng):
    rot = rng.uniform(0, math.pi)
    d = (math.cos(rot), math.sin(rot))
    for ox, oy in _wraps(x, y, 26 * s):
        a = (x + ox - d[0] * 16 * s, y + oy - d[1] * 16 * s)
        b = (x + ox + d[0] * 16 * s, y + oy + d[1] * 16 * s)
        m = tt_common.toon(col)
        tt_common.capsule(a, b, 3.2 * s, 3.2 * s, 0, m, PART, segs=12)
        n = (-d[1] * 4 * s, d[0] * 4 * s)
        for e in (a, b):
            tt_common.sphere((e[0] + n[0], e[1] + n[1]), 4.6 * s, 0, m, PART, segs=14)
            tt_common.sphere((e[0] - n[0], e[1] - n[1]), 4.6 * s, 0, m, PART, segs=14)


def bolt_plate(x, y, s, col, rng):
    """Riveted metal plate with a vent grille (neon rooftops)."""
    for ox, oy in _wraps(x, y, 40 * s):
        x0, y0 = x + ox - 34 * s, y + oy - 20 * s
        tt_common.rrect(x0, y0, 68 * s, 40 * s, 0, 4, tt_common.toon(col, "metal"), PART, bevel=1.5)
        for k in range(4):
            yy = y0 + 9 * s + k * 7.5 * s
            tt_common.line_decal((x0 + 12 * s, yy), (x0 + 56 * s, yy), 2.6 * s, -4.0, tt_common.toon(shade(col, -0.45), "flat"), PART)
        for cx, cy in ((x0 + 5 * s, y0 + 5 * s), (x0 + 63 * s, y0 + 5 * s), (x0 + 5 * s, y0 + 35 * s), (x0 + 63 * s, y0 + 35 * s)):
            tt_common.sphere((cx, cy), 2.4 * s, -4.5, tt_common.toon(shade(col, 0.25), "metal"), PART, outline=False, segs=10)


def cable(x, y, s, col, rng):
    """Short glowing neon tube segment."""
    for ox, oy in _wraps(x, y, 50 * s):
        a = (x + ox - 40 * s, y + oy)
        b = (x + ox + 40 * s, y + oy + rng.uniform(-6, 6))
        tt_common.capsule(a, b, 2.8 * s, 2.8 * s, 0, tt_common.toon(col, "glow"), PART, segs=10)


def scatter(rng, n, minsep, fn, *args):
    """Poisson-ish scatter over the tile (wrapping distances) so items don't overlap."""
    placed = []
    tries = 0
    while len(placed) < n and tries < n * 60:
        tries += 1
        x, y = rng.uniform(0, T), rng.uniform(0, T)
        ok = True
        for px, py in placed:
            dx = min(abs(x - px), T - abs(x - px))
            dy = min(abs(y - py), T - abs(y - py))
            if dx * dx + dy * dy < minsep * minsep:
                ok = False
                break
        if ok:
            placed.append((x, y))
            fn(x, y, rng, *args)
    return placed


def build(wd):
    rng = random.Random(4242 + sum(map(ord, wd["id"])))
    body, dark, top = wd["g_body"], wd["g_dark"], wd["g_top"]
    pat = wd["pattern"]
    if pat == "strata":
        scatter(rng, 9, 120, lambda x, y, r: rock(x, y, r.uniform(14, 30), shade(body, r.uniform(-0.05, 0.12)), r, sx=r.uniform(1.2, 1.8), sy=0.6))
        scatter(rng, 14, 60, lambda x, y, r: pebble(x, y, r.uniform(4, 8), shade(top, -0.15), r))
    elif pat == "pebbles":
        scatter(rng, 18, 70, lambda x, y, r: pebble(x, y, r.uniform(5, 11), r.choice(["c9c3b8", "a8a29a", "e8dcc4", "8e8a84"]), r))
        scatter(rng, 4, 160, lambda x, y, r: shell(x, y, r.uniform(0.8, 1.1), r.choice(["ffd3c2", "fff0dc", "f5b7a6"]), r))
        scatter(rng, 2, 260, lambda x, y, r: starfish(x, y, r.uniform(0.9, 1.1), r.choice(["ff8a5c", "ff6f7d"]), r))
    elif pat == "ice":
        scatter(rng, 10, 110, lambda x, y, r: rock(x, y, r.uniform(12, 24), shade(wd["g_edge"], r.uniform(-0.05, 0.1)), r, sx=1.3, sy=1.0, kind="glass"))
        scatter(rng, 12, 70, lambda x, y, r: pebble(x, y, r.uniform(4, 7), "eaf6ff", r))
    elif pat == "graves":
        scatter(rng, 4, 170, lambda x, y, r: bone(x, y, r.uniform(0.8, 1.1), "efe6d2", r))
        scatter(rng, 12, 90, lambda x, y, r: rock(x, y, r.uniform(8, 18), shade(body, r.uniform(0.06, 0.2)), r))
    elif pat == "tiles":
        scatter(rng, 4, 200, lambda x, y, r: bolt_plate(x, y, r.uniform(0.8, 1.0), "5d5b8a", r))
        scatter(rng, 4, 180, lambda x, y, r: cable(x, y, r.uniform(0.8, 1.0), r.choice(["00f0ff", "ff3fd8"]), r))
    else:  # craters
        scatter(rng, 12, 100, lambda x, y, r: rock(x, y, r.uniform(8, 20), shade(body, r.uniform(0.05, 0.2)), r))
        scatter(rng, 4, 180, lambda x, y, r: crystal(x, y, r.uniform(0.9, 1.2), r.choice(["7ff7ff", "b88cff"]), r))
    return [(PART, REGION, PPU)]
