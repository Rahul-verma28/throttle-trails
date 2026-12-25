"""All sixteen heads: eight racing helmets, each with its own shape, and eight characters.
Centred on the head hitbox centre, facing right, y down, in game units. Moving bits (skull flames, robot
light, ninja tails, Pip's propeller, Nova's scan line) are drawn live on top by SpriteRiderArt.Face."""
import math
from tt_common import toon, extrude, capsule, sphere, disc, torus, add, rrect, shade
from tt_shell import Shell, smooth

INK = "17171f"
RUB = "22252e"
P = "head"


def _at(c, pts):
    return [add(c, p) for p in pts]


# ------------------------------------------------------------------ shared helmet pieces
MX = [(-6, 13), (-12, 8.5), (-14.6, 0), (-13, -8.5), (-6.5, -14.3), (2, -15.6), (9.2, -12.6), (12.6, -7), (13, 0),
      (18.2, 5.2), (18.6, 9.4), (12.5, 13.6), (3, 14.4)]
STREET = [(-5, 13.2), (-11.5, 9), (-14.8, 0), (-13.2, -8.5), (-6.5, -14.4), (2, -15.6), (9.5, -12.4), (13.8, -6),
          (15.2, 1), (15.8, 8), (12, 13), (3, 14.4)]
OPEN = [(-7, 9.5), (-12.5, 7), (-14.6, 0), (-13, -8.5), (-6.5, -14.3), (2, -15.6), (9, -12.6), (12.8, -6.5),
        (8, -4.4), (2.8, -2), (1.4, 4), (-1, 10)]


def _peak(c, col, up=0.0, long=0.0):
    """Motocross peak: a scooped blade with a darker underside and a screw on the hinge."""
    tip = 23.5 + long
    under = [(1, -11), (12, -11.6), (tip - 1, -13.2 - up), (tip - 1.5, -11.2 - up), (12, -9.2), (3, -8.6)]
    extrude(_at(c, smooth(under, 5)), -1.5, 17, toon(shade(col, -0.45)), P, bevel=0.6)
    top = [(-5, -13.2), (2, -16.8), (11, -17 - up * 0.6), (tip, -15.4 - up), (tip + 0.4, -13.4 - up), (12, -12.8), (3, -11), (-3, -10.4)]
    extrude(_at(c, smooth(top, 5)), -1.5, 19, toon(col), P, bevel=1.0)
    disc(add(c, (0.4, -12.2)), 1.7, -11.4, 0.8, toon("c9ced9", "metal"), P, outline=False, segs=14)


def _goggles(c, lens, strap, frame=RUB, x=9.6, y=-2.2, shell=None, w=1.0):
    """Strap round the shell, chunky frame, curved lens with two glints."""
    if shell:
        shell.stripe([(-14.4, -0.6), (-6, -2.4), (4, y - 0.2)], 5.4, toon(shade(strap, -0.35)), 0.5)
        shell.stripe([(-14.4, -0.6), (-6, -2.4), (4, y - 0.2)], 2.4, toon(strap), 0.8)
        rx = -4.6
        rrect(c[0] + rx, c[1] - 5.4, 3.4, 6.4, -14.4, 1.4, toon("aeb5c2", "metal"), P, bevel=0.6, outline=False)
    f = Shell(add(c, (x, y)), [(-7.4 * w, -4.2), (-1, -6), (5.6, -5), (7.4, -0.6), (6, 4.4), (0, 5.4), (-6.4 * w, 4.2), (-8.4 * w, 0)],
              4.6, -10.5, (0, 0), 3.0).body(toon(frame, "rubber"))
    g = Shell(add(c, (x + 0.3, y)), [(-5.4 * w, -2.7), (-0.6, -4), (4.3, -3.4), (5.7, -0.4), (4.5, 2.8), (0, 3.6), (-4.8 * w, 2.7), (-6 * w, 0)],
              2.8, -13.4, (0, 0), 2.8).body(toon(lens, "glass"), outline=False)
    g.paint([(-5.6 * w, -3), (4.6, -4), (5.6, -1), (0, -1.2), (-5.8 * w, -0.4)], toon(shade(lens, 0.28), "glass"), 0.25)
    g.paint([(-3.6 * w, -2.6), (-0.8, -3), (-2.8, 2.4), (-4.4 * w, 1.6)], toon("ffffff", "flat"), 0.5)
    g.paint([(0.6, -3), (1.6, -3), (-0.4, 2.8), (-1.3, 2.8)], toon("ffffff", "flat"), 0.5)
    return f


def _port(s, pts=((3, -8), (15, -8.4), (15.5, 2.6), (8.5, 4.4), (3.4, 3.4), (1.6, -2))):
    s.paint(list(pts), toon(INK, "flat"), 0.3)


def _chin(s, col, vent=INK):
    """Chin bar in the second colour with breather slots."""
    s.paint([(5.5, 5.6), (13, 3.2), (20, 4), (20, 15), (4, 15.5), (3.5, 10)], toon(col), 0.35)
    for i in range(3):
        s.stripe([(11.2 + i * 2.1, 6.6 + i * 0.1), (10.4 + i * 2.1, 10.6 - i * 0.2)], 1.15, toon(vent, "flat"), 0.7, False)


def _rim(s, col=INK):
    s.stripe([(-12.6, 9.6), (-6, 12.4), (3, 13.4), (13, 12.8)], 2.2, toon(col, "rubber"), 0.6)


def _vents(s, col=INK):
    for i in range(2):
        s.stripe([(-10.8 + i * 3.1, -7.6 - i * 2.3), (-7.6 + i * 3.1, -9.4 - i * 1.6)], 1.3, toon(col, "flat"), 0.8, False)


def _flame(x, y, w, h):
    """A licking flame that starts at (x, y) and streams backwards."""
    return smooth([(x, y), (x - w * 0.35, y - h), (x - w * 0.5, y - h * 0.25), (x - w, y - h * 0.75), (x - w * 0.72, y + h * 0.05),
                   (x - w * 1.12, y + h * 0.35), (x - w * 0.45, y + h * 0.6), (x - w * 0.1, y + h * 0.5)], 5)


# -------------------------------------------------------------------------- the helmets
def helmet(hd, r):
    c = (hd.x, hd.y)
    h1, h2, vis = r["helmet"], r["helm2"], r["visor"]
    {"max": _max, "luna": _luna, "pip": _pip, "rocco": _rocco, "kiko": _kiko, "nova": _nova, "bruno": _bruno,
     "zed": _zed}.get(r["id"], _max)(c, h1, h2, vis, r)


def _max(c, h1, h2, vis, r):
    """The works racer: classic motocross lid, white sweep, blue pinline."""
    s = Shell(c, MX, 13).body(toon(h1))
    s.paint(smooth([(-15, 4), (-9, 0.5), (-2, -4), (3, -11), (2, -17), (-8, -16), (-13, -9), (-11, -4), (-15.5, -1)], 5), toon(h2), 0.35)
    s.stripe([(-14.5, 5.8), (-8, 2.6), (-0.5, -2.6), (4.4, -11)], 1.7, toon(r["suit"]), 0.6)
    _vents(s)
    _port(s)
    _chin(s, h2)
    _rim(s)
    _goggles(c, "38b6ff", r["suit"], shell=s)
    _peak(c, h2, 0.5)


def _luna(c, h1, h2, vis, r):
    """Street full-face with a mirror visor and a long ponytail."""
    hair = "5b2a86"
    for i, (w, dy) in enumerate(((8.5, 0), (5.2, 3.4))):
        t = [(-9, 5 + dy), (-18, 4 + dy), (-25, 9 + dy), (-31, 17 + dy * 1.4), (-28.5, 18.5 + dy), (-22, 14 + dy + w * 0.2), (-15, 12 + dy), (-8, 11 + dy)]
        extrude(_at(c, smooth(t, 6)), 4 - i * 3, 7, toon(shade(hair, 0.18 * i)), P, bevel=2)
    capsule(add(c, (-13, 5.4)), add(c, (-13.6, 11)), 2.3, 2.3, 0, toon(h1), P)
    s = Shell(c, STREET, 13).body(toon(h1))
    s.paint(smooth([(-16, 9), (-9, 4), (1, 4.6), (6, 7), (17, 7), (17, 16), (-6, 16)], 4), toon(h2), 0.35)
    s.stripe([(-15, 7.2), (-8, 3), (1, 3.8), (6, 6.2), (16.5, 6)], 1.4, toon(hair), 0.6)
    star = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        q = 5.4 if i % 2 == 0 else 2.3
        star.append((-6.4 + math.cos(a) * q, -5.6 + math.sin(a) * q))
    s.paint(star, toon("ffe14d"), 0.6)
    s.dot((-11.6, 0.4), 1.1, toon("ffffff"), 0.6)
    s.dot((-1.2, -11.4), 1.1, toon("ffffff"), 0.6)
    _rim(s)
    _visor(s, "7a3cff", (1.5, -8.6, 4.2))


def _visor(s, lens, box, frame=RUB):
    """Wrap-round street visor set into the shell."""
    x0, y0, y1 = box
    out = smooth([(x0 - 0.6, y0 + 3), (x0 + 3, y0 - 0.6), (11, y0 - 1), (17, y0 + 1), (17.5, y1), (9, y1 + 1.2), (x0 + 2.5, y1 + 0.6), (x0 - 1, y1 - 3)], 5)
    s.paint(out, toon(frame, "rubber"), 0.7)
    inn = smooth([(x0 + 1.2, y0 + 3.4), (x0 + 4, y0 + 0.9), (11, y0 + 0.6), (17, y0 + 2), (17.4, y1 - 1.2), (9, y1 - 0.4), (x0 + 3.6, y1 - 0.8), (x0 + 0.9, y1 - 3.4)], 5)
    s.paint(inn, toon(lens, "glass"), 1.0)
    s.paint(smooth([(x0 + 1.8, y0 + 3.4), (x0 + 4.4, y0 + 1.3), (11, y0 + 1), (16.5, y0 + 2.4), (16.6, y0 + 5), (9, y0 + 4.4), (x0 + 3, y0 + 5.6)], 5), toon(shade(lens, 0.34), "glass"), 1.2)
    s.paint([(x0 + 4.6, y0 + 1.8), (x0 + 6.8, y0 + 1.6), (x0 + 4.4, y1 - 1.6), (x0 + 2.8, y1 - 2.2)], toon("ffffff", "flat"), 1.5)
    s.paint([(x0 + 8, y0 + 1.6), (x0 + 8.9, y0 + 1.6), (x0 + 6.5, y1 - 1.2), (x0 + 5.7, y1 - 1.3)], toon("ffffff", "flat"), 1.5)
    s.dot((x0 - 0.4, (y0 + y1) * 0.5), 1.7, toon("c9ced9", "metal"), 1.1)


def _face(c, skin, brow=INK):
    """An open face: nose, cheek, grin."""
    s = Shell(c, [(-3, 11), (-6, 2), (-2, -9), (6, -10), (12, -5), (12.8, 0), (15.6, 3.4), (12.8, 5.4), (12.4, 9), (7, 13.4), (1, 13.4)], 10.5, 0.5).body(toon(skin))
    s.paint(smooth([(6, 8), (9.6, 8.6), (13, 7.4), (12, 10), (8.6, 10.8)], 4), toon("7a2430", "flat"), 0.4)
    s.paint([(7.4, 8.1), (12.2, 7.9), (11.8, 9), (8, 9.1)], toon("ffffff", "flat"), 0.7)
    s.dot((4.6, 6), 1.9, toon("ff8a7a"), 0.4, 1.4)
    return s


def _pip(c, h1, h2, vis, r):
    """The kid: round open lid, huge goggles, a propeller on top (the blades spin in game)."""
    _face(c, r["skin"])
    s = Shell(c, OPEN, 13.2).body(toon(h1))
    for q in ((-7.4, -7.4, 2.7), (-10.6, 1.4, 2.2), (0.6, -11.2, 2.3), (-3.2, -2.2, 1.7), (-5.4, 5.6, 2.1)):
        s.dot(q[:2], q[2], toon(h2), 0.5)
    s.stripe([(-1, 10), (1.4, 4), (2.8, -2), (8, -4.6), (13, -6.6)], 2.0, toon(h2), 0.8)
    capsule(add(c, (0, -15)), add(c, (0, -19.6)), 1.5, 1.1, 0, toon("ff4d4d"), P)
    _goggles(c, "7be0ff", "ff4d4d", "ff4d4d", 8.6, -1.4, s, 1.05)


def _rocco(c, h1, h2, vis, r):
    """The bad boy: black and red, flames down the side, a row of spikes."""
    for i in range(5):
        a = math.radians(-150 + i * 22)
        b = (math.cos(a) * 13.4, math.sin(a) * 13.6 - 1)
        n = (math.cos(a - 0.22), math.sin(a - 0.22))
        t = (-n[1], n[0])
        ln = 8.4 - abs(i - 1.6) * 0.9
        extrude(_at(c, [(b[0] - t[0] * 2.7, b[1] - t[1] * 2.7), (b[0] + n[0] * ln, b[1] + n[1] * ln), (b[0] + t[0] * 2.7, b[1] + t[1] * 2.7)]),
                0, 5, toon("ffb000"), P, bevel=0.9)
    s = Shell(c, MX, 13).body(toon("262a36"))
    s.paint(_flame(5, 1.5, 17.5, 10), toon(h1), 0.4)
    s.paint(_flame(4, 2, 12.5, 6.4), toon("ff8a1a"), 0.6)
    s.paint(_flame(3, 2.4, 7.6, 3.6), toon("ffe14d"), 0.8)
    _port(s)
    _chin(s, h1)
    _rim(s)
    _goggles(c, "ffc21a", h1, shell=None)
    _peak(c, h1, 1.6, 1)


def _kiko(c, h1, h2, vis, r):
    """The tiger: ears, stripes and a toothy chin bar."""
    for x, d in ((-3.5, 5), (-7.5, -5)):
        ear = smooth([(x - 4.6, -10), (x - 5.4, -18.5), (x - 2, -22.4), (x + 3, -19.6), (x + 5, -12.4)], 5)
        extrude(_at(c, ear), d, 5, toon(h2), P, bevel=1.4)
        if d < 0:
            extrude(_at(c, smooth([(x - 2.8, -12), (x - 3.2, -17.4), (x - 1.4, -19.4), (x + 1.4, -17.6), (x + 2.6, -13)], 5)), d - 2.8, 0.6, toon("ffb7a8"), P, bevel=0, outline=False)
    s = Shell(c, MX, 13).body(toon(h2))
    s.paint(smooth([(-16, 6), (-8, 4), (0, 5), (6, 3), (20, 4), (20, 16), (-8, 16)], 5), toon("fff6e8"), 0.35)
    for path in (((-14.8, -4), (-10, -4.6), (-6, -3)), ((-13.8, 1), (-9.6, 0.8), (-6.4, 2)), ((-9, -14), (-7.6, -10.4), (-5, -8)),
                 ((-3, -16.4), (-2.4, -12.4), (-0.6, -9.6)), ((3, -16.4), (3, -13), (4, -10.4)), ((-13, 6.4), (-9, 5.6), (-6.4, 6.4))):
        s.stripe(list(path), 3.1, toon(INK), 0.6, True, True)
    _port(s)
    s.paint(smooth([(9.6, 5.6), (19, 4.6), (19, 10.6), (10.6, 11)], 4), toon("7a2430", "flat"), 0.6)
    for i in range(3):
        s.paint([(10.6 + i * 2.7, 5.2), (13 + i * 2.7, 4.9), (11.9 + i * 2.6, 8)], toon("ffffff", "flat"), 0.9)
        s.paint([(11.2 + i * 2.5, 11.3), (13.4 + i * 2.5, 11.1), (12.4 + i * 2.4, 8.8)], toon("ffffff", "flat"), 0.9)
    _goggles(c, vis, "ffffff", shell=s)


def _nova(c, h1, h2, vis, r):
    """The future: stretched aero shell, tail fin, one glowing visor (a scan line runs across it in game)."""
    fin = smooth([(-4, -13), (-12, -19), (-23, -20.5), (-19, -13.5), (-13, -7)], 5)
    extrude(_at(c, fin), 0, 3.4, toon(h2), P, bevel=0.9)
    s = Shell(c, [(-4, 13.2), (-11, 10), (-18.5, 3.4), (-17.4, -4.4), (-9, -12.6), (1, -15.4), (9.4, -12), (14.4, -5), (16.6, 2), (16.2, 8.4), (11.6, 13), (3, 14)], 13).body(toon("2f3560"))
    s.paint(smooth([(-19, 2), (-10, 3), (0, 5.6), (17, 7), (17, 15), (-8, 15)], 5), toon("e8edf7"), 0.35)
    s.stripe([(-18.6, 1), (-9, 2.2), (0, 4.8), (16.6, 6.2)], 1.5, toon(h2, "glow"), 0.7)
    s.paint([(-6.6, -12.4), (0, -13), (-3.4, -7.8), (1, -8.2), (-8.6, 1), (-6.2, -5.2), (-10.6, -4.8)], toon(h2), 0.6)
    out = smooth([(1.6, -4.6), (5, -8.6), (12, -9.6), (17.4, -5), (18, 2.4), (10, 3), (3.4, 1.8)], 5)
    s.paint(out, toon(INK, "rubber"), 0.7)
    s.paint(smooth([(3.4, -4.2), (6, -7), (12, -7.8), (16.6, -4.4), (17.4, 0.8), (10, 1.3), (4.8, 0.4)], 5), toon(vis, "glow"), 1.0)
    s.paint(smooth([(4.4, -4.6), (6.6, -6.4), (12, -7.1), (16, -4.8), (10.4, -4.2)], 5), toon("c8fdff", "flat"), 1.2)
    s.dot((-11.6, 7.6), 2.5, toon("8d95a8", "metal"), 0.7)
    s.dot((-11.6, 7.6), 1.2, toon(h2, "glow"), 1.0)
    _rim(s)


def _bruno(c, h1, h2, vis, r):
    """The old hand: leather half-shell, brass goggles, magnificent beard."""
    hair = "6b3d20"
    f = _face(c, r["skin"])
    b = Shell(c, [(-6, 9), (-5, 2), (1, 4.4), (6, 6.2), (12, 5), (15.6, 6.6), (17.4, 12), (13.6, 17), (12.4, 21.6), (6.6, 19.4), (0, 18)], 11, -1.6, (5, 11)).body(toon(hair))
    for p in (((-2, 7), (0.6, 12), (5, 16.6)), ((4, 9), (6.6, 14), (10.6, 18.6)), ((10, 9.4), (12, 12.6), (14, 14.4))):
        b.stripe(list(p), 1.5, toon(shade(hair, 0.2)), 0.5, True, True)
    m = Shell(add(c, (11.4, 5.4)), [(-7.4, 1), (-3, -2.4), (1.4, -1.8), (5.6, 0.4), (7.4, 3.4), (2.6, 3.2), (-2, 2.6), (-6, 3.4)], 3, -10, (0, 0.6)).body(toon(shade(hair, 0.14)))
    s = Shell(c, OPEN, 13).body(toon(h2))
    s.paint(smooth([(-9.4, -13.6), (-3, -9.6), (6, -10.4), (12, -13), (4, -18), (-6, -18)], 5), toon(h1), 0.4)
    s.stripe([(-13.8, -8), (-7, -9), (0, -7.6), (9, -8.2), (13.4, -9.4)], 1.0, toon(h1), 0.6)
    for x, y in ((-12.4, 3), (-10, 7.2), (-2.6, 8.6), (-0.4, 4.4), (1.4, -0.2)):
        s.dot((x, y), 0.85, toon("e6b84a", "metal"), 0.7)
    _goggles(c, "ffb43a", "3a2417", "c8923a", 8.8, -2.6, s, 1.0)


def _zed(c, h1, h2, vis, r):
    """The astronaut: big white pressure helmet, gold mirror, radio pack."""
    capsule(add(c, (-9, -11)), add(c, (-12.6, -22)), 1.0, 0.8, 3, toon("8d95a8", "metal"), P)
    sphere(add(c, (-12.8, -22.8)), 2.4, 3, toon("ff4d4d"), P)
    s = Shell(c, [(-4, 14.6), (-12, 11), (-16.4, 2), (-15, -8.4), (-7.6, -15.6), (2, -17.2), (11, -14.4), (17, -7), (18.2, 2), (15.4, 10), (8, 14.8)], 14.6).body(toon(h1))
    s.stripe([(-9, -15.4), (-10.6, -7), (-10.8, 2), (-8.4, 13)], 3.4, toon(h2), 0.4)
    ring = smooth([(-2, -9), (6, -13.6), (15.6, -10), (20, -2), (18.4, 6.4), (10, 10), (1, 8), (-3.8, 0)], 6)
    s.paint(ring, toon("aeb5c2", "metal"), 0.6)
    s.paint(smooth([(0, -7.6), (6.6, -11.4), (14.8, -8.4), (19, -1.8), (17.4, 5), (10, 8), (2.4, 6.2), (-1.6, 0)], 6), toon("e79a1e", "glass"), 1.0)
    s.paint(smooth([(0.8, -6.6), (6.8, -10.4), (14, -7.8), (17.6, -2.6), (9, -3.2), (2, -0.6)], 6), toon("ffd977", "glass"), 1.2)
    s.paint(smooth([(3, -5.6), (6.4, -8.4), (8.2, -7.8), (5.2, -3.4), (3.4, -1.8)], 5), toon("ffffff", "flat"), 1.5)
    s.dot((13.6, 3.4), 1.5, toon("fff2c4", "flat"), 1.5)
    s.dot((-6.4, 1.4), 3.6, toon("5b6274", "rubber"), 0.9)
    s.dot((-6.4, 1.4), 2.0, toon(h2), 1.3)
    torus(add(c, (1, 14.2)), 9.6, 1.9, 0, toon("aeb5c2", "metal"), P, axis=(0, 0, 1), major=36, minor=8)


# ------------------------------------------------------------------------ the characters
def build(kind, hd, r):
    c = (hd.x, hd.y)
    {"skull": _skull, "pumpkin": _pumpkin, "alien": _alien, "robot": _robot, "ninja": _ninja, "jolly": _jolly,
     "chicken": _chicken, "knight": _knight}[kind](c, r)


def _skull(c, r):
    bone, dark = toon("f6f1e2"), toon(INK, "flat")
    jaw = Shell(c, [(-1, 8), (3, 6), (12, 7), (14.6, 10), (13.4, 15.6), (6, 17), (0, 14)], 8, 0.5, (6.6, 11.4)).body(toon("e6dfca"))
    s = Shell(c, [(-7, 9), (-12.6, 5.6), (-14.8, -2.4), (-11.8, -11), (-3, -15.4), (6, -14.4), (12.6, -8.6), (13.6, -2), (15.4, 2.4), (14, 9.6), (5, 10.4), (1.6, 7.6)], 12.6).body(bone)
    s.paint(smooth([(-1.6, 6.4), (2, 3.6), (4.8, 6.4), (3, 9.6), (-1.6, 9)], 5), toon("cfc6ad"), 0.4)
    s.paint(smooth([(1, -2.4), (3.6, -5.4), (7.6, -4.8), (8.8, -1.2), (6.6, 2.4), (2.6, 2)], 6), dark, 0.5)
    s.paint(smooth([(10.4, -4.4), (13.6, -4), (14.6, -0.6), (12.6, 1.8), (10.4, 0.6)], 6), dark, 0.5)
    s.paint(smooth([(9.4, 2.4), (11.2, 5.4), (8, 5.6)], 4), dark, 0.5)
    s.stripe([(-0.4, -5.4), (4, -7.6), (9, -5.8)], 1.7, toon("cfc6ad"), 0.6)
    for i in range(5):
        s.stripe([(4.4 + i * 2.1, 7.2), (4.5 + i * 2.1, 11)], 0.75, dark, 0.7, False)
        jaw.stripe([(4 + i * 2.1, 10), (4 + i * 2, 13)], 0.75, dark, 0.7, False)
    s.stripe([(-6, -15), (-4.4, -10.8), (-6.4, -8.4), (-4, -5)], 0.95, dark, 0.6, False)
    s.stripe([(-4.6, -10.6), (-2, -9.4)], 0.8, dark, 0.6, False)


def _pumpkin(c, r):
    for x, w, d, col in ((-10, 5.6, 2, "d9640a"), (10.4, 5.8, 1.5, "e8730f"), (-5.8, 7.4, 0.5, "f07f12"), (6, 7.6, 0, "f98a18")):
        Shell(add(c, (x, 0.6)), [(-w, 0), (-w * 0.7, -9.4), (0, -12), (w * 0.7, -9.4), (w, 0), (w * 0.7, 10), (0, 12.6), (-w * 0.7, 10)], 10.6, d, (0, 0)).body(toon(col))
    s = Shell(add(c, (0.6, 0.4)), [(-8, 0), (-5.6, -10.4), (0, -13), (5.6, -10.4), (8, 0), (5.6, 11), (0, 13.6), (-5.6, 11)], 12.4, -0.6, (0, 0)).body(toon("ff951f"))
    face = Shell(c, [(-15, 0), (-9, -11), (2, -13), (12, -10), (16, 0), (12, 11), (1, 13.6), (-9, 11)], 13.4, -0.4, (0, 0))
    glow, deep = toon("ffe45a", "flat"), toon("7a2a00", "flat")
    for pts in ([(-1.6, -1), (0, -7.6), (6.2, -2)], [(8.6, -2), (13.4, -7), (14, -0.8)], [(6.4, 0.4), (8.4, 3.2), (5, 3.2)]):
        face.paint([(x - 0.5, y - 0.6) for x, y in pts], deep, 0.5)
        mx, my = sum(p[0] for p in pts) / 3, sum(p[1] for p in pts) / 3
        face.paint([(mx + (x - mx) * 0.72, my + (y - my) * 0.72) for x, y in pts], glow, 0.9)
    mouth = [(-4, 4.4), (-0.6, 6), (1, 4.8), (3, 6.8), (6, 7.2), (8, 5.4), (10, 6.6), (14.4, 3.4), (12.6, 8.6), (9.6, 10.4), (8, 8.8), (5.6, 11), (2.4, 10.6), (1, 8.8), (-1.4, 8.6)]
    face.paint(mouth, deep, 0.5)
    face.paint([(5.4 + (x - 5.4) * 0.84, 7.2 + (y - 7.2) * 0.68) for x, y in mouth], glow, 0.9)
    extrude(_at(c, smooth([(-3.4, -11), (-3.6, -16), (-8.6, -20.4), (-6, -22.6), (0.6, -18.6), (3.6, -11)], 5)), 0, 6, toon("4b8f3f"), P, bevel=1.6)
    leaf = smooth([(2, -12.6), (7, -17.4), (14, -16.4), (12, -12.4), (6.6, -11)], 5)
    extrude(_at(c, leaf), -4, 2.6, toon("62b04f"), P, bevel=0.9)


def _alien(c, r):
    for a, k, b in (((-5, -12), (-10, -19), (-8.6, -25)), ((5, -13), (9, -20), (6.4, -26))):
        capsule(add(c, a), add(c, k), 1.2, 1.0, 2, toon("4fa838"), P)
        capsule(add(c, k), add(c, b), 1.0, 0.9, 2, toon("4fa838"), P)
        sphere(add(c, b), 3.4, 2, toon("f4ff7a", "glass"), P)
    s = Shell(c, [(1, 15), (-5, 10.6), (-13, 3.4), (-15.4, -5), (-10.4, -13.4), (0, -16), (10, -13.4), (15.6, -5.4), (14, 3), (9.4, 11), (6, 14.6)], 12.6).body(toon("7ed957"))
    for p, q in (((-9.6, -6.6), 1.9), ((-11.6, -1.8), 1.2), ((-6.4, -10.8), 1.3)):
        s.dot(p, q, toon("5fbd3d"), 0.4)
    for p, a, b, t in (((3.4, -1), 6.2, 4.0, 0.62), ((12.4, -1), 3.4, 4.0, -0.5)):
        s.dot(p, a, toon("2c5a1c"), 0.4, b, t)
        s.dot(p, a - 0.8, toon("14141c", "glass"), 0.8, b - 0.8, t)
    s.dot((1.8, -3.2), 1.6, toon("ffffff", "flat"), 1.3)
    s.dot((5.2, 1.4), 0.8, toon("9fe8ff", "flat"), 1.3)
    s.dot((12, -3), 1.0, toon("ffffff", "flat"), 1.3)
    s.stripe([(4.4, 8.4), (7.4, 9.8), (11, 8)], 1.2, toon("23521a", "flat"), 0.7)
    s.dot((8.8, 5), 0.5, toon("23521a", "flat"), 0.7)


def _robot(c, r):
    steel = toon("c3ccd8", "metal")
    capsule(add(c, (0, -13)), add(c, (0, -20)), 1.4, 1.2, 0, toon("6b7280", "metal"), P)
    s = Shell(c, [(-12, 8), (-14.2, 0), (-13, -10), (-8, -14.4), (0, -15), (9, -14), (14, -9), (14.8, 0), (13, 8), (0, 9)], 13, 0, (0, -3), 4.5).body(steel)
    j = Shell(c, [(-8, 7), (-7, 14), (1, 15.4), (12, 14.4), (14.4, 7), (3, 6)], 10.5, 0, (3, 10.6), 4).body(toon("8b95a5", "metal"))
    s.stripe([(-13.6, -8.6), (0, -9.6), (14, -8.4)], 1.0, toon("7c8696", "flat"), 0.5)
    s.paint(smooth([(-3, -5.6), (3, -7), (15, -6.4), (16, 2.4), (3, 3.4), (-3, 2.2)], 4), toon("1a1f2c", "rubber"), 0.6)
    s.paint(smooth([(-1.4, -4.2), (3, -5.4), (14.4, -4.8), (15, 1), (3, 1.8), (-1.4, 0.8)], 4), toon("0b6d86", "glass"), 0.9)
    s.paint([(2, -3.8), (6, -4), (6, 0.4), (2, 0.2)], toon("00f0ff", "flat"), 1.3)
    s.paint([(9.6, -4), (13, -3.8), (13, 0.2), (9.6, 0.4)], toon("00f0ff", "flat"), 1.3)
    s.dot((-8.6, -0.6), 4.0, toon("5b6274", "metal"), 0.7)
    s.dot((-8.6, -0.6), 2.3, toon("ffb000"), 1.1)
    for i in range(5):
        j.stripe([(0.4 + i * 2.7, 8.6), (0.4 + i * 2.6, 13)], 1.3, toon("1a1f2c", "flat"), 0.6, False)
    for p in ((-10.6, -10), (10.6, -11), (-10, 5.6)):
        s.dot(p, 0.9, toon("eef3f9", "metal"), 0.7)


def _ninja(c, r):
    hood, red = toon("2b2e3a"), toon("ff3b30")
    capsule(add(c, (-12.4, -3)), add(c, (-15.4, -2.4)), 3.0, 2.2, -2, red, P)
    s = Shell(c, [(-5, 13.4), (-12, 8.6), (-14.4, 0), (-12.8, -8.6), (-6.4, -14.2), (2, -15.2), (9.4, -12.2), (13.4, -6), (14.6, 1), (15.6, 4), (13.2, 9), (9.6, 13), (2, 14.2)], 12.8).body(hood)
    s.paint(smooth([(0.6, -4.6), (7, -5.8), (15, -5.4), (15.4, 1.6), (8, 2.8), (1.6, 1.8)], 5), toon(r["skin"]), 0.4)
    s.paint(smooth([(1.6, 1.8), (8, 0.8), (15.6, 0.4), (17, 5), (14, 11), (5, 12.6), (-1, 9)], 5), toon("363a49"), 0.6)
    for p in (((4, 4.8), (9, 5.6), (15, 3.6)), ((2.4, 8.4), (8, 9), (13.6, 6.8))):
        s.stripe(list(p), 0.9, toon("1c1e27", "flat"), 0.9)
    for x, w in ((4.8, 2.5), (11.6, 2.1)):
        s.dot((x, -1.4), w, toon("ffffff", "flat"), 0.8, 1.8)
        s.dot((x + 0.8, -1.2), 1.15, toon(INK, "flat"), 1.1)
    s.stripe([(2, -5), (7.6, -2.9)], 1.7, toon(INK, "flat"), 1.3, False)
    s.stripe([(14.6, -5), (10, -3)], 1.6, toon(INK, "flat"), 1.3, False)
    s.stripe([(-14, -3.4), (-6, -6.8), (4, -8.2), (13.4, -7.6)], 4.4, red, 0.7)
    s.paint(smooth([(2, -11), (11.6, -10.6), (12, -5.6), (2.4, -5.8)], 3), toon("c3ccd8", "metal"), 1.1)
    s.stripe([(5, -8.2), (7.4, -9.6), (9, -7.8), (7, -6.8)], 0.9, toon("5b6274", "flat"), 1.5)


def _jolly(c, r):
    white, red = toon("ffffff"), toon("e63946")
    f = Shell(c, [(-4, 11), (-10.6, 5), (-11, -5), (-4, -10), (6, -10.4), (12.4, -6), (13, 0), (12, 8), (5, 13)], 11).body(toon(r["skin"]))
    b = Shell(c, [(-9, 2), (-3.6, 4.4), (2, 6.6), (8, 6), (13.6, 4.4), (17.4, 8.6), (16.4, 15), (11, 20.6), (3, 21.4), (-5, 17.4), (-10.6, 10)], 11.6, -1, (3.6, 12)).body(white)
    for p in (((-6, 7), (-3.6, 12), (0.6, 15.6)), ((0.6, 9.6), (3, 14), (7.6, 17.6)), ((8.6, 9.4), (10.6, 13), (13.6, 14))):
        b.stripe(list(p), 1.3, toon("c9d6e6"), 0.5, True, True)
    Shell(add(c, (11, 4.4)), [(-8.4, 2.6), (-4, -1.8), (0.4, -0.8), (5.4, -1), (8.2, 2.8), (2.6, 3.4), (-3, 3.4)], 3, -10.4, (0, 1)).body(white)
    sphere(add(c, (13, 1.4)), 2.7, -8, toon("ff8a7a"), P)
    f.dot((2.2, 1.4), 2.2, toon("ff9d8c"), 0.5, 1.6)
    for x in (5.2, 10.6):
        f.dot((x, -2.4), 1.35, toon(INK, "flat"), 0.7, 1.7)
        f.dot((x + 0.4, -3.1), 0.45, toon("ffffff", "flat"), 1.0)
        f.stripe([(x - 2.2, -5.6), (x, -6.6), (x + 2.2, -5.8)], 1.5, white, 0.8)
    # the hat folds over, so it is built from two overlapping pieces that can each see their middle
    Shell(c, [(-13.4, -6.6), (-13, -15), (-8, -23), (-1, -24.4), (6, -19), (12, -8)], 11, 0.4, (-1, -14)).body(red)
    Shell(c, [(-1, -24.4), (4, -20), (-4, -17.6), (-13, -18.4), (-19.6, -13), (-22.8, -14.4), (-20, -21.6), (-11, -26)], 5.4, -1.6, (-9.6, -21.4)).body(toon("d42f3d"))
    sphere(add(c, (-21.4, -11.6)), 3.9, -3, white, P)
    for i in range(6):
        sphere(add(c, (-12.6 + i * 4.9, -7.8 - math.sin(i / 5 * math.pi) * 1.7)), 3.5, -11.5, white, P, segs=20)


def _chicken(c, r):
    white, red = toon("fffdf6"), toon("e63946")
    for x, y, q in ((-5.4, -15.4, 3.7), (0.4, -18, 4.5), (6, -15.6, 3.9)):
        Shell(add(c, (x, y)), [(-q * 0.8, 3.6), (-q, -1), (-q * 0.3, -q * 1.1), (q * 0.9, -q * 0.8), (q, 1.6), (q * 0.6, 4)], 3, 1, (0, 0)).body(red)
    for i in range(3):
        extrude(_at(c, smooth([(-8, 1 + i * 4), (-15.6 - i, 0.6 + i * 4.6), (-19 - i * 0.6, 5.4 + i * 4.4), (-12, 6.6 + i * 3.6), (-6, 7 + i * 3)], 5)), 2 - i * 2, 7, toon(shade("fffdf6", -0.06 * (2 - i))), P, bevel=1.8)
    s = Shell(c, [(-6, 14.6), (-11.6, 8), (-13.4, 0), (-11.4, -8.4), (-5, -13.4), (3, -14.2), (10, -10.4), (13, -3), (11.4, 4), (9, 10), (5, 15)], 12.2).body(white)
    for q in ((13.6, 7.6, 2.5, 3.8), (10, 8.6, 2.2, 3.4)):
        sphere(add(c, q[:2]), q[2], -5, red, P, scale=(1, 0.7, q[3] / q[2]), segs=18)
    extrude(_at(c, smooth([(8.4, 0.6), (15, 1.6), (20, 3.6), (14, 5.6), (8.6, 5)], 5)), -4, 7, toon("f08a00"), P, bevel=1.4)
    extrude(_at(c, smooth([(7.6, -3.6), (14.6, -4), (24, 1.4), (24.6, 3.4), (15, 2.4), (7.8, 2)], 5)), -4.6, 8.4, toon("ffb81f"), P, bevel=1.7)
    s.dot((4.8, -4.4), 3.7, toon("ffffff", "flat"), 0.5, 4.1)
    s.dot((5.9, -3.8), 2.1, toon(INK, "flat"), 0.9, 2.5)
    s.dot((6.7, -5), 0.8, toon("ffffff", "flat"), 1.3)
    s.stripe([(0.6, -9.8), (4.6, -9.2), (8.6, -7)], 1.8, toon(INK, "flat"), 1.0)
    s.dot((1.4, 2.6), 2.1, toon("ffc7b8"), 0.5, 1.5)
    for p in (((-9, 2), (-7, 4.6), (-4.6, 4.8)), ((-8, 7), (-5.8, 9.4), (-3, 9.4))):
        s.stripe(list(p), 0.9, toon("d9d2c0", "flat"), 0.6)


def _knight(c, r):
    steel, brass, dark = toon("c6cedb", "metal"), toon("f0b83a", "metal"), toon(INK, "flat")
    # a proper plume: three feathers sweeping back
    for i, (dx, dy, col) in enumerate(((4, 5, "a81f2c"), (1.6, 2.4, "c92c3a"), (0, 0, "f0404f"))):
        pl = smooth([(-1 + dx, -14 + dy * 0.2), (-3 + dx, -21 + dy), (-10 + dx, -27 + dy), (-20 + dx, -27.4 + dy), (-29 + dx, -21 + dy), (-32 + dx, -11 + dy), (-26 + dx, -14.6 + dy), (-19 + dx, -16 + dy), (-11 + dx, -15 + dy), (-6 + dx, -11)], 5)
        extrude(_at(c, pl), 3 - i * 2.4, 5, toon(col), P, bevel=1.8)
    s = Shell(c, [(-6, 14), (-12, 9.6), (-13.8, 0), (-12.4, -9), (-6, -14.6), (2, -16), (9, -13), (12.6, -6.6), (13, 2), (11, 10), (4, 14.6)], 13).body(steel)
    s.stripe([(-13.4, -3), (-10, -10.6), (-3, -15), (4, -15.4), (10, -11.6)], 2.4, brass, 0.6)
    v = Shell(c, [(-3.4, -4.6), (0, -8.2), (8, -9.4), (14, -6.8), (20.4, 0.6), (17, 8), (10, 13), (2, 12), (-2.6, 5)], 13.8, -0.4, (6.6, 1.4), 2.4).body(toon("aeb8c8", "metal"))
    v.stripe([(1.6, -4), (8, -4.8), (16, -3.4)], 2.2, dark, 0.6)
    v.stripe([(-2.4, -0.4), (6, -1.6), (20, 0.2)], 1.0, brass, 0.6)
    for i in range(4):
        v.stripe([(5.4 + i * 2.8, 2.8 + abs(i - 1.5) * 0.2), (5 + i * 2.7, 7.6 - i * 0.5)], 1.25, dark, 0.7, False)
    disc(add(c, (-2.2, -1.2)), 3.0, -13.6, 1.4, brass, P, segs=20)
    for p in ((-10.4, 4), (-9.4, 8.4), (-10.6, -3.4)):
        s.dot(p, 0.95, toon("f3f6fb", "metal"), 0.7)
    s.stripe([(-12.6, 10.2), (-6, 12.8), (4, 13.6), (11.4, 10.6)], 2.4, brass, 0.6)
