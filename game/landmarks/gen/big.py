# Bridges, dam, towers, turbines, ships, trains. Sizes of bridges come from placement.json (ground profile under the deck).
import json
import os
from base import *
import houses

HERE = os.path.dirname(os.path.abspath(__file__))
SITES = json.load(open(os.path.join(HERE, "..", "placement.json")))["sites"]


def ground(site):
    """Lowest and highest ground relative to the deck at x metres from the middle."""
    p = SITES[site]["profile"]
    def f(x, k=1):
        t = (x - p[0][0]) / 5.0; i = max(0, min(len(p) - 2, int(t))); u = max(0, min(1, t - i))
        return p[i][k] * (1 - u) + p[i + 1][k] * u
    return f


def suspension(name, site, width, tower_at, tower_h, paint, lat=False, hang=12.0):
    """Deck along x at y = 0. Towers and cables; wires become thin lines in the game (extra.wires)."""
    m = Model(name); m.grid = 14
    L = SITES[site]["length"]; g = ground(site); m.floor = lambda x: min(g(x), 0); h2 = L / 2 + 14; wz = width / 2
    tx = L * tower_at; road = mat(ROAD, "4a4a4c") if not lat else mat(PLANK, "80705c")
    d = 2.6 if not lat else 1.6
    # stiff deck: tapering box or open truss
    if not lat:
        for a, b in ((-h2, 0), (0, h2)):
            m.quad([(a, -.02, wz), (b, -.02, wz), (b, -.02, -wz), (a, -.02, -wz)], road)
            for k in (1, -1):
                q = [(a, -1.0, k * wz), (b, -1.0, k * wz), (b, .25, k * wz), (a, .25, k * wz)]; m.quad(q if k > 0 else q[::-1], paint)
                q = [(a, -d, k * wz * .55), (b, -d, k * wz * .55), (b, -1, k * wz), (a, -1, k * wz)]; m.quad(q if k > 0 else q[::-1], paint)
            m.quad([(a, -d, -wz * .55), (b, -d, -wz * .55), (b, -d, wz * .55), (a, -d, wz * .55)], paint)
        m.detail = True
        x = -h2
        while x < h2 - 1:
            for k in (1, -1):
                m.beam((x, .2, k * (wz - .3)), (x, 1.3, k * (wz - .3)), .12, .12, paint)
            x += 4
        for k in (1, -1):
            for y in (.7, 1.25):
                m.beam((-h2, y, k * (wz - .3)), (h2, y, k * (wz - .3)), .1, .1, paint)
        for z in (-.12, .12):
            m.quad([(-h2, .02, z + .07), (h2, .02, z + .07), (h2, .02, z - .07), (-h2, .02, z - .07)], mat(ROAD, "c9c4b0"))
        m.detail = False
    else:
        m.box((-h2, -.3, -wz), (h2, 0, wz), road, omit="", grid=16)
        for k in (1, -1):
            for y in (-1.6, 1.15):
                m.beam((-h2, y, k * wz), (h2, y, k * wz), .28, .28, paint)
        m.detail = True
        n = int(2 * h2 / 5); s = 2 * h2 / n
        for i in range(n):
            x = -h2 + i * s
            for k in (1, -1):
                m.beam((x, -1.6, k * wz), (x, 1.15, k * wz), .16, .16, paint); m.beam((x, -1.6 if i % 2 else 1.15, k * wz), (x + s, 1.15 if i % 2 else -1.6, k * wz), .14, .14, paint)
            m.beam((x, -1.6, -wz), (x, -1.6, wz), .18, .18, paint)
        m.detail = False
    n = int(2 * h2 / 60) + 1
    for i in range(n):
        a = -h2 + 2 * h2 * i / n; b = -h2 + 2 * h2 * (i + 1) / n
        m.solid((a, -d, -wz), (b, .6, wz))
    wires = []; cz = wz + (.4 if not lat else .3)
    for k in (-1, 1):
        x = k * tx; foot = min(g(x), g(x - 6), g(x + 6)) - 12
        w = 5.0 if not lat else 2.6
        water = 0.0 - SITES[site]["deck"] if not lat else -9e9
        if foot < water - 2:
            m.cyl((x, max(foot, water - 30), 0), (x, water + 5, 0), wz + 9, wz + 7, 24, mat(DAM, "98958d")); m.solid((x - 12, water - 20, -wz - 6), (x + 12, water + 5, wz + 6)); foot = water + 4
        for s in (-1, 1):
            z = s * (cz + w * .2)
            if lat:
                lattice(m, (x, foot, z), (x, tower_h, z * .92), 3.6, 1.7, max(6, int((tower_h - foot) / 5)), paint, .26)
                m.box((x - 3, foot - 6, z - 3), (x + 3, foot + 6, z + 3), GRANITE)
            else:
                a, b = V((x, foot, z * 1.18)), V((x, tower_h, z))
                rows = []
                for p, r in ((a, 1.35), (V((x, -d, z * 1.05)), 1.1), (b, .8)):
                    rows.append([p + V((sx * w * .5 * r, 0, sz * w * .36 * r)) for sx, sz in ((1, 1), (1, -1), (-1, -1), (-1, 1), (1, 1))])
                m.loft(rows, mat(DAM, "b9b5aa"), smooth=False)
                m.box((x - 2.4, tower_h, z - 2), (x + 2.4, tower_h + 1.2, z + 2), mat(DAM, "a9a59b")); m.obstruction((x, tower_h + 1.2, z))
            m.solid((x - w / 2, foot, z - w / 2), (x + w / 2, tower_h, z + w / 2))
        bars = [tower_h - 3, tower_h * .45] if not lat else [tower_h - 1.5, tower_h * .5]
        for y in bars + [-d - 3]:
            if lat:
                for dy in (0, 3):
                    m.beam((x, y - dy, -cz), (x, y - dy, cz), .4, .4, paint)
                m.beam((x, y, -cz), (x, y - 3, cz), .3, .3, paint); m.beam((x, y - 3, -cz), (x, y, cz), .3, .3, paint)
            else:
                m.box((x - 1.7, y - 2.4, -cz), (x + 1.7, y + 1.2, cz), mat(DAM, "b0aca1"), omit="nf")
    # cables: parabola between the towers, straight to the anchors
    low = 3.0
    def cab(x):
        if abs(x) <= tx:
            return low + (tower_h - low) * (x / tx) ** 2
        return max(.3, tower_h * (1 - (abs(x) - tx) / (h2 - tx)))
    r = .42 if not lat else .16
    for z in (-cz, cz):
        xs = [-h2 + 2 * h2 * i / 64 for i in range(65)]
        xs = sorted(xs + [-tx, tx])
        for a, b in zip(xs, xs[1:]):
            if b - a > .1:
                m.beam((a, cab(a), z), (b, cab(b), z), r * 1.6, r * 1.6, paint)
        x = -h2 + hang
        while x < h2 - 2:
            if min(abs(x - tx), abs(x + tx)) > 3 and cab(x) > 1.6:
                wires.append([x, 0, z, x, round(cab(x), 2), z, .06])
            x += hang
    for k in (-1, 1):
        x = k * h2
        m.box((min(x, x + k * 16), -14, -wz - 3), (max(x, x + k * 16), .1, wz + 3), mat(DAM, "9a978f") if not lat else GRANITE, top=road)
        m.solid((min(x, x + k * 16), -14, -wz - 3), (max(x, x + k * 16), .1, wz + 3))
    if not lat:
        m.detail = True
        x = -h2 + 10
        while x < h2:
            for k in (1, -1):
                m.beam((x, 0, k * (wz - .8)), (x, 9, k * (wz - .8)), .16, .16, STEEL); m.beam((x, 9, k * (wz - .8)), (x, 9.2, k * (wz - 3)), .12, .12, STEEL)
                m.box((x - .15, 9.0, min(k * (wz - 3.6), k * (wz - 2.6))), (x + .15, 9.14, max(k * (wz - 3.6), k * (wz - 2.6))), WARM, omit="t")
            x += 40
        m.detail = False
    m.extra["wires"] = wires
    return m


def viaduct():
    m = Model("viaduct"); m.grid = 8
    L = SITES["viaduct"]["length"]; g = ground("viaduct"); m.floor = lambda x: min(g(x), 0); wz = 2.6; st = mat(STONE, "a29a8b")
    n = max(5, round(L / 26)); s = L / n; pier = 4.6; spans = []
    for i in range(n):
        a = -L / 2 + i * s + pier / 2; b = a + s - pier
        if min(g(a), g(b), g((a + b) / 2)) < -(s - pier) / 2 - 4:
            spans.append((a, b, -3.2 - (b - a) / 2, -3.2))
    base = lambda x: g(x) - 6
    arch_wall(m, -L / 2 - 12, L / 2 + 12, -wz, wz, base, -.6, spans, st, 12, mat(STONE, "8f887b"))
    for a, b, sp, cr in spans:
        for x in (a - pier / 2,):
            lo = base(x)
            if sp - lo > 30:      # tall piers get wider steps and a tie arch look
                m.box((x - pier / 2 - .5, lo, -wz - .7), (x + pier / 2 + .5, lo + (sp - lo) * .45, wz + .7), st, omit="b")
            m.box((x - pier / 2 - .3, sp - .5, -wz - .3), (x + pier / 2 + .3, sp + .3, wz + .3), st, omit="")
            m.solid((x - pier / 2, lo, -wz), (x + pier / 2, sp, wz))
    m.box((-L / 2 - 12, -.6, -wz - .35), (L / 2 + 12, -.1, wz + .35), st, omit="", grid=12, top=mat(GRAVEL, "77716a"))
    for k in (-1, 1):
        m.box((-L / 2 - 12, -.1, k * wz + (0 if k > 0 else -.35)), (L / 2 + 12, .95, k * wz + (.35 if k > 0 else 0)), st, grid=12)
    m.solid((-L / 2 - 12, -4, -wz), (L / 2 + 12, .9, wz))
    for z in (-.72, .72):
        m.box((-L / 2 - 12, -.1, z - .05), (L / 2 + 12, .12, z + .05), mat(PAINT, "6d5a4c"))
    m.detail = True
    for i in range(int((L + 24) / 1.4)):
        x = -L / 2 - 12 + i * 1.4
        m.box((x, -.1, -1.25), (x + .28, .0, 1.25), mat(PLANK, "4d4038"), omit="blr")
    m.detail = False
    for k in (-1, 1):       # tunnel mouths in the mountain
        x = k * (L / 2 + 12); a, b = min(x, x + k * 5), max(x, x + k * 5)
        m.box((a, -10, -7), (b, 9.5, -2.7), st, omit="b"); m.box((a, -10, 2.7), (b, 9.5, 7), st, omit="b"); m.box((a, 6.2, -2.7), (b, 9.5, 2.7), st, omit="nf")
        m.box((a - .3, 9.5, -7.4), (b + .3, 10.2, 7.4), st)
        m.quad([(x + k * 4.8, -.5, -2.7 * k), (x + k * 4.8, -.5, 2.7 * k), (x + k * 4.8, 6.3, 2.7 * k), (x + k * 4.8, 6.3, -2.7 * k)][::-1], mat(PAINT, "060606"))
        m.solid((a, -10, -7), (b, 10, 7))
    return m


def dam():
    """Curved concrete dam; water stands on the +z or -z side as given by 'up'."""
    m = Model("dam"); m.grid = 9
    s = SITES["dam"]; L = s["length"]; g = ground("dam"); m.floor = lambda x: min(g(x), 0); c = mat(DAM, "aaa79e"); up = s.get("up", -1)
    n = 28; sag = L * .09
    def cz(x): return up * sag * (1 - (2 * x / (L + 40)) ** 2)
    xs = [-(L / 2 + 20) + (L + 40) * i / n for i in range(n + 1)]
    H = lambda x: min(g(x), g(x - 5), g(x + 5)) - 14
    dn = -up
    def side(offs, flip):
        rows = [[V((x, y if y > -1e8 else H(x), cz(x) + dn * o)) for x in xs] for y, o in offs]
        m.loft(rows, c, flip=flip)
    side([(-1e9, 16), (-14, 8.5), (-5, 5.2), (0, 4.4)], up > 0)
    side([(-1e9, -3), (0, -3)], up < 0)
    for a, b in zip(xs, xs[1:]):
        q = [(a, 0, cz(a) + dn * 4.4), (b, 0, cz(b) + dn * 4.4), (b, 0, cz(b) - dn * 3), (a, 0, cz(a) - dn * 3)]
        m.quad(q if dn > 0 else q[::-1], mat(ROAD, "77746e"))
        for o in (4.4, -3):
            for w in (0,):
                m.beam((a, .5, cz(a) + dn * o), (b, .5, cz(b) + dn * o), .45, 1.1, c)
        zm = (cz(a) + cz(b)) / 2 + dn * 4
        m.solid((a - .5, H((a + b) / 2), min(zm - 9, zm + 7)), (b + .5, 1, max(zm - 9, zm + 7)))
    for i in range(3, n - 2, 3):          # buttress ribs with intake towers
        x = xs[i]; z = cz(x)
        if g(x) > -10:
            continue
        rows = [[V((x + sx * 1.1, y if y > -1e8 else H(x), z + dn * (o + sz))) for sx, sz in ((-1, -2), (-1, 1.6), (1, 1.6), (1, -2))] for y, o in ((-1e9, 17), (-14, 9.6), (-5, 6.0), (0, 5))]
        m.loft(rows, c, flip=dn < 0, smooth=False)
    for x in (-14, 14):
        z = cz(x) - dn * 5
        m.box((x - 2.6, -26, min(z, z - dn * 5)), (x + 2.6, 3.4, max(z, z - dn * 5)), c, omit="b"); m.box((x - 3, 3.4, min(z, z - dn * 5) - .4), (x + 3, 6.6, max(z, z - dn * 5) + .4), mat(PLASTER, "c9c4b6"), top=mat(SLATE, "4c5054"))
    # spillway: white water down the face in the middle
    m.extra["spill"] = [round(cz(0) + dn * 4.6, 1), round(H(0) + 14, 1), dn]
    return m


def stone_bridge():
    m = Model("stone_bridge"); m.grid = 7
    s = SITES["stone_bridge"]; L = s["length"]; g = ground("stone_bridge"); m.floor = lambda x: min(g(x), 0); st = mat(STONE, "a79c86"); wz = 3.6
    c = -(s["deck"] - s["floor"]); n = max(3, 2 * round(L / 40) + 1); sp = L / n; pier = 3.2; spans = []
    for i in range(n):
        a = -L / 2 + i * sp + pier / 2; b = a + sp - pier
        if g((a + b) / 2) < -4.5:
            spans.append((a, b, max(c + .6, -8.5), -1.3))
    arch_wall(m, -L / 2 - 14, L / 2 + 14, -wz, wz, lambda x: min(g(x), c) - 6, 0, spans, st, 14)
    for k in (-1, 1):
        z = k * wz
        m.box((-L / 2 - 14, 0, min(z, z - k * .5)), (L / 2 + 14, 1.05, max(z, z - k * .5)), st, grid=10); m.box((-L / 2 - 14, -.35, min(z, z + k * .22)), (L / 2 + 14, 0, max(z, z + k * .22)), st, grid=12, omit="")
    m.quad([(-L / 2 - 14, .02, wz), (L / 2 + 14, .02, wz), (L / 2 + 14, .02, -wz), (-L / 2 - 14, .02, -wz)], mat(ROAD, "7e776b"), grid=10)
    for a, b, lo, cr in spans:           # cutwaters
        x = a - pier / 2
        if x < -L / 2 + 1:
            continue
        for k in (1, -1):
            q = [V((x - pier / 2, 0, k * wz)), V((x, 0, k * (wz + 2.4))), V((x + pier / 2, 0, k * wz))]
            for u, v in ((q[0], q[1]), (q[1], q[2])):
                f = [u + Y * (c - 6), v + Y * (c - 6), v + Y * (c + 3.4), u + Y * (c + 3.4)]; m.quad(f if k > 0 else f[::-1], st)
            t = [q[0] + Y * (c + 3.4), q[1] + Y * (c + 3.4), V((x, c + 5.2, k * wz))]; t2 = [q[1] + Y * (c + 3.4), q[2] + Y * (c + 3.4), V((x, c + 5.2, k * wz))]
            m.quad(t if k > 0 else t[::-1], st); m.quad(t2 if k > 0 else t2[::-1], st)
        m.solid((x - pier / 2, c - 6, -wz), (x + pier / 2, 0, wz))
    m.solid((-L / 2 - 14, -1.3, -wz), (L / 2 + 14, 1, wz))
    return m


def covered_bridge():
    m = Model("covered_bridge"); m.grid = 6
    s = SITES["covered_bridge"]; L = s["length"] + 6; g = ground("covered_bridge"); m.floor = lambda x: min(g(x), 0); red = mat(PLANK, "83342a"); wd = mat(PLANK, "6b5038")
    m.xf = Matrix.Rotation(math.pi / 2, 4, "Y")       # build along z, turn to x
    m.box((-2.8, -.7, -L / 2), (2.8, 0, L / 2), wd, omit="")
    for k in (0, 1):
        o, t, ln = sides(5.4, L)[k]
        ops = [(ln * (i + .5) / 6 - 1.3, 2.0, ln * (i + .5) / 6 + 1.3, 3.0) for i in range(6)]
        m.wall(o, t, ln, 3.9, ops, red); m.wall(V((-o.x * .93, 0, -o.z)) , t, ln, 3.9, ops, wd)
    for z, k in ((L / 2, 1), (-L / 2, -1)):
        for a, b in ((-2.7, -2.0), (2.0, 2.7)):
            q = [(a * k, 0, z), (b * k, 0, z), (b * k, 3.9, z), (a * k, 3.9, z)]; m.quad(q if k > 0 else [q[0], q[1], q[2], q[3]], red)
        m.quad([(-2.7 * k, 3.2, z), (2.7 * k, 3.2, z), (2.7 * k, 3.9, z), (-2.7 * k, 3.9, z)], TRIM); m.quad([(-2.7 * k, 3.9, z), (2.7 * k, 3.9, z), (0, 6.4, z)], red)
    roof(m, 5.4, L, 3.9, 2.5, mat(SLATE, "4f463e"), .7, .9)
    m.xf = None
    for k in (-1, 1):
        a = k * (L / 2 - 2.5)
        m.box((min(a, a + k * 9), min(g(a), g(a + k * 8)) - 5, -3.6), (max(a, a + k * 9), -.7, 3.6), GRANITE, omit="b", top=mat(ROAD, "7d6e58"))
        m.box((min(a + k * 2.5, a + k * 9), -.7, -3.6), (max(a + k * 2.5, a + k * 9), -.05, 3.6), GRANITE, omit="b", top=mat(ROAD, "7d6e58"))
    m.solid((-L / 2, -.7, -2.8), (L / 2, 6, 2.8))
    return m


def lighthouse():
    m = Model("lighthouse"); m.grid = 6
    wh = mat(PLASTER, "e4e0d6"); red = mat(PLASTER, "a03a2c"); n = 24
    m.cyl((0, -8, 0), (0, 1.2, 0), 6.4, 6, n, GRANITE)
    y = 1.2; rs = [4.2, 3.95, 3.7, 3.45, 3.2, 2.95]
    for i in range(5):
        m.cyl((0, y, 0), (0, y + 5.4, 0), rs[i], rs[i + 1], n, wh if i % 2 == 0 else red, cap1=False)
        a = i * 1.1; r = rs[i] - .1; p = V((math.cos(a) * r, y + 2.6, math.sin(a) * r)); t = V((math.sin(a), 0, -math.cos(a)))
        f = lambda u, v: p + t * u + Y * v + V((math.cos(a), 0, math.sin(a))) * .1
        m.quad([f(-.4, 0), f(.4, 0), f(.4, 1.3), f(-.4, 1.3)], (GLASS, (.3, .3, .8)), uv=[(0, 0), (.8, 0), (.8, 1.3), (0, 1.3)])
        y += 5.4
    m.cyl((0, y, 0), (0, y + .5, 0), 4.3, 4.3, n, DARK, cap0=True)
    m.rail([(4.2 * math.cos(math.tau * i / 12), y + .5, 4.2 * math.sin(math.tau * i / 12)) for i in range(12)], DARK, 1.1, 2, True)
    m.cyl((0, y + .5, 0), (0, y + 1.6, 0), 2.2, 2.2, n, wh, cap1=False)
    m.cyl((0, y + 1.6, 0), (0, y + 4.0, 0), 2.0, 2.0, 12, (GLASS, (.25, .3, .95)), cap1=False); m.cyl((0, y + 1.7, 0), (0, y + 3.6, 0), .7, .7, 12, WARM)
    m.cyl((0, y + 4.0, 0), (0, y + 5.6, 0), 2.5, .3, n, red, cap0=True); m.beam((0, y + 5.5, 0), (0, y + 7, 0), .12, .12, DARK)
    m.extra["lamp"] = [0, y + 2.7, 0]
    m.solid((-4, -8, -4), (4, y, 4)); m.solid((-2.2, y, -2.2), (2.2, y + 5.6, 2.2))
    m.xf = Matrix.Translation((12, 0, 6)); houses.house_at(m, 7.5, 12, 3, 3.4, wh, RED_TILE, bays=3, doorcol="37506a"); m.xf = None
    m.solid((8, -5, 0), (16, 5, 12))
    for a, b in (((-10, -10), (22, -10)), ((22, -10), (22, 16)), ((-10, 16), (22, 16)), ((-10, -10), (-10, 16))):
        m.box((min(a[0], b[0]) - .3, -5, min(a[1], b[1]) - .3), (max(a[0], b[0]) + .3, 1.0, max(a[1], b[1]) + .3), wh)
    return m


def turbine():
    m = Model("turbine"); m.grid = 12; w = mat(PLASTER, "d9dbd9")
    m.cyl((0, -4, 0), (0, .4, 0), 5, 4.4, 20, CONCRETE); m.cyl((0, .4, 0), (0, 92, 0), 2.3, 1.35, 20, w)
    m.box((-1.9, 91.6, -5.5), (1.9, 95.4, 6.5), w, .5); m.obstruction((0, 95.4, 4.5)); m.box((-.5, .4, 2.0), (.5, 2.8, 2.45), DARK)
    m.solid((-2.3, -4, -2.3), (2.3, 92, 2.3)); m.solid((-1.9, 91.6, -5.5), (1.9, 95.4, 6.5)); m.extra["hub"] = [0, 93.5, -7.2]
    return m


def rotor():
    """Three 46 m blades turning about z."""
    m = Model("rotor"); m.grid = 99; w = mat(PLASTER, "dfe0de")
    rows = [[V((r * math.cos(a), r * math.sin(a), z)) for a in [math.tau * i / 14 for i in range(15)]] for z, r in ((1.7, 1.5), (.2, 1.6), (-1.2, 1.1), (-1.9, .1))]
    m.loft(rows, w, flip=False)
    for b in range(3):
        R = Matrix.Rotation(math.tau * b / 3, 3, "Z"); rows = []
        for i in range(11):
            t = i / 10; y = 1.0 + 45.5 * t; c = .9 if i == 0 else 3.7 * (1 - t) ** .75 * min(1, .55 + t * 5) + .35; th = (.9 if i == 0 else c * (.26 - .12 * t)); tw = math.radians(20 * (1 - t) ** 2 + 2)
            prof = [(-.3, 0), (-.18, .5), (.15, .42), (.7, 0), (.15, -.42), (-.18, -.5), (-.3, 0)]
            rows.append([R @ V((c * u * math.cos(tw) - th * v * math.sin(tw), y, c * u * math.sin(tw) + th * v * math.cos(tw) - 1.5 * t * t)) for u, v in prof])
        m.loft(rows, w)
    return m


def observatory():
    m = Model("observatory"); m.grid = 6; wh = mat(PLASTER, "dedbd2"); al = mat(PAINT, "c9cdce")
    m.cyl((0, -30, 0), (0, 0, 0), 17, 15, 28, GRANITE, top=mat(ROAD, "8b8880"))
    m.cyl((0, 0, 0), (0, 9, 0), 8, 8, 28, wh, cap1=False); m.cyl((0, 9, 0), (0, 9.7, 0), 8.6, 8.6, 28, al, cap0=True)
    def dome(cx, cy, cz, r, slit, a0):
        n = 28; k = 9
        rows = [[V((cx + r * math.cos(b) * math.cos(a), cy + r * math.sin(b), cz - r * math.cos(b) * math.sin(a))) for a in [a0 + slit + (math.tau - 2 * slit) * i / n for i in range(n + 1)]] for b in [math.pi / 2 * j / k for j in range(k + 1)]]
        m.loft(rows, al)
        m.loft([[p * .97 + V((cx, cy, cz)) * .03 for p in r_] for r_ in rows], DARK, flip=True)
        for s in (slit, -slit):
            pts = [V((cx + r * 1.02 * math.cos(b) * math.cos(a0 + s), cy + r * 1.02 * math.sin(b), cz - r * 1.02 * math.cos(b) * math.sin(a0 + s))) for b in [math.pi / 2 * j / 8 for j in range(9)]]
            for p, q in zip(pts, pts[1:]):
                m.beam(p, q, .5, .5, wh)
    dome(0, 9.7, 0, 7.9, .17, 1.1)
    m.beam((0, 11, 0), (2.0, 15.4, -3.9), 2.2, 2.2, mat(PAINT, "d6d6d2"), caps=True)
    m.cyl((-14, -30, 9), (-14, 5, 9), 4.4, 4.4, 20, wh); dome(-14, 5, 9, 4.3, .2, 2.2)
    m.box((4, -14, 4), (18, 3.6, 13), wh, top=mat(ROAD, "77756f")); m.box((-13, -14, -3), (-7, 3.2, 3), wh, top=mat(ROAD, "77756f"))
    o, t = V((18, 0, 13)), -Z
    for i in range(3):
        f = m.frame_at(o, t); u = 1 + i * 2.8
        m.quad([f(u, 1, .03), f(u + 2, 1, .03), f(u + 2, 2.5, .03), f(u, 2.5, .03)], (GLASS, (.3, .3, i * .3)), uv=[(u, 1), (u + 2, 1), (u + 2, 2.5), (u, 2.5)], grid=99)
    m.rail([(14.5 * math.cos(math.tau * i / 20), 0, 14.5 * math.sin(math.tau * i / 20)) for i in range(20)], STEEL, 1.1, 2.5, True)
    m.beam((-6, 0, -12), (-6, 14, -12), .2, .2, STEEL); m.obstruction((-6, 14, -12))
    m.solid((-8, -30, -8), (8, 16, 8)); m.solid((-18, -30, 5), (-10, 9, 13)); m.solid((4, -14, 4), (18, 3.6, 13))
    return m


def lift_station():
    m = Model("lift_station"); m.grid = 6; c = mat(DAM, "a9a59b")
    m.box((-7, -16, -9), (7, 4.2, 9), c, omit="b"); m.box((-7.6, 4.2, -9.6), (7.6, 4.8, 9.6), mat(PLANK, "6b4a30")); m.box((-7, 4.8, 2), (7, 9, 9), mat(PLANK, "7b5636"), top=mat(SLATE, "4b4e52"))
    for x in (-6.6, 6.6):
        m.box((x - .4, 4.8, -9), (x + .4, 9, -8.2), WOOD)
    m.box((-8, 9, -10.5), (8, 9.5, 9.6), mat(SLATE, "4b4e52"), omit="")
    o, t = V((7, 0, 9)), -Z
    for i in range(5):
        f = m.frame_at(o, t); u = 1 + i * 3.3
        m.quad([f(u, 1.2, .03), f(u + 2.4, 1.2, .03), f(u + 2.4, 3.2, .03), f(u, 3.2, .03)], (GLASS, (.35, .32, i * .2)), uv=[(u, 1), (u + 2.4, 1), (u + 2.4, 3), (u, 3)], grid=99)
    for x in (-2.4, 2.4):
        m.cyl((x, 7.4, -4), (x, 7.7, -4), 1.5, 1.5, 16, mat(PAINT, "9a3b2c"), cap0=True)
    m.solid((-7, -16, -9), (7, 9.5, 9))
    return m


def pylon():
    """Lift mast, wires at y = 0, foot far below (cut by the ground)."""
    m = Model("pylon"); m.grid = 10
    m.cyl((0, -40, 0), (0, 0, 0), .75, .45, 12, ZINC); m.box((-3.0, -.3, -.3), (3.0, .2, .3), ZINC, omit="")
    for x in (-2.4, 2.4):
        m.box((x - .12, -.1, -1.6), (x + .12, .25, 1.6), DARK, omit="")
    return m


def cabin():
    m = Model("cabin"); m.grid = 99
    r = mat(PAINT, "a5392b")
    m.box((-1.7, -5.0, -2.6), (1.7, -4.1, 2.6), r, .1, omit=""); m.box((-1.65, -4.1, -2.5), (1.65, -2.75, 2.5), (GLASS, (.35, .2, .7)), omit="bt"); m.box((-1.7, -2.75, -2.6), (1.7, -2.5, 2.6), mat(PAINT, "d9d5cb"), .08, omit="")
    for x, z in ((-1.66, -2.52), (1.66, -2.52), (-1.66, 2.52), (1.66, 2.52), (1.66, 0), (-1.66, 0)):
        m.beam((x, -4.1, z), (x, -2.75, z), .14, .14, r)
    m.beam((0, -2.5, 0), (0, 0, 0), .2, .3, DARK); m.box((-.2, -.15, -1.3), (.2, .25, 1.3), DARK, omit="")
    return m


def chair():
    m = Model("chair"); m.grid = 99
    m.beam((0, 0, 0), (0, -2.6, 0), .07, .07, STEEL); m.box((-1.0, -2.75, -.3), (1.0, -2.6, .3), DARK, omit=""); m.box((-1.0, -2.6, .25), (1.0, -1.9, .33), DARK, omit=""); m.beam((-1, -1.85, 0), (1, -1.85, 0), .06, .06, STEEL)
    return m


def train(kind):
    m = Model("train_" + kind); m.grid = 99; red = mat(PAINT, "8e2a22"); cr = mat(PAINT, "d8cdb2"); gl = lambda s: (GLASS, (.16, .2, s))
    L = 15.0 if kind == "loco" else 18.0
    m.box((-1.4, 1.0, -L / 2), (1.4, 3.8, L / 2), red, .12, omit=""); m.box((-1.35, 3.8, -L / 2 + .3), (1.35, 4.1, L / 2 - .3), mat(PAINT, "6d6f70"), .1)
    for k, (o, t, ln) in enumerate(sides(2.8, L)):
        if k < 2:
            m.plate(o, t, (.2, 1.35, ln - .2, 1.6), cr, .015)
            n = 2 if kind == "loco" else 8
            for i in range(n):
                u = (ln - 2) * (i + .5) / n + 1 - .75; f = m.frame_at(o, t)
                m.quad([f(u, 2.3, .012), f(u + 1.5, 2.3, .012), f(u + 1.5, 3.3, .012), f(u, 3.3, .012)], gl(i * .13), uv=[(u, 1), (u + 1.5, 1), (u + 1.5, 2), (u, 2)])
        elif kind == "loco":
            f = m.frame_at(o, t); m.quad([f(.3, 2.4, .012), f(ln - .3, 2.4, .012), f(ln - .3, 3.4, .012), f(.3, 3.4, .012)], gl(.4))
            for u in (.4, ln - .7):
                m.quad([f(u, 1.5, .02), f(u + .3, 1.5, .02), f(u + .3, 1.8, .02), f(u, 1.8, .02)], (LAMP, (1, .92, .75)))
    m.box((-1.1, .35, -L / 2 + 1), (1.1, 1.0, L / 2 - 1), DARK)
    for z in (-L / 2 + 2, -L / 2 + 4.2, L / 2 - 4.2, L / 2 - 2):
        for x in (-.78, .66):
            m.cyl((x, .56, z), (x + .12, .56, z), .44, .44, 12, DARK, cap0=True)
    return m


ALL = {"fjord_bridge": lambda: suspension("fjord_bridge", "fjord_bridge", 17, .34, 74, mat(PAINT, "8f979a"), hang=14),
       "canyon_bridge": lambda: suspension("canyon_bridge", "canyon_bridge", 5.5, .40, 42, RUSTRED, True, 9),
       "viaduct": viaduct, "dam": dam, "stone_bridge": stone_bridge, "covered_bridge": covered_bridge, "lighthouse": lighthouse, "turbine": turbine, "rotor": rotor,
       "observatory": observatory, "lift_station": lift_station, "pylon": pylon, "cabin": cabin, "chair": chair, "train_loco": lambda: train("loco"), "train_car": lambda: train("car")}
