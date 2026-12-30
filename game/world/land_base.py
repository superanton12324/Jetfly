# What all parts of land.py share: maps, landmark circles, C helpers, lines.
import ctypes, json, os, subprocess
from geo import *

ROOT = os.path.dirname(os.path.abspath(__file__)); M = ROOT + "/maps"
CACHE = os.environ.get("JET_CACHE", "/private/tmp/claude-501/s/606012889289/scratchpad/agents/worldmap/cache"); os.makedirs(CACHE, exist_ok=True)
_lib = CACHE + "/land.dylib"
if not os.path.exists(_lib) or os.path.getmtime(_lib) < os.path.getmtime(ROOT + "/land.c"):
    subprocess.run(["clang", "-O3", "-ffast-math", "-shared", "-o", _lib, ROOT + "/land.c"], check=True)
C = ctypes.CDLL(_lib); C.route.restype = ctypes.c_int
ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
fl = ctypes.c_float

HB = np.fromfile(ROOT + "/base/height.bin", F).reshape(4096, 4096)          # ground from build.py
_n = ROOT + "/base/natural.bin"          # the same with gullies, ribs, talus and floodplains (land_shape.py): all planning uses it
H0 = np.fromfile(_n, F).reshape(4096, 4096) if os.path.exists(_n) else HB
WL = np.fromfile(M + "/water.bin", F).reshape(2048, 2048); WL4 = np.repeat(np.repeat(WL, 2, 0), 2, 1)
BIO = np.concatenate([np.fromfile(M + f"/biome_{k}.bin", np.uint8).reshape(2048, 2048, 4) for k in "ab"], -1)
AUX = np.fromfile(M + "/aux.bin", np.uint8).reshape(2048, 2048, 4)
LAY = json.load(open(M + "/layout.json")); PL = json.load(open(ROOT + "/../landmarks/placement.json")); SITES = PL["sites"]
REG = ["grass", "alpine", "desert", "canyon", "coast", "fjord", "volcanic", "autumn"]
CIRC = [(s["pos"][0], s["pos"][2], float(s["clear"])) for s in SITES.values() if s["clear"] > 0]
WET4 = WL4 > HB
ss1 = lambda a, b, x: float(ss(a, b, x))


def cellof(x, z, n): return int(np.clip((z + S / 2) / S * n, 0, n - 1)) * n + int(np.clip((x + S / 2) / S * n, 0, n - 1))
def xz(c, n): c = np.asarray(c); return np.stack([(c % n + .5) * S / n - S / 2, (c // n + .5) * S / n - S / 2], -1)
def near(a, x, z): n = a.shape[0]; return a[np.clip(((np.asarray(z) + S / 2) / S * n).astype(int), 0, n - 1), np.clip(((np.asarray(x) + S / 2) / S * n).astype(int), 0, n - 1)]
def region(x, z): return REG[int(np.argmax(near(BIO, x, z)))]
def fence(x, z): return np.maximum(np.abs(np.asarray(x) - 286) - 1205, np.abs(z) - 2319.)      # metres outside the airfield fence
def arc(p): return np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))])


def resample(p, step):
    s = arc(p); t = np.linspace(0, s[-1], max(2, int(round(s[-1] / step)) + 1)); return np.stack([np.interp(t, s, c) for c in p.T], 1)


def smooth(p, k):
    p = p.copy()
    for _ in range(k): p[1:-1] = (p[:-2] + 2 * p[1:-1] + p[2:]) / 4
    return p


def segs(p, a, b=None):
    """Rows x0 z0 x1 z1 v0 v1 for the C helpers; a = one value or one per point."""
    a = np.broadcast_to(a, len(p)); return np.column_stack([p[:-1, 0], p[:-1, 1], p[1:, 0], p[1:, 1], a[:-1], a[1:]]).astype(F)


class Lines:
    """Distance to the nearest line on a grid, minus nothing: D centre distance, W half width."""
    def __init__(s, n=4096, reach=64.): s.n = n; s.reach = reach; s.D = np.full((n, n), reach, F); s.W = np.zeros((n, n), F)
    def add(s, p, hw): q = segs(p, hw); C.lines(s.n, fl(S), ptr(q), len(q), fl(s.reach), ptr(s.D), ptr(s.W))
    def edge(s, x, z): return sample(s.D, x, z) - near(s.W, x, z)
