# Makes the shared textures as raw files in a work folder; pack.gd then writes tex/*.res (compressed on the GPU, 1K per layer).
#   /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 airbase/buildings/gen/textures.py <work folder>
#   tools/gd run res://airbase/buildings/gen/pack.tscn -- <work folder>
# albedo: rgb = colour around a mean of 0.5 linear (times 2 x vertex colour), a = wear (rust, bare metal)
# normal: rg = normal, b = roughness, a = cavity (1 = open)
# macro:  r = blotches, g = vertical runs, b = leaks, a = fine cloud
import struct
import sys
import zlib
import numpy as np

N = 2048
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32) / N   # y runs down the image


def png(path, a):
    h, w, c = a.shape
    raw = np.empty((h, w * c + 1), np.uint8)
    raw[:, 0] = 0
    raw[:, 1:] = a.reshape(h, -1)
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw.tobytes(), 1)) + chunk(b"IEND", b""))


def fbm(seed, lo, hi, beta=1.6, ax=1.0, ay=1.0, n=N):
    """Tileable noise, mean 0 and deviation 1. lo..hi = waves per tile, ax/ay stretch the pattern."""
    rng = np.random.default_rng(seed)
    f = np.fft.rfft2(rng.standard_normal((n, n)).astype(np.float32))
    ky = np.fft.fftfreq(n)[:, None] * n * ay
    kx = np.fft.rfftfreq(n)[None, :] * n * ax
    k = np.sqrt(kx * kx + ky * ky)
    amp = np.where((k >= lo) & (k <= hi), np.maximum(k, 1e-3) ** (-beta), 0)
    r = np.fft.irfft2(f * amp, s=(n, n)).astype(np.float32)
    return (r - r.mean()) / (r.std() + 1e-9)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cell(count, seed, lo=0.0, hi=1.0, count2=None, stagger=False):
    """One random value per panel."""
    rows = count2 or count
    r = np.random.default_rng(seed).uniform(lo, hi, (rows, count)).astype(np.float32)
    j = np.minimum((yy * rows).astype(int), rows - 1)
    i = ((xx * count + (0.5 * (j % 2) if stagger else 0)).astype(int)) % count
    return r[j, i]


def line(coord, count, half):
    """Distance based joint mask: 1 in the joint. half = half width as a part of the tile."""
    d = np.abs((coord * count + 0.5) % 1.0 - 0.5) / count
    return 1 - ss(half * 0.6, half * 1.4, d)


def pits(seed, density, size):
    a = fbm(seed, 40, 400, 0.6)
    b = fbm(seed + 1, 4, 30, 1.0)
    return ss(density, density + size, a + 0.35 * b)


def holes(nx, ny, r, ox=0.5, oy=0.5):
    u = ((xx * nx - ox + 0.5) % 1.0 - 0.5) / nx
    v = ((yy * ny - oy + 0.5) % 1.0 - 0.5) / ny
    return 1 - ss(r * 0.75, r * 1.2, np.sqrt(u * u + v * v))


def layer(tile, rgb, height, rough, wear=None, cav=None, strength=1.0):
    """rgb: linear colour (n,n,3) or grey (n,n). height in metres, tile in metres."""
    if rgb.ndim == 2:
        rgb = np.repeat(rgb[..., None], 3, 2)
    rgb = rgb / np.maximum(rgb.mean(axis=(0, 1), keepdims=True), 1e-4) * 0.5
    texel = tile / N
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * texel) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * texel) * strength
    l = np.sqrt(dx * dx + dy * dy + 1)
    if cav is None:
        cav = np.ones((N, N), np.float32)
    if wear is None:
        wear = np.zeros((N, N), np.float32)
    s = np.clip(rgb, 0, 1)
    s = np.where(s <= 0.0031308, s * 12.92, 1.055 * np.maximum(s, 1e-6) ** (1 / 2.4) - 0.055)
    a = np.dstack([s, np.clip(wear, 0, 1)])
    b = np.dstack([0.5 - 0.5 * dx / l, 0.5 + 0.5 * dy / l, np.clip(rough, 0.03, 1), np.clip(cav, 0, 1)])
    return (a * 255 + 0.5).astype(np.uint8), (b * 255 + 0.5).astype(np.uint8)


def warm(g, amount, t):
    """Tint a grey field towards brown where t is high."""
    c = np.array([1.0, 0.86, 0.68], np.float32)
    return g[..., None] * (1 + (c - 1) * (amount * t)[..., None])


def concrete_panel():
    T = 6.0
    f = fbm(1, 2, 60, 1.5); g = fbm(2, 30, 700, 0.8); p = pits(3, 2.1, 0.7)
    j = np.maximum(line(xx, 2, 0.010 / T), line(yy, 4, 0.010 / T))     # 3 x 1.5 m panels
    tie = holes(4, 8, 0.016 / T)
    c = 0.5 + 0.035 * f + 0.02 * g + cell(2, 4, -0.035, 0.035, 4)
    edge = 1 - ss(0, 0.05 / T, np.abs((yy * 4 + 0.5) % 1 - 0.5) / 4)
    c = c * (1 - 0.6 * j) * (1 - 0.45 * tie) * (1 - 0.25 * p) * (1 - 0.06 * edge)
    h = 0.0006 * f + 0.0002 * g - 0.012 * j - 0.010 * tie - 0.002 * p
    return layer(T, warm(c, 0.35, ss(-0.5, 2, f)), h, 0.82 + 0.04 * g - 0.03 * f, None, 1 - 0.7 * np.maximum(j, tie))


def concrete_rough():
    T = 6.0
    f = fbm(11, 2, 40, 1.7); g = fbm(12, 40, 900, 0.7); p = pits(13, 1.7, 0.8); s = fbm(14, 3, 200, 1.3, ax=6, ay=0.5)
    boards = line(yy, 30, 0.004 / T)
    crack = ss(0.045, 0.0, np.abs(fbm(15, 3, 90, 1.6))) * ss(0.7, 1.7, fbm(16, 1, 6, 1.0))
    c = 0.5 + 0.06 * f + 0.03 * g - 0.03 * s
    c = c * (1 - 0.3 * p) * (1 - 0.14 * boards) * (1 - 0.45 * crack)
    h = 0.0012 * f + 0.0004 * g - 0.003 * p - 0.0022 * boards - 0.004 * crack
    return layer(T, warm(c, 0.4, ss(-0.5, 2, f)), h, 0.88 + 0.04 * g, None, 1 - 0.4 * p - 0.4 * crack)


def rib(coord, count, top, slope):
    """Trapezoid profile 0..1."""
    d = np.abs((coord * count) % 1.0 - 0.5) * 2
    return 1 - ss(top, top + slope, d)


def corrugated():
    T = 4.0
    r = rib(xx, 16, 0.42, 0.22)
    f = fbm(21, 2, 60, 1.6); g = fbm(22, 60, 900, 0.6); st = fbm(23, 4, 300, 1.2, ax=0.6, ay=14)
    lap = line(yy, 1, 0.006 / T); vl = line(xx + 0.5 / 16, 4, 0.004 / T)
    scr = holes(16, 4, 0.011 / T, 0.5, 0.5)
    w = ss(1.35, 2.4, 0.8 * f + 0.7 * st + 0.35 * g + 1.6 * lap + 1.5 * scr)
    c = (0.5 + 0.02 * f - 0.035 * ss(0, 2, st)) * (0.86 + 0.14 * r) * (1 - 0.4 * lap) * (1 - 0.3 * vl) * (1 - 0.35 * scr)
    h = 0.032 * r + 0.004 * scr + 0.003 * ss(0.0, 0.02 / T, yy) + 0.0002 * f
    return layer(T, c, h, 0.46 + 0.05 * f + 0.04 * st, w, 0.72 + 0.28 * r)


def sandwich():
    T = 8.0
    j = np.maximum(line(yy, 8, 0.009 / T), line(xx, 2, 0.011 / T))
    micro = 0.5 + 0.5 * np.cos(yy * 2 * np.pi * 160)
    f = fbm(31, 1, 30, 1.7); g = fbm(32, 60, 900, 0.6); st = fbm(33, 4, 260, 1.2, ax=0.7, ay=16)
    oil = fbm(34, 6, 26, 1.0)
    c = (0.5 + 0.014 * f - 0.022 * ss(0.2, 2.2, st) + cell(2, 35, -0.010, 0.010, 8)) * (1 - 0.62 * j)
    h = 0.0011 * micro - 0.014 * j + 0.0009 * oil
    w = ss(2.0, 3.1, f + 0.6 * st + 0.5 * g + 1.0 * j)
    return layer(T, c, h, 0.40 + 0.04 * f + 0.03 * st, w, 1 - 0.75 * j)


def seam_roof():
    T = 4.0
    d = np.abs((xx * 8) % 1.0 - 0.5) / 8 * T
    s = 1 - ss(0.010, 0.022, d)
    side = 1 - ss(0.02, 0.09, d)
    f = fbm(41, 1, 40, 1.7); g = fbm(42, 60, 900, 0.6); st = fbm(43, 3, 220, 1.3, ax=0.8, ay=14); oil = fbm(44, 3, 14, 1.0, ax=1.4)
    lap = line(yy, 1, 0.006 / T)
    c = (0.5 + 0.03 * f - 0.05 * ss(0, 2, st)) * (1 - 0.22 * side * (1 - s)) * (1 - 0.3 * lap)
    h = 0.038 * s + 0.0016 * oil
    return layer(T, c, h, 0.42 + 0.06 * f + 0.05 * st, ss(1.7, 2.8, f + 0.8 * st + 0.4 * g), 1 - 0.35 * side * (1 - s))


def membrane():
    T = 6.0
    f = fbm(51, 1, 30, 1.8); g = fbm(52, 200, 1000, 0.1); m = fbm(53, 3, 60, 1.4)
    j = line(xx, 6, 0.012 / T); j2 = line(yy + 0.08 * (np.floor(xx * 6) % 3), 1, 0.012 / T)
    pud = ss(0.9, 1.5, f)
    c = (0.5 + 0.05 * f + 0.10 * g * 0.5 + 0.03 * m) * (1 - 0.35 * np.maximum(j, j2)) * (1 - 0.22 * pud)
    rim = ss(0.75, 0.95, f) * (1 - ss(0.95, 1.2, f))
    c = c * (1 + 0.18 * rim)
    h = 0.0011 * g + 0.004 * ss(0, 0.05 / T, (xx * 6 % 1) / 6) - 0.002 * j
    return layer(T, warm(c, 0.3, ss(-0.5, 1.5, m)), h, 0.9 - 0.25 * pud, None, 1 - 0.5 * np.maximum(j, j2))


def painted():
    T = 3.0
    f = fbm(61, 1, 40, 1.6); g = fbm(62, 30, 700, 0.9); st = fbm(63, 3, 260, 1.2, ax=0.8, ay=12)
    chip = ss(1.75, 1.95, 0.75 * g + 0.75 * f)
    bleed = ss(1.1, 2.6, 0.75 * f + 0.6 * st + 0.4 * g)
    c = (0.5 + 0.022 * f - 0.03 * ss(0, 2, st) + 0.008 * g)
    h = 0.00025 * f + 0.00012 * g - 0.0009 * chip
    return layer(T, c, h, 0.44 + 0.06 * f + 0.03 * g, np.maximum(chip, 0.55 * bleed))


def brick():
    T = 2.4
    rows, cols = 36, 10
    j = np.minimum((yy * rows).astype(int), rows - 1)
    shift = np.where(j % 2 == 0, 0.0, 0.5)
    u = (xx * cols + shift) % cols; v = yy * rows
    du = np.minimum(u % 1, 1 - u % 1) * T / cols; dv = np.minimum(v % 1, 1 - v % 1) * T / rows
    wob = 0.0012 * fbm(71, 20, 200, 1.0)
    b = ss(0.0045, 0.0095, np.minimum(du, dv) + wob)
    rnd = np.random.default_rng(72).uniform(-1, 1, (3, rows, cols)).astype(np.float32)
    i = u.astype(int) % cols
    r0, r1, r2 = rnd[0][j, i], rnd[1][j, i], rnd[2][j, i]
    f = fbm(73, 3, 80, 1.4); g = fbm(74, 60, 900, 0.5); p = pits(75, 2.0, 0.7)
    base = np.array([0.60, 0.44, 0.24], np.float32); dark = np.array([0.42, 0.26, 0.13], np.float32); mortar = np.array([0.50, 0.47, 0.42], np.float32)
    k = np.clip(0.35 + 0.35 * r0 + 0.10 * f, 0, 1)[..., None]
    bc = (base * (1 - k) + dark * k) * (1 + 0.12 * r1 + 0.05 * g + 0.04 * f)[..., None] * (1 - 0.3 * p)[..., None]
    c = mortar * (1 + 0.06 * g + 0.05 * f)[..., None] * (1 - b[..., None]) + bc * b[..., None]
    h = 0.006 * b + 0.0008 * r2 * b + 0.0005 * g - 0.002 * p * b
    # keep the hue: divide by one mean, not one per channel
    c = c / c.mean() * 0.5
    a, n = layer(T, c, h, 0.86 + 0.04 * g, None, 0.55 + 0.45 * b)
    return a, n


def grass():
    T = 5.0
    f = fbm(81, 1, 30, 1.5); g = fbm(82, 100, 1000, 0.4); m = fbm(83, 10, 160, 1.0); bl = fbm(84, 60, 1000, 0.5, ax=3.0, ay=0.6)
    dry = ss(0.2, 1.8, f + 0.4 * m)
    c1 = np.array([0.42, 0.50, 0.20], np.float32); c2 = np.array([0.66, 0.56, 0.30], np.float32); soil = np.array([0.30, 0.22, 0.14], np.float32)
    c = c1 * (1 - dry[..., None]) + c2 * dry[..., None]
    bare = ss(1.7, 2.3, f + 0.5 * m)[..., None]
    c = (c * (1 - bare) + soil * bare) * (1 + 0.16 * bl + 0.12 * g + 0.08 * m)[..., None]
    h = 0.012 * bl + 0.010 * g + 0.02 * m
    return layer(T, c, h, 0.93 + 0 * f, None, np.clip(0.75 + 0.15 * bl + 0.1 * g, 0, 1), 0.7)


def epoxy():
    T = 8.0
    f = fbm(91, 1, 14, 1.6); g = fbm(92, 40, 900, 0.9); m = fbm(93, 4, 60, 1.3); sw = fbm(94, 10, 500, 1.1, ax=8, ay=0.8)
    j = np.maximum(line(xx, 1, 0.006 / T), line(yy, 1, 0.006 / T))
    scuff = ss(1.4, 2.6, sw + 0.6 * f)
    tyre = ss(1.6, 2.8, fbm(95, 5, 400, 1.3, ax=0.35, ay=10) + 0.5 * f)
    c = (0.5 + 0.018 * f + 0.010 * g + 0.012 * m) * (1 - 0.5 * j) * (1 - 0.10 * scuff) * (1 - 0.13 * tyre)
    h = 0.00012 * m - 0.004 * j
    return layer(T, c, h, 0.13 + 0.03 * f + 0.03 * m + 0.14 * scuff + 0.10 * tyre + 0.4 * j + 0.01 * g, None, 1 - 0.6 * j)


def liner():
    T = 4.0
    r = rib(xx, 20, 0.5, 0.18)
    j = line(yy, 2, 0.005 / T)
    f = fbm(101, 1, 40, 1.6); g = fbm(102, 60, 900, 0.6)
    perf = holes(160, 160, 0.0045 / T) * (1 - r)
    c = (0.5 + 0.014 * f) * (0.90 + 0.10 * r) * (1 - 0.3 * j) * (1 - 0.35 * perf)
    h = 0.014 * r - 0.002 * j - 0.002 * perf
    return layer(T, c, h, 0.55 + 0.03 * f + 0.02 * g, None, 0.8 + 0.2 * r)


def slats():
    T = 2.0
    v = (yy * 20) % 1.0
    prof = ss(0.0, 0.18, v) * (1 - ss(0.82, 1.0, v))
    f = fbm(111, 1, 40, 1.6); g = fbm(112, 40, 800, 0.8); st = fbm(113, 3, 200, 1.2, ax=0.8, ay=12)
    c = (0.5 + 0.02 * f - 0.03 * ss(0, 2, st)) * (0.55 + 0.45 * prof) * (0.92 + 0.08 * (1 - v))
    h = 0.013 * prof
    return layer(T, c, h, 0.45 + 0.05 * f, ss(1.5, 2.7, f + 0.7 * st + 0.4 * g), 0.45 + 0.55 * prof)


def galvanised():
    T = 2.0
    rng = np.random.default_rng(121); n = 900
    px, py, val = rng.random(n), rng.random(n), rng.uniform(-1, 1, n)
    small = 512
    gy, gx = np.mgrid[0:small, 0:small].astype(np.float32) / small
    best = np.full((small, small), 9.0, np.float32); idx = np.zeros((small, small), int)
    for i in range(n):
        dx = np.abs(gx - px[i]); dx = np.minimum(dx, 1 - dx); dy = np.abs(gy - py[i]); dy = np.minimum(dy, 1 - dy)
        d = dx * dx + dy * dy
        m = d < best; best[m] = d[m]; idx[m] = i
    sp = np.kron(val[idx], np.ones((4, 4))).astype(np.float32)
    f = fbm(122, 1, 40, 1.6); g = fbm(123, 60, 900, 0.6)
    c = 0.5 + 0.035 * sp + 0.05 * f + 0.015 * g
    return layer(T, c, 0.0001 * f, 0.42 + 0.07 * sp + 0.06 * f, ss(1.5, 2.8, f + 0.5 * g))


def gravel():
    T = 4.0
    f = fbm(131, 1, 30, 1.6); g = fbm(132, 90, 500, 0.0); m = fbm(133, 3, 60, 1.3)
    c = 0.5 + 0.10 * g + 0.04 * f + 0.03 * m
    return layer(T, warm(c, 0.25, ss(-0.5, 1.5, m)), 0.004 * g, 0.92 + 0 * f, None, np.clip(0.8 + 0.2 * g, 0.3, 1), 0.6)


def paving():
    T = 4.0
    j = np.maximum(line(xx, 10, 0.006 / T), line(yy, 10, 0.006 / T))
    f = fbm(141, 2, 40, 1.6); g = fbm(142, 100, 900, 0.4)
    moss = ss(0.6, 1.8, fbm(143, 3, 60, 1.2)) * j
    c = (0.5 + 0.03 * f + 0.05 * g * 0.6 + cell(10, 144, -0.04, 0.04)) * (1 - 0.5 * j)
    col = warm(c, 0.2, ss(-0.5, 1.5, f)) * (1 - moss[..., None] * np.array([0.35, 0.1, 0.5], np.float32))
    return layer(T, col, 0.0006 * g - 0.006 * j, 0.88 + 0 * f, None, 1 - 0.6 * j)


def whitepaint():
    T = 4.0
    f = fbm(151, 1, 20, 1.7); g = fbm(152, 40, 900, 0.8); st = fbm(153, 3, 200, 1.3, ax=0.8, ay=16)
    c = 0.5 + 0.015 * f - 0.045 * ss(0.3, 2.3, st) + 0.006 * g
    return layer(T, warm(c, 0.3, ss(0.3, 2.3, st)), 0.0002 * f + 0.0001 * g, 0.5 + 0.05 * f, ss(2.0, 3.2, f + st))


LAYERS = [concrete_panel, concrete_rough, corrugated, sandwich, seam_roof, membrane, painted, brick,
          grass, epoxy, liner, slats, galvanised, gravel, paving, whitepaint]


def macro():
    n = 1024
    q = lambda a, s=0.2: np.clip(0.5 + a * s, 0, 1)
    blot = fbm(201, 1, 40, 1.5, n=n)
    runs = fbm(202, 2, 300, 1.05, ax=0.45, ay=26, n=n)
    leak = fbm(203, 2, 120, 1.0, ax=0.6, ay=18, n=n) * 0.7 + 0.5 * fbm(204, 2, 10, 1.0, n=n)
    cloud = fbm(205, 3, 300, 1.2, n=n)
    return (np.dstack([q(blot), q(runs), q(leak), q(cloud)]) * 255).astype(np.uint8)


def half(a):
    """2x2 average: worked out at 2K, stored at 1K."""
    f = a.astype(np.float32)
    return ((f[::2, ::2] + f[1::2, ::2] + f[::2, 1::2] + f[1::2, 1::2]) * 0.25 + 0.5).astype(np.uint8)


if __name__ == "__main__":
    out = sys.argv[1]
    sheets = [[], []]
    for i, fn in enumerate(LAYERS):
        for k, a in enumerate(fn()):
            h = half(a)
            h.tofile("%s/%s_%02d.raw" % (out, "albedo normal".split()[k], i))
            sheets[k].append(h[::4, ::4, :3])
        print(i, fn.__name__, flush=True)
    macro().tofile(out + "/macro_00.raw")
    for k, n in enumerate("ab"):
        png("%s/%s.png" % (out, n), np.vstack([np.hstack(sheets[k][r * 4:r * 4 + 4]) for r in range(4)]).copy())
