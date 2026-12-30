# Names for the shared layers, colours, and the shapes many landmarks use. Godot axes: x east, y up, z south.
import math
import random
from kit import *
STONE, DAM, CORR, PLASTER, TILES, SLATE, PAINT, BRICK, PLANK, LOG, THATCH, ROCK, GALV, GRAVEL, ROAD, CARVED = range(16)
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
WHITE = mat(PAINT, "dcdad2"); DARK = mat(PAINT, "2c2f31"); STEEL = mat(PAINT, "7d8386"); TRIM = mat(PAINT, "e4e1d8")
GRANITE = mat(STONE, "9a948a"); FOOT = mat(STONE, "85807a"); WOOD = mat(PLANK, "7a6148"); OLDWOOD = mat(PLANK, "8a8078")
CONCRETE = mat(DAM, "a5a39c"); RED_TILE = mat(TILES, "8c4a37"); SLATE_M = mat(SLATE, "50555a"); ZINC = mat(GALV, "9ba0a2")
COPPER = mat(PAINT, "6f9c86"); WARM = (LAMP, (1, .72, .42)); NAVY = mat(PAINT, "23344a"); RUSTRED = mat(PAINT, "7c3426")


def sides(w, l):
    """Four walls of a w x l box around the origin: start, direction, length. Order: +x, -x, +z, -z."""
    return [(V((w / 2, 0, l / 2)), -Z, l), (V((-w / 2, 0, -l / 2)), Z, l), (V((-w / 2, 0, l / 2)), X, w), (V((w / 2, 0, -l / 2)), -X, w)]


def roof(m, w, l, h, rise, mt, over=.5, end=.4, thick=.22, trim=None, cx=0.0, cz=0.0):
    """Saddle roof with the ridge along z."""
    t = trim or TRIM
    s = rise / (w / 2); ye = h - s * over
    for k in (1, -1):
        a = V((cx + k * (w / 2 + over), ye, cz + l / 2 + end)); b = V((cx + k * (w / 2 + over), ye, cz - l / 2 - end))
        c = V((cx, h + rise, cz - l / 2 - end)); d = V((cx, h + rise, cz + l / 2 + end))
        q = [a, b, c, d] if k > 0 else [b, a, d, c]
        m.quad([p + Y * thick for p in q], mt)
        m.quad([p for p in reversed(q)], WOOD)
        m.quad([a, b, b + Y * thick, a + Y * thick] if k > 0 else [b, a, a + Y * thick, b + Y * thick], t)
        for e, r in ((a, d), (b, c)):
            f = [e, e + Y * thick, r + Y * thick, r]
            if (e.z > cz) == (k > 0):
                f.reverse()
            m.quad(f, t)
    m.beam((cx, h + rise + thick, cz - l / 2 - end), (cx, h + rise + thick, cz + l / 2 + end), .28, .14, mt)


def gable(m, w, l, h, rise, mt):
    for z, k in ((l / 2, 1), (-l / 2, -1)):
        p = [V((-w / 2 * k, h, z)), V((w / 2 * k, h, z)), V((0, h + rise, z))]
        m.quad(p, mt)


def openings(length, n, w, h, sill, door=None):
    """Evenly spaced windows; door = index of the bay that gets a door."""
    o = []
    for i in range(n):
        u = length * (i + .5) / n
        o.append((u - .55, 0.0, u + .55, 2.1) if i == door else (u - w / 2, sill, u + w / 2, sill + h))
    return o


def house(name, w, l, h, rise, wall, roofm, floors=1, bays=4, foot=FOOT, trim=TRIM, chimney=True, base=.4, deep=6.0, doorcol="3e5a4c", win=(1.0, 1.25), corner=None, over=.5):
    m = Model(name); m.grid = 6
    house_at(m, w, l, h, rise, wall, roofm, floors, bays, foot, trim, chimney, base, deep, doorcol, win, corner, over)
    m.solid((-w / 2, -deep, -l / 2), (w / 2, h + rise * .5, l / 2))
    return m


def house_at(m, w, l, h, rise, wall, roofm, floors=1, bays=4, foot=FOOT, trim=TRIM, chimney=True, base=.4, deep=6.0, doorcol="3e5a4c", win=(1.0, 1.25), corner=None, over=.5):
    m.box((-w / 2 - .06, -deep, -l / 2 - .06), (w / 2 + .06, base, l / 2 + .06), foot)
    rnd = random.Random(m.name)
    fh = (h - base) / floors
    for k, (o, t, ln) in enumerate(sides(w, l)):
        n = bays if k < 2 else max(1, round(bays * w / l))
        ops = []
        for f in range(floors):
            ops += [(a, b + base + f * fh, c, d + base + f * fh) for a, b, c, d in openings(ln, n, win[0], win[1], .85, n // 2 if k == 0 and f == 0 else None)]
        m.wall(o, t, ln, h, ops, wall, y0=base)
        for i, q in enumerate(ops):
            if q[3] - q[1] > 2.0 and q[1] < base + .1:
                m.panel(o, t, q, mat(PLANK, doorcol), .1, reveal=trim)
                m.wbox(o, t, (q[0] - .3, base - .35, q[2] + .3, base), 1.0, foot)
            else:
                m.window(o, t, q, nx=2, ny=2, frame=trim, depth=.12, seed=rnd.random(), sill=False)
        if corner:
            m.wbox(o, t, (0, base, .16, h), .04, corner); m.wbox(o, t, (ln - .16, base, ln, h), .04, corner)
    gable(m, w, l, h, rise, wall)
    if rise > 2.4:       # attic windows
        for k in (2, 3):
            o, t, ln = sides(w, l)[k]
            u = ln / 2; q = (u - .45, h + .35, u + .45, h + 1.4)
            f = m.frame_at(o, t)
            m.quad([f(q[0], q[1], .03), f(q[2], q[1], .03), f(q[2], q[3], .03), f(q[0], q[3], .03)], (GLASS, (.36, .33, rnd.random())), uv=[(q[0], 1), (q[2], 1), (q[2], 2.05), (q[0], 2.05)], grid=99)
            was, m.detail = m.detail, True
            for a in ((q[0] - .08, q[1] - .08, q[2] + .08, q[1]), (q[0] - .08, q[3], q[2] + .08, q[3] + .08), (q[0] - .08, q[1], q[0], q[3]), (q[2], q[1], q[2] + .08, q[3])):
                m.wbox(o, t, a, .07, trim)
            m.detail = was
    roof(m, w, l, h, rise, roofm, over, .4, trim=trim)
    if chimney:
        z = l * .22
        m.box((-.35, h + rise - .5, z - .35), (.35, h + rise + 1.0, z + .35), mat(BRICK, "8a4a38"))
        m.box((-.42, h + rise + 1.0, z - .42), (.42, h + rise + 1.15, z + .42), FOOT)


def lattice(m, p, q, w0, w1, n, mt, r=.18):
    """Square lattice tower or boom from p to q."""
    p, q = V(p), V(q); d = (q - p).normalized()
    s = d.cross(Y); s = X.copy() if s.length < .01 else s.normalized(); t = d.cross(s)
    c = lambda i, k: p.lerp(q, i / n) + (s * (1 if k in (0, 3) else -1) + t * (1 if k < 2 else -1)) * (w0 + (w1 - w0) * i / n) / 2
    for k in range(4):
        m.beam(c(0, k), c(n, k), r * 1.5, r * 1.5, mt)
        for i in range(n):
            j = (k + 1) % 4
            m.beam(c(i, k), c(i + 1, j), r, r, mt)
            m.beam(c(i, j), c(i + 1, k), r, r, mt)
            m.beam(c(i + 1, k), c(i + 1, j), r, r, mt)


def hull(m, L, B, deck, draft, mt, low=None, bow=.55, stern=.75, flare=.12, n=18, deckm=None, line=None, sheer=0.0):
    """Ship hull, bow towards -z. Upper band mt, lower band low."""
    rows = []; low = low or mt
    def st(t):
        z = L * (t - .5)
        f = min(1, max(0.0, t / bow)); w = B / 2 * math.sin(f * math.pi / 2) ** .8
        if t > stern:
            w *= 1 - .22 * ((t - stern) / (1 - stern)) ** 2
        top = deck + sheer * max(0, 1 - t / .4) ** 2
        rake = -L * .035 * max(0, 1 - t / .12)
        return z, w, top, rake
    ts = [(i / n) ** 1.25 for i in range(n + 1)]
    bands = [(lambda w, top: [(w * (1 + flare), top), (w, .8)], mt), (lambda w, top: [(w, .8), (w * .97, -draft * .6), (w * .55, -draft), (0, -draft)], low)]
    for fn, mm in bands:
        for k in (1, -1):
            g = []
            for t in ts:
                z, w, top, rake = st(t)
                g.append([V((k * max(x, .02), y, z + rake * max(0, (y + draft) / (top + draft)))) for x, y in fn(w, top)])
            m.loft(g, mm, flip=k > 0)
    # transom and deck
    z, w, top, _ = st(1)
    m.quad([(-w * (1 + flare), top, z), (-w, -draft * .5, z), (w, -draft * .5, z), (w * (1 + flare), top, z)], mt)
    dm = deckm or mat(PAINT, "6f5a4a")
    for a, b in zip(ts, ts[1:]):
        za, wa, ya, ra = st(a); zb, wb, yb, rb = st(b); wa *= 1 + flare; wb *= 1 + flare
        m.quad([(-wa, ya - .02, za + ra), (-wb, yb - .02, zb + rb), (wb, yb - .02, zb + rb), (wa, ya - .02, za + ra)], dm, uv=[(-wa, -za), (-wb, -zb), (wb, -zb), (wa, -za)])
    return st


def arch_wall(m, x0, x1, z0, z1, y0, y1, spans, mt, seg=12, soffit=None, ybase=None):
    """Wall along x with round arches. spans: (left, right, spring height, crown height). y0 may be a function of x."""
    yb = y0 if callable(y0) else (lambda x: y0)
    top = lambda x: y1
    def curve(s, x):
        a, b, sp, cr = s; u = (x - (a + b) / 2) / ((b - a) / 2)
        return sp + (cr - sp) * math.sqrt(max(0, 1 - u * u))
    xs = {x0, x1}
    for a, b, *_ in spans:
        xs |= {(a + b) / 2 - (b - a) / 2 * math.cos(math.pi * i / seg) for i in range(seg + 1)}
    x = x0
    while x < x1:
        xs.add(x); x += 8
    xs = sorted(xs)
    for a, b in zip(xs, xs[1:]):
        if b - a < .01:
            continue
        c = (a + b) / 2; s = next((q for q in spans if q[0] < c < q[1]), None)
        la, lb = (curve(s, a), curve(s, b)) if s else (yb(a), yb(b))
        if min(la, lb) >= y1:
            continue
        g = 9 if y1 - min(la, lb) > 20 else 99
        m.quad([(a, la, z1), (b, lb, z1), (b, y1, z1), (a, y1, z1)], mt, grid=g)
        m.quad([(b, lb, z0), (a, la, z0), (a, y1, z0), (b, y1, z0)], mt, grid=g)
        if s:
            m.quad([(a, la, z0), (b, lb, z0), (b, lb, z1), (a, la, z1)], soffit or mt, uv=[(z0, a), (z0, b), (z1, b), (z1, a)])
    for a, b, sp, cr in spans:
        for xx_, k in ((a, 1), (b, -1)):
            lo = yb(xx_)
            if lo < sp:
                q = [(xx_, lo, z1), (xx_, lo, z0), (xx_, sp, z0), (xx_, sp, z1)]
                m.quad(q if k > 0 else q[::-1], mt)
