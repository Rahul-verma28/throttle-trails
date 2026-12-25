"""Moulded shells: a smooth outline blown up into a rounded solid, with paint that follows the surface.

Shell(c, ctrl, depth) takes a few control points around the outline (offsets from c, y down) and gives a
closed, smooth body. .paint(polygon) and .stripe(path) lay colour ON that surface, so graphics catch the
light like real paint instead of floating in front of a ball.
"""
import math
import bmesh
from mathutils import Vector
from tt_common import G, _obj_from_bm


def smooth(ctrl, n=8, closed=True):
    """Catmull-Rom through the control points."""
    out, m = [], len(ctrl)
    segs = m if closed else m - 1
    for i in range(segs):
        if closed:
            p0, p1, p2, p3 = (ctrl[(i + k - 1) % m] for k in range(4))
        else:
            p0, p1, p2, p3 = (ctrl[min(max(i + k - 1, 0), m - 1)] for k in range(4))
        for j in range(n):
            t = j / n
            out.append(tuple(0.5 * ((2 * p1[a]) + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t ** 3) for a in (0, 1)))
    if not closed:
        out.append(tuple(ctrl[-1]))
    return out


class Shell:
    def __init__(self, c, ctrl, depth, d=0.0, mid=(0.0, -1.0), full=2.3, part="head"):
        """depth: half thickness. d: centre depth (negative = nearer the camera). mid: a point inside the
        outline that can see all of it. full: 2 = ball-like, higher = flatter sides."""
        self.c, self.depth, self.d, self.mid, self.full, self.part = c, depth, d, mid, full, part
        self.rim = smooth(ctrl, 8)
        pol = sorted((math.atan2(y - mid[1], x - mid[0]), math.hypot(x - mid[0], y - mid[1])) for x, y in self.rim)
        self.pol = [(pol[-1][0] - 2 * math.pi, pol[-1][1])] + pol + [(pol[0][0] + 2 * math.pi, pol[0][1])]

    def radius(self, a):
        for (a0, r0), (a1, r1) in zip(self.pol, self.pol[1:]):
            if a0 <= a <= a1:
                return r0 + (r1 - r0) * ((a - a0) / max(a1 - a0, 1e-9))
        return self.pol[0][1]

    def front(self, x, y, lift=0.0):
        """Point on the camera side of the surface above (x, y); pulled in if it falls outside."""
        dx, dy = x - self.mid[0], y - self.mid[1]
        r = math.hypot(dx, dy)
        q = r / max(self.radius(math.atan2(dy, dx)), 1e-6)
        if q > 0.985:
            dx, dy, q = dx * 0.985 / q, dy * 0.985 / q, 0.985
        z = self.depth * (1 - q ** self.full) ** (1 / self.full)
        return G(self.c[0] + self.mid[0] + dx, self.c[1] + self.mid[1] + dy, self.d - z - lift)

    def body(self, mat, outline=True, rings=16):
        bm = bmesh.new()
        n = len(self.rim)
        rows = []
        for side in (-1, 1):
            for k in range(1, rings + (1 if side < 0 else 0)):
                q = math.sin(math.pi * 0.5 * k / rings)
                z = self.depth * max(0.0, 1 - q ** self.full) ** (1 / self.full)
                rows.append((side, k, [bm.verts.new(G(self.c[0] + self.mid[0] + (x - self.mid[0]) * q,
                                                       self.c[1] + self.mid[1] + (y - self.mid[1]) * q, self.d + side * z)) for x, y in self.rim]))
        f = [r[2] for r in rows if r[0] < 0]
        b = [r[2] for r in rows if r[0] > 0]
        loops = f + b[::-1]
        for r0, r1 in zip(loops, loops[1:]):
            for i in range(n):
                bm.faces.new([r0[i], r0[(i + 1) % n], r1[(i + 1) % n], r1[i]])
        for row, z in ((loops[0], -self.depth), (loops[-1], self.depth)):
            top = bm.verts.new(G(self.c[0] + self.mid[0], self.c[1] + self.mid[1], self.d + z))
            for i in range(n):
                bm.faces.new([top, row[i], row[(i + 1) % n]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        _obj_from_bm(bm, "shell", mat, self.part, outline, True, 0, 80)
        return self

    def paint(self, pts, mat, lift=0.35, grain=1.3):
        bm = bmesh.new()
        bm.faces.new([bm.verts.new((x, 0, -y)) for x, y in pts])
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for _ in range(7):
            long = [e for e in bm.edges if e.calc_length() > grain]
            if not long:
                break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
            bmesh.ops.triangulate(bm, faces=bm.faces)
        for v in bm.verts:
            v.co = self.front(v.co.x, -v.co.z, lift)
        bm.normal_update()
        for f in bm.faces:
            if f.normal.y > 0:
                f.normal_flip()
        _obj_from_bm(bm, "paint", mat, self.part, False, True, 0, 80)
        return self

    def stripe(self, path, w, mat, lift=0.5, curve=True, taper=False):
        """A painted band along a path. taper: narrows to a point at the far end."""
        p = smooth(path, 6, closed=False) if curve and len(path) > 2 else path
        L, R = [], []
        for i, q in enumerate(p):
            a, b = Vector(p[max(i - 1, 0)]), Vector(p[min(i + 1, len(p) - 1)])
            t = (b - a).normalized()
            ww = w * 0.5 * ((1 - i / (len(p) - 1)) * 0.95 + 0.05 if taper else 1.0)
            L.append((q[0] - t.y * ww, q[1] + t.x * ww))
            R.append((q[0] + t.y * ww, q[1] - t.x * ww))
        return self.paint(L + R[::-1], mat, lift)

    def dot(self, p, r, mat, lift=0.5, ry=None, rot=0.0):
        ry = ry or r
        cr, sr = math.cos(rot), math.sin(rot)
        pts = []
        for i in range(22):
            a = 2 * math.pi * i / 22
            x, y = math.cos(a) * r, math.sin(a) * ry
            pts.append((p[0] + x * cr - y * sr, p[1] + x * sr + y * cr))
        return self.paint(pts, mat, lift)
