"""Finds steep running water on the maps and writes audio/falls.json: [x, y, z, loudness]. Run again when the maps change."""
import json, os
import numpy as np
from dsp import HERE
M = os.path.join(HERE, "..", "..", "world", "maps")
L = json.load(open(os.path.join(M, "layout.json"))); n = L["water_res"]; hn = L["height_res"]; S = L["size"]
w = np.fromfile(os.path.join(M, "water.bin"), "<f4").reshape(n, n)
h = np.fromfile(os.path.join(M, "height.bin"), "<f4").reshape(hn, hn)
k = hn // n
h = h.reshape(n, k, n, k).min(axis=(1, 3))
wet = (w > h) & (w > -900)
drop = np.zeros((n, n))
for ax in (0, 1):
    d = np.abs(np.diff(w, axis=ax)) * (np.take(wet, range(n - 1), ax) & np.take(wet, range(1, n), ax))
    drop[:n - 1 if ax == 0 else n, :n - 1 if ax == 1 else n] = np.maximum(drop[:n - 1 if ax == 0 else n, :n - 1 if ax == 1 else n], d)
drop[drop < 7] = 0
out = []
while len(out) < 60 and drop.max() > 0:
    j, i = np.unravel_index(drop.argmax(), drop.shape)
    a, b = slice(max(0, j - 20), j + 21), slice(max(0, i - 20), i + 21)
    tot = drop[a, b].sum()
    c = S / n
    out.append([round((i + .5) * c - S / 2), round(float(w[j, i]) - float(drop[j, i]) / 2), round((j + .5) * c - S / 2), round(float(np.clip(.35 + tot / 250, 0, 1)), 2)])
    drop[a, b] = 0
json.dump(out, open(os.path.join(HERE, "..", "falls.json"), "w"))
print(len(out), "places", out[:8])
