# Plan of the base: paved areas as distance maps, painted lines as segments in a grid, lights, props and routes.
# Writes data/layout.json and data/raw/{paved.rg,zones.rgba,cells.rf,segs.rf}. Run bake.gd afterwards.
import numpy as np, json, math, os, random
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
PLAN = json.load(open(os.path.join(D, '..', 'buildings', 'plan.json')))
X0, Z0, W, H, PX = -960.0, -2360.0, 2176, 3776, 1.25
FAR, R_MAX = 1e3, 12.0
rnd = random.Random(5)
ORDER = '0123456789ABCDEFGHIKLMNOPRSTUVXY-<>'
paved = np.full((H, W), FAR, np.float32); conc = paved.copy()
zone = np.zeros((H // 4, W // 4, 4), np.float32); zone[..., 0] = .5
segs, props, lights, solids = [], {}, [], []

# ---------- paved areas ----------
def window(x0, z0, x1, z1, m, px=PX, w=W, h=H):
    i0, i1 = [int(np.clip((v - X0) / px, 0, w)) for v in (min(x0, x1) - m, max(x0, x1) + m)]
    j0, j1 = [int(np.clip((v - Z0) / px, 0, h)) for v in (min(z0, z1) - m, max(z0, z1) + m)]
    x = X0 + (np.arange(i0, i1) + .5) * px; z = Z0 + (np.arange(j0, j1) + .5) * px
    return (slice(j0, j1), slice(i0, i1)), x[None, :], z[:, None]

def put(s, d, k, c):
    for t in ([paved, conc] if c else [paved]):
        a = t[s]; m = np.minimum(a, d)
        if k: m = m - np.maximum(k - np.abs(a - d), 0) ** 2 / (4 * k)
        t[s] = m

def rect(x0, z0, x1, z1, k=0, c=False, r=0, tone=None):
    s, x, z = window(x0, z0, x1, z1, 45)
    qx = np.abs(x - (x0 + x1) / 2) - abs(x1 - x0) / 2 + r; qz = np.abs(z - (z0 + z1) / 2) - abs(z1 - z0) / 2 + r
    put(s, np.hypot(np.maximum(qx, 0), np.maximum(qz, 0)) + np.minimum(np.maximum(qx, qz), 0) - r, k, c)
    if tone is not None:
        s, x, z = window(x0, z0, x1, z1, 0, PX * 4, W // 4, H // 4); zone[s][..., 0] = tone

def seg_d(x, z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = np.clip(((x - a[0]) * dx + (z - a[1]) * dz) / (dx * dx + dz * dz + 1e-9), 0, 1)
    return np.hypot(x - a[0] - t * dx, z - a[1] - t * dz)

def strip(pts, hw, k=12, c=False, tone=None):
    for a, b in zip(pts, pts[1:]):
        s, x, z = window(a[0], a[1], b[0], b[1], hw + 45); d = seg_d(x, z, a, b)
        # Joints of one strip are joined without a fillet, or bends would bulge.
        put(s, d - hw, k if len(pts) == 2 else 0, c)
        if tone is not None:
            s, x, z = window(a[0], a[1], b[0], b[1], hw, PX * 4, W // 4, H // 4); m = seg_d(x, z, a, b) < hw
            zone[s][..., 0] = np.where(m, tone, zone[s][..., 0])

def blot(x, z, r, ch, v):
    s, X, Zz = window(x, z, x, z, r * 3, PX * 4, W // 4, H // 4)
    zone[s][..., ch] = np.maximum(zone[s][..., ch], v * np.exp(-((X - x) ** 2 + (Zz - z) ** 2) / (r * r)))

def wear(pts, r=4.5, v=.8):
    for a, b in zip(pts, pts[1:]):
        s, x, z = window(a[0], a[1], b[0], b[1], r * 3, PX * 4, W // 4, H // 4)
        zone[s][..., 1] = np.maximum(zone[s][..., 1], v * np.exp(-(seg_d(x, z, a, b) / r) ** 2))

def round_path(pts, r, step=5.0, closed=False):
    out = []; n = len(pts)
    for i, p in enumerate(pts):
        if not closed and i in (0, n - 1): out.append(tuple(p)); continue
        a, b = pts[i - 1], pts[(i + 1) % n]
        ua = np.array(a, float) - p; ub = np.array(b, float) - p; la, lb = np.hypot(*ua), np.hypot(*ub); ua /= la; ub /= lb
        ang = math.acos(np.clip(ua @ ub, -1, 1)); t = min(r / math.tan(ang / 2), la * .49, lb * .49)
        p0, p1 = p + ua * t, p + ub * t; m = max(3, int(t * 1.6 / step))
        for j in range(m + 1):
            s = j / m; q = p0 * (1 - s) ** 2 + 2 * s * (1 - s) * np.array(p, float) + p1 * s * s; out.append((float(q[0]), float(q[1])))
    if closed: out.append(out[0])
    return out

# ---------- painted lines ----------
YEL, WHI, RED, BLU = 0, 1, 2, 3
def line(pts, w=.15, col=YEL, style=0, period=0, closed=False):
    """style 0 solid, 1 dashed, 2 solid with a dark border"""
    s = 0
    if closed: pts = list(pts) + [pts[0]]
    for a, b in zip(pts, pts[1:]):
        segs.append((a[0], a[1], b[0], b[1], w / 2, style + 8 * col, period, s)); s += math.dist(a, b)

def text(t, x, z, h, yaw, col=YEL):
    """yaw 0: read by someone who looks north."""
    a = math.radians(yaw); up = (math.sin(a), -math.cos(a)); rt = (math.cos(a), math.sin(a)); gw = h * .62
    for i, c in enumerate(t):
        if c == ' ': continue
        o = (i - (len(t) - 1) / 2) * gw
        segs.append((x + rt[0] * o, z + rt[1] * o, up[0], up[1], h / 2, 4 + 8 * col, ORDER.index(c), 0))

def box(x0, z0, x1, z1, **k): line([(x0, z0), (x1, z0), (x1, z1), (x0, z1)], closed=True, **k)
def prop(kind, x, z, yaw=0, y=0): props.setdefault(kind, []).append([round(x, 2), round(z, 2), round(yaw % 360, 1), y])
def solid(x, z, sx, sy, sz, yaw=0): solids.append([round(x, 2), round(z, 2), sx, sy, sz, round(yaw, 1)])
def light(kind, x, z, y=.35, yaw=0, ph=0): lights.append([kind, round(x, 2), y, round(z, 2), round(yaw, 1), ph])

LINKS = [-1485, -750, 0, 750, 1485]; LANES = [300, 510, 725]; CROSS = [-600, -300, 0, 300, 600]
rect(-29.5, -1700, 29.5, 1700)
# West side: runway 2, taxiway B and the west apron
R2, R2L, TB, WLINKS = -330, 1200, -480, [-1080, -400, 400, 1080]
rect(R2 - 29.5, -R2L - 200, R2 + 29.5, R2L + 200)
rect(TB - 15, -1185, TB + 15, 1185, tone=.62)
for z in WLINKS: rect(R2, z - 15, 0, z + 15, k=34, tone=.58)
for z in (-1185, *WLINKS, 1185): rect(TB, z - 15, R2, z + 15, k=34, tone=.58)
rect(-762, -640, -540, 640, c=True)
WCROSS = [-560, -280, 0, 280, 560]
for z in WCROSS: rect(-555, z - 15, TB, z + 15, k=22, tone=.6)
rect(185, -1500, 215, 1500, tone=.62)
for z in LINKS: rect(0, z - 15, 200, z + 15, k=34, tone=.58)
rect(260, -700, 762, 700, c=True)
for z in CROSS: rect(200, z - 15, 275, z + 15, k=22, tone=.6)
rect(758, -520, 886, 560, tone=.42)
SHEL = [b for b in PLAN['buildings'] if b['model'] == 'shelter']
for s in (-1, 1):
    rect(729, s * 690, 751, s * 1112, k=20, tone=.6)
    rect(205, s * 1050, 740, s * 1072, k=30, tone=.6)
    rect(-622, s * 620, -600, s * 1091, k=20, tone=.6); rect(-611, s * 1069, TB, s * 1091, k=30, tone=.6)
for b in SHEL:
    d, a = b['door_at'], b['door_dir']; e = (d[0] + a[0] * 96, d[1] + a[1] * 96)
    strip([(d[0] - a[0] * 2, d[1] - a[1] * 2), e], 9.5, 20, tone=.6)
    line(round_path([(740 if d[0] > 0 else -611, e[1] + (-30 if a[1] < 0 else 30)), e, tuple(d)], 24, 3), .3); wear([e, d], 3.5)
    text('S%d' % b['number'], d[0] + a[0] * 20 - a[1] * 6, d[1] + a[1] * 20 + a[0] * 6, 2.2, 90 if a[0] < 0 else 270)
ROADS = {r['name']: [[tuple(p) for p in r['points']], r['width']] for r in PLAN['suggested_roads']}
ROADS['Portvej'][0] = [(880, 60), (1760, 60)]
E_, W_, NS = 1440, -880, 2270
per = round_path([(W_, -NS), (E_, -NS), (E_, NS), (W_, NS)], 60, 8, True)
strip(per, 3.2, tone=.36)
ROADS['Kraftvej'] = [[(1100, 190), (1278, 190)], 7]; ROADS['Tårnvej'] = [[(1100, -330), (1172, -330)], 5]
ROADS['Vestvej'] = [[(W_, 0), (-755, 0)], 7]; ROADS['Radar2'] = [[(1400, -872), (E_, -872)], 5]
ROADS['Ammo2'] = [[(1420, 1060), (E_, 1060)], 6]
for s in (-1, 1): ROADS['Nav%d' % s] = [[(-133, s * 1090), (-133, s * 1176)], 4]
ROADS['Kasernegade'] = [[(1214, -672), (1214, -490)], 6]
for n, (p, w) in ROADS.items():
    strip(p, w / 2, 14, tone=.4)
    if w >= 7 and n != 'Lagergård': line(p, .12, WHI, 1, 9)
def cars(x0, z0, x1, z1, rows, fill=.6, k=10):
    """Car park with bays along x. rows: (z centre, yaw)"""
    rect(x0, z0, x1, z1, k, r=1.5, tone=.55)
    for zc, yaw in rows:
        n = int((x1 - x0 - 4) / 2.75); x = (x0 + x1) / 2 - n * 2.75 / 2
        for i in range(n + 1):
            line([(x + i * 2.75, zc - 2.5), (x + i * 2.75, zc + 2.5)], .1, WHI)
            if i < n and rnd.random() < fill: prop('car', x + (i + .5) * 2.75 + rnd.uniform(-.15, .15), zc + rnd.uniform(-.3, .3), yaw + rnd.choice((0, 0, 180)) + rnd.uniform(-2, 2))
cars(925, -34, 1060, -8, [(-31, 0), (-11, 180)]); rect(1055, -26, 1100, -18, 8, tone=.5); rect(975, -46, 995, -30, 6)
cars(1032, -455, 1056, -272, [(z, 0) for z in range(-446, -276, 17)], .5); rect(1050, -390, 1100, -382, 8)
rect(940, -148, 1096, -140, 6); rect(884, -148, 945, -140, 6)
cars(1500, 90, 1590, 118, [(93.5, 0), (114.5, 180)], .5); rect(1540, 60, 1548, 95, 8)
rect(930, 236, 1040, 258, 8, tone=.45); rect(884, 240, 935, 248, 8); rect(1035, 240, 1100, 248, 8)
for b in PLAN['buildings']:
    if b['model'] in ('barracks', 'canteen'):   # path to the road or the car park
        d = b['door_at']; rect(d[0] - 1.2, d[1], d[0] + 50, d[1] + 2.4, 2, c=True)
rect(1160, -345, 1172, -315, 5); rect(1262, 165, 1280, 215, 6); rect(1210, 1016, 1390, 1104, 8)
rect(1168, 440, 1187, 570, 8); rect(1392, -893, 1420, -872, 5); rect(1276, -872, 1300, -850, 5)
# Parade ground and a 400 m running track beside the new barracks
rect(1210, -506, 1236, -494, 8, tone=.5); rect(1230, -540, 1402, -458, 3, c=True); box(1236, -534, 1396, -464, w=.2, col=WHI)
TRK = (1318, -604)
def oval(r, h=42.2):
    a = [(TRK[0] + s * h + s * r * math.sin(t), TRK[1] - r * s * math.cos(t)) for s in (1, -1) for t in np.linspace(0, math.pi, 15)]
    return a + [a[0]]
strip(oval(40.5), 4.6, 0, tone=.5)
for r in np.linspace(36.6, 44.4, 7): line(oval(r), .1, WHI)
line(oval(40.5), 7.9, RED)

# ---------- taxi lines ----------
taxi = []
def tl(p, r=22, w=.3):
    q = round_path(p, r, 3.5); line(q, w, YEL, 2); wear(q); taxi.append(q)
tl([(200, -1485), (200, 1485)])
for z in LINKS:
    s = 1 if z >= 0 else -1; tl([(24, z), (200, z)])
    for t in ((-1, 1) if abs(z) < 1400 else (-s,)):
        tl([(1.2, z + t * 60), (1.2, z), (60, z)], 45); tl([(150, z), (200, z), (200, z + t * 50)], 34)
    # Hold-short bar: two solid lines on the taxiway side, two dashed towards the runway.
    for i, o in enumerate((0, .6, 1.2, 1.8)): line([(76 + o, z - 13), (76 + o, z + 13)], .3, YEL, 1 if i < 2 else 0, 1.8)
    prop('sign_hold', 78, z - 19, 90); prop('sign_hold', 78, z + 19, 90)
for x in (188.5, 211.5):
    cuts = [z for z in LINKS] if x < 200 else CROSS + [-1061, 1061]
    e = sorted([-1485 - 15] + [v for z in cuts for v in (z - 32, z + 32)] + [1500])
    for a, b in zip(e[::2], e[1::2]):
        if b - a > 4:
            for o in (0, .45): line([(x + o, a), (x + o, b)], .15)
for x in LANES: tl([(x, -660), (x, 660)])
for z in CROSS:
    tl([(200, z), (725, z)])
    for t in (-1, 1): tl([(200, z + t * 40), (200, z), (240, z)], 30)
for s in (-1, 1):
    tl([(725, s * 640), (740, s * 700), (740, s * 1061), (200, s * 1061)], 30)
    for t in (-1, 1): tl([(260, s * 1061), (200, s * 1061), (200, s * (1061 + t * 50))], 34)
for b in PLAN['buildings']:
    if b['model'].startswith('hangar') and b['door_at'][0] > 0:
        z = b['door_at'][1]; tl([(725, z), (764, z)]); [tl([(725, z + t * 26), (725, z), (755, z)], 20) for t in (-1, 1)]
line([(262, -698), (262, 698)], .3, WHI); 
for x in (744, 751): line([(x, -505), (x, 540)], .15, WHI, 1, 2.4)

# ---------- parking ----------
def jet_row(x, z0, n, dz, yaw, first, lane):
    f = -1 if yaw == 270 else 1
    for i in range(n):
        z = z0 + i * dz; line(round_path([(lane, z + 16), (lane, z), (x + f * 6, z)], 13, 3), .25)
        line([(x + f * 6, z - 1.5), (x + f * 6, z + 1.5)], .3); text('%02d' % (first + i), x - f * 10.5, z + 3.2, 1.8, yaw)
        for t in (-1, 1): line([(x - 9, z + t * dz / 2), (x + 9, z + t * dz / 2)], .12, RED, 1, 2)
        blot(x - f * 6, z, 5, 2, rnd.uniform(.4, 1)); blot(x, z, 4, 2, rnd.uniform(.3, .8))
        yield i, x, z
def crew(x, z, n=2, r=5):
    for _ in range(n): prop('crew_%s' % rnd.choice('ab'), x + rnd.uniform(-r, r), z + rnd.uniform(-r, r), rnd.uniform(0, 360))
def service(x, z, f):
    """Clutter around a parked jet; f is the side its nose points to."""
    prop('ladder', x + f * 3.6, z - 1.7, 180 if f > 0 else 0)
    k = rnd.random()
    if k < .45: prop('generator', x + f * 2, z + 5.4, rnd.uniform(-20, 20))
    if k > .3: prop('loader', x - f * 1.5, z + rnd.choice((-7.4, 7.4)), rnd.uniform(-15, 15) + 90)
    if k > .6: prop('tug', x + f * 12.5, z + rnd.uniform(-.6, .6), 90 if f < 0 else 270)
    if k < .3: prop('fuel_truck', x - f * 1, z + 9.2, 90); solid(x - f, z + 9.2, 8.6, 3, 2.6)
    prop('extinguisher', x + f * 7, z + 4.2, 0); prop('crate', x - f * 4, z - 6.8, rnd.uniform(0, 90)); crew(x, z, rnd.randint(1, 3), 7)
    for a in ((8.6, 0), (-8.8, 0), (0, 5.4), (0, -5.4)): prop('cone', x + a[0] * f, z + a[1] * 1.0, 0)
n = 1
for x, yaw, lane, keep in ((405, 270, 510, (0, 1, 2, 3, 5, 7)), (617, 270, 725, (1, 2, 6, 8))):
    for z0 in (-262, 38):
        for i, px_, pz in jet_row(x, z0, 9, 28, yaw, n, lane):
            if (i in keep) == (z0 < 0) and i % 5 != 4: prop('jet', px_, pz, yaw); solid(px_, pz, 14, 4, 5); service(px_, pz, -1)
        n += 9
for i, (x, z) in enumerate([(405, 375), (617, 375), (405, 525), (617, 525)]):
    lane = x + (105 if x < 500 else 108); tl([(lane, z + 40), (lane, z), (x - 14, z)], 28)
    line([(x - 14, z - 3), (x - 14, z + 3)], .3); text('T%d' % (i + 1), x + 20, z + 5, 3, 270); box(x - 24, z - 25, x + 24, z + 25, w=.15, col=RED, style=1, period=3)
    for o in (-8, 8): blot(x, z + o, 7, 2, .8)
    if i != 2:
        prop('transport', x, z, 270); solid(x, z, 30, 6, 5); crew(x + 18, z, 4, 6); prop('crate', x + 21, z - 5, 5); prop('crate', x + 21, z - 7.4, 0); prop('tug', x + 22, z + 5, 200)
    if i == 1: prop('fuel_truck', x + 2, z + 14.5, 90); solid(x + 2, z + 14.5, 8.6, 3, 2.6)
for i in range(6):
    x, z = 365 + 76 * (i % 2), -550 + 90 * (i // 2) + 5
    p = [(x + 11 * math.cos(a), z + 11 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 33)]; line(p, .3); text('H', x, z, 4.5, 270, WHI); blot(x, z, 4, 2, .7)
    if i in (0, 1, 3, 4): prop('helicopter', x, z, 270); solid(x, z, 12, 4, 3); crew(x, z - 5, 2, 3)
# ---------- west side: lines and parking ----------
for x in (TB,): tl([(x, -1185), (x, 1185)])
for z in WLINKS:
    s = 1 if z > 0 else -1; tl([(-24, z), (R2 + 24, z)])
    for t in (-1, 1): tl([(-1.2, z + t * 60), (-1.2, z), (-60, z)], 45); tl([(R2 + 1.2, z + t * 60), (R2 + 1.2, z), (R2 + 60, z)], 45)
for z in (-1185, *WLINKS, 1185):
    s = 1 if z > 0 else -1; tl([(R2 - 24, z), (TB, z)])
    for t in ((-1, 1) if abs(z) < 1100 else (-s,)): tl([(R2 - 1.2, z + t * 60), (R2 - 1.2, z), (R2 - 60, z)], 45); tl([(-430, z), (TB, z), (TB, z + t * 50)], 30)
for x, f, zs in ((-76, -1, WLINKS), (R2 + 76, 1, WLINKS), (R2 - 76, -1, [-1185, *WLINKS, 1185])):
    for z in zs:
        for i, o in enumerate((0, .6, 1.2, 1.8)): line([(x + f * o, z - 13), (x + f * o, z + 13)], .3, YEL, 1 if i < 2 else 0, 1.8)
        for t in (-19, 19): prop('sign_hold', x + f * 2, z + t, 90)
WL = (-580, -735)
for x in WL: tl([(x, -620), (x, 620)])
for z in WCROSS:
    tl([(TB, z), (WL[0], z)]); tl([(WL[0], z), (WL[1], z)])
    for t in (-1, 1): tl([(TB, z + t * 40), (TB, z), (TB - 40, z)], 30)
for s in (-1, 1): tl([(WL[0], s * 600), (-611, s * 680), (-611, s * 1080), (TB, s * 1080)], 30)
for b in PLAN['buildings']:
    if b['model'].startswith('hangar') and b['door_at'][0] < 0:
        z = b['door_at'][1]; tl([(WL[1], z), (-764, z)]); [tl([(WL[1], z + t * 26), (WL[1], z), (-756, z)], 16) for t in (-1, 1)]
line([(-542, -638), (-542, 638)], .3, WHI)
for x in (-748, -755): line([(x, -600), (x, 600)], .15, WHI, 1, 2.4)
def stand(kind, x, z, no, half, nose, sx, sz, busy=.7):
    # An aircraft of the fleet that looks east, with its own lead-in line and number
    line(round_path([(WL[0], z + 16), (WL[0], z), (x + nose, z)], 13, 3), .25); line([(x + nose, z - 1.5), (x + nose, z + 1.5)], .3); text('%02d' % no, x + nose + 6, z + 3.4, 1.8, 270)
    for t in (-1, 1): line([(x - 10, z + t * half), (x + 10, z + t * half)], .12, RED, 1, 2)
    for o in (-6, 2): blot(x + o, z, 5, 2, rnd.uniform(.4, .9))
    prop(kind, x, z, 90); solid(x, z, sx, 4.5, sz)
    if rnd.random() < busy: service(x, z, 1) if half < 20 else crew(x + 20, z, 4, 6)
no = 50
for i in range(6):
    if i != 3: stand('halberd', -655, 48 + i * 29, no + i, 14.5, 7, 17, 5)
for i in range(6):
    if i != 1: stand('mastiff', -655, 312 + i * 30, no + 10 + i, 15, 5, 14, 5)
for i in range(5): stand('hornbill', -655, -170 + i * 28, no + 20 + i, 14, 3, 8, 3, .4)
for i, k in enumerate(('transport', 'marmalade', 'transport')):
    z = -500 + i * 110; tl([(WL[0], z + 40), (WL[0], z), (-650, z)], 28); text('T%d' % (i + 5), -632, z + 5, 3, 270); box(-694, z - 25, -636, z + 25, w=.15, col=RED, style=1, period=3)
    prop(k, -664, z, 90); solid(-664, z, 32, 6, 5); crew(-640, z - 6, 4, 6); prop('fuel_truck', -664, z + 21, 90); solid(-664, z + 21, 8.6, 3, 2.6); prop('tug', -636, z + 4, 270); [prop('crate', -690 + j * 2.6, z - 19, 0) for j in range(6)]
for i in range(4):
    x, z = -700 + 60 * (i % 2), 540 + 60 * (i // 2)
    line([(x + 11 * math.cos(a), z + 11 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 33)], .3); text('H', x, z, 4.5, 90, WHI); blot(x, z, 4, 2, .7)
    if i != 2: prop('helicopter', x, z, 90); solid(x, z, 12, 4, 3); crew(x, z - 5, 2, 3)
for i in range(3): prop('fire_truck', -742, -69 + i * 9, 90); solid(-742, -69 + i * 9, 9, 3.4, 2.8)
for i in range(7): prop(('truck', 'jeep', 'fuel_truck')[i % 3], -746, 452 + i * 12, 90 + rnd.uniform(-3, 3))
for i in range(5): prop('truck', -748, 296 + i * 26, 90)
for r in range(3):
    for c in range(7): prop('container_%s' % 'abc'[(r * c + c) % 3], -750 + c * 7.2, -618 + r * 9, 90); solid(-750 + c * 7.2, -618 + r * 9, 6.1, 2.6, 2.5)
for i in range(30): prop('crate', -690 + (i % 10) * 2.7 + rnd.uniform(-.2, .2), -616 + (i // 10) * 2.9, rnd.uniform(-5, 5))
for z in (-215, 214, 296, 508):
    for i in range(-6, 7): prop('blast_wall', -655 + i * 3.1, z, 0)
    solid(-655, z, 40, 3.2, 1.6)
crew(-745, -150, 6, 7); crew(-745, 110, 6, 8); crew(-640, -200, 5, 9); crew(-742, 380, 5, 8)
prop('windsock', -270, -1000); prop('windsock', -270, 1000)
# Air defence: a launcher battery behind earth walls near each corner of the fence
SITES = [(-800, -1650, 1), (-800, 1650, 1), (1350, -1650, -1), (1350, 1650, -1)]
for x, z, f in SITES:
    ex = -877 if f > 0 else 1437
    strip([(ex, z), (x, z)], 3, 10, tone=.4); rect(x - 34, z - 34, x + 34, z + 34, 6, c=True, r=4)
    out = -1 if z < 0 else 1
    for i in range(4):
        px_, pz = x + (i % 2 * 2 - 1) * 17, z + (i // 2 * 2 - 1) * 17; prop('launcher', px_, pz, (0 if z < 0 else 180) + (i * 17 % 30) - 15); solid(px_, pz, 6, 4, 6)
    prop('radar_truck', x, z + out * 4, 90); solid(x, z + out * 4, 8, 6, 3); prop('generator', x + 5, z - out * 6, 20); prop('jeep', x - 8, z - out * 5, 70); prop('truck', x + f * 24, z - out * 2, 90)
    for i in range(-2, 3):
        prop('berm', x + i * 16, z + out * 45, 0); prop('berm', x - ex / abs(ex) * 45, z + i * 16, 90)
    solid(x, z + out * 45, 80, 2.4, 5); solid(x - ex / abs(ex) * 45, z, 5, 2.4, 80); crew(x, z, 5, 11)
# Cargo and vehicle yard in the north-east part of the apron.
box(545, -580, 690, -330, w=.2, col=WHI)
for r in range(4):
    for c in range(9):
        if rnd.random() < .75: prop('container_%s' % rnd.choice('abc'), 560 + c * 7.2, -560 + r * 9, 90 + rnd.choice((0, 180))); solid(560 + c * 7.2, -560 + r * 9, 6.1, 2.6, 2.5)
for i in range(46): prop('crate', 562 + (i % 12) * 2.6 + rnd.uniform(-.2, .2), -515 + (i // 12) * 2.9, rnd.choice((0, 90)) + rnd.uniform(-4, 4))
for i in range(9):
    line([(560 + i * 4.6, -480), (560 + i * 4.6, -468)], .12, WHI)
    if i < 8: prop(('fuel_truck', 'fuel_truck', 'fuel_truck', 'tug', 'tug', 'loader', 'jeep', 'jeep')[i], 562.3 + i * 4.6, -474, 180)
for i in range(6): prop('jeep', 640 + i * 5, -474, 180 + rnd.uniform(-3, 3))
for i in range(12): prop('generator', 640 + (i % 6) * 4, -500 + (i // 6) * 4, 90)
for i in range(5): prop('loader', 640 + i * 6, -440, 90)
for i in range(18): prop('blast_wall', 548 + i * 6.2, -345, 0)
solid(601, -345, 112, 3.2, 1.6)
for z in (-20, 280): 
    for x in (405, 617):
        for i in range(-6, 7): prop('blast_wall', x + i * 3.1, z if z > 0 else z - 2, 0)
        solid(x, z if z > 0 else z - 2, 40, 3.2, 1.6)
for i in range(3): prop('fire_truck', 770, 334 + i * 9 + 4, 90); solid(770, 338 + i * 9, 9, 3.4, 2.8)
for i, z in enumerate((-210, -126, -42, 42, 126, 210)):
    prop('jeep' if i % 2 else 'tug', 772, z + 1, 80 + 20 * (i % 3)); [prop('crate', 776 + 2.2 * j, z + 5, j * 7) for j in range(3)]; prop('generator', 782, z - 2, 90)
for i in range(7): prop('container_%s' % 'abc'[i % 3], 905 + i * 28 + rnd.uniform(-2, 2), 163 + (-9 if i % 2 else 9), 90); 
for i in range(26): prop('crate', 905 + rnd.uniform(0, 160), 163 + rnd.choice((-11, 11)) + rnd.uniform(-1, 1), rnd.uniform(0, 90))
for x in range(945, 1036, 9): prop('jeep', x, 240 + rnd.uniform(-.5, .5), rnd.uniform(-4, 4)) if x % 2 else prop('truck', x, 243, 0)
for x in (1180, 1180): prop('fuel_truck', 1177, 470, 0); prop('fuel_truck', 1177, 530, 180)
for i in range(5): prop('truck', 1250 + i * 26, 1060 + (-14 if i % 2 else 14), 90)
crew(790, -395, 5, 8); crew(985, -28, 6, 18); crew(1035, 163, 7, 14); crew(1476, 70, 2, 3); crew(765, 352, 5, 7); crew(601, -500, 7, 20)
for x in (962, 970, 978): prop('flagpole', x, -36, 90)
prop('windsock', -75, -1130); prop('windsock', -75, 1130); prop('windsock', 240, 0)
prop('antenna', 1330, -760); prop('antenna', 1360, -800); prop('antenna', 1200, -420); prop('antenna', -830, 610)
solids += [[1330, -760, 2, 60, 2, 0], [1360, -800, 2, 60, 2, 0], [1200, -420, 2, 60, 2, 0], [-830, 610, 2, 60, 2, 0]]
prop('beacon', 1180, -365); solid(1180, -365, 2, 26, 2)

# ---------- fence with a gate ----------
FX0, FX1, FZ = -900, 1472, 2300
def fence(a, b):
    L = math.dist(a, b); n = max(1, round(L / 24)); yaw = math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))
    for i in range(n):
        t = (i + .5) / n; prop('fence', a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, yaw)
fence((FX0, -FZ), (FX1, -FZ)); fence((FX1, -FZ), (FX1, 42)); fence((FX1, 78), (FX1, FZ)); fence((FX1, FZ), (FX0, FZ)); fence((FX0, FZ), (FX0, -FZ))
for a, b in (((1190, 975), (1415, 975)), ((1190, 1145), (1415, 1145)), ((1190, 975), (1190, 1045)), ((1190, 1075), (1190, 1145)), ((1415, 975), (1415, 1050)), ((1415, 1070), (1415, 1145))): fence(a, b)
for i in range(8): prop('barrier', 1492 + i * 7, 60 - (2.2 if i % 2 else -2.2), 90)

# ---------- lights ----------
RWY = 0  # kinds: 0 runway edge, 1 threshold, 2 runway end, 3 centre line, 4 approach, 5 flash, 6 papi, 7 taxi, 8 flood head, 9 red obstruction, 10 beacon, 11 street, 12 touchdown
for i in range(51):
    z = -1500 + i * 60
    for x in (-24.5, 24.5):
        if all(abs(z - l) > 26 for l in (LINKS if x > 0 else WLINKS)): light(0, x, z); prop('lamp_edge', x, z)
for i in range(201): light(3, 0, -1500 + i * 15, .06)
for s in (-1, 1):
    y = 0 if s > 0 else 180    # lights that greet a pilot flying -z at the south end
    for i in range(-7, 8): light(1, i * 3.2, s * 1503, .2, y); light(2, i * 3.2, s * 1501.5, .2, y + 180)
    for i in range(1, 31):
        for x in (-9, -7.5, 7.5, 9): light(12, x, s * (1500 - i * 30), .06, y)
    for i in range(1, 24):
        z = s * (1500 + i * 30); h = .15 if i * 30 < 210 else .8 + .25 * (i - 7) ** .8
        for o in (-1.6, -.8, 0, .8, 1.6): light(4, o, z, h, y)
        light(5, 0, z, h + .1, y, i / 24)
        if i * 30 >= 210: prop('approach_bar', 0, z, 0, round(h - 1, 2))
    for i in range(-11, 12):
        if abs(i) > 1: light(4, i * 1.35, s * 1800, 1.1, y)
    for i in range(4): light(6, -s * (40 + i * 6), s * 1170, .6, y, i); prop("papi", -s * (40 + i * 6), s * 1170, y)
# Runway 2 and taxiway B
for i in range(41):
    z = -R2L + i * 60
    for x in (-24.5, 24.5):
        if all(abs(z - l) > 26 for l in (WLINKS if x > 0 else [-1185, *WLINKS, 1185])): light(0, R2 + x, z); prop('lamp_edge', R2 + x, z)
for i in range(161): light(3, R2, -R2L + i * 15, .06)
for s in (-1, 1):
    y = 0 if s > 0 else 180
    for i in range(-7, 8): light(1, R2 + i * 3.2, s * (R2L + 3), .2, y); light(2, R2 + i * 3.2, s * (R2L + 1.5), .2, y + 180)
    for i in range(1, 15):
        z = s * (R2L + i * 30); h = .15 if i * 30 < 210 else .8 + .25 * (i - 7) ** .8
        for o in (-1.6, -.8, 0, .8, 1.6): light(4, R2 + o, z, h, y)
        if i * 30 >= 210: prop('approach_bar', R2, z, 0, round(h - 1, 2))
    for i in range(4): light(6, R2 - s * (40 + i * 6), s * 890, .6, y, i); prop('papi', R2 - s * (40 + i * 6), s * 890, y)
for x in (TB - 16, TB + 16):
    for i in range(79):
        z = -1170 + i * 30
        if all(abs(z - c) > 28 for c in ([-1185, *WLINKS, 1185] if x > TB else [-1080, *WCROSS, 1080])): light(7, x, z); prop('lamp_taxi', x, z)
for z in WLINKS:
    for x in range(-280, -40, 24): [(light(7, x, z + t), prop('lamp_taxi', x, z + t)) for t in (-16.5, 16.5)]
for x in (184, 216):
    cuts = LINKS if x < 200 else CROSS + [-1061, 1061]
    for i in range(101):
        z = -1500 + i * 30
        if all(abs(z - c) > 28 for c in cuts): light(7, x, z); prop('lamp_taxi', x, z)
for z in LINKS:
    for x in range(60, 180, 24): [(light(7, x, z + t), prop('lamp_taxi', x, z + t)) for t in (-16.5, 16.5)]
for s in (-1, 1):
    for x in range(250, 720, 30): [(light(7, x, s * 1061 + t), prop('lamp_taxi', x, s * 1061 + t)) for t in (-12.5, 12.5)]
    for z in range(715, 1040, 30): light(7, 727.5, s * z); prop('lamp_taxi', 727.5, s * z)
masts = [(256, z, 90) for z in (-670, -450, -150, 150, 450, 670)] + [(766, z, 270) for z in (-660, -300, -122, 46, 214, 408, 640)]
masts += [(-545, z, 270) for z in (-420, -140, 140, 420)] + [(-765, z, 90) for z in (-20, 560)]
for x, z, y in masts:
    prop('mast', x, z, y); solid(x, z, 1.2, 25, 1.2); light(8, x, z, 24.6, y)
STREET = []
for n_, (p, w) in ROADS.items():
    if w < 7 or n_ == 'Lagergård': continue
    for a, b in zip(p, p[1:]):
        L = math.dist(a, b); d = ((b[0] - a[0]) / L, (b[1] - a[1]) / L)
        for i in range(int(L / 45)):
            t = 22 + i * 45; x = a[0] + d[0] * t - d[1] * (w / 2 + 1.6); z = a[1] + d[1] * t + d[0] * (w / 2 + 1.6)
            if any(abs(x - b_['center'][0]) < b_['size'][0 if b_['yaw'] % 180 == 0 else 2] / 2 + 2 and abs(z - b_['center'][1]) < b_['size'][2 if b_['yaw'] % 180 == 0 else 0] / 2 + 2 for b_ in PLAN['buildings']): continue
            if any(abs(z - q[0][0][1]) < q[1] and x > 885 for q in ROADS.values() if q[0][0][1] == q[0][-1][1]): continue
            yaw = math.degrees(math.atan2(d[1], d[0])); prop('street', x, z, yaw)
            lx, lz = x + d[1] * 1.7, z - d[0] * 1.7; light(11, lx, lz, 7.7); STREET.append((lx, lz))
for q in props['antenna']: [light(9, q[0], q[1], h, 0) for h in (30, 60)]
for x, z, y in masts[::2]: light(9, x, z, 25.4)
light(10, 1180, -365, 26.2)
for sg, x, z, y in (('A', 180, -1450, 0), ('A', 180, 700, 180), ('A', 180, -700, 0)): prop('sign_taxi', x, z, y)
for z in range(-1200, 1201, 300): prop('sign_dist', 38, z + 40, 0)
for z in range(-900, 901, 300): prop('sign_dist', R2 + 38, z + 40, 0)

# ---------- driving routes ----------
routes = [
  {'kind': 'jet', 'speed': 7.5, 'count': 2, 'gap': 70, 'pts': round_path([(200, -600), (200, 600), (300, 600), (300, -600)], 26, 4, True)},
  {'kind': 'fuel_truck', 'speed': 9, 'count': 1, 'gap': 0, 'pts': round_path([(747, -480), (747, 300), (880, 320), (1098, 320), (1098, 505), (1102, 505), (1102, 58), (882, 58), (882, -498), (760, -500)], 14, 3, True)},
  {'kind': 'jeep', 'speed': 14, 'count': 3, 'gap': 900, 'pts': [(x, z) for x, z in per]},
  {'kind': 'car', 'speed': 12, 'count': 3, 'gap': 260, 'pts': round_path([(1098, -500), (878, -500), (878, 320), (1098, 320)], 9, 2, True)},
  {'kind': 'truck', 'speed': 11, 'count': 2, 'gap': 500, 'pts': round_path([(1102, -228), (1102, 1058), (1098, 1058), (1098, 62), (882, 62), (882, -228)], 3, 1, True)},
  {'kind': 'jet', 'speed': 7.5, 'count': 1, 'gap': 0, 'pts': round_path([(TB, -560), (TB, 560), (WL[0], 560), (WL[0], -560)], 26, 4, True)},
  {'kind': 'truck', 'speed': 10, 'count': 2, 'gap': 620, 'pts': round_path([(-751, -600), (-751, 610), (-762, 610), (-762, 622), (-560, 622), (-560, -600)], 5, 2, True)},
  {'kind': 'jeep', 'speed': 9, 'count': 2, 'gap': 300, 'pts': round_path([(1098, -500), (1212, -500), (1212, -668), (1216, -668), (1216, -496), (1102, -496), (1102, -234), (1098, -234)], 3, 1, True)},
]
# People who walk or run in step: kind of step, metres per second, rows, columns, path
squads = [
  {'speed': 1.45, 'rows': 8, 'cols': 3, 'gap': [1.5, 1.05], 'pts': round_path([(1246, -524), (1386, -524), (1386, -474), (1246, -474)], 9, 1, True)},
  {'speed': 1.45, 'rows': 6, 'cols': 3, 'gap': [1.5, 1.05], 'at': 190, 'pts': round_path([(1246, -524), (1386, -524), (1386, -474), (1246, -474)], 9, 1, True)},
  {'speed': 3.6, 'rows': 7, 'cols': 1, 'gap': [2.6, 1], 'pts': oval(38.5)[:-1]}, {'speed': 4.3, 'rows': 3, 'cols': 1, 'gap': [3.4, 1], 'at': 150, 'pts': oval(41)[:-1]},
  {'speed': 3.2, 'rows': 8, 'cols': 2, 'gap': [1.7, 1.2], 'pts': round_path([(-752, 20), (-752, 270), (-745, 270), (-745, 20)], 3, 1, True)},
]
for r in squads: r['pts'] = [[round(float(p[0]), 2), round(float(p[1]), 2)] for p in r['pts']]
for r in routes[1:2]: wear(r['pts'], 2.5, .4)

# ---------- write ----------
q = np.stack([paved, conc], -1)
(np.clip(q / R_MAX * .5 + .5, 0, 1) * 255 + .5).astype(np.uint8).tofile(os.path.join(D, 'raw', 'paved.rg'))
(np.clip(zone, 0, 1) * 255 + .5).astype(np.uint8).tofile(os.path.join(D, 'raw', 'zones.rgba'))
C = 8.0; cw, ch = int(W * PX / C), int(H * PX / C); cells = {}
for s in segs:
    glyph = int(s[5]) & 7 == 4; m = 1.3 + s[4]
    if glyph: ax, az, bx, bz = s[0] - s[2] * s[4], s[1] - s[3] * s[4], s[0] + s[2] * s[4], s[1] + s[3] * s[4]
    else: ax, az, bx, bz = s[:4]
    for j in range(int((min(az, bz) - m - Z0) / C), int((max(az, bz) + m - Z0) / C) + 1):
        for i in range(int((min(ax, bx) - m - X0) / C), int((max(ax, bx) + m - X0) / C) + 1):
            if 0 <= i < cw and 0 <= j < ch and seg_d(X0 + (i + .5) * C, Z0 + (j + .5) * C, (ax, az), (bx, bz)) < m + C * .7072: cells.setdefault((i, j), []).append(s)
grid = np.zeros((ch, cw), np.float32); data = []; worst = 0
for (i, j), l in cells.items():
    worst = max(worst, len(l)); grid[j, i] = len(data) * 32 + min(len(l), 24); data += l[:24]
rows = (len(data) + 255) // 256; a = np.zeros((rows * 256, 8), np.float32); a[:len(data)] = data
grid.tofile(os.path.join(D, 'raw', 'cells.rf')); a.tofile(os.path.join(D, 'raw', 'segs.rf'))
for r in routes: r['pts'] = [[round(p[0], 2), round(p[1], 2)] for p in r['pts']]
for lx, lz in STREET: blot(lx, lz, 8, 3, .9)
(np.clip(zone, 0, 1) * 255 + .5).astype(np.uint8).tofile(os.path.join(D, 'raw', 'zones.rgba'))
T = 40.0; tw, th = int(W * PX / T), int(H * PX / T); t = paved[:th * 32, :tw * 32].reshape(th, 32, tw, 32).min((1, 3)); tiles = [[X0 + int(i) * T, Z0 + int(j) * T] for j, i in zip(*np.nonzero(t < .8))]
json.dump({'tiles': tiles, 'map': {'w': W, 'h': H, 'px': PX, 'x0': X0, 'z0': Z0, 'range': R_MAX, 'cw': cw, 'ch': ch, 'rows': rows, 'cell': C}, 'props': props, 'lights': lights, 'solids': solids, 'routes': routes, 'squads': squads,
  'masts': masts, 'street': STREET}, open(os.path.join(D, 'layout.json'), 'w'))
print('segments', len(segs), 'in cells', len(data), 'worst', worst, 'lights', len(lights), 'props', {k: len(v) for k, v in props.items()})
