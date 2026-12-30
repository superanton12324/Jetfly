# Small shapes of the ground. `python3.13 land_shape.py` writes base/natural.bin (gullies, ribs, talus, floodplains) from base/height.bin;
# land.py plans on that and then calls cut() for stream beds, lots and road benches. No change in the airfield or at landmarks.
import sys
import land_base as B
from land_base import *

n = 4096


def still(X, Z):
    """1 where the ground may change, 0 at the airfield, landmarks and fly-through openings."""
    k = ss(0, 260, np.hypot(np.maximum(np.abs(X) - 1905, 0), np.maximum(np.abs(Z) - 2605, 0)))
    def circle(x, z, r):
        s = np.s_[max(int((z - r - 70 + S / 2) / 8), 0):int((z + r + 70 + S / 2) / 8) + 2, max(int((x - r - 70 + S / 2) / 8), 0):int((x + r + 70 + S / 2) / 8) + 2]; k[s] *= ss(r, r + 60, np.hypot(X[s] - x, Z[s] - z))
    for e in SITES.values():
        r = float(e["clear"]) or (40 if e["radius"] < 60 else 0)
        if r: circle(e["pos"][0], e["pos"][2], r + 60)
        for a, b, w in ((e.get("a"), e.get("b"), 90) if "length" in e else (None,) * 3,):
            if a: [circle(a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t, w) for t in np.linspace(-.1, 1.1, max(int(e["length"] / 40), 2))]
        if "gap" in e:
            g = e["gap"]; [circle(g["center"][0] + g["dir"][0] * t, g["center"][2] + g["dir"][2] * t, g["width"] / 2 + 20) for t in range(-300, 301, 60)]
        for q in e.get("path", [])[::4]: circle(q[0], q[2], 45)
        if "b" in e and "length" not in e and len(e["b"]) == 3: circle(e["b"][0], e["b"][2], 60)
    return k.astype(F)


def natural(log=print):
    H = HB; X, Z = grid(n); keep = still(X, Z); b = np.repeat(np.repeat(BIO, 2, 0), 2, 1).astype(F) / 255; b = b / np.maximum(b.sum(-1), .01)[..., None]
    r = np.hypot(*np.gradient(blur(H, 60), 8.)).astype(F); r2 = np.hypot(*np.gradient(blur(H, 16), 8.)).astype(F); steep = ss(.18, .75, r)
    flat15 = (np.abs(H - 15) < .3) & (b[..., 2] > .3); fixed = WET4 | flat15; sea = down(WET4.astype(F), 2048); d, _ = nearest(sea > .5, 16.); shore = ss(16, 110, up2(d)); keep = keep * shore * ~fixed
    # How much each country is cut: young mountains and volcano deeply, farmland hardly.
    amt = b @ np.array([.22, 1., .9, .55, .35, 1., 1.05, .55], F); amt *= .25 + .75 * steep; crater = np.hypot(X + 11000, Z - 11000) < 640; amt = np.where(crater, 0, amt)
    # Ribs: ridged noise on a position that every octave bends further (idea: DomainWarpFractalProgressive of FastNoise2, MIT).
    x, z = X.copy(), Z.copy(); amp = 95.; wl = 520.
    for o in range(3):
        u = perlin(x / wl, z / wl, 301 + o); v = perlin(x / wl + 31.7, z / wl - 12.9, 311 + o); x += u * amp; z += v * amp; amp *= .5; wl *= .5
    rib = fbm(x, z, 300, 4, 321, ridged=True, gain=.55); rib -= blur(rib, 220); fine = fnoise(n, 1.5, 18, 180, 331); log("ribs")
    # First on a 16 m grid, which gives gullies 60 to 150 m apart, then the small ones on 8 m.
    amp = (rib * 34 + fine * 1.1) * amt * keep; h = np.ascontiguousarray(down(H + amp, 2048).astype(F)); w2 = down(WET4.astype(F), 2048) > .4; h = np.where(w2, np.maximum(h, WL), h).astype(F); h = np.ascontiguousarray(h); h0 = h.copy(); K = np.ascontiguousarray(down((.0105 * amt * keep * np.exp(np.clip(rib, -1, 1))).astype(F), 2048))
    C.gully(2048, fl(16.), ptr(h), ptr(np.ascontiguousarray(w2.astype(np.uint8))), ptr(np.full((2048, 2048), 4e-3, F)), ptr(K), fl(.5), fl(3e5), 7); amp = amp + up2(h - h0) * ~fixed
    h = np.ascontiguousarray((H + amp).astype(F)); sk = np.ascontiguousarray(fixed.astype(np.uint8)); rough = np.full((n, n), 2e-3, F)
    K = np.ascontiguousarray((.009 * amt * keep * np.exp(np.clip(rib, -1, 1) * .5)).astype(F)); h[WET4] = np.maximum(h, WL4)[WET4]
    C.gully(n, fl(8.), ptr(h), ptr(sk), ptr(rough), ptr(K), fl(.42), fl(4e5), 3); log("gullies")
    d = h - H; d[fixed] = 0; d -= blur(d, 170) * .85 * keep; d += .12 * (blur(d, 9) - d); lim = 1.5 + 9.5 * np.clip(amt * 1.2, 0, 1); d = np.where(d < 0, lim * np.tanh(d / lim), .85 * lim * np.tanh(d / (.85 * lim)))
    h = H + d * keep
    # Hollows that the noise closed off are filled, so brooks need no deep cuts.
    f = np.ascontiguousarray(np.where(WET4, np.maximum(h, WL4), h).astype(F)); a = np.ones((n, n), F); r1 = np.empty((n, n), np.int32); o1 = np.empty(n * n, np.int32); C.drain(n, ptr(f), ptr(sk), ptr(np.full((n, n), 1e-2, F)), ptr(a), ptr(r1), ptr(o1))
    up_ = np.clip(f - h, 0, 9) * ss(.12, .3, amt) * keep * ~fixed; h = h + up_; log("hollows filled, deepest", float((f - h + up_)[amt > .3].max()))
    # Talus: rubble cones under cliffs, more below gullies.
    cliff = ss(.95, 1.4, r2) * (b @ np.array([.2, 1, .8, 1., .3, 1, .5, .6], F)); up_ = blur(cliff, 38); foot = np.clip(up_ * 2.2, 0, 1) * (1 - ss(.55, .95, r2)); t = foot * (3.2 + 2.6 * np.clip(-blur(d, 24) / 3, -1, 1.5) + .8 * fine); h += np.clip(t, 0, 7) * keep; log("talus", float(t.max()))
    # Floodplains: a low flat beside the river that ends in a small scarp, wider in the bends.
    wob = fnoise(n, 1.7, 90, 900, 341)
    for w in LAY["water"]:
        if w["type"] != "river": continue
        p = np.array(w["points"], float); D = np.full((n, n), 260, F); Y = np.zeros((n, n), F); q = segs(p, p[:, 2]); C.levels(n, fl(S), ptr(q), len(q), fl(260), ptr(D), ptr(Y))
        m = D < 255; e = D - w["width"] / 2; wide = {"canyon_river": 26.}.get(w["id"], 62.) * (1 + .55 * wob); g = Y + 1.0 + .006 * np.maximum(e, 0) + .25 * fine; low = np.maximum(h - 4.5, np.minimum(h, g)); f = 1 - ss(0, 16, e - wide); second = np.maximum(h - 2., np.minimum(h, g + 3.2)); f2 = 1 - ss(0, 14, e - wide * 1.9)
        k = keep.copy(); k = np.where(m & ~WET4, np.maximum(k, ss(4, 14, e) * still_(X, Z)), 0); k = np.where(e < 5, 0, k); h = h + (second - h) * f2 * k; h = h + (np.minimum(low, h) - h) * f * k
    log("floodplains"); h = guard(h); d = h - H; log(f"natural change {d.min():.1f}..{d.max():.1f}, mean of steep {np.abs(d[steep > .5]).mean():.2f}, elsewhere {np.abs(d[(steep < .1) & ~WET4]).mean():.2f}")
    h.astype(F).tofile(ROOT + "/base/natural.tmp"); os.replace(ROOT + "/base/natural.tmp", ROOT + "/base/natural.bin"); return h


_st = {}
def still_(X, Z):
    if "k" not in _st: _st["k"] = still(X, Z)
    return _st["k"]


def guard(h):
    """Water never hangs in the air: ground beside water stays above it, wet cells keep their bed."""
    wl = np.repeat(np.repeat(WL, 2, 0), 2, 1); q = wl.copy()
    for dy, dx in DIRS: q = np.maximum(q, np.roll(wl, (2 * dy, 2 * dx), (0, 1)))
    h = np.where(WET4, HB, h); h = np.where(q > -999, np.where(WET4, h, np.maximum(h, np.minimum(q + .3, HB))), h); return np.where(~WET4 & (h < .2), np.minimum(HB, .2), h).astype(F)


def profile(p, h, br, gmin, ends):
    """Heights along a road: the lowest steepness that stays within a few metres of the ground. ends = fixed heights or None."""
    s = arc(p); free = np.ones(len(p), bool); ds = np.diff(s); g = np.full(len(ds), gmin); mid = (s[1:] + s[:-1]) / 2
    for i, j, *_ in br: free[i + 1:j] = False
    k = np.flatnonzero(free)
    for _ in range(45):         # only the parts that stray too far from the ground may get steeper
        G = np.concatenate([[0], np.cumsum(ds * g)]); a = np.abs(G[:, None] - G[None]); y = .5 * ((h[k][None] + a[:, k]).min(1) + (h[k][None] - a[:, k]).max(1))
        for e, i in zip(ends, (0, -1)):
            if e is not None: y = np.clip(y, e - a[i], e + a[i])
        dev = np.abs(y - h) * free; bad = s[dev > 5.5]
        if not len(bad): break
        lim = np.abs(mid[:, None] - bad[None]).min(1) < 130; lim2 = np.abs(mid[:, None] - s[dev > 8.5][None]).min(1) < 130 if (dev > 8.5).any() else np.zeros(len(mid), bool)
        up_ = (lim & (g < .12)) | lim2
        if not up_.any() or g[up_].min() > .7: break
        g[up_] *= 1.12
    g = float(g.max())
    return y, g


def cut(net, tw, st, log=print):
    """Stream beds, level lots and road benches on the natural ground. Returns the final heights."""
    X, Z = grid(n); keep = still_(X, Z); keep = np.maximum(keep, ss(14, 20, fence(X, Z)) * (np.abs(X) < 2300) * (np.abs(Z) < 2900)); h = H0.copy(); fine = fnoise(n, 1.4, 16, 120, 351)
    D = np.full((n, n), 48, F); Y = np.zeros((n, n), F); L = Lines(n, 48.); dry = np.full((n, n), 48, F); Yd = np.zeros((n, n), F)
    for s in st: q = segs(s["p"], s["p"][:, 2]); C.levels(n, fl(S), ptr(q), len(q), fl(48), ptr(D), ptr(Y)); L.add(s["p"], s["w"] / 2)
    for s in st:
        if s["kind"] == "wadi": q = segs(s["p"], s["p"][:, 2]); C.levels(n, fl(S), ptr(q), len(q), fl(48), ptr(dry), ptr(Yd))
    m = D < 47; e = np.maximum(D - L.W - 4.2, 0); sl = np.hypot(*np.gradient(blur(H0, 24), 8.)); wadi = dry <= D + .1; bank = np.where(wadi, .75, .26 + .5 * ss(.1, .5, sl)) * (1 + .22 * fine)
    bed = Y - .45 + np.minimum(e, 5) * .06 + np.maximum(e - np.where(wadi, 4, .5), 0) * bank; h = np.where(m & ~WET4, np.maximum(np.minimum(h, bed), H0 - 11), h); h = H0 + (h - H0) * keep; log(f"beds: deepest {(h - H0).min():.1f}")
    # Roads first as numbers: their heights decide the lots beside them.
    hs = blur(h, 7); net.Yr = {}; R = Lines(n, 40.); RY = np.zeros((n, n), F); RD = np.full((n, n), 40, F); steepest = []
    done = []; pts = np.zeros((0, 3))
    for i, r in enumerate(net.roads):
        p = r["p"][:, [0, 2]]
        if r.get("bridge_all"): r["y"] = r["p"][:, 1].copy(); pts = np.vstack([pts, np.column_stack([p, r["y"]])[[0, -1]]]); continue
        g = sample(hs, p[:, 0], p[:, 1]).astype(float); br = r["bridges"]
        for b_ in br:       # the deck ends high enough above the water
            for k in b_[:2]: g[k] = max(g[k], b_[2] + 1.6)
        ends = []
        for k in (0, -1):
            q = np.hypot(pts[:, 0] - p[k, 0], pts[:, 1] - p[k, 1]) if len(pts) else np.array([9e9]); j = int(q.argmin()); ends.append(float(pts[j, 2]) if q[j] < 11 else None)
        y, gr = profile(p, g, br, {"main": .05, "country": .06, "track": .08, "street": .06}[r["kind"]], ends)
        for b_ in br: a, b = b_[:2]; t = arc(p[a:b + 1]); y[a:b + 1] = np.maximum(y[a] + (y[b] - y[a]) * t / t[-1], b_[2] + 1.6)
        r["y"] = y; r["grade"] = gr; steepest.append((gr, r["kind"], np.round(p[0]).tolist(), round(arc(p)[-1]))); t = resample(np.column_stack([p, y]), 6); pts = np.vstack([pts, t])
        q = segs(p, y); on = np.ones(len(q), bool)
        for a, b, *_ in br: on[a:b] = False
        q = np.ascontiguousarray(q[on]); C.levels(n, fl(S), ptr(q), len(q), fl(40), ptr(RD), ptr(RY)); w = np.ascontiguousarray(segs(p, r["width"] / 2)[on]); C.lines(n, fl(S), ptr(w), len(w), fl(40), ptr(R.D), ptr(R.W))
    steepest.sort(key=lambda v: -v[0]); log("road profiles; steepest", steepest[:8])
    # Lots: level ground at the height of the street, soft edges.
    P = np.full((n, n), 1e3, F); PY = np.zeros((n, n), F)
    for l in tw.lots:
        x, _, z = l["pos"]; f = np.array([-np.sin(l["yaw"]), -np.cos(l["yaw"])]); a, b = np.meshgrid(np.linspace(-.45, .45, 5), np.linspace(-.45, .45, 5)); u = x + a * l["w"] * -f[1] + b * l["d"] * f[0]; v = z + a * l["w"] * f[0] + b * l["d"] * f[1]; y = float(sample(h, u, v).mean())
        q = np.array([x, z]) + f * (l["d"] / 2 + 3); 
        if near(RD, *q) < 14: s_ = float(near(RY, *q)); y = float(np.clip(y, s_ - .9, s_ + 1.6))
        r = max(l["w"], l["d"]) / 2 + 26; s = np.s_[int((z - r + S / 2) / 8):int((z + r + S / 2) / 8) + 1, int((x - r + S / 2) / 8):int((x + r + S / 2) / 8) + 1]; dx, dz = X[s] - x, Z[s] - z
        o = np.hypot(np.maximum(np.abs(dx * f[0] + dz * f[1]) - l["d"] / 2, 0), np.maximum(np.abs(-dx * f[1] + dz * f[0]) - l["w"] / 2, 0)); c = o < P[s]; P[s] = np.where(c, o, P[s]); PY[s] = np.where(c, y, PY[s])
    o = np.maximum(P - 4, 0); m = P < 25; h = np.where(m & ~WET4 & (D > L.W + 3), np.clip(h, PY - o * .45, PY + o * .5), h)
    # Benches: flat under the road, cut above and filled below.
    o = np.maximum(RD - R.W - 4.2, 0); m = RD < 39; soil = ss(.35, .9, sl); h = np.where(m & ~WET4, np.clip(h, RY - o * (.5 + .3 * soil), RY + o * (.55 + .9 * soil)), h)
    h = np.clip(h, HB - 12, HB + 12); h = HB + (h - HB) * keep; h = guard(h); d = h - HB; log(f"final change {d.min():.1f}..{d.max():.1f}; more than 8 m on {100 * (np.abs(d) > 8).mean():.3f} % of the map"); return h


def save(h):
    M_ = down(h, LAY["max_res"], "max"); mips = [M_.astype(F).tobytes()]
    while M_.shape[0] > 1: M_ = down(M_, M_.shape[0] // 2, "max"); mips.append(M_.astype(F).tobytes())
    return {"height.bin": h.astype(F).tobytes(), "height_max.bin": b"".join(mips)}


if __name__ == "__main__":
    import time
    t0 = time.time(); natural(lambda *a: print(f"{time.time() - t0:6.1f}", *a, flush=True))
