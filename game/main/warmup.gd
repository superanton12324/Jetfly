extends Node3D
## Draws one tiny stand-in for everything that first appears later in play, while the loading screen covers the view.
## Otherwise the Mac compiles the graphics program at that moment, which can freeze the game for seconds
## (measured 30 Dec 2026: up to 3.9 s at the first ring). playtest/hitch/hitch.tscn shows what is still missing here.
const EFFECTS := ["res://vfx/ring_burst.tscn", "res://vfx/target_hit.tscn"]
## Godot drops a compiled program with its last user, so every material and shader drawn here is kept.
static var kept: Array[Resource] = []
const PARTS := ["res://challenges/gun.gd", "res://challenges/guide.gd"]

## With a loading screen the stand-ins come a few at a time, so the window keeps answering while the graphics are compiled.
func run(world: Node, loading: Node = null) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Built hidden and asleep, only to read their meshes and materials
	var store := Node3D.new()
	store.visible = false
	store.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(store)
	for p: String in EFFECTS:
		store.add_child(load(p).instantiate())
	for p: String in PARTS:
		store.add_child(load(p).new())
	store.add_child(load("res://challenges/gun.gd").pip())
	for frame: Vector2 in [Vector2.ZERO, Vector2(20, 12)]:
		var ring: Node3D = load("res://challenges/ring.gd").new()
		store.add_child(ring)
		ring.setup(Vector3.ZERO, Vector3.FORWARD, 30.0, false, frame)
	# Combat school: the plywood targets and the fireworks
	load("res://school/junk.gd").put(store, "drone")
	store.add_child(load("res://school/fireworks.gd").new())
	# The aircraft of the fleet share their materials, so one stands in for all
	var plane := PlaneVisual.new()
	plane.id = "hornbill"
	plane.plain = true
	store.add_child(plane)
	# The forest is drawn without nodes: near plants and their shadows start when the jet comes low
	var forest: Node = world.nodes.get("vegetation")
	if forest:
		for shadow: bool in [false, true]:
			var plants := MultiMeshInstance3D.new()
			plants.multimesh = MultiMesh.new()
			plants.multimesh.transform_format = MultiMesh.TRANSFORM_3D
			plants.multimesh.use_custom_data = true
			plants.multimesh.mesh = forest._shadow_mesh if shadow else forest._mesh
			plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			store.add_child(plants)
	# The land has its own program for each mix of regions; without this every new region froze the flight
	var land: Node = world.nodes.get("terrain")
	if land:
		for m: Material in land._mats:
			var tile := MeshInstance3D.new()
			tile.mesh = land._meshes[0]
			tile.material_override = m
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			store.add_child(tile)
	var done := {}
	var box := Node3D.new()
	add_child(box)
	var cam := get_viewport().get_camera_3d()
	if loading:
		cam = Camera3D.new()
		add_child(cam)
		cam.global_position = Vector3(0, 3000, 0)
		cam.make_current()
		_place(box, cam)
	var all := world.find_children("*", "GeometryInstance3D", true, false)
	for i in all.size():
		var before := done.size()
		_stand_in(all[i], box, done)
		if loading and done.size() > before:
			await loading.part(float(i) / all.size(), str(all[i].get_path()))
	# The frosted glass behind the result card
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var glass := ColorRect.new()
	glass.size = Vector2(4, 4)
	glass.material = ShaderMaterial.new()
	(glass.material as ShaderMaterial).shader = load("res://ui/shared/glass.gdshader")
	kept.append(glass.material)
	kept.append((glass.material as ShaderMaterial).shader)
	layer.add_child(glass)
	for i in 5:
		if cam and is_instance_valid(cam): _place(box, cam)
		await get_tree().process_frame
	print_verbose("Warm-up drew %d stand-ins" % done.size())
	queue_free()

func _place(box: Node3D, cam: Camera3D) -> void:
	box.global_transform = Transform3D(cam.global_basis.scaled(Vector3.ONE * 0.0005), cam.global_position - cam.global_basis.z * 3.0)

## Same mesh, material and shadow setting as the original, once for each combination.
func _stand_in(n: GeometryInstance3D, box: Node3D, done: Dictionary) -> void:
	var mesh: Mesh
	var out: GeometryInstance3D
	if n is MeshInstance3D:
		mesh = n.mesh
		out = MeshInstance3D.new()
		out.mesh = mesh
	elif n is MultiMeshInstance3D and n.multimesh:
		mesh = n.multimesh.mesh
		var mm := MultiMesh.new()
		mm.transform_format = n.multimesh.transform_format
		mm.use_colors = n.multimesh.use_colors
		mm.use_custom_data = n.multimesh.use_custom_data
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		out = MultiMeshInstance3D.new()
		out.multimesh = mm
	if mesh == null:
		if out: out.free()
		return
	var key := "%s %d" % [out.get_class(), n.cast_shadow]
	for i in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = n.get_active_material(i)
		if m == null: m = mesh.surface_get_material(i)
		if m: kept.append(m)
		if m is ShaderMaterial and m.shader: kept.append(m.shader)
		var what: Variant = m.shader.get_rid() if m is ShaderMaterial and m.shader else m
		key += " %s/%d" % [what, RenderingServer.mesh_get_surface(mesh.get_rid(), i).format if mesh is ArrayMesh else 0]
		if n is MeshInstance3D and n.material_override == null: (out as MeshInstance3D).set_surface_override_material(i, m)
	if done.has(key):
		out.free()
		return
	done[key] = true
	out.material_override = n.material_override
	out.material_overlay = n.material_overlay
	out.cast_shadow = n.cast_shadow
	out.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	box.add_child(out)
