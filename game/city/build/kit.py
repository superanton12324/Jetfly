# Mesh kit for the city bake. Everything is collected per 512 m cell and detail level, in world metres.
# Facade vertices: UV = metres along the wall from its left end, metres above the foot of the tier; UV2 = width and height of the wall;
# COLOR = style / 255, colour variant, seed, kind / 255. Prop vertices: COLOR = colour (linear), a = kind / 255.
import math, struct, json
import numpy as np
from plan import LEVEL
CELL = 512.0
WALL, BLANK, ROOF, TRIM, METAL, RED, NEON, DARK, GREEN = range(9)      # kinds of facade surfaces; WALL has windows
faces = {}      # (cx, cz, set) -> flat lists; set 0 masses, 1 details, 2 far shapes, 3 props, 4 small props
solids = []     # boxes [x, y, z, sx, sy, sz, yaw]; hulls as point lists
hulls = []
inst = {}       # model -> list of [x, y, z, yaw, sx, sy, sz, c0, c1, c2, c3]
glows = []      # x y z size r g b blink
heights = []    # polygons with their top, for the shadow map: (poly, top, bottom)
_shape = None   # while a model is recorded

def cell_of(x, z): return int(math.floor(x / CELL)), int(math.floor(z / CELL))
def _bin(x, z, s):
    k = cell_of(x, z) + (s,); b = faces.get(k)
    if b is None: b = faces[k] = ([], [], [], [], [])
    return b
_home = [None]
def home(x, z): _home[0] = (x, z)      # all faces of one building go to one cell

def quad(p, n, uv, uv2, c, s):
    """p: 4 corners in order round the face."""
    h = _home[0] or (p[0][0], p[0][2]); b = _bin(h[0], h[1], s)
    ax, ay, az = p[1][0] - p[0][0], p[1][1] - p[0][1], p[1][2] - p[0][2]; bx, by, bz = p[2][0] - p[0][0], p[2][1] - p[0][1], p[2][2] - p[0][2]
    if (ay * bz - az * by) * n[0] + (az * bx - ax * bz) * n[1] + (ax * by - ay * bx) * n[2] > 0: p = p[::-1]; uv = uv[::-1]      # Godot's front faces run clockwise
    for q in p: b[0].extend(q)
    b[1].extend(n); b[2].extend([v for t in uv for v in t]); b[3].extend(uv2); b[4].extend(c)

# ---- polygons: convex, any order
def area(p): return .5 * sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(p, p[1:] + p[:1]))
def ccw(p): return p if area(p) > 0 else p[::-1]
def centre(p): return sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p)
def rect(x0, z0, x1, z1): return [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
def ngon(cx, cz, rx, rz, n, a0=0.0): return [(cx + rx * math.cos(a0 + 2 * math.pi * i / n), cz + rz * math.sin(a0 + 2 * math.pi * i / n)) for i in range(n)]
def bounds(p): x = [q[0] for q in p]; z = [q[1] for q in p]; return min(x), min(z), max(x), max(z)
def is_rect(p):
    if len(p) != 4: return False
    x0, z0, x1, z1 = bounds(p); return all((abs(q[0] - x0) < .01 or abs(q[0] - x1) < .01) and (abs(q[1] - z0) < .01 or abs(q[1] - z1) < .01) for q in p)
def clip(p, a, b, c):
    """The part of p where a x + b z <= c."""
    out = []
    for i, q in enumerate(p):
        r = p[(i + 1) % len(p)]; dq, dr = a * q[0] + b * q[1] - c, a * r[0] + b * r[1] - c
        if dq <= 0: out.append(q)
        if (dq < 0) != (dr < 0) and abs(dq - dr) > 1e-9: t = dq / (dq - dr); out.append((q[0] + (r[0] - q[0]) * t, q[1] + (r[1] - q[1]) * t))
    o = []
    for q in out:
        if not o or math.hypot(q[0] - o[-1][0], q[1] - o[-1][1]) > .05: o.append(q)
    while len(o) > 1 and math.hypot(o[0][0] - o[-1][0], o[0][1] - o[-1][1]) < .05: o.pop()
    return o if len(o) > 2 else []
def inset(p, d):
    """Convex polygon with every side moved in by d (a number or one for each side); negative = out. Empty when nothing is left."""
    p = ccw(p); n = len(p); L = []
    for i in range(n):
        a, b = p[i], p[(i + 1) % n]; ex, ez = b[0] - a[0], b[1] - a[1]; l = math.hypot(ex, ez) or 1; di = d if not hasattr(d, "__len__") else d[i]
        L.append((ez / l, -ex / l, (ez * a[0] - ex * a[1]) / l - di))
    if min(d if hasattr(d, "__len__") else [d]) >= 0:
        q = p
        for l in L:
            q = clip(q, *l)
            if not q: return []
        return q if area(ccw(q)) > 4 else []
    out = []
    for i in range(n):
        (a, b, c), (e, f, g) = L[i - 1], L[i]; det = a * f - b * e
        out.append(((c * f - b * g) / det, (a * g - c * e) / det) if abs(det) > 1e-6 else p[i])
    return out
def chamfer(p, d):
    p = ccw(p); out = []
    for i, q in enumerate(p):
        for r in (p[i - 1], p[(i + 1) % len(p)]): l = math.hypot(r[0] - q[0], r[1] - q[1]) or 1; k = min(d / l, .49); out.append((q[0] + (r[0] - q[0]) * k, q[1] + (r[1] - q[1]) * k))
    return out
def turn(p, a, k=1.0):
    cx, cz = centre(p); c, s = math.cos(a) * k, math.sin(a) * k; return [(cx + (q[0] - cx) * c - (q[1] - cz) * s, cz + (q[0] - cx) * s + (q[1] - cz) * c) for q in p]
def move(p, dx, dz): return [(q[0] + dx, q[1] + dz) for q in p]
def scale(p, k): return turn(p, 0, k)

# ---- faces of buildings
def col(style, var, seed, kind): return (style / 255., var, seed, kind / 255.)
def walls(p, y0, y1, style, var, seed, kind=WALL, s=0, blank=(), foot=None):
    """blank: sides without windows (numbers of the sides of ccw(p))."""
    p = ccw(p); n = len(p); foot = y0 if foot is None else foot
    for i in range(n):
        a, b = p[i], p[(i + 1) % n]; ex, ez = b[0] - a[0], b[1] - a[1]; w = math.hypot(ex, ez)
        if w < .05: continue
        nx, nz = ez / w, -ex / w
        quad([(a[0], y0, a[1]), (b[0], y0, b[1]), (b[0], y1, b[1]), (a[0], y1, a[1])], (nx, 0, nz), [(0, y0 - foot), (w, y0 - foot), (w, y1 - foot), (0, y1 - foot)], (w, y1 - foot), col(style, var, seed, BLANK if i in blank and kind == WALL else kind), s)
def cap(p, y, style, var, seed, kind=ROOF, s=0, down=False):
    p = ccw(p); n = (0, -1. if down else 1., 0); x0, z0, x1, z1 = bounds(p); c = col(style, var, seed, kind)
    for i in range(1, len(p) - 1, 2):
        q = [p[0], p[i], p[i + 1], p[i + 2] if i + 2 < len(p) else p[i + 1]]
        quad([(a[0], y, a[1]) for a in q], n, [(a[0] - x0, a[1] - z0) for a in q], (x1 - x0, z1 - z0), c, s)
def solid(p, y0, y1):
    """Collision and shadow height."""
    if y1 - y0 < .5: return
    if is_rect(p): x0, z0, x1, z1 = bounds(p); solids.append((( x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, 0.))
    else: hulls.append([(q[0], y, q[1]) for y in (y0, y1) for q in p])
    heights.append((p, y1, y0))
def prism(p, y0, y1, style, var, seed, blank=(), roof=ROOF, foot=None, hard=True, s=0, kind=WALL):
    if len(p) < 3 or y1 <= y0: return
    walls(p, y0, y1, style, var, seed, kind, s, blank, foot)
    if roof is not None: cap(p, y1, style, var, seed, roof, s)
    if hard: solid(p, y0, y1)
def taper(p0, y0, p1, y1, style, var, seed, kind=WALL, roof=ROOF, s=0, hard=True):
    """Sides from polygon p0 at y0 to p1 (same number of corners) at y1."""
    n = len(p0); cx, cz = centre(p0)
    for i in range(n):
        a, b, c, d = p0[i], p0[(i + 1) % n], p1[(i + 1) % n], p1[i]
        A, B, C, D = np.array((a[0], y0, a[1])), np.array((b[0], y0, b[1])), np.array((c[0], y1, c[1])), np.array((d[0], y1, d[1]))
        m = np.cross(C - A, D - B); l = np.linalg.norm(m)
        if l < 1e-6: continue
        m = m / l; mid = (A + B + C + D) / 4
        if m[0] * (mid[0] - cx) + m[2] * (mid[2] - cz) + m[1] * .01 < 0: m = -m
        w0, w1 = np.linalg.norm(B - A), np.linalg.norm(C - D); w = max(w0, w1); h = float(np.linalg.norm((C + D - A - B) / 2))
        quad([tuple(A), tuple(B), tuple(C), tuple(D)], tuple(m), [((w - w0) / 2, 0), ((w + w0) / 2, 0), ((w + w1) / 2, h), ((w - w1) / 2, h)], (w, h), col(style, var, seed, kind), s)
    if roof is not None and abs(area(p1)) > 1: cap(p1, y1, style, var, seed, roof, s)
    if hard: hulls.append([(q[0], y0, q[1]) for q in p0] + [(q[0], y1, q[1]) for q in p1]); heights.append((scale(p0, .8), y0 + (y1 - y0) * .5, y0)); heights.append((p1, y1, y0))
def triangle(p, n, uv, uv2, c, s): quad([p[0], p[1], p[2], p[2]], n, [uv[0], uv[1], uv[2], uv[2]], uv2, c, s)
def ledge(p, y, h, out, style, var, seed, kind=TRIM, s=1):
    """A band round the building that stands out."""
    p = ccw(p); q = inset(p, -out); n = len(p); c = col(style, var, seed, kind)
    for i in range(n):
        j = (i + 1) % n; a, b, d, e = p[i], p[j], q[j], q[i]; ex, ez = b[0] - a[0], b[1] - a[1]; w = math.hypot(ex, ez)
        if w < .4: continue
        nx, nz = ez / w, -ex / w
        quad([(e[0], y, e[1]), (d[0], y, d[1]), (d[0], y + h, d[1]), (e[0], y + h, e[1])], (nx, 0, nz), [(0, 0), (w, 0), (w, h), (0, h)], (w, h), c, s)
        quad([(a[0], y + h, a[1]), (b[0], y + h, b[1]), (d[0], y + h, d[1]), (e[0], y + h, e[1])], (0, 1, 0), [(0, 0), (w, 0), (w, out), (0, out)], (w, out), c, s)
        quad([(a[0], y, a[1]), (b[0], y, b[1]), (d[0], y, d[1]), (e[0], y, e[1])], (0, -1, 0), [(0, 0), (w, 0), (w, out), (0, out)], (w, out), c, s)
def parapet(p, y, h, style, var, seed, t=.35, s=1, kind=BLANK):
    """A low wall round the roof."""
    p = ccw(p); q = inset(p, t); n = len(p)
    if len(q) != n: return
    c = col(style, var, seed, kind); ct = col(style, var, seed, TRIM)
    for i in range(n):
        j = (i + 1) % n; a, b, d, e = p[i], p[j], q[j], q[i]; ex, ez = b[0] - a[0], b[1] - a[1]; w = math.hypot(ex, ez)
        if w < .4: continue
        nx, nz = ez / w, -ex / w
        quad([(a[0], y, a[1]), (b[0], y, b[1]), (b[0], y + h, b[1]), (a[0], y + h, a[1])], (nx, 0, nz), [(0, 0), (w, 0), (w, h), (0, h)], (w, h), c, s)
        quad([(e[0], y, e[1]), (d[0], y, d[1]), (d[0], y + h, d[1]), (e[0], y + h, e[1])], (-nx, 0, -nz), [(0, 0), (w, 0), (w, h), (0, h)], (w, h), c, s)
        quad([(a[0], y + h, a[1]), (b[0], y + h, b[1]), (d[0], y + h, d[1]), (e[0], y + h, e[1])], (0, 1, 0), [(0, 0), (w, 0), (w, t), (0, t)], (w, t), ct, s)

# ---- things made of painted boxes and bars (bridges, cranes, ships): own material, colour in the vertices
PAINT, STEEL, CONCRETE, LAMP, REDLAMP, GLASSY, STONE, CABLE, WOOD, DECK, BODY, SIGN, HEAD, TAIL, LEAF = range(15)      # BODY takes a colour from the instance, SIGN a picture
class Frame:
    """Local axes for props: o + x r + y u + z f."""
    def __init__(self, o=(0, 0, 0), yaw=0.0): self.o = np.array(o, float); c, s = math.cos(yaw), math.sin(yaw); self.m = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]); self.yaw = yaw
    def __call__(self, p): return self.o + self.m @ np.asarray(p, float)
I = Frame()
def pface(P, c, kind, s, uv=None):
    P = [tuple(float(v) for v in p) for p in P]; a, b, d = np.array(P[0]), np.array(P[1]), np.array(P[2]); n = np.cross(np.array(P[2]) - a, np.array(P[3]) - b); l = np.linalg.norm(n)
    if l < 1e-9: return
    n = n / l; w, h = np.linalg.norm(b - a), np.linalg.norm(np.array(P[3]) - a)
    return P, tuple(n), uv or [(0, 0), (w, 0), (w, h), (0, h)], (w, h), (c[0], c[1], c[2], kind / 255.)
def hexa(P, c, kind=PAINT, s=3, skip=()):
    """8 corners: 0-3 bottom round, 4-7 top above them."""
    P = [np.asarray(p, float) for p in P]; mid = sum(P) / 8
    for i, f in enumerate(((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (0, 1, 2, 3))):
        if i in skip: continue
        q = pface([P[k] for k in f], c, kind, s)
        if q is None: continue
        n = np.array(q[1]); m = sum(P[k] for k in f) / 4 - mid
        quad(q[0], tuple(n if n @ m > 0 else -n), q[2], q[3], q[4], s + 10)
def box(F, x0, y0, z0, x1, y1, z1, c, kind=PAINT, s=3, hard=False, skip=()):
    hexa([F(p) for p in ((x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), (x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1))], c, kind, s, skip)
    if hard: m = F(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)); solids.append((m[0], m[1], m[2], abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), F.yaw))
def bar(a, b, w, h, c, kind=STEEL, s=3, up=(0, 1, 0), ends=False, hard=False):
    """A beam from a to b, w wide, h high."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; l = np.linalg.norm(d)
    if l < 1e-6: return
    d = d / l; r = np.cross(d, up)
    if np.linalg.norm(r) < 1e-3: r = np.cross(d, (1, 0, 0))
    r = r / np.linalg.norm(r); u = np.cross(r, d); r, u = r * w / 2, u * h / 2
    hexa([a - r - u, a + r - u, b + r - u, b - r - u, a - r + u, a + r + u, b + r + u, b - r + u], c, kind, s, () if ends else (0, 2))
    if hard: m = (a + b) / 2; hulls.append([tuple(q) for q in (a - r - u, a + r - u, a - r + u, a + r + u, b - r - u, b + r - u, b - r + u, b + r + u)])
def tube(F, x, z, y0, y1, r0, r1, c, kind=PAINT, n=10, s=3, top=True, hard=False):
    P = [F((x + r0 * math.cos(2 * math.pi * i / n), y0, z + r0 * math.sin(2 * math.pi * i / n))) for i in range(n)]; Q = [F((x + r1 * math.cos(2 * math.pi * i / n), y1, z + r1 * math.sin(2 * math.pi * i / n))) for i in range(n)]
    m = F((x, (y0 + y1) / 2, z))
    for i in range(n):
        j = (i + 1) % n; q = pface([P[i], P[j], Q[j], Q[i]], c, kind, s)
        if q: k = np.array(q[1]); e = (P[i] + P[j]) / 2 - m; e[1] = 0; quad(q[0], tuple(k if k @ e > 0 else -k), q[2], q[3], q[4], s + 10)
    if top and r1 > .02:
        for i in range(1, n - 1, 2): R = [Q[0], Q[i], Q[i + 1], Q[min(i + 2, n - 1)]]; quad([tuple(a) for a in R], (0, 1, 0), [(0, 0)] * 4, (1, 1), (c[0], c[1], c[2], kind / 255.), s + 10)
    if hard: r = max(r0, r1) * 1.7; solids.append((m[0], m[1], m[2], r, y1 - y0, r, F.yaw))
def srgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]; return tuple(v / 12.92 if v < .04045 else ((v + .055) / 1.055) ** 2.4 for v in c)

class record:
    """Faces made inside go to a model of their own instead of the city: with record("tank") as m: ..."""
    models = {}
    def __init__(self, name): self.name = name
    def __enter__(self): global faces, solids, hulls, heights; self.keep = (dict(faces), list(solids), list(hulls), list(heights), _home[0]); faces.clear(); _home[0] = (0, 0)
    def __exit__(self, *a):
        b = [[], [], [], [], []]
        for v in faces.values():
            for i in range(5): b[i].extend(v[i])
        record.models[self.name] = b; faces.clear(); faces.update(self.keep[0]); solids[:] = self.keep[1]; hulls[:] = self.keep[2]; heights[:] = self.keep[3]; _home[0] = self.keep[4]
def put(model, x, y, z, yaw=0.0, sx=1.0, sy=None, sz=None, c=(1, 1, 1, 0)): inst.setdefault(model, []).append((x, y, z, yaw, sx, sx if sy is None else sy, sx if sz is None else sz) + tuple(c))
def glow(x, y, z, size, c, blink=0.0): glows.append((x, y, z, size, c[0], c[1], c[2], blink))

def arrays(b):
    """[positions, normals, uv, uv2, colours] of a bin as arrays, four vertices a face."""
    v = np.array(b[0], np.float32).reshape(-1, 3); n = np.repeat(np.array(b[1], np.float32).reshape(-1, 3), 4, 0); uv = np.array(b[2], np.float32).reshape(-1, 2)
    return v, n, uv, np.repeat(np.array(b[3], np.float32).reshape(-1, 2), 4, 0), np.repeat(np.array(b[4], np.float32).reshape(-1, 4), 4, 0)
