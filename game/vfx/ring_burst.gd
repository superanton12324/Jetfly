extends Node3D
## Passing through a ring: a thin wave of light opens from it, and fine streaks fly ahead with the jet and fade.
## play(radius) or burst(color, radius). Removes itself when it is over.
var radius := 30.0
var _t := -1.0
var _wave := MeshInstance3D.new()
var _sparks := VfxPool.new(64, "spark", {"gravity": 0.6, "stretch": 0.030})

func _ready() -> void:
	var q := QuadMesh.new(); q.size = Vector2(2, 2)
	_wave.mesh = q
	var m := ShaderMaterial.new(); m.shader = load("res://vfx/shaders/wave.gdshader")
	_wave.material_override = m
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.visible = false
	for n: Node3D in [_wave, _sparks]:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
	set_process(false)

func play(r := 30.0) -> void:
	burst(Color(1.0, 0.80, 0.52), r)

func burst(color: Color, r := -1.0) -> void:
	if r > 0.0: radius = r
	_t = 0.0
	var x := global_transform.orthonormalized()
	var v := -x.basis.z * 200.0
	if is_instance_valid(Game.jet) and Game.jet.get("state"):
		var jv: Vector3 = Game.jet.state.velocity
		if jv.length() > 30.0: v = jv
	_wave.material_override.set_shader_parameter("tint", Vector3(color.r, color.g, color.b))
	_wave.visible = true
	for i in 56:
		var a := TAU * (i + randf() * 0.8) / 56.0
		var out := x.basis.x * cos(a) + x.basis.y * sin(a)
		var c := color.lerp(Color(1, 1, 1), randf() * 0.5) * 2.2; c.a = randf_range(0.4, 1.0)
		_sparks.emit(x.origin + out * radius * randf_range(0.86, 1.0), v * randf_range(1.0, 1.65) + out * randf_range(-2.0, 9.0), Vector2(0.20, 0.03), randf_range(0.7, 1.5), 1.5, c, Color(randf_range(0.5, 1.2), 0, 0, 0))
	set_process(true)

func _process(dt: float) -> void:
	_t += dt
	_sparks.tick(dt)
	var k := _t / 0.8
	_wave.visible = k < 1.0
	if _wave.visible:
		_wave.scale = Vector3.ONE * radius * (1.25 + 0.55 * (1.0 - pow(1.0 - k, 3.0)))
		_wave.material_override.set_shader_parameter("k", k)
	if _t > 1.8: queue_free()
