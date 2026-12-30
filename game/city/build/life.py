# Part of bake.py: street lamps, trees, parked cars, traffic, steam.
home(None, None); R = random.Random(99); steam = list(low.steam); cars = {}; Y = G + .06
in_park = lambda x, z: park_in(np.float64(x), np.float64(z)) > -14
def at(x, z):
    i, j = int((x - GX) / 2), int((z - GZ) / 2); return (road[j, i], place[j, i]) if 0 <= i < NX and 0 <= j < NZ else (999., 255)
def free(x, z, m=1.0): r_, p_ = at(x, z); return r_ > m and p_ in (0, 1, 2) and math.hypot((x + 2200) / 123, (z - 11560) / 97) > 1      # never in the stadium
# lamps, trees and parked cars along every street
def along_x(z, x0, x1, half, side, kind, lampstep, treestep, park=True):
    x = x0 + R.uniform(0, 6)
    while x < x1:      # trees
        q = z + side * (half + 1.5)
        if R.random() < .72 and free(x, q): trees.append((x, q, 0))
        x += treestep * R.uniform(.8, 1.3)
    x = x0 + (0 if side > 0 else lampstep / 2)
    while x < x1:
        q = z + side * (half + .8)
        if free(x, q, .4): put("lamp", x, G, q, math.pi if side > 0 else 0, 1); glow(x, G + 9.1, q - side * 2.3, .5, (1, .66, .34))
        x += lampstep
    x = x0
    while park and x < x1:
        q = z + side * (half - 1.15)
        if R.random() < .72 and at(x, q)[0] < -.6 and at(x + 3, q)[0] < -.6 and at(x - 3, q)[0] < -.6 and at(x, q + side * 3)[0] > 0: put(R.choice(("sedan", "sedan", "suv", "suv", "van")) if R.random() < .97 else "truck", x, Y, q, math.pi if side < 0 else 0, 1, c=(R.random(), 0, 0, 0))
        x += 6.1
def along_z(x, z0, z1, half, side, lampstep, treestep):
    z = z0 + R.uniform(0, 6)
    while z < z1:
        q = x + side * (half + 1.7)
        if R.random() < .6 and free(q, z): trees.append((q, z, 0))
        z += treestep * R.uniform(.8, 1.3)
    z = z0 + (0 if side > 0 else lampstep / 2)
    while z < z1:
        q = x + side * (half + .8)
        if free(q, z, .4): put("lamp", q, G, z, -math.pi / 2 if side > 0 else math.pi / 2, 1.15); glow(q - side * 2.6, G + 10.5, z, .65, (1, .66, .34))
        z += lampstep
for z in STZ:
    for i in range(-1, NA):
        x0 = (AVX[i] + 15 if i >= 0 else -5650); x1 = AVX[i + 1] - 15 if i + 1 < NA else -3700
        if in_park((x0 + x1) / 2, z): continue
        for s in (-1, 1): along_x(z, x0 + 6, x1 - 6, 6, s, 0, 46, 13)
for x in AVX:
    for s in (-1, 1): along_z(x, 10500, 14440, 13, s, 34, 15)
for z in ESZ:
    for i in range(6):
        for s in (-1, 1): along_x(z, EAX[i] + 14, EAX[i + 1] - 14, 5, s, 0, 46, 14)
for x in EAX:
    for s in (-1, 1): along_z(x, 11200, 14200, 8, s, 40, 16)
for i in range(700):      # the green strip along the water
    a = R.random() * len(ISLAND); k = int(a); p, q = ISLAND[k], ISLAND[(k + 1) % len(ISLAND)]; t = R.random(); x, z = p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t; l = math.hypot(q[0] - p[0], q[1] - p[1]); ex, ez = (q[0] - p[0]) / l, (q[1] - p[1]) / l; d = R.uniform(4, 10)
    for s in (-1, 1):
        if at(x + ez * d * s, z - ex * d * s)[1] == 1 and at(x + ez * d * s, z - ex * d * s)[0] > 2: trees.append((x + ez * d * s, z - ex * d * s, 0))
for i in range(420):
    x, z = R.uniform(-4950, -4350), R.uniform(14320, 14440)
    if at(x, z)[1] == 1 and at(x, z)[0] > 3: trees.append((x, z, 0))
# signals at the avenues
for x in AVX:
    for z in STZ:
        if at(x, z)[0] < -3 and not in_park(x, z):
            for s in (-1, 1):
                if free(x + s * 14, z + s * 7.5, .2): put("signal", x + s * 14, G, z + s * 7.5, -math.pi / 2 if s > 0 else math.pi / 2)
# ---------------------------------------------------------------- traffic. Row: place, step to where the car is one cycle later, slot, slots in a cycle, mode, paint
# mode 0 avenues and 1 streets (they take turns at the lights), 2 flows freely. paint: 0 any colour, 1 taxi, 2 bus, 3 lorry
def lane(kind, p, d, slot, n, mode, paint, delay=0., speed=0.): cars.setdefault(kind, []).append((*p, *d, slot, n, mode + 4 * paint, delay if mode < 2 else speed))
seed = 0
def grid_lane(fixed, axis, stops, sgn, mode, taxi, per, pitch, blocks_, dens=.8, ok=None):
    """Cars wait in rows before every stop line and move `blocks_` stops on at green."""
    global seed; seed += 1; n = per * blocks_; pat = [R.random() for _ in range(n)]
    for bi, s in enumerate(stops):
        for q in range(per):
            u = s - sgn * (15.5 + 7.4 * q); slot = (bi * sgn) * per - q; k = pat[slot % n]
            if k > dens: continue
            x, z = (u, fixed) if axis == 0 else (fixed, u); e = u + sgn * pitch * blocks_
            x1, z1 = (e, fixed) if axis == 0 else (fixed, e)
            if at(x, z)[0] > -1 or at(x1, z1)[0] > -1 or at((x + x1) / 2, (z + z1) / 2)[0] > -1: continue
            k /= dens; kind, paint = ("taxi", 1) if k < taxi else ("bus", 2) if k > .965 else ("truck", 3) if k > .93 else ("van", 0) if k > .86 else ("suv", 0) if k > .62 else ("sedan", 0)
            lane(kind, (x, Y, z), (x1 - x, 0, z1 - z), (slot + seed * 37) % 1024, n, mode, paint, q * .75)
for k, x in enumerate(AVX):
    for l in range(6): s = 1 if l < 3 else -1; grid_lane(x - s * (2.1 + 3.9 * (l % 3)), 1, STZ, s, 0, .42, 8, SP, 2, .72 if l % 3 < 2 else .5)
for j, z in enumerate(STZ): s = 1 if j % 2 else -1; grid_lane(z - .4, 0, AVX, s, 1, .34, 9, AP, 1, .62)
for k, x in enumerate(EAX):
    for l in range(4): s = 1 if l < 2 else -1; grid_lane(x - s * (1.9 + 3.6 * (l % 2)), 1, ESZ, s, 0, .16, 8, SP, 2, .5)
for j, z in enumerate(ESZ): s = 1 if j % 2 else -1; grid_lane(z, 0, EAX, s, 1, .12, 9, AP, 1, .4)
def flow(pts, off, sgn, gap, speed, mix_=(("sedan", 0),), dens=.75):
    """A lane along a line of points, off metres to the right of it."""
    global seed; seed += 1; P = [np.array(p, float) for p in pts]; L_ = [0]
    for a, b in zip(P, P[1:]): L_.append(L_[-1] + float(np.linalg.norm(b - a)))
    n = int(L_[-1] / gap); Q = []
    for i in range(n + 1):
        d = L_[-1] * i / n; k = min(max(int(np.searchsorted(L_, d)) - 1, 0), len(P) - 2); t = (d - L_[k]) / max(L_[k + 1] - L_[k], 1e-6); e = P[k + 1] - P[k]; e = e / max(np.linalg.norm(e), 1e-6); Q.append(P[k] + (P[k + 1] - P[k]) * t + np.array((-e[2], .06, e[0])) * off)
    if sgn < 0: Q = Q[::-1]
    for i in range(n):
        for kind, paint in mix_: lane(kind, tuple(Q[i]), tuple(Q[i + 1] - Q[i]), (i + seed * 37) % 1024, 1, 2, paint, 0, speed)
A3 = [(p[0], G, p[1]) for p in ringroad + ringroad[:1]]
for o in (2.6, 6.2, 9.4): flow(A3, o, 1, 30, 24 - o * .5); flow(A3, -o, -1, 34, 24 - o * .5)
flow(A3, 9.6, 1, 260, 17, (("truck", 3),)); flow(A3, -9.6, -1, 310, 17, (("truck", 3),))
D3 = [(DA[0] + (DB[0] - DA[0]) * t, G, DA[1] + (DB[1] - DA[1]) * t) for t in (.02, .98)]
for o in (2.2, 5.6): flow(D3, o, 1, 24, 9, (("taxi", 1),) if o < 3 else (("sedan", 0),)); flow(D3, -o, -1, 26, 9, (("sedan", 0),) if o < 3 else (("taxi", 1),))
def over(line, us, ys, w):
    P = [line(u, y, 0) for u, y in zip(us, ys)]
    for o in ([2.2, 5.6, 9.0, 12.2] if w > 28 else [2.2, 5.6]): flow(P, o, 1, 26, 20 - o * .4); flow(P, -o, -1, 29, 20 - o * .4)
    flow(P, 5.6, 1, 330, 15, (("bus", 2),))
def deckline(u0, u1, dk, mid, side0, side1): us = [u0 - side0 + (u1 - u0 + side0 + side1) * i / 44 for i in range(45)]; return us, [dk + (mid - dk) * (1 - (2 * (u - u0) / (u1 - u0) - 1) ** 2) if u0 <= u <= u1 else dk - (dk * .035 / 40) * min(abs(u - u0), abs(u - u1)) * 1.6 for u in us]
over(L(0, 11520), *deckline(-6610, -5790, 44, 50, 250, 190), 19); flow([(B1[2], B1[3], 11520), (-5200, G + .2, 11520)], 3, 1, 26, 17); flow([(B1[2], B1[3], 11520), (-5200, G + .2, 11520)], -3, -1, 26, 17)
flow([(-4120, G + .2, z2), (B2[0], B2[1], z2), (-3530, 38, z2), (-3305, 43, z2), (-3080, 38, z2), (B2[2], B2[3], z2), (-2520, G + .2, z2)], 3.4, 1, 25, 15); flow([(-4120, G + .2, z2), (B2[0], B2[1], z2), (-3530, 38, z2), (-3305, 43, z2), (-3080, 38, z2), (B2[2], B2[3], z2), (-2520, G + .2, z2)], -3.4, -1, 27, 15)
for zz, dk, a, b, c, d in ((z3, 40, -4180, -3700, -2920, -2440), (z4, 38, -4060, -3640, -2965, -2400)):
    P = [(a, G + .2, zz), (b, dk, zz), (c, dk, zz), (d, G + .3, zz)]
    for o in (2.6, 6.0): flow(P, o, 1, 27, 18); flow(P, -o, -1, 25, 18)
P = [(-4684, G + .3, 10040), (-4684, 12, 10172), (-4684, 12, 10478), (-4684, G + .3, 10550)]; flow(P, 3, 1, 24, 13); flow(P, -3, -1, 24, 13)
print("cars", {k: len(v) for k, v in cars.items()}, "trees", len(trees), "lamps", len(inst["lamp"]), "glows", len(glows))
for i in range(70):
    k, j = R.randrange(NA), R.randrange(24, 45); x, z = AVX[k] + R.uniform(-9, 9), STZ[j] + R.uniform(-3, 3)
    if at(x, z)[0] < -1: steam.append((x, G, z, 1.0))
# the bright square: screens on the fronts round (-4916, 12970)
SQ = (-4900, 12970)

def exposed(x, y, z):
    return not any(abs(x - s[0]) < s[3] / 2 and abs(z - s[2]) < s[5] / 2 and abs(y - s[1]) < s[4] / 2 for s in near_)
near_ = [s for s in solids if math.hypot(s[0] - SQ[0], s[2] - SQ[1]) < 260 and s[6] == 0]; ads = 0
for s in list(near_):
    y0, y1 = s[1] - s[4] / 2, s[1] + s[4] / 2
    if y0 > G + 40 or s[4] < 9: continue
    for nx, nz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        fx, fz = s[0] + nx * s[3] / 2, s[2] + nz * s[5] / 2; w = s[5] if nx else s[3]; dx, dz = SQ[0] - fx, SQ[1] - fz; d = math.hypot(dx, dz)
        if d > 205 or (dx * nx + dz * nz) / max(d, 1) < .06 or w < 9: continue
        y = max(y0, G + 5.5); left = -w / 2 + 1; yaw = math.atan2(nx, nz)
        while y < min(y1 - 3, G + 74 - d * .22):
            u = -w / 2 + 1; hh = min(R.choice((6, 9, 13, 18)), y1 - 1 - y)
            if hh < 4: break
            while u < w / 2 - 5:
                ww = min(R.choice((9, 14, 20, 27)), w / 2 - 1 - u); m = u + ww / 2; x, z = fx + (nz * m if nz else 0) , fz + (m if nx else 0)
                if ww > 5 and R.random() < .86 and exposed(x + nx * 2, y + hh / 2, z + nz * 2) and exposed(x + nx * 9, y + hh / 2, z + nz * 9): put("screen", x + nx * .5, y, z + nz * .5, yaw, ww - .6, hh - .6, 1, c=(R.random(), 1, 0, 0)); ads += 1; glow(x + nx * 2, y + hh / 2, z + nz * 2, 3.0, (.5, .45, .55), .25)
                u += ww
            y += hh
print("screens", ads)
