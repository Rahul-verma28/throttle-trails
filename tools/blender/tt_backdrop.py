"""Rendered parallax backdrop layers (4 per world) for scripts/game/backdrop.gd.

Each layer is a seamless horizontal strip W game units wide: anything that crosses the
left/right edge is built a second time one W over, so the strip tiles. Layers use the
world palette from rig.json (the same far-to-near colours as the classic silhouettes),
soft cel bands lit from the world's sun side, and thin outlines on the nearest layer only.
The game still draws its haze gradient on top, so far layers melt into the horizon.
"""
import math
import random
import bpy
import bmesh
from mathutils import Vector
import tt_common
from tt_common import G, hex_lin, shade, S

W = 2600.0
BASES = [150.0, 230.0, 310.0, 400.0]
PPU = [0.45, 0.55, 0.7, 0.85]
TOP = 700.0      # region reaches this far above the layer base
BOTTOM = 160.0   # and this far below


def region(layer):
    b = BASES[layer]
    return (0.0, b - TOP, W, b + BOTTOM)


_bgm = {}


def bg_mat(col, glow=False, soft=0.8, hi=1.1):
    """Soft 3-band cel material for scenery (no specular)."""
    key = (col, glow, soft, hi)
    if key in _bgm:
        return _bgm[key]
    m = bpy.data.materials.new("bg_" + col)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    emi = N.new("ShaderNodeEmission")
    L.new(emi.outputs[0], out.inputs["Surface"])
    if glow:
        emi.inputs["Color"].default_value = hex_lin(col)
        _bgm[key] = m
        return m
    dif = N.new("ShaderNodeBsdfDiffuse")
    s2r = N.new("ShaderNodeShaderToRGB")
    L.new(dif.outputs[0], s2r.inputs[0])
    ramp = N.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    cr.elements[0].color = (soft, soft, soft, 1)
    cr.elements[1].position = 0.22
    cr.elements[1].color = (1, 1, 1, 1)
    h = cr.elements.new(0.7)
    h.color = (hi, hi, hi, 1)
    L.new(s2r.outputs["Color"], ramp.inputs["Fac"])
    mul = N.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    mul.inputs[1].default_value = hex_lin(col)[:3]
    L.new(ramp.outputs["Color"], mul.inputs[0])
    L.new(mul.outputs[0], emi.inputs["Color"])
    _bgm[key] = m
    return m


def flat(col):
    return bg_mat(col, glow=True)


OUTLINE = [False, False, False, True]


def _finish(bm, name, mat, layer, smooth=False, bevel=0.0):
    ob = tt_common._obj_from_bm(bm, name, mat, "L%d" % layer, outline=OUTLINE[layer], smooth=smooth, bevel=bevel)
    return ob


def _wrap(x, ext):
    """Offsets at which to build a feature centred at x with half-width ext so the strip tiles."""
    offs = [0.0]
    if x - ext < 0:
        offs.append(W)
    if x + ext > W:
        offs.append(-W)
    return offs


def prism(pts, d, depth, mat, layer, bevel=0.0, smooth=False, taper=0.0):
    """Extrude a 2D outline (game coords) toward the camera from depth d (d = distance behind).
    taper > 0 shrinks the front face toward the base centre so the sloped sides catch the light."""
    bm = bmesh.new()
    vs = [bm.verts.new(G(x, y, d)) for x, y in pts]
    f = bm.faces.new(vs)
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    nv = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=nv, vec=Vector((0, -depth * S, 0)))
    if taper > 0 and nv:
        cx = sum(v.co.x for v in nv) / len(nv)
        zb = min(v.co.z for v in nv)
        for v in nv:
            v.co.x = cx + (v.co.x - cx) * (1.0 - taper)
            v.co.z = zb + (v.co.z - zb) * (1.0 - taper * 0.6)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _finish(bm, "prism", mat, layer, smooth=smooth, bevel=bevel)


def blob(cx, cy, rx, ry, d, mat, layer, rz=None, segs=24):
    """Squashed half-sphere hill sitting with its centre at (cx, cy)."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=12, radius=1.0)
    rz = rz if rz is not None else min(rx, 160)
    for v in bm.verts:
        v.co = Vector((v.co.x * rx * S, v.co.y * rz * S, v.co.z * ry * S))
    bmesh.ops.translate(bm, verts=bm.verts, vec=G(cx, cy, d))
    return _finish(bm, "blob", mat, layer, smooth=True)


def cone(cx, by, w, h, d, mat, layer, segs=6, rot=0.0, depth=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=w * S, radius2=0.0, depth=h * S)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, 0, 0)),
                     matrix=__import__("mathutils").Matrix.Rotation(rot, 3, "Z"))
    if depth is not None:
        for v in bm.verts:
            v.co.y *= depth / w
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((0, 0, h * S * 0.5)))
    bmesh.ops.translate(bm, verts=bm.verts, vec=G(cx, by, d))
    return _finish(bm, "cone", mat, layer)


def tube(a, b, r, d, mat, layer):
    return tt_common.capsule(a, b, r, r * 0.8, d, mat, "L%d" % layer, outline=OUTLINE[layer], segs=10)


def box(x0, y0, x1, y1, d, depth, mat, layer, bevel=0.0):
    return prism([(x0, y1), (x1, y1), (x1, y0), (x0, y0)], d, depth, mat, layer, bevel=bevel)


def ground_band(layer, col):
    """Solid strip under every layer: its bottom rows are exactly the layer colour, matching
    the fill the game draws below the texture."""
    b = BASES[layer]
    box(-60, b - 20, W + 60, b + BOTTOM + 40, 60, 10, flat(col), layer)


def setup_light(sun_x, night):
    sc = bpy.context.scene
    so = sc.objects["key"]
    side = -1.0 if sun_x < 0.5 else 1.0
    to_light = Vector((0.75 * side, -0.55, 0.55)).normalized()
    so.rotation_euler = (-to_light).to_track_quat("-Z", "Y").to_euler()
    so.data.energy = math.pi * (0.9 if night else 1.0)


# ---------------------------------------------------------------------- worlds
def mesa(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    x = -100.0
    mat = bg_mat(col)
    band = flat(shade(col, -0.12))
    while x < W:
        w = rng.uniform(220, 460)
        h = rng.uniform(90, 260) * hm
        if rng.random() < 0.62:
            pts = [(x, b + 10), (x + 26, b - h + 22), (x + 42, b - h), (x + w - 42, b - h), (x + w - 26, b - h + 22), (x + w, b + 10)]
        else:
            pts = [(x, b + 10), (x + w * 0.42, b - h * 0.62), (x + w * 0.58, b - h * 0.62), (x + w, b + 10)]
        cx = x + w * 0.5
        flat_top = len(pts) == 6
        for o in _wrap(cx, w * 0.5):
            prism([(px + o, py) for px, py in pts], 20, 120, mat, layer, bevel=6, taper=0.12)
            if layer >= 1 and flat_top:  # sediment stripes across the face
                for k in range(2 + layer):
                    yy = b - h * (0.25 + 0.22 * k)
                    if yy > b - h + 30:
                        inset = 34 + w * 0.06 + (b - yy) * 0.12
                        tt_common.line_decal((x + o + inset, yy), (x + o + w - inset, yy + rng.uniform(-5, 5)),
                                             3 + layer, -101, band, "L%d" % layer)
        x += w * rng.uniform(0.75, 1.05)
    if layer >= 2:
        for k in range(8 if layer == 2 else 5):
            cx = rng.uniform(0, W)
            s = rng.uniform(0.7, 1.1) * (1.0 + (layer - 2) * 0.5)
            g = bg_mat(shade(col, -0.1))
            for o in _wrap(cx, 40 * s):
                tube((cx + o, b + 5), (cx + o, b - 90 * s), 8 * s, -110, g, layer)
                tube((cx + o, b - 40 * s), (cx + o - 26 * s, b - 40 * s), 5 * s, -110, g, layer)
                tube((cx + o - 26 * s, b - 40 * s), (cx + o - 26 * s, b - 72 * s), 5 * s, -110, g, layer)
                tube((cx + o, b - 55 * s), (cx + o + 24 * s, b - 55 * s), 5 * s, -110, g, layer)
                tube((cx + o + 24 * s, b - 55 * s), (cx + o + 24 * s, b - 82 * s), 5 * s, -110, g, layer)
    if layer == 3:
        for k in range(4):
            cx = rng.uniform(100, W - 100)
            s = rng.uniform(0.85, 1.3)
            m2 = bg_mat(col)
            for o in _wrap(cx, 60 * s):
                prism([(cx + o - 46 * s, b + 10), (cx + o - 30 * s, b - 120 * s), (cx + o - 38 * s, b - 170 * s), (cx + o - 20 * s, b - 230 * s),
                       (cx + o + 18 * s, b - 236 * s), (cx + o + 30 * s, b - 180 * s), (cx + o + 24 * s, b - 110 * s), (cx + o + 44 * s, b + 10)],
                      -60, 70, m2, layer, bevel=5)
                blob(cx + o, b - 244 * s, 46 * s, 20 * s, -95, bg_mat(shade(col, -0.12)), layer, rz=34 * s)


def islands(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    mat = bg_mat(col)
    if layer == 0:
        for k in range(9):
            cx = W * (k + rng.uniform(0, 0.6)) / 9
            for o in _wrap(cx, 220):
                blob(cx + o, b + 10, rng.uniform(160, 240), rng.uniform(50, 90), 40, mat, layer)
        return
    x = rng.uniform(0, 200)
    while x < W:
        w = rng.uniform(280, 520)
        h = rng.uniform(70, 160) * hm
        cx = x + w * 0.5
        for o in _wrap(cx, w * 0.75):
            # wide, low island humps: centre sunk below the base so only a gentle cap shows
            blob(cx + o, b + h * 0.45, w * 0.75, h * 1.3, 30, mat, layer, rz=90)
        x += w + rng.uniform(0, 220)
    if layer >= 2:
        trunk = bg_mat(shade(col, -0.18))
        leaf = bg_mat(shade(col, -0.05))
        for k in range(7):
            px = rng.uniform(0, W)
            py = b - rng.uniform(40, 110)
            s = 0.8 + (layer - 2) * 0.3
            for o in _wrap(px, 120 * s):
                pts = [(px + o, py + 20), (px + o + 10 * s, py - 60 * s), (px + o + 22 * s, py - 110 * s), (px + o + 30 * s, py - 150 * s)]
                for a1, b1 in zip(pts, pts[1:]):
                    tube(a1, b1, 6 * s, -60, trunk, layer)
                top = pts[-1]
                for a in (-2.6, -2.0, -1.2, -0.5, 0.1):
                    d = (math.cos(a), math.sin(a))
                    mid = (top[0] + d[0] * 45 * s, top[1] + d[1] * 45 * s - 8 * s)
                    tip = (top[0] + d[0] * 88 * s, top[1] + d[1] * 88 * s + 20 * s)
                    n = (-d[1], d[0])
                    prism([top, (mid[0] + n[0] * 9 * s, mid[1] + n[1] * 9 * s), tip, (mid[0] - n[0] * 5 * s, mid[1] - n[1] * 5 * s)],
                          -64, 6, leaf, layer)


def peaks(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    snow = bg_mat("ffffff", soft=0.86)
    x = -60.0
    while x < W:
        w = rng.uniform(220, 440)
        h = rng.uniform(170, 380) * hm
        cx = x + w * 0.5
        rot = rng.uniform(0, math.pi)
        segs = rng.choice([5, 6, 7])
        for o in _wrap(cx, w * 0.6):
            cone(cx + o, b + 20, w * 0.55, h + 20, 40, bg_mat(col), layer, segs=segs, rot=rot, depth=w * 0.4)
            if h > 160:
                # snow cap: the top 30 % of the same cone, a touch larger so it sits on the faces
                k = 0.32
                cone(cx + o, b + 20 - (h + 20) * (1 - k), w * 0.55 * k * 1.06, (h + 20) * k * 1.02, 38, snow, layer,
                     segs=segs, rot=rot, depth=w * 0.4 * k * 1.06)
        x += w * rng.uniform(0.55, 0.85)
    if layer == 3:
        pine = bg_mat(shade(col, -0.25))
        for k in range(10):
            px = rng.uniform(0, W)
            s = rng.uniform(0.6, 1.0)
            for o in _wrap(px, 50 * s):
                for i in range(3):
                    cone(px + o, b - 10 * s - i * 34 * s, (44 - i * 10) * s, 56 * s, -80, pine, layer, segs=8)


def spooky(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    mat = bg_mat(col)
    for k in range(7):
        cx = W * (k + rng.uniform(0, 0.5)) / 7
        for o in _wrap(cx, 320):
            blob(cx + o, b + 20, rng.uniform(260, 360), (80 + rng.uniform(0, 50)) * hm, 40, mat, layer)
    if layer >= 1:
        tc = bg_mat(shade(col, -0.2))
        for k in range(5):
            px = rng.uniform(0, W)
            s = rng.uniform(0.7, 1.2) * (0.7 + layer * 0.3)
            py = b - 60
            for o in _wrap(px, 50 * s):
                p = (px + o, py)
                tube(p, (p[0], p[1] - 120 * s), 6 * s, -70, tc, layer)
                tube((p[0], p[1] - 70 * s), (p[0] - 40 * s, p[1] - 110 * s), 3.5 * s, -72, tc, layer)
                tube((p[0], p[1] - 90 * s), (p[0] + 36 * s, p[1] - 140 * s), 3 * s, -72, tc, layer)
                tube((p[0] - 20 * s, p[1] - 92 * s), (p[0] - 30 * s, p[1] - 130 * s), 2 * s, -72, tc, layer)
    if layer == 1:
        hx = rng.uniform(300, W - 300)
        hy = b - 90
        hm2 = bg_mat(shade(col, -0.1))
        box(hx - 60, hy - 90, hx + 60, hy + 10, -40, 60, hm2, layer, bevel=2)
        prism([(hx - 76, hy - 86), (hx, hy - 162), (hx + 76, hy - 86)], -40, 64, hm2, layer)
        box(hx + 20, hy - 152, hx + 38, hy - 110, -46, 18, hm2, layer)
        for wx in (-36, 16):
            box(hx + wx, hy - 64, hx + wx + 18, hy - 44, -101, 2, flat("ffd34d"), layer)
    if layer == 3:
        stone = bg_mat(shade(col, 0.18))
        for k in range(9):
            px = rng.uniform(0, W)
            for o in _wrap(px, 30):
                prism([(px + o - 14, b + 6), (px + o - 14, b - 26), (px + o - 8, b - 36), (px + o + 8, b - 36), (px + o + 14, b - 26), (px + o + 14, b + 6)],
                      -100, 10, stone, layer, bevel=2)


def city(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    x = -40.0
    win = ["ffd27a", "8fd8ff", "ff9be8"]
    while x < W:
        w = rng.uniform(80, 190)
        h = rng.uniform(140, 420) * hm
        cx = x + w * 0.5
        tone = shade(col, rng.uniform(-0.08, 0.08))
        lit = flat(win[rng.randrange(3)] if layer >= 2 else shade(col, 0.35))
        pattern = [[rng.random() < 0.45 for _ in range(40)] for _ in range(40)]
        for o in _wrap(cx, w * 0.5 + 10):
            x0 = x + o
            box(x0, b - h, x0 + w, b + 20, 30, 70, bg_mat(tone), layer, bevel=2)
            if rng.random() < 0.4:
                box(x0 + w * 0.2, b - h - 24, x0 + w * 0.8, b - h, 35, 50, bg_mat(shade(tone, -0.1)), layer)
            yy, r = b - h + 16, 0
            while yy < b - 24:
                xx, c = x0 + 10, 0
                while xx < x0 + w - 16:
                    if pattern[r % 40][c % 40]:
                        box(xx, yy, xx + 8, yy + 11, -40.5, 0.5, lit, layer)
                    xx += 18
                    c += 1
                yy += 24
                r += 1
            if layer >= 2 and rng.random() < 0.3:
                tube((x0 + w * 0.5, b - h), (x0 + w * 0.5, b - h - 54), 2.5, 0, bg_mat(tone), layer)
                tt_common.sphere((x0 + w * 0.5, b - h - 56), 5, -6, flat("ff3fd8"), "L%d" % layer, outline=False, segs=12)
        x += w + rng.uniform(0, 24)


def craters(layer, col, rng, wd):
    b = BASES[layer]
    hm = 1.0 + layer * 0.15
    mat = bg_mat(col)
    for k in range(9):
        cx = W * (k + rng.uniform(0, 0.6)) / 9
        for o in _wrap(cx, 260):
            blob(cx + o, b + 20, rng.uniform(190, 280), (60 + rng.uniform(0, 40)) * hm, 40, mat, layer)
    rim = flat(shade(col, 0.16))
    pit = flat(shade(col, -0.2))
    for k in range(10):
        cx = rng.uniform(0, W)
        cy = b + rng.uniform(-10, 70)
        r = rng.uniform(22, 50)
        for o in _wrap(cx, r + 10):
            # crater seen from the side: a squashed dark pit with a sunlit lower lip
            ell = [(cx + o + math.cos(t) * r, cy + math.sin(t) * r * 0.32) for t in [math.tau * i / 28 for i in range(28)]]
            tt_common.decal(ell, -160, pit, "L%d" % layer)
            lip = [(cx + o + math.cos(t) * r * 1.04, cy + math.sin(t) * r * 0.4) for t in [math.pi * i / 14 for i in range(15)]]
            lip += [(cx + o + math.cos(t) * r * 0.9, cy + math.sin(t) * r * 0.22) for t in [math.pi * (14 - i) / 14 for i in range(15)]]
            tt_common.decal(lip, -161, rim, "L%d" % layer)


BUILDERS = {"mesa": mesa, "islands": islands, "peaks": peaks, "spooky": spooky, "city": city, "craters": craters}


def build(wd):
    """Build all 4 layers of world `wd` (a rig.json world entry). Returns the part list."""
    setup_light(wd["sun_x"], wd["night"])
    parts = []
    for layer in range(4):
        col = wd["layers"][layer]
        rng = random.Random(1000 + layer * 77 + sum(map(ord, wd["id"])))
        ground_band(layer, col)
        BUILDERS.get(wd["shape"], craters)(layer, col, rng, wd)
        parts.append(("L%d" % layer, region(layer), PPU[layer]))
    return parts
