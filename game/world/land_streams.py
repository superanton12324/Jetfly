# Streams, wadis and ditches from the drainage of the height map.
from land_base import *

THR = np.array([.30, .30, .75, .75, .25, .28, .45, .32], F)      # km2 that feed a stream, per region


def field_unwarp(p):
    """From the straight lines of terrain_fields.gdshaderinc back to the world."""
    a = .35; c, s = np.cos(a), np.sin(a); x = p[..., 0] * c + p[..., 1] * s; z = -p[..., 0] * s + p[..., 1] * c; u, v = x, z
    for _ in range(12):
        dx = (np.sin(v * .0011) + .5 * np.sin(v * .0031 + 1.7)) * 70; dz = (np.sin(u * .0013 + .6) + .5 * np.sin(u * .0027)) * 70; u, v = x - dx, z - dz
    return np.stack([u, v], -1)


def field_hash(px, py):
    f = lambda v: v - np.floor(v)
    q = np.stack([f(px * .1031), f(py * .1030), f(px * .0973)], -1); q = q + (q * (q[..., [1, 2, 0]] + 33.33)).sum(-1)[..., None]
    return f((q[..., 0] + q[..., 0]) * q[..., 2]), f((q[..., 0] + q[..., 1]) * q[..., 1])


def drainage():
    n = 4096; h = H0 + fnoise(n, 1.6, 150, 700, 401) * .3 * np.clip(1.2 - np.hypot(*np.gradient(blur(H0, 40), 8.)) / .12, .0, 1).astype(F)
    X, Z = grid(n); sink = WET4 | ((np.abs(H0 - 15) < .02) & (np.abs(X - 10600) < 1800) & (np.abs(Z) < 4000))
    h = np.where(sink, np.where(WET4, WL4, 15), h)
    # The airfield and the landmarks stand above the streams, so water goes round them.
    fe = fence(X, Z); h = np.where(fe < 30, h + 12, h)
    for x, z, r in CIRC:
        if r < 40 or r > 300: continue
        R = r + 25; s = np.s_[max(int((z - R + S / 2) / 8), 0):int((z + R + S / 2) / 8) + 2, max(int((x - R + S / 2) / 8), 0):int((x + R + S / 2) / 8) + 2]
        h[s] += np.where((np.hypot(X[s] - x, Z[s] - z) < R) & ~sink[s], 9, 0)
    rain = (BIO / 255.) @ (1 / THR) / np.maximum((BIO / 255.).sum(-1), .01); rain = np.repeat(np.repeat(rain, 2, 0), 2, 1).astype(F) * F(64e-6)
    rain = np.where(fe < 30, 0, rain); h = np.ascontiguousarray(h.astype(F)); acc = np.ascontiguousarray(rain); rec = np.empty((n, n), np.int32); order = np.empty(n * n, np.int32); sk = np.ascontiguousarray(sink.astype(np.uint8))
    rough = np.ascontiguousarray((4e-3 * np.exp(np.clip(fnoise(n, 1.15, 40, 1100, 402) * 1.1, -2.5, 2.5))).astype(F))
    # Deep closed bowls keep their water: it seeps away at the lowest places. Everything else runs to the sea.
    g = h.copy(); a = np.ones((n, n), F); C.drain(n, ptr(g), ptr(sk), ptr(rough), ptr(a), ptr(rec), ptr(order)); deep = (g - h > 9) & (sk == 0)
    if deep.any():
        low = h.copy()
        for q in (1, 2, 4, 8): low = np.minimum.reduce([low] + [np.roll(low, (dy * q, dx * q), (0, 1)) for dy, dx in DIRS])
        sk[deep & (h <= low + .05)] = 1
    C.drain(n, ptr(h), ptr(sk), ptr(rough), ptr(acc), ptr(rec), ptr(order)); return h, sk, acc, rec.ravel(), order


def streams(log):
    n = 4096; hf, sk, acc, rec, order = drainage(); log("drainage")
    a = acc.ravel(); sr = sk.ravel(); g = H0.ravel()
    chan = (a > 1) & (fence(*[v.ravel() for v in grid(n)]) > 20) & (sr == 0) & (g < 1450) & (rec >= 0); cs = np.flatnonzero(chan); cs = cs[np.argsort(-a[cs], kind="stable")]
    up = {}
    for c in cs.tolist(): up.setdefault(int(rec[c]), []).append(c)      # largest first
    pos = {}; out = []; mouths = []; stack = []
    for c in cs.tolist():
        r = int(rec[c])
        if sr[r] or rec[r] < 0: stack.append((c, r))
    while stack:
        c, r = stack.pop(); cells = [r, c]
        while cells[-1] in up:
            u = up[cells[-1]]
            for b in u[1:]: stack.append((b, cells[-1]))
            cells.append(u[0])
        if len(cells) < 16:       # shorter than about 120 m: only a gully, but its cells may join others
            for q in cells[1:]: pos.setdefault(q, None)
            continue
        cells = cells[::-1]; A = np.maximum.accumulate(a[cells[:-1]]); A = np.append(A, A[-1]); p = xz(cells, n).astype(float); w = np.clip(1.15 * np.sqrt(A) + .1, 1.2, 13)
        fall = np.gradient(blur1(g[cells], 9), 8.); sinkend = sr[r] or rec[r] < 0
        p = smooth(p, 5); s = arc(p); d = np.gradient(p, axis=0); d /= np.maximum(np.hypot(*d.T), 1e-6)[:, None]
        # Slow water bends.
        amp = np.clip(1 + fall / .018, 0, 1) * (5 + 2.2 * w) * ss(0, 160, s) * ss(0, 120, s[-1] - s); ph = np.cumsum(np.gradient(s) / (70 + 11 * w)) * 6.283 + c % 7
        o = blur1(amp * (np.sin(ph) + .5 * np.sin(ph * .43 + 2)), 5); q = p + np.stack([-d[:, 1], d[:, 0]], 1) * o[:, None]
        ok = (near(WET4, q[:, 0], q[:, 1]) == 0) & (fence(q[:, 0], q[:, 1]) > 32); p = np.where(ok[:, None], q, p)
        if not sinkend:
            e = pos.get(r)
            if e is None: continue
            p[-1] = e[:2]; p[-6:-1] += (smooth(p[-7:], 4)[1:-1] - p[-6:-1])
        end = float(WL4.ravel()[r]) if sinkend and WET4.ravel()[r] else min(float(H0.ravel()[r]) - .2, float(g[cells[-2]]) - .3) if sinkend else pos[r][2]
        y = np.minimum.accumulate(np.minimum(g[cells], sample(H0, p[:, 0], p[:, 1])) - .75 - .2 * w - .5 * ss(.1, .4, -fall)); y = np.maximum(y, end); y[-1] = end
        for k, q in enumerate(cells[:-1]): pos[q] = (p[k, 0], p[k, 1], y[k])
        dry = (near(BIO, p[:, 0], p[:, 1])[:, 2:4].sum(1) > 128)
        dry = blur1(dry.astype(float), 25) > .5; i0 = 0
        for i in range(1, len(p)):
            if i == len(p) - 1 or (i - i0 > 20 and (w[i] > 1.4 * w[i0] or dry[i] != dry[i0]) and len(p) - i > 12):
                k = np.unique(np.append(np.arange(i0, i, 2), i)); out.append({"kind": "wadi" if dry[(i0 + i) // 2] else "stream", "width": float(w[(i0 + i) // 2]), "w": w[k], "p": np.column_stack([p[k], y[k]])}); i0 = i
        if sinkend and WET4.ravel()[r]: mouths.append((p[-1], p[-1] - p[-4], float(w[-1]), end))
    log("streams", len(out), "km", round(sum(arc(s["p"])[-1] for s in out) / 1000)); return out, mouths, (hf, sk, acc, rec, order)


def blur1(v, k): v = np.asarray(v, float); k = min(k, len(v) // 2 * 2 - 1); k = max(k, 1); return np.convolve(np.pad(v, k // 2, mode="edge"), np.ones(k) / k, "valid")


def ditches(st, log):
    """Ditches follow field edges in flat grass country and climb from the streams as far as the ground allows."""
    L = Lines(4096, 64.); [L.add(s["p"], s["w"] / 2) for s in st]; sl = np.hypot(*np.gradient(blur(H0, 30), 8.)); out = []; heads = []
    rows = np.arange(-44, 45); E = {}
    r0, r1 = field_hash(rows.astype(float), np.full(len(rows), 7.)); w = 380 + 260 * r1; off = r0 * 600
    cols = {int(r): np.arange(-60, 61) * w[i] - off[i] for i, r in enumerate(rows)}
    def edge(a, b):
        k = max(int(np.hypot(b[0] - a[0], b[1] - a[1]) / 20), 1); t = np.linspace(0, 1, k + 1)[:, None]; q = field_unwarp(np.array(a) + (np.array(b) - np.array(a)) * t)
        if np.abs(q).max() > 15900: return
        g = near(BIO, q[:, 0], q[:, 1])[:, 0]; s = sample(sl, q[:, 0], q[:, 1]); h = sample(H0, q[:, 0], q[:, 1])
        if g.min() < 190 or s.max() > .055 or fence(q[:, 0], q[:, 1]).min() < 60 or near(WET4, q[:, 0], q[:, 1]).any() or h.min() < 2: return
        if any(np.hypot(q[:, 0] - x, q[:, 1] - z).min() < r + 15 for x, z, r in CIRC if r >= 40): return
        a, b = (tuple(np.round(v, 1)) for v in (a, b)); E.setdefault(a, []).append((b, q, h)); E.setdefault(b, []).append((a, q[::-1], h[::-1]))
    for i, r in enumerate(rows):
        v = r * 420.; xs = np.unique(np.round(np.concatenate([cols[int(r)], cols.get(int(r) - 1, [])]), 1)); xs = xs[np.abs(xs) < 18000]
        for a, b in zip(xs[:-1], xs[1:]): edge((a, v), (b, v))
        for x in cols[int(r)]:
            if abs(x) < 18000: edge((round(x, 1), v), (round(x, 1), v + 420))
    # Start where a corner lies near a stream or river, lowest first.
    q = []; best = {}
    for k in E:
        x, z = field_unwarp(np.array(k)); e = L.edge(x, z); h = float(sample(H0, x, z))
        if e < 45: q.append((h - 1.3, k, None, None, 0))
    import heapq
    q = [(a, i, k, None) for i, (a, k, *_) in enumerate(q)]; heapq.heapify(q); m = len(q); par = {}
    while q:
        y, _, k, p = heapq.heappop(q)
        if k in best: continue
        best[k] = y; par[k] = p
        for b, line, h in E[k]:
            if b in best: continue
            s = arc(line); lv = y + .0012 * s
            if (h - lv).min() < .35: continue
            yb = max(lv[-1], h[-1] - 1.5)          # as shallow as it can be
            if (h - np.interp(s, [0, s[-1]], [y, yb])).min() < .3: yb = lv[-1]
            m += 1; heapq.heappush(q, (yb, m, b, (k, line, yb)))
    cut = 0
    for k, p in par.items():
        if p is None: continue
        a, line, yb = p; s = arc(line); y = np.interp(s, [0, s[-1]], [best[a], yb]); q = np.column_stack([line, y])[::-1]
        if (sample(H0, q[:, 0], q[:, 1]) - q[:, 2]).max() > 3.4: cut += 1; continue
        root = par[a] is None
        if root:        # the last metres to the stream
            o = q[-1]; b, by, bd = None, 0, 1e9
            for s_ in st:
                e = np.hypot(s_["p"][:, 0] - o[0], s_["p"][:, 1] - o[1]); i = int(e.argmin())
                if e[i] < bd: bd = e[i]; b = s_["p"][i]
            if bd > 70: continue
            q = np.vstack([q, [b[0], b[1], min(b[2], o[2])]])
        out.append({"kind": "ditch", "width": 1.6, "w": np.full(len(q), 1.6), "p": q})
    log("ditches", len(out), "km", round(sum(arc(s["p"])[-1] for s in out) / 1000), "too deep", cut); return out


def ring(st, log):
    """The drain outside the airfield fence: from the north-east corner both ways round to the nearest stream."""
    x0, x1, z = -919 - 26, 1491 + 26, 2319 + 26; P = np.concatenate([s["p"] for s in st if s["kind"] == "stream"]); P = P[(P[:, 2] < 37.5) & (fence(P[:, 0], P[:, 1]) > 26)]
    d = fence(P[:, 0], P[:, 1]); i = int(np.argmin(np.hypot(np.maximum(np.abs(P[:, 0] - 286) - 1231, 0), np.maximum(np.abs(P[:, 1]) - z, 0)))); e = P[i]
    o = np.array([np.clip(e[0], x0, x1), np.clip(e[1], -z, z)]); per = resample(np.array([[x1, -z], [x0, -z], [x0, z], [x1, z], [x1, -z]], float), 20); k = int(np.argmin(np.hypot(*(per - o).T))); out = []
    n = len(per); far = (k + n // 2) % n; roll = lambda a, b, s: per[[j % n for j in range(a, a + s * ((s * (b - a)) % n) + s, s)]]
    way = smooth(resample(np.vstack([per[k], e[:2]]), 15), 0)
    for s in (1, -1):
        q = roll(far, k, s); y = 39.2 - np.linspace(0, 1.0, len(q)); out.append({"kind": "ditch", "width": 2.2, "w": np.full(len(q), 2.2), "p": np.column_stack([q, y])})
    y = np.linspace(38.2, min(e[2], 38.1), len(way)); out.append({"kind": "ditch", "width": 2.6, "w": np.full(len(way), 2.6), "p": np.column_stack([way, y])}); log("airfield drain to", np.round(e), "way", round(arc(way)[-1])); return out
