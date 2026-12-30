extends Node3D
## Streams, ditches and wadis from World.land: narrow opaque ribbons, one mesh per square of 1 km, built on worker threads.
## Then the drains: headwalls at culverts, pipes at outfalls with running water and a silty plume.
const CELL := 1024.0
const REACH := 5200.0
var materials: Array[ShaderMaterial] = []
var _cells := {}        # Vector2i -> list of [stream, first, last]
var _streams: Array = []
var _task := -1
var _ready_meshes: Array = []
var _lock := Mutex.new()
var _keys: Array = []

func build(foam: Texture2D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://water/stream.gdshader")
	m.set_shader_parameter("foam_tex", foam)
	m.set_shader_parameter("reach", REACH)
	materials = [m]
	var land: Dictionary = World.land
	if Shot.args.has("fake_land"): land = JSON.parse_string(FileAccess.get_file_as_string("res://water/test/fake_land.json"))
	_streams = land.get("streams", [])
	for i in _streams.size():
		var p: Array = _streams[i].points
		if p.size() < 2: continue
		var a := 0
		var c := _cell(p[0])
		for k in range(1, p.size()):
			var n := _cell(p[k])
			if n != c or k == p.size() - 1:
				if not _cells.has(c): _cells[c] = []
				_cells[c].append([i, a, k])
				a = k; c = n
	_keys = _cells.keys()
	var d := preload("res://water/drains.gd").new()
	add_child(d)
	d.build(land, foam)
	materials.append_array(d.materials)

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_group_task_completion(_task)
	_task = -1

static func _cell(p: Array) -> Vector2i: return Vector2i(floori(float(p[0]) / CELL), floori(float(p[2]) / CELL))

## The work starts with the first frame: beside the loading of the other modules it once crashed the game at the start.
var _begun := false
func _process(_d: float) -> void:
	if not _begun:
		_begun = true
		if not _keys.is_empty(): _task = WorkerThreadPool.add_group_task(_build_cell, _keys.size(), 3, false, "streams")
		return
	_lock.lock()
	var got := _ready_meshes
	_ready_meshes = []
	_lock.unlock()
	for g in got:
		var m := ArrayMesh.new()
		var four := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g[1], [], {}, (four << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (four << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var n := MeshInstance3D.new()
		n.mesh = m
		n.material_override = materials[0]
		n.position = g[0]
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		n.visibility_range_end = REACH + CELL
		add_child(n)
	if _task >= 0 and WorkerThreadPool.is_group_task_completed(_task):
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
	elif _task < 0 and got.is_empty(): set_process(false)

func _build_cell(index: int) -> void:
	var key: Vector2i = _keys[index]
	var o := Vector3((key.x + 0.5) * CELL, 0, (key.y + 0.5) * CELL)
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var col := PackedColorArray(); var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array()
	for piece: Array in _cells[key]:
		var st: Dictionary = _streams[piece[0]]
		var p: Array = st.points
		var last := p.size() - 1
		var widths: Array = st.get("widths", [])
		var ditch := 1.0 if st.kind == "ditch" else 0.0
		var dry := 1.0 if st.kind == "wadi" else 0.0
		var run := 0.0
		for k in piece[1]: run += Vector2(p[k + 1][0] - p[k][0], p[k + 1][2] - p[k][2]).length()
		var mid := (int(piece[1]) + int(piece[2])) / 2
		var kind: Array = preload("res://water/water.gd").river_kind(p[mid][0], p[mid][2])
		var first := true; var before := Vector2.ZERO
		# Two steps per point: the ribbon must follow ground that is sampled every 8 m.
		for h in range(int(piece[1]) * 2, int(piece[2]) * 2 + 1):
			var i := h / 2
			var a: Array = p[maxi(i - 1, 0)]; var b: Array = p[mini(i + 1, last)]; var c: Array = p[i]
			if h & 1:
				a = p[i]; b = p[i + 1]
				c = [(a[0] + b[0]) * 0.5, (a[1] + b[1]) * 0.5, (a[2] + b[2]) * 0.5]
			var d := Vector2(b[0] - a[0], b[2] - a[2])
			var len_ := maxf(d.length(), 0.5)
			var fall := clampf((float(a[1]) - float(b[1])) / len_, 0.0, 2.0)
			d /= len_
			if not first: run += Vector2(c[0] - before.x, c[2] - before.y).length()
			before = Vector2(c[0], c[2])
			# A little wider than life, or brooks would vanish from the air.
			var w := maxf(float(widths[i] if i < widths.size() else st.width) * 0.6, 0.85)
			var side := w * 1.5 + 0.9       # water plus a wet margin
			var ends := 1.0 if h > 0 else 0.1       # springs start as a thread
			for q in 5:
				var s := q * 0.5 - 1.0
				var x: float = c[0] - d.y * s * side * ends; var z: float = c[2] + d.x * s * side * ends
				v.append(Vector3(x, maxf(c[1], World.height_at(x, z) + 0.10 + minf(fall, 1.0) * 0.9), z) - o)
				uv.append(Vector2(s * side, run))
				col.append(Color(fall * 0.5, dry, ditch, d.angle() / TAU + 0.5))
				var t: Color = kind[0]; var g: Color = kind[1]
				c0.append_array([t.r, t.g, t.b, w])
				c1.append_array([g.r, g.g, g.b, 0.0])
			if first: first = false
			else:
				var q0 := v.size() - 10
				for q in 4: ix.append_array([q0 + q, q0 + q + 1, q0 + q + 6, q0 + q, q0 + q + 6, q0 + q + 5])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix
	arr[Mesh.ARRAY_CUSTOM0] = c0; arr[Mesh.ARRAY_CUSTOM1] = c1
	_lock.lock()
	_ready_meshes.append([o, arr])
	_lock.unlock()
