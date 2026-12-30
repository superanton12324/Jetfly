extends Node3D
## A target is hit: a short flash, sparks and a small cloud. play(size): 1 for a round that strikes, 3 when the target falls.
## The node can be kept and played again; with auto_free it removes itself.
@export var auto_free := true
var _t := -1.0
var _smoke := VfxPool.new(24, "puff", VfxPool.book("puff"))
var _fire := VfxPool.new(4, "puff", VfxPool.book("explosion", {"upright": true, "baked_fade": true}))
var _sparks := VfxPool.new(70, "spark", {"stretch": 0.022})
var _light := OmniLight3D.new()

func _ready() -> void:
	_fire.material_override.render_priority = 1
	_sparks.material_override.render_priority = 2
	_light.omni_range = 40.0; _light.light_color = Color(1.0, 0.72, 0.42); _light.visible = false
	for n: Node3D in [_smoke, _fire, _sparks, _light]:
		n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(n)
	set_process(false)

func play(size := 1.0) -> void:
	_t = 0.0
	var p := global_position
	var dust: Color = preload("res://vfx/explosion.gd").ground_tint(p).lerp(Color(0.5, 0.48, 0.45), 0.4)
	for i in int(5 + 3 * size):
		var d := Vector3(randfn(0, 1), absf(randfn(0, 0.8)), randfn(0, 1)).normalized()
		dust.a = randf_range(0.35, 0.65)
		_smoke.emit(p + d * 0.6 * size, d * randf_range(3, 9) * size, Vector2(1.0, randf_range(3.5, 6.0)) * size, randf_range(1.2, 2.4), 1.9, dust, Color(0.7, 0, 0.05, 0.7))
	if size > 1.5:
		_fire.emit(p - Vector3.UP * size * 1.5, Vector3.ZERO, Vector2(8, 11) * size * 0.8, 2.6, 1.0, Color(0.2, 0.18, 0.16), Color(1.2, 1.0, 0, 0.3))
	for i in int(18 * size):
		var d := Vector3(randfn(0, 1), randfn(0.3, 1), randfn(0, 1)).normalized()
		_sparks.emit(p, d * randf_range(8, 32) * sqrt(size), Vector2(0.13, 0.03) * sqrt(size), randf_range(0.35, 1.1), 1.4, Color(8, 4.6, 1.8, 1), Color(1, 0, 0, 0))
	_light.visible = true
	_light.light_energy = 5.0 * size
	set_process(true)

func _process(dt: float) -> void:
	_t += dt
	for p: VfxPool in [_smoke, _fire, _sparks]: p.tick(dt)
	_light.light_energy *= exp(-dt * 9.0)
	_light.visible = _light.light_energy > 0.03
	if _t > 4.0:
		set_process(false)
		if auto_free: queue_free()
