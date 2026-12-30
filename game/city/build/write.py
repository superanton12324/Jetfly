# Part of bake.py: writes everything.
import struct
f = open(OUT + "raw.bin", "wb"); index = {"mesh": [], "inst": [], "blob": {}}
def blob(a): p = f.tell(); f.write(np.ascontiguousarray(a).tobytes()); return [p, f.tell() - p]
def write_mesh(name, bins, origin=None, **kw):
    A = [arrays(b) for b in bins if len(b[0])]
    if not A: return
    v, n, uv, uv2, c = (np.concatenate([a[i] for a in A]) for i in range(5)); o = np.array(origin if origin is not None else (0, 0, 0), np.float32); v = v - o
    index["mesh"].append({"name": name, "at": [float(t) for t in o], "n": len(v), "v": blob(v.astype("<f4")), "nr": blob(n.astype("<f4")), "uv": blob(uv.astype("<f4")), "uv2": blob(uv2.astype("<f4")), "c": blob(np.clip(c * 255 + .5, 0, 255).astype(np.uint8) if kw.get("fac") else np.clip(c * 1.0, 0, 1).astype("<f4")), **kw})
groups = {}
for (cx, cz, s), b in faces.items():
    k = "m" if s == 0 else "d" if s < 10 else "p" if s == 10 else "q"      # masses, details, painted, painted details
    groups.setdefault((k, cx, cz), []).append(b)
    if s in (0, 10): groups.setdefault(("f" if s == 0 else "g", math.floor(cx / 4), math.floor(cz / 4)), []).append(b)
total = {}
for (k, cx, cz), bs in sorted(groups.items()):
    w = 2048 if k in "fg" else 512; write_mesh("%s_%d_%d" % (k, cx, cz), bs, ((cx + .5) * w, 0, (cz + .5) * w), kind=k, fac=k in "mdf"); total[k] = total.get(k, 0) + sum(len(b[0]) // 12 for b in bs)
print("faces", total)
for n, b in record.models.items(): write_mesh(n, [b], kind="model", fac=False)
def rows(name, kind, a, cell=512):
    a = np.array(a, np.float32); 
    if not len(a): return
    k = np.floor(a[:, [0, 2]] / cell).astype(int); o = np.lexsort((k[:, 1], k[:, 0])); a, k = a[o], k[o]; cut = [0] + list(np.nonzero(np.any(k[1:] != k[:-1], 1))[0] + 1) + [len(a)]
    for i, j in zip(cut, cut[1:]): index["inst"].append({"name": name, "kind": kind, "n": int(j - i), "w": a.shape[1], "at": [float((k[i, 0] + .5) * cell), 0.0, float((k[i, 1] + .5) * cell)], "d": blob(a[i:j])})
for n, a in inst.items(): rows(n, "prop", a)
for n, a in cars.items(): rows(n, "car", a)
rows("glow", "glow", glows, 1024); rows("air", "air", airlights, 8192)
rt = random.Random(4); rows("tree", "tree", [(x, G if y < 2 else G, z, rt.random() * 6.283, rt.uniform(.42, .72) if y == 0 else rt.uniform(.5, .8), rt.choice((0, 0, 1, 2, 3)), rt.random()) for x, z, y in trees], 1024)
# solids by cell
sb = [(s[0], s[1], s[2], s[3], s[4], s[5], s[6]) for s in solids]; rows("box", "box", sb)
hp = []; hs = []
for h in hulls: c = np.mean(np.array(h), 0); hs.append((c[0], c[1], c[2], len(hp), len(h))); hp.extend(h)
index["blob"]["hull_points"] = blob(np.array(hp, "<f4")); rows("hull", "hull", hs)
# ground tiles of 32 m: inside whole, at the edges cut by the picture
tiles = []
for j in range(0, NZ, 16):
    for i in range(0, NX, 16):
        q = place[j:j + 16, i:i + 16]
        if (q != 255).any(): tiles.append((GX + i * 2, G, GZ + j * 2, 1.0 if (q == 255).any() else 0.0))
rows("tile", "tile", tiles)
index["blob"]["ground"] = blob(GR); index["ground"] = [NX, NZ, GX, GZ, 2.0]
# heights for the sun and for reflections
HT = np.full((NZ, NX), G, np.float32); hh = np.maximum(HM[int((GZ + 16384) / 8):int((GZ + 16384) / 8) + NZ // 4, int((GX + 16384) / 8):int((GX + 16384) / 8) + NX // 4], 0); HT = np.where(inside_ > 0, np.repeat(np.repeat(hh, 4, 0), 4, 1), HT)
for p, y1, y0 in heights:
    if y0 > 60 and y0 - G > .3 * y1 and False: continue
    x0, z0, x1, z1 = bounds(p); i0, i1, j0, j1 = max(int((x0 - GX) / 2), 0), min(int((x1 - GX) / 2) + 1, NX), max(int((z0 - GZ) / 2), 0), min(int((z1 - GZ) / 2) + 1, NZ)
    if i1 <= i0 or j1 <= j0: continue
    X, Z = gx[j0:j1, i0:i1], gz[j0:j1, i0:i1]; m = np.ones(X.shape, bool); p = ccw(p)
    for a, b in zip(p, p[1:] + p[:1]): ex, ez = b[0] - a[0], b[1] - a[1]; m &= (X - a[0]) * ez - (Z - a[1]) * ex <= .3
    w = HT[j0:j1, i0:i1]; w[m] = np.maximum(w[m], y1)
index["blob"]["height"] = blob(HT.astype("<f2")); index["spots"] = spots; index["steam"] = [list(map(float, (s[0], s[1], s[2], s[3] if len(s) > 3 else 1))) for s in steam]; index["pads"] = [list(map(float, p[:3])) for p in low.pads]; index["jets"] = jets; index["ships"] = ships; index["styles"] = STYLES
# the city on the map of the menu, 4 m a texel
a_ = HT[::2, ::2]; s_ = np.zeros(a_.shape, np.float32); t_ = a_ + 0
for k in range(1, 40): q = np.roll(np.roll(a_, k, 1), k, 0) - k * 5.0; s_ = np.maximum(s_, np.clip((q - a_) / 8, 0, 1))
pl = place[::2, ::2]; rd = road[::2, ::2]; C_ = np.zeros(a_.shape + (4,), np.float32); base = np.where(a_ > G + 2, 0.13 + .30 * np.clip(a_ / 160, 0, 1), np.where(rd < 0, .035, .085))[..., None] * np.array((1, .95, .87)); base[(pl == 1)] = (.13, .19, .07); base[pl == 4] = (.12, .12, .125); base[pl == 3] = (.33, .32, .30)
base *= (1 - .62 * s_)[..., None]; C_[..., :3] = base * 1.15; C_[..., 3] = (pl != 255) | (a_ > G + 2) & (inside_[::2, ::2] <= 2)
for x0, x1, z, w in ((-7180, -5250, 11520, 14), (-4060, -2590, z2, 11), (-4100, -2500, z3, 12), (-4000, -2450, z4, 12)): j0, j1, i0, i1 = int((z - w - GZ) / 4), int((z + w - GZ) / 4), max(int((x0 - GX) / 4), 0), int((x1 - GX) / 4); C_[j0:j1, i0:i1] = (.42, .40, .36, 1)
for x in (AVX[2], AVX[4], AVX[6]): C_[int((10150 - GZ) / 4):int((10510 - GZ) / 4), int((x - 10 - GX) / 4):int((x + 10 - GX) / 4)] = (.42, .40, .36, 1)
index["blob"]["map"] = blob(np.clip(np.where(C_ > 0, C_, 0) ** (1 / 2.2) * 255, 0, 255).astype(np.uint8)); index["map"] = [NX // 2, NZ // 2]
f.close(); json.dump(index, open(OUT + "raw.json", "w")); print("raw", os.path.getsize(OUT + "raw.bin") // 1000000, "MB, boxes", len(solids), "hulls", len(hulls), "tiles", len(tiles), round(time.time() - T0, 1), "s")
