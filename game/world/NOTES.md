# World: state and what is left

Build: `python3.13 world/build.py fresh` (Blender's python, 3-6 min, stages cached in JET_CACHE; name a stage, e.g. `st3`, to redo it),
then `world/routes.py` (checks + routes.json) and `world/preview.py out.png [x z span px]`. Always run routes.py after build.py.

Left to do
- Look at the newest build in the game from low height: alps, fjord walls, volcano rim and side cones, dunes, badlands. Only one alpine view was judged so far, on an older build.
- Rock layers (`ledges` in build.py): check that they do not look like regular contour lines on snow slopes.
- Fjord walls: middle height along the route is about 720 m, the goal was 900-1300 m. Raise U for `fj` in stage1.
- Desert east coast (x about 15600): thin plain with a double cliff line. Soften.
- Two streams were added in maps/layout.json only: `east_river` and `mirror_river`. Steep parts (over 30 %) may need waterfall handling in the water shader.
- Tree density and biome borders have only been seen in the preview, not with the vegetation module.
