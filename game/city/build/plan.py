# Where everything in the city lies, in world metres (x east, z south). Shared by land.py (maps) and bake.py (city).
import numpy as np
LEVEL = 6.0                    # all city ground
AX0, AP, NA = -5612.0, 232.0, 9      # avenue centre lines on the island, pitch, number
SZ0, SP, NS = 10560.0, 80.0, 49      # cross street centre lines
AVE, STREET = 42.0, 22.0             # between the house fronts
ISLAND = [(-5460, 10470), (-3900, 10470), (-3760, 10560), (-3668, 10720), (-3668, 13440), (-3740, 13640), (-3900, 13900), (-4120, 14180), (-4330, 14390), (-4560, 14470),
          (-4800, 14450), (-5010, 14330), (-5200, 14120), (-5380, 13890), (-5560, 13660), (-5690, 13440), (-5700, 13300), (-5700, 10760), (-5630, 10590)]
# the low city on the east shore, and the flat strip north of the channel
EAST = [(-2950, 11160), (-1960, 11160), (-1860, 11700), (-1700, 12050), (-1350, 12450), (-1350, 13700), (-1100, 14250), (-2950, 14250)]
NORTH = [(-5400, 10030), (-3000, 10030), (-3000, 10180), (-5400, 10180)]
AIR = [(-3060, 14250), (-240, 14250), (-240, 14790), (-3060, 14790)]
RUNWAY = {"z": 14600.0, "x0": -2950.0, "x1": -350.0, "width": 45.0}
ISLET = (-5790.0, 14080.0, 105.0)
# all water of the city: everything here that is not island or islet becomes sea
CARVE = [(-6790, 10180), (-3080, 10180), (-2990, 10320), (-2950, 10560), (-2950, 14250), (-3060, 14250), (-3060, 14850), (-6480, 14850), (-6480, 11700), (-6790, 11000)]

def sdf(poly, X, Z):
    """Signed distance to a polygon in metres, negative inside."""
    p = np.array(poly, float); d = np.full(X.shape, 1e18); s = np.ones(X.shape)
    for i in range(len(p)):
        a, b = p[i], p[i - 1]; e = b - a; wx, wz = X - a[0], Z - a[1]
        t = np.clip((wx * e[0] + wz * e[1]) / (e @ e), 0, 1); d = np.minimum(d, (wx - e[0] * t) ** 2 + (wz - e[1] * t) ** 2)
        c1, c2, c3 = Z >= a[1], Z < b[1], e[0] * wz > e[1] * wx
        s = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -s, s)
    return s * np.sqrt(d)

def islet(X, Z): return np.hypot(X - ISLET[0], Z - ISLET[1]) - ISLET[2]

PARK = (-5127.0, 11051.0, -4241.0, 12549.0)      # x0 z0 x1 z1, inside the streets round it
LAKES = [("common_lake", -4470.0, 12060.0, 170.0, 130.0), ("common_basin", -4760.0, 11400.0, 230.0, 125.0)]
LAKE_LEVEL = 5.0
def loop(cx, cz, rx, rz, n=40, wob=0.12, seed=0):
    t = np.linspace(0, 2 * np.pi, n + 1); r = 1 + wob * np.sin(3 * t + seed) + .5 * wob * np.sin(5 * t + 2 * seed); return list(zip(cx + rx * r * np.cos(t), cz + rz * r * np.sin(t)))
_x0, _z0, _x1, _z1 = PARK
PATHS = [(3.0, loop(-4684, 11800, 372, 640, 60, .05, 1.0)), (1.6, loop(-4470, 12060, 196, 156)), (1.6, loop(-4760, 11400, 258, 150)),
         (1.6, [(_x0, 11760), (-5000, 11740), (-4860, 11690), (-4700, 11720), (-4520, 11680), (-4360, 11700), (_x1, 11680)]),
         (1.6, [(_x0, 12240), (-4990, 12210), (-4850, 12260), (-4720, 12200), (-4640, 12330), (-4460, 12300), (-4340, 12360), (_x1, 12320)]),
         (1.6, [(-4684, _z1), (-4690, 12420), (-4720, 12200), (-4680, 11960), (-4700, 11720), (-4600, 11560), (-4470, 11300), (-4500, 11180), (-4684, _z0)]),
         (1.6, [(_x0, 11200), (-5030, 11260), (-5010, 11480), (-5040, 11700), (-4990, 11900), (-5020, 12100), (-4990, 12210), (-5040, 12400), (_x0, 12480)]),
         (1.6, [(_x1, 11180), (-4350, 11240), (-4380, 11420), (-4340, 11560), (-4360, 11700), (-4300, 11900), (-4270, 12100), (-4340, 12360), (_x1, 12500)])]
def path_dist(X, Z, pts):
    d = np.full(X.shape, 1e9)
    for a, b in zip(pts, pts[1:]):
        ex, ez = b[0] - a[0], b[1] - a[1]; t = np.clip(((X - a[0]) * ex + (Z - a[1]) * ez) / max(ex * ex + ez * ez, 1e-9), 0, 1); d = np.minimum(d, np.hypot(X - a[0] - ex * t, Z - a[1] - ez * t))
    return d
def park_in(X, Z): return np.minimum.reduce([X - _x0, _x1 - X, Z - _z0, _z1 - Z])      # metres inside
def lake_r(X, Z, l):
    """1 on the shore of a park lake, less inside."""
    a = np.arctan2((Z - l[2]) / l[4], (X - l[1]) / l[3]); return np.hypot((X - l[1]) / l[3], (Z - l[2]) / l[4]) / (1 + .10 * np.sin(3 * a + 1) + .07 * np.sin(5 * a + 3) + .04 * np.sin(9 * a))
def noise(X, Z, size, seed):
    """Smooth value noise 0..1."""
    r = np.random.default_rng(seed).random((257, 257)); u, v = X / size, Z / size; i, j = np.floor(u).astype(int), np.floor(v).astype(int); fu, fv = u - i, v - j
    fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv); g = lambda a, b: r[np.mod(b, 257), np.mod(a, 257)]
    return (g(i, j) * (1 - fu) + g(i + 1, j) * fu) * (1 - fv) + (g(i, j + 1) * (1 - fu) + g(i + 1, j + 1) * fu) * fv
