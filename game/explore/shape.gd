extends RefCounted
## Collects simple solids and draped drawings into one mesh.
## Colour alpha up to 0.5 = glow at night (0.5 is full). Anything above, like the usual 1, means no glow.
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()        # roughness, glow by day
var xf := Transform3D.IDENTITY       # applied to everything until changed
var rough := 0.75
var day := 0.0

func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, na := Vector3.ZERO, nb := Vector3.ZERO, nd := Vector3.ZERO) -> void:
	var f := (d - a).cross(b - a).normalized()
	col.a = 0.0 if col.a > 0.55 else col.a * 2.0
	var k := 0
	for p: Vector3 in [a, b, d]:
		var m: Vector3 = [na, nb, nd][k]
		v.append(xf * p); n.append((xf.basis * (f if m == Vector3.ZERO else m)).normalized())
		c.append(col); u.append(Vector2(rough, day))
		k += 1

func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
	tri(a, b, d, col); tri(a, d, e, col)

## Box around a middle point. taper narrows the top.
func box(mid: Vector3, size: Vector3, col: Color, taper := 1.0, turn := Basis.IDENTITY) -> void:
	var h := size * 0.5
	var p := []
	for y: float in [-1.0, 1.0]:
		var t := taper if y > 0.0 else 1.0
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			p.append(mid + turn * Vector3(q.x * h.x * t, y * h.y, q.y * h.z * t))
	for i in 4:
		var j := (i + 1) % 4
		quad(p[i], p[j], p[j + 4], p[i + 4], col)
	quad(p[4], p[5], p[6], p[7], col); quad(p[3], p[2], p[1], p[0], col)

## Round tube through points with a radius at each. caps closes both ends.
func tube(pts: Array, radii: Array, col: Variant, sides := 10, caps := true) -> void:
	var rings := []
	var side := Vector3.ZERO
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO: side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - d * side.dot(d)).normalized()
		var up := side.cross(d)
		var r := []
		for k in sides:
			var a := TAU * k / sides
			var o := side * cos(a) + up * sin(a)
			r.append([pts[i] + o * float(radii[i]), o])
		rings.append(r)
	for i in rings.size() - 1:
		var cc: Color = col[mini(i, col.size() - 1)] if col is Array else col
		for k in sides:
			var a: Array = rings[i][k]; var b: Array = rings[i][(k + 1) % sides]
			var e: Array = rings[i + 1][k]; var f: Array = rings[i + 1][(k + 1) % sides]
			tri(a[0], e[0], f[0], cc, a[1], e[1], f[1]); tri(a[0], f[0], b[0], cc, a[1], f[1], b[1])
	if caps:
		for e in [0, rings.size() - 1]:
			if float(radii[e]) < 0.01: continue
			var cc: Color = (col[mini(e, col.size() - 1)] if col is Array else col)
			for k in sides: tri(pts[e], rings[e][k][0], rings[e][(k + 1) % sides][0], cc)

func rod(a: Vector3, b: Vector3, r: float, col: Color, sides := 6) -> void:
	tube([a, b], [r, r], col, sides)

func ball(mid: Vector3, r: Vector3, col: Color, seg := 14) -> void:
	var half := seg / 2
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * j / seg; var b := PI * i / half
		return Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
	for i in half:
		for j in seg:
			var q := [at.call(i, j), at.call(i, j + 1), at.call(i + 1, j + 1), at.call(i + 1, j)]
			var w := []
			for k in 4: w.append((q[k] / r).normalized())
			tri(mid + q[0] * r, mid + q[1] * r, mid + q[2] * r, col, w[0], w[1], w[2])
			tri(mid + q[0] * r, mid + q[2] * r, mid + q[3] * r, col, w[0], w[2], w[3])

## Lathe: profile of [radius, height] turned round +Y.
func lathe(mid: Vector3, prof: Array, col: Variant, sides := 24) -> void:
	for i in prof.size() - 1:
		var a: Array = prof[i]; var b: Array = prof[i + 1]
		var cc: Color = col[mini(i, col.size() - 1)] if col is Array else col
		var out := Vector2(b[1] - a[1], a[0] - b[0]).normalized()
		for k in sides:
			var p := Vector2.from_angle(TAU * k / sides); var q := Vector2.from_angle(TAU * (k + 1) / sides)
			var n0 := Vector3(p.x * out.x, out.y, p.y * out.x); var n1 := Vector3(q.x * out.x, out.y, q.y * out.x)
			var p0 := mid + Vector3(p.x * a[0], a[1], p.y * a[0]); var q0 := mid + Vector3(q.x * a[0], a[1], q.y * a[0])
			var p1 := mid + Vector3(p.x * b[0], b[1], p.y * b[0]); var q1 := mid + Vector3(q.x * b[0], b[1], q.y * b[0])
			if a[0] > 0.001: tri(p0, q0, q1, cc, n0, n1, n1)
			if b[0] > 0.001: tri(p0, q1, p1, cc, n0, n1, n0)

func size() -> int: return v.size()

func mesh() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV2] = u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

# ---- drawings on the ground

## strokes: [[points as Vector2 in metres, width], ...] around origin o. Returns a mesh whose vertices are relative to (o.x, 0, o.z).
static func drape(o: Vector3, turn: float, strokes: Array, col: Color, cell := 2.5, above := 0.25) -> ArrayMesh:
	var segs := []
	var box_ := Rect2()
	var first := true
	for s: Array in strokes:
		var p: PackedVector2Array = s[0]
		for i in p.size():
			var a := p[i].rotated(turn); var b := p[mini(i + 1, p.size() - 1)].rotated(turn)
			var r: float = s[1] * 0.5
			if i == p.size() - 1 and p.size() > 1: break
			segs.append([a, b, r])
			var q := Rect2(a.min(b) - Vector2(r, r), (a - b).abs() + Vector2(r, r) * 2.0)
			box_ = q if first else box_.merge(q)
			first = false
	box_ = box_.grow(cell)
	var nx := int(box_.size.x / cell) + 1; var nz := int(box_.size.y / cell) + 1
	var d := PackedFloat32Array(); d.resize((nx + 1) * (nz + 1)); d.fill(-99.0)
	for s: Array in segs:
		var lo: Vector2 = ((s[0] as Vector2).min(s[1]) - box_.position - Vector2.ONE * (s[2] + 2.0 * cell)) / cell
		var hi: Vector2 = ((s[0] as Vector2).max(s[1]) - box_.position + Vector2.ONE * (s[2] + 2.0 * cell)) / cell
		for j in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, nz) + 1):
			for i in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, nx) + 1):
				var p := box_.position + Vector2(i, j) * cell
				var k := j * (nx + 1) + i
				d[k] = maxf(d[k], s[2] - Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p))
	var v_ := PackedVector3Array(); var n_ := PackedVector3Array(); var c_ := PackedColorArray(); var u_ := PackedVector2Array(); var ix := PackedInt32Array()
	var id := {}
	var at := func(i: int, j: int) -> int:
		var k := j * (nx + 1) + i
		if not id.has(k):
			var p := box_.position + Vector2(i, j) * cell
			id[k] = v_.size()
			v_.append(Vector3(p.x, World.height_at(o.x + p.x, o.z + p.y) + above, p.y))
			n_.append(World.normal_at(o.x + p.x, o.z + p.y, 6.0)); c_.append(col); u_.append(Vector2(maxf(d[k], -cell * 1.5), 0))
		return id[k]
	for j in nz:
		for i in nx:
			var k := j * (nx + 1) + i
			if maxf(maxf(d[k], d[k + 1]), maxf(d[k + nx + 1], d[k + nx + 2])) < 0.0: continue
			var a: int = at.call(i, j); var b: int = at.call(i + 1, j); var e: int = at.call(i + 1, j + 1); var f: int = at.call(i, j + 1)
			ix.append_array([a, b, e, a, e, f])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v_; arr[Mesh.ARRAY_NORMAL] = n_; arr[Mesh.ARRAY_COLOR] = c_; arr[Mesh.ARRAY_TEX_UV2] = u_; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Capital letters as strokes on a 4 x 6 grid, y down.
const GLYPH := {
	"A": ["0,6 0,2 2,0 4,2 4,6", "0,4 4,4"], "B": ["0,0 0,6 3,6 4,5 4,4 3,3 0,3", "0,0 3,0 4,1 4,2 3,3"], "C": ["4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5"], "D": ["0,0 0,6 2.5,6 4,4.5 4,1.5 2.5,0 0,0"],
	"E": ["4,0 0,0 0,6 4,6", "0,3 3,3"], "F": ["4,0 0,0 0,6", "0,3 3,3"], "G": ["4,1 3,0 1,0 0,1 0,5 1,6 3,6 4,5 4,3 2.4,3"], "H": ["0,0 0,6", "4,0 4,6", "0,3 4,3"], "I": ["2,0 2,6"],
	"K": ["0,0 0,6", "4,0 0,3 4,6"], "L": ["0,0 0,6 4,6"], "M": ["0,6 0,0 2,3 4,0 4,6"], "N": ["0,6 0,0 4,6 4,0"], "O": ["1,0 3,0 4,1 4,5 3,6 1,6 0,5 0,1 1,0"], "P": ["0,6 0,0 3,0 4,1 4,2 3,3 0,3"],
	"R": ["0,6 0,0 3,0 4,1 4,2 3,3 0,3", "2,3 4,6"], "S": ["4,1 3,0 1,0 0,1 0,2 1,3 3,3 4,4 4,5 3,6 1,6 0,5"], "T": ["0,0 4,0", "2,0 2,6"], "U": ["0,0 0,5 1,6 3,6 4,5 4,0"], "V": ["0,0 2,6 4,0"],
	"W": ["0,0 1,6 2,3 3,6 4,0"], "Y": ["0,0 2,3 4,0", "2,3 2,6"], ",": ["2,5.5 1.4,7"], ".": ["2,5.8 2,6"], " ": []}

## Strokes for a line of text, letter height h, centred on at.
static func words(text: String, at: Vector2, h: float, w: float) -> Array:
	var out := []
	var k := h / 6.0
	var x := at.x - (text.length() * 5.6 - 1.6) * k * 0.5
	for ch in text:
		for s: String in GLYPH.get(ch, []):
			var p := PackedVector2Array()
			for q in s.split(" "): p.append(Vector2(x + float(q.get_slice(",", 0)) * k, at.y + (float(q.get_slice(",", 1)) - 3.0) * k))
			out.append([p, w])
		x += 5.6 * k
	return out

static func curve(pts: Array, steps := 8) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		for k in steps:
			out.append((pts[i] as Vector2).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], float(k) / steps))
	out.append(pts[-1])
	return out
