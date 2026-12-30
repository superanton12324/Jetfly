# landmarks/ (builder notes)
landmarks.tscn/.gd builds all places from placement.json at start-up; kit.gd = batching, collision, roads, cables, plumes.
placer.gd searches the maps; models come from gen/ (houses, big = bridges/dam/towers, craft = ships/planes/desert, rocks = arches/stacks, small).
places.json is public: id, name (English), region, pos, radius, gap {center, dir, width, height}; "clear" = circles [x, z, radius] without trees.
Names live in placer.gd; a new bake writes them to both json files.

Rebuild, in this order, when the maps change:
1. tools/gd script res://landmarks/bake.gd                      (16 s; placement.json, places.json)
2. tools/gd blender -P landmarks/gen/build.py -- fjord_bridge canyon_bridge viaduct dam stone_bridge covered_bridge
   (these six are cut to the ground; without names all models are built, about 1-2 min)
3. tools/gd import
4. tools/gd script res://landmarks/test/check.gd                (sweeps a 12 m ball through every opening; "blocked" must be 0)
Textures: gen/textures.py <folder>, then tools/gd run res://landmarks/gen/pack.tscn -- <folder>.
Pictures and cost: landmarks/test/tour.tscn, many views on one sheet, usage at the top of tour.gd.

Good to know
- The terrain's detail textures are NOT sRGB: never add source_color to det_a in rock.gdshader (arches turn black).
- Baked light in gen/kit.py needs the ground height under a model: set m.floor when the ground is not at y = 0.
- Night is asked from sky.sun_at(); the DirectionalLight is the moon at night.
- The dam's reservoir borrows the water module's lake material; without water it uses still.gdshader. Lake level 430 is fixed in _reservoir.
- Code uses `var x = ` without inferred types on purpose: many values come from JSON.

Weak
- Until vegetation reads "clear" in places.json, trees hide the alpine village, stone circle, covered bridge, lake cabins and steam vents.
- Ground under the outer sides of the canyon_bridge opening rises to within 5 m of the lowest paths; fly through the middle.
- arch_river stands alone on the valley floor. Villages have no gardens. Hedges and stone walls were not made.
- Moving boats, train and cabins have no collision. Mines have no lamp light.
- Session 3, last edits (beams turned outward, night windows/lamps/beam, softer wakes): see shots/landmarks_c1.png; cost near and far not measured (tour.tscn --cost).
- Lighthouse beam looked too solid at strength 0.5; set to 0.2 in beam.gdshader, not looked at since. Cargo hull shows a faint repeating pattern.
