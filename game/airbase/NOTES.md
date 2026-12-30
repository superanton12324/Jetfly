# Air base ground
`airbase.tscn` + `airbase.gd` build everything at start from `data/layout.json`. Buildings come from `buildings/buildings.tscn` when it exists.

## Parts
- `ground.gdshader`: all paving on flat 40 m tiles at y = 40.05. Shape from a distance map (`paved`), painted lines from vector segments per 8 m cell
  (`cells`, `segs`), runway markings computed. Damp spots always, puddles with `g_wetness`.
- `lights.gdshader`: every lamp in one MultiMesh, never smaller than a pixel. Kinds are listed in `tools/layout.py`. PAPI compares the camera's real angle.
- `prop.gdshader`: one material for all models (vertex colour + baked occlusion, UV = roughness/metal, UV2.x = lamp or car paint).
- `cloth.gdshader` windsocks and flags (g_wind), `fence.gdshader` chain link.
- 13 floodlight masts are real SpotLight3D, on only at night. Traffic follows `routes` and stops for a jet nearby.

## Rebuild
1. Plan, lines, lamps, props: edit `tools/layout.py`, run it with Blender's python, then `tools/gd script res://airbase/tools/bake.gd`.
2. Models: `tools/gd blender -P airbase/tools/models.py`, `tools/gd blender -P airbase/tools/jet_parked.py` (from jet/jet_body.glb), then `tools/gd import`.
3. Tile textures: `tools/textures.py`, then bake.gd.
4. Look: `test/look.sh <tag> eye,final@21.5,pass@17@1`; cost: `tools/gd perf res://airbase/test/test.tscn -- --cost=eye,pass`.
5. `test/restart.tscn`: load time, mode switches, solids on runway, spawn and apron.

## Weak or left
- Night costs about 1 ms more than day (13 spots without shadows). Beacon, flashes and traffic were only seen in stills.
- Ladder rails stick out too far; figures and small models are simple. Parked jet has flat colours until jet/ has textures.
- Fence mesh is only posts from a distance; its wire close up, the numerals "18" and the shelter lanes were not looked at.

## Session 3
- Parked and taxiing jets use JetParked.shared_mesh() (JET_UP). Its materials get no terrain or cloud shadow. models/jet_parked.glb is only the stand-in.
- Floodlights: 200 m range, no highlight on dry paving. Night at the apron 1.8 ms (was 2.3-2.6), runway 0.85, day 0.5-0.7. Fewer puddles in dry weather, stronger approach lamps and PAPI by day.
- Open: parked jets are dark at night; the runway has little contrast from 1 km out by day; taxiing jets not looked at.
- Painted text is only numbers and letters. Danish road names in tools/layout.py are internal ids and never drawn.

## West side (runway 2)
- Runway 18R/36L at x -330, z -1200 to 1200, taxiway B at x -480, west apron x -762 to -540. Main runway is now 18L/36R. `flight/flight_model.gd _paved()` knows all of it; `ui/hud/hud.gd _landing()` guides to runway 2 when the jet is west of x -165 in free roam.
- Houses: `buildings/gen/make_plan.py`, then `build.py -- signs`. Paving, stands, lights, routes, four air-defence sites, running track, squads: `tools/layout.py`. New props (launcher, radar_truck, berm): `tools/models.py`.
- Parked Halberd, Mastiff and Hornbill: `tools/fleet_parked.gd` writes `models/*_parked.res`. Run it again when an aircraft model changes.
- Marching squads and runners: `_squads()` and `_march()` in `airbase.gd`, legs and arms in `march.gdshader`.
- Checked: courses 48 of 48, landings 360 of 360, restart leaves nothing solid on runway or spawn. Cost of the whole base 0.9 to 1.3 ms, east apron at night 2.4 ms.
