extends Node3D
## Builds every landmark from placement.json (written by bake.gd). Houses, roads and rocks find their own ground height here.
const Kit := preload("res://landmarks/kit.gd")
const FAR := 9000.0              # moving things stand still beyond this
var K: RefCounted
var S := {}                      # sites by id
var rng := RandomNumberGenerator.new()
var movers: Array[Callable] = [] # called with (seconds, delta)
var near := {}                   # region -> camera is close
var _t := 0.0
var _tick := 0.0
var _dark := false
var _road_pts: Array = []        # country roads as lists of Vector2
var _groups: Array = []          # [centre, reach, callables]
var _night_lights: Array[Light3D] = []

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://landmarks/placement.json"))
	if not d is Dictionary:
		push_error("landmarks: no placement.json; run landmarks/bake.gd")
		return
	S = d.sites
	if d.key != load("res://landmarks/placer.gd").map_key(World):
		push_warning("landmarks: the maps changed; run tools/gd script res://landmarks/bake.gd")
	rng.seed = 5
	K = Kit.new(self)
	_roads(d.get("roads", []))
	for f: Callable in [_canyon, _desert, _alps, _grass, _coast, _fjord, _volcano, _autumn]:
		f.call()
	K.flush()
	Settings.changed.connect(_on_setting)
	_apply_quality()

# ---- helpers

func at(id: String) -> Vector3: return Vector3(S[id].pos[0], S[id].pos[1], S[id].pos[2]) if S.has(id) else Vector3.ZERO
func h(x: float, z: float) -> float: return World.height_at(x, z)
func wet(x: float, z: float) -> bool: return World.water_level_at(x, z) > -999.0
func yaw_to(d: Vector2) -> Basis: return Basis(Vector3.UP, atan2(-d.y, d.x))      # local +x looks along d
func compass(deg: float) -> Vector2: return Vector2(sin(deg_to_rad(deg)), -cos(deg_to_rad(deg)))
func shade(v := 0.12) -> Color:
	var g = 1.0 + rng.randf_range(-v, v)
	return Color(g * (1.0 + rng.randf_range(-0.03, 0.03)), g, g * (1.0 + rng.randf_range(-0.04, 0.03)))

## Ground for a w x l footprint: [height to stand on, slope across it, dry].
func footing(p: Vector2, d: Vector2, w: float, l: float) -> Array:
	var hi = -1e9; var lo = 1e9; var dry = true
	for a in [-0.5, 0.0, 0.5]:
		for b in [-0.5, 0.0, 0.5]:
			var q: Vector2 = p + d * a * w + d.orthogonal() * b * l
			var y = h(q.x, q.y)
			hi = maxf(hi, y); lo = minf(lo, y)
			if wet(q.x, q.y): dry = false
	return [lerpf(lo, hi, 0.85), hi - lo, dry]

func group(centre: Vector3, reach: float, f: Callable) -> void:
	_groups.append([centre, reach, f, false])

func span_xform(id: String) -> Transform3D:
	var a = Vector3(S[id].a[0], S[id].a[1], S[id].a[2]); var b = Vector3(S[id].b[0], S[id].b[1], S[id].b[2])
	return Transform3D(yaw_to(Vector2(b.x - a.x, b.z - a.z).normalized()), (a + b) * 0.5)

func bridge(id: String) -> Node3D:
	if not S.has(id): return null
	var n: Node3D = K.put(id, span_xform(id))
	var w = []
	for e: Array in K.meta(id).get("wires", []):
		w.append([Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]), 0.0, e[6]])
	K.cables(w, n, 3500.0)
	return n

func _roads(list: Array) -> void:
	for r: Dictionary in list:
		var p = PackedVector2Array()
		for q: Array in r.points: p.append(Vector2(q[0], q[1]))
		_road_pts.append(Array(p))
		K.ribbon(p, 6.5 if r.kind == 0 else 5.0, int(r.kind), 7.0, 3, 5000.0)
		if r.kind == 1 and (r.from == "boneyard" or r.from == "solar"): _poles(p)

func _poles(p: PackedVector2Array) -> void:
	var c = Curve2D.new()
	for q in p: c.add_point(q)
	var l = c.get_baked_length(); var last = []; var w = []
	for i in int(l / 48.0) + 1:
		var o = c.sample_baked(i * 48.0); var d = (c.sample_baked(i * 48.0 + 5.0) - c.sample_baked(maxf(i * 48.0 - 5.0, 0.0))).normalized()
		o += d.orthogonal() * 8.0
		var b = yaw_to(d.orthogonal()) * Basis(Vector3.BACK, rng.randf_range(-0.035, 0.035))
		var t = Transform3D(b, Vector3(o.x, h(o.x, o.y), o.y))
		K.add("poles%d%d" % [int(p[0].x), i / 14], "pole", t, shade())
		var tips = []
		for x in [-1.05, -0.55, 0.55, 1.05]: tips.append(t * Vector3(x, 9.3, 0))
		for k in last.size(): w.append([last[k], tips[k], 0.7, 0.012])
		last = tips
	K.cables(w, null, 1600.0)

func rock_mat(kind: int) -> ShaderMaterial:
	var m: ShaderMaterial = K.mat("rock")
	var t: ShaderMaterial = null
	# The terrain has the same textures in memory already.
	for n in get_parent().get_children():
		if n.scene_file_path == "res://terrain/terrain.tscn" and n.get("_mat") is ShaderMaterial: t = n.get("_mat")
	if t == null and not has_meta("det"):
		set_meta("det", [load("res://terrain/tex/detail_a.res").make(), load("res://terrain/tex/detail_b.res").make()])
	m.set_shader_parameter("det_a", t.get_shader_parameter("det_a") if t else get_meta("det")[0])
	m.set_shader_parameter("det_b", t.get_shader_parameter("det_b") if t else get_meta("det")[1])
	m.set_shader_parameter("noise_tex", load("res://terrain/tex/noise.res"))
	m.set_shader_parameter("kind", kind)
	return m

func _night_lamp(p: Vector3, color: Color, energy: float, reach: float, always := false) -> void:
	var l = OmniLight3D.new()
	l.position = p; l.light_color = color; l.light_energy = energy; l.omni_range = reach
	l.distance_fade_enabled = true; l.distance_fade_begin = 2500.0; l.distance_fade_length = 800.0
	add_child(l)
	if not always: _night_lights.append(l)

# ---- regions

func _canyon() -> void:
	var red = rock_mat(0)
	for id in ["arch_river", "arch_gorge", "arch_mesa"]:
		if not S.has(id): continue
		var d = Vector2(S[id].gap.dir[0], S[id].gap.dir[2])
		K.put(S[id].model, Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(S[id].pos[0], S[id].base, S[id].pos[2])), null, red, 14000.0)
	bridge("canyon_bridge")
	for i in 5:
		if not S.has("balance_%d" % i): continue
		var o = at("balance_%d" % i)
		for k in 3 + i % 2:
			var p = Vector2(o.x, o.z) + Vector2.from_angle(k * 2.4 + i) * (0.0 if k == 0 else 26.0 + 9.0 * k)
			var s = rng.randf_range(0.65, 1.0) if k else 1.15
			K.add("balance", "hoodoo_%d" % ((i + k) % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x, h(p.x, p.y) - 0.5, p.y)))
	K.flush(red, "balance")

func _desert() -> void:
	if S.has("salt_track"):
		var a = Vector2(S.salt_track.a[0], S.salt_track.a[2]); var b = Vector2(S.salt_track.b[0], S.salt_track.b[2]); var d = (b - a).normalized()
		K.ribbon(PackedVector2Array([a, a.lerp(b, 0.33), a.lerp(b, 0.66), b]), 58.0, 3, 24.0, 6, 9000.0)
		for i in 17:
			for s in [-1.0, 1.0]:
				var p: Vector2 = a + d * (i * 260.0 + 20.0) + d.orthogonal() * 36.0 * s
				K.add("salt%d" % (i / 6), "marker", Transform3D(yaw_to(d.orthogonal()), Vector3(p.x, h(p.x, p.y), p.y)))
		var car = a + d * 90.0
		K.put("record_car", Transform3D(yaw_to(d.orthogonal()), Vector3(car.x, h(car.x, car.y) + 0.1, car.y)), null, null, 2500.0)
	if S.has("salt_camp"):
		var o = at("salt_camp"); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 40, 36)
		K.put("camp", Transform3D(Basis(Vector3.UP, deg_to_rad(-S.salt_camp.heading)), Vector3(o.x, f[0], o.z)), null, null, 7000.0)
	if S.has("solar"): _solar()
	if S.has("boneyard"):
		var o = at("boneyard"); var old: ShaderMaterial = K.solid.duplicate()
		old.set_shader_parameter("rust_more", 1.0)
		for i in 5:       # rows of old aircraft
			for j in 7:
				var p = Vector2(o.x - 190.0 + i * 88.0 + rng.randf_range(-5, 5), o.z - 210.0 + j * 66.0 + rng.randf_range(-5, 5))
				var kind: int = [0, 1, 2, 0, 1][(i * 2 + j / 3) % 5] if (i + j) % 6 else 3
				var turn = deg_to_rad(20.0 + i * 3.0 + rng.randf_range(-7, 7))
				var b = Basis(Vector3.UP, turn) * Basis(Vector3.BACK, rng.randf_range(-0.03, 0.03) if kind else -0.07)
				if kind == 2:
					for m in 3:
						var q = p + Vector2(m * 17.0 - 17.0, (m % 2) * 7.0)
						K.add("bones%d" % (i / 3), "hulk_2", Transform3D(b, Vector3(q.x, h(q.x, q.y), q.y)), Color(0.8 + 0.3 * rng.randf(), 0.95, 0.9))
				else:
					K.add("bones%d" % (i / 3), "hulk_%d" % kind, Transform3D(b, Vector3(p.x, h(p.x, p.y) - (1.3 if kind == 0 else 0.0), p.y)), shade(0.2))
		for c in ["bones0", "bones1"]: K.flush(old, c)
		K.ribbon(PackedVector2Array([Vector2(o.x - 230, o.z), Vector2(o.x, o.z + 6), Vector2(o.x + 230, o.z)]), 7.0, 1)
	if S.has("mine"):
		var o = at("mine"); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 40, 60)
		K.put("mine", Transform3D(Basis(Vector3.UP, 0.7), Vector3(o.x, f[0] - 0.6, o.z)), null, null, 7000.0)

func _solar() -> void:
	var o = at("solar")
	K.put("solar_tower", Transform3D(Basis(), o), null, null, 16000.0)
	var m: ShaderMaterial = K.mat("mirror")
	m.set_shader_parameter("receiver", o + Vector3(0, 127, 0))
	var r = 78.0; var row = 0
	while r < 540.0:
		var n = int(TAU * r / (13.5 + r * 0.012)); 
		for i in n:
			var a = (i + 0.5 * (row % 2)) * TAU / n
			var p = Vector2(o.x, o.z) + Vector2.from_angle(a) * r
			if absf(p.x - o.x) < 7.0 and p.y > o.z: continue      # service road
			var y = h(p.x, p.y)
			K.add("mirror%d" % (int(a / TAU * 4.0) % 4), "heliostat", Transform3D(Basis(), Vector3(p.x, y + 4.6, p.y)), Color.WHITE, false)
			K.add("mpost%d" % (int(a / TAU * 4.0) % 4), "mirror_post", Transform3D(Basis(), Vector3(p.x, y, p.y)), Color.WHITE, false)
		r += 12.5 + r * 0.016; row += 1
	for i in 4:
		K.flush(m, "mirror%d" % i)
	for e: Array in K.ranged.slice(-8):    # the field must be seen from far away
		if e[0].name == "heliostat": e[1] = 14000.0; e[0].visibility_range_end = 14000.0; e[0].cast_shadow = 0
	K.ribbon(PackedVector2Array([Vector2(o.x, o.z + 40), Vector2(o.x, o.z + 300), Vector2(o.x, o.z + 580)]), 8.0, 1)
	# The receiver glows while the sun is up.
	var g = MeshInstance3D.new()
	var c = CylinderMesh.new(); c.top_radius = 6.08; c.bottom_radius = 6.08; c.height = 13.0; c.cap_top = false; c.cap_bottom = false
	g.mesh = c; g.position = o + Vector3(0, 127, 0); g.visibility_range_end = 16000.0
	var hot = StandardMaterial3D.new()
	hot.albedo_color = Color(0.05, 0.05, 0.05); hot.emission_enabled = true; hot.emission = Color(1.0, 0.86, 0.62); hot.emission_energy_multiplier = 0.0
	g.material_override = hot
	add_child(g)
	group(o, 20000.0, func(_s, _d): 
		var sun: Vector3 = _sun_dir()
		hot.emission_energy_multiplier = 9.0 * smoothstep(0.03, 0.25, sun.y) * (0.0 if _dark else 1.0))

func _sun_dir() -> Vector3:
	for l: DirectionalLight3D in _suns():
		return l.global_basis.z
	return Vector3(0.4, 0.6, 0.7)

var _sun_list: Array = []
func _suns() -> Array:
	if _sun_list.is_empty() or not is_instance_valid(_sun_list[0]):
		_sun_list = get_tree().root.find_children("*", "DirectionalLight3D", true, false).slice(0, 1)
	return _sun_list

## Houses along streets that leave a centre. kinds: model -> [width, length].
func _village(id: String, streets: Array, kinds: Array, count: int, gap: float, off: float, road: int, tint := 0.14, max_slope := 5.0) -> void:
	var o = at(id); var c = Vector2(o.x, o.z); var taken: Array[Vector3] = [Vector3(c.x, c.y, 26.0)]; var made = 0
	for e: Array in streets:
		var a = deg_to_rad(e[0]); var len_: float = e[1]; var bend: float = e[2]
		var p = c + Vector2.from_angle(a) * 24.0; var pts = PackedVector2Array([c, p]); var d = Vector2.from_angle(a)
		var s = 0.0
		while s < len_:
			d = d.rotated(deg_to_rad(bend) * 10.0 / 100.0)
			# On a slope the street turns along the hill.
			var n = World.normal_at(p.x, p.y, 25.0); var g = Vector2(n.x, n.z)
			if g.length() > 0.12: d = (d - g.normalized() * d.dot(g.normalized()) * 0.25).normalized()
			p += d * 10.0; s += 10.0
			if wet(p.x + d.x * 20.0, p.y + d.y * 20.0) or _on_pitch(p, 12.0): break
			pts.append(p)
		if pts.size() < 4: continue
		if road >= 0: K.ribbon(pts, 6.0 if road == 0 else 4.5, road, 6.0, 3, 4500.0)
		for side in [-1.0, 1.0]:
			var i = 2.0
			while i < pts.size() - 1:
				var q = pts[int(i)]; var t = (pts[mini(int(i) + 1, pts.size() - 1)] - pts[int(i) - 1]).normalized(); var out: Vector2 = t.orthogonal() * side
				var k: Array = kinds[rng.randi() % kinds.size()]
				var w: Vector2 = q + out * (off + k[1] * 0.5 + rng.randf_range(0.0, 5.0)); var r: float = k[2] * 0.62 + 2.5
				var ok = made < count and not _on_pitch(w, r)
				for u in taken:
					if Vector2(u.x, u.y).distance_to(w) < u.z + r: ok = false
				var f = footing(w, out, k[1], k[2])
				if ok and f[1] < max_slope and f[2]:
					taken.append(Vector3(w.x, w.y, r)); made += 1
					K.add(id, k[0], Transform3D(yaw_to(-out).rotated(Vector3.UP, rng.randf_range(-0.09, 0.09)), Vector3(w.x, f[0], w.y)), shade(tint))
				i += (k[2] + gap + rng.randf_range(0.0, gap)) / 10.0
			for j in range(3, pts.size(), 4):
				var l: Vector2 = pts[j] + (pts[j] - pts[j - 1]).normalized().orthogonal() * side * 3.9
				if (j / 4) % 2 == (0 if side < 0 else 1):
					K.add(id + "l", "street_lamp", Transform3D(yaw_to((pts[j] - l).normalized()), Vector3(l.x, h(l.x, l.y), l.y)), Color.WHITE, false)

## Streets and houses keep off the football pitch.
func _on_pitch(p: Vector2, r: float) -> bool:
	if not S.has("football"): return false
	var q = at("football")
	return absf(p.x - q.x) < 42.0 + r and absf(p.y - q.z) < 62.0 + r

## The pitch moves sideways until no country road crosses it.
func _clear_pitch() -> void:
	if not S.has("football"): return
	var p = at("football"); var near_x = []
	for r: Array in _road_pts:
		for i in r.size() - 1:
			for k in 8:
				var q: Vector2 = r[i].lerp(r[i + 1], k / 8.0)
				if absf(q.y - p.z) < 70.0 and absf(q.x - p.x) < 140.0: near_x.append(q.x)
	for step in 30:
		for s in [1.0, -1.0]:
			var x: float = p.x + s * step * 5.0
			if near_x.all(func(q): return absf(q - x) > 46.0):
				S.football.pos[0] = x; S.football.pos[1] = h(x, p.z)
				return

func _grass() -> void:
	_clear_pitch()
	var kinds = [["dk_house_0", 9.0, 13.0], ["dk_house_1", 8.6, 11.0], ["dk_house_2", 9.6, 15.0], ["dk_house_3", 8.8, 18.0], ["dk_house_0", 9.0, 13.0]]
	var plans = [[[20, 260, 14], [140, 240, -16], [265, 280, 10], [320, 170, 20]], [[60, 230, -12], [190, 260, 14], [300, 200, 12]], [[0, 220, 12], [110, 210, 16], [230, 260, -14]]]
	for i in 3:
		var id = "village_%d" % i
		if not S.has(id): continue
		_village(id, plans[i], kinds, 46 - i * 8, 7.0, 7.0, 0)
		var o = at(id); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 16, 40)
		K.put("church", Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.15 * i), Vector3(o.x, f[0], o.z)), null, null, 9000.0)
		_night_lamp(o + Vector3(16, 9, 14), Color(1.0, 0.78, 0.5), 5.0, 45.0)
	if S.has("football"):
		var o = at("football"); var c = Vector2(o.x, o.z)
		K.ribbon(PackedVector2Array([c - Vector2(0, 57.5), c, c + Vector2(0, 57.5)]), 74.0, 2, 5.0, 10, 5000.0)
		for s in [-1.0, 1.0]:
			var z: float = c.y + 52.5 * s
			K.add("football", "goal", Transform3D(Basis(Vector3.UP, 0.0 if s > 0 else PI), Vector3(c.x, h(c.x, z) + 0.05, z)))
	for i in 7:
		var id = "farm_%d" % i
		if not S.has(id): continue
		var o = at(id); var c = Vector2(o.x, o.z); var d = Vector2.from_angle(i * 1.3); var f = footing(c, d, 40, 40)
		K.add("farms%d" % (i / 3), "farmyard", Transform3D(yaw_to(d), Vector3(o.x, f[0], o.z)), shade(0.1))
		for k in 2:
			var p = c + d.orthogonal() * (52.0 if k == 0 else -50.0) + d * 6.0; var g = footing(p, d, 16, 34)
			if g[1] < 5.0 and g[2]: K.add("farms%d" % (i / 3), "barn", Transform3D(yaw_to(d if k == 0 else d.orthogonal()), Vector3(p.x, g[0], p.y)), shade(0.15))
		for k in 14:
			var p = c + d * (90.0 + rng.randf_range(0, 60)) + d.orthogonal() * rng.randf_range(-50, 50)
			K.add("cows%d" % i, "cow", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(p.x, h(p.x, p.y), p.y)), Color(1.6, 1.6, 1.6) if rng.randf() < 0.3 else shade(0.3), false)
	var rot = []
	for i in 12:
		var id = "turbine_%d" % i
		if not S.has(id): continue
		var n: Node3D = K.put("turbine", Transform3D(Basis(), at(id)), null, null, 14000.0)
		var r: Node3D = K.put("rotor", Transform3D(Basis(), Vector3(0, 93.5, -7.2)), n, null, 14000.0, false)
		rot.append([n, r, 1.05 + 0.06 * (i % 3), i * 0.7])
	if not rot.is_empty():
		var wind: Vector2 = Vector2(6, 2).normalized()
		for e: Array in rot: e[0].basis = Basis(Vector3.UP, atan2(wind.x, wind.y))
		group(rot[5][0].position if rot.size() > 5 else rot[0][0].position, FAR, func(s, _d):
			for e: Array in rot: e[1].basis = Basis(Vector3.BACK, fmod(s * e[2] + e[3], TAU)))
	bridge("stone_bridge")
	if S.has("balloons"):
		var o = at("balloons")
		for i in 6:
			var c = Vector2(o.x, o.z) + Vector2.from_angle(i * 1.9) * (180.0 + 210.0 * i)
			var alt = 130.0 + 75.0 * ((i * 3) % 5)
			var n: Node3D = K.put("balloon_%d" % (i % 3), Transform3D(Basis(Vector3.UP, i), Vector3(c.x, h(c.x, c.y) + alt, c.y)), null, null, 9000.0)
			var base = n.position; var ph = i * 1.7
			group(base, FAR, func(s, _d): n.position = base + Vector3(sin(s * 0.011 + ph) * 90.0, sin(s * 0.05 + ph) * 9.0, cos(s * 0.008 + ph) * 120.0 - 120.0 * cos(ph)))

func _alps() -> void:
	var kinds = [["chalet_0", 13.0, 13.0], ["chalet_1", 15.0, 17.0], ["chalet_2", 12.0, 11.0], ["chalet_0", 13.0, 13.0]]
	if S.has("alp_village"):
		_village("alp_village", [[10, 260, 10], [100, 230, -14], [190, 260, 12], [280, 240, -10], [55, 200, 20], [235, 200, 15]], kinds, 52, 8.0, 6.0, 0, 0.18, 7.0)
		var o = at("alp_village"); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 14, 36)
		K.put("alp_church", Transform3D(Basis(Vector3.UP, 0.6), Vector3(o.x, f[0], o.z)), null, null, 9000.0)
		_night_lamp(o + Vector3(13, 10, 13), Color(1.0, 0.8, 0.55), 5.0, 50.0)
	if S.has("observatory"):
		K.put("observatory", Transform3D(Basis(Vector3.UP, 0.4), at("observatory") + Vector3(0, 1.0, 0)), null, null, 16000.0)
	if S.has("cable_car") and S.has("alp_village"): _ropeway(at("cable_car"), at("alp_village"), "cabin", 2, 7.0, 4.0)
	for i in 2:
		if S.has("ski_%d" % i): _ropeway(Vector3(S["ski_%d" % i].b[0], S["ski_%d" % i].b[1], S["ski_%d" % i].b[2]), at("ski_%d" % i), "chair", 40, 2.6, 2.4)
	if S.has("dam"):
		bridge("dam")
		var x = span_xform("dam"); var up: float = S.dam.get("up", -1.0)
		_reservoir(x, up)
		var sp: Array = K.meta("dam").get("spill", [])
		if not sp.is_empty():
			var fm: ShaderMaterial = K.mat("foam"); fm.set_shader_parameter("kind", 1)
			var v = PackedVector3Array(); var n = PackedVector3Array(); var uv = PackedVector2Array(); var ix = PackedInt32Array()
			var prof = [[-0.6, 4.7], [-5.0, 5.7], [-14.0, 9.0], [sp[1], 14.5], [sp[1] - 2.0, 24.0]]
			for r in prof.size():
				for k in 2:
					v.append(Vector3(k * 13.0 - 6.5, prof[r][0], sp[0] + sp[2] * (prof[r][1] - 4.4))); n.append(Vector3(0, 0.4, sp[2])); uv.append(Vector2(k, -prof[r][0] / 14.0))
				if r: ix.append_array([r * 2 - 2, r * 2 - 1, r * 2, r * 2 - 1, r * 2 + 1, r * 2])
			var w = MeshInstance3D.new(); w.mesh = K._mesh(v, n, uv, PackedColorArray(), ix); w.material_override = fm; w.transform = x; w.visibility_range_end = 5000.0
			add_child(w)
	if S.has("viaduct"):
		bridge("viaduct")
		var x = span_xform("viaduct"); var half: float = S.viaduct.length * 0.5 + 17.0; var cars = []
		for i in 4:
			cars.append(K.put("train_loco" if i == 0 else "train_car", x, null, null, 5000.0, false))
		group(x.origin, 6000.0, func(s, _d):
			var run = 2.0 * half + 420.0; var u = fmod(s * 17.0, run * 2.0); var fwd = u < run
			var lead = (u if fwd else 2.0 * run - u) - half - 60.0
			for i in 4:
				var p = lead - (17.5 * i + (0.0 if i == 0 else 1.0))
				cars[i].visible = absf(p) < half - 9.0
				cars[i].transform = x * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(p, 0.02, 0)))

## Water from the wall up to the lake, in the lake's own material. Only where the lake itself does not reach.
func _reservoir(x: Transform3D, up: float) -> void:
	const LEVEL := 430.0
	const C := 6.0
	var m: Material = null
	for n in get_parent().find_children("*", "MeshInstance3D", true, false):
		var c = n.material_override
		if c is ShaderMaterial and c.shader and c.shader.resource_path == "res://water/inland.gdshader" and (m == null or n.name.contains("alp_lake")): m = c
	if m == null:
		m = K.mat("still"); m.set_shader_parameter("deep", Color("#2f7f83"))
	var l: float = S.dam.length; var half = l * 0.5 + 30.0; var nx = int(2.0 * half / C); var sag = l * 0.09
	var v = PackedVector3Array(); var nn = PackedVector3Array(); var uv = PackedVector2Array(); var ix = PackedInt32Array(); var id = {}
	for i in nx:
		var a = -half + i * C
		var wall = sag * (1.0 - pow(2.0 * (a + C * 0.5) / (l + 40.0), 2.0)) + 1.0
		for j in 60:
			var use = false; var q = []
			for e in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var w: Vector3 = x * Vector3(a + e[0] * C, 0.0, up * (wall + (j + e[1]) * C))
				q.append(Vector3(w.x, LEVEL + 0.02, w.z))
				if h(w.x, w.z) < LEVEL and World.water_level_at(w.x, w.z) < LEVEL - 0.5: use = true
			if not use: continue
			var o = v.size()
			v.append_array(q); ix.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
			for k in 4: nn.append(Vector3.UP); uv.append(Vector2.ZERO)
	if v.is_empty(): return
	var g = MeshInstance3D.new(); g.name = "reservoir"; g.mesh = K._mesh(v, nn, uv, PackedColorArray(), ix)
	g.material_override = m; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)

## Cable between two stations with masts where the ground comes close. a: top, b: bottom.
func _ropeway(a: Vector3, b: Vector3, car: String, count: int, speed: float, half_w: float) -> void:
	var d = Vector2(b.x - a.x, b.z - a.z); var l = d.length(); d /= l
	var big = car == "cabin"
	var up = 9.0 if not big else 7.6; var clear = 7.0 if not big else 14.0
	var pts = [[0.0, a.y + up]]; var s = 0.0; var y0: float = a.y + up
	# Walk down: put a mast wherever the straight line to a further point would touch the ground.
	while s < l - 1.0:
		var best = minf(s + 60.0, l)
		var far = minf(l, s + (1500.0 if big else 130.0)); var t = far
		while t > s + 60.0:
			var p = Vector2(a.x, a.z) + d * t
			var y1: float = (b.y + up) if t >= l - 1.0 else h(p.x, p.y) + (26.0 if big else 11.0)
			var ok = true
			for k in range(1, 16):
				var u = k / 16.0; var q = Vector2(a.x, a.z) + d * lerpf(s, t, u)
				if u * (t - s) > 25.0 and (1.0 - u) * (t - s) > 25.0 and lerpf(y0, y1, u) - 4.0 * u * (1.0 - u) * (t - s) * 0.02 < h(q.x, q.y) + clear * 0.6: ok = false
			if ok: best = t; break
			t -= 40.0 if big else 14.0
		s = best
		var e = Vector2(a.x, a.z) + d * s
		y0 = (b.y + up) if s >= l - 1.0 else h(e.x, e.y) + (26.0 if big else 11.0)
		pts.append([s, y0])
	var side = d.orthogonal(); var w = []; var id = "rope%d" % int(a.x)
	for i in range(1, pts.size()):
		var p0: Vector2 = Vector2(a.x, a.z) + d * pts[i - 1][0]; var p1: Vector2 = Vector2(a.x, a.z) + d * pts[i][0]
		for k in [-1.0, 1.0]:
			w.append([Vector3(p0.x + side.x * k * 2.4, pts[i - 1][1], p0.y + side.y * k * 2.4), Vector3(p1.x + side.x * k * 2.4, pts[i][1], p1.y + side.y * k * 2.4), (pts[i][0] - pts[i - 1][0]) * 0.02, 0.028 if big else 0.02])
		if i < pts.size() - 1:
			K.add(id, "pylon", Transform3D(yaw_to(side), Vector3(p1.x, pts[i][1], p1.y)))
	K.cables(w, null, 3500.0)
	if big:
		for e: Array in [[a, -d], [b, d]]:
			var p: Vector3 = e[0]
			K.put("lift_station", Transform3D(yaw_to((e[1] as Vector2).orthogonal() * 1.0), p), null, null, 7000.0)
	else:
		for p: Vector3 in [a, b]:
			K.add(id, "boathouse", Transform3D(yaw_to(side), p + Vector3(side.x * 9.0, 0.3, side.y * 9.0)), Color(1.1, 1.3, 1.2))
			K.add(id, "pylon", Transform3D(yaw_to(side), Vector3(p.x, p.y + up, p.z)))
	var path = func(q: float, k: float) -> Vector3:
		var i = 1
		while i < pts.size() - 1 and pts[i][0] < q: i += 1
		var s0: float = pts[i - 1][0]; var s1: float = pts[i][0]; var u = clampf((q - s0) / maxf(s1 - s0, 1.0), 0.0, 1.0)
		var o = Vector2(a.x, a.z) + d * q + side * 2.4 * k
		return Vector3(o.x, lerpf(pts[i - 1][1], pts[i][1], u) - 4.0 * u * (1.0 - u) * (s1 - s0) * 0.02, o.y)
	var b0 = yaw_to(side)
	if big:
		var cars = []
		for i in count: cars.append(K.put(car, Transform3D(b0, a), null, null, 4500.0, false))
		group((a + b) * 0.5, l * 0.5 + 4000.0, func(t, _d):
			var u = 0.5 - 0.5 * cos(PI * clampf(fposmod(t * speed / l, 1.0) * 1.12 - 0.06, 0.0, 1.0))
			if int(floor(t * speed / l)) % 2: u = 1.0 - u
			cars[0].position = path.call(u * (l - 12.0) + 6.0, 1.0)
			cars[1].position = path.call((1.0 - u) * (l - 12.0) + 6.0, -1.0))
	else:
		var mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = K.meshes(car)[0]; mm.use_colors = true; mm.instance_count = count
		for i in count: mm.set_instance_color(i, Color.WHITE)
		var g = MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = K.solid; add_child(g)
		g.custom_aabb = AABB(a.min(b) - Vector3(20, 60, 20), (a - b).abs() + Vector3(40, 200, 40))
		K._range(g, 2500.0 + l * 0.5)
		group((a + b) * 0.5, 2500.0, func(t, _d):
			for i in count:
				var q = fposmod(i * 2.0 * l / count + t * speed, 2.0 * l)
				mm.set_instance_transform(i, Transform3D(b0, path.call(q, 1.0) if q < l else path.call(2.0 * l - q, -1.0))))

func _wake(boat: Node3D, w: float, l: float, stern: float) -> void:
	var q = QuadMesh.new(); q.size = Vector2(w, l); q.orientation = PlaneMesh.FACE_Y; q.center_offset = Vector3(0, 0.25, l * 0.5 + stern)
	var g = MeshInstance3D.new(); g.mesh = q
	if not has_meta("foam"): set_meta("foam", K.mat("foam"))
	g.material_override = get_meta("foam"); g.cast_shadow = 0; g.visibility_range_end = 4000.0
	boat.add_child(g)

func _coast() -> void:
	if S.has("lighthouse"):
		var o = at("lighthouse"); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 26, 26)
		K.put("lighthouse", Transform3D(Basis(Vector3.UP, 0.5), Vector3(o.x, f[0], o.z)), null, null, 14000.0)
		_beam(Vector3(o.x, f[0] + K.meta("lighthouse").get("lamp", [0, 31, 0])[1], o.z))
	if S.has("harbour"):
		var o = at("harbour"); var d = compass(S.harbour.heading); var level: float = S.harbour.level; var p = Vector2(o.x, o.z)
		for i in 60:
			if wet(p.x, p.y): break
			p += d * 3.0
		var b = yaw_to(d); var q = Transform3D(b, Vector3(p.x, level + 1.9, p.y))
		K.put("quay", q, null, null, 7000.0)
		K.put("crane", q * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-3, 0, 26)), null, null, 5000.0)
		for i in 4: K.add("harbour", ["barn", "boathouse", "dk_house_2", "dk_house_3"][i], q * Transform3D(Basis(), Vector3(-15.0, 0, -34 + i * 21.0)), shade())
		for i in 11:
			var side = -1.0 if i % 2 else 1.0
			var t = q * Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3(12.0 + int(i / 2.0) * 7.0, -1.9, -34.0 + (i % 3) * 24.0 + side * (9.5 if i % 4 else 10.0)))
			K.add("harbour", ["yacht", "fishing", "motorboat", "fishing"][i % 4], t, shade(0.2))
		# a few streets behind
		S["harbour_town"] = {"pos": [p.x - d.x * 75.0, 0.0, p.y - d.y * 75.0]}
		var back = rad_to_deg((-d).angle())
		_village("harbour_town", [[back, 220, 10], [back + 75, 260, -10], [back - 75, 260, 10]], [["dk_house_3", 8.8, 18.0], ["dk_house_0", 9.0, 13.0], ["dk_house_1", 8.6, 11.0]], 26, 5.0, 6.0, 0, 0.1)
	if S.has("water_huts"): _huts()
	if S.has("carrier"):
		K.put("carrier", Transform3D(Basis(Vector3.UP, deg_to_rad(-S.carrier.heading)), Vector3(S.carrier.pos[0], 0, S.carrier.pos[2])), null, null, 16000.0)
	if S.has("cargo_ship"):
		K.put("cargo", Transform3D(Basis(Vector3.UP, deg_to_rad(-S.cargo_ship.heading)), Vector3(S.cargo_ship.pos[0], 0, S.cargo_ship.pos[2])), null, null, 15000.0)
	if S.has("sea_stacks"):
		var o = at("sea_stacks"); var lime = rock_mat(1)
		for i in 9:
			var p = Vector2(o.x, o.z) + Vector2.from_angle(i * 2.399) * (34.0 + 74.0 * sqrt(i)); var dep = h(p.x, p.y)
			if dep > -1.0: continue
			var s: float = [1.15, 0.9, 1.0, 0.7, 1.2, 0.6, 0.85, 0.5, 0.75][i]
			K.add("stacks", "stack_%d" % ([0, 1, 2, 1, 0, 2, 1, 1, 0][i]), Transform3D(Basis(Vector3.UP, i * 1.1).scaled(Vector3(s, s * (0.85 + 0.1 * (i % 4)), s)), Vector3(p.x, 0, p.y)))
		K.flush(lime, "stacks")
		for e: Array in K.ranged:
			if String(e[0].name).begins_with("stack_"): e[1] = 14000.0
	var boats = []
	for i in 7:
		var id = "yacht_%d" % i
		if not S.has(id): continue
		var o = at(id)
		for k in 3:
			var sail = k < 2; var n: Node3D = K.put("yacht" if sail else "motorboat", Transform3D(Basis(), o), null, null, 5000.0, false)
			_wake(n, 9.0 if sail else 24.0, 26.0 if sail else 110.0, 4.0 if sail else 9.0)
			boats.append([n, o, (70.0 + 45.0 * k) if sail else 165.0, (0.035 if sail else 0.062) * (1.0 if (i + k) % 2 else -1.0), i * 2.1 + k * 2.3, sail])
	for e: Array in boats:
		group(e[1], 6000.0, func(s, _d):
			var a: float = s * e[3] + e[4]; var p = Vector2(cos(a), sin(a) * 0.8) * e[2]; var v: Vector2 = Vector2(-sin(a), cos(a) * 0.8) * signf(e[3])
			var heel = 0.22 if e[5] else -0.05
			e[0].transform = Transform3D(Basis(Vector3.UP, atan2(-v.x, -v.y)) * Basis(Vector3.BACK, heel + 0.02 * sin(s * 1.1 + e[4])) * Basis(Vector3.RIGHT, 0.015 * sin(s * 0.9 + e[4])), e[1] + Vector3(p.x, World.wave_at(e[1].x + p.x, e[1].z + p.y) + 0.06 * sin(s * 0.8 + e[4]), p.y)))

func _huts() -> void:
	var s: Dictionary = S.water_huts; var d = compass(s.heading); var p = Vector2(s.pos[0], s.pos[2]); var level: float = s.level
	for i in 60:
		if wet(p.x, p.y): break
		p += d * 2.0
	p -= d * 6.0
	var pts = PackedVector2Array([p]); var dir = d
	for i in 17:
		if i > 3: dir = dir.rotated(0.075 if i < 11 else -0.12)
		p += dir * 20.0
		if not wet(p.x + dir.x * 20.0, p.y + dir.y * 20.0): break
		pts.append(p)
	for i in range(1, pts.size()):
		var a = pts[i - 1]; var b = pts[i]; var m = (a + b) * 0.5; var t = (b - a).normalized()
		K.add("huts", "walkway", Transform3D(yaw_to(t.orthogonal()), Vector3(m.x, level, m.y)), shade(0.06), false)
		if i < 4: continue
		for k in [-1.0, 1.0]:
			var out: Vector2 = t.orthogonal() * k; var q: Vector2 = m + out * 13.0
			if wet(q.x + out.x * 10.0, q.y + out.y * 10.0):
				K.add("huts", "water_hut", Transform3D(yaw_to(out), Vector3(q.x, level, q.y)), shade(0.08))
				var br: Vector2 = m + out * 5.0
				K.add("huts", "jetty_s", Transform3D(yaw_to(out), Vector3(br.x, level, br.y)), Color.WHITE, false)

## Two turning beams, only at night.
func _beam(p: Vector3) -> void:
	var m = ShaderMaterial.new(); m.shader = load("res://landmarks/beam.gdshader")
	var n = Node3D.new(); n.position = p; add_child(n)
	for k in 2:
		var c = CylinderMesh.new(); c.top_radius = 34.0; c.bottom_radius = 0.9; c.height = 1500.0; c.cap_top = false; c.cap_bottom = false; c.radial_segments = 20; c.rings = 1
		var g = MeshInstance3D.new(); g.mesh = c; g.material_override = m; g.cast_shadow = 0
		g.transform = Transform3D(Basis(Vector3.UP, PI * k) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.01), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 750, 0))
		n.add_child(g)
	n.visible = false
	group(p, 16000.0, func(s, _d):
		n.visible = _dark
		n.rotation.y = fmod(s * 0.55, TAU))

func _fjord() -> void:
	bridge("fjord_bridge")
	for id in ["fjord_houses", "fjord_houses_b"]:
		if not S.has(id): continue
		var s: Dictionary = S[id]; var d = compass(s.heading); var side = d.orthogonal(); var c = Vector2(s.pos[0], s.pos[2]); var level: float = s.level
		for i in range(-7, 8):
			var p = c + side * i * 21.0 - d * 60.0; var hit = false
			for k in 90:
				if wet(p.x, p.y): hit = true; break
				p += d * 2.0
			if not hit: continue
			var tilt = rng.randf_range(-0.12, 0.12)
			if i % 3 == 0:
				K.add(id, "rorbu_2", Transform3D(yaw_to(d).rotated(Vector3.UP, tilt), Vector3(p.x + d.x * 2.0, level + 2.0, p.y + d.y * 2.0)), shade(0.1))
			elif i % 3 == 1:
				K.add(id, "boathouse", Transform3D(yaw_to(side).rotated(Vector3.UP, tilt), Vector3(p.x - d.x * 5.0, level + 1.0, p.y - d.y * 5.0)), shade(0.12))
			else:
				K.add(id, "jetty", Transform3D(yaw_to(d), Vector3(p.x - d.x * 4.0, level, p.y - d.y * 4.0)), Color.WHITE, false)
				K.add(id, "fishing", Transform3D(yaw_to(-side), Vector3(p.x + d.x * 21.0 + side.x * 4.6, level, p.y + d.y * 21.0 + side.y * 4.6)), shade(0.3), false)
			for r in 3:
				var q = p - d * (27.0 + r * 25.0 + rng.randf_range(0, 7)) + side * rng.randf_range(-4, 4); var f = footing(q, d, 9, 13)
				if f[1] < 7.0 and f[2] and f[0] - level < 75.0 and (r == 0 or rng.randf() < 0.75):
					K.add(id, ["rorbu_0", "rorbu_1", "rorbu_0", "rorbu_3", "rorbu_1"][rng.randi() % 5], Transform3D(yaw_to(d).rotated(Vector3.UP, rng.randf_range(-0.3, 0.3)), Vector3(q.x, f[0], q.y)), shade(0.12))
	if S.has("ferry") and S.ferry.has("a"):
		var a = Vector3(S.ferry.a[0], S.ferry.a[1], S.ferry.a[2]); var b = Vector3(S.ferry.b[0], S.ferry.b[1], S.ferry.b[2])
		var dir = (b - a).normalized(); a += dir * 60.0; b -= dir * 60.0
		var l = a.distance_to(b); var n: Node3D = K.put("ferry", Transform3D(Basis.looking_at(dir), a), null, null, 9000.0)
		_wake(n, 60.0, 260.0, 30.0)
		var foam: Node3D = n.get_child(n.get_child_count() - 1)
		group((a + b) * 0.5, l * 0.5 + 7000.0, func(s, _d):
			var trip = l / 8.0 + 30.0; var u = fmod(s, 2.0 * trip); var back = u > trip
			var k = clampf((fmod(u, trip) - 15.0) / (trip - 30.0), 0.0, 1.0); k = k * k * (3.0 - 2.0 * k)
			n.position = a.lerp(b, 1.0 - k if back else k)
			n.position.y += 0.4 * World.wave_at(n.position.x, n.position.z)
			foam.rotation.y = PI if back else 0.0
			foam.visible = k > 0.01 and k < 0.99)
	if S.has("fish_farm"):
		K.put("fishfarm", Transform3D(Basis(Vector3.UP, 0.7), Vector3(S.fish_farm.pos[0], World.water_level_at(S.fish_farm.pos[0], S.fish_farm.pos[2]), S.fish_farm.pos[2])), null, null, 6000.0)

func _volcano() -> void:
	var smoke: ShaderMaterial = K.mat("plume")
	if S.has("lava"):
		var v = PackedVector3Array(); var n = PackedVector3Array(); var uv = PackedVector2Array(); var ix = PackedInt32Array(); var path: Array = S.lava.path
		var pts = PackedVector2Array()
		for q: Array in path: pts.append(Vector2(q[0], q[2]))
		# Where the stream comes back to itself on flat ground, the loop is cut out.
		var i0 = 0
		while i0 < pts.size() - 8:
			for j in range(pts.size() - 1, i0 + 7, -1):
				if pts[i0].distance_to(pts[j]) < 60.0:
					pts = pts.slice(0, i0 + 1) + pts.slice(j)
					break
			i0 += 1
		for k in 4:
			for i in range(1, pts.size() - 1): pts[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) * 0.25
		var o = Vector3(pts[0].x, 0, pts[0].y); var dist = 0.0; const A := 8
		for i in pts.size():
			var d = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
			if i: dist += pts[i].distance_to(pts[i - 1])
			var w = (12.0 + 12.0 * float(i) / pts.size() + 5.0 * sin(i * 0.37) + 3.0 * sin(i * 0.91)) * smoothstep(0.0, 4.0, i + 1.0)
			for k in A + 1:
				var u = float(k) / A; var q = pts[i] + d.orthogonal() * (u - 0.5) * 2.0 * w
				v.append(Vector3(q.x - o.x, h(q.x, q.y) + 0.9 + 2.0 * (1.0 - pow(2.0 * u - 1.0, 2.0)), q.y - o.z)); n.append(World.normal_at(q.x, q.y, 8.0)); uv.append(Vector2(u, dist))
				if i and k: var c = v.size() - 1; ix.append_array([c - A - 2, c - A - 1, c - 1, c - A - 1, c, c - 1])
		var lm: ShaderMaterial = K.mat("lava"); lm.set_shader_parameter("tex_normal", load("res://landmarks/tex/normal.res")); lm.set_shader_parameter("total", dist)
		var g = MeshInstance3D.new(); g.mesh = K._mesh(v, n, uv, PackedColorArray(), ix); g.material_override = lm; g.position = o; g.cast_shadow = 0; g.visibility_range_end = 16000.0
		add_child(g)
		var spots = []
		for i in range(0, pts.size(), 9): spots.append(Vector3(pts[i].x, h(pts[i].x, pts[i].y) + 2.0, pts[i].y))
		var sm: ShaderMaterial = smoke.duplicate(); sm.set_shader_parameter("tint", Color(0.34, 0.31, 0.30)); sm.set_shader_parameter("height", 190.0); sm.set_shader_parameter("grow", 70.0); sm.set_shader_parameter("density", 0.30); sm.set_shader_parameter("glow", 0.25)
		K.plume(sm, spots, 5, 1.0, 7.0, 10.0, 190.0, 11000.0)
		for i in range(12, pts.size(), 26):
			_night_lamp(Vector3(pts[i].x, h(pts[i].x, pts[i].y) + 14.0, pts[i].y), Color(1.0, 0.32, 0.08), 10.0, 90.0, true)
	if S.has("temple"):
		var o = at("temple"); var f = footing(Vector2(o.x, o.z), Vector2.RIGHT, 50, 50)
		K.put("temple", Transform3D(Basis(Vector3.UP, 0.35), Vector3(o.x, f[0], o.z)), null, null, 10000.0)
	if S.has("vents"):
		var o = at("vents"); var spots = []; var pool: ShaderMaterial = K.mat("still"); pool.set_shader_parameter("deep", Color("#5fb0ae")); pool.set_shader_parameter("round_edge", 1.0)
		for i in 9:
			var p = Vector2(o.x, o.z) + Vector2.from_angle(i * 2.399) * 23.0 * sqrt(i + 0.3); var r = 4.0 + 7.0 * fposmod(i * 0.618, 1.0); var f = footing(p, Vector2.RIGHT, r * 2.0, r * 2.0)
			spots.append(Vector3(p.x, f[0], p.y))
			if f[1] > 3.0: continue
			var c = CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r + 1.5; c.height = 3.0; c.radial_segments = 28
			# flat uv for the round edge
			var q = PlaneMesh.new(); q.size = Vector2(2 * r, 2 * r)
			var g = MeshInstance3D.new(); g.mesh = q; g.material_override = pool; g.position = Vector3(p.x, f[0] + 0.25, p.y); g.visibility_range_end = 4000.0; g.cast_shadow = 0
			add_child(g)
			for k in 11: K.add("ventrock", "boulder", Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3(1.0, 0.45, 1.0) * r * 0.22), Vector3(p.x, f[0] - 0.2, p.y) + Vector3(cos(k * TAU / 11.0), 0, sin(k * TAU / 11.0)) * r * 1.03), Color.WHITE, false)
		K.flush(rock_mat(2), "ventrock")
		var st: ShaderMaterial = smoke.duplicate(); st.set_shader_parameter("tint", Color(0.86, 0.87, 0.88)); st.set_shader_parameter("height", 110.0); st.set_shader_parameter("grow", 30.0); st.set_shader_parameter("density", 0.42)
		K.plume(st, spots, 9, 1.0, 8.0, 5.0, 110.0, 9000.0)

func _autumn() -> void:
	if S.has("castle"):
		var o = at("castle")
		K.put("castle", Transform3D(Basis(Vector3.UP, 0.5), Vector3(o.x, o.y, o.z)), null, null, 13000.0)
	for id in ["cabins", "cabins_b"]:
		if not S.has(id): continue
		var s: Dictionary = S[id]; var d = compass(s.heading); var side = d.orthogonal(); var c = Vector2(s.pos[0], s.pos[2]); var many = id == "cabins"
		for i in (range(-3, 4) if many else range(-1, 1)):
			var p = c + side * i * 46.0 - d * 50.0
			for k in 90:
				if wet(p.x, p.y): break
				p += d * 2.0
			var q = p - d * (20.0 + 7.0 * (absi(i) % 2)); var f = footing(q, d, 18, 18)
			if f[2] and f[1] < 7.0: K.add(id, "log_cabin_%d" % (0 if i == 0 or not many else 1 - (1 if i % 3 == 0 else 0) if i % 3 == 0 else 1), Transform3D(yaw_to(d).rotated(Vector3.UP, rng.randf_range(-0.15, 0.15)), Vector3(q.x, f[0], q.y)), shade(0.12))
			if i % 2 == 0: K.add(id, "jetty", Transform3D(yaw_to(d), Vector3(p.x - d.x * 4.0, s.level, p.y - d.y * 4.0)), Color.WHITE, false)
	if S.has("stones"):
		var o = at("stones")
		for ring in 2:
			var n = 20 if ring == 0 else 7
			for i in n:
				if ring == 0 and i in [4, 13]: continue
				var a = i * TAU / n; var p = Vector2(o.x, o.z) + Vector2.from_angle(a) * (27.0 if ring == 0 else 11.0); var s = rng.randf_range(0.8, 1.25) * (1.0 if ring == 0 else 1.35)
				K.add("stones", "menhir_%d" % (i % 2), Transform3D((yaw_to(Vector2.from_angle(a)) * Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)) * Basis(Vector3.UP, PI * 0.5 * (1 - i % 2))).scaled(Vector3.ONE * s), Vector3(p.x, h(p.x, p.y) - 0.3, p.y)))
		K.flush(rock_mat(2), "stones")
	bridge("covered_bridge")

# ---- running

func _process(delta: float) -> void:
	if K == null: return
	_t += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		var cam = get_viewport().get_camera_3d()
		if cam:
			var p = cam.global_position
			for g: Array in _groups: g[3] = p.distance_to(g[0]) < g[1]
		_dark = _is_dark()
		for l in _night_lights: l.visible = _dark
	for g: Array in _groups:
		if g[3]: g[2].call(_t + 1000.0, delta)

## The sky's light is the moon at night, so its height says nothing. Ask where the sun itself is.
func _is_dark() -> bool:
	var sky = get_tree().get_first_node_in_group("sky")
	return sky != null and sky.has_method("sun_at") and sky.sun_at(sky.tod).y < -0.05

func _on_setting(key: String, _v: Variant) -> void:
	if key == "quality": _apply_quality()

func _apply_quality() -> void:
	var f: float = [0.5, 0.75, 1.0, 1.25][clampi(int(Settings.get_value("quality")), 0, 3)]
	for e: Array in K.ranged:
		if is_instance_valid(e[0]):
			e[0].visibility_range_end = e[1] * f
			e[0].visibility_range_end_margin = e[1] * f * 0.06
