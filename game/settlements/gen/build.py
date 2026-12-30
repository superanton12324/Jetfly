# Builds the models:  tools/gd blender -P settlements/gen/build.py -- [names, or nothing for all]
# Writes models/<name>.glb and models/meta/<name>.json (collision boxes, far shapes). Then run tools/gd import.
import json, os, sys, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import houses, props, town
ALL = {**houses.ALL, **props.ALL_P, **town.ALL_T}
OUT = os.path.join(HERE, "..", "models")
names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if names and names[0] == "props":
    names = list(props.ALL_P)
bad = []
for n in names or ALL:
    try:
        d = ALL[n]().export(OUT)
        json.dump(d, open(os.path.join(OUT, "meta", n + ".json"), "w"))
    except Exception:
        bad.append(n); traceback.print_exc()
print("BAD", bad)
