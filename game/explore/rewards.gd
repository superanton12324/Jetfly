extends Node3D
## What the player has earned, put to use: paint on the jet, coloured smoke, horn, confetti.
## The jet's own materials are shared with the parked jets, so this only sets overrides on the player's meshes.
const Catalog := preload("res://explore/catalog.gd")
const Save := preload("res://explore/save.gd")
const Secrets := preload("res://explore/secrets.gd")
const SCHEMES := {&"livery_airmail": 1, &"livery_glacier": 2, &"livery_harlequin": 3, &"livery_tea": 4, &"livery_breakfast": 5, &"livery_lantern": 6, &"livery_dandelion": 7, &"livery_turnip": 8}
const SMOKE := {&"smoke_white": Color(0.93, 0.94, 0.95), &"smoke_red": Color(0.62, 0.13, 0.07), &"smoke_blue": Color(0.30, 0.55, 0.80), &"smoke_sand": Color(0.86, 0.55, 0.45), &"smoke_gold": Color(0.90, 0.62, 0.10), &"smoke_glow": Color(0.20, 0.95, 0.80), &"smoke_teal": Color(0.05, 0.42, 0.45), &"smoke_pink": Color(0.95, 0.25, 0.55)}
const LIFE := 26.0

var smoking := false
var _trail: VfxRibbon
var _trail_of: StringName
var _confetti: GPUParticles3D
static var _mats := {}
var ring_mesh: Mesh               # both from secrets.gd
var ring_mat: Material
var _rings: Array[Dictionary] = []
var _next := 0.0
var _party := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_confetti = GPUParticles3D.new()
	var p := ParticleProcessMaterial.new()
	p.direction = Vector3(0, 1, 0.5); p.spread = 48.0      # upwards: the ground stays in view; p.initial_velocity_min = 5.0; p.initial_velocity_max = 26.0; p.gravity = Vector3(0, 0, 5)      # local: it stays with the jet for a moment, then falls behind
	p.damping_min = 5.0; p.damping_max = 11.0; p.scale_min = 0.6; p.scale_max = 1.5; p.angle_max = 360.0; p.angular_velocity_max = 420.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75]); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.colors = PackedColorArray([Color(0.95, 0.60, 0.10), Color(0.95, 0.92, 0.85), Color(0.75, 0.15, 0.08), Color(0.08, 0.25, 0.50)])
	var gt := GradientTexture1D.new(); gt.gradient = g; p.color_initial_ramp = gt
	_confetti.process_material = p
	var q := QuadMesh.new(); q.size = Vector2(0.42, 0.26)
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.8
	q.material = m; _confetti.draw_pass_1 = q
	_confetti.amount = 170; _confetti.lifetime = 1.9; _confetti.one_shot = true; _confetti.explosiveness = 0.9; _confetti.emitting = false; _confetti.fixed_fps = 0; _confetti.local_coords = true
	_confetti.visibility_aabb = AABB(Vector3.ONE * -150.0, Vector3.ONE * 300.0); _confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_confetti)

static func _material(slot: String, scheme: int, to_jet: Transform3D) -> ShaderMaterial:
	var key := "%s %d %s" % [slot, scheme, to_jet.origin.snappedf(0.01)]
	if not _mats.has(key):
		var m := ShaderMaterial.new(); m.shader = preload("res://explore/shaders/livery.gdshader")
		var n := slot.trim_prefix("jet_")
		for k: Array in [["albedo_tex", "albedo"], ["orm_tex", "orm"], ["normal_tex", "normal"]]:
			var path := "res://jet/textures/%s_%s.png" % [n, k[1]]
			if ResourceLoader.exists(path): m.set_shader_parameter(k[0], load(path))
		m.set_shader_parameter("scheme", scheme); m.set_shader_parameter("to_jet", Projection(to_jet))
		_mats[key] = m
	return _mats[key]

## Paints one JetVisual. id livery_standard gives the jet its own materials back.
static func paint(visual: Node3D, id: StringName) -> void:
	if visual == null or not visual.has_node("Body"): return
	var body := visual.get_node("Body")
	if not visual.has_meta("rest"):        # where each part sits when nothing is moved
		var rest := {}
		for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			var x := m.transform; var p := m.get_parent()
			while p != visual and p is Node3D: x = (p as Node3D).transform * x; p = p.get_parent()
			rest[m.name] = x
		visual.set_meta("rest", rest)
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if src == null or not src.resource_name in ["jet_fuselage", "jet_wings"]: continue
			m.set_surface_override_material(i, JetMaterials.get_material(src.resource_name) if not SCHEMES.has(id) else _material(src.resource_name, SCHEMES[id], visual.get_meta("rest")[m.name]))

func reset() -> void:
	smoking = false
	for r in _rings: r.g.visible = false
	if _trail: _trail.clear()

func toggle_smoke() -> bool:
	if not Save.owns(Save.choice("smoke")): return false
	smoking = not smoking
	return smoking

func _process(dt: float) -> void:
	var j := Game.jet
	if not is_instance_valid(j) or Game.mode != Game.Mode.FREE_ROAM:
		if _trail: _trail.cut(dt)
		return
	var x := j.get_global_transform_interpolated() if j.is_inside_tree() else j.global_transform
	_puffs(dt, j.state, x)
	_party -= dt
	if _party > 0.0: _confetti.global_transform = x.translated_local(Vector3(0, 0.5, 3.0))
	var id := Save.choice("smoke")
	if smoking and (_trail == null or _trail_of != id):
		if _trail: _trail.queue_free()
		var c: Color = SMOKE.get(id, Color.WHITE)
		_trail = VfxRibbon.new(700, 9.0, {"albedo": Vector3(c.r, c.g, c.b), "opacity": 0.85, "life": LIFE, "width0": 0.7, "width1": 13.0, "spread_time": 12.0, "lump": 7.0, "erosion": 0.45, "near_fade": 9.0, "sway": 3.0})
		_trail_of = id
		add_child(_trail)
	if _trail == null: return
	var st: JetState = j.state
	if smoking and not st.crashed and not st.on_ground:
		_trail.push(x * Vector3(0, -0.1, 7.6), 1.0, dt)
	else: _trail.cut(dt)

## Toy: while the smoke is on, a ring forms ahead of the jet every now and then, wide enough to fly through.
## (Behind the jet nobody would ever see one: it is out of view after a tenth of a second.)
func _puffs(dt: float, st: JetState, x: Transform3D) -> void:
	for r in _rings:
		if not r.g.visible: continue
		r.t += dt
		var a: float = r.t / 9.0
		r.g.visible = a < 1.0
		r.g.set_instance_shader_parameter("age", 0.06 + a * 0.75)
		r.g.global_transform = Transform3D(r.b.scaled(Vector3.ONE * lerpf(12.0, 30.0, sqrt(a))), r.p + Vector3.UP * r.t * 0.6)
	_next -= dt
	if not smoking or _next > 0.0 or st.crashed or st.on_ground or st.airspeed < 60.0 or not Save.toy(&"smoke_rings"): return
	_next = 1.5
	var free: Dictionary = {}
	for r in _rings:
		if not r.g.visible: free = r
	if free.is_empty():
		if _rings.size() >= 9: return
		var g := MeshInstance3D.new(); g.mesh = ring_mesh; g.material_override = ring_mat; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g); free = {"g": g}; _rings.append(free)
	var c: Color = SMOKE.get(Save.choice("smoke"), Color.WHITE)
	free.g.set_instance_shader_parameter("tint", Color(lerpf(c.r, 0.8, 0.25), lerpf(c.g, 0.8, 0.25), lerpf(c.b, 0.8, 0.25), 0.74))
	free.t = 0.0; free.p = x.origin + st.velocity * 2.1; free.b = Basis.looking_at(st.velocity.normalized()) * Basis(Vector3.RIGHT, PI * 0.5); free.g.visible = true

func confetti() -> void:
	if not Save.toy(&"party_canopy") or not is_instance_valid(Game.jet): return
	_party = 4.0
	_confetti.restart()
