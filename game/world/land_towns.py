# Streets and building lots of towns, villages and farms; power lines.
from land_roads import *

HOUSE = {"desert": "adobe", "canyon": "adobe", "coast": "hut", "volcanic": "hut"}


class Towns:
    def __init__(s, net, T, log):
        s.net = net; s.T = T; s.log = log; s.lots = []; s.grid = {}; s.sl = np.hypot(*np.gradient(blur(H0, 12), 8.)); s.rng = np.random.default_rng(77)
        d, _ = nearest(WET4[::2, ::2] | WET4[1::2, 1::2], 16.); s.dw = d.astype(F)

    # ---- lots
    def free(s, x, z, fx, fz, w, d, slope=None, road=1.0, shore=10.):
        """True when a lot (front = f, w wide, d deep) touches nothing."""
        r = np.array([-fz, fx]); f = np.array([fx, fz]); a = np.linspace(-.5, .5, max(5, int(max(w, d) / 4) + 2)); U, V = np.meshgrid(a * w, a * d); q = np.array([x, z]) + U.reshape(-1, 1) * r + V.reshape(-1, 1) * f; X, Z = q.T
        if np.abs(q).max() > 16000 or (np.abs(x) < 620 and np.abs(z) < 7200) or fence(x, z) < 140: return False
        h = sample(H0, X, Z); slope = slope or (.34 if near(BIO, x, z)[[1, 5, 7]].max() > 120 else .2)
        if h.min() < 1.3 or h.max() - h.min() > slope * max(w, d) + .8 or near(s.dw, X, Z).min() < shore: return False
        if s.net.on_lot(x, z, (fx, fz), w, d, min(road, 4)) or s.net.S.edge(X, Z).min() < 4: return False
        if any(np.hypot(x - a, z - b) < c + max(w, d) * .6 for a, b, c in CIRC): return False
        hd = np.hypot(w, d) / 2; i, j = int(x // 64), int(z // 64)
        for a in range(i - 1, i + 2):
            for b in range(j - 1, j + 2):
                for o in s.grid.get((a, b), ()):
                    dx, dz = o[0] - x, o[1] - z
                    if np.hypot(dx, dz) > hd + o[6]: continue
                    of = (o[2], o[3]); sep = False
                    for ax in ((fx, fz), (-fz, fx), of, (-of[1], of[0])):
                        e1 = abs(ax[0] * fx + ax[1] * fz) * d / 2 + abs(-ax[0] * fz + ax[1] * fx) * w / 2; e2 = abs(ax[0] * of[0] + ax[1] * of[1]) * o[5] / 2 + abs(-ax[0] * of[1] + ax[1] * of[0]) * o[4] / 2
                        if abs(dx * ax[0] + dz * ax[1]) > e1 + e2 + .3: sep = True; break
                    if not sep: return False
        return True

    def put(s, x, z, fx, fz, w, d, use, reg, town):
        s.grid.setdefault((int(x // 64), int(z // 64)), []).append((x, z, fx, fz, w, d, np.hypot(w, d) / 2)); s.net.close(x, z, (fx, fz), w, d)
        s.lots.append({"pos": [x, float(sample(H0, x, z)), z], "yaw": float(np.arctan2(-fx, -fz)), "w": w, "d": d, "use": use, "region": reg, "town": town})

    def row(s, p, hw, pick, n, setback=1.6, skip=0.):
        """Lots on both sides of a street. pick(position) gives (use, w, d)."""
        L = arc(p)[-1]; k = arc(p); made = 0
        for side in (1, -1):
            t = 6.
            while t < L - 6 and made < n:
                c = np.array([np.interp(t, k, p[:, 0]), np.interp(t, k, p[:, 1])]); use, w, d, reg, town = pick(c); m = t + w / 2
                if m + w / 2 > L - 3: break
                a, b = (np.array([np.interp(v, k, p[:, 0]), np.interp(v, k, p[:, 1])]) for v in (m - w / 2, m + w / 2)); e = (b - a) / max(np.hypot(*(b - a)), 1e-6); o = np.array([-e[1], e[0]]) * side; q = (a + b) / 2 + o * (hw + setback + d / 2)
                if s.rng.random() > skip and s.free(*q, *-o, w, d, road=.7): s.put(*q, *-o, w, d, use, reg, town); made += 1; t += w + (.4 if use in ("row", "shop") else s.rng.uniform(1.5, 5))
                else: t += 6
        return made

    # ---- streets
    def ok(s, q, circ=6.):
        x, z = q[:, 0], q[:, 1]; b = (sample(s.sl, x, z) < np.where(near(BIO, x, z)[:, [1, 5, 7]].max(1) > 120, .36, .24)) & (near(s.dw, x, z) > 14) & (fence(x, z) > 150) & (sample(H0, x, z) > 1.6)
        for a, c, r in CIRC: b &= np.hypot(x - a, z - c) > r + circ
        return b

    def through(s, t):
        c = np.array([t["center"][0], t["center"][2]]); o = []
        for r in s.net.roads:
            if r.get("bridge_all"): continue
            p = resample(r["p"][:, :2], 8); m = np.hypot(*(p - c).T) < t["radius"] * 1.05; i = 0
            while i < len(m):
                if m[i]:
                    j = i
                    while j + 1 < len(m) and m[j + 1]: j += 1
                    if j - i > 2: o.append((p[i:j + 1], r["width"] / 2))
                    i = j
                i += 1
        return o

    def grid_town(s, t, long_=78., cross=150.):
        c = np.array([t["center"][0], t["center"][2]]); R = t["radius"]; thr = s.through(t); rng = s.rng; a = 0.
        if thr: q = np.concatenate([v[0] for v in thr]); i = int(np.argmin(np.hypot(*(q - c).T))); e = q[min(i + 6, len(q) - 1)] - q[max(i - 6, 0)]; a = np.arctan2(e[1], e[0])
        u, v = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)]); base = Lines(4096); [base.add(x[0], x[1]) for x in thr]; new = []
        def warp(q):
            g = (q - c) @ np.stack([u, v], 1); return q + u * (np.sin(g[:, 1:] / 95 + 1) * 11 + np.sin(g[:, 1:] / 230) * 20) + v * (np.sin(g[:, :1] / 120) * 10 + np.sin(g[:, :1] / 260 + 2) * 24)
        for d, e, gap, jit in ((u, v, long_, 5), (v, u, cross, 28)):
            k = int(R / gap) + 1
            for i in range(-k, k + 1):
                o = (i + .5) * gap + rng.uniform(-jit, jit) + (0 if d is u else 20); g = np.arange(-R * 1.1, R * 1.1, 8.); q = warp(c + e * o + d * g[:, None]); r = np.hypot(*(q - c).T); an = np.arctan2(*(q - c).T)
                ok = s.ok(q) & (r < R * (.86 + .14 * np.sin(an * 3 + 1) + .08 * np.sin(an * 7))) & (base.edge(q[:, 0], q[:, 1]) > (26 if d is u else -99)); se = s.net.S.edge(q[:, 0], q[:, 1]); ok &= (se > 9) | (d is v); j = 0
                while j < len(ok):
                    if ok[j]:
                        f = j
                        while f + 1 < len(ok) and ok[f + 1]: f += 1
                        if f - j >= 7 and (d is u or rng.random() < .9): new.append(q[j:f + 1])
                        j = f
                    j += 1
        return s.connect(thr, new)

    def connect(s, thr, new):
        """Keeps the streets that can be reached."""
        done = [v[0] for v in thr]; left = list(new); keep = []
        while True:
            hit = [q for q in left if any(np.hypot(q[:, None, 0] - o[None, :, 0], q[:, None, 1] - o[None, :, 1]).min() < 9 for o in done)] if done else left[:1]
            if not hit: break
            left = [q for q in left if not any(q is h for h in hit)]; keep += hit; done += hit
        return keep

    def village(s, t, n):
        thr = s.through(t); st = [v[0] for v in thr]; new = []; R = t["radius"]; c = np.array([t["center"][0], t["center"][2]]); rng = s.rng
        if not st: a = rng.uniform(0, 6.28); q = c + np.array([np.cos(a), np.sin(a)]) * np.arange(-R * .7, R * .7, 8.)[:, None]; g = np.flatnonzero(s.ok(q)); q = q[g[0]:g[-1] + 1] if len(g) else q; new.append(q); st.append(q)
        for _ in range(160):
            if len(new) >= n: break
            b = st[rng.integers(len(st))]; i = rng.integers(2, max(len(b) - 2, 3))
            if i + 1 >= len(b) or np.hypot(*(b[i] - c)) > R * .8: continue
            e = b[i + 1] - b[i - 1]; a = np.arctan2(e[1], e[0]) + np.pi / 2 * rng.choice([-1, 1]) + rng.normal() * .25; q = [b[i]]; bend = rng.normal() * .035
            for k in range(int(rng.uniform(9, 9 + R / 11))):
                a += bend; gx, gz = near_grad(q[-1]); g = np.hypot(gx, gz); d = np.array([np.cos(a), np.sin(a)])
                if g > .1: d = d - np.array([gx, gz]) / g * (d @ np.array([gx, gz]) / g) * .35; d /= np.hypot(*d)
                q.append(q[-1] + d * 8)
            q = np.array(q); w = q[5:]; good = s.ok(q[1:]).all() and np.hypot(*(q - c).T).max() < R * 1.15
            if good and len(w) and all(np.hypot(w[:, None, 0] - o[None, :, 0], w[:, None, 1] - o[None, :, 1]).min() > 34 for o in st) and s.net.S.edge(q[:, 0], q[:, 1]).min() > 9: new.append(q); st.append(q)
        return new

    def build(s):
        for t in s.T:
            big = t["kind"] in ("town", "port"); c = np.array([t["center"][0], t["center"][2]]); R = t["radius"]; reg = t["region"]; id_ = t["id"]; h = HOUSE.get(reg, "house"); n0 = len(s.lots); rng = s.rng
            want = {"town": 440, "port": 140, "village": 46, "hamlet": 16}[t["kind"]]; new = s.grid_town(t) if big else s.village(t, 5 if t["kind"] == "village" else 2); w = 6. if big else 5.
            for q in new: s.net.add(q, "street", w, town=id_)
            allst = [(q, w / 2) for q in new] + s.through(t); core = R * (.27 if t["kind"] == "town" else .3) if big else 0
            # Special houses first: they need the best places.
            def special(use, w_, d_, lo, hi, cnt):
                cand = [(q, hw, i) for q, hw in allst for i in range(2, len(q) - 2, 2)]; rng.shuffle(cand); m = 0
                for q, hw, i in cand:
                    if m == cnt: break
                    if not lo <= np.hypot(*(q[i] - c)) / R <= hi: continue
                    e = q[i + 1] - q[i - 1]; e /= np.hypot(*e)
                    for sd in (1, -1):
                        o = np.array([-e[1], e[0]]) * sd; p = q[i] + o * (hw + 2 + d_ / 2)
                        if s.free(*p, *-o, w_, d_, road=.7): s.put(*p, *-o, w_, d_, use, reg, id_); m += 1; break
            if t["kind"] == "town": special("church", 34, 46, 0, .3, 1); special("school", 58, 34, .3, .7, 2); special("industry", 46, 34, .6, 1.2, 9); special("church", 28, 38, .5, .9, 1)
            elif t["kind"] == "port": special("church", 26, 36, 0, .6, 1); special("school", 44, 34, .2, .9, 1); special("industry", 40, 34, .2, 1.2, 5)
            elif t["kind"] == "village" and reg != "volcanic": special("church", 22, 34, 0, .7, 1)
            if t["kind"] == "village": special("shop", 14, 20, 0, .6, 2)
            hb = {"port": 9, "hamlet": 2, "village": 3}.get(t["kind"], 0)
            if hb and near(s.dw, *c) < 420: s.shore(c, R, hb, reg, id_)
            def pick(p):
                d = np.hypot(*(p - c))
                if d < core: return ("shop" if rng.random() < .35 else "row"), rng.uniform(8.5, 12), rng.uniform(17, 22), reg, id_
                if big and d < core * 1.7 and rng.random() < .5: return "row", rng.uniform(8, 10), rng.uniform(20, 26), reg, id_
                if big and d > R * .72: return h, rng.uniform(24, 34), rng.uniform(28, 34), reg, id_
                if h == "hut": return h, rng.uniform(12, 17), rng.uniform(14, 20), reg, id_
                if not big and rng.random() < .12: return "barn", rng.uniform(16, 22), rng.uniform(22, 30), reg, id_
                return h, rng.uniform(16, 24), rng.uniform(26, 33) if big else rng.uniform(26, 36), reg, id_
            allst.sort(key=lambda v: np.hypot(*(v[0] - c).T).min())
            for q, hw in allst:
                if len(s.lots) - n0 >= want: break
                s.row(q, hw, pick, want - (len(s.lots) - n0), skip=.04 if big else .12)
            s.log(f"{t['name']:15s} streets {len(new)} lots {len(s.lots) - n0}")

        s.trim()

    def trim(s):
        """Streets end at their last house or crossing; streets without houses go."""
        q = np.array([(l["pos"][0], l["pos"][2]) for l in s.lots]); n0 = len(s.net.roads)
        for _ in range(4):
            keep = []; P = [resample(r["p"][:, :2], 4) for r in s.net.roads]
            for i, r in enumerate(s.net.roads):
                if r["kind"] != "street": keep.append(r); continue
                p = resample(r["p"][:, :2], 8); o = np.concatenate([v for j, v in enumerate(P) if j != i and np.hypot(*(v - p[len(p) // 2]).T).min() < 700] or [np.full((1, 2), 9e9)])
                lot = np.array([np.hypot(*(q - c).T).min() < 27 for c in p]); cr = np.array([np.hypot(*(o - c).T).min() < 5 for c in p])
                if lot.sum() < 2: continue
                k = np.flatnonzero(lot | cr); r["p"] = p[max(k[0] - 1, 0):k[-1] + 2] if lot[k[0]] or lot[k[-1]] else p[k[0]:k[-1] + 1]
                if len(r["p"]) > 2: keep.append(r)
            s.net.roads = keep
        s.net.rebuild(); s.log("streets trimmed", n0 - len(s.net.roads), "removed")

    def shore(s, c, R, n, reg, id_):
        """Harbour houses with their front to the water."""
        a = np.arange(-R * 1.5, R * 1.5, 8.); X, Z = np.meshgrid(c[0] + a, c[1] + a); d = sample(s.dw, X, Z); gz, gx = np.gradient(d, 8.); m = np.argwhere((d > 24) & (d < 40) & (sample(H0, X, Z) > 1.3)); m = m[np.argsort(np.hypot(X[tuple(m.T)] - c[0], Z[tuple(m.T)] - c[1]))]; k = 0
        for j, i in m:
            g = -np.array([gx[j, i], gz[j, i]]); l = np.hypot(*g)
            if l < .4 or k == n: continue
            g /= l; w, dd = s.rng.uniform(14, 22), s.rng.uniform(16, 24)
            if s.free(X[j, i], Z[j, i], *g, w, dd, slope=.3, shore=9): s.put(X[j, i], Z[j, i], *g, w, dd, "harbour", reg, id_); k += 1

    def farms(s, quota):
        rng = s.rng; got = []; C0 = [(t["center"][0], t["center"][2], t["radius"]) for t in s.T] + [(x, z, r) for x, z, r in CIRC if r > 60]
        for reg, n in quota.items():
            k = REG.index(reg); cand = np.argwhere(BIO[..., k] > 150); rng.shuffle(cand); m = 0; cabin = reg in ("alpine", "fjord", "autumn", "coast"); lim = 1100 if reg == "grass" else 1700
            for j, i in cand[:60000]:
                if m == n: break
                x, z = i * 16. - S / 2 + 8, j * 16. - S / 2 + 8
                if s.sl[j * 2, i * 2] > (.13 if not cabin else .24) or H0[j * 2, i * 2] > 1000 or H0[j * 2, i * 2] < 2.5 or fence(x, z) < 260 or (abs(x) < 700 and abs(z) < 7300) or near(s.dw, x, z) < 40 or s.net.R.edge(x, z) < 50: continue
                if any(np.hypot(x - a, z - b) < 430 for a, b in got) or any(np.hypot(x - a, z - b) < r + 260 for a, b, r in C0): continue
                q = s.near_road(x, z)
                if q > lim or q < 70: continue
                e0 = len(s.net.roads)
                if not s.net.join((x, z), None, "track", goal=s.net.comp_goal(), limit=lim * 7, start=(x, z), most=1.5) or len(s.net.roads) == e0: continue
                p = s.net.roads[e0]["p"]; o = p[0, :2] - p[min(3, len(p) - 1), :2]; o /= max(np.hypot(*o), 1e-6); r = np.array([-o[1], o[0]]); e = p[0, :2]; a0 = len(s.lots); sd = rng.choice([-1, 1])
                def lot(c, f, w, d, use):
                    if s.free(*c, *f, w, d, slope=.26, road=.5): s.put(*c, *f, w, d, use, reg, "")
                if cabin and rng.random() < (.5 if reg == "autumn" else .7): lot(e + o * 12, -o, 14, 16, "cabin")
                elif reg == "volcanic": lot(e + o * 12, -o, 14, 16, "hut"); lot(e - o * 6 + r * 13, -r, 12, 14, "hut")
                else:
                    lot(e - o * 16 + r * sd * 17, -r * sd, 26, 28, "farm"); lot(e + o * 20, -o, rng.uniform(18, 26), 34, "barn"); lot(e - o * 14 - r * sd * 16, r * sd, rng.uniform(24, 32), 22, "barn")
                    if rng.random() < .45: lot(e + o * 22 + r * sd * 29, -o, 18, 30, "barn")
                if len(s.lots) == a0: continue
                got.append((x, z)); m += 1
            s.log("farms", reg, m)
        s.nfarm = len(got)

    def near_road(s, x, z):
        if not hasattr(s, "_n") or len(s.net.roads) - s._k > 12: d, _ = nearest(s.net.owner.reshape(N, N)[::2, ::2] >= 0, 32.); s._n = d; s._k = len(s.net.roads)
        return float(near(s._n, x, z))

    def power(s, pairs):
        n = 512; h = np.ascontiguousarray(down(H0, n).astype(F)); X, Z = grid(n); m = np.ones((n, n), F) + 2 * ss(.3, .9, np.hypot(*np.gradient(h, 64.))); m = np.where(down(s.net.big.astype(F), n) > .3, -1, m); m = np.where((np.abs(X) < 760) & (np.abs(Z) < 8300) | (fence(X, Z) < 260), -1, m)
        P = {t["id"]: (t["center"][0], t["center"][2], t["radius"]) for t in s.T}; P.update({k: (v["pos"][0], v["pos"][2], v["clear"]) for k, v in SITES.items()}); out = []
        for x, z, r in list(P.values()): m = np.where((np.hypot(X - x, Z - z) < r + 40) & (m > 0), m + 5, m)
        for a, b in pairs:
            if a not in P or b not in P: continue
            A, B = P[a], P[b]; goal = np.zeros(n * n, np.uint8); goal[cellof(B[0], B[1], n)] = 1; path = np.empty(4000, np.int32); mm = np.ascontiguousarray(m.astype(F).copy())
            for q in out:
                w = resample(q, 40); c = ((w[:, 1] + S / 2) / 64).astype(int), ((w[:, 0] + S / 2) / 64).astype(int); mm[c] = np.minimum(mm[c], .5)
            for q in (A, B): mm.ravel()[cellof(q[0], q[1], n)] = 1
            k = C.route(n, fl(64.), ptr(h), ptr(mm), cellof(A[0], A[1], n), ptr(goal), fl(.6), fl(4.), fl(1e9), ptr(path), 4000)
            if k < 3: s.log("no power way", a, b); continue
            p = xz(path[:k][::-1].copy(), n); p = p[(np.hypot(p[:, 0] - A[0], p[:, 1] - A[1]) > A[2] * .9 + 20) & (np.hypot(p[:, 0] - B[0], p[:, 1] - B[1]) > B[2] * .9 + 20)]
            if len(p) < 3: continue
            p = simplify(p, 80.); q = [p[:1]]
            for u, v in zip(p[:-1], p[1:]): j = max(int(np.ceil(np.hypot(*(v - u)) / 230)), 1); q.append(u + (v - u) * (np.arange(1, j + 1) / j)[:, None])
            q = np.concatenate(q)
            for i in range(len(q)):         # masts keep off roads, houses and water
                for o in ((0, 0), (20, 0), (-20, 0), (0, 20), (0, -20), (35, 35), (-35, 35), (35, -35), (-35, -35), (60, 0), (-60, 0), (0, 60), (0, -60)):
                    x, z = q[i] + o
                    if s.free(x, z, 1, 0, 9, 9, slope=9, road=4): q[i] = (x, z); break
            out.append(q)
        s.log("power lines", len(out), "km", round(sum(arc(q)[-1] for q in out) / 1000)); return out


def near_grad(p, e=16.): return float(sample(H0, p[0] + e, p[1]) - sample(H0, p[0] - e, p[1])) / (2 * e), float(sample(H0, p[0], p[1] + e) - sample(H0, p[0], p[1] - e)) / (2 * e)


def simplify(p, eps):
    if len(p) < 3: return p
    a, b = p[0], p[-1]; d = b - a; l = max(np.hypot(*d), 1e-6); o = np.abs((p[:, 0] - a[0]) * d[1] - (p[:, 1] - a[1]) * d[0]) / l; i = int(o.argmax())
    return np.vstack([a, b]) if o[i] < eps else np.vstack([simplify(p[:i + 1], eps)[:-1], simplify(p[i:], eps)])
