# Low buildings. Each takes a convex plot, the closed sides (a set of "NSEW": neighbours stand there) and a random generator.
import math
from kit import *
from styles import ID
from towers import side, inside, plant, podium, mast, lamp, st, clip_to
G = LEVEL
DIRS = {"E": (1, 0), "W": (-1, 0), "S": (0, 1), "N": (0, -1)}
def blank(p, closed):
    p = ccw(p); out = []
    for i in range(len(p)):
        a, b = p[i], p[(i + 1) % len(p)]; ex, ez = b[0] - a[0], b[1] - a[1]; l = math.hypot(ex, ez) or 1
        if any((ez * DIRS[d][0] - ex * DIRS[d][1]) / l > .9 for d in closed): out.append(i)
    return tuple(out)
def shed_top(p, y, r, a):
    """Stair head, chimneys and small things on a house roof."""
    b = bounds(p); w, d = b[2] - b[0], b[3] - b[1]; x = r.uniform(b[0] + 2, b[2] - 5) if w > 8 else b[0] + 2; z = r.uniform(b[1] + 2, b[3] - 6) if d > 9 else b[1] + 2; q = clip_to(rect(x, z, x + 2.6, z + 4), p)
    if q: prism(q, y, y + 2.7, *a, kind=BLANK, hard=False, s=1)
    for i in range(r.randrange(1, 5)): x, z = r.uniform(b[0] + 1, b[2] - 1), r.uniform(b[1] + 1, b[3] - 1); inside(p, x, z, 1) and put(r.choice(("ac", "vent", "vent")), x, y, z, 0, r.uniform(.4, .8), c=(r.random(), 0, 0, 0))
    for i in range(r.randrange(1, 4)):      # chimneys stand at the walls between two houses
        x = r.choice((b[0] + .7, b[2] - .7)); z = r.uniform(b[1] + 2, b[3] - 2); q = rect(x - .45, z - .8, x + .45, z + .8)
        if inside(p, x, z, .5): prism(q, y, y + r.uniform(1.6, 3.0), *a, kind=BLANK, hard=False, s=1)
    if r.random() < .55:      # a skylight
        x, z = r.uniform(b[0] + 1.5, max(b[2] - 3.5, b[0] + 1.6)), r.uniform(b[1] + 1.5, max(b[3] - 4.5, b[1] + 1.6)); q = clip_to(rect(x, z, x + 1.8, z + 3), p)
        if len(q) == 4: prism(q, y, y + .55, *a, kind=TRIM, roof=DARK, hard=False, s=1)
    if r.random() < .16:      # somebody has a garden up here
        for i in range(r.randrange(2, 6)): x, z = r.uniform(b[0] + 1.5, b[2] - 1.5), r.uniform(b[1] + 1.5, b[3] - 1.5); inside(p, x, z, 1.2) and put("planter", x, y, z, r.choice((0, 1.57)), r.uniform(.6, 1.1), c=(r.random(), 0, 0, 0))
face = [None]      # the side of the street for a row of houses
def front(closed, prefer="SNEW"): return face[0] if face[0] and face[0] not in closed else next((d for d in prefer if d not in closed), "S")
def at_front(p, d):
    """Middle of the side facing d, its length, and the yaw that turns a model's +z outward."""
    b = bounds(p); cx, cz = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2
    return {"S": (cx, b[3], b[2] - b[0], 0.0), "N": (cx, b[1], b[2] - b[0], math.pi), "E": (b[2], cz, b[3] - b[1], math.pi / 2), "W": (b[0], cz, b[3] - b[1], -math.pi / 2)}[d]
def along(p, d, u):
    x, z, l, yaw = at_front(p, d); return (x + u * math.cos(yaw), z - u * math.sin(yaw), yaw)
last = [None]
def house(p, closed, r, names, fl, cornice=1.0, parap=.9):
    s = ID[r.choice(names)]; from_ = __import__("styles").S[s]["b"]; a = (s, r.random(), r.random()); H = fl * from_[1] + 1.2; b = bounds(p); d = b[3] - b[1]
    if face[0] in ("N", "S") and "W" in closed and "E" in closed and d > 13 and b[2] - b[0] < 14 and len(p) == 4:      # the back of a row house is narrower and often lower
        k = d * r.uniform(.56, .74); side_ = r.random() < .5; w = (b[2] - b[0]) * r.uniform(.40, .64); lo = G + H - r.choice((0, 0, 1, 1, 2)) * from_[1]; s0 = face[0] == "S"
        z0, z1 = (b[1], b[3] - k) if s0 else (b[1] + k, b[3]); x0 = b[0] if side_ else b[2] - w; w_ = clip_to(rect(x0, z0, x0 + w, z1), p); p = clip(p, 0, -1, -z1) if s0 else clip(p, 0, 1, z0)
        if w_: prism(w_, G, lo, *a, blank=blank(w_, "W" if side_ else "E")); parapet(w_, lo, .5, *a)
    prism(p, G, G + H, *a, blank=blank(p, closed)); parapet(p, G + H, parap, *a); last[0] = p
    if cornice: ledge(p, G + H - .5, 1.1, .55 * cornice, *a)
    return a, G + H

def tenement(p, c, r):
    a, y = house(p, c, r, ["red_brick", "brown_brick", "yellow_brick", "red_brick", "white_brick"], r.choice((5, 5, 6, 6, 7))); p = last[0]; shed_top(p, y, r, a); d = front(c); x, z, l, yaw = at_front(p, d)
    if r.random() < .75 and l > 6: put("escape", *(lambda q: (q[0], G + 4.4, q[1], q[2]))(along(p, d, r.uniform(-l * .2, l * .2))), 1, (y - G - 5) / 13.0, 1, c=(r.random(), 0, 0, 0))
    if r.random() < .30: b = bounds(p); put("tank", (b[0] + b[2]) / 2, y, (b[1] + b[3]) / 2, r.random() * 3, r.uniform(.8, 1.1), c=(r.random(), 0, 0, 0))
    if r.random() < .5: q = along(p, d, 0); put("awning", q[0], G + 2.9, q[1], q[2], min(l / 6, 2.2), 1, 1, c=(r.random(), 0, 0, 0))
def brownstone(p, c, r):
    a, y = house(p, c, r, ["brownstone", "brownstone", "red_brick"], r.choice((4, 4, 5)), 1.1); p = last[0]; shed_top(p, y, r, a); d = front(c); x, z, l, yaw = at_front(p, d); q = along(p, d, l * .22); put("stoop", q[0], G, q[1], q[2], 1, c=(r.random(), 0, 0, 0))
def terrace(p, c, r):
    """Low row house with a bay window."""
    a, y = house(p, c, r, ["red_brick", "white_brick", "brown_brick", "yellow_brick"], r.choice((2, 3, 3)), .8); p = last[0]; d = front(c); x, z, l, yaw = at_front(p, d); F = Frame((x, 0, z), yaw); w = min(l * .26, 1.8); q = [tuple(F((u, 0, v))[[0, 2]]) for u, v in ((-l * .2 - w, -.1), (-l * .2 - w * .6, 1.1), (-l * .2 + w * .6, 1.1), (-l * .2 + w, -.1))]
    prism(q, G, y - 1, *a, hard=False, s=1); q = along(p, d, l * .25); put("stoop", q[0], G, q[1], q[2], .8, .6, .8, c=(r.random(), 0, 0, 0)); shed_top(p, y, r, a)
def corner_flat(p, c, r):
    a, y = house(p, c, r, ["yellow_brick", "red_brick", "buff", "limestone", "brown_brick"], r.randrange(8, 13), 1.3, 1.2); ledge(p, G + 8, .6, .4, *a); ledge(p, y - 8, .5, .35, *a); plant(p, y, r, a); b = bounds(p); put("tank", b[0] + (b[2] - b[0]) * r.uniform(.3, .7), y, b[1] + (b[3] - b[1]) * r.uniform(.3, .7), r.random() * 3, r.uniform(1, 1.35), c=(r.random(), 0, 0, 0))
def court_flat(p, c, r):
    """Large block of flats round a light court."""
    s = ID[r.choice(["buff", "limestone", "red_brick", "yellow_brick", "brown_brick"])]; a = (s, r.random(), r.random()); H = r.randrange(11, 17) * 3.4; b = bounds(p); w, d = b[2] - b[0], b[3] - b[1]; bl = blank(p, c); prism(p, G, G + 8, *a, blank=bl); t = min(max(w * .3, 9), 17)
    for q in (clip(p, 1, 0, b[0] + t), clip(p, -1, 0, -(b[2] - t)), clip_to(rect(b[0] + t, b[1], b[2] - t, b[1] + d * .52), p)):
        if q: prism(q, G + 8, G + H, *a, blank=blank(q, c)); parapet(q, G + H, 1.2, *a); ledge(q, G + H - 1, 1.1, .6, *a)
    q = clip_to(rect(b[0] + t, b[1] + 3, b[2] - t, b[1] + d * .3), p)
    if q: prism(q, G + H, G + H + 6, *a, kind=BLANK); put("tank", (b[0] + b[2]) / 2, G + H + 6, b[1] + d * .16, 0, 1.3, c=(r.random(), 0, 0, 0))
def loft(p, c, r):
    a, y = house(p, c, r, ["cast_iron", "cast_iron", "warehouse", "buff"], r.randrange(5, 9), 1.8, 1.0); ledge(p, G + 4.9, .5, .4, *a); shed_top(p, y, r, a); b = bounds(p)
    if r.random() < .6: put("tank", r.uniform(b[0] + 5, b[2] - 5) if b[2] - b[0] > 11 else (b[0] + b[2]) / 2, y, (b[1] + b[3]) / 2, r.random() * 3, 1.15, c=(r.random(), 0, 0, 0))
    d = front(c); x, z, l, yaw = at_front(p, d); r.random() < .4 and put("escape", *(lambda q: (q[0], G + 5.2, q[1], q[2]))(along(p, d, 0)), 1.1, (y - G - 6) / 13.0, 1, c=(r.random(), 0, 0, 0))
def warehouse(p, c, r):
    a, y = house(p, c, r, ["warehouse", "warehouse", "factory", "dark_brick"], r.randrange(3, 8), .5, 1.0); ledge(p, G + 5, .3, 1.6, *a, kind=METAL); plant(p, y, r, a); b = bounds(p)
    if r.random() < .5: put("tank", b[0] + 7, y, b[1] + 7, 0, 1.3, c=(r.random(), 0, 0, 0))
    if r.random() < .5: put("billboard", (b[0] + b[2]) / 2, y, (b[1] + b[3]) / 2, r.choice((0, 1.57)), 1.2, c=(r.randrange(8), r.random(), 0, 0))
def sawtooth(p, c, r):
    a = (ID["factory"], r.random(), r.random()); b = bounds(p); H = r.uniform(7, 10); prism(p, G, G + H, *a, blank=blank(p, c)); n = max(int((b[2] - b[0]) / 9), 1); w = (b[2] - b[0]) / n
    for i in range(n):
        q = clip_to(rect(b[0] + w * i, b[1] + .4, b[0] + w * (i + 1), b[3] - .4), p)
        if len(q) == 4 and is_rect(q): m = bounds(q); y = G + H; h = 3.6; e = (m[2] - m[0]) * .3; l = math.hypot(m[2] - m[0] - e, h); quad([(m[0], y, m[1]), (m[0], y, m[3]), (m[0] + e, y + h, m[3]), (m[0] + e, y + h, m[1])], (-.77, .64, 0), [(0, 0), (m[3] - m[1], 0), (m[3] - m[1], 4), (0, 4)], (m[3] - m[1], 4), col(ID["factory"], a[1], a[2], DARK), 0); quad([(m[0] + e, y + h, m[1]), (m[0] + e, y + h, m[3]), (m[2], y, m[3]), (m[2], y, m[1])], (h / l, (m[2] - m[0] - e) / l, 0), [(0, 0), (m[3] - m[1], 0), (m[3] - m[1], l), (0, l)], (m[3] - m[1], l), col(*a, METAL), 0); [triangle([(m[0], y, z), (m[0] + e, y + h, z), (m[2], y, z)], (0, 0, s), [(0, 0), (e, h), (w, 0)], (w, h), col(*a, BLANK), 0) for z, s in ((m[1], -1), (m[3], 1))]
    if r.random() < .6: chimney(b[0] + 5, b[3] - 5, r.uniform(26, 44))
def chimney(x, z, h, rad=1.7, c=None):
    tube(Frame((x, G, z)), 0, 0, 0, h, rad, rad * .68, c or (.24, .085, .055), CONCRETE, 12, s=0, hard=True); tube(Frame((x, G, z)), 0, 0, h - 1.2, h, rad * .86, rad * .86, (.12, .11, .10), CONCRETE, 12, s=1); h > 38 and lamp(x, G + h + 1, z)
def deck(p, c, r):
    """Car park with open floors."""
    a = (ID["ribbon"], r.random(), r.random()); n = r.randrange(4, 8); q = inset(p, .6) or p; core = inset(p, min(side(p)) * .3)
    for i in range(n): y = G + 3.2 * i; walls(p, y, y + 1.15, *a, kind=BLANK); cap(p, y + 1.15 if i == n - 1 else y + .3, *a); cap(p, y, *a, down=True, kind=DARK); walls(inset(p, 3) or p, y + 1.15, y + 3.2, *a, kind=DARK) if i < n - 1 else None
    y = G + 3.2 * (n - 1) + 1.15; solid(p, G, y); parapet(p, y, .01, *a); b = bounds(p); put("carpark", (b[0] + b[2]) / 2, y - .02, (b[1] + b[3]) / 2, 0, 1, c=(r.random(), 0, 0, 0))
    if core: k = clip_to(rect(b[0] + 1, b[1] + 1, b[0] + 6, b[1] + 6), p); k and prism(k, y, y + 4, *a, kind=BLANK)
def shops(p, c, r):
    """One floor of shops under a hoarding."""
    a = (ID[r.choice(["white_brick", "red_brick", "yellow_brick"])], r.random(), r.random()); H = r.choice((5.2, 5.6, 9)); prism(p, G, G + H, *a, blank=blank(p, c)); parapet(p, G + H, 1.4, *a); b = bounds(p); r.random() < .55 and put("billboard", (b[0] + b[2]) / 2, G + H, (b[1] + b[3]) / 2, r.choice((0, 1.57, 3.14)), 1, c=(r.randrange(8), r.random(), 0, 0)); shed_top(p, G + H, r, a); d = front(c); l = at_front(p, d)[2]
    for i in range(int(l / 7)): q = along(p, d, -l / 2 + 7 * (i + .5)); put("awning", q[0], G + 2.9, q[1], q[2], 1.05, 1, 1, c=(r.random(), 0, 0, 0))
def church(p, c, r):
    a = (ID["church"], r.random(), r.random()); b = bounds(p); w, d = b[2] - b[0], b[3] - b[1]; q = inset(p, 2) or p; b = bounds(q); lx = (b[2] - b[0]) >= (b[3] - b[1]); W = min(b[2] - b[0], b[3] - b[1]) * .5; cx, cz = (b[0] + b[2]) / 2, (b[1] + b[3]) / 2; L = max(b[2] - b[0], b[3] - b[1]); F = Frame((cx, 0, cz), 0 if lx else math.pi / 2); P = lambda u, v: tuple(F((u, 0, v))[[0, 2]]); R = lambda u0, v0, u1, v1: [P(u0, v0), P(u1, v0), P(u1, v1), P(u0, v1)]
    h, rise = W * .95, W * .75; nave = R(-L / 2 + W * .3, -W / 2, L / 2, W / 2); prism(nave, G, G + h, *a, roof=None); prism(R(-L / 2 + W * .4, -W * .8, L / 2 - 4, W * .8), G, G + h * .5, *a); gable(F, -L / 2 + W * .3, L / 2, W / 2 + .4, G + h, rise, a); T = R(-L / 2, -W * .26, -L / 2 + W * .52, W * .26); y = G + h * 1.75; prism(T, G, y, *a); parapet(T, y, 1.2, *a); taper(T, y, scale(T, .03), y + W * 1.6, *a, kind=GREEN if r.random() < .5 else ROOF)
    for v in T: k = rect(v[0] - .7, v[1] - .7, v[0] + .7, v[1] + .7); prism(k, y, y + 3, *a, kind=TRIM, hard=False, s=1); taper(k, y + 3, scale(k, .05), y + 7, *a, kind=TRIM, hard=False, s=1)
def gable(F, u0, u1, v, y, rise, a, kind=ROOF):
    A = lambda u, h, w: tuple(F((u, h, w))); l = math.hypot(v, rise)
    for s in (-1, 1): n = F.m @ np.array((0, v / l, s * rise / l)); quad([A(u0, y, s * v), A(u1, y, s * v), A(u1, y + rise, 0), A(u0, y + rise, 0)], tuple(n), [(0, 0), (u1 - u0, 0), (u1 - u0, l), (0, l)], (u1 - u0, l), col(*a, kind), 0)
    for u, s in ((u0, -1), (u1, 1)): n = F.m @ np.array((s, 0, 0)); triangle([A(u, y, -v), A(u, y, v), A(u, y + rise, 0)], tuple(n), [(0, 0), (2 * v, 0), (v, rise)], (2 * v, rise), col(*a, BLANK), 0)
    hulls.append([A(u, h, w) for u in (u0, u1) for h, w in ((y, -v), (y, v), (y + rise, 0))])
def school(p, c, r):
    a, y = house(inset(p, 3) or p, "", r, ["red_brick", "yellow_brick"], 4, 1.2, 1.2); q = inset(p, 3) or p; b = bounds(q); k = rect((b[0] + b[2]) / 2 - 6, b[1] - 1, (b[0] + b[2]) / 2 + 6, b[3] + 1); prism(k, G, y + 4, *a); parapet(k, y + 4, 1.2, *a); plant(q, y, r, a)
def columns(F, u0, u1, v, h, n, c=(.55, .50, .40)):
    for i in range(n): u = u0 + (u1 - u0) * i / max(n - 1, 1); tube(F, u, v, 1.4, h, .75, .62, c, STONE, 10, s=1, top=False); box(F, u - .95, h, v - .95, u + .95, h + .5, v + .95, c, STONE, s=1)
def temple(p, c, r, dome=False):
    a = (ID["civic"], r.random(), r.random()); q = inset(p, 4) or p; d = front(c); x, z, l, yaw = at_front(q, d); b = bounds(q); h = 13.5 if not dome else 19; prism(q, G, G + h, *a); parapet(q, G + h, 1.6, *a); ledge(q, G + h - 1.4, 1.4, 1.0, *a); F = Frame((x, G, z), yaw); w = min(l * .42, 20); columns(F, -w, w, 3.0, h - 3, int(w / 2) + 2); box(F, -w - 1.6, h - 2.5, -.2, w + 1.6, h + .5, 4.4, (.55, .50, .40), STONE, s=0); A = (ID["civic"], a[1], a[2]); g = Frame((x, 0, z), yaw + math.pi / 2); box(F, -w - 2, 0, 0, w + 2, 1.4, 5.5, (.5, .46, .38), STONE, s=0); box(F, -w - 2, 0, 5.5, w + 2, .7, 8, (.5, .46, .38), STONE, s=0)
    P = [F((-w - 1.6, h + .5, v)) for v in (4.4, 0)] + [F((w + 1.6, h + .5, v)) for v in (0, 4.4)]; t = [F((0, h + 5, v)) for v in (4.4, 0)]; n = F.m @ np.array((0, 0, 1.)); triangle([tuple(P[0]), tuple(P[3]), tuple(t[0])], tuple(n), [(0, 0), (2 * w, 0), (w, 4.5)], (2 * w, 4.5), col(*a, TRIM), 0)
    for i, s in ((0, -1), (2, 1)): m = F.m @ np.array((s * .24, .97, 0)); e = (P[0], P[1]) if s < 0 else (P[3], P[2]); quad([tuple(e[0]), tuple(e[1]), tuple(t[1]), tuple(t[0])], tuple(m), [(0, 0), (4, 0), (4, w), (0, w)], (4, w), col(*a, GREEN), 0)
    if dome: cx, cz = centre(q); R = min(b[2] - b[0], b[3] - b[1]) * .27; k = ngon(cx, cz, R, R, 20); prism(k, G + h, G + h + 11, *a); ledge(k, G + h + 10, 1, .9, *a); [taper(ngon(cx, cz, R * math.cos(i / 6 * 1.5), R * math.cos(i / 6 * 1.5), 20), G + h + 11 + R * 1.1 * math.sin(i / 6 * 1.5), ngon(cx, cz, R * math.cos((i + 1) / 6 * 1.5), R * math.cos((i + 1) / 6 * 1.5), 20), G + h + 11 + R * 1.1 * math.sin((i + 1) / 6 * 1.5), *a, kind=GREEN, roof=None) for i in range(6)]; tube(Frame((cx, G + h + 11 + R * 1.1, cz)), 0, 0, -1, 6, 1.6, 1.4, (.5, .46, .38), STONE, s=0); tube(Frame((cx, G + h + 17 + R * 1.1, cz)), 0, 0, 0, 7, 1.5, .1, (.62, .42, .12), PAINT, s=0)
    elif r.random() < .5: q2 = inset(q, 5); q2 and plant(q2, G + h, r, a)
def courthouse(p, c, r): temple(p, c, r, True)
def theatre(p, c, r):
    a = (ID[r.choice(["white_deco", "terracotta", "buff"])], r.random(), r.random()); b = bounds(p); prism(p, G, G + 15, *a, blank=blank(p, c)); parapet(p, G + 15, 1.5, *a); q = clip_to(rect(b[0] + (b[2] - b[0]) * .2, b[1] + 1, b[2] - (b[2] - b[0]) * .2, b[1] + (b[3] - b[1]) * .45), p); q and prism(q, G + 15, G + 26, *a, kind=BLANK); d = front(c); k = along(p, d, 0); put("marquee", k[0], G + 4.6, k[1], k[2], min(at_front(p, d)[2] / 16, 1.6), 1, 1, c=(r.randrange(8), r.random(), 0, 0))
def firehouse(p, c, r):
    a, y = house(p, c, r, ["red_brick"], 3, 1.2, 1.3); b = bounds(p); q = clip_to(rect(b[0] + 1, b[1] + 1, b[0] + 5, b[1] + 5), p); q and prism(q, y, y + 9, *a); shed_top(p, y, r, a)
def vault(p, c, r):
    """Market hall under a round roof."""
    a = (ID["warehouse"], r.random(), r.random()); b = bounds(p); H = 8; prism(p, G, G + H, *a, roof=None, blank=blank(p, c)); lx = b[2] - b[0] > b[3] - b[1]; F = Frame(((b[0] + b[2]) / 2, 0, (b[1] + b[3]) / 2), 0 if lx else math.pi / 2); L, W = max(side(p)) / 2, min(side(p)) / 2; n = 10; Y = lambda t: (G + H + W * .55 * math.sin(t), -W * math.cos(t))
    if len(p) != 4: cap(p, G + H, *a); return
    for i in range(n):
        t, u = math.pi * i / n, math.pi * (i + 1) / n; (y0, v0), (y1, v1) = Y(t), Y(u); m = (t + u) / 2; e = np.array((0, math.sin(m), -.55 * math.cos(m))); e /= np.linalg.norm(e); quad([tuple(F((-L, y0, v0))), tuple(F((L, y0, v0))), tuple(F((L, y1, v1))), tuple(F((-L, y1, v1)))], tuple(F.m @ e), [(0, i * 3), (2 * L, i * 3), (2 * L, i * 3 + 3), (0, i * 3 + 3)], (2 * L, 30), col(*a, DARK if 4 <= i <= 5 else METAL), 0)
        for s in (-1, 1): triangle([tuple(F((s * L, G + H, 0))), tuple(F((s * L, y0, v0))), tuple(F((s * L, y1, v1)))], tuple(F.m @ np.array((s, 0, 0.))), [(W, 0), (W + v0, y0 - G - H), (W + v1, y1 - G - H)], (2 * W, W * .55), col(*a, DARK), 0)
    q = scale(p, .7); solids.append(((b[0] + b[2]) / 2, G + H + W * .2, (b[1] + b[3]) / 2, *(lambda k: (k[2] - k[0], W * .4, k[3] - k[1]))(bounds(q)), 0.)); heights.append((q, G + H + W * .45, G))
def power(p, c, r):
    a = (ID["warehouse"], r.random(), r.random()); q = inset(p, 3) or p; b = bounds(q); m = clip(q, 0, 1, b[1] + (b[3] - b[1]) * .55); prism(m, G, G + 34, *a); parapet(m, G + 34, 1.5, *a); k = clip(q, 0, -1, -(b[1] + (b[3] - b[1]) * .55)); prism(k, G, G + 21, *a); parapet(k, G + 21, 1.3, *a); n = 4
    for i in range(n): F = Frame((b[0] + (b[2] - b[0]) * (i + .5) / n, G + 34, b[1] + (b[3] - b[1]) * .27)); tube(F, 0, 0, 0, 52, 3.4, 2.7, (.50, .47, .42), CONCRETE, 14, s=0, hard=True); tube(F, 0, 0, 49, 52, 2.9, 2.9, (.45, .05, .03), PAINT, 14, s=0); lamp(F.o[0], G + 87, F.o[2]); steam.append((F.o[0], G + 86, F.o[2], 5.0))
steam = []
def gasholder(p, c, r):
    b = bounds(p); R = min(side(p)) * .42; cx, cz = centre(p); F = Frame((cx, G, cz)); h = r.uniform(12, 20); tube(F, 0, 0, 0, h, R, R, (.20, .26, .25), STEEL, 28, s=0); solids.append((cx, G + h / 2, cz, R * 1.7, h, R * 1.7, 0)); heights.append((ngon(cx, cz, R, R, 14), G + h, G)); n = 14
    for i in range(n): x, z = (R + 1.2) * math.cos(2 * math.pi * i / n), (R + 1.2) * math.sin(2 * math.pi * i / n); X, Z = (R + 1.2) * math.cos(2 * math.pi * (i + 1) / n), (R + 1.2) * math.sin(2 * math.pi * (i + 1) / n); bar(F((x, 0, z)), F((x, 26, z)), .7, .7, (.28, .10, .06), s=0); [bar(F((x, y, z)), F((X, y, Z)), .5, .5, (.28, .10, .06), s=1) for y in (9, 17.5, 26)]
def infill(p, c, r):
    a, y = house(p, c, r, ["balcony", "dark_brick", "terracotta", "grid"], r.randrange(7, 13), 0, 1.1); q = inset(p, 2.6); q and prism(q, y, y + 3.4, *a); shed_top(p, y, r, a)
def sixties(p, c, r):
    a, y = house(p, c, r, ["white_brick", "ribbon", "white_brick"], r.randrange(13, 20), 0, 1.2); q = inset(p, min(side(p)) * .12); q and (prism(q, y, y + 6.4, *a), parapet(q, y + 6.4, 1, *a)); plant(q or p, y + (6.4 if q else 0), r, a)
def synagogue(p, c, r):
    a, y = house(p, c, r, ["yellow_brick", "terracotta"], 3, 1.2, 1.6); cx, cz = centre(p); R = min(side(p)) * .3; [taper(ngon(cx, cz, R * math.cos(i / 5 * 1.5), R * math.cos(i / 5 * 1.5), 16), y + R * math.sin(i / 5 * 1.5), ngon(cx, cz, R * math.cos((i + 1) / 5 * 1.5), R * math.cos((i + 1) / 5 * 1.5), 16), y + R * math.sin((i + 1) / 5 * 1.5), *a, kind=GREEN, roof=None) for i in range(5)]
def yard(p, c, r):
    """Tin workshop with a yard full of things."""
    a = (ID["shed"], r.random(), r.random()); b = bounds(p); q = clip(p, 1, 0, b[0] + (b[2] - b[0]) * .6); H = r.uniform(5, 8); prism(q, G, G + H, *a); parapet(q, G + H, .3, *a); [put("container", r.uniform(b[0] + (b[2] - b[0]) * .68, b[2] - 3), G, r.uniform(b[1] + 4, b[3] - 4), r.choice((0, 1.57)), 1, c=(r.random(), 0, 0, 0)) for i in range(3)]
def carlot(p, c, r): b = bounds(p); put("carpark", (b[0] + b[2]) / 2, G + .1, (b[1] + b[3]) / 2, 0, 1, c=(r.random(), 0, 0, 0)); r.random() < .5 and put("billboard", (b[0] + b[2]) / 2, G, b[1] + 1, 0, 1.2, c=(r.randrange(8), r.random(), 0, 0))
def hospital(p, c, r):
    a = (ID[r.choice(["ribbon", "white_brick"])], r.random(), r.random()); q = inset(p, 2) or p; prism(q, G, G + 16, *a); parapet(q, G + 16, 1, *a); b = bounds(q); w = b[2] - b[0]; H = r.uniform(45, 70); k = clip_to(rect(b[0] + w * .1, b[1] + 4, b[0] + w * .62, b[3] - 4), q); k and (prism(k, G + 16, G + H, *a), parapet(k, G + H, 1.4, *a)); m = centre(k or q); put("helipad", m[0], G + H + .4, m[1], 0, 1); pads.append((m[0], G + H, m[1]))
pads = []
ROW = [tenement, tenement, tenement, brownstone, brownstone, tenement, infill]
LOW = [tenement, brownstone, terrace, corner_flat, court_flat, loft, warehouse, sawtooth, deck, shops, church, school, temple, courthouse, theatre, firehouse, vault, power, gasholder, infill, sixties, synagogue, yard, carlot, hospital]
