# Writes plan.json. Run: python3 airbase/buildings/gen/make_plan.py
# center = [x, z] world. size = [x extent, height, z extent] in the building's own frame. yaw = Godot rotation.y in degrees.
# Every model has its main door on local -X; door_dir, door_side and door_at are already turned to world space.
import json
import math
import os

B = []


def b(name, model, x, z, size, yaw=0, note="", **k):
    a = math.radians(yaw)
    d = [round(-math.cos(a), 3), round(math.sin(a), 3)]
    if abs(d[0]) >= abs(d[1]):
        side = "-X" if d[0] < 0 else "+X"
    else:
        side = "-Z" if d[1] < 0 else "+Z"
    front = [round(x + d[0] * size[0] / 2, 1), round(z + d[1] * size[0] / 2, 1)]
    B.append(dict(name=name, model=model, center=[x, z], size=size, yaw=yaw,
                  door_dir=d, door_side=side, door_at=front, note=note, **k))


kinds = ["hangar_closed", "hangar_open", "hangar_half", "hangar_hero", "hangar_closed", "hangar_open", "hangar_closed"]
for i, z in enumerate([-252, -168, -84, 0, 84, 168, 252]):
    b("Hangar %d" % (i + 1), kinds[i], 791, z, [58, 17, 50], 0,
      "door plane x=762, clear door 40 x 11.5 m, plus an 8 m annex on the +Z side", number=i + 1, annex=8)
b("Transporthangar", "hangar_big", 805, 470, [86, 24, 92], 0, "arched roof, doors closed")
b("Kontroltårn", "tower", 800, -335, [18, 42, 18], 0, "entrance -X")
b("Operationsbygning", "ops", 812, -420, [22, 13, 84])
b("Brandstation", "fire", 794, 352, [32, 9, 54], 0, "6 bays towards the apron, 20 m clear pavement in front please")
for i, z in enumerate([-790, -880, -970, -1060]):
    b("Shelter N%d" % (i + 1), "shelter_open" if i == 1 else "shelter", 850, z, [40, 9.5, 27], 20, "taxi in from the door side", number=i + 1)
for i, z in enumerate([790, 880, 970, 1060]):
    b("Shelter S%d" % (i + 1), "shelter_open" if i == 0 else "shelter", 850, z, [40, 9.5, 27], -20, "taxi in from the door side", number=i + 5)
b("Stabsbygning", "hq", 985, -55, [20, 17, 72], 90)
b("Kantine", "canteen", 985, -165, [30, 6.5, 52], 90)
for i, z in enumerate([-290, -340, -390, -440]):
    b("Kaserne %d" % (i + 1), "barracks", 985, z, [14, 13, 66], 90, number=i + 1)
for i, (x, z, yaw) in enumerate([(935, 122, 90), (1035, 122, 90), (935, 205, -90), (1035, 205, -90)]):
    b("Lager %d" % (i + 1), "warehouse", x, z, [32, 10, 64], yaw, "truck docks on the door side", number=i + 1)
b("Autoværksted", "workshop", 985, 268, [22, 8, 84], -90, "roller doors")
b("Kraftværk", "power", 1300, 190, [44, 12, 60], 0, "own transformer yard on the +X half")
b("Vandtårn", "watertower", 1180, -330, [16, 38, 16])
b("Brændstofdepot", "fuel", 1245, 505, [120, 15, 120], 0,
  "own bund walls, pipes and truck loading rack on the door side; I pave inside the footprint")
b("Radarkuppel", "radome", 1400, -900, [18, 36, 18])
b("Rundsøgningsradar", "radar", 1290, -860, [14, 28, 14], 0, "rotating")
for i, x in enumerate([1220, 1300, 1380]):
    b("Ammunitionsbunker %d" % (i + 1), "bunker", x, 1000, [34, 7, 34], 90, "earth covered, size includes the earth", number=i + 1)
for i, x in enumerate([1220, 1300, 1380]):
    b("Ammunitionsbunker %d" % (i + 4), "bunker", x, 1120, [34, 7, 34], -90, "earth covered, size includes the earth", number=i + 4)
b("Portbygning", "gate", 1470, 60, [22, 7, 34], 180,
  "canopy across the gate road (z=60), booth on an island in the middle, lanes 5 m wide at z=54.5 and z=65.5, "
  "clear height 5 m; I make booth, canopy and barriers")
b("Glidebanehytte N", "navhut", -140, -1180, [4, 13, 6], 180, "glide slope hut and mast")
b("Glidebanehytte S", "navhut", -140, 1180, [4, 13, 6], 180, "glide slope hut and mast")

# West side: everything faces the west apron, doors on x = -760 (shelters: the lane at x = -611)
for i, z in enumerate([-480, -370, -260]):
    b("Transporthangar W%d" % (i + 1), "hangar_big", -803, z, [86, 24, 92], 180)
b("Operationsbygning W", "ops", -773, -150, [22, 13, 84], 180)
b("Brandstation W", "fire", -778, -60, [32, 9, 54], 180)
for i, z in enumerate([70, 154, 238]):
    b("Hangar %d" % (i + 8), ["hangar_closed", "hangar_open", "hangar_closed"][i], -791, z, [58, 17, 50], 180, number=i + 8)
for i, z in enumerate([320, 395]):
    b("Lager %d" % (i + 5), "warehouse", -776, z, [32, 10, 64], 180, number=i + 5)
b("Autoværksted W", "workshop", -771, 490, [22, 8, 84], 180)
for s in (-1, 1):
    for i, z in enumerate([790, 880, 970, 1060]):
        b("Shelter W%s%d" % ("N" if s < 0 else "S", i + 1), "shelter_open" if i == 1 and s < 0 else "shelter", -720, s * z, [40, 9.5, 27], 180 + s * 20, number=i + (9 if s < 0 else 13))
for i, z in enumerate([-660, -615, -570, -525]):
    b("Kaserne %d" % (i + 5), "barracks", 1165, z, [14, 13, 66], 90, number=i + 5)

roads = [
    dict(name="Hangarvej", points=[[880, -700], [880, 700]], width=9),
    dict(name="Østvej", points=[[1100, -700], [1100, 1060]], width=8),
    dict(name="Portvej", points=[[880, 60], [1500, 60]], width=10),
    dict(name="Nordvej", points=[[880, -500], [1214, -500]], width=7),
    dict(name="Kasernevej", points=[[880, -230], [1100, -230]], width=7),
    dict(name="Sydvej", points=[[880, 320], [1100, 320]], width=7),
    dict(name="Depotvej", points=[[1100, 505], [1185, 505]], width=8),
    dict(name="Lagergård", points=[[880, 163], [1100, 163]], width=30),
    dict(name="Radarvej", points=[[1100, -700], [1260, -835], [1400, -875]], width=5),
    dict(name="Ammovej", points=[[1100, 1060], [1420, 1060]], width=9),
]
out = dict(
    ground_y=40,
    notes="Ground at y=40 and flat. The building builder makes everything inside the footprints, plus steps and signs at doors. "
          "The ground builder owns roads, aprons, parking, fences, vehicles, flag poles and free-standing light masts. "
          "Roads are suggestions that fit the buildings.",
    buildings=B, suggested_roads=roads)
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "plan.json")
with open(path, "w") as f:
    json.dump(out, f, ensure_ascii=False, indent=1)


def bounds(q):
    a = math.radians(q["yaw"])
    sx, _, sz = q["size"]
    hx = (abs(math.cos(a)) * sx + abs(math.sin(a)) * sz) / 2
    hz = (abs(math.sin(a)) * sx + abs(math.cos(a)) * sz) / 2
    x, z = q["center"]
    return x - hx, x + hx, z - hz, z + hz + q.get("annex", 0)


for i, p in enumerate(B):
    a = bounds(p)
    for q in B[i + 1:]:
        c = bounds(q)
        if a[0] < c[1] and c[0] < a[1] and a[2] < c[3] and c[2] < a[3]:
            print("OVERLAP", p["name"], q["name"])
    for r in roads:
        w = r["width"] / 2
        hit = False
        for s, e in zip(r["points"], r["points"][1:]):
            for t in range(101):
                x = s[0] + (e[0] - s[0]) * t / 100
                z = s[1] + (e[1] - s[1]) * t / 100
                hit |= a[0] - w < x < a[1] + w and a[2] - w < z < a[3] + w
        if hit:
            print("ROAD", r["name"], "touches", p["name"])
print(len(B), "buildings")
