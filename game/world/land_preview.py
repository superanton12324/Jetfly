# Small picture of the land files over shaded ground. Usage: land_preview.py out.png x z span [pixels]
import json, sys
from land_base import *
out = sys.argv[1]; x0, z0, span = (float(v) for v in sys.argv[2:5]); px = int(sys.argv[5]) if len(sys.argv) > 5 else 800; m = span / px
H = np.fromfile(M + "/height.bin", F).reshape(4096, -1); J = json.load(open(M + "/land.json")); u = (np.arange(px) + .5) * m - span / 2; X, Z = np.meshgrid(x0 + u, z0 + u); e = max(m, 6.)
g = blur(H, e * .4) if e > 9 else H; gx = (sample(g, X + e, Z) - sample(g, X - e, Z)) / 2 / e; gz = (sample(g, X, Z + e) - sample(g, X, Z - e)) / 2 / e
im = np.clip((.62 + .55 * gx + .5 * gz) / np.sqrt(1 + gx * gx + gz * gz) * 1.25, .1, 1)[..., None] * np.array([.70, .76, .60]); wl = near(WL, X, Z); im[wl > sample(H, X, Z)] = [.12, .28, .48]
for t, c, lo in (("streams", {"stream": [.15, .4, .95], "ditch": [0, .7, .8], "wadi": [.6, .45, .2]}, .5), ("roads", {"track": [.95, .85, .4], "street": [.35, .35, .35], "country": [1, .6, .1], "main": [.85, .05, .05]}, .7)):
    for k in c:
        D = np.full((px, px), 1e3, F); W = np.zeros((px, px), F)
        for r in J[t]:
            if r["kind"] != k: continue
            p = np.array(r["points"])[:, [0, 2]] - (x0, z0); w = max(r["width"] / 2, lo * m)
            q = segs(p, w); C.lines(px, fl(span), ptr(q), len(q), fl(w + 2 * m), ptr(D), ptr(W))
        im[D - W < 0] = c[k]
col = {"house": [.75, .2, .15], "row": [.6, .1, .3], "shop": [1, .3, .8], "church": [1, 1, 1], "farm": [.6, .1, .1], "barn": [.4, .1, .05], "industry": [.3, .3, .8], "school": [1, 1, .3], "harbour": [.1, .1, .5]}
for l in J["lots"]:
    a = l["pos"][0] - x0, l["pos"][2] - z0
    if max(map(abs, a)) > span / 2 - 30: continue
    r = max(l["w"], l["d"]) / 2 / m + 2; i, j = (a[0] + span / 2) / m, (a[1] + span / 2) / m; s = np.s_[int(max(j - r, 0)):int(j + r) + 1, int(max(i - r, 0)):int(i + r) + 1]; dx, dz = X[s] - l["pos"][0], Z[s] - l["pos"][2]; f = -np.sin(l["yaw"]), -np.cos(l["yaw"])
    al, ac = dx * f[0] + dz * f[1], -dx * f[1] + dz * f[0]; q = (np.abs(al) < max(l["d"] / 2, m)) & (np.abs(ac) < max(l["w"] / 2, m)); im[s][q] = col.get(l["use"], [.7, .4, .1]); q &= al > l["d"] * .28; im[s][q] = im[s][q] * .6
for w in J["power"]:
    D = np.full((px, px), 1e3, F); W = np.zeros((px, px), F); q = segs(np.array(w) - (x0, z0), .5 * m); C.lines(px, fl(span), ptr(q), len(q), fl(3 * m), ptr(D), ptr(W)); im[D < .6 * m] = [.5, 0, .7]
png(out, (np.clip(im, 0, 1) * 255).astype(np.uint8))
