# Natural rock: arches, balancing stones, sea stacks, standing stones. Grids of points pushed around by noise and rock layers.
import math
import os
import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from kit import DIRS


def lattice_noise(seed):
    return np.random.default_rng(seed).uniform(-1, 1, (32, 32, 32)).astype(np.float32)


NO = [lattice_noise(s) for s in range(6)]


def noise(p, scale, seed=0):
    """Smooth 3D noise, -1..1. p: (..., 3)"""
    q = p / scale + 100.0; i = np.floor(q).astype(int); f = q - i; f = f * f * (3 - 2 * f); g = NO[seed % 6]; o = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
                o = o + w * g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
    return o


def fbm(p, scale, n=4, seed=0):
    return sum(noise(p, scale / 2 ** k, seed + k) * 0.5 ** k for k in range(n)) / 1.6


def ledges(y, seed, thick=7.0):
    """Hard and soft layers: -1..1 by height, with sharp edges."""
    r = np.random.default_rng(seed); e = -200 + np.cumsum(r.uniform(.35, 1.7, 400) * thick); v = r.uniform(-1, 1, 400)
    i = np.clip(np.searchsorted(e, y), 1, 398); d = (y - e[i - 1]) / (e[i] - e[i - 1])
    return v[i - 1] + (v[i] - v[i - 1]) * np.clip((d - .72) / .28, 0, 1) - .8 * np.exp(-((d - .02) / .07) ** 2)


def grid_faces(R, C):
    i = np.arange((R - 1) * C).reshape(R - 1, C)[:, :-1].ravel()
    return np.stack([i, i + 1, i + C + 1, i + C], 1)


class Rock:
    def __init__(self, name, make, res, col):
        self.name, self.make, self.res, self.col = name, make, res, col

    def surface(self, res):
        """Points and faces, turned so that they face outwards."""
        P = self.make(*res); R, C, _ = P.shape; vs = P.reshape(-1, 3); f = grid_faces(R, C)
        a, b, c, d = (vs[f[:, k]] for k in range(4))
        n = np.cross(c - a, d - b); mid = np.repeat(P[:, :-1].mean(axis=1), C - 1, axis=0)[:len(f)]
        if ((a + b + c + d) / 4 - mid)[:, None, :].__matmul__(n[:, :, None]).sum() < 0:
            f = f[:, ::-1]; n = -n
        return P, vs, f, n

    def export(self, folder):
        P, vs, faces, fn = self.surface(self.res); C = P.shape[1]
        n = np.zeros_like(vs)
        for k in range(4):
            np.add.at(n, faces[:, k], fn)
        n[0::C] = n[0::C] + n[C - 1::C]; n[C - 1::C] = n[0::C]        # the seam
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        tree = BVHTree.FromPolygons([tuple(v) for v in vs], [tuple(int(i) for i in f) for f in faces])
        ao = np.ones(len(vs)); dirs = DIRS[::3]
        for i in range(len(vs)):
            nn = V(n[i])
            if nn.length < .5:
                continue
            q = V(vs[i]) + nn * .6; t = nn.orthogonal().normalized(); u = nn.cross(t); s = 0.0
            for x, y, z in dirs:
                d = t * x + u * y + nn * z
                s += (0 if tree.ray_cast(q, d, 90)[0] is not None else 1.0) * (1.0 if d.y > 0 else .45)
            ao[i] = s / len(dirs)
        # the closed tip has double points: only keep faces with four different corners, or three
        keep = []
        for f in faces.tolist():
            seen = []; g = []
            for i in f:
                key = tuple(np.round(vs[i], 4))
                if key not in seen:
                    seen.append(key); g.append(i)
            if len(g) >= 3:
                keep.append(g)
        me = bpy.data.meshes.new(self.name + "_rock")
        me.from_pydata([(v[0], -v[2], v[1]) for v in vs], [], keep)
        c = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT"); buf = np.zeros((len(vs), 4), np.float32); buf[:, 0] = ao; buf[:, 3] = 1
        c.data.foreach_set("color", buf.ravel()); me.color_attributes.active_color = c
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.normals_split_custom_set_from_vertices([(v[0], -v[2], v[1]) for v in n])
        ob = bpy.data.objects.new(me.name, me); bpy.context.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT"); ob.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(folder, self.name + ".glb"), export_format="GLB", use_selection=True, export_yup=True,
                                  export_normals=True, export_texcoords=False, export_materials="NONE", export_vertex_color="ACTIVE",
                                  export_active_vertex_color_when_no_material=True, export_animations=False)
        bpy.data.meshes.remove(me)
        _, q, f2, _ = self.surface(self.col); tri = np.concatenate([f2[:, [0, 1, 2]], f2[:, [0, 2, 3]]])
        print("ROCK", self.name, "quads", len(faces), "collision tris", len(tri), "size", vs.min(0).round(), vs.max(0).round(), flush=True)
        return dict(solids=[], tris=np.round(q[tri].reshape(-1), 2).tolist())


def arch(a, b, top, leg, depth, seed, lean=0.0):
    """Opening half width a, height b (super-ellipse), rock above and beside it. The way through is along z. Ground at y = 0, feet go to -70."""
    def make(ns, nt):
        u = np.linspace(-.42, 1.42, ns)            # 0..1 is the arch, outside it the legs go down
        ang = np.clip(u, 0, 1) * math.pi; down = np.maximum(-u, 0) + np.maximum(u - 1, 0)
        c, s = np.cos(ang), np.sin(ang)
        se = lambda A, B, e: np.stack([np.sign(c) * np.abs(c) ** e * A, np.abs(s) ** e * B], 1)
        inn = se(a, b, 2 / 2.7); out = se(a + leg, b + top, 2 / 3.4)
        y0 = down / .42 * 70
        inn[:, 1] -= y0; out[:, 1] -= y0; out[:, 0] += np.sign(out[:, 0]) * y0 * .35
        out[:, 0] += lean * np.clip(out[:, 1] / b, 0, 1) * 6
        k = np.abs(c) ** 1.5
        hd = depth * (.42 + .30 * k + .25 * np.minimum(y0 / 40, 1)) * (1 + .18 * noise(np.stack([u * 9, u * 0, u * 0 + seed], 1), 1.0, seed))
        th = np.linspace(0, 2 * math.pi, nt); ct, st = np.cos(th), np.sin(th); q = 2 / 3.0
        ra = np.sign(ct) * np.abs(ct) ** q; de = np.sign(st) * np.abs(st) ** q
        mid = (inn + out) / 2; half = (out - inn) / 2
        P = np.zeros((ns, nt, 3))
        P[..., 0] = mid[:, None, 0] + half[:, None, 0] * ra; P[..., 1] = mid[:, None, 1] + half[:, None, 1] * ra; P[..., 2] = hd[:, None] * de
        # outward direction of the plain shape
        dr = half / np.maximum(np.linalg.norm(half, axis=1, keepdims=True), 1e-6)
        N = np.zeros_like(P); N[..., 0] = dr[:, None, 0] * ct; N[..., 1] = dr[:, None, 1] * ct; N[..., 2] = st
        w = P + 6 * np.stack([fbm(P + 31, 40, 2, seed), 0 * P[..., 0], fbm(P + 77, 40, 2, seed + 1)], -1)
        side = np.sqrt(np.clip(1 - N[..., 1] ** 2, 0, 1))
        y = P[..., 1] + 3 * fbm(P, 60, 2, seed + 2) + seed * 13
        d = 6.5 * fbm(w, 34, 4, seed) + 2.3 * ledges(y, seed + 40) * side + 1.1 * ledges(y * 3.1, seed + 41) * side
        cr = np.abs(noise(w * np.array([1, .25, 1]), 15, seed + 3)); d -= 3.2 * np.exp(-(cr / .10) ** 2) * side
        d += .5 * fbm(P, 5, 2, seed + 4)
        inner = np.clip(-ct, 0, 1) ** .7                    # nothing may reach far into the opening
        d = d * (1 - inner) + np.minimum(d * .55 - 1.6, .5) * inner
        P += N * d[..., None]
        P[..., 1] -= 5 * np.clip(P[..., 1] / (b + top), 0, 1) ** 8 * (noise(P * np.array([1, 0, 1]), 22, seed + 5) * .5 + .5)
        P[:, -1] = P[:, 0]
        return P
    return make


def lathe(profile, seed, amp, led, squash=(1, 1), scale=None):
    """Upright rock from (height, radius) pairs."""
    pr = np.array(profile, float); size = scale or pr[:, 1].max()
    def make(ns, nt):
        s = np.linspace(0, 1, len(pr)); t = np.linspace(0, 1, ns); y = np.interp(t, s, pr[:, 0]); r = np.interp(t, s, pr[:, 1])
        for _ in range(max(1, ns // 40)):
            r[1:-1] = (r[:-2] + 2 * r[1:-1] + r[2:]) / 4; y[1:-1] = (y[:-2] + 2 * y[1:-1] + y[2:]) / 4
        th = np.linspace(0, 2 * math.pi, nt); e = np.stack([np.cos(th), 0 * th, np.sin(th)], 1)
        P = e[None] * r[:, None, None]; P[..., 0] *= squash[0]; P[..., 2] *= squash[1]; P[..., 1] = y[:, None]
        t0 = max(1.2, size * .28)
        d = amp * size * fbm(P + 13 * seed, size * 1.6, 4, seed)
        d += led * ledges(P[..., 1] + 2 * fbm(P, size, 2, seed) + 17 * seed, seed + 60, t0) + led * .4 * ledges(P[..., 1] * 3 + seed, seed + 61, t0)
        d -= amp * size * .5 * np.exp(-(np.abs(noise(P * np.array([1, .3, 1]), size * .8, seed + 2)) / .12) ** 2)
        d *= np.clip(r / (size * .25), 0, 1)[:, None]
        P += e[None] * d[..., None]; P[:, -1] = P[:, 0]
        return P
    return make


def L(name, res, col, *a):
    return name, lambda: Rock(name, lathe(*a), res, col)


ALL = dict([
    ("arch_a", lambda: Rock("arch_a", arch(62, 80, 25, 38, 44, 3), (260, 112), (70, 20))),
    ("arch_b", lambda: Rock("arch_b", arch(61, 80, 22, 34, 38, 8, 1.4), (260, 112), (70, 20))),
    ("arch_c", lambda: Rock("arch_c", arch(71, 89, 17, 30, 32, 14, -1.0), (280, 104), (76, 20))),
    L("hoodoo_0", (120, 56), (26, 14), [(-12, 13), (0, 11), (7, 7), (15, 4.4), (22, 2.6), (24.5, 2.2), (26, 5.5), (29, 8.8), (34, 9.4), (38, 7), (40, 3), (40.4, 0)], 2, .13, .5, (1, .85), 7),
    L("hoodoo_1", (120, 48), (26, 12), [(-12, 9), (0, 8), (9, 5.4), (18, 3.4), (20, 2.6), (22, 4.8), (25, 5.2), (27, 3.2), (28.5, 3.0), (30, 5.8), (34, 6.4), (37, 4.2), (38, 0)], 5, .13, .45, (.9, 1), 6),
    L("hoodoo_2", (110, 56), (24, 14), [(-10, 16), (0, 13), (5, 9), (10, 5), (12, 3), (13.4, 6), (17, 10.5), (22, 11), (26, 8.5), (28, 4), (28.4, 0)], 9, .12, .55, (1.15, .8), 8),
    L("stack_0", (150, 72), (24, 16), [(-26, 27), (-6, 20), (1, 16), (4, 16.5), (8, 20), (30, 18), (55, 16), (74, 13), (84, 8), (87, 0)], 4, .16, .9, (1, .8), 16),
    L("stack_1", (130, 60), (22, 14), [(-24, 20), (-4, 14), (1, 10.5), (4, 11), (8, 13.5), (26, 11.5), (44, 9), (57, 6), (62, 0)], 7, .17, .7, (.85, 1), 11),
    L("stack_2", (110, 84), (18, 18), [(-24, 40), (-5, 33), (1, 27), (4, 28), (8, 33), (18, 32), (30, 28), (38, 20), (42, 8), (43, 0)], 11, .15, .9, (1.2, .75), 22),
    L("menhir_0", (40, 24), (6, 8), [(-1.5, 1.2), (0, 1.25), (2, 1.2), (4, 1.0), (5.2, .75), (5.7, 0)], 3, .13, .04, (1, .5), 1.1),
    L("menhir_1", (36, 24), (6, 8), [(-1.5, 1.4), (0, 1.4), (1.6, 1.3), (3.2, 1.2), (4.1, .7), (4.3, 0)], 6, .14, .04, (.55, 1), 1.2),
    L("boulder", (30, 28), (5, 8), [(-1.2, 1.2), (0, 1.8), (.8, 1.75), (1.5, 1.2), (1.9, 0)], 12, .16, .05, (1, .8), 1.6),
])
