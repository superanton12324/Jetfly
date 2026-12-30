"""Builds the wav files. Usage: python build.py [module ...] [name ...]   modules: engine fx world"""
import sys, importlib, time
from dsp import write

want = sys.argv[1:]
mods = ["engine", "fx", "world"]
names = [w for w in want if w not in mods]
for m in mods:
    if want and m not in want and not names:
        continue
    mod = importlib.import_module(m)
    for loop, fs in ((True, mod.LOOPS), (False, mod.SHOTS)):
        for f in fs:
            if names and f.__name__ not in names:
                continue
            t = time.time()
            # Dark or long sounds need no more than 32 kHz
            low = m == "world" or f.__name__.startswith("explosion") or f.__name__ in ("fire", "boom", "buffet", "cp_hum")
            write(f.__name__, f(), loop, rate=32000 if low else 48000)
            if time.time() - t > 4:
                print("   took %.1f s" % (time.time() - t))
