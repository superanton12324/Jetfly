extends RefCounted
## Crash checks against trees: preload("res://vegetation/tree_query.gd").hit(position, radius).
## Repeats the placement rules of scatter.glsl for the few cells around a point: change both together.
## Only the tree pass counts: bushes, hedges, orchards, young trees, reeds, grass and boulders never do.
# Per kind: half height, crown radius that counts, bare trunk share. Order as in build/models.py.
const HARD := {0: [10.7, 2.2, 0.1], 1: [7.6, 2.0, 0.1], 2: [9.1, 3.0, 0.45], 3: [8.2, 5.0, 0.25], 4: [9.4, 4.4, 0.25], 5: [7.8, 2.8, 0.25],
	6: [8.2, 4.4, 0.25], 7: [7.6, 4.8, 0.25], 8: [7.8, 3.0, 0.25], 9: [6.5, 2.5, 0.75], 10: [5.3, 2.5, 0.7], 11: [12.6, 6.5, 0.55], 12: [10.0, 5.5, 0.5],
	13: [3.0, 1.2, 0.3], 14: [4.0, 0.7, 0.0], 15: [6.0, 0.6, 0.0], 21: [5.7, 1.8, 0.0], 22: [7.1, 6.0, 0.25], 23: [10.2, 3.0, 0.55], 24: [6.3, 5.2, 0.2],
	25: [13.0, 1.8, 0.1], 26: [6.9, 3.2, 0.2], 27: [11.1, 2.4, 0.15], 28: [21.0, 11.0, 0.75], 29: [14.2, 4.4, 0.5]}
## Round basins of the water module (settling tanks): x, z, radius without plants.
const NO_GO := [Vector3(-2546, 6102, 22), Vector3(-2570, 6102, 22), Vector3(-6792, 12045, 22), Vector3(-6816, 12045, 22), Vector3(4504, -107, 22), Vector3(4528, -107, 22)]
const TALLEST := 46.0
const M := 0xffffffff

static var _noise: Image
static var _seed := 0
static var _cells := {}              # cells looked up before, the forest never changes

static func hit(pos: Vector3, radius: float) -> bool:
	if absf(pos.x) > World.HALF - 100.0 or absf(pos.z) > World.HALF - 100.0: return false
	if pos.y - radius > World.height_at(pos.x, pos.z) + TALLEST + 12.0: return false
	var reach := radius + 13.0      # the widest crown, and trees moved onto a hedge or road line
	for cz in range(floori((pos.z - reach) / 8.0), floori((pos.z + reach) / 8.0) + 1):
		for cx in range(floori((pos.x - reach) / 8.0), floori((pos.x + reach) / 8.0) + 1):
			var t := tree_in_cell(cx, cz)
			if t.is_empty(): continue
			var h: Array = HARD[t.kind]
			var top: float = t.pos.y + h[0] * 2.0 * t.scale
			if pos.y - radius > top or pos.y + radius < t.pos.y: continue
			var d := Vector2(pos.x - t.pos.x, pos.z - t.pos.z).length()
			var bare: float = t.pos.y + h[0] * 2.0 * t.scale * h[2]
			if d < radius + (h[1] * t.scale if pos.y + radius > bare else 0.35): return true
	return false

## {kind, pos, scale} of the hard plant in an 8 m cell, or {}.
static func tree_in_cell(cx: int, cz: int) -> Dictionary:
	var k := Vector2i(cx, cz)
	if not _cells.has(k):
		if _cells.size() > 4000: _cells.clear()
		_cells[k] = _find_tree(cx, cz)
	return _cells[k]

static func _find_tree(cx: int, cz: int) -> Dictionary:
	_seed = (((cx + 40000) * 73856093) & M) ^ (((cz + 40000) * 19349663) & M)
	var x := (cx + 0.5) * 8.0 + (_next() - 0.5) * 6.88
	var z := (cz + 0.5) * 8.0 + (_next() - 0.5) * 6.88
	_next()
	if _keep_clear(x, z): return {}
	var g := _ground(x, z)
	g.x = x; g.z = z
	var kind := _pick(g)
	if not HARD.has(kind): return {}
	x = g.x; z = g.z
	var crest := maxf(g.h - 0.25 * (World.height_at(x + 20.0, z) + World.height_at(x - 20.0, z) + World.height_at(x, z + 20.0) + World.height_at(x, z - 20.0)), 0.0)
	if crest > 4.5: return {}
	return {"kind": kind, "scale": g.scale, "pos": Vector3(x, g.h - 0.8 * crest - 0.12 - minf(g.slope, 1.2) * (0.9 if kind == 21 else 0.35) * g.scale, z)}

static var _land_b: Image
## The map of towns, moisture and clear ground. Until the world has one: only the clear circles of the landmarks.
static func land_b() -> Image:
	if World.land_b != null and World.land_b.get_width() > 4: return World.land_b
	if _land_b == null:
		_land_b = Image.create(2048, 2048, false, Image.FORMAT_RGBA8)
		_land_b.fill(Color(0, 0.4, 0, 0))
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/places.json")) if FileAccess.file_exists("res://landmarks/places.json") else null
		if d is Dictionary:
			for c: Array in d.get("clear", []):
				var i0 := (float(c[0]) / World.SIZE + 0.5) * 2048.0 - 0.5; var j0 := (float(c[1]) / World.SIZE + 0.5) * 2048.0 - 0.5; var r := float(c[2]) / 16.0
				for j in range(maxi(floori(j0 - r), 0), mini(ceili(j0 + r), 2047) + 1):
					for i in range(maxi(floori(i0 - r), 0), mini(ceili(i0 + r), 2047) + 1):
						if Vector2(i - i0, j - j0).length() <= r + 0.3: _land_b.set_pixel(i, j, Color(0, 0.4, 0, 1))
	return _land_b

## In vectors on purpose: they count in 32 bits like the GPU, and this hash shows every lost digit.
static func _hash(x: float, y: float) -> Vector2:
	var q := Vector3(x, y, x) * Vector3(0.1031, 0.1030, 0.0973)
	q -= q.floor()
	q += Vector3.ONE * q.dot(Vector3(q.y, q.z, q.x) + Vector3.ONE * 33.33)
	var o := (Vector2(q.x, q.x) + Vector2(q.y, q.z)) * Vector2(q.z, q.y)
	return o - o.floor()

## field_at() of terrain/terrain_fields.gdshaderinc.
static func field_at(x: float, z: float) -> Array:
	var wx := x + (sin(z * 0.0011) + 0.5 * sin(z * 0.0031 + 1.7)) * 70.0
	var wz := z + (sin(x * 0.0013 + 0.6) + 0.5 * sin(x * 0.0027)) * 70.0
	var c := cos(0.35); var s := sin(0.35)
	var q := Vector2(c * wx - s * wz, s * wx + c * wz)
	var row := floorf(q.y / 420.0)
	var r := _hash(row, 7.0)
	var w := 380.0 + 260.0 * r.y
	q.x += r.x * 600.0
	var id := Vector2(floorf(q.x / w), row)
	var lo := Vector2(id.x * w, row * 420.0); var size := Vector2(w, 420.0)
	var edge := minf(minf(q.x - lo.x, lo.x + size.x - q.x), minf(q.y - lo.y, lo.y + size.y - q.y))
	for i in 2:
		var h := _hash(id.x + i * 17.3, id.y + i * 17.3)
		if h.x < 0.22 * i: break
		var wide := size.x > size.y
		var part := 0.35 + 0.3 * h.y
		var along := (q.x - lo.x - size.x * part) if wide else (q.y - lo.y - size.y * part)
		var side := 1.0 if along >= 0.0 else 0.0
		edge = minf(edge, absf(along))
		if wide:
			lo.x += size.x * part * side; size.x *= lerpf(part, 1.0 - part, side)
		else:
			lo.y += size.y * part * side; size.y *= lerpf(part, 1.0 - part, side)
		id = id * 2.0 + Vector2(side, 31.0 + i)
	var o := _hash(id.x + 3.1, id.y + 3.1)
	return [o.x, o.y, edge]

static func _next() -> float:
	var s := (_seed * 747796405 + 2891336453) & M
	var w := (((s >> ((s >> 28) + 4)) ^ s) * 277803737) & M
	_seed = (w >> 22) ^ w
	return float(_seed >> 8) / 16777216.0

static func _nz(x: float, z: float, s: float) -> Color:
	if _noise == null:
		_noise = (load("res://terrain/tex/noise.res") as Texture2D).get_image()
		if _noise.is_compressed(): _noise.decompress()
	return _tap(_noise, x / s, z / s, true)

static func _tap(im: Image, u: float, v: float, wrap: bool) -> Color:
	var w := im.get_width(); var h := im.get_height()
	var x := u * w - 0.5; var y := v * h - 0.5
	var i := floori(x); var j := floori(y)
	var a := posmod(i, w) if wrap else clampi(i, 0, w - 1); var b := posmod(i + 1, w) if wrap else clampi(i + 1, 0, w - 1)
	var c := posmod(j, h) if wrap else clampi(j, 0, h - 1); var d := posmod(j + 1, h) if wrap else clampi(j + 1, 0, h - 1)
	return im.get_pixel(a, c).lerp(im.get_pixel(b, c), x - i).lerp(im.get_pixel(a, d).lerp(im.get_pixel(b, d), x - i), y - j)

static func _keep_clear(x: float, z: float) -> bool:
	var ax := absf(x); var az := absf(z)
	if ax < 1800.0 and az < 2500.0: return true
	return ax < 130.0 + 0.13 * maxf(az - 1500.0, 0.0) and az < 4600.0

static func _ground(x: float, z: float) -> Dictionary:
	var g := {"h": World.height_at(x, z)}
	var sx := (World.height_at(x + 8.0, z) - World.height_at(x - 8.0, z)) / 16.0
	var sz := (World.height_at(x, z + 8.0) - World.height_at(x, z - 8.0)) / 16.0
	var n1 := _nz(x, z, 5300.0); var n2 := _nz(z, x, 1130.0); var n4 := _nz(z, x, 37.0)
	var o := _nz(x, z, 211.0) + _nz(0.8 * x - 0.6 * z, 0.6 * x + 0.8 * z, 211.0 * 1.618)
	var n3 := [(o.r - 1.0) * 0.75 + 0.5, (o.g - 1.0) * 0.75 + 0.5, (o.b - 1.0) * 0.75 + 0.5, (o.a - 1.0) * 0.75 + 0.5]
	g.big = (n1.r - 0.5) * 1.3 + (n2.r - 0.5) * 0.9
	g.mid = (n2.g - 0.5) * 1.1 + (n3[0] - 0.5) * 1.1
	g.fine = (n3[3] - 0.5) + (n4.a - 0.5) * 0.8
	g.st0 = Vector2(sx, sz).length()
	g.slope = g.st0 * (1.0 + 0.5 * g.mid) + 0.10 * g.fine
	var u := x / World.SIZE + 0.5; var v := z / World.SIZE + 0.5
	var bu: float = u + (n2.r - 0.5) * 0.016 + (n3[0] - 0.5) * 0.004; var bv: float = v + (n2.g - 0.5) * 0.016 + (n3[1] - 0.5) * 0.004
	var a := _tap(World.biome_a, bu, bv, false); var b := _tap(World.biome_b, bu, bv, false)
	var w := [a.r * a.r, a.g * a.g, a.b * a.b, a.a * a.a, b.r * b.r, b.g * b.g, b.b * b.b, b.a * b.a]
	var sum := 0.0
	for i in 8: sum += w[i]
	for i in 8: w[i] /= maxf(sum, 1e-4)
	g.w = w
	var t := _tap(World.aux, u + (n3[1] - 0.5) * 0.0010, v + (n3[0] - 0.5) * 0.0010, false)
	g.tree = smoothstep(0.25, 0.62, t.a + 0.35 * g.mid * (1.0 if t.a >= 0.02 else 0.0) + 0.12 * g.fine)
	g.grove = clampf(0.5 + 1.1 * (n3[1] - 0.5) + 2.4 * (n2.r - 0.5), 0.0, 1.0)
	g.grove2 = n2.g * 0.8 + n3[0] * 0.4
	g.age = smoothstep(0.38, 0.72, n3[2] * 0.65 + n2.b * 0.5)
	g.gap = smoothstep(0.665, 0.70, n3[3] * 0.8 + n4.b * 0.25)
	g.clump = smoothstep(0.56, 0.72, n3[1] * 0.7 + n4.g * 0.45)
	g.level = maxf(_water(x, z), 0.0)
	var la := _tap(World.land_a, u, v, false); var lb := _tap(land_b(), u, v, false)
	g.road_w = la.g * 16.0
	g.road = 99.0 if la.r > 0.98 else la.r * 64.0 - g.road_w
	g.stream = 99.0 if la.b > 0.98 else la.b * 64.0 - la.a * 16.0
	g.town = lb.r; g.flow = lb.b; g.clear = lb.a > 0.3
	for c: Vector3 in NO_GO:
		if Vector2(x - c.x, z - c.y).length() < c.z: g.clear = true
	g.awet = t.r
	g.wet = maxf(t.r, lb.g * 1.05 - 0.05)
	return g

static func _water(x: float, z: float) -> float:
	var i := clampi(int((x / World.SIZE + 0.5) * World.water_res), 0, World.water_res - 1); var j := clampi(int((z / World.SIZE + 0.5) * World.water_res), 0, World.water_res - 1)
	return World._w[j * World.water_res + i]

static func _blocked(x: float, z: float, road: float) -> bool:
	var u := x / World.SIZE + 0.5; var v := z / World.SIZE + 0.5
	var a := _tap(World.land_a, u, v, false)
	return (a.r < 0.98 and a.r * 64.0 - a.g * 16.0 < road) or (a.b < 0.98 and a.b * 64.0 - a.a * 16.0 < 0.5) or _tap(land_b(), u, v, false).a > 0.3

static func _to_field_line(g: Dictionary, at: float, z: float) -> void:
	_move(g, Vector2(field_at(g.x + 1.5, g.z)[2] - at, field_at(g.x, g.z + 1.5)[2] - at), z - at)

static func _by_water(x: float, z: float, h: float) -> bool:
	for o: Vector2 in [Vector2(18, 0), Vector2(-18, 0), Vector2(0, 18), Vector2(0, -18)]:
		var l := _water(x + o.x, z + o.y)
		if l > 1.0 and l > World.height_at(x + o.x, z + o.y) and h < l + 5.0: return true
	return false

static func _move(g: Dictionary, d: Vector2, by: float) -> void:
	d /= maxf(d.length(), 1e-4)
	g.x += d.x * by; g.z += d.y * by
	g.h = World.height_at(g.x, g.z)

## First entry whose limit lies above a: [[0.4, kind], [1.0, kind]].
static func _of(a: float, list: Array) -> int:
	for e: Array in list:
		if a < e[0]: return e[1]
	return list[-1][1]

const LO := [0.75, 0.62, 0.36, 0.42, 0.55, 0.80, 0.95, 0.62]
const HI := [1.05, 0.90, 0.60, 0.75, 0.85, 1.15, 1.20, 0.90]
static func _pick(g: Dictionary) -> int:
	var b := _next(); var a := _next(); var t := _next(); var v := _next()
	var bio := 7; var acc := 0.0
	for i in 8:
		acc += g.w[i]
		if b < acc:
			bio = i; break
	var rock := smoothstep(LO[bio], HI[bio], g.slope)
	var wood: float = g.tree * (1.0 - rock)
	var clump: float = g.clump
	g.scale = 0.74 + 0.5 * v
	if g.clear or g.road < 3.0 or g.stream < 0.8 or g.h < g.level + 0.4: return -1
	if g.town > 0.10:
		wood *= 1.0 - smoothstep(0.10, 0.25, g.town)
		if t < 0.13 + 0.10 * clump and rock < 0.5:
			g.scale *= 0.72
			match bio:
				2, 3: return -1 if t > 0.12 else _of(a, [[0.5, 10], [0.8, 22], [1.0, 14]])
				4, 6: return _of(a, [[0.45, 9], [0.75, 10], [1.0, 12]])
				1, 5: return _of(a, [[0.4, 1], [0.75, 5], [1.0, 26]])
				7: return _of(a, [[0.4, 6], [0.7, 7], [0.85, 8], [1.0, 1]])
			return _of(a, [[0.35, 22], [0.55, 5], [0.75, 4], [0.80, 25], [0.9, 26], [1.0, 23]])
	var bank: bool = g.stream < 12.0 or (g.wet > 0.35 and g.h < g.level + 40.0 and _by_water(g.x, g.z, g.h))
	if bank and g.slope < 0.6 and t < (0.12 if bio == 2 else (0.25 if bio == 3 else 0.62)) * (0.25 + 0.75 * smoothstep(0.0, 0.5, clump + g.mid)):
		match bio:
			0: return _of(a, [[0.34, 26], [0.62, 24], [0.66, 25], [0.88, 5], [1.0, 22]])
			1, 5:
				g.scale *= 0.8; return _of(a, [[0.45, 26], [0.8, 5], [1.0, 1]])
			2, 3:
				g.scale *= 0.62; return _of(a, [[0.55, 22], [0.8, 25], [1.0, 24]])
			7: return _of(a, [[0.3, 24], [0.55, 26], [0.8, 8], [1.0, 6]])
		if g.h > 4.0: return _of(a, [[0.4, 29], [0.7, 10], [1.0, 12]])
	if (bio == 0 or bio == 7) and g.road < 9.0 and g.road_w > 2.2 and g.grove > 0.52 and wood < 0.5:
		if t > 0.80: return -1
		var u: float = g.x / World.SIZE + 0.5; var w: float = g.z / World.SIZE + 0.5; var e := 6.0 / World.SIZE; var la := World.land_a
		_move(g, Vector2(_tap(la, u + e, w, false).r - _tap(la, u - e, w, false).r, _tap(la, u, w + e, false).r - _tap(la, u, w - e, false).r), 4.6 - g.road)
		if _blocked(g.x, g.z, 3.0): return -1
		g.scale = 0.82 + 0.22 * v
		if bio == 7: return 8 if g.grove > 0.75 else 6
		return 25 if g.grove2 > 0.74 else (5 if g.grove > 0.75 else 4)
	var inside := smoothstep(0.12, 0.85, g.tree)
	var grown: float = lerpf(0.62, 1.12, g.age) * lerpf(0.55, 1.0, inside)
	wood *= 1.0 - 0.9 * g.gap
	match bio:
		0:
			if t < wood * 0.96:
				g.scale *= grown
				if g.wet > 0.72 and a < 0.7: return 26 if a < 0.45 else 5
				if g.grove2 > 0.70: return _of(a, [[0.5, 2], [0.74, 23], [0.88, 5], [1.0, 0]])
				if g.grove < 0.42: return _of(a, [[0.62, 3], [0.78, 4], [0.92, 5], [1.0, 23]])
				return _of(a, [[0.64, 4], [0.80, 3], [0.92, 5], [1.0, 0]])
			if g.w[0] >= 0.45 and smoothstep(0.10, 0.04, g.town) * smoothstep(0.17, 0.10, g.st0) * smoothstep(0.75, 0.55, g.awet) * smoothstep(-0.22, -0.05, g.big + 0.12) * smoothstep(0.45, 0.75, g.w[0]) * (1.0 - g.tree) > 0.35:
				var f := field_at(g.x, g.z)
				if f[2] < 8.0:
					if f[1] <= 0.4 or f[2] < 1.0: return -1
					var row := fposmod(f[1] * 7.0, 1.0) > 0.93
					if t > (0.92 if row else 0.05 + 0.5 * clump): return -1
					_to_field_line(g, f[2], 4.4)
					if _blocked(g.x, g.z, 3.0): return -1
					if row:
						g.scale = 0.72 + 0.2 * v; return 25
					g.scale *= 0.9
					return _of(a, [[0.45, 22], [0.6, 3], [0.8, 5], [0.9, 26], [1.0, 4]])
				return 22 if f[0] > 0.68 and t > 0.9965 and _hash(f[0] * 91.7, f[1] * 91.7).x <= 0.62 else -1
			if g.w[0] >= 0.45 and g.town <= 0.10 and smoothstep(0.55, 0.40, g.st0) * smoothstep(-0.30, -0.10, g.big) * (1.0 - g.tree) > 0.3:
				var f := field_at(g.x, g.z)
				if f[2] < 6.0 and f[1] > 0.3:
					if t > 0.04 + 0.42 * clump: return -1
					_to_field_line(g, f[2], 2.2)
					if _blocked(g.x, g.z, 3.0): return -1
					g.scale *= 0.8; return _of(a, [[0.4, 22], [0.65, 3], [0.85, 5], [1.0, 26]])
			if t > 0.996 - 0.075 * clump and rock < 0.4:
				if a > 0.5: g.scale *= 0.7
				return _of(a, [[0.5, 22], [0.66, 5], [0.8, 3], [0.92, 23], [1.0, 4]])
		1, 5:
			var top: float = smoothstep(1250.0, 1050.0, g.h + 120.0 * g.mid) if bio == 1 else smoothstep(720.0, 560.0, g.h)
			wood *= top
			g.scale *= lerpf(0.42, 1.0, top) * grown * (0.88 if bio == 5 else 1.0)
			if t < wood * 0.97:
				if a < 0.02 + 0.25 * g.gap: return 15
				if bio == 1 and g.h < 330.0 and g.grove < 0.5 and a > 0.4: return 4 if a < 0.75 else 5
				if bio == 1 and a > 0.12 and a < smoothstep(0.62, 0.80, g.grove + 0.3 * (1.0 - top)) * 0.85: return 27
				if g.grove2 > 0.72: return _of(a, [[0.45, 2], [0.65, 23], [1.0, 0]])
				if bio == 5 and g.grove > 0.55 and a > 0.35: return 5
				return 0 if a < 0.62 else 1
			if top > 0.5 and rock < 0.3 and t > 0.992 - 0.05 * clump:
				g.scale *= 0.8; return _of(a, [[0.45, 0], [0.7, 27], [0.9, 5], [1.0, 15]])
		2:
			if g.h < 60.0 or rock > 0.5: return -1
			if g.h > 210.0 and t < 0.02 + 0.10 * clump: return 13
			return 14 if t > 0.997 - 0.02 * g.flow and g.h > 90.0 else -1
		3:
			if t < wood * 0.7:
				g.scale *= 0.55; return _of(a, [[0.5, 2], [0.8, 23], [1.0, 15]])
			if rock > 0.6: return -1
			if t > 0.985 - 0.05 * clump: return 14 if a < 0.6 else 13
			if t > 0.9840 - 0.05 * clump and g.slope < 0.35:
				g.scale = 0.7 + 0.9 * v; return 21
		4:
			if g.h < 2.4: return -1
			if g.h < 14.0 and rock < 0.5: return (9 if a < 0.62 else 10) if t < 0.06 + 0.22 * clump + 0.55 * wood else -1
			if t < wood * 0.95:
				g.scale *= lerpf(0.8, 1.15, g.age) * lerpf(0.65, 1.0, inside)
				if a < 0.03 * inside:
					g.scale = 0.72 + 0.25 * v; return 28
				return _of(a, [[0.15, 9], [0.45, 11], [0.82, 12], [1.0, 29]])
			return 10 if t > 0.985 and rock < 0.8 else -1
		6:
			var cone := smoothstep(620.0, 1050.0, g.h + 260.0 * g.mid)
			wood *= 1.0 - cone
			if g.h < 3.5: return -1
			if t < wood * 0.96:
				if cone > 0.25 and a < cone:
					g.scale *= 0.9; return 15
				g.scale *= lerpf(0.75, 1.18, g.age) * lerpf(0.62, 1.0, inside)
				if g.h < 16.0 and a < 0.5: return 9
				if a < 0.085 * inside * (1.0 - cone):
					g.scale = 0.74 + 0.3 * v; return 28
				return _of(a, [[0.13, 10], [0.48, 11], [0.78, 12], [1.0, 29]])
			return (10 if a < 0.5 else 12) if t > 0.992 and cone < 0.1 and rock < 0.6 else -1
		7:
			if t < wood * 0.97:
				g.scale *= grown
				if g.grove2 > 0.62 and a < 0.7: return _of(a, [[0.36, 0], [0.55, 2], [1.0, 23]])
				if a < 0.015 + 0.15 * g.gap: return 15
				var k: float = g.grove + (a - 0.5) * 0.55
				return 27 if k > 0.86 else (6 if k < 0.36 else (7 if k < 0.62 else 8))
			if t > 0.994 - 0.04 * clump and rock < 0.5:
				g.scale *= 0.75; return _of(a, [[0.3, 6], [0.55, 8], [0.8, 23], [1.0, 7]])
	return -1
