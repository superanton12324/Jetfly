# Makes the shared map of streams, roads and people (LAND in BRIEF.md): maps/land_a.bin, land_b.bin, land.json.
# Run after build.py, with the same python: first world/land_shape.py (gullies, 25 s), then world/land.py (about 1 min).
# After a new build.py: copy maps/height.bin to world/base/height.bin first. land.py writes maps/height.bin and height_max.bin.
import time
from land_streams import *
from land_towns import *
import land_shape

T0 = time.time()
def log(*a): print(f"{time.time() - T0:6.1f}", *a, flush=True)


def replace(files):
    pid = os.getpid()
    for k, v in files.items(): open(f"{M}/{k}.{pid}.tmp", "wb").write(v)
    for k in files: os.replace(f"{M}/{k}.{pid}.tmp", f"{M}/{k}")


def outfalls(mouths):
    """Where streams run into open water: pos at the water's edge, dir = the way the water runs."""
    o = []
    for p, d, w, y in mouths:
        l = np.hypot(d[0], d[1])
        if abs(y - 15.02) > .01: o.append({"pos": [p[0], y, p[1]], "dir": [d[0] / l, d[1] / l] if l > 0 else [1, 0], "width": w})
    return o


def write(net, T, tw, st, mouths, dr, power, H):
    hf, sk, acc, rec, order = dr; n = 4096; q8 = lambda a: (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)
    R = Lines(n); [R.add(r["p"][:, [0, 2]], r["width"] / 2) for r in net.roads]; A = np.stack([q8(R.D / 64), q8(R.W / 16), q8(net.S.D / 64), q8(net.S.W / 16)], -1)
    # Second map, 16 m: people, moisture, wash, clear ground.
    n = 2048; X, Z = grid(n); lot = np.zeros((n, n), F); lp = np.array([[l["pos"][0], l["pos"][2], l["w"] * l["d"]] for l in tw.lots]); np.add.at(lot, (((lp[:, 1] + S / 2) / 16).astype(int), ((lp[:, 0] + S / 2) / 16).astype(int)), lp[:, 2] / 256)
    people = np.clip(blur(lot, 30) * 1.1, 0, .5)         # gardens up to 0.5, paved ground only in the middle of a town or port
    for t in T: q = np.hypot(X - t["center"][0], Z - t["center"][2]) / t["radius"]; c = {"town": .95, "port": .85}.get(t["kind"], 0); people = np.maximum(people, c * (1 - ss(.02, .42, q)) * ss(.02, .2, people))
    chan = np.ascontiguousarray(((acc > .6) | (sk > 0)).astype(np.uint8)); hd = np.empty((4096, 4096), F); C.hand(4096, ptr(hf), ptr(chan), ptr(rec), ptr(order), ptr(hd)); hd = down(hd, n)
    sl = np.hypot(*np.gradient(blur(down(H0, n), 20), 16.)); b = BIO / 255.; dry = np.clip(b[..., 2] + b[..., 3], 0, 1); high = ss(900, 1700, down(H0, n))
    fl_ = np.log2(np.maximum(down(acc, n, "max") / .0004, 1)) / 14; wet = np.exp(-hd / 9) * (1 - .55 * ss(.1, .6, sl)) + .35 * ss(.35, .75, fl_); wet = np.clip(blur(wet, 14) * (1 - .55 * dry) * (1 - .4 * high), 0, 1)
    keep = np.zeros((n, n), F)
    for x, z, r in CIRC: keep = np.maximum(keep, 1 - ss(r - 4, r + 14, np.hypot(X - x, Z - z)))
    keep = np.maximum(keep, 1 - ss(50, 80, np.hypot(X + 13724, Z + 14108)))      # open stream mouth, asked for by water
    keep = np.maximum(keep, 1 - ss(1, 7, down(R.D - R.W, n))); L = Lines(4096, 40.)
    for l in tw.lots:
        f = np.array([-np.sin(l["yaw"]), -np.cos(l["yaw"])]); c = np.array([l["pos"][0], l["pos"][2]]); a = f if l["d"] > l["w"] else np.array([-f[1], f[0]]); k = abs(l["d"] - l["w"]) / 2; L.add(np.stack([c - a * k, c + a * k]), min(l["w"], l["d"]) / 2)
    keep = np.maximum(keep, 1 - ss(1, 8, down(L.D - L.W, n))); B = np.stack([q8(people), q8(wet), q8(fl_), q8(keep)], -1)
    # Heights of roads and lots on the given ground.
    r1 = lambda v: round(float(v), 1); r2 = lambda v: round(float(v), 2); pt = lambda p: [r1(p[0]), r2(p[1]), r1(p[2])]; roads = []
    for r in net.roads:
        p = r["p"]; sp = []
        if not r.get("bridge_all"): 
            p[:, 1] = sample(H, p[:, 0], p[:, 2])
            for b_ in r["bridges"]: p[b_[0]:b_[1] + 1, 1] = r["y"][b_[0]:b_[1] + 1]
        for b_ in r["bridges"]:
            i, j = b_[:2]; sp.append([int(i), int(j)])
        o = {"kind": r["kind"], "width": r1(r["width"]), "points": [pt(v) for v in p], "bridges": sp}
        for k in ("fixed", "landmark", "town"):
            if k in r: o[k] = r[k]
        roads.append(o)
    lots = [dict(l, pos=pt([l["pos"][0], l.get("y", sample(H, l["pos"][0], l["pos"][2])), l["pos"][2]]), yaw=round(l["yaw"], 3), w=r1(l["w"]), d=r1(l["d"])) for l in tw.lots]
    J = {"about": "See world/LAND.md. yaw: radians round +Y; the front of a lot is local -Z, so front = (-sin yaw, -cos yaw) points to its street (harbour lots: to the water). fixed roads and bridges are drawn by landmarks already.",
         "roads": roads, "streams": [{"kind": s["kind"], "width": r1(s["width"]), "widths": [r1(v) for v in s["w"]], "points": [[r1(v[0]), r2(v[2]), r1(v[1])] for v in s["p"]]} for s in st],
         "culverts": [{"pos": pt(c["pos"]), "dir": [r2(v) for v in c["dir"]], "width": r1(c["width"]), "length": r1(c["len"]), "ends": [pt(v) for v in c["ends"]]} for c in net.culverts],
         "outfalls": [{"pos": pt(o["pos"]), "dir": [r2(v) for v in o["dir"]], "width": r1(o["width"])} for o in outfalls(mouths)],
         "towns": [dict(t, center=[r1(t["center"][0]), r2(sample(H, t["center"][0], t["center"][2])), r1(t["center"][2])]) for t in T], "lots": lots, "power": [[[r1(v) for v in p] for p in q] for q in power]}
    replace({"land_a.bin": A.tobytes(), "land_b.bin": B.tobytes(), "land.json": json.dumps(J, separators=(",", ":")).encode()}); log("land files written, json kB", os.path.getsize(M + "/land.json") // 1024); return J


def plan():
    st, mouths, dr = streams(log); st += ring(st, log); st += ditches(st, log); net, T = network(st, log); tw = Towns(net, T, log); tw.build()
    tw.farms({"grass": 54, "autumn": 10, "alpine": 8, "desert": 5, "canyon": 4, "fjord": 5, "volcanic": 4, "coast": 2}); log("farms", tw.nfarm, "lots", len(tw.lots))
    power = tw.power([("dam", "fernau"), ("fernau", "northlea"), ("dam", "westhope"), ("westhope", "saltmouth"), ("saltmouth", "kingsford"), ("kingsford", "village_1"), ("village_1", "village_2"), ("northlea", "eastbrook"), ("eastbrook", "village_2"), ("solar", "dry_wells"), ("solar", "borax_junction"), ("borax_junction", "birch_landing"), ("dry_wells", "eastbrook")])
    whole = st; st = net.finish(st); log("culverts", len(net.culverts), "stream pieces", len(st)); return net, T, tw, st, mouths, dr, power, whole


if __name__ == "__main__":
    *p, whole = plan(); H = land_shape.cut(p[0], p[2], whole, log); replace(land_shape.save(H)); write(*p, H); log("done")
