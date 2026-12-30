from parts import *

FL = .11    # floors lie just above the apron, which is at 0.05
DARKLEAF = mat(CORR, "68736f"); LIN = mat(LINER, "c4c6c1"); DADO = mat(PLASTER, "7f8c87"); FLOOR = mat(EPOXY, "8a8d8b"); TRUSS = mat(PAINT, "b4b8b5")


def leaf(m, x, z0, w, h, back=False):
    """One sliding hangar door leaf, face towards -X."""
    m.box((x, .08, z0 + .04), (x + .32, h, z0 + w - .04), DARKLEAF, .03, omit="b", grid=6)
    o, t = V((x, 0, z0)), Z
    fr = mat(PAINT, "56605e")
    for q in ((.04, .1, w - .04, .55), (.04, h - .4, w - .04, h - .02), (.04, .1, .3, h), (w - .3, .1, w - .04, h), (.04, h * .5 - .12, w - .04, h * .5 + .12)):
        m.wbox(o, t, q, .05, fr)
    q = (w * .5 - 1.3, 1.5, w * .5 + 1.3, 2.3)
    m.wbox(o, t, (q[0] - .08, q[1] - .08, q[2] + .08, q[3] + .08), .06, fr)
    m.quad([V((x - .07, v, z0 + u)) for u, v in ((q[0], q[1]), (q[2], q[1]), (q[2], q[3]), (q[0], q[3]))], (GLASS, (.6, .4, .3)), uv=[(q[0], 1.5), (q[2], 1.5), (q[2], 2.3), (q[0], 2.3)])


def hazard(m, o, t, u, w, h, y=0.0):
    n = int(h / .5)
    for i in range(n):
        m.plate(o, t, (u, y + i * .5, u + w, y + i * .5 + .5), F_YELLOW if i % 2 else F_DARK, .03)


def furniture(m, hero):
    m.detail = False
    for i, z in enumerate((-21, -17.5, -14, 12, 15.5, 19)):   # benches and cabinets along the back wall
        if i % 2 == 0:
            m.box((26.2, .05, z), (27.9, .95, z + 2.8), mat(PAINT, "5d6b70"), .03); m.box((26.1, .95, z - .05), (27.9, 1.02, z + 2.85), mat(PAINT, "9a8c74"), omit="")
            m.box((27.6, 1.3, z + .1), (28.0, 2.6, z + 2.7), mat(PAINT, "42525c"), .02)
        else:
            m.box((26.9, .05, z), (27.9, 2.1, z + 1.3), mat(PAINT, "77838a"), .03); m.box((26.9, .05, z + 1.4), (27.9, 2.1, z + 2.7), mat(PAINT, "77838a"), .03)
    for x, z in ((20, -22.8), (14, -22.8), (9, 23), (17, 23)):   # tool trolleys
        m.box((x, .2, z - .4), (x + 1.4, 1.15, z + .4), RED_, .04)
        for k in range(4):
            m.beam((x + .05, .38 + k * .2, z - .43), (x + 1.35, .38 + k * .2, z - .43), .03, .03, ZINC); m.beam((x + .05, .38 + k * .2, z + .43), (x + 1.35, .38 + k * .2, z + .43), .03, .03, ZINC)
        for a in (.2, 1.2):
            m.cyl((x + a, .12, z - .35), (x + a, .12, z + .35), .08, .08, 8, DARK, cap0=True)
    for x, z in ((-8, -23), (3, -23)):   # drums on pallets
        m.box((x - 1, .05, z - .7), (x + 1, .2, z + .7), mat(PAINT, "8a7352"), omit="b")
        for a in (-.55, .1, .72):
            m.cyl((x + a, .2, z), (x + a, 1.08, z), .29, .29, 14, mat(PAINT, "2f5a78" if a else "5f6e3a"), top=ZINC)
    # wheeled access stairs
    x, z = -4, 21.5
    for i in range(7):
        m.beam((x + i * .35, .3 + i * .3, z - .5), (x + i * .35, .3 + i * .3, z + .5), .3, .05, ZINC, True)
    m.box((x + 2.3, 2.2, z - .6), (x + 3.7, 2.28, z + .6), YELLOW, omit="")
    for a in ((x + 2.4), (x + 3.6)):
        for b in (-.5, .5):
            m.beam((a, .1, z + b), (a, 3.3, z + b), .06, .06, YELLOW)
    for b in (-.52, .52):
        m.beam((x - .1, .2, z + b), (x + 2.3, 2.2, z + b), .06, .12, YELLOW); m.beam((x - .1, 1.2, z + b), (x + 2.4, 3.3, z + b), .05, .05, YELLOW)
    m.indoor = True


def hangar(kind):
    m = Model("hangar_" + kind)
    A, W, EV, RD, DH = 29.0, 25.0, 13.6, 17.0, 11.5
    opened = kind != "closed"
    s = sides(-A, -W, A, W)
    bands = [(1.2, BASE), (EV, WALL)]
    strip = [(4 + i * 5.2, 9.6, 8.4 + i * 5.2, 11.2) for i in range(10)]
    for k in (1, 3):
        m.wall(*s[k][:2], s[k][2], EV, strip, WALL, bands=bands)
        for q in strip:
            m.window(*s[k][:2], q, room=(5.2, 8), base=4, nx=4, depth=.1)
        for u in (.5, 14.5, 29, 43.5, 57.5):
            f = m.frame_at(*s[k][:2]); p = f(u, 0)
            m.wbox(*s[k][:2], (u - .22, 0, u + .22, EV), .24, WALLD)
        for u in (7, 21.8, 36.2, 50.6):
            p = m.frame_at(*s[k][:2])(u, 0)
            downpipe(m, p.x, p.z, EV - .3, s[k][1].cross(UP))
        for u in (10, 29, 48):
            m.wallpack(*s[k][:2], u, 6.6)
        m.plate(*s[k][:2], (0, 8.6, 58, 9.1), mat(FLAT, "5d6865"), .015)
    m.wall(*s[2][:2], 50, EV, [], WALL, bands=bands)
    for u in (12.5, 25, 37.5):
        m.wbox(*s[2][:2], (u - .22, 0, u + .22, EV), .24, WALLD)
        m.wallpack(*s[2][:2], u + 4, 5.6)
    for u in (8, 31):
        m.door(*s[2][:2], u, DOORM)
    m.wbox(*s[2][:2], (17, 7.5, 21, 10), .25, mat(SLATS, "8a9190"), bevel=.03); m.wbox(*s[2][:2], (29, 7.5, 33, 10), .25, mat(SLATS, "8a9190"), bevel=.03)
    m.ladder((A + .02, 0, 18), EV + 1, X, ZINC)
    m.wall(*s[0][:2], 50, EV, [(5, 0, 45, DH)], WALL, bands=bands)
    gable_roof(m, -A, A, W, EV, RD, ROOFM, .5, WALL)
    m.wbox(*s[0][:2], (22.3, 14.4, 27.7, 16.0), .15, mat(SLATS, "7e8785"))
    # door header with rails, and the pockets the leaves slide into
    m.box((-A - 2.35, DH, -W - .2), (-A + .02, DH + 1.15, W + .2), mat(SAND, "5f6a68"), .05, omit="r")
    for k in range(4):
        x = -A - .5 - k * .5
        m.beam((x, .03, -W), (x, .03, W), .09, .05, mat(GALV, "85878a"))
    lw = 5.0
    for i in range(8):
        side = -1 if i < 4 else 1
        n = i if i < 4 else 7 - i           # 0 = outermost
        z_closed = -20 + i * lw
        track = n
        op = {"closed": False, "open": True, "hero": True, "half": side > 0}[kind]
        z = (-W if side < 0 else W - lw) if op else z_closed
        leaf(m, -A - .62 - track * .5, z, lw, DH - .02)
    if opened:
        m.solid((-A - 2.3, 0, 20), (-A - .3, DH, 25))
        m.solid((-A - 2.3, 0, -25), (-A - .3, DH, -20)) if kind != "half" else m.solid((-A - 2.3, 0, -20), (-A - .3, DH, 0))
    else:
        m.solid((-A - 2.3, 0, -20), (-A - .3, DH, 20))
    for z in (-W - .1, W + .1):
        m.beam((-A - 2.2, 0, z), (-A - 2.2, DH, z), .25, .25, DARK)
    for z in (-18, -6.5, 6.5, 18):   # floodlights over the door
        m.beam((-A - 1.6, DH + 1.15, z), (-A - 2.6, DH + 1.5, z), .1, .1, DARK)
        m.flood((-A - 2.7, DH + 1.55, z), (-.55, -1, 0)); m.lamp((-A - 2.9, DH + 1.3, z), (-.5, -1, 0), 60, .1, 45)
        m.lamp((-A - 4.5, DH + .4, z), (1, .25, 0), 9, .1, 16)
    for z in (-21, -10, 0, 10, 21):   # wash of light over the leaves
        m.lamp((-A - 8, 9.5, z), (1, -.25, 0), 26, .1, 30)
    for x in (-A + .4, A - .4):
        m.obstruction((x, RD + .25, 0))
    # roof: ridge ventilator, daylight strips, cowls
    m.box((-22, RD + .05, -1), (22, RD + .95, 1), mat(SLATS, "7c8583"), .05, top=ROOFM)
    k = (RD - EV) / W
    for x in range(-24, 25, 8):
        for sd in (1, -1):
            a, b = 6.0, 20.0
            q = [(x - .6, RD - k * b + .29, sd * b), (x + .6, RD - k * b + .29, sd * b), (x + .6, RD - k * a + .29, sd * a), (x - .6, RD - k * a + .29, sd * a)]
            m.quad(q if sd > 0 else [q[1], q[0], q[3], q[2]], mat(PLASTER, "b9c4c0"), grid=20)
    # annex
    ax0, ax1, z0, z1, ah = -20.0, 24.0, W, W + 8, 5.0
    sa = sides(ax0, z0, ax1, z1)
    ab = [(.5, BASE), (ah, CONC)]
    facade(m, sa[1], ah, CONC, [0.3], 3.6, (2.2, 1.5), 1.1, 3.6, ab, doors=[(9, 1.3, 2.4, DOORM), (30, 3.4, 3.4, SHUT)], seed=.2)
    facade(m, sa[0], ah, CONC, [0.3], 3.6, (2.2, 1.5), 1.1, 3.6, ab, doors=[(6.4, 1.2, 2.4, DOORM)], seed=.3)
    facade(m, sa[2], ah, CONC, [], bands=ab)
    flat_roof(m, ax0, z0 - .28, ax1, z1, ah, .45)
    for x, z in ((-12, 30), (2, 29.5), (15, 30)):
        ac(m, x, z, ah)
    canopy(m, sa[1][0], X, 9, 2.6, 2.8, 1.6, posts=False); m.wallpack(sa[1][0], X, 30, 3.9)
    for u in (28, 32):
        m.bollard(ax0 + u, z1 + .8)
    for z in (-W - 1.2, W + 1.2):
        m.bollard(-A - 3, z)
    for d in (-1, 1):
        o = V((-A - 2.36, 0, -W if d < 0 else W - .45))
        m.detail = True; hazard(m, V((-A - .02, 0, 0)), Z, d * 20 - (.0 if d > 0 else .5), .5, 3.0); m.detail = False
    m.solid((-A, 0, W - .4), (A, EV, W)); m.solid((-A, 0, -W), (A, EV, -W + .4)); m.solid((A - .4, 0, -W), (A, EV, W))
    m.solid((-A - 2.3, DH, -W), (-A + .4, RD - 1.5, W)); m.solid((ax0, 0, z0), (ax1, ah + .4, z1))
    m.solid((-A, EV - .2, -W), (A, EV + 1.6, W)) if not opened else [m.solid((-A, h, -w), (A, h + .9, w)) for h, w in ((EV, 25), (EV + 1, 17), (EV + 2.2, 9))]
    for z in (-1, 1):
        m.solid((-A, 0, z * 20), (-A + .4, DH, z * 25))
    if not opened:
        m.quad([(-A + .05, 0, -20), (-A + .05, 0, 20), (-A + .05, DH, 20), (-A + .05, DH, -20)], DARK)
        return m
    # --- inside ---
    m.indoor = True; m.grid = 3.0; m.bounce = .06
    B = A - .9    # inner back wall; the walls are thick so the reflection probe can end inside them
    i0, iw = -A + .35, W - .9
    si = [(V((i0, 0, -iw)), Z, 2 * iw), (V((i0, 0, iw)), X, B - i0), (V((B, 0, iw)), -Z, 2 * iw), (V((B, 0, -iw)), -X, B - i0)]
    ib = [(3.0, DADO), (EV, LIN)]
    m.wall(*si[0], EV - .6, [(iw - 20, 0, iw + 20, DH)], LIN, inside=True, bands=ib)
    for q in si[1:]:
        m.wall(*q, EV - .6, [], LIN, inside=True, bands=ib)
    for sd in (1, -1):   # inner side of the daylight strip, and the painted line over the dado
        o, t, L = si[1] if sd > 0 else si[3]
        n = t.cross(UP) * -.02
        for q in strip:
            p = [o + t * u + UP * v + n for u, v in ((q[0], q[1]), (q[0], q[3]), (q[2], q[3]), (q[2], q[1]))]
            m.quad(p, mat(FLAT, "c6d6dc"))
        m.quad([o + t * u + UP * v + n for u, v in ((0, 3.0), (0, 3.15), (L, 3.15), (L, 3.0))], F_YELLOW)
    for sd in (1, -1):
        q = [(i0, EV - .6, sd * iw), (B, EV - .6, sd * iw), (B, RD - .7, 0), (i0, RD - .7, 0)]
        m.quad(q[::-1] if sd > 0 else [q[2], q[3], q[0], q[1]], LIN)
    for x, d in ((i0, 1), (B, -1)):
        q = [(x, EV - .6, -iw), (x, EV - .6, iw), (x, RD - .7, 0)]
        m.quad(q[::-1] if d > 0 else q, LIN)
    m.quad([(-A - .1, DH, -20), (i0, DH, -20), (i0, DH, 20), (-A - .1, DH, 20)], LIN)
    m.quad([(-A, 0, -20), (i0, 0, -20), (i0, DH, -20), (-A, DH, -20)][::-1] if False else [(i0, 0, -20), (-A, 0, -20), (-A, DH, -20), (i0, DH, -20)][::-1], DADO)
    m.quad([(-A, 0, 20), (i0, 0, 20), (i0, DH, 20), (-A, DH, 20)][::-1], DADO)
    m.quad([(-A - .05, FL, 20), (B, FL, 20), (B, FL, -20), (-A - .05, FL, -20)], FLOOR, grid=2.5)
    m.quad([(-B - .25, .03, 20), (-A - .05, FL, 20), (-A - .05, FL, -20), (-B - .25, .03, -20)], BASE)   # small ramp at the door
    for sd in (1, -1):
        q = [(i0, FL, sd * iw), (B, FL, sd * iw), (B, FL, sd * 20), (i0, FL, sd * 20)]
        m.quad(q if sd > 0 else [q[1], q[0], q[3], q[2]], FLOOR, grid=2.5)
    up = V((0, 1, 0))
    line = lambda a, b, c, e, mt, y=FL + .012: m.quad([(a, y, e), (b, y, e), (b, y, c), (a, y, c)], mt, grid=6)
    line(-A, 20, -.1, .1, F_YELLOW); line(20 - .1, 20, -2, 2, F_YELLOW)
    for z in (-19.6, 19.45):
        line(-A, 24.6, z, z + .15, F_WHITE)
    line(24.45, 24.6, -19.6, 19.6, F_WHITE)
    for i in range(20):   # hatched border under the door
        line(-A + .3, -A + .75, -20 + i * 2, -19 + i * 2, F_YELLOW); line(-A + .3, -A + .75, -19 + i * 2, -18 + i * 2, F_DARK)
    # steel frame
    for i in range(8):
        x = -25.4 + i * 7.35
        for sd in (1, -1):
            m.beam((x, .05, sd * (iw - .25)), (x, EV - .4, sd * (iw - .25)), .3, .45, TRUSS)
            m.box((x - .35, .05, sd * (iw - .25) - .35), (x + .35, .5, sd * (iw - .25) + .35), YELLOW, .03)
        n = 12; bot = 12.3; top = lambda z: RD - 1.05 - k * abs(z)
        m.beam((x, bot, -iw), (x, bot, iw), .22, .22, TRUSS)
        for sd in (1, -1):
            m.beam((x, top(iw), sd * iw), (x, top(0), 0), .22, .22, TRUSS)
        m.detail = True
        zs = [-iw + 2 * iw * j / n for j in range(n + 1)]
        for j in range(n):
            m.beam((x, bot, zs[j]), (x, top(zs[j]), zs[j]), .1, .1, TRUSS)
            a, b = (zs[j], zs[j + 1]) if zs[j] < -.1 else (zs[j + 1], zs[j])
            m.beam((x, bot, b), (x, top(a), a), .1, .1, TRUSS)
        m.detail = False
    m.detail = True
    for j in range(-3, 4):
        z = j * 7.0
        m.beam((i0, RD - .9 - k * abs(z), z), (B, RD - .9 - k * abs(z), z), .12, .2, TRUSS)
    m.detail = False
    # lights, crane, ducts
    for xi in range(7):
        x = -22 + xi * 7.35
        for z in (-18.5, -6.2, 6.2, 18.5):
            m.box((x - .9, 11.95, z - .28), (x + .9, 12.1, z + .28), GREY, omit="b")
            m.quad([(x - .82, 11.94, z - .22), (x + .82, 11.94, z - .22), (x + .82, 11.94, z + .22), (x - .82, 11.94, z + .22)], (TUBE, (1, .97, .9)))
            m.lamp((x, 11.8, z), -UP, 7.5, 0.0, 34, True)
    for z in (-23.6, 23.6):
        m.beam((i0, 10.9, z), (B - .2, 10.9, z), .3, .5, YELLOW)
    m.beam((13, 11.35, -23.6), (13, 11.35, 23.6), .5, .55, YELLOW); m.box((12.4, 10.7, 9), (13.6, 11.2, 10.6), YELLOW, .04, omit="")
    m.beam((13, 10.7, 9.8), (13, 8.6, 9.8), .04, .04, DARK); m.box((12.8, 8.2, 9.6), (13.2, 8.6, 10), YELLOW, .04, omit="")
    for sd in (1, -1):
        m.cyl((i0 + 1, 9.6, sd * 23.2), (A - 1, 9.6, sd * 23.2), .38, .38, 14, mat(GALV, "b2b6b6"), cap0=True)
        for x in range(-24, 27, 6):
            m.cyl((x, 9.3, sd * 23.1), (x, 8.7, sd * 22.7), .2, .28, 10, mat(GALV, "b2b6b6"), top=DARK)
    bw = (V((B, 0, -iw)), Z)   # back wall seen from inside: t x up points to -X
    m.door(*bw, 10.2, mat(PAINT, "3f6b58")); m.door(*bw, iw + 1.5, mat(PAINT, "3f6b58"))
    m.panel(*bw, (iw - 7, .05, iw - 2.5, 4.2), SHUT, -.03)
    m.text("NO SMOKING", V((B - .03, 5.0, -9.5)), Z, .8, F_RED); m.text("EAR PROTECTION", V((B - .03, 5.0, 11.5)), Z, .8, F_BLUE)
    m.text("SAFETY FIRST", V((B - .03, 7.4, 0)), Z, 1.5, F_WHITE if False else mat(FLAT, "39484c"))
    m.detail = True
    for x in (-20, -5, 10):   # extinguishers and hose reels
        for sd in (1, -1):
            m.cyl((x, .6, sd * (iw - .3)), (x, 1.2, sd * (iw - .3)), .11, .11, 10, RED_)
            m.plate(V((x - .3 * -sd, 1.7, sd * (iw - .02))), X * -sd, (0, 0, .5, .5), F_RED)
    m.detail = False
    furniture(m, kind == "hero")
    m.solid((26.7, 0, -22), (28.7, 2.2, -11)); m.solid((26.7, 0, 12), (28.7, 2.2, 22))
    return m


def hangar_big():
    m = Model("hangar_big")
    A, W, EV, RD, DH = 43.0, 46.0, 13.5, 24.0, 17.0
    s = sides(-A, -W, A, W)
    bands = [(1.4, BASE), (EV, WALL)]
    for k in (1, 3):
        facade(m, s[k], EV, WALL, [7.0], 6.0, (4.4, 1.6), 1.5, 6, bands, nx=4, doors=[(12, 5, 5, SHUT), (60, 1.2, 2.3, DOORM)])
        for u in range(0, 87, 12):
            m.wbox(*s[k][:2], (min(max(u - .3, 0), 85.4), 0, min(max(u + .3, .6), 86), EV), .35, WALLD)
        for u in (6, 30, 54, 78):
            m.wallpack(*s[k][:2], u, 6.6)
    arc = [(W + .6) * math.cos(math.pi * i / 24) for i in range(25)]
    yy = lambda z: EV + (RD - EV) * math.sqrt(max(0, 1 - (z / (W + .6)) ** 2))
    # barrel roof, ribs following the curve
    pts = [(yy(z), z) for z in arc]
    m.loft([[(x, y, z) for x in (-A - .6, -A / 2, 0, A / 2, A + .6)] for y, z in pts], ROOFM, grid=6)
    m.loft([[(x, y - .35, z) for x in (A + .6, -A - .6)] for y, z in pts][:], DARK, grid=30)
    for x, d in ((-A, -1), (A, 1)):
        for i in range(24):
            z0, z1 = arc[i + 1], arc[i]
            y0, y1 = pts[i + 1][0] - .2, pts[i][0] - .2
            if d < 0:   # over the door the wall starts higher
                b0 = EV if abs(z0 + z1) / 2 > 36 else DH
                q = [(x, min(b0, y0), z0), (x, min(b0, y1), z1), (x, y1, z1), (x, y0, z0)]
                m.quad(q, WALL)
            else:
                m.quad([(x, EV, z1), (x, EV, z0), (x, y0, z0), (x, y1, z1)], WALL)
            m.quad([(x + d * .6, pts[i + 1][0] - .4, z0), (x + d * .6, pts[i][0] - .4, z1), (x + d * .6, pts[i][0] + .05, z1), (x + d * .6, pts[i + 1][0] + .05, z0)][::-1 if d > 0 else 1], DARK)
    m.wall(*s[2], EV, [], WALL, bands=bands)
    m.wall(*s[0], EV, [(10, 0, 82, EV)], WALL, bands=bands)
    m.box((-A - 1.8, DH, -39), (-A + .02, DH + 1.3, 39), mat(SAND, "5f6a68"), .05, omit="r")
    for i in range(12):
        leaf(m, -A - .62 - (i % 2) * .5, -36 + i * 6, 6, DH)
    m.quad([(-A + .02, 0, -36), (-A + .02, 0, 36), (-A + .02, DH, 36), (-A + .02, DH, -36)], DARK)
    for z in (-30, -10, 10, 30):
        m.flood((-A - 2.3, DH + 1.7, z), (-.55, -1, 0), s=.6); m.lamp((-A - 2.5, DH + 1.4, z), (-.5, -1, 0), 90, .1, 50); m.lamp((-A - 4.5, DH, z), (1, .3, 0), 14, .1, 18); m.lamp((-A - 9, 12, z), (1, -.3, 0), 55, .1, 40)
    for u in (20, 46, 72):
        m.wbox(*s[2][:2], (u - 3, 8, u + 3, 11), .3, mat(SLATS, "8a9190")); m.wallpack(*s[2][:2], u + 6, 6.6)
    m.door(*s[2][:2], 8, DOORM); m.ladder((A + .02, 0, 10), 14, X, ZINC)
    for x in (-24, 0, 24):
        m.box((x - 2, RD - .3, -1.6), (x + 2, RD + 1.2, 1.6), mat(SLATS, "7c8583"), .06, top=ROOFM)
    for x in (-A, A):
        m.obstruction((x, RD, 0))
    m.text("TRANSPORT", V((-A - .02, 19.0, 0)), Z, 2.6, F_WHITE)
    m.solid((-A - 1.5, 0, -W), (A, EV, W)); m.solid((-A, EV, -40), (A, 19, 40)); m.solid((-A, 19, -26), (A, 23.5, 26))
    return m


def shelter(opened):
    m = Model("shelter_open" if opened else "shelter")
    N = 20; A = 20.0; f, b = -15.0, 16.0
    arc = lambda hw, h, x: [(x, max(0, h * math.sin(math.pi * i / N) ** .82), hw * math.cos(math.pi * i / N)) for i in range(N + 1)]
    cc = mat(ROUGH, "8f8d84"); cd = mat(ROUGH, "7b7a72")
    xs = [f, -7, 0, 8, b]
    m.loft([[(x, p[1], p[2]) for x in xs] for p in arc(12.6, 9.3, 0)], cc, grid=5)
    for x in (f + .4, -4.6, 5.8, b - .6):   # ribs
        a, c = arc(12.95, 9.6, 0), arc(12.6, 9.3, 0)
        m.loft([[(x - .4, p[1], p[2]), (x + .4, p[1], p[2])] for p in a], cd)
        for d in (-1, 1):
            m.loft([[(x + d * .4, q[1], q[2]), (x + d * .4, p[1], p[2])][::d] for p, q in zip(a, c)], cd, smooth=False)
    # front and back walls
    DW, DH = 7.6, 6.6
    fr = arc(12.6, 9.3, f)
    for i in range(N):
        (_, y1, z1), (_, y0, z0) = fr[i], fr[i + 1]
        mid = abs(z0 + z1) / 2
        lo = DH if mid < DW else 0
        z0c, z1c = z0, z1
        m.quad([(f, min(lo, y0), z0c), (f, min(lo, y1), z1c), (f, y1, z1), (f, y0, z0)], cc)
        m.quad([(b, 0, z1), (b, 0, z0), (b, y0, z0), (b, y1, z1)], cc)
    m.box((f - .9, DH, -DW - 1.2), (f + .1, DH + 1.3, DW + 1.2), cd, .08, omit="r")
    for d in (-1, 1):
        m.box((f - 5, 0, d * 12.4 - .4), (f + .2, 5.4, d * 12.4 + .4), cc, .08)     # wing walls
        m.solid((f - 5, 0, d * 12.4 - .4), (f, 5.4, d * 12.4 + .4))
        m.box((f - .9, 0, d * (DW + .7) - .5), (f + .1, DH, d * (DW + .7) + .5), cd, .06, omit="r")
    for d in (-1, 1):    # two thick blast doors on rails
        z = d * DW / 2 if not opened else d * (DW + 4.0)
        x = f - 1.75
        g = mat(PAINT, "646d5c")
        m.box((x, .12, z - DW / 2), (x + .75, DH - .1, z + DW / 2), g, .06)
        for k in (-.36, 0, .36):
            m.beam((x - .1, .3, z + k * DW), (x - .1, DH - .3, z + k * DW), .28, .2, g)
        for y in (.9, 3.3, 5.7):
            m.beam((x - .12, y, z - DW / 2 + .1), (x - .12, y, z + DW / 2 - .1), .24, .3, g)
        hazard(m, V((x - .03, 0, 0)), Z, z - DW / 2 if (d > 0) != opened else z + DW / 2 - .35, .35, 6.0, .2)
        m.solid((x, 0, z - DW / 2), (x + .8, DH, z + DW / 2))
    for x in (f - 1.4, f - 1.9):
        m.beam((x, .03, -14), (x, .03, 14), .1, .06, mat(GALV, "808285"))
    # exhaust tunnel, vents, side door
    m.box((b - .2, 0, -4), (A - .2, 4.4, 4), cc, .1); m.box((A - .25, .5, -3), (A - .1, 3.8, 3), mat(SLATS, "454b48"), omit="")
    m.box((b - 3, 8.2, -1), (b - 1, 10.1, 1), cd, .06, top=DARK)
    m.wallpack(V((f - .9, 0, 0)), Z, -4.5, DH + .5, 12); m.wallpack(V((f - .9, 0, 0)), Z, 4.5, DH + .5, 12); m.lamp((f - 8, 6, 0), (1, -.2, 0), 26, .1, 24)
    m.door(V((b, 0, 0)), -Z, 7.5, g)
    m.solid((f, 0, -12.4), (b, 4.5, -9)); m.solid((f, 0, 9), (b, 4.5, 12.4)); m.solid((f, DH, -9.4), (b, 8.8, 9.4)); m.solid((b - .5, 0, -9), (A - .2, 6, 9))
    if opened:
        m.indoor = True; m.grid = 3; m.bounce = .04
        inn = mat(PLASTER, "a5a69c")
        m.loft([[(x, p[1], p[2]) for x in (b - .5, 0, f)] for p in arc(11.8, 8.6, 0)], inn, grid=4)
        ie = arc(11.8, 8.6, b - .5)
        for i in range(N):
            m.quad([(b - .5, 0, ie[i + 1][2]), (b - .5, 0, ie[i][2]), (b - .5, ie[i][1], ie[i][2]), (b - .5, ie[i + 1][1], ie[i + 1][2])], inn)
        m.quad([(f - .9, FL, 12), (b, FL, 12), (b, FL, -12), (f - .9, FL, -12)], mat(ROUGH, "8a8880"), grid=2.5)
        m.quad([(f, FL + .012, .1), (b - 5, FL + .012, .1), (b - 5, FL + .012, -.1), (f, FL + .012, -.1)], F_YELLOW)
        for x in (-10, -2, 6, 13):
            for z in (-4.5, 4.5):
                m.box((x - .8, 7.5, z - .2), (x + .8, 7.65, z + .2), GREY, omit="b")
                m.quad([(x - .7, 7.49, z - .15), (x + .7, 7.49, z - .15), (x + .7, 7.49, z + .15), (x - .7, 7.49, z + .15)], (TUBE, (1, .95, .85)))
                m.lamp((x, 7.3, z), -UP, 5, 0, 22, True)
        for z in (-10.6, 9.6):
            m.box((8, .05, z), (12, 1.9, z + 1), mat(PAINT, "6b7470"), .04); m.box((2, .05, z), (3.6, 1.1, z + .9), RED_, .04)
    else:
        m.quad([(f + .02, 0, -DW), (f + .02, 0, DW), (f + .02, DH, DW), (f + .02, DH, -DW)], DARK)
    return m


def bunker():
    m = Model("bunker")
    H = 6.6; F = -10.0
    def g(x, z):   # earth mound: flat top, soft slopes
        dx = max(0, (x - 7) / 9.6) if x > 0 else 0
        dz = max(0, (abs(z) - 7) / 9.8)
        d = min(1.0, math.hypot(dx, dz)); w = .22 * math.sin(x * .7 + z * .4) * math.cos(z * .6 - x * .2)
        k = 1 - d * d * (3 - 2 * d)
        return H * k + w * min(1, k * 4) * (1 if k < 1 else .5)
    n = 18
    zs = [-17 + 34 * j / n for j in range(n + 1)]
    xs = [F + 27 * i / 14 for i in range(15)]
    m.loft([[(x, g(x, z), z) for x in xs] for z in reversed(zs)], TURF)
    cc = mat(ROUGH, "949188")
    # stepped front wall holding the earth back
    for z0, z1, h in ((-5, 5, 6.4), (5, 9, 5.4), (9, 13, 3.6), (13, 17, 1.6), (-9, -5, 5.4), (-13, -9, 3.6), (-17, -13, 1.6)):
        m.box((F - .5, 0, z0), (F + .4, h + .5, z1), cc, .05); m.solid((F - .5, 0, z0), (F + .4, h + .5, z1))
    for d in (-1, 1):
        m.box((F - 5.5, 0, d * 5.6 - .35), (F - .4, 3.8, d * 5.6 + .35), cc, .06)
    o = V((F - .5, 0, 0))
    m.box((F - 1.6, 4.6, -4), (F - .45, 5.0, 4), cc, .05, omit="r")
    dg = mat(PAINT, "5f6a55")
    for d in (-1, 1):
        m.wbox(o, Z, (min(0, d * 2.4) + .03, .1, max(0, d * 2.4) - .03, 4.2), .22, dg, bevel=.03)
        for y in (.8, 2.1, 3.4):
            m.wbox(o, Z, (min(d * .15, d * 2.3), y, max(d * .15, d * 2.3), y + .16), .3, dg)
    m.wallpack(o, Z, 0, 4.35, 10)
    m.plate(o, Z, (3.0, 1.6, 4.2, 2.8), mat(FLAT, "c8641e")); m.text("DANGER", V((F - .53, 1.95, 3.6)), Z, .42, F_DARK)
    for x, z in ((0, -3), (4, 3)):
        m.cyl((x, H - .2, z), (x, H + .9, z), .22, .22, 10, ZINC); m.cyl((x, H + .9, z), (x, H + 1.2, z), .42, .1, 10, ZINC)
    m.quad([(-17, FL, 5), (F - .4, FL, 5), (F - .4, FL, -5), (-17, FL, -5)], BASE)
    m.solid((F, 0, -9), (9, 5.8, 9)); m.solid((F, 0, -13), (12, 2.6, 13))
    return m
