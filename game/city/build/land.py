"""Cuts the city's island, rivers, shores and airport into the world maps. Always starts from the maps as they were before the city
(world/base/city_before, saved by the first run), so it can run again and again. Outside the site every byte stays the same; the end of this script proves it.
  python3.13 city/build/land.py      then water/find_shore.py, tools/gd script res://world/keep_places.gd"""
import os, sys, json, shutil
import numpy as np
from plan import *
import suburb
here = os.path.dirname(os.path.abspath(__file__)); G = os.path.join(here, "..", ".."); M = G + "/world/maps/"; B = G + "/world/base/city_before/"
FILES = ["height.bin", "height_max.bin", "water.bin", "aux.bin", "biome_a.bin", "biome_b.bin", "land_a.bin", "land_b.bin", "land.json"]
os.makedirs(B, exist_ok=True)
for f, d in [(f, M) for f in FILES] + [("shore.bin", G + "/water/tex/"), ("open.bin", G + "/water/tex/"), ("placement.json", G + "/landmarks/"), ("places.json", G + "/landmarks/")]:
    if not os.path.exists(B + f): shutil.copy2(d + f, B + f)
S = 32768.0
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def load(f, n, t, c=1): return np.fromfile(B + f, t).reshape((n, n) if c == 1 else (n, n, c))
def win(n):
    """The part of an n x n map around the site, and its texel centres."""
    c = S / n; i = slice(int((-7600 + S / 2) / c), int((900 + S / 2) / c)); j = slice(int((9300 + S / 2) / c), int((16100 + S / 2) / c))
    x = (np.arange(n) + .5) * c - S / 2; X, Z = np.meshgrid(x[i], x[j]); return j, i, X, Z

def shapes(X, Z):
    isl = np.minimum(sdf(ISLAND, X, Z), islet(X, Z)); land = np.minimum.reduce([sdf(EAST, X, Z), sdf(NORTH, X, Z), sdf(AIR, X, Z)])
    wet = np.maximum(sdf(CARVE, X, Z), -isl)          # negative in the water
    return isl, land, wet

def new_height(h, X, Z):
    isl, land, wet = shapes(X, Z)
    # hills come down to the level of the city over some hundred metres
    d = np.maximum(np.minimum(land, sdf(CARVE, X, Z) + 25), 0)
    reach = 355 + 330 * ss(12000, 12600, Z) * ss(-2600, -1500, X)
    reach = np.maximum(reach, 355 + 645 * ss(11000, 11500, Z) * ss(14300, 13900, Z) * ss(-2300, -2000, X)); reach = np.maximum(reach, 355 + 335 * ss(10200, 10040, Z) * ss(-5650, -5400, X) * ss(-2700, -2950, X))      # gentle hills for the suburbs
    k = ss(0, 1, np.minimum(d / reach, 1)); k = k * k * (3 - 2 * k) * .5 + k * .5
    out = np.where(h > LEVEL, LEVEL + (h - LEVEL) * k, np.where(land < 40, np.maximum(h, LEVEL), h))
    out = np.where(land <= 8, LEVEL, out)
    # south of the runway the cape stays low
    low = 1 - ss(-500, 300, X) * ss(14400, 13000, Z); g = ss(14700, 14800, Z) * ss(500, 0, X) * ss(-2700, -2400, X)
    out = np.where(out > 5, 5 + (out - 5) * (1 - .72 * g), out)
    bed = -13.0 - 3.0 * np.sin(X / 170.0) * np.sin(Z / 230.0)
    # a quay is steep, a natural bank gets a slope
    out = np.where(wet < 0, np.minimum(np.minimum(h, out), np.maximum(bed, LEVEL - 4 + wet * 2.5)), out)
    out = np.where(isl <= 0, LEVEL, out)
    # the park: knolls, hollows and two lakes
    q = park_in(X, Z); rise = np.maximum(noise(X, Z, 210, 5) - .42, 0) * 20 + np.maximum(noise(X, Z, 74, 6) - .5, 0) * 7; hill = LEVEL + rise * ss(6, 90, q)
    for l in LAKES:
        r = lake_r(X, Z, l); m = min(l[3], l[4]); shore = (r - 1) * m
        hill = np.where(r < 1, LAKE_LEVEL - .25 - np.minimum(-shore * .09, 3.2), np.minimum(hill, LAKE_LEVEL + .5 + np.maximum(shore, 0) * .14))
    for wd, pts in PATHS:
        if wd > 2: hill = hill + (np.clip(hill, 6, 9) - hill) * ss(16, 5, path_dist(X, Z, pts)) * (hill > LAKE_LEVEL + .3)
    out = np.where(q > 0, hill, out)
    out = np.where((X < -6480) & (Z > 10700) & (wet >= 0), h, out)      # the volcano keeps its shore
    return out.astype(np.float32)

# heights
n = 4096; j, i, X, Z = win(n); H0 = load("height.bin", n, "<f4"); H = H0.copy(); H[j, i] = new_height(H0[j, i], X, Z)
edge = np.abs(H - H0); changed = edge > 1e-4
H = np.where(changed, H, H0)
isl, land, wet = shapes(X, Z)
W_ = np.fromfile(B + "water.bin", "<f4").reshape(2048, 2048); in_water = lambda x, z: W_[int((z + S / 2) / 16), int((x + S / 2) / 16)] > H[int((z + S / 2) / 8), int((x + S / 2) / 8)] - 1 or H[int((z + S / 2) / 8), int((x + S / 2) / 8)] < 4
STREETS, LOTS = suburb.plan(H, in_water, json.load(open(B + "land.json")))
m = np.clip(suburb.spread(suburb.stamp(LOTS, n, 14.0), 10) * 1.6, 0, 1); m[j, i] *= ss(4, 40, np.minimum(isl, land)); H = (H + (suburb.spread(H, 14) - H) * m).astype(np.float32); changed = np.abs(H - H0) > 1e-4; H = np.where(changed, H, H0)
# water: sea level wherever the ground is below it. A water texel is 2 x 2 height texels.
W0 = load("water.bin", 2048, "<f4"); W = W0.copy(); c2 = changed.reshape(2048, 2, 2048, 2).any((1, 3)); lowest = H.reshape(2048, 2, 2048, 2).min((1, 3))
W = np.where(c2, np.where(lowest < 0, 0, -1000), W0).astype("<f4")
j2, i2, X2, Z2 = win(2048)
for l in LAKES: W[j2, i2] = np.where((lake_r(X2, Z2, l) < 1 + 20 / min(l[3], l[4])), LAKE_LEVEL, W[j2, i2])
# "nothing grows, nobody ploughs": the biome is the green country, no wood, no fields
j2, i2, X2, Z2 = win(2048); I2, L2, T2 = shapes(X2, Z2); core = np.minimum(np.minimum(I2, L2), sdf(CARVE, X2, Z2)); k = ss(140, 0, core)[..., None]
near = np.zeros((2048, 2048), bool); near[j2, i2] = core < 140
def put(name, change, c=4):
    a0 = load(name, 2048, np.uint8, c); a = a0.copy(); a[j2, i2] = np.clip(change(a0[j2, i2].astype(float)) + .5, 0, 255).astype(np.uint8); return a0, a
P2 = park_in(X2, Z2); PK = P2 > 4
water2 = np.min([lake_r(X2, Z2, l) for l in LAKES], 0) < 1.04; pd = np.min([path_dist(X2, Z2, p) - w for w, p in PATHS], 0)
wood = ss(.40, .62, .65 * noise(X2, Z2, 150, 21) + .35 * noise(X2, Z2, 45, 22)) * .85 + .12; meadow = np.minimum(np.hypot((X2 + 4720) / 210, (Z2 - 11880) / 110), np.hypot((X2 + 4860) / 130, (Z2 - 12390) / 90)); wood = wood * ss(.95, 1.25, meadow)
wood = np.where(water2, 0, wood) * ss(2, 9, pd)
# the volcano's own shore keeps its colours
kb = k * ss(-6560, -6420, X2)[..., None]
A0, A = put("biome_a.bin", lambda a: a + (np.array([255, 0, 0, 0.]) - a) * kb); B0, B1 = put("biome_b.bin", lambda a: a * (1 - kb))
Bz = np.where(X2 > -6420, 1, 0)
X0, X1 = put("aux.bin", lambda a: np.stack([a[..., 0] * (1 - kb[..., 0]), a[..., 1] + (255 - a[..., 1]) * kb[..., 0], a[..., 2] * (1 - kb[..., 0]), np.where(PK, 255 * wood, a[..., 3] * (1 - kb[..., 0]))], -1))
HOMES = suburb.stamp(LOTS, 2048); GARDEN = np.clip(suburb.spread(suburb.stamp(LOTS, 2048, 10.0), 2) * 1.3, 0, 1)
X1 = np.stack([X1[..., 0] * (1 - GARDEN), X1[..., 1] + (255 - X1[..., 1]) * GARDEN, X1[..., 2], X1[..., 3] * (1 - .8 * GARDEN)], -1).astype(np.uint8)
D0, D1 = put("land_b.bin", lambda a: np.stack([np.where(np.minimum(I2, L2) < 40, 29, a[..., 0]), a[..., 1] + (110 - a[..., 1]) * kb[..., 0], a[..., 2] * (1 - kb[..., 0]), np.maximum(a[..., 3], 255 * ss(30, 0, np.minimum(I2, L2)) * ~PK)], -1))
D1[..., 0] = np.maximum(D1[..., 0], 105 * GARDEN).astype(np.uint8); D1[..., 3] = np.maximum(D1[..., 3], 255 * HOMES).astype(np.uint8)
# streams and tracks inside the site go
moved = np.zeros((n, n), bool); moved[j, i] = (np.minimum(np.minimum(isl, land), sdf(CARVE, X, Z)) < 60) & (X > -6420)
La0 = load("land_a.bin", n, np.uint8, 4); La = La0.copy(); La[moved] = [255, 0, 255, 0]; dry = moved | (m > .25); La[dry, 2] = 255; La[dry, 3] = 0      # no streams through the gardens
pp = np.full((n, n), 1e9); ww = np.zeros((n, n)); q = park_in(X, Z) > -8
for wd, pts in PATHS:
    d = path_dist(X, Z, pts); b = d - wd < pp[j, i] - ww[j, i]; pp[j, i] = np.where(b, d, pp[j, i]); ww[j, i] = np.where(b, wd, ww[j, i])
La[j, i, 0] = np.where(q, np.clip(pp[j, i] / 64, 0, 1) * 255, La[j, i, 0]); La[j, i, 1] = np.where(q, ww[j, i] / 16 * 255, La[j, i, 1])
suburb.roads_into(La, STREETS)
J = json.load(open(B + "land.json")); gone = lambda p: moved[int((p[2] + S / 2) / 8), int((p[0] + S / 2) / 8)]; filled = lambda p: dry[int((p[2] + S / 2) / 8), int((p[0] + S / 2) / 8)]
def level(p): return float(H[int((p[2] + S / 2) / 8), int((p[0] + S / 2) / 8)] - H0[int((p[2] + S / 2) / 8), int((p[0] + S / 2) / 8)])
out = []; cut = 0
for r in J["streams"]:
    keep = [not filled(p) for p in r["points"]]
    if all(keep): out.append(r); continue
    cut += 1; best = (0, 0); a = None
    for q, v in enumerate(keep + [False]):
        if v and a is None: a = q
        if not v and a is not None:
            if q - a > best[1] - best[0]: best = (a, q)
            a = None
    if best[1] - best[0] >= 5:
        r = dict(r); r["points"] = r["points"][best[0]:best[1]]
        if "widths" in r: r["widths"] = r["widths"][best[0]:best[1]]
        out.append(r)
print("streams cut", cut, "gone", len(J["streams"]) - len(out)); J["streams"] = out
for q in ("culverts", "outfalls"):
    a = len(J[q]); J[q] = [c for c in J[q] if not filled(c["pos"])]; print(q, "gone", a - len(J[q]))
for r in J["streams"]:
    low = 1e9
    for p in r["points"]: p[1] = round(p[1] + level(p), 2)
    y0, y1 = r["points"][0][1], r["points"][-1][1]      # and water never runs uphill
    for p in (r["points"] if y0 >= y1 else r["points"][::-1]): low = p[1] = min(low, p[1])
for c in J["culverts"]:
    for p in [c["pos"]] + c["ends"]: p[1] = round(p[1] + level(p), 2)
for r in J["roads"]:
    for p in r["points"]: p[1] += level(p)      # tracks on the slopes follow the ground
    q = [[round(v) for v in p] for p in r["points"] if gone(p)]
    if q: print("ROAD in the site", r["kind"], len(q), q[0], q[-1])
for l in J["lots"]:
    l["pos"][1] += level(l["pos"])
    if gone(l["pos"]): print("HOUSE in the site", l)
hy = lambda x, z: round(float(H[int((z + S / 2) / 8), int((x + S / 2) / 8)]), 2)
for s in STREETS: J["roads"].append({"kind": "street", "width": suburb.W, "points": [[round(x, 1), hy(x, z), round(z, 1)] for x, z in s["p"]], "bridges": [], "town": "brasswick"})
for l in LOTS: l["pos"] = [round(l["pos"][0], 1), hy(l["pos"][0], l["pos"][2]), round(l["pos"][2], 1)]; J["lots"].append(l)
print("suburbs:", len(STREETS), "streets", len(LOTS), "lots")
# highest-point pyramid
hm0 = np.fromfile(B + "height_max.bin", "<f4"); m = H.reshape(1024, 4, 1024, 4).max((1, 3)); mips = [m]
while mips[-1].shape[0] > 1: q = mips[-1].shape[0] // 2; mips.append(mips[-1].reshape(q, 2, q, 2).max((1, 3)))
hm = np.concatenate([a.ravel() for a in mips]).astype("<f4")
H.tofile(M + "height.bin"); W.tofile(M + "water.bin"); hm.tofile(M + "height_max.bin")
A.tofile(M + "biome_a.bin"); B1.tofile(M + "biome_b.bin"); X1.tofile(M + "aux.bin"); D1.tofile(M + "land_b.bin"); La.tofile(M + "land_a.bin"); json.dump(J, open(M + "land.json", "w"))
Y = json.load(open(M + "layout.json")); Y["water"] = [w for w in Y["water"] if not w["id"].startswith("common_")] + [{"id": l[0], "type": "lake", "center": [l[1], l[2]], "radius": [l[3], l[4]], "level": LAKE_LEVEL} for l in LAKES]
json.dump(Y, open(M + "layout.json", "w"))
# proof: how far from the site is the last changed texel
def box(name, diff):
    q = np.argwhere(diff); c = S / diff.shape[0]
    if len(q) == 0: print(name, "unchanged"); return
    a, b = q.min(0) * c - S / 2, (q.max(0) + 1) * c - S / 2; print(f"{name:12s} {len(q):8d} texels changed, all in x {a[1]:.0f}..{b[1]:.0f}  z {a[0]:.0f}..{b[0]:.0f}")
box("height", H != H0); box("water", W != W0); box("biome_a", (A != A0).any(-1)); box("biome_b", (B1 != B0).any(-1)); box("aux", (X1 != X0).any(-1)); box("land_b", (D1 != D0).any(-1)); box("land_a", (La != La0).any(-1)); box("max", hm[:1 << 20].reshape(1024, 1024) != hm0[:1 << 20].reshape(1024, 1024))
