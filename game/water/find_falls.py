"""Finds good places for waterfalls and writes falls.json: [x, z, width] of each lip. Run after world/build.py with Blender's python."""
import json, os
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); maps = os.path.join(here, "..", "world", "maps")
H = np.fromfile(maps + "/height.bin", "<f4").reshape(4096, 4096); W = np.fromfile(maps + "/water.bin", "<f4").reshape(2048, 2048)
A = np.fromfile(maps + "/biome_a.bin", "u1").reshape(2048, 2048, 4); B = np.fromfile(maps + "/biome_b.bin", "u1").reshape(2048, 2048, 4)
gz, gx = np.gradient(H, 8.0); sl = np.hypot(gx, gz)
lap = sum(np.roll(H, d, (0, 1)) for d in ((6, 0), (-6, 0), (0, 6), (0, -6))) / 4 - H     # above 0 in gullies
def bl(a, x, z):
    u = np.clip((x + 16384) / 8 - .5, 0, 4094); v = np.clip((z + 16384) / 8 - .5, 0, 4094); i = int(u); j = int(v); f = u - i; g = v - j
    return (a[j, i] * (1 - f) + a[j, i + 1] * f) * (1 - g) + (a[j + 1, i] * (1 - f) + a[j + 1, i + 1] * f) * g
def level(x, z): return W[int(np.clip((z + 16384) / 16, 0, 2047)), int(np.clip((x + 16384) / 16, 0, 2047))]
def trace(x, z):
    p = [(x, z, bl(H, x, z))]; d = np.zeros(2)
    for _ in range(220):
        g = np.array([bl(gx, x, z), bl(gz, x, z)]); n = np.hypot(*g)
        if n < .02: return p, False
        d = d * .5 - g / n; d /= np.hypot(*d) + 1e-6; x += d[0] * 5; z += d[1] * 5; h = bl(H, x, z)
        if level(x, z) > h: return p + [(x, z, float(level(x, z)))], True
        if h > p[-1][2] + 1: return p, False
        p.append((x, z, h))
    return p, False
out = []; rng = np.random.default_rng(4)
for name, w, lo, hi, want, width in (("fjord", B[..., 1], 140, 900, 9, 11), ("alpine", A[..., 1], 480, 1300, 4, 9), ("autumn", B[..., 3], 60, 700, 4, 13)):
    m = (np.repeat(np.repeat(w, 2, 0), 2, 1) > 150) & (H > lo) & (H < hi) & (sl > .9) & (np.roll(sl, 8, 0) + np.roll(sl, -8, 0) + np.roll(sl, 8, 1) + np.roll(sl, -8, 1) < 5.5)
    j, i = np.nonzero(m); k = rng.choice(len(j), min(9000, len(j)), replace=False); c = []
    for a, b in zip(j[k], i[k]):
        x, z = b * 8 - 16380, a * 8 - 16380; p, ok = trace(x, z)
        if not ok or len(p) < 6: continue
        q = np.array(p); drop = q[0, 2] - q[-1, 2]; run = 5 * (len(p) - 1); s = drop / run
        if drop < (55 if name == "autumn" else 90): continue
        gully = np.mean([bl(lap, *r[:2]) for r in p])
        c.append((min(drop, 420) * min(s, 2.2) ** 2 * (1 + .12 * np.clip(gully, -4, 8)), x, z, drop, s, q[-1]))
    c.sort(key=lambda r: -r[0]); n = 0; print(name, len(j), "candidates", len(c))
    for r in c:
        if n == want: break
        if all(np.hypot(r[1] - o[0], r[2] - o[1]) > (900 if name == "fjord" else 700) for o in out):
            out.append([int(r[1]), int(r[2]), round(width * (.7 + .6 * rng.random()), 1)]); n += 1
            print("  lip %d,%d drop %.0f slope %.2f foot %s" % (r[1], r[2], r[3], r[4], np.round(r[5])))
json.dump(out, open(here + "/falls.json", "w"))
