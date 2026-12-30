# The road network: least-cost lines between places, joined where they meet.
from land_base import *
from land_streams import blur1
N = 2048; CELLM = 16.
WIDTH = {"main": 8., "country": 6., "track": 3.5, "street": 6.}


class Net:
    def __init__(s, st, log):
        s.log = log; s.roads = []; s.h = down(H0, N).astype(F); s.h = np.ascontiguousarray(s.h * .5 + blur(s.h, 14) * .5); s.S = Lines(4096); [s.S.add(q["p"], q["w"] / 2) for q in st]
        X, Z = grid(N); sl = np.hypot(*np.gradient(blur(s.h, 14), CELLM)); m = 1 + (sl / .34) ** 2 + .25 * np.clip(fnoise(N, 1.5, 150, 900, 501), -1, 2); m = np.maximum(m, .7)
        wet = down(WET4.astype(np.uint8), N, "max") > 0
        big = np.zeros((N, N), bool)            # sea and lakes are closed, rivers cost as much as a bridge
        near_sea, _ = nearest(wet, CELLM)
        riv = np.zeros((N, N), bool); L = Lines(N, 100.)
        for w in LAY["water"]:
            if w["type"] == "river" and len(w["points"]): L.add(np.array(w["points"], float), 8.)
        riv = wet & (L.D < 70) & (WL > .3); big = wet & ~riv; m = np.where(near_sea < 24, m + 2.5, m); m = np.where(riv, 9., m); m = np.where(big, -1, m)
        m = np.where(~wet & (WL > -999) & (s.h < WL + .5), m + 3, m)
        d = down(s.S.D, N, "min"); m = np.where((d < 14) & ~wet, m + 2.2, m); m = np.where(s.h > 1500, m + 3, m)
        m = np.where((np.abs(X) < 420) & (np.abs(Z) < 4700) | (fence(X, Z) < 22), -1, m); m = np.where((np.abs(X) < 420) & (np.abs(Z) < 7500) & (m > 0), m + 1.5, m)
        g = (np.abs(X - 1515) < 30) & (np.abs(Z - 60) < 14); m = np.where(g, 1, m)
        for x, z, r in CIRC: m = np.where((np.hypot(X - x, Z - z) < r + 12) & (m > 0), m * 2.5 + 1, m)
        s.m = np.ascontiguousarray(m.astype(F)); s.R = Lines(4096); s.owner = np.full(N * N, -1, np.int64); s.wet = wet; s.big = big; s.riv = riv; s.fixed = {}; s.shut = []; s.pts = {}

    def add(s, p, kind, width=None, **k):
        """Stores a road and makes it cheap to follow for the next ones."""
        p = np.asarray(p, float); w = width or WIDTH[kind]; r = dict(kind=kind, width=w, p=p, **k); s.roads.append(r); s.R.add(p, w / 2); i = len(s.roads) - 1
        for x, z in resample(p[:, :2], 2.5): s.pts.setdefault((int(x // 32), int(z // 32)), []).append((x, z, w / 2))
        q = resample(np.column_stack([p[:, :2], np.arange(len(p))]), 8)
        c = ((q[:, 1] + S / 2) / CELLM).astype(int) * N + ((q[:, 0] + S / 2) / CELLM).astype(int); s.owner[c] = i * 10000 + np.round(q[:, 2]).astype(int); return r

    def deck(s, id_):
        """A landmark bridge: fixed line, its height on the routing grid."""
        a, b = np.array(SITES[id_]["a"]), np.array(SITES[id_]["b"]); d = (b - a)[[0, 2]]; d /= np.hypot(*d); y = SITES[id_]["deck"]
        a2 = a[[0, 2]] - d * 6; b2 = b[[0, 2]] + d * 6; k = max(int(np.hypot(*(b2 - a2)) / 12), 2); p = a2 + (b2 - a2) * np.linspace(0, 1, k + 1)[:, None]
        r = s.add(p, "main", 7., fixed=True, landmark=id_, bridge_all=True, deck=y); q = resample(p, 8)
        c = ((q[:, 1] + S / 2) / CELLM).astype(int) * N + ((q[:, 0] + S / 2) / CELLM).astype(int)
        X, Z = grid(N); t = (X - a[0]) * d[0] + (Z - a[2]) * d[1]; o = np.abs((X - a[0]) * d[1] - (Z - a[2]) * d[0]); gap = y - s.h      # no way on or off the deck between its ends
        s.m = np.ascontiguousarray(np.where((t > 14) & (t < np.hypot(*(b - a)[[0, 2]]) - 14) & (o < 46) & (gap > 3) & (gap < 60), -1, s.m).astype(F)); mid = c[len(c) // 2]
        if y - s.h.ravel()[mid] > 30:       # high above the ground: only its ends belong to the grid, roads may pass below
            s.owner[c[2:-2]] = -1; c = np.concatenate([c[:2], c[-2:]])
        s.h.ravel()[c] = y; s.m.ravel()[c] = .4; s.fixed[id_] = (p[0], p[-1]); return r

    def way(s, a, goal, kind, limit=1e9, steep=1.):
        """Cells from a to the first goal cell, or None. Existing roads are cheap to use."""
        g0, gm = {"main": (.045, .10), "country": (.055, .12), "track": (.075, .15), "street": (.07, .13)}[kind]; m = np.where(s.owner.reshape(N, N) >= 0, np.minimum(np.abs(s.m), 1) * .3, s.m).astype(F)
        a = cellof(*a, N); path = np.empty(20000, np.int32); f = np.ascontiguousarray(goal.astype(np.uint8))
        if m.ravel()[a] < 0: m.ravel()[a] = 3
        k = C.route(N, fl(CELLM), ptr(s.h), ptr(m), a, ptr(f), fl(g0), fl(gm * steep), fl(limit), ptr(path), 20000); return path[:k][::-1].copy() if k > 1 else None

    def snap(s, c):
        """The road point nearest to a cell on the network."""
        for r in range(0, 4):
            for dz in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    o = s.owner[np.clip(c + dz * N + dx, 0, N * N - 1)]
                    if o >= 0:
                        p = s.roads[o // 10000]["p"]; return p[min(o % 10000, len(p) - 1), :2]
        return None

    def join(s, a, b, kind, goal=None, limit=1e9, width=None, stop=None, start=None, most=3., **k):
        """Builds the missing parts of the way from a to b (or to the goal cells). Returns True when a way exists."""
        if goal is None: goal = np.zeros(N * N, np.uint8); goal[cellof(*b, N)] = 1
        c = None; far = 1e9; lo = 0
        for st_ in (1., 1.4, 2., 3.):       # as gentle as the ground allows, unless the way round gets absurd
            if st_ > most: break
            d = s.way(a, goal, kind, limit, st_)
            if d is None: continue
            q = xz(d, N); l = arc(q)[-1]; o = np.hypot(*(q[0] - q[-1]))
            if l < far * .45: c = d; far = l; lo = st_
            if l < 3.2 * o + 2500: break
        if c is None: return False
        if lo > 1.9:
            g = np.abs(np.diff(blur1(s.h.ravel()[c], 5))) / np.maximum(np.hypot(*np.diff(xz(c, N), axis=0).T), 1)
            if np.percentile(g, 80) > .26: return False
        o = s.owner.reshape(N, N); on = o >= 0; nr = on.copy()
        for dy, dx in DIRS: nr |= np.roll(on, (dy, dx), (0, 1))
        t = nr.ravel()[c]; i = 0; made = 0
        while i < len(c):
            if t[i]: i += 1; continue
            j = i
            while j + 1 < len(c) and not t[j + 1]: j += 1
            lo, hi = max(i - 1, 0), min(j + 1, len(c) - 1); p = xz(c[lo:hi + 1], N).astype(float); e0 = s.snap(c[lo]) if t[lo] else None; e1 = s.snap(c[hi]) if t[hi] else None
            if len(p) >= 3 and (j - i >= 2 or e0 is None or e1 is None):
                if e0 is not None: p[0] = e0
                elif lo == 0 and start is not None: p[0] = start
                if e1 is not None: p[-1] = e1
                elif hi == len(c) - 1 and b is not None: p[-1] = b
                if stop is not None:         # ends at the edge of a landmark's own ground
                    q = np.hypot(p[:, 0] - b[0], p[:, 1] - b[1]) > stop
                    if not q.any(): i = j + 1; continue
                    if not q[-1]: p = p[:np.flatnonzero(q)[-1] + 1]
                if len(p) >= 3:
                    p = smooth(resample(smooth(p, 2), 16), 3)
                    if s.blocked(p, WIDTH[kind] / 2 + 1.5): i = j + 1; continue
                    s.add(p, kind, width, **k); made += 1
            i = j + 1
        return True

    def close(s, x, z, f, w, d):
        """A building lot: later roads keep off."""
        s.shut.append((x, z, f[0], f[1], w, d)); r = np.array([-f[1], f[0]]); a, b = np.meshgrid(np.linspace(-.5, .5, 5), np.linspace(-.5, .5, 5)); q = np.array([x, z]) + a.reshape(-1, 1) * r * (w + 8) + b.reshape(-1, 1) * np.array(f) * (d + 8)
        c = ((q[:, 1] + S / 2) / CELLM).astype(int) * N + ((q[:, 0] + S / 2) / CELLM).astype(int); c = c[s.owner[c] < 0]; s.m.ravel()[c] = -1

    def blocked(s, p, m):
        """True when a line comes nearer than m to a lot."""
        if not s.shut: return False
        L = np.array(s.shut); q = resample(p[:, :2], 3); L = L[(L[:, 0] > q[:, 0].min() - 60) & (L[:, 0] < q[:, 0].max() + 60) & (L[:, 1] > q[:, 1].min() - 60) & (L[:, 1] < q[:, 1].max() + 60)]
        for x, z, a, b, w, d in L:
            u = np.abs((q[:, 0] - x) * a + (q[:, 1] - z) * b) - d / 2; v = np.abs(-(q[:, 0] - x) * b + (q[:, 1] - z) * a) - w / 2
            if (np.maximum(u, v) < m).any(): return True
        return False

    def on_lot(s, x, z, f, w, d, m):
        """True when a road edge comes nearer than m to a lot (exact, unlike the 8 m distance map)."""
        r = np.hypot(w, d) / 2 + 8; q = [v for a in range(int((x - r) // 32), int((x + r) // 32) + 1) for b in range(int((z - r) // 32), int((z + r) // 32) + 1) for v in s.pts.get((a, b), ())]
        if not q: return False
        q = np.array(q); u = np.abs((q[:, 0] - x) * f[0] + (q[:, 1] - z) * f[1]) - d / 2; v = np.abs(-(q[:, 0] - x) * f[1] + (q[:, 1] - z) * f[0]) - w / 2; return bool((np.maximum(u, v) < q[:, 2] + m).any())

    def rebuild(s):
        """Distances and network cells again, after roads were shortened or removed."""
        r = s.roads; s.roads = []; s.R = Lines(4096); s.owner[:] = -1; s.pts = {}; [s.add(q["p"], q["kind"], q["width"], **{k: v for k, v in q.items() if k not in ("p", "kind", "width")}) for q in r]

    def comp_goal(s): return (s.owner >= 0).astype(np.uint8)

    def finish(s, st):
        """Heights, bridges and culverts for all roads. st = streams."""
        P = np.concatenate([segs(q["p"], q["w"] / 2) for q in st]); lev = np.concatenate([(q["p"][:-1, 2] + q["p"][1:, 2]) / 2 for q in st]); K = np.floor(P[:, :2] / 128).astype(int); cell = {}; who = [(i, j) for i, q in enumerate(st) for j in range(len(q["p"]) - 1)]; run = [arc(q["p"]) for q in st]; gaps = {}
        for i, k in enumerate(map(tuple, K)): cell.setdefault(k, []).append(i)
        s.culverts = []; s.crossed = []
        for r in s.roads:
            p = r["p"][:, :2]; q = [p[0]]; brid = []
            if r.get("bridge_all"):
                r["p"] = np.column_stack([p[:, 0], np.full(len(p), r["deck"]), p[:, 1]]); r["bridges"] = [[0, len(p) - 1]]; continue
            cross = []; s0 = arc(p)
            for i in range(len(p) - 1):
                a, b = p[i], p[i + 1]; d = b - a; l = np.hypot(*d)
                if l < 1e-6: continue
                for kx in range(int(np.floor((min(a[0], b[0]) - 40) / 128)), int(np.floor((max(a[0], b[0]) + 40) / 128)) + 1):
                    for kz in range(int(np.floor((min(a[1], b[1]) - 40) / 128)), int(np.floor((max(a[1], b[1]) + 40) / 128)) + 1):
                        for n in cell.get((kx, kz), ()):
                            c = P[n, :2]; e = P[n, 2:4] - c; det = d[0] * e[1] - d[1] * e[0]
                            if abs(det) < 1e-6: continue
                            t = ((c[0] - a[0]) * e[1] - (c[1] - a[1]) * e[0]) / det; u = ((c[0] - a[0]) * d[1] - (c[1] - a[1]) * d[0]) / det
                            if 0 <= t < 1 and 0 <= u < 1:
                                sn = max(abs(det) / l / np.hypot(*e), .35); w = float(P[n, 4] + P[n, 5]); cross.append((s0[i] + t * l, w / sn, w, a + d * t, e / np.hypot(*e), float(lev[n]), n, u, sn))
            cross.sort(key=lambda v: v[0]); L = s0[-1]; spans = []
            for at, ws, w, c, e, y, n, u, sn in cross:
                if w < 4.6 or at < 10 or at > L - 10:
                    if not s.culverts or min(np.hypot(c[0] - v["pos"][0], c[1] - v["pos"][2]) for v in s.culverts[-6:]) > 6: 
                        l = min((r["width"] + 11) / sn, 34)
                        while l < 34 and min(s.R.edge(*(c + e * l / 2)), s.R.edge(*(c - e * l / 2))) < 4.5: l += 2
                        i, j = who[n]; q = st[i]["p"]; o = run[i][j] + u * (run[i][j + 1] - run[i][j]); gaps.setdefault(i, []).append((o - l / 2, o + l / 2)); f = lambda v: [float(np.interp(v, run[i], q[:, k])) for k in (0, 2, 1)]
                        s.culverts.append({"pos": [c[0], y, c[1]], "dir": [e[0], e[1]], "width": max(w, 1.2) + .4, "len": l, "ends": [f(o - l / 2), f(o + l / 2)]})
                else: spans.append([at - ws / 2 - 5, at + ws / 2 + 5, y])
            t = np.arange(0, L, 4.); x = np.interp(t, s0, p[:, 0]); z = np.interp(t, s0, p[:, 1]); wv = near(WL4, x, z); wt = (wv > sample(H0, x, z) + .02) & (wv > -999); i = 0
            while i < len(t):
                if wt[i]:
                    j = i
                    while j + 1 < len(t) and wt[j + 1:j + 4].any(): j += 1
                    spans.append([t[i] - 7, t[min(j, len(t) - 1)] + 7, float(wv[i:j + 1].max())]); i = j
                i += 1
            spans.sort(); mg = []
            for a in spans:
                a = [max(a[0], .5), min(a[1], L - .5), a[2]]
                if a[1] - a[0] < 4: continue
                if mg and a[0] < mg[-1][1] + 12: mg[-1][1] = max(mg[-1][1], a[1]); mg[-1][2] = max(mg[-1][2], a[2])
                else: mg.append(a)
            keep = [v for v in s0 if not any(a - 3 < v < b + 3 for a, b, _ in mg) or v in (0, L)]; k = set(np.round(keep, 3))
            for a, b, _ in mg:
                n = max(int(np.ceil((b - a) / 14)), 1); k |= set(np.round(np.linspace(a, b, n + 1), 3))
            k = np.array(sorted(k)); q = np.stack([np.interp(k, s0, p[:, 0]), np.interp(k, s0, p[:, 1])], 1); y = sample(H0, q[:, 0], q[:, 1]).astype(float); r["bridges"] = []
            for a, b, l in mg:
                i, j = int(np.argmin(np.abs(k - a))), int(np.argmin(np.abs(k - b))); r["bridges"].append([i, j, l])
            r["p"] = np.column_stack([q[:, 0], y, q[:, 1]])
        s.whole = st; return split(st, gaps)


def split(st, gaps):
    """The open water stops at the culverts under roads."""
    out = []
    for i, q in enumerate(st):
        s = arc(q["p"]); at = 0.; p = np.column_stack([q["p"], q["w"]])
        for a, b in sorted(gaps.get(i, [])) + [(s[-1], s[-1])]:
            if a - at > 8:
                k = np.concatenate([[at], s[(s > at + 1) & (s < a - 1)], [a]]); v = np.stack([np.interp(k, s, c) for c in p.T], 1); out.append(dict(q, p=v[:, :3], w=v[:, 3]))
            at = max(at, b)
    return out


def places(net, log):
    """Where people would settle: gentle ground, near the wanted spot, by water when asked for."""
    n = 1024; h = down(H0, n); sl = np.hypot(*np.gradient(h, 32.)); X, Z = grid(n); wet = down(WET4.astype(F), n); out = []; dw, _ = nearest(wet > .5, 32.)
    want = [("Kingsford", "grass", (-2000, 5600), 1300, 520, "town", 330), ("Saltmouth", "grass", (-6150, 2900), 2600, 400, "port", 140),
            ("Fernau", "alpine", (-700, -7300), 1500, 190, "village", 0), ("Obertal", "alpine", (3300, -8200), 1700, 150, "hamlet", 0), ("Northlea", "grass", (1500, -4700), 1500, 230, "village", 0),
            ("Eastbrook", "grass", (4600, 1200), 1500, 230, "village", 0), ("Thornby", "grass", (2600, 13200), 2000, 210, "village", 0), ("Westhope", "grass", (-4700, -1800), 1300, 170, "hamlet", 0),
            ("Nordvik", "fjord", (-7300, -5200), 1900, 160, "village", 130), ("Sundal", "fjord", (-9000, -12500), 5000, 90, "hamlet", 90), ("Maple Hollow", "autumn", (12300, -8000), 2200, 200, "village", 0),
            ("Birch Landing", "autumn", (9800, -8300), 3200, 170, "hamlet", 170), ("Dry Wells", "desert", (9000, 3600), 1700, 150, "village", 0), ("Borax Junction", "desert", (9300, -5300), 1500, 120, "hamlet", 0),
            ("Red Rim", "canyon", (8200, 9900), 1700, 170, "village", 0), ("Palm Sound", "coast", (-11200, 2500), 1300, 130, "hamlet", 140), ("Ash Harbour", "volcanic", (-8200, 12800), 1800, 160, "village", 150)]
    for name, reg, (x, z), rad, R, kind, shore in want:
        s1 = blur(np.minimum(sl, .6), R * .55); wb = blur((wet > .3).astype(F), R * .5); d = np.hypot(X - x, Z - z); c = d / rad * .5 + s1 * 16 + 9 * np.maximum(wb - (.18 if shore else .02), 0) + np.where(near(BIO, X, Z)[..., REG.index(reg)] < 120, .7, 0)
        if shore: c = c + np.abs(dw - shore * (1.15 if kind == "town" else 1)) / 260
        c = np.where((d > rad) | (wet > .1) | (h > 1150) | (h < 2.2), 1e9, c); c = np.where((np.abs(X) < 700 + R) & (np.abs(Z) < 8200), 1e9, c)
        for a, b, r in CIRC: c = np.where(np.hypot(X - a, Z - b) < r + R * .9 + 40, 1e9, c)
        for o in out: c = np.where(np.hypot(X - o["center"][0], Z - o["center"][2]) < 900, 1e9, c)
        i = int(np.argmin(c))
        if c.ravel()[i] > 1e8: log("no place for", name); continue
        px, pz = xz(i, n); out.append({"id": name.lower().replace(" ", "_"), "name": name, "region": reg, "center": [float(px), float(sample(H0, px, pz)), float(pz)], "radius": R, "kind": kind}); log(f"{name:15s} {px:.0f},{pz:.0f} y {out[-1]['center'][1]:.0f} slope {s1.ravel()[i]:.3f} shore {dw.ravel()[i]:.0f}")
    return out


def near_slope(h, x, z): return float(sample(h, x + 20, z) - sample(h, x - 20, z)) / 40, float(sample(h, x, z + 20) - sample(h, x, z - 20)) / 40


def network(st, log):
    net = Net(st, log)
    for id_ in ("canyon_bridge", "stone_bridge", "covered_bridge", "fjord_bridge"): net.deck(id_)
    for r in PL["roads"]: net.add(np.array(r["points"]), "country" if r["kind"] == 0 else "track", 6.5 if r["kind"] == 0 else 5., fixed=True, landmark=r["from"] + "-" + r["to"])
    T = places(net, log); P = {t["id"]: (t["center"][0], t["center"][2]) for t in T}; P.update({k: (v["pos"][0], v["pos"][2]) for k, v in SITES.items()}); P["gate"] = (1512., 60.)
    P["cb_a"], P["cb_b"] = net.fixed["canyon_bridge"]; P["cov_a"], P["cov_b"] = net.fixed["covered_bridge"]; P["sb_a"], P["sb_b"] = net.fixed["stone_bridge"]; P["fb_a"], P["fb_b"] = net.fixed["fjord_bridge"]; P["ski"] = P["ski_0"]
    R = {k: v["clear"] for k, v in SITES.items()}; stop = {k: R[k] + 4 for k in ("solar", "castle", "stones", "temple", "vents", "football", "dam", "ski_0", "ski_1", "observatory", "boneyard")}
    def go(a, b, kind):
        if a not in P or b not in P: return
        ok = net.join(P[a], P[b], kind, stop=stop.get(b) if not (net.owner[cellof(*P[b], N)] >= 0) else None, start=P[a])
        if not ok: log("   no way", a, b)
    for a, b in [("gate", "village_0"), ("village_0", "kingsford"), ("kingsford", "saltmouth"), ("kingsford", "village_1"), ("village_1", "village_2"), ("village_2", "red_rim"), ("dry_wells", "solar"), ("solar", "boneyard"), ("boneyard", "borax_junction"),
                 ("borax_junction", "birch_landing"), ("birch_landing", "obertal"), ("obertal", "fernau"), ("fernau", "northlea"), ("northlea", "gate"), ("eastbrook", "gate"), ("eastbrook", "dry_wells"), ("fernau", "westhope"), ("westhope", "saltmouth")]: go(a, b, "main")
    log("main roads", len(net.roads))
    for a, b in [("alp_village", "fernau"), ("dam", "alp_village"), ("ski_0", "alp_village"), ("ski_1", "fernau"), ("thornby", "village_2"), ("thornby", "village_1"), ("nordvik", "westhope"), ("maple_hollow", "cabins"), ("cabins", "birch_landing"), ("maple_hollow", "borax_junction"), ("cabins_b", "cov_a"), ("cov_b", "birch_landing"), ("eastbrook", "village_2"),
                 ("sb_a", "village_1"), ("sb_b", "saltmouth"), ("fjord_houses", "fb_a"), ("palm_sound", "water_huts"), ("ash_harbour", "vents"), ("ash_harbour", "temple"), ("village_0", "football"), ("eastbrook", "farm_6")]: go(a, b, "country")
    for a in ("cb_b", "cb_a"): net.owner[cellof(*P[a], N)] = -1; k = net.comp_goal(); j = cellof(*P[a], N); k[[j + dz * N + dx for dz in range(-3, 4) for dx in range(-3, 4)]] = 0; net.join(P[a], None, "country", goal=k, limit=60000, start=P[a]) or log("   no way from", a)
    log("country roads", len(net.roads))
    for a, b in [("mine", 0), ("castle", 0), ("stones", 0), ("sundal", 0)] + [(f"turbine_{i}", 0) for i in (1, 2, 3, 4, 7, 5, 6, 8, 9, 10, 11)]:
        if a not in P: continue
        if net.join(P[a], None, "track" if a not in ("harbour", "sundal") else "country", goal=net.comp_goal(), limit=140000, start=P[a]): continue
        # On an island or behind cliffs: a road of its own along the shore to the best ground nearby.
        x, z = P[a]; best = None; g = np.random.default_rng(5)
        for _ in range(90):
            t = g.uniform(0, 6.28); d = g.uniform(130, 800); u, v = x + np.cos(t) * d, z + np.sin(t) * d
            if near(net.m, u, v) < 0 or near(net.wet, u, v): continue
            goal = np.zeros(N * N, np.uint8); goal[cellof(u, v, N)] = 1; c = net.way((x, z), goal, "track", 14000, 2.)
            if c is None: continue
            sc = arc(xz(c, N))[-1] - 900 * float(np.hypot(*near_slope(net.h, u, v)))
            if best is None or sc > best[0]: best = (sc, u, v)
        if best is None or not net.join((x, z), best[1:], "track", start=(x, z)): log("   no road", a)
        else: log("   own road", a, "to", np.round(best[1:]))
    log("tracks", len(net.roads)); return net, T
