"""Mesh kit for the fleet. All shapes are made in game axes: x right, y up, z back (nose = -z), metres.
A Part holds vertices, faces and per-vertex data. slot "skin" gets the painted textures (uv in metres, packed later);
slot "detail" has its colour in the vertices and roughness/metal in the uv. Node = what the game can move by itself."""
import bpy, math, os, json
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
FLEET = os.path.dirname(HERE)

def sm(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def pchip(xs, ys, x):
    xs, ys = np.asarray(xs, float), np.asarray(ys, float); x = np.clip(np.asarray(x, float), xs[0], xs[-1])
    h, d = np.diff(xs), np.diff(ys) / np.diff(xs); m = np.zeros_like(ys)
    for i in range(1, len(xs) - 1):
        if d[i-1] * d[i] > 0:
            a, b = 2*h[i] + h[i-1], h[i] + 2*h[i-1]; m[i] = (a + b) / (a/d[i-1] + b/d[i])
    m[0], m[-1] = d[0], d[-1]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(h) - 1); t = (x - xs[i]) / h[i]
    return (2*t**3 - 3*t**2 + 1)*ys[i] + (t**3 - 2*t**2 + t)*h[i]*m[i] + (-2*t**3 + 3*t**2)*ys[i+1] + (t**3 - t**2)*h[i]*m[i+1]

class Part:
    def __init__(s, v, f, slot='skin', name='', uv=None, st=None, col=(.5, .5, .5), rough=.5, metal=0., emit=0., chart=None):
        s.v = np.asarray(v, float).reshape(-1, 3); s.f = [tuple(int(i) for i in q) for q in f]; s.slot = slot; s.name = name; n = len(s.v)
        s.uv = np.zeros((n, 2)) if uv is None else np.asarray(uv, float).reshape(-1, 2)
        s.st = np.zeros((n, 2)) if st is None else np.asarray(st, float).reshape(-1, 2)
        s.col = np.broadcast_to(np.asarray(col, float), (n, 3)).copy(); s.rm = np.tile((rough, metal), (n, 1)).astype(float); s.emit = np.full(n, float(emit))
        s.chart = np.zeros(n, int) if chart is None else np.asarray(chart); s.sharp = 38
    def copy(s):
        import copy; return copy.deepcopy(s)
    def move(s, d): s.v = s.v + np.asarray(d, float); return s
    def scale(s, k): s.v = s.v * k; return s
    def turn(s, axis, deg, at=(0, 0, 0)):
        m = np.array(Matrix.Rotation(math.radians(deg), 3, Vector(axis))); s.v = (s.v - at) @ m.T + at; return s
    def flip(s): s.f = [q[::-1] for q in s.f]; return s
    def mirror(s):
        """The same part on the other side."""
        c = s.copy(); c.v[:, 0] *= -1; c.uv[:, 0] *= -1; c.f = [q[::-1] for q in c.f]; return c
    def paint(s, col=None, rough=None, metal=None, emit=None):
        if col is not None: s.col[:] = col
        if rough is not None: s.rm[:, 0] = rough
        if metal is not None: s.rm[:, 1] = metal
        if emit is not None: s.emit[:] = emit
        return s
    def tris(s): return sum(len(q) - 2 for q in s.f)

def join(parts, slot=None, name=None):
    v = []; f = []; o = 0; c = 0; ch = []
    for p in parts:
        v.append(p.v); f += [tuple(i + o for i in q) for q in p.f]; o += len(p.v); ch.append(p.chart + c); c += int(p.chart.max(initial=0)) + 1
    r = Part(np.concatenate(v), f, slot or parts[0].slot, name or parts[0].name)
    for k in ('uv', 'st', 'col', 'rm', 'emit'): setattr(r, k, np.concatenate([getattr(p, k) for p in parts]))
    r.chart = np.concatenate(ch); return r

def orient(p, ref):
    """Turns the faces so that they look along ref (one direction per vertex)."""
    a = 0.
    for q in p.f[::max(1, len(p.f)//400)]:
        x = p.v[list(q)]; n = np.cross(x[1] - x[0], x[2] - x[0])
        if len(q) > 3: n = n + np.cross(x[2] - x[0], x[3] - x[0])
        a += n @ ref[list(q)].mean(0)
    return p if a >= 0 else p.flip()

def grid(P, **k):
    """Skin over a (K, M, 3) grid of points; uv follows the lengths along both directions."""
    P = np.asarray(P, float); K, M = P.shape[:2]
    dv = np.linalg.norm(np.diff(P, axis=1), axis=-1); v = np.concatenate([np.zeros((K, 1)), np.cumsum(dv, 1)], 1); v -= v[:, -1:] / 2
    du = np.linalg.norm(np.diff(P, axis=0), axis=-1); u = np.concatenate([[0], np.cumsum(np.median(du, 1))])
    uv = np.stack([np.repeat(u[:, None], M, 1), v], -1)
    f = [(a*M + b, a*M + b + 1, (a+1)*M + b + 1, (a+1)*M + b) for a in range(K-1) for b in range(M-1)]
    st = k.pop('st', None)
    return Part(P.reshape(-1, 3), f, uv=uv, st=None if st is None else np.asarray(st).reshape(-1, 2), **k)

def cap(ring, out, **k):
    """Flat lid on a closed line of points."""
    r = np.asarray(ring, float)
    if np.linalg.norm(r[0] - r[-1]) < 1e-6: r = r[:-1]
    out = np.asarray(out, float); a = np.cross(out, (0, 1, 0) if abs(out[1]) < .9 * np.linalg.norm(out) else (0, 0, 1)); a /= np.linalg.norm(a); b = np.cross(out, a); b /= np.linalg.norm(b)
    n = len(r); h = n // 2; f = []           # strips across, better than one large polygon
    for i in range(h - 1 + n % 2):
        j0, j1 = i, i + 1; k0, k1 = n - 1 - i, n - 2 - i
        q = [j0, j1, k1, k0]; q = [x for i_, x in enumerate(q) if x not in q[:i_]]
        if len(q) > 2: f.append(q)
    p = Part(r, f, uv=np.stack([r @ a, r @ b], -1), **k); return orient(p, np.tile(out, (n, 1)))

class Body:
    """Smooth body from a table: station, half width, top, bottom, height of the widest point, exponent above, below[, middle x]."""
    def __init__(s, table, cg=0., rake=None):
        s.t = np.asarray(table, float); s.cg = cg; s.rake = rake
        if s.t.shape[1] == 7: s.t = np.concatenate([s.t, np.zeros((len(s.t), 1))], 1)
    def row(s, z): return [pchip(s.t[:, 0], s.t[:, k], z) for k in range(1, 8)]
    def at(s, st, a, off=0.):
        """st = station, a = turns: 0 belly, .25 right, .5 top, .75 left. off pushes outwards."""
        st, a = np.broadcast_arrays(np.asarray(st, float), np.asarray(a, float)); w, tp, bt, yc, nt, nb, cx = s.row(st)
        sx, c = np.sin(2*np.pi*a), -np.cos(2*np.pi*a); n = np.where(c >= 0, nt, nb)
        x = np.sign(sx) * np.abs(sx) ** (2/n) * (w + off); y = np.sign(c) * np.abs(c) ** (2/n) * (np.where(c >= 0, tp - yc, yc - bt) + off)
        z = st - s.cg
        if s.rake: z = z + s.rake(st, (y + yc))
        return np.stack([cx + x, yc + y, z], -1)
    def loft(s, stations, M=56, hole=None, a0=0., a1=1., **k):
        """hole = (station 0, station 1, turns 0, turns 1): faces left out, for a cockpit. The grid follows its edges."""
        S = np.asarray(sorted(set(np.round(stations, 4)) | (set(hole[:2]) if hole else set()))); A = np.linspace(a0, a1, M + 1)
        if hole:
            for h in hole[2:]: A[np.argmin(abs(A - h))] = h
        P = s.at(S[:, None], A[None, :]); st = np.stack(np.broadcast_arrays(S[:, None], A[None, :]), -1)
        p = grid(P, st=st, **k)
        if hole:
            c = [(st.reshape(-1, 2)[list(q)].mean(0)) for q in p.f]
            p.f = [q for q, m in zip(p.f, c) if not (hole[0] < m[0] < hole[1] and hole[2] < m[1] < hole[3])]
        w, tp, bt, yc, nt, nb, cx = s.row(S); mid = np.stack([cx, (tp + bt)/2, P[..., 2].mean(1)], -1)[:, None]
        return orient(p, (P - mid).reshape(-1, 3))
    def lid(s, st, back, M=56, **k): return cap(s.at(st, np.linspace(0, 1, M + 1)), (0, 0, 1 if back else -1), **k)
    def patch(s, s0, s1, a0, a1, off=.006, thick=.02, nu=10, nv=8, **k):
        """Panel that lies on the body: door, airbrake, frame."""
        S = np.linspace(s0, s1, nu + 1)[:, None]; A = np.linspace(a0, a1, nv + 1)[None]
        o = s.at(S, A, off); i = s.at(S, A, off - thick); m = s.at(S, A, -.3)
        return slab(o, i, (o - m).reshape(-1, 3), np.stack(np.broadcast_arrays(S, A), -1), **k)

def slab(o, i, out, st=None, **k):
    """Plate between an outer and an inner grid, with edges."""
    a = orient(grid(o, st=st, **k), out); b = orient(grid(i, st=st, **k), -out)
    rim = lambda G: np.concatenate([G[0, :-1], G[:-1, -1], G[-1, :0:-1], G[:0:-1, 0], G[:1, 0]])
    e = grid(np.stack([rim(o), rim(i)], 1), **k); c = rim(o).mean(0); q = rim(o); orient(e, np.repeat(q - c, 2, 0)); e.uv = e.uv[:, ::1]
    return join([a, b, e])

def foil(c, tc, camber=0., sharp=False):
    """Half thickness and mean line at chord fraction c."""
    c = np.asarray(c, float); r = .2969 if not sharp else .16
    y = 5 * tc * (r*np.sqrt(np.maximum(c, 0)) - (.1260 if not sharp else -.05)*c - (.3516 if not sharp else .42)*c**2 + (.2843 if not sharp else .32)*c**3 - (.1015 if not sharp else .11)*c**4)
    return np.maximum(y, 0), camber * 4 * c * (1 - c)

class Wing:
    """stations: rows of (x, y, z leading edge, chord, thickness ratio, twist in degrees, camber). Works for fins too: only the line matters."""
    def __init__(s, rows, flare=None, te=.004, sharp=False, cg=0., straight=True):
        s.r = np.asarray(rows, float); s.r[:, 2] -= cg; s.te = te; s.sharp = sharp; s.flare = flare
        d = np.linalg.norm(np.diff(s.r[:, :2], axis=0), axis=1); s.b = np.concatenate([[0], np.cumsum(d)]); s.straight = straight
        t = np.gradient(s.r[:, :2], s.b, axis=0) if len(s.b) > 2 else np.tile((s.r[-1, :2] - s.r[0, :2])/s.b[-1], (2, 1)); t /= np.linalg.norm(t, axis=1)[:, None]
        s.n = np.stack([-t[:, 1], t[:, 0]], -1)       # towards the upper side
        if s.r[-1, 0] < s.r[0, 0] - 1e-6: s.n = -s.n
    def _row(s, b):
        f = (lambda y: np.interp(b, s.b, y)) if s.straight else (lambda y: pchip(s.b, y, b))
        return [f(s.r[:, k]) for k in range(7)] + [f(s.n[:, 0]), f(s.n[:, 1])]
    def at(s, b, c, side, off=0.):
        """b = metres along the span, c = chord fraction, side = 1 upper .. -1 lower."""
        b, c, side = np.broadcast_arrays(*(np.asarray(q, float) for q in (b, c, side))); x, y, z, ch, tc, tw, cam, nx, ny = s._row(b)
        h, m = foil(c, tc, cam, s.sharp); h = h * ch + s.te/2 * np.clip(c*4, 0, 1) + off; m = m * ch; dz = c * ch
        if s.flare:                                  # soft joint with the body
            for b0, w, amount in ([s.flare] if not isinstance(s.flare[0], (tuple, list)) else s.flare):
                k = np.exp(-np.maximum(b - b0, 0) / w * 2.2); h = h + amount * k**2 * np.sqrt(np.clip(c * 6, 0, 1)) * np.clip((1 - c) * 5, 0.12, 1); dz = dz - amount * 1.4 * k**2 * (1 - c)
        a = np.radians(tw); o = m + side * h; q = (dz - .25*ch); yy = o * np.cos(a) - q * np.sin(a); zz = q * np.cos(a) + o * np.sin(a)
        return np.stack([x + nx*yy, y + ny*yy, z + .25*ch + zz], -1)
    def piece(s, b0, b1, c0=0., c1=1., nb=8, nc=14, ends=(True, True), gap=0., bs=None, **k):
        """Part of the wing between two span and two chord positions. c0 and c1 may be pairs (at b0, at b1)."""
        B = np.linspace(b0 + gap, b1 - gap, nb + 1) if bs is None else np.asarray(bs, float); t = (B - B[0]) / (B[-1] - B[0]); pair = lambda q: q if isinstance(q, (tuple, list)) else (q, q)
        c0, c1 = pair(c0), pair(c1); C0 = c0[0] + (c0[1] - c0[0])*t; C1 = c1[0] + (c1[1] - c1[0])*t
        w = (1 - np.cos(np.linspace(0, 1, nc + 1) * np.pi * (.5 if C0.max() < 1e-6 else 1))); w = w / w[-1]
        if C0.max() < 1e-6: w = .55*w + .45*w**2 if False else w
        up = C0[:, None] + (C1 - C0)[:, None] * w; rows = [s.at(B[:, None], up[:, ::-1], 1.)]; st = [np.stack(np.broadcast_arrays(B[:, None], up[:, ::-1]), -1)]
        if C0.max() > 1e-6:                           # rounded nose of a control surface
            for e in np.linspace(1, -1, 7)[1:-1]:
                q = C0 - .5 * np.sqrt(1 - e*e) * 2 * (np.linalg.norm(s.at(B, C0, 1.) - s.at(B, C0, -1.), axis=-1)/2) / s._row(B)[3]
                rows.append(s.at(B, q, e)[:, None]*1.0); st.append(np.stack([B, C0], -1)[:, None])
            rows.append(s.at(B[:, None], up, -1.)); st.append(np.stack(np.broadcast_arrays(B[:, None], up), -1))
        else: rows.append(s.at(B[:, None], up[:, 1:], -1.)); st.append(np.stack(np.broadcast_arrays(B[:, None], up[:, 1:]), -1))
        P = np.concatenate(rows, 1); S = np.concatenate(st, 1); S[..., 1] = S[..., 1] ; side = np.concatenate([np.ones(rows[0].shape[1]), -np.ones(P.shape[1] - rows[0].shape[1])])
        S = S.copy(); S[..., 1] *= side                 # st = (span, chord fraction), negative below
        mid = P.mean(1, keepdims=True); p = orient(grid(P, st=S, **k), (P - (P[:, :1] + P[:, -1:])/2 * .0 - np.concatenate([P[:, :1]*0 + mid]*P.shape[1], 1)).reshape(-1, 3))
        out = [p]; q = grid(np.stack([P[:, -1], P[:, 0]], 1), **k); q.st = np.repeat(np.stack([B, -C1], -1), 2, 0); out.append(orient(q, np.repeat(P[:, 0] - P[:, nc], 2, 0)))
        ax = P[-1].mean(0) - P[0].mean(0); ax[2] = 0
        for e, i, d in ((ends[0], 0, -ax), (ends[1], -1, ax)):
            if e: r = cap(P[i], d, **k); r.st[:] = (B[i], .5); out.append(r)
        return join(out)
    def patch(s, b0, b1, c0, c1, side, off=.004, thick=.018, nu=8, nv=6, **k):
        B = np.linspace(b0, b1, nu + 1)[:, None]; C = np.linspace(c0, c1, nv + 1)[None]
        o = s.at(B, C, side, off); i = s.at(B, C, side, off - thick); r = (o - s.at(B, C, -side)).reshape(-1, 3)
        return slab(o, i, r, np.stack(np.broadcast_arrays(B, C*side), -1), **k)

# ---------- small shapes, slot "detail" unless told otherwise ----------
def lathe(prof, seg=24, at=(0, 0, 0), axis=(0, 0, 1), slot='detail', **k):
    """Turned shape. prof = [(distance along the axis, radius), ...]. Sharp corners where the line bends hard."""
    pr = np.asarray(prof, float); A = np.linspace(0, 2*np.pi, seg + 1); P = np.stack([pr[:, 1:]*np.cos(A), pr[:, 1:]*np.sin(A), np.repeat(pr[:, :1], seg + 1, 1)], -1)
    p = grid(P, slot=slot, **k); d = np.gradient(pr, axis=0); n = np.stack([d[:, :1]*np.cos(A), d[:, :1]*np.sin(A), np.repeat(-d[:, 1:], seg + 1, 1)], -1)
    orient(p, n.reshape(-1, 3)); q = Vector((0, 0, 1)).rotation_difference(Vector(axis)); p.v = p.v @ np.array(q.to_matrix()).T + np.asarray(at, float); return p

def tube(pts, r, seg=10, slot='detail', caps=True, **k):
    """Round bar along a line of points; r may be one number per point."""
    p = np.asarray(pts, float); r = np.broadcast_to(np.asarray(r, float), (len(p),)); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1)[:, None]
    n = np.cross(t[0], (0, 1, 0) if abs(t[0][1]) < .9 else (1, 0, 0)); rows = []; A = np.linspace(0, 2*np.pi, seg + 1)
    for i in range(len(p)):
        n = n - t[i]*(n @ t[i]); n /= np.linalg.norm(n); b = np.cross(t[i], n); rows.append(p[i] + r[i]*(np.cos(A)[:, None]*n + np.sin(A)[:, None]*b))
    P = np.array(rows); q = orient(grid(P, slot=slot, **k), (P - p[:, None]).reshape(-1, 3))
    return join([q, cap(P[0], -t[0], slot=slot, **k), cap(P[-1], t[-1], slot=slot, **k)]) if caps else q

def box(c, size, slot='detail', bevel=.0, **k):
    c, h = np.asarray(c, float), np.asarray(size, float)/2
    if bevel <= 0:
        v = np.array([(x, y, z) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float); f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        return orient(Part(v*h + c, f, slot=slot, **k), v)
    v = []; f = []; b = min(bevel, h.min()*.99)     # chamfered box: hull of 24 points
    import bmesh; bm = bmesh.new()
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                for a in range(3):
                    q = h - b; q[a] = h[a]; bm.verts.new(q*(x, y, z))
    bmesh.ops.convex_hull(bm, input=bm.verts); bmesh.ops.dissolve_limit(bm, angle_limit=.01, verts=bm.verts, edges=bm.edges); bm.verts.index_update()
    v = [tuple(w.co) for w in bm.verts]; f = [[w.index for w in q.verts] for q in bm.faces]; bm.free()
    p = Part(v, f, slot=slot, **k); orient(p, p.v); p.v += c; return p

def strip(a, b, slot='detail', out=None, **k):
    p = grid(np.stack([np.asarray(a, float), np.asarray(b, float)], 1), slot=slot, **k)
    return orient(p, np.tile(np.asarray(out, float), (len(p.v), 1))) if out is not None else p

WHITE = dict(col=(.62, .62, .60), rough=.42); STEEL = dict(col=(.42, .42, .43), rough=.32, metal=.9); CHROME = dict(col=(.75, .75, .76), rough=.10, metal=1.)
DARK = dict(col=(.035, .036, .038), rough=.6); RUBBER = dict(col=(.022, .022, .023), rough=.85); ALU = dict(col=(.55, .56, .57), rough=.38, metal=.85); RED = dict(col=(.45, .03, .02), rough=.45)

def wheel(r, w, hub=.56, lugs=9):
    """Tyre with grooves and a rim with holes; the axle is x, the middle is the origin."""
    h = w/2; k = r*hub; t = []
    for a in np.linspace(-1, 1, 13): t.append((a*h*(1 - .10*abs(a)**6), r - (r - k)*abs(a)**4.5*.42))
    g = []                                        # tread grooves
    for i, (x, q) in enumerate(t):
        g.append((x, q)); 
        if i in (4, 5, 7, 8): g[-1] = (x, q - .02*r); g.insert(-1, (x - h*.03, q)); g.append((x + h*.03, q))
    side = lambda e: [(e*h*.92, k*1.18), (e*h*.80, k*1.02)]
    tyre = lathe([side(-1)[1], side(-1)[0]] + g + side(1), 40, axis=(1, 0, 0), **RUBBER)
    rim = [(-.80*h, k*1.05), (-.86*h, k*1.0), (-.80*h, k*.90), (-.45*h, k*.84), (-.38*h, k*.40), (-.62*h, k*.34), (-.66*h, k*.12), (-.66*h, .001)]
    out = [tyre]
    for e in (1, -1): out.append(lathe([(x*-e, q) for x, q in rim], 28, axis=(1, 0, 0), **WHITE))
    for i in range(lugs):
        a = 2*np.pi*i/lugs; c = np.array((0, np.cos(a), np.sin(a)))*k*.62
        for e in (1, -1): out.append(lathe([(0, k*.105), (.001, .0005)], 10, at=c + (e*h*.425, 0, 0), axis=(e, 0, 0), **DARK))
        out.append(lathe([(-.02*r, .035*k), (.03*r, .035*k), (.03*r, .0005)], 6, at=(h*.62, np.cos(a + .3)*k*.24, np.sin(a + .3)*k*.24), axis=(1, 0, 0), **STEEL))
    return join(out, name='wheel')

# ---------- pieces of the light fighter: pilot, seat, cockpit, missiles, nozzle ----------
_lib = {}
PAINTS = {'paint': (.33, .35, .37, .45, 0), 'seam': (.05, .05, .055, .6, 0), 'black': (.012, .012, .013, .7, 0), 'radome': (.30, .32, .34, .4, 0), 'store_grey': (.40, .42, .43, .45, 0), 'store_white': (.55, .56, .56, .4, 0),
    'cockpit_white': (.75, .85, .95, .5, 0), 'cockpit_green': (.05, .8, .25, .5, 0), 'cockpit_cyan': (.1, .7, .85, .5, 0), 'cockpit_amber': (.9, .4, .04, .5, 0)}
def lib(names, move=(0, 0, 0), scale=1., ratio=1., s0=8.6, slot='detail'):
    """Objects of the light fighter as one part, in game axes about its own centre of gravity."""
    if not _lib:
        with bpy.data.libraries.load(os.path.join(HERE, '..', '..', '..', 'jet', 'out', 'fighter_jet.blend')) as (a, b): b.objects = [o for o in a.objects if not o.startswith('Scene')]
        for o in b.objects:
            if o and o.type == 'MESH': _lib[o.name] = o; bpy.context.scene.collection.objects.link(o)
        bpy.context.view_layer.update()
    out = []
    for n in names:
        o = _lib[n]; me = o.data
        if ratio < 1:
            m = o.modifiers.new('d', 'DECIMATE'); m.ratio = ratio; bpy.context.view_layer.update(); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear()
        c = np.empty(len(me.vertices)*3); me.vertices.foreach_get('co', c); c = c.reshape(-1, 3); w = np.array(o.matrix_world); c = c @ w[:3, :3].T + w[:3, 3]
        g = np.stack([-c[:, 0], c[:, 2], c[:, 1] - s0], -1); by = {}
        for q in me.polygons: by.setdefault(q.material_index, []).append(tuple(q.vertices))
        for i, fs in by.items():
            m = o.data.materials[i] if i < len(o.data.materials) else None; nm = m.name if m else ''; col, ro, mt, em = (.3, .3, .3), .5, 0., 0.
            b = next((x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'), None) if m and m.node_tree else None
            if b:
                gi = lambda k, d: d if b.inputs[k].is_linked else b.inputs[k].default_value
                bc = gi('Base Color', None); ro = gi('Roughness', .5); mt = gi('Metallic', 0.); col = tuple(bc)[:3] if bc is not None else col
                if bc is None and nm not in PAINTS: print('LIB linked colour', nm)
            if nm in PAINTS: *col, ro, mt = PAINTS[nm]
            if nm in ('cockpit_white', 'cockpit_green', 'cockpit_cyan', 'cockpit_amber', 'hud_green'): em = 2.
            used = sorted({v for q in fs for v in q}); ix = {v: j for j, v in enumerate(used)}
            out.append(Part(g[used], [tuple(ix[v] for v in q) for q in fs], slot=slot, name=n, col=col, rough=ro, metal=mt, emit=em))
    r = join(out, name=names[0]); r.v = r.v * scale + np.asarray(move, float); return r

COCKPIT = ['Cockpit_Tub', 'Cockpit_Tub_Ribs', 'Cockpit_Instrument_Panel', 'Cockpit_Symbology', 'Cockpit_Glareshield', 'Cockpit_HUD', 'Cockpit_HUD_Glass', 'Cockpit_Side_Consoles', 'Cockpit_Console_Lights', 'Cockpit_Rear_Deck', 'Cockpit_Ejection_Seat', 'Cockpit_Side_Stick_R', 'Cockpit_Throttle_L']
PILOT = ['Pilot_Suit', 'Pilot_Vest', 'Pilot_Harness', 'Pilot_Glove_L', 'Pilot_Glove_R', 'Pilot_Boot_L', 'Pilot_Boot_R']
HEAD = ['Pilot_Helmet', 'Pilot_Visor', 'Pilot_Oxygen_Mask', 'Pilot_Head']

# ---------- the aircraft ----------
class Plane:
    def __init__(s, name, cg, size=(4096, 4096), density=None):
        s.name = name; s.cg = cg; s.nodes = {}; s.piv = {}; s.moves = []; s.mark = {}; s.size = size; s.density = density; s.lift = {}
    def add(s, node, *parts):
        for p in parts: s.nodes.setdefault(node, []).append(p)
    def pivot(s, node, at): s.piv[node] = np.asarray(at, float)
    def move(s, node, kind, at, axis, angle, **k):
        """The game turns this node about axis through at. angle in degrees at full travel."""
        a = np.asarray(axis, float); a /= np.linalg.norm(a); s.piv[node] = np.asarray(at, float); s.moves.append(dict(node=node, kind=kind, axis=[round(float(q), 5) for q in a], angle=angle, **k))
    def z(s, st): return st - s.cg

def corner_data(ob):
    me = ob.data; me.calc_loop_triangles(); n = len(me.loop_triangles); L = np.empty(n*3, int); me.loop_triangles.foreach_get('loops', L)
    N = np.empty(len(me.loops)*3); me.corner_normals.foreach_get('vector', N); V = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', V)
    return L.reshape(-1, 3), N.reshape(-1, 3), V

def build_object(name, parts, piv, slots):
    """One Blender object: welds equal points, keeps the data per corner."""
    V = np.concatenate([p.v for p in parts]); off = np.cumsum([0] + [len(p.v) for p in parts]); key = np.round(V * 2e4).astype(np.int64)
    # weld only inside a part
    pid = np.concatenate([np.full(len(p.v), i) for i, p in enumerate(parts)]); _, first, inv = np.unique(np.column_stack([pid, key]), axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
    F = []; src = []; mat = []; sharp = []
    for i, p in enumerate(parts):
        for q in p.f:
            g = [int(inv[j + off[i]]) for j in q]; keep = [k for k in range(len(g)) if g[k] != g[k-1]]
            if len({g[k] for k in keep}) < 3: continue
            F.append([g[k] for k in keep]); src += [q[k] + int(off[i]) for k in keep]; mat.append(slots.index(p.slot))
    me = bpy.data.meshes.new(name); P = V[first] - piv; me.from_pydata([(float(a), float(-c), float(b)) for a, b, c in P], [], F); ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    ob.location = (piv[0], -piv[2], piv[1]); me.polygons.foreach_set('use_smooth', [True]*len(me.polygons)); me.set_sharp_from_angle(angle=math.radians(38)); src = np.array(src)
    used = sorted(set(mat)); me.polygons.foreach_set('material_index', [used.index(m) for m in mat])
    for m in used: me.materials.append(bpy.data.materials.get('fl_' + slots[m]) or bpy.data.materials.new('fl_' + slots[m]))
    ob['src'] = 0; return ob, src, V

def ao_of(P, N, bvh, dist, rays=28, seed=3):
    r = np.random.default_rng(seed); u, w = r.random(rays), r.random(rays); d = np.stack([np.sqrt(u)*np.cos(6.2832*w), np.sqrt(u)*np.sin(6.2832*w), np.sqrt(1 - u)], -1); out = np.empty(len(P)); D = d
    for i in range(len(P)):
        n = Vector(N[i]); t = n.orthogonal().normalized(); b = n.cross(t); o = Vector(P[i]) + n*.006; h = 0.
        for x, y, z in D:
            hit = bvh.ray_cast(o, t*x + b*y + n*z, dist)
            if hit[0] is not None: h += 1 - (hit[3]/dist)**.7
        out[i] = 1 - h/rays
    return out

def finish(pl, gear_nodes=(), ao_dist=1.2, glass=('Glass',), own=()):
    """Packs the charts, makes the objects and works out the shade. Returns what the painter needs."""
    slots = ['skin', 'detail', 'glass', 'prop', 'pfd']; W, H = pl.size
    # charts of all skin parts
    charts = []
    for n, ps in pl.nodes.items():
        for p in ps:
            if p.slot != 'skin': continue
            for c in np.unique(p.chart):
                m = np.where(p.chart == c)[0]; q = p.uv[m]; lo, hi = q.min(0), q.max(0); charts.append((p, m, lo, hi - lo))
    area = sum(float((c[3][0] + .02)*(c[3][1] + .02)) for c in charts); d = pl.density or math.sqrt(W*H*.86/area)
    while True:                                  # shelves, tallest first; long charts lie down
        items = []
        for i, (p, m, lo, e) in enumerate(charts):
            r = e[1] > e[0]; w, h = (e[1], e[0]) if r else (e[0], e[1]); items.append((h*d + 8, w*d + 8, i, r))
        items.sort(reverse=True); x = y = sh = 0; ok = True; place = {}; free = []      # free = gaps at the end of shelves
        for h, w, i, r in items:
            if w > W: ok = False; break
            g = next((k for k, q in enumerate(free) if q[2] >= w and q[3] >= h), None)
            if g is not None:
                fx, fy, fw, fh = free.pop(g); place[i] = (fx, fy, r)
                if fw - w > 12: free.append((fx + w, fy, fw - w, h))
                if fh - h > 12: free.append((fx, fy + h, fw, fh - h))
                continue
            if x + w > W:
                if W - x > 12: free.append((x, y, W - x, sh))
                x = 0; y += sh; sh = 0
            if sh == 0: sh = h
            place[i] = (x, y, r)
            if sh - h > 12: free.append((x, y + h, w, sh - h))
            x += w
        if ok and y + sh <= H: break
        d *= .985
    for i, (p, m, lo, e) in enumerate(charts):
        x, y, r = place[i]; q = (p.uv[m] - lo)*d
        if r: q = np.stack([q[:, 1], e[0]*d - q[:, 0]], -1)
        p.uv[m] = (q + (x + 4, y + 4)) / (W, H)
    print('PACK', pl.name, len(charts), 'charts', round(1000/d, 2), 'mm per texel, area', round(area, 1), 'm2, fill', round(area*d*d/W/H, 2))
    names = sorted({p.name for ps in pl.nodes.values() for p in ps if p.slot == 'skin'}); data = []; allv = []; allf = []; o0 = 0; tot = 0; obs = {}
    for n, ps in pl.nodes.items():
        ob, src, V = build_object(n, ps, pl.piv.get(n, np.zeros(3)), slots); obs[n] = (ob, src, V, ps); tot += sum(len(q.vertices) - 2 for q in ob.data.polygons)
        if n in gear_nodes or n in glass or ps[0].slot == 'prop': continue
        for p in ps:
            if p.slot in ('glass', 'prop'): continue
            allv += [tuple(v) for v in p.v]; allf += [tuple(i + o0 for i in q) for q in p.f]; o0 += len(p.v)
    bvh = BVHTree.FromPolygons(allv, allf); box = np.array(allv); pl.box = (box.min(0), box.max(0))
    for n, (ob, src, V, ps) in obs.items():
        L, N, VI = corner_data(ob); NG = np.stack([N[:, 0], N[:, 2], -N[:, 1]], -1); me = ob.data
        cat = lambda k: np.concatenate([getattr(p, k) for p in ps]); skin = np.concatenate([np.full(len(p.v), p.slot == 'skin') for p in ps]); glass_ = np.concatenate([np.full(len(p.v), p.slot in ('glass', 'prop', 'pfd')) for p in ps])
        # shade per vertex and normal
        k = np.unique(np.column_stack([src, np.round(NG*6).astype(int)]), axis=0, return_index=True, return_inverse=True); f, inv = k[1], k[2].reshape(-1)
        use = ~glass_[src[f]]; a = np.ones(len(f)); 
        tree, far = bvh, ao_dist
        if n in own:                                 # inside of a flight deck: only its own shade
            v0 = [tuple(v) for p in ps for v in p.v]; o1 = np.cumsum([0] + [len(p.v) for p in ps]); tree, far = BVHTree.FromPolygons(v0, [tuple(i + int(o1[j]) for i in q) for j, p in enumerate(ps) for q in p.f]), .45
        a[use] = ao_of(V[src[f]][use], NG[f][use], tree, far); ao = a[inv]
        uv = np.where(skin[src][:, None] | glass_[src][:, None], cat('uv')[src], cat('rm')[src]); l = me.uv_layers.new(name='UVMap'); l.data.foreach_set('uv', uv.reshape(-1))
        e = cat('emit')[src]; l2 = me.uv_layers.new(name='UV2'); l2.data.foreach_set('uv', np.stack([e, np.zeros_like(e)], -1).reshape(-1))
        c = me.color_attributes.new('Color', 'FLOAT_COLOR', 'CORNER'); c.data.foreach_set('color', np.concatenate([cat('col')[src], ao[:, None]], 1).reshape(-1))
        me.uv_layers.active_index = 0
        T = L; s3 = skin[src[T[:, 0]]]; T = T[s3]
        if len(T):
            pid = np.concatenate([np.full(len(p.v), names.index(p.name) if p.slot == 'skin' else 0) for p in ps])
            data.append(dict(uv=uv[T]*(W, H), P=V[src[T]], N=NG[T], st=cat('st')[src[T]], id=pid[src[T[:, 0]]], ao=ao[T]))
    print('MESH', pl.name, len(obs), 'nodes', tot, 'triangles'); pl.px = 1/d; pl.names = names
    return data

def raster(data, W, H):
    """All skin triangles into the texture. Returns the covered texels as flat lists."""
    cat = lambda k: np.concatenate([q[k] for q in data]); uv, P, N, st, id_, ao = (cat(k) for k in ('uv', 'P', 'N', 'st', 'id', 'ao'))
    A = np.concatenate([P, N, st, ao[..., None]], -1).astype(np.float32); buf = np.zeros((W*H, A.shape[-1]), np.float32); who = np.full(W*H, -1, np.int16); best = np.full(W*H, -9., np.float32)
    lo = np.floor(uv.min(1) - 1.5).astype(int); hi = np.ceil(uv.max(1) + 1.5).astype(int); size = np.maximum((hi - lo).max(1), 1); a, b, c = uv[:, 0], uv[:, 1], uv[:, 2]
    det = (b[:, 0]-a[:, 0])*(c[:, 1]-a[:, 1]) - (c[:, 0]-a[:, 0])*(b[:, 1]-a[:, 1]); good = abs(det) > 1e-9; done = 0
    for S in (4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 1024, 2048, 4096):
        t = np.where(good & (size <= S) & (size > done))[0]; done = S
        if not len(t): continue
        g = np.arange(S); step = max(1, int(3e6 // (S*S)))
        for i in range(0, len(t), step):
            k = t[i:i+step]; X = lo[k, 0][:, None, None] + g[None, None, :]; Y = lo[k, 1][:, None, None] + g[None, :, None]; px, py = X + .5, Y + .5
            q = lambda v: v[k][:, None, None]; w1 = ((px - q(a[:, 0]))*q(c[:, 1]-a[:, 1]) - q(c[:, 0]-a[:, 0])*(py - q(a[:, 1])))/q(det); w2 = (q(b[:, 0]-a[:, 0])*(py - q(a[:, 1])) - (px - q(a[:, 0]))*q(b[:, 1]-a[:, 1]))/q(det); w0 = 1 - w1 - w2
            m = np.minimum(np.minimum(w0, w1), w2); L = np.sqrt(abs(q(det))); d = np.minimum(m*L, 0)      # about texels outside
            ok = (d > -1.6) & (X >= 0) & (X < W) & (Y >= 0) & (Y < H); T, yy, xx = np.nonzero(ok)
            if not len(T): continue
            idx = (Y[T, yy, 0]*W + X[T, 0, xx]); dd = d[T, yy, xx].astype(np.float32); o = np.argsort(dd, kind='stable'); T, yy, xx, idx, dd = T[o], yy[o], xx[o], idx[o], dd[o]
            n = dd > best[idx]; T, yy, xx, idx, dd = T[n], yy[n], xx[n], idx[n], dd[n]; w = np.stack([w0[T, yy, xx], w1[T, yy, xx], w2[T, yy, xx]], -1).astype(np.float32); w = np.clip(w, -.5, 1.5)
            buf[idx] = np.einsum('ij,ijk->ik', w, A[k[T]]); who[idx] = id_[k[T]]; best[idx] = dd
    idx = np.where(who >= 0)[0]; return idx, buf[idx], who[idx]

def spread(idx, W, H, n=6):
    """For each texel the nearest painted one, so that small pictures of the texture show no gaps."""
    near = np.full((H, W), -1, np.int64); near.reshape(-1)[idx] = np.arange(len(idx))
    for _ in range(n):
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            r = np.roll(near, d, ax); near = np.where(near < 0, r, near)
    return near

def export(pl, extra):
    for o in list(bpy.context.scene.objects):
        if o.name not in pl.nodes: bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(FLEET, 'models', pl.name + '.glb'), export_format='GLB', export_materials='EXPORT', export_image_format='NONE', export_yup=True, export_apply=False, export_animations=False, export_skins=False,
        export_morph=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True)
    r = lambda v: [round(float(q), 4) for q in v]
    j = dict(moves=pl.moves, marks={k: r(v) for k, v in pl.mark.items()}, box=[r(pl.box[0]), r(pl.box[1])]); j.update(extra)
    json.dump(j, open(os.path.join(FLEET, 'data', pl.name + '.json'), 'w'), indent=1)
