# Builds the models: tools/gd blender -P airbase/buildings/gen/build.py -- [model names, or nothing for all]
# Writes models/<name>.glb and models/meta.json (collision boxes and more). Then run tools/gd import.
import json
import os
import sys
import time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hangars as h
import others as o
from parts import *

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "models")
PLAN = json.load(open(os.path.join(HERE, "..", "plan.json")))


def signs():
    """Numbers and names for all buildings in one mesh, in base coordinates."""
    m = Model("signs")
    big = {"hangar_closed", "hangar_open", "hangar_half", "hangar_hero"}
    for b in PLAN["buildings"]:
        n = b.get("number"); k = b["model"]
        if not n:
            continue
        a = math.radians(b["yaw"]); c = V((b["center"][0], 0, b["center"][1]))
        R = Matrix.Rotation(a, 3, "Y"); t = R @ Z; w = lambda x, y, z: c + R @ V((x, y, z))
        if k in big:
            m.text(str(n), w(-31.42, 11.72, -23.2), t, 1.05, F_WHITE); m.text("HANGAR %d" % n, w(-31.42, 11.75, 0), t, .95, F_WHITE)
            m.text(str(n), w(29.02, 8.2, 0), -t, 4.0, F_WHITE)
        elif k.startswith("shelter"):
            m.text("%02d" % n, w(-15.93, 6.72, 0), t, 1.25, F_WHITE)
        elif k == "barracks":
            m.text("BARRACKS %d" % n, w(-7.05, 3.7, -7.5), t, .7, F_DARK)
        elif k == "warehouse":
            m.text("STORES %d" % n, w(-16.05, 6.2, 26), t, 1.4, F_WHITE); m.text(str(n), w(16.05, 1.8, 24), -t, 2.4, F_WHITE)
        elif k == "bunker":
            m.text("A%d" % n, w(-11.66, 5.15, 2.9) if False else w(-10.55, 5.35, 0), t, .95, F_DARK)
    return m


ALL = {
    "hangar_closed": lambda: h.hangar("closed"), "hangar_open": lambda: h.hangar("open"), "hangar_half": lambda: h.hangar("half"),
    "hangar_hero": lambda: h.hangar("hero"), "hangar_big": h.hangar_big, "shelter": lambda: h.shelter(False), "shelter_open": lambda: h.shelter(True),
    "bunker": h.bunker, "tower": o.tower, "ops": o.ops, "canteen": o.canteen, "fire": o.fire, "warehouse": o.warehouse, "workshop": o.workshop,
    "hq": lambda: o.office("hq", 20, 72, 4, RBRICK, .5, "HEADQUARTERS", True),
    "barracks": lambda: o.office("barracks", 14, 66, 3, YBRICK, .8, "", False, True, pitch=3.6, size=(1.7, 1.6)),
    "power": o.power, "watertower": o.watertower, "fuel": o.fuel, "radome": o.radome, "radar": o.radar, "radar_dish": o.radar_dish,
    "gate": o.gate, "navhut": o.navhut, "signs": signs,
}
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
path = os.path.join(OUT, "meta.json")
for n in names or ALL:
    t = time.time()
    try:
        d = ALL[n]().export(OUT)
    except Exception:
        import traceback
        print("FAILED", n); traceback.print_exc(); continue
    meta = json.load(open(path)) if os.path.exists(path) else {}
    meta[n] = d
    json.dump(meta, open(path, "w"))
    print("  %.1f s" % (time.time() - t), flush=True)
