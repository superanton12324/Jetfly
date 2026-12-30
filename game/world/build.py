# Builds the world maps: landforms, erosion, water, biomes. Run: python3.13 build.py [fresh]
# Stages are cached in JET_CACHE, so shaping work does not repeat the long erosion.
import json, os, sys, time
from geo import *

root = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(root, "maps")
CACHE = os.environ.get("JET_CACHE", "/private/tmp/claude-501/s/606012889289/scratchpad/agents/world"); os.makedirs(CACHE, exist_ok=True)
FRESH = sys.argv[1:] if __name__ == "__main__" else []
L = json.load(open(os.path.join(root, "layout.json"))); T0 = time.time()
W = {w["id"]: w for w in L["water"]}


def log(*a): print(f"{time.time() - T0:6.1f}", *a, flush=True)


def cached(name, fn):
    p = f"{CACHE}/{name}.npz"
    if os.path.exists(p) and not (set(FRESH) & {name, "fresh"}):
        return dict(np.load(p))
    r = fn(); np.savez(p, **r); log("made", name); return r


def capsule(X, Z, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = np.clip(((X - a[0]) * dx + (Z - a[1]) * dz) / (dx * dx + dz * dz), 0, 1)
    return np.hypot(X - a[0] - t * dx, Z - a[1] - t * dz)


# ---------------------------------------------------------------- lines of water
def meander(p, amp, wave):
    d = np.gradient(p[:, :2], axis=0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))])
    slope = -np.gradient(p[:, 2], np.maximum(s, 1e-3) + np.arange(len(s)) * 1e-6)
    a = amp * np.clip(1.4 - slope / .012, 0, 1); a = np.convolve(np.pad(a, 15, mode="edge"), np.ones(31) / 31, "valid")
    o = np.sin(s / wave * 6.283 + 1.3 * np.sin(s / wave * 1.7)) * a * ss(0, 1500, s) * ss(0, 1200, s[-1] - s)
    q = p.copy(); q[:, 0] -= d[:, 1] * o; q[:, 1] += d[:, 0] * o; return q


def smooth_levels(p, k=9):
    l = np.convolve(np.pad(p[:, 2], k, mode="edge"), np.ones(2 * k + 1) / (2 * k + 1), "valid"); p = p.copy(); p[:, 2] = np.minimum.accumulate(l); return p


g = [list(p) for p in W["green_river"]["points"]]; g[0][2] = 430
GREEN = smooth_levels(meander(spline([[-1800, -8450, 430]] + g + [[-7400, 9250, 0]]), 170, 1150))
CANYON = smooth_levels(spline(W["canyon_river"]["points"], 25))
# Two small streams that drain the high lakes; they are added to maps/layout.json.
EAST = smooth_levels(meander(spline([[2300, -10250, 900], [2380, -9880, 899], [2500, -9500, 840], [2700, -8900, 560], [2450, -7900, 260], [2900, -6700, 110], [3700, -5000, 70], [4500, -2600, 52], [4700, 0, 44], [4500, 3000, 36], [3500, 6500, 26], [3700, 9500, 17], [2600, 12200, 8], [2000, 14300, 0], [2000, 15600, 0]]), 140, 950))
MIRROR = smooth_levels(meander(spline([[11000, -9700, 260], [11850, -9350, 259], [12350, -9120, 225], [13300, -8500, 120], [14300, -8300, 45], [15100, -7900, 0], [16000, -7700, 0]]), 110, 800))
RIVERS = {"green_river": (GREEN, 70), "canyon_river": (CANYON, 60), "east_river": (EAST, 36), "mirror_river": (MIRROR, 40)}
# Fjord arms: x, z, half width of the water.
ARMS = {"main": [[-8200, -2600, 1300], [-9000, -4600, 640], [-9100, -6600, 420], [-10500, -8400, 390], [-10300, -10400, 400], [-11300, -12200, 420], [-11000, -14200, 560], [-10600, -16900, 1300]],
        "west": [[-10450, -9300, 390], [-12100, -9900, 330], [-13600, -9000, 360], [-15000, -9300, 560], [-17500, -9000, 1200]],
        "east": [[-10350, -10700, 380], [-8900, -11300, 300], [-7700, -10900, 270], [-6600, -11600, 150]]}
ARMS = {k: spline(v) for k, v in ARMS.items()}


# ---------------------------------------------------------------- shape fields at 32 m
def polyline(x, z, pts):
    return np.minimum.reduce([capsule(x, z, a, b) for a, b in zip(pts, pts[1:])])


SPINE = [(-5400, -10300), (-3700, -11500), (-1200, -12500), (700, -12100), (2300, -12200), (4300, -11300), (6000, -11900)]
SPURS = [[(-3700, -11500), (-4100, -9900), (-3900, -8500)], [(400, -12100), (700, -10600), (300, -9000)], [(-1900, -12300), (-2300, -14300)], [(2600, -12200), (2900, -14200)], [(4300, -11300), (4200, -9300)], [(-4300, -11300), (-5200, -13500)]]
# Bays bite into the outline of the land: x, z, radius.
BAYS = [(-6700, -2200, 1500), (-7000, 5200, 1700), (-4200, 16200, 2300), (1700, 16900, 2700), (-1500, -17200, 2000), (6300, -17000, 2500), (12500, -17300, 2300), (17300, -13500, 2200), (17400, -6300, 2300), (17200, 5800, 2200), (17500, 12500, 2300), (9000, 17600, 2400), (-6900, 13500, 1600), (-6400, -16600, 1700)]


def fields():
    n = 1024; X, Z = grid(n); f = {}
    wx = fbm(X, Z, 5200, 2, 1) * 1300 + fbm(X, Z, 1700, 4, 5) * 620
    wz = fbm(X, Z, 5200, 2, 11) * 1300 + fbm(X, Z, 1700, 4, 15) * 620
    x, z = X + wx, Z + wz
    pn = lambda a, b, p: (np.abs(a) ** p + np.abs(b) ** p) ** (1 / p)
    edge = np.minimum(15600 - pn(x, z, 7), 16150 - np.maximum(np.abs(X), np.abs(Z)))
    for a, b, r in BAYS: edge = smin(edge, np.hypot(X + wx * .8 - a, Z + wz * .8 - b) - r, 500)
    main = x + 5900 + 700 * ss(1500, 4500, z) - 500 * ss(9500, 12000, z)
    fj = 5500 - pn((x + 10500), (z + 9900) * 1.03, 3.0)
    r = np.hypot(X + 11000, Z - 11000); ang = np.arctan2(Z - 11000, X + 11000); k = ss(900, 3500, r)
    volc = 4050 + k * (350 * np.sin(ang * 2 + .6) + 260 * np.sin(ang * 3 - 1)) - np.hypot(X + wx * .8 * k + 11000, Z + wz * .8 * k - 11000)
    arm = np.full((n, n), 1e9, F)
    for p in ARMS.values():
        d, t = polydist(n, p, 2600); arm = np.minimum(arm, d - along(p[:, 2], t))
    arm += fbm(X, Z, 700, 3, 21) * 130
    land = np.maximum(np.minimum(smax(main, fj, 400), edge), volc)
    land = np.minimum(land, np.hypot((X + 6900) * .7, Z - 9150) - 800 + wx * .2)
    f["arm"] = arm; f["land"] = np.minimum(land, arm); f["volc"] = volc; f["fj"] = fj
    # Low ground on the approaches: allowed height rises away from the corridor.
    cx = np.maximum(np.abs(X + wx * .35 * ss(700, 1500, np.abs(X))) - 800, 0); cz = np.maximum(np.abs(Z) - 6700, 0); q = np.hypot(cx, cz * 1.3)
    f["cap"] = 70 + .05 * q + .16 * q * ss(0, 1600, q) + np.maximum(q - 2300 + wx * .5, 0) ** 1.35 * .12; f["tilt"] = ss(13000, 16600, Z + wx * .9 + fbm(X, Z, 2600, 2, 25) * 900)
    f["low"] = ss(100, 2600, q + n01(wx) * 200) * ss(100, 2300, base_dist(X, Z) + wz * .4)
    f["spine"] = polyline(X + wx * .6, Z + wz * .6, SPINE); f["spur"] = np.minimum.reduce([polyline(X + wx * .6, Z + wz * .6, s) for s in SPURS])
    f["alp"] = 2700 - np.minimum(f["spine"], f["spur"] + 500)
    f["aut"] = 4900 - np.hypot(x - 10100, z + 10600)
    f["des"] = 5500 - pn((x - 10700) * 1.0, z * .95, 2.6)
    f["can"] = 5150 - pn(x - 10300, z - 11000, 3)
    f["rw"] = 1250 - polyline(X + wx * .75, Z + wz * .75, [(7500, -5200), (6900, -2500), (7500, 0), (7000, 2300), (7600, 4700)])
    f["re"] = 1700 - polyline(X + wx * .75, Z + wz * .75, [(13300, -5600), (14200, -2600), (13800, 600), (14300, 3000), (13800, 5600)])
    f["salt"] = 1050 - polyline(X + wx * .8, Z + wz * .8, [(10900, -2700), (10400, -900), (10800, 1900)])
    f["bad"] = 1150 - np.hypot((X + wx * .7 - 9900) * .62, Z + wz * .7 - 4650)
    f["dune"] = 1500 - np.hypot((X + wx * .5 - 10700) * .7, Z + wz * .5 + 4300)
    f["isl"] = 4700 - np.hypot(x + 11100, (z - 2500) * 1.05)
    return {k: v.astype(F) for k, v in f.items()}


def n01(a): return a / a.std()


def base_dist(X, Z): return np.hypot(np.maximum(np.abs(X) - 1900, 0), np.maximum(np.abs(Z) - 2600, 0))


def lake_q(n, X, Z, w):
    """1 on the shore, 0 in the middle, with an uneven outline."""
    q = np.hypot((X - w["center"][0]) / w["radius"][0], (Z - w["center"][1]) / w["radius"][1])
    if w["id"] == "crater_lake": return q
    r = w["radius"][0]; return q + (fbm(X, Z, r * .9, 3, 31) * .42 + fbm(X, Z, r * .25, 2, 35) * .08) * ss(0, .6, q)


LAKES = [w for w in L["water"] if w["type"] == "lake"]


def lake_floor(n, X, Z):
    """Lowest allowed ground round each lake: a long gentle slope that holds the water in."""
    o = np.full((n, n), -1000, F)
    for w in LAKES:
        q = lake_q(n, X, Z, w); dq = (q - 1) * min(w["radius"]); g = fbm(X, Z, 500, 3, 33)
        if w["id"] != "crater_lake": o = np.maximum(o, w["level"] + 8 + 10 * g * ss(100, 500, dq) - (.29 + .03 * g) * np.maximum(dq - 160, 0))
    return o


def fixed_water(n, X, Z, land, h):
    """Cells that keep their height during erosion: sea, lakes, rivers, base."""
    fx = land <= 0; h = np.where(fx, 0, h)
    for w in LAKES:
        m = lake_q(n, X, Z, w) < 1; fx |= m; h = np.where(m, w["level"], h)
    for p, wd in RIVERS.values():
        d, t = polydist(n, p, 200); m = (d < (90 if wd == 60 else 45)) & (land > 0); fx |= m; h = np.where(m, along(p[:, 2], t) + (2 if wd == 60 else 0), h)
    return fx, h


# ---------------------------------------------------------------- stage 1: mountains rise and rivers cut, 32 m
def stage1():
    n = 1024; X, Z = grid(n); f = FLD
    n1 = fbm(X, Z, 3800, 3, 41); n2 = fbm(X, Z, 1500, 3, 45); n3 = fbm(X, Z, 700, 3, 47); rid = fbm(X + n1 * 900, Z + n2 * 700, 3600, 4, 51, ridged=True)
    alp = ss(-900, 1300, f["alp"]); fj = ss(-200, 900, f["fj"]); aut = ss(-1500, 1500, f["aut"]); can = ss(-300, 300, f["can"])
    rw = ss(-120, 700, f["rw"]); re = ss(-120, 900, f["re"]); volc = f["volc"] > -300; foot = ss(-3000, 1500, f["alp"])
    spine = np.exp(-(f["spine"] / 900) ** 2); spur = np.exp(-(f["spur"] / 650) ** 2)
    U = 14 + 34 * ss(-.15, .55, n1) + 60 * foot ** 2 + 70 * ss(-2200, 1500, f["aut"]) * (1 + 1.2 * n1)
    U = np.where(volc, 0, U); U = U + (150 + 230 * np.maximum(spine, .75 * spur) + 70 * n2 - U) * alp; U = U + (255 + 140 * n2 + 80 * n1 - U) * fj * (1 - alp)
    for m, v in ((rw, 120 + 130 * n2 + 60 * n1), (re, 190 + 170 * n2 + 80 * n1)): U = U + (np.maximum(v, 25) - U) * m
    U = U * (1 - can * (1 - re)); des = ss(-300, 700, f["des"]) * (1 - np.maximum(rw, re)); U *= 1 - des
    U = np.maximum(U, 0) * f["low"]
    talus = .55 + .6 * alp + .95 * fj * (1 - alp) + .35 * np.maximum(rw, re) + .45 * can - .1 * aut
    talus = talus * (1 + .35 * n3)
    K = np.exp(n3 * .9 + n2 * .5) * (1 - .78 * can) * np.where(volc, .3, 1)
    # Below this drained area slopes stay smooth: rounded hills in soft country, sharp crests in the mountains.
    soft = 7e4 * (1 - np.maximum.reduce([alp, fj, rw, re, can, volc * .93])) + 1500
    h = 25 + U * (1 + 7 * rid) + 25 * n1 * (1 - can)
    plat = 470 + 22 * n2 - 230 * f["tilt"] - 120 * (1 - ss(300, 1500, f["land"] + 500 * n2)); K *= 1 + 3 * can * (1 - ss(600, 1800, f["land"])); h = h * (1 - can) + np.maximum(plat, h) * can
    r = np.hypot(X + 11000, Z - 11000); ang = np.arctan2(Z - 11000, X + 11000)
    cone = 1560 * np.exp(-np.maximum(r - 560 - 60 * np.sin(ang * 2 + 1), 0) / 1500) * ss(-100, 1700, f["volc"]) + (120 * n2 + 160 * n3) * ss(700, 2200, r)
    for a, d, R, up_ in ((.7, 2300, 330, 150), (1.25, 2900, 260, 110), (3.5, 2500, 360, 170), (4.4, 2050, 250, 120), (5.6, 2750, 300, 130)):
        q = np.hypot(X + 11000 - d * np.cos(a), Z - 11000 - d * np.sin(a)) / R; cone += up_ * (np.clip(1.25 - q, 0, 1) - .55 * np.clip(1 - q * 3.2, 0, 1))
    cone = np.where(r < 560, 1250 + (1500 - 1250) * ss(230, 560, r), cone); h = np.where(volc, cone, h)
    h = np.where(f["land"] < 900, h * ss(-50, 900, f["land"]) + 2, h)
    h = 40 + (h - 40) * ss(0, 1500, base_dist(X, Z)); h = np.minimum(h, f["cap"])
    salt = f["salt"] > 0; h = h * (1 - des) + (28 + 14 * n1) * des
    fx, h = fixed_water(n, X, Z, f["land"], h); fx |= base_dist(X, Z) == 0; fx |= salt; h = np.where(salt, 15, h); fx |= r < 620
    fl = lake_floor(n, X, Z); cap = np.maximum(f["cap"], fl); h = np.maximum(h, np.maximum(fl, 0) * (f["land"] > 0)); diff = .02 + .12 * (soft > 3e4)
    for q, (st, jit) in enumerate(((25, 1.0), (75, .3))):
        h = erode(h, fx, U, K, talus, .13, st, S / n, diff=diff, cap=cap, floor=fl, log=log, soft=soft, jitter=jit, seed=q * 100)
    return {"h": h, "U": U.astype(F), "K": K.astype(F), "talus": talus.astype(F), "soft": soft.astype(F)}


# ---------------------------------------------------------------- stage 2: glaciers, fans, finer valleys, 16 m
def ledges(h, X, Z, amount):
    """Hard and soft rock layers: walls alternate between cliffs and ledges."""
    n = h.shape[0]; w = up(fbm(X[::n // 1024, ::n // 1024], Z[::n // 1024, ::n // 1024], 1900, 3, 65), n); b = np.sin((h + w * 420) / 29) * .7 + np.sin((h + w * 420) / 11 + 5 * w) * .35
    return 1 + amount * b


def stage2():
    n = 2048; X, Z = grid(n); f = {k: up2(FLD[k]) for k in ("land", "alp", "fj", "aut", "can", "rw", "re", "des", "salt", "cap", "volc", "spine", "spur")}; rb = base_dist(X, Z)
    s1 = ST1; h = up2(s1["h"]); U, K, talus, soft = (up2(s1[k]) for k in ("U", "K", "talus", "soft"))
    alp = ss(-1200, 1000, f["alp"]); top = h[f["alp"] > 0].max(); log("alpine top before scaling", top)
    h = h * (1 + (2750 / top - 1) * ss(300, 1600, h) * alp)
    fj = ss(-200, 900, f["fj"]) * (1 - alp); h = h + (smin(h, 1150 + 300 * fbm(X, Z, 2600, 2, 61), 260) - h) * fj
    h += fnoise(n, 1.6, 40, 420, 62) * np.clip(U / 200, .02, 1) * 9 * (1 - ss(-300, 300, f["can"])) * (rb > 900)
    fx, h = fixed_water(n, X, Z, f["land"], h); fx |= rb == 0; salt = f["salt"] > 0; fx |= salt; h = np.where(salt, 15, h); fx |= np.hypot(X + 11000, Z - 11000) < 620
    # Broken rock: warped ridges that the next erosion turns into gullies and spurs.
    vol = (f["volc"] > -300) * ss(700, 1500, np.hypot(X + 11000, Z - 11000)); a, b = (up2(fbm(v[0][::2, ::2], v[1][::2, ::2], 900, 3, q)) * 260 for v, q in (((X, Z), 66), ((X, Z), 67)))
    rough = np.clip(U / 170, 0, 1.3) * (1 - ss(-300, 300, f["can"]) * .8) + .45 * vol
    h += (fbm(X + a, Z + b, 620, 4, 68, ridged=True) - .25) * 95 * rough * (~fx); soft = np.maximum(soft * np.where(vol > 0, .3, 1), 900)
    hard = .38 * np.maximum(fj, .45 * alp) + .25 * ss(0, 500, np.maximum(f["rw"], f["re"]))
    talus = talus * ledges(h, X, Z, hard)
    fl = lake_floor(n, X, Z); cap = np.maximum(f["cap"], fl); h = np.maximum(h, 0); h = erode(h, fx, U, K, talus, .13, 8, S / n, cap=cap, floor=fl, log=log, soft=soft)
    # Bend the land a little, away from water, so no slope keeps the straight lines of the grid.
    d, _ = nearest(fx, S / n); k = ss(60, 500, d) * (np.abs(X) < 15900) * (np.abs(Z) < 15900) * ss(300, 1200, rb)
    a = (up2(fbm(X[::2, ::2], Z[::2, ::2], 800, 3, 161)) * 260 + fbm(X, Z, 230, 2, 163) * 45) * k; b = (up2(fbm(X[::2, ::2], Z[::2, ::2], 800, 3, 171)) * 260 + fbm(X, Z, 230, 2, 173) * 45) * k
    h = np.where(fx, h, sample(h, X + a, Z + b).astype(F)); log("bent")
    # Glaciers: wide valley floors along the trunks, bowls at the heads.
    rec, dist, P, A = flow(h, fx, S / n); ice = (alp > .3) & (f["volc"] < 0) | (fj > .3)
    trunk = (A > 1.6e6) & ice & (h > 60); d, i = nearest(trunk, S / n); ht = np.where(trunk, h, 0)
    w = np.clip(.055 * np.sqrt(A.ravel()[i]), 60, 230); q = d / w; u = ht.ravel()[i] + 6 * q ** 2 + 260 * np.maximum(q - 1, 0) ** 2
    g = smin(h, np.where(d < 5 * w, u, 1e5), 40); h = np.where(ice & ~fx, h + (g - h) * np.maximum(alp, fj), h); log("glaciers")
    head = (A > 1.2e5) & (A < 5e5) & (h > 1150) & (alp > .3); c = np.argwhere(head); c = c[np.argsort(-h[head])]; kept = []
    for j, k in c:
        if all((j - a) ** 2 + (k - b) ** 2 > 40 ** 2 for a, b in kept): kept.append((j, k))
    rng = np.random.default_rng(3)
    for j, k in kept:
        R = rng.uniform(190, 330); m = int(R * 2.2 / 16); s = np.s_[max(j - m, 0):j + m, max(k - m, 0):k + m]
        r = np.hypot(X[s] - X[j, k], Z[s] - Z[j, k]) * (1 + .12 * np.sin(np.arctan2(Z[s] - Z[j, k], X[s] - X[j, k]) * 3 + j))
        h[s] = np.minimum(h[s], smin(h[s], h[j, k] + 12 + 30 * (r / R) ** 3 + 2.0 * np.maximum(r - R, 0), 25))
    log("cirques", len(kept))
    h = erode(h, fx, U, K, talus * 1.15, .10, 4, S / n, cap=cap, floor=fl, log=log, seed=50, soft=soft)
    # Alluvial fans: a cone below every canyon mouth of the desert ranges.
    rec, dist, P, A = flow(h, fx, S / n); fan = np.zeros((n, n), F); cnt = 0
    for key in ("rw", "re"):
        m = (f[key] > 0).ravel(); r2 = np.minimum(rec, n * n - 1); out = np.flatnonzero(m & ~m[r2] & (A.ravel() > 2.5e5)); out = out[np.argsort(-A.ravel()[out])]; kept = []
        for o in out:
            j, k = divmod(o, n)
            if any((j - a) ** 2 + (k - b) ** 2 < 32 ** 2 for a, b in kept): continue
            kept.append((j, k)); R = np.clip(800 + .75 * np.sqrt(A.ravel()[o]), 900, 2300); mm = int(R / 16) + 1; s = np.s_[max(j - mm, 0):j + mm, max(k - mm, 0):k + mm]
            r = np.hypot(X[s] - X[j, k], Z[s] - Z[j, k]) / R; fan[s] = np.maximum(fan[s], (15 + .105 * R * np.clip(1 - r, 0, 1) ** 1.55) * (r < 1)); cnt += 1
    log("fans", cnt)
    dm = ss(-100, 500, f["des"]) * (f["can"] < 0); fan = fan * dm + fnoise(n, 1.5, 60, 500, 63) * 1.2 * (fan > 20) * dm
    h = np.where(fan > 15.05, np.maximum(h, fan), h)
    rec, dist, P, A = flow(h, fx, S / n)
    return {"h": h, "A": A, "fan": fan.astype(F), "U": U, "K": K, "talus": talus, "soft": soft, "hard": hard.astype(F)}


# ---------------------------------------------------------------- stage 3: everything at 8 m
STRATA = np.array([[-500, -500], [150, 150], [235, 205], [258, 285], [325, 325], [342, 392], [380, 420], [394, 468], [470, 477], [520, 517], [540, 604], [600, 616], [616, 694], [700, 706], [3000, 3000]], F)


def mesas(X, Z, can, d_river):
    """Heights above the plateau: tables and needles, away from the canyon."""
    rng = np.random.default_rng(12); H = np.zeros_like(can); got = []; nx = fnoise(4096, 1.7, 40, 700, 71)
    for _ in range(4000):
        x, z = rng.uniform(5200, 15000), rng.uniform(6000, 14200); j, i = int((z + S / 2) / 8), int((x + S / 2) / 8)
        big = len(got) < 9; R = rng.uniform(260, 520) if big else rng.uniform(45, 190)
        if can[j, i] < 350 + R or d_river[j, i] < 620 + R: continue
        if any(np.hypot(x - a, z - b) < R + c + 170 for a, b, c in got): continue
        got.append((x, z, R)); m = int((R + 420) / 8); s = np.s_[max(j - m, 0):j + m, max(i - m, 0):i + m]; e = rng.uniform(.6, 1.6); t = rng.uniform(0, 3.14)
        dx, dz = X[s] - x, Z[s] - z; a, b = (dx * np.cos(t) + dz * np.sin(t)) * e ** .5, (dz * np.cos(t) - dx * np.sin(t)) / e ** .5
        sd = R - (np.abs(a) ** 2.6 + np.abs(b) ** 2.6) ** (1 / 2.6) + nx[s] * min(R * .13, 34)
        top = (rng.uniform(98, 118) if R < 80 or rng.random() < .35 else rng.uniform(172, 198)); H[s] = np.maximum(H[s], np.clip(sd * .9 + 75, 0, top))
        if len(got) >= 46: break
    log("mesas", len(got)); return H


def lava(X, Z, h, volc, fine, mid):
    """Side cones, old lava tongues and rough ground on the volcano island (changes h)."""
    for a, d, R, up_ in ((.7, 2300, 300, 130), (1.25, 2900, 230, 95), (3.5, 2500, 330, 150), (4.4, 2050, 240, 110), (5.6, 2750, 280, 120), (5.9, 3150, 190, 70)):
        x, z = -11000 + d * np.cos(a), 11000 + d * np.sin(a); j, i, m = int((z + S / 2) / 8), int((x + S / 2) / 8), 110; s = np.s_[j - m:j + m, i - m:i + m]
        q = np.hypot(X[s] - x, Z[s] - z) / R * (1 + .06 * mid[s]); base = float(np.median(h[j - 12:j + 12, i - 12:i + 12])); c = base + up_ * np.minimum(1.12 - q, .84) - 1.1 * R * np.maximum(q - .85, 0) - up_ * .6 * np.clip(1 - q * 3.6, 0, 1)
        h[s] = smax(h[s], c, 6)
    s = np.s_[int((6300 + S / 2) / 8):int((15700 + S / 2) / 8), 0:int((-6300 + S / 2) / 8)]; w = fnoise(4096, 1.7, 60, 1200, 73)[s] * 90; g = np.zeros_like(h[s])
    for p in ([(-10600, 11500), (-10200, 12600), (-9700, 13300), (-9500, 15000)], [(-10400, 10900), (-9200, 10700), (-8000, 11300), (-6700, 11400)], [(-11300, 10400), (-11700, 9300), (-11300, 8000), (-11500, 6800)]):
        d = polyline(X[s] + w, Z[s] + np.roll(w, 700, 0), p); g = np.maximum(g, ss(150, 105, d) * (13 + 5 * np.sin(d / 9) * ss(120, 60, d)))
    k = ss(150, 700, volc[s]) * ss(700, 1000, np.hypot(X[s] + 11000, Z[s] - 11000)); h[s] += (g * (1 + .25 * fine[s]) + fine[s] * 2.2 + mid[s] * 4) * k


ISLANDS = []  # x, z, radius, height, beach width


def make_islands():
    rng = np.random.default_rng(21); I = [(-11200, 2600, 900, 330, 210), (-9300, 4700, 560, 210, 190), (-13300, 700, 620, 260, 170), (-8900, 500, 380, 120, 220)]
    for cx, cz, k, spread in ((-11900, 4700, 9, 900), (-9700, 1900, 8, 800), (-13600, 2900, 8, 900), (-11400, -200, 9, 900), (-8000, 3000, 5, 800), (-7900, 5900, 5, 700)):
        for _ in range(200):
            if k == 0: break
            x, z = cx + rng.normal() * spread * .7, cz + rng.normal() * spread * .7; R = rng.uniform(70, 230)
            if any(np.hypot(x - a, z - b) < R * 1.1 + c * 1.15 + 60 for a, b, c, *_ in I) or x > -6500: continue
            I.append((x, z, R, rng.uniform(70, 190) * (.7 + R / 400), rng.uniform(0, 1) ** 2 * 130)); k -= 1
    for _ in range(8): I.append((rng.uniform(-14500, -7300), rng.uniform(-1200, 6300), rng.uniform(40, 110), 0, 90))
    return I


def stage3():
    global ISLANDS
    n = 4096; X, Z = grid(n); f = {k: up(v, n) for k, v in FLD.items()}; h = up2(ST2["h"]); A = up2(ST2["A"]); fan = up2(ST2["fan"])
    fine = fnoise(n, 1.35, 16, 260, 81); mid = fnoise(n, 1.7, 60, 900, 82); log("fields 8 m")
    fx, h = fixed_water(n, X, Z, f["land"], h); fx |= (base_dist(X, Z) == 0) | (f["salt"] > 0) | (np.hypot(X + 11000, Z - 11000) < 620); h += fine * np.clip(up2(ST2["U"]) / 40, 0, 4.5) * ~fx
    h = erode(np.maximum(h, 0), fx, 0., up2(ST2["K"]) * .6, up2(ST2["talus"]) * 1.2, .08, 2, 8., jitter=.9, diff=.06, log=log, soft=up2(ST2["soft"]))
    top = h[f["alp"] > 0].max(); h = h * (1 + (2600 / top - 1) * ss(900, 2200, h) * ss(-1200, 600, f["alp"]))
    slope = np.hypot( *np.gradient(blur(h, 24), 8.0)).astype(F)
    can = ss(-250, 200, f["can"]) * (f["rw"] < 0); h += fine * np.clip(slope * 2.5, 0, 2) * (1 - can * .5)
    # Canyon country.
    dc, tc = polydist(n, CANYON, 2600); lev = along(CANYON[:, 2], tc); off = 230 * f["tilt"]
    ms = mesas(X, Z, f["can"], dc); hi = h + mid * 3 * can; hi = np.where(ms > 0, np.maximum(hi, np.minimum(hi, 470) - 5 + ms), hi)
    hi = np.maximum(hi, np.where(dc < 400, lev + 3, 0) * can)
    wob = mid * 7 + off; st = np.interp((hi + wob).ravel(), STRATA[:, 0], STRATA[:, 1]).astype(F).reshape(n, n) - wob
    h = h + (st - h) * can * ss(150, 200, hi + off * .6); log("strata")
    # Badlands: a small landscape of its own with very fine gullies.
    j0 = int((4350 + S / 2) / 8) - 256; i0 = int((10400 + S / 2) / 8) - 320; s = np.s_[j0:j0 + 512, i0:i0 + 640]; b = f["bad"][s]
    pad = np.s_[0:512, 0:640]; side = 640; q = np.zeros((side, side), F); q[pad] = b
    bh = erode(np.where(q > 0, 3 + np.random.default_rng(5).random((side, side)) * 3, 0), q <= 0, 15 * ss(0, 500, q) + 3, 1., .85, .16, 45, 8., diff=.02)
    h[s] = np.maximum(h[s], 0) + bh[pad] * ss(0, 250, b) * (1 - can[s]); log("badlands", bh.max())
    # Dunes: gentle windward side, steep lee side, wandering crests.
    dn = ss(0, 500, f["dune"]) * (1 - ss(60, 150, h)); H2 = 0
    for wave, amp, ang, sd in ((230, 24, .25, 91), (640, 78, -.35, 95)):
        a = X * np.cos(ang) + Z * np.sin(ang); c = Z * np.cos(ang) - X * np.sin(ang)
        wx = up(fbm(*[v[2::4, 2::4] for v in (X, Z)], wave * 3.2, 3, sd), n) * wave * 1.5; t = (a + wx) / wave; k = np.floor(t); t = t - k
        r = up(fbm(a[2::4, 2::4] / 2.0, c[2::4, 2::4], wave * 2.6, 2, sd + 5), n); am = np.clip(.62 + r * 1.3, .05, 1)
        pr = np.where(t < .74, ss(-.35, .74, t) * 1.0 - ss(-.35, .74, np.zeros(1, F)), 0) / (1 - ss(-.35, .74, 0.)); pr = np.where(t < .74, pr, 1 - (t - .74) / .26)
        H2 = np.maximum(H2, pr * am * amp) + np.minimum(H2, pr * am * amp) * .35
    h += H2 * dn; log("dunes")
    # Volcano: crater walls and rim.
    r = np.hypot(X + 11000, Z - 11000); s = np.s_[int((11000 + S / 2 - 2000) / 8):int((11000 + S / 2 + 2000) / 8), int((-11000 + S / 2 - 2000) / 8):int((-11000 + S / 2 + 2000) / 8)]
    a = np.arctan2(Z[s] - 11000, X[s] + 11000); rs = r[s]; rim = 1490 + 45 * np.sin(a * 2 + 1) + 22 * np.sin(a * 5) + 10 * mid[s]; rr = 560 + 60 * np.sin(a * 2 + 1)
    inner = 1250 + (rim - 1250) * np.clip((rs - 268) / (rr - 268), 0, 1) ** 1.25; k = ss(0, 900, rs - rr)
    h[s] = np.where(rs < rr, inner + fine[s] * 3 * ss(300, 420, rs), h[s] * k + np.maximum(rim - (rs - rr) * (.45 + .06 * mid[s]) + fine[s] * 4 * ss(0, 200, rs - rr), 0) * (1 - k))
    lava(X, Z, h, f["volc"], fine, mid)
    # Base plateau and approaches.
    rb = base_dist(X, Z); h = 40 + (h - 40) * ss(0, 1200, rb); fl = lake_floor(n, X, Z); h = smin(h, np.maximum(f["cap"], fl) + 8, 10); h = np.where(f["land"] > 0, np.maximum(h, fl), h)
    # Coast: s is the signed distance to the shore.
    land = f["land"] + fine * 9 + mid * 14; trop = ss(-3600, -1500, Z) * (1 - ss(6500, 8200, Z)) * (1 - ss(-5200, -3500, X)); ISLANDS = make_islands(); Hi = np.zeros((n, n), F)
    si = np.full((n, n), -1e5, F); W1 = fnoise(n, 1.6, 40, 900, 85); W2 = fnoise(n, 1.6, 40, 900, 86)
    for k, (x, z, R, ht, beach) in enumerate(ISLANDS):
        m = int((R * 1.4 + beach + 1500) / 8); j, i = int((z + S / 2) / 8), int((x + S / 2) / 8); s = np.s_[max(j - m, 0):j + m, max(i - m, 0):i + m]; am = min(R * .3, 130)
        dx, dz = X[s] - x + W1[s] * am, Z[s] - z + W2[s] * am; d = np.hypot(dx, dz); t = np.arctan2(dz, dx); sd = R - d
        si[s] = np.maximum(si[s], sd + beach * np.clip(.35 + np.cos(t - k * 2.1), 0, 1.35))
        if ht:
            soft = R > 500; w = 420 if soft else 38; dome = ss(0, 1, sd / w); lump = 1 + .16 * W1[s] + .1 * mid[s]
            Hi[s] = np.maximum(Hi[s], ht * lump * dome * (.72 + .28 * ss(0, 1, sd / R)))
    sh = np.maximum(land, si); d = np.maximum(-sh, 0)
    flat = 1.2 + .035 * np.maximum(sh, 0); beachy = 1 - ss(1.2, 6, np.maximum(slope * 9, 0)) * (land > si)
    lo = np.minimum(h, flat + .10 * np.maximum(sh - 60, 0)); hl = np.where(land > 0, h + (lo - h) * (1 - ss(60, 260, sh)) * beachy * (1 - ss(-200, 300, f["fj"])), 0)
    hl = np.maximum(hl, np.minimum(.02 * np.maximum(sh, 0) + .4, 3)); hl = np.maximum(hl, np.where(si > 0, np.minimum(.4 + .025 * si, 3.2) + Hi, 0))
    # The lagoon floor: shallow round the islands and on a long sand bank, then a drop-off behind a reef.
    Wl = up(fbm(X[2::4, 2::4], Z[2::4, 2::4], 1500, 4, 87), n); Wm = up(fbm(X[2::4, 2::4], Z[2::4, 2::4], 380, 3, 88), n)
    bank = polyline(X + Wl * 1500, Z + Wm * 300, [(-13500, 1100), (-11300, 2500), (-9300, 4500)]) - 1500 + Wm * 350; di = np.maximum(-si, 0)
    es = np.minimum(np.where(si > -9e4, di - 520 - Wl * 500 - Wm * 200, 1e5), np.minimum(bank, d - 260 - Wl * 300)); bar = np.exp(-((es + 60) / 55) ** 2) * 3.2 * ss(-.35, .1, Wm)
    warm = -(.5 + 3.4 * ss(0, 420, d) + 2.4 * Wm * ss(60, 300, d)) + bar; warm = np.minimum(warm, -.35 - .004 * np.minimum(d, 200)) - 9 * ss(-40, 90, es) - 40 * ss(30, 520, es) - 16 * ss(500, 3000, es)
    cold = -(5 * (1 - np.exp(-d / 25)) + 65 * (1 - np.exp(-d / (330 - 210 * ss(-300, 300, f["fj"])))))
    h = np.where(sh > 0, hl * ss(-6, 26, sh) + .25, np.minimum(cold + (warm - cold) * trop, -.02 * np.minimum(d, 20) - .1)); log("coast")
    sea = sh <= 0
    # Salt flat.
    sa = f["salt"]; k = ss(-420, 0, sa) * (fan < 15.3); h = h + (15 - h) * k; h = np.where((sa > 0) & (fan < 15.3), 15, h)
    # Lakes: bed below, ground above the level all round.
    WL = np.where(h < 0, F(0), F(-1000))
    for w in LAKES:
        q = lake_q(n, X, Z, w); dq = (q - 1) * min(w["radius"]); lv = w["level"]
        bed = lv - np.minimum(.3 + .12 * np.maximum(-dq, 0), 6 + 24 * np.clip(1 - q, 0, 1)); bank = lv + .3 + np.minimum(.07 * np.maximum(dq, 0), 9) - .5 * np.maximum(dq - 170, 0)
        near = q < 3; h = np.where(q < 1, bed, np.where(near, np.maximum(h * ss(0, 90, dq) + bank * (1 - ss(0, 90, dq)), bank), h)); WL = np.where(q < 1 + 48 / min(w["radius"]), lv, WL)
    # Rivers.
    for key, (p, wd) in RIVERS.items():
        d, t = polydist(n, p, 520); lv = along(p[:, 2], t); hw = wd / 2 * (1 + .12 * mid); steep = along(-np.gradient(p[:, 2]) * 32 / 25, t); lake = np.zeros_like(sea)
        for w in LAKES: lake |= lake_q(n, X, Z, w) < 1.0
        m = (d < 520) & ~sea & ~lake; e = d - hw
        bed = lv - np.minimum(.4 + .16 * np.maximum(-e, 0), 4.5); bank = lv + .35 + np.minimum(.035 * np.maximum(e, 0), 2.2) + steep * ss(0, 40, e) - .4 * np.maximum(e - 110, 0)
        g = np.where(e < 0, bed, np.maximum(h * ss(8, 110, e) + bank * (1 - ss(8, 110, e)), bank)); h = np.where(m, g, h); WL = np.where(m & (e < 50) & (WL < -999), lv, WL)
    h = np.where(rb <= 0, 40, h)
    # Last guard: ground beside water is never lower than the water.
    wl = np.maximum.reduce([WL[a::2, b::2] for a in (0, 1) for b in (0, 1)]); q = np.maximum.reduce([np.roll(wl, d, (0, 1)) for d in DIRS]); q = np.where(wl < -999, q, -1000); q = np.repeat(np.repeat(q, 2, 0), 2, 1)
    h = np.where(q > -999, np.maximum(h, q + .3), h)
    return {"h": h.astype(F), "WL": WL.astype(F), "A": A.astype(F), "fan": fan, "si": si, "sh": sh.astype(F), "dc": dc}


# ---------------------------------------------------------------- biomes, trees, files
def finish():
    n = 2048; X, Z = grid(n); f = {k: up2(v) for k, v in FLD.items()}; h4, WL4 = ST3["h"], ST3["WL"]; h = down(h4, n)
    j = fnoise(n, 1.3, 40, 700, 101) * 70; sc = np.stack([np.zeros_like(h), f["alp"] - 300 + (h - 350) * 2.2 - 6000 * (Z > -5200), f["des"] - 100, f["can"] + 120, np.minimum(f["isl"] + 200, -1 * f["land"] + 900 + 2e3 * (X < -7500)),
        f["fj"] + 300 - np.maximum(f["alp"], 0) * .4, f["volc"] + 900, f["aut"] - 100])
    sc = sc + np.stack([np.roll(j, k * 311, k % 2) for k in range(8)]); sc = np.where(np.arange(8)[:, None, None] == 3, np.where(f["can"] > 0, np.maximum(sc, f["des"] + 300), sc), sc)
    w = np.exp(np.clip((sc - sc.max(0)) / 90, -30, 0)); w /= w.sum(0)
    gx = np.hypot(*np.gradient(h, 16.0)); A = ST2["A"]; WL = WL4[1::2, 1::2]; wmask = down((WL4 > h4).astype(F), n)
    near = blur((wmask > .3).astype(F), 90); wet = np.clip(ss(2e4, 3e6, A) * .8 * (1 - ss(.3, .9, gx)) + near * 1.6, 0, 1)
    sed = (1 - ss(.03, .22, gx)); sed = np.maximum(sed, ss(15.5, 30, ST2["fan"]) * .85) * (1 - .5 * ss(.2, .5, gx))
    c1 = fbm(X, Z, 900, 3, 111); c2 = fbm(X, Z, 210, 3, 115); clump = c1 + .5 * c2 + .25 * (wet - .3); T = lambda lo, hi: ss(lo, hi, clump)
    line = 1100 + 140 * c1 + 60 * c2; dry = ss(-1500, 1500, (X + 11000) - (Z - 11000))
    si = down(ST3["si"], n); k = [np.maximum(T(.08, .24), .8 * ss(.32, .42, c2) * ss(-.25, .05, c1)) * .95, T(-.42, -.1) * (1 - ss(line - 180, line, h)), 0 * h, .35 * ss(.35, .8, near * 1.6) * T(-.2, .3), T(-.45, -.1) * ss(2.0, 4.5, h),
        T(-.3, .1) * (1 - ss(850, 1050, h)), (T(-.4, 0) * (1 - .85 * dry)) * (1 - ss(700, 950, h)) * ss(2, 6, h), T(-.38, -.05) * (1 - ss(700, 850, h))]
    tree = sum(a * b for a, b in zip(w, k)) * (1 - ss(.75, 1.15, gx)) * (wmask < .02) * ss(1.5, 3, h)
    rb = base_dist(X, Z); clear = np.hypot(np.maximum(np.abs(X) - 420, 0), np.maximum(np.abs(Z) - 4700, 0)); tree *= ss(40, 260, rb) * ss(0, 200, clear)
    q8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); B = q8(np.moveaxis(w, 0, -1)); aux = q8(np.stack([wet, sed, wmask, tree], -1))
    wr = L["water_res"]; WS = np.maximum.reduce([WL4[a::2, b::2] for a in (0, 1) for b in (0, 1)])
    lay = json.loads(json.dumps(L))
    for k, w_ in (("east_river", 36), ("mirror_river", 40)): lay["water"].append({"id": k, "type": "river", "width": w_, "points": []})
    for r in lay["water"]:
        if r["id"] in RIVERS:
            p = RIVERS[r["id"]][0]; r["points"] = [[round(float(v), 1) for v in q] for q in p[::3]] + [[round(float(v), 1) for v in p[-1]]]
    files = {"height.bin": h4.tobytes(), "water.bin": WS.astype(F).tobytes(), "biome_a.bin": np.ascontiguousarray(B[..., :4]).tobytes(), "biome_b.bin": np.ascontiguousarray(B[..., 4:]).tobytes(), "aux.bin": aux.tobytes(), "layout.json": json.dumps(lay).encode()}
    M = down(h4, L["max_res"], "max"); mips = [M.tobytes()]
    while M.shape[0] > 1: M = down(M, M.shape[0] // 2, "max"); mips.append(M.tobytes())
    files["height_max.bin"] = b"".join(mips); pid = os.getpid()
    for k, v in files.items(): open(f"{OUT}/{k}.{pid}.tmp", "wb").write(v)
    for k in files: os.replace(f"{OUT}/{k}.{pid}.tmp", f"{OUT}/{k}")
    log("maps written", float(h4.min()), float(h4.max()))


if __name__ == "__main__":
    FLD = cached("fields", fields); ST1 = cached("st1", stage1); ST2 = cached("st2", stage2); ST3 = cached("st3", stage3); finish()
