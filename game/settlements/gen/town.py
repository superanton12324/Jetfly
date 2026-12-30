# Narrow town houses that stand wall to wall: 9 m wide (z), the game stretches them to the plot. Shops the same, 11 m wide. No windows in the side walls.
from houses import *


def shell(m, w, l, h, r, end=.02, over=.4):
    m.box((-w / 2, -5, -l / 2), (w / 2, h, l / 2), W, omit="bt"); gable(m, w, l, h, r, W); roof(m, w, l, h, r, R, over, end, trim=mat(PAINT, "8b8880"))


def front(m, o, t, ln, fl, n, fh=2.95, y0=.4, w=1.05, h=1.5, door=0, skip0=False, nx=2, frame=TRIM):
    rnd = random.Random(m.name)
    for f in range(fl):
        for i in range(n):
            if f == 0 and (skip0 or i == door):
                continue
            u = ln * (i + .5) / n; v = y0 + f * fh + .85
            pane(m, o, t, (u - w / 2, v, u + w / 2, v + h), (.36, .3), seed=rnd.random(), nx=nx, frame=frame)
    if not skip0:
        u = ln * (door + .5) / n
        m.plate(o, t, (u - .75, 0, u + .75, 2.75), TRIM, .05); m.plate(o, t, (u - .55, .3, u + .55, 2.45), AP, .09); m.wbox(o, t, (u - .8, 0, u + .8, .3), .9, FOOT)


def chimney(m, x, y0, y1, z):
    m.box((x - .4, y0, z - .55), (x + .4, y1, z + .55), BRICKC); m.box((x - .3, y1, z - .4), (x + .3, y1 + .35, z + .4), mat(PAINT, "8a4a38"), omit="b")


def row_1():
    m = Model("row_1"); m.grid = 9; w, l, h, r = 9.0, 9.0, 5.9, 3.6
    shell(m, w, l, h, r); o, t, ln = sides(w, l)[0]; front(m, o, t, ln, 2, 3)
    o, t, ln = sides(w, l)[1]; front(m, o, t, ln, 2, 3, door=1); chimney(m, 0, h + 2.6, h + 5, l / 2 - .7)
    m.box((-w / 2 - 3, -4, -l / 2 + .6), (-w / 2, 2.7, -l / 2 + 4), W, omit="b", top=FLATROOF)
    vol(m, 0, 0, 0, w, l, h, r)
    return m


def row_2():
    m = Model("row_2"); m.grid = 9; w, l, h, r = 10.0, 9.0, 8.9, 3.6
    shell(m, w, l, h, r); o, t, ln = sides(w, l)[0]; front(m, o, t, ln, 3, 4, w=.95, h=1.65, door=1)
    m.wbox(o, t, (0, 3.2, ln, 3.4), .1, TRIM); m.wbox(o, t, (0, h - .45, ln, h - .1), .22, TRIM)
    front(m, *sides(w, l)[1], 3, 3, door=1); dormer(m, w / 2 - .9, h + .3, -2, 1.5, 2.0, 2.6, seed=.4); dormer(m, w / 2 - .9, h + .3, 2, 1.5, 2.0, 2.6, seed=.8); chimney(m, -.6, h + 2, h + 5.2, l / 2 - .7)
    vol(m, 0, 0, 0, w, l, h, r)
    return m


def row_3():
    """Gable to the street, stepped."""
    m = Model("row_3"); m.grid = 9; w, l, h, r = 11.0, 9.0, 6.2, 4.8
    m.xf = T(0, 0, 90); m.box((-l / 2, -5, -w / 2), (l / 2, h, w / 2), W, omit="bt"); gable(m, l, w, h, r, W); roof(m, l, w - .6, h, r, R, .02, -.02, trim=mat(PAINT, "8b8880"))
    for i in range(5):
        a = l / 2 * (1 - i / 5); y = h + r * (i + 1) / 5 + .25
        m.box((-a, h - .3, w / 2 - .4), (a, y, w / 2 + .02), W, omit="b", top=FOOT)
    m.xf = None
    o, t, ln = sides(w, l)[0]; o = o + X * .02; front(m, o, t, ln, 2, 3, h=1.7, door=2); pane(m, o, t, (3.0, 6.9, 4.1, 8.4), seed=.21); pane(m, o, t, (4.9, 6.9, 6.0, 8.4), seed=.63); pane(m, o, t, (4.05, 9.1, 4.95, 10.1), seed=.9)
    front(m, *sides(w, l)[1], 2, 3, door=1); vol(m, 0, 0, 90, l, w, h, r)
    return m


def row_4():
    """Flat roof behind a cornice, four floors."""
    m = Model("row_4"); m.grid = 9; w, l, h = 11.0, 9.0, 12.2
    flat_box(m, -w / 2, w / 2, -l / 2, l / 2, h, W, para=.6); o, t, ln = sides(w, l)[0]
    front(m, o, t, ln, 4, 3, w=1.25, h=1.7, door=0); m.wbox(o, t, (0, h - .1, ln, h + .35), .45, TRIM); m.wbox(o, t, (0, 3.15, ln, 3.35), .15, TRIM)
    for f in (1, 2, 3):
        m.wbox(o, t, (3.7, .4 + f * 2.95 + .2, 5.3, .4 + f * 2.95 + .32), .8, CONCRETE); m.rail([o + t * 3.75 + Y * (.7 + f * 2.95) + X * .78, o + t * 5.25 + Y * (.7 + f * 2.95) + X * .78], DARK, .9, .5)
    front(m, *sides(w, l)[1], 4, 3, door=1); m.box((-3, h, -2), (0, h + 2.2, 1), CONCRETE); m.box((1.5, h, 1), (2.7, h + .9, 2.4), ZINC); vol(m, 0, 0, 0, w, l, h + .5, 0, 1)
    return m


def row_5():
    """Small cottage in the row, door in the middle."""
    m = Model("row_5"); m.grid = 9; w, l, h, r = 7.6, 9.0, 3.5, 3.6
    shell(m, w, l, h, r); front(m, *sides(w, l)[0], 1, 3, w=1.2, h=1.35, door=1); front(m, *sides(w, l)[1], 1, 3, door=0); dormer(m, w / 2 - .6, h + .3, 0, 3.0, 2.1, 2.8, seed=.3); chimney(m, 0, h + 2.6, h + 4.9, -l / 2 + .7)
    vol(m, 0, 0, 0, w, l, h, r)
    return m


def shopfront(m, o, t, ln, dark, y=3.3):
    m.plate(o, t, (.15, 0, ln - .15, y), dark, .05); u = .5; n = 2 if ln < 12 else 3
    step = (ln - 1) / n
    for i in range(n):
        a = .5 + i * step
        pane(m, o, t, (a, .55, a + step - 1.5, 2.7), (.55, .33), .09, .551 + i * .01, 2, 1, dark); pane(m, o, t, (a + step - 1.3, .1, a + step - .25, 2.7), (.55, .33), .09, .551 + i * .01, 1, 1, dark)
    m.wbox(o, t, (.1, y - .5, ln - .1, y + .15), .18, A)
    m.lamp(o + t * (ln / 2) + X * 1.2 + Y * 2.9, power=8)


def shop_1():
    m = Model("shop_1"); m.grid = 9; w, l, h, r = 12.0, 11.0, 9.4, 4.0
    shell(m, w, l, h, r); o, t, ln = sides(w, l)[0]; shopfront(m, o, t, ln, mat(PAINT, "2f3a38")); front(m, o, t, ln, 3, 4, y0=.8, skip0=True, h=1.6); m.wbox(o, t, (0, h - .4, ln, h - .1), .2, TRIM)
    f = m.frame_at(o, t)
    m.quad([f(.4, 2.55, 1.5), f(5.2, 2.55, 1.5), f(5.2, 3.15, .2), f(.4, 3.15, .2)], A)
    front(m, *sides(w, l)[1], 3, 4, door=1); [dormer(m, w / 2 - .9, h + .3, z, 1.5, 2.1, 2.7, seed=.5 + z * .1) for z in (-3, 0, 3)]; chimney(m, -.8, h + 2, h + 5.6, l / 2 - .7); vol(m, 0, 0, 0, w, l, h, r)
    return m


def shop_2():
    """Gable-fronted corner pub."""
    m = Model("shop_2"); m.grid = 9; w, l, h, r = 12.5, 11.0, 6.6, 5.4
    m.xf = T(0, 0, 90); m.box((-l / 2, -5, -w / 2), (l / 2, h, w / 2), W, omit="bt"); gable(m, l, w, h, r, W); roof(m, l, w, h, r, R, .3, .35); m.xf = None
    o, t, ln = sides(w, l)[0]; shopfront(m, o, t, ln, mat(PAINT, "3a2a22")); front(m, o, t, ln, 2, 4, y0=.9, skip0=True, h=1.5); pane(m, o, t, (4.6, 7.6, 6.4, 9.4), seed=.2)
    front(m, *sides(w, l)[1], 2, 4, door=1)
    for z in (-3.6, 3.6):
        m.cyl((w / 2 + 1.6, 0, z), (w / 2 + 1.6, .8, z), .5, .5, 8, WOOD)
    vol(m, 0, 0, 90, l, w, h, r)
    return m


def shop_3():
    """Tall flat-roofed house with a shop: hotel, bank."""
    m = Model("shop_3"); m.grid = 9; w, l, h = 13.0, 11.0, 16.2
    flat_box(m, -w / 2, w / 2, -l / 2, l / 2, h, W, para=.7); o, t, ln = sides(w, l)[0]; shopfront(m, o, t, ln, mat(PAINT, "30353a")); front(m, o, t, ln, 5, 4, y0=.95, skip0=True, w=1.2, h=1.75)
    for y in (3.7, h - .2):
        m.wbox(o, t, (0, y, ln, y + .4), .5, TRIM)
    front(m, *sides(w, l)[1], 5, 4, door=1); m.box((-4, h, -3), (0, h + 2.6, 1), CONCRETE); m.cyl((3, h, 3), (3, h + 1.6, 3), .8, .8, 10, ZINC); vol(m, 0, 0, 0, w, l, h + .6, 0, 1)
    return m


def shop_4():
    m = Model("shop_4"); m.grid = 9; w, l, h, r = 11.0, 11.0, 6.4, 3.9
    shell(m, w, l, h, r); o, t, ln = sides(w, l)[0]; shopfront(m, o, t, ln, mat(PAINT, "d5d1c4")); front(m, o, t, ln, 2, 3, y0=.8, skip0=True, w=1.5, h=1.5); f = m.frame_at(o, t)
    for i in range(6):
        u = .6 + i * 1.64; m.quad([f(u, 2.55, 1.5), f(u + 1.64, 2.55, 1.5), f(u + 1.64, 3.15, .2), f(u, 3.15, .2)], A if i % 2 else TRIM)
    front(m, *sides(w, l)[1], 2, 4, door=1); chimney(m, 0, h + 3, h + 5, -l / 2 + .7); vol(m, 0, 0, 0, w, l, h, r)
    return m


def false_front():
    """Wooden store with a tall front board and a porch: desert, canyon, autumn."""
    m = Model("false_front"); m.grid = 9; w, l, h = 12.0, 10.0, 4.0
    m.xf = T(0, 0, 90); m.box((-l / 2, -4, -w / 2), (l / 2, h, w / 2), W, omit="bt"); gable(m, l, w, h, 2.2, W); roof(m, l, w, h, 2.2, R, .3, .1); m.xf = None
    m.box((w / 2, 0, -l / 2 - .1), (w / 2 + .25, 7.0, l / 2 + .1), W, omit="b"); m.box((w / 2 - .1, 7.0, -l / 2 - .3), (w / 2 + .5, 7.25, l / 2 + .3), TRIM, omit="")
    o, t, ln = V((w / 2 + .25, 0, l / 2)), -Z, l
    pane(m, o, t, (.8, .9, 3.6, 2.6), (.5, .33), .05, .55); pane(m, o, t, (6.4, .9, 9.2, 2.6), (.5, .33), .05, .56); m.plate(o, t, (4.3, .1, 5.7, 2.6), AP, .06)
    m.box((w / 2 + .2, -2, -l / 2), (w / 2 + 3, .15, l / 2), OLDWOOD, omit="b"); m.quad([(w / 2 + 3.2, 2.9, l / 2), (w / 2 + 3.2, 2.9, -l / 2), (w / 2 + .2, 3.6, -l / 2), (w / 2 + .2, 3.6, l / 2)], R); m.quad([(w / 2 + 3.2, 2.85, -l / 2), (w / 2 + 3.2, 2.85, l / 2), (w / 2 + .2, 3.55, l / 2), (w / 2 + .2, 3.55, -l / 2)], WOOD)
    for i in range(5):
        m.beam((w / 2 + 2.9, .15, -l / 2 + .2 + i * 2.4), (w / 2 + 2.9, 2.95, -l / 2 + .2 + i * 2.4), .14, .14, WOOD)
    grid_panes(m, *sides(w, l)[1], 1, 3, 3, 1.1, 1.2, 1.1); vol(m, 0, 0, 90, l, w, h, 2.2); vol(m, w / 2 + .1, 0, 0, .5, l, 7.0, 0, 1)
    return m


def signs(name, s):
    """Letters for a shop front, middle at the wall."""
    def f():
        m = Model("sign_" + name); m.grid = 99; m.text(s, (.02, 0, 0), -Z, .46, TRIM)
        return m
    return f


def graves_s():
    m = Model("graves_s"); m.grid = 99; rnd = random.Random(6)
    for i in range(2):
        for j in range(8):
            if rnd.random() < .12:
                continue
            x, z, h = i * 2.5 - 1.9, j * 1.4 - 4.9, rnd.uniform(.6, 1.15); c = mat(STONE, rnd.choice(["8a8780", "6d6c69", "a19c90"]))
            m.box((x - .09, -.3, z - .32), (x + .09, h, z + .32), c, omit="b"); m.box((x + .2, -.2, z - .4), (x + 1.6, .1, z + .4), mat(THATCH, "4b5a2c") if rnd.random() < .6 else mat(GRAVEL, "9a968c"), omit="b")
    return m


def terrace():
    """Retaining wall block, 4 x 4 x 4 m, top at y = 0: built up under houses on slopes."""
    m = Model("terrace"); m.grid = 99; m.box((-2, -4, -2), (2, 0, 2), mat(STONE, "857e72"), omit="b", top=mat(GRAVEL, "8d8674"))
    return m


def quay():
    """20 m of quay along z, water on +x, top at y = 0 of the game's quay level."""
    m = Model("quay"); m.grid = 10; c = mat(DAM, "9a978e")
    m.box((-7, -7, -10), (7, 0, 10), c, omit="b"); m.box((6.6, 0, -10), (7.05, .35, 10), mat(DAM, "85827a"), omit="b")
    for z in (-7.5, -2.5, 2.5, 7.5):
        m.cyl((6.0, 0, z), (6.0, .55, z), .2, .26, 8, DARK); m.box((7.05, -3.2, z - .3), (7.3, .2, z + .3), (FLAT, hexc("1a1a1b")), omit="b")
    m.solid((-7, -7, -10), (7, 0, 10))
    return m


# Dressing for the free end wall of a row: lies in the plane z = 0, seen from +z, x = 0 in the middle of the wall, y = 0 at the ground.
def end_windows(fl):
    def f():
        m = Model("end_%d" % fl); m.grid = 99; o, t, rnd = V((-5, 0, 0)), X, random.Random(fl * 7)
        for k in range(fl):
            for u in ((2.3, 6.9) if k % 2 else (2.3, 5.3, 7.4)):
                if rnd.random() < .85: pane(m, o, t, (u, 1.25 + k * 2.95, u + .95, 2.7 + k * 2.95), (.36, .3), .04, rnd.random())
        m.wbox(o, t, (4.3, 0, 5.0, fl * 2.95 + .9), .28, BRICKC); m.wbox(o, t, (1.2, .1, 1.3, fl * 2.95), .1, ZINC)
        return m
    return f


def end_ivy():
    m = Model("end_ivy"); m.grid = 99; rnd = random.Random(3)
    for i in range(150):
        x = rnd.gauss(-1.2, 1.7); top = 6.2 - abs(x + 1.2) * 1.5
        y = rnd.uniform(0, max(top, .6)); x = max(-4.2, min(4.2, x)); s = rnd.uniform(.35, .75); a = rnd.uniform(0, 6.3); z = rnd.uniform(.05, .22)
        g = mat(THATCH, rnd.choice(["2f4420", "3a5226", "26391b", "4a5c2a"]))
        m.quad([(x + s * math.cos(a + q * math.pi / 2), max(y + s * math.sin(a + q * math.pi / 2), 0), z + .05 * (q % 2)) for q in range(4)], g)
    pane(m, V((-5, 0, 0)), X, (7.2, 1.25, 8.15, 2.7), (.36, .3), .04, .37); pane(m, V((-5, 0, 0)), X, (7.2, 4.2, 8.15, 5.65), (.36, .3), .04, .74)
    return m


def mast_far():
    """The power mast from beyond 700 m: legs and arms only."""
    m = Model("mast_far"); m.grid = 99
    for x in (-1, 1):
        for z in (-1, 1): m.beam((x * 2.6, -1, z * 2.6), (x * .35, 35, z * .35), .2, .2, ZINC)
    for y, a in ((25.2, 6.6), (30.6, 4.7)): m.beam((-a, y, 0), (a, y, 0), .35, .35, ZINC)
    for y in (9, 18): m.beam((-2, y, 0), (2, y, 0), .15, .15, ZINC)
    return m


ADS = [("WREN HILL", "TEA", "23423a", "d8c48c"), ("COPPERLEAF", "CIDER", "7a3a22", "e0d2ac"), ("PELLWORTH", "FLOUR", "2b3c57", "ddd6c2"), ("OSTERLING", "CYCLES", "c0a24c", "3a2620")]
def end_ad(i):
    def f():
        a, b, back, ink = ADS[i]; m = Model("end_ad%d" % i); m.grid = 99; o = V((-5, 0, 0)); k = mat(PLASTER, back); c = mat(PLASTER, ink)
        m.plate(o, X, (1.4, 1.7, 8.6, 5.6), c, .02); m.plate(o, X, (1.55, 1.85, 8.45, 5.45), k, .03)
        m.text(a, (0, 4.05, .12), X, .95, c); m.text(b, (0, 2.35, .12), X, 1.35, c)
        return m
    return f


ALL_T = {f.__name__: f for f in (row_1, row_2, row_3, row_4, row_5, shop_1, shop_2, shop_3, shop_4, false_front, graves_s, terrace, quay)}
SIGNS = ["BAKERY", "BOOKS", "CAFE", "PHARMACY", "FLOWERS", "TOYS", "BIKES", "HOTEL", "BANK", "GROCER", "PUB", "GALLERY"]
ALL_T.update({"end_%d" % n: end_windows(n) for n in (1, 2, 3, 4, 5)}); ALL_T["end_ivy"] = end_ivy; ALL_T["mast_far"] = mast_far; ALL_T.update({"end_ad%d" % n: end_ad(n) for n in range(4)})
ALL_T.update({"sign_" + s.lower(): signs(s.lower(), s) for s in SIGNS})
