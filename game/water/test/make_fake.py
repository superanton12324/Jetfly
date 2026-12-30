"""Small stand-in for world/maps/land.json while the real one is missing: streams that follow the slope, culverts, outfalls. Writes test/fake_land.json."""
import json, os
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); maps = here + "/../../world/maps"
H = np.fromfile(maps + "/height.bin", "<f4").reshape(4096, 4096); W = np.fromfile(maps + "/water.bin", "<f4").reshape(2048, 2048)
gz, gx = np.gradient(H, 8.0)
def bl(a, x, z):
    u = np.clip((x + 16384) / 8 - .5, 0, 4094); v = np.clip((z + 16384) / 8 - .5, 0, 4094); i = int(u); j = int(v); f = u - i; g = v - j
    return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g
def level(x, z): return float(W[int(np.clip((z + 16384) / 16, 0, 2047)), int(np.clip((x + 16384) / 16, 0, 2047))])
def trace(x, z):
    p = [[x, bl(H, x, z) + .2, z]]; d = np.zeros(2)
    for _ in range(500):
        g = np.array([bl(gx, x, z), bl(gz, x, z)]); n = np.hypot(*g)
        if n < .003: return p, False
        d = d * .6 - g / n; d /= np.hypot(*d) + 1e-6; x += d[0] * 8; z += d[1] * 8; h = bl(H, x, z)
        if level(x, z) > h: return p + [[x, level(x, z), z]], True
        if h > p[-1][1] + .8: return p, False
        p.append([x, min(h + .2, p[-1][1]), z])
    return p, False
rng = np.random.default_rng(1); S = []; C = []; O = []
for kind, box, w in (("stream", (-5000, -1000, -5500, 6000), 3.5), ("stream", (-4000, 3000, -12000, -6500), 3), ("ditch", (-6000, 5000, 500, 9000), 2), ("wadi", (6500, 13500, 6000, 14000), 9), ("stream", (7500, 12500, -13000, -7000), 4)):
    n = 0
    for _ in range(4000):
        x = rng.uniform(box[0], box[1]); z = rng.uniform(box[2], box[3]); p, ok = trace(x, z)
        if not ok or len(p) < 45 or p[0][1] - p[-1][1] < 4: continue
        S.append({"kind": kind, "width": w * rng.uniform(.7, 1.4), "points": [[round(float(c), 2) for c in q] for q in p]}); n += 1
        m = len(p) // 2; d = np.array(p[m + 1]) - np.array(p[m - 1]); C.append({"pos": p[m], "dir": [float(d[0]), float(d[2])], "width": 8})
        e = np.array(p[-1]) - np.array(p[-3]); O.append({"pos": [p[-2][0] + 14, p[-1][1], p[-2][2] + 14], "dir": [float(e[0]), float(e[2])]})
        if n == 14: break
    print(kind, n, [round(v) for v in S[-1]["points"][len(S[-1]["points"]) // 2]], [round(v) for v in S[-1]["points"][-1]])
json.dump({"streams": S, "culverts": C, "outfalls": O, "roads": [], "towns": []}, open(here + "/fake_land.json", "w"))
