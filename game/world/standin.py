# Rough stand-in maps so every module has a world to work on before the real one is ready.
import json, os, sys
import numpy as np
root = os.path.dirname(os.path.abspath(__file__)); out = os.path.join(root, "maps")
L = json.load(open(os.path.join(root, "layout.json")))
S = L["size"]; N = L["height_res"]; rng = np.random.default_rng(7)
def grid(n):
    c = (np.arange(n) + .5) / n * S - S / 2
    return np.meshgrid(c.astype(np.float32), c.astype(np.float32))
X, Z = grid(N)
def noise(beta, lo):  # filtered random field, 0 mean, unit deviation
    f = np.fft.rfft2(rng.standard_normal((N, N)).astype(np.float32))
    k = np.hypot(np.fft.fftfreq(N)[:, None], np.fft.rfftfreq(N)[None]) * N
    a = np.fft.irfft2(f * np.where(k < lo, 0, 1 / np.maximum(k, 1) ** beta), s=(N, N)).astype(np.float32)
    return a / a.std()
def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
n1, n2 = noise(2.0, 4), noise(1.9, 12)
ridge = 1 - np.abs(noise(2.0, 6)); names = list(L["regions"])
w = []
for k in names:
    r = L["regions"][k]; d = np.hypot(X - r["center"][0], Z - r["center"][1]) / r["radius"]
    w.append(np.exp(-(d + .06 * n1) ** 2 * 2.2))
w = np.stack(w); w /= w.sum(0); w = w ** 3; w /= w.sum(0)
W = dict(zip(names, w))
rad = np.hypot(X + 11000, Z - 11000)
hs = dict(grass=70 + 35 * n1 + 6 * n2, alpine=900 + 700 * ridge + 60 * n2, desert=25 + 500 * np.clip(ridge - .35, 0, 1) * ss(1500, 4500, np.abs(X - 10500)),
    canyon=560 + 60 * ss(0, .4, n1) + 8 * n2, coast=-25 + 45 * n1, fjord=350 + 700 * ridge - 500 * ss(0, .8, -n1), volcanic=np.maximum(1500 - rad * .33, -40) + 10 * n2,
    autumn=330 + 130 * n1 + 14 * n2)
H = sum(W[k] * hs[k] for k in names)
r = np.maximum(0, np.hypot(np.maximum(np.abs(X) - 1900, 0), np.maximum(np.abs(Z) - 2600, 0)))
H = 40 + (H - 40) * ss(0, 1800, r)
wr = L["water_res"]; WL = np.full((N, N), -1000, np.float32)
for b in L["water"]:
    if b["type"] == "lake":
        d = np.hypot((X - b["center"][0]) / b["radius"][0], (Z - b["center"][1]) / b["radius"][1])
        H = np.where(d < 1.8, b["level"] + (H - b["level"]) * ss(1.1, 1.8, d) + 12 * (np.minimum(d, 1.3) - 1) * 3, H)
        WL = np.where(d < 1.35, b["level"], WL)
    if b["type"] == "river":
        for a, c in zip(b["points"], b["points"][1:]):
            ax, az, al = a; dx, dz = c[0] - ax, c[1] - az
            t = np.clip(((X - ax) * dx + (Z - az) * dz) / (dx * dx + dz * dz), 0, 1); d = np.hypot(X - ax - t * dx, Z - az - t * dz)
            lev = al + (c[2] - al) * t; q = d / b["width"]
            H = np.where(q < 6, np.minimum(H, lev - 4 + 40 * ss(.4, 6, q) + np.maximum(H - lev, 0) * ss(.6, 6, q)), H)
            WL = np.where((q < 1.2) & (WL < -999), lev, WL)
WL = np.where((WL < -999) & (H < 0), 0, WL)
H = H.astype(np.float32); H.tofile(out + "/height.bin")
WL[::N // wr, ::N // wr].astype(np.float32).tofile(out + "/water.bin")
q = N // L["max_res"]; M = H.reshape(L["max_res"], q, L["max_res"], q).max((1, 3)); f = open(out + "/height_max.bin", "wb")
while True:
    f.write(M.tobytes())
    if M.shape[0] == 1: break
    m = M.shape[0] // 2; M = M.reshape(m, 2, m, 2).max((1, 3))
f.close()
s = N // L["biome_res"]; q8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
B = np.stack([W[k][::s, ::s] for k in names], -1); q8(B[..., :4]).tofile(out + "/biome_a.bin"); q8(B[..., 4:]).tofile(out + "/biome_b.bin")
g = np.hypot(*np.gradient(H, 8.0))[::s, ::s]; wet = ss(30, 0, (H - np.maximum(WL, 0))[::s, ::s])
tree = (1 - ss(.5, .9, g)) * (1 - B[..., 2] - B[..., 3]) * ss(-.2, .6, n2[::s, ::s]) * (r[::s, ::s] > 0)
q8(np.stack([wet, ss(.1, 0, g), (WL > H)[::s, ::s], tree], -1)).tofile(out + "/aux.bin")
json.dump(L, open(out + "/layout.json", "w"))
print("maps", H.min(), H.max())
