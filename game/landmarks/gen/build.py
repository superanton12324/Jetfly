# Builds the models:  tools/gd blender -P landmarks/gen/build.py -- [names, or nothing for all]
# Writes models/<name>.glb and models/meta/<name>.json (collision boxes, wires, lamp points). Then run tools/gd import.
import json
import os
import sys
import time
import traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import houses
import big
import craft
import rocks
import small

ALL = {**houses.ALL, **big.ALL, **craft.ALL, **small.ALL, **rocks.ALL}
OUT = os.path.join(HERE, "..", "models")
os.makedirs(os.path.join(OUT, "meta"), exist_ok=True)
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for n in names or ALL:
    t = time.time()
    try:
        d = ALL[n]().export(OUT)
        json.dump(d, open(os.path.join(OUT, "meta", n + ".json"), "w"))
        print("  %.1f s" % (time.time() - t), flush=True)
    except Exception:
        print("FAILED", n); traceback.print_exc()
