extends Node3D
## The twenty-one places: builds them, moves them when someone is near, and tells when one is found.
## Nothing here is solid. Each place has an arrow to the next one.
signal found(id: StringName)

const Shape := preload("res://explore/shape.gd")
const Catalog := preload("res://explore/catalog.gd")
const Save := preload("res://explore/save.gd")
const YELLOW := Color(0.66, 0.36, 0.015)
const NAVY := Color(0.035, 0.06, 0.12)
const PAPER := Color(0.78, 0.75, 0.68)
const RED := Color(0.42, 0.055, 0.035)
const WOOD := Color(0.26, 0.17, 0.09)
const BRASS := Color(0.60, 0.33, 0.07)
const NEAR := 2600.0
const RING_GAP := 11.0
const RING_LIFE := 44.0

var paint := ShaderMaterial.new()
var ground := ShaderMaterial.new()
var macro: Texture2D
var dark := false
var storm := false
var hour := 12.0
var sfx := Callable()              # (name, dB, pitch, delay)
var places := {}                   # id -> {node, pos, far, move: Callable}
var signal_level := 0.0            # radio beacon, 0..1
var rings: Array[Dictionary] = []  # live smoke rings: pos, r, t
var organ: Array[Vector3] = []
var organ_top: Array[float] = []
var _organ_hit := {}
var _organ_t := 99.0
var _held := {}
var _t := 0.0
var _ring_wait := 0.0
var _ring_mesh: ArrayMesh
var _ring_mat := ShaderMaterial.new()
var _green := 0.0                  # seconds of green left at the traffic light
var _wave := -1.0                  # the light that runs through the paper boats
var _match := 1

func build() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	macro = load("res://landmarks/tex/macro.res")
	paint.shader = preload("res://explore/shaders/paint.gdshader")
	paint.set_shader_parameter("tex_macro", macro)
	ground.shader = preload("res://explore/shaders/ground.gdshader")
	ground.set_shader_parameter("tex_macro", macro)
	ground.set_shader_parameter("ragged", 0.55)
	for s in Catalog.SECRETS:
		var n := Node3D.new()
		n.name = String(s.id)
		n.position = Catalog.site(s.id)
		add_child(n)
		places[s.id] = {"node": n, "pos": n.position, "near": false, "move": Callable()}
		var f := Callable(self, "_" + String(s.id))
		f.call(n)
		_pointer(n, s)

# ---- helpers

func _put(n: Node3D, m: Mesh, mat: Material, reach: float, at := Transform3D.IDENTITY, shadow := true) -> MeshInstance3D:
	var g := MeshInstance3D.new()
	g.mesh = m; g.material_override = mat; g.transform = at
	g.visibility_range_end = reach; g.visibility_range_end_margin = reach * 0.05
	g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not shadow: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(g)
	return g

func _draw_on(n: Node3D, turn: float, strokes: Array, col: Color, reach: float, cell := 2.5, off := Vector2.ZERO) -> MeshInstance3D:
	var o := n.position + Vector3(off.x, 0, off.y)
	return _put(n, Shape.drape(o, turn, strokes, col, cell), ground, reach, Transform3D(Basis(), Vector3(off.x, -n.position.y, off.y)), false)

func lamp(n: Node3D, p: Vector3, size: float, col := Color(1.0, 0.72, 0.32), flash := 0.0, energy := 2.6) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = preload("res://explore/shaders/glow.gdshader")
	m.set_shader_parameter("tex_macro", macro)
	m.set_shader_parameter("color", col); m.set_shader_parameter("energy", energy); m.set_shader_parameter("flash", flash)
	var q := QuadMesh.new(); q.size = Vector2.ONE
	var g := _put(n, q, m, 15000.0, Transform3D(Basis().scaled(Vector3.ONE * size), p), false)
	g.extra_cull_margin = 60.0
	return g

func light(n: Node3D, p: Vector3, reach: float, energy: float, col := Color(1.0, 0.8, 0.5)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p; l.omni_range = reach; l.light_energy = energy; l.light_color = col
	l.distance_fade_enabled = true; l.distance_fade_begin = 900.0; l.distance_fade_length = 400.0; l.light_specular = 0.0
	l.visible = false
	n.add_child(l)
	return l

func gy(n: Node3D, x: float, z: float) -> float:
	return World.surface_at(n.position.x + x, n.position.z + z) - n.position.y

func wet(p: Vector3) -> bool: return World.water_level_at(p.x, p.z) > -900.0

static func arrow_strokes(l: float, w: float) -> Array:
	var h := l * 0.5
	return [[PackedVector2Array([Vector2(0, h), Vector2(0, -h + w * 0.5)]), w],
		[PackedVector2Array([Vector2(-l * 0.30, -h + l * 0.32), Vector2(0, -h + w * 0.4), Vector2(l * 0.30, -h + l * 0.32)]), w]]

## The yellow arrow of the mail line and its lamp. On water it is a raft.
func _pointer(n: Node3D, s: Dictionary) -> void:
	if s.id in [&"arrow", &"smoke_rings"]: return
	var to: Vector3 = Catalog.site(s.next) - n.position
	var d := Vector2(to.x, to.z).normalized()
	var turn := atan2(d.x, -d.y)
	var off := Vector2.ZERO
	var best := 1e9
	# A level place beside the site
	for k in 24:
		var q := Vector2.from_angle(k * TAU / 12.0) * (float({&"hare": 135.0, &"wrong_valley": 165.0, &"tea_dial": 135.0, &"port_patience": 95.0, &"lanterns": 210.0}.get(s.id, 62.0)) + (0.0 if k < 12 else 40.0))
		var p := n.position + Vector3(q.x, 0, q.y)
		if wet(p) != wet(n.position): continue
		var hill := 0.0
		for e in 6:
			var o := q + Vector2.from_angle(e * TAU / 6.0) * 16.0
			hill = maxf(hill, absf(gy(n, o.x, o.y) - gy(n, q.x, q.y)))
		if hill + k * 0.02 < best: best = hill + k * 0.02; off = q
	if best > 14.0: return
	var y := gy(n, off.x, off.y)
	if wet(n.position):
		var r := Shape.new()
		for e: Array in arrow_strokes(30.0, 5.0):
			var p: PackedVector2Array = e[0]
			for i in p.size() - 1:
				var a := p[i]; var b := p[i + 1]; var c := (a + b) * 0.5
				r.box(Vector3(c.x, 0.2, c.y), Vector3(e[1], 1.0, a.distance_to(b) + 2.0), YELLOW, 1.0, Basis(Vector3.UP, atan2(b.x - a.x, b.y - a.y)))
		_put(n, r.mesh(), paint, 6000.0, Transform3D(Basis(Vector3.UP, -turn), Vector3(off.x, y, off.y)), false)
	else:
		_draw_on(n, turn, arrow_strokes(36.0, 6.5), YELLOW, 7000.0, 1.6, off)
	var m := Shape.new()
	m.rod(Vector3(0, -1, 0), Vector3(0, 9, 0), 0.22, NAVY)
	m.ball(Vector3(0, 9.4, 0), Vector3.ONE * 0.75, Color(1.0, 0.75, 0.35, 0.5), 8)
	var at := off + Vector2(0, 24).rotated(turn)
	_put(n, m.mesh(), paint, 3500.0, Transform3D(Basis(), Vector3(at.x, gy(n, at.x, at.y), at.y)))
	lamp(n, Vector3(at.x, gy(n, at.x, at.y) + 9.5, at.y), 9.0, Color(1.0, 0.72, 0.30), 0.5)

# ---- the places. Local origin = the site on the ground, y up.

func _arrow(n: Node3D) -> void:
	var to: Vector3 = Catalog.site(&"scarecrows") - n.position
	var turn := atan2(to.x, -to.z)
	_draw_on(n, turn, arrow_strokes(92.0, 17.0), Color(0.9, 0.88, 0.8), 9000.0, 2.0)
	var y := _draw_on(n, turn, arrow_strokes(86.0, 12.5), YELLOW, 9000.0, 2.0)
	y.position.y += 0.2
	_draw_on(n, 0.0, Shape.words("LANTERN", Vector2(0, 62), 15.0, 2.8) + Shape.words("POST", Vector2(0, 83), 15.0, 2.8), Color(0.88, 0.86, 0.78), 6000.0, 1.0)
	var s := Shape.new()
	# Mail mast: a hook with a bag that waits to be picked up
	s.rod(Vector3(46, -1, 0), Vector3(46, 13, 0), 0.3, NAVY, 8)
	s.rod(Vector3(46, 12.4, 0), Vector3(50.5, 12.4, 0), 0.18, NAVY)
	s.tube([Vector3(50.2, 12.3, 0), Vector3(50.2, 11.4, 0), Vector3(50.2, 9.2, 0), Vector3(50.2, 7.6, 0)], [0.2, 1.0, 1.35, 0.9], PAPER, 10)
	s.ball(Vector3(46, 13.6, 0), Vector3.ONE * 0.9, Color(1.0, 0.75, 0.35, 0.5), 10)
	_put(n, s.mesh(), paint, 4000.0)
	lamp(n, Vector3(46, 13.6, 0), 14.0, Color(1.0, 0.72, 0.30), 0.5)

func _hare(n: Node3D) -> void:
	var b := [
		[Shape.curve([Vector2(-62, 6), Vector2(-40, -14), Vector2(-8, -16), Vector2(22, -10), Vector2(42, -18)]), 30.0],     # back
		[Shape.curve([Vector2(-52, 8), Vector2(-20, 2), Vector2(18, 4), Vector2(34, -4)]), 22.0],
		[Shape.curve([Vector2(40, -20), Vector2(56, -34), Vector2(70, -34)]), 20.0],        # head
		[PackedVector2Array([Vector2(74, -33), Vector2(84, -29)]), 11.0],
		[Shape.curve([Vector2(56, -40), Vector2(38, -58), Vector2(16, -66)]), 9.0],         # ears
		[Shape.curve([Vector2(60, -42), Vector2(50, -66), Vector2(32, -82)]), 8.0],
		[Shape.curve([Vector2(-58, 8), Vector2(-74, 26), Vector2(-96, 34), Vector2(-112, 30)]), 11.0],     # hind legs
		[Shape.curve([Vector2(-50, 12), Vector2(-58, 34), Vector2(-80, 50), Vector2(-98, 50)]), 9.0],
		[Shape.curve([Vector2(30, -2), Vector2(58, 14), Vector2(84, 14)]), 9.0],            # fore legs
		[Shape.curve([Vector2(24, 2), Vector2(44, 28), Vector2(70, 34)]), 8.0],
		[PackedVector2Array([Vector2(-76, -6), Vector2(-79, -8)]), 17.0],                   # tail
		# The pencil that drew it, dropped in a hurry
		[PackedVector2Array([Vector2(-30, 74), Vector2(34, 86)]), 8.0], [PackedVector2Array([Vector2(37, 86.6), Vector2(48, 88.6)]), 3.0]]
	_draw_on(n, 0.0, b, Color(0.055, 0.045, 0.02), 13000.0, 2.2)

func _scarecrow(k: int) -> ArrayMesh:
	var s := Shape.new()
	var coat: Color = [Color(0.40, 0.07, 0.05), Color(0.06, 0.13, 0.32)][k % 2]
	s.rod(Vector3(0, -0.5, 0), Vector3(0, 3.0, 0), 0.10, WOOD)
	s.rod(Vector3(-1.9, 3.7, 0), Vector3(1.9, 3.7, 0), 0.10, WOOD)
	s.tube([Vector3(0, 1.8, 0), Vector3(0, 3.0, 0), Vector3(0, 4.1, 0)], [1.0, 0.72, 0.42], coat, 9)
	for x: float in [-1.0, 1.0]:
		s.tube([Vector3(0.3 * x, 3.8, 0), Vector3(1.6 * x, 3.65, 0)], [0.36, 0.42], coat, 7)
		s.tube([Vector3(1.6 * x, 3.65, 0), Vector3(2.15 * x, 3.55, 0)], [0.16, 0.34], Color(0.60, 0.47, 0.17), 6)
	s.ball(Vector3(0, 4.75, 0), Vector3(0.55, 0.62, 0.55), Color(0.62, 0.50, 0.28), 10)
	s.lathe(Vector3(0, 5.15, 0), [[1.05, 0.0], [0.5, 0.10], [0.42, 0.75], [0.0, 0.85]], Color(0.17, 0.12, 0.08), 12)
	return s.mesh()

func _scarecrows(n: Node3D) -> void:
	var team := []
	for i in 11: team.append(_put(n, _scarecrow(i), paint, 2600.0))
	var s := Shape.new()
	for z: float in [-46.0, 46.0]:
		var y := gy(n, 0, z)
		for x: float in [-5.0, 5.0]: s.rod(Vector3(x, y - 1, z), Vector3(x, y + 4.6, z), 0.2, PAPER)
		s.rod(Vector3(-5, y + 4.6, z), Vector3(5, y + 4.6, z), 0.2, PAPER)
	for q: Vector2 in [Vector2(-40, -34), Vector2(40, -34), Vector2(-40, 34), Vector2(40, 34)]:
		var y := gy(n, q.x, q.y)
		s.rod(Vector3(q.x, y - 1, q.y), Vector3(q.x, y + 17, q.y), 0.3, NAVY)
		s.box(Vector3(q.x, y + 17.5, q.y), Vector3(4.6, 2.6, 0.7), Color(1.0, 0.93, 0.78, 0.5), 1.0, Basis(Vector3.UP, atan2(-q.x, -q.y)))
		lamp(n, Vector3(q.x, y + 17.5, q.y), 15.0, Color(1.0, 0.92, 0.76), 0.0, 1.6)
	# Score board
	var by := gy(n, 44, 0)
	s.box(Vector3(46, by + 6, 0), Vector3(0.6, 6, 14), Color(0.05, 0.10, 0.07))
	for z: float in [-5.5, 5.5]: s.rod(Vector3(46, by - 1, z), Vector3(46, by + 4, z), 0.25, WOOD)
	for z: float in [-3.6, 3.6]:
		for k in 12:
			var a := k * TAU / 12.0; var b := (k + 1) * TAU / 12.0
			s.rod(Vector3(45.5, by + 6 + cos(a) * 1.9, z + sin(a) * 1.2), Vector3(45.5, by + 6 + cos(b) * 1.9, z + sin(b) * 1.2), 0.18, Color(1.0, 0.95, 0.8, 0.12), 5)
	s.box(Vector3(45.5, by + 6, 0), Vector3(0.3, 0.35, 1.4), Color(1.0, 0.95, 0.8, 0.12))
	_put(n, s.mesh(), paint, 3500.0)
	var ball := Shape.new(); ball.ball(Vector3.ZERO, Vector3.ONE * 1.25, Color(0.63, 0.50, 0.20), 12)
	var bale := _put(n, ball.mesh(), paint, 2600.0)
	var lights := [light(n, Vector3(0, 22 + gy(n, 0, 0), 0), 42.0, 5.5)]
	var last := [0, false]
	var place := func() -> void:
		var rng := RandomNumberGenerator.new(); rng.seed = _match
		for i in 11:
			var p := Vector2((i % 4 - 1.5) * 13.0, (i / 4 - 1) * 15.0); var a := 0.0
			if dark:
				p = Vector2(rng.randf_range(-30, 30), rng.randf_range(-38, 38)) if i > 0 else Vector2(rng.randf_range(-3, 3), 44)
				a = atan2(p.x, p.y) + rng.randf_range(-0.5, 0.5)
			var lean := Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.15)) if dark else Basis.IDENTITY
			team[i].transform = Transform3D(Basis(Vector3.UP, a) * lean, Vector3(p.x, gy(n, p.x, p.y), p.y))
		var q := Vector2(rng.randf_range(-14, 14), rng.randf_range(-20, 20)) if dark else Vector2(33, 0)
		bale.position = Vector3(q.x, gy(n, q.x, q.y) + 1.2, q.y)
	place.call()
	places[&"scarecrows"].move = func(_dt: float) -> void:
		for l in lights: l.visible = dark
		if last[0] != _match or last[1] != dark:
			last[0] = _match; last[1] = dark
			place.call()

func _wrong_valley(n: Node3D) -> void:
	var w := Shape.words("WRONG VALLEY", Vector2(0, -22), 27.0, 4.6) + Shape.words("SORRY", Vector2(0, 22), 27.0, 4.6)
	_draw_on(n, 0.0, w, Color(0.20, 0.25, 0.34), 9000.0, 1.6)
	_draw_on(n, 0.0, [[Shape.curve([Vector2(70, 26), Vector2(105, 40), Vector2(120, 70), Vector2(150, 78), Vector2(170, 110)]), 2.4]], Color(0.33, 0.38, 0.46), 5000.0, 1.2)
	var s := Shape.new()
	for i in 5:
		var p := Vector2(-96 + i * 15.0, 24 + (i % 2) * 11.0); var y := gy(n, p.x, p.y)
		var c: Color = [Color(0.85, 0.28, 0.04), Color(0.85, 0.28, 0.04), Color(0.80, 0.60, 0.05), Color(0.85, 0.28, 0.04), Color(0.07, 0.30, 0.45)][i]
		c.a = 0.07
		var a := Vector3(p.x - 4, y, p.y - 3); var b := Vector3(p.x + 4, y, p.y - 3); var d := Vector3(p.x + 4, y, p.y + 3); var e := Vector3(p.x - 4, y, p.y + 3)
		var f := Vector3(p.x - 3.6, y + 4.4, p.y); var g := Vector3(p.x + 3.6, y + 4.4, p.y)
		s.quad(a, b, g, f, c); s.quad(d, e, f, g, c); s.tri(e, a, f, c); s.tri(b, d, g, c)
	var y := gy(n, -76, 52)
	s.rod(Vector3(-76, y - 1, 52), Vector3(-76, y + 12, 52), 0.18, WOOD)
	s.quad(Vector3(-76, y + 12, 52), Vector3(-69, y + 11.4, 52.6), Vector3(-69, y + 7.6, 52.6), Vector3(-76, y + 8, 52), Color(0.85, 0.28, 0.04))
	_put(n, s.mesh(), paint, 4000.0)

func _mailbox(n: Node3D) -> void:
	var s := Shape.new()
	s.rough = 0.4
	s.lathe(Vector3(0, -4, 0), [[4.2, 0], [3.4, 4.5], [2.0, 5.5], [2.0, 10]], Color(0.20, 0.20, 0.21), 14)
	s.box(Vector3(0, 11, 0), Vector3(12, 10, 9), YELLOW)
	for i in 10:       # rounded lid
		var a := PI * i / 10.0; var b := PI * (i + 1) / 10.0
		for q: Array in [[a, b]]:
			var p0 := Vector3(-cos(q[0]) * 6.4, 16 + sin(q[0]) * 3.6, 0); var p1 := Vector3(-cos(q[1]) * 6.4, 16 + sin(q[1]) * 3.6, 0); var z := Vector3(0, 0, 4.9)
			s.quad(p0 - z, p1 - z, p1 + z, p0 + z, NAVY)
			s.tri(Vector3(0, 16, 4.9), p0 + z, p1 + z, NAVY); s.tri(Vector3(0, 16, -4.9), p1 - z, p0 - z, NAVY)
	for z: float in [-4.6, 4.6]:
		s.box(Vector3(0, 13.6, z), Vector3(8, 0.9, 0.3), Color(0.01, 0.01, 0.01))
		s.box(Vector3(0, 9.4, z), Vector3(5.6, 4.0, 0.25), PAPER)
		for i in 3: s.box(Vector3(0, 10.4 - i, z * 1.03), Vector3(4.2, 0.28, 0.2), NAVY)
	# Letters that did not fit
	var rng := RandomNumberGenerator.new(); rng.seed = 4
	for i in 46:
		var p := Vector2(rng.randfn(0, 7), rng.randfn(9, 6))
		s.box(Vector3(p.x, gy(n, p.x, p.y) + 0.35 + 0.02 * i, p.y), Vector3(1.9, 0.14, 1.2), PAPER if i % 5 else Color(0.62, 0.70, 0.74), 1.0, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4)))
	for i in 5: s.box(Vector3(-3 + i * 1.5, 13.8 + 0.3 * (i % 2), 5.2), Vector3(1.1, 1.6, 0.2), PAPER, 1.0, Basis(Vector3.BACK, 0.2 * (i - 2)))
	_put(n, s.mesh(), paint, 9000.0)
	lamp(n, Vector3(0, 21.5, 0), 16.0, Color(1.0, 0.72, 0.30), 0.35)

func _serpent(n: Node3D) -> void:
	var parts := []
	for i in 9:
		var s := Shape.new(); s.rough = 0.35
		var g := Color(0.05, 0.17, 0.09).lerp(Color(0.08, 0.22, 0.10), (i % 3) * 0.5)
		if i == 0:      # head: a barrel, two buoys and a very long neck
			s.tube([Vector3(0, -2, 0), Vector3(0, 4, 0.6), Vector3(0, 8.5, 0), Vector3(0, 10, -2)], [1.3, 1.15, 1.0, 1.1], g, 12)
			s.tube([Vector3(0, 10.3, -1), Vector3(0, 10.6, -3.2), Vector3(0, 10.3, -5.6)], [1.5, 1.8, 1.4], WOOD, 12)
			for x: float in [-1.0, 1.0]:
				s.ball(Vector3(x, 12.1, -2.6), Vector3.ONE * 0.75, Color(0.85, 0.25, 0.04), 10)
				s.ball(Vector3(x, 12.2, -3.25), Vector3.ONE * 0.24, Color(0.01, 0.01, 0.01), 6)
			s.box(Vector3(0, 9.5, -6.0), Vector3(0.7, 0.12, 2.6), RED)
		else:           # an upturned boat
			var k := 1.0 - 0.07 * i
			var hull := [[Vector3(0, 0.6, -5.5), 0.1], [Vector3(0, 1.3, -3.4), 1.3], [Vector3(0, 1.6, 0), 1.9], [Vector3(0, 1.4, 3.4), 1.6], [Vector3(0, 1.1, 5.0), 1.2]]
			var p := []; var r := []
			for e: Array in hull: p.append(e[0] * k); r.append(e[1] * k)
			s.tube(p, r, g, 12)
			s.box(Vector3(0, 3.35 * k, 0.4), Vector3(0.22, 0.5, 9.0 * k), WOOD)
			for q in 3: s.tri(Vector3(0, 3.2 * k, (-3 + q * 2.6) * k), Vector3(0, 5.0 * k, (-1.9 + q * 2.6) * k), Vector3(0, 3.2 * k, (-0.8 + q * 2.6) * k), Color(0.5, 0.30, 0.05))
		parts.append(_put(n, s.mesh(), paint, 5000.0))
	var move := func(_dt: float) -> void:
		for i in 9:
			var z := -44.0 + i * 13.0 if i > 0 else -58.0
			var x := sin(z * 0.045 + _t * 0.25) * 9.0
			var side := cos(z * 0.045 + _t * 0.25) * 9.0 * 0.045
			var y := sin(_t * 0.9 - i * 0.8) * 0.45 - 0.3 + World.wave_at(n.position.x + x, n.position.z + z)
			parts[i].transform = Transform3D(Basis(Vector3.UP, atan2(side, 1.0)), Vector3(x, y, z))
	move.call(0.0)
	places[&"serpent"].move = move

func _upside_down(n: Node3D) -> void:
	var y := Catalog.yaw(&"upside_down")
	var x := Transform3D(Basis(Vector3.UP, y), Vector3(0, 4, 0))
	var s := Shape.new()
	s.xf = x
	s.box(Vector3(0, -3.5, -3), Vector3(22, 1.6, 26), Color(0.24, 0.23, 0.22))           # shelf in the rock
	for q: float in [-9.0, 9.0]: s.rod(Vector3(q, -4, -12), Vector3(q, -20, 6), 0.8, WOOD)
	# The house stands on its chimney and its ridge
	s.quad(Vector3(-7.6, -2.4, -4), Vector3(7.6, -2.4, -4), Vector3(8.2, 3.4, -9.4), Vector3(-8.2, 3.4, -9.4), Color(0.10, 0.11, 0.12))
	s.quad(Vector3(7.6, -2.4, -4), Vector3(-7.6, -2.4, -4), Vector3(-8.2, 3.4, 1.4), Vector3(8.2, 3.4, 1.4), Color(0.10, 0.11, 0.12))
	for q: float in [-7.2, 7.2]: s.tri(Vector3(q, -2.0, -4), Vector3(q, 3.4, -8.8), Vector3(q, 3.4, 0.8), RED)
	s.box(Vector3(0, 7.4, -4), Vector3(14.6, 8.0, 9.4), RED)
	s.box(Vector3(0, 11.7, -4), Vector3(15.4, 0.8, 10.2), Color(0.30, 0.29, 0.28))
	s.box(Vector3(4, -2.6, -2), Vector3(1.6, 3.4, 1.6), Color(0.32, 0.12, 0.08))
	for z: float in [-8.75, 0.75]:
		s.box(Vector3(0, 9.2, z), Vector3(2.4, 4.4, 0.2), Color(0.75, 0.73, 0.68))        # door, top step
		for q: float in [-4.6, 4.6]:
			s.box(Vector3(q, 7.6, z), Vector3(2.8, 2.6, 0.2), Color(0.8, 0.78, 0.72))
			s.box(Vector3(q, 7.6, z * 1.012), Vector3(2.3, 2.1, 0.2), Color(1.0, 0.66, 0.30, 0.16))
	# A garden above: a bench, a tree in a pot and the washing, all hanging the wrong way
	s.box(Vector3(-4, 12.6, -4), Vector3(4, 0.2, 1.2), WOOD); s.box(Vector3(-4, 13.6, -4.6), Vector3(4, 1.4, 0.2), WOOD)
	s.lathe(Vector3(4.4, 12.1, -4), [[1.0, 0], [1.3, 1.6], [0, 1.6]], Color(0.45, 0.20, 0.10), 10)
	s.tube([Vector3(4.4, 13.4, -4), Vector3(4.4, 16.4, -4), Vector3(4.4, 21, -4)], [2.4, 1.7, 0.05], Color(0.05, 0.13, 0.05), 9)
	s.rod(Vector3(-7, 12, -7), Vector3(-7, 17, -7), 0.12, WOOD); s.rod(Vector3(3, 12, -7), Vector3(3, 17, -7), 0.12, WOOD); s.rod(Vector3(-7, 13.6, -7), Vector3(3, 13.6, -7), 0.05, PAPER)
	for i in 5: s.box(Vector3(-6 + i * 2.0, 14.7, -7), Vector3(1.3, 2.0, 0.08), [PAPER, Color(0.10, 0.25, 0.45), YELLOW, PAPER, RED][i])
	_put(n, s.mesh(), paint, 7000.0)
	lamp(n, x * Vector3(0, 7.6, -10.5), 14.0, Color(1.0, 0.70, 0.35))

func _port_patience(n: Node3D) -> void:
	var s := Shape.new()
	var h := func(x: float, z: float) -> float: return gy(n, x, z)
	# Jetty
	for i in 15:
		var z := -28.0 + i * 4.0
		s.box(Vector3(0, h.call(0, z) + 2.6, z), Vector3(5, 0.35, 3.8), Color(0.42, 0.34, 0.24) * (0.85 + 0.1 * (i % 3)))
		for x: float in [-2.2, 2.2]: s.rod(Vector3(x, h.call(x, z) - 1, z), Vector3(x, h.call(x, z) + 3.6, z), 0.22, WOOD)
	# The boat, moored and waiting
	var b := Transform3D(Basis(Vector3.BACK, 0.10), Vector3(9.5, h.call(9.5, 0) + 1.7, -6))
	s.xf = b
	var white := Color(0.72, 0.70, 0.64)
	for e: float in [-1.0, 1.0]:
		var top := [Vector3(0, 2.4, -10), Vector3(2.3 * e, 1.9, -6), Vector3(3.1 * e, 1.6, 0), Vector3(2.7 * e, 1.6, 6), Vector3(1.9 * e, 1.8, 8.5)]
		var low := [Vector3(0, 0.6, -8.6), Vector3(0.7 * e, -1.2, -6), Vector3(1.0 * e, -1.6, 0), Vector3(0.9 * e, -1.4, 6), Vector3(0.6 * e, -0.4, 8.2)]
		for i in 4:
			var m0: Vector3 = top[i].lerp(low[i], 0.35); var m1: Vector3 = top[i + 1].lerp(low[i + 1], 0.35)
			s.quad(top[i], top[i + 1], m1, m0, white); s.quad(m0, m1, low[i + 1], low[i], Color(0.35, 0.07, 0.05))
			s.quad(top[i], top[i + 1], Vector3(0, top[i + 1].y - 0.2, top[i + 1].z), Vector3(0, top[i].y - 0.2, top[i].z), Color(0.45, 0.32, 0.17))
	s.box(Vector3(0, 2.9, 2.5), Vector3(3.4, 2.4, 4.6), white, 0.9); s.box(Vector3(0, 3.3, 0.15), Vector3(2.8, 0.9, 0.1), Color(0.03, 0.05, 0.06))
	s.rod(Vector3(0, 1.6, -2.5), Vector3(0, 15, -2.2), 0.17, WOOD); s.rod(Vector3(0, 3.8, -2.4), Vector3(0, 4.2, 6), 0.12, WOOD)
	s.tri(Vector3(0.1, 14.2, -2), Vector3(0.5, 4.4, -2), Vector3(0.3, 4.6, 5.6), Color(0.74, 0.71, 0.62))
	s.xf = Transform3D.IDENTITY
	# Light at the end of the jetty, buoys, a deckchair with a rod over the side
	var ly: float = h.call(0, -34)
	s.lathe(Vector3(0, ly - 1, -36), [[2.6, 0], [2.0, 5], [1.7, 9.5], [2.3, 9.7], [2.3, 10.2], [1.2, 10.2], [1.2, 12.4], [1.7, 12.5], [0, 14]], [white, RED, white, NAVY, NAVY, Color(1.0, 0.8, 0.5, 0.5), RED, RED], 16)
	lamp(n, Vector3(0, ly + 10.5, -36), 18.0, Color(1.0, 0.85, 0.6), 0.25)
	for i in 10:
		var a := i * 0.36 + 3.35; var p := Vector2(cos(a) * 62 + (i % 2) * 16, sin(a) * 62 - 8); var c := RED if i % 2 else Color(0.03, 0.22, 0.10)
		var y: float = h.call(p.x, p.y)
		s.xf = Transform3D(Basis(Vector3.BACK, 0.35 * sin(i * 2.1)), Vector3(p.x, y, p.y))
		s.lathe(Vector3(0, 0, 0), [[0, -0.3], [1.7, 0.3], [1.7, 1.5], [0.5, 2.2], [0.35, 4.6], [0, 4.7]], c, 12)
		s.xf = Transform3D.IDENTITY
		lamp(n, Vector3(p.x, y + 5, p.y), 7.0, Color(1.0, 0.12, 0.06) if i % 2 else Color(0.1, 1.0, 0.35), 0.4 + 0.03 * i)
	var dz := 27.0; var dy: float = h.call(0, dz) + 2.8
	s.quad(Vector3(-1.4, dy + 0.6, dz), Vector3(0.2, dy + 0.6, dz), Vector3(0.2, dy + 2.4, dz + 1.6), Vector3(-1.4, dy + 2.4, dz + 1.6), Color(0.12, 0.30, 0.42))
	s.rod(Vector3(-0.6, dy + 1, dz), Vector3(-8.0, dy + 4.6, dz - 1), 0.08, WOOD); s.rod(Vector3(-8.0, dy + 4.6, dz - 1), Vector3(-8.0, h.call(-8, dz), dz - 1), 0.03, PAPER, 4)
	s.lathe(Vector3(-2.6, dy + 0.2, 8), [[1.1, 0], [1.4, 0.25], [1.1, 0.5], [0.7, 0.25], [1.1, 0]], Color(0.85, 0.25, 0.05), 14)
	_put(n, s.mesh(), paint, 7000.0)
	_draw_on(n, 0.0, Shape.words("NO SWIMMING", Vector2(-46, 56), 11.0, 2.0), Color(0.10, 0.17, 0.24), 5000.0, 0.8)

func _tea_dial(n: Node3D) -> void:
	const TALL := 42.0
	var sun: Vector3 = load("res://sky/sky.gd").sun_at(16.5)
	var dir := Vector2(-sun.x, -sun.z).normalized()
	var reach := clampf(TALL * Vector2(sun.x, sun.z).length() / maxf(sun.y, 0.05), 50.0, 104.0)
	var tall := reach * sun.y / Vector2(sun.x, sun.z).length()
	var s := Shape.new(); s.rough = 0.35
	# The hand of the dial is a teaspoon
	var o := Vector3(0, gy(n, 0, 0), 0)
	s.tube([o + Vector3(0, -2, 0), o + Vector3(0, tall * 0.4, 0), o + Vector3(0, tall * 0.74, 0)], [1.5, 0.9, 0.8], Color(0.55, 0.56, 0.58), 12)
	s.ball(o + Vector3(0, tall * 0.86, 0), Vector3(4.6, tall * 0.14, 1.3), Color(0.55, 0.56, 0.58), 18)
	var c := dir * (reach - 3.0); var cy := gy(n, c.x, c.y)
	# The cup, on its saucer
	s.rough = 0.25
	var china := Color(0.72, 0.72, 0.70); var blue := Color(0.05, 0.13, 0.30)
	s.lathe(Vector3(c.x, cy, c.y), [[0, 0.3], [9, 0.4], [16, 2.2], [16.4, 2.5], [9, 1.2], [0, 1.0]], [china, china, blue, china, china], 32)
	s.lathe(Vector3(c.x, cy + 1, c.y), [[4.4, 0], [5, 1.0], [8.6, 5.2], [9.8, 10.6], [10.2, 10.8], [9.3, 10.6], [8.9, 9.2]], [blue, china, china, blue, china, china], 32)
	s.lathe(Vector3(c.x, cy + 1, c.y), [[8.9, 9.1], [0, 9.1]], Color(0.20, 0.075, 0.02), 24)
	var hs := dir.orthogonal(); var hp := []
	for i in 9:
		var a := -PI * 0.5 + PI * i / 8.0
		hp.append(Vector3(c.x + hs.x * (8.8 + cos(a) * 5.4), cy + 6.8 + sin(a) * 3.4, c.y + hs.y * (8.8 + cos(a) * 5.4)))
	var hr := []; hr.resize(9); hr.fill(0.8)
	s.tube(hp, hr, china, 8)
	# Ring of stones, one for every hour nobody cares about
	s.rough = 0.95
	for i in 23:
		var a := i * TAU / 24.0 + dir.angle() + TAU / 24.0; var p := Vector2.from_angle(a) * 108.0; var y := gy(n, p.x, p.y)
		s.box(Vector3(p.x, y + 1.6, p.y), Vector3(3.0, 5.2, 2.0), Color(0.36, 0.24, 0.15) * (0.8 + 0.25 * fposmod(i * 0.618, 1.0)), 0.75, Basis(Vector3.UP, -a + 0.2 * sin(i)))
	_put(n, s.mesh(), paint, 9000.0)
	_draw_on(n, 0.0, [[PackedVector2Array([dir * 14, dir * (reach - 20)]), 1.6]], Color(0.25, 0.12, 0.06), 4000.0, 0.8)

func _organ(n: Node3D) -> void:
	var y := Catalog.yaw(&"organ")
	var along := Vector3(cos(y), 0, -sin(y)); var out := Vector3(-sin(y), 0, -cos(y))
	var s := Shape.new(); s.rough = 0.28
	for i in 12:
		var p := along * (i - 5.5) * 38.0 + out * 6.0
		# Step back from the edge until the ground is level
		for k in 12:
			if absf(gy(n, p.x, p.z)) < 9.0: break
			p -= out * 6.0
		p.y = gy(n, p.x, p.z)
		var tall := 40.0 - i * 2.1; var r := 5.0 - i * 0.2
		s.lathe(p, [[r * 1.7, -3], [r * 1.5, 1.2]], Color(0.30, 0.20, 0.15), 16)
		s.lathe(p, [[r * 0.35, 1.0], [r, 7.0], [r, tall], [r * 1.12, tall + 0.6], [r * 0.9, tall + 0.6], [r * 0.9, tall - 5]], [BRASS, BRASS, BRASS * 1.15, BRASS, Color(0.05, 0.03, 0.02)], 20)
		s.box(p + Vector3(0, 8.6, 0) + out * r * 0.98, Vector3(r * 1.2, 1.5, 0.7), Color(0.02, 0.015, 0.01), 1.0, Basis(Vector3.UP, y))
		s.lathe(p, [[r * 1.02, 11.5], [r * 1.10, 12.0], [r * 1.02, 12.5]], Color(0.35, 0.10, 0.05), 20)
		organ.append(n.position + p + Vector3(0, tall * 0.7, 0)); organ_top.append(tall)
	_put(n, s.mesh(), paint, 11000.0)

func _paper_plane(n: Node3D) -> void:
	var s := Shape.new(); s.rough = 0.8
	s.xf = Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.10) * Basis(Vector3.BACK, 0.13), Vector3(0, 5.5, 0))
	var nose := Vector3(0, 0.5, -32); var keel := Vector3(0, -5.5, 25)
	for e: float in [-1.0, 1.0]:
		var in_ := Vector3(1.0 * e, 2.2, 27); var tip := Vector3(19 * e, 4.2, 28); var mid := Vector3(9.5 * e, 3.3, 27.6)
		s.tri(nose, in_, mid, PAPER * 0.95); s.tri(nose, mid, tip, PAPER * 1.08); s.tri(nose, keel, in_, PAPER * 0.84)
		for i in 6:        # lines of handwriting
			var a := 0.38 + i * 0.09
			s.rod(nose.lerp(in_, a) + Vector3(0.6 * e, 0.12, 0), nose.lerp(mid, a) + Vector3(-0.3 * e, 0.12, 0), 0.10, Color(0.05, 0.09, 0.25), 4)
	# Stamp and postmark on the right wing
	s.quad(Vector3(9.6, 3.62, 19), Vector3(13.8, 4.05, 19), Vector3(13.8, 4.05, 24.4), Vector3(9.6, 3.62, 24.4), YELLOW)
	s.quad(Vector3(10.3, 3.78, 20), Vector3(13.1, 4.10, 20), Vector3(13.1, 4.10, 23.4), Vector3(10.3, 3.78, 23.4), NAVY)
	for i in 4: s.rod(Vector3(4.6, 3.2, 20 + i * 1.1), Vector3(10.6, 3.95, 20.4 + i * 1.1), 0.09, Color(0.04, 0.04, 0.05), 4)
	_put(n, s.mesh(), paint, 9000.0)

func _lamp(n: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://explore/shaders/glow.gdshader")
	m.set_shader_parameter("tex_macro", macro); m.set_shader_parameter("kind", 1); m.set_shader_parameter("energy", 0.42); m.set_shader_parameter("color", Color(1.0, 0.74, 0.30))
	var q := PlaneMesh.new(); q.size = Vector2(230, 230); q.subdivide_width = 1
	var g := _put(n, q, m, 9000.0, Transform3D(Basis(), Vector3(0, 1.3, 0)), false)
	var c := _put(n, q, m, 9000.0, Transform3D(Basis().scaled(Vector3(0.22, 1, 0.22)), Vector3(0, 1.35, 0)), false)
	var l := light(n, Vector3(0, 5, 0), 34.0, 2.5, Color(1.0, 0.7, 0.3))
	places[&"lamp"].move = func(_dt: float) -> void:
		l.visible = dark
		g.set_instance_shader_parameter("level", 0.85 + 0.15 * sin(_t * 0.7)); c.set_instance_shader_parameter("level", 0.9 + 0.1 * sin(_t * 1.1))

func _traffic_light(n: Node3D) -> void:
	var s := Shape.new()
	s.ball(Vector3(0, -2.2, 0), Vector3(20, 3.4, 13), Color(0.62, 0.52, 0.36), 28)
	s.rod(Vector3(0, 0, 0), Vector3(0, 12, 0), 0.4, Color(0.16, 0.17, 0.17), 10)
	s.box(Vector3(0, 15.6, 0), Vector3(4.0, 10.4, 3.0), Color(0.03, 0.035, 0.035))
	for i in 3:
		for z: float in [-1.7, 1.7]: s.box(Vector3(0, 18.9 - i * 3.3 + 1.3, z * 1.25), Vector3(3.2, 0.25, 1.6), Color(0.03, 0.035, 0.035))
	s.box(Vector3(5, 0.9, 2), Vector3(2.2, 1.4, 1.2), Color(0.70, 0.69, 0.64)); s.rod(Vector3(-6, 0.4, 1), Vector3(-6, 4.4, 1), 0.12, Color(0.4, 0.4, 0.4)); s.box(Vector3(-6, 4.9, 1), Vector3(2.4, 2.4, 0.15), YELLOW, 1.0, Basis(Vector3.BACK, PI / 4))
	_put(n, s.mesh(), paint, 6000.0)
	var bulbs := []
	for i in 3:
		var c: Color = [Color(1.0, 0.05, 0.02), Color(1.0, 0.55, 0.05), Color(0.05, 1.0, 0.30)][i]
		var pair := []
		for on in 2:
			var b := Shape.new(); b.day = float(on)
			for z: float in [-1.45, 1.45]: b.ball(Vector3(0, 18.9 - i * 3.3, z), Vector3(1.25, 1.25, 0.5), Color(c.r, c.g, c.b, 0.45) if on else Color(c.r * 0.08, c.g * 0.08, c.b * 0.08), 14)
			pair.append(_put(n, b.mesh(), paint, 6000.0, Transform3D.IDENTITY, false))
		pair.append(lamp(n, Vector3(0, 18.9 - i * 3.3, 0), 13.0, c))
		bulbs.append(pair)
	var boats := []
	for i in 3:
		var b := Shape.new(); var col: Color = [Color(0.10, 0.28, 0.42), Color(0.70, 0.66, 0.55), Color(0.42, 0.09, 0.05)][i]
		for e: float in [-1.0, 1.0]:
			var top := [Vector3(0, 1.5, -4.6), Vector3(1.5 * e, 1.15, -1.8), Vector3(1.6 * e, 1.1, 1.6), Vector3(1.1 * e, 1.2, 4.0)]; var low := [Vector3(0, 0, -3.8), Vector3(0.6 * e, -0.5, -1.6), Vector3(0.7 * e, -0.5, 1.6), Vector3(0.5 * e, -0.2, 3.8)]
			for k in 3: b.quad(top[k], top[k + 1], low[k + 1], low[k], col); b.quad(low[k], low[k + 1], Vector3(0, -0.5, low[k + 1].z), Vector3(0, -0.5, low[k].z), WOOD)
			b.rod(Vector3(1.3 * e, 1.3, 0.2), Vector3(5.2 * e, 0.1, 1.0), 0.08, WOOD, 5)
		b.box(Vector3(0, 0.7, 0.4), Vector3(2.8, 0.15, 0.6), WOOD)
		b.tube([Vector3(0, 0.7, 0.5), Vector3(0, 1.7, 0.5), Vector3(0, 2.2, 0.45)], [0.42, 0.46, 0.2], [Color(0.75, 0.55, 0.08), NAVY, RED][i], 8)
		b.ball(Vector3(0, 2.55, 0.42), Vector3.ONE * 0.33, Color(0.55, 0.36, 0.25), 8); b.lathe(Vector3(0, 2.7, 0.42), [[0.75, 0], [0.32, 0.1], [0.28, 0.42], [0, 0.45]], Color(0.68, 0.58, 0.34), 10)
		boats.append(_put(n, b.mesh(), paint, 4000.0))
	var run := [0.0]
	var move := func(dt: float) -> void:
		_green = maxf(_green - dt, 0.0)
		run[0] = run[0] + dt * 9.0 if _green > 0.0 else 0.0
		var on := 2 if _green > 3.0 else 1 if _green > 0.0 else 0
		for i in 3:
			bulbs[i][0].visible = i != on; bulbs[i][1].visible = i == on; bulbs[i][2].visible = i == on
		for i in 3:
			var z: float = 27.0 + i * 13.0 - maxf(run[0] - i * 6.0, 0.0); var x := 15.0 + 3.0 * float(i % 2)
			# Rowed past the light, they start again at the back: rules are rules
			if z < -80.0: z += 160.0
			boats[i].transform = Transform3D(Basis(Vector3.BACK, 0.04 * sin(_t * 1.3 + i)), Vector3(x, World.wave_at(n.position.x + x, n.position.z + z) + 0.15, z))
	move.call(0.0)
	places[&"traffic_light"].move = move

func _breakfast(n: Node3D) -> void:
	var s := Shape.new(); s.rough = 0.42
	var y := gy(n, 0, 0) + 1.0
	var iron := Color(0.045, 0.045, 0.05)
	s.lathe(Vector3(0, y, 0), [[0, 0], [14, 0], [17.5, 4.6], [18.2, 4.7], [17.4, 4.4], [13.6, 0.9], [0, 0.9]], iron, 40)
	s.tube([Vector3(17, y + 4, 0), Vector3(26, y + 6.2, 0), Vector3(46, y + 7.6, 0)], [1.1, 1.3, 1.9], [iron, WOOD * 0.7, WOOD * 0.7], 10)
	s.rough = 0.3
	var rim := []
	for i in 40:
		var a := i * TAU / 40.0; var r := 9.4 + 1.6 * sin(a * 3.0 + 0.6) + 0.9 * sin(a * 5.0)
		rim.append(Vector3(cos(a) * r - 1.0, y + 1.0, sin(a) * r))
	for i in 40:
		var a: Vector3 = rim[i]; var b: Vector3 = rim[(i + 1) % 40]; var c := Vector3(-1, y + 1.9, 0); var a1 := a.lerp(c, 0.12) + Vector3(0, 0.55, 0); var b1 := b.lerp(c, 0.12) + Vector3(0, 0.55, 0)
		s.quad(a, b, b1, a1, Color(0.62, 0.48, 0.28)); s.tri(a1, b1, c, Color(0.82, 0.80, 0.74), Vector3.UP, Vector3.UP, Vector3.UP)
	s.ball(Vector3(-0.4, y + 1.8, 0.6), Vector3(4.2, 2.6, 4.2), Color(0.95, 0.42, 0.02), 22)
	s.rough = 0.8
	for i in 2:
		var p := Vector2(-31, -9 + i * 17); var gy_ := gy(n, p.x, p.y)
		s.box(Vector3(p.x, gy_ + 1.2 + i * 0.6, p.y), Vector3(12, 1.7, 12), Color(0.50, 0.28, 0.10), 0.96, Basis(Vector3.UP, 0.3 + i) * Basis(Vector3.BACK, 0.12 * i)); s.box(Vector3(p.x, gy_ + 2.12 + i * 0.6, p.y), Vector3(10.4, 0.2, 10.4), Color(0.70, 0.47, 0.20), 1.0, Basis(Vector3.UP, 0.3 + i) * Basis(Vector3.BACK, 0.12 * i))
	s.rough = 0.25
	var fy := gy(n, 4, 27) + 0.8; var steel := Color(0.55, 0.56, 0.58)
	s.rod(Vector3(-6, fy, 28), Vector3(18, fy + 0.6, 26), 0.7, steel); s.box(Vector3(-8.4, fy, 28.2), Vector3(5, 0.5, 4.4), steel)
	for i in 4: s.rod(Vector3(-10.6, fy, 26.6 + i * 1.1), Vector3(-17, fy + 0.4, 27 + i * 1.1), 0.28, steel)
	s.lathe(Vector3(-14, gy(n, -14, -26), -26), [[3.0, 0], [2.4, 8], [2.8, 8.4], [2.6, 11], [0, 12.4]], [PAPER, steel, steel, steel], 18)
	_put(n, s.mesh(), paint, 8000.0)
	_plume(n, Vector3(0, y + 3, 0), 26, 7.0, 120.0, Color(0.82, 0.82, 0.83))

## Steam or smoke with the landmarks' own shader.
func _plume(n: Node3D, p: Vector3, count: int, spread: float, tall: float, tint: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://landmarks/plume.gdshader")
	m.set_shader_parameter("tex_macro", macro); m.set_shader_parameter("tint", tint); m.set_shader_parameter("height", tall); m.set_shader_parameter("grow", tall * 0.26); m.set_shader_parameter("density", 0.30)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = QuadMesh.new(); mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3.ZERO)); mm.set_instance_custom_data(i, Color(fposmod(i * 0.61803, 1.0), 1.0, 8.0, spread))
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm; g.material_override = m; g.position = p; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-tall, -10, -tall), Vector3(tall * 2, tall * 1.6, tall * 2)); g.visibility_range_end = 8000.0
	n.add_child(g)

func _smoke_rings(n: Node3D) -> void:
	_ring_mat.shader = preload("res://explore/shaders/ring.gdshader")
	_ring_mat.set_shader_parameter("tex_macro", macro)
	_ring_mesh = torus(1.0, 0.15)
	for i in ceili(RING_LIFE / RING_GAP):
		var g := _put(n, _ring_mesh, _ring_mat, 14000.0, Transform3D.IDENTITY, false)
		rings.append({"node": g, "i": i, "t": RING_LIFE * i / 4.0, "pos": Vector3.ZERO, "r": 1.0, "gone": false})
	places[&"smoke_rings"].move = func(dt: float) -> void:
		for r in rings:
			r.t += dt
			if r.t > RING_LIFE: r.t = fposmod(r.t, RING_LIFE); r.gone = false
			_ring_pose(r, n.position)

func _ring_pose(r: Dictionary, o: Vector3) -> void:
	var a: float = r.t / RING_LIFE
	var w: Vector2 = Vector2(6, 2)
	r.pos = o + Vector3(w.x * r.t * 1.4 * a, 150.0 + 560.0 * (1.0 - pow(1.0 - a, 1.5)), w.y * r.t * 1.4 * a)
	r.r = lerpf(38.0, 100.0, sqrt(a))
	# They stand up on edge, each turned its own way, so that a jet in level flight can take one
	r.up = (Basis(Vector3.UP, float(r.i) * 0.9 + r.t * 0.02) * Basis(Vector3.RIGHT, 1.25 + 0.12 * sin(r.t * 0.3))).orthonormalized()
	r.node.global_transform = Transform3D((r.up as Basis).scaled(Vector3.ONE * r.r), r.pos)
	r.node.set_instance_shader_parameter("age", maxf(a, 0.85) if r.gone else a)

static func torus(big: float, small: float, nu := 48, nv := 14) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for i in nu + 1:
		var a := TAU * i / nu; var d := Vector3(cos(a), 0, sin(a))
		for j in nv + 1:
			var b := TAU * j / nv; var o := d * cos(b) + Vector3.UP * sin(b)
			v.append(d * big + o * small); n.append(o); u.append(Vector2(float(i) / nu, float(j) / nv))
			if i < nu and j < nv:
				var k := i * (nv + 1) + j
				ix.append_array([k, k + 1, k + nv + 1, k + 1, k + nv + 2, k + nv + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _lanterns(n: Node3D) -> void:
	var s := Shape.new()
	var c := Color(1.0, 0.50, 0.16, 0.22)
	for e: float in [-1.0, 1.0]:      # a folded paper boat, 6 m long
		s.tri(Vector3(0, 2.4, -3.4), Vector3(1.6 * e, 1.7, 0), Vector3(0, 0, -1.6), c); s.tri(Vector3(0, 2.4, 3.4), Vector3(1.6 * e, 1.7, 0), Vector3(0, 0, 1.6), c)
		s.tri(Vector3(0, 0, -1.6), Vector3(1.6 * e, 1.7, 0), Vector3(0, 0, 1.6), c); s.tri(Vector3(0, 4.4, 0), Vector3(1.0 * e, 1.6, -1.5), Vector3(1.0 * e, 1.6, 1.5), Color(1.0, 0.70, 0.35, 0.5))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = s.mesh(); mm.instance_count = 72
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = paint; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-190, -4, -190), Vector3(380, 60, 380)); g.visibility_range_end = 6000.0
	n.add_child(g)
	var gl := ShaderMaterial.new(); gl.shader = preload("res://explore/shaders/glow.gdshader"); gl.set_shader_parameter("tex_macro", macro); gl.set_shader_parameter("energy", 1.1); gl.set_shader_parameter("color", Color(1.0, 0.60, 0.22))
	var glow: Array[MeshInstance3D] = []
	for i in 72:
		var q := QuadMesh.new(); q.size = Vector2.ONE
		glow.append(_put(n, q, gl, 9000.0, Transform3D(Basis().scaled(Vector3.ONE * 17.0), Vector3.ZERO), false))
	var move := func(dt: float) -> void:
		g.visible = dark
		if _wave >= 0.0: _wave += dt
		if _wave > 14.0: _wave = -1.0
		for i in 72:
			var a := i * 0.42 + _t * 0.012; var r := 14.0 + i * 2.2
			var p := Vector3(cos(a) * r, 0.0, sin(a) * r)
			var up := 0.0
			# After a visit the letters leave: a light runs outwards and lifts them for a moment
			if _wave >= 0.0: up = 26.0 * pow(maxf(sin(clampf((_wave - i * 0.055) / 8.0, 0.0, 1.0) * PI), 0.0), 2.0)
			p.y = 0.2 + 0.12 * sin(_t * 1.1 + i) + up
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a + 0.4 * sin(i * 3.1)), p))
			glow[i].position = p + Vector3(0, 2.2, 0); glow[i].visible = dark
	move.call(0.0)
	places[&"lanterns"].move = move

func _kite(n: Node3D) -> void:
	var s := Shape.new()
	var y := gy(n, 0, 0)
	# The bicycle, twice life size so that it can be seen from the air
	s.xf = Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 3.0), Vector3(0, y, 0))
	for x: float in [-1.1, 1.1]:
		for k in 16:
			var a := k * TAU / 16.0; var b := (k + 1) * TAU / 16.0
			s.rod(Vector3(x + cos(a) * 0.62, 0.66 + sin(a) * 0.62, 0), Vector3(x + cos(b) * 0.62, 0.66 + sin(b) * 0.62, 0), 0.06, Color(0.03, 0.03, 0.03), 5)
			if k % 2 == 0: s.rod(Vector3(x, 0.66, 0), Vector3(x + cos(a) * 0.6, 0.66 + sin(a) * 0.6, 0), 0.012, Color(0.6, 0.6, 0.6), 3)
	var bar := YELLOW
	for q: Array in [[Vector3(-1.1, 0.66, 0), Vector3(-0.35, 0.6, 0)], [Vector3(-0.35, 0.6, 0), Vector3(-0.55, 1.5, 0)], [Vector3(-1.1, 0.66, 0), Vector3(-0.5, 1.35, 0)], [Vector3(-0.5, 1.35, 0), Vector3(0.75, 1.45, 0)], [Vector3(-0.35, 0.6, 0), Vector3(0.78, 1.35, 0)], [Vector3(1.1, 0.66, 0), Vector3(0.7, 1.75, 0)], [Vector3(0.7, 1.75, -0.4), Vector3(0.7, 1.75, 0.4)]]: s.rod(q[0], q[1], 0.05, bar, 6)
	s.box(Vector3(-0.58, 1.58, 0), Vector3(0.5, 0.12, 0.24), Color(0.08, 0.05, 0.03)); s.box(Vector3(1.1, 1.65, 0), Vector3(0.6, 0.4, 0.5), Color(0.45, 0.33, 0.18))
	_put(n, s.mesh(), paint, 3500.0)
	var k := Shape.new()
	var a := Vector3(0, 11, 0); var b := Vector3(8, 2.5, 0); var c := Vector3(0, -12, 0); var d := Vector3(-8, 2.5, 0)
	k.tri(a, b, Vector3(0, 2.5, -1.4), RED * 1.6); k.tri(b, c, Vector3(0, 2.5, -1.4), YELLOW); k.tri(c, d, Vector3(0, 2.5, -1.4), RED * 1.6); k.tri(d, a, Vector3(0, 2.5, -1.4), YELLOW)
	k.rod(a, c, 0.15, WOOD); k.rod(b, d, 0.15, WOOD)
	k.ball(Vector3(0, 2.5, -2.2), Vector3.ONE * 0.9, Color(1.0, 0.8, 0.4, 0.5), 8)
	var kite := _put(n, k.mesh(), paint, 6000.0)
	var tails := []
	for i in 9:
		var t := Shape.new(); t.tri(Vector3(-1.5, 0.8, 0), Vector3(-1.5, -0.8, 0), Vector3.ZERO, [PAPER, RED, YELLOW][i % 3]); t.tri(Vector3(1.5, 0.8, 0), Vector3(1.5, -0.8, 0), Vector3.ZERO, [PAPER, RED, YELLOW][i % 3])
		tails.append(_put(n, t.mesh(), paint, 3500.0))
	var str_ := Shape.new(); str_.rod(Vector3.ZERO, Vector3(0, 0, -1), 0.12, Color(0.8, 0.8, 0.75), 4)
	var string := _put(n, str_.mesh(), paint, 3500.0, Transform3D.IDENTITY, false)
	var lp := lamp(n, Vector3.ZERO, 16.0, Color(1.0, 0.8, 0.45), 0.0, 6.0)
	places[&"kite"].move = func(_dt: float) -> void:
		for g in [kite, string, lp] + tails: g.visible = storm
		if not storm: return
		var p := Vector3(95 + 22 * sin(_t * 0.6) + 8 * sin(_t * 2.3), 150 + 16 * sin(_t * 0.9 + 1.0) + 5 * sin(_t * 3.1), 40 + 26 * sin(_t * 0.43))
		var o := Vector3(0, y + 4, 0)
		kite.transform = Transform3D(Basis(Vector3.UP, 0.4 * sin(_t * 0.8) - 1.2) * Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.BACK, 0.35 * sin(_t * 1.7)).scaled(Vector3.ONE * 2.0), p)
		lp.position = p
		string.transform = Transform3D(Basis.looking_at(p - o) * Basis.from_scale(Vector3(1, 1, o.distance_to(p))), o)
		var q := kite.transform * Vector3(0, -12, 0)
		for i in 9:
			q += 1.8 * Vector3(2.6 + sin(_t * 3.0 - i * 0.7) * 0.8, -1.5 + sin(_t * 4.0 - i * 0.9) * 1.3, cos(_t * 2.4 - i * 0.6) * 1.6)
			tails[i].transform = Transform3D(Basis(Vector3.UP, _t * 2.0 + i).scaled(Vector3.ONE * 1.9), q)

## The Dandelion: a short, high-winged mail plane. Nose to -Z, 12 m wing.
static func dandelion() -> ArrayMesh:
	var s := Shape.new(); s.rough = 0.4
	s.tube([Vector3(0, 0, -4.3), Vector3(0, 0, -3.9), Vector3(0, 0, -2.4), Vector3(0, 0.05, 0.4), Vector3(0, 0.3, 3.2), Vector3(0, 0.55, 5.2)], [0.55, 0.92, 1.06, 1.0, 0.55, 0.16], [NAVY, NAVY, YELLOW, YELLOW, YELLOW], 14)
	s.box(Vector3(0, 0.95, -1.2), Vector3(1.6, 0.9, 1.9), Color(0.03, 0.05, 0.07), 0.8)
	s.box(Vector3(0, 1.48, -0.9), Vector3(12.4, 0.24, 1.9), YELLOW, 0.96)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(5.2 * x, 1.49, -0.9), Vector3(1.5, 0.27, 1.92), NAVY)
		s.rod(Vector3(0.9 * x, -0.5, -0.9), Vector3(3.7 * x, 1.4, -0.9), 0.07, NAVY)
		s.rod(Vector3(0.6 * x, -0.7, -2.0), Vector3(1.4 * x, -1.6, -2.1), 0.09, NAVY); s.tube([Vector3(1.32 * x, -1.65, -2.1), Vector3(1.55 * x, -1.65, -2.1)], [0.5, 0.5], Color(0.02, 0.02, 0.02), 12)
		s.box(Vector3(1.6 * x, 0.62, 4.7), Vector3(2.6, 0.12, 1.1), YELLOW)
	s.box(Vector3(0, 1.45, 4.9), Vector3(0.14, 1.9, 1.2), NAVY, 0.7)
	s.box(Vector3(0, 0.0, 1.0), Vector3(2.08, 0.9, 1.1), PAPER)              # mail door
	s.lathe(Vector3(0, 0, 0), [[0, 0], [0, 0]], NAVY, 3)
	s.ball(Vector3(0, 0, -4.5), Vector3(0.3, 0.3, 0.4), BRASS, 8)
	for a in 2: s.box(Vector3(0, 0, -4.55), Vector3(0.22, 3.0, 0.07), WOOD, 1.0, Basis(Vector3.BACK, PI * 0.5 * a + 0.3))
	s.ball(Vector3(0, -0.9, -3.1), Vector3.ONE * 0.22, Color(1.0, 0.8, 0.45, 0.5), 6)
	return s.mesh()

## A rubber duck of 34 metres, moored in the harbour. It bobs and turns slowly.
func _duck(n: Node3D) -> void:
	var s := Shape.new(); s.rough = 0.32
	var body := Color(0.86, 0.50, 0.015); var beak := Color(0.78, 0.16, 0.02)
	s.ball(Vector3(0, 6.5, 2), Vector3(13, 9.5, 17), body, 30)
	s.ball(Vector3(0, 11.5, 16.5), Vector3(5, 6, 6), body, 18)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(11.5 * x, 8.5, 4), Vector3(3.2, 5.2, 9.5), body * 0.94, 18)
		s.ball(Vector3(3.9 * x, 25.6, -14.6), Vector3(1.5, 2.1, 1.1), Color(0.75, 0.74, 0.70), 12)
		s.ball(Vector3(4.2 * x, 25.6, -15.4), Vector3(0.8, 1.2, 0.7), Color(0.015, 0.015, 0.02), 10)
	s.ball(Vector3(0, 23.5, -7.5), Vector3(9, 9, 9), body, 26)
	s.ball(Vector3(0, 22.0, -17.5), Vector3(4.6, 1.3, 4.2), beak, 18); s.ball(Vector3(0, 20.2, -16.6), Vector3(3.8, 1.0, 3.4), beak * 0.8, 16)
	# An inspector needs a cap
	s.lathe(Vector3(0, 31.0, -7.5), [[6.6, 0], [6.6, 3.0], [8.6, 4.6], [8.2, 5.6], [0, 6.4]], NAVY, 28)
	s.box(Vector3(0, 31.6, -14.6), Vector3(8.4, 0.5, 4.2), Color(0.02, 0.02, 0.025)); s.ball(Vector3(0, 34.2, -14.6), Vector3(1.1, 1.3, 0.5), BRASS, 10)
	var g := _put(n, s.mesh(), paint, 9000.0)
	var l := lamp(n, Vector3(0, 39.5, -7.5), 7.0, Color(1.0, 0.75, 0.3))
	l.visible = false
	places[&"duck"].move = func(_dt: float) -> void:
		l.visible = dark
		g.transform = Transform3D(Basis(Vector3.UP, 0.5 * sin(_t * 0.07)) * Basis(Vector3.BACK, 0.045 * sin(_t * 0.6)) * Basis(Vector3.RIGHT, 0.035 * sin(_t * 0.47)), Vector3(0, 0.5 * sin(_t * 0.6), 0))

## A paper moon on a string over the park, lit from inside after dark.
func _moon(n: Node3D) -> void:
	var s := Shape.new(); s.rough = 0.9
	s.rod(Vector3.ZERO, Vector3(0, 116, 0), 0.22, PAPER * 0.7)
	s.box(Vector3(0, 2, 0), Vector3(7, 4, 7), WOOD); s.box(Vector3(0, 4.6, 0), Vector3(5, 1.2, 5), YELLOW)
	for k in 8:
		var a := k * TAU / 8.0; s.rod(Vector3(0, 116, 0), Vector3(cos(a) * 11, 119, sin(a) * 11), 0.14, WOOD)
	_put(n, s.mesh(), paint, 5000.0)
	var day := Shape.new(); day.rough = 0.95; day.ball(Vector3(0, 140, 0), Vector3.ONE * 24.0, Color(0.74, 0.70, 0.58), 40)
	for i in 6:      # patches of envelopes: the craters
		var d := Vector3(sin(i * 2.1), cos(i * 1.7) * 0.8, cos(i * 2.1)).normalized()
		day.ball(Vector3(0, 140, 0) + d * 23.2, Vector3.ONE * (2.4 + i % 3), Color(0.60, 0.56, 0.46), 10)
	var night := Shape.new(); night.rough = 0.95; night.ball(Vector3(0, 140, 0), Vector3.ONE * 24.0, Color(1.0, 0.86, 0.55, 0.45), 40)
	var a := _put(n, day.mesh(), paint, 12000.0); var b := _put(n, night.mesh(), paint, 16000.0)
	var halo := lamp(n, Vector3(0, 140, 0), 120.0, Color(1.0, 0.85, 0.55), 0.0, 0.5)
	var l := light(n, Vector3(0, 108, 0), 170.0, 3.0, Color(1.0, 0.88, 0.62))
	places[&"moon"].move = func(_dt: float) -> void:
		a.visible = not dark; b.visible = dark; halo.visible = dark; l.visible = dark

## Suitcases as big as houses, stacked beside the runway of the city.
func _suitcases(n: Node3D) -> void:
	var s := Shape.new(); s.rough = 0.62
	var cols := [Color(0.05, 0.13, 0.30), Color(0.40, 0.07, 0.04), Color(0.32, 0.19, 0.08), Color(0.06, 0.24, 0.16), Color(0.62, 0.40, 0.05), Color(0.30, 0.10, 0.24)]
	var put := [[-24, 0, 5, 34, 11, 22, 0.1], [14, 0, -4, 30, 13, 22, -0.25], [-20, 11, 4, 30, 9, 20, -0.15], [12, 13, -3, 32, 10, 21, 0.2], [-6, 23, 1, 36, 9, 22, 0.05], [-2, 32, 0, 24, 8, 16, 0.5], [0, 40, 0, 15, 6, 10, -0.3], [44, 0, 14, 26, 9, 18, 0.8], [-54, 0, -12, 22, 8, 16, -0.7]]
	for i in put.size():
		var p: Array = put[i]; var c: Color = cols[i % cols.size()]; var t := Basis(Vector3.UP, p[6]); var m := Vector3(p[0], p[1] + p[4] * 0.5, p[2])
		s.box(m, Vector3(p[3], p[4] - 0.3, p[5]), c, 1.0, t)
		s.box(m, Vector3(p[3] + 0.5, 0.5, p[5] + 0.5), BRASS, 1.0, t)
		for x: float in [-0.3, 0.3]: s.box(m + t * Vector3(p[3] * x, 0, 0), Vector3(1.6, p[4] + 0.1, p[5] + 0.4), WOOD * 0.6, 1.0, t)
		for z: float in [-1.0, 1.0]:
			s.box(m + t * Vector3(0, p[4] * 0.16, z * (p[5] * 0.5 + 0.8)), Vector3(6, 0.9, 1.4), WOOD * 0.5, 1.0, t)
			s.box(m + t * Vector3(p[3] * 0.40, -p[4] * 0.2, z * (p[5] * 0.5 + 0.12)), Vector3(3.4, 2.4, 0.2), PAPER, 1.0, t)
	_put(n, s.mesh(), paint, 7000.0)
	var l := light(n, Vector3(0, 30, 34), 80.0, 2.0)
	places[&"suitcases"].move = func(_dt: float) -> void: l.visible = dark

func _last_stop(n: Node3D) -> void:
	var s := Shape.new()
	var hx := 42.0; var y := gy(n, hx, 0)
	s.box(Vector3(hx, y + 2.6, 0), Vector3(9, 6.4, 12), WOOD * 1.3)
	s.quad(Vector3(hx - 5.4, y + 5.4, -7), Vector3(hx - 5.4, y + 5.4, 7), Vector3(hx, y + 9.6, 7), Vector3(hx, y + 9.6, -7), Color(0.13, 0.14, 0.15)); s.quad(Vector3(hx + 5.4, y + 5.4, 7), Vector3(hx + 5.4, y + 5.4, -7), Vector3(hx, y + 9.6, -7), Vector3(hx, y + 9.6, 7), Color(0.13, 0.14, 0.15))
	for z: float in [-6.02, 6.02]: s.tri(Vector3(hx - 4.5, y + 5.8, z), Vector3(hx + 4.5, y + 5.8, z), Vector3(hx, y + 9.3, z), WOOD * 1.3)
	for z: float in [-3.4, 3.4]: s.box(Vector3(hx - 4.6, y + 3.2, z), Vector3(0.2, 2.0, 2.2), Color(1.0, 0.68, 0.32, 0.25))
	s.box(Vector3(hx - 4.6, y + 1.8, 0), Vector3(0.25, 4.2, 2.2), YELLOW)
	for i in 14: s.box(Vector3(hx - 7, y + 0.5 + 0.55 * (i / 5), 4.0 + (i % 5) * 1.1), Vector3(1.6, 0.5, 1.0), PAPER, 1.0, Basis(Vector3.UP, 0.2 * sin(i * 5.0)))
	_put(n, s.mesh(), paint, 5000.0)
	var glow := []
	for i in 12:
		for x: float in [-13.0, 13.0]:
			var z := -88.0 + i * 16.0
			glow.append(lamp(n, Vector3(x, gy(n, x, z) + 1.6, z), 9.0, Color(1.0, 0.72, 0.30)))
	glow.append(lamp(n, Vector3(hx - 6, y + 3.4, 0), 12.0, Color(1.0, 0.65, 0.30)))
	var plane := _put(n, dandelion(), paint, 4000.0, Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, 0.10), Vector3(0, gy(n, 0, 40) + 2.15, 40)))
	plane.name = "Dandelion"
	var l := light(n, Vector3(10, y + 9, 22), 38.0, 1.6)
	places[&"last_stop"].move = func(_dt: float) -> void:
		var open := Save.letters() >= Catalog.LETTERS_FOR_LAST
		for g in glow: g.visible = open
		l.visible = open and dark
		# She is only at home when the post has come
		plane.visible = open and not plane.has_meta("away")

# ---- running

func reset() -> void:
	_held.clear(); _organ_hit.clear(); _organ_t = 99.0; signal_level = 0.0

## Called for every drawn frame. eye = camera.
func animate(dt: float, eye: Vector3) -> void:
	_t += dt
	for id: StringName in places:
		var p: Dictionary = places[id]
		var d := eye.distance_to(p.pos)
		var near: bool = d < (13000.0 if id == &"smoke_rings" else NEAR * 2.0 if id in [&"lanterns", &"last_stop"] else NEAR)
		if p.near and not near and id == &"scarecrows": _match += 1     # they move when nobody looks
		p.near = near
		if near and p.move.is_valid(): p.move.call(dt)

## True when all conditions but the distance are met.
func ready_now(s: Dictionary, st: JetState) -> bool:
	if s.get("night", false) and not dark: return false
	if s.get("storm", false) and not storm: return false
	if s.has("hours") and (hour < s.hours[0] or hour > s.hours[1]): return false
	if s.get("inverted", false) and st.basis.y.y > -0.35: return false
	if s.get("last", false) and Save.letters() < Catalog.LETTERS_FOR_LAST: return false
	return true

## Called every physics step in free roam.
func check(st: JetState, last: Vector3, dt: float) -> void:
	_organ_t += dt
	signal_level = 0.0
	for s in Catalog.SECRETS:
		var o: Vector3 = places[s.id].pos
		var d := Vector2(st.position.x - o.x, st.position.z - o.z).length()
		var known := Save.found(s.id)
		if s.has("radio") and not known:
			signal_level = clampf(1.0 - st.position.distance_to(o) / float(s.radio), 0.0, 1.0)
		if s.r <= 0.0: continue
		if d > float(s.r): _held.erase(s.id); continue
		var over := st.position.y - o.y
		if over > float(s.up) or over < float(s.get("above", -400.0)) or not ready_now(s, st): continue
		_held[s.id] = float(_held.get(s.id, 0.0)) + dt
		if _held[s.id] < 0.12: continue
		if s.id == &"traffic_light" and _green <= 0.0 and _held[s.id] < 0.4: _green = 16.0; _call_sfx("x_find", -12.0, 1.5)
		if s.id == &"lanterns" and _wave < 0.0: _wave = 0.0
		if not known: found.emit(s.id)
	_play_organ(st, last)
	_through_rings(st, last)

func _call_sfx(n: String, db := 0.0, pitch := 1.0, delay := 0.0) -> void:
	if sfx.is_valid(): sfx.call(n, db, pitch, delay)

## Each pipe sounds when the jet passes it. All twelve within one run = found.
const TUNE := [0, 4, 7, 9, 12, 7, 9, 14, 16, 12, 19, 24]
func _play_organ(st: JetState, last: Vector3) -> void:
	if organ.is_empty() or st.position.distance_to(places[&"organ"].pos) > 700.0: return
	for i in organ.size():
		var a := last - organ[i]; var b := st.position - organ[i]
		if absf(b.y) > 75.0: continue
		var q := Geometry3D.get_closest_point_to_segment(organ[i], last, st.position)
		var d := Vector2(q.x - organ[i].x, q.z - organ[i].z).length()
		if d > 95.0: continue
		# The nearest moment: distance stops shrinking
		if Vector2(b.x, b.z).length() < Vector2(a.x, a.z).length(): continue
		if _organ_hit.has(i) and _t - float(_organ_hit[i]) < 4.0: continue
		if _organ_t > 5.0: _organ_hit.clear()
		_organ_hit[i] = _t; _organ_t = 0.0
		_call_sfx("x_pipe", -3.0 - d * 0.06, pow(2.0, (TUNE[i] - 12) / 12.0))
		if _organ_hit.size() >= 12 and not Save.found(&"organ"): found.emit(&"organ")

func _through_rings(st: JetState, last: Vector3) -> void:
	if st.position.distance_to(places[&"smoke_rings"].pos) > 2500.0: return
	for r in rings:
		if r.gone or r.t < 3.0 or r.t > RING_LIFE * 0.85: continue
		var n: Vector3 = (r.up as Basis).y
		var a: float = (last - r.pos).dot(n); var b: float = (st.position - r.pos).dot(n)
		var hit: bool = Vector3(st.position - r.pos).length() < r.r * 0.5
		if a * b <= 0.0 and not is_equal_approx(a, b):
			var q: Vector3 = last.lerp(st.position, a / (a - b))
			hit = hit or q.distance_to(r.pos) < r.r
		if hit:
			r.gone = true
			_call_sfx("x_whoosh", -2.0)
			if not Save.found(&"smoke_rings"): found.emit(&"smoke_rings")

var _balloon: Material
## The landmarks' own material, so that the balloons of the race look like the others.
func balloon_material() -> Material:
	if _balloon == null:
		for n in get_tree().root.find_children("balloon_*", "Node3D", true, false):
			for m in n.get_children():
				if m is MeshInstance3D and m.material_override: _balloon = m.material_override
		if _balloon == null: _balloon = paint
	return _balloon
