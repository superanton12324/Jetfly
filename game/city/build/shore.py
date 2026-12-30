# Part of bake.py: quays, piers, docks, the airport and the painted ground.
home(None, None); QC = (.27, .26, .235); piers = []; ships = []; airlights = []; RW = RUNWAY
def quay(pts, s=0):
    """Stone wall from the sea bed to a little over the street, land on the left or right alike."""
    for a, b in zip(pts, pts[1:]):
        l = math.hypot(b[0] - a[0], b[1] - a[1]); n = max(int(l / 60), 1)
        for i in range(n):
            t, u = i / n, (i + 1) / n; p, q = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t), (a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u); home((p[0] + q[0]) / 2, (p[1] + q[1]) / 2); ex, ez = (q[0] - p[0]) * n / l, (q[1] - p[1]) * n / l
            hexa([(p[0] + ez * o, y, p[1] - ex * o) if e == 0 else (q[0] + ez * o, y, q[1] - ex * o) for y in (-7, G + .1) for e, o in ((0, -2.4), (1, -2.4), (1, 2.4), (0, 2.4))], QC, STONE, 0, (5,)); hexa([(p[0] + ez * o, y, p[1] - ex * o) if e == 0 else (q[0] + ez * o, y, q[1] - ex * o) for y in (G, G + 1.0) for e, o in ((0, -.4), (1, -.4), (1, .4), (0, .4))], (.36, .35, .32), STONE, 1, (5,))
    home(None, None)
quay(ISLAND + ISLAND[:1]); quay([(-2950, 10560), (-2950, 14250)]); quay([(-3060, 14250), (-3060, 14790), (-2230, 14790)]); quay([(-5420, 10180), (-3080, 10180), (-2990, 10320), (-2950, 10560)]); quay([(-3060, 14250), (-2950, 14250)])
_i = ngon(ISLET[0], ISLET[1], ISLET[2] - 2, ISLET[2] - 2, 24); quay(_i + _i[:1])

def pier(x, z, l, w, kind, d=-1, y=4.6):
    """Finger pier: l metres out from the quay at x."""
    x0, x1 = sorted((x, x + d * l)); home((x0 + x1) / 2, z); box(I, x0, y - 1.6, z - w / 2, x1, y, z + w / 2, (.25, .235, .21), CONCRETE, 0, True); [tube(I, x0 + (i + .5) * 12, z + s * (w / 2 - 1), -9, y - 1.6, .6, .6, (.10, .085, .07), WOOD, 6, 0, False) for i in range(int(l / 12)) for s in (-1, 1)]
    a = (ID[kind], R.random(), R.random())
    if kind: q = rect(x0 + 6, z - w / 2 + 5, x1 - 6, z + w / 2 - 5); walls(q, y, y + 9, *a); cap(q, y + 9, *a); parapet(q, y + 9, 1.2, *a); solid(q, y, y + 9); f = Frame(((x0 + x1) / 2, 0, z), 0); low.gable(f, -l / 2 + 8, l / 2 - 8, w / 2 - 6, y + 9, 5, a, METAL)
    piers.append((x0, z - w / 2, x1, z + w / 2))
for z, k in ((11240, "warehouse"), (11390, "shed"), (11660, "warehouse"), (11810, "warehouse"), (11960, "shed"), (12110, "warehouse"), (12260, "warehouse"), (12430, "shed"), (12600, "warehouse"), (12750, "warehouse"), (12920, "warehouse"), (13080, "shed")): pier(-5700, z, R.choice((150, 190, 215)), 32, k)
put("liner", -5835, 0, 12180, 0, .8); ships.append((-5835, 12180, 200, 26)); put("liner", -5822, 0, 12672, math.pi, .74); ships.append((-5822, 12672, 180, 24)); put("barge", -5780, 0, 11745); put("barge", -5790, 0, 12015, math.pi); put("tug", -5770, 0, 12345, .1)
for z in (12700, 12770): home(-3640, z); box(I, -3668, 3.2, z - 14, -3625, 4.6, z + 14, (.3, .29, .27), CONCRETE, 0, True); put("helipad", -3645, 4.6, z); low.pads.append((-3645, 4.7, z))
put("heli", -3645, 5.0, 12770, 1.2, c=(.12, 0, 0, 0))
# ferry slips at the foot of the island
for x, z in ((-4720, 14520), (-4560, 14530)): home(x, z); [box(I, x + s * 17 - 2, 1, z - 52, x + s * 17 + 2, 4, z + 14, (.16, .12, .08), WOOD, 0) for s in (-1, 1)]
put("ferry", -4720, 0, 14515, math.pi / 2)
prism(rect(-4760, 14418, -4530, 14446), G, G + 14, ID["civic"], .3, .4); parapet(rect(-4760, 14418, -4530, 14446), G + 14, 1.2, ID["civic"], .3, .4)
# container docks on the east shore
for z in (13640, 13780, 13920, 14080): put("crane", -2938, G, z, -math.pi / 2, 1, c=(R.random(), 0, 0, 0)); solids.append((-2938, G + 19, z, 28, 38, 6, 0)); solids.append((-2938 + 0, G + 19, z - 12, 28, 38, 3, 0)); solids.append((-2938, G + 19, z + 12, 28, 38, 3, 0)); solids.append((-2954, G + 39, z, 92, 4, 14, 0)); solids.append((-2944, G + 52, z, 8, 22, 6, 0)); towers.lamp(-2944, G + 64, z)
for x in range(-2912, -2852, 14):
    for z in range(13590, 14210, 7):
        for k in range(R.choice((0, 1, 2, 3, 3, 4)) if (z // 7) % 9 else 0): put("container", x, G + .1 + 2.6 * k, z, 0, 1, c=(R.random(), 0, 0, 0))
        if (z // 7) % 9 == 4: solids.append((x, G + 4, z, 12, 8, 50, 0))
put("boxship", -2990, 0, 13850, math.pi / 2); ships.append((-2990, 13850, 34, 232)); put("boxship", -2985, 0, 13090 + 0, -math.pi / 2, .55); put("barge", -2972, 0, 12560, math.pi / 2); put("tug", -2965, 0, 12640, 1.4)

# ---------------------------------------------------------------- the airport
TW = 14478.0; AP0 = (-2560, 14296, -1560, 14424); a = (ID["clear_glass"], .3, .5)
TERM = rect(-2430, 14258, -1690, 14292); home(-2060, 14270); prism(TERM, G, G + 15, *a); [prism(rect(x - 34, 14250, x + 34, 14296), G, G + 21, ID["ribbon"], .8, .3) for x in (-2300, -2060, -1820)]; parapet(TERM, G + 15, 1.0, *a); ledge(TERM, G + 15.2, 1.4, 5.0, ID["silver_fins"], .5, .5, METAL, 0)
f = Frame((-1480, G, 14284)); home(-1480, 14284); tube(f, 0, 0, 0, 46, 5.2, 3.8, (.55, .54, .50), CONCRETE, 14, 0, hard=True); tube(f, 0, 0, 46, 49, 4.2, 8, (.55, .54, .50), CONCRETE, 14, 0); tube(f, 0, 0, 49, 53.5, 7.2, 8.4, (.03, .06, .07), GLASSY, 14, 0, hard=True); tube(f, 0, 0, 53.5, 55, 8.8, 8.2, (.55, .54, .50), CONCRETE, 14, 0); tube(f, 0, 0, 55, 66, .3, .1, (.6, .1, .05), PAINT, 6, 0); towers.lamp(-1480, G + 67, 14284); landmark("Airport tower", -1480, G + 50, 14284)
for x in (-1380, -1290, -1200): h = rect(x - 38, 14252, x + 38, 14322); s = (ID["shed"], R.random(), R.random()); home(x, 14290); prism(h, G, G + 17, *s); low.gable(Frame((x, 0, 14287), 0), -38, 38, 35, G + 17, 6, s, METAL); box(I, x - 30, G, 14321.5, x + 30, G + 14, 14322.4, (.20, .23, .24), STEEL, 0)
jets = [(x, 14341, math.pi) for x in (-2400, -2335, -2205, -2140, -2075, -1925, -1860, -1795)] + [(-1650, 14370, -1.2), (-1310, 14352, math.pi)]      # nose position's x, z, yaw of parked airliners
for x in range(int(RW["x0"]), int(RW["x1"]) + 1, 50): [airlights.append((x, G + .35, RW["z"] + s * 24.5, 0, 0, 1, 0)) for s in (-1, 1)]
for x in range(int(RW["x0"]) + 25, int(RW["x1"]), 25): airlights.append((x, G + .15, RW["z"], 12, 0, 1, 0)); airlights.append((x, G + .15, RW["z"], 12, 0, -1, 0))
for e, s in ((RW["x0"], 1), (RW["x1"], -1)):      # s: way of the landing
    for k in range(-10, 11): airlights.append((e - s * 2, G + .3, RW["z"] + k * 2.3, 1, 0, -s, 0)); airlights.append((e - s * 2.5, G + .3, RW["z"] + k * 2.3, 2, 0, s, 0))
    for d in range(30, 451, 30):
        y = max(hmap(e - s * d, RW["z"]), 0) + (4.2 if hmap(e - s * d, RW["z"]) < 1 else .6)
        for k in range(-2, 3): airlights.append((e - s * d, y, RW["z"] + k * 1.6, 4, 0, -s, 0))
        if d % 60 == 0: airlights.append((e - s * d, y, RW["z"], 5, d / 450, -s, 0))
        if hmap(e - s * d, RW["z"]) < 1: box(I, e - s * d - .4, -8, RW["z"] - .4, e - s * d + .4, y - .3, RW["z"] + .4, (.3, .29, .27), CONCRETE, 0); box(I, e - s * d - .3, y - .5, RW["z"] - 3.6, e - s * d + .3, y - .2, RW["z"] + 3.6, (.4, .16, .04), PAINT, 0)
    for k in range(4): airlights.append((e + s * 330, G + .8, RW["z"] - s * (40 + 6 * k), 6, k / 4, -s, 0))
    for z in range(-12, 13, 3):
        for d in range(0, 850, 30):
            if abs(z) in (6, 9) and d % 60 == 0: airlights.append((e + s * (d + 20), G + .15, RW["z"] + z, 12, 0, -s, 0))
for x in range(-2940, -350, 40): [airlights.append((x, G + .3, TW + s * 13.5, 7, 0, 1, 0)) for s in (-1, 1)]
airlights.append((-1480, G + 57, 14284, 10, 0, 1, 0)); [airlights.append((x, G + 24, 14300, 8, 0, 0, 1)) for x in range(-2540, -1580, 60)]
LINK = [(-2935, 14478, -2935, 14600), (-2300, 14478, -2190, 14600), (-1650, 14478, -1650, 14600), (-1000, 14478, -1110, 14600), (-365, 14478, -365, 14600), (-2060, 14424, -2060, 14478), (-1620, 14424, -1620, 14478), (-1290, 14322, -1290, 14478)]
# painted signs of the runway, as thin plates
WH = (.62, .62, .60); mark = lambda x0, z0, x1, z1, c=WH: (home((x0 + x1) / 2, (z0 + z1) / 2), quad([(x0, G + .075, z0), (x1, G + .075, z0), (x1, G + .075, z1), (x0, G + .075, z1)], (0, 1, 0), [(0, 0)] * 4, (1, 1), (*c, PAINT / 255), 10))
SEG = {"0": "abcdef", "9": "abcdfg", "2": "abged", "7": "abc"}
for e, s, t in ((RW["x0"], 1, "09"), (RW["x1"], -1, "27")):
    for k in range(12): z = RW["z"] + (k - 5.5) * 3.6 + (.9 if k > 5 else -.9); mark(e + s * 6, z - .9, e + s * 36, z + .9)
    for n, c in enumerate(t):      # read from the approach: up is the way of the landing
        o = (n - .5) * 6 * s; P = {"a": (8.2, -1.5, 9, 1.5), "g": (4.1, -1.5, 4.9, 1.5), "d": (0, -1.5, .8, 1.5), "f": (4.5, -2.0, 9, -1.2), "b": (4.5, 1.2, 9, 2.0), "e": (0, -2.0, 4.5, -1.2), "c": (0, 1.2, 4.5, 2.0)}
        for g in SEG[c]: u0, v0, u1, v1 = P[g]; mark(e + s * (48 + u0), RW["z"] + o + s * v0, e + s * (48 + u1), RW["z"] + o + s * v1)
    for z in (-9, 9): mark(e + s * 300, RW["z"] + z - 3, e + s * 345, RW["z"] + z + 3)
    for d in (150, 450, 600): [mark(e + s * d, RW["z"] + z * k, e + s * (d + 22), RW["z"] + z * k + 1.8) for z in (-1, 1) for k in ((7, 10) if d < 700 else (7,))]
for x in range(int(RW["x0"]) + 90, int(RW["x1"]) - 80, 50): mark(x, RW["z"] - .45, x + 30, RW["z"] + .45)
for s in (-1, 1): mark(RW["x0"], RW["z"] + s * 21.6 - .45, RW["x1"], RW["z"] + s * 21.6 + .45)
YE = (.55, .36, .02); mark(-2940, TW - .15, -360, TW + .15, YE); [mark(min(l[0], l[2]) - .15, l[1], max(l[0], l[2]) + .15, l[3], YE) for l in LINK if l[0] == l[2]]
landmark("Brasswick Harbour Airport", -1650, G, 14600); home(None, None)

# ---------------------------------------------------------------- the ground: 2 m a texel. r = metres to the kerb (road < 0), g = kind of place, b = roads that are painted, a = open sky
NX, NZ = 3072, 2432; GX, GZ = -6144.0, 9984.0; gx, gz = np.meshgrid(GX + (np.arange(NX) + .5) * 2, GZ + (np.arange(NZ) + .5) * 2); gx = gx.astype(np.float32); gz = gz.astype(np.float32)
SH_ = lambda p, m=0: sdf(p, gx, gz) + m
isl = SH_(ISLAND); east = np.minimum(SH_(EAST), SH_(NORTH)); air = SH_(AIR); ringroad = inset(ISLAND, 23.0)
road = np.full(gx.shape, 1e3, np.float32); ins = isl < -34
for k, x in enumerate(AVX): road = np.minimum(road, np.maximum(np.abs(gx - x) - 13, isl + 30))
for z in STZ: road = np.minimum(road, np.maximum(np.abs(gz - z) - 6, isl + 30))
pk = park_in(gx, gz); road = np.where(pk > -2, 1e3, road)
dg = np.abs(DN[0] * gx + DN[1] * gz - DC) - 11; tt = (gx - DA[0]) * (DB[0] - DA[0]) / _dl + (gz - DA[1]) * (DB[1] - DA[1]) / _dl; road = np.minimum(road, np.maximum(dg, np.maximum(-tt, tt - _dl)))
rr = path_dist(gx, gz, ringroad + ringroad[:1]) - 11.5; road = np.minimum(road, rr)
eroad = np.full(gx.shape, 1e3, np.float32); eb_ = sdf([(-2938, 11164), (-1975, 11164), (-1875, 11702), (-1715, 12055), (-1366, 12455), (-1366, 13700), (-1140, 14222), (-2938, 14222)], gx, gz)
for x in EAX: eroad = np.minimum(eroad, np.maximum(np.abs(gx - x) - 8, eb_))
for z in ESZ: eroad = np.minimum(eroad, np.maximum(np.abs(gz - z) - 5, eb_))
st_ = np.maximum(np.abs(gx + 2200) - 160, np.abs(gz - 11560) - 116); eroad = np.where(st_ < 0, 1e3, eroad); road = np.minimum(road, eroad)
nroad = np.maximum(np.abs(gz - 10160) - 6, np.abs(gx + 4200) - 1180); road = np.minimum(road, nroad)
for k in (2, 4, 6): road = np.minimum(road, np.maximum(np.abs(gx - AVX[k]) - 9, np.maximum(10030 - gz, gz - 10166)))
place = np.zeros(gx.shape, np.uint8)      # 0 pavement and yards, 1 lawn, 2 square, 3 apron, 4 runway and taxiways, 5 docks, 255 nothing (the land itself shows)
inside_ = np.minimum.reduce([isl, east, air, islet(gx, gz)]); place[inside_ > 1.0] = 255; place[pk > 0] = 255
rw = np.maximum(np.abs(gz - RW["z"]) - 30, np.maximum(RW["x0"] - 50 - gx, gx - RW["x1"] - 60)); tx = np.maximum(np.abs(gz - TW) - 11.5, np.maximum(-2950 - gx, gx + 350))
for l in LINK: tx = np.minimum(tx, path_dist(gx, gz, [(l[0], l[1]), (l[2], l[3])]) - 11.5)
ap = np.maximum(np.abs(gx - (AP0[0] + AP0[2]) / 2) - 500, np.maximum(AP0[1] - 4 - gz, gz - AP0[3])); ap = np.minimum(ap, np.maximum(np.abs(gx + 1290) - 140, np.maximum(14318 - gz, gz - 14400))); inair = (air <= 0) & (gz > 14250)
place[inair] = 255; place[inair & (gz < 14300) & (gx < -1100)] = 0; place[inair & (ap < 0)] = 3; place[inair & ((rw < 0) | (tx < 0))] = 4; airroad = np.where(inair, np.minimum(np.minimum(rw, tx), ap), 1e3)
place[(gx < -2849) & (gx > -2950) & (gz > 13540) & (gz < 14250)] = 5; road = np.where((gx < -2852) & (gz > 13540) & (gx > -2960), 1e3, road)
lawn = noise(gx, gz, 60, 77)
green = (place == 0) & (road > 5) & (((isl > -46) & (isl < 0) & (rr > 5)) | (islet(gx, gz) < -4) | ((east < 0) & (eb_ > 6) & (eb_ < 90))); place[green] = 1
place[(np.hypot(gx + 4916, gz - 12970) < 95) & (road > 0)] = 2; place[(gz > 14330) & (isl < 0) & (road > 3) & (np.abs(gx + 4650) > 125)] = 1
GR = np.stack([np.clip(road / 32 + .5, 0, 1) * 255, place, np.clip(airroad / 32 + .5, 0, 1) * 255, np.full(gx.shape, 255)], -1).astype(np.uint8)
