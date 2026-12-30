extends SceneTree
## Finds a spot for every site and writes explore/sites.json: tools/gd script res://explore/place.gd
## Rules: off roads, lots, streams, trees and landmark circles, and away from every challenge course.
var Trees: GDScript         # loaded late, it needs the World autoload
## id: [centre x, centre z, search radius, needed free radius, kind, extra]
const WANT := {
	"arrow": [-420, -2350, 500, 45, "flat", 0.06],
	"hare": [2600, 10800, 3600, 105, "flat", 0.13],
	"scarecrows": [-1500, 11400, 3600, 58, "flat", 0.09],
	"wrong_valley": [-500, -11800, 4600, 110, "snow", 0.55],
	"mailbox": [300, -12400, 4200, 10, "peak", 2000.0],
	"serpent": [-9300, -8300, 3500, 130, "water", 20.0],
	"upside_down": [-10500, -11500, 3200, 14, "cliff", 180.0],
	"port_patience": [10300, -700, 3000, 110, "flat", 0.02],
	"tea_dial": [8900, -1200, 2600, 110, "flat", 0.06],
	"organ": [9400, 8000, 3600, 30, "rim", 90.0],
	"paper_plane": [10800, 11400, 3600, 26, "flat", 0.12, 420.0],
	"lamp": [-11200, 3200, 3200, 60, "shallow", 9.0],
	"traffic_light": [-10800, -300, 3400, 60, "shallow", 14.0],
	"breakfast": [-10200, 11900, 2800, 28, "flat", 0.22],
	"lanterns": [9500, -9900, 1900, 170, "lake", 5.0],
	"kite": [9000, -9500, 6500, 18, "hill", 280.0],
	"last_stop": [-4600, -10600, 4800, 60, "strip", 0.24, 60.0],
}
var W: Node
var lines := []       # course segments [a, b]
var lots := []
var circles := []
var taken: Array[Vector3] = []

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	await process_frame
	W = root.get_node("World")
	Trees = load("res://vegetation/tree_query.gd")
	var courses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://challenges/courses.json"))
	for id in courses:
		var g: Array = courses[id].get("gates", [])
		if courses[id].has("start") and not g.is_empty(): g = [courses[id].start] + g
		for i in g.size() - 1: lines.append([Vector3(g[i][0], g[i][1], g[i][2]), Vector3(g[i + 1][0], g[i + 1][1], g[i + 1][2])])
	for l in W.land.get("lots", []): lots.append(Vector2(l.pos[0], l.pos[2]))
	for c in JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/places.json")).clear: circles.append(Vector3(c[0], c[1], c[2]))
	# The wind farm shows only its first turbine as a place: keep clear of all twelve
	var sites_: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/placement.json")).sites
	for q: String in sites_:
		if q.begins_with("turbine_"): circles.append(Vector3(sites_[q].pos[0], sites_[q].pos[2], 330.0))
	var out := {}
	for id: String in WANT:
		var best := _search(id, WANT[id])
		if best.is_empty(): print("NO SPOT ", id); continue
		out[id] = best
		taken.append(Vector3(best.pos[0], 0, best.pos[2]))
		print("%-14s %s yaw %.2f  course %.0f m  score %.1f" % [id, str(best.pos), best.yaw, best.course, best.score])
	var f := FileAccess.open("res://explore/sites.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	quit()

func _course(p: Vector3) -> float:
	var d := 1e9
	for l in lines: d = minf(d, Geometry3D.get_closest_point_to_segment(p, l[0], l[1]).distance_to(p))
	return d

func _px(im: Image, x: float, z: float) -> Color:
	var n := im.get_width()
	return im.get_pixel(clampi(int((x / 32768.0 + 0.5) * n), 0, n - 1), clampi(int((z / 32768.0 + 0.5) * n), 0, n - 1))

## Wild ground in a disc: no road, stream, garden, landmark or lot.
func _wild(x: float, z: float, r: float) -> bool:
	for k in 9:
		var q := Vector2(x, z) + (Vector2.from_angle(k * TAU / 8.0) * r if k < 8 else Vector2.ZERO)
		var a := _px(W.land_a, q.x, q.y); var b := _px(W.land_b, q.x, q.y)
		if a.r * 64.0 < 14.0 or a.b * 64.0 < 10.0 or b.r > 0.02: return false
	for c: Vector3 in circles:
		if Vector2(x - c.x, z - c.y).length() < c.z + r + 20.0: return false
	for l: Vector2 in lots:
		if absf(l.x - x) < r + 45.0 and absf(l.y - z) < r + 45.0: return false
	return true

func _trees(x: float, z: float, r: float) -> int:
	var n := 0
	for i in range(floori((x - r) / 8.0), ceili((x + r) / 8.0)):
		for j in range(floori((z - r) / 8.0), ceili((z + r) / 8.0)):
			if not Trees.tree_in_cell(i, j).is_empty(): n += 1
	return n

## Largest height difference to the plane through the middle, as a slope.
func _rough(x: float, z: float, r: float) -> float:
	var h: float = W.height_at(x, z); var worst := 0.0
	for k in 12:
		var q := Vector2.from_angle(k * TAU / 12.0)
		for f in [0.5, 1.0]: worst = maxf(worst, absf(W.height_at(x + q.x * r * f, z + q.y * r * f) - h) / (r * f))
	return worst

func _search(id: String, w: Array) -> Dictionary:
	var kind: String = w[4]; var r: float = w[3]; var lim: float = w[5]
	var list := []
	var step := 60.0
	var n := int(w[2] / step)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var x: float = w[0] + i * step; var z: float = w[1] + j * step
			if Vector2(i, j).length() > n or absf(x) > 15500.0 or absf(z) > 15500.0: continue
			var h: float = W.height_at(x, z); var lvl: float = W.water_level_at(x, z)
			var s := -1.0; var yaw := 0.0
			if w.size() > 6 and h < w[6]: continue
			match kind:
				"flat", "snow", "strip":
					if lvl > -900.0 or (kind == "snow" and h < 1450.0): continue
					var ro := _rough(x, z, r)
					if ro > lim: continue
					s = 100.0 * (1.0 - ro / lim)
					if kind == "strip": 
						# Hidden: high ground around
						var up := 0.0
						for k in 8: up += maxf(W.height_at(x + cos(k * TAU / 8.0) * 900.0, z + sin(k * TAU / 8.0) * 900.0) - h, 0.0)
						s += up / 12.0
				"peak":
					if h < lim: continue
					var up := true; var fall := 0.0
					for k in 12:
						var g: float = W.height_at(x + cos(k * TAU / 12.0) * 90.0, z + sin(k * TAU / 12.0) * 90.0)
						if g > h: up = false
						fall += h - g
					if not up: continue
					s = fall / 12.0
				"hill":
					if lvl > -900.0 or h < lim or h > 800.0: continue
					var ro := _rough(x, z, r)
					if ro > 0.30: continue
					var fall := 0.0
					for k in 8: fall += h - W.height_at(x + cos(k * TAU / 8.0) * 500.0, z + sin(k * TAU / 8.0) * 500.0)
					s = fall / 8.0
				"water", "lake":
					if lvl < -900.0: continue
					var ok := true
					for k in 12:
						var q := Vector2(x, z) + Vector2.from_angle(k * TAU / 12.0) * r * (1.0 if k % 2 else 0.6)
						if W.water_level_at(q.x, q.y) - W.height_at(q.x, q.y) < 3.0 or W.water_level_at(q.x, q.y) < -900.0: ok = false
					if not ok or lvl - h < lim: continue
					s = 100.0 - Vector2(i, j).length() * step / w[2] * 60.0
				"shallow":
					if lvl < -900.0 or h < -lim or h > -2.5: continue
					var ok := true
					for k in 12:
						var q := Vector2(x, z) + Vector2.from_angle(k * TAU / 12.0) * r
						if W.water_level_at(q.x, q.y) < -900.0 or W.height_at(q.x, q.y) > -1.0: ok = false
					if not ok: continue
					s = 100.0 - absf(h + 4.5) * 8.0 - Vector2(i, j).length() * step / w[2] * 40.0
				"cliff":
					var nn: Vector3 = W.normal_at(x, z, 14.0)
					if lvl > -900.0 or h < lim or h > 620.0 or nn.y > 0.62: continue
					var f := Vector2(nn.x, nn.z).normalized()
					# Open water in front, so that a jet can pass
					var ok := true
					for d in [260.0, 420.0, 600.0]:
						if W.surface_at(x + f.x * d, z + f.y * d) > h - 60.0: ok = false
					if not ok: continue
					yaw = atan2(-f.x, -f.y)
					s = 100.0 * (1.0 - nn.y)
				"rim":
					if _rough(x, z, r) > 0.10 or lvl > -900.0: continue
					for k in 12:
						var d := Vector2.from_angle(k * TAU / 12.0)
						var drop: float = h - W.height_at(x + d.x * 120.0, z + d.y * 120.0)
						if drop < lim: continue
						# The rim must run on for 200 m each way at about the same height
						var o := d.orthogonal(); var flat := 0.0
						for e in range(-5, 6): flat = maxf(flat, absf(W.height_at(x + o.x * e * 40.0 - d.x * 20.0, z + o.y * e * 40.0 - d.y * 20.0) - h))
						if flat < 14.0 and drop - flat * 3.0 > s: s = drop - flat * 3.0; yaw = atan2(-d.x, -d.y)
					if s <= 0.0: continue
			list.append([s, x, z, h if lvl < -900.0 else lvl, yaw])
	list.sort_custom(func(a, b): return a[0] > b[0])
	var tried := 0
	for e: Array in list:
		var p := Vector3(e[1], e[3], e[2])
		if taken.any(func(t): return Vector2(t.x - p.x, t.z - p.z).length() < 1500.0): continue
		var c := _course(p + Vector3.UP * 20.0)
		if c < r + 160.0: continue
		if not kind in ["water", "lake", "shallow"] and not _wild(p.x, p.z, r): continue
		tried += 1
		if tried > 900: break
		if not kind in ["water", "lake", "shallow", "snow", "peak", "cliff"] and _trees(p.x, p.z, r + 6.0) > ({"hare": 5, "last_stop": 4, "kite": 6}.get(id, 0)): continue
		return {"pos": [p.x, snappedf(p.y, 0.01), p.z], "yaw": snappedf(e[4], 0.001), "course": c, "score": e[0]}
	return {}
