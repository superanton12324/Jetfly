extends Node
## Solid bodies for the few vehicles near a low flying jet. Vehicles are drawn by the GPU from its TIME; this node counts the same time and works out the same places.
const CELL := 128.0
const NEAR := 70.0
var clock := 0.0                 # equals the shaders' TIME: every drawn frame adds the same step
var path: PackedFloat32Array
var routes := {}                 # first texel -> [count, vehicles as [start, points per second, model]]
var cells := {}                  # cell -> {first texel -> [lowest, highest index] runs}
var bodies: Array[StaticBody3D] = []
var shapes := {}
var roll: float = ProjectSettings.get_setting("rendering/limits/time/time_rollover_secs", 3600.0)
var used := 0
var probe: SubViewport          # one pixel that shows the shaders' TIME
var asked := -1                 # frames until the pixel is read
var low := false
var behind := false
var since := 0.0
var last_error := 0.0

func setup(o: Dictionary, K) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	path = o.path
	for first: int in o.cars:
		var list := []; var count := 0
		for id: String in o.cars[first].types:
			var d: PackedFloat32Array = o.cars[first].types[id]
			if not shapes.has(id):
				var b: AABB = K.meshes(id)[0].get_aabb(); var s := BoxShape3D.new(); s.size = b.size; shapes[id] = s
			for i in range(0, d.size(), 16): count = int(d[i + 4]); list.append([d[i + 8], d[i + 1], id])
		routes[first] = [count, list]
		for i in count:
			var c := Vector2i(floori(path[(first + i) * 4] / CELL), floori(path[(first + i) * 4 + 2] / CELL))
			if not cells.has(c): cells[c] = {}
			var runs: Array = cells[c].get_or_add(first, [])
			if runs.is_empty() or runs[-1][1] < i - 1: runs.append([i, i])
			else: runs[-1][1] = i
	probe = SubViewport.new(); probe.size = Vector2i(1, 1); probe.disable_3d = true; probe.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var r := ColorRect.new(); r.size = Vector2(1, 1); r.material = ShaderMaterial.new(); r.material.shader = load("res://settlements/clock.gdshader")
	probe.add_child(r); add_child(probe)
	RenderingServer.frame_post_draw.connect(_drawn)
	for i in 8:
		var b := StaticBody3D.new(); b.add_to_group("solid"); b.collision_layer = 0; b.name = "Vehicle%d" % i
		b.add_child(CollisionShape3D.new()); add_child(b); bodies.append(b)

func _process(d: float) -> void:
	clock = fmod(clock + d, roll)
	# a long frame counts differently in the renderer: look again, and now and then while it matters
	since += d
	if asked < 0 and (d > 0.06 or behind or (low and since > 4.0)):
		behind = d > 0.06; since = 0.0; sync()

## Sets the clock from the picture. The answer comes some frames later, so the graphics card is never waited for.
func sync() -> void:
	probe.render_target_update_mode = SubViewport.UPDATE_ONCE; asked = 1

func _drawn() -> void:
	if asked != 1: return
	asked = 0
	var then := clock      # what this node believed when the pixel was drawn
	var rd := RenderingServer.get_rendering_device()
	var tex := RenderingServer.texture_get_rd_texture(probe.get_texture().get_rid())
	if rd == null or not tex.is_valid() or rd.texture_get_data_async(tex, 0, _answer.bind(then)) != OK: asked = -1

func _answer(b: PackedByteArray, then: float) -> void:
	asked = -1
	if b.size() < 4: return
	last_error = (b[0] * 256.0 + b[1] + b[2] / 256.0) / 16.0 - then
	clock = fmod(clock + last_error + roll, roll)

func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_drawn): RenderingServer.frame_post_draw.disconnect(_drawn)

func _pt(first: int, count: int, i: int) -> Vector3:
	var k := (first + posmod(i, count)) * 4
	return Vector3(path[k], path[k + 1], path[k + 2])

## Place and heading of a vehicle, the same sums as path.gdshaderinc.
func place(first: int, s: float) -> Transform3D:
	var count: int = routes[first][0]; var i := floori(s); var f := s - i
	var p0 := _pt(first, count, i); var p1 := _pt(first, count, i + 1); var p2 := _pt(first, count, i + 2)
	var a := (p0 + p1) * 0.5; var c := (p1 + p2) * 0.5
	var z := ((p1 - a).lerp(c - p1, f) + Vector3(1e-4, 0, 0)).normalized(); var x := z.cross(Vector3.UP).normalized()
	return Transform3D(Basis(x, x.cross(z), -z).orthonormalized(), a.lerp(p1, f).lerp(p1.lerp(c, f), f))

func at(first: int, v: Array, t: float) -> float: return fposmod(v[0] * routes[first][0] + t * v[1], routes[first][0])

func _physics_process(_d: float) -> void:
	var n := 0; var j: Node3D = Game.jet
	if is_instance_valid(j) and not get_tree().paused:
		var p := j.global_position
		var near_ground := p.y - World.height_at(p.x, p.z) < 45.0
		if near_ground and not low: sync()
		low = near_ground
		if near_ground:
			var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL)); var found := {}
			for x in range(-1, 2):
				for z in range(-1, 2):
					var here: Dictionary = cells.get(c + Vector2i(x, z), {})
					for first: int in here:
						for v: Array in routes[first][1]:
							var s := at(first, v, clock)
							for run: Array in here[first]:
								if s + 1.0 < run[0] or s + 1.0 >= run[1] + 1.0 or n >= bodies.size(): continue
								var t := place(first, s)
								if t.origin.distance_squared_to(p) > NEAR * NEAR or found.has(v): continue
								found[v] = true
								var b := bodies[n]; var shape: BoxShape3D = shapes[v[2]]
								if (b.get_child(0) as CollisionShape3D).shape != shape: b.get_child(0).shape = shape
								t.origin += t.basis.y * shape.size.y * 0.5
								b.global_transform = t; b.collision_layer = 1; n += 1
	for i in range(n, used): bodies[i].collision_layer = 0
	used = n
