# Builds every ground prop into models/props.glb. tools/gd blender -P airbase/tools/models.py [-- names...]
# x right, y forward, z up, metres. Vertex colour = albedo + occlusion, UV = roughness/metal, UV2 = lamp (1 glows at night, 0.5 car paint).
import bpy, bmesh, math, os, sys, random
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'models', 'props.glb')
GREY = (.17, .18, .185, .5, .05, 0); DGREY = (.075, .08, .085, .55, .1, 0); OLIVE = (.075, .085, .05, .62, 0, 0); SAND = (.30, .26, .18, .7, 0, 0)
TYRE = (.016, .016, .017, .85, 0, 0); STEEL = (.35, .36, .37, .38, .85, 0); GLASS = (.012, .016, .02, .06, 0, 0); YEL = (.52, .30, .025, .5, 0, 0)
RED = (.34, .022, .014, .32, 0, 0); WHITE = (.60, .60, .58, .5, 0, 0); BLACK = (.02, .02, .021, .5, 0, 0); CONC = (.27, .26, .24, .85, 0, 0)
LAMPW = (.9, .82, .62, .2, 0, 1); LAMPR = (.5, .02, .01, .25, 0, 0); PAINT = (.4, .4, .4, .22, .1, .5); WOOD = (.26, .17, .085, .8, 0, 0); ORANGE = (.60, .13, .015, .6, 0, 0)
SKIN = (.36, .21, .14, .6, 0, 0); HIVIS = (.50, .55, .06, .8, 0, 0); KHAKI = (.10, .105, .07, .9, 0, 0); GALV = (.30, .31, .31, .5, .5, 0); RUST = (.20, .075, .03, .75, 0, 0); BLUE = (.035, .09, .19, .5, 0, 0)

class Mod:
    def __init__(s): s.v, s.f, s.x = [], [], [M()]
    def add(s, vs, fs, mat):
        o = len(s.v); t = s.x[-1]; s.v += [t @ V(p) for p in vs]; flip = t.determinant() < 0
        s.f += [([o + i for i in (reversed(f) if flip else f)], mat) for f in fs]
    def push(s, loc=(0, 0, 0), rz=0, rx=0, ry=0, sc=(1, 1, 1)):
        r = M.Rotation(math.radians(rz), 4, 'Z') @ M.Rotation(math.radians(rx), 4, 'X') @ M.Rotation(math.radians(ry), 4, 'Y')
        s.x.append(s.x[-1] @ M.Translation(loc) @ r @ M.Diagonal((*sc, 1))); return s
    def pop(s): s.x.pop()
    def __enter__(s): return s
    def __exit__(s, *a): s.pop()
    def box(s, c, d, mat, b=.03, top=(1, 1), shift=(0, 0)):
        """Bevelled box; top scales the upper face, shift moves it."""
        hx, hy, hz = d[0] / 2, d[1] / 2, d[2] / 2; b = min(b, hx * .6, hy * .6, hz * .6); vs = []; L = []
        for z, k in ((-hz, b), (-hz + b, 0), (hz - b, 0), (hz, b)):
            u = 0 if z < 0 else 1; sx, sy = (top if u else (1, 1)); ox, oy = (shift if u else (0, 0)); ring = []
            for x, y, kx, ky in ((-1, -1, 1, 0), (1, -1, -1, 0), (1, -1, 0, 1), (1, 1, 0, -1), (1, 1, -1, 0), (-1, 1, 1, 0), (-1, 1, 0, -1), (-1, -1, 0, 1)):
                ring.append(len(vs)); ax, ay = hx * sx - k, hy * sy - k
                vs.append((c[0] + ox + x * ax + kx * b, c[1] + oy + y * ay + ky * b, c[2] + z))
            L.append(ring)
        fs = [list(reversed(L[0])), L[3]]
        for a, q in zip(L, L[1:]): fs += [[a[i], a[(i + 1) % 8], q[(i + 1) % 8], q[i]] for i in range(8)]
        s.add(vs, fs, mat)
    def tube(s, pts, n, mat, cap=True):
        """pts: (centre, radius) along a path, or profile rings around an axis."""
        vs, fs = [], []; P = [V(p) for p, _ in pts]
        for i, (p, r) in enumerate(pts):
            d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]); d = d.normalized() if d.length > 1e-6 else V((0, 0, 1))
            a = d.cross(V((0, 0, 1)) if abs(d.z) < .9 else V((1, 0, 0))).normalized(); q = d.cross(a)
            vs += [P[i] + (a * math.cos(t) + q * math.sin(t)) * r for t in [k * math.tau / n for k in range(n)]]
        for i in range(len(pts) - 1): fs += [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for k in range(n)]
        if cap: fs += [list(range(n))[::-1], [len(vs) - n + k for k in range(n)]]
        s.add(vs, fs, mat)
    def cyl(s, a, b, r, mat, n=12, r2=None): s.tube([(a, r), (b, r if r2 is None else r2)], n, mat)
    def drum(s, a, b, r, mat, n=16, e=.12):
        a, b = V(a), V(b); d = (b - a).normalized(); s.tube([(a, r * .7), (a + d * e * .4, r * .93), (a + d * e, r), (b - d * e, r), (b - d * e * .4, r * .93), (b, r * .7)], n, mat)
    def loft(s, secs, n, mat, pick=None):
        """secs: (y, x, z, half width, half height, squareness)"""
        vs, fs = [], []
        for y, x, z, a, b, e in secs:
            for k in range(n):
                t = (k + .5) * math.tau / n; c, q = math.cos(t), math.sin(t); p = 2 / e
                vs.append((x + a * math.copysign(abs(c) ** p, c), y, z + b * math.copysign(abs(q) ** p, q)))
        groups = {}
        for i in range(len(secs) - 1):
            for k in range(n):
                f = [i * n + k, (i + 1) * n + k, (i + 1) * n + (k + 1) % n, i * n + (k + 1) % n]
                m = pick(sum((V(vs[j]) for j in f), V()) / 4, mat) if pick else mat; groups.setdefault(m, []).append(f)
        groups.setdefault(mat, []).extend([list(range(n)), [len(vs) - n + k for k in range(n)][::-1]])
        for m, g in groups.items(): s.add(vs, g, m)
    def wing(s, root, tip, cr, ct, th, mat, up=(0, 0, 1)):
        """Lifting surface; root and tip are leading edge points, chord goes back along -y."""
        pf = [(0, 0), (.04, .42), (.15, .8), (.35, 1), (.65, .7), (1, .04), (.65, -.45), (.35, -.7), (.15, -.6), (.04, -.36)]; n = len(pf); vs = []; root, tip, up = V(root), V(tip), V(up)
        for p, c in ((root, cr), (root.lerp(tip, .97), cr + (ct - cr) * .97), (tip, ct * .8)):
            k = .5 if p == tip else 1; vs += [p + V((0, -c * a - (ct * .1 if p == tip else 0), 0)) + up * (h * th * c * .5 * k) for a, h in pf]
        fs = [[i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k] for i in range(2) for k in range(n)] + [list(range(n))[::-1], [2 * n + k for k in range(n)]]
        nrm = (V(vs[n]) - V(vs[0])).cross(V((0, 1, 0)))
        if nrm.dot(up) < 0: fs = [f[::-1] for f in fs]
        s.add(vs, [f[::-1] for f in fs], mat)
    def wheel(s, x, y, r, w, hub=STEEL):
        k = 1 if x > 0 else -1
        s.tube([((x - k * w / 2, y, r), r * .8), ((x - k * w * .4, y, r), r), ((x + k * w * .36, y, r), r), ((x + k * w / 2, y, r), r * .86), ((x + k * w * .5, y, r), r * .6)], 18, TYRE)
        s.tube([((x + k * w * .3, y, r), r * .6), ((x + k * w * .52, y, r), r * .56), ((x + k * w * .42, y, r), r * .4), ((x + k * w * .55, y, r), r * .18)], 14, hub)

def finish(m, name, rays=40, ground=True):
    me = bpy.data.meshes.new(name); me.from_pydata(m.v, [], [f for f, _ in m.f]); 
    mats = [q for _, q in m.f]; ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    bm = bmesh.new(); bm.from_mesh(me); lay = bm.faces.layers.int.new('m'); uniq = sorted(set(mats)); bm.faces.ensure_lookup_table()
    for f, q in zip(bm.faces, mats): f[lay] = uniq.index(q)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
    big = [f for f in bm.faces if len(f.verts) > 4]; bmesh.ops.triangulate(bm, faces=big)
    for f in bm.faces: f.smooth = True
    for e in bm.edges: e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(3) < math.radians(38)
    bm.normal_update(); tree = BVHTree.FromBMesh(bm); rnd = random.Random(1)
    dirs = []
    while len(dirs) < rays:
        d = V((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
        if .1 < d.length < 1: dirs.append(d.normalized())
    size = max((v.co.length for v in bm.verts), default=1); reach = min(4.0, size * .6); cache = {}
    def ao(f, v):
        nrm = f.normal; key = (v.index, tuple(round(c, 1) for c in nrm))
        if key not in cache:
            o = v.co.lerp(f.calc_center_median(), .06) + nrm * .012; hit = tot = 0
            for d in dirs:
                w = d.dot(nrm)
                if w < 0: d, w = -d, -w
                tot += w; h = tree.ray_cast(o, d, reach)
                if h[0] is not None: hit += w * (1 - .6 * h[3] / reach)
                elif ground and d.z < -.02 and o.z / -d.z < reach: hit += w * .75 * (1 - o.z / -d.z / reach)
            cache[key] = max(.12, 1 - hit / max(tot, .01) * 1.05)
        return cache[key]
    bm.verts.index_update(); col = bm.loops.layers.float_color.new('Color'); u1 = bm.loops.layers.uv.new('UVMap'); u2 = bm.loops.layers.uv.new('UV2')
    for f in bm.faces:
        q = uniq[f[lay]]
        for l in f.loops: l[col] = (*q[:3], ao(f, l.vert)); l[u1].uv = (q[3], 1 - q[4]); l[u2].uv = (q[5], 0)
    bm.to_mesh(me); bm.free(); me.color_attributes.active_color_index = 0; me.color_attributes.render_color_index = 0
    print(name, sum(len(p.vertices) - 2 for p in me.polygons)); return ob

# ---------- aircraft ----------
def transport(m):
    z = 3.05; body = [(16.6, 0, 2.5, .15, .15, 2), (16.2, 0, 2.55, .75, .7, 2), (15.2, 0, 2.7, 1.35, 1.25, 2.1), (13.8, 0, 2.95, 1.85, 1.75, 2.2), (12.0, 0, z, 2.12, 2.1, 2.3), (9, 0, z, 2.18, 2.18, 2.3), (-4, 0, z, 2.18, 2.18, 2.3), (-7, 0, 3.4, 2.1, 1.95, 2.2), (-11, 0, 4.15, 1.6, 1.4, 2.1), (-15, 0, 4.75, .85, .85, 2), (-17.2, 0, 5.0, .25, .35, 2)]
    fine = []
    for a, b in zip(body, body[1:]):
        k = max(1, int((a[0] - b[0]) / .8)) if a[0] > 11 else max(1, int((a[0] - b[0]) / 2.5)); fine += [tuple(p + (q - p) * i / k for p, q in zip(a, b)) for i in range(k)]
    def pick(c, mat):
        if 13.3 < c.y < 14.75 and 3.35 < c.z < 4.25 and abs(c.x) < 1.85: return GLASS
        return (.13, .14, .145, .5, .05, 0) if c.z < 1.6 else mat
    m.loft(fine + [body[-1]], 36, GREY, pick)
    for s in (-1, 1):
        for y in range(-3, 11, 2): m.cyl((s * 2.13, y, 3.7), (s * 2.2, y, 3.7), .19, GLASS, 12)
        m.wing((s * .5, 5.0, 5.55), (s * 20, 3.6, 5.9), 5.0, 2.4, .15, GREY)
        for x in (6.0, 11.6):
            y = 5.3; zc = 5.25 + x * .012
            m.loft([(y + 2.2, s * x, zc, .28, .28, 2), (y + 2.0, s * x, zc, .5, .5, 2), (y + .8, s * x, zc - .05, .68, .75, 2), (y - 1.5, s * x, zc, .62, .72, 2), (y - 3.6, s * x, zc + .1, .3, .35, 2)], 18, GREY)
            m.tube([((s * x, y + 2.15, zc), .34), ((s * x, y + 2.7, zc), .27), ((s * x, y + 3.05, zc), .05)], 14, DGREY)
            m.box((s * (x + .55), y - 1.4, zc - .35), (.25, .9, .25), BLACK, .06)
            for k in range(6):
                with m.push((s * x, y + 2.45, zc), ry=k * 60 + x * 7):
                    m.box((0, 0, 1.15), (.34, .06, 1.8), BLACK, .02, (.75, .8)); m.box((0, 0, 2.02), (.24, .05, .14), YEL, .01)
        m.wing((s * .2, -14.6, 10.7), (s * 7.2, -16.1, 10.9), 3.0, 1.6, .11, GREY)
        m.box((s * 2.2, .6, 1.35), (1.3, 7.2, 1.5), GREY, .35)
        for y in (2.3, .9, -.5): m.wheel(s * 2.0, y, .62, .5, DGREY)
        m.wheel(s * .32, 12.2, .48, .3, DGREY); m.box((s * 20, 2.6, 5.9), (.12, .4, .12), LAMPR if s < 0 else (.02, .4, .12, .3, 0, 0), .03)
    m.cyl((0, 12.2, .5), (0, 12.4, 1.3), .11, STEEL)
    m.wing((0, -10.6, 4.6), (0, -14.4, 10.75), 6.4, 3.4, .13, GREY, (1, 0, 0)); m.loft([(-14, 0, 10.8, .1, .1, 2), (-14.6, 0, 10.8, .28, .25, 2), (-17.4, 0, 10.8, .2, .2, 2), (-18.2, 0, 10.8, .05, .05, 2)], 12, GREY)
    m.box((-2.19, 9.8, 2.6), (.05, .95, 1.9), DGREY, .02); m.box((-2.6, 9.8, .85), (.9, .8, .08), STEEL, .02); m.box((-2.45, 9.8, 1.25), (.5, .8, .08), STEEL, .02)
    m.cyl((0, 15.8, 3.4), (0, 15.75, 3.5), .12, BLACK); m.box((0, 2, 5.3), (.1, .5, .35), DGREY, .03)

def helicopter(m):
    C = (.085, .095, .075, .55, .05, 0)
    def pick(c, mat):
        if c.y > 3.3 and 1.55 < c.z < 2.45 and (abs(c.x) > .25): return GLASS
        return mat
    sec = [(5.6, 0, 1.35, .15, .15, 2), (5.35, 0, 1.38, .55, .42, 2.2), (4.8, 0, 1.5, .85, .65, 2.4), (4.3, 0, 1.6, 1.0, .82, 2.6), (3.6, 0, 1.68, 1.08, .97, 2.8), (3.2, 0, 1.7, 1.1, 1.0, 3), (1.5, 0, 1.7, 1.1, 1.0, 3.4), (-1.5, 0, 1.7, 1.1, 1.0, 3.4), (-3, 0, 1.85, .9, .8, 2.8), (-4.4, 0, 2.05, .5, .52, 2.3), (-7, 0, 2.2, .33, .36, 2), (-9.6, 0, 2.35, .22, .27, 2)]
    m.loft(sec, 32, C, pick)
    m.loft([(2.6, 0, 2.75, .3, .15, 2.4), (2.0, 0, 2.95, .8, .42, 2.6), (-.6, 0, 2.95, .85, .45, 2.6), (-2.6, 0, 2.7, .4, .3, 2.2)], 20, C)
    for s in (-1, 1):
        m.loft([(1.6, s * .95, 2.9, .3, .3, 2), (-.9, s * .98, 2.88, .33, .33, 2), (-1.8, s * 1.05, 2.85, .22, .24, 2)], 14, DGREY); m.tube([((s * .95, 1.62, 2.9), .24), ((s * .95, 1.4, 2.9), .2)], 12, BLACK)
        m.box((s * 1.1, .6, 1.75), (.04, 1.7, 1.45), C, .02); m.box((s * 1.125, .95, 2.05), (.03, .65, .55), GLASS, .01); m.box((s * 1.125, .2, 2.05), (.03, .65, .55), GLASS, .01)
        m.wheel(s * 1.35, 2.6, .34, .26, DGREY); m.cyl((s * 1.0, 1.9, 1.05), (s * 1.3, 2.6, .38), .07, STEEL, 8); m.cyl((s * 1.02, 2.7, 1.5), (s * 1.28, 2.6, .5), .05, STEEL, 8)
        m.wing((s * .1, -8.6, 2.45), (s * 2.1, -8.9, 2.45), .95, .75, .12, C)
    m.wing((0, -8.4, 2.2), (0, -10.2, 4.3), 1.5, 1.0, .14, C, (1, 0, 0)); m.wheel(.09, -8.7, .24, .16, DGREY); m.cyl((0, -8.7, .3), (0, -8.4, 2.1), .05, STEEL, 8)
    m.cyl((0, 0, 3.3), (0, 0, 3.85), .14, STEEL, 10); m.cyl((0, 0, 3.72), (0, 0, 3.9), .42, DGREY, 14)
    for k in range(4):
        with m.push((0, 0, 3.82), rz=k * 90 + 38):
            for i in range(4): m.box((0, .9 + i * 1.85 + .5, -.03 - .035 * i * i), (.5, 1.9, .05), BLACK, .02)
        with m.push((.35, -10.1, 4.1), rx=k * 90 + 20): m.box((0, 0, .75), (.04, .22, 1.3), BLACK, .01)
    m.cyl((0, -10.1, 4.1), (.4, -10.1, 4.1), .1, STEEL, 8)

# ---------- vehicles ----------
def cab(m, y, w, h, z, L, col, slope=.35):
    m.box((0, y, z + h * .27), (w, L, h * .55), col, .07); m.box((0, y - .02, z + h * .76), (w * .97, L * .96, h * .47), GLASS, .05, (.9, 1 - slope / L), (0, -slope / 2)); m.box((0, y - slope / 2, z + h * .985), (w * .9, L - slope, .1), col, .04)
    for s in (-1, 1):
        for q in (-.5, .5): m.cyl((s * w * .475, y + q * L * .92, z + h * .54), (s * w * .44, y + q * L * .92 - (slope * .95 if q > 0 else 0), z + h * .97), .045, col, 6)
        m.box((s * w * .36, y + L / 2 + .01, z + h * .14), (.28, .06, .16), LAMPW, .02); m.box((s * (w / 2 + .14), y + L * .36, z + h * .7), (.16, .06, .3), BLACK, .02)
    m.box((0, y + L / 2 + .02, z + h * .22), (w * .5, .05, h * .16), BLACK, .02); m.box((0, y + L / 2 + .06, z + .02), (w, .16, .22), DGREY, .04)
def chassis(m, L, w, y0=0, z=.72): m.box((0, y0, z), (w * .42, L, .2), BLACK, .02)
def rear(m, y, w, z):
    for s in (-1, 1): m.box((s * w * .42, y, z), (.2, .05, .12), LAMPR, .02)
def fuel_truck(m):
    chassis(m, 8.4, 2.4); cab(m, 3.35, 2.4, 1.95, .62, 1.75, OLIVE)
    m.loft([(2.1, 0, 1.95, .95, .75, 3), (1.95, 0, 1.95, 1.17, .98, 3.2), (-3.6, 0, 1.95, 1.17, .98, 3.2), (-3.75, 0, 1.95, .95, .75, 3)], 28, OLIVE)
    m.box((0, -.8, 2.97), (.7, 5, .08), DGREY, .02); [m.cyl((0, y, 2.95), (0, y, 3.1), .24, STEEL, 12) for y in (1, -1, -2.8)]
    for s in (-1, 1):
        for y in (3.35, -1.6, -2.75): m.wheel(s * 1.02, y, .5, .36)
        m.box((s * 1.0, .6, .85), (.42, 2.2, .6), DGREY, .04); m.box((s * 1.185, -.8, 1.95), (.02, 2.4, .22), YEL, .005); m.box((s * 1.0, -2.2, 1.12), (.5, 2.4, .05), DGREY, .02)
    m.box((0, -3.95, 1.4), (1.9, .35, 1.1), DGREY, .05); m.cyl((-.5, -4.15, 1.4), (.1, -4.15, 1.4), .33, BLACK, 16); rear(m, -4.15, 2.4, .85); m.box((0, 3.2, 2.66), (.9, .22, .12), (.6, .28, .02, .3, 0, 1), .03)
def truck(m):
    chassis(m, 7.2, 2.4); cab(m, 2.75, 2.35, 1.9, .65, 1.7, OLIVE); m.box((0, -1.2, 1.2), (2.4, 5.0, .16), OLIVE, .03)
    m.loft([(1.25, 0, 2.05, 1.19, .95, 5), (-3.65, 0, 2.05, 1.19, .95, 5)], 24, KHAKI)
    for i in range(5): m.loft([(1.2 - i * 1.18, 0, 2.05, 1.21, .97, 5), (1.12 - i * 1.18, 0, 2.05, 1.21, .97, 5)], 24, OLIVE)
    for s in (-1, 1):
        for y in (2.75, -1.4, -2.6): m.wheel(s * 1.0, y, .52, .36)
        m.box((s * 1.0, .7, .8), (.4, 1.3, .5), DGREY, .04)
    rear(m, -3.68, 2.4, .95)
def fire_truck(m):
    chassis(m, 8.8, 2.8); cab(m, 3.35, 2.75, 2.2, .72, 2.1, RED, .5); m.box((0, -1.1, 1.95), (2.75, 6.5, 2.2), RED, .08)
    for s in (-1, 1):
        for y in (3.0, -1.7, -3.1): m.wheel(s * 1.18, y, .62, .44)
        m.box((s * 1.38, -.6, 1.35), (.02, 7.2 if 0 else 5.2, .2), WHITE, .005)
        for i in range(3): m.box((s * 1.385, .9 - i * 1.35, 2.2), (.03, 1.2, 1.15), GALV, .02)
        m.box((s * .8, 3.0, 3.05), (.5, .3, .2), (.03, .12, .9, .2, 0, 1), .05)
    m.box((0, -1, 3.12), (1.6, 5, .18), GALV, .03); m.cyl((0, .9, 3.1), (0, .9, 3.5), .2, GALV); m.cyl((0, .9, 3.5), (0, 2.8, 3.75), .11, RED, 10); m.cyl((0, 2.8, 3.75), (0, 3.1, 3.79), .16, STEEL, 10); rear(m, -4.37, 2.7, 1.1)
    m.box((0, 4.62, .95), (2.5, .35, .4), WHITE, .06)
def jeep(m):
    m.box((0, 0, .88), (1.85, 4.3, .55), OLIVE, .09); m.box((0, 1.45, 1.2), (1.7, 1.35, .2), OLIVE, .07, (.95, .92)); m.box((0, -.55, 1.5), (1.72, 2.5, .72), GLASS, .06, (.9, .84), (0, -.06)); m.box((0, -.63, 1.88), (1.55, 2.1, .07), OLIVE, .03)
    for s in (-1, 1):
        for y in (.62, -.62, -1.72): m.cyl((s * .84, y, 1.15), (s * .77, y * .86 - .08, 1.87), .045, OLIVE, 6)
        for y in (1.4, -1.35): m.wheel(s * .82, y, .41, .27); m.box((s * .86, y, .92), (.34, 1.05, .12), OLIVE, .04)
        m.box((s * .62, 2.16, 1.0), (.24, .05, .18), LAMPW, .03); m.box((s * .75, -2.16, .95), (.14, .04, .2), LAMPR, .02)
    m.box((0, 2.17, .97), (.8, .05, .28), BLACK, .02); m.box((0, 2.26, .68), (1.75, .16, .18), DGREY, .04); m.box((0, -2.22, .68), (1.75, .14, .18), DGREY, .04); m.tube([((0, -2.17, 1.12), .36), ((0, -2.4, 1.12), .36)], 18, TYRE); m.cyl((-.7, -1.9, 1.2), (-.75, -2.0, 3.0), .012, BLACK, 4)
def car(m):
    m.box((0, 0, .60), (1.76, 4.35, .52), PAINT, .14); m.box((0, -.25, 1.08), (1.60, 2.75, .56), GLASS, .10, (.82, .58), (0, -.12)); m.box((0, -.37, 1.375), (1.25, 1.5, .06), PAINT, .03)
    for s in (-1, 1):
        for a, b in ((1.08, .42), (-.35, -.35), (-1.6, -1.15)): m.cyl((s * .79, a, .85), (s * .645, b, 1.36), .035, PAINT, 6)
        for y in (1.35, -1.32): m.wheel(s * .76, y, .33, .22)
        m.box((s * .62, 2.15, .68), (.34, .08, .13), LAMPW, .03); m.box((s * .64, -2.15, .72), (.3, .08, .12), LAMPR, .03); m.box((s * .92, .75, .95), (.14, .1, .1), PAINT, .03)
    m.box((0, 2.17, .48), (1.0, .05, .16), BLACK, .02)
def tug(m):
    m.box((0, 0, .62), (1.9, 3.9, .55), YEL, .07); m.box((0, 1.15, .98), (1.8, 1.5, .24), YEL, .06); m.box((0, -1.35, .98), (1.8, 1.1, .24), YEL, .06)
    m.box((0, -.2, 1.15), (.5, .5, .5), BLACK, .05); m.box((.4, -.35, 1.05), (.5, .5, .12), BLACK, .04); m.box((.4, -.6, 1.3), (.5, .1, .5), BLACK, .04)
    for s in (-1, 1):
        for y in (1.25, -1.25): m.wheel(s * .85, y, .42, .3)
        for y in (.45, -.85): m.cyl((s * .8, y, 1.0), (s * .74, y - .05, 2.0), .04, DGREY, 6)
        m.box((s * .7, 1.97, .8), (.22, .05, .15), LAMPW, .02)
    m.box((0, -.25, 2.03), (1.65, 1.5, .07), YEL, .03); m.cyl((0, -.6, 2.07), (0, -.6, 2.22), .09, (.7, .3, .02, .3, 0, 1), 10)
    m.cyl((0, 1.9, .45), (0, 4.6, .32), .05, YEL, 8); m.box((0, 4.6, .32), (.7, .12, .12), YEL, .02); m.wheel(.25, 3.4, .16, .1); m.wheel(-.25, 3.4, .16, .1)
def bomb(m, x, y, z, L=2.4, r=.18):
    m.tube([((x, y + L / 2, z), .02), ((x, y + L * .42, z), r * .6), ((x, y + L * .28, z), r * .95), ((x, y + L * .1, z), r), ((x, y - L * .2, z), r * .9), ((x, y - L * .42, z), r * .55), ((x, y - L * .46, z), r * .5)], 14, OLIVE); m.tube([((x, y + L * .29, z), r * .97), ((x, y + L * .26, z), r * .99)], 14, YEL, False)
    for k in range(4):
        with m.push((x, y - L * .4, z), ry=45 + 90 * k): m.box((0, 0, r * .9), (.012, L * .16, r * 1.1), OLIVE, .003)
def loader(m):
    m.box((0, -.6, .55), (1.5, 2.2, .5), YEL, .06); m.box((-.4, -1.0, .95), (.6, .9, .4), YEL, .05); m.box((.35, -.8, .9), (.5, .5, .12), BLACK, .04); m.box((.35, -1.05, 1.15), (.5, .1, .45), BLACK, .04)
    for s in (-1, 1):
        m.wheel(s * .72, -1.2, .34, .26); m.wheel(s * .6, .4, .28, .22); m.box((s * .38, 1.2, .62), (.12, 2.6, .14), YEL, .02)
    m.box((0, 2.3, .72), (.95, 1.0, .1), DGREY, .02); bomb(m, -.23, 2.2, .95); bomb(m, .23, 2.2, .95); m.cyl((.1, -.35, .8), (.2, -.5, 1.2), .02, BLACK, 6); m.tube([((.2, -.5, 1.2), .17), ((.21, -.52, 1.22), .17)], 12, BLACK)
def generator(m):
    m.box((0, 0, .95), (1.3, 2.4, 1.0), YEL, .06); m.box((0, 0, .38), (1.1, 2.6, .14), BLACK, .02)
    for s in (-1, 1):
        for y in (.75, -.75): m.wheel(s * .58, y, .26, .16)
        for i in range(6): m.box((s * .655, -.7 + i * .12, 1.0), (.02, .06, .5), BLACK, .005)
        m.box((s * .655, .6, 1.0), (.02, .8, .6), DGREY, .01)
    m.cyl((.35, -.7, 1.4), (.35, -.7, 1.7), .06, STEEL, 8); m.cyl((0, 1.25, .4), (0, 2.1, .3), .035, BLACK, 6); m.box((0, .5, 1.47), (.8, .5, .05), BLACK, .01)

# ---------- small things ----------
def person(m, arms):
    torso, legs = (HIVIS, KHAKI) if arms else (KHAKI, KHAKI)
    for s in (-1, 1):
        m.tube([((s * .10, 0, .88), .092), ((s * .12, .01, .5), .068), ((s * .125, -.01, .1), .055)], 9, legs); m.box((s * .125, .05, .05), (.10, .28, .10), BLACK, .03)
        if arms and s > 0: m.tube([((s * .2, 0, 1.42), .06), ((s * .36, .1, 1.62), .05), ((s * .3, .22, 1.88), .042)], 8, torso); m.box((s * .3, .24, 1.96), (.08, .05, .14), SKIN, .02)
        else: m.tube([((s * .2, 0, 1.42), .06), ((s * .27, -.02, 1.15), .05), ((s * .24, .12, .92), .042)], 8, torso); m.box((s * .24, .15, .86), (.07, .08, .12), SKIN, .02)
    m.loft_v = None
    m.tube([((0, 0, .84), .14), ((0, 0, .95), .155), ((0, 0, 1.15), .15), ((0, 0, 1.35), .19), ((0, 0, 1.46), .15), ((0, 0, 1.51), .06)], 12, torso)
    if arms: m.tube([((0, 0, 1.12), .165), ((0, 0, 1.17), .168)], 12, WHITE, False)
    m.tube([((0, 0, 1.5), .055), ((0, .01, 1.56), .06)], 8, SKIN); m.tube([((0, .01, 1.54), .05), ((0, .015, 1.6), .088), ((0, .01, 1.68), .098), ((0, 0, 1.75), .08), ((0, 0, 1.785), .02)], 12, SKIN)
    m.tube([((0, 0, 1.68), .104), ((0, 0, 1.75), .092), ((0, 0, 1.80), .03)], 12, HIVIS if arms else OLIVE)
    for s in (-1, 1): m.box((s * .105, 0, 1.66), (.045, .08, .10), BLACK, .02)
def crew_a(m): person(m, True)
def crew_b(m): person(m, False)
def cone(m): m.box((0, 0, .02), (.38, .38, .04), BLACK, .01); m.tube([((0, 0, .04), .14), ((0, 0, .28), .085)], 12, ORANGE); m.tube([((0, 0, .28), .086), ((0, 0, .42), .058)], 12, WHITE); m.tube([((0, 0, .42), .058), ((0, 0, .68), .022)], 12, ORANGE)
def extinguisher(m):
    m.drum((0, 0, .32), (0, 0, 1.12), .2, RED, 14, .1); m.cyl((0, 0, 1.1), (0, 0, 1.25), .05, STEEL, 8); m.wheel(.27, -.05, .17, .07); m.wheel(-.27, -.05, .17, .07); m.cyl((-.2, -.2, .3), (-.2, -.28, 1.2), .018, BLACK, 6); m.cyl((.2, -.2, .3), (.2, -.28, 1.2), .018, BLACK, 6); m.cyl((-.2, -.28, 1.2), (.2, -.28, 1.2), .02, BLACK, 6)
def ladder(m):   # leans towards +y
    for s in (-1, 1):
        m.cyl((s * .28, -1.5, .15), (s * .28, 0, 2.7), .03, YEL, 6); m.cyl((s * .28, -.1, .1), (s * .28, -.02, 2.7), .03, YEL, 6); m.cyl((s * .28, -1.5, .15), (s * .28, -.1, .15), .025, YEL, 6); m.wheel(s * .33, -1.4, .1, .05); m.wheel(s * .33, -.15, .1, .05); m.cyl((s * .28, -.9, 2.1), (s * .28, 0, 3.5), .02, YEL, 6)
    for i in range(9): t = (i + .7) / 9.4; m.box((0, -1.5 + 1.5 * t, .15 + 2.55 * t), (.56, .16, .03), STEEL, .008)
    m.box((0, .15, 2.72), (.62, .5, .04), STEEL, .01)
def crate(m):
    m.box((0, 0, .62), (1.5, 1.1, .85), OLIVE, .02); [m.box((x, 0, .1), (.12, 1.1, .16), WOOD, .01) for x in (-.6, 0, .6)]
    for x in (-.55, .55): m.box((x, 0, .62), (.1, 1.14, .89), KHAKI, .01)
    for s in (-1, 1): m.box((0, s * .555, .66), (.35, .02, .14), YEL, .003); m.box((s * .76, 0, .7), (.03, .25, .05), BLACK, .01)
def container(c):
    def f(m):
        L, w, h = 6.06, 2.44, 2.55
        for s in (-1, 1):
            vs, n = [], 44
            for i in range(n + 1):
                y = -L / 2 + .1 + (L - .2) * i / n; o = .03 if (i // 2) % 2 else -.015; vs += [(s * (w / 2 - .04 + o), y, .18), (s * (w / 2 - .04 + o), y, h - .12)]
            fs = [[2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1] for i in range(n)]; m.add(vs, fs if s > 0 else [q[::-1] for q in fs], c)
            for y in (-1, 1): m.box((s * (w / 2 - .06), y * (L / 2 - .06), h / 2), (.14, .14, h), c, .015)
            for z in (.09, h - .06): m.box((s * (w / 2 - .06), 0, z), (.12, L, .14), c, .015)
            m.box((s * .6, L / 2 - .05, h / 2), (1.14, .05, h - .3), c, .01); [m.cyl((s * (.3 + k * .5), L / 2 + .01, .2), (s * (.3 + k * .5), L / 2 + .01, h - .2), .022, GALV, 6) for k in (0, 1)]
        m.box((0, 0, h - .05), (w - .1, L - .1, .06), c, .01); m.box((0, -L / 2 + .05, h / 2), (w - .1, .05, h - .2), c, .01); m.box((0, 0, .1), (w - .1, L - .1, .1), BLACK, .01)
    return f
container_a = container((.09, .10, .065, .6, 0, 0)); container_b = container((.24, .23, .20, .6, 0, 0)); container_c = container((.17, .055, .03, .65, 0, 0))
def blast_wall(m): m.box((0, 0, .25), (3.0, 1.5, .5), CONC, .05, (1, .5)); m.box((0, 0, 1.8), (3.0, .42, 2.75), CONC, .05, (1, .7)); [m.cyl((x, 0, 3.15), (x, 0, 3.3), .03, STEEL, 6) for x in (-1, 1)]
def barrier(m): m.box((0, 0, .16), (4.0, .6, .3), CONC, .04, (1, .75)); m.box((0, 0, .55), (4.0, .32, .55), CONC, .04, (1, .6)); m.box((0, -.165, .5), (1.2, .02, .14), RED, .005)
def mast(m):
    m.tube([((0, 0, 0), .34), ((0, 0, 8), .27), ((0, 0, 16), .2), ((0, 0, 24.3), .13)], 12, GALV); m.box((0, 0, .2), (1.1, 1.1, .4), CONC, .04); m.box((0, -.3, 1.3), (.35, .25, .9), GALV, .03)
    m.box((0, 0, 24.3), (3.2, 1.0, .08), GALV, .02); [m.cyl((-.05 + .3, -.45, .5), (.25, -.3, 24.2), .02, GALV, 4)]
    for x in (-1.3, -.65, 0, .65, 1.3):
        for z in (24.7,):
            with m.push((x, .35, z), rx=-28): m.box((0, 0, 0), (.52, .25, .42), DGREY, .04); m.box((0, .135, 0), (.44, .02, .34), LAMPW, .01)
    for x in (-1.6, 1.6): m.cyl((x, -.5, 24.3), (x, -.5, 25.3), .025, GALV, 5)
    m.cyl((-1.6, -.5, 25.3), (1.6, -.5, 25.3), .025, GALV, 5)
def street(m):   # arm reaches to -y side of the road frame: yaw follows the road
    m.tube([((0, 0, 0), .10), ((0, 0, 4), .08), ((0, 0, 7.5), .055)], 8, GALV); m.tube([((0, 0, 7.5), .05), ((0, .5, 7.85), .045), ((0, 1.7, 7.95), .04)], 6, GALV); m.box((0, 1.75, 7.9), (.28, .75, .12), DGREY, .04); m.box((0, 1.75, 7.83), (.2, .55, .02), LAMPW, .005)
def flagpole(m): m.tube([((0, 0, 0), .09), ((0, 0, 11), .045)], 10, WHITE); m.tube([((0, 0, 11), .03), ((0, 0, 11.1), .09), ((0, 0, 11.2), .02)], 10, (.5, .35, .08, .3, .9, 0)); m.box((0, 0, .1), (.8, .8, .2), CONC, .03)
def windsock(m):
    m.tube([((0, 0, 0), .08), ((0, 0, 6.6), .05)], 8, ORANGE); [m.tube([((0, 0, a), .085), ((0, 0, a + 1.1), .078)], 8, WHITE) for a in (1.1, 3.3)]; m.cyl((0, 0, .02), (0, 0, .06), 3.2, CONC, 32); m.box((0, 0, 6.7), (.3, .3, .1), LAMPW, .02)
def antenna(m):
    for k in range(3):
        a = math.radians(90 + 120 * k); b = a + math.radians(120); p = lambda t, z: (.55 * math.cos(t), .55 * math.sin(t), z)
        for i in range(10): m.cyl(p(a, i * 6), p(a, i * 6 + 6), .045, WHITE if i % 2 else RED, 5)
        for i in range(30): m.cyl(p(a, i * 2), p(b, i * 2 + 2), .02, WHITE if (i // 3) % 2 else RED, 4)
        for h, r in ((30, 14), (57, 24)): m.cyl((.5 * math.cos(a), .5 * math.sin(a), h), (r * math.cos(a), r * math.sin(a), 0), .012, STEEL, 3); m.box((r * math.cos(a), r * math.sin(a), .2), (.6, .6, .5), CONC, .03)
    m.cyl((0, 0, 60), (0, 0, 63), .03, WHITE, 6); [m.box((.6, 0, z), (.1, .3, 1.6), WHITE, .03) for z in (52, 44)]
def beacon(m):
    for x in (-1, 1):
        for y in (-1, 1): m.cyl((x * 1.6, y * 1.6, 0), (x * .8, y * .8, 24.5), .09, GALV, 6)
    for i in range(6):
        z0, z1 = i * 4.08, i * 4.08 + 4.08; r0, r1 = 1.6 - .8 * z0 / 24.5, 1.6 - .8 * z1 / 24.5
        for k in range(4):
            with m.push(rz=90 * k): m.cyl((-r0, r0, z0), (r1, r1, z1), .04, GALV, 4); m.cyl((r0, r0, z0), (-r1, r1, z1), .04, GALV, 4); m.cyl((-r1, r1, z1), (r1, r1, z1), .04, GALV, 4)
    m.box((0, 0, 24.6), (2.4, 2.4, .12), GALV, .02); m.drum((0, -.5, 26.1), (0, .5, 26.1), .5, DGREY, 16, .06); m.cyl((0, .5, 26.1), (0, .54, 26.1), .42, LAMPW, 16); m.cyl((0, 0, 24.6), (0, 0, 25.7), .15, DGREY, 8)
def lamp_edge(m): m.cyl((0, 0, 0), (0, 0, .22), .035, YEL, 8); m.cyl((0, 0, .22), (0, 0, .27), .09, STEEL, 10); m.tube([((0, 0, .27), .075), ((0, 0, .36), .07), ((0, 0, .40), .03)], 10, LAMPW)
def lamp_taxi(m): m.cyl((0, 0, 0), (0, 0, .22), .03, BLACK, 6); m.tube([((0, 0, .22), .06), ((0, 0, .32), .055), ((0, 0, .36), .02)], 8, (.01, .06, .7, .2, 0, 1))
def approach_bar(m):   # origin 1 m under the bar
    m.box((0, 0, .95), (4.2, .1, .1), ORANGE, .02); [m.cyl((x, 0, .95), (x, 0, -6), .05, ORANGE, 6) for x in (-1.2, 1.2)]
    for x in (-1.6, -.8, 0, .8, 1.6): m.cyl((x, -.1, 1.08), (x, .1, 1.08), .1, DGREY, 8)
def papi(m): m.box((0, 0, .55), (1.1, 1.3, .3), ORANGE, .04); [m.cyl((x, y, 0), (x, y, .45), .04, STEEL, 6) for x in (-.4, .4) for y in (-.4, .4)]; m.box((0, -.66, .55), (.8, .02, .16), GLASS, .005); m.box((0, 0, .03), (1.6, 1.6, .06), CONC, .01)
def launcher(m):   # four tubes on a trailer, raised towards +y
    m.box((0, -.4, .95), (2.3, 6.4, .3), OLIVE, .04); m.box((0, 3.4, .85), (.3, 1.6, .2), DGREY, .03)
    for s in (-1, 1):
        for y in (-1.2, -2.3): m.wheel(s * 1.0, y, .5, .34)
        for y in (-3.0, 2.2): m.box((s * 1.7, y, .6), (1.4, .22, .18), OLIVE, .03); m.cyl((s * 2.3, y, 0), (s * 2.3, y, .9), .08, STEEL, 8); m.cyl((s * 2.3, y, 0), (s * 2.3, y, .06), .3, DGREY, 12)
        m.cyl((s * .5, .9, 1.1), (s * .5, .1, 2.6), .09, STEEL, 8)
    with m.push((0, -2.2, 1.35), rx=52):
        for x in (-.56, .56):
            for z in (.55, 1.65):
                m.box((x, 2.6, z), (1.02, 5.9, 1.02), OLIVE, .05); m.box((x, 5.57, z), (.9, .05, .9), DGREY, .02)
                for y in (.6, 2.6, 4.6): m.box((x, y, z), (1.07, .12, 1.07), KHAKI, .02)
        m.box((0, 2.4, -.03), (1.6, 5, .16), DGREY, .03)
def radar_truck(m):
    chassis(m, 8.4, 2.4); cab(m, 3.35, 2.4, 1.95, .62, 1.75, OLIVE); m.box((0, -.3, 1.7), (2.35, 3.2, 1.7), OLIVE, .06); m.box((0, -2.9, 1.0), (2.35, 2.2, .25), OLIVE, .03)
    for s in (-1, 1):
        for y in (3.35, -1.6, -2.75): m.wheel(s * 1.02, y, .5, .36)
    m.cyl((0, -2.9, 1.1), (0, -2.9, 2.7), .35, DGREY, 14)
    with m.push((0, -2.9, 2.6), rx=-18): m.box((0, 0, 1.6), (3.4, .35, 3.0), OLIVE, .05); m.box((0, -.19, 1.6), (3.1, .04, 2.7), KHAKI, .01); [m.box((x, -.22, 1.6), (.04, .03, 2.6), DGREY, .005) for x in np_range(-1.4, 1.4, 9)]
    rear(m, -4.15, 2.4, .85)
def np_range(a, b, n): return [a + (b - a) * i / (n - 1) for i in range(n)]
def berm(m): m.box((0, 0, .9), (17.5, 7.4, 2.2), (.052, .068, .024, .95, 0, 0), .5, (.93, .28))
SEG = {'0': 'abcdef', '1': 'bc', '2': 'abged', '3': 'abgcd', '4': 'fgbc', '5': 'afgcd', '6': 'afgedc', '7': 'abc', '8': 'abcdefg', '9': 'abfgcd', 'A': 'efabcg', '-': 'g', 'B': 'fedcg'}
def sign(txt, bg, fg, w):
    def f(m):
        for x in (-w / 2 + .2, w / 2 - .2): m.cyl((x, 0, 0), (x, 0, .3), .04, YEL, 6)
        m.box((0, 0, .72), (w, .16, .85), BLACK, .02)
        for side in (-1, 1):
            with m.push(rz=0 if side < 0 else 180):
                m.box((0, -.085, .72), (w - .08, .02, .77), bg, .004); n = len(txt); cw = .42
                for i, c in enumerate(txt):
                    x = (i - (n - 1) / 2) * cw; a, b = .13, .21
                    for s in SEG[c]: cx, cz, hor = {'a': (0, b, 1), 'g': (0, 0, 1), 'd': (0, -b, 1), 'f': (-a, b / 2, 0), 'b': (a, b / 2, 0), 'e': (-a, -b / 2, 0), 'c': (a, -b / 2, 0)}[s]; m.box((x + cx, -.1, .72 + cz), (.32, .012, .06) if hor else (.06, .012, .27), fg, .001)
    return f
sign_hold = sign('36-18', (.42, .02, .012, .5, 0, .9), (.8, .8, .78, .5, 0, .9), 2.5); sign_taxi = sign('A', (.02, .02, .02, .5, 0, .9), (.7, .42, .03, .5, 0, .9), 1.1); sign_dist = sign('3', (.02, .02, .02, .5, 0, .9), (.8, .8, .78, .5, 0, .9), 1.1)

NAMES = ['transport', 'helicopter', 'fuel_truck', 'truck', 'fire_truck', 'jeep', 'car', 'tug', 'loader', 'generator', 'crew_a', 'crew_b', 'cone', 'extinguisher', 'ladder', 'crate', 'container_a', 'container_b', 'container_c', 'blast_wall', 'barrier', 'mast', 'street', 'flagpole', 'windsock', 'antenna', 'beacon', 'lamp_edge', 'lamp_taxi', 'approach_bar', 'papi', 'sign_hold', 'sign_taxi', 'sign_dist', 'launcher', 'radar_truck', 'berm']
if __name__ == '__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in NAMES: q = Mod(); globals()[n](q); finish(q, n)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_materials='NONE', export_vertex_color='ACTIVE', export_yup=True, export_apply=False)
