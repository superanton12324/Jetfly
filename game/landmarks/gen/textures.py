# Shared textures for the landmarks: raw layers in a work folder, then tex/*.res.
#   /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 landmarks/gen/textures.py <work folder>
#   tools/gd run res://landmarks/gen/pack.tscn -- <work folder>
# albedo: rgb around a mean of 0.5 linear (times 2 x vertex colour), a = wear. normal: rg, b roughness, a cavity.
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texlib import *
import texlib


def courses(rows, cols, seed, joint, tile, wob=0.0):
    """Stone or brick courses: mask 1 on the stone, id per stone."""
    w = wob * fbm(seed + 9, 3, 60, 1.3)
    v = (yy + w * 0.6) * rows; j = np.floor(v).astype(int) % rows
    rng = np.random.default_rng(seed); shift = rng.uniform(0, 1, rows).astype(np.float32)
    u = (xx + w) * cols + shift[j]; i = np.floor(u).astype(int) % cols
    # every second joint wanders, so the stones differ in length
    jit = rng.uniform(-0.28, 0.28, (rows, cols)).astype(np.float32)
    fu = u % 1; left = jit[j, i]; right = 1 + jit[j, (i + 1) % cols]
    i = np.where(fu < left, i - 1, np.where(fu > right, i + 1, i)) % cols
    du = np.minimum(np.abs(fu - left), np.abs(fu - right)) * tile / cols
    dv = np.minimum(v % 1, 1 - v % 1) * tile / rows
    d = np.minimum(du, dv)
    return ss(joint * 0.6, joint * 1.8, d), j, i, d, rng.uniform(-1, 1, (3, rows, cols)).astype(np.float32)


def stone(seed=301, rows=10, cols=6, T=4.0, moss=0.0, wob=0.004):
    b, j, i, d, r = courses(rows, cols, seed, 0.014, T, wob)
    f = fbm(seed + 1, 2, 60, 1.4); g = fbm(seed + 2, 40, 900, 0.7); p = pits(seed + 3, 1.6, 0.8)
    c = (0.50 + 0.13 * r[0][j, i] + 0.05 * f + 0.05 * g) * (1 - 0.3 * p)
    c = c * (0.42 + 0.58 * b)
    col = warm(c, 0.5, np.clip(0.5 + 0.5 * r[1][j, i], 0, 1))
    if moss:
        m = ss(0.5, 1.7, fbm(seed + 5, 2, 70, 1.3) + 0.5 * (1 - b))[..., None] * moss
        col = col * (1 - m) + np.array([0.24, 0.30, 0.10], np.float32) * m * (1 + 0.2 * g[..., None])
    h = 0.03 * b * (0.7 + 0.3 * r[2][j, i]) + 0.004 * f + 0.0025 * g + 0.02 * ss(0, 0.08, d)
    return layer(T, col, h, 0.88 + 0.03 * g, None, 0.4 + 0.6 * b)


def dam():
    T = 12.0
    f = fbm(311, 1, 50, 1.6); g = fbm(312, 40, 900, 0.8); s = fbm(313, 2, 200, 1.2, ax=0.7, ay=16)
    j = np.maximum(line(xx, 1, 0.03 / T), line(yy, 6, 0.018 / T))
    c = (0.52 + 0.05 * f + 0.02 * g - 0.07 * ss(0, 2, s) + 0.03 * ss(1, 2.5, -s)) * (1 - 0.45 * j)
    return layer(T, warm(c, 0.4, ss(-0.5, 2, f)), 0.002 * f + 0.0006 * g - 0.02 * j, 0.88 + 0.03 * g, None, 1 - 0.5 * j)


def plaster():
    T = 4.0
    f = fbm(321, 1, 30, 1.6); g = fbm(322, 20, 500, 1.1); s = fbm(323, 3, 200, 1.3, ax=0.8, ay=14)
    c = 0.5 + 0.02 * f + 0.008 * g - 0.03 * ss(0.4, 2.4, s)
    return layer(T, warm(c, 0.3, ss(0, 2, s)), 0.0025 * g + 0.004 * f, 0.9 + 0 * f)


def pantiles():
    T = 3.0; cols, rows = 14, 9
    j = np.floor(yy * rows).astype(int) % rows; i = np.floor(xx * cols).astype(int) % cols
    u = (xx * cols) % 1; v = (yy * rows) % 1            # v runs down the roof
    r = np.random.default_rng(331).uniform(-1, 1, (3, rows, cols)).astype(np.float32)
    wave = 0.5 + 0.5 * np.cos((u - 0.35) * 2 * np.pi)
    f = fbm(332, 1, 30, 1.5); g = fbm(333, 40, 800, 0.7); lich = ss(1.5, 2.4, fbm(334, 6, 200, 1.0) + 0.5 * f)
    edge = 1 - ss(0.0, 0.10, v)
    k = r[0][j, i]
    c = (0.5 + 0.07 * k + 0.05 * f + 0.02 * g) * (0.62 + 0.38 * wave) * (1 - 0.55 * edge)
    col = c[..., None] * (1 + np.array([0.0, 0.03, 0.04], np.float32) * r[1][j, i][..., None])
    col = col * (1 - 0.35 * lich[..., None]) + np.array([0.42, 0.42, 0.36], np.float32) * 0.35 * lich[..., None]
    return layer(T, col, 0.045 * wave + 0.03 * v + 0.003 * k, 0.78 + 0.05 * g, None, 0.5 + 0.5 * wave * (1 - 0.6 * edge))


def slate():
    T = 3.0
    b, j, i, d, r = courses(12, 10, 341, 0.006, T, 0.0)
    v = (yy * 12) % 1
    f = fbm(342, 1, 40, 1.5); g = fbm(343, 40, 900, 0.7)
    c = (0.5 + 0.13 * r[0][j, i] + 0.04 * f + 0.03 * g) * (0.5 + 0.5 * b) * (1 - 0.35 * (1 - ss(0, 0.12, v)))
    return layer(T, c, 0.018 * v + 0.004 * r[1][j, i] + 0.0008 * g, 0.62 + 0.06 * g + 0.05 * r[2][j, i], None, 0.5 + 0.5 * b)


def grain(seed):
    return fbm(seed, 2, 700, 1.0, ax=0.25, ay=5.0)


def plank():
    T = 3.0; n = 18
    i = np.floor(xx * n).astype(int) % n; u = (xx * n) % 1
    r = np.random.default_rng(351).uniform(-1, 1, (3, n)).astype(np.float32)
    g = grain(352); f = fbm(353, 1, 40, 1.5)
    gap = 1 - ss(0.02, 0.06, np.minimum(u, 1 - u))
    c = (0.5 + 0.06 * r[0][i] + 0.045 * g + 0.04 * f) * (1 - 0.65 * gap)
    pale = ss(1.0, 2.6, 0.8 * f + 0.6 * g)
    return layer(T, c, 0.0014 * g - 0.012 * gap + 0.003 * r[1][i], 0.72 + 0.05 * g, pale, 1 - 0.6 * gap)


def log():
    T = 2.4; n = 8
    v = (yy * n) % 1; i = np.floor(yy * n).astype(int) % n
    r = np.random.default_rng(361).uniform(-1, 1, (2, n)).astype(np.float32)
    round_ = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1))
    g = np.rot90(grain(362)).copy(); f = fbm(363, 1, 40, 1.5)
    crack = ss(1.7, 2.3, g) * ss(0.0, 1.0, f)
    c = (0.5 + 0.07 * r[0][i] + 0.05 * g + 0.04 * f) * (0.35 + 0.65 * ss(0.1, 0.7, round_)) * (1 - 0.5 * crack)
    return layer(T, c, 0.11 * round_ + 0.002 * g - 0.01 * crack, 0.74 + 0.04 * g, None, 0.35 + 0.65 * ss(0, 0.7, round_))


def thatch():
    T = 3.0
    g = fbm(371, 4, 800, 0.8, ax=0.5, ay=5.0); f = fbm(372, 1, 30, 1.5)
    v = (yy * 5) % 1; edge = 1 - ss(0, 0.12, v + 0.03 * fbm(373, 10, 200, 1.0))
    c = (0.5 + 0.10 * g + 0.05 * f) * (1 - 0.4 * edge)
    return layer(T, warm(c, 0.3, ss(-1, 1, f)), 0.02 * g + 0.05 * v, 0.95 + 0 * f, None, np.clip(0.75 + 0.2 * g, 0.3, 1), 0.7)


def rock():
    T = 8.0
    f = fbm(381, 1, 200, 1.7); a = np.abs(fbm(382, 2, 120, 1.5)); g = fbm(383, 30, 900, 0.8)
    crack = ss(0.10, 0.0, a) * ss(-0.3, 0.8, fbm(384, 1, 8, 1.0))
    c = (0.5 + 0.08 * f + 0.04 * g) * (1 - 0.45 * crack)
    lich = ss(1.2, 1.8, fbm(385, 4, 200, 1.0))[..., None] * 0.4
    col = warm(c, 0.3, ss(-1, 1, f)) * (1 - lich) + np.array([0.52, 0.52, 0.42], np.float32) * lich
    return layer(T, col, 0.10 * f + 0.006 * g - 0.05 * crack, 0.9 + 0.02 * g, None, np.clip(0.8 + 0.12 * f - 0.5 * crack, 0.2, 1))


def road():
    T = 6.0
    f = fbm(391, 1, 30, 1.6); g = fbm(392, 90, 800, 0.2); m = fbm(393, 3, 80, 1.3)
    crack = ss(0.04, 0.0, np.abs(fbm(394, 2, 80, 1.5))) * ss(0.4, 1.4, fbm(395, 1, 8, 1.0))
    c = (0.5 + 0.03 * f + 0.05 * g + 0.03 * m) * (1 - 0.35 * crack)
    return layer(T, warm(c, 0.2, ss(-1, 1.5, m)), 0.002 * g - 0.004 * crack, 0.9 + 0 * f, None, 1 - 0.3 * crack)


def carved():
    return stone(401, 6, 4, 4.0, 0.85, 0.006)


def redbrick():
    a, n = brick()
    g = a[..., :3].astype(np.float32).mean(axis=2, keepdims=True)
    a[..., :3] = np.clip(0.35 * a[..., :3] + 0.65 * g, 0, 255).astype(np.uint8)
    return a, n


L = [stone, dam, corrugated, plaster, pantiles, slate, painted, redbrick, plank, log, thatch, rock, galvanised, gravel, road, carved]

if __name__ == "__main__":
    out = sys.argv[1]
    sheets = [[], []]
    for i, fn in enumerate(L):
        for k, a in enumerate(fn()):
            h = half(a)
            h.tofile("%s/%s_%02d.raw" % (out, "albedo normal".split()[k], i))
            sheets[k].append(h[::4, ::4, :3])
        print(i, fn.__name__, flush=True)
    macro().tofile(out + "/macro_00.raw")
    for k, n in enumerate("ab"):
        png("%s/%s.png" % (out, n), np.vstack([np.hstack(sheets[k][r * 4:r * 4 + 4]) for r in range(4)]).copy())
