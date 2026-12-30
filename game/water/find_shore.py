"""Bakes tex/shore.bin (2048 x 2048 half floats: metres to the sea shore, + at sea, up to 600) and tex/open.bin
(512 x 512 bytes: how open the sea is around a point). Run after world/build.py with Blender's python."""
import os
import numpy as np
here = os.path.dirname(os.path.abspath(__file__)); maps = os.path.join(here, "..", "world", "maps"); n = 2048; c = 16.0; R = 600.0
H = np.fromfile(maps + "/height.bin", "<f4").reshape(n, 2, n, 2); W = np.fromfile(maps + "/water.bin", "<f4").reshape(n, n)
low = H.min(axis=(1, 3)); mean = H.mean(axis=(1, 3)); sea = (W > -.01) & (W < .01) & (mean < 0)
def shift(a, dz, dx, fill):
    o = np.full_like(a, fill); z = slice(max(dz, 0), n + min(dz, 0)); zz = slice(max(-dz, 0), n + min(-dz, 0)); x = slice(max(dx, 0), n + min(dx, 0)); xx = slice(max(-dx, 0), n + min(-dx, 0)); o[z, x] = a[zz, xx]; return o
I, J = np.meshgrid(np.arange(n, dtype="f4"), np.arange(n, dtype="f4"))
def distance(mask):
    """Metres to the nearest cell of the mask, by jump flooding."""
    px = np.where(mask, I, -1e5).astype("f4"); pz = np.where(mask, J, -1e5).astype("f4"); best = (I - px) ** 2 + (J - pz) ** 2
    for s in (32, 16, 8, 4, 2, 1, 1):
        for dz in (-s, 0, s):
            for dx in (-s, 0, s):
                if dz == dx == 0: continue
                qx = shift(px, dz, dx, -1e5); qz = shift(pz, dz, dx, -1e5); d = (I - qx) ** 2 + (J - qz) ** 2; m = d < best
                px[m] = qx[m]; pz[m] = qz[m]; best[m] = d[m]
    return np.sqrt(best) * c
def blur(a, s):
    k = np.exp(-.5 * (np.arange(-3 * s, 3 * s + 1) / s) ** 2); k /= k.sum(); p = 3 * s
    for ax in (0, 1):
        b = np.pad(a, [(p, p) if q == ax else (0, 0) for q in (0, 1)], mode="edge"); a = sum(w * np.take(b, np.arange(i, i + a.shape[ax]), axis=ax) for i, w in enumerate(k))
    return a
D = np.where(sea, distance(~sea) - c / 2, c / 2 - distance(sea))
D = np.clip(D, -R, R)
# Smoother far out: waves round off bays and points. Close to the beach the line stays exact.
f = np.clip(np.abs(D) / 90, 0, 1)[..., None][..., 0]; D = blur(D, 1) * (1 - f) + blur(D, 4) * f
D.astype("<f2").tofile(here + "/tex/shore.bin")
s = sea.reshape(512, 4, 512, 4).mean(axis=(1, 3)); a = blur(s, 8); b = blur(s, 30); o = np.clip((.45 * a + .55 * b - .30) / .62, 0, 1); (o * 255).astype("u1").tofile(here + "/tex/open.bin")
for name, x, z in (("open", -15500, -3000), ("fjord", -10300, -9000), ("lagoon", -13500, 3500), ("beach", -12500, 2500), ("south", 2000, 16000)):
    i, j = int((x + 16384) / 16), int((z + 16384) / 16); print(name, "D %.0f" % D[min(j, 2047), i], "open %.2f" % o[min(j // 4, 511), i // 4], "h %.1f" % mean[min(j, 2047), i])
