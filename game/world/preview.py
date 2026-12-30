# Shaded relief picture of the maps. Usage: preview.py out.png [x z span [pixels]]
import os, sys
from geo import *
M = os.environ.get("MAPS") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "maps")
out = sys.argv[1]; a = [float(v) for v in sys.argv[2:]] or [0, 0, S]; px = int(a[3]) if len(a) > 3 else 1400
H = np.fromfile(M + "/height.bin", F).reshape(4096, -1); W = np.fromfile(M + "/water.bin", F).reshape(2048, -1)
B = np.concatenate([np.fromfile(M + f"/biome_{k}.bin", np.uint8).reshape(2048, 2048, 4) for k in "ab"], -1); T = np.fromfile(M + "/aux.bin", np.uint8).reshape(2048, 2048, 4)
u = (np.arange(px) + .5) / px * a[2] - a[2] / 2; X, Z = np.meshgrid(a[0] + u, a[1] + u); e = max(a[2] / px, 8.)
G = blur(H, e * .4) if e > 9 else H
h = sample(H, X, Z); nx = (sample(G, X - e, Z) - sample(G, X + e, Z)) / (2 * e); nz = (sample(G, X, Z - e) - sample(G, X, Z + e)) / (2 * e)
l = 1 / np.sqrt(nx * nx + nz * nz + 1); sun = np.array([-.62, .55, -.56]); sun /= np.linalg.norm(sun)
sh = np.clip((nx * sun[0] + sun[1] + nz * sun[2]) * l, 0, 1) * .95 + .22 * l
i = np.clip((X + S / 2) / 16, 0, 2047).astype(int); j = np.clip((Z + S / 2) / 16, 0, 2047).astype(int); b = B[j, i] / 255.; t = T[j, i] / 255.
C = np.array([[.36, .43, .2], [.42, .42, .36], [.78, .68, .5], [.72, .4, .25], [.5, .55, .28], [.32, .4, .27], [.2, .2, .18], [.55, .33, .15]])
c = b @ C / np.maximum(b.sum(-1), .01)[..., None]
rock = np.array([.42, .4, .38]); s = ss(.7, 1.1, np.hypot(nx, nz)) * (1 - b[..., 2] - b[..., 3]) * .8; c = c + (rock - c) * s[..., None]
c = c + (np.array([.08, .16, .07]) - c) * (t[..., 3] * .65)[..., None]
snow = ss(1250, 1700, h + 200 * l) * ss(.35, .6, l) * np.clip(b[..., 1] * 1.5 + b[..., 5], 0, 1); c = c + (np.array([.93, .95, 1]) - c) * snow[..., None]
c = c * sh[..., None] * 1.25; w = W[j, i]; d = np.maximum(w - h, 0); wet = w > h
wc = np.stack([.05 + .3 * np.exp(-d / 3), .18 + .5 * np.exp(-d / 7), .32 + .4 * np.exp(-d / 12)], -1); c = np.where(wet[..., None], wc, c)
png(out, (np.clip(c, 0, 1) ** .8 * 255).astype(np.uint8))
