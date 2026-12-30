extends RefCounted
## What Krogh lets you shoot at in the combat school: beetles, sheds, bathtubs, hulks. Nobody is ever inside. Made by code like props.gd; one mesh each.
const Shape := preload("res://explore/shape.gd")
const Props := preload("res://school/props.gd")
const YELLOW := Color(0.88, 0.62, 0.10)
const BLACK := Color(0.045, 0.045, 0.05)
const RUST := Color(0.36, 0.17, 0.09)
const PLANK := Color(0.44, 0.30, 0.18)
const TAR := Color(0.12, 0.12, 0.13)
const STEEL := Color(0.42, 0.44, 0.45)
const WHITE := Color(0.84, 0.83, 0.79)
const RED := Color(0.62, 0.10, 0.06)
const OLIVE := Color(0.27, 0.28, 0.19)
const BRASS := Color(0.75, 0.55, 0.20)
const LAMP := Color(1.0, 0.72, 0.30, 0.5)
static var _made := {}

static func mesh(what: String) -> ArrayMesh:
	if not _made.has(what):
		var s := Shape.new(); s.rough = 0.6
		match what:
			"beetle": _plywood(s)
			"drone": _drone(s, false)
			"queen": _drone(s, true)
			"bertha": _bertha(s)
			"shed": _shed(s)
			"flyer": _flyer(s)
			"silo": _silo(s)
			"barn": _barn(s)
			"tank": _tank(s)
			"thrower": _thrower(s)
			"hulk": _hulk(s)
			"tub": _tub(s)
			"dish_foot": _dish_foot(s)
			"dish": _dish(s)
		_made[what] = s.mesh()
	return _made[what]

static func put(parent: Node3D, what: String, far := 12000.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(what); m.material_override = Props.paint()
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.visibility_range_end = far; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(m)
	return m

## The potato beetle: striped wing cases, orange head with spots, six legs. r = half width, half height, half length.
static func _bug(s: Shape, mid: Vector3, r: Vector3, legs := true) -> void:
	var at := func(a: float, b: float) -> Vector3: return mid + Vector3(cos(a) * sin(b) * r.x, sin(a) * sin(b) * r.y, -cos(b) * r.z)
	var rows := 14; var strips := 22
	for i in strips:
		var a0 := PI * i / strips; var a1 := PI * (i + 1) / strips
		var col := BLACK if i % 4 == 1 or i % 4 == 2 and i in [10, 11] else YELLOW
		if i == 10 or i == 11: col = BLACK
		for k in rows:
			var b0 := lerpf(0.10, 1.0, k / float(rows)) * PI; var b1 := lerpf(0.10, 1.0, (k + 1.0) / rows) * PI
			var q := [at.call(a0, b0), at.call(a0, b1), at.call(a1, b1), at.call(a1, b0)]
			var w := []
			for p: Vector3 in q: w.append(((p - mid) / (r * r)).normalized())
			s.tri(q[0], q[2], q[1], col, w[0], w[2], w[1]); s.tri(q[0], q[3], q[2], col, w[0], w[3], w[2])
	var under := Color(0.42, 0.20, 0.07)
	for i in 10:
		var a0 := PI + PI * i / 10.0; var a1 := PI + PI * (i + 1) / 10.0
		for k in rows:
			var b0 := PI * k / rows; var b1 := PI * (k + 1.0) / rows
			var flat := func(p: Vector3) -> Vector3: return Vector3(p.x, mid.y + (p.y - mid.y) * 0.45, p.z)
			var q := [flat.call(at.call(a0, b0)), flat.call(at.call(a0, b1)), flat.call(at.call(a1, b1)), flat.call(at.call(a1, b0))]
			s.tri(q[0], q[2], q[1], under); s.tri(q[0], q[3], q[2], under)
	var head := mid + Vector3(0, r.y * 0.12, -r.z * 1.02)
	s.ball(head, Vector3(r.x * 0.62, r.y * 0.60, r.z * 0.28), Color(0.80, 0.34, 0.07), 18)
	for x: float in [-1.0, 1.0]:
		s.ball(head + Vector3(r.x * 0.30 * x, r.y * 0.42, -r.z * 0.10), Vector3(r.x * 0.12, r.y * 0.12, r.z * 0.07), BLACK, 8)
		s.ball(head + Vector3(r.x * 0.46 * x, r.y * 0.10, -r.z * 0.17), Vector3(r.x * 0.13, r.y * 0.15, r.z * 0.07), WHITE, 10)
		s.ball(head + Vector3(r.x * 0.49 * x, r.y * 0.10, -r.z * 0.22), Vector3(r.x * 0.06, r.y * 0.08, r.z * 0.04), BLACK, 8)
		s.tube([head + Vector3(r.x * 0.2 * x, r.y * 0.4, -r.z * 0.2), head + Vector3(r.x * 0.5 * x, r.y * 0.9, -r.z * 0.45), head + Vector3(r.x * 0.8 * x, r.y * 1.0, -r.z * 0.62)], [r.x * 0.05, r.x * 0.04, r.x * 0.06], BLACK, 6)
		if legs:
			for z: float in [-0.55, 0.0, 0.5]:
				var a := mid + Vector3(r.x * 0.75 * x, -r.y * 0.1, r.z * z)
				s.tube([a, a + Vector3(r.x * 0.55 * x, r.y * 0.15, r.z * 0.05), a + Vector3(r.x * 0.8 * x, -r.y * 0.75, r.z * 0.12)], [r.x * 0.08, r.x * 0.07, r.x * 0.04], BLACK, 6)

## On a hay cart, so that it can be pulled out of the shed.
static func _plywood(s: Shape) -> void:
	_bug(s, Vector3(0, 3.6, 0), Vector3(3.0, 2.5, 4.4))
	s.box(Vector3(0, 1.35, 0), Vector3(3.4, 0.3, 7.6), PLANK)
	for x: float in [-1.75, 1.75]:
		for z: float in [-2.4, 2.4]:
			s.tube([Vector3(x - 0.14, 0.75, z), Vector3(x + 0.14, 0.75, z)], [0.75, 0.75], TAR, 16)
			s.tube([Vector3(x * 1.09 - 0.05, 0.75, z), Vector3(x * 1.09 + 0.05, 0.75, z)], [0.3, 0.3], RUST, 10)
	s.rod(Vector3(0, 1.2, -3.8), Vector3(0, 0.5, -6.6), 0.09, RUST)

## A target drone in beetle paint; the queen is larger, gilded and has a crown.
static func _drone(s: Shape, queen: bool) -> void:
	s.rough = 0.38
	_bug(s, Vector3.ZERO, Vector3(1.05, 0.95, 3.6), false)
	var wing := YELLOW if not queen else BRASS
	for x: float in [-1.0, 1.0]:
		var a := Vector3(0.8 * x, -0.1, -1.6); var b := Vector3(4.6 * x, -0.05, 1.7); var c := Vector3(4.6 * x, -0.05, 2.7); var d := Vector3(0.8 * x, -0.1, 2.6)
		for y: float in [0.07, -0.07]:
			var u := Vector3.UP * y
			s.quad(a + u, b + u, c + u, d + u, wing if y > 0.0 else BLACK)
		s.box(Vector3(4.6 * x, 0.0, 2.2), Vector3(0.14, 0.5, 1.5), BLACK)
		s.box(Vector3(2.7 * x, 0.0, 1.55), Vector3(0.5, 0.2, 2.1), BLACK)
		s.box(Vector3(1.05 * x, 0.95, 3.0), Vector3(0.10, 1.7, 1.3), wing, 0.6, Basis(Vector3.BACK, -0.35 * x))
	s.tube([Vector3(0, 0, 3.0), Vector3(0, 0, 4.3)], [0.62, 0.48], STEEL, 16)
	s.tube([Vector3(0, 0, 4.28), Vector3(0, 0, 4.36)], [0.38, 0.38], Color(1.0, 0.45, 0.14, 0.5), 14)
	if queen:
		s.tube([Vector3(0, 0.62, -3.5), Vector3(0, 0.98, -3.5)], [0.42, 0.50], BRASS, 12)
		for k in 6:
			var e := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0)) * 0.46
			s.rod(Vector3(0, 0.95, -3.5) + e, Vector3(0, 1.45, -3.5) + e * 1.15, 0.07, BRASS, 5)
			s.ball(Vector3(0, 1.5, -3.5) + e * 1.15, Vector3.ONE * 0.10, RED, 8)

## Big Bertha: the balloon. One unit is one metre; she is fifty long.
static func _bertha(s: Shape) -> void:
	s.rough = 0.45; s.day = 0.01
	_bug(s, Vector3.ZERO, Vector3(17, 14, 24))
	s.day = 0.0
	for x: float in [-1.0, 1.0]:
		s.rod(Vector3(9 * x, -5, -9), Vector3(2 * x, -26, -2), 0.12, TAR, 4); s.rod(Vector3(9 * x, -5, 9), Vector3(2 * x, -26, 2), 0.12, TAR, 4)
	s.box(Vector3(0, -27.4, 0), Vector3(4.6, 2.8, 4.6), PLANK, 1.1)
	s.box(Vector3(0, -26.2, 0), Vector3(5.2, 0.35, 5.2), BRASS)

static func _shed_at(s: Shape, o: Vector3, k := 1.0) -> void:
	var w := 2.9 * k; var h := 2.7 * k; var l := 3.6 * k
	s.box(o + Vector3(0, h * 0.5, 0), Vector3(w * 2.0, h, l * 2.0), PLANK)
	for i in 9:      # planks
		var x := lerpf(-w, w, i / 8.0)
		for z: float in [-l - 0.04, l + 0.04]: s.box(o + Vector3(x, h * 0.5, z), Vector3(0.10, h, 0.06), PLANK * 0.72)
	for i in 11:
		var z := lerpf(-l, l, i / 10.0)
		for x: float in [-w - 0.04, w + 0.04]: s.box(o + Vector3(x, h * 0.5, z), Vector3(0.06, h, 0.10), PLANK * 0.72)
	var top := h + 1.7 * k; var e := 0.45 * k
	for x: float in [-1.0, 1.0]:
		var a := o + Vector3((w + e) * x, h - 0.2, -l - e); var b := o + Vector3(0, top, -l - e); var c := o + Vector3(0, top, l + e); var d := o + Vector3((w + e) * x, h - 0.2, l + e)
		s.quad(a, b, c, d, TAR)
		s.quad(a + Vector3.UP * 0.16, b + Vector3.UP * 0.16, c + Vector3.UP * 0.16, d + Vector3.UP * 0.16, TAR)
	for z: float in [-l, l]: s.tri(o + Vector3(-w, h, z), o + Vector3(0, top, z), o + Vector3(w, h, z), PLANK * 0.9)
	s.box(o + Vector3(-0.5 * k, 1.05 * k, -l - 0.09), Vector3(1.3 * k, 2.1 * k, 0.1), Color(0.16, 0.30, 0.26))
	s.box(o + Vector3(1.5 * k, 1.6 * k, -l - 0.09), Vector3(1.0 * k, 0.9 * k, 0.1), Color(0.10, 0.13, 0.15))
	s.box(o + Vector3(1.5 * k, 1.6 * k, -l - 0.13), Vector3(0.08, 0.9 * k, 0.08), WHITE); s.box(o + Vector3(1.5 * k, 1.6 * k, -l - 0.13), Vector3(1.0 * k, 0.08, 0.08), WHITE)

static func _ring(s: Shape, mid: Vector3, r: float, up: Vector3) -> void:      # a painted target
	var x := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized(); var y := up.cross(x)
	for k: Array in [[1.0, WHITE], [0.72, RED], [0.42, WHITE], [0.18, RED]]:
		for i in 20:
			var a := TAU * i / 20.0; var b := TAU * (i + 1) / 20.0
			s.tri(mid, mid + (x * cos(a) + y * sin(a)) * r * k[0], mid + (x * cos(b) + y * sin(b)) * r * k[0], k[1], up, up, up)
		mid += up * 0.05

static func _shed(s: Shape) -> void:
	_shed_at(s, Vector3.ZERO)
	_ring(s, Vector3(1.6, 3.75, 0), 1.35, Vector3(0.5, 0.86, 0).normalized()); _ring(s, Vector3(-1.6, 3.75, 0), 1.35, Vector3(-0.5, 0.86, 0).normalized())
	s.box(Vector3(4.6, 0.6, -1.0), Vector3(1.1, 0.6, 1.7), RUST, 1.3)                                       # wheelbarrow
	s.tube([Vector3(4.5, 0.35, -2.2), Vector3(4.7, 0.35, -2.2)], [0.35, 0.35], TAR, 12)
	for x: float in [4.2, 5.0]: s.rod(Vector3(x, 0.7, -0.4), Vector3(x, 0.95, 1.1), 0.05, PLANK)
	s.rod(Vector3(-3.4, 0, 2.0), Vector3(-3.1, 2.6, 2.0), 0.05, PLANK); s.box(Vector3(-3.42, 0.2, 2.0), Vector3(0.3, 0.45, 0.06), STEEL)

## The shed that flies. Nobody has asked how.
static func _flyer(s: Shape) -> void:
	_shed_at(s, Vector3(0, -1.6, 0))
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(7.4 * x, 0.9, 0.2), Vector3(9.0, 0.22, 2.5), YELLOW); s.box(Vector3(10.4 * x, 0.9, 0.2), Vector3(1.0, 0.26, 2.55), BLACK); s.box(Vector3(7.2 * x, 0.9, 0.2), Vector3(1.0, 0.26, 2.55), BLACK)
		s.rod(Vector3(2.9 * x, -1.2, 0.2), Vector3(7.5 * x, 0.8, 0.2), 0.10, STEEL)
		s.tube([Vector3(5.2 * x, 1.0, -1.9), Vector3(5.2 * x, 1.0, 1.2)], [0.62, 0.42], RUST, 14)
		s.box(Vector3(5.2 * x, 1.0, -2.05), Vector3(0.32, 3.8, 0.10), PLANK, 1.0, Basis(Vector3.BACK, 0.7 * x))
		s.box(Vector3(1.8 * x, 0.4, 6.6), Vector3(3.6, 0.16, 1.5), YELLOW)
	s.rod(Vector3(0, 0.2, 3.4), Vector3(0, 0.4, 7.0), 0.28, STEEL, 10)
	s.box(Vector3(0, 1.6, 6.7), Vector3(0.16, 2.6, 1.7), BLACK, 0.6)
	_ring(s, Vector3(0, 0.6, 3.75), 1.1, Vector3.BACK)

static func _silo(s: Shape) -> void:
	for d: Array in [[Vector3(0, 0, 0), 4.2, 15.0], [Vector3(8.2, 0, 1.5), 3.1, 11.0]]:
		var r: float = d[1]; var h: float = d[2]
		var prof := [[r, 0.0]]; var cols := []
		for i in 10: prof.append([r, h * (i + 1) / 10.0]); cols.append(STEEL if i % 2 == 0 else STEEL * 0.86)
		if r > 4.0: cols[5] = RED; cols[6] = RED
		prof.append([r * 1.05, h + 0.1]); cols.append(TAR); prof.append([0.35, h + r * 0.62]); cols.append(Color(0.30, 0.33, 0.34)); prof.append([0.0, h + r * 0.70]); cols.append(TAR)
		s.lathe(d[0], prof, cols, 26)
	for i in 22: s.rod(Vector3(-0.35, 0.5 + i * 0.68, -4.35), Vector3(0.35, 0.5 + i * 0.68, -4.35), 0.04, TAR, 4)
	for x: float in [-0.38, 0.38]: s.rod(Vector3(x, 0, -4.35), Vector3(x, 15.4, -4.35), 0.05, TAR, 4)
	s.tube([Vector3(0, 16.2, 0), Vector3(4.2, 15.6, 0.8), Vector3(8.2, 12.6, 1.5)], [0.35, 0.35, 0.35], RUST, 8)
	s.box(Vector3(-6.4, 1.2, 0.5), Vector3(3.6, 2.4, 5.2), PLANK); s.box(Vector3(-6.4, 2.6, 0.5), Vector3(4.2, 0.4, 5.8), TAR)
	for i in 5:      # rockets on sticks lean against the shed: a hint
		var o := Vector3(-3.9 + 0.1 * i, 0, -2.6 + i * 0.7)
		s.rod(o, o + Vector3(-0.5, 2.4, 0), 0.04, PLANK, 4); s.tube([o + Vector3(-0.4, 1.9, 0), o + Vector3(-0.6, 3.0, 0), o + Vector3(-0.68, 3.4, 0)], [0.14, 0.14, 0.01], [RED, YELLOW] if i % 2 == 0 else [Color(0.1, 0.25, 0.5), WHITE], 8)

static func _barn(s: Shape) -> void:
	_shed_at(s, Vector3.ZERO, 2.6)
	_ring(s, Vector3(4.3, 9.65, 0), 3.6, Vector3(0.52, 0.85, 0).normalized()); _ring(s, Vector3(-4.3, 9.65, 0), 3.6, Vector3(-0.52, 0.85, 0).normalized())
	for k: Array in [[Vector3(12.5, 0, 3), Vector3(4.6, 3.2, 5.6)], [Vector3(12.0, 0, -6), Vector3(3.6, 2.4, 3.8)], [Vector3(-12, 0, 0), Vector3(4.2, 2.8, 6.4)]]:
		s.ball(k[0], k[1], Color(0.17, 0.11, 0.06), 14)
	for i in 6: s.rod(Vector3(11.0 + i * 0.5, 2.4, 1.0 + i * 0.6), Vector3(11.3 + i * 0.6, 4.4, 1.2 + i * 0.7), 0.05, Props.LEAF, 4)

static func _tank(s: Shape) -> void:
	var c := Color(0.33, 0.27, 0.17)
	for x: float in [-1.45, 1.45]:
		s.box(Vector3(x, 0.62, 0), Vector3(0.62, 1.0, 6.4), TAR, 0.86)
		for i in 6: s.tube([Vector3(x * 1.22 - 0.05, 0.5, -2.5 + i), Vector3(x * 1.22 + 0.05, 0.5, -2.5 + i)], [0.42, 0.42], RUST, 12)
		s.box(Vector3(x, 1.18, 0), Vector3(0.8, 0.12, 6.6), RUST)
	s.box(Vector3(0, 1.1, 0), Vector3(2.4, 0.9, 6.2), c, 0.88)
	s.tube([Vector3(0, 1.5, 0.3), Vector3(0, 2.4, 0.3)], [1.35, 1.10], c, 10)
	s.rod(Vector3(0, 1.95, -0.8), Vector3(0, 2.3, -5.4), 0.13, RUST, 8)
	s.tube([Vector3(0, 2.29, -5.3), Vector3(0, 2.34, -5.9)], [0.24, 0.24], RUST, 8)
	_ring(s, Vector3(0, 2.46, 0.3), 0.95, Vector3.UP)
	for x: float in [-1.24, 1.24]: _ring(s, Vector3(x, 1.95, 0.3), 0.40, Vector3(signf(x), 0.1, 0).normalized())

## Drainpipes on a trailer. Every pipe holds one rocket with a cork.
static func _thrower(s: Shape) -> void:
	s.box(Vector3(0, 1.0, 0), Vector3(2.8, 0.3, 6.4), RUST)
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.6, 1.6]: s.tube([Vector3(x - 0.16, 0.65, z), Vector3(x + 0.16, 0.65, z)], [0.65, 0.65], TAR, 14)
	var d := Vector3(0, 0.62, -0.78).normalized()
	for i in 3:
		for k in 2:
			var a := Vector3(-0.95 + i * 0.95, 1.7 + k * 0.95, 2.2 + k * 0.4)
			s.tube([a, a + d * 5.6], [0.42, 0.42], Color(0.62, 0.30, 0.16) if (i + k) % 2 == 0 else STEEL, 12)
			s.tube([a + d * 5.5, a + d * 6.1], [0.33, 0.28], Color(0.66, 0.46, 0.26), 10)
	s.box(Vector3(0, 2.2, 0.4), Vector3(2.6, 0.2, 0.3), PLANK); s.rod(Vector3(-1.2, 1.1, -1.6), Vector3(-1.2, 3.6, -1.0), 0.10, STEEL); s.rod(Vector3(1.2, 1.1, -1.6), Vector3(1.2, 3.6, -1.0), 0.10, STEEL)
	s.box(Vector3(2.3, 1.9, 2.6), Vector3(0.9, 1.1, 0.7), Color(0.30, 0.14, 0.32))
	s.rod(Vector3(2.3, 2.4, 2.6), Vector3(2.3, 5.4, 2.6), 0.04, STEEL, 4)

## An old coaster, 74 m, emptied and moored for this. Water line at y = 0.
static func _hulk(s: Shape) -> void:
	var ribs := [[-37.0, 0.3, 8.4], [-31.0, 3.6, 7.4], [-22.0, 5.6, 6.2], [-6.0, 6.0, 5.4], [14.0, 6.0, 5.4], [28.0, 5.6, 6.0], [35.0, 4.2, 6.8], [37.0, 3.0, 7.0]]      # z, half width, deck height
	for i in ribs.size() - 1:
		var a: Array = ribs[i]; var b: Array = ribs[i + 1]
		for x: float in [-1.0, 1.0]:
			for k: Array in [[-3.0, 0.70, 1.2, 0.88, RUST], [1.2, 0.88, 99.0, 1.0, Color(0.20, 0.23, 0.25)]]:
				var y0 := Vector2(k[0], k[1]); var ta := minf(k[2], a[2]); var tb := minf(k[2], b[2])
				s.quad(Vector3(a[1] * y0.y * x, y0.x, a[0]), Vector3(a[1] * k[3] * x, ta, a[0]), Vector3(b[1] * k[3] * x, tb, b[0]), Vector3(b[1] * y0.y * x, y0.x, b[0]), k[4])
			s.rod(Vector3(a[1] * x, a[2] + 1.0, a[0]), Vector3(b[1] * x, b[2] + 1.0, b[0]), 0.07, WHITE, 4)
		s.quad(Vector3(-a[1], a[2], a[0]), Vector3(a[1], a[2], a[0]), Vector3(b[1], b[2], b[0]), Vector3(-b[1], b[2], b[0]), Color(0.34, 0.17, 0.10))
	s.quad(Vector3(-3, -3, 37), Vector3(3, -3, 37), Vector3(3, 7, 37), Vector3(-3, 7, 37), Color(0.20, 0.23, 0.25))
	for z: float in [-17.0, -4.0]:
		s.box(Vector3(0, 6.5, z), Vector3(8.0, 1.8, 10.5), Color(0.32, 0.36, 0.33)); _ring(s, Vector3(0, 7.48, z), 3.6, Vector3.UP)
	s.box(Vector3(0, 8.6, 21), Vector3(10.4, 6.0, 12.0), WHITE); s.box(Vector3(0, 12.8, 19.5), Vector3(9.4, 2.6, 7.0), WHITE)
	s.box(Vector3(0, 13.1, 15.95), Vector3(8.6, 1.1, 0.12), Color(0.08, 0.11, 0.13)); s.box(Vector3(0, 14.3, 19.5), Vector3(10.6, 0.3, 8.0), RUST)
	for x: float in [-4.72, 4.72]: s.box(Vector3(x, 13.1, 19.5), Vector3(0.1, 1.1, 5.6), Color(0.08, 0.11, 0.13))
	s.tube([Vector3(0, 11.5, 25.5), Vector3(0, 18.0, 26.3)], [1.7, 1.5], [YELLOW], 16); s.tube([Vector3(0, 16.0, 26.05), Vector3(0, 17.2, 26.2)], [1.62, 1.6], BLACK, 16)
	for z: float in [-10.5, 7.0]:
		s.rod(Vector3(0, 5.4, z), Vector3(0, 21.0, z), 0.28, BRASS, 8)
		s.rod(Vector3(0, 8.0, z), Vector3(0, 17.0, z - 9.5), 0.16, BRASS, 6); s.rod(Vector3(0, 20.5, z), Vector3(0, 17.0, z - 9.5), 0.05, TAR, 3)
	for x: float in [-5.6, 5.6]: _ring(s, Vector3(x * 1.06, 3.4, 4), 1.8, Vector3(signf(x), 0, 0))

## The navy: a bathtub with a shower curtain for a sail, three times life size. Water line at y = 0.
static func _tub(s: Shape) -> void:
	s.rough = 0.25
	var ribs := [[-4.8, 1.0], [-4.3, 1.9], [-2.0, 2.3], [2.0, 2.3], [4.3, 1.9], [4.8, 1.0]]
	for i in ribs.size() - 1:
		var a: Array = ribs[i]; var b: Array = ribs[i + 1]
		for x: float in [-1.0, 1.0]:
			s.quad(Vector3(a[1] * 0.7 * x, -0.9, a[0] * 0.9), Vector3(a[1] * x, 2.3, a[0]), Vector3(b[1] * x, 2.3, b[0]), Vector3(b[1] * 0.7 * x, -0.9, b[0] * 0.9), WHITE)
			s.rod(Vector3(a[1] * x, 2.3, a[0]), Vector3(b[1] * x, 2.3, b[0]), 0.22, WHITE, 8)
		s.quad(Vector3(-a[1] * 0.95, 0.5, a[0]), Vector3(a[1] * 0.95, 0.5, a[0]), Vector3(b[1] * 0.95, 0.5, b[0]), Vector3(-b[1] * 0.95, 0.5, b[0]), WHITE * 0.8)
	for z: float in [-4.8, 4.8]: s.rod(Vector3(-1.0, 2.3, z), Vector3(1.0, 2.3, z), 0.22, WHITE, 8); s.quad(Vector3(-0.7, -0.9, z * 0.9), Vector3(0.7, -0.9, z * 0.9), Vector3(1, 2.3, z), Vector3(-1, 2.3, z), WHITE)
	s.rod(Vector3(0, 0.5, -0.8), Vector3(0, 10.0, -0.8), 0.13, BRASS, 8); s.rod(Vector3(-2.8, 9.4, -0.8), Vector3(2.8, 9.4, -0.8), 0.09, BRASS, 6)
	for i in 8:
		var x := lerpf(-2.7, 2.7, i / 8.0); var x1 := lerpf(-2.7, 2.7, (i + 1) / 8.0); var c := YELLOW if i % 2 == 0 else BLACK
		s.quad(Vector3(x, 9.3, -0.8), Vector3(x1, 9.3, -0.8), Vector3(x1, 3.4, 0.4 + 0.3 * (i % 2)), Vector3(x, 3.4, 0.4 + 0.3 * ((i + 1) % 2)), c)
	s.tube([Vector3(0, 2.2, 4.4), Vector3(0, 3.6, 4.4), Vector3(0, 3.7, 3.4)], [0.16, 0.16, 0.16], BRASS, 8)

## The radar is a colander. It still works, which worries everybody.
static func _dish_foot(s: Shape) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		s.rod(Vector3(cos(a) * 4.0, 0, sin(a) * 4.0), Vector3(0, 9.0, 0), 0.22, STEEL, 8); s.rod(Vector3(cos(a) * 2.2, 4.0, sin(a) * 2.2), Vector3(cos(a + TAU / 3.0) * 2.2, 4.0, sin(a + TAU / 3.0) * 2.2), 0.10, STEEL, 5)
	s.tube([Vector3(0, 8.6, 0), Vector3(0, 10.0, 0)], [0.6, 0.5], RUST, 12)
	s.box(Vector3(5.6, 1.1, 0), Vector3(2.4, 2.2, 3.4), Color(0.30, 0.14, 0.32))

static func _dish(s: Shape) -> void:
	s.xf = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.18), Vector3(0, 2.6, 0))
	s.rough = 0.25
	var prof := []; var cols := []
	for i in 9:
		var a := i / 8.0 * PI * 0.42
		prof.append([sin(a) * 4.6, 1.6 - cos(a) * 1.9]); cols.append(STEEL if i % 2 == 0 else Color(0.20, 0.21, 0.22))
	s.lathe(Vector3.ZERO, prof, cols, 28)
	s.tube([Vector3(0, -0.2, 0), Vector3(0, 3.6, 0)], [0.08, 0.05], BRASS, 6); s.ball(Vector3(0, 3.7, 0), Vector3.ONE * 0.35, RED, 8)
	for x: float in [-1.0, 1.0]: s.tube([Vector3(4.4 * x, 1.0, 0), Vector3(5.6 * x, 1.2, 0.5), Vector3(5.6 * x, 1.2, -0.5), Vector3(4.4 * x, 1.0, 0)], [0.14, 0.14, 0.14, 0.14], STEEL, 6)
