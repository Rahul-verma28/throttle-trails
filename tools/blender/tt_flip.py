"""Flipbook effects rendered frame by frame (packed into strips by pack_atlas.py).

  boom      fireball that rolls into dark smoke (explosive barrels, crashes into TNT)
  dustring  landing dust wave running out both ways along the ground (white: tinted in game)
  burst     finish-line star burst with an expanding ring

Each frame is a part "<name>_<i>" with the effect's own region, so all frames of one
effect share a frame size and origin.
"""
import math
import random
import tt_common
from tt_common import shade

EFFECTS = {
    # name: (frames, region (x0, y0, x1, y1) in game units, px per unit)
    "boom": (8, (-90.0, -110.0, 90.0, 70.0), 1.4),
    "dustring": (7, (-150.0, -70.0, 150.0, 20.0), 1.1),
    "burst": (7, (-100.0, -100.0, 100.0, 100.0), 1.3),
}


def _ease_out(t):
    return 1.0 - (1.0 - t) ** 3


def boom(i, n):
    t = i / (n - 1.0)
    part = "boom_%d" % i
    rng = random.Random(7)
    grow = _ease_out(min(1.0, t * 1.6))
    if i <= 2:
        # first frames: spiky flash star behind the fireball
        spikes = 9
        R = (40, 78, 88)[i]
        pts = []
        for k in range(spikes * 2):
            a = math.tau * k / (spikes * 2) + 0.2
            rr = R * (1.0 if k % 2 == 0 else 0.45) * (0.85 + 0.3 * ((k * 37) % 7) / 7.0)
            pts.append((math.cos(a) * rr, math.sin(a) * rr - 10))
        tt_common.extrude(pts, 14, 2, tt_common.toon("ffe066" if i else "fff6c8", "glow"), part, bevel=0, outline=False)
        tt_common.disc((0, -10), (34, 30, 18)[i], 10, 1, tt_common.toon("fffbe6", "glow"), part, outline=False)
    lumps = 15
    for k in range(lumps):
        a = rng.uniform(0, math.tau)
        dist = rng.uniform(0.25, 1.0)
        base_r = rng.uniform(17, 27)
        up = -t * 40 * rng.uniform(0.6, 1.2)          # smoke rises
        cx = math.cos(a) * dist * 62 * grow
        cy = math.sin(a) * dist * 50 * grow - 10 + up
        r = base_r * (0.45 + 0.7 * grow) * (1.0 - max(0.0, t - 0.65) * 1.5)
        if r < 3:
            continue
        # colour over life: yellow core -> orange -> red-brown -> smoke grey
        if t < 0.18:
            col = "ffd23f" if k % 3 else "fff1a8"
        elif t < 0.4:
            col = "ff8c1a" if k % 2 else "ffb02e"
        elif t < 0.6:
            col = "d9481c" if k % 2 else "8c3a22"
        else:
            col = "5b5560" if k % 2 else "47424c"
        kind = "glow" if t < 0.18 and k % 3 == 0 else "paint"
        tt_common.sphere((cx, cy), r, -k * 0.8, tt_common.toon(col, kind), part, segs=20)
    if 0.15 < t < 0.6:
        # hot inner core still glowing while the outside turns to smoke
        tt_common.sphere((0, -14 - t * 20), 18 * (1.0 - t), -14, tt_common.toon("ffe27a", "glow"), part, outline=False, segs=18)
    return part


def dustring(i, n):
    t = i / (n - 1.0)
    part = "dustring_%d" % i
    rng = random.Random(11)
    reach = 30 + 104 * _ease_out(t)
    for side in (-1, 1):
        for k in range(5):
            lag = k / 5.0
            x = side * reach * (1.0 - lag * 0.62)
            r = (26 - k * 3.0) * (1.0 - t * 0.55) * rng.uniform(0.85, 1.1)
            if r < 3:
                continue
            # the leading puff curls up highest, like a rolling wave of dust
            y = -r * 0.75 - (1 - lag) * 14 * math.sin(math.pi * min(1.0, t * 1.4))
            col = "ffffff" if k % 2 == 0 else "ecebe8"
            tt_common.sphere((x, y), r, -k * 0.6, tt_common.toon(col), part, segs=16)
    if t < 0.5:
        tt_common.sphere((0, -10), 30 * (1.0 - t * 1.6), -2, tt_common.toon("ffffff"), part, scale=(1.7, 1, 0.75), segs=16)
    return part


def burst(i, n):
    t = i / (n - 1.0)
    part = "burst_%d" % i
    rays = 10
    L = 30 + 62 * _ease_out(t)
    thin = 1.0 - t * 0.75
    for k in range(rays):
        a = math.tau * k / rays + 0.15
        long = L * (1.0 if k % 2 == 0 else 0.62)
        d = (math.cos(a), math.sin(a))
        nrm = (-d[1], d[0])
        w = (8 if k % 2 == 0 else 5) * thin
        inner = 14 + 14 * t
        pts = [(d[0] * inner + nrm[0] * w, d[1] * inner + nrm[1] * w), (d[0] * long, d[1] * long),
               (d[0] * inner - nrm[0] * w, d[1] * inner - nrm[1] * w)]
        col = "fff1a8" if k % 2 == 0 else "ffffff"
        tt_common.extrude(pts, -1 - k * 0.1, 2, tt_common.toon(col, "glow"), part, bevel=0, outline=False)
    ring_r = 20 + 74 * _ease_out(t)
    tt_common.torus((0, 0), ring_r, max(1.2, 5 * (1.0 - t)), -3, tt_common.toon("ffffff", "glow"), part, outline=False, major=48, minor=8)
    if t < 0.5:
        tt_common.disc((0, 0), 18 * (1.0 - t * 1.6), -4, 1, tt_common.toon("ffffff", "glow"), part, outline=False)
    return part


BUILD = {"boom": boom, "dustring": dustring, "burst": burst}


def build():
    """All frames of all effects; returns (part, region, ppu) tuples for render_parts."""
    parts = []
    for name, (n, region, ppu) in EFFECTS.items():
        for i in range(n):
            parts.append((BUILD[name](i, n), region, ppu))
    return parts
