# Buildings. The front (street side) is +x, the ridge usually runs along z, ground is y = 0.
# Slots: W wall, R roof, A accent. The game gives them a texture and colour for each house (see PALETTE in settlements.gd).
from base import *
WHITE1 = (1.0, 1.0, 1.0)
W = (64 + PLASTER, WHITE1); R = (128 + TILES, WHITE1); A = (192 + PAINT, WHITE1); AP = (192 + PLANK, WHITE1)
PANEL_PV = mat(PAINT, "10161f"); FLATROOF = mat(DAM, "6d6d6a"); GLASSY = (GLASS, (.42, .3, .37)); BRICKC = mat(BRICK, "8a4a38"); PAVING = mat(DAM, "8f8a80")


def T(x=0.0, z=0.0, a=0.0, y=0.0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(a), 4, "Y")


def vol(m, x, z, a, w, l, h, rise=0.0, kind=0, deep=5.0):
    """Collision box and the simple far shape. kind: 0 saddle roof with the ridge along z, 1 flat, 2 hip, 3 round tank."""
    m.solids.append([[x, (h + rise * .6 - deep) / 2, z], [w, h + rise * .6 + deep, l], a])
    m.extra.setdefault("far", []).append([x, z, a, w, l, h, rise, kind])


def pane(m, o, t, q, room=(.36, .3), d=.03, seed=.5, nx=2, ny=2, frame=TRIM, bar=.07):
    """Window set flat on the wall: one pane and a thin frame. Cheaper than window()."""
    f = m.frame_at(o, t); u0, v0, u1, v1 = q
    m.quad([f(u0, v0, d), f(u1, v0, d), f(u1, v1, d), f(u0, v1, d)], (GLASS, (room[0], room[1], seed)), uv=[(u0, v0), (u1, v0), (u1, v1), (u0, v1)], grid=99)
    was, m.detail = m.detail, True
    b = bar
    r = [(u0 - b, v0 - b, u1 + b, v0), (u0 - b, v1, u1 + b, v1 + b), (u0 - b, v0, u0, v1), (u1, v0, u1 + b, v1)]
    r += [(u0 + (u1 - u0) * i / nx - .03, v0, u0 + (u1 - u0) * i / nx + .03, v1) for i in range(1, nx)]
    r += [(u0, v0 + (v1 - v0) * i / ny - .03, u1, v0 + (v1 - v0) * i / ny + .03) for i in range(1, ny)]
    for a, c, e, g in r:
        m.quad([f(a, c, d + .02), f(e, c, d + .02), f(e, g, d + .02), f(a, g, d + .02)], frame)
    m.detail = was


def grid_panes(m, o, t, ln, floors, fh, n, w, h, sill, y0=0.0, rnd=None, frame=TRIM, nx=2, ny=1, skip=()):
    rnd = rnd or random.Random(m.name)
    for f in range(floors):
        for i in range(n):
            if (f, i) in skip:
                continue
            u = ln * (i + .5) / n; v = y0 + f * fh + sill
            pane(m, o, t, (u - w / 2, v, u + w / 2, v + h), (max(w, 3.0) / 10, .3), seed=rnd.random(), nx=nx, ny=ny, frame=frame)


def dormer(m, x, y, z, w=2.0, h=1.5, d=2.4, k=1, rm=R, seed=.4):
    """Dormer with its window plane at x, looking along k * x."""
    a, b = (x - d, x) if k > 0 else (x, x + d)
    m.box((a, y, z - w / 2), (b, y + h, z + w / 2), W, omit="bt")
    m.box((min(a, b) - (0 if k > 0 else .25), y + h, z - w / 2 - .2), (max(a, b) + (.25 if k > 0 else 0), y + h + .16, z + w / 2 + .2), rm, omit="")
    o, t = (V((x, 0, z + w / 2)), -Z) if k > 0 else (V((x, 0, z - w / 2)), Z)
    pane(m, o, t, (.2, y + .25, w - .2, y + h - .15), seed=seed)


def solar(m, w, l, h, rise, z0, z1, k=1, lo=.25, hi=.85):
    """Solar panels lying on a saddle roof slope."""
    p = lambda s, z: V((k * (w / 2) * (1 - s), h + rise * s + .34, z))
    n = max(1, round((z1 - z0) / 1.05))
    for i in range(n):
        for j in range(2):
            a, b = z0 + (z1 - z0) * i / n + .03, z0 + (z1 - z0) * (i + 1) / n - .03
            s0, s1 = lo + (hi - lo) * j / 2 + .01, lo + (hi - lo) * (j + 1) / 2 - .01
            q = [p(s0, b), p(s0, a), p(s1, a), p(s1, b)]
            m.quad(q if k > 0 else q[::-1], (FLAT, hexc("0c1220")), grid=99)


def hiproof(m, w, l, h, rise, mt, over=.5):
    a, b = w / 2 + over, l / 2 + over; r = max(b - a, .05); e = h - .15
    c = [V((a, e, b)), V((a, e, -b)), V((-a, e, -b)), V((-a, e, b))]; p, q = V((0, h + rise, r)), V((0, h + rise, -r))
    m.quad([c[0], c[1], q, p], mt); m.quad([c[2], c[3], p, q], mt); m.quad([c[3], c[0], p], mt); m.quad([c[1], c[2], q], mt)
    m.quad([c[3], c[2], c[1], c[0]], TRIM)
    for i in range(4):
        j = (i + 1) % 4
        m.quad([c[i] - Y * .2, c[j] - Y * .2, c[j], c[i]], TRIM)


def flat_box(m, x0, x1, z0, z1, h, wall=W, roofm=FLATROOF, para=.5, deep=5.0, cap=ZINC):
    """Box with a parapet."""
    m.box((x0, -deep, z0), (x1, h, z1), wall, top=roofm)
    for a, b in (((x0, z0), (x1, z0 + .25)), ((x0, z1 - .25), (x1, z1)), ((x0, z0 + .25), (x0 + .25, z1 - .25)), ((x1 - .25, z0 + .25), (x1, z1 - .25))):
        m.box((a[0], h, a[1]), (b[0], h + para, b[1]), wall, top=cap)


def walls_of(x0, x1, z0, z1):
    return [(V((x1, 0, z1)), -Z, z1 - z0), (V((x0, 0, z0)), Z, z1 - z0), (V((x0, 0, z1)), X, x1 - x0), (V((x1, 0, z0)), -X, x1 - x0)]


def bungalow():
    m = Model("bungalow"); m.grid = 7
    house_at(m, 8.6, 14, 2.9, 3.0, W, R, bays=4, trim=TRIM, base=.3, deep=5, over=.7, win=(1.6, 1.2))
    m.box((-7.6, .02, -4), (-4.3, .22, 3.5), PAVING, omit="b")
    m.box((-2.2, -5, 7), (2.6, 2.6, 13), W, top=FLATROOF); m.box((-2.3, 2.6, 6.95), (2.75, 2.8, 13.15), TRIM, top=FLATROOF, omit="b")
    m.plate((2.6, 0, 13), -Z, (.6, 0, 5.2, 2.2), AP, .04)
    vol(m, 0, 0, 0, 8.6, 14, 2.9, 3.0); vol(m, .2, 10, 0, 4.8, 6, 2.7, 0, 1)
    return m


def cottage():
    """One floor and a lived-in roof, dormers to the street."""
    m = Model("cottage"); m.grid = 7
    house_at(m, 8.0, 12, 3.0, 4.2, W, R, bays=4, base=.4, deep=5)
    for z in (-3, 0.4, 3.6):
        dormer(m, 3.2, 3.5, z, 1.9, 2.2, seed=.2 + z * .07)
    dormer(m, -3.2, 3.5, 0, 3.6, 2.2, k=-1, seed=.77)
    vol(m, 0, 0, 0, 8, 12, 3.0, 4.2)
    return m


def cottage_pv():
    m = Model("cottage_pv"); m.grid = 7
    house_at(m, 8.4, 13, 3.0, 3.9, W, R, bays=4, base=.4, deep=5)
    solar(m, 8.4, 13, 3.0, 3.9, -5, 3.2, -1)
    m.box((4.0, -5, -2.0), (6.0, 2.7, 1.0), W, omit="b", top=FLATROOF); pane(m, V((6.0, 0, 1.0)), -Z, (.3, .9, 1.4, 2.2)); m.plate((6.0, 0, 1.0), -Z, (1.7, 0, 2.7, 2.15), AP, .04)
    vol(m, 0, 0, 0, 8.4, 13, 3.0, 3.9)
    return m


def villa():
    m = Model("villa"); m.grid = 7
    w, l, h = 9.4, 10.6, 6.1
    m.box((-w / 2 - .06, -5, -l / 2 - .06), (w / 2 + .06, .5, l / 2 + .06), FOOT)
    for k, (o, t, ln) in enumerate(sides(w, l)):
        door = 1 if k == 0 else None; ops = openings(ln, 3, 1.3, 1.4, 1.4) + openings(ln, 3, 1.3, 1.3, 4.0)
        if k == 0:
            ops[1] = (ln / 2 - .55, .5, ln / 2 + .55, 2.7)
        m.wall(o, t, ln, h, ops, W, y0=.5)
        for i, q in enumerate(ops):
            if k == 0 and i == 1:
                m.panel(o, t, q, AP, .15, reveal=TRIM); m.wbox(o, t, (q[0] - .6, 0, q[2] + .6, .45), 1.4, FOOT); m.wbox(o, t, (q[0] - .5, 2.8, q[2] + .5, 2.95), 1.3, TRIM)
            else:
                m.window(o, t, q, nx=2, ny=2, frame=TRIM, depth=.12, seed=i * .13 + k * .31, sill=False)
    hiproof(m, w, l, h, 2.9, R)
    m.box((-.4, h + 1.6, 1.4), (.4, h + 3.8, 2.2), BRICKC)
    m.box((-w / 2 - 2.6, -5, -2), (-w / 2, .35, 3.4), PAVING, omit="b")
    vol(m, 0, 0, 0, w, l, h, 2.9, 2)
    return m


def gable_house():
    """Two floors, gable to the street, with a side wing."""
    m = Model("gable_house"); m.grid = 7
    m.xf = T(1.2, -2.2, 90); house_at(m, 7.4, 11, 5.7, 3.6, W, R, floors=2, bays=3, base=.4, deep=5, doorcol="37424a"); m.xf = None
    m.xf = T(-1.2, 4.2, 0); house_at(m, 6.6, 6.4, 2.9, 2.6, W, R, bays=2, base=.4, deep=5, chimney=False, doorcol="37424a"); m.xf = None
    vol(m, 1.2, -2.2, 90, 7.4, 11, 5.7, 3.6); vol(m, -1.2, 4.2, 0, 6.6, 6.4, 2.9, 2.6)
    return m


def angle_house():
    """Low L-shaped house round a terrace."""
    m = Model("angle_house"); m.grid = 7
    m.xf = T(2.4, 0, 0); house_at(m, 7.2, 16, 2.8, 2.4, W, R, bays=5, base=.3, deep=5, win=(1.7, 1.2), over=.8); m.xf = None
    m.xf = T(-4.6, -4.6, 90); house_at(m, 6.8, 7.4, 2.8, 2.3, W, R, bays=2, base=.3, deep=5, chimney=False, win=(1.7, 1.2), over=.6); m.xf = None
    m.box((-7, .02, -1), (-1.3, .2, 5), PAVING, omit="b")
    vol(m, 2.4, 0, 0, 7.2, 16, 2.8, 2.4); vol(m, -4.6, -4.6, 90, 6.8, 7.4, 2.8, 2.3)
    return m


def modern():
    m = Model("modern"); m.grid = 7
    flat_box(m, -4.5, 4.5, -7, 5, 3.2); flat_box(m, -4.0, 5.2, -7.4, .5, 6.3, deep=-3.2)
    for (o, t, ln), n, f in ((walls_of(-4.5, 4.5, -7, 5)[1], 3, 0), (walls_of(-4.5, 4.5, -7, 5)[2], 2, 0), (walls_of(-4, 5.2, -7.4, .5)[0], 2, 1), (walls_of(-4, 5.2, -7.4, .5)[1], 2, 1)):
        grid_panes(m, o, t, ln, 1, 3, n, 2.6, 2.1, .4, y0=3.3 * f, frame=DARK, ny=1)
    o, t, ln = walls_of(-4.5, 4.5, -7, 5)[0]; m.plate(o, t, (1.2, 0, 2.3, 2.3), AP, .05); pane(m, o, t, (2.7, .3, 4.6, 2.3), frame=DARK); m.plate(o, t, (6.4, 0, 11.4, 2.3), mat(PLANK, "7a6148"), .05)
    for i in range(4):
        for j in range(2):
            x, z = -2.6 + j * 3.2, -6.2 + i * 1.6
            m.quad([(x - .8, 6.45, z + .55), (x + .8, 6.45, z + .55), (x + .8, 7.0, z - .55), (x - .8, 7.0, z - .55)], (FLAT, hexc("0c1220")))
    vol(m, 0, -1, 0, 9, 12, 3.6, 0, 1); vol(m, .6, -3.45, 0, 9.2, 7.9, 6.8, 0, 1)
    return m


def row_a():
    """Four terraced houses, two floors."""
    m = Model("row_a"); m.grid = 8; w, l, h = 8.6, 24.0, 5.6
    m.box((-w / 2 - .05, -5, -l / 2 - .05), (w / 2 + .05, .3, l / 2 + .05), FOOT)
    rnd = random.Random(4)
    for k, (o, t, ln) in enumerate(sides(w, l)):
        ops = []
        if k < 2:
            for i in range(4):
                u = i * 6.0
                ops += [(u + .7, .3, u + 1.7, 2.45), (u + 2.7, 1.1, u + 4.9, 2.5), (u + .8, 3.7, u + 2.0, 5.0), (u + 3.4, 3.7, u + 4.6, 5.0)]
        m.wall(o, t, ln, h, ops, W, y0=.3)
        for i, q in enumerate(ops):
            if i % 4 == 0:
                m.panel(o, t, q, AP, .12, reveal=TRIM); m.wbox(o, t, (q[0] - .3, 2.55, q[2] + .3, 2.68), .8, TRIM)
            else:
                m.window(o, t, q, nx=2, ny=1, frame=TRIM, depth=.1, seed=rnd.random(), sill=False)
    gable(m, w, l, h, 3.4, W); roof(m, w, l, h, 3.4, R, .45, .2)
    for i in range(5):
        z = -l / 2 + 6 * i
        if 0 < i < 4:
            m.box((-.45, h + 2.6, z - .3), (.45, h + 4.5, z + .3), BRICKC)
            m.box((-w / 2 - 3.4, 0, z - .08), (-w / 2, 1.8, z + .08), mat(PLANK, "6b5a48"))
    vol(m, 0, 0, 0, w, l, h, 3.4)
    return m


def townhouses():
    """Three narrow town houses of different height, wall to wall."""
    m = Model("townhouses"); m.grid = 8; rnd = random.Random(9)
    cols = [W, mat(PLASTER, "c9a56b"), mat(BRICK, "8d4f3e")]
    z = -9.0
    for i, (l, h, r, fl) in enumerate(((6.4, 8.8, 3.6, 3), (5.4, 7.4, 3.4, 2), (6.2, 9.6, 3.8, 3))):
        c = z + l / 2; w = 9.6 - i * .5
        m.xf = T(0, c, 0)
        m.box((-w / 2, -5, -l / 2), (w / 2, h, l / 2), cols[i], omit="bt")
        gable(m, w, l, h, r, cols[i]); roof(m, w, l, h, r, R, .35, .02, trim=mat(PAINT, "8b8880"))
        fh = (h - .4) / fl
        for k in (0, 1):
            o, t, ln = sides(w, l)[k]
            grid_panes(m, o, t, ln, fl, fh, 3 if i != 1 else 2, 1.0, 1.55, .95, y0=.3, rnd=rnd, ny=2, skip=((0, 1),) if k == 0 else ())
            if k == 0:
                m.plate(o, t, (ln / 2 - .55 + (0 if i != 1 else 1.3), 0, ln / 2 + .55 + (0 if i != 1 else 1.3), 2.4), AP, .06)
        dormer(m, w / 2 - 1.3, h + .5, 0, 1.6, 1.5, 2.2, seed=rnd.random())
        m.box((-.5, h + r - .8, l / 2 - .7), (.5, h + r + 1.2, l / 2 - .1), BRICKC)
        m.xf = None
        vol(m, 0, c, 0, w, l, h, r); z += l
    return m


def shop_a():
    """Shops below, flats above."""
    m = Model("shop_a"); m.grid = 8; w, l, h = 11.0, 16.0, 7.6
    m.box((-w / 2, -5, -l / 2), (w / 2, h, l / 2), W, omit="bt"); gable(m, w, l, h, 4.0, W); roof(m, w, l, h, 4.0, R, .4, .15)
    o, t, ln = sides(w, l)[0]
    m.plate(o, t, (0, 0, ln, 3.5), mat(PAINT, "3b3f41"), .03)
    for i in range(3):
        u = i * 5.33 + .5
        pane(m, o, t, (u, .5, u + 3.0, 2.8), (.5, .33), .06, .55 + i * .001, 2, 1, DARK); pane(m, o, t, (u + 3.3, .1, u + 4.3, 2.8), (.5, .33), .06, .55 + i * .001, 1, 1, DARK)
        f = m.frame_at(o, t); c = [A, mat(PAINT, "8a3a30"), A][i]
        m.quad([f(u - .2, 2.75, 1.5), f(u + 4.5, 2.75, 1.5), f(u + 4.5, 3.3, .05), f(u - .2, 3.3, .05)], c); m.quad([f(u - .2, 2.5, 1.5), f(u + 4.5, 2.5, 1.5), f(u + 4.5, 2.75, 1.5), f(u - .2, 2.75, 1.5)], c)
    m.text("BAKERY", o + t * 2.7 + Y * 3.42 + X * .06, t, .5, TRIM); m.text("BOOKS", o + t * 8 + Y * 3.42 + X * .06, t, .5, TRIM); m.text("CAFE", o + t * 13.3 + Y * 3.42 + X * .06, t, .5, TRIM)
    grid_panes(m, o, t, ln, 1, 3, 6, 1.1, 1.6, .8, y0=3.9, ny=2)
    o, t, ln = sides(w, l)[1]; grid_panes(m, o, t, ln, 2, 3.4, 5, 1.2, 1.4, 1.0, y0=.2)
    for k in (2, 3):
        o, t, ln = sides(w, l)[k]; grid_panes(m, o, t, ln, 1, 3, 2, 1.1, 1.4, .8, y0=3.9)
    for z in (-5, 0, 5):
        dormer(m, w / 2 - .9, h + .4, z, 1.8, 2.2, 2.8, seed=z * .05 + .5)
    vol(m, 0, 0, 0, w, l, h, 4.0)
    return m


def market():
    m = Model("market"); m.grid = 9
    flat_box(m, -11, 9, -17, 17, 5.2, mat(CORR, "b9b7af"), para=.7)
    o, t, ln = walls_of(-11, 9, -17, 17)[0]
    m.box((9, 3.4, -13), (12.2, 4.0, 13), A, omit="")
    for i in range(6):
        pane(m, o, t, (4.5 + i * 4.2, .3, 8.4 + i * 4.2, 3.2), (.8, .5), .05, .55, 3, 1, DARK)
    m.wbox(o, t, (11, 4.3, 23, 6.6), .3, A); m.text("MARKET", o + t * 17 + Y * 4.85 + X * .32, t, 1.5, TRIM)
    for z in (-12, 12):
        m.cyl((11.8, 0, z), (11.8, 3.4, z), .12, .12, 6, DARK)
    for x, z in ((-6, -8), (-5, 5), (2, 9)):
        m.box((x - 1.2, 5.2, z - 1.6), (x + 1.2, 6.6, z + 1.6), ZINC)
    m.lamp((13, 3.2, 0), power=20); vol(m, -1, 0, 0, 20, 34, 5.7, 0, 1)
    return m


def inn():
    m = Model("inn"); m.grid = 8
    house_at(m, 10.5, 18, 6.2, 4.6, W, R, floors=2, bays=6, base=.4, deep=5)
    m.box((5.2, 0, -7.5), (8.2, .2, 7.5), PAVING, omit="b"); m.box((5.25, 2.95, -4.4), (7.8, 3.1, 4.4), A, omit="")
    for z in (-4.2, 4.2):
        m.beam((7.6, 0, z), (7.6, 2.95, z), .12, .12, TRIM)
    m.beam((5.2, 5.2, 7.8), (6.6, 5.2, 7.8), .08, .08, DARK); m.box((5.7, 3.9, 7.74), (6.6, 5.1, 7.86), A, omit=""); m.text("INN", (5.25, 3.35, 0), -Z, .9, DARK)
    for x, z in ((7, -6), (7, 6.2)):
        m.box((x - .5, .2, z - .5), (x + .5, .95, z + .5), WOOD)
    vol(m, 0, 0, 0, 10.5, 18, 6.2, 4.6)
    return m


def flats(name, floors, l, n):
    m = Model(name); m.grid = 9; w = 11.0; h = floors * 2.9 + .8
    flat_box(m, -w / 2, w / 2, -l / 2, l / 2, h, W, para=.6)
    rnd = random.Random(name)
    for k in (0, 1):
        o, t, ln = sides(w, l)[k]
        grid_panes(m, o, t, ln, floors, 2.9, n, 1.7, 1.45, .95, y0=.5, rnd=rnd, nx=2)
        if k == 1:
            for f in range(1, floors):
                for i in range(n // 2):
                    u = ln * (i * 2 + 1) / n
                    m.wbox(o, t, (u - 1.9, f * 2.9 + .35, u + 1.9, f * 2.9 + .5), 1.5, CONCRETE); m.wbox(o, t, (u - 1.9, f * 2.9 + .5, u + 1.9, f * 2.9 + 1.45), 1.5, A, d0=1.42)
        else:
            for i in range(max(1, n // 4)):
                u = ln * (i * 4 + 2) / n
                m.plate(o, t, (u - .8, 0, u + .8, h - .6), mat(PAINT, "46525a"), .08); m.wbox(o, t, (u - 1.4, 2.5, u + 1.4, 2.7), 1.6, CONCRETE)
    for k in (2, 3):
        o, t, ln = sides(w, l)[k]; m.plate(o, t, (ln * .36, 0, ln * .64, h), A, .05)
    m.box((-2, h, -2), (2, h + 2.4, 2), CONCRETE); m.box((-3.5, h, l * .3), (-1.6, h + 1.2, l * .3 + 2), ZINC)
    vol(m, 0, 0, 0, w, l, h + .4, 0, 1)
    return m


def spire_church():
    """Brick or lime-washed church with a tower and a tall spire. Entrance +x."""
    m = Model("spire_church"); m.grid = 8
    m.xf = T(-4, 0, 90)
    w, l, h, r = 11, 22, 8.2, 6.4
    m.box((-w / 2 - .3, -5, -l / 2 - .3), (w / 2 + .3, .8, l / 2 + .3), GRANITE)
    for k, (o, t, ln) in enumerate(sides(w, l)):
        m.wall(o, t, ln, h, [], W, y0=.8)
        if k < 2:
            for i in range(4):
                u = ln * (i + .5) / 4; pane(m, o, t, (u - .65, 2.4, u + .65, 6.4), (.13, .4), .04, .3, 2, 5, DARK); m.wbox(o, t, (u + 2.2, 0, u + 2.9, 6.6), .7, W)
    gable(m, w, l, h, r, W); roof(m, w, l, h, r, R, .4, .3)
    m.xf = T(9.5, 0, 0)
    q = 3.1
    m.box((-q - .3, -5, -q - .3), (q + .3, 1, q + .3), GRANITE); m.box((-q, 1, -q), (q, 20, q), W, omit="bt")
    for o, t, ln in sides(q * 2, q * 2):
        for u in (ln / 2 - 1.3, ln / 2 + .2):
            m.plate(o, t, (u, 15.6, u + 1.1, 18.4), mat(SLATE, "17181a"), .03)
        m.plate(o, t, (ln / 2 - 1, 12.2, ln / 2 + 1, 14.2), mat(PAINT, "1f2a33"), .05); m.plate(o, t, (ln / 2 - .06, 13.2, ln / 2 + .06, 14.0), mat(PAINT, "c8a24a"), .08)
    o, t, ln = sides(q * 2, q * 2)[0]; m.plate(o, t, (ln / 2 - 1, .4, ln / 2 + 1, 3.6), AP, .05)
    c = [V((a * (q + .35), 20, b * (q + .35))) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for i in range(4):
        j = (i + 1) % 4; m.quad([c[i], c[j], V((0, 38, 0))], R); m.quad([c[j], c[i], V((0, 20, 0))], WOOD)
    m.beam((0, 37.6, 0), (0, 40.4, 0), .14, .14, DARK); m.beam((0, 39.5, -.7), (0, 39.5, .7), .12, .12, mat(PAINT, "c8a24a"))
    m.xf = None
    vol(m, -4, 0, 90, w, l, h, r); vol(m, 9.5, 0, 0, 6.2, 6.2, 20, 18, 2)
    return m


def white_church():
    """White wooden church with a steeple."""
    m = Model("white_church"); m.grid = 8; wood = mat(PLANK, "dedbd2")
    m.xf = T(-2, 0, 90); house_at(m, 9, 18, 5.6, 5.0, wood, R, bays=4, base=.6, deep=5, chimney=False, win=(1.1, 2.6), doorcol="2f3a35"); m.xf = None
    m.xf = T(8, 0, 0)
    m.box((-1.9, -5, -1.9), (1.9, 11, 1.9), wood, omit="bt"); m.box((-2.1, 11, -2.1), (2.1, 11.3, 2.1), TRIM, omit="")
    m.box((-1.4, 11.3, -1.4), (1.4, 14.2, 1.4), wood, omit="b")
    for o, t, ln in sides(2.8, 2.8):
        m.plate(o, t, (.7, 11.8, 2.1, 13.8), mat(SLATE, "202224"), .03)
    o, t, ln = sides(3.8, 3.8)[0]; m.plate(o, t, (1.1, .3, 2.7, 3.0), AP, .05)
    c = [V((a * 1.7, 14.2, b * 1.7)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for i in range(4):
        m.quad([c[i], c[(i + 1) % 4], V((0, 23, 0))], R)
    m.beam((0, 22.6, 0), (0, 24.6, 0), .1, .1, TRIM); m.beam((0, 24, -.5), (0, 24, .5), .09, .09, TRIM)
    m.xf = None; vol(m, -2, 0, 90, 9, 18, 5.6, 5.0); vol(m, 8, 0, 0, 3.8, 3.8, 14.2, 8.8, 2)
    return m


def mission():
    """Adobe church with a bell wall."""
    m = Model("mission"); m.grid = 8
    flat_box(m, -13, 5, -4.6, 4.6, 6.4, W, mat(PLASTER, "a08a6c"), .7, cap=W); m.box((4.4, -5, -5.4), (6.2, 9, 5.4), W); m.box((4.4, 9, -3.2), (6.2, 11.4, 3.2), W, omit="b"); m.box((4.4, 11.4, -1.3), (6.2, 13, 1.3), W, omit="b")
    o, t = V((6.2, 0, 5.4)), -Z
    m.plate(o, t, (4.3, 0, 6.5, 3.6), AP, .04)
    for u in (2.8, 7.2):
        m.plate(o, t, (u, 7, u + .9, 8.7), mat(PLASTER, "2a2320"), .03)
    m.plate(o, t, (4.8, 9.4, 6.0, 11), mat(PLASTER, "2a2320"), .03); m.beam((5.3, 13, 0), (5.3, 15, 0), .14, .14, WOOD); m.beam((5.3, 14.3, -.6), (5.3, 14.3, .6), .12, .12, WOOD)
    for k in (2, 3):
        o, t, ln = walls_of(-13, 5, -4.6, 4.6)[k]; grid_panes(m, o, t, ln, 1, 3, 4, .8, 1.8, 2.6, frame=WOOD)
    vol(m, -4, 0, 0, 18, 9.2, 7, 0, 1); vol(m, 5.3, 0, 0, 1.8, 10.8, 10.6, 0, 1)
    return m


def school():
    m = Model("school"); m.grid = 9
    for x, z, a, w, l, h, r, f in ((4, 0, 0, 11, 44, 7.0, 3.4, 2), (-12, -16, 90, 10.5, 20, 7.0, 3.2, 2)):
        m.xf = T(x, z, a); m.box((-w / 2, -5, -l / 2), (w / 2, h, l / 2), W, omit="bt"); gable(m, w, l, h, r, W); roof(m, w, l, h, r, R, .5, .3)
        for k in (0, 1):
            o, t, ln = sides(w, l)[k]; grid_panes(m, o, t, ln, 2, 3.4, int(l / 3.4), 2.2, 1.8, 1.0, y0=.2, ny=2)
        m.xf = None; vol(m, x, z, a, w, l, h, r)
    m.box((9.4, -5, -4), (12.4, 4.4, 4), W, omit="b", top=ZINC); pane(m, V((12.4, 0, 4)), -Z, (.8, .2, 7.2, 3.4), (.7, .36), nx=5); m.text("SCHOOL", (12.45, 3.6, 0), -Z, .7, DARK)
    flat_box(m, -24, -10, 2, 26, 7.4, mat(BRICK, "8d5a45"), para=.4); vol(m, -17, 14, 0, 14, 24, 7.6, 0, 1)      # gym
    o, t, ln = walls_of(-24, -10, 2, 26)[0]; pane(m, o, t, (2, 4.6, 22, 6.6), (.6, .4), nx=9)
    return m


def farmhouse():
    m = Model("farmhouse"); m.grid = 8
    house_at(m, 8.6, 20, 3.4, 4.4, W, R, bays=7, base=.4, deep=5); dormer(m, 3.4, 3.7, 0, 3.2, 2.4, seed=.3)
    m.box((-1, 6.4, -7), (-.2, 9.1, -6.2), BRICKC)
    vol(m, 0, 0, 0, 8.6, 20, 3.4, 4.4)
    return m


def barn_a():
    m = Model("barn_a"); m.grid = 9
    house_at(m, 13, 30, 4.6, 5.2, W, R, bays=5, chimney=False, win=(1.2, .8), base=.6, deep=5, doorcol="4b3a2e")
    o, t, ln = sides(13, 30)[0]
    for u in (5, 21):
        m.wbox(o, t, (u, .05, u + 4.2, 4.0), .1, AP)
    o, t, ln = sides(13, 30)[2]; m.wbox(o, t, (4.4, .05, 8.6, 4.2), .1, AP)
    vol(m, 0, 0, 0, 13, 30, 4.6, 5.2)
    return m


def barn_b():
    """Gambrel barn, gable with the big doors to the front."""
    m = Model("barn_b"); m.grid = 9; w, l, h = 11, 20, 4.4
    m.xf = T(0, 0, 90)
    p = [(-w / 2, 0), (w / 2, 0), (w / 2, h), (w / 2 - 1.6, h + 3.4), (0, h + 5.2), (-w / 2 + 1.6, h + 3.4), (-w / 2, h)]
    m.box((-w / 2 - .05, -5, -l / 2 - .05), (w / 2 + .05, .4, l / 2 + .05), FOOT)
    for z, k in ((l / 2, 1), (-l / 2, -1)):
        g = [V((x * k, y, z)) for x, y in p]
        m.quad([g[0], g[1], g[2], g[6]], W); m.quad([g[6], g[2], g[3], g[5]], W); m.quad([g[5], g[3], g[4]], W)
    for k in (1, -1):
        m.quad([(k * w / 2, 0, k * l / 2), (k * w / 2, 0, -k * l / 2), (k * w / 2, h, -k * l / 2), (k * w / 2, h, k * l / 2)], W)
        for (x0, y0), (x1, y1) in (((w / 2 + .3, h - .5), (w / 2 - 1.6, h + 3.4)), ((w / 2 - 1.6, h + 3.4), (0, h + 5.2))):
            q = [V((k * x0, y0 + .12, k * (l / 2 + .5))), V((k * x0, y0 + .12, -k * (l / 2 + .5))), V((k * x1, y1 + .12, -k * (l / 2 + .5))), V((k * x1, y1 + .12, k * (l / 2 + .5)))]
            m.quad(q, R); m.quad([v - Y * .14 for v in reversed(q)], WOOD)
    for k in (2, 3):
        o, t, ln = sides(w, l)[k]
        m.plate(o, t, (3.4, .3, 7.6, 4.0), W, .08)
        for a in ((3.3, .3, 3.5, 4.1), (7.5, .3, 7.7, 4.1), (3.3, 3.95, 7.7, 4.15), (5.4, .3, 5.6, 4.0), (4.6, 5.6, 6.4, 7.4)):
            m.plate(o, t, a, TRIM, .12)
        m.plate(o, t, (4.75, 5.75, 6.25, 7.25), W, .14)
    m.box((-.7, h + 5.0, -.7), (.7, h + 6.6, .7), TRIM, omit="b"); m.cyl((0, h + 6.6, 0), (0, h + 7.6, 0), 1.0, .05, 4, R, a0=45, a1=405)
    m.xf = None; vol(m, 0, 0, 90, w, l, h + 1.2, 4.2)
    return m


def hall():
    """Steel farm hall, open along the front."""
    m = Model("hall"); m.grid = 9; w, l, h = 14, 27, 5.4; c = mat(CORR, "8e968f")
    for k in (1, 2, 3):
        o, t, ln = sides(w, l)[k]; m.wall(o, t, ln, h, [], c, y0=-3); m.wall(o, t, ln, h, [], c, y0=0, inside=True)
    gable(m, w, l, h, 2.2, c); roof(m, w, l, h, 2.2, mat(CORR, "a3a7a2"), .5, .3)
    for i in range(7):
        z = -l / 2 + .3 + i * (l - .6) / 6; m.beam((w / 2 - .2, -3, z), (w / 2 - .2, h, z), .25, .25, STEEL)
    m.quad([(-w / 2, .05, l / 2), (w / 2, .05, l / 2), (w / 2, .05, -l / 2), (-w / 2, .05, -l / 2)], mat(DAM, "77736a"))
    vol(m, 0, 0, 0, w, l, h, 2.2)
    return m


def silos():
    m = Model("silos"); m.grid = 9
    for x, z, r, h, c in ((0, -3.4, 2.7, 16, mat(DAM, "b0aea5")), (0, 3.2, 2.3, 9, GALV_), (-5, 3.4, 2.3, 9, GALV_)):
        m.cyl((x, -4, z), (x, h, z), r, r, 14, c, cap1=False); m.cyl((x, h, z), (x, h + r * .55, z), r + .1, .25, 14, ZINC); m.ladder((x + r, 0, z), h, (1, 0, 0), STEEL, cage=False)
        vol(m, x, z, 0, r * 1.9, r * 1.9, h, 1.2, 3)
    m.beam((0, 9.6, 3), (0, 16.6, -3), .3, .3, STEEL)
    return m


GALV_ = mat(CORR, "a9adad")


def greenhouse():
    """Three spans of glass."""
    m = Model("greenhouse"); m.grid = 9; g = (PAINT, hexc("a9bdb9")); l = 30
    for i in range(3):
        x = (i - 1) * 8
        m.xf = T(x, 0, 0)
        m.box((-4, -3, -l / 2), (4, .5, l / 2), CONCRETE); m.box((-4, .5, -l / 2), (4, 3.4, l / 2), g, omit="bt"); gable(m, 8, l, 3.4, 1.8, g)
        for k in (1, -1):
            for j in range(10):
                a, b = -l / 2 + j * 3 + .08, -l / 2 + j * 3 + 2.92
                m.quad([(k * 4, 3.4, k * (b if k > 0 else -a)), (k * 4, 3.4, k * (a if k > 0 else -b)), (0, 5.2, k * (a if k > 0 else -b)), (0, 5.2, k * (b if k > 0 else -a))], (GLASS, (.3, .9, .52)), grid=99)
        roof(m, 8, l, 3.36, 1.8, TRIM, 0, 0, .02); m.xf = None
    vol(m, 0, 0, 0, 24, l, 3.6, 1.2, 1)
    return m


def warehouse():
    m = Model("warehouse"); m.grid = 10
    flat_box(m, -15, 13, -24, 24, 9, mat(CORR, "9aa3a6"), para=.6)
    o, t, ln = walls_of(-15, 13, -24, 24)[0]
    m.plate(o, t, (0, 7.4, ln, 9.5), A, .06)
    for i in range(6):
        u = 4 + i * 5; m.wbox(o, t, (u - .3, .3, u + 3.7, 4.6), .5, mat(PAINT, "2f3437")); m.plate(o, t, (u, 1.1, u + 3.4, 4.3), mat(CORR, "c9c9c2"), .52)
        m.wallpack(o, t, u + 1.7, 5.0, 10)
    flat_box(m, 13, 19, 12, 24, 6.6, W, para=.4); o, t, ln = walls_of(13, 19, 12, 24)[0]; grid_panes(m, o, t, ln, 2, 3.1, 4, 2.4, 1.5, .9, frame=DARK)
    for x, z in ((-8, -14), (-8, 0), (-8, 14), (4, -10), (4, 6)):
        m.box((x - 1, 9, z - 3), (x + 1, 9.7, z + 3), mat(PAINT, "b5c4c8"))
    vol(m, -1, 0, 0, 28, 48, 9.4, 0, 1); vol(m, 16, 18, 0, 6, 12, 6.9, 0, 1)
    return m


def factory():
    """Brick works with a saw-tooth roof, a chimney and a tank."""
    m = Model("factory"); m.grid = 10; b = mat(BRICK, "8b5443"); n = 5; l = 45.0; w = 26.0
    m.box((-w / 2, -5, -l / 2), (w / 2, 6.5, l / 2), b, omit="bt")
    for i in range(n):
        z0 = -l / 2 + i * l / n; z1 = z0 + l / n
        m.quad([(-w / 2, 6.5, z1), (w / 2, 6.5, z1), (w / 2, 10, z0 + .4), (-w / 2, 10, z0 + .4)], mat(CORR, "7c7f7d"))
        m.quad([(w / 2, 6.5, z0), (-w / 2, 6.5, z0), (-w / 2, 10, z0 + .4), (w / 2, 10, z0 + .4)], (GLASS, (.4, .35, .53)), grid=99)
        for k in (1, -1):
            q = [V((k * w / 2, 6.5, z0)), V((k * w / 2, 10, z0 + .4)), V((k * w / 2, 6.5, z1))]
            m.quad(q if k > 0 else q[::-1], b)
    for k in (0, 1):
        o, t, ln = sides(w, l)[k]; grid_panes(m, o, t, ln, 1, 4, 10, 2.6, 3.0, 1.6, frame=DARK, nx=4, ny=4, skip=((0, 4),) if k == 0 else ())
    o, t, ln = sides(w, l)[0]; m.plate(o, t, (18, 0, 22.6, 4.8), AP, .08)
    m.cyl((-18, -5, 10), (-18, 42, 10), 2.0, 1.25, 14, b, cap1=False); m.cyl((-18, 40.4, 10), (-18, 42.2, 10), 1.5, 1.5, 14, DARK); m.obstruction((-18, 42.2, 11.2))
    m.cyl((-18, -4, -6), (-18, 9, -6), 4, 4, 16, mat(PAINT, "b9bdb8"), top=mat(PAINT, "a5a9a4")); m.box((-22, -4, 14), (-13, 7, 22), CONCRETE)
    vol(m, 0, 0, 0, w, l, 8.4, 0, 1); vol(m, -18, 10, 0, 3.2, 3.2, 42, 0, 3); vol(m, -18, -6, 0, 7.6, 7.6, 9, 0, 3)
    return m


def fuel():
    """Petrol station of an invented brand."""
    m = Model("fuel"); m.grid = 9; red = mat(PAINT, "1f6b6b")
    m.box((-1, 4.9, -9), (11, 5.9, 9), TRIM, omit=""); m.box((-1.05, 5.1, -9.05), (11.05, 5.5, 9.05), red, omit="tb")
    for x in (2, 8):
        for z in (-5, 5):
            m.box((x - .2, -3, z - .2), (x + .2, 4.9, z + .2), STEEL); m.box((x - .5, 0, z - 2.6), (x + .5, .18, z + 2.6), CONCRETE)
            for d in (-1.6, 1.6):
                m.box((x - .35, .18, z + d - .45), (x + .35, 1.9, z + d + .45), red)
            m.quad([(x + .8, 4.88, z + .8), (x - .8, 4.88, z + .8), (x - .8, 4.88, z - .8), (x + .8, 4.88, z - .8)], (LAMP, (1, .95, .85))); m.lamp((x, 4.6, z), power=30)
    m.text("BRISK", (11.08, 5.12, 0), -Z, .62, TRIM)
    flat_box(m, -14, -5, -8, 8, 3.9, W, para=.4); o, t, ln = walls_of(-14, -5, -8, 8)[0]
    for i in range(4):
        pane(m, o, t, (.8 + i * 3.7, .3, 4.1 + i * 3.7, 2.8), (.8, .4), .05, .55, 2, 1, DARK)
    m.box((14, -3, -9.6), (14.4, 7.5, -8.4), red); m.text("BRISK", (14.42, 6.3, -9), -Z, .36, TRIM)
    m.solid((-1, 4.7, -9), (11, 6, 9)); vol(m, -9.5, 0, 0, 9, 16, 4.2, 0, 1); m.extra["far"].append([5, 0, 0, 12, 18, 5.9, 0, 1])
    return m


def water_tower():
    m = Model("water_tower"); m.grid = 9; c = mat(PAINT, "b7c2c0")
    for i in range(6):
        a = math.tau * i / 6; m.beam((5 * math.cos(a), -5, 5 * math.sin(a)), (3.6 * math.cos(a), 24, 3.6 * math.sin(a)), .35, .35, c)
        b = a + math.tau / 6
        for y in (8, 16):
            r = 5 - y * .055; m.beam((r * math.cos(a), y, r * math.sin(a)), (r * math.cos(b), y, r * math.sin(b)), .16, .16, c)
    m.cyl((0, -4, 0), (0, 24, 0), .6, .6, 10, c); m.cyl((0, 22, 0), (0, 24.5, 0), 1.5, 5.2, 18, c); m.cyl((0, 24.5, 0), (0, 31, 0), 5.2, 5.2, 18, c); m.cyl((0, 31, 0), (0, 33.6, 0), 5.4, .4, 18, mat(PAINT, "8f9b98")); m.obstruction((0, 33.6, 0))
    vol(m, 0, 0, 0, 4, 4, 23, 0, 3); m.solid((-5, 22, -5), (5, 33, 5)); m.extra["far"][-1] = [0, 0, 0, 9, 9, 31, 2, 3]
    return m


def chalet(name, w, l, h, r, fl, bays):
    m = Model(name); m.grid = 7; fh = (h - .5) / fl
    m.xf = T(0, 0, 90)      # gable and balconies to the street
    house_at(m, w, l, h, r, W, R, floors=fl, bays=bays, trim=TRIM, base=.5, deep=7, doorcol="4b2f1e", over=1.5)
    o, t, ln = sides(w, l)[2]
    for f in range(1, fl):
        y = .5 + fh * f
        m.wbox(o, t, (.1, y - .15, ln - .1, y), 1.3, WOOD); m.wbox(o, t, (.1, y, ln - .1, y + .95), 1.3, AP, d0=1.22); m.wbox(o, t, (.3, y + .85, ln - .3, y + 1.1), 1.5, mat(THATCH, "93423a"), d0=1.3)
    for k in range(4):
        o, t, ln = sides(w, l)[k]; m.wbox(o, t, (0, .5, ln, 1.1), .06, mat(PLASTER, "ddd8cb"))
    m.xf = None; vol(m, 0, 0, 90, w, l, h, r, deep=7)
    return m


def fjord_house():
    m = Model("fjord_house"); m.grid = 7
    house_at(m, 7.6, 11, 5.4, 3.7, W, R, floors=2, bays=4, corner=TRIM, base=.6, deep=7)
    m.box((3.8, -5, -1.4), (5.6, .6, 1.4), FOOT, omit="b"); m.box((3.8, 3.0, -1.6), (5.8, 3.15, 1.6), TRIM, omit="")
    for z in (-1.4, 1.4):
        m.beam((5.6, .6, z), (5.6, 3, z), .12, .12, TRIM)
    vol(m, 0, 0, 0, 7.6, 11, 5.4, 3.7, deep=7)
    return m


def boathouse():
    m = Model("boathouse"); m.grid = 8
    m.xf = T(0, 0, 90); house_at(m, 6.4, 11, 3.0, 3.0, W, R, bays=2, chimney=False, base=.3, deep=6, win=(.8, .8), corner=TRIM)
    o, t, ln = sides(6.4, 11)[2]; m.plate(o, t, (1.2, .1, 5.2, 3.0), AP, .1); m.xf = None
    vol(m, 0, 0, 90, 6.4, 11, 3.0, 3.0)
    return m


def adobe_a():
    m = Model("adobe_a"); m.grid = 7; rf = mat(PLASTER, "a8957a")
    flat_box(m, -5, 4, -7, 5, 3.3, W, rf, .45, cap=W); flat_box(m, -6, 0, 5, 9, 2.8, W, rf, .4, cap=W)
    o, t, ln = walls_of(-5, 4, -7, 5)[0]
    m.plate(o, t, (5.4, 0, 6.5, 2.2), AP, .04)
    for u in (1.2, 8.6):
        pane(m, o, t, (u, 1.0, u + 1.5, 2.2), frame=WOOD)
    o, t, ln = walls_of(-5, 4, -7, 5)[1]; grid_panes(m, o, t, ln, 1, 3, 3, 1.3, 1.1, 1.0, frame=WOOD)
    for i in range(9):
        z = -6.4 + i * 1.35; m.cyl((3.9, 2.95, z), (4.6, 2.95, z), .11, .11, 6, WOOD)
    m.box((4, 2.5, -4), (6.6, 2.65, 1), OLDWOOD, omit="")
    for z in (-3.8, .8):
        m.beam((6.4, 0, z), (6.4, 2.5, z), .16, .16, OLDWOOD)
    vol(m, -.5, -1, 0, 9, 12, 3.6, 0, 1); vol(m, -3, 7, 0, 6, 4, 3.0, 0, 1)
    return m


def adobe_b():
    m = Model("adobe_b"); m.grid = 7; rf = mat(PLASTER, "a08b70")
    flat_box(m, -4.5, 4.5, -5, 6, 3.2, W, rf, .4, cap=W); flat_box(m, -4.5, 2, -5, 1.5, 6.1, W, rf, .4, deep=-3.2, cap=W)
    for i in range(2):
        o, t, ln = walls_of(-4.5, 4.5, -5, 6)[i]; grid_panes(m, o, t, ln, 1, 3, 3, 1.0, 1.1, 1.1, frame=WOOD, skip=((0, 1),) if i == 0 else ())
        o, t, ln = walls_of(-4.5, 2, -5, 1.5)[i]; grid_panes(m, o, t, ln, 1, 3, 2, 1.0, 1.1, 4.1, frame=WOOD)
    o, t, ln = walls_of(-4.5, 4.5, -5, 6)[0]; m.plate(o, t, (ln / 2 - .55, 0, ln / 2 + .55, 2.2), AP, .04)
    m.cyl((3, 3.2, 4.4), (3, 5, 4.4), .7, .7, 10, mat(PAINT, "9fb0b0"))
    vol(m, 0, .5, 0, 9, 11, 3.5, 0, 1); vol(m, -1.2, -1.7, 0, 6.5, 6.5, 6.4, 0, 1)
    return m


def motel():
    m = Model("motel"); m.grid = 9
    for x, z, a, l in ((-6, 0, 0, 36), (6, -15, 90, 16)):
        m.xf = T(x, z, a); w = 7
        m.box((-w / 2, -4, -l / 2), (w / 2, 3.1, l / 2), W, omit="b", top=FLATROOF); m.box((-w / 2 - .4, 3.1, -l / 2 - .4), (w / 2 + 2.2, 3.4, l / 2 + .4), TRIM, omit="", top=FLATROOF)
        o, t, ln = sides(w, l)[0]
        for i in range(int(l / 4)):
            u = i * 4 + .4; m.plate(o, t, (u, 0, u + .95, 2.1), AP, .04); pane(m, o, t, (u + 1.3, .9, u + 3.2, 2.1), seed=i * .17 + a); m.beam(V((w / 2 + 2, 0, -l / 2 + i * 4 + .1)), V((w / 2 + 2, 3.1, -l / 2 + i * 4 + .1)), .1, .1, TRIM)
        m.xf = None; vol(m, x, z, a, w, l, 3.3, 0, 1)
    m.box((11, -3, 13), (11.5, 8, 13.5), STEEL); m.box((10.9, 5.6, 10), (11.6, 8.6, 15.4), A, omit=""); m.text("MOTEL", (11.62, 6.6, 12.7), -Z, 1.25, TRIM); m.text("MOTEL", (10.88, 6.6, 12.7), Z, 1.25, TRIM)
    return m


def ranch():
    m = Model("ranch"); m.grid = 8
    house_at(m, 8, 17, 3.0, 2.8, W, R, bays=5, base=.5, deep=5, doorcol="4a3528")
    m.box((4, -4, -8.5), (6.9, .5, 8.5), OLDWOOD, omit="b"); m.quad([(6.9, 2.6, 8.5), (6.9, 2.6, -8.5), (3.9, 3.35, -8.5), (3.9, 3.35, 8.5)], R); m.quad([(6.9, 2.55, -8.5), (6.9, 2.55, 8.5), (3.9, 3.3, 8.5), (3.9, 3.3, -8.5)], WOOD)
    for i in range(6):
        m.beam((6.7, .5, -8.3 + i * 3.32), (6.7, 2.6, -8.3 + i * 3.32), .16, .16, WOOD)
    m.rail([(6.75, .5, -8.4), (6.75, .5, -1.6)], WOOD, .9, 1.7); m.rail([(6.75, .5, 1.6), (6.75, .5, 8.4)], WOOD, .9, 1.7)
    m.box((-1.2, -4, 8.4), (.6, 7, 9.6), GRANITE, omit="b")
    vol(m, 0, 0, 0, 8, 17, 3.0, 2.8)
    return m


def stilt_hut():
    m = Model("stilt_hut"); m.grid = 7; pole = mat(PLANK, "8b7258")
    m.box((-4, 2.2, -4.5), (6.4, 2.45, 4.5), pole, omit="")
    for x in (-3.6, 1, 6):
        for z in (-4.1, 0, 4.1):
            m.cyl((x, -4, z), (x, 2.2, z), .15, .13, 6, pole)
    for k, (o, t, ln) in enumerate(sides(6.4, 7.6)):
        o = o + Y * 2.45; ln2 = ln
        m.quad([o, o + t * ln, o + t * ln + Y * 2.7, o + Y * 2.7], W)
        pane(m, o, t, (ln / 2 - 1.8, .9, ln / 2 - .5, 2.1), frame=pole, seed=.2 * k)
        if k == 0:
            m.plate(o, t, (ln / 2 + .3, 0, ln / 2 + 1.3, 2.1), AP, .04)
        else:
            pane(m, o, t, (ln / 2 + .5, .9, ln / 2 + 1.8, 2.1), frame=pole, seed=.2 * k + .1)
    c = [V((a * 4.4, 4.75, b * 5)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    p, q = V((0, 8.0, 1.6)), V((0, 8.0, -1.6))
    for f in ([c[0], c[1], p], [c[1], c[2], q, p], [c[2], c[3], q], [c[3], c[0], p, q]):
        m.quad(f, R); m.quad([v - Y * .2 for v in reversed(f)], WOOD)
    m.rail([(3.4, 2.45, 4.4), (6.3, 2.45, 4.4), (6.3, 2.45, .8)], pole, .95, 1.5)
    for i in range(6):
        m.box((6.4 + i * .3, 1.95 - i * .38, -1.2), (6.75 + i * .3, 2.05 - i * .38, 0), pole, omit="")
    vol(m, 0, 0, 0, 6.4, 7.6, 5.0, 3.0, 2, deep=0)
    return m


def harbour_house(name, w, l, fl, tiled):
    m = Model(name); m.grid = 8; h = fl * 3.0 + .3
    if tiled:
        m.box((-w / 2, -5, -l / 2), (w / 2, h, l / 2), W, omit="bt"); hiproof(m, w, l, h, 1.8, R, .35)
    else:
        flat_box(m, -w / 2, w / 2, -l / 2, l / 2, h, W, mat(PLASTER, "c9b9a0"), .9, cap=W); m.box((-w / 2 + .4, h, -l / 2 + .4), (-w / 2 + 3, h + 2.5, -l / 2 + 3.4), W, omit="b")
    rnd = random.Random(name)
    for k in range(4):
        o, t, ln = sides(w, l)[k]; n = max(2, int(ln / 2.8))
        grid_panes(m, o, t, ln, fl, 3.0, n, .95, 1.6, .8, rnd=rnd, ny=2, skip=((0, 0),) if k == 0 else ())
        for f in range(fl):
            for i in range(n):
                if k == 0 and f == 0 and i == 0:
                    continue
                u = ln * (i + .5) / n
                m.plate(o, t, (u - 1.02, f * 3 + .75, u - .54, f * 3 + 2.45), AP, .05); m.plate(o, t, (u + .54, f * 3 + .75, u + 1.02, f * 3 + 2.45), AP, .05)
        if k == 0:
            m.plate(o, t, (ln * .5 / n - .55, 0, ln * .5 / n + .55, 2.3), AP, .05)
            for i in range(1, n, 2):
                u = ln * (i + .5) / n; m.wbox(o, t, (u - .9, 3.5, u + .9, 3.62), .8, CONCRETE)
    vol(m, 0, 0, 0, w, l, h + (0 if tiled else .8), 1.8 if tiled else 0, 2 if tiled else 1)
    return m


def cabin():
    m = Model("cabin"); m.grid = 7; log = mat(LOG, "8a5f3a")
    house_at(m, 7.4, 10, 2.9, 3.4, log, R, bays=3, chimney=False, trim=mat(PLANK, "a07a4e"), base=.6, deep=6, over=.9, doorcol="5c2f22", foot=GRANITE)
    m.box((-1, -5, -6.1), (.8, 8, -4.95), GRANITE, omit="b"); m.box((3.7, -3, -5), (6.4, .55, 5), OLDWOOD, omit="b"); m.rail([(6.3, .55, 4.9), (6.3, .55, 1)], WOOD, .9, 1.3); m.rail([(6.3, .55, -1), (6.3, .55, -4.9)], WOOD, .9, 1.3)
    vol(m, 0, 0, 0, 7.4, 10, 2.9, 3.4)
    return m


def aframe():
    m = Model("aframe"); m.grid = 7; w, l, h = 8.4, 10, 8.4
    m.box((-5, -4, -4.4), (8, .5, 4.4), OLDWOOD, omit="b")
    m.xf = T(0, 0, 90)
    for z, k in ((l / 2 - .6, 1), (-l / 2 + .6, -1)):
        m.quad([(-w / 2 * k, .5, z), (w / 2 * k, .5, z), (0, h, z)], mat(PLANK, "8a6844"))
    for k in (1, -1):
        q = [V((k * (w / 2 + .3), .1, k * l / 2)), V((k * (w / 2 + .3), .1, -k * l / 2)), V((0, h + .2, -k * l / 2)), V((0, h + .2, k * l / 2))]
        m.quad(q, R); m.quad([v - V((k * .2, .2, 0)) for v in reversed(q)], WOOD)
    o, t, ln = V((-w / 2, 0, l / 2 - .6)), X, w
    pane(m, o, t, (2, .7, 4, 2.9), (.5, .35), .04, .7, 2, 1, DARK); pane(m, o, t, (4.3, .6, 5.4, 2.9), (.5, .35), .04, .7, 1, 1, DARK); pane(m, o, t, (3.2, 3.4, 5.2, 4.9), (.5, .35), .04, .3, 2, 1, DARK)
    m.xf = None; m.box((-2, 5, 1.2), (-1.2, 9.4, 2), GRANITE); vol(m, 0, 0, 90, w, l, 1.0, 7.4)
    return m


def shed():
    m = Model("shed"); m.grid = 9
    house_at(m, 3.2, 4.2, 2.1, 1.1, mat(PLANK, "77685a"), mat(SLATE, "4a4c4c"), bays=1, chimney=False, base=.1, deep=2, over=.25, trim=TRIM)
    vol(m, 0, 0, 0, 3.2, 4.2, 2.1, 1.1, deep=1)
    return m


def garage():
    m = Model("garage"); m.grid = 9
    m.xf = T(0, 0, 90); m.box((-2.2, -3, -3.2), (2.2, 2.5, 3.2), W, omit="bt"); gable(m, 4.4, 6.4, 2.5, 1.6, W); roof(m, 4.4, 6.4, 2.5, 1.6, R, .3, .25); m.plate((-2.2, 0, 3.2), X, (.7, 0, 3.7, 2.15), AP, .04); m.xf = None
    vol(m, 0, 0, 90, 4.4, 6.4, 2.5, 1.6, deep=2)
    return m


def fish_hall():
    """Long harbour shed on the quay."""
    m = Model("fish_hall"); m.grid = 9
    house_at(m, 12, 32, 5.2, 3.6, W, mat(CORR, "8b9294"), bays=7, chimney=False, base=.5, deep=6, win=(1.4, 1.0), corner=TRIM)
    o, t, ln = sides(12, 32)[0]
    for u in (3, 13.9, 25):
        m.wbox(o, t, (u, .05, u + 4, 4.2), .12, AP)
    m.text("FISH CO", o + t * 16 + Y * 4.4 + X * .06, t, .75, TRIM)
    vol(m, 0, 0, 0, 12, 32, 5.2, 3.6, deep=6)
    return m


ALL = {f.__name__: f for f in (bungalow, cottage, cottage_pv, villa, gable_house, angle_house, modern, row_a, townhouses, shop_a, market, inn, spire_church, white_church, mission, school, farmhouse, barn_a, barn_b, hall, silos, greenhouse,
       warehouse, factory, fuel, water_tower, fjord_house, boathouse, adobe_a, adobe_b, motel, ranch, stilt_hut, cabin, aframe, shed, garage, fish_hall)}
ALL.update({"flats_a": lambda: flats("flats_a", 3, 40, 16), "flats_b": lambda: flats("flats_b", 6, 24, 8), "chalet_a": lambda: chalet("chalet_a", 9.5, 11, 5.8, 2.7, 2, 3), "chalet_b": lambda: chalet("chalet_b", 12, 14, 8.6, 3.3, 3, 4),
            "harbour_a": lambda: harbour_house("harbour_a", 8.5, 9, 3, True), "harbour_b": lambda: harbour_house("harbour_b", 9, 11, 2, False)})
