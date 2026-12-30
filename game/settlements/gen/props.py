# Small things and vehicles. Vehicles drive towards -z. Slot A gets a colour for each instance.
from houses import *
HEDGE = mat(THATCH, "2f3f1c"); TYRE = mat(PAINT, "17181a"); GLASSD = (FLAT, hexc("12181d")); HEAD = (LAMP, (1, .95, .85)); TAIL = (LAMP, (.35, .012, .008)); LEAF = mat(THATCH, "3a4a22")


def P(name, g=99):
    m = Model(name); m.grid = g
    return m


def body(m, prof, w, mt, top=None, x=0.0):
    """Side profile (z, y), going round from the front bottom over the roof to the back, pulled out to width w."""
    n = len(prof)
    for i in range(n):
        (z0, y0), (z1, y1) = prof[i], prof[(i + 1) % n]
        m.quad([(x - w / 2, y0, z0), (x + w / 2, y0, z0), (x + w / 2, y1, z1), (x - w / 2, y1, z1)][::-1] if False else [(x + w / 2, y0, z0), (x - w / 2, y0, z0), (x - w / 2, y1, z1), (x + w / 2, y1, z1)], top(i) if top else mt)
    for k in (1, -1):
        q = [V((x + k * w / 2, y, z)) for z, y in prof]
        c = sum(q, V((0, 0, 0))) / n
        for i in range(n):
            a, b = q[i], q[(i + 1) % n]
            m.quad([c, a, b] if k > 0 else [c, b, a], mt)


def wheels(m, xs, zs, r=.32, w=.22):
    for z in zs:
        for x in xs:
            m.cyl((x - w / 2, r, z), (x + w / 2, r, z), r, r, 8, TYRE, cap0=True)


def lights(m, w, zf, zb, y=.62, s=.17):
    for k in (1, -1):
        x = k * (w / 2 - .3)
        m.quad([(x + s, y - s * .6, zf), (x - s, y - s * .6, zf), (x - s, y + s * .6, zf), (x + s, y + s * .6, zf)], HEAD)
        m.quad([(x - s, y - s * .5, zb), (x + s, y - s * .5, zb), (x + s, y + s * .5, zb), (x - s, y + s * .5, zb)], TAIL)


def car(name, L, W_, belt, roofh, zs):
    """zs: windscreen base, roof front, roof back, rear window base (from the front, as shares of the length)."""
    m = P(name); f = -L / 2; z = [f + L * s for s in zs]
    body(m, [(f + .05, .3), (f, .55), (f + .12, belt - .16), (z[0], belt), (z[3], belt), (L / 2 - .05, belt - .06), (L / 2, .5), (L / 2 - .05, .3)], W_, A)
    c = W_ - .22
    glass = lambda i: A if i == 1 else GLASSD
    body(m, [(z[0], belt), (z[1], roofh), (z[2], roofh), (z[3], belt)], c, GLASSD, top=glass)
    wheels(m, (-W_ / 2 + .1, W_ / 2 - .1), (f + L * .19, f + L * .81)); lights(m, W_, f - .01, L / 2 + .01)
    m.solid((-W_ / 2, 0, f), (W_ / 2, roofh, L / 2))
    return m


def pickup():
    m = P("pickup"); f = -2.7
    body(m, [(f, .4), (f, .95), (f + 1.1, 1.08), (.6, 1.08), (.6, .85), (2.6, .85), (2.6, .4)], 1.9, A)
    body(m, [(f + 1.1, 1.08), (f + 1.7, 1.75), (.35, 1.75), (.6, 1.08)], 1.7, GLASSD, top=lambda i: A if i == 1 else GLASSD)
    for x in (-.93, .85):
        m.box((x, .85, .6), (x + .08, 1.15, 2.6), A)
    m.box((-.93, .85, 2.52), (.93, 1.15, 2.6), A); wheels(m, (-.85, .85), (-1.75, 1.6), .4, .26); lights(m, 1.9, f - .01, 2.61, .8)
    return m


def lorry():
    m = P("lorry"); f = -6
    m.box((-1.2, .7, f), (1.2, 3.0, f + 2.1), A, .12, omit=""); m.quad([(1.0, 1.75, f - .01), (-1.0, 1.75, f - .01), (-1.0, 2.7, f - .01), (1.0, 2.7, f - .01)], GLASSD)
    for k in (1, -1):
        q = [(k * 1.21, 1.75, f + 1.4), (k * 1.21, 1.75, f + .3), (k * 1.21, 2.6, f + .3), (k * 1.21, 2.6, f + 1.4)]
        m.quad(q if k > 0 else q[::-1], GLASSD)
    m.box((-1.25, 1.1, f + 2.4), (1.25, 3.9, 6), mat(CORR, "d3d1c8"), omit=""); m.box((-.5, .6, f), (.5, 1.1, 6), DARK, omit="")
    wheels(m, (-1.05, 1.05), (f + 1.0, 2.6, 3.9, 5.0), .5, .3); lights(m, 2.4, f - .02, 6.02, .95, .2)
    return m


def bus():
    m = P("bus"); f = -5.8
    m.box((-1.25, .4, f), (1.25, 3.0, 5.8), A, .1, omit="b"); m.box((-1.27, 1.45, f + .5), (1.27, 2.45, 5.4), GLASSD, omit="tb"); m.box((-1.05, 1.2, f - .02), (1.05, 2.6, f + .2), GLASSD, omit="")
    for i in range(5):
        for k in (1, -1):
            z = -4.6 + i * 2.1; q = [(k * 1.28, 1.55, z + 1.8), (k * 1.28, 1.55, z), (k * 1.28, 2.35, z), (k * 1.28, 2.35, z + 1.8)]
            m.quad(q if k > 0 else q[::-1], (GLASS, (.25, .3, .55)))
    wheels(m, (-1.1, 1.1), (-3.6, 3.2), .48, .3); lights(m, 2.5, f - .03, 5.83, .8, .2)
    return m


def tractor():
    m = P("tractor")
    m.box((-.42, .8, -2.0), (.42, 1.6, -.2), A, .08, omit=""); m.box((-.75, 1.0, -.2), (.75, 1.7, 1.2), A, omit=""); m.box((-.7, 1.7, -.1), (.7, 2.6, 1.1), GLASSD, omit=""); m.box((-.8, 2.6, -.2), (.8, 2.75, 1.2), A, omit="")
    m.cyl((-.3, 1.6, -1.3), (-.3, 2.5, -1.3), .06, .06, 6, DARK)
    for x in (-.95, .95):
        m.cyl((x - .22, .85, .7), (x + .22, .85, .7), .85, .85, 12, TYRE, cap0=True); m.cyl((x * .8 - .15, .5, -1.5), (x * .8 + .15, .5, -1.5), .5, .5, 10, TYRE, cap0=True)
    lights(m, .9, -2.02, 1.22, 1.3, .1)
    return m


def trailer():
    m = P("trailer"); m.box((-1.1, .9, -2), (1.1, 1.7, 2.2), A, omit="b"); m.beam((0, .8, -3.4), (0, .9, -2), .12, .12, DARK); wheels(m, (-1.0, 1.0), (.2, 1.2), .42, .28)
    return m


def hedge():
    """Clipped hedge, 1 m of it along z; the game stretches it."""
    m = P("hedge"); m.box((-.42, -1.2, -.5), (.42, 1.55, .5), HEDGE, .1, omit="b")
    return m


def picket():
    """White fence, 3 m along z."""
    m = P("picket"); c = mat(PAINT, "d8d6cd")
    for y in (.35, .85):
        m.box((-.02, y, -1.5), (.02, y + .08, 1.5), c, omit="")
    for i in range(10):
        z = -1.35 + i * .3; m.box((.02, -.4, z - .05), (.05, 1.08, z + .05), c, omit="b")
    return m


def plank_fence():
    m = P("plank_fence"); m.box((-.04, -.8, -1.5), (.04, 1.75, 1.5), mat(PLANK, "7b6248"), omit="b"); m.box((-.08, -.8, -1.56), (.08, 1.9, -1.44), WOOD, omit="b")
    return m


def stone_wall():
    m = P("stone_wall"); m.box((-.35, -1.2, -1.5), (.35, 1.05, 1.5), mat(STONE, "8d877c"), .06, omit="b")
    return m


def field_fence():
    """Posts and three rails, 6 m along z."""
    m = P("field_fence"); c = mat(PLANK, "857868")
    for z in (-3, -1, 1):
        m.box((-.07, -.8, z - .07), (.07, 1.25, z + .07), c, omit="b")
    for y in (.4, .75, 1.08):
        m.box((.05, y, -3), (.09, y + .1, 3), c, omit="")
    return m


def gate():
    m = P("gate"); c = mat(PAINT, "8b9196")
    for z in (-2.1, 2.1):
        m.box((-.1, -.8, z - .1), (.1, 1.5, z + .1), WOOD, omit="b")
    for i in range(5):
        m.beam((0, .3 + i * .22, -2), (0, .3 + i * .22, 2), .05, .05, c)
    m.beam((0, .3, -2), (0, 1.18, 2), .05, .05, c)
    return m


def bale():
    m = P("bale"); s = mat(THATCH, "a88c50"); m.cyl((-.6, .72, 0), (.6, .72, 0), .75, .75, 12, s, cap0=True)
    return m


def bales():
    """Stack of wrapped and bare bales."""
    m = P("bales")
    for r, n in ((0, 5), (1, 4), (2, 3)):
        for i in range(n):
            z = (i - (n - 1) / 2) * 1.5; y = .74 + r * 1.28
            m.cyl((-1.3, y, z), (1.3, y, z), .74, .74, 10, mat(PAINT, "c9cdc6") if r < 1 else mat(THATCH, "a88c50"), cap0=True)
    return m


def playground():
    m = P("playground"); a, b = mat(PAINT, "b5472f"), mat(PAINT, "3b6d8c")
    m.box((-7, .02, -6), (7, .08, 6), mat(GRAVEL, "c2a878"), omit="b")
    for z in (-3, 0, 3):
        for k in (-1, 1):
            m.beam((-4 + k * 1.1, 0, z), (-4, 2.5, z), .09, .09, a)
    m.beam((-4, 2.5, -3), (-4, 2.5, 3), .1, .1, a)
    for z in (-1.9, -.9, .9, 1.9):
        m.beam((-4, 2.5, z), (-3.8, .6, z), .03, .03, DARK); m.box((-4.05, .5, z - .22), (-3.6, .56, z + .22), DARK, omit="")
    m.box((2, 1.5, -1), (4, 1.6, 1), WOOD, omit="")
    for x in (2.1, 3.9):
        for z in (-.9, .9):
            m.beam((x, 0, z), (x, 2.7, z), .1, .1, b)
    m.quad([(1.8, 2.6, 1.1), (4.2, 2.6, 1.1), (4.2, 3.4, 0), (1.8, 3.4, 0)], a); m.quad([(4.2, 2.6, -1.1), (1.8, 2.6, -1.1), (1.8, 3.4, 0), (4.2, 3.4, 0)], a)
    m.beam((2, 1.5, 0), (-.8, .25, 0), .6, .06, b); m.cyl((3, .08, 4.2), (3, .3, 4.2), 1.3, 1.3, 12, b)
    return m


def trampoline():
    m = P("trampoline"); m.cyl((0, .75, 0), (0, .85, 0), 1.7, 1.7, 14, mat(PAINT, "2f5f7e"), top=mat(PAINT, "1b1d1f"))
    for a in range(4):
        m.beam((1.6 * math.cos(a * 1.57), 0, 1.6 * math.sin(a * 1.57)), (1.6 * math.cos(a * 1.57), .8, 1.6 * math.sin(a * 1.57)), .06, .06, STEEL)
    return m


def garden_set():
    m = P("garden_set"); m.box((-.8, .7, -.5), (.8, .76, .5), WOOD, omit=""); m.beam((0, 0, 0), (0, 2.3, 0), .06, .06, TRIM)
    m.cyl((0, 2.05, 0), (0, 2.6, 0), 1.6, .05, 8, A)
    for x, z in ((-1.1, -.3), (1.1, .3), (-1.1, .5), (1.1, -.5)):
        m.box((x - .22, 0, z - .22), (x + .22, .45, z + .22), TRIM, omit="b"); m.box((x + (.18 if x > 0 else -.22), .45, z - .22), (x + (.22 if x > 0 else -.18), .9, z + .22), TRIM, omit="b")
    return m


def pool():
    m = P("pool"); m.box((-2.6, -.6, -4.6), (2.6, .14, 4.6), mat(DAM, "b9b3a6"), omit="b"); m.quad([(-2, .16, 4), (2, .16, 4), (2, .16, -4), (-2, .16, -4)], (FLAT, hexc("2e8ea6")))
    return m


def beds():
    """Kitchen garden with rows of vegetables."""
    m = P("beds")
    for i in range(3):
        z = -3 + i * 3; m.box((-2.5, -.4, z - .9), (2.5, .12, z + .9), mat(GRAVEL, "4a3a2a"), omit="b")
        for j in range(3):
            m.box((-2.4, .1, z - .7 + j * .55), (2.4, .32 + .1 * ((i + j) % 3), z - .45 + j * .55), mat(THATCH, ["3f5a24", "5c6b2c", "35502a"][(i + j) % 3]), omit="b")
    return m


def graves():
    m = P("graves"); rnd = random.Random(5)
    for i in range(4):
        for j in range(7):
            if rnd.random() < .14:
                continue
            x, z, h = i * 2.6 - 3.9, j * 1.5 - 4.5, rnd.uniform(.6, 1.1); c = mat(STONE, rnd.choice(["8a8780", "6d6c69", "a19c90"]))
            m.box((x - .09, -.3, z - .32), (x + .09, h, z + .32), c, omit="b")
            m.box((x + .2, -.2, z - .4), (x + 1.6, .12, z + .4), mat(THATCH, "4b5a2c") if rnd.random() < .6 else mat(GRAVEL, "9a968c"), omit="b")
    return m


def bus_stop():
    m = P("bus_stop"); g = mat(PAINT, "8fa3a6")
    m.box((-1.0, 0, -1.9), (.9, .12, 1.9), CONCRETE, omit="b"); m.box((-.95, .12, -1.8), (-.88, 2.3, 1.8), g, omit="b"); m.box((-1.05, 2.3, -1.95), (.8, 2.42, 1.95), DARK, omit=""); m.box((-.85, .5, -1.4), (-.45, .56, 1.0), WOOD, omit="")
    for z in (-1.8, 1.74):
        m.box((-.95, .12, z), (.3, 2.3, z + .06), g, omit="b")
    m.beam((.9, 0, 3), (.9, 2.8, 3), .07, .07, STEEL); m.box((.86, 2.2, 2.7), (.94, 2.9, 3.3), mat(PAINT, "2f6aa0"), omit=""); m.text("BUS", (.95, 2.45, 3), -Z, .24, TRIM)
    return m


def lamp_post():
    """Street light, the arm reaches towards +x."""
    m = P("lamp_post"); m.cyl((0, -1.5, 0), (0, 6.6, 0), .09, .06, 6, STEEL, cap1=False); m.beam((0, 6.5, 0), (1.5, 6.9, 0), .07, .07, STEEL); m.box((1.3, 6.82, -.14), (2.1, 6.95, .14), DARK, omit="b"); m.quad([(1.35, 6.82, .12), (1.35, 6.82, -.12), (2.05, 6.82, -.12), (2.05, 6.82, .12)], WARM)
    return m


def sign_town():
    m = P("sign_town"); m.beam((0, -.6, -.7), (0, 1.9, -.7), .07, .07, STEEL); m.beam((0, -.6, .7), (0, 1.9, .7), .07, .07, STEEL); m.box((.03, 1.0, -.95), (.07, 1.9, .95), TRIM, omit=""); m.text("SLOW", (.075, 1.3, 0), -Z, .4, DARK)
    return m


def sign_way():
    """Direction signs."""
    m = P("sign_way"); m.beam((0, -.6, 0), (0, 3.0, 0), .08, .08, STEEL); b = mat(PAINT, "1f5a3c")
    for y, s, k in ((2.6, "AIR BASE", 1), (2.2, "COAST", -1), (1.8, "VALLEY", 1)):
        m.box((.04, y, -.15 if k > 0 else -1.75), (.08, y + .34, 1.75 if k > 0 else .15), b, omit=""); m.text(s, (.085, y + .09, .8 * k), -Z, .22, TRIM)
    return m


def sign_round():
    m = P("sign_round"); m.beam((0, -.6, 0), (0, 2.4, 0), .06, .06, STEEL); m.cyl((.03, 2.3, 0), (.06, 2.3, 0), .38, .38, 14, mat(PAINT, "b02a22"), top=TRIM); m.cyl((.06, 2.3, 0), (.07, 2.3, 0), .28, .28, 14, TRIM); m.text("50", (.075, 2.18, 0), -Z, .3, DARK)
    return m


def letterbox():
    m = P("letterbox"); m.beam((0, -.3, 0), (0, 1.0, 0), .07, .07, WOOD); m.box((-.2, 1.0, -.12), (.2, 1.28, .12), A, omit=""); m.box((-.4, 0, .5), (.1, 1.05, 1.0), mat(PAINT, "2f4a35"), omit="b"); m.box((-.4, 0, 1.05), (.1, 1.05, 1.55), DARK, omit="b")
    return m


def wood_pole():
    """Village power pole; wires at y 8.6, z +-0.9 and 9.2, 0."""
    m = P("wood_pole"); m.cyl((0, -2, 0), (0, 9.2, 0), .16, .11, 7, WOOD); m.beam((0, 8.5, -1.05), (0, 8.5, 1.05), .1, .12, WOOD)
    for z, y in ((-.9, 8.55), (.9, 8.55), (0, 9.2)):
        m.cyl((0, y, z), (0, y + .22, z), .05, .05, 5, mat(PAINT, "5a4336"))
    return m


def mast():
    """Lattice mast; wires hang at y 24 (x +-6.5) and 29.5 (x +-4.5), earth wire on top at 35."""
    m = P("mast"); c = mat(GALV, "9aa0a2")
    lattice(m, (0, -3, 0), (0, 20, 0), 6.0, 2.0, 5, c, .13); lattice(m, (0, 20, 0), (0, 34, 0), 2.0, .5, 4, c, .1); m.beam((0, 34, 0), (0, 35, 0), .1, .1, c)
    for y, r in ((25.4, 6.7), (30.9, 4.7)):
        for k in (1, -1):
            for z in (-.6, .6):
                m.beam((k * .6, y - .2, z), (k * r, y, 0), .1, .1, c)
            m.beam((k * .4, y + 1.6, 0), (k * r, y, 0), .1, .1, c); m.cyl((k * (r - .2), y - 1.4, 0), (k * (r - .2), y, 0), .13, .13, 6, mat(PAINT, "6b4a3a"), cap0=True)
    return m


def port_crane():
    m = Model("port_crane"); m.grid = 9; c = mat(PAINT, "3f6f8e"); d = mat(PAINT, "c9c4b4")
    for x in (-5, 5):
        for z in (-6, 6):
            m.box((x - .5, -1, z - .5), (x + .5, 13, z + .5), c, omit="b"); m.box((x - .7, 0, z - 1.6), (x + .7, 1.2, z + 1.6), DARK, omit="b")
        m.box((x - .5, 12.4, -6.5), (x + .5, 13.8, 6.5), c, omit="")
    m.box((-5, 12.5, -.8), (5, 13.7, .8), c, omit=""); m.cyl((0, 13, 0), (0, 16, 0), 2, 1.6, 12, c); m.box((-3.5, 16, -2.4), (3, 20, 2.4), d, omit=""); m.quad([(3.02, 17.4, 2), (3.02, 17.4, -2), (3.02, 19.4, -2), (3.02, 19.4, 2)], GLASSD)
    lattice(m, (2, 18, 0), (26, 36, 0), 1.8, .8, 9, c, .14); lattice(m, (-1, 20, 0), (-2, 28, 0), 1.6, .8, 3, c, .14); m.beam((-2, 28, 0), (26, 36, 0), .1, .1, DARK); m.beam((26, 36, 0), (26, 12, 0), .06, .06, DARK); m.box((25.4, 11, -.4), (26.6, 12, .4), mat(PAINT, "c9a227"), omit="")
    m.obstruction((26, 36.4, 0)); vol(m, 0, 0, 0, 10, 12, 20, 0, 1); m.extra["far"] = []
    return m


def container():
    m = P("container"); m.box((-1.2, 0, -3), (1.2, 2.6, 3), (192 + CORR, (1, 1, 1)), omit="b")
    return m


def boat_fish():
    m = Model("boat_fish"); m.grid = 9
    hull(m, 13, 4.4, 1.6, 1.0, A, mat(PAINT, "6b2a22"), sheer=1.0, n=10); m.box((-1.3, 1.5, -1.6), (1.3, 3.9, 1.4), TRIM, .06, omit="b"); m.box((-1.33, 2.8, -1.65), (1.33, 3.5, 1.0), GLASSD, omit="tb"); m.beam((0, 3.9, .8), (0, 8.0, .8), .12, .12, STEEL); m.beam((0, 4.4, .9), (0, 6.6, 5), .1, .1, STEEL); m.box((-1, 1.5, 3), (1, 2.2, 4.4), mat(PAINT, "2f6a8a"), omit="b")
    return m


def boat_small():
    m = P("boat_small"); hull(m, 6, 2.1, .75, .4, TRIM, A, sheer=.4, n=8, deckm=WOOD); m.box((-.6, .7, -.6), (.6, 1.4, .4), GLASSD, omit="b"); m.box((-.2, .4, 2.9), (.2, 1.3, 3.3), DARK, omit="")
    return m


def boat_sail():
    m = P("boat_sail"); hull(m, 10, 3.0, 1.1, .7, TRIM, A, sheer=.3, n=9, deckm=WOOD); m.box((-.8, 1.0, -1.8), (.8, 1.6, 1.4), TRIM, omit="b"); m.beam((0, 1, -1.2), (0, 13, -1.2), .13, .13, STEEL); m.beam((0, 2.2, -1.1), (0, 2.2, 3.2), .16, .2, mat(PAINT, "2f4f7a"))
    return m


def animal(name, s, cols, wool=False):
    m = P(name); c = mat(PLASTER, cols[0]); d = mat(PLASTER, cols[1])
    m.box((-.3 * s, .62 * s, -.85 * s), (.3 * s, 1.35 * s, .8 * s), c, .1 * s, omit=""); m.box((-.31 * s, .85 * s, -.2 * s), (.31 * s, 1.36 * s, .45 * s), d, .1 * s, omit="")
    m.box((-.14 * s, .75 * s, -1.4 * s), (.14 * s, 1.15 * s, -.8 * s), d, .05 * s, omit="")
    for x in (-.2, .2):
        for z in (-.66, .6):
            m.box((x * s - .06 * s, 0, z * s - .06 * s), (x * s + .06 * s, .7 * s, z * s + .06 * s), d if wool else c, omit="tb")
    return m


def pier():
    """10 m of wooden pier along z, deck at y = 1.3 above the water."""
    m = P("pier"); m.box((-1.3, 1.1, -5), (1.3, 1.3, 5), OLDWOOD, omit="")
    for z in (-4, 0, 4):
        for x in (-1.2, 1.2):
            m.cyl((x, -6, z), (x, 2.0, z), .15, .14, 6, OLDWOOD)
    return m


def tree(name, h, r, trunk, cols, kind):
    """Garden tree: a lumpy crown, dark below."""
    m = P(name); rnd = random.Random(name); m.cyl((0, -1, 0), (0, h * .5, 0), .05 * r + .06, .04 * r + .03, 5, mat(PLANK, trunk), cap1=False)
    blobs = [(0, h * .62, 0, r)] + [(r * .5 * math.cos(a), h * (.5 + .1 * (i % 3)), r * .5 * math.sin(a), r * .68) for i, a in enumerate((0, 1.3, 2.5, 3.8, 5.0))] if kind == 0 else [(0, h * .3, 0, r), (0, h * .55, 0, r * .72), (0, h * .8, 0, r * .4)]
    for x, y, z, q in blobs:
        if kind == 0:
            rows = [[V((x + q * math.sin(b) * math.cos(a) * rnd.uniform(.86, 1.12), y + q * 1.05 * math.cos(b), z + q * math.sin(b) * math.sin(a) * rnd.uniform(.86, 1.12))) for a in [-math.tau * i / 7 for i in range(7)]] for b in (3.0, 2.2, 1.45, .8, .05)]
            for g in rows:
                g.append(g[0])
            m.loft(rows, mat(THATCH, rnd.choice(cols)))
        else:
            m.cyl((0, y - h * .16, 0), (0, y + h * .24, 0), q, .02, 8, mat(THATCH, rnd.choice(cols)))
    return m


ALL_P = {f.__name__: f for f in (pickup, lorry, bus, tractor, trailer, hedge, picket, plank_fence, stone_wall, field_fence, gate, bale, bales, playground, trampoline, garden_set, pool, beds, graves, bus_stop, lamp_post, sign_town, sign_way, sign_round,
         letterbox, wood_pole, mast, port_crane, container, boat_fish, boat_small, boat_sail, pier)}
ALL_P.update({"car_a": lambda: car("car_a", 4.4, 1.8, .92, 1.45, (.27, .43, .72, .9)), "car_b": lambda: car("car_b", 3.9, 1.72, .95, 1.52, (.22, .38, .86, .97)), "van": lambda: car("van", 5.2, 2.0, 1.15, 2.25, (.14, .26, .985, .995)),
              "cow": lambda: animal("cow", 1.0, ("d9d4c8", "2b2320")), "cow_b": lambda: animal("cow_b", 1.0, ("7a4a2e", "6b3f27")), "sheep": lambda: animal("sheep", .62, ("cfc8b6", "bdb5a2"), True),
              "tree_a": lambda: tree("tree_a", 7.5, 2.7, "5a4a3a", ("3e5223", "4a5d28", "35481f"), 0), "tree_b": lambda: tree("tree_b", 4.6, 1.9, "5a4a3a", ("50642b", "5d6d30", "465a27"), 0), "tree_c": lambda: tree("tree_c", 9, 2.2, "4a3a2c", ("26371f", "2c3f23"), 1), "bush": lambda: tree("bush", 1.6, 1.0, "4a3a2c", ("43582a", "3a4d26"), 0)})
