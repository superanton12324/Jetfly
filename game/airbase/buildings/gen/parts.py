# Colours and shared building parts.
from lib import *

CONC = mat(PANEL, "aaa79e"); BASE = mat(ROUGH, "8d8a82"); WALL = mat(SAND, "a7aeaa"); WALLD = mat(SAND, "6d7875")
STEEL = mat(CORR, "7c8784"); STEELD = mat(CORR, "56615f"); ROOFM = mat(ROOF, "6a7372"); FLATROOF = mat(FELT, "77766f")
YBRICK = mat(BRICK, "978668"); RBRICK = mat(BRICK, "7f594a"); WHITE = mat(PLASTER, "c9c6bc"); GREY = mat(PAINT, "8b9394")
DARK = mat(PAINT, "3a4146"); DOORM = mat(PAINT, "6f7b7d"); ZINC = mat(GALV, "a3a7a8"); YELLOW = mat(PAINT, "c9a227"); RED_ = mat(PAINT, "9c2f22")
TURF = mat(GRASS, "76804a"); PEBBLE = mat(GRAVEL, "8f8b82"); STONE = mat(PAVE, "9b978e"); SHUT = mat(SLATS, "8d9698")
F_WHITE = mat(FLAT, "d9d9d3"); F_YELLOW = mat(FLAT, "cfa21f"); F_DARK = mat(FLAT, "22282c"); F_RED = mat(FLAT, "a32a20"); F_BLUE = mat(FLAT, "24476a"); F_GREEN = mat(FLAT, "2e6b45")
X, Z = V((1, 0, 0)), V((0, 0, 1))


def sides(x0, z0, x1, z1, y=0.0):
    """Origin, direction and length of the four walls: front (-X), +Z, back (+X), -Z."""
    return [(V((x0, y, z0)), Z, z1 - z0), (V((x0, y, z1)), X, x1 - x0), (V((x1, y, z1)), -Z, z1 - z0), (V((x1, y, z0)), -X, x1 - x0)]


def facade(m, side, h, mt, floors=(), pitch=3.6, size=(1.8, 1.6), sill=0.95, fh=3.3, bands=None, keep=None, doors=(), nx=2, ny=1, frame=None, seed=0.0, margin=0.8, y0=0.0):
    """Wall with rows of windows. floors: floor levels. doors: (u, w, h, mat). keep(i, f) = False leaves a window out."""
    o, t, L = side
    n = int((L - 2 * margin) / pitch); st = (L - n * pitch) / 2
    q = []
    for f, fy in enumerate(floors):
        for i in range(n):
            u = st + (i + .5) * pitch
            if keep and not keep(i, f):
                continue
            w = (u - size[0] / 2, fy + sill, u + size[0] / 2, fy + sill + size[1])
            if any(w[0] < d[0] + d[1] / 2 + .2 and w[2] > d[0] - d[1] / 2 - .2 and w[1] < d[2] + .2 for d in doors):
                continue
            q.append((w, fy))
    dq = [(d[0] - d[1] / 2, 0, d[0] + d[1] / 2, d[2]) for d in doors]
    m.wall(o, t, L, h, [w for w, _ in q] + dq, mt, bands=bands, y0=y0)
    # rooms line up with the windows: shift the start of the wall
    for w, fy in q:
        m.window(o + t * st, t, (w[0] - st, w[1], w[2] - st, w[3]), room=(pitch, fh), base=fy, nx=nx, ny=ny, frame=frame, seed=seed)
    for d, k in zip(doors, dq):
        m.panel(o, t, k, d[3], .18)


def flat_roof(m, x0, z0, x1, z1, h, para=.6, cap=ZINC, mt=FLATROOF, wall=CONC):
    """Roof with a parapet; walls end at h."""
    w = .3
    m.quad([(x0 + w, h, z1 - w), (x1 - w, h, z1 - w), (x1 - w, h, z0 + w), (x0 + w, h, z0 + w)], mt)
    for a, b in (((x0, z0), (x1, z0 + w)), ((x0, z1 - w), (x1, z1)), ((x0, z0 + w), (x0 + w, z1 - w)), ((x1 - w, z0 + w), (x1, z1 - w))):
        m.box((a[0], h - .02, a[1]), (b[0], h + para, b[1]), wall, omit="bt")
        m.box((a[0] - .04, h + para, a[1] - .04), (b[0] + .04, h + para + .06, b[1] + .04), cap, omit="")


def gable_roof(m, x0, x1, half, eave, ridge, mt, over=.5, wall=None, zc=0.0, fascia=DARK):
    """Ridge along x. Slopes, gable triangles and edges."""
    k = (ridge - eave) / half; e = eave - k * over; T = .22
    a, b = x0 - over, x1 + over
    for s in (1, -1):
        q = [(a, e + T, zc + s * (half + over)), (b, e + T, zc + s * (half + over)), (b, ridge + T, zc), (a, ridge + T, zc)]
        m.quad(q if s > 0 else [q[1], q[0], q[3], q[2]], mt)
        f = [(a, e, zc + s * (half + over)), (b, e, zc + s * (half + over)), (b, e + T, zc + s * (half + over)), (a, e + T, zc + s * (half + over))]
        m.quad(f if s > 0 else [f[1], f[0], f[3], f[2]], fascia)
        for xx, d in ((a, -1), (b, 1)):
            g = [(xx, e - .1, zc + s * (half + over)), (xx, ridge - .1, zc), (xx, ridge + T, zc), (xx, e + T, zc + s * (half + over))]
            m.quad(g if s * d < 0 else g[::-1], fascia)
        if over > 0:   # soffit
            u = [(a, e, zc + s * (half + over)), (b, e, zc + s * (half + over)), (b, eave, zc + s * half), (a, eave, zc + s * half)]
            m.quad(u[::-1] if s > 0 else u, fascia)
    if wall:
        m.quad([(x0, eave, zc - half), (x0, eave, zc + half), (x0, ridge, zc)], wall)
        m.quad([(x1, eave, zc + half), (x1, eave, zc - half), (x1, ridge, zc)], wall)
    m.cyl((a, ridge + T, zc), (b, ridge + T, zc), .14, .14, 6, fascia)


def downpipe(m, x, z, h, out, mt=ZINC):
    o = V(out)
    m.cyl(V((x, 0.1, z)) + o * .12, V((x, h, z)) + o * .12, .07, .07, 6, mt)


def ac(m, x, z, y, a=2.4, b=1.6, h=1.3):
    m.box((x - a / 2, y + .15, z - b / 2), (x + a / 2, y + h, z + b / 2), mat(SLATS, "a9adac"), .05, top=mat(PAINT, "9a9f9f"))
    for k in (-.25, .25):
        m.cyl((x + a * k, y + h, z), (x + a * k, y + h + .16, z), min(a, b) * .3, min(a, b) * .3, 12, DARK, top=mat(SLATS, "2a2e30"))


def canopy(m, o, t, u, w, h, d, mt=DARK, posts=True):
    f = m.frame_at(o, t)
    m.wbox(o, t, (u - w / 2, h, u + w / 2, h + .28), d, mt, bevel=.03)
    if posts:
        for k in (-1, 1):
            m.cyl(f(u + k * (w / 2 - .25), 0, d - .3), f(u + k * (w / 2 - .25), h, d - .3), .08, .08, 8, ZINC)
    m.wbox(o, t, (u - .6, h - .05, u + .6, h), d * .6, (LAMP, (1, .85, .65)), d * .4)
    m.lamp(f(u, h - .1, d * .5), -UP, 9, 0.0, 14)


def ngon(m, n, r0, y0, r1, y1, mt, c=(0, 0), rot=.5, uvh=None):
    """Flat sided ring, outward facing."""
    for i in range(n):
        a, b = [2 * math.pi * (k + rot) / n for k in (i, i + 1)]
        p = [(c[0] + r * math.sin(g), y, c[1] + r * math.cos(g)) for r, y, g in ((r0, y0, a), (r0, y0, b), (r1, y1, b), (r1, y1, a))]
        m.quad(p, mt)


def disc(m, n, r, y, mt, c=(0, 0), rot=.5, down=False):
    for i in range(n):
        a, b = [2 * math.pi * (k + rot) / n for k in (i, i + 1)]
        p = [(c[0], y, c[1]), (c[0] + r * math.sin(a), y, c[1] + r * math.cos(a)), (c[0] + r * math.sin(b), y, c[1] + r * math.cos(b))]
        m.quad(p[::-1] if down else p, mt)


def lattice(m, w0, w1, y0, y1, bays, mt, c=(0, 0), leg=.22, brace=.11):
    """Four-legged mast."""
    q = lambda s, k: V((c[0] + s[0] * (w0 + (w1 - w0) * k) / 2, y0 + (y1 - y0) * k, c[1] + s[1] * (w0 + (w1 - w0) * k) / 2))
    cs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for s in cs:
        m.beam(q(s, 0), q(s, 1), leg, leg, mt)
    for b in range(bays):
        k0, k1 = b / bays, (b + 1) / bays
        for i in range(4):
            a, d = cs[i], cs[(i + 1) % 4]
            m.beam(q(a, k0), q(d, k1), brace, brace, mt); m.beam(q(d, k0), q(a, k1), brace, brace, mt); m.beam(q(a, k1), q(d, k1), brace, brace, mt)


def steps(m, o, t, u, w, n, mt=CONC):
    for i in range(n):
        m.wbox(o, t, (u - w / 2, 0, u + w / 2, .17 * (i + 1)), .32 * (n - i), mt)
