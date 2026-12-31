"""Builds the city into city/data/raw.bin (+ raw.json), which city/bake.gd turns into Godot meshes.
  python3.13 city/build/bake.py      then tools/gd script res://city/bake.gd      (both under a minute)"""
import os, sys, json, math, random, time
import numpy as np
import kit, towers, low, props, bridges
from kit import *
from plan import *
from styles import S as STYLES, ID
T0 = time.time(); here = os.path.dirname(os.path.abspath(__file__)); GAME = os.path.join(here, "..", ".."); OUT = GAME + "/world/base/city_raw/"; os.makedirs(OUT, exist_ok=True)
HM = np.memmap(GAME + "/world/maps/height.bin", "<f4", "r", shape=(4096, 4096))
def hmap(x, z): return float(HM[int((z + 16384) / 8), int((x + 16384) / 8)])
bridges.H = hmap; G = LEVEL
props.build(); print("models", len(record.models), sum(len(b[0]) // 12 for b in record.models.values()), "faces")

# ---------------------------------------------------------------- the street plan
AVX = [AX0 + AP * k for k in range(NA)]; STZ = [SZ0 + SP * j for j in range(NS)]
EAX = [-2834 + AP * k for k in range(7)]; ESZ = [11200 + SP * j for j in range(38)]
EAVE, ESTREET = 30.0, 19.0
DA, DB = (-5148.0, 12560.0), (-4290.0, 14080.0); DW = 19.0      # the long diagonal, half its width between the houses
_dl = math.hypot(DB[0] - DA[0], DB[1] - DA[1]); DN = ((DB[1] - DA[1]) / _dl, -(DB[0] - DA[0]) / _dl); DC = DN[0] * DA[0] + DN[1] * DA[1]
diag = lambda x, z: DN[0] * x + DN[1] * z - DC      # metres from the middle of the diagonal
BUILD = inset(ISLAND, 47.0); EBUILD = [(-2912, 11190), (-1990, 11190), (-1890, 11700), (-1735, 12050), (-1385, 12450), (-1385, 13700), (-1160, 14205), (-2912, 14205)]
MID, DOWN = (-4640, 12870, 640, 270), (-4470, 14040, 400, 270)
def tall(x, z):
    """Usual height of the towers in a place."""
    d = lambda c: ((x - c[0]) / c[2]) ** 2 + ((z - c[1]) / c[3]) ** 2
    t = 30 + 255 * math.exp(-d(MID) * 1.1) + 235 * math.exp(-d(DOWN) * 1.1); e = max(park_edge(x, z), 0); return max(t, 74 * math.exp(-e / 130)) if z < 12560 else t
def park_edge(x, z): return max(PARK[0] - x, x - PARK[2], PARK[1] - z, z - PARK[3])

blocks = {}
for i in range(-1, NA):
    for j in range(-1, NS):
        x0, x1 = (AVX[i] + AVE / 2 if i >= 0 else -5750), (AVX[i + 1] - AVE / 2 if i + 1 < NA else -3600); z0, z1 = STZ[j] + STREET / 2 if j >= 0 else 10480, STZ[j + 1] - STREET / 2 if j + 1 < NS else 14500
        if x1 > PARK[0] and x0 < PARK[2] and z1 > PARK[1] and z0 < PARK[3]: continue
        q = towers.clip_to(rect(x0, z0, x1, z1), BUILD)
        if q and area(ccw(q)) > 240: blocks[(i, j)] = q
def take(cells):
    """Joins blocks to one plot (the streets between them close)."""
    b = [bounds(blocks.pop(c)) for c in cells]; return rect(min(k[0] for k in b), min(k[1] for k in b), max(k[2] for k in b), max(k[3] for k in b))
count = {}
def make(f, *a):
    c = centre(a[0]); home(*c); count[f.__name__] = count.get(f.__name__, 0) + 1
    try: return f(*a)
    except (IndexError, ZeroDivisionError, ValueError) as e: count["failed " + f.__name__] = count.get("failed " + f.__name__, 0) + 1; return None

# ---------------------------------------------------------------- one-off places
R = random.Random(7); spots = {}
def landmark(name, x, y, z): spots[name] = [round(x, 1), round(y, 1), round(z, 1)]
def plumb_line(p):      # 452 m, the tallest: a stone-white pencil
    c = centre(p); a = (ID["marble_fins"], .5, .37); prism(inset(p, 2), G, G + 24, *a); parapet(inset(p, 2), G + 24, 1.2, *a); s = 17.0; y = G + 24; n = 7; h = (446 - 24) / n; q = rect(c[0] - s, c[1] - s, c[0] + s, c[1] + s)
    for i in range(n):
        prism(q, y, y + h - 7, *a); k = inset(q, 3); walls(k, y + h - 7, y + h, *a, kind=DARK); solid(q, y + h - 7, y + h); cap(q, y + h, *a, down=True, kind=TRIM); y += h
        for v in q: x, z = v[0] + math.copysign(1.1, c[0] - v[0]), v[1] + math.copysign(1.1, c[1] - v[1]); b = rect(x - 1.1, z - 1.1, x + 1.1, z + 1.1); walls(b, y - 7, y, *a, kind=TRIM)
    cap(q, y, *a); parapet(q, y, 6, *a, t=.6, s=0); towers.corners(q, y + 6, R); landmark("The Plumb Line", c[0], y + 6, c[1])
def tallow(p):      # the great stone tower of the middle town
    a = (ID["limestone"], .35, .61); y = towers.deco_crown(p, 372, R, a); c = centre(p); landmark("Tallow Tower", c[0], y, c[1])
def gatehouse(c0, c1):      # two towers with a bridge of floors over the avenue: 42 m wide and 96 m high underneath
    p, q = blocks.pop(c0), blocks.pop(c1); a = (ID["grid"], .3, .22); b0, b1 = bounds(p), bounds(q); A = rect(b0[2] - 46, b0[1], b0[2], b0[3]); B = rect(b1[0], b1[1], b1[0] + 46, b1[3]); H = 168
    for k in (A, B): prism(k, G, G + H, *a); parapet(k, G + H, 1.6, *a); towers.plant(k, G + H, R, a); towers.corners(k, G + H + 1, R)
    M = rect(b0[2], b0[1] + 4, b1[0], b0[3] - 4); walls(M, G + 102, G + H - 8, *a, blank=()); cap(M, G + H - 8, *a); cap(M, G + 102, *a, down=True, kind=NEON); solid(M, G + 102, G + H - 8); x = (b0[2] + b1[0]) / 2; z = centre(p)[1]; landmark("The Gate House", x, G + 50, z)
    for w, k in ((rect(b0[0], b0[1], b0[2] - 58, b0[3]), "WNS"), (rect(b1[0] + 58, b1[1], b1[2], b1[3]), "ENS")): make(towers.deco_steps, w, 84, R)
def station(p):      # Brasswick Central: stone front, great vaulted hall, twin clock towers
    a = (ID["civic"], .4, .3); b = bounds(p); w, d = b[2] - b[0], b[3] - b[1]; low.temple(rect(b[0], b[3] - d * .38, b[2], b[3]), "", R); H = rect(b[0] + 8, b[1] + 4, b[2] - 8, b[3] - d * .40); prism(H, G, G + 17, *a, roof=None); cx = (b[0] + b[2]) / 2; W_ = (H[2][0] - H[0][0]) / 2; n = 14
    for i in range(n):
        t, u = math.pi * i / n, math.pi * (i + 1) / n; f = lambda t: (cx - W_ * math.cos(t), G + 17 + W_ * .42 * math.sin(t)); (x0, y0), (x1, y1) = f(t), f(u); m = np.array((y0 - y1, x1 - x0)); m /= np.linalg.norm(m); quad([(x0, y0, H[0][1]), (x1, y1, H[0][1]), (x1, y1, H[2][1]), (x0, y0, H[2][1])], (m[0], m[1], 0), [(0, i * 5), (0, i * 5 + 5), (90, i * 5 + 5), (90, i * 5)], (90, 70), col(*a, DARK if i % 3 else GREEN), 0)
        for z, s in ((H[0][1], -1), (H[2][1], 1)): triangle([(cx, G + 17, z), (x0, y0, z), (x1, y1, z)], (0, 0, s), [(W_, 0), (x0 - cx + W_, y0 - G - 17), (x1 - cx + W_, y1 - G - 17)], (2 * W_, W_ * .42), col(*a, DARK), 0)
    solids.append((cx, G + 17 + W_ * .16, centre(H)[1], W_ * 1.5, W_ * .33, H[2][1] - H[0][1], 0)); heights.append((inset(H, W_ * .3), G + 17 + W_ * .3, G))
    for x in (b[0] + 11, b[2] - 11): t = rect(x - 7, b[3] - d * .40 - 7, x + 7, b[3] - d * .40 + 7); prism(t, G, G + 58, *a); ledge(t, G + 56, 2, 1.4, *a); taper(t, G + 58, scale(t, .06), G + 78, *a, kind=GREEN); glow(x, G + 50, b[3] - d * .4 + 8, 3, (1, .8, .5))
    landmark("Brasswick Central", cx, G + 40, (b[1] + b[3]) / 2)
def stadium(x, z):      # Tanners Park: an oval bowl with four light masts
    a = (ID["warehouse"], .4, .2); n = 40; ring = lambda k, y: [(x + 118 * k * math.cos(2 * math.pi * i / n), y, z + 92 * k * math.sin(2 * math.pi * i / n)) for i in range(n)]; prof = [(1.0, 0, WALL), (1.0, 30, METAL), (.80, 34, BLANK), (.80, 32, METAL), (.98, 28, TRIM), (.80, 17, TRIM), (.62, 6, TRIM), (.56, 1.2, TRIM)]
    home(x, z); O = [ring(k, G + y) for k, y, _ in prof]
    for r_ in range(len(prof) - 1):
        for i in range(n):
            j = (i + 1) % n; P = [O[r_][i], O[r_][j], O[r_ + 1][j], O[r_ + 1][i]]; m = np.cross(np.array(P[2]) - P[0], np.array(P[3]) - P[1]); l = np.linalg.norm(m)
            if l < 1e-6: continue
            m /= l; e = np.array((P[0][0] - x, 0, P[0][2] - z)); out = r_ == 0; want = m @ e > 0 if out else (m[1] > 0 if r_ in (1, 4, 5, 6) else m[1] < 0 if r_ == 3 else m @ e < 0); w = np.linalg.norm(np.array(P[1]) - P[0]); h = np.linalg.norm(np.array(P[3]) - P[0]); quad(P, tuple(m if want else -m), [(0, 0), (w, 0), (w, h), (0, h)], (w, h), col(*a, prof[r_][2]), 0)
    for i in range(0, n, 2): t = 2 * math.pi * (i + .5) / n; solids.append((x + 106 * math.cos(t), G + 16, z + 82 * math.sin(t), 26, 33, 26, 0.))
    heights.append((ngon(x, z, 118, 92, 24), G + 26, G)); f = Frame((x, 0, z)); box(f, -50, G + .3, -34, 50, G + .5, 34, (.045, .13, .025), PAINT, 0)
    for u in (-46, 0, 46): box(f, u - .3, G + .5, -31, u + .3, G + .55, 31, (.8, .8, .78), PAINT, 0)
    for u, v in ((-104, -78), (104, -78), (104, 78), (-104, 78)): tube(f, u, v, G, G + 62, 1.3, .8, (.4, .4, .4), STEEL, 8, 0, hard=True); box(f, u - 6, G + 58, v - 1, u + 6, G + 66, v + 1, (1, .95, .85), LAMP, 0); glow(x + u, G + 62, z + v, 7, (1, .95, .85)); towers.lamp(x + u, G + 68, z + v)
    landmark("Tanners Park", x, G + 30, z)
def ring():      # The Promise: a bronze ring on the harbour islet, open for a jet (inner radius 37 m)
    x, z, _ = ISLET; home(x, z); c = (.21, .30, .22); br = (.36, .20, .06); F = Frame((x, G, z)); q = ngon(x, z, 62, 62, 12, .26); prism(q, G, G + 5, ID["civic"], .5, .5); q = ngon(x, z, 48, 48, 12, .26); prism(q, G + 5, G + 10, ID["civic"], .5, .5); box(F, -26, 10, -9, 26, 18, 9, (.42, .38, .31), STONE, 0, True); box(F, -20, 18, -7, 20, 22, 7, (.42, .38, .31), STONE, 0, True); n = 40; R0, y0 = 42.0, 62.0
    for i in range(n):
        a, b = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        for k in range(8):
            s, t = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8; pt = lambda a, s: (x + (R0 + 4.6 * math.cos(s)) * math.cos(a), G + y0 + (R0 + 4.6 * math.cos(s)) * math.sin(a), z - 5.2 * math.sin(s)); m, o = (a + b) / 2, (s + t) / 2; quad([pt(a, s), pt(b, s), pt(b, t), pt(a, t)], (math.cos(o) * math.cos(m), math.cos(o) * math.sin(m), -math.sin(o)), [(0, 0), (7, 0), (7, 4), (0, 4)], (7, 4), (*(br if k % 2 else c), STEEL / 255), 10)
        P = [(x + r_ * math.cos(m), G + y0 + r_ * math.sin(m), z + d) for m in (a, b) for r_ in (R0 - 4.6, R0 + 4.6) for d in (-5, 5)]; hulls.append(P)
    for i in range(24): a = 2 * math.pi * i / 24; glow(x + 37 * math.cos(a), G + y0 + 37 * math.sin(a), z, .9, (1, .70, .32))
    tube(F, 0, 0, 22, 23, 5, 5, br, STEEL, 12, 0); glow(x, G + 64, z + 0, .01, (0, 0, 0)); towers.lamp(x, G + y0 + 48, z); landmark("The Promise", x, G + y0, z)
    for i in range(14): a = 2 * math.pi * i / 14; trees.append((x + 82 * math.cos(a), z + 82 * math.sin(a), 0))
def park_arch(x, z):      # stone arch at the foot of the great avenue
    F = Frame((x, G, z)); c = (.50, .46, .38); home(x, z)
    for s in (-1, 1): box(F, s * 8 if s > 0 else -15, 0, -5, 15 if s > 0 else -8, 20, 5, c, STONE, 0, True); [box(F, s * 11.5 - 2.2 + d, 0, -6.2, s * 11.5 - 1.0 + d, 17, -5, c, STONE, 0) for d in (-1.6, 3.4)]
    box(F, -15, 20, -5, 15, 27, 5, c, STONE, 0, True); box(F, -16, 26.5, -6, 16, 28, 6, c, STONE, 0); box(F, -15.8, 18.6, -5.8, 15.8, 20, 5.8, c, STONE, 0)
    for k in range(7): t = (k + .5) / 7; w = 8 * math.sqrt(1 - t * t); [box(F, (s * w if s > 0 else -8), 20 - 7 + 7 * k / 7, -4.9, (8 if s > 0 else -w), 20 - 7 + 7 * (k + 1) / 7, 4.9, c, STONE, 0) for s in (-1, 1)]
trees = []      # x, z, kind of place

used = []
plumb_line(blocks.pop((4, 25)))
def middle(c, w):      # the middle of a block for a tower, its ends stay for others
    p = blocks.pop(c); b = bounds(p); m = (b[0] + b[2]) / 2; blocks[(c, "w")] = rect(b[0], b[1], m - w / 2 - 1, b[3]); blocks[(c, "e")] = rect(m + w / 2 + 1, b[1], b[2], b[3]); return rect(m - w / 2, b[1], m + w / 2, b[3])
tallow(middle((4, 30), 76))
home(-4684, 13360); gatehouse((3, 34), (4, 34))
station(take([(5, 31), (5, 32)]))
for c, f, h in (((3, 27), towers.gothic, 236), ((5, 27), towers.obelisk, 338), ((2, 28), towers.pyramid, 246), ((6, 29), towers.braced, 300), ((4, 42), towers.obelisk, 392), ((3, 41), towers.pyramid, 288), ((5, 41), towers.deco_crown, 302), ((4, 44), towers.bundle, 268), ((2, 30), towers.twins, 262), ((5, 44), towers.hexneedle, 254), ((3, 44), towers.wedge, 236), ((3, 31), towers.twisted, 286), ((6, 26), towers.pencil, 330), ((3, 25), towers.pencil, 300), ((4, 27), towers.octagon, 280), ((5, 29), towers.deco_crown, 268)):
    if c not in blocks: print("no block", c); continue
    p = blocks.pop(c); q = [clip(p, *DN, DC - DW), clip(p, -DN[0], -DN[1], -DC - DW)]; q = max((k for k in q if k), key=lambda k: area(ccw(k)))
    b = bounds(q); w = b[2] - b[0]; m = towers.clip_to(rect(b[0] + (w - 84) / 2, b[1], b[0] + (w + 84) / 2, b[3]), q) if w > 110 else q; make(f, m, h, R)
    if w > 110: [make(R.choice((low.loft, towers.full_cake, low.corner_flat)), k, *(("", R) if False else ())) if False else None for k in ()]; [blocks.__setitem__((c, s), k) for s, k in ((0, clip(q, 1, 0, b[0] + (w - 84) / 2 - 1)), (1, clip(q, -1, 0, -(b[0] + (w + 84) / 2 + 1)))) if k]

# ---------------------------------------------------------------- filling the blocks
def lots(p, widths, r, axis=0):
    """Cuts a plot along x (axis 0) or z in pieces of random width."""
    b = bounds(p); a, e = b[axis], b[axis + 2]; out = []; x = a
    while e - x > .5:
        w = r.uniform(*widths)
        if e - x - w < widths[0] * .8: w = e - x
        k = (1, 0) if axis == 0 else (0, 1); q = clip(clip(p, *k, x + w), -k[0], -k[1], -x)
        if q and area(ccw(q)) > 40: out.append((q, x <= a + .1, x + w >= e - .1))
        x += w
    return out
def rows(p, r, names, ends=(low.corner_flat, low.court_flat, low.corner_flat, low.loft, low.sixties, low.shops), end_w=(24, 32), lot=(7.2, 10.5), depth=22):
    """A block of houses: large ones on the avenues, two rows back to back between them, yards in the middle."""
    b = bounds(p)
    if b[2] - b[0] < 60 or b[3] - b[1] < 40:
        for q, first, last in lots(p, (22, 38), r): make(r.choice(ends), q, ("" if first else "W") + ("" if last else "E"), r)
        return
    e0, e1 = r.uniform(*end_w), r.uniform(*end_w); W, E = clip(p, 1, 0, b[0] + e0), clip(p, -1, 0, -(b[2] - e1)); M = clip(clip(p, -1, 0, -(b[0] + e0)), 1, 0, b[2] - e1)
    for q, c in ((W, "E"), (E, "W")):
        if r.random() < .5:
            for k, n, s in lots(q, (24, 34), r, 1): make(r.choice(ends), k, c + ("" if n else "N") + ("" if s else "S"), r)
        else: make(r.choice(ends), q, c, r)
    for q, c, d in ((clip(M, 0, 1, b[1] + depth), "S", 0), (clip(M, 0, -1, -(b[3] - depth)), "N", 1)):
        n = r.choice(names); run = 0; low.face[0] = "N" if d == 0 else "S"
        for k, f, l in lots(q, lot, r):
            if run <= 0: n = r.choice(names); run = r.randrange(1, 7)
            run -= 1; c2 = "WE" + ("" if d == 0 and False else ""); m = bounds(k); k2 = clip(k, 0, 1, m[3] - r.choice((0, 0, 1.5, 3))) if d == 0 else clip(k, 0, -1, -(m[1] + r.choice((0, 0, 1.5, 3)))); make(n, k2 or k, c2, r)
        low.face[0] = None
    if r.random() < .8: trees.append((r.uniform(b[0] + e0 + 6, b[2] - e1 - 6), (b[1] + b[3]) / 2, 1)); trees.append((r.uniform(b[0] + e0 + 6, b[2] - e1 - 6), (b[1] + b[3]) / 2 + 1, 1))
def highs(p, t, r):
    """A block of towers with some old low houses left between them."""
    b = bounds(p); w = b[2] - b[0]; n = max(1, min(int(w / r.uniform(48, 74) + .3), 4))
    for q, f, l in lots(p, (w / n * .8, w / n * 1.2), r) if n > 1 else [(p, True, True)]:
        c = ("" if f else "W") + ("" if l else "E"); A = area(ccw(q)); s = min(towers.side(q)); h = t * math.exp(r.gauss(-.12, .33)); h = min(max(h, 42), 330, s * 8.5)
        if A < 420 or s < 15: make(r.choice((low.infill, low.loft, low.tenement)), q, c, r); continue
        if r.random() < .17: make(r.choice((low.loft, low.court_flat, low.corner_flat, low.sixties, low.theatre)), q, c, r); continue
        if len(q) != 4 or not is_rect(q): f = r.choice((towers.deco_steps, towers.full_cake, towers.glass_box, towers.side_step, towers.deco_steps, towers.fins))
        elif h < 78: f = r.choice(towers.MID)
        else: f = r.choice(towers.OLD if r.random() < .47 else towers.NEW)
        q = inset(q, .4) or q; make(f, q, h, r)
def fill(key, p):
    r = random.Random(hash(str(key)) & 0 | sum(ord(c) * (k + 7) * 31 for k, c in enumerate(str(key)))); c = centre(p); t = tall(*c); x, z = c; b = bounds(p); whole = b[2] - b[0] > 150 and b[3] - b[1] > 50
    if t > 92: return highs(p, t, r)
    if z < 11000 and x > -4200 and whole: [make(towers.cross, q, 52, r) for q, _, _ in lots(p, (56, 66), r)]; return
    if x < -5400 and 12500 < z < 13700: [make(r.choice((low.warehouse, low.warehouse, low.sawtooth, low.deck, low.yard, low.loft)), q, ("" if f else "W") + ("" if l else "E"), r) for q, f, l in lots(p, (36, 70), r)]; return
    if whole and r.random() < .11: S2 = r.choice((low.church, low.school, low.hospital, low.church, low.theatre, low.vault, low.synagogue, low.deck)); m = b[0] + r.choice((70, 90)); make(S2, clip(p, 1, 0, m), "E", r); p = clip(p, -1, 0, -m); b = bounds(p)
    if 13200 < z < 13700 and x > -5400: return rows(p, r, [low.loft, low.loft, low.tenement, low.infill, low.warehouse], lot=(9, 17), ends=(low.loft, low.warehouse, low.corner_flat, low.loft), depth=25)
    if t > 58: return [make(r.choice((low.court_flat, low.court_flat, low.sixties, low.corner_flat, towers.ziggurat, low.infill)), q, *(((74 * r.uniform(.6, 1.2)), r) if False else (("" if f else "W") + ("" if l else "E"), r))) if True else None for q, f, l in lots(p, (30, 52), r)] if r.random() < .6 else rows(p, r, [low.brownstone, low.tenement, low.infill], ends=(low.court_flat, low.court_flat, low.sixties))
    rows(p, r, low.ROW)
_z = towers.ziggurat; towers.ziggurat = lambda p, H, r: _z(p, H if not isinstance(H, str) else 74 * r.uniform(.7, 1.2), r); towers.ziggurat.__name__ = "ziggurat"; towers.MID[1] = towers.ziggurat
park_arch(-4684, 12585) if False else None
for key in sorted(blocks, key=str):
    for q in (clip(blocks[key], *DN, DC - DW), clip(blocks[key], -DN[0], -DN[1], -DC - DW)) if bounds(blocks[key])[3] > 12500 and bounds(blocks[key])[1] < 14100 else (blocks[key],):
        if q and area(ccw(q)) > 130: fill(key, q)
print("island", sum(count.values()), "houses", round(time.time() - T0, 1), "s")

# the east shore
stadium(-2200, 11560); eb = {}
for i in range(-1, 7):
    for j in range(-1, 38):
        x0, x1 = (EAX[i] + EAVE / 2 if i >= 0 else -2912), (EAX[i + 1] - EAVE / 2 if i + 1 < 7 else -1000); z0, z1 = ESZ[j] + ESTREET / 2 if j >= 0 else 11190, ESZ[j + 1] - ESTREET / 2 if j + 1 < 38 else 14215
        edge = min(float(np.interp(z, [p[1] for p in EBUILD[1:-1]], [p[0] for p in EBUILD[1:-1]])) for z in (z0, z1)); q = rect(x0, z0, min(x1, edge), z1) if min(x1, edge) - x0 > 9 else None      # the outline is not convex, so each block ends at its own x
        if q and area(ccw(q)) > 300 and not (abs(centre(q)[0] + 2200) < 175 and abs(centre(q)[1] - 11560) < 130):
            if x1 > -2064 > x0 and z1 > 11450 and z0 < 11670: q = clip(q, -1, 0, 2064)      # the stadium reaches into these blocks
            eb[(i, j)] = q
def fill_east(key, p):
    r = random.Random(key[0] * 1009 + key[1] * 9176 + 5); x, z = centre(p); b = bounds(p); w = b[2] - b[0]
    if key == (-1, 20): return
    if key in ((0, 16), (3, 6)): return make(low.power if key == (0, 16) else low.gasholder, p if key == (0, 16) else clip(p, 1, 0, b[0] + 70), "", r)
    d = ((x + 2660) / 230) ** 2 + ((z - 13300) / 210) ** 2; t = 26 + 150 * math.exp(-d)
    if x < -2849 or (z > 13900 and x > -2500): return [make(r.choice((low.warehouse, low.sawtooth, low.yard, low.warehouse, low.loft)), q, ("" if f else "N") + ("" if l else "S"), r) for q, f, l in lots(p, (26, 60), r, 1)] if x < -2849 else [make(r.choice((low.sawtooth, low.yard, low.warehouse, low.deck, low.carlot)), q, ("" if f else "W") + ("" if l else "E"), r) for q, f, l in lots(p, (40, 75), r)]
    if t > 70: return highs(p, t * .9, r)
    if w > 150 and (key[0] * 5 + key[1] * 3) % 17 == 0: return [make(towers.cross, q, 46, r) for q, _, _ in lots(p, (56, 66), r)]
    if w > 150 and r.random() < .13: m = b[0] + 72; make(r.choice((low.church, low.school, low.church, low.gasholder, low.deck, low.carlot, low.synagogue, low.hospital, low.vault)), clip(p, 1, 0, m), "E", r); p = clip(p, -1, 0, -m)
    rows(p, r, [low.terrace, low.terrace, low.tenement, low.brownstone, low.terrace, low.infill], ends=(low.shops, low.tenement, low.corner_flat, low.shops, low.tenement, low.loft), end_w=(15, 24), lot=(6.4, 8.4), depth=18)
for key in sorted(eb): fill_east(key, eb[key])
r = random.Random(5)
for q, f, l in lots(rect(-5380, 10062, -3020, 10140), (34, 66), r):
    if min(abs(centre(q)[0] - AVX[k]) for k in (2, 4, 6)) > 45: make(r.choice((low.corner_flat, low.court_flat, low.warehouse, low.sixties, towers.cross if False else low.corner_flat)), q, "", r)
ring(); print("houses", sum(count.values()), {k: v for k, v in count.items() if "failed" in k}, round(time.time() - T0, 1), "s")

# ---------------------------------------------------------------- bridges
L = bridges.Line; J = STZ.index(11520.0)
home(None, None); 
B1 = bridges.suspension(L(0, 11520), -6610, -5790, 250, 190, 182, 44, 50); bridges.viaduct(L(0, 11520), B1[2], B1[3], -5200, G + .2, 19.0); WEST_END = (-7180, 11520); bridges.viaduct(L(0, 11520), B1[0], B1[1], WEST_END[0], hmap(*WEST_END) + .3, 19.0)
z2 = 13520.0; B2 = bridges.stone_bridge(L(0, z2), -3530, -3080, 150, 150, 90, 38); bridges.viaduct(L(0, z2), B2[0], B2[1], -4120, G + .2, 16.0); bridges.viaduct(L(0, z2), B2[2], B2[3], -2520, G + .2, 16.0)
z3 = 12320.0; bridges.cantilever(L(0, z3), (-3560, -3310, -3050), -3700, -2920, 40); bridges.viaduct(L(0, z3), -3700, 40, -4180, G + .2, 17.0); bridges.viaduct(L(0, z3), -2920, 40, -2440, G + .2, 17.0)
z4 = 11040.0; bridges.arch(L(0, z4), -3640, -2965, 38, 118); bridges.viaduct(L(0, z4), -3640, 38, -4060, G + .2, 17.0); bridges.viaduct(L(0, z4), -2965, 38, -2400, max(hmap(-2400, z4), 6) + .3, 17.0)
bridges.lift(L(-4684, 0, "z"), 10172, 10478, 12); bridges.viaduct(L(-4684, 0, "z"), 10172, 12, 10040, G + .2, 20.0); bridges.viaduct(L(-4684, 0, "z"), 10478, 12, 10550, G + .3, 20.0)
for k in (2, 6): bridges.girder(L(AVX[k], 0, "z"), 10150, 10500, G + 2.5)
landmark("Ash Strait Bridge", -6200, 50, 11520); landmark("Tollkeepers Bridge", -3305, 42, z2); landmark("Ironmonger Bridge", -3310, 40, z3); landmark("Halfmoon Bridge", -3302, 38, z4)
exec(open(here + "/shore.py").read())
exec(open(here + "/life.py").read())
exec(open(here + "/write.py").read())
