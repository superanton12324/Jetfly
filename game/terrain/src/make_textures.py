# Makes the tileable ground textures. Each layer gives two pictures:
#   a = colour relative to its mean (0.5 = mean) + height,  b = normal xy, roughness, occlusion.
# Colour itself lives in the shader, so all biomes stay in one palette.
import os, sys, zlib, struct
import numpy as np
from concurrent.futures import ProcessPoolExecutor
N = 1024
OUT = sys.argv[1]
fx = np.fft.rfftfreq(N)[None] * N; fy = np.fft.fftfreq(N)[:, None] * N; K = np.hypot(fx, fy)
U, V = np.meshgrid((np.arange(N) + .5) / N, (np.arange(N) + .5) / N)
def norm(a): return (a - a.mean()) / (a.std() + 1e-9)
def noise(seed, beta=1.8, lo=1, hi=400, sx=1.0, sy=1.0):
    r = np.random.default_rng(seed); k = np.hypot(fx * sx, fy * sy)
    f = np.fft.rfft2(r.standard_normal((N, N)))
    return norm(np.fft.irfft2(f * np.where(k < lo, 0, np.maximum(k, 1) ** -beta) * np.exp(-(K / hi) ** 2), s=(N, N)))
def blur(a, px): return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * K * px / N) ** 2), s=(N, N))
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def unit(a, p=1.0): lo, hi = np.percentile(a, [p, 100 - p]); return np.clip((a - lo) / (hi - lo), 0, 1)
def voronoi(n, seed, jit=.9, wx=0, wy=0, nx=None):
    nx = nx or n; r = np.random.default_rng(seed); P = r.random((n, nx, 2)) * jit + (1 - jit) / 2; R = r.random((n, nx, 4))
    x = (U + wx) * nx; y = (V + wy) * n; ix = np.floor(x).astype(int); iy = np.floor(y).astype(int)
    f1 = np.full((N, N), 9.); f2 = f1.copy(); id_ = np.zeros((N, N, 4)); dx = np.zeros((N, N)); dy = dx.copy()
    for j in range(-2, 3):
        for i in range(-2, 3):
            c = P[(iy + j) % n, (ix + i) % nx]; ax = ix + i + c[..., 0] - x; ay = iy + j + c[..., 1] - y; d = np.hypot(ax, ay)
            m = d < f1; f2 = np.where(m, f1, np.minimum(f2, d)); f1 = np.where(m, d, f1)
            id_[m] = R[(iy + j) % n, (ix + i) % nx][m]; dx[m] = ax[m]; dy[m] = ay[m]
    return f1, f2, id_, dx, dy
def tint(v, warm=0.0): return np.stack([v * (1 + warm), v, v * (1 - warm)], -1)

def grass(s, dry):
    b = noise(s, .9, 20, 300, 1, .35) + noise(s + 1, .9, 20, 300, .35, 1); clump = noise(s + 2, 1.7, 3, 60)
    h = unit(b * .5 + clump * .9); t = unit(noise(s + 3, 1.4, 4, 200))
    c = tint(.62 + .55 * h + .2 * (t - .5)); c[..., 0] *= 1 + (.25 + .2 * dry) * (t - .5); c[..., 2] *= 1 - .25 * (t - .5)
    return h, c, .82 + .1 * (1 - h), 4.0, .10 + .06 * dry
def litter(s):
    h = np.zeros((N, N)); c = np.ones((N, N, 3)) * .55
    for k, n in enumerate([26, 34, 44]):
        w = noise(s + 40 + k, 1.6, 4, 90) * .006; f1, f2, i, dx, dy = voronoi(n, s + k, 1, w, -w)
        a = i[..., 0] * 6.28; u = dx * np.cos(a) + dy * np.sin(a); v = dy * np.cos(a) - dx * np.sin(a)
        leaf = ss(.42, .34, np.hypot(u, v * 1.9)); hh = .25 * k + .4 * i[..., 1] + .25 * u; m = (leaf > .1) & (hh > h - .1)
        h = np.where(m, hh, h); c = np.where(m[..., None], tint(.6 + .8 * i[..., 2]) * np.stack([1 + .25 * i[..., 3], np.ones_like(u), 1 - .2 * i[..., 3]], -1), c)
    h = unit(h + .15 * noise(s + 9, 1.2, 10)); return h, c * (.6 + .5 * h)[..., None], .85 - .15 * h, 4.0, .07
def canopy(s, n, cone):
    w = noise(s + 9, 1.7, 6, 60) * .0025; h = np.zeros((N, N)); idd = None; big = noise(s + 5, 1.8, 2, 14)
    for k, m in enumerate([n, int(n * 1.37)]):
        f1, f2, i, dx, dy = voronoi(m, s + k, 1, w, -w); r = .48 + .32 * i[..., 0]; q = np.clip(f1 / r, 0, 1)
        d = (1 - q) if cone else np.sqrt(1 - q * q); d = d * (.55 + .45 * i[..., 1]) * (r / .8)
        if idd is None: h, idd = d, i
        else: g = d > h; h = np.where(g, d, h); idd = np.where(g[..., None], i, idd)
    lump = unit(noise(s + 7, 1.0, 40, 220)); h = np.clip(h * (.8 + .35 * lump) + .04 * big, 0, 1.2); h = unit(h, .2)
    c = tint((.35 + .75 * h) * (.72 + .56 * idd[..., 2])); e = idd[..., 3]
    c[..., 0] *= .8 + .4 * e; c[..., 2] *= 1.12 - .24 * e; return h, c, .9 - .1 * h, 110., 7.0 if cone else 6.0
def soil(s):
    f1, f2, i, *_ = voronoi(40, s, .95, noise(s + 1, 1.6, 8) * .004); g1, g2, j, *_ = voronoi(90, s + 2)
    h = unit(ss(0, .5, f2 - f1) * i[..., 0] * .7 + ss(0, .4, g2 - g1) * j[..., 0] * .35 + .25 * noise(s + 3, 1.8, 2)); return h, tint(.75 + .5 * h, .04), .95 - .08 * h, 5.0, .12
def crop(s):
    w = noise(s, 1.8, 2, 40) * .05; row = np.abs(np.sin((V * 30 + w) * np.pi)); b = noise(s + 1, .8, 25, 350, .5, 1)
    h = unit(row ** .7 * 1.6 + .35 * b + .25 * noise(s + 2, 1.6, 3, 40)); return h, tint(.55 + .85 * h), .85 + .05 * (1 - h), 6.0, .22
def cliff(s, beds, joints, facets, tile, amp, warm=0.):
    # Beds of rock, each broken into blocks by its own joints, bent and cut by large tilted faces.
    r = np.random.default_rng(s); w1, w2 = noise(s, 1.9, 1.5, 90) * .012, noise(s + 1, 1.9, 1.5, 90) * .012
    F1, F2, f, dx, dy = voronoi(facets, s + 2, 1, w1, w2 * 1.4); y = (V + w2 + .05 * np.sin(6.283 * (U + .3)) + (f[..., 2] - .5) * .09) % 1
    e = np.sort(r.random(beds)); k = np.searchsorted(e, y) % beds; lo = e[k - 1]; hi = e[k]; th = (hi - lo) % 1; t = ((y - lo) % 1) / th
    nj = np.round(joints * (.5 + 1.2 * r.random(beds)))[k]; x = (U + w1 * 1.3 + r.random(beds)[k]) * nj; c = np.floor(x) % nj; q = x - np.floor(x)
    R = r.random((beds, int(joints * 2) + 2, 4)); i = R[k, c.astype(int)]; soft = r.random(beds)[k]
    gap = np.minimum(np.minimum(q, 1 - q) / nj * 1.0, np.minimum(t, 1 - t) * th); open_ = ss(-.001, .003, gap); wide = ss(0, .012, gap)
    face = (f[..., 0] - .5) * dx * 1.5 + (f[..., 1] - .5) * dy * 1.5 + f[..., 3] * .5; big = ss(0, .06, F2 - F1)
    chip = 1 - np.abs(noise(s + 4, 1.5, 6, 350)); g1, g2, j, ex, ey = voronoi(joints * 2 + 3, s + 5, 1, w1, w2)
    h = face * .9 + (soft - .5) * .45 + (i[..., 0] - .5) * .38 + (i[..., 1] - .5) * (q - .5) * .35 + (i[..., 2] - .5) * (t - .5) * .3 + ((j[..., 0] - .5) * ex + (j[..., 1] - .5) * ey) * .25 + .05 * chip + .016 * noise(s + 6, 1.3, 25)
    h = unit(h, .4) * (.62 + .2 * open_ + .1 * wide + .08 * big)
    c = tint((.7 + .22 * (soft - .5) + .3 * (i[..., 3] - .5) + .3 * h + .07 * noise(s + 7, 1.3, 3)) * (.62 + .2 * open_ + .1 * wide + .08 * big), warm)
    c[..., 0] *= 1 + .10 * (f[..., 2] - .5); c[..., 2] *= 1 - .10 * (f[..., 2] - .5)
    return h, c, .84 + .1 * (1 - h) - .08 * i[..., 3], tile, amp
def gully(s):
    # Rain gullies: stripes that run down the slope (+V is up), and each finer set runs down the sides of the one before, so they branch.
    r = np.random.default_rng(s); base = noise(s, 2.2, 1, 9) * .035; h = base * 1.0; tilt = 1.0
    for o, (n, amp) in enumerate([(5, .062), (10, .036), (21, .019), (43, .009), (88, .004)]):
        gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * N; gy = tilt + (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * N
        l = np.hypot(gx, gy) + 1e-6; sx, sy = -gy / l, gx / l; P = r.random((n, n, 2)); x, y = U * n, V * n; ix, iy = np.floor(x).astype(int), np.floor(y).astype(int); a = np.zeros((N, N)); w = a + 1e-9; q = a.copy()
        for j in range(-2, 3):
            for i in range(-2, 3):
                c = P[(iy + j) % n, (ix + i) % n]; dx, dy = x - ix - i - c[..., 0], y - iy - j - c[..., 1]; k = np.exp(-2.6 * (dx * dx + dy * dy)); f = (dx * sx + dy * sy) * 6.283 * 1.15
                a += np.cos(f) * k; q += np.sin(f) * k; w = w + k
        m = np.hypot(a, q) + 1e-6; a = a / m * np.minimum(1, m / w * 1.6); h = h + amp * (1 - 2 * np.abs(np.arccos(np.clip(a, -1, 1)) / np.pi) ** .85) * (.65 + .35 * unit(noise(s + 20 + o, 1.8, 2, 12)))
    H = h - blur(h, 200); low = blur(H, 14) - H; deep = unit(low, 1); hh = unit(H, .2)
    c = tint((.80 + .30 * hh - .22 * ss(.55, .95, deep)) * (.92 + .16 * unit(noise(s + 6, 1.3, 6, 300, 1, .25)))); return hh, c, .92 - .08 * deep, 420., 78.
def stones(s, ns, sand=.0, flat=1.):
    h = .12 * unit(noise(s + 20, 1.6, 3)); v = .8 + .3 * unit(noise(s + 21, 1.0, 20)); w = np.zeros((N, N))
    for k, n in enumerate(ns):
        q = noise(s + 30 + k, 1.6, 6) * .0035; f1, f2, i, dx, dy = voronoi(n, s + k, .95, q, -q); r = .25 + .3 * i[..., 0]
        e = f1 * (1 + .25 * np.sin(np.arctan2(dy, dx) * 3 + i[..., 1] * 6.28)); d = np.sqrt(np.clip(1 - (e / r) ** 2, 0, 1)) ** flat * r * 22 / n * (i[..., 3] > sand)
        m = d > h; h = np.where(m, d, h); v = np.where(m, .55 + .9 * i[..., 2] ** 1.3, v); w = np.where(m, i[..., 1], w)
    c = tint(v); c[..., 0] *= 1 + .16 * (w - .5); c[..., 2] *= 1 - .16 * (w - .5); return unit(h, .1), c, .88 - .1 * unit(h), 4.5, .22
def snow(s):
    h = unit(noise(s, 2.0, 1.5, 60, .5, 1.6) + .3 * noise(s + 1, 1.3, 8, 200, .5, 1.5)); return h, tint(.95 + .1 * h), .55 + .2 * unit(noise(s + 2, .6, 60, 500)), 10., .35
def salt(s):
    w1, w2 = noise(s, 1.8, 3, 120) * .006, noise(s + 1, 1.8, 3, 120) * .006
    f1, f2, i, *_ = voronoi(9, s + 2, .8, w1, w2); g1, g2, j, *_ = voronoi(26, s + 3, .95, w1, w2)
    e = f2 - f1; ridge = np.exp(-(e / .045) ** 2) * (.6 + .4 * unit(noise(s + 4, 1.3, 6))); lip = np.exp(-(e / .14) ** 2) * .35; fine = np.exp(-((g2 - g1) / .05) ** 2) * .12
    h = np.clip(ridge * .75 + lip + fine + .06 * noise(s + 5, 1.2, 10) + .1 * i[..., 0], 0, 1.3); h = unit(h, .1)
    c = tint(.86 + .22 * h + .1 * (i[..., 1] - .5) + .05 * noise(s + 6, 1.4, 2)); c[..., 2] *= 1 - .06 * (1 - h); return h, c, .75 - .15 * (1 - h), 16., .16
def ripples(s):
    w = noise(s, 2.1, 1.5, 30) * .35 + noise(s + 1, 1.7, 5, 60) * .09; p = (V * 26 + w * 2.2) % 1; r = np.where(p < .68, p / .68, (1 - p) / .32)
    amp = .7 + .3 * unit(noise(s + 2, 1.9, 2, 20)); h = unit((r * r * (3 - 2 * r)) * amp + .05 * noise(s + 3, .4, 80, 500)); return h, tint(.92 + .13 * h + .03 * noise(s + 4, .3, 100, 500), .015), .9 - .05 * h, 4.5, .06
def strata(s, warm=.05):
    w = noise(s, 2.0, 1.5, 60) * .012; y = (V + w) % 1; r = np.random.default_rng(s); e = np.sort(r.random(34)); a = r.random(35); b = r.random(35)
    k = np.searchsorted(e, y); k = np.where(k == 34, 0, k); lay = a[k]; d = np.full((N, N), 9.)
    for q in e: d = np.minimum(d, np.abs(y - q))
    f1, f2, i, *_ = voronoi(9, s + 3, 1, w * 2, noise(s + 1, 1.9, 2) * .01, 6); joint = ss(0, .05, f2 - f1); fine = noise(s + 5, 1.2, 12, 300, .15, 1.4)
    h = unit(lay * .9 + .12 * fine + .2 * noise(s + 6, 1.9, 2) + .1 * i[..., 0]) * (.45 + .55 * ss(0, .006, d)) * (.75 + .25 * joint)
    return h, tint((.72 + .34 * b[k] + .06 * fine + .16 * h) * (.7 + .3 * ss(0, .005, d)), warm), .88 - .05 * h, 16., 1.1
def karst(s):
    f = np.abs(noise(s, 1.6, 4, 200, 1.6, .5)); h = unit(-np.exp(-(f / .22) ** 2) + .5 * noise(s + 1, 1.8, 2) - .8 * np.exp(-(voronoi(12, s + 2, 1, noise(s + 3, 1.7, 3) * .01)[0] / .16) ** 2))
    return h, tint(.62 + .5 * h + .06 * noise(s + 4, 1.2, 8), .02), .85 - .05 * h, 10., .9
def lava(s):
    w1, w2 = noise(s, 1.9, 2, 90) * .02, noise(s + 1, 1.9, 2, 90) * .02; f1, f2, i, dx, dy = voronoi(6, s + 2, 1, w1, w2)
    rope = np.sin((f1 * 26 + noise(s + 3, 1.8, 3, 40) * 1.6)); clk = unit(noise(s + 4, 1.1, 14, 400)); crack = ss(0, .09, f2 - f1)
    h = unit(i[..., 0] * .4 + .5 * (1 - f1) + .13 * rope * (i[..., 1] > .45) + .35 * clk * (i[..., 1] <= .45) + .08 * clk) * (.35 + .65 * crack)
    return h, tint(.6 + .55 * h + .3 * (i[..., 2] - .5), .02), .8 - .2 * h * (i[..., 1] > .45), 13., 1.0
def ice(s):
    w = noise(s, 1.9, 2, 60) * .02; f = np.abs(noise(s + 1, 1.8, 2, 90, .45, 1.8)); cr = np.exp(-(f / .07) ** 2); g1, g2, i, *_ = voronoi(14, s + 2, 1, w, -w); fine = np.exp(-((g2 - g1) / .03) ** 2)
    h = unit(1 - .8 * cr - .15 * fine + .15 * noise(s + 3, 1.7, 3), .1); c = tint(.8 + .3 * h); c[..., 0] *= .82 + .2 * h; return h, c, .35 + .35 * (1 - h) + .1 * unit(noise(s + 4, 1, 10)), 22., 1.4
def heath(s):
    w = noise(s, 1.7, 4, 90) * .006; f1, f2, i, *_ = voronoi(15, s + 1, 1, w, -w); d = np.sqrt(np.clip(1 - (f1 / (.4 + .4 * i[..., 0])) ** 2, 0, 1)) * (.4 + .6 * i[..., 1]); tw = unit(noise(s + 2, .8, 30, 400))
    h = unit(d + .35 * tw + .1 * noise(s + 3, 1.8, 2)); c = tint((.55 + .6 * h) * (.75 + .5 * i[..., 2])); c[..., 0] *= .85 + .35 * i[..., 3]; c[..., 1] *= 1.05 - .12 * i[..., 3]; return h, c, .9 - .05 * h, 6., .35

LAYERS = [lambda: grass(10, 0), lambda: grass(20, 1), lambda: litter(30), lambda: canopy(40, 13, False), lambda: canopy(50, 19, True), lambda: soil(60),
    lambda: crop(70), lambda: cliff(80, 17, 7, 5, 13., 1.7), lambda: stones(90, [30, 22, 14, 9]), lambda: snow(100), lambda: salt(110), lambda: ripples(120),
    lambda: stones(130, [44, 34, 24], .25, .6), lambda: strata(140), lambda: karst(150), lambda: lava(160), lambda: ice(170), lambda: heath(180),
    lambda: cliff(190, 38, 15, 7, 70., 9.), lambda: gully(200)]
def png(path, a):
    a = (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8); ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    raw = np.concatenate([np.zeros((a.shape[0], 1), np.uint8), a.reshape(a.shape[0], -1)], 1).tobytes()
    open(path, "wb").write(b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", a.shape[1], a.shape[0], 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw, 3)) + ch(b"IEND", b""))
def make(k):
    h, c, r, tile, amp = LAYERS[k](); h = np.clip(h, 0, 1); c = np.clip(c, 0, None); c = c / c.mean((0, 1)) * .5
    s = amp / tile * N; gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * .5 * s; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * .5 * s
    l = np.sqrt(gx * gx + gy * gy + 1); ao = np.clip(1 - sum(np.clip(blur(h, p) - h, 0, 1) * .8 for p in (3, 9, 24)), .15, 1)
    png(f"{OUT}/{k:02d}_a.png", np.dstack([c, h])); png(f"{OUT}/{k:02d}_b.png", np.dstack([-gx / l * .5 + .5, -gy / l * .5 + .5, np.clip(r, 0, 1), ao])); return k
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); which = [int(x) for x in sys.argv[2:]] or range(len(LAYERS))
    with ProcessPoolExecutor(4) as ex: print(list(ex.map(make, which)))
    a, b = noise(1, 1.75, 1), noise(2, 1.75, 1); png(f"{OUT}/noise.png", np.dstack([a / 6 + .5, b / 6 + .5, unit(1 - np.abs(noise(3, 1.9, 2)), .1), noise(4, 1.0, 12) / 6 + .5]))
