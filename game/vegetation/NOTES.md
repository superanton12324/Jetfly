# Vegetation
`vegetation.tscn` + `vegetation.gd`: trees, small plants, rocks, grass and crops, placed anew every frame on the GPU. No streaming, no chunks.
- `scatter.glsl`, three passes: trees (8 m cells), small plants and rocks (4 m: hedges, wood edges, orchards, reeds, scree, logs), ground cover and crops (0.9 m).
  It reads the terrain's noise and biome maps, terrain_fields.gdshaderinc and g_land_a/b. `finish.glsl` makes the draw commands. Run `tools/gd import` after changing either.
- Detail: mesh, light mesh, then a card with 8 x 8 baked views (`impostor.gdshader`), dithered. Trees thin out from 1600 to 3300 m (quality 2). Table `Q` in vegetation.gd.
- 38 kinds, 37 leaf layers. Order in build/models.py, scatter.glsl (constants, TONE, N), tree_query.gd (HARD) and the solid-layer limit in plant.gdshader must agree.
- `tree_query.gd`: `hit(pos, radius)` for crashes repeats ground_at and pick_tree on the CPU: change both together. Only the tree pass counts.
- Wind: `gust_at` in plants.gdshaderinc, a noise field that travels with the wind.

## Rebuild
1. `tools/gd blender -P vegetation/build/sprites.py -- <spr dir> [names]`   2. `tools/gd blender -P vegetation/build/models.py -- <spr dir> <out dir> bake=a,b,..` (12-13 kinds a job)
3. `tools/gd script res://vegetation/build/pack.gd -- <out dir>`. Existing spr/ and out/: /private/tmp/claude-501/s/606012889289/scratchpad/agents/vegetation/ (bak/ holds the old code; a reboot can clear it).

## Rules that are easy to break
- `farm_of`, `pad_of`, strips, headlands, tramlines and crop colours in scatter.glsl copy terrain.gdshader (see terrain/NOTES.md). If the painted fields change, change them here and in tree_query.gd.
- Ground cover carries the colour of the painted ground (`ground_colour`, `under`) and melts into it at the root and with distance. `picture()` holds the average colour of each leaf picture: update it after a new sprite.
- `_hash` in tree_query.gd counts in 32-bit vectors on purpose. In 64 bits it gives other fields than the GPU. Do not multiply a hash by a big number to get a new one.
- Settling tanks: `NO_GO` in tree_query.gd (six fixed places from water/drains.gd), also sent to the GPU, at most 8.

## Tests
`test/look.tscn` pictures, --query (CPU against GPU), --fly (hitches). `test/find.tscn` finds places by kind and prints view lines; `test/places.txt` and `test/s4.txt` are used with water/test/sheet.tscn.

## State, 30 Dec
Quality 2, 1600x900: 0.2-0.9 ms, 1.4 ms at a wood's edge and 1.2 in the autumn wood (1.1 and 0.6 before session 4). Single runs jump to 3-4 ms now and then; a second run did not. Textures and meshes 65 MB.
CPU and GPU agree on 97.7-100 % of the trees at 15 places; 40-160 us per hit().
Weak: rape shows dark gaps from above, the edge of the crop cover is visible at quality 1, poplars are a little thick, few crippled pines at the tree line, fjord woods hardly seen.
