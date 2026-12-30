# Checks the finished maps and writes routes.json: flyable lines and good views.
import heapq, json, os, sys
from geo import *

root = os.path.dirname(os.path.abspath(__file__)); M = os.environ.get("MAPS") or root + "/maps"
H = np.fromfile(M + "/height.bin", F).reshape(4096, -1); WL = np.fromfile(M + "/water.bin", F).reshape(2048, -1); L = json.load(open(M + "/layout.json"))
W4 = np.repeat(np.repeat(WL, 2, 0), 2, 1); TOP = np.maximum(H, W4); W = {w["id"]: w for w in L["water"]}; bad = 0
top = lambda x, z: sample(TOP, x, z)


def check(name, ok, info=""):
    global bad
    bad += not ok; print("ok  " if ok else "FAIL", name, info)


def resample(p, step):
    p = np.asarray(p, float); s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, [0, -1]], axis=0).T))])
    t = np.linspace(0, s[-1], max(2, int(s[-1] / step))); return np.stack([np.interp(t, s, c) for c in p.T], 1)


def route(xz, agl, step=200, ceil=None):
    """Adds flight height, free width each side at that height, and the height of the walls."""
    p = resample(xz, step); d = np.gradient(p, axis=0); d /= np.hypot(*d.T)[:, None]; n = np.stack([-d[:, 1], d[:, 0]], 1)
    o = np.arange(-1600, 1601, 8.)[None]; T = top(p[:, :1] + n[:, :1] * o, p[:, 1:] + n[:, 1:] * o); c = o.shape[1] // 2
    y = np.max(T[:, c - 4:c + 5], 1) + agl; k = np.ones(5) / 5
    y = np.maximum(np.convolve(np.pad(y, 2, mode="edge"), k, "valid"), y - agl * .4)
    hit = T > y[:, None] - 15; r = np.where(hit[:, c:].any(1), hit[:, c:].argmax(1) * 8., 1600); l = np.where(hit[:, :c + 1][:, ::-1].any(1), hit[:, :c + 1][:, ::-1].argmax(1) * 8., 1600)
    w = np.minimum(T[:, :c].max(1), T[:, c:].max(1)); ang = np.arctan2(d[:, 1], d[:, 0]); turn = np.abs((np.diff(ang) + np.pi) % (2 * np.pi) - np.pi)
    seg = np.hypot(*np.diff(p, axis=0).T); rad = float((seg / np.maximum(turn, 1e-4)).min())
    r3 = lambda a: [round(float(v), 1) for v in a]
    return {"points": [r3(v) for v in zip(p[:, 0], y, p[:, 1])], "ground": r3(top(p[:, 0], p[:, 1])), "free_right": r3(r), "free_left": r3(l), "wall_top": r3(w), "min_turn_radius": round(rad), "length": round(float(seg.sum()))}


def walk(a, b, hard=260., cell=128):
    """Cheapest way through low ground (Dijkstra on a coarse grid), then smoothed."""
    n = int(S / cell); G = down(TOP, n, "mean"); G = np.maximum(G, 0); ij = lambda p: (int((p[1] + S / 2) / cell), int((p[0] + S / 2) / cell)); s, e = ij(a), ij(b)
    D = {s: 0.}; P = {}; q = [(0., s)]
    while q:
        d, c = heapq.heappop(q)
        if c == e: break
        if d > D[c]: continue
        for dy, dx in DIRS:
            t = (c[0] + dy, c[1] + dx)
            if not (0 <= t[0] < n and 0 <= t[1] < n): continue
            nd = d + (dy * dy + dx * dx) ** .5 * (1 + (G[t] / hard) ** 2)
            if nd < D.get(t, 1e18): D[t] = nd; P[t] = c; heapq.heappush(q, (nd, t))
    r = [e]
    while r[-1] != s: r.append(P[r[-1]])
    p = np.array(r[::-1], float); p = np.stack([(p[:, 1] + .5) * cell - S / 2, (p[:, 0] + .5) * cell - S / 2], 1)
    for _ in range(6): p[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
    return p


if __name__ == "__main__":
    from build import ARMS, LAKES
    R = {}
    can = np.array(W["canyon_river"]["points"]); R["canyon"] = route(can[:, :2], 90)
    inland = lambda p: p[(np.abs(p[:, 0]) < 15600) & (np.abs(p[:, 1]) < 15600)][:, :2]
    for k in ARMS: R["fjord_" + k] = route(inland(ARMS[k]), 70)
    R["green_river"] = route(np.array(W["green_river"]["points"])[:, :2], 80)
    R["alps_north"] = route(walk((-1800, -8800), (1500, -15800)), 150); R["alps_east"] = route(walk((-1200, -9000), (9000, -9600)), 150); R["alps_west"] = route(walk((-2300, -8700), (-7300, -10950)), 150)
    R["desert_run"] = route([[10300, -5600], [10500, -2300], [10650, 1800], [10500, 5200]], 60); R["islands"] = route(walk((-8300, 6800), (-13800, -900), 6), 50)
    R["coast_to_volcano"] = route(walk((-6900, 9200), (-11000, 15800), 60), 80)
    views = [["alps from the lake", [-1500, 260, -7000], [-600, 1500, -11500]], ["high alps", [-4500, 900, -9500], [800, 1700, -11600]], ["fjord entrance", [-9000, 160, -3600], [-9200, 500, -7500]], ["fjord bend", [-10000, 260, -7900], [-10600, 500, -11000]],
             ["salt flat", [10500, 120, 3200], [10500, 60, -3000]], ["dunes at dawn", [9000, 160, -5200], [10800, 20, -4300]], ["badlands", [9300, 180, 3500], [10700, 60, 4700]], ["canyon mouth", [5600, 260, 14100], [8400, 250, 12700]], ["canyon rim", [11300, 260, 9900], [10000, 150, 12300]],
             ["buttes", [6200, 140, 9000], [9500, 560, 9800]], ["lagoon", [-7600, 380, 6400], [-11500, 0, 2500]], ["island gap", [-12600, 60, 5400], [-11400, 80, 3300]], ["volcano", [-7300, 500, 7500], [-11000, 900, 11000]], ["crater", [-10200, 1250, 10100], [-11000, 1250, 11000]],
             ["mirror lake", [11800, 90, -8200], [9300, 300, -10600]], ["river valley", [-3300, 120, 7600], [-2600, 40, 3000]], ["home", [-1700, 350, 3600], [200, 40, 0]]]
    R["views"] = [{"name": a, "cam": [b[0], round(float(top(b[0], b[2])) + b[1], 1), b[2]], "look": c} for a, b, c in views]
    R["about"] = "points are x, y (suggested flight height), z every 200 m. ground: surface below. free_left/free_right: metres to the first wall at that height (max 1600). wall_top: height of the lower side wall."
    tmp = f"{root}/routes.json.{os.getpid()}"; json.dump(R, open(tmp, "w")); os.replace(tmp, root + "/routes.json")
    # Checks.
    X, Z = grid(4096); rb = np.hypot(np.maximum(np.abs(X) - 1900, 0), np.maximum(np.abs(Z) - 2600, 0))
    check("airfield is flat at 40 inside the fence", np.all(H[np.maximum(np.abs(X - 286) - 1205, np.abs(Z) - 2319) <= 6] == 40)); m = (np.abs(X) < 600) & (np.abs(Z) < 6500); check("approach below 90 m", H[m].max() <= 90, f"max {H[m].max():.0f}")
    check("height range", H.min() >= -80 and H.max() < 2700, f"{H.min():.0f}..{H.max():.0f}, alps {H[(np.abs(X) < 7000) & (Z < -8000)].max():.0f}")
    for k in ("canyon", "fjord_main", "fjord_west"):
        r = R[k]; w = np.minimum(r["free_left"], r["free_right"]); wl = np.array(r["wall_top"]) - np.array(r["ground"])
        print(f"     {k}: {r['length']} m, free each side at flight height min {w.min():.0f} mean {w.mean():.0f}, wall height median {np.median(wl):.0f} max {wl.max():.0f}, tightest turn {r['min_turn_radius']} m"); check(k + " width", w.min() >= 60)
    p = resample(can[:, :2], 25); d = np.gradient(p, axis=0); d /= np.hypot(*d.T)[:, None]; g0 = np.interp(np.arange(len(p)), np.linspace(0, len(p) - 1, len(can)), can[:, 2]); inside = p[:, 1] < 13500
    e = [np.max(top(p[:, 0] - d[:, 1] * o, p[:, 1] + d[:, 0] * o)[inside] - g0[inside]) for o in (-60, -30, 0, 30, 60)]; check("canyon floor 120 m wide", max(e) < 18, f"highest floor {max(e):.1f} m above river")
    for k in ("green_river", "canyon_river", "east_river", "mirror_river"):
        q = np.array(W[k]["points"]); check(k + " runs downhill", np.all(np.diff(q[:, 2]) <= 1e-6)); r = resample(q, 20); r = r[(np.abs(r[:, 1]) < 16300) & (r[:, 2] > .3)]; r = r[r[:, 2] < {"g": 425, "e": 880, "m": 250}.get(k[0], 999)]
        g = sample(H, r[:, 0], r[:, 1]); check(k + " bed below level", np.all(g < r[:, 2]), f"worst {np.max(g - r[:, 2]):.2f}")
    # Every edge of the water map must lie under ground, or water would hang in the air.
    dry = WL < -999; HM = down(H, 2048, "min"); lo = np.full(WL.shape, 1e9, F)
    for dy, dx in DIRS: q = np.roll(WL, (dy, dx), (0, 1)); lo = np.where(q > -999, np.minimum(lo, HM - q), lo)
    f = dry & (lo < 0); f[[0, -1]] = 0; f[:, [0, -1]] = 0; c = np.argwhere(f); check("water edges hidden", len(c) == 0, f"{len(c)} open cells " + str([[int(k * 16 - S / 2), int(j * 16 - S / 2)] for j, k in c[::max(1, len(c) // 6)]]))
    a = WL[:, 1:]; b = WL[:, :-1]; m = (a > -999) & (b > -999) & (np.abs(a - b) > 6); print("     level jumps between neighbours:", int(m.sum())); print("routes written, failures:", bad)
