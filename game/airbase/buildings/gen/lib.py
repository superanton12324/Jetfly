# Mesh kit for the buildings. Works in Godot axes (x east, y up, z south, metres), faces are counter-clockwise from outside.
# Every corner gets baked sky exposure and baked lamp light, so the game needs few real lights.
import bpy
import math
import os
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

UP = V((0, 1, 0))
PANEL, ROUGH, CORR, SAND, ROOF, FELT, PAINT, BRICK, GRASS, EPOXY, LINER, SLATS, GALV, GRAVEL, PAVE, PLASTER = range(16)
LAMP, RED, TUBE, GLASS, FLAT = 16, 17, 18, 19, 20


def hexc(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(layer, h):
    return (layer, hexc(h))


DIRS = []
for _i in range(80):   # cosine weighted
    _r = math.sqrt((_i + 0.5) / 80); _a = _i * 2.399963
    DIRS.append((_r * math.cos(_a), _r * math.sin(_a), math.sqrt(1 - _r * _r)))


class Model:
    def __init__(self, name):
        self.name = name
        self.faces = []      # (points, normals, uvs, samples, colour, layer, detail)
        self.occ_v, self.occ_f = [], []
        self.lamps = []
        self.solids = []     # collision boxes: centre, size, yaw in degrees
        self.detail = False  # small parts, hidden far away
        self.indoor = False
        self.grid = 4.0
        self.bounce = 0.0    # light that has bounced around indoors
        self.extra = {}
        self.xf = None       # optional placement, Matrix
        self.clear = False   # see-through glass, kept as its own mesh

    # --- basic faces ---
    def quad(self, p, m, nrm=None, uv=None, grid=None):
        """p: 3 or 4 corners. nrm: one normal per corner. uv: metres, taken from the plane if missing."""
        p = [V(q) for q in p]
        n = (p[1] - p[0]).cross(p[-1] - p[0])
        if n.length < 1e-9:
            n = (p[2] - p[1]).cross(p[0] - p[1])
        if n.length < 1e-9:
            return
        n.normalize()
        if uv is None:
            uv = self.plane_uv(p, n)
        if self.xf:
            r = self.xf.to_3x3()
            p = [self.xf @ q for q in p]
            n = r @ n
            nrm = [r @ V(q) for q in nrm] if nrm else None
        nrm = [V(q) for q in nrm] if nrm else [n] * len(p)
        layer = m[0] + (32 if self.indoor and m[0] < 16 or self.indoor and m[0] == FLAT else 0)
        if not self.detail and not self.clear:
            b = len(self.occ_v)
            self.occ_v += p
            self.occ_f.append(list(range(b, b + len(p))))
        c = sum(p, V((0, 0, 0))) / len(p)
        sample = lambda q: q + (c - q) * min(1.0, 0.07 / max((c - q).length, 1e-6))
        if len(p) == 3 or self.detail or self.clear:
            self.faces.append((p, nrm, uv, [sample(q) for q in p], m[1], layer, "glass" if self.clear else self.detail))
            return
        g = grid or self.grid
        nu = max(1, math.ceil(max((p[1] - p[0]).length, (p[2] - p[3]).length) / g - 0.01))
        nv = max(1, math.ceil(max((p[3] - p[0]).length, (p[2] - p[1]).length) / g - 0.01))
        def at(a, i, j):
            s, t = i / nu, j / nv
            return (V(a[0]) * (1 - s) + V(a[1]) * s) * (1 - t) + (V(a[3]) * (1 - s) + V(a[2]) * s) * t
        for j in range(nv):
            for i in range(nu):
                k = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                q = [at(p, *a) for a in k]
                self.faces.append((q, [at(nrm, *a).normalized() for a in k], [at(uv, *a) for a in k],
                                   [sample(x) for x in q], m[1], layer, False))

    @staticmethod
    def plane_uv(p, n):
        if abs(n.y) > 0.985:
            return [(q.x, -q.z) for q in p]
        t = UP.cross(n).normalized()
        b = n.cross(t)
        return [(q.dot(t), q.dot(b)) for q in p]

    def box(self, a, b, m, bevel=0.0, omit="b", top=None, rot=False, grid=None):
        """a, b: min and max corner. omit: letters of l r (x), b t (y), n f (z- z+)."""
        x0, y0, z0 = a; x1, y1, z1 = b
        c = [V((x, y, z)) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]   # index 4x+2y+z
        sides = dict(l=((0, 1, 3, 2), (-1, 0, 0)), r=((5, 4, 6, 7), (1, 0, 0)), b=((0, 4, 5, 1), (0, -1, 0)),
                     t=((3, 7, 6, 2), (0, 1, 0)), n=((4, 0, 2, 6), (0, 0, -1)), f=((1, 5, 7, 3), (0, 0, 1)))
        lo, hi = V(a), V(b)
        def inset(i, n):
            q = c[i].copy()
            for k in range(3):
                if n[k] == 0:
                    side = "lbn"[k] if q[k] == lo[k] else "rtf"[k]
                    if side not in omit:
                        q[k] += bevel if q[k] == lo[k] else -bevel
            return q
        for s, (ix, n) in sides.items():
            if s in omit:
                continue
            pts = [inset(i, n) for i in ix] if bevel else [c[i] for i in ix]
            uv = None
            if rot:
                uv = [(v, u) for u, v in self.plane_uv(pts, V(n))]
            self.quad(pts, (top if s == "t" and top else m), uv=uv, grid=grid)
        if not bevel:
            return
        names = list(sides)
        for i in range(6):
            for j in range(i + 1, 6):
                s, t = names[i], names[j]
                if s in omit or t in omit:
                    continue
                e = [k for k in sides[s][0] if k in sides[t][0]]
                if len(e) != 2:
                    continue
                n1, n2 = V(sides[s][1]), V(sides[t][1])
                q = [inset(e[0], n1), inset(e[1], n1), inset(e[1], n2), inset(e[0], n2)]
                nn = [n1, n1, n2, n2]
                if (q[1] - q[0]).cross(q[3] - q[0]).dot(n1 + n2) < 0:
                    q.reverse(); nn.reverse()
                self.quad(q, m, nn, grid=99)
        for i in range(8):
            ns = [sides[s][1] for s in names if i in sides[s][0]]
            if any(s in omit for s in names if i in sides[s][0]):
                continue
            q = [inset(i, n) for n in ns]
            nn = [V(n) for n in ns]
            if (q[1] - q[0]).cross(q[2] - q[0]).dot(sum(nn, V((0, 0, 0)))) < 0:
                q.reverse(); nn.reverse()
            self.quad(q, m, nn)

    def solid(self, a, b, yaw=0.0):
        self.solids.append([[(a[i] + b[i]) / 2 for i in range(3)], [abs(b[i] - a[i]) for i in range(3)], yaw])

    def block(self, a, b, m, **k):
        self.box(a, b, m, **k)
        self.solid(a, b)

    def beam(self, p, q, w, h, m, caps=False):
        """Straight bar with a w x h section."""
        p, q = V(p), V(q)
        d = (q - p).normalized()
        s = d.cross(UP)
        s = V((1, 0, 0)) if s.length < 0.01 else s.normalized()
        u = s.cross(d)
        o = [s * -w / 2 + u * -h / 2, s * w / 2 + u * -h / 2, s * w / 2 + u * h / 2, s * -w / 2 + u * h / 2]
        l = (q - p).length
        for i in range(4):
            j = (i + 1) % 4
            e = (o[j] - o[i]).length
            self.quad([p + o[j], p + o[i], q + o[i], q + o[j]], m, uv=[(e, 0), (0, 0), (0, l), (e, l)])
        if caps:
            self.quad([p + o[3], p + o[2], p + o[1], p + o[0]], m); self.quad([q + x for x in o], m)

    def cyl(self, p, q, r0, r1, n, m, cap0=False, cap1=True, a0=0.0, a1=360.0, top=None, inside=False):
        p, q = V(p), V(q)
        d = (q - p).normalized()
        s = V((1, 0, 0)) if abs(d.x) < 0.9 else V((0, 0, 1))
        s = (s - d * s.dot(d)).normalized()
        t = d.cross(s)
        l = (q - p).length; sl = (r0 - r1) / l
        ring = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
        e = [s * math.cos(a) + t * math.sin(a) for a in ring]
        for i in range(n):
            nn = [(e[k] + d * sl).normalized() for k in (i, i + 1, i + 1, i)]
            pts = [p + e[i] * r0, p + e[i + 1] * r0, q + e[i + 1] * r1, q + e[i] * r1]
            u0, u1 = ring[i] * max(r0, r1), ring[i + 1] * max(r0, r1)
            uv = [(u0, 0), (u1, 0), (u1, l), (u0, l)]
            if inside:
                pts.reverse(); uv.reverse(); nn = [-x for x in reversed(nn)]
            self.quad(pts, m, nn, uv)
            if cap1 and r1 > 0:
                self.quad([q, q + e[i] * r1, q + e[i + 1] * r1], top or m)
            if cap0:
                self.quad([p, p + e[i + 1] * r0, p + e[i] * r0], m)

    def loft(self, rows, m, flip=False, smooth=True, uvscale=1.0, grid=None):
        """Skin over a grid of points. u runs along a row, v from row to row."""
        R, C = len(rows), len(rows[0])
        P = [[V(q) for q in r] for r in rows]
        us = [0.0]; vs = [0.0]; mr = R // 2
        for j in range(1, C):
            us.append(us[-1] + (P[mr][j] - P[mr][j - 1]).length)
        for i in range(1, R):
            vs.append(vs[-1] + max((P[i][j] - P[i - 1][j]).length for j in range(C)))
        def nor(i, j):
            du = P[i][min(j + 1, C - 1)] - P[i][max(j - 1, 0)]
            dv = P[min(i + 1, R - 1)][j] - P[max(i - 1, 0)][j]
            n = du.cross(dv)
            return n.normalized() * (-1 if flip else 1) if n.length > 1e-9 else UP
        for i in range(R - 1):
            for j in range(C - 1):
                k = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                if flip:
                    k.reverse()
                pts = [P[a][b] for a, b in k]
                if (pts[0] - pts[1]).length < 1e-6:
                    k = [k[1], k[2], k[3]]
                elif (pts[2] - pts[3]).length < 1e-6:
                    k = k[:3]
                self.quad([P[a][b] for a, b in k], m, [nor(a, b) for a, b in k] if smooth else None,
                          [(us[b] * uvscale, vs[a] * uvscale) for a, b in k], grid)

    # --- walls ---
    def wall(self, o, t, length, y1, openings, m, y0=0.0, inside=False, bands=None):
        """Wall from o along t (outside is t x up). openings: (u0, v0, u1, v1). bands: [(top, mat)] from below."""
        o, t = V(o), V(t).normalized()
        bands = bands or [(y1, m)]
        us = sorted({0.0, length} | {x for q in openings for x in (q[0], q[2])})
        vs = sorted({y0, y1} | {x for q in openings for x in (q[1], q[3]) if y0 < x < y1} | {b[0] for b in bands if y0 < b[0] < y1})
        for j in range(len(vs) - 1):
            row = []
            mid = (vs[j] + vs[j + 1]) / 2
            for i in range(len(us) - 1):
                u = (us[i] + us[i + 1]) / 2
                if any(q[0] < u < q[2] and q[1] < mid < q[3] for q in openings):
                    continue
                if row and row[-1][1] == us[i]:
                    row[-1][1] = us[i + 1]
                else:
                    row.append([us[i], us[i + 1]])
            mm = next((b[1] for b in bands if mid < b[0]), m)
            for a, b in row:
                q = [o + t * a + UP * vs[j], o + t * b + UP * vs[j], o + t * b + UP * vs[j + 1], o + t * a + UP * vs[j + 1]]
                if inside:
                    q.reverse()
                self.quad(q, mm)

    def frame_at(self, o, t):
        o, t = V(o), V(t).normalized(); n = t.cross(UP)
        return lambda u, v, d=0.0: o + t * u + UP * v + n * d

    def window(self, o, t, q, room=(3.6, 3.3), base=0.0, depth=0.14, nx=1, ny=1, frame=None, m=None, seed=0.0, sill=True):
        """Glass, frame and recess for one opening q = (u0, v0, u1, v1) of a wall."""
        f = self.frame_at(o, t); u0, v0, u1, v1 = q
        frame = frame or mat(PAINT, "3a4146"); m = m or frame
        self.quad([f(u0, v0), f(u1, v0), f(u1, v0, -depth), f(u0, v0, -depth)], m)
        self.quad([f(u0, v1, -depth), f(u1, v1, -depth), f(u1, v1), f(u0, v1)], m)
        self.quad([f(u0, v0), f(u0, v0, -depth), f(u0, v1, -depth), f(u0, v1)], m)
        self.quad([f(u1, v0, -depth), f(u1, v0), f(u1, v1), f(u1, v1, -depth)], m)
        g = [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]
        self.quad([f(a, b, -depth) for a, b in g], (GLASS, (room[0] / 10, room[1] / 10, seed)), uv=[(a, b - base) for a, b in g], grid=99)
        w = 0.07; d = -depth + 0.045
        bars = [(u0, v0, u0 + w, v1), (u1 - w, v0, u1, v1), (u0, v0, u1, v0 + w), (u0, v1 - w, u1, v1)]
        bars += [(u0 + (u1 - u0) * i / nx - w / 2, v0, u0 + (u1 - u0) * i / nx + w / 2, v1) for i in range(1, nx)]
        bars += [(u0, v0 + (v1 - v0) * i / ny - w / 2, u1, v0 + (v1 - v0) * i / ny + w / 2) for i in range(1, ny)]
        was, self.detail = self.detail, True
        for a, b, c, e in bars:
            self.quad([f(a, b, d), f(c, b, d), f(c, e, d), f(a, e, d)], frame)
        if sill:
            self.quad([f(u0 - .05, v0, .06), f(u1 + .05, v0, .06), f(u1 + .05, v0, -depth), f(u0 - .05, v0, -depth)], mat(GALV, "9a9d9e"))
            self.quad([f(u0 - .05, v0 - .05, .06), f(u1 + .05, v0 - .05, .06), f(u1 + .05, v0, .06), f(u0 - .05, v0, .06)], mat(GALV, "9a9d9e"))
        self.detail = was

    def panel(self, o, t, q, m, depth=0.12, reveal=None, rot=False):
        """A recessed plate in an opening: doors, gates."""
        f = self.frame_at(o, t); u0, v0, u1, v1 = q
        r = reveal or m
        self.quad([f(u0, v1, -depth), f(u1, v1, -depth), f(u1, v1), f(u0, v1)], r)
        self.quad([f(u0, v0), f(u0, v0, -depth), f(u0, v1, -depth), f(u0, v1)], r)
        self.quad([f(u1, v0, -depth), f(u1, v0), f(u1, v1), f(u1, v1, -depth)], r)
        self.quad([f(u0, v0, -depth), f(u1, v0, -depth), f(u1, v1, -depth), f(u0, v1, -depth)], m)

    def plate(self, o, t, q, m, d=0.02):
        """A thin flat sheet on a wall: stripes, signs."""
        f = self.frame_at(o, t); u0, v0, u1, v1 = q
        self.quad([f(u0, v0, d), f(u1, v0, d), f(u1, v1, d), f(u0, v1, d)], m, grid=99)

    def wbox(self, o, t, q, d, m, d0=0.0, bevel=0.0):
        """Box standing out d metres from a wall."""
        f = self.frame_at(o, t); u0, v0, u1, v1 = q
        a, b = f(u0, v0, d0), f(u1, v1, d)
        self.box([min(a[i], b[i]) for i in range(3)], [max(a[i], b[i]) for i in range(3)], m, bevel, omit="")

    def door(self, o, t, u, m, w=1.1, h=2.2, sign=None):
        """Steel door with frame, on the wall plane."""
        was, self.detail = self.detail, True
        self.wbox(o, t, (u - w / 2 - .08, 0, u + w / 2 + .08, h + .08), .05, mat(PAINT, "4a4f52"))
        self.wbox(o, t, (u - w / 2, .02, u + w / 2, h), .07, m)
        self.wbox(o, t, (u + w / 2 - .2, 1.0, u + w / 2 - .06, 1.05), .13, mat(GALV, "b0b0b0"))
        self.detail = was

    # --- small parts ---
    def rail(self, pts, m, h=1.1, step=2.0, close=False):
        was, self.detail = self.detail, True
        pts = [V(p) for p in pts]
        if close:
            pts.append(pts[0])
        for a, b in zip(pts, pts[1:]):
            l = (b - a).length; n = max(1, round(l / step))
            for i in range(n + 1):
                p = a.lerp(b, i / n)
                self.beam(p, p + UP * h, .045, .045, m)
            for y in (h, h * .55, .08):
                self.beam(a + UP * y, b + UP * y, .045, .045 if y > .1 else .14, m)
        self.detail = was

    def ladder(self, p, h, out, m, cage=True):
        """Upright ladder at p; out = direction away from the wall."""
        was, self.detail = self.detail, True
        p, out = V(p), V(out); s = out.cross(UP)
        for k in (-.24, .24):
            self.beam(p + s * k + out * .18, p + s * k + out * .18 + UP * (h + 1), .05, .05, m)
        for i in range(int(h / .3)):
            y = UP * (.3 * i + .3)
            self.beam(p + s * -.24 + out * .18 + y, p + s * .24 + out * .18 + y, .03, .03, m)
        if cage:
            y = 2.4
            while y < h + 1:
                q = [p + UP * y + out * (.18 + .7 * math.sin(a)) + s * (.38 * math.cos(a)) for a in (0, .8, 1.57, 2.34, 3.14)]
                for a, b in zip(q, q[1:]):
                    self.beam(a, b, .05, .03, m)
                y += 1.2
        self.detail = was

    def lamp(self, p, d=(0, -1, 0), power=1.0, cone=0.2, reach=40.0, indoor=False):
        """Light for the bake only."""
        p = V(p); d = V(d)
        if self.xf:
            p = self.xf @ p; d = self.xf.to_3x3() @ d
        self.lamps.append((p, d.normalized(), power, cone, reach, indoor))

    def wallpack(self, o, t, u, v, power=14.0, detail=True):
        """Lamp on a wall that lights the wall below and the ground."""
        f = self.frame_at(o, t); n = V(t).normalized().cross(UP)
        was, self.detail = self.detail, detail
        self.wbox(o, t, (u - .22, v, u + .22, v + .2), .32, mat(PAINT, "3a3d3f"))
        self.quad([f(u - .18, v - .012, .04), f(u + .18, v - .012, .04), f(u + .18, v - .012, .29), f(u - .18, v - .012, .29)][::-1], (LAMP, (1, .82, .6)))
        self.detail = was
        self.lamp(f(u, v - .1, .45), n * .35 - UP, power, 0.0, 22)

    def flood(self, p, d, m=None, s=.5):
        """Floodlight head facing d."""
        p, d = V(p), V(d).normalized()
        was, self.detail = self.detail, False
        a = d.cross(UP).normalized(); b = a.cross(d)
        q = lambda x, y, z: p + a * x * s + b * y * s + d * z * s
        body = m or mat(PAINT, "33373a")
        c = [(-.6, -.45), (.6, -.45), (.6, .45), (-.6, .45)]
        for i in range(4):
            j = (i + 1) % 4
            self.quad([q(*c[i], -.35), q(*c[j], -.35), q(*c[j], .1), q(*c[i], .1)], body)
        self.quad([q(*c[k], -.35) for k in (3, 2, 1, 0)], body)
        self.quad([q(x * .9, y * .9, .08) for x, y in c], (LAMP, (1, .9, .74)))
        self.detail = was

    def obstruction(self, p):
        p = V(p)
        self.cyl(p, p + UP * .25, .09, .09, 6, mat(PAINT, "44484a"))
        self.cyl(p + UP * .25, p + UP * .6, .13, .10, 8, (RED, (1, .05, .03)))

    def vent(self, x, z, y, s=1.4, h=1.0):
        """Roof unit with louvres and a fan."""
        self.box((x - s / 2, y, z - s / 2), (x + s / 2, y + h, z + s / 2), mat(SLATS, "a4a8a8"), .04, top=mat(GALV, "a0a4a5"))
        self.cyl((x, y + h, z), (x, y + h + .18, z), s * .36, s * .36, 12, mat(PAINT, "50565a"), top=mat(SLATS, "2c3032"))

    def bollard(self, x, z, y=0.0):
        self.cyl((x, y, z), (x, y + 1.0, z), .11, .11, 10, mat(PAINT, "c9a227"))
        self.cyl((x, y + .62, z), (x, y + .8, z), .114, .114, 10, mat(PAINT, "1d1e1f"), cap1=False)

    def text(self, s, o, t, size, m, align="CENTER", spacing=1.05):
        """Letters on a wall; o = middle of the baseline."""
        cu = bpy.data.curves.new("t", "FONT"); cu.body = s; cu.size = size; cu.align_x = align
        cu.resolution_u = 2; cu.space_character = spacing; cu.offset = size * .012
        ob = bpy.data.objects.new("t", cu); bpy.context.collection.objects.link(ob)
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
        me.calc_loop_triangles()
        o, t = V(o), V(t).normalized(); was, self.detail = self.detail, True
        n = t.cross(UP)
        for tri in me.loop_triangles:
            q = [me.vertices[i].co for i in tri.vertices]
            p = [o + t * a.x + UP * a.y for a in q]
            if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) < 0:
                p.reverse()
            self.quad(p, m)
        self.detail = was
        bpy.data.objects.remove(ob); bpy.data.curves.remove(cu); bpy.data.meshes.remove(me)

    # --- bake and export ---
    def bake(self):
        tree = BVHTree.FromPolygons(self.occ_v, self.occ_f)
        cache = {}
        def sky(p, n, count):
            a = n.orthogonal().normalized(); b = n.cross(a); s = 0.0
            step = len(DIRS) // count
            for x, y, z in DIRS[::step]:
                d = a * x + b * y + n * z
                hit = tree.ray_cast(p, d, 80.0)[3]
                if d.y < -1e-3:
                    g = p.y / -d.y
                    if hit is None or hit > g - .15:
                        s += min(1.0, .3 + g * .25)
                    continue
                if hit is None:
                    s += 1.0
            s /= len(DIRS[::step])
            return s / (1 - .45 * (1 - s))
        def lamps(p, n):
            e = 0.0
            for lp, ld, pw, cone, reach, _ in self.lamps:
                d = lp - p; l = d.length
                if l > reach:
                    continue
                d /= l; c = n.dot(d); k = -d.dot(ld)
                if c <= 0 or k <= cone:
                    continue
                if tree.ray_cast(p, d, l - .3)[0] is None:
                    e += pw * c * min(1, (k - cone) / .25) / (l * l + .5) * (1 - (l / reach) ** 2)
            return e
        out = []
        for p, nn, uv, sm, col, layer, det in self.faces:
            vals = []
            if layer in (LAMP, RED, TUBE) or det == "glass":
                vals = [(1, 0)] * len(p)
            elif det:
                c = sum(sm, V((0, 0, 0))) / len(sm) + nn[0] * .05
                key = (round(c.x, 1), round(c.y, 1), round(c.z, 1), round(nn[0].x), round(nn[0].y), round(nn[0].z))
                if key not in cache:
                    cache[key] = (sky(c, nn[0], 20), lamps(c, nn[0]))
                vals = [cache[key]] * len(p)
            else:
                for q, n in zip(sm, nn):
                    key = (round(q.x, 2), round(q.y, 2), round(q.z, 2), round(n.x, 1), round(n.y, 1), round(n.z, 1))
                    if key not in cache:
                        v = (sky(q + n * .03, n, 80), lamps(q + n * .03, n))
                        if v[0] < .12:   # the corner is probably buried under a frame or post: look from beside it
                            c = sum(p, V((0, 0, 0))) / len(p); r = q + (c - q) * min(.5, .6 / max((c - q).length, .01)) + n * .35
                            v = max(v, (sky(r, n, 80), lamps(r, n)))
                        cache[key] = v
                    vals.append(cache[key])
            b = self.bounce if layer >= 32 else 0.0
            out.append([(a, math.sqrt(min(1.0, (e + b * (.4 + .6 * a)) / 4))) for a, e in vals])
        return out

    def export(self, folder):
        baked = self.bake()
        obs = []
        for det in (False, True, "glass"):
            verts, faces, uv1, uv2, cols, nors, index = [], [], [], [], [], [], {}
            for f, bk in zip(self.faces, baked):
                if f[6] != det:
                    continue
                ids = []
                for p, n, uv, (ao, lm) in zip(f[0], f[1], f[2], bk):
                    k = (round(p.x, 4), round(p.y, 4), round(p.z, 4), round(n.x, 3), round(n.y, 3), round(n.z, 3),
                         round(uv[0], 3), round(uv[1], 3), round(ao, 3), round(lm, 3), f[5], f[4])
                    if k not in index:
                        index[k] = len(verts)
                        verts.append((p.x, -p.z, p.y)); nors.append((n.x, -n.z, n.y))
                        uv1.append((uv[0], uv[1] + 1)); uv2.append((f[5], 1 - ao)); cols.append((*f[4], lm))
                    ids.append(index[k])
                # collapsed corners would make a broken polygon, and the exporter crashes on those
                spots = [(round(p.x, 4), round(p.y, 4), round(p.z, 4)) for p in f[0]]
                ids = [i for k, i in enumerate(ids) if spots[k] not in spots[:k]]
                if len(ids) >= 3:
                    faces.append(ids)
            if not faces:
                continue
            me = bpy.data.meshes.new(self.name + ("_glass" if det == "glass" else "_detail" if det else "_main"))
            me.from_pydata(verts, [], faces)
            a, b = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="UV2")
            c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
            li = [l.vertex_index for l in me.loops]
            a.data.foreach_set("uv", [x for i in li for x in uv1[i]])
            b.data.foreach_set("uv", [x for i in li for x in uv2[i]])
            c.data.foreach_set("color", [x for v in cols for x in v])
            me.color_attributes.active_color = c
            me.normals_split_custom_set_from_vertices(nors)
            ob = bpy.data.objects.new(me.name, me); bpy.context.collection.objects.link(ob); obs.append(ob)
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(folder, self.name + ".glb"), export_format="GLB", use_selection=True,
                                  export_yup=True, export_normals=True, export_texcoords=True, export_materials="NONE",
                                  export_vertex_color="ACTIVE", export_active_vertex_color_when_no_material=True, export_animations=False)
        tris = [sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs]
        for o in obs:
            bpy.data.meshes.remove(o.data)
        print("MODEL", self.name, "tris", tris, "boxes", len(self.solids), flush=True)
        return dict(solids=self.solids, **self.extra)
