extends RefCounted
## Everything along the roads: bridges, lamps, signs, poles, fences, power lines, bus stops, open places in towns, and the routes of the traffic. P is the placer.
const Lay = preload("res://settlements/layout.gd")

static func v2(a: Array) -> Vector2: return Vector2(a[0], a[2])

static func all(P) -> void:
	var n = 0
	for e: Dictionary in P.land.roads:
		P.r.seed = 77000 + n * 131; n += 1
		if not e.has("fixed"):
			for b: Array in e.bridges: bridge(P, e, int(b[0]), int(b[1]))
			beside(P, e, n)
	P.r.seed = 5
	for l: Array in P.land.power: power(P, l)
	for t: Dictionary in P.land.towns: town(P, t)
	traffic(P)

## Points every `step` metres: [position with road height, direction, on a bridge].
static func walk(e: Dictionary, step: float, start = 0.0) -> Array:
	var a = []; var left = start; var pts: Array = e.points
	for i in range(1, pts.size()):
		var p = Vector3(pts[i - 1][0], pts[i - 1][1], pts[i - 1][2]); var q = Vector3(pts[i][0], pts[i][1], pts[i][2])
		var l = Vector2(q.x - p.x, q.z - p.z).length()
		if l < 0.01: continue
		var on = false
		for b: Array in e.bridges: on = on or (i > b[0] and i <= b[1])
		while left <= l:
			a.append([p.lerp(q, left / l), Vector2(q.x - p.x, q.z - p.z) / l, on]); left += step
		left -= l
	return a

# ---- bridges
static func _quad(m: Array, p: Array, n: Vector3, uv: Array, layer: float, tint: float, sky = 1.0) -> void:
	var b: int = m[0].size()
	for i in 4:
		m[0].append(p[i]); m[1].append(n); m[2].append(uv[i]); m[3].append(Vector2(layer, sky)); m[4].append(Color(tint, tint, tint, 0.0))
	var flip: bool = (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0
	m[5].append_array([b, b + 2, b + 1, b, b + 3, b + 2] if flip else [b, b + 1, b + 2, b, b + 2, b + 3])

static func _box(m: Array, c: Vector3, x: Vector3, y: Vector3, z: Vector3, layer: float, tint: float) -> void:
	for e: Array in [[x, y, z], [-x, y, z], [z, y, x], [-z, y, x], [y, x, z]]:
		var n: Vector3 = e[0]; var u: Vector3 = e[2]; var v: Vector3 = e[1]
		var U = u.length(); var V = v.length()
		_quad(m, [c + n - u - v, c + n + u - v, c + n + u + v, c + n - u + v], n.normalized(), [Vector2(-U, V), Vector2(U, V), Vector2(U, -V), Vector2(-U, -V)], layer, tint)

static func bridge(P, e: Dictionary, i0: int, i1: int) -> void:
	var pts = []
	for i in range(i0, i1 + 1): pts.append(Vector3(e.points[i][0], e.points[i][1], e.points[i][2]))
	if pts.size() < 2: return
	# reach a little into both banks
	var a: Vector3 = (pts[0] - pts[1]).normalized(); var z: Vector3 = (pts[-1] - pts[-2]).normalized()
	pts[0] += Vector3(a.x, 0, a.z) * 2.5; pts[-1] += Vector3(z.x, 0, z.z) * 2.5
	var o: Vector3 = pts[0]
	var m = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var wood: bool = e.kind == "track"
	var w: float = e.width * 0.5 + (0.35 if wood else 0.9); var thick = 0.45 if wood else 0.85
	var deck = 8.0 if wood else 14.0; var side = 8.0 if wood else 1.0
	var s = 0.0; var since = 8.0
	var frames = []
	for i in pts.size():
		var d: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]; d.y = 0
		frames.append(d.normalized().cross(Vector3.UP))
	for i in pts.size() - 1:
		var p: Vector3 = pts[i] - o + Vector3.UP * 0.10; var q: Vector3 = pts[i + 1] - o + Vector3.UP * 0.10
		var rp: Vector3 = frames[i]; var rq: Vector3 = frames[i + 1]; var l = p.distance_to(q); var f = (q - p) / l
		var up = frames[i].cross(f).normalized() as Vector3
		if up.y < 0: up = -up
		var dn = Vector3.DOWN * thick
		_quad(m, [p - rp * w, p + rp * w, q + rq * w, q - rq * w], up, [Vector2(-w, s), Vector2(w, s), Vector2(w, s + l), Vector2(-w, s + l)], deck, 0.13 if not wood else 0.36)
		_quad(m, [p - rp * w + dn, p + rp * w + dn, q + rq * w + dn, q - rq * w + dn], -up, [Vector2(-w, s), Vector2(w, s), Vector2(w, s + l), Vector2(-w, s + l)], side, 0.3, 0.3)
		for k in [-1.0, 1.0]:
			var a0: Vector3 = p + rp * w * k; var b0: Vector3 = q + rq * w * k
			_quad(m, [a0 + dn, b0 + dn, b0 + Vector3.UP * 0.2, a0 + Vector3.UP * 0.2], rp * k, [Vector2(s, thick), Vector2(s + l, thick), Vector2(s + l, -0.2), Vector2(s, -0.2)], side, 0.5 if not wood else 0.34)
			if not wood:      # raised kerb
				var a1: Vector3 = a0 - rp * 0.55 * k; var b1: Vector3 = b0 - rq * 0.55 * k; var h = Vector3.UP * 0.2
				_quad(m, [a0 + h, b0 + h, b1 + h, a1 + h], up, [Vector2(s, 0), Vector2(s + l, 0), Vector2(s + l, 0.55), Vector2(s, 0.55)], 1.0, 0.55)
				_quad(m, [a1, b1, b1 + h, a1 + h], -rp * k, [Vector2(s, 0), Vector2(s + l, 0), Vector2(s + l, 0.2), Vector2(s, 0.2)], 1.0, 0.45)
			# railing
			var cnt = maxi(1, roundi(l / 2.2)); var in_: Vector3 = rp * -0.12 * k
			for g in cnt + 1: _box(m, a0.lerp(b0, float(g) / cnt) + in_ + Vector3.UP * 0.62, f * 0.06, Vector3.UP * 0.5, rp * 0.06, 8.0 if wood else 12.0, 0.36 if wood else 0.5)
			for h in [0.55, 1.08]: _box(m, a0.lerp(b0, 0.5) + in_ + Vector3.UP * h, f * l * 0.5, Vector3.UP * 0.05, rp * 0.045, 8.0 if wood else 12.0, 0.4 if wood else 0.55)
		# piers down to the bed
		var gap = 7.0 if wood else 15.0
		var t = gap - since
		while t < l:
			var c = p + f * t; var g: float = P.gy(c.x + o.x, c.z + o.z) - o.y
			if c.y - g > 1.8:
				var hh = (c.y - thick - g + 2.0) * 0.5
				if wood:
					for k in [-0.7, 0.7]: _box(m, Vector3(c.x, g - 2.0 + hh, c.z) + rp * w * k, f * 0.14, Vector3.UP * hh, rp * 0.14, 9.0, 0.3)
				else: _box(m, Vector3(c.x, g - 2.0 + hh, c.z), f * 0.45, Vector3.UP * hh, rp * w * 0.72, 1.0, 0.42)
			t += gap
		since = l - (t - gap)
		s += l
		var mid: Vector3 = (p + q) * 0.5 + o
		var cell = Vector2i(floori(mid.x / 1024.0), floori(mid.z / 1024.0))
		if not P.out.solid.has(cell): P.out.solid[cell] = []
		P.out.solid[cell].append([mid.x, mid.y - thick * 0.5, mid.z, w * 2.0, thick + 0.4, l, atan2(f.x, f.z)])
	for i in [0, pts.size() - 1]:      # abutments
		var f: Vector3 = frames[i].cross(Vector3.UP)
		_box(m, pts[i] - o + Vector3.DOWN * 3.2, f * 1.6, Vector3.UP * 3.1, frames[i] * (w + 0.25), 0.0 if not wood else 9.0, 0.42)
	P.out.bridge[o] = m
	P.counts["bridges"] = P.counts.get("bridges", 0) + 1

# ---- along the road
static func beside(P, e: Dictionary, n: int) -> void:
	var half: float = e.width * 0.5
	if e.has("town"):
		var k = 0
		for a: Array in walk(e, 32.0, 10.0):
			k += 1
			if a[2]: continue
			lamp(P, Vector2(a[0].x, a[0].z), a[1], half, 1.0 if k % 2 else -1.0)
		return
	if e.kind == "track":
		gates(P, e)
		return
	# wooden poles along some roads, always on the same side
	var steps = walk(e, 46.0, 20.0); var side = 1.0 if n % 2 else -1.0; var last = Vector3.INF; var run = 0
	for a: Array in steps:
		if run <= 0: run = P.r.randi_range(14, 40) * (1 if P.chance(0.42) else -1)
		var on = run > 0
		run += -1 if run > 0 else 1
		if run == 0: last = Vector3.INF
		var d: Vector2 = a[1]; var p = Vector2(a[0].x, a[0].z) + d.orthogonal() * -side * (half + 4.5)
		if not on or a[2] or P.in_lot(p, 1.5) or P.stream_gap(p) < 1.5 or P.road_gap(p) < 1.5: last = Vector3.INF; continue
		var g: Vector3 = P.gp(p)
		var yaw = atan2(-d.x, -d.y) + PI * 0.5
		P.prop("wood_pole", Transform3D(Basis(Vector3.UP, yaw + PI * 0.5), g))
		var cell = Vector2i(floori(g.x / 1024.0), floori(g.z / 1024.0))
		if not P.out.solid.has(cell): P.out.solid[cell] = []
		P.out.solid[cell].append([g.x, g.y + 4.7, g.z, 0.5, 9.4, 0.5, 0.0])
		if last != Vector3.INF and last.distance_to(g) < 75.0:
			var r3 = Vector3(-d.y, 0, d.x)
			for w in [[-0.9, 8.6], [0.9, 8.6], [0.0, 9.2]]: wire(P, last + r3 * w[0] + Vector3.UP * w[1], g + r3 * w[0] + Vector3.UP * w[1], 0.9, 0.012)
		last = g
	pasture(P, e, half)
	# signs
	var fine = walk(e, 12.0)
	for t: Dictionary in P.land.towns:
		var c = v2(t.center); var was = -1.0
		for a: Array in fine:
			var d = Vector2(a[0].x, a[0].z).distance_to(c) - t.radius * 0.92
			if was != -1.0 and signf(d) != signf(was) and not a[2]:
				var dir: Vector2 = a[1] * (1.0 if d < 0 else -1.0)      # driving into town
				var p = Vector2(a[0].x, a[0].z) + Vector2(-dir.y, dir.x) * (half + 1.6)
				P.prop("sign_town", Transform3D(Basis(Vector3.UP, atan2(dir.y, -dir.x)), P.gp(p)))
				P.prop("sign_round", Transform3D(Basis(Vector3.UP, atan2(dir.y, -dir.x)), P.gp(p + dir * 14.0)))
			was = d if d != 0.0 else 0.1
	if fine.size() > 6:
		for a: Array in [fine[2], fine[-3]]:
			if a[2]: continue
			var p = Vector2(a[0].x, a[0].z) + Vector2(-a[1].y, a[1].x) * (half + 2.0)
			if P.road_gap(p) > 0.4 and not P.in_lot(p, 1.0): P.prop("sign_way", Transform3D(Basis(Vector3.UP, atan2(a[1].y, -a[1].x)), P.gp(p)))

static func lamp(P, p: Vector2, d: Vector2, half: float, side: float) -> void:
	var r = Vector2(-d.y, d.x) * side
	var q = p + r * (half + 0.9)
	if P.road_gap(q) < 0.25 or P.in_lot(q, -1.5): return
	var x = Vector3(-r.x, 0, -r.y)
	var t = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), P.gp(q))
	P.prop("lamp_post", t)
	var warm: Color = Color(1.0, 0.56, 0.22) if P.chance(0.75) else Color(1.0, 0.86, 0.68)
	P.glow(t * Vector3(1.8, 6.6, 0), warm * 1.1, 0.5)
	var under = t * Vector3(1.8, 0, 0); var g: float = P.gy(under.x, under.z); var nn = World.normal_at(under.x, under.z, 6.0)
	var b = Basis(Vector3(1, -nn.x / nn.y, 0) * 24.0, Vector3.UP, Vector3(0, -nn.z / nn.y, 1) * 24.0)
	P._push(P.out.pool, 1024.0, 0, Transform3D(b, Vector3(under.x, g + 0.18, under.z)), Color(1, 1, 1, 1))

static func gates(P, e: Dictionary) -> void:
	if not P.chance(0.5): return
	var w = walk(e, 30.0, 25.0)
	if w.size() < 3: return
	var a: Array = w[1]; var p = Vector2(a[0].x, a[0].z) + Vector2(-a[1].y, a[1].x) * (e.width * 0.5 + 2.6)
	if a[2] or P.in_lot(p, 2.0) or P.stream_gap(p) < 2.0 or P.road_gap(p) < 1.0: return
	P.prop("gate", Transform3D(Basis(Vector3.UP, atan2(a[1].x, a[1].y)), P.gp(p)))

## Wire fences where animals would graze beside the road.
static func pasture(P, e: Dictionary, half: float) -> void:
	for side in [-1.0, 1.0]:
		var last = Vector2.INF; var run = 0; var count = 0
		for a: Array in walk(e, 6.0):
			if run == 0: run = P.r.randi_range(40, 120) * (1 if P.chance(0.38) else -1)
			var on = run > 0
			run += -1 if run > 0 else 1
			var p = Vector2(a[0].x, a[0].z) + Vector2(-a[1].y, a[1].x) * side * (half + 6.0)
			var ok: bool = on and not a[2] and P.road_gap(p) > 3.5 and P.stream_gap(p) > 1.5 and not P.in_lot(p, 3.0) and World.water_level_at(p.x, p.y) < -900.0
			if ok:
				var b = World.biome_at(p.x, p.y)
				ok = b[0] + b[1] + b[3] + b[5] + b[7] > 0.6 and World.normal_at(p.x, p.y, 6.0).y > 0.9
			if ok and last != Vector2.INF:
				count += 1
				if count % 34 == 20: P.prop("gate", Transform3D(Basis(Vector3.UP, atan2((p - last).x, (p - last).y)), P.gp((p + last) * 0.5)))
				else: P.fence("field_fence", last, p, 6.0)
			last = p if ok else Vector2.INF

# ---- wires
static func wire(P, a: Vector3, b: Vector3, sag: float, radius: float) -> void:
	var cell = Vector2i(floori(a.x / 1024.0), floori(a.z / 1024.0))
	if not P.out.wire.has(cell): P.out.wire[cell] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var m: Array = P.out.wire[cell]; var o = Vector3(cell.x * 1024.0, 0, cell.y * 1024.0); var n = clampi(ceili(a.distance_to(b) / 16.0), 3, 14); var base: int = m[0].size()
	for i in n + 1:
		var t = float(i) / n; var p = a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)
		var dir = (b - a + Vector3.DOWN * sag * 4.0 * (1.0 - 2.0 * t)).normalized()
		for s in [-1.0, 1.0]: m[0].append(p - o); m[1].append(dir); m[2].append(Vector2(s, radius))
		if i < n:
			var k = base + i * 2
			m[3].append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])

static func power(P, l: Array) -> void:
	var tops = []
	for i in l.size():
		var p = Vector2(l[i][0], l[i][1])
		var q = Vector2(l[mini(i + 1, l.size() - 1)][0], l[mini(i + 1, l.size() - 1)][1]); var o = Vector2(l[maxi(i - 1, 0)][0], l[maxi(i - 1, 0)][1])
		var d = (q - o).normalized(); var t = Transform3D(Basis(Vector3(-d.y, 0, d.x), Vector3.UP, Vector3(-d.y, 0, d.x).cross(Vector3.UP)), P.gp(p))
		P.prop("mast", t)
		var cell = Vector2i(floori(p.x / 1024.0), floori(p.y / 1024.0))
		if not P.out.solid.has(cell): P.out.solid[cell] = []
		P.out.solid[cell].append([p.x, t.origin.y + 17.0, p.y, 2.6, 34.0, 2.6, 0.0])
		tops.append(t)
	for i in tops.size() - 1:
		for w in [[-6.5, 24.0, 0.022], [6.5, 24.0, 0.022], [-4.5, 29.5, 0.022], [4.5, 29.5, 0.022], [0.0, 35.0, 0.014]]:
			var a: Vector3 = tops[i] * Vector3(w[0], w[1], 0); var b: Vector3 = tops[i + 1] * Vector3(w[0], w[1], 0)
			var sag = a.distance_to(b) * (0.028 if w[1] < 34.0 else 0.018)
			for k in range(1, 10):      # keep clear of hills between the masts
				var c = a.lerp(b, k / 10.0); var u: float = 4.0 * k / 10.0 * (1.0 - k / 10.0)
				sag = minf(sag, maxf((c.y - P.gy(c.x, c.z) - 7.0) / u, 0.5))
			wire(P, a, b, sag, w[2])

# ---- open places
static func site(P, c: Vector2, r0: float, r1: float, hx: float, hz: float, flat: float) -> Array:
	var best = []; var score = INF
	for k in 500:
		var p: Vector2 = c + Vector2.from_angle(P.r.randf() * TAU) * P.r.randf_range(r0, r1); var yaw: float = P.r.randf() * PI
		var x = Vector2(cos(yaw), -sin(yaw)); var z = Vector2(-x.y, x.x); var lo = INF; var hi = -INF; var ok = true
		for i in range(-2, 3):
			for j in range(-3, 4):
				var q = p + x * hx * i * 0.5 + z * hz * j / 3.0; var h: float = P.gy(q.x, q.y)
				lo = minf(lo, h); hi = maxf(hi, h)
				if hi - lo > flat or P.road_gap(q) < 2.0 or P.stream_gap(q) < 4.0 or P.in_lot(q, 1.5) or World.water_level_at(q.x, q.y) > -900.0: ok = false; break
			if not ok: break
		if not ok: continue
		for s: Vector3 in P._taken:
			if Vector2(s.x, s.y).distance_to(p) < s.z + maxf(hx, hz): ok = false
		var v: float = (hi - lo) * 60.0 + p.distance_to(c)
		if ok and v < score: score = v; best = [p, x, yaw]
	if not best.is_empty(): P._taken.append(Vector3(best[0].x, best[0].y, maxf(hx, hz)))
	return best

static func town(P, t: Dictionary) -> void:
	var c = v2(t.center); var big: bool = t.id in ["kingsford", "saltmouth"]; var dry: bool = t.region in ["desert", "canyon"]
	if t.radius > 150.0 and t.region != "coast":
		var s = site(P, c, 40.0, t.radius * 1.25, 37.0, 56.0, 2.6)
		if not s.is_empty():
			P.patch(3 if not dry else 5, s[0], s[1], 36.0, 55.0)
			var f = Transform3D(Basis(Vector3(s[1].x, 0, s[1].y), Vector3.UP, Vector3(s[1].x, 0, s[1].y).cross(Vector3.UP)), Vector3(s[0].x, 0, s[0].y))
			for k in 8: P.tree(P.pick(P.TREES[t.region]), Lay.at(f, 40.0, -50.0 + 14.0 * k), 0.9)
			for k in [[-39.0, -50.0], [-39.0, 50.0], [39.0, -52.0], [39.0, 52.0]]:
				if big: P.glow(P.gp(Lay.at(f, k[0], k[1]), 12.0), Color(0.85, 0.92, 1.0), 1.1)
			P.counts["pitch"] = P.counts.get("pitch", 0) + 1
	for k in (4 if big else 1):
		var s = site(P, c, 15.0, t.radius * 0.9, 11.0, 11.0, 1.6)
		if s.is_empty(): continue
		var f = Transform3D(Basis(Vector3(s[1].x, 0, s[1].y), Vector3.UP, Vector3(s[1].x, 0, s[1].y).cross(Vector3.UP)), Vector3(s[0].x, 0, s[0].y))
		P.prop("playground", Lay.on(P, f, 0, 0))
		for q in 5: P.tree(P.pick(P.TREES[t.region]), Lay.at(f, P.r.randf_range(-13, 13), 12.5 * (1 if q % 2 else -1)), 0.9)
	var s = site(P, c, t.radius * 0.5, t.radius * 1.3, 11.0, 11.0, 3.0)
	if not s.is_empty() and t.radius > 200.0:
		var f = Transform3D(Basis(Vector3(s[1].x, 0, s[1].y), Vector3.UP, Vector3(s[1].x, 0, s[1].y).cross(Vector3.UP)), Vector3(s[0].x, 0, s[0].y))
		var w = Lay.on(P, f, 0, 0); P.building("water_tower", w, P.style("steel_white", "steel", "blue"), true)
		P.glow(w * Vector3(0, P.box("water_tower").end.y + 0.5, 0), Color(1, 0.1, 0.05), 0.6)
	# bus stops
	var n = 0
	for e: Dictionary in P.land.roads:
		if e.has("fixed") or e.kind == "track" or n >= (8 if big else 2): continue
		for a: Array in walk(e, 90.0, 30.0):
			var p = Vector2(a[0].x, a[0].z)
			if a[2] or n >= (8 if big else 2) or p.distance_to(c) > t.radius: continue
			var r = Vector2(-a[1].y, a[1].x); var q = p + r * (e.width * 0.5 + 1.9)
			if P.in_lot(q, 1.0) or P.road_gap(q) < 0.8: continue
			var x = Vector3(-r.x, 0, -r.y)
			P.prop("bus_stop", Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), P.gp(q, 0.05))); n += 1; break
	# rows of trees along the streets
	if t.region in ["grass", "autumn", "coast", "desert"]:
		for e: Dictionary in P.land.roads:
			if not e.has("town") or e.town != t.id: continue
			if not P.chance(0.45): continue
			for a: Array in walk(e, 17.0, 6.0):
				var side: float = 1.0 if P.chance(0.5) else -1.0; var q = Vector2(a[0].x, a[0].z) + Vector2(-a[1].y, a[1].x) * side * (e.width * 0.5 + 2.1)
				if a[2] or P.in_lot(q, 0.6) or P.road_gap(q) < 1.6: continue
				P.tree({"grass": "oak_f", "autumn": "maple_red", "coast": "palm_a", "desert": "palm_b"}[t.region], q, 0.7)

static func house_at(P, f: Transform3D, id: String, x: float, z: float) -> void:
	P.prop(id, Lay.on(P, f, x, z))

# ---- traffic
## Joins roads end to end, straightest first, then sends cars out on the right and back on the other side.
static func traffic(P) -> void:
	var segs = []
	for e: Dictionary in P.land.roads:
		if e.has("fixed") or e.kind == "track": continue
		var w = walk(e, 10.0)
		if w.size() > 9: segs.append({"p": w, "half": e.width * 0.5, "kind": e.kind, "used": false})
	for s: Dictionary in segs:
		if s.used: continue
		s.used = true
		var line: Array = s.p.duplicate(); var half: float = s.half
		for turn in 2:
			var go = true
			while go and line.size() < 900:
				go = false
				var end: Array = line[-1]; var best = null; var bd = 0.55; var rev = false
				for q: Dictionary in segs:
					if q.used or (q.kind == "street") != (s.kind == "street"): continue
					for k in 2:
						var e: Array = q.p[0] if k == 0 else q.p[-1]
						var dist = Vector2(e[0].x - end[0].x, e[0].z - end[0].z).length()
						if dist > 16.0: continue
						var dot: float = end[1].dot(e[1] * (1.0 if k == 0 else -1.0))
						if dot > bd: bd = dot; best = q; rev = k == 1
				if best != null:
					best.used = true; go = true; half = minf(half, best.half)
					var add: Array = best.p.duplicate()
					if rev: add.reverse(); add = add.map(func(a): return [a[0], -a[1], a[2]])
					line.append_array(add.slice(1))
			line.reverse(); line = line.map(func(a): return [a[0], -a[1], a[2]])
		route(P, line, half, s.kind)

static func route(P, line: Array, half: float, kind: String) -> void:
	var first: int = P.out.path.size() / 4; var n = line.size()
	var lo = Vector3.INF; var hi = -Vector3.INF; var pts = []
	for back in 2:
		for k in n:
			var a: Array = line[k if back == 0 else n - 1 - k]; var d: Vector2 = a[1] * (1.0 if back == 0 else -1.0)
			var p = Vector2(a[0].x, a[0].z) + Vector2(-d.y, d.x) * half * 0.48
			var y: float = a[0].y + 0.12 if a[2] else maxf(P.gy(p.x, p.y), a[0].y - 0.3) + 0.05
			pts.append(Vector3(p.x, y, p.y))
	for i in pts.size():
		var p: Vector3 = pts[i]; var near_end = mini(i % n, n - 1 - i % n)
		P.out.path.append_array([p.x, p.y, p.z, clampf((near_end - 1) / 3.0, 0.0, 1.0)]); lo = lo.min(p); hi = hi.max(p)
	var long = pts.size() * 10.0
	var cars = maxi(1, int(long / {"main": 420.0, "country": 750.0}.get(kind, 330.0)))
	if kind == "street" and P.chance(0.35): return
	var speed: float = {"main": 21.0, "country": 17.0}.get(kind, 9.0)
	var types = {}
	for i in cars:
		var id: String = P.pick(P.CARS) if kind == "street" or P.chance(0.8) else P.pick(["lorry", "lorry", "bus"])
		if not types.has(id): types[id] = PackedFloat32Array()
		var share: float = (i + P.r.randf_range(0.0, 0.8)) / cars
		types[id].append_array([first, speed / 10.0, 0, 0, pts.size(), 0, 1, 0, share, 0, 0, 1, P.r.randi() % 8, 0, P.acc_i[P.pick(P.CAR_COLS)] if id != "bus" else P.acc_i[P.pick(["red", "blue", "yellow"])], P.r.randf()])
	P.out.cars[first] = {"types": types, "lo": lo, "hi": hi}
	P.counts["moving"] = P.counts.get("moving", 0) + cars
