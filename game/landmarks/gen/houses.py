# Villages, farms, churches, chalets, fjord houses, cabins, huts, camp.
from base import *


def dk_house(i):
    w = [(PLASTER, "d9d2c0"), (PLASTER, "c79a52"), (BRICK, "93503c"), (PLASTER, "e2ddd2")][i]
    s = [(8.4, 13, 3.0, 3.9), (8.0, 11, 2.9, 3.7), (9.0, 15, 3.1, 4.2), (8.2, 18, 2.9, 3.8)][i]
    m = house("dk_house_%d" % i, *s, mat(*w), [RED_TILE, RED_TILE, mat(TILES, "8f4433"), mat(TILES, "5e5450")][i], bays=[4, 3, 5, 6][i], doorcol=["36584b", "2f4a63", "5a2e26", "3d3d3a"][i], corner=mat(PLASTER, "b9b3a4") if i == 3 else None)
    return m


def church():
    """Danish village church: lime-washed, stepped gables, broad tower."""
    m = Model("church"); m.grid = 5
    lime = mat(PLASTER, "e3dfd4"); lead = mat(TILES, "8f4433")
    def part(z0, z1, w, h, rise, bays):
        l = z1 - z0; cz = (z0 + z1) / 2
        m.xf = Matrix.Translation((0, 0, cz))
        m.box((-w / 2 - .2, -6, -l / 2 - .2), (w / 2 + .2, .7, l / 2 + .2), FOOT)
        for k, (o, t, ln) in enumerate(sides(w, l)):
            ops = [(ln * (i + .5) / bays - .7, 2.4, ln * (i + .5) / bays + .7, 5.2) for i in range(bays)] if k < 2 else []
            m.wall(o, t, ln, h, ops, lime, y0=.7)
            for q in ops:
                m.window(o, t, q, nx=3, ny=5, frame=DARK, depth=.45, seed=.3, sill=False, room=(1.4, 4))
        gable(m, w, l, h, rise, lime)
        roof(m, w, l, h, rise, lead, .4, -.35, trim=lime)
        for z, s in ((-l / 2, 1), (l / 2, 1)):
            n = 6
            for j in range(-n, n + 1):       # stepped gable
                x = j / n * w / 2; y = h + rise * (1 - abs(j) / n)
                m.box((x - w / 4 / n - .02, y - 1.2, z - .32), (x + w / 4 / n + .02, y + .75, z + .32), lime)
        m.xf = None
    part(-10, 10, 10, 7.5, 5.2, 3)
    part(-18, -10, 7.4, 6, 4, 1)
    # tower in the west
    z0, z1 = 10, 18.5; w = 8.6; h = 19
    m.box((-w / 2 - .25, -6, z0), (w / 2 + .25, 1, z1 + .25), FOOT)
    m.xf = Matrix.Translation((0, 0, (z0 + z1) / 2))
    for o, t, ln in sides(w, z1 - z0):
        ops = [(ln / 2 - 1.5, 14.4, ln / 2 - .3, 17), (ln / 2 + .3, 14.4, ln / 2 + 1.5, 17)]
        m.wall(o, t, ln, h, ops, lime)
        for q in ops:
            m.panel(o, t, q, mat(SLATE, "17181a"), .7, reveal=lime)
    gable(m, w, z1 - z0, h, 6, lime); roof(m, w, z1 - z0, h, 6, lead, .3, -.4, trim=lime)
    for z in (-(z1 - z0) / 2, (z1 - z0) / 2):
        for j in range(-6, 7):
            x = j / 6 * w / 2; y = h + 6 * (1 - abs(j) / 6)
            m.box((x - w / 24 - .02, y - 1.3, z - .35), (x + w / 24 + .02, y + .8, z + .35), lime)
    m.beam((0, 25, 0), (0, 28.6, 0), .12, .12, DARK); m.beam((0, 27.8, -.8), (0, 27.8, .8), .1, .1, mat(PAINT, "b08a3a"))
    m.xf = None
    m.solid((-5, -6, -18), (5, 11, 10)); m.solid((-4.3, -6, 10), (4.3, 24, 18.5))
    # churchyard wall
    for a, b in (((-22, -26), (22, -26)), ((22, -26), (22, 26)), ((-22, 26), (-22, -26)), ((-22, 26), (-4, 26)), ((4, 26), (22, 26))):
        m.box((min(a[0], b[0]) - .4, -4, min(a[1], b[1]) - .4), (max(a[0], b[0]) + .4, 1.5, max(a[1], b[1]) + .4), lime, top=lead)
    return m


def barn():
    m = Model("barn"); m.grid = 7
    red = mat(PLANK, "7b3327")
    house_at(m, 14, 34, 5, 5.2, red, mat(CORR, "77746e"), bays=5, chimney=False, trim=mat(PAINT, "d5d0c4"), win=(1.3, .9), doorcol="d5d0c4")
    o, t, ln = sides(14, 34)[2]
    m.wbox(o, t, (4.6, .1, 9.4, 4.4), .12, mat(PLANK, "5f2a20")); m.plate(o, t, (4.6, 4.2, 9.4, 4.4), TRIM, .14); m.plate(o, t, (6.9, .1, 7.1, 4.3), TRIM, .14)
    # silo and low wing
    for x, r, h in ((12.5, 3.0, 15), (12.5, 2.4, 11)):
        z = -10 if h == 15 else -3.5
        m.cyl((x, -5, z), (x, h, z), r, r, 20, mat(GALV, "a9adad"), cap1=False); m.cyl((x, h, z), (x, h + r * .55, z), r + .1, .2, 20, mat(GALV, "9ea3a4"))
        m.solid((x - r, -5, z - r), (x + r, h, z + r))
    m.solid((-7, -5, -17), (7, 8, 17))
    return m


def farmyard():
    """White farmhouse with two wings around a yard."""
    m = Model("farmyard"); m.grid = 7
    lime = mat(PLASTER, "dcd6c8")
    def at(x, z, a, *k, **q):
        m.xf = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.radians(a), 4, "Y"); house_at(m, *k, **q); m.xf = None
    at(-17, 0, 0, 9, 28, 3.1, 4.4, lime, mat(TILES, "93493a"), bays=8)
    at(2, -17, 90, 10, 26, 3.6, 4.8, mat(BRICK, "8a4c3b"), mat(TILES, "7d4437"), bays=5, chimney=False)
    at(2, 17, 90, 10, 26, 3.6, 4.8, mat(BRICK, "8a4c3b"), mat(TILES, "7d4437"), bays=5, chimney=False)
    m.quad([(-12.4, .08, 12), (15, .08, 12), (15, .08, -12), (-12.4, .08, -12)], mat(ROAD, "8f8575"), grid=8)
    m.box((-12.5, -5, -12), (15, .06, 12), FOOT, omit="bt")
    m.solid((-21.5, -5, -14), (-12.5, 6, 14)); m.solid((-11, -5, -22), (15, 6.5, -12)); m.solid((-11, -5, 12), (15, 6.5, 22))
    return m


def chalet(i):
    m = Model("chalet_%d" % i); m.grid = 6
    w, l, h, r = [(10, 12, 6.2, 2.9), (12, 16, 8.6, 3.4), (9, 10, 5.4, 2.7)][i]
    house_at(m, w, l, h, r, mat(PLANK, ["6e4a2e", "7d5a3a", "5b3b26"][i]), mat(SLATE, ["4b4744", "57524c", "48484b"][i]), floors=2 if i != 1 else 3, bays=3 + (i == 1), trim=mat(PAINT, "d9d0bd"), base=.5, deep=9, doorcol="4b2f1e", over=1.7)
    stone = mat(PLASTER, "ddd8cb")
    for k, (o, t, ln) in enumerate(sides(w, l)):     # white ground floor band, balcony with flowers
        fh = (h - .5) / (3 if i == 1 else 2)
        if k in (0, 2):
            y = .5 + fh
            m.wbox(o, t, (.2, y - .15, ln - .2, y), 1.25, WOOD); m.wbox(o, t, (.2, y, ln - .2, y + 1.0), 1.27, mat(PLANK, "5d3d26"), d0=1.18)
            m.wbox(o, t, (.4, y + .85, ln - .4, y + 1.12), 1.5, mat(THATCH, "8d3e35"), d0=1.27)
        m.wbox(o, t, (0, .5, ln / 2 - .8 if k == 0 else ln, .5 + .5), .08, stone)
    m.solid((-w / 2, -9, -l / 2), (w / 2, h + r * .6, l / 2))
    return m


def alp_church():
    m = Model("alp_church"); m.grid = 5
    lime = mat(PLASTER, "e6e2d8"); shing = mat(SLATE, "46413d")
    house_at(m, 11, 22, 8, 6.5, lime, shing, bays=4, chimney=False, win=(1.2, 3.6), base=.8, deep=10, foot=GRANITE, trim=lime)
    m.xf = Matrix.Translation((0, 0, 14))
    m.box((-3.4, -10, -3.4), (3.4, 1, 3.4), GRANITE)
    for o, t, ln in sides(6.4, 6.4):
        ops = [(2.3, 17, 4.1, 20.2)]
        m.wall(o, t, ln, 22, ops, lime, y0=1)
        m.panel(o, t, ops[0], mat(SLATE, "17181a"), .6, reveal=lime)
        m.plate(o, t, (2.1, 13.4, 4.3, 15.6), mat(PAINT, "24303c"), .06); m.plate(o, t, (3.15, 14.4, 3.25, 15.4), mat(PAINT, "c8a24a"), .08); m.plate(o, t, (3.2, 14.45, 3.9, 14.55), mat(PAINT, "c8a24a"), .08)
    c = [V((a * 3.7, 22, b * 3.7)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    e = [V((a * 1.5, 28, b * 1.5)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for i in range(4):
        j = (i + 1) % 4
        m.quad([c[i], c[j], e[j], e[i]], shing); m.quad([e[i], e[j], V((0, 45, 0))], shing)
        m.quad([c[j], c[i], V((0, 22, 0))], WOOD)
    m.beam((0, 44.5, 0), (0, 48, 0), .14, .14, mat(PAINT, "c8a24a")); m.beam((-.9, 47, 0), (.9, 47, 0), .12, .12, mat(PAINT, "c8a24a"))
    m.xf = None
    m.solid((-5.5, -10, -11), (5.5, 12, 11)); m.solid((-3.2, -10, 10.8), (3.2, 32, 17.2))
    return m


def rorbu(i):
    """Red fjord house on a stone foot; type 2 stands on poles over the water, long side (+x) towards it."""
    red = mat(PLANK, ["7d2a22", "862f22", "74281f", "c9b27a"][i])
    w, l, h, r = [(7.4, 10, 5.4, 3.4), (8.2, 13, 5.6, 3.8), (8.5, 14, 4.2, 3.6), (7.6, 10, 5.6, 3.5)][i]
    m = Model("rorbu_%d" % i); m.grid = 6
    house_at(m, w, l, h, r, red, mat(SLATE, ["43474b", "4a4a4b", "3f4447", "43474b"][i]), floors=1 if i == 2 else 2, bays=[3, 4, 4, 3][i], doorcol="d8d4c8", corner=TRIM, base=.6, deep=1.2 if i == 2 else 8)
    m.solid((-w / 2, -6, -l / 2), (w / 2, h + r * .6, l / 2))
    if i == 2:
        m.box((-w / 2 - .5, -.9, -l / 2 - 1.5), (w / 2 + 4, -.5, l / 2 + 1.5), OLDWOOD, omit="", grid=6)
        for x in (-3.5, 0, 3.5, 7.6):
            for z in range(-7, 8, 7):
                m.cyl((x, -11, z), (x, -.6, z), .2, .2, 7, OLDWOOD)
        m.rail([(w / 2 + 3.9, -.5, -l / 2 - 1.4), (w / 2 + 3.9, -.5, l / 2 + 1.4)], OLDWOOD, 1.0, 2.4)
    return m


def boathouse():
    m = Model("boathouse"); m.grid = 6
    house_at(m, 6.5, 11, 3.2, 3.0, mat(PLANK, "7a2c22"), mat(SLATE, "3f4346"), bays=2, chimney=False, trim=TRIM, base=.3, deep=6, win=(.8, .8))
    o, t, ln = sides(6.5, 11)[0]
    return m


def log_cabin(i):
    m = Model("log_cabin_%d" % i); m.grid = 6
    w, l, h, r = [(12, 18, 6.4, 5.4), (9, 13, 3.6, 4.2)][i]
    wood = mat(LOG, "8a5f3a"); rf = mat(SLATE, ["4a3f37", "44503f"][i])
    house_at(m, w, l, h, r, wood, rf, floors=2 - i, bays=4 - i, trim=mat(PLANK, "a07a4e"), base=.7, deep=8, chimney=False, over=1.4, doorcol="5c2f22", foot=GRANITE)
    m.box((-w / 2 - 1.5, -8, 1), (-w / 2 + .05, h + r + 1.6, 3.4), GRANITE, omit="b"); m.solid((-w / 2 - 1.5, -8, 1), (-w / 2, h + r + 1.6, 3.4))
    # deck towards the lake (+x), posts and rail
    m.box((w / 2, .3, -l / 2), (w / 2 + 5, .65, l / 2), OLDWOOD, omit="", grid=6)
    for z in range(-3, 4):
        z = z * l / 6.2
        m.cyl((w / 2 + 4.7, -8, z), (w / 2 + 4.7, .4, z), .18, .18, 7, wood)
    m.rail([(w / 2 + .3, .65, l / 2 - .1), (w / 2 + 4.9, .65, l / 2 - .1), (w / 2 + 4.9, .65, -l / 2 + .1), (w / 2 + .3, .65, -l / 2 + .1)], wood, 1.0, 2.2)
    for z in (-l / 2 - .2, l / 2 + .2):       # crossing log ends
        for x in (-w / 2, w / 2):
            for y in range(int(h / .6)):
                m.cyl((x, .9 + y * .6, z - .35), (x, .9 + y * .6, z + .35), .14, .14, 6, mat(PLANK, "a88256"), cap0=True)
    if i == 0:
        o, t, ln = sides(w, l)[2]
        for q in ((ln / 2 - 2.4, h - .2, ln / 2 - .2, h + 2.4), (ln / 2 + .2, h - .2, ln / 2 + 2.4, h + 2.4)):
            f = m.frame_at(o, t); m.quad([f(q[0], q[1], .05), f(q[2], q[1], .05), f(q[2], q[3], .05), f(q[0], q[3], .05)], (GLASS, (.5, .4, .77)), uv=[(q[0], 1), (q[2], 1), (q[2], 3.6), (q[0], 3.6)], grid=99)
    m.solid((-w / 2, -8, -l / 2), (w / 2, h + r * .6, l / 2))
    return m


def jetty():
    m = Model("jetty"); m.grid = 8
    m.box((0, .9, -1.4), (34, 1.15, 1.4), OLDWOOD, omit=""); m.box((28, .9, -7), (31.5, 1.15, 7), OLDWOOD, omit="")
    for x in range(0, 35, 5):
        for z in (-1.3, 1.3):
            m.cyl((x, -8, z), (x, 1.9, z), .16, .16, 7, OLDWOOD)
    m.beam((14, .3, 5), (14, .5, 5), .1, .1, WOOD)
    return m


def water_hut():
    """Thatched overwater hut on poles, open deck with steps. The walkway comes from -x."""
    m = Model("water_hut"); m.grid = 5
    pole = mat(PLANK, "8b7258"); th = mat(THATCH, "8d7350")
    m.box((-5, 2.6, -5), (10, 2.95, 5), mat(PLANK, "a08a6c"), omit="")
    for x in (-4.5, 0, 4.5, 9.5):
        for z in (-4.5, 0, 4.5):
            m.cyl((x, -5, z), (x, 2.7, z), .2, .18, 7, pole)
    for k, (o, t, ln) in enumerate(sides(8, 8)):
        o = o + Y * 2.95
        ops = [(1, .1, 7, 2.6)] if k == 0 else [(2.6, .9, 5.4, 2.2)] if k else []
        m.wall(o, t, ln, 3.0, ops, mat(PLANK, "93744f"))
        for q in ops:
            m.window(o, t, q, nx=3, ny=1, frame=pole, depth=.15, seed=.9, sill=False, room=(6, 3))
    c = [V((a * 5.6, 5.3, b * 5.6)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]; e = [V((a * 3.4, 7.7, b * 3.4)) for a, b in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
    for i in range(4):
        j = (i + 1) % 4
        m.quad([c[i], c[j], e[j], e[i]], th); m.quad([e[i], e[j], V((0, 11.2, 0))], th); m.quad([c[j], c[i], c[i] * .7 + V((0, 1.7, 0)), c[j] * .7 + V((0, 1.7, 0))], mat(THATCH, "5a4630"))
        m.quad([c[i] - Y * .25, c[j] - Y * .25, c[j], c[i]], th)
    m.rail([(4.2, 2.95, 4.9), (9.9, 2.95, 4.9), (9.9, 2.95, 1)], pole, 1.0, 2); m.rail([(4.2, 2.95, -4.9), (9.9, 2.95, -4.9), (9.9, 2.95, -1)], pole, 1.0, 2)
    for k in range(6):
        m.box((10 + k * .3, 2.5 - k * .45, -.9), (10.35 + k * .3, 2.6 - k * .45, .9), pole, omit="")
    m.solid((-4.5, 0, -4.5), (4.5, 8, 4.5))
    return m


def walkway():
    """20 m of boardwalk along z."""
    m = Model("walkway"); m.grid = 10; d = mat(PLANK, "a08a6c")
    m.box((-1.2, 2.65, -10), (1.2, 2.9, 10), d, omit="")
    for z in (-7.5, -2.5, 2.5, 7.5):
        for x in (-1.1, 1.1):
            m.cyl((x, -5, z), (x, 3.7, z), .13, .12, 6, d)
    m.detail = True
    for x in (-1.1, 1.1):
        m.beam((x, 3.6, -10), (x, 3.6, 10), .06, .06, d)
    return m


def camp():
    """Research camp on the salt: cabins, dome tents, mast, dish, solar panels."""
    m = Model("camp"); m.grid = 6
    for i, (x, z, a) in enumerate(((-16, -8, 0), (-16, 4, 0), (-4, -14, 90))):
        m.xf = Matrix.Translation((x, 0, z)) @ Matrix.Rotation(math.radians(a), 4, "Y")
        w = mat(CORR, ["cfcabd", "b9622f", "cfcabd"][i])
        m.box((-1.7, .45, -4.5), (1.7, 3.1, 4.5), w, top=mat(PAINT, "d8d6cf"))
        for zz in (-4, 0, 4):
            m.box((-1.6, -1, zz - .3), (1.6, .46, zz + .3), STEEL)
        o, t = V((1.7, .45, 4.5)), -Z
        for u in (1.5, 6.2):
            m.wbox(o, t, (u, .9, u + 1.3, 1.9), .06, TRIM); f = m.frame_at(o, t)
            m.quad([f(u + .1, 1, .07), f(u + 1.2, 1, .07), f(u + 1.2, 1.8, .07), f(u + .1, 1.8, .07)], (GLASS, (.3, .26, .1 * i + .4)), grid=99)
        m.wbox(o, t, (4, 0, 4.9, 2.1), .06, DARK); m.wbox(o, t, (3.7, -.5, 5.2, -.1), 1.0, STEEL)
        m.xf = None; m.solid((x - 4, 0, z - 4), (x + 4, 3, z + 4))
    for x, z, r, c in ((6, -6, 3.6, "c98a3c"), (15, -3, 3.6, "d5d1c6"), (9, 6, 4.4, "d5d1c6")):
        rows = [[V((x + r * math.cos(b) * math.cos(a), r * math.sin(b) * .85, z - r * math.cos(b) * math.sin(a))) for a in [math.tau * i / 14 for i in range(15)]] for b in [math.pi / 2 * j / 6 for j in range(7)]]
        m.loft(rows, mat(PLASTER, c)); m.solid((x - r * .7, 0, z - r * .7), (x + r * .7, r * .7, z + r * .7))
    lattice(m, (-2, 0, 2), (-2, 24, 2), .7, .5, 16, mat(PAINT, "b9b9b4"), .05); m.obstruction((-2, 24, 2)); m.solid((-2.4, 0, 1.6), (-1.6, 24, 2.4))
    for i in range(6):
        x = 4 + i * 3.4
        m.quad([(x, .8, 16), (x + 3, .8, 16), (x + 3, 2.5, 14.2), (x, 2.5, 14.2)], mat(PAINT, "141c2c")); m.quad([(x, .8, 16), (x, 2.5, 14.2), (x + 3, 2.5, 14.2), (x + 3, .8, 16)], ZINC)
        m.beam((x + 1.5, -1, 15), (x + 1.5, 1.7, 15), .1, .1, ZINC)
    # truck
    m.box((-6, .9, 12), (-3.6, 2.2, 19), mat(PAINT, "b8b0a0"), .1); m.box((-6, 2.2, 12.6), (-3.6, 3.1, 15), mat(PAINT, "b8b0a0"), .15)
    m.quad([(-5.8, 2.3, 12.58), (-5.8, 3.0, 12.58), (-3.8, 3.0, 12.58), (-3.8, 2.3, 12.58)], DARK)
    for z in (13.3, 17.6):
        for x in (-6.05, -3.85):
            m.cyl((x, .55, z), (x + .3, .55, z), .55, .55, 12, mat(PAINT, "191919"), cap0=True)
    for i in range(12):
        m.cyl((-12 + (i % 4) * .9, 0, 14 + i // 4 * .9), (-12 + (i % 4) * .9, .95, 14 + i // 4 * .9), .3, .3, 10, mat(PAINT, ["2d4a6b", "a14a2a"][i % 3 == 0]))
    return m


ALL = {**{"dk_house_%d" % i: (lambda i=i: dk_house(i)) for i in range(4)}, "church": church, "barn": barn, "farmyard": farmyard, **{"chalet_%d" % i: (lambda i=i: chalet(i)) for i in range(3)},
       "alp_church": alp_church, **{"rorbu_%d" % i: (lambda i=i: rorbu(i)) for i in range(4)}, "boathouse": boathouse, "log_cabin_0": lambda: log_cabin(0), "log_cabin_1": lambda: log_cabin(1),
       "jetty": jetty, "water_hut": water_hut, "walkway": walkway, "camp": camp}
