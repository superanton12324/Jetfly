extends Node3D
## Sea, lakes, rivers and falls. The sea is a set of nested grids that follow the camera; its waves come from ocean_fft.gd.
const LEVELS := 13
const CELL := 1.0
const HALF: Array[int] = [32, 40, 52, 72]    # by quality, half a level's width in cells
const LAKE_RIPPLE := {"mirror_lake": 0.10, "crater_lake": 0.14, "alp_tarn": 0.16, "alp_lake": 0.22}

var _fft := preload("res://water/ocean_fft.gd").new()
var _sea := ShaderMaterial.new()
var _mats: Array[ShaderMaterial] = []
var _tiles: Array = []
var _meshes: Array[ArrayMesh] = []
var _snap: Array[Vector2] = []
var _half := 0
var _time := 40.0
var _frame := 0
var _wind := Vector2.INF
var _breaking := 0.62
var _open: Texture2D
var _shore: Texture2D
var _spindrift := MultiMeshInstance3D.new()
var _mouths := []
var _lines := []      # rivers for rocks.gd: points, half width, gravel colours
var _open_img: Image
var _shore_img: Image
var _quality := 2
var _veil_standin: ImageTexture3D

func _ready() -> void:
	process_priority = 1001
	if get_tree().get_first_node_in_group("sky") == null:
		# A 3D sampler without a texture stops the whole material, so give it one when the sky is missing.
		var t := ImageTexture3D.new()
		var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		t.create(Image.FORMAT_RGBA8, 1, 1, 1, false, [img])
		_veil_standin = t
		RenderingServer.global_shader_parameter_set("g_veil_far", t)
	_fft.setup()
	World.sea_wave = wave_height
	_sea.shader = preload("res://water/sea.gdshader")
	_sea.render_priority = -20
	_load_shore()
	_share(_sea)
	for w: Dictionary in World.layout.water:
		if w.type == "lake":
			_add_inland(_lake(w), LAKE_RIPPLE.get(w.id, 0.2), w.id)
		elif w.type == "river":
			w = _to_sea(w)
			_mouth(w)
			for m in _river(w):
				_add_inland(m, 0.3, w.id, true)
	for part: Node3D in [preload("res://water/falls.gd").new(), preload("res://water/streams.gd").new(), preload("res://water/wake.gd").new()]:
		add_child(part)
		part.build(preload("res://water/tex/foam.res"))
		_mats.append_array(part.materials)
	_add_spindrift()
	var rocks := preload("res://water/rocks.gd").new()
	add_child(rocks)
	rocks.build(_lines, preload("res://water/tex/foam.res"))
	_mats.append_array(rocks.materials)
	Settings.changed.connect(_on_setting)
	_on_setting("quality", Settings.get_value("quality"))

func _exit_tree() -> void:
	_clear_sea()
	_fft.free_all()

func _on_setting(k: String, v: Variant) -> void:
	if k != "quality": return
	_quality = clampi(int(v), 0, 3)
	for m in _mats: m.set_shader_parameter("quality", _quality)
	if _half != HALF[_quality]: _build_sea()

func _share(m: ShaderMaterial) -> void:
	m.set_shader_parameter("foam_tex", preload("res://water/tex/foam.res"))
	m.set_shader_parameter("disp_tex", _fft.disp)
	m.set_shader_parameter("grad_tex", _fft.grad)
	if Shot.args.has("water_debug"): m.set_shader_parameter("debug_view", int(Shot.args.water_debug))
	_mats.append(m)

# ---- sea
func _clear_sea() -> void:
	for l in _tiles:
		for r in l: RenderingServer.free_rid(r)
	_tiles.clear(); _snap.clear(); _meshes.clear()

func _build_sea() -> void:
	_clear_sea()
	_half = HALF[_quality]
	_sea.set_shader_parameter("half_cells", float(_half))
	for i in 16: _meshes.append(_tile(i))
	var scen := get_world_3d().scenario
	for l in LEVELS:
		var row := []
		for i in 16:
			if l > 0 and _is_middle(i): continue
			var r := RenderingServer.instance_create2(_meshes[i].get_rid(), scen)
			RenderingServer.instance_geometry_set_material_override(r, _sea.get_rid())
			RenderingServer.instance_geometry_set_cast_shadows_setting(r, RenderingServer.SHADOW_CASTING_SETTING_OFF)
			# The far plane must not cull the outer rings: the shader draws them out to the horizon.
			if l >= 7: RenderingServer.instance_set_custom_aabb(r, AABB(Vector3.ONE * -float(_half), Vector3.ONE * 2.0 * _half))
			row.append(r)
		_tiles.append(row)
		_snap.append(Vector2.INF)

static func _is_middle(i: int) -> bool:
	return (i % 4 == 1 or i % 4 == 2) and (i / 4 == 1 or i / 4 == 2)

func _tile(i: int) -> ArrayMesh:
	var w := _half / 2
	var x0 := (i % 4 - 2) * w; var z0 := (i / 4 - 2) * w
	var x1 := x0 + w; var z1 := z0 + w
	if not _is_middle(i):    # one cell of overlap with the finer level
		if x1 == -w: x1 += 1
		if x0 == w: x0 -= 1
		if z1 == -w: z1 += 1
		if z0 == w: z0 -= 1
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	var n := x1 - x0 + 1
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1): v.append(Vector3(x, 0, z))
	for z in z1 - z0:
		for x in x1 - x0:
			var a := z * n + x
			ix.append_array([a, a + 1, a + n + 1, a, a + n + 1, a + n])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(x0 - 8, -15, z0 - 8), Vector3(x1 - x0 + 16, 30, z1 - z0 + 16))
	return m

# ---- lakes and rivers
func _add_inland(m: ArrayMesh, ripple: float, id: String, river := false) -> void:
	if m == null: return
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://water/river.gdshader") if river else preload("res://water/inland.gdshader")
	mat.render_priority = -18 if river else -19
	mat.set_shader_parameter("ripple", ripple)
	_share(mat)
	var n := MeshInstance3D.new()
	n.name = id
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(n)

## All 16 m water cells that hold this lake, with one more cell of margin on dry ground.
func _lake(w: Dictionary) -> ArrayMesh:
	var n := World.water_res; var c := World.SIZE / n
	var lv := float(w.level)
	var x0 := int((w.center[0] - w.radius[0] * 1.6 + World.HALF) / c); var x1 := int((w.center[0] + w.radius[0] * 1.6 + World.HALF) / c)
	var z0 := int((w.center[1] - w.radius[1] * 1.6 + World.HALF) / c); var z1 := int((w.center[1] + w.radius[1] * 1.6 + World.HALF) / c)
	var wm := World._w
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var ids := {}
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var own := wm[z * n + x]
			var ok := absf(own - lv) < 0.05
			if not ok and own < -900.0:
				ok = absf(wm[z * n + x - 1] - lv) < 0.05 or absf(wm[z * n + x + 1] - lv) < 0.05 or absf(wm[z * n + x - n] - lv) < 0.05 or absf(wm[z * n + x + n] - lv) < 0.05
			if not ok: continue
			var q := [0, 0, 0, 0]
			for k in 4:
				var px := x + (k & 1); var pz := z + (k >> 1); var key := pz * (n + 1) + px
				if not ids.has(key):
					ids[key] = v.size()
					v.append(Vector3(px * c - World.HALF, lv, pz * c - World.HALF))
				q[k] = ids[key]
			ix.append_array([q[0], q[1], q[3], q[0], q[3], q[2]])
	if ix.is_empty(): return null
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

const LOWLAND := [Color(0.021, 0.027, 0.012, 0.40), Color(0.21, 0.185, 0.13)]      # water with its silt in alpha, gravel
const GLACIER := [Color(0.078, 0.102, 0.106, 0.70), Color(0.34, 0.34, 0.325)]
const CANYON := [Color(0.064, 0.042, 0.023, 0.80), Color(0.43, 0.27, 0.17)]
const PEAT := [Color(0.012, 0.011, 0.006, 0.20), Color(0.22, 0.20, 0.17)]

## Colour of running water and of its gravel in the landscape around a point.
static func river_kind(x: float, z: float) -> Array:
	var b := World.biome_at(x, z)
	var cold := b[1]; var dry := maxf(b[3], b[2] * 0.6); var dark := maxf(b[7], b[5])
	var c: Color = LOWLAND[0]; var g: Color = LOWLAND[1]
	c = c.lerp(GLACIER[0], cold).lerp(CANYON[0], dry).lerp(PEAT[0], dark)
	g = g.lerp(GLACIER[1], cold).lerp(CANYON[1], dry).lerp(PEAT[1], dark)
	return [c, g]

## Ribbons along the river, cut into pieces of about 2 km for culling.
func _river(w: Dictionary) -> Array[ArrayMesh]:
	var pts: Array = []
	for p in w.points:
		var q := Vector3(p[0], p[2], p[1])
		if pts.is_empty() or Vector2(q.x - pts[-1].x, q.z - pts[-1].z).length() > 5.0: pts.append(q)
	var line := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]; var b: Vector3 = pts[i]; var c: Vector3 = pts[i + 1]; var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		var steps := maxi(1, int(b.distance_to(c) / 14.0))
		for s in steps:
			var t := float(s) / steps
			var q := b.cubic_interpolate(c, a, d, t)
			q.y = lerpf(b.y, c.y, t)
			line.append(q)
	line.append(pts[-1])
	var hw := float(w.width) * 0.5
	var half := hw * 1.15 + 9.0
	# Along the river: distance, bend, colour. The colour changes slowly, as silt settles and brooks join.
	var last := line.size() - 1
	var run := PackedFloat32Array([0.0]); var bend := PackedFloat32Array(); var kinds := []
	var kind := river_kind(line[0].x, line[0].z)
	for i in last + 1:
		if i > 0: run.append(run[i - 1] + line[i].distance_to(line[i - 1]))
		var p := line[maxi(i - 5, 0)]; var q := line[mini(i + 5, last)]
		var u := Vector2(line[i].x - p.x, line[i].z - p.z); var v := Vector2(q.x - line[i].x, q.z - line[i].z)
		bend.append(u.angle_to(v) / maxf((u.length() + v.length()) * 0.5, 1.0) * hw * 5.0)
		var to := river_kind(line[i].x, line[i].z)
		var step := 14.0 / 1400.0
		kind = [kind[0].lerp(to[0], step), kind[1].lerp(to[1], step)]
		kinds.append(kind)
	_lines.append([line, hw, kinds.map(func(k: Array) -> Color: return k[1])])
	var out: Array[ArrayMesh] = []
	var i0 := 0
	while i0 < last:
		var i1 := mini(i0 + 150, last)
		var v := PackedVector3Array(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
		var col := PackedColorArray(); var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array()
		for i in range(i0, i1 + 1):
			var a := line[maxi(i - 1, 0)]; var b := line[mini(i + 1, last)]
			var d := Vector2(b.x - a.x, b.z - a.z)
			var fall := (a.y - b.y) / maxf(d.length(), 1.0)
			d = d.normalized()
			var speed := clampf(1.2 + sqrt(maxf(fall, 0.0)) * 14.0, 1.2, 9.0)
			var fade := _off_lake(line[i])
			for k in 7:
				var s := k / 3.0 - 1.0
				v.append(line[i] + Vector3(-d.y, 0, d.x) * s * half)
				uv.append(Vector2(fall, s * half / hw))
				uv2.append(d * speed)
				col.append(kinds[i][0])
				c0.append_array([run[i], bend[i], hw, fade])
				var g: Color = kinds[i][1]
				c1.append_array([g.r, g.g, g.b, 0.0])
			if i < i1:
				for k in 6:
					var q := (i - i0) * 7 + k
					ix.append_array([q, q + 1, q + 8, q, q + 8, q + 7])
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2; arr[Mesh.ARRAY_INDEX] = ix
		arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_CUSTOM0] = c0; arr[Mesh.ARRAY_CUSTOM1] = c1
		var m := ArrayMesh.new()
		var four := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (four << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (four << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		out.append(m)
		i0 = i1
	return out

## 320 cards round the camera; the shader puts them on breaking crests. Drawn only in strong wind.
func _add_spindrift() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://water/spindrift.gdshader")
	mat.set_shader_parameter("open_tex", _open)
	_share(mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 320
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 320:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-20000, -20, -20000), Vector3(40000, 60, 40000))
	_spindrift.multimesh = mm
	_spindrift.material_override = mat
	_spindrift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spindrift.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_spindrift)

## The river without the stretch that its line runs over open sea, lowered to sea level where it ends.
func _to_sea(w: Dictionary) -> Dictionary:
	var p: Array = w.points
	var n := p.size()
	while n > 2 and World.height_at(clampf(p[n - 1][0], -World.HALF + 1.0, World.HALF - 1.0), clampf(p[n - 1][1], -World.HALF + 1.0, World.HALF - 1.0)) < -8.0: n -= 1
	if n == p.size(): return w
	var q := p.slice(0, n + 1).duplicate(true)
	for i in range(maxi(q.size() - 8, 0), q.size()): q[i][2] = float(q[i][2]) * minf((q.size() - 1 - i) / 7.0, 1.0)
	var o := w.duplicate()
	o.points = q
	return o

## Tells the sea shader where a river reaches sea level and which way it runs out.
func _mouth(w: Dictionary) -> void:
	var p: Array = w.points
	var i := 0
	while i < p.size() - 1 and float(p[i][2]) > 0.3: i += 1
	var a := Vector2(p[i][0], p[i][1])
	var b := Vector2(p[-1][0], p[-1][1])
	var back := Vector2(p[maxi(p.size() - 4, 0)][0], p[maxi(p.size() - 4, 0)][1])
	if OS.get_cmdline_user_args().has("--water_info"): print("water mouth ", w.id, " ", b, " runs ", (b - back).normalized())
	var reach := 500.0 + float(w.width) * 7.0
	_mouths.append([Vector4(a.x, a.y, b.x, b.y), Vector4((b - back).normalized().x, (b - back).normalized().y, reach, float(w.width) * 1.6)])
	var l := PackedVector4Array(); var o := PackedVector4Array()
	for k in 4:
		l.append(_mouths[k][0] if k < _mouths.size() else Vector4.ZERO)
		o.append(_mouths[k][1] if k < _mouths.size() else Vector4.ZERO)
	_sea.set_shader_parameter("mouth_line", l)
	_sea.set_shader_parameter("mouth_out", o)

## 0 inside a lake, 1 outside: a river fades in where it leaves the lake.
static func _off_lake(p: Vector3) -> float:
	var f := 1.0
	for w: Dictionary in World.layout.water:
		if w.type == "lake" and absf(p.y - w.level) < 1.5:
			f = minf(f, smoothstep(0.86, 1.0, Vector2((p.x - w.center[0]) / w.radius[0], (p.z - w.center[1]) / w.radius[1]).length()))
	return f

# ---- every frame
## The sky module sets g_wind; globals cannot be read back cheaply, so ask its node.
func _find_wind() -> Vector2:
	var s := get_tree().get_first_node_in_group("sky")
	var w: Variant = s.get("wind") if s else null
	if s and w == null and s.get("_v") is Dictionary: w = s.get("_v").get("wind")
	return w if w is Vector2 else Vector2(6, 2)

## Sea state for a wind. The real wind of a fair day gives half a metre of sea, which looks flat from a jet, so it counts a bit more.
func _set_sea(wind: Vector2) -> void:
	var u := wind.length(); var gale := smoothstep(10.0, 18.0, u)
	var w := wind.normalized() * (u * 1.3 + 2.0)
	var fetch := lerpf(130000.0, 240000.0, gale); var swell := lerpf(1.9, 4.2, gale)
	var gain := lerpf(1.5, 2.6, gale)      # steeper than nature in a gale, or it does not read from a jet
	_fft.set_wind(w, fetch, swell, gain)
	_breaking = lerpf(0.76, 0.84, smoothstep(6.0, 18.0, u))
	var hs := sqrt(pow(0.0016 * sqrt(fetch / 9.81) * w.length(), 2.0) * gain / 1.4 + swell * swell)     # height of the higher waves
	_sea.set_shader_parameter("sea_height", hs)
	_sea.set_shader_parameter("surf_height", 0.5 + 0.32 * hs)

## Height of the long waves at a point of the sea, for things that float. About 3 frames late; 0 on land and lakes.
func wave_height(x: float, z: float) -> float:
	var h := _fft.heights
	if h.is_empty(): return 0.0
	var u := x / 1024.0 * 64.0 - 0.5; var v := z / 1024.0 * 64.0 - 0.5
	var i := floori(u); var j := floori(v); var fx := u - i; var fz := v - j
	var a := h[posmod(j, 64) * 64 + posmod(i, 64)]; var b := h[posmod(j, 64) * 64 + posmod(i + 1, 64)]
	var c := h[posmod(j + 1, 64) * 64 + posmod(i, 64)]; var d := h[posmod(j + 1, 64) * 64 + posmod(i + 1, 64)]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fz) * _long_share(x, z)

## The same share of the long waves as v_calm.x in sea.gdshader.
func _long_share(x: float, z: float) -> float:
	var s := Vector2(x, z) / World.SIZE + Vector2(0.5, 0.5)
	if _open_img == null or s.x < 0.0 or s.y < 0.0 or s.x >= 1.0 or s.y >= 1.0: return 1.0
	var o := _open_img.get_pixelv(Vector2i(s * 512.0)).r; var sd := _shore_img.get_pixelv(Vector2i(s * 2048.0)).r
	var deep := -World.height_at(x, z)
	return lerpf(0.07, 1.0, pow(o, 2.0 - 0.9 * smoothstep(9.0, 18.0, _wind.length()))) * lerpf(0.10, 1.0, maxf(smoothstep(10.0, 170.0, sd), smoothstep(6.0, 25.0, deep))) * clampf(deep * 0.09, 0.0, 1.0)

## Distance to the shore and openness of the sea, from find_shore.py.
func _load_shore() -> void:
	var a := FileAccess.get_file_as_bytes("res://water/tex/shore.bin"); var b := FileAccess.get_file_as_bytes("res://water/tex/open.bin")
	if a.size() != 2048 * 2048 * 2 or b.size() != 512 * 512:
		push_warning("water: run water/find_shore.py")
		return
	_shore_img = Image.create_from_data(2048, 2048, false, Image.FORMAT_RH, a)
	_open_img = Image.create_from_data(512, 512, false, Image.FORMAT_R8, b)
	_shore = ImageTexture.create_from_image(_shore_img)
	_open = ImageTexture.create_from_image(_open_img)
	_sea.set_shader_parameter("shore_tex", _shore)
	_sea.set_shader_parameter("open_tex", _open)

func _process(d: float) -> void:
	_time = fmod(_time + d, 3600.0)
	_frame += 1
	var wind := _find_wind() if _frame % 15 == 1 else _wind
	if wind.distance_to(_wind) > 0.25:
		_wind = wind
		_set_sea(wind)
		for m in _mats: m.set_shader_parameter("slope_var", _fft.slope_var)
	for m in _mats:
		m.set_shader_parameter("wave_time", _time)
		m.set_shader_parameter("frame_no", float(_frame % 64))
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.get_global_transform_interpolated().origin
	var up := p.y - World.surface_at(clampf(p.x, -16380, 16380), clampf(p.z, -16380, 16380))
	if Shot.args.has("water_info") and _frame % 100 == 0 and not _fft.heights.is_empty():
		var sq := 0.0; var top := 0.0
		for h in _fft.heights: sq += h * h; top = maxf(top, h)
		print("water long waves: height %.2f m, highest crest %.2f m, wind %.1f, here %.2f" % [4.0 * sqrt(sq / 4096.0), top, _wind.length(), wave_height(p.x, p.z)])
	_fft.update(_time, d, 1.1, _breaking, 3 if up < 400.0 or _frame < 4 else (2 if up < 2000.0 else 1))
	_spindrift.visible = _wind.length() > 11.0 and up < 500.0 and _quality > 0
	for l in LEVELS:
		var c := CELL * (1 << l)
		var s := ((Vector2(p.x, p.z) / (2.0 * c)) + Vector2(0.5, 0.5)).floor() * 2.0 * c
		if s != _snap[l]:
			_snap[l] = s
			var x := Transform3D(Basis.from_scale(Vector3(c, 1, c)), Vector3(s.x, 0, s.y))
			for r in _tiles[l]: RenderingServer.instance_set_transform(r, x)

## For cost measurements and tests.
func show_water(on: bool) -> void:
	for l in _tiles:
		for r in l: RenderingServer.instance_set_visible(r, on)
	visible = on
	set_process(on)
