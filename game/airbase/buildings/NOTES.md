# Buildings of the air base
buildings.tscn (loaded by airbase.tscn) reads plan.json, places models/*.glb, adds boxes from models/meta.json as StaticBody3D in group "solid",
night floodlights, lights and reflection probes in the open hangars, and turns the radar. Ground is y = 40.05, my floors are 40.11.
Markers: HeroHangarJet (nose, local -Z, points to the door at -X) and HeroHangarCam, both in Hangar 4.

## How it is drawn
One material (building.gdshader) for everything except the tower cab glass. Two meshes per model: _main, and _detail (rails, frames, text)
which hides beyond about 700 m to 1 km, depending on Settings.quality. All of it is one draw call per mesh.
UV = metres. UV2.x = layer (+32 indoors), UV2.y = baked sky exposure, COLOR = tint, COLOR.a = baked lamp light.
Lamp light on the buildings is baked, so the real lights are only for jets, vehicles and the ground. Windows are ray-cast rooms.
Inner hangar walls stand 0.9 m inside the outer ones, because the reflection probe has to end between them.

## Rebuild
- Site plan: `python3 airbase/buildings/gen/make_plan.py`
- Models: `tools/gd blender -P airbase/buildings/gen/build.py -- [names]`, then `tools/gd import`
  (gen/lib.py = mesh kit and bake, parts.py = colours and shared parts, hangars.py, others.py). All models take under a minute.
- Textures: see the top of gen/textures.py (16 layers, 1K, BC7, about 46 MB of video memory in total).
- Pictures: `tools/gd run res://airbase/buildings/test/tour.tscn -- --views=front,hero,cab --hours=16.5,22 --sheet=shots/basebuildings`
  (views are listed in tour.gd; `--solid` prints collision checks).

## Weak spots
- The fuel tanks and shelters collide as boxes, slightly larger or smaller than the round shapes.
- Baked lamp light has one colour outdoors and one indoors.
- After day turns to night the hangar floors still mirror a blue day sky in the door: the probe refresh in buildings.gd (_refresh) does not work yet.
- GPU cost of the buildings alone has not been measured (run tools/gd perf on the tour with --mods=sky,terrain and sky,terrain,buildings).
