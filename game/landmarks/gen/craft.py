# Ships, boats, balloons, old aircraft, desert and jungle things.
import json
import os
from base import *
import numpy as np


def carrier():
    """Fictional flat-top, 290 m, bow towards -z."""
    m = Model("carrier"); m.grid = 16; gr = mat(PAINT, "767d82"); dk = mat(ROAD, "4b4d4f"); lo = mat(PAINT, "4a2d29")
    hull(m, 284, 34, 14, 9, gr, lo, bow=.4, stern=.85, flare=.25, n=26, deckm=gr)
    # flight deck: straight deck with an angled part to port
    y = 18.5
    out = [(-14, -146), (14, -146), (21, -110), (21, -40), (34, -20), (34, 95), (24, 125), (22, 143), (-22, 143), (-30, 110), (-38, 40), (-38, -30), (-24, -70), (-20, -110)]
    c = V((0, y, 0))
    pts = [V((x, y, z)) for x, z in out]
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        m.quad([c, b, a], dk); m.quad([b - Y * 2.2, b, a, a - Y * 2.2][::-1], gr)
        q = lambda p: V((p.x * .72, y - 7, p.z * .97))
        m.quad([a - Y * 2.2, b - Y * 2.2, q(b), q(a)][::-1], gr)
    P = mat(ROAD, "b9b5a5"); Q = mat(ROAD, "b08d3c")
    def line(a, b, w, mt, up=.05):
        a, b = V(a), V(b); s = (b - a).normalized().cross(Y) * w / 2; u = Y * up
        m.quad([a + s + u, b + s + u, b - s + u, a - s + u] if (b - a).cross(s).y > 0 else [a - s + u, b - s + u, b + s + u, a + s + u], mt, grid=99)
    for a, b in (((13, y, 138), (-27, y, -66)), ((-10, y, 141), (-37, y, -8))):
        line(a, b, .9, P)
    for k in range(18):
        t0, t1 = k / 18, (k + .55) / 18; a, b = V((2, y, 140)), V((-31, y, -45)); line(a.lerp(b, t0), a.lerp(b, t1), .9, P)
    for x in (-8, 9):
        line((x, y, -60), (x, y, -143), .7, Q)
    for k in range(4):
        z = 78 - k * 12; line((-22, y, z), (12, y, z + 7), .25, mat(PAINT, "1c1c1c"), .12)
    for x0, z0 in ((24, -28), (24, 60), (-34, 70)):
        for a, b in (((0, 0), (16, 0)), ((0, 22), (16, 22)), ((0, 0), (0, 22)), ((16, 0), (16, 22))):
            s = -.6 if x0 < 0 else .55; line((x0 + a[0] * s, y, z0 + a[1]), (x0 + b[0] * s, y, z0 + b[1]), .35, Q)
    m.detail = False
    # island
    def lv(x0, x1, z0, z1, y0, y1, band=True):
        m.box((x0, y0, z0), (x1, y1, z1), gr, .25, top=dk)
        if band:
            for (o, t, ln) in ((V((x0, y0, z0 + .4)), Z, z1 - z0 - .8), (V((x1, y0, z1 - .4)), -Z, z1 - z0 - .8), (V((x1 - .4, y0, z0)), -X, x1 - x0 - .8)):
                f = m.frame_at(o, t); v = y1 - y0 - 1.6
                m.quad([f(0, v, .03), f(ln, v, .03), f(ln, v + 1.1, .03), f(0, v + 1.1, .03)], (GLASS, (.22, .2, .6)), grid=99)
    lv(24, 33, 8, 42, y, y + 6, False); lv(25, 32.5, 11, 38, y + 6, y + 10); lv(25.4, 32, 13, 28, y + 10, y + 14); lv(26, 31.5, 15, 24, y + 14, y + 17.5)
    lattice(m, (29, y + 17.5, 21), (29, y + 34, 21), 2.6, .8, 6, gr, .22); m.box((25.5, y + 26, 20.7), (32.5, y + 26.4, 21.3), gr, omit=""); m.obstruction((29, y + 34, 21))
    m.cyl((29, y + 10, 33), (29, y + 17, 34), 2.6, 2.2, 14, gr); m.box((27.5, y + 18.5, 16), (30.5, y + 23, 16.8), mat(PAINT, "9aa0a3"), omit="")
    m.cyl((28, y + 14, 31), (28, y + 16, 31), .5, .5, 8, gr); m.cyl((28, y + 16, 31), (28, y + 19, 31), 1.7, 1.3, 12, mat(PAINT, "d8d9d6"))
    f = m.frame_at(V((24, y, 8)), Z)
    m.text("47", V((23.9, y + 1.4, 25)), Z, 3.6, mat(PAINT, "d9d9d4"))
    # parked jets, simple deltas with folded look
    def jet(x, z, a):
        m.xf = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(a), 4, "Y"); g2 = mat(PAINT, "8b9296")
        rows = [[V((rx * math.cos(b), yy + ry * math.sin(b), zz)) for b in [-math.tau * i / 8 for i in range(9)]] for zz, yy, rx, ry in ((-8, 1.9, .05, .05), (-5.5, 2.1, .5, .5), (-2.5, 2.4, .8, .95), (2, 2.2, 1.1, .85), (6.5, 2.2, .9, .7), (7.2, 2.2, .7, .55))]
        m.loft(rows, g2)
        for k in (1, -1):
            for q in ([(k * .9, 2.2, -1.5), (k * 4.6, 2.25, 3.6), (k * 4.6, 2.25, 4.8), (k * .9, 2.2, 4.6)], [(k * .8, 2.2, 4.8), (k * 2.7, 2.2, 6.8), (k * 2.7, 2.2, 7.5), (k * .8, 2.2, 7.2)], [(k * .7, 2.8, 3.6), (k * 1.3, 5.2, 6.4), (k * 1.3, 5.2, 7.3), (k * .7, 2.8, 6.4)]):
                m.quad(q, g2); m.quad(q[::-1], g2)
            m.beam((k * 1.1, 0, 3), (k * .9, 2, 3), .2, .3, DARK)
        m.beam((0, 0, -4), (0, 2, -4), .2, .2, DARK); m.xf = None
    for i in range(6):
        jet(28 - i * .8, 62 + i * 11.5, 62)
    for i in range(4):
        jet(17, -58 - i * 13, 150)
    jet(-6, -96, 0); jet(-29, 96, -60)
    for x, z in ((20, 48), (18, 52), (15, -30)):
        m.box((x, y, z), (x + 2, y + 1.3, z + 3.6), mat(PAINT, "b59a35"), .1)
    m.solid((-17, -9, -138), (17, 18, 142)); m.solid((-37, 12, -45), (34, 18.5, 122)); m.solid((-20, 12, -144), (20, 18.5, -45)); m.solid((24, 18, 8), (33, 36, 42)); m.solid((-24, 12, 122), (24, 18.5, 143))
    return m


def cargo():
    """Container ship, 190 m."""
    m = Model("cargo"); m.grid = 14; r = random.Random(4)
    hull(m, 190, 30, 11, 8, mat(PAINT, "27405a"), mat(PAINT, "6e2d26"), bow=.3, stern=.9, flare=.06, n=24, deckm=mat(PAINT, "6e3b30"), sheer=4)
    cols = ["8d4030", "2f5a78", "a9a49a", "3f6b52", "b0813a", "6a3a30", "44566a", "93968f"]
    for b in range(9):
        z = -66 + b * 14.0; w = 10 if 0 < b else 6
        for i in range(w):
            x = (i - w / 2) * 2.62; n = r.randint(3, 5 if b else 3)
            for k in range(n):
                y = 12.4 + k * 2.62
                m.box((x + .05, y, z), (x + 2.5, y + 2.58, z + 12.2), mat(CORR, r.choice(cols)), omit="b" if k == n - 1 else "bt", grid=99)
        m.box((-13.6, 11, z + 12.4), (13.6, 13 + 2.62 * 4, z + 13.4), mat(PAINT, "8a8c88"), omit="b")
    wh = mat(PAINT, "d9d7ce"); z0, z1 = 64, 78
    for i in range(6):
        y = 11 + i * 3.2; ins = .5 * i
        m.box((-14 + ins, y, z0 + ins * .3), (14 - ins, y + 3.2, z1), wh, omit="b")
        for (o, t, ln) in ((V((14 - ins, y, z0 + 2)), Z, 0), (V((14 - ins - 1, y, z0 + ins * .3)), -X, 26 - 2 * ins)):
            if ln:
                f = m.frame_at(o, t); m.quad([f(0, 1.1, .03), f(ln, 1.1, .03), f(ln, 2.3 + (i == 5) * .4, .03), f(0, 2.3 + (i == 5) * .4, .03)], (GLASS, (.3, .32, .13 * i)), grid=99)
    m.box((-15.5, 30.2, z0 - 1), (15.5, 31, z0 + 7), wh, omit=""); lattice(m, (0, 30.4, 71), (0, 41, 71), 1.6, .6, 5, wh, .15); m.obstruction((0, 41, 71))
    m.box((-5, 11, 81), (5, 29, 88), mat(PAINT, "27405a"), .4); m.box((-5.05, 23, 80.9), (5.05, 26, 88.1), mat(PAINT, "c9c2ae"), omit="tb")
    m.beam((0, 14, -84), (0, 27, -84), .5, .5, wh)
    m.solid((-15, -8, -92), (15, 13, 95)); m.solid((-13.5, 12, -66), (13.5, 25, 62)); m.solid((-14, 11, 63), (14, 31, 79)); m.solid((-5, 11, 81), (5, 29, 88))
    return m


def yacht():
    """14 m sailing yacht, sails set, heeling is done by the game."""
    m = Model("yacht"); m.grid = 99; w = mat(PAINT, "e2e0d9")
    hull(m, 14, 4.0, 1.35, 1.0, w, NAVY, bow=.65, stern=.7, flare=.06, n=12, deckm=mat(PLANK, "a98a60"))
    m.box((-1.1, 1.3, -2.4), (1.1, 1.95, 2.0), w, .15); m.box((-1.12, 1.45, -1.8), (1.12, 1.75, 1.4), DARK, omit="tbnf"); m.beam((0, 1.3, -1.2), (0, 19.5, -1.0), .16, .2, STEEL); m.beam((0, 2.6, -1.1), (0, 2.8, 5.0), .12, .2, STEEL)
    sail = mat(PLASTER, "e6e2d6")
    def sheet(a, b, c, belly):
        a, b, c = V(a), V(b), V(c); n = 6
        rows = [[(a.lerp(c, i / n)).lerp(b.lerp(c, i / n), j / n) + X * belly * math.sin(math.pi * j / n) * math.sin(math.pi * min(.9, i / n + .15)) for j in range(n + 1)] for i in range(n + 1)]
        m.loft(rows, sail); m.loft(rows, sail, flip=True)
    sheet((0, 3.0, -1.0), (0, 3.0, 4.9), (0, 19.2, -1.0), .7); sheet((0, 1.9, -6.6), (.5, 2.2, -1.4), (0, 17.5, -1.2), .7)
    m.box((-.1, -2.8, -1), (.1, -.8, 1.4), NAVY)
    return m


def motorboat():
    m = Model("motorboat"); m.grid = 99; w = mat(PAINT, "e4e2db")
    hull(m, 22, 5.6, 2.2, 1.0, w, NAVY, bow=.6, stern=.95, flare=.12, n=14, deckm=mat(PLANK, "a98a60"), sheer=.6)
    m.box((-2.1, 2.1, -3.5), (2.1, 4.1, 6), w, .3); m.box((-2.12, 2.9, -3.0), (2.12, 3.7, 5), DARK, omit="tbnf"); m.quad([(1.9, 2.9, -3.53), (-1.9, 2.9, -3.53), (-1.8, 3.8, -3.53), (1.8, 3.8, -3.53)], DARK)
    m.box((-1.7, 4.1, -1), (1.7, 5.4, 4), w, .3); m.box((-1.9, 5.4, -1.4), (1.9, 5.6, 4.6), w, .05, omit=""); m.beam((0, 5.6, 2), (0, 8, 2.6), .1, .1, STEEL)
    m.quad([(-1.6, 4.5, -1.03), (1.6, 4.5, -1.03), (1.6, 5.2, -1.03), (-1.6, 5.2, -1.03)][::-1], (GLASS, (.3, .2, .5)), grid=99)
    return m


def fishing():
    m = Model("fishing"); m.grid = 99; b = mat(PAINT, "2f5a6e")
    hull(m, 17, 5.2, 2.0, 1.4, b, mat(PAINT, "7a3228"), bow=.5, stern=.85, flare=.12, n=14, deckm=OLDWOOD, sheer=1.2)
    m.box((-1.6, 2.0, 1.5), (1.6, 4.9, 5.2), TRIM, .1); m.box((-1.62, 3.5, 1.8), (1.62, 4.4, 4.9), DARK, omit="tbnf"); m.quad([(1.4, 3.5, 1.47), (-1.4, 3.5, 1.47), (-1.4, 4.4, 1.47), (1.4, 4.4, 1.47)], (GLASS, (.3, .2, .8)), grid=99)
    m.beam((0, 4.9, 3), (0, 9.5, 3), .14, .14, OLDWOOD); m.beam((0, 5, 3), (0, 8, -3.5), .12, .12, OLDWOOD); m.box((-1, 2, -3), (1, 2.6, -.8), mat(PLANK, "8b5a34"), .05)
    return m


def ferry():
    """Double-ended car ferry, 66 m, along z."""
    m = Model("ferry"); m.grid = 10; w = mat(PAINT, "dedbd2"); red = mat(PAINT, "8e2f26"); bl = mat(PAINT, "22384c")
    for k in (1, -1):       # half hull twice
        m.xf = Matrix.Rotation(0 if k > 0 else math.pi, 4, "Y")
        rows = lambda pts: [[V((s, y, z)) for s, y in pts(t)] + [] for t, z in [(i / 10, -33 * i / 10) for i in range(11)]]
        wd = lambda t: 8 * (1 - max(0, (t - .45) / .55) ** 2.2 * .55)
        for sd in (1, -1):
            m.loft([[V((sd * a, y, z)) for a, y in ((wd(t) * .5, -3), (wd(t) * .92, -.6), (wd(t), .9))] for t, z in [(i / 10, -33 * i / 10) for i in range(11)]], red, flip=sd > 0)
            m.loft([[V((sd * a, y, z)) for a, y in ((wd(t), .9), (wd(t) * 1.02, 4.2))] for t, z in [(i / 10, -33 * i / 10) for i in range(11)]], bl, flip=sd > 0)
        a = wd(1); m.quad([(a * .5, -3, -33), (-a * .5, -3, -33), (-a, .9, -33), (a, .9, -33)], red); m.quad([(a, .9, -33), (-a, .9, -33), (-a, 3, -33), (a, 3, -33)], mat(PAINT, "b7a23c"))
        for i in range(10):
            za, zb = -33 * i / 10, -33 * (i + 1) / 10; wa, wb = wd(i / 10), wd((i + 1) / 10)
            m.quad([(-wa, 2.2, za), (wa, 2.2, za), (wb, 2.2, zb), (-wb, 2.2, zb)], mat(ROAD, "4d5355"))
        for x in (-6.6, 6.6):
            m.box((x - .9, 2.2, -21), (x + .9, 7.0, 0), w, omit="b")
        m.xf = None
    m.box((-8, 7, -21), (8, 7.4, 21), w, omit=""); m.box((-6.6, 7.4, -15), (6.6, 10.4, 15), w, .1); m.box((-8, 10.4, -17), (8, 10.7, 17), w, omit="")
    for k, (o, t, ln) in enumerate(sides(13.2, 30)):
        f = m.frame_at(o + Y * 7.4, t); m.quad([f(.6, .9, .02), f(ln - .6, .9, .02), f(ln - .6, 2.2, .02), f(.6, 2.2, .02)], (GLASS, (.24, .3, k * .2)), grid=99)
    m.box((-4, 10.7, -4), (4, 13.6, 4), w, .15); m.box((-4.05, 11.8, -4.05), (4.05, 13, 4.05), (GLASS, (.3, .3, .9)), omit="tb"); m.box((-4.6, 13.6, -4.6), (4.6, 13.9, 4.6), w, omit="")
    m.cyl((0, 10.7, 9), (0, 15, 9.4), 1.3, 1.1, 14, red); m.beam((0, 13.9, 0), (0, 19, 0), .2, .2, w)
    m.rail([(7.8, 10.7, -16.8), (7.8, 10.7, 16.8), (-7.8, 10.7, 16.8), (-7.8, 10.7, -16.8)], w, 1.1, 2.5, True)
    r = random.Random(2)
    for i in range(14):
        x = -3.6 + (i % 3) * 3.4; z = -26 + (i // 3) * 11 + r.random(); c = mat(PAINT, r.choice(["8d8f90", "2d3a48", "a03c30", "d2d0c8", "3b4a3e"]))
        m.box((x - .85, 2.45, z), (x + .85, 3.2, z + 4.3), c, .12); m.box((x - .75, 3.2, z + 1), (x + .75, 3.75, z + 3.6), DARK, .15)
    m.solid((-8, -3, -33), (8, 5, 33)); m.solid((-8, 5, -21), (8, 14, 21))
    return m


def fishfarm():
    """Two rows of net rings with a feed barge."""
    m = Model("fishfarm"); m.grid = 99; bk = mat(PAINT, "202527"); n = 24
    for i in range(4):
        for j in range(2):
            c = V((i * 42 - 63, 0, j * 42 - 21))
            for r, y in ((16, .15), (15.1, .15)):
                p = [c + V((r * math.cos(math.tau * k / n), y, r * math.sin(math.tau * k / n))) for k in range(n + 1)]
                for a, b in zip(p, p[1:]):
                    m.beam(a, b, .45, .45, bk)
            p = [c + V((15.6 * math.cos(math.tau * k / n), 1.2, 15.6 * math.sin(math.tau * k / n))) for k in range(n + 1)]
            for k, (a, b) in enumerate(zip(p, p[1:])):
                m.beam(a, b, .12, .12, bk)
                if k % 2 == 0:
                    m.beam(a - Y * 1.1, a, .12, .12, bk)
    m.box((74, -1, -12), (86, 1.6, 12), mat(PAINT, "3c5866"), .2, top=mat(ROAD, "7d8183")); m.box((75, 1.6, -9), (85, 5.4, 3), mat(PAINT, "dcd9cf"), .1); m.box((76, 5.4, -8), (82, 8.2, -2), mat(PAINT, "dcd9cf"), .1)
    m.box((75.95, 6.4, -7.6), (82.05, 7.5, -2.4), (GLASS, (.3, .3, .4)), omit="tb")
    for z in (5.5, 9):
        m.cyl((80, 1.6, z), (80, 7, z), 1.5, 1.5, 12, ZINC)
    m.solid((74, -1, -12), (86, 8, 12))
    return m


def balloon(i):
    """Hot-air balloon; origin at the basket floor."""
    m = Model("balloon_%d" % i); m.grid = 99
    pal = [("a5472f", "dfd3b8", "c98a3a"), ("2f5673", "e0dac9", "8fa9b5"), ("b3812f", "8c3a2c", "e2d8c0")][i]
    n = 24; prof = [(0.9, 6.0), (2.2, 8.2), (4.2, 11.2), (6.6, 14.8), (8.3, 18.6), (8.9, 22.2), (8.4, 25.6), (6.6, 28.4), (3.8, 30.2), (.05, 30.8)]
    for k in range(n):
        for j in range(len(prof) - 1):
            r0, y0 = prof[j]; r1, y1 = prof[j + 1]
            c = pal[(k // 2) % 2] if i == 0 else (pal[1] if j in (3, 4) else pal[0] if (k // 2 + j) % 2 else pal[2]) if i == 1 else pal[(k // 2 + j) % 3]
            def p(r, a, y):
                b = r * (1 + .035 * abs(math.sin(a * n / 2)))
                return V((b * math.cos(a), y, -b * math.sin(a)))
            a0, a1 = math.tau * k / n, math.tau * (k + .5) / n; a2 = math.tau * (k + 1) / n
            sl = (r0 - r1) / (y1 - y0)
            for u, v in ((a0, a1), (a1, a2)):
                nn = [V((math.cos(a), sl, -math.sin(a))).normalized() for a in (u, v, v, u)]
                m.quad([p(r0, u, y0), p(r0, v, y0), p(r1, v, y1), p(r1, u, y1)], mat(PLASTER, c), nn)
    m.box((-.75, 0, -.6), (.75, 1.15, .6), mat(THATCH, "8a6238"), .08, omit=""); m.box((-.8, 1.1, -.65), (.8, 1.22, .65), mat(PLANK, "4b2f20"), omit="")
    for x in (-.7, .7):
        for z in (-.55, .55):
            m.beam((x, 1.2, z), (x * .7, 3.0, z * .7), .05, .05, DARK); m.beam((x * .7, 3.0, z * .7), (x * 1.1, 6.3, z * 1.3), .03, .03, DARK)
    m.cyl((0, 2.6, 0), (0, 3.2, 0), .3, .22, 8, STEEL); m.cyl((0, 3.2, 0), (0, 4.0, 0), .16, .03, 6, WARM)
    for x in (-.35, .35):
        m.cyl((x, 1.1, 0), (x, 1.75, 0), .18, .16, 8, mat(PAINT, "3d3a35"))
    m.solid((-6, 10, -6), (6, 30, 6))
    return m


def crane():
    m = Model("crane"); m.grid = 8; y = mat(PAINT, "b3782d")
    for x in (-4, 4):
        for z in (-3, 3):
            m.beam((x, 0, z), (x * .5, 12, z * .6), .6, .6, y)
    m.box((-3, 12, -3), (3, 16, 3), y, .1); lattice(m, (0, 15, -2), (0, 31, -20), 1.6, .8, 10, y, .16); m.beam((0, 31, -20), (0, 21, 2), .1, .1, DARK); m.beam((0, 31, -20), (0, 8, -20), .08, .08, DARK)
    m.solid((-4, 0, -3), (4, 16, 3))
    return m


def quay():
    """Stone quay 90 x 26 m with a breakwater arm; water on the +x side, top at y = 0."""
    m = Model("quay"); m.grid = 10; q = mat(STONE, "8f897d"); top = mat(ROAD, "87837a")
    m.box((-22, -12, -48), (4, 0, 48), q, omit="b", top=top)
    m.box((4, -12, 40), (86, -.3, 48), q, omit="b", top=top); m.box((78, -12, -6), (86, -.3, 40), q, omit="b", top=top)
    m.box((85, -.3, -6), (86.4, 1.2, 48), q); m.box((4, -.3, 47), (86, 1.2, 48.4), q)
    m.cyl((82, -.3, -3), (82, 6, -3), 1.2, .9, 12, mat(PLASTER, "e0dcd0")); m.cyl((82, 6, -3), (82, 7.4, -3), 1.0, .8, 12, (RED, (1, .08, .04))); m.cyl((82, 7.4, -3), (82, 8.2, -3), 1.2, .1, 12, mat(PLASTER, "93372a"))
    for k in range(3):      # floating jetties
        z = -34 + k * 24
        m.box((4, -1.7, z - 1.2), (46, -1.3, z + 1.2), OLDWOOD, omit="")
        for x in range(12, 48, 8):
            m.cyl((x, -10, z), (x, .8, z), .2, .2, 7, OLDWOOD)
    for z in range(-44, 48, 11):
        m.cyl((3.2, 0, z), (3.2, .7, z), .25, .32, 8, DARK)
    r = random.Random(7)
    for i in range(40):     # crates, nets
        x = -4 + r.random() * 5; z = -40 + r.random() * 76; s = .6 + r.random() * .6
        m.box((x, 0, z), (x + s * 1.3, s, z + s), mat(PLANK if i % 2 else PAINT, r.choice(["8a6a45", "35586a", "a8562f", "6d8a4a"])), .03)
    m.solid((-22, -12, -48), (4, 0, 48)); m.solid((4, -12, 40), (86, 0, 48)); m.solid((78, -12, -6), (86, 0, 48))
    return m


# --- desert
def fus(m, prof, mt, n=16, cx=0.0):
    rows = [[V((cx + rx * math.cos(a), y + ry * math.sin(a), z)) for a in [-math.tau * i / n for i in range(n + 1)]] for z, y, rx, ry in prof]
    m.loft(rows, mt)


def slab(m, r0, r1, c0, c1, t0, t1, mt, vert=False):
    """Wing from root to tip: leading edge points r0, r1, chords along +z."""
    r0, r1 = V(r0), V(r1); up = X if vert else Y
    pr = [(0, 0), (.12, .5), (.35, .55), (1, .02), (1, -.02), (.35, -.45), (.12, -.42), (0, 0)]
    g = [[p + Z * c * u + up * t * v for u, v in pr] for p, c, t in ((r0, c0, t0), (r0.lerp(r1, .5), (c0 + c1) / 2, (t0 + t1) / 2), (r1, c1, t1))]
    out = (g[0][2] - g[0][1]).cross(g[1][1] - g[0][1]).dot(up)
    m.loft(g, mt, flip=out < 0)
    f = [p for p in g[2][:-1]]
    if (f[1] - f[0]).cross(f[2] - f[0]).dot(r1 - r0) < 0:
        f.reverse()
    m.quad([f[0], f[1], f[2], f[3]], mt) if len(f) > 3 else None
    m.quad([f[0], f[3], f[4], f[5]], mt)


def hulk(i):
    m = Model("hulk_%d" % i); m.grid = 99; hole = mat(PAINT, "121110")
    if i == 0:      # four-engined transport
        c = mat(GALV, "a5a39b"); o = mat(PAINT, "8c6a3a")
        fus(m, [(-17.5, 2.6, .1, .1), (-16.8, 2.8, 1.0, .9), (-15, 3.0, 1.7, 1.6), (-12, 3.2, 2.0, 2.1), (4, 3.2, 2.0, 2.1), (11, 3.9, 1.3, 1.4), (17, 4.6, .3, .5)], c)
        for k in (1, -1):
            slab(m, (k * 1.6, 2.6, -5), (k * 20, 4.0, -2.6), 5.6, 2.4, .9, .35, c)
            slab(m, (k * .6, 4.6, 12), (k * 7, 4.9, 13.4), 3.2, 1.6, .4, .18, c)
            for x in (6.5, 12.5):
                y = 2.6 + 1.4 * (x - 1.6) / 18.4; z = -5 + 2.4 * (x - 1.6) / 18.4
                m.cyl((k * x, y, z - 2.4), (k * x, y, z + 2.2), .85, .5, 12, c, cap0=True); m.cyl((k * x, y, z - 2.9), (k * x, y, z - 2.4), .1, .35, 8, DARK)
                if (x > 10) != (k > 0):
                    for a in range(3):
                        b = math.tau * a / 3 + x; m.beam((k * x, y, z - 2.7), (k * x + 1.9 * math.cos(b), y + 1.9 * math.sin(b), z - 2.6), .3, .08, DARK)
        slab(m, (0, 5.0, 11.5), (0, 11.5, 14.6), 5.2, 2.2, .45, .2, o, True)
        for z in range(-10, 9, 2):
            for k in (1, -1):
                q = [(k * 2.015, 3.5, z), (k * 2.015, 3.5, z + .5), (k * 1.97, 4.1, z + .5), (k * 1.97, 4.1, z)]; m.quad(q[::-1] if k > 0 else q, hole)
        q = [(2.02, 2.0, 1), (2.02, 2.0, 3), (2.0, 4.0, 3), (2.0, 4.0, 1)]; m.quad(q[::-1], hole)
        m.solid((-2, 0, -17), (2, 5.5, 15)); m.solid((-20, 2, -5), (20, 4.4, 1))
    elif i == 1:    # twin-jet airliner without engines, nose section open
        c = mat(PAINT, "c7c1b2"); s = mat(PAINT, "9a4f33")
        fus(m, [(-13, 3.4, 1.9, 1.95), (-6, 3.4, 1.9, 1.95), (8, 3.4, 1.9, 1.95), (15, 4.1, 1.1, 1.2), (20, 4.7, .3, .4)], c); fus(m, [(-12.9, 3.4, 1.85, 1.9), (6, 3.4, 1.85, 1.9)], hole)
        m.quad([(1.85 * math.cos(a), 3.4 + 1.9 * math.sin(a), -6) for a in (0, 1.57, 3.14, 4.71)], hole)
        for k in (1, -1):
            slab(m, (k * 1.5, 2.4, -3), (k * 16.5, 4.0, 5.5), 6.4, 1.8, .85, .3, mat(GALV, "a8a7a2")); slab(m, (k * .3, 10.2, 18.4), (k * 6, 10.4, 21), 2.6, 1.3, .3, .15, c)
            m.quad([(k * 1.92, 3.0, -13), (k * 1.92, 3.0, 9), (k * 1.92, 3.25, 9), (k * 1.92, 3.25, -13)][::(1 if k < 0 else -1)], s)
            for z in range(-12, 9):
                q = [(k * 1.91, 3.7, z), (k * 1.91, 3.7, z + .4), (k * 1.86, 4.15, z + .4), (k * 1.86, 4.15, z)]; m.quad(q[::-1] if k > 0 else q, hole)
            m.beam((k * 2.6, 0, 2), (k * 2.4, 2.6, 2), .3, .3, STEEL); m.cyl((k * 2.2, .5, 2), (k * 2.9, .5, 2), .5, .5, 12, hole, cap0=True)
        slab(m, (0, 5.0, 12.5), (0, 10.4, 17.6), 6.0, 3.4, .5, .3, s, True)
        m.solid((-2, 0, -13), (2, 5.5, 18)); m.solid((-16, 2, -2), (16, 4, 5))
    elif i == 2:    # old swept fighter on its belly
        c = mat(PAINT, "8f8a72")
        fus(m, [(-7, 1.2, .5, .5), (-4, 1.3, .8, .8), (0, 1.3, .9, .95), (4, 1.3, .8, .8), (6.6, 1.4, .5, .5)], c, 12); m.quad([(.5 * math.cos(a), 1.2 + .5 * math.sin(a), -7.01) for a in (4.71, 3.14, 1.57, 0)], hole)
        fus(m, [(-3.8, 1.9, .1, .1), (-2.6, 2.1, .4, .5), (-.8, 2.0, .4, .4), (1, 1.9, .1, .1)], mat(PAINT, "2a3335"), 10)
        for k in (1, -1):
            slab(m, (k * .7, 1.1, -1.6), (k * 5.8, .75 + .3 * k, 2.4), 3.2, 1.6, .35, .16, c)
        slab(m, (0, 2.0, 3.2), (0, 4.6, 5.6), 3.0, 1.4, .25, .12, c, True); slab(m, (.1, 3.2, 4.8), (2.4, 3.3, 6.2), 1.5, .8, .18, .1, c); slab(m, (-.1, 3.2, 4.8), (-2.4, 3.3, 6.2), 1.5, .8, .18, .1, c)
        m.solid((-1, 0, -7), (1, 2.5, 6.6)); m.solid((-5.5, 0, -1), (5.5, 1.3, 3))
    else:           # heap of parts: wings, engines, tail
        c = mat(GALV, "a09c92"); r = random.Random(3)
        for k in range(5):
            slab(m, (-9 + k * .4, .25 + k * .5, -4 + k), (8, .3 + k * .5, -2 + k * .8), 4.6, 2.2, .5, .25, c)
        slab(m, (11, 0, 0), (13, 6, 2), 4.5, 2.2, .4, .2, mat(PAINT, "37566b"), True)
        for k in range(6):
            x = -10 + k * 3.2; m.cyl((x, .8, 7), (x + .4, .8, 10.4), .8, .6, 12, mat(PAINT, "6d6a63"), cap0=True, top=hole)
        for k in range(9):
            x = -12 + r.random() * 24; z = -9 + r.random() * 20; m.cyl((x, .1, z), (x, .45, z), .55, .55, 12, mat(PAINT, "1e1d1c"))
        m.solid((-9, 0, -4), (9, 3, 4))
    return m


def solar_tower():
    m = Model("solar_tower"); m.grid = 10; c = mat(DAM, "b5b0a4")
    m.cyl((0, -5, 0), (0, 118, 0), 8.5, 5.5, 24, c, cap1=False); m.cyl((0, 118, 0), (0, 120, 0), 7.5, 7.5, 24, STEEL, cap0=True); m.cyl((0, 120, 0), (0, 134, 0), 6.0, 6.0, 24, mat(PAINT, "1d1d1d"), cap1=False); m.cyl((0, 134, 0), (0, 141, 0), 7.2, 5.2, 24, mat(PAINT, "d7d5cc"), cap0=True)
    m.obstruction((0, 141, 0)); m.extra["receiver"] = [0, 127, 0]
    m.box((-34, -4, -14), (-12, 11, 14), mat(CORR, "b9b4a6"), top=mat(ROAD, "8b887f")); m.box((-30, -4, 16), (-16, 6, 26), mat(CORR, "a79f8d"), top=mat(ROAD, "8b887f"))
    for z in (-20, -34):
        m.cyl((-24, -3, z), (-24, 13, z), 6.5, 6.5, 24, mat(PAINT, "ccc8bc"), cap1=False); m.cyl((-24, 13, z), (-24, 15.5, z), 6.6, .5, 24, mat(PAINT, "bdb9ad"))
    for z in range(-10, 12, 5):
        m.box((14, -2, z), (30, 7, z + 4), mat(SLATS if False else CORR, "9aa09e"), top=mat(PAINT, "5a5f60"))
    m.solid((-7, -5, -7), (7, 141, 7)); m.solid((-34, -4, -40), (-12, 12, 26)); m.solid((14, -2, -10), (30, 7, 14))
    return m


def heliostat():
    """9 x 7 m mirror; UV2 layer 21 marks glass for the mirror shader. Pivot at y = 0."""
    m = Model("heliostat"); m.grid = 99
    for i in range(3):
        for j in range(2):
            x, y = -4.5 + i * 3.03, -3.5 + j * 3.55
            m.quad([(x, y, 0), (x + 2.95, y, 0), (x + 2.95, y + 3.45, 0), (x, y + 3.45, 0)], (LAMP, (1, 1, 1))); m.quad([(x, y, -.06), (x, y + 3.45, -.06), (x + 2.95, y + 3.45, -.06), (x + 2.95, y, -.06)], mat(PAINT, "8f9496"))
    m.beam((-4.4, 0, -.25), (4.4, 0, -.25), .3, .3, ZINC)
    return m


def mirror_post():
    m = Model("mirror_post"); m.grid = 99; m.cyl((0, -3, 0), (0, 4.4, 0), .26, .22, 8, ZINC)
    return m


def pole():
    m = Model("pole"); m.grid = 99; w = mat(PLANK, "5d4a3a")
    m.cyl((0, -3, 0), (0, 9.4, 0), .17, .12, 8, w)
    for y in (8.9, 8.1):
        m.box((-1.15, y, -.08), (1.15, y + .14, .08), w, omit="")
        for x in (-1.05, -.55, .55, 1.05):
            m.cyl((x, y + .14, 0), (x, y + .32, 0), .06, .04, 6, mat(PAINT, "5c7f78"))
    return m


def mine():
    """Headframe, winding house, ore bins and spoil track; abandoned."""
    m = Model("mine"); m.grid = 6; w = mat(PLANK, "6f5b48"); ru = mat(CORR, "7e5a44"); st = mat(PAINT, "6a4a3a")
    for x in (-4.5, 4.5):
        for z in (-4.5, 4.5):
            m.beam((x, -5, z), (x * .45, 27, z * .45), .55, .55, w)
    for y in (6, 13, 20, 26.5):
        s = 4.5 * (1 - .55 * y / 27) + .1
        for a, b in (((-s, y, -s), (s, y, -s)), ((s, y, -s), (s, y, s)), ((s, y, s), (-s, y, s)), ((-s, y, s), (-s, y, -s))):
            m.beam(a, b, .4, .4, w)
            if y < 26:
                s2 = 4.5 * (1 - .55 * (y + 6.7) / 27) + .1; b2 = V(b) * (s2 / s); m.beam(a, (b2.x, y + 6.7, b2.z), .28, .28, w)
    m.beam((0, 27, 0), (0, -2, 24), .6, .6, w); m.beam((-2.2, 25.5, 0), (-2.8, -2, 24), .5, .5, w); m.beam((2.2, 25.5, 0), (2.8, -2, 24), .5, .5, w)
    for x in (-.9, .9):
        p = [V((x, 28.4 + 1.9 * math.sin(math.tau * i / 16), 1.9 * math.cos(math.tau * i / 16))) for i in range(17)]
        for a, b in zip(p, p[1:]):
            m.beam(a, b, .16, .16, DARK)
        for a in p[:8:2]:
            m.beam(a, V((x, 56.8, 0)) - V((0, a.y, a.z)), .07, .07, DARK)
    for (x, z, ww, l, h, r) in ((0, 34, 11, 16, 5.5, 3.2), (-24, 6, 8, 20, 4.0, 2.2), (22, -12, 7, 9, 3.4, 2.0)):
        m.xf = Matrix.Translation((x, 0, z)); m.box((-ww / 2, -5, -l / 2), (ww / 2, .3, l / 2), CONCRETE)
        for k, (o, t, ln) in enumerate(sides(ww, l)):
            ops = [(ln * .2, 1, ln * .2 + 1.4, 2.4), (ln * .6, 0.3, ln * .6 + 2.2, 2.8)] if k < 2 else []
            m.wall(o, t, ln, h, ops, ru if x else mat(PLANK, "7b6a58"), y0=.3)
            for q in ops:
                m.panel(o, t, q, mat(PAINT, "0d0c0b"), .4, reveal=w)
        gable(m, ww, l, h, r, ru); roof(m, ww, l, h, r, mat(CORR, "7a4c37"), .5, .4, .1, trim=st); m.xf = None; m.solid((x - ww / 2, -5, z - l / 2), (x + ww / 2, h + r * .6, z + l / 2))
    # trestle with ore bin
    for i in range(7):
        z = -8 - i * 6; y = 9 - i * .3
        for x in (-1.6, 1.6):
            m.beam((x * 1.6, -5, z), (x * .8, y, z), .34, .34, w)
        m.beam((-2.2, y * .5, z), (2.2, y * .5, z), .25, .25, w); m.beam((-1.6, y, z), (1.6, y, z), .4, .4, w)
        if i < 6:
            for x in (-.5, .5):
                m.beam((x, y + .3, z), (x, y, z - 6), .12, .14, DARK)
            m.box((-1.4, y - .1, z - 6), (1.4, y + .1, z), OLDWOOD, omit="")
    m.box((-4, 2, -52), (4, 8, -45), mat(PLANK, "6d5642"), omit="t"); m.quad([(-4, 2, -45), (4, 2, -45), (0, 0, -48)], w)
    for k in range(3):
        z = -14 - k * 4; m.box((-.7, 9 - (k + 1) * .2, z), (.7, 10.2 - (k + 1) * .2, z + 2.2), mat(PAINT, "6b3f2c"), .1, omit="")
    m.solid((-5, -5, -5), (5, 30, 5)); m.solid((-2.5, 0, -45), (2.5, 9.5, -8)); m.solid((-4, 2, -52), (4, 8, -45))
    return m


def castle():
    """Ruined castle: keep with a broken top, curtain wall, round towers, gate."""
    m = Model("castle"); m.grid = 5; s = mat(STONE, "8f897c"); s2 = mat(STONE, "7d786d"); r = random.Random(12); D = -26
    def ragged(o, t, ln, h, th, var, openings_=(), step=1.6):
        """Wall with a crumbling top."""
        o, t = V(o), V(t).normalized(); n = t.cross(Y); k = max(1, round(ln / step)); a = h
        for i in range(k):
            u0, u1 = ln * i / k, ln * (i + 1) / k; um = (u0 + u1) / 2
            a = max(h * .35, min(h, a + (r.random() - .5) * var)); top = round(a / .5) * .5
            segs = [(D, top)]
            for q in openings_:
                if q[0] < um < q[2]:
                    segs = [(D, q[1]), (q[3], top)] if top > q[3] + .5 else [(D, min(q[1], top))]
            for y0, y1 in segs:
                if y1 - y0 < .1:
                    continue
                p = lambda u, y, d: o + t * u + Y * y + n * d
                m.quad([p(u0, y0, 0), p(u1, y0, 0), p(u1, y1, 0), p(u0, y1, 0)], s, grid=8); m.quad([p(u1, y0, -th), p(u0, y0, -th), p(u0, y1, -th), p(u1, y1, -th)], s2, grid=8)
                m.quad([p(u0, y1, 0), p(u1, y1, 0), p(u1, y1, -th), p(u0, y1, -th)], mat(CARVED, "8a857a"))
                if y0 > D:
                    m.quad([p(u0, y0, -th), p(u1, y0, -th), p(u1, y0, 0), p(u0, y0, 0)], s2)
                m.quad([p(u1, max(y0, -1), 0), p(u1, max(y0, -1), -th), p(u1, y1, -th), p(u1, y1, 0)], s2); m.quad([p(u0, max(y0, -1), -th), p(u0, max(y0, -1), 0), p(u0, y1, 0), p(u0, y1, -th)], s2)
    # keep
    m.xf = Matrix.Translation((-8, 0, -10))
    slit = lambda ln, ys: [(ln * f - .5, y, ln * f + .5, y + 2.4) for f in (.3, .7) for y in ys]
    for i, (o, t, ln) in enumerate(sides(15, 17)):
        ragged(o, t, ln, [26, 22, 25, 15][i], 2.2, [2.0, 3.5, 2.0, 5][i], slit(ln, (6, 12, 18)), 1.0)
    m.xf = None; m.solid((-15.5, D, -18.5), (-.5, 20, -1.5))
    pts = [(-34, -34), (30, -38), (42, 4), (26, 36), (-26, 38), (-42, 4)]
    for i, a in enumerate(pts):
        b = pts[(i + 1) % 6]; a3, b3 = V((a[0], 0, a[1])), V((b[0], 0, b[1])); ln = (b3 - a3).length; t = (b3 - a3).normalized()
        if t.cross(Y).dot(a3) < 0:
            a3, b3 = b3, a3; t = -t
        gate = [(ln / 2 - 2.4, -.5, ln / 2 + 2.4, 5.5)] if i == 3 else []
        ragged(a3, t, ln, [9, 8, 5, 9.5, 7, 4][i], 1.9, [1.5, 2.5, 4, 1.2, 2.5, 3.5][i], gate)
        mid = (a3 + b3) / 2; m.solid((mid.x - ln / 2, D, mid.z - 1), (mid.x + ln / 2, 5, mid.z + 1), math.degrees(math.atan2(-t.z, t.x)))
    for i, (x, z) in enumerate(pts):
        R = 4.4; h = [15, 11, 7, 14, 9, 6][i]; n = 14; a = h
        for k in range(n):
            a0, a1 = -math.tau * k / n, -math.tau * (k + 1) / n; a = max(h * .5, min(h, a + (r.random() - .55) * 3)); top = round(a / .5) * .5
            c = V((x, 0, z)); e0, e1 = V((math.cos(a0), 0, math.sin(a0))), V((math.cos(a1), 0, math.sin(a1)))
            m.quad([c + e0 * R + Y * D, c + e1 * R + Y * D, c + e1 * R + Y * top, c + e0 * R + Y * top], s, uv=[(k * 1.97, D), (k * 1.97 + 1.97, D), (k * 1.97 + 1.97, top), (k * 1.97, top)], grid=8)
            i0, i1 = e0 * (R - 1.4), e1 * (R - 1.4); m.quad([c + i1, c + i0, c + i0 + Y * top, c + i1 + Y * top], s2); m.quad([c + e0 * R + Y * top, c + e1 * R + Y * top, c + i1 + Y * top, c + i0 + Y * top], mat(CARVED, "8a857a"))
            for e, f in ((e0, 1), (e1, -1)):
                q = [c + e * R + Y * h * .4, c + e * (R - 1.4) + Y * h * .4, c + e * (R - 1.4) + Y * top, c + e * R + Y * top]; m.quad(q[::-1] if f > 0 else q, s2)
        m.solid((x - 3.6, D, z - 3.6), (x + 3.6, h * .8, z + 3.6))
    for k in range(60):     # fallen stones
        a = r.random() * 6.3; q = 8 + r.random() * 30; x, z = q * math.cos(a), q * math.sin(a); b = .5 + r.random()
        m.box((x, -2, z), (x + b, .3 + b * .5, z + b * 1.3), s2, .08)
    return m


def temple():
    """Stepped jungle temple with a shrine on top and a side ruin."""
    m = Model("temple"); m.grid = 6; s = mat(CARVED, "8d8875"); d = mat(CARVED, "77735f"); r = random.Random(5); lv = 7; H = 3.6; B = 22
    for i in range(lv):
        a = B - i * 2.5; y = i * H
        m.box((-a, y - (14 if i == 0 else 0), -a), (a, y + H * .82, a), s, .12, grid=6); m.box((-a - .35, y + H * .82, -a - .35), (a + .35, y + H, a + .35), d, .08, omit="", grid=6)
        m.solid((-a, y - (14 if i == 0 else 0), -a), (a, y + H, a))
    top = lv * H
    for k in range(4):      # stairs on all four sides
        m.xf = Matrix.Rotation(math.pi / 2 * k, 4, "Y"); n = 42
        for i in range(n):
            y = top * i / n; x1 = B + 5.5 - (B + 5.5 - (B - (lv - 1) * 2.5)) * i / n
            m.box((x1 - 1.2, y - (.4 if i else 10), -2.6), (x1, y + top / n, 2.6), s, omit="bl", grid=99)
        for z in (-3.3, 3.3):
            q0, q1 = V((B + 6, 0, z)), V((B - (lv - 1) * 2.5 + .6, top, z)); m.beam(q0 + Y * .2, q1 + Y * .4, 1.3, 1.6, d); 
            m.box((B + 5, -8, z - 1), (B + 7.4, 2.2, z + 1), d, .1)
        m.xf = None
    a = 5.4
    for x in (-a, a - 2.2):
        for z in (-a, a - 2.2):
            m.box((x, top, z), (x + 2.2, top + 5, z + 2.2), s, .1)
    for i, (w, h) in enumerate(((6.0, 1.5), (5.0, 1.4), (3.9, 1.6))):
        y = top + 5 + sum((1.5, 1.4, 1.6)[:i]); m.box((-w, y, -w), (w, y + h, w), d if i % 2 else s, .15, omit="")
    m.box((-1.0, top, -1), (1.0, top + 1.2, 1), d, .1); m.quad([(-3, top + .02, 3), (3, top + .02, 3), (3, top + .02, -3), (-3, top + .02, -3)], mat(ROAD, "39352c")); m.solid((-a, top, -a), (a, top + 9, a))
    for i in range(9):      # colonnade, some fallen
        x = 34 + (i % 3) * 5; z = -14 + (i // 3) * 9; h = [7, 7, 3, 7, 1.5, 5, 7, 6, 2.5][i]
        m.cyl((x, -8, z), (x, h, z), .95, .85, 12, s); m.box((x - 1.2, -8, z - 1.2), (x + 1.2, .5, z + 1.2), d, .05)
        if h == 7:
            m.box((x - 1.2, 7, z - 1.2), (x + 1.2, 7.8, z + 1.2), d, .1)
    m.box((32.6, 7.8, -15.2), (40.4, 9, -12.8), s, .1, omit=""); m.cyl((44, .8, 2), (50, .7, 5), .9, .85, 12, s, cap0=True)
    for i in range(50):
        an = r.random() * 6.3; q = 24 + r.random() * 16; b = .6 + r.random() * 1.2; x, z = q * math.cos(an), q * math.sin(an)
        m.box((x, -3, z), (x + b, b * .5, z + b), d, .08)
    return m


ALL = {"carrier": carrier, "cargo": cargo, "yacht": yacht, "motorboat": motorboat, "fishing": fishing, "ferry": ferry, "fishfarm": fishfarm, **{"balloon_%d" % i: (lambda i=i: balloon(i)) for i in range(3)},
       "crane": crane, "quay": quay, **{"hulk_%d" % i: (lambda i=i: hulk(i)) for i in range(4)}, "solar_tower": solar_tower, "heliostat": heliostat, "mirror_post": mirror_post, "pole": pole, "mine": mine,
       "castle": castle, "temple": temple}
