# Small models, drawn many times. +z is the front (towards the street), y = 0 the foot. Vehicles drive towards +x.
import math
from kit import *
W = (1, 1, 1); GREY = (.30, .30, .29); DK = (.05, .05, .05); GAL = (.42, .43, .43); BLK = (.02, .02, .02); GLASS = (.02, .03, .04); WD = (.115, .085, .062)
def car(L, H, wd, roof0, roof1, taxi=False, low=False):
    y0, y1 = .32, H * .58; body = W; w = wd / 2
    box(I, -L / 2, y0, -w, L / 2, y1, w, body, BODY, skip=(5,))
    P = [(-L / 2 * roof0, y1, -w * .94), (L / 2 * roof1, y1, -w * .94), (L / 2 * roof1, y1, w * .94), (-L / 2 * roof0, y1, w * .94), (-L / 2 * (roof0 - .16), H, -w * .78), (L / 2 * (roof1 - .30), H, -w * .78), (L / 2 * (roof1 - .30), H, w * .78), (-L / 2 * (roof0 - .16), H, w * .78)]
    hexa(P, GLASS, GLASSY, skip=(4, 5)); quad([P[4], P[5], P[6], P[7]], (0, 1, 0), [(0, 0)] * 4, (1, 1), (*body, BODY / 255), 3)
    if low: return
    for x in (-L * .31, L * .31):
        for z in (-w, w): box(I, x - .34, 0, z - .12, x + .34, .66, z + .06, BLK, PAINT, skip=(5,))
    for z in (-w * .7, w * .7): box(I, L / 2, y0 + .28, z - .2, L / 2 + .03, y0 + .5, z + .2, (1, .93, .8), HEAD, skip=(1, 2, 4, 5)); box(I, -L / 2 - .03, y0 + .3, z - .22, -L / 2, y0 + .5, z + .22, (.5, .02, .01), TAIL, skip=(0, 2, 4, 5))
    if taxi: box(I, -.5, H, -.28, -.05, H + .26, .28, (1, .85, .5), LAMP)
def build():
    with record("sedan"): car(4.6, 1.45, 1.84, .86, .62)
    with record("suv"): car(4.8, 1.8, 1.95, .97, .60)
    with record("taxi"): car(4.8, 1.55, 1.86, .84, .60, True)
    with record("van"): car(5.6, 2.35, 2.05, 1.0, .82)
    with record("car_far"): car(4.7, 1.5, 1.86, .86, .62, low=True)
    with record("bus"):
        box(I, -6.1, .35, -1.27, 6.1, 1.35, 1.27, W, BODY, skip=(5,)); box(I, -6.08, 1.35, -1.24, 6.08, 2.55, 1.24, GLASS, GLASSY, skip=(4, 5)); box(I, -6.1, 2.55, -1.27, 6.1, 3.1, 1.27, W, BODY); box(I, 6.1, 2.6, -.8, 6.13, 2.95, .8, (1, .6, .15), LAMP, skip=(2,)); [box(I, x - .5, 0, z - .1, x + .5, .95, z + .06, BLK, skip=(5,)) for x in (-3.6, 3.9) for z in (-1.27, 1.27)]; box(I, -4, 3.1, -.7, -1.5, 3.4, .7, GAL)
        for z in (-.95, .95): box(I, 6.1, .6, z - .2, 6.13, .85, z + .2, (1, .93, .8), HEAD, skip=(2,)); box(I, -6.13, .7, z - .2, -6.1, .95, z + .2, (.5, .02, .01), TAIL, skip=(0,))
    with record("truck"):
        box(I, 1.9, .5, -1.15, 4.0, 2.6, 1.15, W, BODY, skip=(5,)); box(I, 3.98, 1.5, -1.0, 4.03, 2.4, 1.0, GLASS, GLASSY, skip=(2,)); box(I, -4.0, .9, -1.22, 1.75, 3.5, 1.22, (.62, .61, .58), PAINT); [box(I, x - .48, 0, z - .15, x + .48, .95, z + .05, BLK, skip=(5,)) for x in (-2.8, 2.9) for z in (-1.15, 1.2)]
        for z in (-.8, .8): box(I, 4.0, .7, z - .2, 4.03, .95, z + .2, (1, .93, .8), HEAD, skip=(2,)); box(I, -4.03, 1.0, z - .2, -4.0, 1.2, z + .2, (.5, .02, .01), TAIL, skip=(0,))
    with record("tank"):      # wooden water tank on a steel stand
        for x in (-1.5, 1.5):
            for z in (-1.5, 1.5): bar((x, 0, z), (x, 3.6, z), .22, .22, DK)
        for a, b in (((-1.5, 0, -1.5), (1.5, 3.4, -1.5)), ((-1.5, 0, 1.5), (1.5, 3.4, 1.5)), ((-1.5, 0, -1.5), (-1.5, 3.4, 1.5)), ((1.5, 0, -1.5), (1.5, 3.4, 1.5))): bar(a, b, .1, .1, DK)
        box(I, -1.9, 3.5, -1.9, 1.9, 3.8, 1.9, DK); tube(I, 0, 0, 3.8, 7.6, 2.05, 1.95, WD, WOOD, 12); tube(I, 0, 0, 7.6, 9.0, 2.25, .06, (.12, .11, .10), PAINT, 12)
    with record("ac"): box(I, -1.1, .25, -.8, 1.1, 1.6, .8, GAL, STEEL); tube(I, 0, 0, 1.6, 1.75, .6, .6, DK, n=8)
    with record("vent"): tube(I, 0, 0, 0, 1.1, .3, .3, GAL, STEEL, 6); tube(I, 0, 0, 1.1, 1.5, .55, .15, GAL, STEEL, 6)
    with record("duct"): box(I, -3.5, .3, -.5, 3.5, 1.1, .5, GAL, STEEL); box(I, 2.6, 0, -.6, 3.8, 2.0, .6, GAL, STEEL); box(I, -3.6, 0, -.45, -2.8, 1.2, .45, GAL, STEEL)
    with record("cooler"): box(I, -2.4, .4, -1.8, 2.4, 3.6, 1.8, (.36, .37, .36), STEEL); [tube(I, x, 0, 3.6, 4.3, 1.0, 1.05, DK, n=10) for x in (-1.2, 1.2)]
    with record("planter"): box(I, -1.6, 0, -1, 1.6, .7, 1, (.25, .22, .19), CONCRETE); tube(I, -.6, 0, .6, 2.4, 1.1, .3, (.05, .09, .025), LEAF, 6); tube(I, .8, .1, .6, 1.9, .9, .3, (.06, .11, .03), LEAF, 6)
    with record("escape"):      # one stack of balconies and ladders, 13 m high, scaled to the house
        for k in range(4):
            y = k * 3.25; box(I, -2.6, y, 0, 2.6, y + .08, 1.15, DK, STEEL); bar((-2.6, y + 1, 1.12), (2.6, y + 1, 1.12), .05, .05, DK); [bar((x, y, 1.12), (x, y + 1, 1.12), .05, .05, DK) for x in (-2.6, -1.3, 0, 1.3, 2.6)]; [bar((x, y + 1, 0), (x, y + 1, 1.12), .05, .05, DK) for x in (-2.6, 2.6)]
            if k < 3: bar((-1.6 if k % 2 else 1.6, y, .6), (1.6 if k % 2 else -1.6, y + 3.25, .6), .6, .1, DK, up=(0, 0, 1) if False else (0, 1, 0))
    with record("stoop"): [box(I, -.95, i * .22, 0, .95, (i + 1) * .22, 2.6 - i * .32, (.16, .085, .055), STONE, skip=(0, 5)) for i in range(8)]; [box(I, x - .12, 0, 0, x + .12, 2.4, .5, (.16, .085, .055), STONE) for x in (-1.1, 1.1)]
    with record("awning"): P = [(-3, .0, .02), (3, .0, .02), (3, .0, 1.7), (-3, .0, 1.7), (-3, 1.0, .02), (3, 1.0, .02), (3, .12, 1.7), (-3, .12, 1.7)]; hexa(P, W, BODY)
    with record("marquee"): box(I, -7, 0, 0, 7, .5, 4, DK, LAMP); box(I, -7, .5, 0, 7, 2.3, 4, W, SIGN, skip=(4, 5)); box(I, -7.1, 2.3, -.1, 7.1, 2.6, 4.1, (1, .7, .3), LAMP); box(I, -1.2, 2.6, 0, 1.2, 13, 1.2, W, SIGN)
    with record("roofsign"): [bar((x, 0, 0), (x, 7, 0), .25, .25, DK) for x in (-9, -4.5, 0, 4.5, 9)]; [bar((x, 0, -3), (x, 5, 0), .2, .2, DK) for x in (-9, 0, 9)]; quad([(-10, 1.6, .1), (10, 1.6, .1), (10, 7, .1), (-10, 7, .1)], (0, 0, 1), [(0, 1), (1, 1), (1, 0), (0, 0)], (20, 5.4), (1, 1, 1, SIGN / 255), 3); quad([(-10, 1.6, 0), (10, 1.6, 0), (10, 7, 0), (-10, 7, 0)], (0, 0, -1), [(0, 0)] * 4, (1, 1), (.04, .04, .04, 0), 3)
    with record("billboard"): [bar((x, 0, -.3), (x, 8, -.3), .3, .3, DK) for x in (-5, 0, 5)]; box(I, -7, 2.6, -.25, 7, 8.6, 0, DK); quad([(-6.8, 2.8, .03), (6.8, 2.8, .03), (6.8, 8.4, .03), (-6.8, 8.4, .03)], (0, 0, 1), [(0, 1), (1, 1), (1, 0), (0, 0)], (13.6, 5.6), (1, 1, 1, SIGN / 255), 3)
    with record("screen"): box(I, -.5, 0, -.5, .5, 1, 0, DK, skip=(2,)); quad([(-.5, 0, .0), (.5, 0, .0), (.5, 1, .0), (-.5, 1, .0)], (0, 0, 1), [(0, 1), (1, 1), (1, 0), (0, 0)], (1, 1), (1, 1, 1, SIGN / 255), 3)
    with record("lamp"): tube(I, 0, 0, 0, 1, .16, .13, DK, n=6); tube(I, 0, 0, 1, 9, .09, .06, DK, n=5, top=False); bar((0, 8.9, 0), (0, 9.4, 2.4), .09, .09, DK); box(I, -.16, 9.3, 1.9, .16, 9.45, 2.7, DK); box(I, -.12, 9.27, 1.95, .12, 9.3, 2.65, (1, .72, .42), LAMP, skip=(0, 1, 2, 3, 4))
    with record("signal"): tube(I, 0, 0, 0, 6.4, .12, .09, DK, n=6); bar((0, 6.1, 0), (0, 6.4, 7.0), .1, .1, DK); [box(I, -.18, 5.2, z - .18, .18, 6.25, z + .18, (.30, .22, .02), PAINT) for z in (4.2, 6.8)]
    with record("container"): box(I, -6.1, 0, -1.22, 6.1, 2.6, 1.22, W, BODY)
    with record("carpark"):
        for z in (-12, -5.2, 5.2, 12):
            for i in range(9):
                if (i * 7 + int(z)) % 4: x = -13 + i * 3.1; k = ((i * 37 + int(z) * 11) % 97) / 97; box(I, x - .9, .3, z - 2.2, x + .9, .95, z + 2.2, (.02 + .5 * k, .05 + .4 * abs(k - .4), .06 + .4 * k * k), PAINT, skip=(5,)); box(I, x - .75, .95, z - 1.4, x + .75, 1.5, z + 1.0, GLASS, GLASSY, skip=(5,))
    with record("helipad"): tube(I, 0, 0, 0, .35, 9, 9, (.10, .10, .10), DECK, 16); [box(I, a, .35, b, c, .37, d, (.75, .75, .72), PAINT) for a, b, c, d in ((-2.6, -3.2, -1.8, 3.2), (1.8, -3.2, 2.6, 3.2), (-1.8, -.4, 1.8, .4))]
    with record("crane"):      # container crane, rails along x, boom out over +z
        c = (.05, .13, .30); Y = 38
        for x in (-12, 12):
            for z in (-14, 14): bar((x, 0, z), (x * .8, Y, z), 1.5, 1.5, c)
            bar((x * .8, Y, -30), (x * .5, Y, 62), 1.6, 2.4, c); bar((x, 12, -14), (x, 12, 14), 1.1, 1.4, c); bar((x, 0, 14), (x * .8, Y, -14), .8, .8, c); bar((x * .8, Y, 14), (0, Y + 24, 6), 1.1, 1.1, c); bar((x * .5, Y, 60), (0, Y + 24, 6), .35, .35, c); bar((x * .8, Y, -28), (0, Y + 24, 6), .35, .35, c)
        for z in (-14, 14): bar((-12, 6, z), (12, 6, z), 1.3, 1.6, c); bar((-10, Y, z), (10, Y, z), 1.2, 1.6, c)
        for z in range(-28, 62, 9): bar((-8.5, Y, z), (8.5, Y, z), .6, .8, c)
        box(I, -4, Y + 1, -24, 4, Y + 6, -10, (.62, .62, .58)); box(I, -2, Y - 5, 26, 2, Y - 1.5, 30, (.62, .62, .58)); [bar((x, Y - 5, 28 + z), (x, 16, 28 + z), .12, .12, DK) for x in (-1, 1) for z in (-1, 1)]; box(I, -6.1, 13.4, 26.8, 6.1, 16, 29.2, W, BODY)
    hull = lambda L, B, H, c, bow=.22, red=(.20, .03, .02): _hull(L, B, H, c, bow, red)
    with record("boxship"):
        hull(230, 32, 17, (.03, .05, .09)); [box(I, x - 6, 17, z - 1.25, x + 6, 17 + 2.6 * h, z + 1.25, col_, PAINT, skip=(5,)) for i, x in enumerate(range(-52, 92, 13)) for j, z in enumerate((-13.8, -11, -8.2, -5.4, -2.6, .2, 3, 5.8, 8.6, 11.4)) for h in [2 + (i * 3 + j * 5) % 5] for col_ in [((.28, .05, .03), (.03, .09, .20), (.30, .30, .28), (.05, .16, .10), (.35, .14, .03), (.08, .08, .09))[(i * 5 + j * 3) % 6]]]; box(I, -98, 17, -14, -80, 46, 14, (.72, .71, .67)); box(I, -80, 40, -16, -79.6, 44, 16, GLASS, GLASSY); box(I, -99, 43, -17, -79, 45, 17, (.72, .71, .67)); tube(I, -104, 0, 17, 44, 3.5, 3, (.05, .14, .24), n=10); tube(I, -88, 0, 46, 58, .4, .2, W, n=5); [box(I, -98 + .0, y, -14.1, -80, y + 1.1, 14.1, (.9, .7, .4), LAMP, skip=(4, 5)) for y in (22, 27, 32, 37)]
    with record("liner"):
        hull(245, 30, 16, (.02, .03, .05), .3); [box(I, -100 + 6 * i, 16 + 3 * i, -14.4 + .5 * i, 78 - 9 * i, 19 + 3 * i, 14.4 - .5 * i, (.80, .79, .75), PAINT) for i in range(6)]; [box(I, -100 + 6 * i + .5, 17 + 3 * i, -14.5 + .5 * i, 77 - 9 * i, 18.1 + 3 * i, 14.5 - .5 * i, (.95, .75, .45), LAMP, skip=(4, 5)) for i in range(6)]
        for x in (-45, -8): tube(I, x, 0, 34, 52, 5.5, 5, (.40, .20, .03), n=14); tube(I, x, 0, 49, 52, 5.2, 5.2, DK, n=14)
        tube(I, 48, 0, 34, 58, .5, .2, W, n=5); [box(I, x - 4, 25, z - 1.2, x + 4, 27.5, z + 1.2, (.8, .35, .05), PAINT) for x in range(-70, 40, 14) for z in (-14.8, 14.8)]
    with record("ferry"):
        P = lambda s: [(-34, 0, -5), (34, 0, -5), (34, 0, 5), (-34, 0, 5), (-42, 5, -9.5), (42, 5, -9.5), (42, 5, 9.5), (-42, 5, 9.5)]; hexa(P(0), (.33, .10, .02)); box(I, -36, 5, -9, 36, 9, 9, (.52, .19, .03)); box(I, -35.8, 6.4, -9.1, 35.8, 8, 9.1, (.95, .75, .45), LAMP, skip=(4, 5)); box(I, -30, 9, -8, 30, 12.6, 8, (.52, .19, .03)); box(I, -29.8, 10.2, -8.1, 29.8, 11.8, 8.1, (.95, .75, .45), LAMP, skip=(4, 5)); [box(I, x - 2.5, 12.6, -2.5, x + 2.5, 15.6, 2.5, (.7, .68, .62)) for x in (-24, 24)]; [tube(I, x, 0, 12.6, 19, 1.4, 1.2, DK, n=8) for x in (-6, 6)]
    with record("tug"): hull(26, 8.5, 3.4, (.03, .06, .05), .3); box(I, -5, 3.4, -2.8, 5, 6.2, 2.8, (.45, .12, .04)); box(I, 0, 6.2, -2, 4, 8.8, 2, (.7, .68, .62)); box(I, .1, 7.1, -2.05, 4.05, 8.3, 2.05, GLASS, GLASSY, skip=(4, 5)); tube(I, -2.5, 0, 6.2, 10, .8, .7, DK, n=8)
    with record("barge"): hull(60, 13, 3.4, (.10, .07, .05), .08); box(I, -26, 3.4, -5.4, 24, 5.0, 5.4, (.20, .17, .13), CONCRETE)
    with record("yacht"): hull(16, 4.4, 2.2, (.72, .72, .70), .4); box(I, -4, 2.2, -1.5, 2.5, 3.9, 1.5, (.72, .72, .70)); box(I, -3.8, 2.9, -1.55, 2.9, 3.6, 1.55, GLASS, GLASSY, skip=(4, 5))
    with record("heli"):
        tube(Frame((0, 0, 0)), 0, 0, 0, 0, .1, .1, DK); hexa([(-2, .7, -.8), (2.6, .7, -.6), (2.6, .7, .6), (-2, .7, .8), (-2.2, 2.4, -.7), (1.6, 2.5, -.7), (1.6, 2.5, .7), (-2.2, 2.4, .7)], W, BODY); hexa([(1.5, .9, -.65), (3.4, .9, -.35), (3.4, .9, .35), (1.5, .9, .65), (1.5, 2.45, -.66), (2.3, 2.2, -.5), (2.3, 2.2, .5), (1.5, 2.45, .66)], GLASS, GLASSY); hexa([(-7.5, 1.7, -.15), (-2, 1.3, -.5), (-2, 1.3, .5), (-7.5, 1.7, .15), (-7.5, 2.0, -.15), (-2, 2.3, -.5), (-2, 2.3, .5), (-7.5, 2.0, .15)], W, BODY); box(I, -7.9, 1.6, -.08, -7.1, 3.3, .08, W, BODY); [bar((-1.8, .1, z), (2.2, .1, z), .1, .1, DK) for z in (-1, 1)]; [bar((x, .1, z), (x * .7, .8, z * .6), .08, .08, DK) for x in (-1, 1.4) for z in (-1, 1)]; tube(I, 0, 0, 2.4, 3.0, .15, .1, DK, n=5)
    with record("rotor"): box(I, -5.6, -.03, -.16, 5.6, .03, .16, DK); box(I, -.16, -.03, -5.6, .16, .03, 5.6, DK)
    with record("airship"):
        n, m = 14, 16; R = lambda t: 8.6 * math.sin(math.pi * t) ** .6 * (1 - .18 * t); X = lambda t: 34 - 68 * t
        for i in range(n):
            for j in range(m): a, b = 2 * math.pi * j / m, 2 * math.pi * (j + 1) / m; t, u = i / n, (i + 1) / n; q = [(X(t), R(t) * math.sin(a), R(t) * math.cos(a)), (X(t), R(t) * math.sin(b), R(t) * math.cos(b)), (X(u), R(u) * math.sin(b), R(u) * math.cos(b)), (X(u), R(u) * math.sin(a), R(u) * math.cos(a))]; c = (a + b) / 2; side_ = abs(math.cos(c)) > .72 and 3 < i < 10; quad([tuple(v) for v in q], ((t + u - .8) * -.35, math.sin(c), math.cos(c)), [((X(v[0]) if False else (24 - v[0]) / 44, .5 - v[1] / 12) if math.cos(c) > 0 else ((v[0] + 20) / 44, .5 - v[1] / 12)) for v in q], (44, 12), (.55, .56, .57, (SIGN if side_ else PAINT) / 255), 3)
        for a in (0, 1.5708, 3.1416, 4.712): c, s = math.cos(a), math.sin(a); hexa([(-34, c * 2 - s * .2, s * 2 + c * .2), (-22, c * 4 - s * .2, s * 4 + c * .2), (-22, c * 4 + s * .2, s * 4 - c * .2), (-34, c * 2 + s * .2, s * 2 - c * .2), (-34, c * 10 - s * .2, s * 10 + c * .2), (-28, c * 10 - s * .2, s * 10 + c * .2), (-28, c * 10 + s * .2, s * 10 - c * .2), (-34, c * 10 + s * .2, s * 10 - c * .2)], (.30, .06, .04))
        box(I, -4, -10.6, -1.3, 7, -7.6, 1.3, (.55, .56, .57)); box(I, -3.8, -9.6, -1.35, 7.1, -8.5, 1.35, GLASS, GLASSY, skip=(4, 5))
def _hull(L, B, H, c, bow, red):
    x0, x1, b = -L / 2, L / 2, B / 2; m = x1 - L * bow
    for y0, y1, k, cc in ((-2, .8, .97, red), (.8, H, 1.0, c)):
        P = [(x0, -b), (m, -b), (x1 - L * bow * .25, -b * .55), (x1, 0), (x1 - L * bow * .25, b * .55), (m, b), (x0, b)]; Q = lambda y, s: [((p[0] if p[0] < m + .1 else p[0] - (H - y) / max(H, 1) * L * .035), y, p[1] * s) for p in P]; A, D = Q(y0, k), Q(y1, 1.0)
        for i in range(7):
            j = (i + 1) % 7; e = (P[i][0] + P[j][0]) / 2 - 0, (P[i][1] + P[j][1]) / 2; q = pface([A[i], A[j], D[j], D[i]], cc, PAINT, 3)
            if q: n = np.array(q[1]); quad(q[0], tuple(n if n[0] * e[0] / L + n[2] * e[1] / B > 0 else -n), q[2], q[3], q[4], 3)
    D = [(p[0], H, p[1]) for p in P]; d = (.13, .07, .05); [quad([D[0], D[i], D[i + 1], D[min(i + 2, 6)]], (0, 1, 0), [(0, 0)] * 4, (1, 1), (*d, PAINT / 255), 3) for i in (1, 3, 5)]
