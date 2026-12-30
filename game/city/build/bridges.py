# The bridges. Decks run along x (east-west) or z.
import math
from kit import *
import plan
H = None      # ground height, set by bake.py
GREEN_ = (.10, .16, .14); RUST = (.23, .065, .04); GREYB = (.30, .33, .35); ST = (.42, .37, .29); ASPH = (.055, .055, .057); CONC = (.36, .35, .33)
paths = []    # traffic: (points [(x, y, z)], lanes offsets, speed, spacing)
class Line:
    """Local axes of a bridge: u along, v across, y up."""
    def __init__(self, x, z, along="x"): self.x, self.z, self.a = x, z, along
    def __call__(self, u, y, v): return (self.x + u, y, self.z + v) if self.a == "x" else (self.x + v, y, self.z + u)
def roadway(L, us, ys, w, depth=1.6, rail=True, c=CONC):
    for i in range(len(us) - 1):
        a, b, y0, y1 = us[i], us[i + 1], ys[i], ys[i + 1]; h = w / 2; P = [L(a, y0 - depth, -h), L(b, y1 - depth, -h), L(b, y1 - depth, h), L(a, y0 - depth, h), L(a, y0, -h), L(b, y1, -h), L(b, y1, h), L(a, y0, h)]; home(*[(P[0][0] + P[1][0]) / 2, P[0][2]])
        hexa(P, c, CONCRETE, 0, (1, 3, 4)); quad([P[4], P[5], P[6], P[7]], (0, 1, 0), [(a, 0), (b, 0), (b, w), (a, w)], (w, 0), (*ASPH, DECK / 255), 10); hulls.append([tuple(p) for p in P])
        if rail:
            for v in (-h, h): bar(L(a, y0 + .55, v), L(b, y1 + .55, v), .35, 1.1, c, CONCRETE, 1)
        n = max(int((b - a) / 40), 1)
        for k in range(n):
            for v in (-h, h): t = (k + .5) / n; p = L(a + (b - a) * t, y0 + (y1 - y0) * t, v); put("lamp", p[0], p[1], p[2], (0 if v < 0 else math.pi) if L.a == "x" else (math.pi / 2 if v < 0 else -math.pi / 2)); glow(p[0], p[1] + 9.2, p[2] + (2 if v < 0 else -2) * (L.a == "x"), .55, (1, .72, .42))
def viaduct(L, u0, y0, u1, y1, w, c=CONC):
    n = max(int(abs(u1 - u0) / 32), 1); us = [u0 + (u1 - u0) * i / n for i in range(n + 1)]; ys = [y0 + (y1 - y0) * i / n for i in range(n + 1)]
    if u1 < u0: us, ys = us[::-1], ys[::-1]
    roadway(L, us, ys, w)
    for u, y in zip(us, ys):
        p = L(u, 0, 0); g = H(p[0], p[2]) - 1
        if y - g < 4.5: continue
        for v in (-w * .32, w * .32): a, b = L(u - .9, g, v - 1), L(u + .9, y - 3.0, v + 1); box(I, min(a[0], b[0]), g, min(a[2], b[2]), max(a[0], b[0]), y - 3.0, max(a[2], b[2]), c, CONCRETE, 0, hard=True)
        a, b = L(u - 1.1, y - 3, -w * .46), L(u + 1.1, y - 1.6, w * .46); box(I, min(a[0], b[0]), y - 3, min(a[2], b[2]), max(a[0], b[0]), y - 1.6, max(a[2], b[2]), c, CONCRETE, 0)
def ubox(L, u0, y0, v0, u1, y1, v1, c, kind=STEEL, s=0, hard=False): a, b = L(u0, y0, v0), L(u1, y1, v1); home((a[0] + b[0]) / 2, (a[2] + b[2]) / 2); box(I, min(a[0], b[0]), y0, min(a[2], b[2]), max(a[0], b[0]), y1, max(a[2], b[2]), c, kind, s, hard=hard)
def ubar(L, a, b, w, h, c, kind=STEEL, s=0, hard=False): p, q = L(*a), L(*b); home((p[0] + q[0]) / 2, (p[2] + q[2]) / 2); bar(p, q, w, h, c, kind, s, hard=hard)
def cable(L, pts, v, r, c, hard=True):
    for a, b in zip(pts, pts[1:]): ubar(L, (a[0], a[1], v), (b[0], b[1], v), r, r, c, CABLE, 0, hard=hard)
def tlamp(L, u, y, v): p = L(u, y, v); glow(p[0], p[1], p[2], 1.8, (1, .05, .025), 1.0)

def suspension(L, u0, u1, side0, side1, top, dk, mid, w=30.0, c=GREYB):
    """Steel suspension bridge: towers at u0 and u1, side spans of side0 and side1 metres."""
    yd = lambda u: dk + (mid - dk) * (1 - (2 * (u - u0) / (u1 - u0) - 1) ** 2) if u0 <= u <= u1 else dk - (dk * .035 / 40) * min(abs(u - u0), abs(u - u1)) * 1.6
    us = [u0 - side0 + (u1 - u0 + side0 + side1) * i / 44 for i in range(45)]; roadway(L, us, [yd(u) for u in us], w, 1.2); vv = w / 2 - .6
    n = int((us[-1] - us[0]) / 12.5); step = (us[-1] - us[0]) / n
    for i in range(n):      # stiffening truss
        a, b = us[0] + i * step, us[0] + (i + 1) * step; ya, yb = yd(a), yd(b)
        for v in (-vv, vv):
            ubar(L, (a, ya - 5.5, v), (b, yb - 5.5, v), .7, .8, c); ubar(L, (a, ya - .8, v), (b, yb - .8, v), .7, .8, c); ubar(L, (a, ya - 5.5, v), (a, ya - .8, v), .4, .4, c, s=1); ubar(L, (a, ya - (5.5 if i % 2 else .8), v), (b, yb - (.8 if i % 2 else 5.5), v), .45, .45, c, s=1)
        ubar(L, (a, ya - 5.5, -vv), (a, ya - 5.5, vv), .5, .7, c, s=1); ubar(L, (a, ya - 5.5, -vv), (b, yb - 5.5, vv), .35, .35, c, s=1)
    sag = lambda u: mid + 5 + (top - mid - 5) * (2 * (u - u0) / (u1 - u0) - 1) ** 2
    m = 26; main = [(u0 + (u1 - u0) * i / m, sag(u0 + (u1 - u0) * i / m)) for i in range(m + 1)]
    for v in (-vv, vv):
        cable(L, main, v, .95, c); e0, e1 = u0 - side0, u1 + side1
        for a, b, yb in ((u0, e0, yd(e0) - 2), (u1, e1, yd(e1) - 2)): cable(L, [(a + (b - a) * t, top + (yb - top) * t - 9 * 4 * t * (1 - t)) for t in [k / 8 for k in range(9)]], v, .95, c)
        for i in range(1, n):
            u = us[0] + i * step
            if u0 < u < u1: y = sag(u)
            else: a, b = (u0, e0) if u < u0 else (u1, e1); t = (u - a) / (b - a); y = top + (yd(b) - 2 - top) * t - 36 * t * (1 - t)
            if y - yd(u) > 2: ubar(L, (u, yd(u), v), (u, y, v), .16, .16, c, CABLE, 1)
    for u in (u0, u1):
        ubox(L, u - 11, -14, -w / 2 - 9, u + 11, 9, w / 2 + 9, CONC, CONCRETE, hard=True)
        for v in (-vv - 3.4, vv + 3.4):
            hh = [9, 40, 75, 110, 145, top]; hh = [y for y in hh if y < top - 12] + [top]
            for a, b in zip(hh, hh[1:]):
                k0, k1 = 1 - .35 * (a - 9) / (top - 9), 1 - .35 * (b - 9) / (top - 9); home(*(lambda p: (p[0], p[2]))(L(u, 0, v)))
                hexa([L(u + du * 4.2 * k, y, v + dv * 2.9 * k) for y, k in ((a, k0), (b, k1)) for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1))], c, STEEL, 0)
            ubox(L, u - 3.6, 9, v - 2.4, u + 3.6, top, v + 2.4, c, hard=True, s=9)
            tlamp(L, u, top + 3, v)
        for y0, y1 in ((dk - 9, dk - 5), (72, 77), (112, 117), (top - 9, top)):
            if y1 <= top: ubox(L, u - 2.6, y0, -vv - 3, u + 2.6, y1, vv + 3, c, hard=True)
        for y0, y1 in ((77, 112), (117, top - 9), (12, dk - 9)):
            for s in (-1, 1): ubar(L, (u, y0, -s * (vv + 1.5)), (u, y1, s * (vv + 1.5)), 1.4, 1.4, c)
    for e in (u0 - side0, u1 + side1): p = L(e, 0, 0); g = H(p[0], p[2]) - 8; ubox(L, e - 13, g, -w / 2 - 5, e + 13, yd(e) - 1.3, w / 2 + 5, CONC, CONCRETE, hard=True); [ubox(L, e - 12, g, v - 4, e + 12, yd(e) + 7, v + 4, CONC, CONCRETE, hard=True) for v in (-w / 2 - 4.2, w / 2 + 4.2)]
    return us[0], yd(us[0]), us[-1], yd(us[-1])

def stone_bridge(L, u0, u1, side0, side1, top, dk, w=24.0):
    """Old bridge with stone gate towers, main cables and a fan of stays."""
    yd = lambda u: dk + 5 * (1 - (2 * (u - u0) / (u1 - u0) - 1) ** 2) if u0 <= u <= u1 else dk - min(abs(u - u0), abs(u - u1)) * .035; us = [u0 - side0 + (u1 - u0 + side0 + side1) * i / 32 for i in range(33)]; roadway(L, us, [yd(u) for u in us], w, 1.0, c=(.20, .15, .11)); c = (.24, .18, .12)
    for i in range(int((us[-1] - us[0]) / 9)):
        a = us[0] + 9 * i
        for v in (-w / 2 + .4, 0, w / 2 - .4): ubar(L, (a, yd(a) + (2.6 if i % 2 else -3.4), v), (a + 9, yd(a + 9) + (-3.4 if i % 2 else 2.6), v), .3, .3, c, s=1); ubar(L, (a, yd(a) - 3.4, v), (a + 9, yd(a + 9) - 3.4, v), .5, .6, c); ubar(L, (a, yd(a) + 2.6, v), (a + 9, yd(a + 9) + 2.6, v), .3, .4, c, s=1)
    sag = lambda u: dk + 9 + (top - 4 - dk - 9) * (2 * (u - u0) / (u1 - u0) - 1) ** 2; K = (.30, .29, .27)
    for v in (-w / 2 + .5, -3.2, 3.2, w / 2 - .5):
        cable(L, [(u0 + (u1 - u0) * i / 20, sag(u0 + (u1 - u0) * i / 20)) for i in range(21)], v, .5, K, hard=abs(v) > 5)
        for a, e in ((u0, us[0]), (u1, us[-1])):
            cable(L, [(a + (e - a) * t, top - 4 + (yd(e) - top + 4) * t - 24 * t * (1 - t)) for t in [k / 7 for k in range(8)]], v, .5, K, hard=abs(v) > 5); s = 1 if a == u1 else -1
            for k in range(1, 13):
                for q in (s, -s): d = k * 11.5; ubar(L, (a, top - 5, v), (a + q * d, yd(a + q * d), v), .1, .1, K, CABLE, 1)
        for i in range(1, int((u1 - u0) / 6)): u = u0 + 6 * i; ubar(L, (u, yd(u), v), (u, sag(u), v), .1, .1, K, CABLE, 1)
    for u in (u0, u1):      # towers: three piers and two pointed arches
        W_ = w / 2 + 5; ubox(L, u - 9, -14, -W_ - 4, u + 9, 7, W_ + 4, ST, STONE, hard=True); piers = [(-W_, -W_ + 5.6), (-2.6, 2.6), (W_ - 5.6, W_)]
        for a, b in piers: ubox(L, u - 6.5, 7, a, u + 6.5, top - 12, b, ST, STONE, hard=True); ubox(L, u - 7.6, 7, a - .5, u + 7.6, dk - 6, b + .5, ST, STONE)
        ubox(L, u - 6.5, top - 14, -W_, u + 6.5, top, W_, ST, STONE, hard=True); ubox(L, u - 7.8, top - 3.2, -W_ - 1.4, u + 7.8, top, W_ + 1.4, ST, STONE); ubox(L, u - 7.4, top - 13, -W_ - .8, u + 7.4, top - 11.6, W_ + .8, ST, STONE, 1); ubox(L, u - 6.4, dk - 9, -W_, u + 6.4, dk - 3.5, W_, ST, STONE)
        for a, b in ((piers[0][1], piers[1][0]), (piers[1][1], piers[2][0])):      # arch heads as steps of a pointed curve
            m = (a + b) / 2; hw = (b - a) / 2
            for k in range(9):
                t0, t1 = k / 9, (k + 1) / 9; y0, y1 = top - 14 - 15 * (1 - t0), top - 14 - 15 * (1 - t1); x = hw * math.sqrt(max(1 - ((t0 + t1) / 2) ** 1.6, 0))
                for s in (-1, 1): e0, e1 = m + s * x, m + s * hw; ubox(L, u - 6.2, y0, min(e0, e1), u + 6.2, y1 + .02, max(e0, e1), ST, STONE)
        tlamp(L, u, top + 2, 0)
    for e in (us[0], us[-1]): p = L(e, 0, 0); ubox(L, e - 12, H(p[0], p[2]) - 9, -w / 2 - 3, e + 12, yd(e) - 1.1, w / 2 + 3, ST, STONE, hard=True)
    return us[0], yd(us[0]), us[-1], yd(us[-1])

def cantilever(L, ts, u0, u1, dk, w=26.0, c=RUST):
    """Steel cantilever truss with peaks over the piers ts."""
    n = int((u1 - u0) / 13); st = (u1 - u0) / n; us = [u0 + st * i for i in range(n + 1)]
    def top(u):
        i = max(k for k in range(len(ts)) if ts[k] <= max(u, ts[0])); a = ts[i]; b = ts[i + 1] if i + 1 < len(ts) else None
        if u <= ts[0]: return 14 + 26 * math.exp(-(ts[0] - u) / 46)
        if b is None: return 14 + 26 * math.exp(-(u - a) / 46)
        d = min(u - a, b - u); return 14 + 26 * math.exp(-d / 46)
    roadway(L, us, [dk] * (n + 1), w, 1.0); vv = w / 2 + 1.0
    for i in range(n):
        a, b = us[i], us[i + 1]; ta, tb = dk + top(a), dk + top(b)
        for v in (-vv, vv):
            ubar(L, (a, ta, v), (b, tb, v), 1.1, 1.3, c, hard=True); ubar(L, (a, dk - 4, v), (b, dk - 4, v), 1.1, 1.3, c); ubar(L, (a, dk - 4, v), (a, ta, v), .8, .8, c)
            if i % 2: ubar(L, (a, dk - 4, v), (b, tb, v), .9, .9, c)
            else: ubar(L, (a, ta, v), (b, dk - 4, v), .9, .9, c)
            m = (ta + dk - 4) / 2; mb = (tb + dk - 4) / 2; ubar(L, (a, m, v), (b, mb, v), .5, .5, c, s=1)
        ubar(L, (a, ta, -vv), (a, ta, vv), .7, .9, c); ubar(L, (a, ta, -vv), (b, tb, vv), .45, .45, c, s=1); ubar(L, (b, tb, -vv), (a, ta, vv), .45, .45, c, s=1); ubar(L, (a, dk - 4, -vv), (a, dk - 4, vv), .8, 1.1, c)
    for t in ts:
        ubox(L, t - 7, -14, -vv - 4, t + 7, 8, vv + 4, ST, STONE, hard=True)
        for v in (-vv, vv): ubox(L, t - 3.4, 8, v - 2.4, t + 3.4, dk - 4.5, v + 2.4, ST, STONE, hard=True); ubar(L, (t, dk + 38, v), (t, dk + 54, v), .7, .7, c); tlamp(L, t, dk + 55, v); ubox(L, t - 1, dk, v - .9, t + 1, dk + 41, v + .9, c, hard=True)
        for y in (dk + 14, dk + 26, dk + 40): ubox(L, t - .9, y, -vv, t + .9, y + 2, vv, c)
        ubar(L, (t, 14, -vv), (t, dk - 6, vv), 1, 1, ST, STONE); ubar(L, (t, 14, vv), (t, dk - 6, -vv), 1, 1, ST, STONE)
def arch(L, u0, u1, dk, rise, w=26.0, c=GREEN_):
    """Steel arch with a hanging deck between stone gateways."""
    n = 30; us = [u0 + (u1 - u0) * i / n for i in range(n + 1)]; q = lambda u: 1 - (2 * (u - u0) / (u1 - u0) - 1) ** 2; lo = lambda u: 14 + (rise - 14) * q(u); hi = lambda u: lo(u) + 17 - 8 * q(u); roadway(L, us, [dk] * (n + 1), w, 1.2); vv = w / 2 + 1.6
    for i in range(n):
        a, b = us[i], us[i + 1]
        for v in (-vv, vv):
            ubar(L, (a, lo(a), v), (b, lo(b), v), 1.7, 2.2, c, hard=True); ubar(L, (a, hi(a), v), (b, hi(b), v), 1.3, 1.5, c, hard=True); ubar(L, (a, lo(a), v), (a, hi(a), v), .8, .8, c); ubar(L, (a, lo(a) if i < n / 2 else hi(a), v), (b, hi(b) if i < n / 2 else lo(b), v), .8, .8, c)
            if abs(lo(a) - dk) > 3 and 0 < i: ubar(L, (a, dk - 1, v), (a, lo(a), v), .35 if lo(a) > dk else 1.0, .35 if lo(a) > dk else 1.0, c, CABLE if lo(a) > dk else STEEL)
        if hi(a) > dk + 9 or hi(a) < dk - 4: ubar(L, (a, hi(a), -vv), (a, hi(a), vv), .8, .9, c); ubar(L, (a, hi(a), -vv), (b, hi(b), vv), .5, .5, c, s=1); ubar(L, (b, hi(b), -vv), (a, hi(a), vv), .5, .5, c, s=1)
        ubar(L, (a, dk - 1.8, -vv), (a, dk - 1.8, vv), .8, 1.4, c)
    for e, s in ((u0, -1), (u1, 1)):
        ubox(L, e - 9, -14, -vv - 7, e + 9, 10, vv + 7, ST, STONE, hard=True)
        for v in (-vv - 1, vv + 1): ubox(L, e + s * 2 - 8, 10, v - 4.5, e + s * 2 + 8, dk + 36, v + 4.5, ST, STONE, hard=True); ubox(L, e + s * 2 - 9, dk + 30, v - 5.4, e + s * 2 + 9, dk + 33, v + 5.4, ST, STONE); ubox(L, e + s * 2 - 6, dk + 36, v - 3.4, e + s * 2 + 6, dk + 41, v + 3.4, ST, STONE); tlamp(L, e + s * 2, dk + 43, v)
        ubox(L, e + s * 2 - 7, dk + 22, -vv - 1, e + s * 2 + 7, dk + 29, vv + 1, ST, STONE, hard=True)
    tlamp(L, (u0 + u1) / 2, hi((u0 + u1) / 2) + 2, 0)
def lift(L, u0, u1, dk, w=22.0, c=(.09, .13, .18)):
    """Vertical lift bridge over the narrow channel."""
    a, b = u0 + (u1 - u0) * .30, u1 - (u1 - u0) * .30; roadway(L, [u0, a], [dk, dk], w); roadway(L, [a, b], [dk, dk], w); roadway(L, [b, u1], [dk, dk], w); vv = w / 2 + 1; top = 62; n = 8
    for i in range(n):
        s, t = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        for v in (-vv, vv): ubar(L, (s, dk + 11, v), (t, dk + 11, v), .8, .9, c); ubar(L, (s, dk - 1, v), (t, dk - 1, v), .8, .9, c); ubar(L, (s, dk - 1 if i % 2 else dk + 11, v), (t, dk + 11 if i % 2 else dk - 1, v), .6, .6, c); ubar(L, (s, dk - 1, v), (s, dk + 11, v), .5, .5, c)
        ubar(L, (s, dk + 11, -vv), (t, dk + 11, vv), .4, .4, c, s=1)
    for u in (a, b):
        ubox(L, u - 5, -14, -vv - 3, u + 5, dk - 1.6, vv + 3, CONC, CONCRETE, hard=True)
        for v in (-vv, vv):
            for d in (-3, 3): ubox(L, u + d - .7, dk - 1, v - .7, u + d + .7, top, v + .7, c, hard=True)
            for k in range(5): y = dk + (top - dk) * k / 5; y1 = dk + (top - dk) * (k + 1) / 5; ubar(L, (u - 3, y, v), (u + 3, y1, v), .5, .5, c); ubar(L, (u + 3, y, v), (u - 3, y1, v), .5, .5, c)
        ubox(L, u - 4.5, top, -vv - 1.5, u + 4.5, top + 5, vv + 1.5, c, hard=True); tlamp(L, u, top + 7, 0); ubox(L, u - 1.5, top - 26, -vv + 2, u + 1.5, top - 14, vv - 2, CONC, CONCRETE)
def girder(L, u0, u1, dk, w=20.0, n=5):
    us = [u0 + (u1 - u0) * i / n for i in range(n + 1)]; roadway(L, us, [dk + 2.0 * math.sin(math.pi * i / n) for i in range(n + 1)], w, 2.6)
    for u in us[1:-1]: ubox(L, u - 1.6, -14, -w * .4, u + 1.6, dk - 1.5, w * .4, CONC, CONCRETE, hard=True)
