# Terrain: how it works now and what is left (session 4)
## Rules that vegetation must share (terrain.gdshader, block "What people do with the open land")
Names: st0 = slope (length of slope_tex), big / mid / fine = noise at 5300 / 211 / 37 m, lb = g_land_b, ba = g_biome_a (squared, sum 1), in_base = 1 inside the airfield fence.
- **Field**: `farm_s = (1-in_base) * smoothstep(.17,.10,st0) * smoothstep(.75,.55,aux.r) * smoothstep(-.22,-.05,big+.12) * smoothstep(.45,.75,ba.r) * smoothstep(.10,.04,lb.r)`. The last factor (no fields in towns) is new. Wetness here is aux.r alone; vegetation also counts lb.g.
- **Parcel**: `f = field_at(q)`, borders unchanged. `fh = field_hash(f.xy*91.7)`; if fh.x > .62 the field is cut in strips `sw = 48 + 24*floor(fh.y*4)` m wide across the rows, `i = floor(across/sw)`, and then `f.xy = field_hash(vec2(i, fh.y*311))`.
- **Crop** by f.x after that: < .13 pale barley, < .30 wheat, < .37 rape in flower, < .48 beet (green rows), < .60 ploughed, < .68 stubble, else pasture (f.y > .70 hay in rows).
- **Edge**, f.z = metres to the border: < 15 headland (rows turn along the edge); < 2.6 lane, a farm track where n2.r > .51, else grass balk with a ditch; < 6 hedge strip. Hedges stand where f.y > .4, with f from before the strips.
- **Paddocks** (`pad`) on slopes up to .55 use the same borders, with a fence line and no crop.
- **Forest**: `tree = smoothstep(.25,.62, aux.a + .35*mid*step(.02,aux.a) + .12*fine)`; floor near, crowns from 1.5 to 3 km.
## Speed: read this before you add anything
- The shader is slow through its length and its number of live values, not its texture reads. Code that never runs costs too.
- So `REGIONS` makes copies: terrain.gd gives each clipmap tile the smallest copy that knows its regions (`KINDS`, `_choose`); levels 4 and up get the FAR copy without close-up code. 18 copies; the first start after a change compiles for about 4.5 s more, later starts do not. A new region mix needs a line in KINDS, or it falls back to the slow full copy.
- Set shader values with `set_param()`, not on `_mat` alone.
- Never carry derivatives along: `SHARP` bias in `texture()`, `textureLod` with `foot` inside branches. One material per pixel, chosen by a dither that the upscaler blends.
- Compare: `tools/gd perf res://terrain/src/tour.tscn -- --views=F --ab=F` (variants, see tour.gd). Always end with the "again" column: if it differs, the Mac was busy.
## Left to do
- Timings of the 5 km view were noisy at the end (+0.5 to +1.0 ms over session 3); measure again on a quiet Mac.
- Storm and overcast are so dark at noon that wet ground and puddles can hardly be judged; night was not looked at.
- Junctions: a small ladder of centre dashes at one of them. Forest floor was only seen in shade.
- Volcano cone is plain from afar; sulphur is orange more than yellow. A green strip shows at some fjord waterlines.
- Seen once with all modules on, never with terrain alone: a washboard pattern across the river road near (-4480, 8740).
- Quality change rebuilds the meshes in GDScript; the hitch was not measured. One old crash in Apple's MetalFX, cause unknown.
- Wall projection after Terrain3D (MIT, see THIRD_PARTY.md). Textures: src/make_textures.py, then src/pack.gd.
