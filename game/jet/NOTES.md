# Jet: state and what is left

Works: `jet_visual.tscn` + `jet_visual.gd` (bind, state, set_cockpit_view, set_hud_visible, markers, rig, lamps), `jet_body.glb` (49 nodes, 158k triangles with gear; `LESS` in export.py sets the reduction per node).
`cockpit_displays.gd` draws the live panel (1152x512) and head-up symbols (768x768) from JetState; `cockpit_map.gdshader` is the moving map; `hud_glass.gdshader` puts the symbols at infinity.
`jet_parked.tscn` + `jet_parked.gd` + `jet_parked.glb`: one mesh, about 20k triangles, 5 surfaces, same textures. `JetParked.shared_mesh()` gives the mesh with materials for a MultiMesh.
`jet_materials.gd` hands out materials by slot name and picks up `textures/<fuselage|wings|parts|cockpit>_<albedo|orm|normal>.png` (4K, VRAM compressed, about 220 MB in all).

## Pipeline (Blender through tools/gd blender -P ...)
1. `build/model.py` -> `build/work/model.blend`. Sets: A fuselage, W wings/tail/doors, P engine/gear/stores, C cockpit/pilot. Rerun = rebake everything, the UVs change.
2. `build/bake.py -- <set> albedo,mr,normal 4096`, `pos,nrm 2048`, `ao 4096` -> `build/work/*.npy`. 20 to 150 s per pass.
3. `build/compose.py <set>` (Blender's python, seconds): paint tone, grime, wear, AO -> PNG. Then `build/import_settings.sh` once for new files.
4. `build/export.py` -> `jet_body.glb`; `build/parked.py` -> `jet_parked.glb`. Then `tools/gd import` (about 2.5 min when all maps changed).
Pictures: `build/shot.sh <name> --gear=0.5 --cockpit ...` (options at the top of `test/jet_test.gd`), `build/sheet.sh` tiles them.

## Left to do
- Not looked at: control surface directions, airbrakes, canopy opening, nozzle, steering, struts, night lamps and night cockpit, warnings on the head-up glass.
- GPU cost of the jet alone is not known: measurements on 29 Dec 18:00 were disturbed (see below). Parked jet is over 15k triangles.
- Fuel on the display is invented (JetState has none).

## 29 Dec, session 3
- "See-through" wings were paint, not rendering: painted flat magenta the flying jet has one colour (spread 0.5 of 255, also in a roll). The upper paint had two greys a factor 2 apart, which hid the outline against hills. `compose.py` now pulls them to one tone. Before and after: shots/jetmodel_seethrough_before_after.png.
- All display and head-up texts are English. Speed stays in km/h, height in m.
- `test/fly.tscn`: the real game with switches (paint, keys, scaler, interp, camera), `--trace=12` prints slow frames, `--ab=2` switches parts off one at a time.
- The 1 s hitch did not show in a 12 s trace of the full game, nor in the 40 s `--ab` run (worst frame 81 ms). Cause unknown. That same build ran at 70 ms GPU a frame and 3650 MB; no single part explains it.
