# Blender: builds all plant and rock meshes, the leaf/bark texture layers and the impostor pictures.
# tools/gd blender -P vegetation/build/models.py -- <sprite dir> <out dir> [nobake | bake=name,name]
# Everything is modelled each time; bake= limits the slow part. A full bake is too long for one job: do it in two or three.
# Afterwards: tools/gd script res://vegetation/build/pack.gd -- <out dir>
import bpy, sys, os, math, json
import numpy as np
argv = sys.argv[sys.argv.index("--") + 1:]
SPR, OUT = argv[0], argv[1]; BAKE = "nobake" not in argv
PICK = next((a[5:].split(",") for a in argv if a.startswith("bake=")), None)
os.makedirs(OUT, exist_ok=True)
T = 512
SPRITES = ["spruce", "pine", "oak", "beech", "birch", "maple_red", "oak_orange", "birch_gold", "palm", "jungle_a", "jungle_b",
    "sage", "bush", "yucca", "reed", "fern", "grass", "grass_dry", "flower_a", "flower_b",
    "willow", "larch", "heather", "maize", "sunflower", "wheat", "shrub_y", "rush", "meadow", "rape", "beet", "herb"]
LAYERS = SPRITES + ["bark", "bark_birch", "bark_palm", "cactus", "rock"]
L = {n: i for i, n in enumerate(LAYERS)}

# ---------- textures ----------
def noise(n, seed, stretch=(1, 1), beta=1.6):
    r = np.random.default_rng(seed); f = np.fft.fft2(r.standard_normal((n, n)))
    k = np.fft.fftfreq(n) * n; kx, ky = np.meshgrid(k * stretch[0], k * stretch[1]); q = np.sqrt(kx**2 + ky**2); q[0, 0] = 1
    a = np.fft.ifft2(f * q**-beta).real; a -= a.min(); return a / a.max()
def norm_from(h, s):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s
    n = np.stack([-dx, -dy, np.ones_like(h)], -1); return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5
def solid(name):
    if name == "bark":
        h = .7 * noise(T, 1, (1, .18), 1.3) + .3 * noise(T, 2); h = np.clip((h - .3) * 2.2, 0, 1)
        c = np.array([.035, .027, .020]) + h[..., None] * np.array([.115, .090, .068])
    elif name == "bark_birch":
        h = np.clip((noise(T, 3, (.12, 1), 1.2) - .56) * 7, 0, 1)
        c = np.array([.42, .40, .36]) * (1 - .85 * h[..., None]) * (.8 + .3 * noise(T, 4)[..., None]); h = 1 - h
    elif name == "bark_palm":
        y = np.arange(T)[:, None] / T * 14 + .5 * noise(T, 5); h = (y % 1.) ** .5 * .8 + .2 * noise(T, 6)
        c = np.array([.09, .075, .055]) + h[..., None] * np.array([.13, .11, .085])
    elif name == "cactus":
        x = np.arange(T)[None] / T * 14 * np.pi; h = np.abs(np.sin(x)) * np.ones((T, 1)) * .9 + .1 * noise(T, 7)
        c = np.array([.035, .055, .028]) + h[..., None] * np.array([.055, .070, .035])
    else:
        h = .55 * noise(T, 8, (1, 1), 1.5) + .45 * noise(T, 9, (.35, 1.), 1.2)
        h = np.clip((h - .25) * 1.8, 0, 1); c = np.ones(3) * (.24 + .42 * h[..., None])   # grey, tinted per rock type
    return np.dstack([c, np.ones((T, T))]), norm_from(h, 5.)
def load(n, k):
    im = bpy.data.images.load(f"{SPR}/{n}_{k}.exr"); im.colorspace_settings.name = "Non-Color"
    a = np.empty(T * T * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(T, T, 4)[::-1]
def dilate(c, a):
    # Fills the empty parts with the colour of the nearest leaves, from coarse to fine.
    pyr = [(c * a[..., None], a)]
    while pyr[-1][1].shape[0] > 1:
        p, w = pyr[-1]; n = w.shape[0] // 2
        pyr.append((p.reshape(n, 2, n, 2, -1).mean((1, 3)), w.reshape(n, 2, n, 2).mean((1, 3))))
    col = pyr[-1][0] / max(pyr[-1][1].max(), 1e-6)
    for p, w in pyr[-2::-1]:
        col = np.repeat(np.repeat(col, 2, 0), 2, 1); k = np.clip(w * 4, 0, 1)[..., None]
        col = col * (1 - k) + p / np.maximum(w, 1e-6)[..., None] * k
    return col
def mips(c, a, frames=1, min_px=1):
    # Halves again and again; alpha is rescaled per picture so the share above 0.5 stays the same.
    out = []; n = a.shape[0]; f = n // frames
    cov = (a.reshape(frames, f, frames, f) > .5).mean((1, 3))
    c = c * 1.
    while True:
        b = a
        s = a.shape[0] // frames if a.shape[0] >= frames else 0
        if len(out) and s >= max(min_px, 2):
            t = a.reshape(frames, s, frames, s); k = np.ones((frames, frames))
            for i in range(frames):
                for j in range(frames):
                    v = np.sort(t[i, :, j].ravel()); q = min(len(v) - 1, int(round((1 - cov[i, j]) * len(v))))
                    k[i, j] = np.clip(.5 / max(v[q], .02), 1., 8.)
            b = (t * k[:, None, :, None]).reshape(a.shape)
        out.append(np.clip(np.dstack([c, b]), 0, 1))
        if a.shape[0] == 1: return out
        m = a.shape[0] // 2
        c = c.reshape(m, 2, m, 2, -1).mean((1, 3)); a = a.reshape(m, 2, m, 2).mean((1, 3))
def save_layer(name, chain):
    with open(f"{OUT}/{name}.bin", "wb") as f:
        for m in chain: f.write((m * 255 + .5).astype(np.uint8).tobytes())
A8, N8 = [], []
for n in LAYERS:
    if n in SPRITES:
        al, nr = load(n, "albedo"), load(n, "normal"); a = np.clip(al[..., 3], 0, 1)
        c = dilate(al[..., :3] / np.maximum(a, 1e-4)[..., None], a); m = dilate(nr[..., :3] / np.maximum(a, 1e-4)[..., None], a)
    else:
        al, m = solid(n); c, a = al[..., :3], al[..., 3]
    if n == "palm": a[:, :6] = 0
    A8.append(np.dstack([np.clip(c, 0, 1), a])); N8.append(m)
    save_layer(f"leaf_a_{len(A8)-1:02d}", mips(np.sqrt(np.clip(c, 0, 1)), a)); save_layer(f"leaf_n_{len(A8)-1:02d}", mips(np.clip(m, 0, 1), np.ones((T, T))))
print("LAYERS", len(LAYERS), flush=True)

# ---------- meshes (y up, metres) ----------
def nrm(v): v = np.asarray(v, float); return v / max(np.linalg.norm(v), 1e-9)
def rot(v, axis, a):
    axis = nrm(axis); return v * math.cos(a) + np.cross(axis, v) * math.sin(a) + axis * np.dot(axis, v) * (1 - math.cos(a))
UP = np.array([0., 1., 0.])
class Mesh:
    def __init__(s, seed): s.p, s.n, s.t, s.uv, s.c, s.l, s.i = [], [], [], [], [], [], []; s.r = np.random.default_rng(seed)
    def u(s, a, b): return s.r.uniform(a, b)
    def vert(s, p, n, t, uv, ao, sway, leaf, layer):
        s.p.append(p); s.n.append(nrm(n)); s.t.append(nrm(t)); s.uv.append(uv); s.c.append((ao, min(sway, 1.), s.ph, leaf)); s.l.append(layer); return len(s.p) - 1
    ph = .5
    def tube(s, pts, rad, sides, layer, ao=(.6, 1.), vs=2.5, sway=0.):
        pts = [np.asarray(p, float) for p in pts]; s.ph = .5; ring = []; ln = 0.
        side = np.cross(UP, nrm(pts[-1] - pts[0])); side = nrm(side) if np.linalg.norm(side) > .05 else np.array([1., 0, 0])
        for k, p in enumerate(pts):
            d = nrm(pts[min(k + 1, len(pts) - 1)] - pts[max(k - 1, 0)]); a = nrm(side - d * np.dot(side, d)); b = np.cross(d, a)
            if k: ln += np.linalg.norm(p - pts[k - 1])
            f = k / (len(pts) - 1); row = []
            for j in range(sides + 1):
                q = j / sides * 2 * math.pi; o = a * math.cos(q) + b * math.sin(q)
                row.append(s.vert(p + o * rad[k], o, d, (j / sides * max(1, round(rad[0] * 6)), -ln / vs), ao[0] + (ao[1] - ao[0]) * f, sway * f, 0., layer))
            ring.append(row)
        for k in range(len(ring) - 1):
            for j in range(sides):
                a, b, c, d = ring[k][j], ring[k][j + 1], ring[k + 1][j + 1], ring[k + 1][j]; s.i += [a, c, b, a, d, c]
    def card(s, base, along, across, layer, normal=None, ao=1., sway=.5, segs=1, droop=0., u=(0, 1), v=(1, 0), axis_u=True):
        # along: full vector from the base to the tip; across: full width vector. axis_u: the sprite grows along u.
        s.ph = s.u(0, 1); row = []
        for k in range(segs + 1):
            f = k / segs; c = base + along * f - UP * droop * f * f * np.linalg.norm(along)
            for e in (0, 1):
                p = c + across * (e - .5)
                n = normal(p) if callable(normal) else (normal if normal is not None else np.cross(across, along))
                a = ao(p) if callable(ao) else ao
                uv = (u[0] + (u[1] - u[0]) * f, v[0] + (v[1] - v[0]) * e) if axis_u else (u[0] + (u[1] - u[0]) * e, 1. - f)
                row.append(s.vert(p, n, along if axis_u else across, uv, a, sway * (.4 + .6 * f), 1., layer))
        for k in range(segs):
            a, b, c, d = row[2 * k], row[2 * k + 1], row[2 * k + 3], row[2 * k + 2]; s.i += [a, b, c, a, c, d]

def conifer(m, H, R, lod, lay="spruce", z0=.07, dens=1.):
    m.tube([(0, -.8, 0), (0, H * .45, 0), (0, H * .97, 0)], [.018 * H, .011 * H, .002 * H], 7 if lod == 0 else 4, L["bark"], (.45, .8))
    whorls = int((26 if lod == 0 else 11) * dens); br = 6 if lod == 0 else 5
    for w in range(whorls):
        f = (w + m.u(-.2, .2)) / whorls; y = H * (z0 + (1 - z0) * max(f, 0) ** .92); rr = R * (1 - max(f, 0)) ** .8 * m.u(.8, 1.12) + .02 * H
        if w < 2: rr *= .75
        for b in range(br if f < .8 else br - 1):
            a = b / br * 6.283 + w * 2.4 + m.u(-.35, .35); d = np.array([math.cos(a), 0, math.sin(a)]); ln = rr * m.u(.8, 1.12)
            pitch = -.42 + .85 * f + m.u(-.12, .12); al = (d * math.cos(pitch) + UP * math.sin(pitch)) * ln; side = np.cross(UP, d)
            nf = lambda p, d=d, f=f: d * .75 * min(1., np.hypot(p[0], p[2]) / max(rr, .1) + .3) + UP * (.55 + .3 * f)
            ao = lambda p: .38 + .62 * min(1., np.hypot(p[0], p[2]) / max(rr, .1)) ** 1.2
            wd = ln * (1.05 if lod == 0 else 1.35); roll = m.u(-.35, .35); base = np.array([0, y, 0.])
            m.card(base, al, rot(side, d, roll) * wd, L[lay], nf, ao, .15 + .4 * f, 2 if lod == 0 else 1, .16)
            if lod == 1 or b % 2 == 0: m.card(base, al * .95, rot(side, d, 1.45 + roll) * wd * .62, L[lay], nf, ao, .15 + .4 * f, 1, .12)
    for k in range(2):
        a = k * 1.57; m.card(np.array([0, H * .86, 0]), UP * H * .15, np.array([math.cos(a), 0, math.sin(a)]) * H * .07, L[lay], lambda p: np.array([p[0], .5, p[2]]), 1., .6)

def crown(m, lobes, n, size, lay, mix=None, sway=.35, low=.0, top=0.):
    # Leaf cards near the surface of a few overlapping balls; normals point out of the crown so that it is lit as one soft body.
    C = np.array([l[0] for l in lobes]); R_ = np.array([l[1] for l in lobes], float); mid = C.mean(0)
    lo, hi = (C[:, 1] - R_[:, 1]).min(), (C[:, 1] + R_[:, 1]).max(); w = (R_[:, 0] * R_[:, 1]); w = w / w.sum(); full = (hi - lo) * .5
    def depth(p): return min(np.linalg.norm((p - c) / r) for c, r in zip(C, R_))
    k = 0; tries = 0
    while k < n and tries < n * 20:
        tries += 1
        j = m.r.choice(len(lobes), p=w); d = nrm(m.r.standard_normal(3))
        if d[1] < -.55: continue
        s = m.u(.72, 1.) if k % 5 else m.u(.3, .7); p = C[j] + d * R_[j] * s
        if min((np.linalg.norm((p - C[i]) / R_[i]) for i in range(len(lobes)) if i != j), default=9) < .72 and k % 6: continue
        out = nrm(d * .75 + nrm(p - mid) * .5 + UP * .15)
        nf = lambda q, d=d: nrm((q - C[j]) / R_[j] * .7 + (q - mid) / full * .6 + UP * .2)
        ao = lambda q: (.35 + .65 * np.clip(depth(q) - .25, 0, .75) / .75) * (.62 + .38 * np.clip((q[1] - lo) / (hi - lo) * 1.3, 0, 1))
        up = nrm(out * .6 + m.r.standard_normal(3) * .55 + UP * top); ac = np.cross(up, m.r.standard_normal(3) * .7 + out); ac = nrm(ac)
        z = size * m.u(.75, 1.2); ly = L[mix[0]] if mix and m.u(0, 1) < mix[1] else L[lay]
        m.card(p - up * z * .5, up * z, ac * z, ly, nf, ao, sway * (.4 + .6 * (q := (p[1] - lo) / (hi - lo))), 1, 0., axis_u=False); k += 1

def limbs(m, H, start, targets, r0, bark, lod, lean=(0, 0)):
    top = np.array([lean[0], start, lean[1]]); m.tube([(0, -.8, 0), top * .5 + np.array([0, 0, 0]), top], [r0 * 1.25, r0 * .9, r0 * .75], 8 if lod == 0 else 5, L[bark], (.55, .7))
    for k, t in enumerate(targets):
        if lod == 1 and k > 4: break
        t = np.asarray(t, float); a = top - UP * start * .12 * (k % 3); mid = a * .5 + t * .5 + UP * .06 * H + m.r.standard_normal(3) * .02 * H
        m.tube([a, mid, t], [r0 * .5, r0 * .3, r0 * .06], 5 if lod == 0 else 3, L[bark], (.6, .5))
        if lod == 0:
            for q in range(2):
                e = t + np.clip(m.r.standard_normal(3), -1.3, 1.3) * H * .055 + UP * .01 * H; m.tube([mid, mid * .4 + e * .6, e], [r0 * .24, r0 * .14, r0 * .03], 3, L[bark], (.55, .5))

def broadleaf(m, H, W, lod, lay, bark="bark", mix=None, tall=1., nl=7, size=.17, cards=(230, 64), start=.3):
    ox, oz = W * m.u(-.14, .14), W * m.u(-.14, .14)
    lobes = [((ox, H * .68, oz), (W * .50, H * .30, W * .50))]
    for k in range(nl):
        a = k * 2.4 + m.u(-.45, .45); f = (k + .5) / nl; q = m.u(.40, .78) * (1.1 - .55 * f); r = W * m.u(.27, .47); y = H * (.40 + .45 * f + m.u(-.05, .05))
        lobes.append(((ox + math.cos(a) * W * q, y, oz + math.sin(a) * W * q), (r, r * .8 * tall, r)))
    limbs(m, H, H * start, [l[0] for l in lobes[1:]] + [(0, H * .8, 0)], H * .017, bark, lod)
    crown(m, lobes, cards[lod], H * size * (1. if lod == 0 else 1.75), lay, mix)

def lone(m, H, W, lod, lay, cards=(290, 80), mix=None):
    # A tree that grew alone: short stem, few heavy limbs, each with its own crown, sky between them.
    lobes = []
    for k in range(9):
        f = k / 8.; a = k * 2.4 + m.u(-.4, .4); q = W * (.78 - .62 * f) * m.u(.75, 1.15); r = W * m.u(.26, .40); lobes.append(((math.cos(a) * q, H * (.36 + .50 * f + m.u(-.05, .05)), math.sin(a) * q), (r, r * m.u(.6, .8), r)))
    limbs(m, H, H * .2, [l[0] for l in lobes], H * .027, "bark", lod); crown(m, lobes, cards[lod], H * .155 * (1. if lod == 0 else 1.75), lay, mix)
def scots(m, H, lod):
    # Old pine: bare stem, flat plates of needles near the top.
    m.tube([(0, -.8, 0), (.25, H * .4, .1), (-.1, H * .7, .3), (.3, H * .93, .1)], [.30, .24, .17, .07], 8 if lod == 0 else 5, L["bark"], (.7, 1.)); lobes = []
    for k in range(8):
        f = k / 7.; a = k * 2.4 + m.u(-.5, .5); q = m.u(1.2, 3.6) * (1.15 - .8 * f); r = m.u(1.1, 1.9); y = H * (.60 + .36 * f); e = np.array([math.cos(a) * q, y, math.sin(a) * q]); lobes.append((tuple(e), (r * 1.15, r * .5, r * 1.15)))
        if lod == 0 or k < 5: m.tube([np.array([0, y - .06 * H, .15]), e * .5 + UP * (y * .5 - .02 * H), e], [.11, .08, .03], 4 if lod == 0 else 3, L["bark"], (.8, .8))
    crown(m, lobes, (170, 50)[lod], H * .115 * (1 if lod == 0 else 1.7), "pine", top=.3)
def poplar(m, H, W, lod):
    m.tube([(0, -.8, 0), (0, H * .5, 0), (0, H * .95, 0)], [.36, .2, .04], 7 if lod == 0 else 4, L["bark"], (.6, .8)); lobes = []
    for k in range(9):
        f = k / 8.; r = W * math.sin(.55 + 2.4 * f) ** .8 * m.u(.92, 1.04); a = k * 2.4; lobes.append(((math.cos(a) * W * .1, H * (.13 + .80 * f), math.sin(a) * W * .1), (r, H * .15, r)))
    crown(m, lobes, (330, 90)[lod], 1.55 * (1 if lod == 0 else 1.75), "birch", top=2.2)
def willow(m, H, W, lod):
    lobes = [((0, H * .72, 0), (W * .55, H * .24, W * .55))]
    for k in range(6): a = k * 1.05 + m.u(-.2, .2); q = W * m.u(.45, .68); r = W * m.u(.30, .42); lobes.append(((math.cos(a) * q, H * m.u(.52, .76), math.sin(a) * q), (r, r * .7, r)))
    limbs(m, H, H * .22, [l[0] for l in lobes[1:]] + [(0, H * .8, 0)], H * .032, "bark", lod)
    crown(m, lobes, (90, 26)[lod], H * .2 * (1 if lod == 0 else 1.7), "willow", top=0.)
    for k in range((190, 44)[lod]):
        a = k * 2.4; q = W * m.u(.45, 1.02); y = H * (.86 - .34 * (q / W) ** 2) * m.u(.86, 1.05); d = np.array([math.cos(a), 0, math.sin(a)]); ln = min(H * m.u(.34, .56), y - H * .08); ac = nrm(np.cross(UP, d) + d * m.u(-.7, .7)) * ln * (.48 if lod == 0 else 1.1); top = d * q + UP * y; row = []; m.ph = m.u(0, 1)
        for g in range(3):
            f = g / 2.; c = top - UP * ln * f + d * W * .09 * math.sin(f * 2.2)
            for e in (0, 1): row.append(m.vert(c + ac * (e - .5), nrm(d + UP * (.7 - .6 * f)), ac, (e, f), (.95 - .3 * f) * (.6 + .4 * q / W), .4 + .6 * f, 1., L["willow"]))
        for g in range(2): i0, b, c, e = row[2 * g], row[2 * g + 1], row[2 * g + 3], row[2 * g + 2]; m.i += [i0, b, c, i0, c, e]
def emergent(m, H, W, lod):
    # A giant over the canopy: buttressed pale stem, umbrella of separate plates.
    m.tube([(0, -1, 0), (0, H * .06, 0), (.3, H * .4, .2), (.2, H * .68, .1)], [1.7, .85, .62, .5], 9 if lod == 0 else 5, L["bark_palm"], (.7, 1.)); lobes = []
    for k in range(10):
        a = k * 2.4 + m.u(-.3, .3); q = W * (.15 + .75 * math.sqrt(k / 9.)); r = W * m.u(.24, .38); e = np.array([math.cos(a) * q, H * (.93 - .13 * (q / W) ** 2 + m.u(-.03, .03)), math.sin(a) * q]); lobes.append((tuple(e), (r, r * .48, r)))
        if lod == 0 or k % 2: m.tube([np.array([.2, H * .66, .1]), np.array([.2, H * .66, .1]) * .5 + e * .5 + UP * H * .02, e], [.38, .22, .06], 5 if lod == 0 else 3, L["bark_palm"], (.9, .7))
    crown(m, lobes, (300, 84)[lod], H * .085 * (1 if lod == 0 else 1.75), "jungle_a", ("jungle_b", .35), top=.5)
def krumm(m, lod):
    # Dwarf pine at the tree line, pressed down by snow, with one torn leader leaning away from the wind.
    lobes = [((math.cos(k * 1.4) * (.5 + .35 * k), .55 + .12 * (k % 3), math.sin(k * 1.4) * (.5 + .35 * k)), (1.15, .7, 1.15)) for k in range(5)]
    crown(m, lobes, (90, 24)[lod], 1.05 * (1 if lod == 0 else 1.7), "pine", sway=.15, top=.7); m.tube([(0, -.3, 0), (.3, 1.8, .1), (.8, 3.4, .2)], [.12, .09, .02], 5 if lod == 0 else 3, L["bark"], (.8, 1.))
    for k in range(14 if lod == 0 else 6):
        f = (k + 1) / (14. if lod == 0 else 6.); a = m.u(-1.1, 1.1); d = np.array([math.cos(a), 0, math.sin(a)]); ln = 1.35 * (1.1 - f * .8); b = np.array([.25 + .5 * f, .9 + 2.4 * f, .12]); m.card(b, (d + UP * .1) * ln, rot(np.cross(UP, d), d, m.u(-.6, .6)) * ln, L["spruce"], d * .6 + UP * .6, .6 + .4 * f, .3, 1, .1)
def log_(m, ln, r, lod, root=True, lay="bark", twigs=9):
    m.tube([(-ln * .5, r * .9, 0), (0, r * 1.1, .15), (ln * .5, r * .7, -.1)], [r, r * .8, r * .3], 8 if lod == 0 else 5, L[lay], (.8, 1.))
    for k in range(twigs if lod == 0 else twigs // 2):
        x = ln * (-.1 + .55 * k / twigs); a = k * 2.4; d = nrm([m.u(.2, .8), abs(math.sin(a)) * .9 + .1, math.cos(a)]); q = np.array([x, r, 0]); m.tube([q, q + d * ln * m.u(.07, .17)], [r * .28, r * .06], 4 if lod == 0 else 3, L[lay], (.8, 1.))
    if root:
        for k in range(9 if lod == 0 else 5): a = k * .7; d = np.array([-.25, math.sin(a), math.cos(a)]); q = np.array([-ln * .5 + .2, r, 0]); m.tube([q, q + d * r * 2.2, q + d * r * m.u(3., 4.6) + UP * .1], [r * .55, r * .3, r * .05], 4 if lod == 0 else 3, L[lay], (.5, .8))
def scree(m, lod):
    for k in range(10):
        a = k * 2.4 + m.u(-.4, .4); q = 2.5 * math.sqrt(k / 9.) * m.u(.8, 1.1); z = m.u(.25, .55) if k % 4 else m.u(.7, 1.05); b = len(m.p); rock(m, (z * m.u(.9, 1.4), z * m.u(.6, .9), z), lod + 2, 40 + k, 1.)
        for i in range(b, len(m.p)): m.p[i] = m.p[i] + np.array([math.cos(a) * q, -.15 * z, math.sin(a) * q])

def palm(m, H, lean, fronds, FL, lod):
    pts = [np.array([lean * H * f ** 1.7, -.6 + (H + .6) * f, lean * .3 * H * f * f]) for f in np.linspace(0, 1, 6 if lod == 0 else 3)]
    m.tube(pts, list(np.linspace(.21, .13, len(pts))), 8 if lod == 0 else 4, L["bark_palm"], (.8, .7), 3., .3); top = pts[-1]; n = fronds if lod == 0 else fronds * 2 // 3
    for k in range(n):
        f = k / n; a = k * 2.4 + m.u(-.2, .2); pitch = 1.15 - 1.75 * f + m.u(-.12, .12); d = np.array([math.cos(a), 0, math.sin(a)])
        ln = FL * m.u(.85, 1.1); al = (d * math.cos(pitch) + UP * math.sin(pitch)) * ln; side = np.cross(UP, d)
        nf = lambda p, d=d: UP * .8 + d * .55 + (p - top) * .06; ao = .62 + .38 * (1 - f)
        for sg, v in ((1, (.5, 0)), (-1, (.5, 1))):   # two halves in a V, so that the frond is never a flat sheet
            half = rot(side, d, -.5 * sg) * sg * ln * (.24 if lod == 0 else .28)
            m.card(top + half * .5, al, half, L["palm"], nf, ao, .75, 4 if lod == 0 else 2, .55, (0, 1), v)

def jungle(m, H, W, lod, lay, mix, flat=.2):
    lobes = [((0, H * .8, 0), (W * .55, H * flat, W * .55))]
    for k in range(7): a = k * 2.4; q = m.u(.5, .75); r = W * m.u(.32, .45); lobes.append(((math.cos(a) * W * q, H * m.u(.66, .86), math.sin(a) * W * q), (r, r * .6, r)))
    limbs(m, H, H * .5, [l[0] for l in lobes[1:]], H * .016, "bark", lod); crown(m, lobes, (240, 66)[lod], H * .13 * (1 if lod == 0 else 1.75), lay, mix, top=.3)

def rosette(m, p, s, lay, n, up=UP):
    for k in range(n):
        a = k * math.pi / n + m.u(-.2, .2); ac = np.array([math.cos(a), 0, math.sin(a)]); al = nrm(up + np.cross(ac, UP) * m.u(-.5, .5)); ac = nrm(np.cross(al, np.cross(ac, al)))
        m.card(p - al * s * .5, al * s, ac * s, L[lay], lambda q: nrm(q - p + up * s * .3), lambda q: .5 + .5 * np.clip((q[1] - p[1]) / s + .5, 0, 1), .15, axis_u=False)
def joshua(m, H, lod):
    m.tube([(0, -.4, 0), (.05, H * .4, .03)], [.3, .22], 7 if lod == 0 else 4, L["bark"], (.7, .8))
    for k in range(5):
        a = k * 1.257 + m.u(-.3, .3); d = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([.05, H * .38, .03]); e = s + d * H * m.u(.16, .26) + UP * H * m.u(.1, .24); q = [e]
        m.tube([s, s * .4 + e * .6 - UP * .15, e], [.2, .16, .13], 6 if lod == 0 else 3, L["bark"], (.7, .8))
        for j in range(2):
            t = e + nrm(d * m.u(-.3, .9) + np.cross(d, UP) * (j * 2 - 1) * .7 + UP * m.u(.7, 1.3)) * H * m.u(.13, .24); m.tube([e, t], [.13, .11], 5 if lod == 0 else 3, L["bark"], (.8, .8)); q.append(t)
        for t in q[1:]: rosette(m, t + UP * .1, H * .22, "yucca", 4 if lod == 0 else 2)
def cactus(m, H, lod):
    s = 12 if lod == 0 else 5
    m.tube([(0, -.4, 0), (0, H * .5, 0), (0, H * .93, 0), (0, H, 0)], [.27, .33, .27, .03], s, L["cactus"], (.8, 1.))
    for a, y, o, h in ((.3, .38, .85, .38), (3.6, .46, .95, .34), (2.0, .56, .8, .24), (5., .3, .9, .2)):
        d = np.array([math.cos(a), 0, math.sin(a)]) * o; b = UP * H * y
        m.tube([b, b + d * .8 - UP * .02, b + d + UP * .25, b + d + UP * H * h * .95, b + d + UP * H * h], [.14, .19, .21, .19, .02], s, L["cactus"], (.7, 1.))
def dead(m, H, lod):
    m.tube([(0, -.6, 0), (.1, H * .5, .1), (.0, H, .2)], [.017 * H, .011 * H, .002 * H], 7 if lod == 0 else 4, L["bark"], (.9, 1.))
    for k in range(18 if lod == 0 else 9):
        f = .2 + .75 * (k + 1) / (18 if lod == 0 else 9); a = k * 2.4; d = np.array([math.cos(a), 0, math.sin(a)]); s = np.array([.05, H * f, .1]); ln = H * .3 * (1.1 - f) * m.u(.6, 1.2); e = s + d * ln + UP * ln * m.u(-.1, .5)
        m.tube([s, (s + e) / 2 + UP * ln * .08, e], [.006 * H, .004 * H, .001 * H], 4 if lod == 0 else 3, L["bark"], (.9, 1.))
        if lod == 0:
            for j in range(2): t = e + (d + m.r.standard_normal(3) * .6) * ln * .4; m.tube([s * .4 + e * .6, t], [.003 * H, .001 * H], 3, L["bark"], (1., 1.))
def bush(m, W, H, lod, lay, n, size, mix=None):
    lobes = [((math.cos(k * 2.1) * W * .35, H * .45, math.sin(k * 2.1) * W * .35), (W * .6, H * .52, W * .6)) for k in range(3)]
    crown(m, lobes, n[lod], size * (1 if lod == 0 else 1.6), lay, mix, sway=.25, top=.6)
def reeds(m, W, H, lod):
    for k in range(9 if lod == 0 else 4):
        a = k * 2.4; r = W * math.sqrt(k / 9.) * .5; ac = np.array([math.cos(a * 1.7), 0, math.sin(a * 1.7)]); h = H * m.u(.8, 1.1)
        m.card(np.array([math.cos(a) * r, -.1, math.sin(a) * r]), UP * h, ac * h * (.8 if lod == 0 else 1.2), L["reed"], UP + ac * .2, lambda p: .5 + .5 * min(1, p[1] / H), .8, axis_u=False)
def rock(m, size, lod, seed, sharp=.5):
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=(4, 2, 2, 1)[lod], radius=1.); r = np.random.default_rng(seed)
    P = np.array([v.co[:] for v in bm.verts]); F = [[v.index for v in f.verts] for f in bm.faces]; bm.free(); S = np.asarray(size, float); q = P.copy(); d0 = np.ones(len(P))
    for k in range(16):   # flat cuts give broken faces
        n = nrm(r.standard_normal(3) * [1, .7, 1]); h = r.uniform(.55, .9); e = q @ n - h; q -= np.maximum(e, 0)[:, None] * n * (.75 + .25 * sharp)
    for f, a in ((3., .09), (7., .035)):
        o = r.uniform(0, 6, 9); q *= 1 + a * (np.sin(P[:, 0] * f + o[0] + 2 * np.sin(P[:, 1] * f + o[1])) * np.sin(P[:, 2] * f + o[2]) * np.sin(P[:, 1] * f * 1.3 + o[3]))[:, None]
    q *= S; q[:, 1] += S[1] * .55; N = np.zeros_like(q)
    for a, b, c in F: g = np.cross(q[b] - q[a], q[c] - q[a]); N[a] += g; N[b] += g; N[c] += g
    for a, b, c in F:   # one projection per face
        g = np.abs(np.cross(q[b] - q[a], q[c] - q[a])); ax = int(np.argmax(g)); ix = []
        fn = nrm(np.cross(q[b] - q[a], q[c] - q[a]))
        for v in (a, b, c):
            p = q[v]; uv = (p[[(2, 1), (0, 2), (0, 1)][ax][0]] / 3.5, -p[[(2, 1), (0, 2), (0, 1)][ax][1]] / 3.5)
            ix.append(m.vert(p, nrm(N[v]) * .45 + fn * .55, [(0, 0, 1), (1, 0, 0), (1, 0, 0)][ax], uv, .55 + .45 * min(1, max(0, p[1] / S[1])), 0., 0., L["rock"]))
        m.i += [ix[0], ix[2], ix[1]]

S = [  # name, builder(mesh, lod), radius for crash checks (0 = soft)
 ("spruce_a", lambda m, l: conifer(m, 21, 3.5, l), 1), ("spruce_b", lambda m, l: conifer(m, 15, 3.1, l, dens=.85), 1),
 ("pine", lambda m, l: broadleaf(m, 17, 4.0, l, "pine", nl=8, size=.15, cards=(210, 60), start=.5, tall=.7), 1),
 ("oak", lambda m, l: broadleaf(m, 15, 6.4, l, "oak"), 1), ("beech", lambda m, l: broadleaf(m, 18, 5.6, l, "beech", tall=1.2, size=.15, cards=(250, 68)), 1),
 ("birch", lambda m, l: broadleaf(m, 15, 3.6, l, "birch", "bark_birch", tall=1.5, size=.14, cards=(200, 56)), 1),
 ("maple_red", lambda m, l: broadleaf(m, 15, 5.4, l, "maple_red", mix=("oak_orange", .15)), 1), ("oak_orange", lambda m, l: broadleaf(m, 14, 5.8, l, "oak_orange", mix=("birch_gold", .12)), 1),
 ("birch_gold", lambda m, l: broadleaf(m, 15, 3.8, l, "birch_gold", "bark_birch", tall=1.5, size=.14, cards=(200, 56)), 1),
 ("palm_a", lambda m, l: palm(m, 12, .28, 20, 4.6, l), 1), ("palm_b", lambda m, l: palm(m, 9, .08, 18, 4.2, l), 1),
 ("jungle_a", lambda m, l: jungle(m, 24, 8.0, l, "jungle_a", ("jungle_b", .3)), 1), ("jungle_b", lambda m, l: jungle(m, 18, 6.6, l, "jungle_b", ("jungle_a", .3), .26), 1),
 ("joshua", lambda m, l: joshua(m, 6.5, l), 1), ("cactus", lambda m, l: cactus(m, 8., l), 1), ("dead", lambda m, l: dead(m, 12, l), 1),
 ("bush", lambda m, l: bush(m, 1.8, 2.6, l, "bush", (46, 14), 1.1), 0), ("sage", lambda m, l: bush(m, 1.0, 1.2, l, "sage", (30, 10), .75), 0), ("reed", lambda m, l: reeds(m, 2.6, 2.4, l), 0),
 ("boulder_a", lambda m, l: rock(m, (2.2, 1.6, 1.9), l, 3), 0), ("boulder_b", lambda m, l: rock(m, (1.5, 1.7, 1.3), l, 8, .9), 0), ("spire", lambda m, l: rock(m, (2.6, 8.5, 2.3), l, 12), 1),
 ("oak_field", lambda m, l: lone(m, 14, 7.2, l, "oak"), 1), ("scots", lambda m, l: scots(m, 19, l), 1), ("willow", lambda m, l: willow(m, 12, 6., l), 1), ("poplar", lambda m, l: poplar(m, 24, 1.75, l), 1),
 ("alder", lambda m, l: broadleaf(m, 13, 3.8, l, "beech", nl=9, tall=1.35, size=.14, cards=(200, 56), start=.18), 1), ("larch", lambda m, l: conifer(m, 22, 3.7, l, "larch", .12, .8), 1),
 ("emergent", lambda m, l: emergent(m, 41, 12.5, l), 1), ("jungle_c", lambda m, l: broadleaf(m, 26, 6.6, l, "jungle_b", nl=9, tall=.55, size=.115, cards=(230, 62), start=.55), 1),
 ("krumm", lambda m, l: krumm(m, l), 0), ("log", lambda m, l: log_(m, 12., .33, l), 0), ("drift", lambda m, l: log_(m, 5.5, .2, l, True, "rock", 6), 0),
 ("fruit", lambda m, l: broadleaf(m, 4.8, 2.3, l, "oak", nl=5, size=.28, cards=(80, 24), start=.26), 0),
 ("sapling", lambda m, l: broadleaf(m, 5.6, 1.9, l, "birch", nl=6, tall=1.5, size=.22, cards=(80, 22), start=.06, mix=("beech", .5)), 0),
 ("beach", lambda m, l: bush(m, 2.5, 2.2, l, "jungle_b", (64, 18), 1.15), 0), ("scree", lambda m, l: scree(m, l), 0), ("slab", lambda m, l: rock(m, (2.3, 1.15, 1.7), l, 27, 1.), 0),
]
FR, FP = 8, 128      # impostor pictures per side, pixels each
def frame_dirs():
    out = []
    for j in range(FR):
        for i in range(FR):
            u, v = i / (FR - 1) * 2 - 1, j / (FR - 1) * 2 - 1; x, z = (u + v) / 2, (u - v) / 2; out.append((i, j, nrm([x, 1 - abs(x) - abs(z), z])))
    return out
def right_of(d): r = np.array([d[2], 0, -d[0]]); return nrm(r) if np.hypot(d[0], d[2]) > 1e-3 else np.array([1., 0, 0])

if BAKE:
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    sc.render.engine = 'CYCLES'; sc.cycles.samples = 48; sc.cycles.use_denoising = False; sc.cycles.transparent_max_bounces = 64; sc.cycles.max_bounces = 0
    sc.render.resolution_x = sc.render.resolution_y = FR * FP; sc.render.film_transparent = True; sc.view_settings.view_transform = 'Raw'
    sc.render.image_settings.file_format = 'OPEN_EXR'; sc.render.image_settings.color_mode = 'RGBA'
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); cam.data.type = 'ORTHO'; cam.data.ortho_scale = FR * 2; cam.location = (FR, FR, 10); sc.collection.objects.link(cam); sc.camera = cam
    G = 7; atlas = np.zeros((G * T, G * T, 4), np.float32)
    for k, a in enumerate(A8): y, x = divmod(k, G); atlas[y * T:(y + 1) * T, x * T:(x + 1) * T] = a
    im = bpy.data.images.new("atlas", G * T, G * T, alpha=True, float_buffer=True); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = 'CHANNEL_PACKED'; im.pixels.foreach_set(atlas[::-1].ravel()); im.pack()
    def mat(kind):
        m = bpy.data.materials.new(kind); m.use_nodes = True; t = m.node_tree; t.nodes.clear(); N = t.nodes.new; o = N("ShaderNodeOutputMaterial"); mx = N("ShaderNodeMixShader"); tr = N("ShaderNodeBsdfTransparent"); e = N("ShaderNodeEmission")
        x = N("ShaderNodeTexImage"); x.image = im; uv = N("ShaderNodeUVMap"); uv.uv_map = "UV"; t.links.new(uv.outputs[0], x.inputs[0]); g = N("ShaderNodeMath"); g.operation = 'GREATER_THAN'; g.inputs[1].default_value = .45
        at = N("ShaderNodeAttribute"); at.attribute_name = "AO" if kind == "albedo" else "NRM"
        t.links.new(x.outputs[1], g.inputs[0]); t.links.new(g.outputs[0], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(e.outputs[0], mx.inputs[2]); t.links.new(mx.outputs[0], o.inputs[0])
        if kind == "albedo":
            v = N("ShaderNodeVectorMath"); v.operation = 'MULTIPLY'; t.links.new(x.outputs[0], v.inputs[0]); t.links.new(at.outputs[1], v.inputs[1]); t.links.new(v.outputs[0], e.inputs[0])
        else: t.links.new(at.outputs[1], e.inputs[0])
        return m
    MATS = {k: mat(k) for k in ("albedo", "normal")}
    def bake(name, m, w, hh, idx):
        P, Nn, C = np.array(m.p), np.array(m.n), np.array(m.c); UV = np.array(m.uv); Ly = np.array(m.l); tri = np.array(m.i).reshape(-1, 3); solidl = Ly >= len(SPRITES)
        # Bark repeats: wrap each triangle into one tile of the atlas.
        tuv = UV[tri]; tuv[solidl[tri[:, 0]]] -= np.floor(tuv[solidl[tri[:, 0]]].min(1, keepdims=True)); tuv = np.clip(tuv, .003, .997)
        ty, tx = np.divmod(Ly[tri], G); au = (tuv[..., 0] + tx) / G; av = 1 - (tuv[..., 1] + ty) / G
        V, NN, AO = [], [], []
        for i, j, d in frame_dirs():
            r = right_of(d); u = np.cross(d, r); q = P - [0, hh, 0]; rv = hh * math.hypot(d[0], d[2]) + w * d[1]
            V.append(np.stack([(q @ r) / w * .985 + i * 2 + 1, (q @ u) / rv * .985 + j * 2 + 1, (q @ d) * .05], -1)[tri]); NN.append(Nn[tri] * .5 + .5); AO.append(np.repeat(C[tri][..., :1], 3, -1))
        V = np.concatenate(V).reshape(-1, 3); k = len(V); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], np.arange(k).reshape(-1, 3).tolist())
        uvl = me.uv_layers.new(name="UV"); uvl.data.foreach_set("uv", np.tile(np.stack([au, av], -1).reshape(-1, 2), (FR * FR, 1)).astype(np.float32).ravel())
        for an, dat in (("AO", AO), ("NRM", NN)):
            at = me.attributes.new(an, 'FLOAT_COLOR', 'POINT'); at.data.foreach_set("color", np.hstack([np.concatenate(dat).reshape(-1, 3), np.ones((k, 1))]).astype(np.float32).ravel())
        ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); res = {}
        for kd, mt in MATS.items():
            me.materials.clear(); me.materials.append(mt); fp = f"{OUT}/imp_{name}.exr"; sc.render.filepath = fp; bpy.ops.render.render(write_still=True)
            e = bpy.data.images.load(fp); e.colorspace_settings.name = "Non-Color"; a = np.empty((FR * FP) ** 2 * 4, np.float32); e.pixels.foreach_get(a); bpy.data.images.remove(e); res[kd] = a.reshape(FR * FP, FR * FP, 4)   # row 0 = bottom = frame row 0
        bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
        a = np.clip(res["albedo"][..., 3], 0, 1); un = lambda x: dilate(x[..., :3] / np.maximum(a, 1e-4)[..., None], a)
        save_layer(f"imp_a_{idx:02d}", mips(np.sqrt(np.clip(un(res["albedo"]), 0, 1)), a, FR, 4)); save_layer(f"imp_n_{idx:02d}", mips(np.clip(un(res["normal"]), 0, 1), np.ones_like(a)))
        if PICK: np.save(f"{OUT}/view_{name}.npy", np.dstack([un(res["albedo"]), a]))
info = []
for idx, (name, fn, hard) in enumerate(S):
    tris = []
    for lod in (0, 1):
        m = Mesh(100 + idx); fn(m, lod); P = np.array(m.p, np.float32)
        if lod == 0:
            top = float(P[:, 1].max()); w = float(np.hypot(P[:, 0], P[:, 2]).max()) * 1.01; hh = top / 2 * 1.01; full = m
        with open(f"{OUT}/{name}_{lod}.bin", "wb") as f:
            for a in (P, m.n, m.t, m.uv, m.c, m.l): f.write(np.asarray(a, np.float32).tobytes())
            f.write(np.asarray(m.i, np.int32).tobytes())
        tris.append([len(m.p), len(m.i)])
    if BAKE and (PICK is None or name in PICK): bake(name, full, w, hh, idx)
    info.append({"name": name, "w": w, "hh": hh, "hard": hard, "size": tris}); print("MODEL", name, [t[1] // 3 for t in tris], round(w, 1), round(top, 1), flush=True)
json.dump({"species": info, "layers": LAYERS, "frames": FR}, open(f"{OUT}/models.json", "w"))
