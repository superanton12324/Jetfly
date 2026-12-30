extends Node3D
## One gate: a ring, or a rounded frame when half.x > 0. States: next, after (the one behind it), later, passed.
const RingShader := preload("res://challenges/ring.gdshader")
const HaloShader := preload("res://challenges/halo.gdshader")
const TUBE := 0.55
const NEXT := Color(1.0, 0.70, 0.34)       # warm amber
const AFTER := Color(0.70, 0.85, 1.0)      # pale sky blue
const LAST := Color(1.0, 0.86, 0.62)

static var _meshes := {}
static var _bursts := {}

var radius := 45.0
var half := Vector2.ZERO
var last := false
var _tube: ShaderMaterial
var _halo: ShaderMaterial
var _tween: Tween
var _glow := 0.0

func setup(pos: Vector3, dir: Vector3, r: float, is_last := false, frame := Vector2.ZERO) -> void:
	radius = r; last = is_last; half = frame
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	transform = Transform3D(Basis.looking_at(dir, up), pos)
	_tube = ShaderMaterial.new(); _tube.shader = RingShader
	_halo = ShaderMaterial.new(); _halo.shader = HaloShader
	_tube.set_shader_parameter("tube", TUBE)
	_tube.set_shader_parameter("width", clampf(r / 45.0, 0.6, 1.5))
	_add(tube_mesh(_outline(r, half), TUBE), _tube)
	if last and half == Vector2.ZERO:
		_add(tube_mesh(_outline(r * 1.09, half), TUBE), _tube)
	var q := QuadMesh.new()
	var size := r if half == Vector2.ZERO else maxf(half.x, half.y)
	q.size = Vector2(3.0, 3.0) * size
	if half != Vector2.ZERO:
		_halo.set_shader_parameter("box", half / size)
		q.size = Vector2.ONE * size * 3.0
	_add(q, _halo)
	_set_glow(0.0)
	visible = false

func _add(m: Mesh, mat: Material) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	i.extra_cull_margin = 60.0
	i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(i)

static func _outline(r: float, frame: Vector2) -> PackedVector3Array:
	var o := PackedVector3Array()
	if frame == Vector2.ZERO:
		for i in 128:
			o.append(Vector3(cos(i * TAU / 128.0), sin(i * TAU / 128.0), 0) * r)
		return o
	var c := minf(frame.x, frame.y) * 0.25
	for k in 4:
		var mid := Vector2((frame.x - c) * (1 if k == 0 or k == 3 else -1), (frame.y - c) * (1 if k < 2 else -1))
		for i in 9:
			var a := (k + i / 8.0) * PI * 0.5
			o.append(Vector3(mid.x + cos(a) * c, mid.y + sin(a) * c, 0))
	return o

## Round tube along a line. UV.x runs once along it. Also used for the figures in the aerobatics challenge.
static func tube_mesh(p: PackedVector3Array, r: float, closed := true) -> ArrayMesh:
	var key := hash([p, r, closed])
	if _meshes.has(key):
		return _meshes[key]
	const SIDES := 8
	var n := p.size()
	var rows := n + 1 if closed else n
	var vs := PackedVector3Array(); var ns := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var u := Vector3.ZERO
	for i in rows:
		var a := p[(i - 1 + n) % n] if closed else p[maxi(i - 1, 0)]
		var b := p[(i + 1) % n] if closed else p[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		if i == 0:
			u = t.cross(Vector3.FORWARD if absf(t.z) < 0.9 else Vector3.UP).normalized()
		u = (u - t * u.dot(t)).normalized()
		var v := t.cross(u)
		for k in SIDES:
			var d := u * cos(k * TAU / SIDES) + v * sin(k * TAU / SIDES)
			vs.append(p[i % n] + d * r); ns.append(d); uv.append(Vector2(float(i) / (rows - 1), float(k) / SIDES))
	for i in rows - 1:
		for k in SIDES:
			var a := i * SIDES + k; var b := i * SIDES + (k + 1) % SIDES
			ix.append_array([a, a + SIDES, b, b, a + SIDES, b + SIDES])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs; arr[Mesh.ARRAY_NORMAL] = ns; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[key] = m
	return m

func _set_glow(g: float) -> void:
	_glow = g
	_tube.set_shader_parameter("glow", g)
	_halo.set_shader_parameter("glow", g)

func _tint(c: Color) -> void:
	_tube.set_shader_parameter("tint", c)
	_halo.set_shader_parameter("tint", c)

func _to(g: float, time: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(_set_glow, _glow, g, time)

func show_next() -> void:
	visible = true
	_tint(LAST if last else NEXT)
	_to(1.0, 0.35)

func show_after() -> void:
	visible = true
	_tint(AFTER)
	_to(0.42, 0.5)

func show_later() -> void:
	visible = false

func passed() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_method(func(v: float): _tube.set_shader_parameter("pop", v); _halo.set_shader_parameter("pop", v), 0.0, 1.0, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_tween.tween_callback(hide)
	burst(get_parent(), global_transform, radius)

func missed() -> void:
	_tint(Color(0.9, 0.35, 0.25))
	_to(0.0, 0.8)
	_tween.tween_callback(hide)

## The effect module's burst, when it exists.
static func burst(parent: Node, x: Transform3D, r: float) -> void:
	for path in ["res://vfx/ring_burst.tscn", "res://fx/ring_burst.tscn"]:
		if not _bursts.has(path):
			_bursts[path] = load(path) if ResourceLoader.exists(path) else null
		if _bursts[path]:
			var b: Node3D = _bursts[path].instantiate()
			parent.add_child(b)
			b.global_transform = x
			if b.has_method("play"):
				b.play(r)
			elif "radius" in b:
				b.set("radius", r)
			b.create_tween().tween_callback(b.queue_free).set_delay(4.0)      # dies with b, a timer would outlive it
			return
