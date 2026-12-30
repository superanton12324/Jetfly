# Tileable ground textures and the glyph atlas, written as raw RGBA8 files for bake.gd.
import numpy as np, os, sys, math
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'raw')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)

def noise(n, lo, hi, slope=1.0, stretch=(1, 1), seed=0):
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    ky = np.fft.fftfreq(n) * n * stretch[1]; kx = np.fft.fftfreq(n) * n * stretch[0]
    k = np.hypot(kx[None, :], ky[:, None]); k[0, 0] = 1
    a = k ** -slope * (k >= lo) * (k <= hi); a[0, 0] = 0
    v = np.real(np.fft.ifft2(f * a))
    return (v - v.mean()) / v.std()

def norm01(v, k=2.5): return np.clip(v / (2 * k) + 0.5, 0, 1)

def normals(h, scale):
    dx = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * scale
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * scale
    l = np.sqrt(dx * dx + dy * dy + 1)
    return dx / l * .5 + .5, dy / l * .5 + .5

def save(name, chans):
    a = np.stack(chans, -1)
    (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8).tofile(os.path.join(OUT, name + '.rgba'))
    print(name, a.shape, [round(float(c.mean()), 3) for c in chans])

def stamp(img, x, y, r, amp, mode='max'):
    n = img.shape[0]; R = int(math.ceil(r)) + 1
    ys = np.arange(int(y) - R, int(y) + R + 1); xs = np.arange(int(x) - R, int(x) + R + 1)
    d2 = ((xs[None, :] - x) ** 2 + (ys[:, None] - y) ** 2) / (r * r)
    v = amp * np.clip(1 - d2, 0, 1) ** .6
    ix = np.ix_(ys % n, xs % n)
    img[ix] = np.maximum(img[ix], v) if mode == 'max' else img[ix] + v

def asphalt(n=1024):   # 2 m tile, 2 mm per pixel
    h = np.zeros((n, n)); tone = np.zeros((n, n))
    for i in range(26000):
        x, y = rng.random(2) * n; r = rng.uniform(2.0, 5.5)
        stamp(h, x, y, r, rng.uniform(.45, 1))
    ids = norm01(noise(n, 60, 260, .4, seed=3))
    h = h + .12 * noise(n, 40, 500, .5, seed=4)
    nx, ny = normals(h, 1.3)
    tone = np.clip(.5 + .22 * (h - h.mean()) / h.std() * .8 + .35 * (ids - .5), 0, 1)
    save('asphalt', [nx, ny, tone, norm01(h - h.mean(), .8)])

def concrete(n=1024):  # 4 m tile, 4 mm per pixel
    broom = noise(n, 30, 480, .35, (1, .06), 11)
    h = .5 * broom + .5 * noise(n, 8, 500, .8, seed=12)
    pores = np.zeros((n, n))
    for i in range(5000):
        x, y = rng.random(2) * n
        stamp(pores, x, y, rng.uniform(1.2, 3.2), rng.uniform(.4, 1))
    h -= 1.6 * pores
    nx, ny = normals(h, .28)
    tone = np.clip(.5 + .11 * noise(n, 2, 300, .9, seed=13) + .03 * broom - .3 * pores, 0, 1)
    save('concrete', [nx, ny, tone, norm01(h)])

def walk(img, x, y, a, length, w, wander, amp=1.0):
    pts = []
    for i in range(int(length)):
        a += rng.normal(0, wander); a += .02 * math.sin(i * .07)
        x += math.cos(a); y += math.sin(a)
        ww = w * (.6 + .6 * rng.random()) * min(1, (length - i) / 40 + .15)
        stamp(img, x, y, max(ww, .7), amp)
        if rng.random() < .006 and length > 120 and w > .9:
            pts.append((x, y, a + rng.choice([-1, 1]) * rng.uniform(.5, 1.3), (length - i) * rng.uniform(.2, .6), w * .75))
    for p in pts: walk(img, *p, wander, amp)

def macro(n=2048):     # 64 m tile, 3 cm per pixel
    cr = np.zeros((n, n)); tar = np.zeros((n, n)); oil = np.zeros((n, n)); patch = np.zeros((n, n))
    for i in range(26): walk(cr, *(rng.random(2) * n), rng.random() * 6.3, rng.uniform(150, 900), rng.uniform(.8, 1.35), .16)
    for i in range(9): walk(tar, *(rng.random(2) * n), rng.random() * 6.3, rng.uniform(250, 900), 2.4, .07)
    for i in range(170):
        x, y = rng.random(2) * n; r = rng.uniform(3, 26) * (1 if rng.random() < .8 else 1.8)
        for j in range(int(rng.integers(2, 9))):
            stamp(oil, x + rng.normal(0, r * .7), y + rng.normal(0, r * .7), r * rng.uniform(.2, 1), rng.uniform(.25, 1))
    for i in range(15):
        x, y = rng.integers(0, n, 2); w, h = rng.integers(40, 260, 2)
        ix = np.ix_(np.arange(y, y + h) % n, np.arange(x, x + w) % n); v = rng.choice([-1, 1]) * rng.uniform(.35, 1)
        patch[ix] = v
        for e in (np.ix_(np.arange(y, y + h) % n, np.array([x, x + 1, x + w, x + w + 1]) % n), np.ix_(np.array([y, y + 1, y + h, y + h + 1]) % n, np.arange(x, x + w) % n)):
            tar[e] = np.maximum(tar[e], .8)
    oil *= norm01(noise(n, 20, 400, .8, seed=21), 1.5) * 1.5
    save('macro', [np.clip(cr, 0, 1), .5 + .5 * patch, np.clip(oil, 0, 1), np.clip(tar, 0, 1)])
    # Soft noises: large blotches, streaks along y, fine wear, puddle height.
    m = 1024
    save('noise', [norm01(noise(m, 1, 60, 1.3, seed=31)), norm01(noise(m, 6, 500, .55, (1, 14), 32), 2.2),
                   norm01(noise(m, 8, 500, .75, seed=33)), norm01(noise(m, 1, 24, 1.7, seed=34))])

# Glyphs: strokes on a 4 x 6 grid (y down), arcs as (cx, cy, r, a0, a1) in degrees.
S = {
 '0': [('A', 2, 2, 2, 180, 360), ('A', 2, 4, 2, 0, 180), (0, 2, 0, 4), (4, 2, 4, 4)],
 '1': [(2, 0, 2, 6), (2, 0, .9, 1.1)],
 '2': [('A', 2, 2, 2, 180, 380), (3.88, 2.7, 0, 6), (0, 6, 4, 6)],
 '3': [('A', 2, 1.5, 1.5, 200, 450), ('A', 2, 4.25, 1.75, -90, 160)],
 '4': [(2.8, 0, 0, 4), (0, 4, 4, 4), (3, 2.2, 3, 6)],
 '5': [(3.7, 0, .4, 0), (.4, 0, .2, 2.7), ('A', 2, 4, 2, 220, 510)],
 '6': [('A', 2, 4, 2, 0, 360), (0, 4, 0, 2.2), ('A', 2, 2, 2, 180, 330)],
 '7': [(0, 0, 4, 0), (4, 0, 1.4, 6)],
 '8': [('A', 2, 1.45, 1.45, 0, 360), ('A', 2, 4.4, 1.6, 0, 360)],
 '9': [('A', 2, 2, 2, 0, 360), (4, 2, 4, 3.8), ('A', 2, 4, 2, 0, 150)],
 'A': [(0, 6, 2, 0), (2, 0, 4, 6), (.75, 3.9, 3.25, 3.9)],
 'B': [(0, 0, 0, 6), (0, 0, 2.4, 0), (0, 2.8, 2.4, 2.8), (0, 6, 2.4, 6), ('A', 2.4, 1.4, 1.4, -90, 90), ('A', 2.4, 4.4, 1.6, -90, 90)],
 'C': [('A', 2, 2, 2, 180, 340), ('A', 2, 4, 2, 20, 180), (0, 2, 0, 4)],
 'D': [(0, 0, 0, 6), (0, 0, 2, 0), (0, 6, 2, 6), ('A', 2, 2, 2, -90, 0), ('A', 2, 4, 2, 0, 90), (4, 2, 4, 4)],
 'E': [(0, 0, 0, 6), (0, 0, 3.7, 0), (0, 3, 3, 3), (0, 6, 3.7, 6)],
 'F': [(0, 0, 0, 6), (0, 0, 3.7, 0), (0, 3, 3, 3)],
 'G': [('A', 2, 2, 2, 180, 340), ('A', 2, 4, 2, 0, 180), (0, 2, 0, 4), (4, 4, 4, 3.3), (4, 3.3, 2.3, 3.3)],
 'H': [(0, 0, 0, 6), (4, 0, 4, 6), (0, 3, 4, 3)],
 'I': [(2, 0, 2, 6)],
 'K': [(0, 0, 0, 6), (4, 0, 0, 3.6), (1.4, 2.5, 4, 6)],
 'L': [(0, 0, 0, 6), (0, 6, 3.7, 6)],
 'M': [(0, 6, 0, 0), (0, 0, 2, 3.4), (2, 3.4, 4, 0), (4, 0, 4, 6)],
 'N': [(0, 6, 0, 0), (0, 0, 4, 6), (4, 6, 4, 0)],
 'O': [('A', 2, 2, 2, 180, 360), ('A', 2, 4, 2, 0, 180), (0, 2, 0, 4), (4, 2, 4, 4)],
 'P': [(0, 0, 0, 6), (0, 0, 2.4, 0), (0, 3.2, 2.4, 3.2), ('A', 2.4, 1.6, 1.6, -90, 90)],
 'R': [(0, 0, 0, 6), (0, 0, 2.4, 0), (0, 3.2, 2.4, 3.2), ('A', 2.4, 1.6, 1.6, -90, 90), (1.8, 3.2, 4, 6)],
 'S': [('A', 2, 1.55, 1.55, 90, 340), ('A', 2, 4.4, 1.6, -90, 160)],
 'T': [(0, 0, 4, 0), (2, 0, 2, 6)],
 'U': [(0, 0, 0, 4), (4, 0, 4, 4), ('A', 2, 4, 2, 0, 180)],
 'V': [(0, 0, 2, 6), (2, 6, 4, 0)],
 'X': [(0, 0, 4, 6), (4, 0, 0, 6)],
 'Y': [(0, 0, 2, 3), (4, 0, 2, 3), (2, 3, 2, 6)],
 '-': [(.6, 3, 3.4, 3)],
 '<': [(0, 3, 4, 3), (0, 3, 1.6, 1.4), (0, 3, 1.6, 4.6)],
 '>': [(0, 3, 4, 3), (4, 3, 2.4, 1.4), (4, 3, 2.4, 4.6)],
}
ORDER = '0123456789ABCDEFGHIKLMNOPRSTUVXY-<>'
def glyphs():          # 8 x 8 cells of 64 x 96 px; one unit = 11 px, stroke half width .42 units
    cw, ch, u = 64, 96, 11.0
    img = np.zeros((8 * ch, 8 * cw))
    yy, xx = np.mgrid[0:ch, 0:cw]; x = (xx + .5 - cw / 2) / u + 2; y = (yy + .5 - ch / 2) / u + 3
    for i, c in enumerate(ORDER):
        d = np.full((ch, cw), 9.0)
        for s in S[c]:
            if s[0] == 'A':
                _, cx, cy, r, a0, a1 = s
                a = np.degrees(np.arctan2(y - cy, x - cx)); a = (a - a0) % 360
                on = a <= (a1 - a0)
                e = [np.hypot(x - cx - r * math.cos(math.radians(t)), y - cy - r * math.sin(math.radians(t))) for t in (a0, a1)]
                d = np.minimum(d, np.where(on, np.abs(np.hypot(x - cx, y - cy) - r), np.minimum(*e)))
            else:
                x0, y0, x1, y1 = s; dx, dy = x1 - x0, y1 - y0
                t = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
                d = np.minimum(d, np.hypot(x - x0 - t * dx, y - y0 - t * dy))
        img[(i // 8) * ch:(i // 8 + 1) * ch, (i % 8) * cw:(i % 8 + 1) * cw] = np.clip(.5 + (.42 - d) / 1.6, 0, 1)
    save('glyphs', [img] * 4)

for f in (sys.argv[1:] or ['asphalt', 'concrete', 'macro', 'glyphs']): globals()[f]()
