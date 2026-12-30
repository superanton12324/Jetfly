extends Node3D
## An airliner high up with its trail, and three paragliders that circle over the Alps.
const HIGH := 10600.0
const SPEED := 235.0
const GLIDERS := [Vector3(-900, 0, -7900), Vector3(-2700, 0, -8300), Vector3(1500, 0, -7600)]
var _liner := Node3D.new(); var _trail := MeshInstance3D.new(); var _tm := ShaderMaterial.new()
var _gone := 0.0; var _wait := 0.0
var _wings: Array[Node3D] = []; var _clock := 0.0

func build() -> void:
	var m := MeshInstance3D.new(); m.mesh = _liner_mesh()
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.86, 0.87, 0.89); white.roughness = 0.45; white.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = white; _liner.add_child(m)
	_trail.mesh = preload("res://ambient/plumes.gd").strip(48)
	_tm.shader = preload("res://ambient/contrail.gdshader"); _tm.set_shader_parameter("noise", VfxPool.noise())
	_trail.material_override = _tm; _trail.custom_aabb = AABB(Vector3(-900, -900, -100), Vector3(1800, 1800, 17700))
	_liner.add_child(_trail)
	for i in GLIDERS.size():
		var g := _glider([Color(0.85, 0.20, 0.12), Color(0.95, 0.72, 0.10), Color(0.12, 0.40, 0.75)][i])
		_wings.append(g); add_child(g)
	add_child(_liner)
	for n: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for n: Node3D in [_liner] + _wings: n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_liner.visible = false

func clear() -> void: _wait = 0.0; _liner.visible = false

func tick(dt: float, eye: Vector3, calm: bool, day: bool, clear_sky: bool) -> void:
	_clock = fposmod(_clock + dt, 3600.0)
	if not _liner.visible:
		_wait -= dt
		if _wait <= 0.0 and clear_sky: _start(eye)
	else:
		_gone += SPEED * dt
		_liner.position -= _liner.basis.z * SPEED * dt
		_tm.set_shader_parameter("travelled", fposmod(_gone, 90000.0))
		if not clear_sky or Vector2(_liner.position.x - eye.x, _liner.position.z - eye.z).length() > 52000.0:
			_liner.visible = false; _wait = randf_range(20, 70)
	for i in _wings.size():
		var c: Vector3 = GLIDERS[i]; var g := _wings[i]
		g.visible = calm and day and Vector2(c.x - eye.x, c.z - eye.z).length() < 4500.0
		if not g.visible: continue
		var r := 90.0 + 30.0 * i; var a := _clock * 9.5 / r + i * 2.0
		var p := c + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = maxf(World.height_at(c.x, c.z), World.height_at(p.x, p.z)) + 170.0 + 60.0 * sin(_clock * 0.03 + i)
		g.position = p
		g.basis = Basis(Vector3.UP, -a + PI) * Basis(Vector3.BACK, -0.32)

func _start(eye: Vector3) -> void:
	var a := randf() * TAU; var dir := Vector3(sin(a), 0, cos(a)); var side := Vector3(dir.z, 0, -dir.x)
	_gone = 0.0
	# Already under way, passing some kilometres to one side.
	_liner.position = Vector3(eye.x, HIGH, eye.z) - dir * randf_range(-6000, 26000) + side * randf_range(5000, 17000) * (1.0 if randf() < 0.5 else -1.0)
	_liner.basis = Basis.looking_at(dir)
	_liner.visible = true

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col := Color.WHITE) -> void:
	st.set_color(col); st.set_normal((b - a).cross(c - a).normalized())
	for p in [a, b, c]: st.add_vertex(p)

static func _liner_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := i * TAU / 8.0; var b := (i + 1) * TAU / 8.0
		var p := Vector3(cos(a), sin(a), 0) * 2.8; var q := Vector3(cos(b), sin(b), 0) * 2.8
		_tri(st, p + Vector3(0, 0, -24), q + Vector3(0, 0, -24), q + Vector3(0, 0, 18)); _tri(st, p + Vector3(0, 0, -24), q + Vector3(0, 0, 18), p + Vector3(0, 0, 18))
		_tri(st, p + Vector3(0, 0, -24), Vector3(0, -0.5, -31), q + Vector3(0, 0, -24)); _tri(st, p + Vector3(0, 0, 18), q + Vector3(0, 0, 18), Vector3(0, 1.5, 33))
	for s: float in [-1.0, 1.0]:
		_tri(st, Vector3(0, -1, -8), Vector3(30 * s, 1.5, 9), Vector3(0, -1, 5)); _tri(st, Vector3(30 * s, 1.5, 9), Vector3(30 * s, 1.5, 11.5), Vector3(0, -1, 5))
		_tri(st, Vector3(0, 1, 23), Vector3(10.5 * s, 2, 31), Vector3(0, 1, 30))
	_tri(st, Vector3(0, 2, 20), Vector3(0, 11, 31), Vector3(0, 2, 30))
	return st.commit()

## Canopy, lines and pilot; flies towards -z.
static func _glider(col: Color) -> Node3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 14:
		var a := (i - 7) / 7.0 * 1.05; var b := (i - 6) / 7.0 * 1.05
		var p := Vector3(sin(a) * 6.2, cos(a) * 5.6 + 1.4, 0); var q := Vector3(sin(b) * 6.2, cos(b) * 5.6 + 1.4, 0)
		var wa := 1.5 * sqrt(maxf(1.0 - pow(a / 1.12, 2.0), 0.1)); var wb := 1.5 * sqrt(maxf(1.0 - pow(b / 1.12, 2.0), 0.1))
		var c := col if i % 5 != 2 else Color(0.95, 0.95, 0.95)
		var f := Vector3(0, 0, -1); var up := p.normalized() * 0.25
		_tri(st, p + f * wa, q + f * wb, q + up, c); _tri(st, p + f * wa, q + up, p + up, c); _tri(st, p + up, q + up, q - f * wb, c); _tri(st, p + up, q - f * wb, p - f * wa, c)
		if i % 2 == 0:
			var g := Color(0.3, 0.3, 0.3)
			_tri(st, p, p + Vector3(0.05, 0, 0), Vector3(0.25 * signf(p.x), 0.9, 0), g)
	var dark := Color(0.12, 0.13, 0.16)
	for k in 6:
		var a := k * TAU / 6.0; var b := (k + 1) * TAU / 6.0
		var p := Vector3(cos(a) * 0.3, sin(a) * 0.3 + 0.3, 0.45); var q := Vector3(cos(b) * 0.3, sin(b) * 0.3 + 0.3, 0.45)
		_tri(st, p, q, Vector3(0, 0.1, -1.0), dark); _tri(st, p, q, Vector3(0, 1.1, 0.3), dark)
	var n := MeshInstance3D.new(); n.mesh = st.commit()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.7
	m.backlight_enabled = true; m.backlight = Color(0.25, 0.25, 0.25)
	n.material_override = m; n.scale = Vector3.ONE * 1.25
	var root := Node3D.new(); root.add_child(n)
	return root
