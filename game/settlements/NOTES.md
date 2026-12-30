# Settlements
Everything is placed once by a bake and saved in baked.bin; the game only turns it into MultiMeshes. After any change of world/maps/land.json or height.bin, and after changing placer, layout or roads: `tools/gd run res://settlements/bake.tscn` (3 s). An old bake is NOT detected at start (its key is stored, not compared).
- gen/ (Blender): houses.py, town.py (narrow wall-to-wall houses), props.py; `tools/gd blender -P settlements/gen/build.py`, then `tools/gd import`. Models in models/, collision boxes and far shape in models/meta/*.json.
- kit.gd: colours (order = index in the shader), materials. placer.gd: tools and styles per region (STYLE, HOMES, TREES). layout.gd: what stands on a lot, by use. roads.gd: bridges, lamps, signs, poles, wires, fences, pitches, bus stops, traffic routes. lines.gd: draws bridges, wires, traffic. settlements.gd: the scene.
- Models have their front at +x; lots face local -Z, layout.frame() turns them. Vehicles drive towards -z.
Distances (quality 2; x0.6 / 0.8 / 1 / 1.25 for quality 0-3)
- Detail mesh to 180 m, real model to 520 m, then unit shapes with shader windows (far.gdshader) to 11 km. Props: REACH in settlements.gd.
- Lights: glow sprites (negative size = window, only beyond 350 m), pool = lamp light on the ground.
- Night: LIT in settlements.gd = share of lit rooms by hour; room_light() in palette.gdshaderinc = colours and strength, ROOM_MEAN must stay its average.
- Traffic runs in the vertex shader along closed paths in a texture (path.gdshaderinc; w = visibility, 0 at route ends). traffic.gd gives vehicles within 70 m of a low jet a solid body: it repeats the shader's sums and reads the shader's TIME from one pixel, asynchronously. Change both together.
- Free end walls of rows: ends() in layout.gd, models end_* in gen/town.py.
- Garden trees borrow meshes, pictures and light of vegetation/ through tree_near / tree_card; if vegetation's plant.gdshader, impostor.gdshader or `_mats` change, make these two again.
- Collision: one StaticBody3D per km, group "solid", boxes only.
Traps
- Never divide by a view direction or normalise a zero vector in building.gdshaderinc: one bad pixel became a large black block through the temporal filter. The guards at the end of fragment() stay.
- Arrays in baked.bin are passed by reference: add_mm copies them. Without the copy every second mesh stood in the wrong place.
- Fences and hedges cost more than houses: few long pieces, short REACH, shadow only close by. Small cells (CELL 448) matter more for the cost than short distances.
Tests: test/crash.tscn (real jet into house, mast, pole, bridge, vehicles; traffic pictures), `--no=hedge,villa` leaves models out, test/check.tscn (start-up, collision, quality, restart, pause, menu), test/models.tscn (contact sheets), `--skip=instances,far,lights,patches,trees,solid,lines` switches parts off for measuring, test/v*.txt views for water/test/sheet.tscn.
Weak: wheels cut the verge at some bends and junctions (8 % of places, up to 1.5 m); no train; desert and canyon villages use few models.
