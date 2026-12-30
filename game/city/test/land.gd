extends SceneTree
## Landings on the city airport with every aircraft, like fleet/test/fly_all.gd, from both ends; solid things of the city on the way count as crashes.
## Also how far the courses, secrets and events of the game stay from anything solid here: tools/gd script res://city/test/land.gd
const DT := 1.0 / 120.0
var world: Node
var boxes := []

func _initialize() -> void: _run.call_deferred()

func hit(p: Vector3, r: float) -> bool:
	for b: AABB in boxes: if b.grow(r).has_point(p): return true
	return false

func _run() -> void:
	await process_frame
	world = root.get_node("World"); var F: GDScript = load("res://fleet/fleet.gd"); var Model: GDScript = load("res://flight/flight_model.gd"); var bad := 0
	var f := FileAccess.open_compressed("res://city/data/places.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD); var o: Dictionary = bytes_to_var(f.get_buffer(f.get_length())); var all_boxes := []
	for k in o.solid:
		var d: PackedFloat32Array = o.solid[k][0]
		for i in range(0, d.size(), 7): all_boxes.append(AABB(Vector3(d[i] - d[i + 3] * 0.5, d[i + 1] - d[i + 4] * 0.5, d[i + 2] - d[i + 5] * 0.5), Vector3(d[i + 3], d[i + 4], d[i + 5])))
		for h: PackedVector3Array in o.solid[k][1]:
			var a := AABB(h[0], Vector3.ZERO)
			for p in h: a = a.expand(p)
			all_boxes.append(a)
	_far(all_boxes)
	for b: AABB in all_boxes: if b.position.z < 14850.0 and b.end.z > 14250.0: boxes.append(b)
	for id: StringName in F.IDS:
		var k: RefCounted = F.get_plane(id); var s: float = k.vs; var good := 0; var all := 0; var why := {}; var long := 0.0
		for east: float in [1.0, -1.0]:
			for speed: float in [85.0, 120.0, 160.0]:
				for glide: float in [3.0, 6.0]:
					for level: float in [0.0, 8.0]:
						for off: float in [0.0, 12.0]:
							for gear: bool in [true, false]:
								for keys: bool in [false, true]:
									var m: RefCounted = Model.new(); m.set_plane(k); m.assist = true; m.arcade = true
									var way := Vector3(east, 0, 0); var spot := CityField.MID - way * (CityField.HALF - 350.0); var slope := -deg_to_rad(glide); var h := 150.0
									var from := spot - way * h / tan(deg_to_rad(glide)) + Vector3(0, h, off)
									m.reset(Transform3D(Basis(Vector3.UP, -PI * 0.5 * east) * Basis(Vector3.RIGHT, slope), from), speed * s)
									m._auto_gear_done = true; m.gear_down = gear; m.gear = 1.0 if gear else 0.0; m.throttle = clampf((speed - 85.0) / 210.0, 0.0, 0.5)
									var t := 0.0; var touched := false; var wall := false
									while t < 75.0 and not m.crashed and not wall:
										t += DT; var to: Vector3 = (spot - m.pos).normalized(); var flat: bool = level > 0.0 and m.agl < level + 2.0; var past: bool = (m.pos - spot).dot(way) > -50.0
										if keys: m.aim_on = false; m.stick.y = clampf(((0.02 if flat else slope) - asin(-m.basis.z.y)) * 6.0, -1.0, 1.0) if not m.on_ground else 0.0
										else: m.aim_on = true; m.aim = Vector3(way.x, 0.0, to.z).normalized() if flat or m.on_ground or past else to
										if m.on_ground:
											touched = true; m.throttle = 0.0; m.brake = 1.0
											if m.speed < 8.0: break
										elif flat: m.throttle = 0.0
										m.step(DT); wall = hit(m.pos, 6.0) and m.agl > 5.0
									all += 1; var run: float = (m.pos - spot).dot(way)
									if touched and not m.crashed and not wall and run < 2250.0: good += 1; long = maxf(long, run)
									else: var w := "%s" % ["hit a building" if wall else m.crash_reason if m.crashed else "never down" if not touched else "ran off the end"]; why[w] = why.get(w, []) + ["%d/%d/%d/%d/%d%s@%.0f,%.1f,%.0f g%.1f v%.0f/%.1f gear%d" % [east, speed, glide, level, off, "k" if keys else "m", m.pos.x, m.pos.y, m.pos.z, world.height_at(m.pos.x, m.pos.z), m.speed, m.vel.y, int(m.gear * 10)]]
		print("CITY LAND %-10s %d of %d, stopped at most %.0f m after the aim " % [id, good, all, long], why); bad += all - good
		var m: RefCounted = Model.new(); m.set_plane(k); m.assist = true; m.arcade = true; m.reset(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-500, 6, 14600)), 0.0); var t := 0.0; var low := 1e9; var up := 0.0
		while t < 45.0 and not m.crashed and not hit(m.pos, 10.0):
			t += DT; m.throttle = 1.0; m.stick.y = 0.6 if m.on_ground and m.speed > k.v_rotate else 0.0; m.step(DT)
			if up == 0.0 and not m.on_ground and m._air_time > 1.0: up = -500.0 - m.pos.x
		if t < 45.0: bad += 1
		print("   take-off to the west after %.0f m, %s" % [up, "clear" if t >= 45.0 else "HIT %s" % m.pos])
	print("CITY LAND failed=%d" % bad); quit(1 if bad else 0)

func _far(b: Array) -> void:
	var best := []
	var seen := func(what: String, p: Vector3) -> void:
		if p.x < -8000.0 or p.x > 500.0 or p.z < 9000.0: return
		var m := 1e9
		for a: AABB in b: m = minf(m, p.distance_to(p.clamp(a.position, a.end)))
		if m < 600.0: best.append([m, what, p])
	var walk := func(n: Variant, path: String, me: Callable) -> void:
		if n is Dictionary:
			for k: String in n: me.call(n[k], path + "/" + k, me)
		elif n is Array:
			if n.size() >= 3 and n[0] is float and n[1] is float and n[2] is float: seen.call(path, Vector3(n[0], n[1], n[2]))
			else: for i in n.size(): me.call(n[i], path + ("/%d" % i if path.count("/") < 3 else ""), me)
	for p in ["res://challenges/courses.json", "res://explore/sites.json", "res://landmarks/places.json"]: walk.call(JSON.parse_string(FileAccess.get_file_as_string(p)), p.get_file(), walk)
	best.sort_custom(func(x, y): return x[0] < y[0]); print("NEAREST to the city's solids (under 600 m): ", best.size())
	for e in best.slice(0, 12): print("   %.0f m  %s %s" % e)
