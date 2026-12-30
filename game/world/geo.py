# Tools for terrain building: noise, resampling, drainage and erosion, distances. Numpy only.
import struct, zlib
from concurrent.futures import ThreadPoolExecutor
import numpy as np

S = 32768.0
F = np.float32
CELL = [8.]  # cell size of the grid being eroded
_pool = ThreadPoolExecutor(6)


def par(fn, n, parts=12):
    """Run fn(start, stop) over row bands on several threads (numpy releases the lock)."""
    e = np.linspace(0, n, parts + 1).astype(int)
    list(_pool.map(lambda i: fn(e[i], e[i + 1]), range(parts)))


def axis(n):
    return ((np.arange(n) + .5) / n * S - S / 2).astype(F)


def grid(n):
    return np.meshgrid(axis(n), axis(n))


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def fnoise(n, beta, lo, hi, seed):
    """Random field with waves between lo and hi (metres), zero mean, unit deviation."""
    k = np.hypot((np.fft.fftfreq(n) * n).astype(F)[:, None], (np.fft.rfftfreq(n) * n).astype(F)[None])
    f = np.fft.rfft2(np.random.default_rng(seed).standard_normal((n, n), dtype=F))
    k0, k1 = S / hi, min(S / lo, n / 2)
    a = np.where((k < k0 * .7) | (k > k1), 0, np.maximum(k, 1) ** -beta) * ss(k0 * .7, k0 * 1.2, k)
    r = np.fft.irfft2(f * a.astype(F), s=(n, n)).astype(F)
    return r / r.std()


def blur(a, sigma_m):
    n = a.shape[0]
    s = sigma_m / (S / n)
    g = np.exp(-2 * (np.pi * s) ** 2 * (np.fft.fftfreq(n)[:, None] ** 2 + np.fft.rfftfreq(n)[None] ** 2)).astype(F)
    return np.fft.irfft2(np.fft.rfft2(a.astype(F)) * g, s=a.shape).astype(F)


_perm = np.random.default_rng(99).permutation(256)


def perlin(x, z, seed):
    xi = np.floor(x).astype(np.int64); zi = np.floor(z).astype(np.int64)
    fx = (x - xi).astype(F); fz = (z - zi).astype(F)
    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10); v = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
    def g(i, j, dx, dz):
        h = _perm[(_perm[(xi + i + seed * 37) & 255] + zi + j) & 255] * (2 * np.pi / 256)
        return np.cos(h).astype(F) * dx + np.sin(h).astype(F) * dz
    a = g(0, 0, fx, fz); b = g(1, 0, fx - 1, fz); c = g(0, 1, fx, fz - 1); d = g(1, 1, fx - 1, fz - 1)
    p = a + (b - a) * u; q = c + (d - c) * u
    return (p + (q - p) * v) * 1.5


def fbm(x, z, wave, octaves, seed, ridged=False, gain=.5):
    s = np.zeros(np.broadcast(x, z).shape, F); amp = 1.; tot = 0.; w = 1.
    for o in range(octaves):
        n = perlin(x / wave + o * 17.3, z / wave - o * 9.1, seed + o)
        if ridged:
            n = 1 - np.abs(n) * 1.6; n = n * np.abs(n); s += amp * n * w; w = np.clip(n * 1.6, 0, 1)
        else:
            s += amp * n
        tot += amp; amp *= gain; wave *= .5
    return (s / tot).astype(F)


def up2(a):
    """Twice the resolution, cell centred, cubic (Catmull-Rom at a quarter cell)."""
    w = np.array([-.0703125, .8671875, .2265625, -.0234375], F)
    def one(a):
        p = np.pad(a, ((2, 2), (0, 0)), mode="edge"); n = a.shape[0]
        o = np.empty((2 * n, a.shape[1]), F)
        def band(s, e):
            c = [p[s + i:e + i] for i in range(5)]
            o[2 * s + 1:2 * e:2] = c[1] * w[0] + c[2] * w[1] + c[3] * w[2] + c[4] * w[3]
            o[2 * s:2 * e:2] = c[3] * w[0] + c[2] * w[1] + c[1] * w[2] + c[0] * w[3]
        par(band, n)
        return o
    return np.ascontiguousarray(one(np.ascontiguousarray(one(a.astype(F)).T)).T)


def up(a, n):
    while a.shape[0] < n:
        a = up2(a)
    return a


def down(a, n, how="mean"):
    q = a.shape[0] // n
    return getattr(a.reshape(n, q, n, q), how)((1, 3))


def sample(a, x, z):
    """Bilinear, the same way as World.gd."""
    n = a.shape[0]
    u = np.clip((np.asarray(x) + S / 2) / S * n - .5, 0, n - 1.001); v = np.clip((np.asarray(z) + S / 2) / S * n - .5, 0, n - 1.001)
    i = u.astype(int); j = v.astype(int); fx = u - i; fz = v - j
    return (a[j, i] * (1 - fx) + a[j, i + 1] * fx) * (1 - fz) + (a[j + 1, i] * (1 - fx) + a[j + 1, i + 1] * fx) * fz


DIRS = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]


def receivers(h, fixed, seed, jitter):
    """Steepest lower neighbour of every cell; n*n means 'no receiver'."""
    n = h.shape[0]; cell = CELL[0]; rng = np.random.default_rng(seed)
    p = np.pad(h, 1, mode="edge"); rnd = rng.random((67, n * 2), dtype=F) * jitter + 1; rh = rng.random((67, n * 2), dtype=F)
    rec = np.full((n, n), n * n, np.int64); dist = np.full((n, n), cell, F)
    idx = np.arange(n * n).reshape(n, n); off = rng.integers(0, n, 8)
    def band(s, e):
        best = np.zeros((e - s, n), F)
        for d, (dy, dx) in enumerate(DIRS):
            L = F(cell * (1.41421356 if dy and dx else 1.))
            sl = (h[s:e] - p[1 + s + dy:1 + e + dy, 1 + dx:1 + dx + n]) / L
            if dy and dx: sl *= F(1.41421356) / (2 - rh[(np.arange(s, e) * 5 + d) % 67][:, off[7 - d]:off[7 - d] + n])  # Rho8: no favoured direction
            sl *= rnd[(np.arange(s, e) * 7 + d * 13) % 67][:, off[d]:off[d] + n]
            m = sl > best
            best = np.where(m, sl, best)
            rec[s:e] = np.where(m, idx[s:e] + dy * n + dx, rec[s:e]); dist[s:e] = np.where(m, L, dist[s:e])
        rec[s:e][fixed[s:e]] = n * n
    par(band, n)
    return rec.ravel(), dist.ravel()


def _take(a, p):
    o = np.empty(p.shape, a.dtype)
    par(lambda s, e: np.take(a, p[s:e], out=o[s:e], mode="clip"), len(p))
    return o


def route_pits(h, rec, dist, fixed):
    """Lead every closed basin over its lowest pass, so all water reaches a fixed cell."""
    n = h.shape[0]; N = n * n; hf = h.ravel(); fx = fixed.ravel()
    pits = np.flatnonzero((rec == N) & ~fx)
    if len(pits) == 0:
        return
    root = np.where(rec == N, np.arange(N), rec)
    while True:
        r2 = _take(root, root)
        if np.array_equal(r2, root): break
        root = r2
    lab = np.zeros(N, np.int64); lab[pits] = np.arange(1, len(pits) + 1)
    L = lab[root].reshape(n, n); idx = np.arange(N).reshape(n, n); E = []
    A, U, D = slice(None), slice(None, -1), slice(1, None)
    for a, b in (((A, U), (A, D)), ((U, A), (D, A)), ((U, U), (D, D)), ((U, D), (D, U))):
        m = L[a] != L[b]; E.append((idx[a][m], idx[b][m]))
    ca = np.concatenate([e[0] for e in E]); cb = np.concatenate([e[1] for e in E])
    o = np.argsort(np.maximum(hf[ca], hf[cb]), kind="stable"); ca = ca[o]; cb = cb[o]
    Lf = L.ravel(); la = Lf[ca]; lb = Lf[cb]
    K = len(pits) + 1; comp = np.arange(K); pit = np.concatenate([[-1], pits])
    for _ in range(40):
        xa = comp[la]; xb = comp[lb]; m = xa != xb
        if not m.any(): break
        ca, cb, la, lb, xa, xb = (v[m] for v in (ca, cb, la, lb, xa, xb))
        big = len(ca); best = np.full(K, big); rk = np.arange(big)
        np.minimum.at(best, xa, rk); np.minimum.at(best, xb, rk); best[0] = big
        c = np.flatnonzero(best < big); e = best[c]; mine = xa[e] == c
        to = np.where(mine, xb[e], xa[e]); cell_to = np.where(mine, cb[e], ca[e])
        t = np.arange(K); t[c] = to
        keep = (t[to] == c) & (c < to); t[c[keep]] = c[keep]
        c, cell_to = c[~keep], cell_to[~keep]
        rec[pit[c]] = cell_to
        dist[pit[c]] = np.maximum(np.hypot(pit[c] // n - cell_to // n, pit[c] % n - cell_to % n), 1) * CELL[0]
        while True:
            t2 = t[t]
            if np.array_equal(t2, t): break
            t = t2
        comp = t[comp]


def flow(h, fixed, cell, seed=0, jitter=.35):
    """Receivers, distances, jump tables and drained area (m2)."""
    CELL[0] = cell; n = h.shape[0]; N = n * n
    rec, dist = receivers(h, fixed, seed, jitter); route_pits(h, rec, dist, fixed)
    A = np.full(N + 1, cell * cell); A[N] = 0
    p = np.append(rec, N); P = []
    while True:
        P.append(p.astype(np.int32)); A += np.bincount(p, A, N + 1); A[N] = 0
        p = _take(p, p)
        if (p == N).all(): break
    return rec, dist, P, A[:N].astype(F).reshape(n, n)


def erode(h, fixed, U, K, talus, dt, steps, cell, m=.45, diff=0., cap=None, fill=True, jitter=.35, seed=0, log=None, soft=0., floor=None):
    """Implicit stream power erosion with uplift U, erodibility K and steepest slope 'talus'.
    Each path to the sea is a linear recurrence, solved exactly by pointer doubling."""
    n = h.shape[0]; N = n * n
    h = h.astype(F).copy(); fx = fixed.ravel(); r = lambda v: v.ravel() if np.ndim(v) else v
    for it in range(steps):
        rec, dist, P, A = flow(h, fixed, cell, seed + it, jitter)
        hf = h.ravel(); hr = np.append(hf, F(0))
        f = np.where((rec == N) | (hr[rec] >= hf), 0, r(K) * dt * (A.ravel() + np.maximum(r(soft), 0)) ** F(m) / dist).astype(F)
        a = np.append(((hf + np.where(fx, 0, r(U) * dt)) / (1 + f)).astype(F), F(0)); b = np.append(f / (1 + f), F(0)).astype(F)
        for p in P:
            a = a + b * _take(a, p); b = b * _take(b, p)
        # Talus: no steeper than the angle of repose along the way down.
        a[N] = 1e9; a[:N][fx] = hf[fx]; c = np.append((r(talus) * dist).astype(F), F(0))
        for p in P:
            a = np.minimum(a, c + _take(a, p)); c = c + _take(c, p)
        if fill:
            a[N] = -1e9; c = np.append(dist * F(4e-4), F(0))
            for p in P:
                a = np.maximum(a, c + _take(a, p)); c = c + _take(c, p)
        h = a[:N].reshape(n, n)
        if np.ndim(diff) or diff:
            q = np.pad(h, 1, mode="edge")
            lap = (q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]) * F(.25) - h
            h = np.where(fixed, h, h + diff * lap)
        if cap is not None:
            h = np.where(fixed, h, np.minimum(h, cap))
        if floor is not None:
            h = np.where(fixed, h, np.maximum(h, floor))
        if log and (it % 10 == 9 or it == steps - 1): log(f"  erode {n} step {it + 1}/{steps} max {h.max():.0f}")
    return h.astype(F)


def nearest(mask, cell):
    """Jump flooding: distance to the nearest true cell, and its flat index."""
    n = mask.shape[0]; yy, xx = np.mgrid[0:n, 0:n].astype(np.int32)
    by = np.where(mask, yy, -30000).astype(np.int32); bx = np.where(mask, xx, -30000).astype(np.int32)
    seq = []; st = n // 2
    while st: seq.append(st); st //= 2
    for st in seq + [2, 1]:
        ny, nx = by.copy(), bx.copy()
        def band(s, e):
            d = (by[s:e] - yy[s:e]).astype(F) ** 2 + (bx[s:e] - xx[s:e]).astype(F) ** 2
            for dy, dx in DIRS:
                r = np.clip(np.arange(s, e) + dy * st, 0, n - 1); c = np.clip(np.arange(n) + dx * st, 0, n - 1)
                cy = by[r][:, c]; cx = bx[r][:, c]
                q = (cy - yy[s:e]).astype(F) ** 2 + (cx - xx[s:e]).astype(F) ** 2; m = q < d
                d = np.where(m, q, d); ny[s:e] = np.where(m, cy, ny[s:e]); nx[s:e] = np.where(m, cx, nx[s:e])
        par(band, n); by, bx = ny, nx
    return np.hypot((by - yy).astype(F), (bx - xx).astype(F)) * F(cell), by.astype(np.int64) * n + bx


def spline(pts, step=25.):
    """Smooth line (centripetal Catmull-Rom) through points; columns after x, z are linear between points."""
    P = np.asarray(pts, float); P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(1, len(P) - 2):
        p = P[i - 1:i + 3]; t = np.concatenate([[0], np.cumsum(np.maximum(np.hypot(*(np.diff(p[:, :2], axis=0).T)), 1) ** .5)])
        n = max(2, int(np.hypot(*(p[2, :2] - p[1, :2])) / step)); f = np.linspace(0, 1, n, endpoint=False)[:, None]; u = t[1] + (t[2] - t[1]) * f
        L = lambda a, b, ta, tb: a * (tb - u) / (tb - ta) + b * (u - ta) / (tb - ta)
        a1 = L(p[0], p[1], t[0], t[1]); a2 = L(p[1], p[2], t[1], t[2]); a3 = L(p[2], p[3], t[2], t[3])
        q = L(L(a1, a2, t[0], t[2]), L(a2, a3, t[1], t[3]), t[1], t[2])
        q[:, 2:] = p[1, 2:] + (p[2, 2:] - p[1, 2:]) * f
        out.append(q)
    return np.vstack(out + [P[-2][None]])


def polydist(n, pts, R):
    """Distance to a line within R metres, and the position along it as a float point index."""
    ax = axis(n); D = np.full((n, n), 1e18, F); T = np.zeros((n, n), F); cell = S / n
    for i in range(len(pts) - 1):
        a = pts[i, :2]; b = pts[i + 1, :2]
        x0, z0 = np.maximum(np.floor((np.minimum(a, b) - R + S / 2) / cell), 0).astype(int)
        x1, z1 = np.minimum(np.ceil((np.maximum(a, b) + R + S / 2) / cell), n).astype(int)
        if x0 >= x1 or z0 >= z1: continue
        dx, dz = (b - a).astype(F); X = ax[x0:x1][None] - F(a[0]); Z = ax[z0:z1][:, None] - F(a[1])
        t = np.clip((X * dx + Z * dz) / (dx * dx + dz * dz + F(1e-9)), 0, 1)
        d = (X - t * dx) ** 2 + (Z - t * dz) ** 2; w = D[z0:z1, x0:x1]; m = d < w
        w[m] = d[m]; T[z0:z1, x0:x1][m] = (t + i)[m]
    return np.sqrt(D), T


def along(v, T):
    return np.interp(T.ravel(), np.arange(len(v)), v).astype(F).reshape(T.shape)


def png(path, rgb):
    h, w, _ = rgb.shape; raw = np.zeros((h, w * 3 + 1), np.uint8); raw[:, 1:] = rgb.reshape(h, -1)
    c = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + c(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + c(b"IDAT", zlib.compress(raw.tobytes(), 4)) + c(b"IEND", b""))
