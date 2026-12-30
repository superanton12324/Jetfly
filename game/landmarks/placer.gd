extends RefCounted
## Finds a real spot on the maps for every landmark and writes placement.json and places.json.
## Everything is searched near a wished position, so it follows the maps when they change.
const OUT := "res://landmarks/placement.json"
const PUB := "res://landmarks/places.json"
const DRY := -999.0

var W: Node                 # the World autoload
var rng := RandomNumberGenerator.new()
var used: Array[Vector3] = []   # x, z, radius
var sites := {}
var order: Array[String] = []

func h(x: float, z: float) -> float: return W.height_at(x, z)
func wl(x: float, z: float) -> float: return W.water_level_at(x, z)
func top(x: float, z: float) -> float: return maxf(h(x, z), wl(x, z))
static func hdir(deg: float) -> Vector2: return Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)))

## Changes when the maps change.
static func map_key(w: Node) -> String:
	var s := PackedInt32Array()
	for i in 400:
		var a := i * 2.399963; var r := 15800.0 * sqrt(i / 400.0)
		s.append(int(w.height_at(cos(a) * r, sin(a) * r) * 10.0))
	return "%x" % hash(s)

func free_at(x: float, z: float, r: float) -> bool:
	for u in used:
		if Vector2(x - u.x, z - u.y).length() < r + u.z:
			return false
	# The base keeps its own ground.
	return maxf(absf(x) - 2100.0, absf(z) - 2900.0) > r

func add(id: String, name_: String, region: String, x: float, z: float, r: float, extra := {}) -> Dictionary:
	var s := {"id": id, "name": name_, "region": region, "pos": [x, top(x, z), z], "radius": r, "clear": r}
	s.merge(extra, true)
	sites[id] = s
	order.append(id)
	used.append(Vector3(x, z, r))
	return s

func _spiral(c: Vector2, radius: float, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n:
		o.append(c + Vector2.from_angle(i * 2.399963) * radius * sqrt((i + 0.5) / n))
	return o

## Flat land. Returns [x, z, height range over the footprint].
func flat(c: Vector2, radius: float, foot: float, o := {}) -> Vector3:
	var best := Vector3(c.x, c.y, 1e9); var score := 1e9
	for p in _spiral(c, radius, o.get("n", 700)):
		if not free_at(p.x, p.y, foot): continue
		var y := h(p.x, p.y)
		if y < o.get("hmin", 3.0) or y > o.get("hmax", 5000.0): continue
		var lo := y; var hi := y; var wet := false
		for ring in [0.5, 1.0]:
			for k in 8:
				var q: Vector2 = p + Vector2.from_angle(k * TAU / 8.0) * foot * ring
				var g := h(q.x, q.y)
				lo = minf(lo, g); hi = maxf(hi, g)
				if wl(q.x, q.y) > DRY: wet = true
		if wet or wl(p.x, p.y) > DRY: continue
		var s: float = (hi - lo) + o.get("pull", 0.01) * p.distance_to(c) - o.get("high", 0.0) * y
		if s < score:
			score = s; best = Vector3(p.x, p.y, hi - lo)
	return best

## A gentle shore. Returns x, z on land close to the water and the direction to the water.
func shore(c: Vector2, radius: float, o := {}) -> Array:
	var best := []; var score := 1e9
	var foot: float = o.get("foot", 120.0)
	for p in _spiral(c, radius, o.get("n", 2500)):
		if wl(p.x, p.y) > DRY or not free_at(p.x, p.y, foot): continue
		for k in 12:
			var d := Vector2.from_angle(k * TAU / 12.0)
			var e: Vector2 = p + d * o.get("reach", 40.0)
			var level := wl(e.x, e.y)
			if level < DRY: continue
			var out: Vector2 = p + d * o.get("open", 200.0)
			if wl(out.x, out.y) < DRY: continue
			var y := h(p.x, p.y) - level
			if y < o.get("ymin", 1.0) or y > o.get("ymax", 9.0): continue
			var back := p - d * foot
			var side := d.orthogonal() * foot
			var s: float = absf(h(back.x, back.y) - level - y) + absf(h(p.x + side.x, p.y + side.y) - level - y) * 0.7 \
				+ absf(h(p.x - side.x, p.y - side.y) - level - y) * 0.7 + o.get("pull", 0.01) * p.distance_to(c)
			for m in [-1.0, 1.0]:   # water should lie along the whole front
				var f: Vector2 = p + d * 90.0 + side * m
				if wl(f.x, f.y) < DRY: s += 12.0
			if s < score:
				score = s; best = [p.x, p.y, rad_to_deg(atan2(d.x, -d.y)), level]
	return best

## Open water with land at least `clear` away.
func open_water(c: Vector2, radius: float, clear: float, depth := 4.0, pull := 0.05) -> Vector3:
	var best := Vector3(c.x, c.y, 0); var score := 1e9
	for p in _spiral(c, radius, 900):
		if wl(p.x, p.y) < DRY or not free_at(p.x, p.y, clear * 0.5): continue
		var bad := 0.0
		for r in [0.5, 1.0]:
			for k in 10:
				var q: Vector2 = p + Vector2.from_angle(k * TAU / 10.0) * clear * r
				var l := wl(q.x, q.y)
				if l < DRY or l - h(q.x, q.y) < depth: bad += 1.0
		var s := bad * 200.0 + pull * p.distance_to(c)
		if s < score:
			score = s; best = Vector3(p.x, p.y, bad)
	return best

func peak(c: Vector2, radius: float, hmin: float, hmax: float) -> Vector2:
	var best := c; var score := -1e9
	for p in _spiral(c, radius, 1500):
		var q := p
		for i in 40:     # climb
			var n: Vector3 = W.normal_at(q.x, q.y, 24.0)
			var g := Vector2(-n.x, -n.z)
			if g.length() < 0.02: break
			q += g.normalized() * 24.0
		var y := h(q.x, q.y)
		if y < hmin or y > hmax or q.distance_to(c) > radius * 1.2: continue
		var around := 0.0; var near := 0.0
		for k in 8:
			var e := Vector2.from_angle(k * TAU / 8.0)
			around += y - h(q.x + e.x * 500.0, q.y + e.y * 500.0)
			near += absf(y - h(q.x + e.x * 25.0, q.y + e.y * 25.0))
		var s := around / 8.0 - near * 2.5 - q.distance_to(c) * 0.03
		if s > score:
			score = s; best = q
	return best

## A crossing: both ends reach ground at deck height. clearances are heights above the lowest surface.
func span(cands: PackedVector2Array, lmin: float, lmax: float, clearances: Array, o := {}) -> Dictionary:
	var best := {}; var score := 1e9
	var step: float = o.get("step", 8.0)
	for p in cands:
		var floor_y := top(p.x, p.y)
		if o.get("water", false) and wl(p.x, p.y) < DRY: continue
		if o.get("ymax", 9999.0) < floor_y or not free_at(p.x, p.y, 60.0): continue
		for k in 12:
			var d := Vector2.from_angle(k * PI / 12.0)
			for c: float in clearances:
				var y := floor_y + c
				var ends := []; var low := floor_y
				for sg in [1.0, -1.0]:
					var t := step
					while t < lmax:
						var g := top(p.x + d.x * t * sg, p.y + d.y * t * sg)
						low = minf(low, g)
						if g >= y: break
						t += step
					ends.append(t)
				var l: float = ends[0] + ends[1]
				if l > lmax or l < lmin: continue
				if floor_y - low > c * 0.4: continue
				# The banks must carry on behind the ends.
				var b0 := h(p.x + d.x * (ends[0] + 40.0), p.y + d.y * (ends[0] + 40.0)) - y
				var b1 := h(p.x - d.x * (ends[1] + 40.0), p.y - d.y * (ends[1] + 40.0)) - y
				if minf(b0, b1) < o.get("bank", -4.0): continue
				var s: float = absf(l - o.get("lwish", lmin)) * 0.5 - c * o.get("cw", 1.0) + absf(ends[0] - ends[1]) * 0.2 \
					+ maxf(maxf(b0, b1) - 25.0, 0.0) * o.get("steep", 0.5) + p.distance_to(o.get("near", p)) * 0.05
				if s < score:
					score = s
					var a: Vector2 = p + d * ends[0]; var b: Vector2 = p - d * ends[1]
					best = {"a": [a.x, y, a.y], "b": [b.x, y, b.y], "deck": y, "floor": floor_y, "length": l, "mid": [p.x, floor_y, p.y]}
	return best

func river_points(id: String, step := 60.0) -> Array:
	var out := []
	for w in W.layout.water:
		if w.id == id:
			for i in w.points.size() - 1:
				var a := Vector2(w.points[i][0], w.points[i][1]); var b := Vector2(w.points[i + 1][0], w.points[i + 1][1])
				var n := int(a.distance_to(b) / step)
				for k in n:
					out.append([a.lerp(b, float(k) / n), (b - a).normalized()])
	# The real river winds around the plan line, so slide to the middle of the water.
	for e in out:
		var side: Vector2 = e[1].orthogonal(); var s := Vector2.ZERO; var n := 0
		for k in range(-20, 21):
			var q: Vector2 = e[0] + side * k * 12.0
			if wl(q.x, q.y) > DRY: s += q; n += 1
		if n > 0: e[0] = s / n
	for i in out.size():
		var a: Vector2 = out[maxi(i - 1, 0)][0]; var b: Vector2 = out[mini(i + 1, out.size() - 1)][0]
		if a.distance_to(b) > 1.0: out[i][1] = (b - a).normalized()
	return out

## Room for a rock arch: a free opening w by hgt and a clear way through it.
func arch_fit(p: Vector2, d: Vector2, w: float, hgt: float) -> Array:
	var side := d.orthogonal(); var base := -1e9; var low := 1e9
	for i in range(-4, 5):
		for j in range(-2, 3):
			var q := p + side * (w * 0.5 * i / 4.0) + d * j * 12.0
			var y := top(q.x, q.y); base = maxf(base, y); low = minf(low, y)
	var bad := (base - low) * 1.0
	for t in [-700, -500, -350, -250, -170, -110, -60, 60, 110, 170, 250, 350, 500, 700]:
		for s in [-30.0, 0.0, 30.0]:
			var q: Vector2 = p + d * t + side * s
			bad += maxf(top(q.x, q.y) - (base + hgt * 0.35 + absf(t) * 0.12), 0.0) * 1.5
	# Legs that meet a rising wall look rooted.
	var l := h(p.x + side.x * w * 1.1, p.y + side.y * w * 1.1) - base
	var r := h(p.x - side.x * w * 1.1, p.y - side.y * w * 1.1) - base
	bad += maxf(-minf(l, r) - 10.0, 0.0)
	return [bad, base, minf(l, r)]

func add_arch(id: String, name_: String, cands: Array, w: float, hgt: float, model: String, wall := 0.0) -> void:
	var best := []; var score := 1e9
	for e in cands:
		var p: Vector2 = e[0]
		if not free_at(p.x, p.y, 380.0): continue
		var f := arch_fit(p, e[1], w, hgt)
		var s: float = f[0] - clampf(f[2], 0.0, 60.0) * wall + (e[2] if e.size() > 2 else 0.0)
		if s < score:
			score = s; best = [p, e[1], f[1]]
	var p2: Vector2 = best[0]; var d: Vector2 = best[1]
	var rot := rad_to_deg(atan2(d.x, -d.y))
	var s2 := add(id, name_, "canyon", p2.x, p2.y, 160.0, {"heading": rot, "base": best[2], "model": model, "fit": score})
	s2.gap = {"center": [p2.x, best[2] + hgt * 0.5, p2.y], "dir": [d.x, 0.0, d.y], "width": w, "height": hgt}

func dist_grid(c: Vector2, half: float, step: float, inside: Callable) -> PackedVector2Array:
	var o := PackedVector2Array()
	var n := int(half / step)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p := c + Vector2(i, j) * step
			if inside.call(p): o.append(p)
	return o

func wet(p: Vector2) -> bool: return wl(p.x, p.y) > DRY

## Straight water lane between two shores, for the ferry.
func lane(c: Vector2, radius: float, lmin: float, lmax: float) -> Dictionary:
	var best := {}; var score := 1e9
	for p in _spiral(c, radius, 500):
		if not wet(p): continue
		for k in 12:
			var d := Vector2.from_angle(k * PI / 12.0); var ends := []
			for sg in [1.0, -1.0]:
				var t := 0.0
				while t < lmax:
					var ok := true
					for s in [-45.0, 0.0, 45.0]:
						if not wet(p + d * sg * t + d.orthogonal() * s): ok = false
					if not ok: break
					t += 20.0
				ends.append(t)
			var l: float = ends[0] + ends[1]
			if l < lmin or l > lmax: continue
			var a: Vector2 = p + d * ends[0]; var b: Vector2 = p - d * ends[1]
			var s := absf(h(a.x + d.x * 80.0, a.y + d.y * 80.0)) + absf(h(b.x - d.x * 80.0, b.y - d.y * 80.0)) + p.distance_to(c) * 0.05
			if not free_at(p.x, p.y, 100.0): s += 80.0
			if s < score:
				score = s; best = {"a": [a.x, wl(p.x, p.y), a.y], "b": [b.x, wl(p.x, p.y), b.y]}
	return best

func add_span(id: String, name_: String, region: String, sp: Dictionary, r: float, gap := false, under := 8.0) -> void:
	if sp.is_empty():
		push_warning("landmarks: no crossing found for " + id); return
	var a := Vector2(sp.a[0], sp.a[2]); var b := Vector2(sp.b[0], sp.b[2])
	var m := (a + b) * 0.5
	var s := add(id, name_, region, m.x, m.y, r, sp)
	s.pos = [m.x, sp.deck, m.y]
	s.heading = rad_to_deg(atan2((b - a).x, -(b - a).y))
	if gap:
		var d := (b - a).normalized().orthogonal(); var hh: float = sp.deck - sp.floor - under
		# Free width halfway up.
		var y: float = sp.floor + hh * 0.5; var c := Vector2(sp.mid[0], sp.mid[2]); var e := []
		for sg in [1.0, -1.0]:
			var t := 0.0
			while t < 1500.0 and top(c.x + (b - a).normalized().x * t * sg, c.y + (b - a).normalized().y * t * sg) < y: t += 5.0
			e.append(t)
		var cc: Vector2 = c + (b - a).normalized() * (e[0] - e[1]) * 0.5
		s.gap = {"center": [cc.x, y, cc.y], "dir": [d.x, 0.0, d.y], "width": minf(e[0] + e[1] - 60.0, sp.length * 0.60), "height": hh}

func add_flat(id: String, name_: String, region: String, c: Vector2, radius: float, foot: float, o := {}, extra := {}) -> Dictionary:
	var f := flat(c, radius, foot, o)
	extra["rough"] = f.z
	return add(id, name_, region, f.x, f.y, foot, extra)

func add_shore(id: String, name_: String, region: String, c: Vector2, radius: float, o := {}) -> Dictionary:
	var s := shore(c, radius, o)
	if s.is_empty():
		o.merge({"ymax": 40.0, "open": 90.0, "reach": 70.0}, true)
		s = shore(c, radius * 1.6, o)
	if s.is_empty():
		push_warning("landmarks: no shore found for " + id); return {}
	return add(id, name_, region, s[0], s[1], o.get("foot", 120.0), {"heading": s[2], "level": s[3]})

func run() -> void:
	rng.seed = 11
	_canyon(); _desert(); _alps(); _grass(); _coast(); _fjord(); _volcano(); _autumn()
	for id in order:
		if sites[id].has("a") and sites[id].has("length"):
			sites[id].profile = _profile(sites[id])
	_roads()
	save()

## Ground under a bridge, relative to the deck: [metres along from the middle, lowest height over its width].
func _profile(s: Dictionary) -> Array:
	var a := Vector2(s.a[0], s.a[2]); var b := Vector2(s.b[0], s.b[2]); var d := (b - a).normalized(); var m := (a + b) * 0.5
	var o := []; var n := int(s.length * 0.5 / 5.0) + 16
	for i in range(-n, n + 1):
		var g := 1e9; var hi := -1e9
		for w in [-12.0, -6.0, 0.0, 6.0, 12.0]:
			var q: Vector2 = m + d * i * 5.0 + d.orthogonal() * w
			g = minf(g, h(q.x, q.y)); hi = maxf(hi, h(q.x, q.y))
		o.append([i * 5.0, snappedf(g - s.deck, 0.1), snappedf(hi - s.deck, 0.1)])
	return o

var roads := []

func _site(id: String) -> Vector2: return Vector2(sites[id].pos[0], sites[id].pos[2])

func _roads() -> void:
	for e in [["village_0", "farm_0", 0], ["village_0", "farm_1", 0], ["village_0", "farm_2", 0], ["farm_0", "farm_3", 0], ["village_2", "farm_3", 0], ["village_2", "farm_4", 0],
			["village_0", "farm_6", 0], ["village_1", "farm_5", 0], ["farm_4", "farm_1", 0], ["village_2", "turbine_0", 1], ["boneyard", "salt_camp", 1], ["boneyard", "mine", 1], ["solar", "salt_camp", 1]]:
		if sites.has(e[0]) and sites.has(e[1]):
			var r := _road(_site(e[0]), _site(e[1]))
			if r.size() > 4:
				roads.append({"from": e[0], "to": e[1], "kind": e[2], "points": r})

## A road that avoids water and steep ground.
func _road(a: Vector2, b: Vector2) -> Array:
	const C := 40.0
	var lo := a.min(b) - Vector2(600, 600); var hi := a.max(b) + Vector2(600, 600)
	var g := AStarGrid2D.new(); g.region = Rect2i(0, 0, int((hi.x - lo.x) / C), int((hi.y - lo.y) / C)); g.update()
	for j in g.region.size.y:
		for i in g.region.size.x:
			var p := lo + Vector2(i, j) * C
			var n: Vector3 = W.normal_at(p.x, p.y, 20.0)
			var st := Vector2(n.x, n.z).length() / n.y
			g.set_point_weight_scale(Vector2i(i, j), 1.0 + st * st * 90.0 + (2.0 * absf(sin(p.x * 0.004) + cos(p.y * 0.005))))
			if wl(p.x, p.y) > DRY or st > 0.7: g.set_point_solid(Vector2i(i, j))
	var ia := Vector2i((a - lo) / C); var ib := Vector2i((b - lo) / C)
	g.set_point_solid(ia, false); g.set_point_solid(ib, false)
	var way := PackedVector2Array()
	for q in g.get_id_path(ia, ib): way.append(lo + Vector2(q) * C)
	for k in 6:
		var s := way.duplicate()
		for i in range(1, way.size() - 1): s[i] = (way[i - 1] + way[i] * 2.0 + way[i + 1]) * 0.25
		way = s
	var o := []
	for p in way: o.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	return o

func _canyon() -> void:
	var river := river_points("canyon_river")
	var inside := river.filter(func(e): return e[0].distance_to(Vector2(10500, 10200)) < 4200.0 and e[0].y < 13000.0)
	var up := inside.filter(func(e): return e[0].y < 9800.0)
	var down := inside.filter(func(e): return e[0].y >= 10300.0)
	add_arch("arch_river", "Canyon Gate", up, 90.0, 60.0, "arch_a", 0.6)
	add_arch("arch_gorge", "River Arch", down, 90.0, 60.0, "arch_b", 0.6)
	var plain := []
	for p in _spiral(Vector2(8600, 9400), 2600.0, 700):
		for k in 6:
			plain.append([p, Vector2.from_angle(k * PI / 6.0), p.distance_to(Vector2(8600, 9400)) * 0.004])
	add_arch("arch_mesa", "Sky Arch", plain, 104.0, 68.0, "arch_c")
	var mid := PackedVector2Array()
	for e in inside: mid.append(e[0])
	add_span("canyon_bridge", "Canyon Bridge", "canyon", span(mid, 160.0, 620.0, [90.0, 120.0, 150.0, 180.0, 210.0, 240.0], {"lwish": 300.0, "cw": 1.6, "bank": -6.0}), 90.0, true, 10.0)
	for i in 5:
		var c: Vector2 = [Vector2(8200, 8000), Vector2(11600, 9400), Vector2(8800, 11600), Vector2(11400, 12300), Vector2(7400, 10400)][i]
		add_flat("balance_%d" % i, "The Balancing Rocks", "canyon", c, 900.0, 45.0, {"high": 0.02}, {"hidden": i > 0})

func _desert() -> void:
	# The salt flat: the longest nearly level straight.
	var best := []; var score := 1e9
	for p in _spiral(Vector2(10500, 0), 3200.0, 260):
		for k in 12:
			var d := Vector2.from_angle(k * PI / 12.0); var lo := 1e9; var hi := -1e9; var w := false
			for i in range(-14, 15):
				var q := p + d * i * 150.0
				var y := h(q.x, q.y); lo = minf(lo, y); hi = maxf(hi, y); w = w or wet(q)
			var s := (hi - lo) + p.distance_to(Vector2(10500, 0)) * 0.002 + (100.0 if w else 0.0) + maxf(lo - 30.0, 0.0) * 0.2
			if s < score:
				score = s; best = [p, d]
	var p0: Vector2 = best[0]; var d0: Vector2 = best[1]
	var a := p0 - d0 * 2100.0; var b := p0 + d0 * 2100.0
	add("salt_track", "Salt Flat Speedway", "desert", p0.x, p0.y, 60.0, {"a": [a.x, h(a.x, a.y), a.y], "b": [b.x, h(b.x, b.y), b.y], "heading": rad_to_deg(atan2(d0.x, -d0.y)), "rough": score})
	for i in range(-14, 15): used.append(Vector3(p0.x + d0.x * i * 150.0, p0.y + d0.y * i * 150.0, 90.0))
	add_flat("salt_camp", "Research Camp", "desert", a + d0 * 400.0 + d0.orthogonal() * 260.0, 420.0, 90.0, {"pull": 0.02}, {"heading": sites.salt_track.heading})
	add_flat("solar", "Solar Plant", "desert", Vector2(8300, 2300), 2200.0, 620.0, {"n": 500, "pull": 0.012})
	add_flat("boneyard", "Aircraft Boneyard", "desert", Vector2(8000, -2100), 1900.0, 360.0, {"n": 500})
	add_flat("mine", "Abandoned Mine", "desert", Vector2(12900, -2600), 1500.0, 110.0, {"hmin": 60.0, "pull": 0.004}, {})

func _alps() -> void:
	add_flat("alp_village", "Alpine Village", "alpine", Vector2(900, -9100), 2400.0, 230.0, {"hmax": 1100.0, "hmin": 120.0, "pull": 0.012})
	var v := Vector2(sites.alp_village.pos[0], sites.alp_village.pos[2])
	var top_p := peak(v + Vector2(-300, -1500), 2300.0, sites.alp_village.pos[1] + 450.0, 2300.0)
	add("observatory", "Observatory", "alpine", top_p.x, top_p.y, 60.0, {"rough": 0})
	var st := flat(top_p, 260.0, 28.0, {"n": 300, "hmin": 200.0})
	add("cable_car", "Cable Car", "alpine", st.x, st.y, 28.0, {"to": "alp_village"})
	for i in 2:
		var c: Vector2 = [v + Vector2(1500, -700), v + Vector2(-1500, 900)][i]
		var lo := flat(c, 900.0, 40.0, {"hmax": 1500.0, "hmin": 120.0})
		var best := Vector2.ZERO; var s0 := -1e9
		for k in 36:
			var e := Vector2.from_angle(k * TAU / 36.0) * 1000.0 + Vector2(lo.x, lo.y)
			if not free_at(e.x, e.y, 40.0): continue
			var rise := h(e.x, e.y) - h(lo.x, lo.y); var rough := 0.0
			for t in 20:
				var q := Vector2(lo.x, lo.y).lerp(e, t / 20.0)
				rough += absf(h(q.x, q.y) - lerpf(h(lo.x, lo.y), h(e.x, e.y), t / 20.0))
			var s := -absf(rise - 330.0) - rough * 0.3
			if s > s0: s0 = s; best = e
		var at := add("ski_%d" % i, "Ski Lift", "alpine", lo.x, lo.y, 40.0, {"hidden": i > 0})
		at.b = [best.x, h(best.x, best.y), best.y]
	var lake := river_points("green_river", 25.0)
	var out := PackedVector2Array()
	for e in lake.slice(0, 24): out.append(e[0])
	var dam := span(out, 90.0, 620.0, [22.0, 30.0, 38.0, 46.0], {"lwish": 200.0, "bank": -8.0, "cw": 1.0, "near": out[0]})
	add_span("dam", "The Dam", "alpine", dam, 100.0)
	if sites.has("dam"):   # which side of the wall (local z) the lake is on
		var da := Vector2(dam.a[0], dam.a[2]); var db := Vector2(dam.b[0], dam.b[2]); var dd := (db - da).normalized()
		sites.dam.up = signf(((lake[0][0] as Vector2) - (da + db) * 0.5).dot(Vector2(-dd.y, dd.x)))
	var valley := PackedVector2Array()
	for p in _spiral(Vector2(-300, -9300), 3300.0, 900):
		if not wet(p): valley.append(p)
	for e in lake.slice(24): if e[0].y < -5200.0: valley.append(e[0])
	add_span("viaduct", "Stone Viaduct", "alpine", span(valley, 200.0, 560.0, [34.0, 44.0, 54.0, 64.0], {"lwish": 330.0, "bank": 3.0, "steep": 0.05, "ymax": 1300.0, "step": 10.0}), 60.0)

func _grass() -> void:
	var c := [Vector2(1500, 5600), Vector2(-1300, 8300), Vector2(3300, 8800)]
	var n := ["Meadowfield", "Riverchurch", "Linden Grove"]
	for i in 3:
		add_flat("village_%d" % i, n[i], "grass", c[i], 1000.0, 200.0, {"hmin": 8.0})
	add_flat("football", "Football Pitch", "grass", Vector2(sites.village_0.pos[0], sites.village_0.pos[2]), 520.0, 75.0, {"pull": 0.004})
	for i in 7:
		var fc: Vector2 = [Vector2(2700, 6300), Vector2(300, 6900), Vector2(-700, 5500), Vector2(4300, 6900), Vector2(1500, 9700), Vector2(-1700, 10300), Vector2(3600, 4700)][i]
		add_flat("farm_%d" % i, "The Farm", "grass", fc, 700.0, 70.0, {"hmin": 6.0}, {"hidden": true})
	var wind := Vector2(4600, 10800)
	for i in 12:
		var q := wind + Vector2((i % 4) * 460.0 - 690.0, int(i / 4.0) * 520.0 - 520.0)
		add_flat("turbine_%d" % i, "Wind Farm", "grass", q, 170.0, 14.0, {"high": 0.5, "n": 80, "hmin": 1.0}, {"hidden": i > 0})
	var r := PackedVector2Array()
	for e in river_points("green_river", 40.0):
		if e[0].y > 3300.0 and e[0].y < 8600.0: r.append(e[0])
	add_span("stone_bridge", "Stone Bridge", "grass", span(r, 60.0, 340.0, [7.0, 9.0, 11.0, 13.0], {"lwish": 90.0, "cw": 0.5, "bank": -3.0, "step": 4.0}), 40.0)
	add("balloons", "Hot-Air Balloons", "grass", 1900.0, 7300.0, 1.0, {"clear": 0.0})

func _coast() -> void:
	var hill := peak(Vector2(-9000, 3400), 2600.0, 8.0, 90.0)
	# The lighthouse wants a high spot close to open sea.
	var best := hill; var score := -1e9
	for p in _spiral(Vector2(-10500, 3000), 3600.0, 2500):
		var y := h(p.x, p.y)
		if wet(p) or y < 6.0 or y > 110.0: continue
		var sea := 0
		for k in 12:
			if wet(p + Vector2.from_angle(k * TAU / 12.0) * 220.0): sea += 1
		var s: float = sea * 10.0 + minf(y, 45.0) * 0.6 - p.distance_to(Vector2(-10500, 3000)) * 0.004 - (1.0 - W.normal_at(p.x, p.y, 10.0).y) * 120.0
		if s > score: score = s; best = p
	add("lighthouse", "Lighthouse", "coast", best.x, best.y, 35.0)
	add_shore("harbour", "The Harbour", "coast", Vector2(-7900, 3300), 2400.0, {"foot": 130.0, "ymax": 7.0, "open": 260.0})
	var lag := open_water(Vector2(-10600, 1500), 2600.0, 210.0, 1.0, 0.03)
	var s2 := shore(Vector2(-10900, 1800), 3200.0, {"foot": 110.0, "ymax": 5.0, "open": 330.0})
	if s2.is_empty():
		add("water_huts", "Overwater Huts", "coast", lag.x, lag.y, 180.0, {"heading": 0.0, "level": 0.0})
	else:
		add("water_huts", "Overwater Huts", "coast", s2[0], s2[1], 200.0, {"heading": s2[2], "level": s2[3], "clear": 60.0})
	var ca := open_water(Vector2(-13400, -400), 2400.0, 480.0, 12.0)
	add("carrier", "Aircraft Carrier", "coast", ca.x, ca.y, 230.0, {"heading": 25.0, "clear": 0.0})
	var cs := open_water(Vector2(-8900, 5600), 2600.0, 380.0, 10.0)
	add("cargo_ship", "Cargo Ship", "coast", cs.x, cs.y, 160.0, {"heading": 300.0, "clear": 0.0})
	var st := open_water(Vector2(-13200, 4300), 2200.0, 260.0, 3.0)
	add("sea_stacks", "Sea Stacks", "coast", st.x, st.y, 260.0, {"clear": 0.0})
	for i in 7:
		var c: Vector2 = Vector2(-10500, 3000) + Vector2.from_angle(i * 0.9 + 0.3) * (1500.0 + 420.0 * i)
		var y := open_water(c, 1500.0, 230.0, 3.0)
		if y.z < 3.0:
			add("yacht_%d" % i, "Sailing Boats", "coast", y.x, y.y, 200.0, {"hidden": i > 0, "clear": 0.0})

func _fjord() -> void:
	var c := Vector2(-10500, -9500)
	var water := dist_grid(c, 4400.0, 160.0, wet)
	var sp := span(water, 300.0, 1500.0, [80.0, 92.0, 105.0, 120.0], {"water": true, "lwish": 700.0, "bank": -5.0, "cw": 0.4, "steep": 0.6, "step": 14.0, "near": c})
	add_span("fjord_bridge", "Fjord Bridge", "fjord", sp, 140.0, true, 8.0)
	add_shore("fjord_houses", "The Red Houses", "fjord", c + Vector2(900, 700), 3600.0, {"foot": 110.0, "ymax": 14.0, "ymin": 1.5, "n": 5000})
	add_shore("fjord_houses_b", "Fjord Hamlet", "fjord", c + Vector2(-1500, -1700), 3600.0, {"foot": 90.0, "ymax": 14.0, "ymin": 1.5, "n": 5000})
	var ln := lane(c, 3600.0, 700.0, 3000.0)
	if ln.is_empty():
		push_warning("landmarks: no ferry lane")
	else:
		add("ferry", "Fjord Ferry", "fjord", (ln.a[0] + ln.b[0]) * 0.5, (ln.a[2] + ln.b[2]) * 0.5, 60.0, ln)
	var f := open_water(c + Vector2(1200, -900), 3400.0, 150.0, 8.0, 0.02)
	add("fish_farm", "Fish Farm", "fjord", f.x, f.y, 150.0, {"clear": 0.0})

func _volcano() -> void:
	var c := Vector2(-11000, 11000)
	# Lava runs down the steepest way from below the rim on the side facing the base.
	var best := []; var score := 1e9
	for k in 24:
		var a := -0.85 + (k - 12) * 0.05
		var p := c + Vector2.from_angle(a) * 900.0
		var path := [[p.x, h(p.x, p.y), p.y]]; var d := Vector2.from_angle(a); var y0 := h(p.x, p.y)
		for i in 170:
			var n: Vector3 = W.normal_at(p.x, p.y, 20.0)
			d = (d * 0.75 + Vector2(n.x, n.z).limit_length(1.0) * 1.2).normalized()
			p += d * 16.0
			if wet(p) or h(p.x, p.y) < 6.0: break
			path.append([p.x, h(p.x, p.y), p.y])
		var s: float = -path.size() - (y0 - path[-1][1]) * 0.05 + absf(a + 0.8) * 20.0
		if s < score: score = s; best = path
	var m: Array = best[best.size() / 3]
	add("lava", "Lava Flow", "volcanic", m[0], m[2], 120.0, {"path": best})
	for i in range(0, best.size(), 4): used.append(Vector3(best[i][0], best[i][2], 70.0))
	add_flat("temple", "Jungle Temple", "volcanic", c + Vector2(-2200, 1500), 1900.0, 75.0, {"hmin": 25.0, "hmax": 700.0, "pull": 0.006})
	add_flat("vents", "Steam Vents", "volcanic", c + Vector2(1900, 1500), 1500.0, 80.0, {"hmin": 15.0, "hmax": 800.0, "pull": 0.004})

func _autumn() -> void:
	var c := Vector2(9800, -9800)
	add_flat("castle", "Castle Ruins", "autumn", Vector2(7600, -11200), 1900.0, 65.0, {"high": 0.07, "hmin": 280.0, "n": 1500, "pull": 0.004})
	add_shore("cabins", "Lake Cabins", "autumn", c + Vector2(300, 1300), 1300.0, {"foot": 110.0, "ymax": 12.0, "ymin": 1.2})
	add_shore("cabins_b", "North Cabin", "autumn", c + Vector2(-700, -1300), 1300.0, {"foot": 70.0, "ymax": 14.0, "ymin": 1.2})
	add_flat("stones", "Stone Circle", "autumn", Vector2(12000, -11300), 1700.0, 55.0, {"high": 0.02, "hmin": 265.0})
	var g := PackedVector2Array()
	for p in _spiral(Vector2(9600, -8300), 3200.0, 1200): g.append(p)
	add_span("covered_bridge", "Covered Bridge", "autumn", span(g, 24.0, 60.0, [5.0, 7.0, 9.0, 12.0], {"lwish": 38.0, "bank": -1.5, "step": 3.0, "cw": 0.6, "steep": 2.0, "near": c}), 35.0)

func save() -> void:
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"key": map_key(W), "sites": sites, "order": order, "roads": roads}, " "))
	var list := []; var clear := []
	for id in order:
		var s: Dictionary = sites[id]
		if s.clear > 0.0: clear.append([snappedf(s.pos[0], 0.1), snappedf(s.pos[2], 0.1), s.clear])
		if s.get("hidden", false): continue
		var e := {"id": s.id, "name": s.name, "region": s.region, "pos": s.pos, "radius": s.radius}
		if s.has("gap"): e.gap = s.gap
		list.append(e)
	f = FileAccess.open(PUB, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"about": "Metres, x east, y up, z south. gap = free opening a jet can fly through: centre, direction, width, height. clear = circles [x, z, radius] without trees.",
		"places": list, "clear": clear}, " "))
