# Which parts of the world maps differ from before the city: bounds in metres and how much lies outside the site.
import numpy as np, os
B = "world/base/city_before/"; S = 32768.0; SITE = (-7300, 500, 9600, 15800)
for n, p, t in (("height", "world/maps/", "<f4"), ("height_max", "world/maps/", "<f4"), ("water", "world/maps/", "<f4"), ("aux", "world/maps/", None), ("biome_a", "world/maps/", None), ("biome_b", "world/maps/", None), ("land_a", "world/maps/", None), ("land_b", "world/maps/", None), ("shore", "water/tex/", None), ("open", "water/tex/", None)):
    if not os.path.exists(B + n + ".bin"): print(n, "no backup"); continue
    a, b = open(B + n + ".bin", "rb").read(), open(p + n + ".bin", "rb").read()
    if n == "height_max": print(n, "bytes", len(a) == len(b), "different values", int((np.frombuffer(a, "<u1") != np.frombuffer(b, "<u1")).sum())); continue
    a, b = np.frombuffer(a, np.uint8), np.frombuffer(b, np.uint8)
    for r in ((4096,) if n in ("height", "land_a") else (2048,) if n not in ("open",) else (512,)):
        if len(a) % (r * r) == 0: break
    k = len(a) // (r * r); d = (a != b).reshape(r, r, k).any(2); z, x = np.nonzero(d); X, Z = (x + .5) / r * S - S / 2, (z + .5) / r * S - S / 2; o = (X < SITE[0]) | (X > SITE[1]) | (Z < SITE[2]) | (Z > SITE[3])
    print("%-8s %d x %d, %d bytes: %d points differ, x %.0f..%.0f z %.0f..%.0f, outside the site %d" % (n, r, r, k, len(x), X.min(), X.max(), Z.min(), Z.max(), o.sum()))
