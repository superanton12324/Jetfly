# Small things that are placed in numbers.
from base import *


def street_lamp():
    m = Model("street_lamp"); m.grid = 99
    m.cyl((0, -1, 0), (0, 5.2, 0), .08, .05, 7, DARK); m.beam((0, 5.1, 0), (.9, 5.3, 0), .06, .06, DARK); m.box((.6, 5.12, -.12), (1.2, 5.24, .12), DARK, omit="b"); m.quad([(.62, 5.12, .11), (.62, 5.12, -.11), (1.18, 5.12, -.11), (1.18, 5.12, .11)], WARM)
    return m


def goal():
    m = Model("goal"); m.grid = 99; w = mat(PAINT, "e0dfda")
    for x in (-3.66, 3.66):
        m.beam((x, 0, 0), (x, 2.5, 0), .13, .13, w); m.beam((x, 2.45, 0), (x, 0, 1.9), .06, .06, w)
    m.beam((-3.7, 2.45, 0), (3.7, 2.45, 0), .13, .13, w); m.beam((-3.7, .05, 1.9), (3.7, .05, 1.9), .06, .06, w)
    return m


def marker():
    """Orange board beside the speed track."""
    m = Model("marker"); m.grid = 99; o = mat(PAINT, "c8602a")
    for x in (-1.3, 1.3):
        m.beam((x, -1, 0), (x, 3.4, 0), .1, .1, DARK)
    m.box((-1.6, 1.4, -.05), (1.6, 3.4, .05), o, omit=""); m.box((-1.61, 2.2, -.06), (1.61, 2.6, .06), mat(PAINT, "e8e4d8"), omit="tb")
    return m


def record_car():
    """Long jet car for the speed track."""
    m = Model("record_car"); m.grid = 99; c = mat(PAINT, "c9cbc8"); b = mat(PAINT, "2b5a7a")
    rows = [[V((rx * math.cos(a), y + ry * math.sin(a), z)) for a in [-math.tau * i / 12 for i in range(13)]] for z, y, rx, ry in ((-7.5, .7, .03, .03), (-5, .8, .4, .35), (-1.5, .95, .6, .6), (3, 1.0, .62, .62), (6, 1.0, .5, .5))]
    m.loft(rows, c); m.quad([(.5 * math.cos(a), 1 + .5 * math.sin(a), 6) for a in (0, 1.57, 3.14, 4.71)], DARK)
    m.box((-.05, 1.5, 3.6), (.05, 3.4, 5.8), b, omit=""); m.box((-1.7, .5, 3.2), (1.7, .7, 5.0), b, omit="")
    for x in (-1.6, 1.4):
        m.cyl((x, .5, 4.2), (x + .2, .5, 4.2), .5, .5, 14, STEEL, cap0=True)
    m.box((-.32, 1.3, -2.6), (.32, 1.75, -.8), DARK, .15)
    return m


def cow():
    m = Model("cow"); m.grid = 99; c = mat(PLASTER, "6b4632")
    m.box((-.32, .7, -.9), (.32, 1.4, .8), c, .12, omit=""); m.box((-.18, 1.1, -1.5), (.18, 1.5, -.85), c, .08, omit="")
    for x in (-.24, .24):
        for z in (-.7, .6):
            m.beam((x, 0, z), (x, .8, z), .13, .13, c)
    return m


ALL = {"street_lamp": street_lamp, "goal": goal, "marker": marker, "record_car": record_car, "cow": cow}


def jetty_s():
    """Short plank bridge from the walkway to a hut, along x."""
    m = Model("jetty_s"); m.grid = 99
    m.box((-4.5, 2.65, -.6), (4.5, 2.88, .6), mat(PLANK, "a08a6c"), omit="")
    return m


ALL["jetty_s"] = jetty_s
