"""Shared Blender helpers for the Throttle Trails part renderer.

Coordinates: everything is modelled in GAME units (x right, y DOWN, as in Godot),
converted by G(). Depth d is game units toward (-) or away from (+) the camera.
The camera looks along +Y, so the render is an exact side view of the game.
"""
import bpy
import bmesh
import math
from mathutils import Vector

S = 0.1  # blender units per game unit
OUTLINE_W = 1.35  # outline thickness in game units
OUT_COL = "17171f"


def G(x, y, d=0.0):
    return Vector((x * S, d * S, -y * S))


def hex_lin(h, mul=1.0):
    """sRGB hex -> linear RGBA tuple for Blender shader inputs."""
    h = h.lstrip("#")
    out = []
    for i in range(3):
        c = int(h[i * 2:i * 2 + 2], 16) / 255.0
        c = c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
        out.append(min(c * mul, 1.0))
    return (out[0], out[1], out[2], 1.0)


def shade(h, f):
    """Darken (f<0) or lighten (f>0) an sRGB hex colour, like Godot's darkened/lightened."""
    h = h.lstrip("#")
    c = [int(h[i * 2:i * 2 + 2], 16) / 255.0 for i in range(3)]
    if f < 0:
        c = [v * (1 + f) for v in c]
    else:
        c = [v + (1 - v) * f for v in c]
    return "%02x%02x%02x" % tuple(int(max(0, min(1, v)) * 255 + 0.5) for v in c)


def luminance(h):
    h = h.lstrip("#")
    r, g, b = [int(h[i * 2:i * 2 + 2], 16) / 255.0 for i in range(3)]
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


# --------------------------------------------------------------------------- scene
def reset_scene(region, ppu):
    """Empty scene, side-on orthographic camera framing `region` = (x0, y0, x1, y1)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.resolution_percentage = 100
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    x0, y0, x1, y1 = region
    w, h = x1 - x0, y1 - y0
    sc.render.resolution_x = int(round(w * ppu))
    sc.render.resolution_y = int(round(h * ppu))
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h) * S
    cam.clip_start = 0.01
    cam.clip_end = 200
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = G((x0 + x1) * 0.5, (y0 + y1) * 0.5, -400)
    co.rotation_euler = (math.radians(90), 0, 0)
    sc.camera = co
    # key light from the upper-left, slightly toward the camera
    sun = bpy.data.lights.new("key", "SUN")
    sun.energy = math.pi
    sun.use_shadow = False
    so = bpy.data.objects.new("key", sun)
    sc.collection.objects.link(so)
    to_light = Vector((-0.35, -0.55, 0.75)).normalized()
    so.rotation_euler = (-to_light).to_track_quat("-Z", "Y").to_euler()
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0, 0, 0, 1)
        bg.inputs[1].default_value = 0.0
    sc.world = world
    return sc


# ----------------------------------------------------------------------- materials
_mats = {}


def toon(col, kind="paint"):
    """Cel-shaded material: 3 light bands + a hard specular glint.
    kind: paint | metal | rubber | glass | flat (unlit) | glow."""
    key = (col, kind)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("%s_%s" % (kind, col))
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    emi = N.new("ShaderNodeEmission")
    L.new(emi.outputs[0], out.inputs["Surface"])
    base = hex_lin(col)
    if kind in ("flat", "glow"):
        emi.inputs["Color"].default_value = base
        emi.inputs["Strength"].default_value = 1.0
        _mats[key] = m
        return m
    dif = N.new("ShaderNodeBsdfDiffuse")
    dif.inputs["Color"].default_value = (1, 1, 1, 1)
    s2r = N.new("ShaderNodeShaderToRGB")
    L.new(dif.outputs[0], s2r.inputs[0])
    ramp = N.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.interpolation = "CONSTANT"
    shadow = {"rubber": 0.42, "metal": 0.38}.get(kind, 0.5)
    cr.elements[0].position = 0.0
    cr.elements[0].color = (shadow, shadow, shadow, 1)
    cr.elements[1].position = 0.2
    cr.elements[1].color = (1, 1, 1, 1)
    hi = cr.elements.new(0.69)
    hl = {"rubber": 1.12, "metal": 1.35}.get(kind, 1.22)
    hi.color = (hl, hl, hl, 1)
    L.new(s2r.outputs["Color"], ramp.inputs["Fac"])
    mul = N.new("ShaderNodeVectorMath")
    mul.operation = "MULTIPLY"
    L.new(ramp.outputs["Color"], mul.inputs[0])
    mul.inputs[1].default_value = base[:3]
    last = mul.outputs[0]
    spec_amt = {"paint": 0.35, "metal": 0.75, "glass": 0.9, "rubber": 0.08}.get(kind, 0.3)
    if spec_amt > 0:
        gl = N.new("ShaderNodeBsdfGlossy")
        gl.inputs["Roughness"].default_value = 0.22 if kind != "rubber" else 0.5
        gl.inputs["Color"].default_value = (1, 1, 1, 1)
        s2 = N.new("ShaderNodeShaderToRGB")
        L.new(gl.outputs[0], s2.inputs[0])
        r2 = N.new("ShaderNodeValToRGB")
        c2 = r2.color_ramp
        c2.interpolation = "CONSTANT"
        c2.elements[0].color = (0, 0, 0, 1)
        c2.elements[1].position = 0.45
        c2.elements[1].color = (spec_amt, spec_amt, spec_amt, 1)
        L.new(s2.outputs["Color"], r2.inputs["Fac"])
        add = N.new("ShaderNodeVectorMath")
        add.operation = "ADD"
        L.new(last, add.inputs[0])
        L.new(r2.outputs["Color"], add.inputs[1])
        last = add.outputs[0]
    L.new(last, emi.inputs["Color"])
    _mats[key] = m
    return m


def outline_mat():
    if "outline" in _mats:
        return _mats["outline"]
    m = bpy.data.materials.new("outline")
    m.use_nodes = True
    N = m.node_tree.nodes
    N.clear()
    out = N.new("ShaderNodeOutputMaterial")
    emi = N.new("ShaderNodeEmission")
    emi.inputs["Color"].default_value = hex_lin(OUT_COL)
    m.node_tree.links.new(emi.outputs[0], out.inputs["Surface"])
    m.use_backface_culling = True
    _mats["outline"] = m
    return m


# --------------------------------------------------------------------- mesh helpers
def _obj_from_bm(bm, name, mat, part, outline=True, smooth=True, bevel=0.0, sharp_deg=35):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat)
    if bevel > 0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel * S
        mod.segments = 3
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(30)
        mod.harden_normals = False
    if smooth:
        try:
            me.shade_smooth()
            me.set_sharp_from_angle(angle=math.radians(sharp_deg))
        except Exception:
            for p in me.polygons:
                p.use_smooth = True
    if outline:
        me.materials.append(outline_mat())
        sol = ob.modifiers.new("outline", "SOLIDIFY")
        sol.thickness = OUTLINE_W * S
        sol.offset = 1.0
        sol.use_flip_normals = True
        sol.use_rim = False
        sol.material_offset = 1
    ob["part"] = part
    return ob


def extrude(pts, d, width, mat, part, bevel=1.5, outline=True, name="ext"):
    """Polygon in game coords, extruded through depth [d - width/2, d + width/2]."""
    bm = bmesh.new()
    vs = [bm.verts.new(G(x, y, d - width * 0.5)) for x, y in pts]
    # make the face point toward the camera (-Y)
    f = bm.faces.new(vs)
    bm.normal_update()
    if f.normal.y > 0:
        f.normal_flip()
    r = bmesh.ops.extrude_face_region(bm, geom=[f])
    moved = [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=Vector((0, width * S, 0)))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj_from_bm(bm, name, mat, part, outline, True, bevel)


def rrect(x, y, w, h, d, width, mat, part, bevel=2.5, outline=True):
    return extrude([(x, y), (x + w, y), (x + w, y + h), (x, y + h)], d, width, mat, part, bevel, outline, "box")


def capsule(a, b, ra, rb, d, mat, part, outline=True, segs=20):
    """Tapered capsule between game points a and b (radii in game units)."""
    A, B = G(a[0], a[1], d), G(b[0], b[1], d)
    axis = B - A
    ln = max(axis.length, 1e-4)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=segs, radius1=ra * S, radius2=rb * S, depth=ln)
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((0, 0, ln * 0.5)))
    for c, r in ((Vector((0, 0, 0)), ra), (Vector((0, 0, ln)), rb)):
        sp = bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=max(8, segs // 2), radius=r * S)
        bmesh.ops.translate(bm, verts=sp["verts"], vec=c)
    q = axis.normalized().to_track_quat("Z", "Y")
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, 0, 0)), matrix=q.to_matrix())
    bmesh.ops.translate(bm, verts=bm.verts, vec=A)
    return _obj_from_bm(bm, "cap", mat, part, outline, True, 0, 80)


def sphere(c, r, d, mat, part, scale=(1, 1, 1), outline=True, segs=28):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs // 2, radius=r * S)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
    bmesh.ops.translate(bm, verts=bm.verts, vec=G(c[0], c[1], d))
    return _obj_from_bm(bm, "sph", mat, part, outline, True, 0, 80)


def disc(c, r, d, depth, mat, part, outline=True, segs=32, bevel=0.6):
    """Cylinder whose axis points at the camera (a round shape seen face-on)."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r * S, radius2=r * S, depth=depth * S)
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, 0, 0)),
                     matrix=Vector((0, 1, 0)).to_track_quat("Z", "Y").to_matrix())
    bmesh.ops.translate(bm, verts=bm.verts, vec=G(c[0], c[1], d))
    return _obj_from_bm(bm, "disc", mat, part, outline, True, bevel, 40)


def torus(c, R, r, d, mat, part, outline=True, axis=(0, 1, 0), major=40, minor=12):
    """Torus; default axis faces the camera (a ring seen face-on)."""
    bm = bmesh.new()
    verts = []
    for i in range(major):
        a = 2 * math.pi * i / major
        row = []
        for j in range(minor):
            b = 2 * math.pi * j / minor
            x = (R + r * math.cos(b)) * math.cos(a)
            y = (R + r * math.cos(b)) * math.sin(a)
            z = r * math.sin(b)
            row.append(bm.verts.new(Vector((x * S, y * S, z * S))))
        verts.append(row)
    for i in range(major):
        for j in range(minor):
            bm.faces.new([verts[i][j], verts[(i + 1) % major][j], verts[(i + 1) % major][(j + 1) % minor], verts[i][(j + 1) % minor]])
    q = Vector(axis).normalized().to_track_quat("Z", "Y")
    bmesh.ops.rotate(bm, verts=bm.verts, cent=Vector((0, 0, 0)), matrix=q.to_matrix())
    bmesh.ops.translate(bm, verts=bm.verts, vec=G(c[0], c[1], d))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _obj_from_bm(bm, "torus", mat, part, outline, True, 0, 80)


def decal(pts, d, mat, part):
    """Flat painted shape facing the camera (stripes, numbers, logos). No outline."""
    return extrude(pts, d, 0.4, mat, part, bevel=0, outline=False, name="decal")


def line_decal(a, b, w, d, mat, part):
    a, b = Vector(a), Vector(b)
    t = (b - a).normalized()
    n = Vector((-t.y, t.x)) * (w * 0.5)
    pts = [a - n, b - n, b + n, a + n]
    return decal([(p.x, p.y) for p in pts], d, mat, part)


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)


def add(a, b):
    return (a[0] + b[0], a[1] + b[1])


# --------------------------------------------------------------------------- render
def set_camera(region, ppu):
    """Re-frame the side camera on region = (x0, y0, x1, y1) at ppu pixels per unit."""
    sc = bpy.context.scene
    x0, y0, x1, y1 = region
    w, h = x1 - x0, y1 - y0
    sc.render.resolution_x = int(round(w * ppu))
    sc.render.resolution_y = int(round(h * ppu))
    sc.camera.data.ortho_scale = max(w, h) * S
    sc.camera.location = G((x0 + x1) * 0.5, (y0 + y1) * 0.5, -400)


def text_mesh(body, center, size, d, mat, part, extrude_d=1.2):
    """Bold text facing the camera, centred on `center` (game coords)."""
    cu = bpy.data.curves.new("txt", "FONT")
    cu.body = body
    cu.size = size * S
    cu.extrude = extrude_d * S * 0.5
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    try:
        cu.offset = 0.03
    except Exception:
        pass
    ob = bpy.data.objects.new("txt", cu)
    bpy.context.scene.collection.objects.link(ob)
    ob.rotation_euler = (math.radians(90), 0, 0)
    ob.location = G(center[0], center[1], d)
    cu.materials.append(mat)
    ob["part"] = part
    return ob


def render_parts(out_dir, parts, prefix=""):
    """Render each named part on its own (others hidden) to out_dir/<part>.png."""
    import os
    os.makedirs(out_dir, exist_ok=True)
    obs = [o for o in bpy.context.scene.objects if "part" in o.keys()]
    for p in parts:
        if isinstance(p, tuple):  # (name, region, ppu): own framing per part
            p, region, ppu = p
            set_camera(region, ppu)
        for o in obs:
            o.hide_render = o["part"] != p
        bpy.context.scene.render.filepath = os.path.join(out_dir, prefix + p + ".png")
        bpy.ops.render.render(write_still=True)
        print("RENDERED", p)
