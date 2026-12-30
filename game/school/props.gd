extends RefCounted
## Everything the school puts in the world: turnip balloons, the crop duster Turnip, Margaret and her geese. Made by code with explore's mesh kit and paint.
const Shape := preload("res://explore/shape.gd")
const PURPLE := Color(0.46, 0.13, 0.36)
const CREAM := Color(0.86, 0.82, 0.72)
const LEAF := Color(0.20, 0.36, 0.10)
const DARK := Color(0.05, 0.05, 0.055)
const WOOD := Color(0.42, 0.24, 0.11)
const METAL := Color(0.52, 0.53, 0.54)
const LAMP := Color(1.0, 0.72, 0.30, 0.5)

static var _paint: ShaderMaterial
static var _made := {}

static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://explore/shaders/paint.gdshader")
		var macro: Texture2D = load("res://landmarks/tex/macro.res") if ResourceLoader.exists("res://landmarks/tex/macro.res") else null
		if macro: _paint.set_shader_parameter("tex_macro", macro)
		_paint.set_shader_parameter("worn", 0.35)
	return _paint

static func put(parent: Node, what: String, far := 9000.0) -> MeshInstance3D:
	if not _made.has(what):
		match what:
			"balloon": _made[what] = _balloon()
			"plane": _made[what] = _plane()
			"prop": _made[what] = _prop()
			"goose": _made[what] = _goose()
			"wing_l": _made[what] = _wing(-1.0)
			"wing_r": _made[what] = _wing(1.0)
	var m := MeshInstance3D.new()
	m.mesh = _made[what]; m.material_override = paint()
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.visibility_range_end = far
	m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(m)
	return m

## A turnip one unit in radius: cream below, purple shoulders, leaves on top, root and mooring rope below.
static func _balloon() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.5; s.day = 0.012
	var prof := []; var cols := []
	for i in 15:
		var a := lerpf(-PI * 0.5, PI * 0.5, i / 14.0)
		prof.append([cos(a) * (1.0 + 0.10 * sin(a)), sin(a) * 0.86 - (0.16 * pow(maxf(-sin(a), 0.0), 3.0))])
		cols.append(CREAM if i < 8 else CREAM.lerp(PURPLE, 0.55) if i == 8 else PURPLE)
	s.lathe(Vector3.ZERO, prof, cols, 26)
	s.tube([Vector3(0, -0.95, 0), Vector3(0.03, -1.25, 0), Vector3(-0.02, -1.6, 0)], [0.13, 0.05, 0.008], CREAM, 8)
	for k in 5:
		var d := Vector3(cos(k * TAU / 5.0), 0, sin(k * TAU / 5.0))
		s.tube([Vector3(0, 0.82, 0), d * 0.16 + Vector3(0, 1.15, 0), d * 0.42 + Vector3(0, 1.5, 0), d * 0.78 + Vector3(0, 1.58, 0)], [0.06, 0.10, 0.17, 0.02], LEAF, 6)
	s.rod(Vector3(-0.02, -1.6, 0), Vector3(0, -7.0, 0), 0.012, DARK, 4)
	return s.mesh()

## Turnip: a stout biplane, nose at -z, wheels at y = -1.75. The hopper and the spray bar are where the passenger was.
static func _plane() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.42
	s.tube([Vector3(0, 0, -3.6), Vector3(0, 0, -3.3), Vector3(0, 0, -2.3), Vector3(0, 0, -1.9), Vector3(0, 0.02, 0.6), Vector3(0, 0.2, 3.0), Vector3(0, 0.4, 4.6)], [0.42, 0.78, 0.86, 0.80, 0.74, 0.44, 0.12], [METAL, METAL, PURPLE, CREAM, CREAM, PURPLE], 16)
	for k in 7:
		var a := TAU * k / 7.0
		s.rod(Vector3(cos(a), sin(a), 0) * 0.5 + Vector3(0, 0, -3.35), Vector3(cos(a), sin(a), 0) * 1.02 + Vector3(0, 0, -3.15), 0.14, DARK, 7)
	s.box(Vector3(0, 1.75, -1.1), Vector3(9.6, 0.13, 1.35), PURPLE, 0.97)
	s.box(Vector3(0, -0.45, -0.8), Vector3(8.8, 0.13, 1.3), CREAM, 0.97)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(4.2 * x, 1.75, -1.1), Vector3(1.22, 0.15, 1.37), CREAM)
		for z: float in [-1.5, -0.6]: s.rod(Vector3(3.2 * x, -0.4, z + 0.2), Vector3(3.5 * x, 1.7, z), 0.05, WOOD)
		for z: float in [-1.5, -0.7]: s.rod(Vector3(0.5 * x, 0.55, z), Vector3(0.8 * x, 1.7, z), 0.045, WOOD)
		s.rod(Vector3(0.7 * x, -0.3, -0.8), Vector3(3.4 * x, 1.7, -1.1), 0.015, DARK, 3)
		s.rod(Vector3(0.35 * x, -0.5, -1.6), Vector3(0.95 * x, -1.35, -1.7), 0.07, PURPLE)
		s.tube([Vector3(0.88 * x, -1.38, -1.7), Vector3(1.08 * x, -1.38, -1.7)], [0.38, 0.38], DARK, 14)
		s.box(Vector3(1.25 * x, 0.48, 4.2), Vector3(2.1, 0.09, 0.95), PURPLE)
	s.box(Vector3(0, 1.1, 4.35), Vector3(0.10, 1.5, 1.05), PURPLE, 0.62)
	s.box(Vector3(0, 1.05, 4.0), Vector3(0.12, 0.4, 0.3), CREAM)
	s.rod(Vector3(-3.9, -0.78, -0.2), Vector3(3.9, -0.78, -0.2), 0.045, METAL)                   # spray bar
	for i in 9: s.rod(Vector3(-3.6 + i * 0.9, -0.78, -0.2), Vector3(-3.6 + i * 0.9, -0.95, -0.12), 0.03, METAL, 4)
	s.box(Vector3(0, 0.78, -0.75), Vector3(0.9, 0.35, 0.9), METAL, 0.8)                         # hopper
	s.box(Vector3(0, 0.92, 0.42), Vector3(0.75, 0.32, 0.06), Color(0.30, 0.38, 0.42), 0.8)      # windscreen
	s.box(Vector3(0, 0.70, 0.95), Vector3(0.72, 0.1, 0.9), DARK)
	s.ball(Vector3(0, 1.02, 1.0), Vector3(0.19, 0.22, 0.2), WOOD, 10)                            # leather cap, seen from behind
	s.box(Vector3(0, 1.05, 0.83), Vector3(0.34, 0.10, 0.08), Color(0.75, 0.62, 0.30))            # goggles
	s.tube([Vector3(0.12, 0.88, 1.15), Vector3(0.2, 0.98, 1.7), Vector3(0.12, 0.93, 2.3)], [0.10, 0.09, 0.03], Color(0.80, 0.50, 0.10), 6)   # scarf
	s.box(Vector3(0.32, 0.42, -2.5), Vector3(0.5, 0.45, 0.6), Color(0.72, 0.16, 0.08))           # part of a snowplough
	s.rod(Vector3(0, 0.35, 4.62), Vector3(0, 0.35, 4.75), 0.09, LAMP, 6)
	return s.mesh()

static func _prop() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.4
	s.ball(Vector3(0, 0, -0.05), Vector3(0.24, 0.24, 0.32), PURPLE, 10)
	s.box(Vector3.ZERO, Vector3(0.20, 2.5, 0.07), WOOD)
	for y: float in [-1.13, 1.13]: s.box(Vector3(0, y, 0), Vector3(0.21, 0.24, 0.08), CREAM)
	return s.mesh()

## A white farm goose, seen from behind most of the time. Nose at -z, about a metre and a half long.
static func _goose() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.8
	var w := Color(0.88, 0.87, 0.83); var o := Color(0.85, 0.42, 0.06)
	s.tube([Vector3(0, 0.05, 0.78), Vector3(0, 0, 0.35), Vector3(0, -0.02, -0.25), Vector3(0, 0.04, -0.55), Vector3(0, 0.09, -1.15)], [0.06, 0.24, 0.23, 0.09, 0.065], w, 9)
	s.ball(Vector3(0, 0.11, -1.2), Vector3(0.09, 0.09, 0.14), w, 8)
	s.tube([Vector3(0, 0.09, -1.3), Vector3(0, 0.07, -1.5)], [0.055, 0.012], o, 6)
	for x: float in [-0.08, 0.08]: s.rod(Vector3(x, -0.12, 0.35), Vector3(x, -0.06, 0.8), 0.025, o, 5)
	return s.mesh()

static func _wing(e: float) -> ArrayMesh:
	var s := Shape.new(); var w := Color(0.86, 0.85, 0.81)
	s.quad(Vector3(0, 0, -0.30), Vector3(0.8 * e, 0.02, -0.38), Vector3(0.8 * e, 0.02, 0.12), Vector3(0, 0, 0.26), w)
	s.quad(Vector3(0.8 * e, 0.02, -0.38), Vector3(1.6 * e, -0.03, -0.02), Vector3(1.5 * e, -0.03, 0.16), Vector3(0.8 * e, 0.02, 0.12), w * 0.93)
	return s.mesh()
