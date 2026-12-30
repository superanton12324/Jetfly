extends RefCounted
## Turns the hints of a challenge into a flyable line with rings, on whatever maps are loaded:
## hints -> line on the ground plan -> wide enough turns -> height profile above ground and obstacles -> rings.
## check() lists what is wrong with the result, empty when all is well.

const DS := 30.0                  # metres between points of the line
const G := 9.81
const LIMIT := 15400.0            # the flight model turns the jet back near the edge
## Height above the foot (or deck) of landmarks that are tall. Others count as 25 m.
const TALL := {"turbine": 150.0, "arch": 112.0, "lighthouse": 50.0, "observatory": 35.0, "cable_car": 60.0, "ski": 30.0,
	"canyon_bridge": 45.0, "fjord_bridge": 78.0, "balloons": 0.0, "mine": 45.0, "viaduct": 20.0, "dam": 20.0, "tower": 60.0}

var line := PackedVector3Array()
var rings: Array[Dictionary] = []     # {pos, dir, radius, at (index in line)}
var start := Transform3D.IDENTITY
var ring_radius := 45.0
var speed := 200.0
var limit_g := 7.0
var turn_g := 3.0
var floor_gap := 28.0                 # free metres under a ring: room for trees
var pinned := {}                      # index -> gap from places.json

static var _json := {}

static func json(path: String) -> Dictionary:
	if not _json.has(path):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_json[path] = d if d is Dictionary else {}
	return _json[path]

static func from_hints(c: Dictionary) -> RefCounted:
	var o: RefCounted = load("res://challenges/course.gd").new()
	o._build(c)
	return o

## What the menu needs without building anything.
func to_baked() -> Dictionary:
	var f := -start.basis.z
	return {"gates": rings.map(func(r): return [snappedf(r.pos.x, 1.0), snappedf(r.pos.y, 1.0), snappedf(r.pos.z, 1.0)]),
		"start": [snappedf(start.origin.x, 0.1), snappedf(start.origin.y, 0.1), snappedf(start.origin.z, 0.1), snappedf(rad_to_deg(atan2(f.x, -f.z)), 0.01)]}

func length() -> float:
	return maxf(line.size() - 1, 0) * DS

var crest := 0.7                 # less makes the line fly higher after a hill

func _build(c: Dictionary) -> void:
	var h: Dictionary = c.course
	speed = c.speed
	ring_radius = h.get("ring", 45.0)
	floor_gap = h.get("floor", 28.0)
	var plan := PackedVector3Array()      # x, height above ground, z
	crest = h.get("crest", 0.7)
	var follow: String = h.get("follow", "")
	if h.has("spiral"):
		plan = _spiral(h.spiral)
	elif follow.begins_with("route:"):
		plan = _route(follow.trim_prefix("route:"), h)
	elif h.has("via"):
		plan = _through_places(h)
	if plan.is_empty():
		for p in h.points:
			plan.append(Vector3(p[0], p[2], p[1]))
		if follow == "low":
			plan = _low_ground(plan)
	plan = _curve(plan)
	_pin(plan)
	turn_g = h.get("g", 3.0)
	plan = _widen(plan, speed * speed / (G * sqrt(turn_g * turn_g - 1.0)))
	_lift_bends(plan, h.get("lift", 0.0))
	_heights(plan)
	_place_rings(h.get("spacing", 1000.0))
	var d := (line[3] - line[0]).normalized()
	start = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), line[0])

# ---- ground plan

## Winds inwards, then a half circle through the middle and straight on.
func _spiral(s: Dictionary) -> PackedVector3Array:
	var o := PackedVector3Array()
	var c := Vector2(s.center[0], s.center[1])
	var n := int(s.turns * 24.0)
	var u := Vector2.RIGHT
	for i in n + 1:
		var t := float(i) / n
		u = Vector2.from_angle(deg_to_rad(s.start_deg) - t * s.turns * TAU)
		var p: Vector2 = c + u * lerpf(s.from, s.to, t)
		o.append(Vector3(p.x, s.agl, p.y))
	var half: float = s.to * 0.5
	for i in range(1, 11):
		var q: Vector2 = c + u * half + (u * half).rotated(-PI * i / 10.0)
		o.append(Vector3(q.x, s.agl, q.y))
	var on: Vector2 = c + u.rotated(PI * 0.5) * float(s.exit)
	o.append(Vector3(on.x, s.agl, on.y))
	return o

func _route(id: String, h: Dictionary) -> PackedVector3Array:
	var o := PackedVector3Array()
	var r: Dictionary = json("res://world/routes.json").get(id, {})
	if r.is_empty():
		return o
	var pts: Array = r.points
	var a := int(pts.size() * h.get("from", 0.0)); var b := int(pts.size() * h.get("to", 1.0))
	var amp: float = h.get("weave", 0.0)
	var dist := 0.0
	for i in range(a, b):
		var p := Vector2(pts[i][0], pts[i][2])
		if i > a:
			dist += p.distance_to(Vector2(pts[i - 1][0], pts[i - 1][2]))
		var q0: Array = pts[maxi(i - 1, 0)]; var q1: Array = pts[mini(i + 1, pts.size() - 1)]
		var side := Vector2(q1[0] - q0[0], q1[2] - q0[2]).normalized().orthogonal() * -1.0   # to the right
		var w := sin(dist / h.get("wave", 2800.0) * TAU) * amp
		var free: float = r.free_right[i] if w > 0.0 else r.free_left[i]
		p += side * signf(w) * minf(absf(w), maxf(free - ring_radius - 90.0, 0.0))
		o.append(Vector3(p.x, h.get("agl", pts[i][1] - maxf(r.ground[i], 0.0)), p.y))
	if h.get("reverse", false):
		o.reverse()
	return o

static func _gap(id: String) -> Dictionary:
	for p in json("res://landmarks/places.json").get("places", []):
		if p.id == id and p.has("gap"):
			return p.gap
	return {}

## Straight through each opening of via = [[id, 1 or -1 for the direction, straight metres, metres before], ...], joined by arcs of the radius "turn".
func _through_places(h: Dictionary) -> PackedVector3Array:
	var o := PackedVector3Array()
	var agl: float = h.agl
	var at := Vector2.ZERO; var way := Vector2.ZERO
	for v: Array in h.via:
		var g := _gap(v[0])
		if g.is_empty():
			return PackedVector3Array()
		var c := Vector2(g.center[0], g.center[2])
		var d := Vector2(g.dir[0], g.dir[2]).normalized() * float(v[1])
		var run: float = v[2] if v.size() > 2 else 260.0       # straight metres before and after
		if o.is_empty():
			for k in range(int(h.run_in / 100.0), int(run / 100.0), -1):
				o.append(Vector3(c.x - d.x * k * 100.0, agl, c.y - d.y * k * 100.0))
		else:
			var lead: float = v[3] if v.size() > 3 else run       # a longer straight before it
			for q in _arcs(at, way, c - d * lead, d, h.turn):
				o.append(Vector3(q.x, agl, q.y))
			for k in range(int(lead / 100.0), int(run / 100.0), -1):
				o.append(Vector3(c.x - d.x * k * 100.0, agl, c.y - d.y * k * 100.0))
		var n := int(run / 60.0)
		for k in range(-n, n + 1):
			var q := c + d * run * k / n
			o.append(Vector3(q.x, agl, q.y))
		at = c + d * run; way = d
	for k in range(1, int(h.run_out / 100.0) + 1):
		o.append(Vector3(at.x + way.x * k * 100.0, agl, at.y + way.y * k * 100.0))
	return o

## Shortest way of arc, straight, arc between two places with given directions.
static func _arcs(a: Vector2, da: Vector2, b: Vector2, db: Vector2, r: float) -> PackedVector2Array:
	var best := PackedVector2Array(); var shortest := 1e9
	for sa: float in [-1.0, 1.0]:
		for sb: float in [-1.0, 1.0]:
			var ca := a + da.orthogonal() * -sa * r; var cb := b + db.orthogonal() * -sb * r
			var m := cb - ca; var l := m.length()
			var u := m / maxf(l, 0.01)
			if sa != sb:
				if l < 2.0 * r:
					continue
				u = u.rotated(sa * asin(2.0 * r / l))
				l = sqrt(l * l - 4.0 * r * r)
			var t1 := fposmod(sa * da.angle_to(u), TAU); var t2 := fposmod(sb * u.angle_to(db), TAU)
			if t1 > TAU - 0.02: t1 = 0.0
			if t2 > TAU - 0.02: t2 = 0.0
			var long := (t1 + t2) * r + l
			if long >= shortest:
				continue
			shortest = long
			best = PackedVector2Array()
			for k in range(1, int(t1 * r / 60.0) + 1):
				best.append(ca + (a - ca).rotated(sa * k * 60.0 / r))
			var from := ca + (a - ca).rotated(sa * t1)
			for k in range(1, int(l / 60.0)):
				best.append(from + u * k * 60.0)
			for k in range(int(t2 * r / 60.0), 0, -1):
				best.append(cb + (b - cb).rotated(-sb * k * 60.0 / r))
	return best

## Climbs in the bends, where walls stand ahead, and dips on the straights.
func _lift_bends(p: PackedVector3Array, metres: float) -> void:
	if metres == 0.0:
		return
	const K := 20
	for i in p.size():
		var a := p[maxi(i - K, 0)]; var b := p[mini(i + K, p.size() - 1)]
		var turn := absf(Vector2(p[i].x - a.x, p[i].z - a.z).angle_to(Vector2(b.x - p[i].x, b.z - p[i].z)))
		p[i].y += metres * smoothstep(0.1, 0.8, turn)

## Cheapest way along valley floors between the hints.
func _low_ground(plan: PackedVector3Array) -> PackedVector3Array:
	const CELL := 100.0
	var lo := Vector2(1e9, 1e9); var hi := -lo
	for p in plan:
		lo = lo.min(Vector2(p.x, p.z)); hi = hi.max(Vector2(p.x, p.z))
	lo = (lo - Vector2(2000, 2000)).max(Vector2(-LIMIT, -LIMIT)); hi = (hi + Vector2(2000, 2000)).min(Vector2(LIMIT, LIMIT))
	var nx := int((hi.x - lo.x) / CELL); var nz := int((hi.y - lo.y) / CELL)
	var hs := PackedFloat32Array(); hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			hs[j * nx + i] = World.surface_at(lo.x + i * CELL, lo.y + j * CELL)
	# Height above the valley floor: lowest ground within 900 m, in two passes.
	var row := PackedFloat32Array(); row.resize(nx * nz)
	var low := PackedFloat32Array(); low.resize(nx * nz)
	for j in nz:
		for i in nx:
			var m := 1e9
			for k in range(maxi(i - 9, 0), mini(i + 10, nx)):
				m = minf(m, hs[j * nx + k])
			row[j * nx + i] = m
	for j in nz:
		for i in nx:
			var m := 1e9
			for k in range(maxi(j - 9, 0), mini(j + 10, nz)):
				m = minf(m, row[k * nx + i])
			low[j * nx + i] = m
	var star := AStarGrid2D.new()
	star.region = Rect2i(0, 0, nx, nz)
	star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ALWAYS
	star.update()
	for j in nz:
		for i in nx:
			star.set_point_weight_scale(Vector2i(i, j), 1.0 + (hs[j * nx + i] - low[j * nx + i]) / 35.0)
	var o := PackedVector3Array()
	for k in plan.size() - 1:
		var a := Vector2i((Vector2(plan[k].x, plan[k].z) - lo) / CELL); var b := Vector2i((Vector2(plan[k + 1].x, plan[k + 1].z) - lo) / CELL)
		var ids := star.get_id_path(a, b)
		for m in range(0, ids.size(), 3):
			var t := float(m) / maxf(ids.size(), 1.0)
			o.append(Vector3(lo.x + ids[m].x * CELL, lerpf(plan[k].y, plan[k + 1].y, t), lo.y + ids[m].y * CELL))
	o.append(plan[-1])
	return o

## Smooth curve through the points, then even steps of DS.
func _curve(p: PackedVector3Array) -> PackedVector3Array:
	var fine := PackedVector3Array()
	var n := p.size()
	for i in n - 1:
		var a := p[maxi(i - 1, 0)]; var b := p[i]; var c := p[i + 1]; var d := p[mini(i + 2, n - 1)]
		var m := maxi(int(Vector2(c.x - b.x, c.z - b.z).length() / 15.0), 1)
		for k in m:
			fine.append(b.cubic_interpolate(c, a, d, float(k) / m))
	fine.append(p[n - 1])
	return _even(fine)

func _even(p: PackedVector3Array) -> PackedVector3Array:
	var o := PackedVector3Array([p[0]])
	var left := DS
	for i in p.size() - 1:
		var a := p[i]; var b := p[i + 1]
		var l := Vector2(b.x - a.x, b.z - a.z).length()
		var t := left
		while t <= l:
			o.append(a.lerp(b, t / l))
			t += DS
		left = t - l
	return o

## Pulls the line through openings close by and remembers which points sit in one, so that they stay there.
## A wide opening (a bridge) only holds the height: the line may cross it at any angle.
func _pin(p: PackedVector3Array) -> void:
	pinned.clear()
	for e in json("res://landmarks/places.json").get("places", []):
		if not e.has("gap"):
			continue
		var c := Vector2(e.gap.center[0], e.gap.center[2])
		var best := -1; var dist := 140.0
		for i in p.size():
			var d := Vector2(p[i].x, p[i].z).distance_to(c)
			if d < dist:
				dist = d; best = i
		if best < 1:
			continue
		pinned[best] = e.gap
		if not wide(e.gap):
			var off := c - Vector2(p[best].x, p[best].z)
			for k in range(-24, 25):
				if best + k >= 0 and best + k < p.size():
					var w := smoothstep(24.0, 4.0, absf(k))
					p[best + k] += Vector3(off.x, 0, off.y) * w

static func wide(gap: Dictionary) -> bool:
	return gap.width > 200.0

## Pulls sharp bends out until every turn has at least this radius.
func _widen(p: PackedVector3Array, radius: float) -> PackedVector3Array:
	const K := 5
	var most := 1.0 / radius
	var keep := {}
	for i: int in pinned:
		for k in range(-5, 6):
			if k == 0 or not wide(pinned[i]):
				keep[i + k] = true
	var n := p.size()
	for round_ in 60:
		var worst := 0.0
		for step in 25:
			var q := p.duplicate()
			worst = 0.0
			for i in range(1, n - 1):
				if keep.has(i):
					continue
				var k := mini(K, mini(i, n - 1 - i))
				var mid: Vector3 = (p[i - k] + p[i + k]) * 0.5
				var off := Vector2(mid.x - p[i].x, mid.z - p[i].z)
				# Only sideways, so that the points stay evenly spread.
				var on := Vector2(p[i + k].x - p[i - k].x, p[i + k].z - p[i - k].z).normalized()
				off -= on * off.dot(on)
				var curv := 2.0 * off.length() / pow(k * DS, 2.0)
				worst = maxf(worst, curv)
				if curv > most:
					q[i] = p[i] + Vector3(off.x, mid.y - p[i].y, off.y) * (0.55 * (1.0 - most / curv) + 0.05)
			p = q
		if worst < most * 1.04:
			break
		if pinned.is_empty():
			p = _even(p)
			n = p.size()
	return p

# ---- heights

## Ground or water including landmarks and base buildings, over the width of the rings.
func ground_for(p: Vector2, side: Vector2, half: float, skip_gaps := false) -> float:
	var top := -1e9
	for k in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q: Vector2 = p + side * half * k
		top = maxf(top, World.surface_at(q.x, q.y))
	var b: Dictionary = World.layout.base.buildings
	if p.x > b.x[0] - half and p.x < b.x[1] + half and p.y > b.z[0] - half and p.y < b.z[1] + half:
		top = maxf(top, World.layout.base.height + 60.0)
	for s: Dictionary in obstacles():
		if skip_gaps and s.gap:
			continue
		if p.distance_to(s.pos) < s.radius + half:
			top = maxf(top, s.top)
	return top

static var _obstacles: Array = []
static var _obstacles_read := false

static func obstacles() -> Array:
	if not _obstacles_read:
		_obstacles_read = true
		var full := json("res://landmarks/placement.json")
		var list: Array = full.sites.values() if full.has("sites") else json("res://landmarks/places.json").get("places", [])
		for s: Dictionary in list:
			var tall := 25.0
			for k: String in TALL:
				if s.id.begins_with(k):
					tall = TALL[k]
			# Long things such as bridges and lifts are a row of circles.
			var spots := [[Vector2(s.pos[0], s.pos[2]), minf(s.radius, 170.0), s.pos[1]]]
			if s.has("a") and s.has("b") and not s.id.begins_with("salt"):
				spots = []
				var a := Vector3(s.a[0], s.a[1], s.a[2]); var b := Vector3(s.b[0], s.b[1], s.b[2])
				var n := maxi(int(a.distance_to(b) / 40.0), 1)
				for i in n + 1:
					var q := a.lerp(b, float(i) / n)
					spots.append([Vector2(q.x, q.z), 30.0, q.y])
			for e: Array in spots:
				_obstacles.append({"id": s.id, "pos": e[0], "radius": e[1], "top": e[2] + tall, "gap": s.has("gap")})
	return _obstacles

func _heights(plan: PackedVector3Array) -> void:
	var n := plan.size()
	var y := PackedFloat32Array(); y.resize(n)
	var fixed := {}
	for i: int in pinned:
		for k in range(-6, 7):
			fixed[i + k] = pinned[i].center[1]
	for i in n:
		var a := plan[maxi(i - 1, 0)]; var b := plan[mini(i + 1, n - 1)]
		var side := Vector2(b.x - a.x, b.z - a.z).normalized().orthogonal()
		var p := Vector2(plan[i].x, plan[i].z)
		var near_gap := false
		for k: int in pinned:
			near_gap = near_gap or absi(k - i) < 20
		var low := ground_for(p, side, ring_radius + 12.0, near_gap) + ring_radius + floor_gap
		y[i] = maxf(low, World.surface_at(p.x, p.y) + plan[i].y)
		if near_gap:
			y[i] = World.surface_at(p.x, p.y) + 30.0
	# Near an opening the line stays below a gentle bowl, so that it glides in (0.8 g of push, 1 g of pull) without a kink.
	var pull := 0.5 / (speed * speed / G * (1.0 / 0.8 + 1.0))
	for i: int in pinned:
		for k in range(maxi(i - 70, 0), mini(i + 71, n)):
			var cap: float = pinned[i].center[1] + pull * pow(maxf(absi(k - i) - 6, 0) * DS, 2.0)
			y[k] = clampf(cap, minf(World.surface_at(plan[k].x, plan[k].z) + 45.0, y[k]), y[k])
	for i: int in fixed:
		if i >= 0 and i < n:
			y[i] = fixed[i]
	# Over a crest the line bends down gently (crest = g of push), and climbs at most this steeply.
	var push := crest * G / (speed * speed); var steep := 0.30
	var out := y.duplicate()
	var reach := mini(int(2500.0 / DS), n)
	for i in n:
		for k in range(1, mini(int(6500.0 / DS), n)):
			var d := k * DS
			var drop := 0.5 * push * d * d
			if push * d > steep:
				drop = steep * d - steep * steep / (2.0 * push)
			if i + k < n: out[i + k] = maxf(out[i + k], y[i] - drop)
			if i - k >= 0: out[i - k] = maxf(out[i - k], y[i] - drop)
	# Pull up no harder than this: the lowest line above it that bends up gently enough.
	var bend := minf(2.2, turn_g - 0.9) * G / (speed * speed) * 0.5
	var over := out.duplicate()
	for i in n:
		for k in range(maxi(i - reach, 0), mini(i + reach, n)):
			over[i] = maxf(over[i], out[k] - bend * pow((k - i) * DS, 2.0))
	for i in n:
		if fixed.has(i):
			continue
		var m := 1e9
		for k in range(maxi(i - reach, 0), mini(i + reach, n)):
			m = minf(m, over[k] + bend * pow((k - i) * DS, 2.0))
		out[i] = m
	for r in 6:
		var s := out.duplicate()
		for i in range(1, n - 1):
			if not fixed.has(i):
				s[i] = maxf((out[i - 1] + out[i] * 2.0 + out[i + 1]) * 0.25, y[i])
		out = s
	line.clear()
	for i in n:
		line.append(Vector3(plan[i].x, out[i], plan[i].z))

func tangent(i: int) -> Vector3:
	return (line[mini(i + 2, line.size() - 1)] - line[maxi(i - 2, 0)]).normalized()

func _ring(i: int) -> Dictionary:
	var r := {"pos": line[i], "dir": tangent(i), "radius": ring_radius, "at": i, "gap": false}
	if pinned.has(i):
		var g: Dictionary = pinned[i]
		var d := Vector3(g.dir[0], 0.0, g.dir[2]).normalized()
		if not wide(g):
			r.pos = Vector3(g.center[0], g.center[1], g.center[2])
			r.dir = d if d.dot(r.dir) > 0.0 else -d
		r.radius = minf(ring_radius, minf(g.width, g.height) * 0.42)
		r.gap = true
	return r

func _place_rings(spacing: float) -> void:
	rings.clear()
	var n := line.size()
	var last := 0
	var i := int(maxf(speed * 5.0, 800.0) / DS)
	for k: int in pinned:                # an opening close to the first ring becomes the first ring
		if k > 15 and k < i + int(500.0 / DS):
			i = mini(i, k) if i in pinned else k
	rings.append(_ring(i))
	last = i
	while i < n - 1:
		i += 1
		var gone := (i - last) * DS
		var turned := tangent(last).angle_to(tangent(i))
		var gap_near := false
		for k: int in pinned:
			gap_near = gap_near or (k > i and (k - i) * DS < spacing * 0.6)
		if pinned.has(i) or (not gap_near and (gone >= spacing or (turned > 0.75 and gone > spacing * 0.55))) or i == n - 1:
			if i == n - 1 and gone < spacing * 0.5 and rings.size() > 2 and not rings[-1].gap:
				rings.pop_back()
			rings.append(_ring(i))
			last = i
	# Where ground hides the next ring, put one between.
	var k := 0
	while k < rings.size() - 1:
		var a: Dictionary = rings[k]; var b: Dictionary = rings[k + 1]
		if b.at - a.at > int(500.0 / DS) and hidden(a.pos, b.pos) > 0.0:
			@warning_ignore("integer_division")
			rings.insert(k + 1, _ring((a.at + b.at) / 2))
		else:
			k += 1

## How far the ground stands above the straight view between two points; negative = free by that much.
static func hidden(a: Vector3, b: Vector3) -> float:
	var worst := -1e9
	var n := maxi(int(a.distance_to(b) / 25.0), 2)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		worst = maxf(worst, World.surface_at(p.x, p.z) + 6.0 - p.y)
	return worst

# ---- checks

## Load factor the line asks for at the expected speed, at point i.
func load_at(i: int) -> float:
	if i < 5 or i >= line.size() - 5:
		return 1.0
	var bend := (line[i + 5] - 2.0 * line[i] + line[i - 5]) / pow(5.0 * DS, 2.0)
	return (bend * speed * speed + Vector3.UP * G).length() / G

## How hard the ground help of the flight model would pull at point i (it looks straight ahead, see _guard there).
## Above about 0.3 it takes the controls from the player, so no line may lead there.
func help_at(i: int, v: float) -> float:
	var p := line[i]
	var d := tangent(i)
	var bank := acos(clampf(1.0 / maxf(load_at(i) * pow(v / speed, 2.0), 1.0), 0.0, 1.0))
	var here := World.surface_at(p.x, p.z)
	var lift := clampf(0.6 * v * v * 27.9 * 1.45 / (12000.0 * G) - 1.0, 0.6, 7.5)
	var need := 0.0
	for t: float in [0.8, 1.1, 1.5, 1.9, 2.3, 2.8, 3.3, 3.9, 4.5, 5.2, 6.0, 7.0, 8.0, 9.3, 10.7, 12.0]:
		var q := p + d * v * t
		var top := World.surface_at(q.x, q.z)
		var gap := top + 12.0 + 0.15 * maxf(top - here, 0.0) - q.y
		if gap > 0.0:
			need = maxf(need, 2.0 * gap / pow(maxf(t - 0.45 - bank * 0.35, 0.4), 2.0) / G / lift)
	return need

func check() -> PackedStringArray:
	var bad := PackedStringArray()
	var n := line.size()
	if n < 20 or rings.size() < 3:
		return PackedStringArray(["too short"])
	var low := 1e9
	var hard := 0.0
	for i in n:
		var p := line[i]
		if maxf(absf(p.x), absf(p.z)) > LIMIT + 50.0:
			bad.append("outside the world at %d" % i)
			break
		low = minf(low, p.y - World.surface_at(p.x, p.z))
		hard = maxf(hard, load_at(i))
	if low < 18.0:
		bad.append("line only %.0f m above ground" % low)
	if hard > limit_g:
		bad.append("needs %.1f g" % hard)
	for k in rings.size():
		var r: Dictionary = rings[k]
		var side: Vector3 = r.dir.cross(Vector3.UP).normalized()
		var up: Vector3 = side.cross(r.dir)
		var room := 1e9
		for a in 24:
			var q: Vector3 = r.pos + (side * cos(a * TAU / 24.0) + up * sin(a * TAU / 24.0)) * r.radius
			room = minf(room, q.y - World.surface_at(q.x, q.z))
		if room < (1.0 if r.gap else 10.0):
			bad.append("ring %d is %.0f m from the ground" % [k, room])
		if not r.gap:
			for s: Dictionary in obstacles():
				if Vector2(r.pos.x, r.pos.z).distance_to(s.pos) < s.radius + r.radius and r.pos.y - r.radius < s.top:
					bad.append("ring %d touches %s" % [k, s.id])
		if k > 0:
			var h := hidden(rings[k - 1].pos, r.pos)
			if h > 0.0:
				bad.append("ring %d hidden by %.0f m" % [k, h])
	return bad

func summary() -> String:
	var low := 1e9; var top := -1e9; var hard := 0.0
	for i in line.size():
		var g := line[i].y - World.surface_at(line[i].x, line[i].z)
		low = minf(low, g); top = maxf(top, line[i].y)
		hard = maxf(hard, load_at(i))
	return "%5.1f km  %2d rings  lowest %3.0f m  top %4.0f m  max %.1f g" % [length() / 1000.0, rings.size(), low, top, hard]
