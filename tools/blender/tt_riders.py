"""Rider models for the part renderer, posed in the game's rest pose
(rig.json "rider_rest", from RiderPose.visual_joints()).

Parts (each rendered to its own image; the game rotates them about their joints):
  torso       hip -> shoulder
  thigh       hip -> knee
  shin        knee -> peg (with knee guard)
  boot        at the peg, does not rotate
  upper_arm   shoulder -> elbow
  forearm     elbow -> grip
  glove       at the grip
  head        centred on the head hitbox centre, upright
The far arm reuses the arm sprites, darkened in game.
"""
import math
from mathutils import Vector
from tt_common import (toon, extrude, capsule, sphere, disc, torus, decal, line_decal,
                       lerp, add, shade, luminance, rrect)

BOOT = "2a2d38"


def _v(p):
    return Vector((p[0], p[1]))


def _t(v):
    return (v.x, v.y)


def build(r, rig):
    j = {k: _v(v) for k, v in rig["rider_rest"].items()}
    suit, suit2 = r["suit"], r["suit2"]
    glove_c = "2b2d36" if luminance(suit) > 0.25 else suit2
    accent = suit2 if luminance(suit2) > 0.12 else suit
    hip, sh, hd, g, pg, kn, el = j["hip"], j["sh"], j["hd"], j["g"], j["pg"], j["kn"], j["el"]

    # ---- leg: thigh, shin + knee guard, boot
    capsule(_t(hip), _t(kn), 7.6, 6.0, -8, toon(suit), "thigh")
    td = (kn - hip).normalized()
    line_decal(_t(hip + td * 3), _t(kn - td * 1), 3.0, -16.4, toon(suit2), "thigh")
    line_decal(_t(hip + td * 3), _t(kn - td * 1), 0.9, -16.9, toon(shade(suit, -0.35)), "thigh")
    shin_end = pg + Vector((0, -5))
    capsule(_t(kn), _t(shin_end), 5.8, 4.8, -8, toon(suit), "shin")
    sd = (pg - kn).normalized()
    capsule(_t(kn + sd * 1.0), _t(kn + sd * 10.0), 4.9, 3.9, -12, toon(suit2), "shin")
    disc(_t(kn + sd * 3.4), 2.0, -16.6, 0.8, toon(shade(suit2, -0.35)), "shin", outline=False, segs=14)
    boot = [(-6, -11), (5, -10), (7, -2), (14, 0), (14, 5), (-7, 5)]
    extrude([(pg.x + x, pg.y + y) for x, y in boot], -8, 11, toon(BOOT, "rubber"), "boot", bevel=2)
    extrude([(pg.x - 7, pg.y + 2), (pg.x + 14, pg.y + 2), (pg.x + 14, pg.y + 5.5), (pg.x - 7, pg.y + 5.5)], -8, 11.6,
            toon("111318", "rubber"), "boot", bevel=1)
    line_decal(_t(pg + Vector((-4, -8))), _t(pg + Vector((5, -7))), 1.8, -13.9, toon("8b93a3", "metal"), "boot")
    line_decal(_t(pg + Vector((-4, -3))), _t(pg + Vector((6, -2))), 1.8, -13.9, toon("8b93a3", "metal"), "boot")

    extrude([(pg.x - 6.4, pg.y - 11.4), (pg.x + 5.4, pg.y - 10.4), (pg.x + 5.6, pg.y - 7.6), (pg.x - 6.4, pg.y - 8.4)], -8.6, 11.6, toon(accent), "boot", bevel=0.8)
    line_decal((pg.x + 8, pg.y + 0.4), (pg.x + 13, pg.y + 1.4), 2.2, -14.2, toon("aeb5c2", "metal"), "boot")

    # ---- torso: tapered jersey with chest protector, stripe and belt
    dr = (sh - hip).normalized()
    side = Vector((-dr.y, dr.x))
    if side.x > 0:
        side = -side  # points to the rider's back
    chest = sh - dr * 7.0
    tor = [hip + side * 8 - dr * 3, hip - side * 8 - dr * 3, chest - side * 11, sh - side * 7 + dr * 4,
           sh + side * 8 + dr * 4, chest + side * 10]
    extrude([_t(p) for p in tor], 0, 22, toon(suit), "torso", bevel=5)
    sphere(_t(sh), 7.0, -4, toon(suit), "torso")
    plate = [chest - side * 9 + dr * 2, chest - side * 2 + dr * 5, chest - side * 1 - dr * 8, chest - side * 8 - dr * 9]
    extrude([_t(p) for p in plate], -9, 6, toon(shade(suit2, -0.1)), "torso", bevel=1.5)
    line_decal(_t(hip - side * 1 + dr * 4), _t(chest - side * 2), 4, -11.4, toon(suit2, "flat"), "torso")
    line_decal(_t(hip + side * 9 - dr * 1), _t(hip - side * 9 - dr * 1), 4, -11.4, toon("17171f", "flat"), "torso")
    # collar, shoulder yoke and a small badge on the chest plate
    capsule(_t(sh + side * 4 + dr * 4.6), _t(sh - side * 5 + dr * 3.8), 3.0, 2.6, -2, toon(accent), "torso")
    yoke = [sh + side * 8 + dr * 3, sh - side * 6 + dr * 3, chest - side * 9 + dr * 2, chest + side * 1 + dr * 1, chest + side * 9 - dr * 1]
    decal([_t(p) for p in yoke], -11.3, toon(shade(suit, 0.22) if luminance(suit) < 0.5 else shade(suit, -0.18)), "torso")
    bm = chest - side * 4.6 - dr * 1.6
    disc(_t(bm), 2.3, -12.6, 0.6, toon(suit), "torso", outline=False, segs=16)
    disc(_t(bm), 1.1, -13.0, 0.6, toon("ffffff"), "torso", outline=False, segs=12)
    if r["design"] == "flame":
        mid = (hip + sh) * 0.5
        decal([_t(mid - dr * 8), _t(mid + side * 6), _t(mid + dr * 10), _t(mid - side * 2)], -11.6, toon("ffb000", "flat"), "torso")

    # ---- arm: upper arm (+ shoulder cap), forearm (+ elbow pad), glove
    capsule(_t(sh), _t(el), 5.2, 4.2, -11, toon(suit), "upper_arm")
    capsule(_t(el), _t(g), 4.2, 3.6, -11, toon(suit), "forearm")
    ad, fd = (el - sh).normalized(), (g - el).normalized()
    an = Vector((-ad.y, ad.x))
    for k in (4.6, 7.4):
        p = sh + ad * k
        line_decal(_t(p - an * 4.7), _t(p + an * 4.7), 1.5, -16.6, toon(accent), "upper_arm")
    sphere(_t(el), 3.4, -14, toon(shade(suit, -0.2)), "forearm")
    capsule(_t(g - fd * 6.6), _t(g - fd * 4.4), 4.3, 4.6, -11.5, toon(accent), "glove")
    sphere(_t(g), 5.0, -12, toon(glove_c, "rubber"), "glove")
    sphere(_t(g + Vector((3, -1))), 2.6, -15, toon(glove_c, "rubber"), "glove", outline=False)
    for k in range(3):
        disc(_t(g + Vector((-1.4 + k * 2.3, -2.9 + k * 0.5))), 1.05, -17.2, 0.6, toon(shade(accent, -0.1)), "glove", outline=False, segs=10)

    # ---- head
    import tt_heads
    if r.get("head"):
        tt_heads.build(r["head"], hd, r)
    else:
        tt_heads.helmet(hd, r)
    return ["torso", "thigh", "shin", "boot", "upper_arm", "forearm", "glove", "head"]
