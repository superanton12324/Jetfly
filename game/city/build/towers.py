# Tower designs. Each takes a convex footprint, a height above the street and a random generator, and builds one tower.
import math, random
from kit import *
from styles import ID
G = LEVEL
DECO = ["limestone", "buff", "white_deco", "granite", "rust_deco"]; GLASS = ["blue_glass", "green_glass", "bronze", "clear_glass", "gold_glass", "silver_fins", "night_glass", "blue_glass", "clear_glass"]; LATE = ["ribbon", "grid", "marble_fins", "ribbon", "granite", "terracotta"]
def st(r, l): return ID[r.choice(l)], r.random(), r.random()
def side(p): x0, z0, x1, z1 = bounds(p); return x1 - x0, z1 - z0
def steel_c(r): return (.16, .16, .155)

def plant(p, y, r, a, big=1.0):
    """Machine house, cooling towers and small things on a flat roof."""
    q = inset(p, min(side(p)) * r.uniform(.16, .28))
    if not q: return y
    h = r.uniform(3.5, 7) * big; prism(q, y, y + h, *a, hard=True, kind=BLANK); parapet(q, y + h, .5, *a)
    x0, z0, x1, z1 = bounds(q); n = int(min((x1 - x0) * (z1 - z0) / 130, 5))
    for i in range(n): put("cooler", r.uniform(x0 + 2, x1 - 2), y + h, r.uniform(z0 + 2, z1 - 2), r.choice((0, 1.5708)), r.uniform(.8, 1.3), c=(r.random(), 0, 0, 0))
    b = bounds(p)
    for i in range(int(min((b[2] - b[0]) * (b[3] - b[1]) / 170, 9))):
        x, z = r.uniform(b[0] + 2.5, b[2] - 2.5), r.uniform(b[1] + 2.5, b[3] - 2.5)
        if inside(p, x, z, 2) and not inside(q, x, z, -2.5): put(r.choice(("ac", "ac", "vent", "duct")), x, y, z, r.choice((0, 1.5708, 3.1416)), r.uniform(.8, 1.4), c=(r.random(), 0, 0, 0))
    return y + h
def inside(p, x, z, m=0):
    p = ccw(p)
    for a, b in zip(p, p[1:] + p[:1]):
        ex, ez = b[0] - a[0], b[1] - a[1]; l = math.hypot(ex, ez) or 1
        if ((x - a[0]) * ez - (z - a[1]) * ex) / l > -m: return False
    return True
def mast(x, z, y, h, r=.9, dish=False):
    """Antenna with red lamps."""
    F = Frame((x, y, z)); c = (.33, .33, .33); cr = (.45, .05, .03); n = 6
    for i in range(n): tube(F, 0, 0, h * i / n, h * (i + 1) / n, r * (1 - i / n * .8), r * (1 - (i + 1) / n * .8), cr if i % 2 else (.7, .7, .68), n=6, top=i == n - 1, s=0)
    solids.append((x, y + h / 2, z, r * 2, h, r * 2, 0.)); lamp(x, y + h + .6, z); lamp(x, y + h * .5, z, 1.1)
def lamp(x, y, z, k=1.0): glow(x, y, z, 1.6 * k, (1.0, .05, .025), 1.0)
def corners(p, y, r):
    if y > 150:
        for q in inset(p, 1.2)[:4]: lamp(q[0], y + 1.6, q[1], .8)
def podium(p, r, a, h=None):
    h = h or r.uniform(9, 22); prism(p, G, G + h, *a); parapet(p, G + h, 1.0, *a); return G + h
def crownfins(p, y, h, a, n=3.0, out=.3):
    p = ccw(p)
    for q, w in zip(p, p[1:] + p[:1]):
        l = math.hypot(w[0] - q[0], w[1] - q[1]); m = max(int(l / n), 1)
        for i in range(m + 1): x, z = q[0] + (w[0] - q[0]) * i / m, q[1] + (w[1] - q[1]) * i / m; b = rect(x - out, z - out, x + out, z + out); walls(b, y, y + h, *a, kind=TRIM, s=1); cap(b, y + h, *a, kind=TRIM, s=1)

# ---- the designs
def deco_steps(p, H, r, a=None, top=True):
    """Stepped stone tower: wide foot, set back higher and higher."""
    a = a or st(r, DECO); y = G; n = r.choice((3, 4, 5)); cuts = sorted(r.uniform(.25, .9) for _ in range(n - 1)); q = p; w = min(side(p))
    for i, c in enumerate(cuts + [1.0]):
        y1 = G + H * c; prism(q, y, y1, *a); parapet(q, y1, 1.3, *a, t=.6)
        if r.random() < .6: ledge(q, y1 - 4.5, .8, .45, *a)
        nq = inset(q, w * r.uniform(.05, .10)); y = y1
        if not nq or min(side(nq)) < 11: break
        q = nq
    q2 = inset(q, 2.5)
    if top and q2:
        prism(q2, y, y + 7, *a); parapet(q2, y + 7, .8, *a); y += 7
        if r.random() < .35: mast(*centre(q2), y, r.uniform(18, 40), .7)
        elif r.random() < .6: put("tank", *[centre(q2)[0]], y, centre(q2)[1], 0, 1.3, c=(r.random(), 0, 0, 0))
    corners(q, y, r); return y
def deco_crown(p, H, r, a=None):
    """Slender shaft on a stepped foot, ending in shrinking steps and a mast."""
    a = a or st(r, DECO); y = G + H * .16; prism(p, G, y, *a); parapet(p, y, 1.4, *a, t=.6); q = p; w = min(side(p))
    for k, h in ((.10, .12), (.08, .50)):
        n = inset(q, w * k)
        if not n: break
        q = n; y1 = y + H * h; prism(q, y, y1, *a); parapet(q, y1, 1.2, *a, t=.5); y = y1
    for i in range(6):
        n = inset(q, w * .042)
        if not n or min(side(n)) < 5: break
        q = n; h = H * .22 / 6 * (1.5 - i * .14); prism(q, y, y + h, *a); ledge(q, y + h - 1.0, 1.0, .5, *a); y += h
    mast(*centre(q), y, max(G + H * 1.12 - y, 20), 1.3); corners(p, G + H * .16, r); return y
def full_cake(p, H, r):
    """Heavy block that fills its plot and is cut back near the top, as the rules of the time asked."""
    a = st(r, DECO + ["yellow_brick"]); H = min(H, 130); y1 = G + H * .62; prism(p, G, y1, *a); parapet(p, y1, 1.2, *a); ledge(p, G + 13, .9, .6, *a); q = p; y = y1
    for i in range(4):
        q = inset(q, r.uniform(3.2, 5))
        if not q or min(side(q)) < 9: break
        prism(q, y, y + H * .095, *a); y += H * .095; parapet(q, y, 1.0, *a)
    if q: put("tank", centre(q)[0], y, centre(q)[1], 0, 1.4, c=(r.random(), 0, 0, 0))
    return y
def slab(p, H, r):
    """Thin slab across a low foot."""
    a = st(r, GLASS + LATE); y = podium(p, r, a if r.random() < .5 else st(r, LATE)); x, z = side(p); b = list(bounds(p)); k = r.uniform(.42, .6)
    if x > z: d = x * (1 - k) / 2; b[0] += d; b[2] -= d
    else: d = z * (1 - k) / 2; b[1] += d; b[3] -= d
    q = clip_to(rect(*b), inset(p, 2.0))
    if not q: return y
    prism(q, y, G + H, *a); parapet(q, G + H, 1.6, *a); t = plant(q, G + H, r, a); corners(q, G + H, r); return t
def clip_to(q, p):
    p = ccw(p) if p else []
    if not p: return []
    for a, b in zip(p, p[1:] + p[:1]):
        ex, ez = b[0] - a[0], b[1] - a[1]; l = math.hypot(ex, ez) or 1; q = clip(q, ez / l, -ex / l, (ez * a[0] - ex * a[1]) / l)
        if not q: return []
    return q
def glass_box(p, H, r):
    """Plain glass box with a dark machine floor and an open crown."""
    a = st(r, GLASS); q = inset(p, r.uniform(2, 6)) or p; prism(q, G, G + H, *a)
    for f in (.33, .66):
        if H > 140: ledge(q, G + H * f, 7.6, .12, *a, kind=DARK, s=0)
    walls(q, G + H, G + H + 7, *a, kind=BLANK); parapet(q, G + H, 7, *a, t=.5); plant(inset(q, 2) or q, G + H, r, a); corners(q, G + H + 7, r); return G + H + 7
def octagon(p, H, r):
    a = st(r, GLASS + ["marble_fins"]); w = min(side(p)); y = podium(p, r, a, r.uniform(8, 16)); q = chamfer(inset(p, w * .10) or p, w * .22); y1 = G + H * .72; prism(q, y, y1, *a); parapet(q, y1, 1.4, *a)
    q2 = inset(q, w * .07) or q; prism(q2, y1, G + H, *a); parapet(q2, G + H, 5, *a); plant(q2, G + H, r, a); corners(q2, G + H + 5, r); return G + H
def obelisk(p, H, r):
    """Glass tower that narrows all the way up, cut off by a lantern."""
    a = st(r, ["clear_glass", "blue_glass", "night_glass", "green_glass"]); q = inset(p, 3) or p; q = q if len(q) > 3 else p; k = r.uniform(.42, .6); taper(q, G, scale(q, k), G + H * .94, *a); t = scale(q, k * .72); prism(t, G + H * .94, G + H, *a, kind=GREEN); mast(*centre(t), G + H, H * .11, .9); return G + H
def twisted(p, H, r):
    """Square plan turned a little on each stage."""
    a = st(r, ["clear_glass", "blue_glass", "green_glass"]); w = min(side(p)); c = centre(p); s = w * .36; q = rect(c[0] - s, c[1] - s, c[0] + s, c[1] + s); y = podium(p, r, a, 12); n = 12; h = (H - 12) / n
    for i in range(n): b = turn(q, math.pi / 2 / n * (1 if r.random() < 2 else 1), .985); taper(q, y, b, y + h, *a, roof=ROOF if i == n - 1 else None); q = b; y += h
    parapet(q, y, 4, *a, t=.4); plant(q, y, r, a); corners(q, y + 4, r); return y
def round_tower(p, H, r):
    a = st(r, GLASS + ["marble_fins", "grid"]); w = min(side(p)); c = centre(p); y = podium(p, r, a, 9); q = ngon(*c, w * .43, w * .43, 20); prism(q, y, G + H * .9, *a); ledge(q, G + H * .9, 1.2, .5, *a); q2 = ngon(*c, w * .33, w * .33, 20); prism(q2, G + H * .9, G + H, *a); parapet(q2, G + H, 1.5, *a); mast(*c, G + H, H * .08, .6); return G + H
def twins(p, H, r):
    """Two shafts tied by a bridge in the sky."""
    a = st(r, GLASS + LATE); x, z = side(p); y = podium(p, r, a); b = bounds(p); lo = x > z
    m = [clip(p, 1, 0, b[0] + x * .38), clip(p, -1, 0, -(b[2] - x * .38))] if lo else [clip(p, 0, 1, b[1] + z * .38), clip(p, 0, -1, -(b[3] - z * .38))]
    for i, q in enumerate(m):
        q = inset(q, 2)
        if not q: continue
        h = H * (1 if i == 0 else r.uniform(.84, 1)); prism(q, y, G + h, *a); parapet(q, G + h, 1.6, *a); plant(q, G + h, r, a); corners(q, G + h, r)
    c = centre(p); w = 6; q = rect(b[0] + x * .36, c[1] - w, b[2] - x * .36, c[1] + w) if lo else rect(c[0] - w, b[1] + z * .36, c[0] + w, b[3] - z * .36)
    for f in (.55, .60): walls(q, G + H * f, G + H * f + 4, *a); cap(q, G + H * f + 4, *a); cap(q, G + H * f, *a, down=True, kind=DARK); solid(q, G + H * f, G + H * f + 4)
    return G + H
def bundle(p, H, r):
    """Nine square tubes of different height."""
    a = st(r, ["bronze", "night_glass", "silver_fins", "blue_glass"]); q = inset(p, 2) or p; x0, z0, x1, z1 = bounds(q); hs = [1, .92, .78, .66, .56, .86, .48, .72, .4]; r.shuffle(hs); hs[4] = 1.0
    for i in range(9):
        b = clip_to(rect(x0 + (x1 - x0) * (i % 3) / 3, z0 + (z1 - z0) * (i // 3) / 3, x0 + (x1 - x0) * (i % 3 + 1) / 3, z0 + (z1 - z0) * (i // 3 + 1) / 3), q)
        if b: prism(b, G, G + H * hs[i], *a); parapet(b, G + H * hs[i], 1.5, *a)
        if b and hs[i] == 1.0: mast(*centre(b), G + H, H * .1, .8)
    return G + H
def wedge(p, H, r):
    """Shaft with a roof cut at a slant."""
    a = st(r, ["silver_fins", "clear_glass", "ribbon", "blue_glass"]); q = inset(p, 3) or p; b = bounds(q); q = rect(*b) if len(q) == 4 else q; y = G + H * .84
    if len(q) != 4: return glass_box(p, H, r)
    prism(q, G, y, *a, roof=None); q = ccw(q); hi = [y + (H * .16 if v[0] > (b[0] + b[2]) / 2 else .1) for v in q]; hulls.append([(v[0], y, v[1]) for v in q] + [(v[0], h, v[1]) for v, h in zip(q, hi)]); heights.append((q, G + H * .92, y))
    for i in range(4):
        j = (i + 1) % 4; A, B = q[i], q[j]; w = math.hypot(B[0] - A[0], B[1] - A[1]); n = ((B[1] - A[1]) / w, 0, -(B[0] - A[0]) / w); quad([(A[0], y, A[1]), (B[0], y, B[1]), (B[0], hi[j], B[1]), (A[0], hi[i], A[1])], n, [(0, 0), (w, 0), (w, hi[j] - y), (0, hi[i] - y)], (w, H * .16), col(*a, BLANK), 0)
    w = b[2] - b[0]; l = math.hypot(w, H * .16); quad([(v[0], h, v[1]) for v, h in zip(q, hi)], (-H * .16 / l, w / l, 0), [(v[0] - b[0], v[1] - b[1]) for v in q], (w, b[3] - b[1]), col(*a, METAL), 0); lamp(b[2] - 1, G + H + 1, b[1] + 1); return G + H
def pencil(p, H, r):
    """Very thin tower with open wind floors."""
    a = st(r, ["marble_fins", "clear_glass", "grid", "white_deco"]); w = min(side(p)); s = max(w * .27, 9); c = centre(p); y = podium(p, r, a, 18); q = rect(c[0] - s, c[1] - s, c[0] + s, c[1] + s); n = 6; h = (H - 18) / n
    for i in range(n):
        prism(q, y, y + h - 6, *a); k = inset(q, 2.5); walls(k, y + h - 6, y + h, *a, kind=DARK); solid(q, y + h - 6, y + h); cap(q, y + h, *a, down=True, kind=TRIM); y += h
        for v in q: x, z = v[0] + (.7 if v[0] < c[0] else -.7), v[1] + (.7 if v[1] < c[1] else -.7); b = rect(x - .7, z - .7, x + .7, z + .7); walls(b, y - 6, y, *a, kind=TRIM)
    cap(q, y, *a); parapet(q, y, 8, *a, t=.4); corners(q, y + 8, r); return y
def pyramid(p, H, r, green=True):
    """Stone shaft under a steep copper roof."""
    a = st(r, DECO); w = min(side(p)); y = G + H * .22; prism(p, G, y, *a); parapet(p, y, 1.4, *a, t=.6); q = inset(p, w * .14) or p; y1 = G + H * .80; prism(q, y, y1, *a); ledge(q, y1 - 1.6, 1.6, 1.1, *a); ledge(q, y1 - 14, .7, .5, *a)
    q2 = inset(q, 1.5) or q; taper(q2, y1, scale(q2, .16), G + H * .975, *a, kind=GREEN if green else ROOF); t = scale(q2, .16); prism(t, G + H * .975, G + H, *a); mast(*centre(t), G + H, 14, .4)
    for v in inset(q, 1.8): b = rect(v[0] - 1.5, v[1] - 1.5, v[0] + 1.5, v[1] + 1.5); prism(b, y1, y1 + 5, *a, hard=False, s=1, kind=TRIM); taper(b, y1 + 5, scale(b, .1), y1 + 10, *a, kind=GREEN, s=1, hard=False)
    return G + H
def dome_tower(p, H, r):
    a = st(r, ["limestone", "white_deco", "granite"]); w = min(side(p)); y = G + H * .3; prism(p, G, y, *a); parapet(p, y, 1.4, *a, t=.6); q = inset(p, w * .16) or p; y1 = G + H * .78; prism(q, y, y1, *a); ledge(q, y1 - 2, 2, 1.3, *a); c = centre(q); R = min(side(q)) * .40
    d = ngon(*c, R, R, 16); prism(d, y1, y1 + H * .07, *a); yy = y1 + H * .07; ledge(d, yy - 1, 1, .8, *a); n = 6
    for i in range(n): f, g = i / n * 1.45, (i + 1) / n * 1.45; taper(ngon(*c, R * math.cos(f), R * math.cos(f), 16), yy + R * math.sin(f), ngon(*c, R * math.cos(g), R * math.cos(g), 16), yy + R * math.sin(g), *a, kind=GREEN, roof=None if i < n - 1 else ROOF)
    t = ngon(*c, 2.2, 2.2, 8); prism(t, yy + R * .98, yy + R + 7, *a, kind=TRIM); taper(t, yy + R + 7, scale(t, .05), yy + R + 14, *a, kind=GREEN); return yy + R + 14
def lens(p, H, r):
    """Two bows back to back."""
    a = st(r, ["blue_glass", "clear_glass", "ribbon", "green_glass"]); x, z = side(p); y = podium(p, r, a, 8); c = centre(p); L, W = max(x, z) * .46, min(x, z) * .40; n = 9; R = (L * L + W * W) / (2 * W); t0 = math.asin(L / R)
    u = [(R * math.sin(-t0 + 2 * t0 * i / n), R * math.cos(-t0 + 2 * t0 * i / n) - R + W) for i in range(n)] + [(R * math.sin(t0 - 2 * t0 * i / n), -(R * math.cos(t0 - 2 * t0 * i / n) - R + W)) for i in range(n)]
    q = [(c[0] + (e if x > z else f), c[1] + (f if x > z else e)) for e, f in u]; prism(q, y, G + H, *a); walls(q, G + H, G + H + 5, *a, kind=BLANK); parapet(q, G + H, 5, *a, t=.3); plant(scale(q, .8), G + H, r, a); lamp(c[0], G + H + 7, c[1]); return G + H + 5
def stacked(p, H, r):
    """Boxes pushed out of line."""
    a = st(r, GLASS + ["terracotta", "grid"]); b = bounds(p); w = min(side(p)); q = inset(p, w * .10) or p; y = G; n = r.choice((4, 5, 6)); h = H / n
    for i in range(n): k = clip_to(move(scale(q, 1 - .05 * i), r.uniform(-1, 1) * w * .09, r.uniform(-1, 1) * w * .09), p) or q; prism(k, y, y + h, *a); parapet(k, y + h, 1.2, *a); cap(k, y, *a, down=True, kind=DARK); y += h
    plant(k, y, r, a); corners(k, y, r); return y
def braced(p, H, r):
    """Dark tower inside great diagonal steel."""
    a = st(r, ["night_glass", "bronze", "silver_fins"]); q = inset(p, 3) or p; q = rect(*bounds(q)) if len(q) == 4 else q; y1 = G + H; taper(q, G, scale(q, .74), y1, *a); parapet(scale(q, .74), y1, 6, *a); c = (.10, .10, .10) if r.random() < .6 else (.42, .43, .44); q = ccw(q); n = max(int(H / (max(side(q)) * .9)), 2); cc = centre(q)
    at = lambda i, k: (lambda s: (cc[0] + (q[i % len(q)][0] - cc[0]) * s, G + H * k, cc[1] + (q[i % len(q)][1] - cc[1]) * s))(1.008 - .26 * k)
    for i in range(len(q)):
        bar(at(i, 0), at(i, 1), 1.8, 1.8, c, s=0)
        for j in range(n):
            bar(at(i, j / n), at(i + 1, (j + 1) / n), 1.2, 1.2, c, s=0); bar(at(i + 1, j / n), at(i, (j + 1) / n), 1.2, 1.2, c, s=0); bar(at(i, (j + 1) / n), at(i + 1, (j + 1) / n), 1.3, 1.3, c, s=0)
    for e in (.3, .7): t = scale(q, .74); b = bounds(t); mast(b[0] + (b[2] - b[0]) * e, cc[1], y1, H * .14, .8)
    return y1
def fins(p, H, r):
    a = st(r, ["silver_fins", "marble_fins", "terracotta"]); q = inset(p, 3) or p; prism(q, G, G + H * .93, *a); q2 = inset(q, 3) or q; prism(q2, G + H * .93, G + H * .97, *a, kind=DARK); crownfins(q, G + H * .93, H * .07, a, 3.4); corners(q, G + H, r); return G + H
def ziggurat(p, H, r):
    """Terraced flats with gardens."""
    a = st(r, ["balcony", "white_brick", "dark_brick", "terracotta"]); q = p; y = G; n = 6; H = min(H, 150); d = min(side(p)) * .055
    for i in range(n):
        y1 = y + H / n; prism(q, y, y1, *a); parapet(q, y1, 1.1, *a); m = bounds(q)
        for k in range(6): x, z = r.uniform(m[0], m[2]), r.uniform(m[1], m[3]); inside(q, x, z, .8) and not inside(q, x, z, d) and put("planter", x, y1, z, 0, r.uniform(.8, 1.5), c=(r.random(), 0, 0, 0))
        s = [d * r.choice((0, 1, 2)) for _ in q]; q2 = inset(q, s); y = y1
        if not q2 or min(side(q2)) < 10: break
        q = q2
    plant(q, y, r, a); return y
def round_slab(p, H, r):
    a = st(r, ["ribbon", "balcony", "clear_glass", "blue_glass"]); x, z = side(p); y = podium(p, r, a, 9); c = centre(p); L, W = max(x, z) * .43, min(x, z) * .30; q = []
    for i in range(9): t = -math.pi / 2 + math.pi * i / 8; q.append((L - W + W * math.cos(t), W * math.sin(t)))
    for i in range(9): t = math.pi / 2 + math.pi * i / 8; q.append((-(L - W) + W * math.cos(t), W * math.sin(t)))
    q = [(c[0] + (e if x > z else f), c[1] + (f if x > z else e)) for e, f in q]; prism(q, y, G + H, *a); parapet(q, G + H, 1.5, *a); plant(scale(q, .8), G + H, r, a); corners(q, G + H, r); return G + H
def hexneedle(p, H, r):
    a = st(r, ["clear_glass", "gold_glass", "silver_fins", "blue_glass"]); w = min(side(p)); c = centre(p); y = podium(p, r, a, 14); k = w * .42
    for f in (.5, .74, .9, 1.0): q = ngon(*c, k, k, 6, .26); prism(q, y, G + H * f, *a); parapet(q, G + H * f, 2.5, *a); y = G + H * f; k *= .74
    q = ngon(*c, k, k, 6, .26); taper(q, y, scale(q, .04), y + H * .13, *a, kind=METAL); lamp(c[0], y + H * .13 + 1, c[1]); return y
def wings(p, H, r):
    """Windowless stone giant with ribs: the telephone exchange."""
    a = (ID["bunker"], r.random(), r.random()); H = min(H, 170); q = inset(p, 5) or p; prism(q, G, G + H, *a); b = bounds(q)
    for f in (.2, .5, .8):
        for s in (0, 1): x = b[0] + (b[2] - b[0]) * f; z = b[1] if s == 0 else b[3]; k = rect(x - 4, z - 3, x + 4, z + 3); prism(k, G, G + H + 6, *a)
    plant(q, G + H, r, a); mast(*centre(q), G + H + 5, 30, .8); return G + H
def hotel(p, H, r):
    a = (ID["hotel"], r.random(), r.random()); H = min(H, 190); y = podium(p, r, a, 14); q = inset(p, min(side(p)) * .12) or p; prism(q, y, G + H, *a); parapet(q, G + H, 1.6, *a); ledge(q, G + H - 4, 1, .8, *a); plant(q, G + H, r, a); b = bounds(q)
    put("roofsign", (b[0] + b[2]) / 2, G + H + 2, b[3] - 1.5, 0, min((b[2] - b[0]) / 20, 1.6), c=(r.randrange(8), r.random(), 0, 0)); return G + H
def side_step(p, H, r):
    """Set back on one side only."""
    a = st(r, LATE + GLASS); b = bounds(p); q = p; y = G; w = b[2] - b[0]; left = r.random() < .5
    for i, f in enumerate((.36, .7, 1.0)):
        prism(q, y, G + H * f, *a); parapet(q, G + H * f, 1.4, *a); y = G + H * f; c = b[2] - w * .22 * (i + 1) if left else b[0] + w * .22 * (i + 1); n = clip(p, *( (1, 0, c) if left else (-1, 0, -c)))
        if i == 2 or not n: break
        q = n
    plant(q, y, r, a); corners(q, y, r); return y
def cross(p, H, r):
    """Red brick flats on a cross plan, standing free."""
    a = (ID["project"], r.random(), r.random()); H = min(H, 62); b = bounds(p); c = centre(p); L = min(b[2] - b[0], b[3] - b[1]) * .46; W = L * .36
    for q in (rect(c[0] - L, c[1] - W, c[0] + L, c[1] + W), rect(c[0] - W, c[1] - L, c[0] + W, c[1] - W), rect(c[0] - W, c[1] + W, c[0] + W, c[1] + L)): prism(q, G, G + H, *a); parapet(q, G + H, 1.0, *a)
    k = rect(c[0] - W * .6, c[1] - W * .6, c[0] + W * .6, c[1] + W * .6); prism(k, G + H, G + H + 5, *a, kind=BLANK); put("tank", c[0] + W * .9, G + H, c[1], 0, 1.1, c=(r.random(), 0, 0, 0)); return G + H
def gothic(p, H, r):
    """Office tower dressed as a cathedral: buttresses, pinnacles and a green steeple."""
    a = st(r, ["white_deco", "limestone"]); w = min(side(p)); y = G + H * .42; prism(p, G, y, *a); parapet(p, y, 2, *a); crownfins(p, y, 5, a, 6.0, .6); q = inset(p, w * .22) or p; y1 = G + H * .74; prism(q, y, y1, *a); crownfins(q, y1, 6, a, 5.0, .6); q = inset(q, 2.5) or q; y2 = G + H * .84; prism(q, y1, y2, *a); taper(q, y2, scale(q, .05), G + H, *a, kind=GREEN)
    for v in q: b = rect(v[0] - 1.2, v[1] - 1.2, v[0] + 1.2, v[1] + 1.2); prism(b, y1, y2 + 4, *a, kind=TRIM, hard=False); taper(b, y2 + 4, scale(b, .05), y2 + 12, *a, kind=GREEN, hard=False)
    lamp(*[centre(q)[0]], G + H + 1, centre(q)[1]); return G + H
OLD = [deco_steps, deco_crown, full_cake, pyramid, dome_tower, gothic, deco_steps, full_cake, deco_steps]
NEW = [slab, glass_box, octagon, obelisk, twisted, round_tower, twins, bundle, wedge, lens, stacked, braced, fins, round_slab, hexneedle, side_step, glass_box, slab]
MID = [hotel, ziggurat, wings, side_step, slab, full_cake, deco_steps, round_slab]
ALL = [deco_steps, deco_crown, full_cake, slab, glass_box, octagon, obelisk, twisted, round_tower, twins, bundle, wedge, pencil, pyramid, dome_tower, lens, stacked, braced, fins, ziggurat, round_slab, hexneedle, wings, hotel, side_step, cross, gothic]
