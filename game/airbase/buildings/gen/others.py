from parts import *


def tower():
    m = Model("tower")
    s = sides(-9, -9, 9, 9)
    ab = [(.6, BASE), (4.6, CONC)]
    for i in range(4):
        facade(m, s[i], 4.6, CONC, [.4], 3.0, (2.2, 1.7), 1.0, 3.6, ab, doors=[(9, 2.2, 2.8, DARK)] if i == 0 else [(4, 1.2, 2.4, DOORM)] if i == 2 else [], seed=.1 * i)
    flat_roof(m, -9, -9, 9, 9, 4.6, .5)
    canopy(m, s[0][0], Z, 9, 4, 3.1, 2.2); steps(m, s[0][0], Z, 9, 3.4, 2)
    for x, z in ((6.4, 6), (6.4, -6), (-6.4, 6.2)):
        ac(m, x, z, 4.6)
    # shaft: slim concrete with chamfered corners and a glazed stair strip
    sh = mat(PANEL, "b9b6ac"); a, c = 3.7, .9
    ring = lambda k: [(-a * k, -(a - c) * k), (-a * k, (a - c) * k), (-(a - c) * k, a * k), ((a - c) * k, a * k), (a * k, (a - c) * k), (a * k, -(a - c) * k), ((a - c) * k, -a * k), (-(a - c) * k, -a * k)]
    r = ring(1)
    for i in range(8):
        p, q = V((r[i][0], 0, r[i][1])), V((r[(i + 1) % 8][0], 0, r[(i + 1) % 8][1]))
        t = (q - p).normalized(); L = (q - p).length; o = p + UP * 4.6
        if i % 2 == 0:
            w = [(L / 2 - .7, .9 + k * 3.4, L / 2 + .7, 3.6 + k * 3.4) for k in range(7)] if i in (0, 4) else [(L / 2 - .3, 1.6 + k * 6.8, L / 2 + .3, 3.4 + k * 6.8) for k in range(3)]
            m.wall(o, t, L, 24.4, w, sh)
            for u in w:
                m.window(o, t, u, room=(2.4, 3.4), base=.6, ny=2 if i in (0, 4) else 1, seed=.4, sill=False)
            if i in (0, 4):
                for u in (L / 2 - .95, L / 2 + .8):
                    m.wbox(o, t, (u, .4, u + .15, 24.4), .22, ZINC)
        else:
            m.wall(o, t, L, 24.4, [], sh)
    N = 12
    eq = mat(PAINT, "7b8688")
    ngon(m, N, 3.7, 27.6, 7.0, 29.6, sh); ngon(m, N, 7.0, 29.6, 7.0, 32.6, mat(SAND, "8d9694"))
    for i in range(N):   # plant floor: every other bay has louvres
        g = 2 * math.pi * (i + 1) / N; t = V((math.cos(g), 0, -math.sin(g))); n = V((math.sin(g), 0, math.cos(g)))
        o = n * (7.0 * math.cos(math.pi / N)) + UP * 29.6 - t * 1.6
        f = m.frame_at(o, t)
        if i % 2 == 0:
            m.quad([f(.2, .6, .05), f(3.0, .6, .05), f(3.0, 2.4, .05), f(.2, 2.4, .05)], mat(SLATS, "59646a"))
        else:
            m.quad([f(.4, 1.0, .04), f(2.8, 1.0, .04), f(2.8, 2.1, .04), f(.4, 2.1, .04)], (GLASS, (.32, .3, .7)), uv=[(.4, 1), (2.8, 1), (2.8, 2.1), (.4, 2.1)])
    # gallery
    ngon(m, N, 7.0, 32.35, 8.3, 32.6, sh); ngon(m, N, 8.3, 32.6, 8.3, 32.9, eq); disc(m, N, 8.3, 32.9, mat(ROUGH, "8d8a82"))
    m.rail([(8.2 * math.sin(2 * math.pi * (i + .5) / N), 32.9, 8.2 * math.cos(2 * math.pi * (i + .5) / N)) for i in range(N)], ZINC, close=True)
    # cab: low wall, leaning glass, deep roof
    ngon(m, N, 5.6, 32.9, 5.7, 33.8, eq)
    cb, ct, r0, r1 = 33.8, 37.0, 5.7, 6.5
    m.clear = True
    ngon(m, N, r0, cb, r1, ct, (FLAT, (0, 0, 0)))
    m.clear = False
    P = lambda r, i, y: V((r * math.sin(2 * math.pi * (i + .5) / N), y, r * math.cos(2 * math.pi * (i + .5) / N)))
    for i in range(N):
        m.beam(P(r0, i, cb), P(r1, i, ct), .14, .14, DARK)
        m.beam(P(r0 + .03, i, cb), P(r0 + .03, i + 1, cb), .16, .14, DARK)
        m.lamp(P(8.0, i, 33.0), UP * .4 - P(1, i, 0), 1.2, 0, 8)
    ngon(m, N, r1, ct, 7.3, ct + .25, DARK); ngon(m, N, 7.3, ct + .25, 7.3, ct + .85, mat(PAINT, "b9bdb9")); disc(m, N, 7.3, ct + .85, FLATROOF)
    m.indoor = True; m.bounce = .10
    disc(m, N, 6.6, ct - .02, mat(LINER, "3b4043"), down=True); disc(m, N, 5.6, 33.0, mat(EPOXY, "4b5256"))
    ngon(m, N, 4.9, 33.0, 4.9, 33.9, mat(PAINT, "50575b"))     # ring of desks
    ngon(m, N, 5.6, 33.93, 4.3, 33.9, mat(PAINT, "2e3437"))
    for i in range(N):
        for t in (.25, .7):
            p = P(5.0, i, 33.95).lerp(P(5.0, i + 1, 33.95), t); n = V((-p.x, 0, -p.z)).normalized(); s2 = UP.cross(n)
            if i % 4 != 3:
                q = [p + s2 * -.36 + UP * .05, p + s2 * .36 + UP * .05, p + s2 * .36 + UP * .5 - n * .1, p + s2 * -.36 + UP * .5 - n * .1]
                m.quad(q, (TUBE, (.03, .10, .12))); m.quad([x - n * .04 for x in q[::-1]], DARK)
    m.cyl((0, 33, 0), (0, ct, 0), .5, .5, 10, mat(PAINT, "5b6366"))
    for a in (0, 2.1, 4.2):
        m.lamp((2 * math.sin(a), ct - .2, 2 * math.cos(a)), -UP, 1.5, 0, 9, True)
    m.indoor = False
    top = ct + .85
    m.rail([P(6.9, i, top) for i in range(N)], ZINC, close=True)
    m.cyl((0, top, 0), (0, top + 1.6, 0), 2.2, 2.2, 14, eq, top=FLATROOF); m.cyl((1.0, top + 1.6, 0), (1.0, top + 2.4, 0), .5, .5, 10, ZINC)
    m.cyl((-1, top + 1.6, .4), (-1, top + 2.0, .4), .9, .9, 14, WHITE); 
    dome = [[(-1 + .9 * math.cos(b) * math.cos(a), top + 2.0 + .9 * math.sin(b), .4 - .9 * math.cos(b) * math.sin(a)) for a in [2 * math.pi * i / 14 for i in range(15)]] for b in [math.pi / 2 * j / 5 for j in range(6)]]
    m.loft(dome, WHITE)
    for x, z, h in ((4.6, 2, 5.2), (-4.6, 2.4, 4.2), (4, -3.6, 3.6), (-3.6, -4, 4.6), (0, 5, 3.2)):
        m.cyl((x, top, z), (x, top + h, z), .05, .025, 6, ZINC)
        m.beam((x - .5, top + h * .7, z), (x + .5, top + h * .7, z), .03, .03, ZINC)
    m.obstruction((0, top + 1.6, -1.2)); m.obstruction((4.6, top + 5.2, 2))
    m.text("CONTROL TOWER", V((-9.02, 3.6, -5.4)), Z, .6, F_DARK)
    for i, u in ((0, .9), (0, 17.1), (1, 9), (3, 9)):
        m.wallpack(*s[i][:2], u, 3.9)
    m.solid((-9, 0, -9), (9, 5, 9)); m.solid((-3.7, 4.6, -3.7), (3.7, 29, 3.7)); m.solid((-6.6, 28.5, -6.6), (6.6, top + 1.5, 6.6))
    return m


def office(name, D, L, floors, wall, seed=0.0, label="", glazed=False, pitched=False, base=None, pitch=3.6, size=(1.9, 1.7)):
    """Long block with its entrance on -X."""
    m = Model(name)
    fh = 3.6; h = .5 + floors * fh + .3; a, w = D / 2, L / 2
    s = sides(-a, -w, a, w); fl = [.5 + i * fh for i in range(floors)]
    bands = [(.5, BASE), (h, wall)]
    c = L / 2
    dd = [(c, 3.4, 3.1, mat(PAINT, "2d3438"))]
    facade(m, s[0], h, wall, fl, pitch, size, .9, fh, bands, doors=dd, seed=seed, keep=lambda i, f: not (glazed and abs((i + .5) * pitch + (L % pitch) / 2 - c) < 6.2))
    facade(m, s[2], h, wall, fl, pitch, size, .9, fh, bands, doors=[(c - 14, 1.3, 2.5, DOORM), (c + 14, 1.3, 2.5, DOORM)], seed=seed + .3)
    mid = int((D - 1.6) / pitch) // 2
    for k in (1, 3):
        facade(m, s[k], h, wall, fl, pitch, size, .9, fh, bands, keep=lambda i, f: i == mid, seed=seed + .5)
    if glazed:   # projecting glass stairwell over the entrance
        o = V((-a - 1.6, 3.5, -6)); gh = h - 3.5 + .5
        for oo, t, l, nx in ((o, Z, 12, 8), (V((-a, 3.5, -6)), -X, 1.6, 1), (V((-a - 1.6, 3.5, 6)), X, 1.6, 1)):
            f = m.frame_at(oo, t)
            m.quad([f(0, 0), f(l, 0), f(l, gh), f(0, gh)], (GLASS, (.4, fh / 10, seed + .7)), uv=[(0, 0), (l, 0), (l, gh), (0, gh)])
            for i in range(nx + 1):
                m.wbox(oo, t, (max(0, l * i / nx - .05), 0, min(l, l * i / nx + .05), gh), .1, DARK)
            for j in range(int(gh / 1.8) + 1):
                m.wbox(oo, t, (0, j * 1.8, l, j * 1.8 + .08), .08, DARK)
        m.box((-a - 1.75, 3.25, -6.1), (-a, 3.5, 6.1), CONC, omit="r"); m.box((-a - 1.75, 3.5 + gh, -6.1), (-a + .3, 3.75 + gh, 6.1), ZINC, omit="")
        for z in (-5.6, 5.6):
            m.cyl((-a - 1.4, 0, z), (-a - 1.4, 3.3, z), .16, .16, 12, CONC)
        m.lamp((-a - 1, 3.2, 0), -UP, 12, 0, 14); m.box((-a - 1.1, 3.2, -.8), (-a - .9, 3.26, .8), (LAMP, (1, .85, .65)), omit="")
    else:
        canopy(m, s[0][0], Z, c, 5, 3.3, 2.0)
    steps(m, s[0][0], Z, c, 4.6, 3)
    if pitched:
        # the ridge follows the long side: build it turned a quarter
        m.xf = Matrix.Rotation(math.pi / 2, 4, "Y")
        gable_roof(m, -w, w, a, h, h + D * .24, mat(ROOF, "4d4f50"), .5, wall)
        for u in range(int(-w) + 8, int(w) - 4, 11):
            m.box((u - .5, h + D * .1, -1.6), (u + .5, h + D * .24 + 1.1, -.8), wall, omit="b", top=DARK)
            for sd in (1, -1):   # roof windows
                k = D * .24 / a; z0, z1 = a * .62, a * .38
                q = [(u + 3, h + (a - z0) * k + .3, sd * z0), (u + 4.1, h + (a - z0) * k + .3, sd * z0), (u + 4.1, h + (a - z1) * k + .3, sd * z1), (u + 3, h + (a - z1) * k + .3, sd * z1)]
                m.quad(q if sd > 0 else [q[1], q[0], q[3], q[2]], (GLASS, (.2, .3, .1)), uv=[(0, 0), (1.1, 0), (1.1, 1.8), (0, 1.8)])
        m.xf = None
    else:
        flat_roof(m, -a, -w, a, w, h, .55, wall=wall)
        for z in range(int(-w) + 7, int(w) - 5, 10):
            ac(m, (z % 3 - 1) * a * .3, z, h)
        m.box((-a * .4, h, w * .35), (a * .5, h + 2.6, w * .35 + 7), mat(SAND, "7f8987"), .05, top=FLATROOF); m.vent(0, w * .35 + 3.5, h + 2.6)
        m.box((-a * .3, h, -w * .5), (a * .4, h + 2.4, -w * .5 + 5), mat(SLATS, "868f8f"), .05, top=FLATROOF)
    for sd, (o, t, l) in ((1, s[0]), (-1, s[2])):
        for u in (1.2, L * .27, L * .73, L - 1.2):
            p = m.frame_at(o, t)(u, 0); downpipe(m, p.x, p.z, h, t.cross(UP))
        for u in (L * .15, L * .85):
            m.wallpack(o, t, u, 3.5)
    if label:
        m.text(label, V((-a - .03, 3.75, 9.8 if glazed else 0)), Z, .62, F_DARK)
    m.solid((-a, 0, -w), (a, h + .5, w))
    if pitched:
        m.solid((-a * .5, h, -w), (a * .5, h + D * .2, w))
    m.extra["h"] = h
    return m


def ops():
    m = office("ops", 22, 84, 3, WHITE, .1, "OPERATIONS", True, pitch=3.4, size=(2.5, 1.9))
    h = m.extra["h"]
    was = m.detail
    lattice(m, 1.6, .5, h, h + 13, 8, mat(PAINT, "b8443a"), (4, -30), .09, .05); m.obstruction((4, h + 13, -30))
    for z, r in ((-22, 1.5), (-17.5, 1.1)):   # dishes
        m.cyl((-3, h, z), (-3, h + 1.4, z), .12, .12, 8, ZINC)
        d = V((-.5, .62, .6)).normalized(); c = V((-3, h + 1.9, z))
        e = d.orthogonal().normalized(); g = d.cross(e)
        rows = [[c + d * (.32 * r * (k / 4) ** 2) + (e * math.cos(t) + g * math.sin(t)) * r * k / 4 for t in [2 * math.pi * i / 16 for i in range(17)]] for k in range(5)]
        m.loft(rows, WHITE); m.loft(rows, WHITE, flip=True); m.beam(c, c + d * r * .8, .05, .05, ZINC)
    m.detail = was
    return m


def canteen():
    m = Model("canteen"); a, w, h = 15.0, 26.0, 5.6
    s = sides(-a, -w, a, w); bands = [(.4, BASE), (h, RBRICK)]
    facade(m, s[0], h, RBRICK, [.3], 5.0, (4.4, 3.4), .3, 4.6, bands, nx=3, ny=2, doors=[(26, 3.2, 3.2, DARK)])
    facade(m, s[2], h, RBRICK, [.3], 5.0, (2.0, 1.4), 1.6, 4.6, bands, doors=[(9, 3.2, 3.4, SHUT), (16, 1.2, 2.4, DOORM)], seed=.4)
    for k in (1, 3):
        facade(m, s[k], h, RBRICK, [.3], 5.0, (4.0, 2.4), 1.2, 4.6, bands, nx=3, seed=.2 * k)
    flat_roof(m, -a, -w, a, w, h, .5, wall=RBRICK)
    m.box((-a - 2.6, h - .7, -w + 2), (-a + .1, h - .4, w - 2), CONC, .04, omit="r")
    for z in range(-22, 23, 11):
        m.cyl((-a - 2.2, 0, z), (-a - 2.2, h - .7, z), .14, .14, 10, CONC)
        m.lamp((-a - 1.2, h - .8, z + 3), -UP, 8, 0, 12); m.box((-a - 1.5, h - .76, z + 2.7), (-a - .9, h - .7, z + 3.3), (LAMP, (1, .84, .62)), omit="t")
    for x, z in ((4, -16), (7, -8), (2, 10), (8, 16)):
        m.vent(x, z, h, 2.0)
    m.cyl((9, h, 2), (9, h + 3, 2), .35, .35, 12, ZINC)
    m.text("MESS HALL", V((-a - 2.63, h - .3, 0)), Z, 1.0, F_DARK)
    m.wallpack(*s[2][:2], 12, 3.8); m.wallpack(*s[2][:2], 40, 3.8)
    m.solid((-a, 0, -w), (a, h + .5, w))
    return m


def fire():
    m = Model("fire"); a, w, h = 16.0, 27.0, 7.6
    s = sides(-a, -w, a, w); bands = [(.6, BASE), (h, WHITE)]
    red = mat(SLATS, "9e2a20")
    dd = [(5.2 + i * 6.4, 5.0, 5.2, red) for i in range(6)]
    facade(m, s[0], h, WHITE, [.3], 4.0, (2.4, 1.6), 1.0, 3.4, bands, keep=lambda i, f: i > 9, doors=dd)
    for i, d in enumerate(dd):   # window band and number over each bay
        m.plate(*s[0][:2], (d[0] - 2.2, 2.6, d[0] + 2.2, 3.3), F_DARK, -.16)
        m.text(str(i + 1), V((-a - .02, 5.75, -w + d[0])), Z, .9, F_RED); m.wallpack(*s[0][:2], d[0] + 3.2, 5.6, 9)
        for k in (-2.75, 2.75):
            m.bollard(-a - .7, -w + d[0] + k)
    facade(m, s[2], h, WHITE, [.3, 3.9], 4.0, (2.0, 1.5), 1.0, 3.6, bands, doors=[(8, 1.2, 2.4, DOORM), (40, 1.2, 2.4, DOORM)], seed=.3)
    for k in (1, 3):
        facade(m, s[k], h, WHITE, [.3, 3.9], 4.0, (2.0, 1.5), 1.0, 3.6, bands, doors=[(5, 1.2, 2.4, DOORM)], seed=.2 * k)
    flat_roof(m, -a, -w, a, w, h, .5, wall=mat(PAINT, "9e2a20"))
    m.plate(*s[0][:2], (0, 6.9, 54, 7.6), mat(FLAT, "97271d"), .02)
    m.box((6, h, 17), (11, h + 6.5, 22), mat(SAND, "9aa19e"), .06, top=FLATROOF); m.obstruction((8.5, h + 6.5, 19.5))
    for x, z in ((-6, -18), (-4, -5), (3, 6), (4, -14)):
        ac(m, x, z, h)
    m.text("FIRE AND RESCUE", V((-a - .03, 1.0 + 5.0, 18.6)), Z, .72, F_RED)
    m.solid((-a, 0, -w), (a, h + .5, w)); m.solid((6, h, 17), (11, h + 6.5, 22))
    return m


def warehouse():
    m = Model("warehouse"); a, w, h, r = 16.0, 32.0, 8.2, 10.4
    s = sides(-a, -w, a, w); bands = [(1.3, BASE), (h, STEEL)]
    dd = [(8 + i * 8, 3.6, 4.6, SHUT) for i in range(6)]
    facade(m, s[0], h, STEEL, [], bands=bands, doors=dd + [(58, 1.2, 2.4, DOORM)])
    for d in dd:
        f = V((-a, 0, -w))
        m.box((-a - 1.5, 0, -w + d[0] - 1.9), (-a + .1, 1.1, -w + d[0] + 1.9), BASE, .04, omit="r")
        for k in (-1.95, 1.75):
            m.wbox(f, Z, (d[0] + k, 1.1, d[0] + k + .2, 4.8), .6, DARK)
        m.wbox(f, Z, (d[0] - 1.95, 4.7, d[0] + 1.95, 5.0), .7, DARK)
        for k in (-1.5, 1.2):
            m.box((-a - 1.65, .6, -w + d[0] + k), (-a - 1.48, 1.05, -w + d[0] + k + .3), DARK, omit="")
    canopy(m, V((-a, 0, -w)), Z, 28, 48, 5.6, 3.4, STEELD, posts=False)
    for u in (12, 28, 44):
        m.wallpack(V((-a, 0, -w)), Z, u, 5.2)
    for k in (1, 2, 3):
        facade(m, s[k], h, STEEL, [4.6], 5.3, (3.4, 1.1), 1.4, 3.6, bands, nx=3, doors=[(6, 1.2, 2.4, DOORM)], seed=.2 * k)
        for u in ([8, 24] if k != 2 else [10, 32, 54]):
            m.wallpack(*s[k][:2], u, 5.2)
    m.xf = Matrix.Rotation(math.pi / 2, 4, "Y")
    gable_roof(m, -w, w, a, h, r, ROOFM, .4, STEEL)
    for u in range(-26, 27, 13):
        m.cyl((u, r, 0), (u, r + .8, 0), .5, .5, 12, ZINC); m.cyl((u, r + .8, 0), (u, r + 1.1, 0), .8, .3, 12, ZINC)
        for sd in (1, -1):
            k = (r - h) / a; q = [(u + 5, r - 12 * k + .3, sd * 12), (u + 6.2, r - 12 * k + .3, sd * 12), (u + 6.2, r - 4 * k + .3, sd * 4), (u + 5, r - 4 * k + .3, sd * 4)]
            m.quad(q if sd > 0 else [q[1], q[0], q[3], q[2]], mat(PLASTER, "b9c4c0"))
    m.xf = None
    for u in (.4, 21, 43, 63.6):
        downpipe(m, a, -w + u, h, X); 
    m.solid((-a, 0, -w), (a, h, w)); m.solid((-a * .6, h, -w), (a * .6, r, w)); m.solid((-a - 1.5, 0, -w + 6), (-a, 1.1, w - 14))
    return m


def workshop():
    m = Model("workshop"); a, w, h = 11.0, 42.0, 6.6
    s = sides(-a, -w, a, w); bands = [(1.0, BASE), (h, STEELD)]
    dd = [(5 + i * 7, 4.4, 4.6, SHUT) for i in range(9)]
    facade(m, s[0], h, STEELD, [.2], 3.6, (2.2, 1.5), 1.1, 3.4, bands, keep=lambda i, f: i > 17, doors=dd + [(70, 1.2, 2.4, DOORM)])
    for i, d in enumerate(dd):
        m.text(str(i + 1), V((-a - .03, 5.1, -w + d[0])), Z, .9, F_WHITE)
        if i % 2:
            m.wallpack(*s[0][:2], d[0] + 3.5, 5.0)
    facade(m, s[2], h, STEELD, [2.6], 5, (3.6, 1.1), 1.2, 3.4, bands, nx=3, doors=[(20, 1.2, 2.4, DOORM), (60, 1.2, 2.4, DOORM)], seed=.4)
    for k in (1, 3):
        facade(m, s[k], h, STEELD, [2.6], 5, (3.6, 1.1), 1.2, 3.4, bands, nx=3, seed=.1 * k)
    for u in (14, 42, 70):
        m.wallpack(*s[2][:2], u, 4.8)
    flat_roof(m, -a, -w, a, w, h, .5, wall=STEELD)
    for z in range(-34, 35, 14):
        m.vent(2, z, h, 1.6); ac(m, -4, z + 6, h)
    m.text("MOTOR POOL", V((-a - .03, 5.0, 33)), Z, .8, F_WHITE)
    m.solid((-a, 0, -w), (a, h + .5, w))
    return m


def power():
    m = Model("power")
    s = sides(-22, -26, 0, 26); h = 9.5; bands = [(1.0, BASE), (h, CONC)]
    facade(m, s[0], h, CONC, [4.6], 5.0, (3.8, 2.6), 1.0, 5, bands, nx=4, ny=3, doors=[(10, 4.4, 4.6, SHUT), (30, 1.4, 2.5, DOORM)])
    facade(m, s[2], h, CONC, [], bands=bands, doors=[(16, 1.4, 2.5, DOORM), (36, 1.4, 2.5, DOORM)])
    for k in (1, 3):
        facade(m, s[k], h, CONC, [4.6], 5.0, (3.8, 2.6), 1.0, 5, bands, nx=4, ny=3, seed=.2 * k)
    for u in (8, 26, 44):
        m.wbox(*s[2][:2], (u - 3, 3.6, u + 3, 7.2), .3, mat(SLATS, "7e8785"), bevel=.03)
    flat_roof(m, -22, -26, 0, 26, h, .6)
    for z in (-16, 0, 16):   # diesel exhausts with silencers
        m.cyl((-5, h, z), (-5, h + 1.6, z), .35, .35, 12, ZINC); m.cyl((-5, h + 1.6, z), (-5, h + 4.4, z), .8, .8, 16, ZINC); m.cyl((-5, h + 4.4, z), (-5, h + 8.0, z), .35, .35, 12, ZINC, top=DARK)
        m.vent(-14, z + 5, h, 2.6, 1.4); m.obstruction((-5.6, h + 4.4, z - .6))
    m.text("POWER PLANT", V((-22.03, 7.7, -8)), Z, 1.0, F_DARK)
    for u in (4, 20, 40):
        m.wallpack(*s[0][:2], u, 4.6)
    for u in (12, 28, 46):
        m.wallpack(*s[2][:2], u, 7.6)
    # transformer yard
    m.quad([(0, .11, 28), (21.6, .11, 28), (21.6, .11, -28), (0, .11, -28)], PEBBLE)
    for z in (-18, -4, 10):
        m.box((5, 0, z - 2.6), (12, .35, z + 2.6), BASE, .04)
        tg = mat(PAINT, "74807a")
        m.box((6, .5, z - 1.6), (11, 3.6, z + 1.6), tg, .08, omit="")
        for sd in (-1, 1):
            for i in range(9):
                m.box((6.3 + i * .5, .8, z + sd * 2.05 - .35), (6.42 + i * .5, 3.2, z + sd * 2.05 + .35), tg, omit="")
        m.cyl((6.4, 4.5, z), (10.6, 4.5, z), .5, .5, 14, tg, cap0=True)
        for x in (7, 8.5, 10):
            for k in range(5):
                m.cyl((x, 3.6 + k * .2, z - 1), (x, 3.75 + k * .2, z - 1), .16, .1, 8, mat(PAINT, "6b3b2a"))
            m.beam((x, 4.6, z - 1), (x, 7.4, z - 1), .03, .03, DARK)
        m.box((5.4, 0, z + 5 - .15), (12.6, 4.6, z + 5 + .15), CONC, .04)
        m.solid((5, 0, z - 2.6), (12, 5, z + 2.6))
    for x in (4, 15):
        for z in (-22, 16):
            lattice(m, .8, .6, 0, 8, 7, ZINC, (x, z), .08, .05)
        m.beam((x, 7.6, -22), (x, 7.6, 16), .3, .3, ZINC)
    m.detail = True
    zf = mat(PAINT, "8f9896")
    for a, b in (((0, -28), (21.6, -28)), ((21.6, -28), (21.6, 28)), ((21.6, 28), (0, 28))):
        p, q = V((a[0], 0, a[1])), V((b[0], 0, b[1])); L = (q - p).length; n = int(L / 2.6)
        for i in range(n + 1):
            m.beam(p.lerp(q, i / n), p.lerp(q, i / n) + UP * 2.4, .06, .06, zf)
        for i in range(12):
            m.beam(p + UP * (.15 + i * .2), q + UP * (.15 + i * .2), .015, .015, zf)
    m.detail = False
    m.solid((-22, 0, -26), (0, h + .6, 26))
    return m


def watertower():
    m = Model("watertower"); c = mat(ROUGH, "b0ada4")
    prof = [(3.2, 0), (2.5, 4), (2.1, 12), (2.0, 20), (2.3, 24), (3.4, 26.5), (5.6, 29), (7.4, 31), (7.9, 32.4), (7.9, 34.6)]
    ring = [2 * math.pi * i / 28 for i in range(29)]
    m.loft([[(r * math.sin(t), y, r * math.cos(t)) for t in ring] for r, y in prof], c, grid=4)
    m.loft([[(r * math.sin(t), y, r * math.cos(t)) for t in ring] for r, y in ((8.05, 34.6), (8.05, 35.0))], ZINC); 
    m.loft([[(r * math.sin(t), y, r * math.cos(t)) for t in ring] for r, y in ((8.05, 35.0), (4, 36.2), (.05, 36.6))], FLATROOF)
    for i in range(7):
        m.wbox(V((-2.05 - (.4 if i == 0 else 0), 3 + i * 3, 0)), Z, (-.35, 0, .35, 1.4), .12, (GLASS, (.3, .3, .5)))
    m.door(V((-3.05, 0, 0)), Z, 0, DOORM)
    m.rail([(7.8 * math.sin(t), 35.1, 7.8 * math.cos(t)) for t in ring[:-1:2]], ZINC, close=True)
    m.cyl((0, 36.5, 0), (0, 39.5, 0), .06, .04, 6, ZINC); m.obstruction((.6, 36.5, 0)); m.obstruction((-7.8, 35.1, 0)); m.obstruction((7.8, 35.1, 0))
    m.lamp((-9, .5, 0), (.5, 1, 0), 60, .3, 45); m.lamp((6, .5, 7), (-.4, 1, -.5), 60, .3, 45)
    m.solid((-2.4, 0, -2.4), (2.4, 28, 2.4)); m.solid((-6, 27.5, -6), (6, 36.4, 6))
    return m


def fuel():
    m = Model("fuel"); tw = mat(PLASTER, "c6c5bd")
    m.quad([(-60, .1, 60), (60, .1, 60), (60, .1, -60), (-60, .1, -60)], mat(PANEL, "85827a"), grid=8)
    ring = lambda r, y, n=40: [(r * math.sin(2 * math.pi * i / n), y, r * math.cos(2 * math.pi * i / n)) for i in range(n + 1)]
    m.quad([(-22, .16, 57), (57, .16, 57), (57, .16, -57), (-22, .16, -57)], PEBBLE, grid=8)
    for a, b in (((-22.3, -57.3), (57.3, -57)), ((-22.3, 57), (57.3, 57.3)), ((-22.3, -57), (-22, 57)), ((57, -57), (57.3, 57)), ((-22, -.15), (57, .15)), ((17.4, -57), (17.7, 57))):
        m.box((a[0], 0, a[1]), (b[0], 1.5, b[1]), CONC, .04)
    R, H = 13.0, 12.5
    for k, (x, z) in enumerate(((-2.4, -28.5), (-2.4, 28.5), (37.3, -28.5), (37.3, 28.5))):
        at = lambda pts: [(p[0] + x, p[1], p[2] + z) for p in pts]
        m.loft([at(ring(R + .5, 0)), at(ring(R + .5, .4))], BASE)
        m.loft([at(ring(R, y)) for y in (.3, 2.4)], tw); m.loft([at(ring(R, y)) for y in (2.4, 5.8, 9.2, H)], tw)
        m.loft([at(ring(R + .12, H - .15)), at(ring(R + .12, H + .1))], ZINC); m.loft([at(ring(r, y)) for r, y in ((R + .12, H + .1), (6, H + 1.0), (.05, H + 1.5))], mat(PLASTER, "b3b3ac"))
        for y in (2.4, 5.8, 9.2):
            m.loft([at(ring(R + .03, y - .05)), at(ring(R + .03, y + .05))], mat(PAINT, "a5a49d"))
        # stairs winding up the shell
        m.detail = True
        n = 44
        P = lambda i, r, dy=0: V((x + r * math.sin(-1.2 + i * .042), .4 + i * (H / n) + dy, z + r * math.cos(-1.2 + i * .042)))
        for i in range(n):
            a, b = P(i, R), P(i, R + .9); m.beam(a, b, .3, .05, ZINC)
            m.beam(P(i, R + .9), P(i, R + .9, 1.1), .035, .035, ZINC)
            m.beam(P(i, R + .9, 1.1), P(i + 1, R + .9, 1.1), .045, .045, ZINC); m.beam(P(i, R + .9, .0), P(i + 1, R + .9, 0), .05, .16, ZINC)
        m.detail = False
        m.rail([(x + (R - .1) * math.sin(t * .2618), H + .1, z + (R - .1) * math.cos(t * .2618)) for t in range(24)], ZINC, close=True)
        m.cyl((x, H + 1.4, z), (x, H + 2.2, z), .3, .3, 10, ZINC); m.obstruction((x + 1, H + 1.4, z))
        m.text("JET A-1", V((x - R - .06, 7.0, z)), Z, 2.0, F_DARK); m.text("T%d" % (k + 1), V((x - R - .06, 9.6, z)), Z, 1.5, F_DARK)
        for i in range(12):
            t0 = 2 * math.pi * i / 12
            m.solid((x - R * .7, 0, z - R * .95), (x + R * .7, H, z + R * .95)) if i == 0 else m.solid((x - R * .95, 0, z - R * .7), (x + R * .95, H, z + R * .7)) if i == 1 else None
        for q, r in ((-5, .22), (-4, .16)):   # feed pipes
            m.cyl((x - R + .3, .9, z + q), (-26, .9, z + q), r, r, 12, tw if r > .2 else mat(PAINT, "8f3a2c"))
            for u in range(int(-24), int(x - R), 6):
                m.box((u - .15, 0, z + q - .2), (u + .15, .8, z + q + .2), BASE)
            m.cyl((-26, .9, z + q), (-26, .9, 0), r, r, 12, tw if r > .2 else mat(PAINT, "8f3a2c"), cap0=True)
    # pump house and pipe bridge to the loading rack
    s = sides(-34, -7, -28, 7)
    for i in range(4):
        facade(m, s[i], 4.2, STEEL, [.2], 4, (1.8, 1.2), 1.4, 3.6, [(.8, BASE), (4.2, STEEL)], doors=[(7, 2.6, 2.8, SHUT)] if i == 0 else [])
    flat_roof(m, -34, -7, -28, 7, 4.2, .4, wall=STEEL); m.vent(-31, 0, 4.2)
    for i, z in enumerate((-5, -4.2, -3.4, 3.4, 4.2)):
        m.cyl((-28, 5.2, z * .25), (-52, 5.2, z * .25), .13, .13, 10, [tw, mat(PAINT, "8f3a2c"), tw, mat(PAINT, "b38b2a"), tw][i])
    for x in (-29, -36, -43, -50):
        m.beam((x, 0, -1.6), (x, 5.8, -1.6), .2, .2, ZINC); m.beam((x, 0, 1.6), (x, 5.8, 1.6), .2, .2, ZINC); m.beam((x, 5.0, -1.6), (x, 5.0, 1.6), .2, .2, ZINC); m.beam((x, 5.8, -1.6), (x, 5.8, 1.6), .2, .2, ZINC)
    m.box((-54, 5.9, -17), (-42, 6.6, 17), WHITE, .06, omit=""); m.plate(V((-54.02, 0, -17)), Z, (0, 6.0, 34, 6.5), mat(FLAT, "7e2a22"), .03)
    for z in (-15, -5, 5, 15):
        for x in (-52.6, -43.4):
            m.beam((x, 0, z), (x, 5.9, z), .3, .3, ZINC); m.solid((x - .2, 0, z - .2), (x + .2, 5.9, z + .2))
    for z in (-10, 10):
        m.box((-52, 0, z - .9), (-44, .25, z + .9), CONC, .05)
        for x in (-50, -46.5):
            m.box((x - .5, .25, z - .35), (x + .5, 2.0, z + .35), mat(PAINT, "b9bcb8"), .05); m.plate(V((x - .52, 0, z)), Z, (-.25, 1.3, .25, 1.75), F_DARK); m.cyl((x + .8, .25, z), (x + .8, 5.9, z), .08, .08, 8, tw)
        for x in (-51, -48, -45):
            m.box((x - .6, 5.84, z - .15), (x + .6, 5.9, z + .15), (LAMP, (1, .9, .75)), omit="t"); m.lamp((x, 5.8, z), -UP, 9, 0, 16)
    m.text("FUEL DEPOT", V((-54.06, 6.05, 0)), Z, .5, F_WHITE); m.text("NO SMOKING", V((-34.03, 3.35, 0)), Z, .5, F_RED)
    for x, z in ((-24, -50), (-24, 50), (54, -2), (54, 2), (17.5, -55), (17.5, 55)):   # flood masts
        m.cyl((x, 0, z), (x, 14, z), .16, .09, 8, ZINC)
        m.flood((x, 14, z), (-x * .04 + .2, -1, -z * .02)); m.lamp((x, 13.8, z), (-x * .015, -1, -z * .015), 80, 0, 60)
    m.solid((-54, 5.9, -17), (-42, 6.6, 17)); m.solid((-34, 0, -7), (-28, 4.6, 7))
    return m


def radome():
    m = Model("radome")
    lattice(m, 11, 9, .4, 19, 4, mat(GALV, "a1a6a6"), leg=.42, brace=.18)
    for x in (-5.5, 5.5):
        for z in (-5.5, 5.5):
            m.box((x - 1, 0, z - 1), (x + 1, .6, z + 1), BASE, .06)
    m.cyl((0, 0, 0), (0, 19, 0), 1.3, 1.3, 14, mat(SAND, "8f9896"))
    N = 16
    ngon(m, N, 5, 18.6, 7.6, 19.4, CONC); ngon(m, N, 7.6, 19.4, 7.6, 20.0, CONC); disc(m, N, 7.6, 20.0, BASE)
    m.rail([(7.4 * math.sin(2 * math.pi * (i + .5) / N), 20, 7.4 * math.cos(2 * math.pi * (i + .5) / N)) for i in range(N)], ZINC, close=True)
    # panelled sphere: flat facets with raised seams
    R, cy = 6.9, 26.2
    rows = [math.radians(-62 + 152 * j / 9) for j in range(10)]
    pt = lambda j, i, r=R: V((r * math.cos(rows[j]) * math.sin(2 * math.pi * (i + .5 * (j % 2)) / 18), cy + r * math.sin(rows[j]), r * math.cos(rows[j]) * math.cos(2 * math.pi * (i + .5 * (j % 2)) / 18)))
    skin = mat(PLASTER, "d4d5d0"); seam = mat(PAINT, "b4b7b3")
    for j in range(9):
        for i in range(18):
            a, b = pt(j, i), pt(j, i + 1)
            if j % 2 == 0:
                c, d = pt(j + 1, i), pt(j + 1, i + 1); tr = [(a, b, c), (b, d, c)]; e = [(a, b), (a, c), (b, c)]
            else:
                c, d = pt(j + 1, i + 1), pt(j + 1, i + 2); tr = [(a, b, c), (b, d, c)]; e = [(a, b), (a, c), (b, c)]
            for t in tr:
                if (t[1] - t[0]).cross(t[2] - t[0]).length > 1e-4:
                    m.quad(t, skin, [((q - V((0, cy, 0))) / R * .5 + (t[1] - t[0]).cross(t[2] - t[0]).normalized() * .5) for q in t])
            m.detail = True
            for p, q in e:
                if (p - q).length > .05:
                    m.beam(p * 1.0 + (p - V((0, cy, 0))) * .003, q + (q - V((0, cy, 0))) * .003, .09, .05, seam)
            m.detail = False
    m.cyl((0, 20, 0), (0, 20.6, 0), 3.6, 3.4, 24, ZINC)
    m.obstruction((0, cy + R, 0)); m.ladder((-1.32, 0, 0), 18.4, -X, ZINC)
    m.box((3, 0, -8.4), (8, 3, -5.6), mat(SAND, "8a9391"), .05, top=FLATROOF); m.door(V((3, 0, -8.4)), Z, 1.4, DOORM); m.wallpack(V((3, 0, -8.4)), Z, 1.4, 2.5)
    m.lamp((-10, 1, 0), (.4, 1, 0), 70, .2, 45); m.lamp((6, 1, 9), (-.2, 1, -.5), 70, .2, 45)
    m.solid((-5.5, 0, -5.5), (5.5, 20, 5.5)); m.solid((-5, 20, -5), (5, 32, 5)); m.solid((3, 0, -8.4), (8, 3, -5.6))
    return m


def radar():
    m = Model("radar"); rw = mat(PAINT, "a94a3c")
    lattice(m, 8, 5.2, .4, 19, 6, ZINC, leg=.32, brace=.15)
    for x in (-4, 4):
        for z in (-4, 4):
            m.box((x - .8, 0, z - .8), (x + .8, .6, z + .8), BASE, .05)
    m.box((-3.4, 19, -3.4), (3.4, 19.35, 3.4), mat(PAINT, "8b9394"), .04, omit="")
    m.rail([(-3.3, 19.35, -3.3), (3.3, 19.35, -3.3), (3.3, 19.35, 3.3), (-3.3, 19.35, 3.3)], ZINC, close=True)
    m.box((-1.3, 19.35, -1.3), (1.3, 21, 1.3), mat(PAINT, "a9afad"), .08); m.cyl((0, 21, 0), (0, 21.8, 0), .8, .55, 16, mat(PAINT, "a9afad"))
    m.ladder((-2.7, 0, 0), 18.4, -X, ZINC); m.obstruction((3.2, 20.4, 3.2)); m.obstruction((-3.2, 20.4, -3.2))
    m.box((-6.5, 0, 4.4), (-1, 3, 6.9), mat(SAND, "8a9391"), .05, top=FLATROOF); m.door(V((-6.5, 0, 4.4)), Z, 1.2, DOORM); m.wallpack(V((-6.5, 0, 4.4)), Z, 1.2, 2.5)
    m.lamp((-9, 1, 0), (.4, 1, 0), 50, .2, 40)
    m.solid((-4, 0, -4), (4, 21, 4)); m.solid((-6.5, 0, 4.4), (-1, 3, 6.9))
    m.extra["spin"] = [0, 21.8, 0]
    return m


def radar_dish():
    """Turning antenna, origin at its bearing. Looks towards -X."""
    m = Model("radar_dish"); f = mat(PAINT, "b9bdb9"); g = mat(GALV, "a5a9a8"); W, H = 5.6, 1.7
    sh = lambda u, v, d=0.0: V((-.55 + d - .9 * (u / W) ** 2 * 1.0 - .35 * (v / H) ** 2, 1.9 + v, u))
    us = [W * (i / 10 * 2 - 1) for i in range(11)]; vs = [H * (j / 5 * 2 - 1) for j in range(6)]
    rows = [[sh(u, v) for u in us] for v in vs]
    m.loft(rows, f); m.loft([[sh(u, v, .06) for u in us] for v in vs], f, flip=True)
    m.box((-.5, 0, -.5), (.5, 1.0, .5), mat(PAINT, "8b9394"), .06, omit="")
    for u in (-4, -2, 0, 2, 4):
        m.beam(sh(u, -H, .1), sh(u, 0, .7), .08, .08, g); m.beam(sh(u, 0, .7), sh(u, H, .1), .08, .08, g)
    for v in (-1.2, 0, 1.2):
        m.beam(sh(-W + .3, v, .2), sh(0, v, .3), .08, .08, g); m.beam(sh(0, v, .3), sh(W - .3, v, .2), .08, .08, g)
    m.beam((.3, 1, 0), (.3, 2, 0), .4, .4, g)
    for s in (-1, 1):
        m.beam((-.4, .9, s * .4), (-3.6, 1.5, s * .15), .08, .08, g)
    m.box((-3.9, 1.3, -.5), (-3.4, 1.75, .5), mat(PAINT, "50585b"), .04, omit="")
    m.beam((-.1, 3.75, -3.6), (-.1, 3.75, 3.6), .18, .3, f, True)
    m.beam((.5, .7, 0), (2.4, 1.0, 0), .25, .25, g); m.box((2.1, .6, -.6), (2.8, 1.4, .6), mat(PAINT, "8b9394"), .05, omit="")
    return m


def gate():
    m = Model("gate")
    # local z runs across the road; lanes at z = -5.5 and 5.5
    m.box((-9, 0, -2.4), (9, .2, 2.4), CONC, .05)
    s = sides(-3.4, -1.7, 3.4, 1.7, .2)
    for i in range(4):
        facade(m, s[i], 3.2, mat(SAND, "7f8987"), [0], 1.7, (1.4, 1.5), 1.05, 3.0, [(.9, mat(PLASTER, "8f958f")), (3.2, mat(SAND, "7f8987"))], margin=.0, seed=.3, doors=[(5.6, 1.0, 2.3, DOORM)] if i == 1 else [])
    m.quad([(-3.4, 3.4, 1.7), (3.4, 3.4, 1.7), (3.4, 3.4, -1.7), (-3.4, 3.4, -1.7)], FLATROOF)
    m.box((-6, 5.4, -15), (6, 6.2, 15), mat(PAINT, "5b676a"), .08, omit="", top=FLATROOF); m.box((-5.9, 5.36, -14.9), (5.9, 5.4, 14.9), mat(LINER, "c2c4c0"), omit="t")
    for x in (-4.6, 4.6):
        for z in (-13.4, 0, 13.4):
            if z or True:
                m.cyl((x, 0, z), (x, 5.4, z), .2, .2, 14, ZINC); m.solid((x - .2, 0, z - .2), (x + .2, 5.4, z + .2))
    for x in (-3, 3):
        for z in (-9.5, -5.5, 5.5, 9.5):
            m.box((x - .7, 5.3, z - .15), (x + .7, 5.36, z + .15), (LAMP, (1, .92, .78)), omit="t"); m.lamp((x, 5.2, z), -UP, 9, 0, 18)
    for d in (-1, 1):   # raised barrier in and lowered barrier out
        x = d * 7.0
        m.box((x - .25, .2, d * 2.0 - .25), (x + .25, 1.25, d * 2.0 + .25), YELLOW, .04)
        a = V((x, 1.05, d * 2.0)); dr = V((0, 0, d)) if d > 0 else V((0, .96, -.28)); m.detail = True
        for k in range(12):
            m.beam(a + dr * (k * .52), a + dr * (k * .52 + .52), .1, .12, F_RED if k % 2 else F_WHITE)
        m.detail = False
    m.text("AIR BASE", V((6.03, 5.55, 0)), -Z, .55, F_WHITE); m.text("AIR BASE", V((-6.03, 5.55, 0)), Z, .55, F_WHITE)
    for x in (-8.6, 8.6):
        for z in (-1.8, 1.8):
            m.bollard(x, z, .2)
    m.solid((-3.4, 0, -1.7), (3.4, 3.4, 1.7)); m.solid((-6, 5.4, -15), (6, 6.2, 15))
    return m


def navhut():
    m = Model("navhut"); o = mat(PAINT, "b6532c")
    m.box((-1.6, .15, -2.6), (1.6, 2.7, .4), WHITE, .05); m.box((-1.75, 2.7, -2.75), (1.75, 2.85, .55), DARK, .03, omit=""); m.box((-1.9, 0, -2.9), (1.9, .2, 2.9), BASE, .04)
    m.door(V((-1.6, .15, -2.6)), Z, 1.5, DOORM); m.box((1.6, 1.0, -1.6), (2.0, 1.9, -.6), mat(SLATS, "a4a8a8"), .03, omit="l")
    lattice(m, .7, .5, .2, 12.5, 14, o, (0, 2.0), .07, .04)
    for y in (4, 8, 12):
        m.box((-.75, y - .25, .8), (-.55, y + .25, 3.2), WHITE, .03, omit="")
    m.obstruction((0, 12.5, 2.0)); m.wallpack(V((-1.6, 0, -2.6)), Z, 1.5, 2.45, 6)
    m.solid((-1.9, 0, -2.9), (1.9, 2.8, .6)); m.solid((-.4, 0, 1.6), (.4, 12.5, 2.4))
    return m
