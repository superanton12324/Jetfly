"""The suburbs of Brasswick: streets that leave the city and climb the hills in the east and north, with the houses of the other towns along them.
land.py calls it. Streets and lots go into land.json, settlements/ builds the houses."""
import math, random
import numpy as np
from plan import *
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
HALF = 16384.0; W = 6.0; DEEP = 33.0

def border(z):
    """x of the city's east side at z."""
    e = EAST[1:7]
    for a, b in zip(e, e[1:]):
        if a[1] <= z <= b[1]: return a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])
    return e[-1][0]
def streets(r):
    """Lines of (x, z), each with the way along it from the city."""
    out = []; rings = {}
    for side, lines in (("E", [11200 + 80 * j for j in range(33)]), ("N", [-5300 + 80 * j for j in range(28)])):
        grow = r.uniform(0, 6)
        for k, c in enumerate(lines):
            end = min(k, len(lines) - 1 - k) / 5.0      # shorter at both ends of the belt
            L = (330 if side == "E" else 230) * (.55 + .45 * min(end, 1)) + 95 * math.sin(k * .9 + grow) + r.uniform(-30, 30); p = []
            for i in range(int(L / 8) + 1):
                s = i * 8.0 - 5; bend = float(ss(40, 260, s)) * (30 * math.sin(s / 120 + c / 390.0) + 16 * math.sin(c / 210.0))
                p.append((border(c) + s, c + bend) if side == "E" else (c + bend, 10034 - s))
            out.append({"p": p, "side": side, "k": k})
            for d in (13, 36):
                if len(p) > d + 2: rings.setdefault((side, d), []).append((k, p[d]))
    for (side, d), q in rings.items():      # streets across, along the hill
        run = [q[0]]
        for a in q[1:] + [(10 ** 6, None)]:
            if a[0] != run[-1][0] + 1:
                if len(run) > 2:
                    v = [t[1] for t in run]; p = []
                    for a0, a1 in zip(v, v[1:]): n = max(int(math.dist(a0, a1) / 8), 1); p += [(a0[0] + (a1[0] - a0[0]) * i / n, a0[1] + (a1[1] - a0[1]) * i / n) for i in range(n)]
                    out.append({"p": p + [v[-1]], "side": side, "k": -1})
                run = []
            run.append(a)
            if a[1] is None: break
    return out

def plan(H, wet, old):
    """H: heights 4096, wet(x, z): in water, old: land.json with the farms and tracks already there. Returns streets and lots."""
    r = random.Random(41); S = streets(r); lots = []; grid = {}
    h = lambda x, z: float(H[int((z + HALF) / 8), int((x + HALF) / 8)])
    for i, s in enumerate(S):
        for a, b in zip(s["p"], s["p"][1:]):
            for t in (0, .5): x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t; grid.setdefault((int(x // 32), int(z // 32)), []).append((x, z, i))
    for e in old["roads"]:
        for a, b in zip(e["points"], e["points"][1:]):
            for t in (0, .5): x, z = a[0] + (b[0] - a[0]) * t, a[2] + (b[2] - a[2]) * t; grid.setdefault((int(x // 32), int(z // 32)), []).append((x, z, -2))
    def road_near(x, z, d, me=-1):
        c = int(x // 32), int(z // 32); return any(i != me and math.hypot(x - a, z - b) < d for u in (-1, 0, 1) for v in (-1, 0, 1) for a, b, i in grid.get((c[0] + u, c[1] + v), ()))
    boxes = {}
    for l in old["lots"]: x, z = l["pos"][0], l["pos"][2]; boxes.setdefault((int(x // 32), int(z // 32)), []).append((x, z, (-math.sin(l["yaw"]), -math.cos(l["yaw"])), l["w"], l["d"]))
    def free(x, z, f, w, d):
        for a in (-.5, 0, .5):
            for b in (-.5, -.25, 0, .25, .5):
                px, pz = x + f[0] * d * b - f[1] * w * a, z + f[1] * d * b + f[0] * w * a
                if road_near(px, pz, W / 2 + 1.0) or wet(px, pz): return False
                c = int(px // 32), int(pz // 32)
                for u in (-1, 0, 1):
                    for v in (-1, 0, 1):
                        for X, Z, F, w2, d2 in boxes.get((c[0] + u, c[1] + v), ()):
                            q = (px - X) * F[0] + (pz - Z) * F[1], -(px - X) * F[1] + (pz - Z) * F[0]
                            if abs(q[0]) < d2 / 2 - .3 and abs(q[1]) < w2 / 2 - .3: return False
        c = [h(x + f[0] * d * b - f[1] * w * a, z + f[1] * d * b + f[0] * w * a) for a in (-.5, .5) for b in (-.5, .5)]; return max(c) - min(c) < 13
    for i, s in enumerate(S):
        if s["k"] < 0: continue
        p = s["p"]; L = (len(p) - 1) * 8.0
        for hand in (-1, 1):
            at = 9.0 + r.uniform(0, 3); row = 0
            while at < L - 6:
                far = at / 330
                if row > 0: use, w, row = "row", 9.0, row - 1
                elif at < 105 and r.random() < .55: use, w, row = "row", 9.0, r.randrange(3, 7)
                else: use, w = "house", r.uniform(16, 21) + 7 * min(far, 1)
                if use == "house" and at < 150 and r.random() < .16: w = 29.0      # a block of flats
                m = at + w / 2; at += w + (r.uniform(1, 3) if use == "house" or row == 0 else 0); q = min(int(m / 8), len(p) - 2); t = m / 8 - q; a, b = p[q], p[q + 1]
                if m > L: break
                if use == "house" and r.random() < .06 + .50 * float(ss(.45, 1.15, far)): continue
                l = math.dist(a, b); dx, dz = (b[0] - a[0]) / l, (b[1] - a[1]) / l; f = (dz * hand, -dx * hand); o = W / 2 + 1.4 + DEEP / 2      # f: towards the street
                x, z = a[0] + dx * l * t - f[0] * o, a[1] + dz * l * t - f[1] * o
                if not free(x, z, f, w, DEEP): row = 0; continue
                boxes.setdefault((int(x // 32), int(z // 32)), []).append((x, z, f, w, DEEP))
                lots.append({"pos": [x, 0, z], "yaw": round(math.atan2(-f[0], -f[1]), 3), "w": round(w, 1), "d": DEEP, "use": use, "region": "grass", "town": "brasswick"})
    return S, lots

def spread(a, n):
    for _ in range(n): a = (a + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 5
    return a
def stamp(lots, n, grow=0.0):
    """1 where a lot is, in an n x n map."""
    c = 2 * HALF / n; m = np.zeros((n, n), np.float32)
    for l in lots:
        x, z = l["pos"][0], l["pos"][2]; f = -math.sin(l["yaw"]), -math.cos(l["yaw"]); R = (l["w"] + l["d"]) / 2 + c + grow
        i0, i1, j0, j1 = int((x - R + HALF) / c), int((x + R + HALF) / c) + 1, int((z - R + HALF) / c), int((z + R + HALF) / c) + 1
        X, Z = np.meshgrid((np.arange(i0, i1) + .5) * c - HALF - x, (np.arange(j0, j1) + .5) * c - HALF - z)
        d = np.maximum(np.abs(X * f[0] + Z * f[1]) - l["d"] / 2, np.abs(-X * f[1] + Z * f[0]) - l["w"] / 2) - grow
        m[j0:j1, i0:i1] = np.maximum(m[j0:j1, i0:i1], np.clip(.5 - d / c, 0, 1))
    return m
def roads_into(La, S):
    """Distance to the nearest street, 64 m full scale, and its half width."""
    n = La.shape[0]; c = 2 * HALF / n; D = La[..., 0].astype(np.float32) / 255 * 64
    for s in S:
        for a, b in zip(s["p"], s["p"][1:]):
            i0, i1 = int((min(a[0], b[0]) - 66 + HALF) / c), int((max(a[0], b[0]) + 66 + HALF) / c); j0, j1 = int((min(a[1], b[1]) - 66 + HALF) / c), int((max(a[1], b[1]) + 66 + HALF) / c)
            X, Z = np.meshgrid((np.arange(i0, i1) + .5) * c - HALF, (np.arange(j0, j1) + .5) * c - HALF); ex, ez = b[0] - a[0], b[1] - a[1]
            t = np.clip(((X - a[0]) * ex + (Z - a[1]) * ez) / max(ex * ex + ez * ez, 1e-6), 0, 1); d = np.hypot(X - a[0] - ex * t, Z - a[1] - ez * t); w = D[j0:j1, i0:i1]; near = d < w
            w[near] = d[near]; La[j0:j1, i0:i1, 0][near] = np.clip(d[near] / 64 * 255 + .5, 0, 255); La[j0:j1, i0:i1, 1][near] = int(W / 2 / 16 * 255 + .5)
