extends "res://fx/fx_gpu.gd"
## Everything after the transparent pass, so that water has its own depth: motion blur, bloom, light shafts, lens and grade.
## postfx.gd fills in the plain variables each frame.
const TILE := 24
const LEVELS := 6

var shutter := 0.0                # seconds the shutter is open
var samples := 14
var bloom := 1.0; var flare := 1.0; var grade := 1.0
var sun_dir := Vector3.UP; var sun_strength := 0.0
var night := 0.0; var rain := 0.0; var speed := 0.0; var split := 0.0; var grey := 0.0
var heat := 0.0; var nozzle := Vector3.ZERO; var plume_end := Vector3.ZERO
var levels := 6; var shafts := true
var sky: Object                   # the sky module's effect, for the cloud picture
var rays := 2; var steps := 6     # diffuse rays per half-size pixel and their steps, 0 = off
var mirrors := true               # terrain in the paint of the jet and in wet ground
var full_mirrors := false         # normal buffer and Godot's screen reflections are on (near the base)
var sun_color := Vector3.ONE; var wet := 0.0
var jet_box := Transform3D()      # world to jet; zero basis = no jet
var rooms: Array[AABB] = []       # places with their own reflection probe
var show_ := 0.0                  # test: 1 open share, 2 bounce, 3 mirror
var _flip := 0; var _maps := {}
var skip := {}                    # test switches
var sun_tex := Texture2DRD.new()  # r = free share of the sun disc, read by the lens overlay
var _pushed := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	needs_motion_vectors = true

func _files() -> Dictionary:
	return {"copy": ["copy.comp", ""], "pre": ["pre.comp", ""], "velocity": ["velocity.comp", ""], "neighbour": ["neighbour.comp", ""], "blur": ["blur.comp", ""],
		"down": ["bloom_down.comp", ""], "up": ["bloom_up.comp", ""], "sun": ["sun.comp", ""], "rays": ["rays.comp", ""], "compose": ["compose.comp", ""],
		"trace": ["trace.comp", ""], "half_z": ["half_z.comp", ""], "smooth": ["smooth.comp", ""], "apply": ["apply.comp", ""]}

func _setup_more() -> void:
	t.sun = make(1, 1, F16, _own)
	t.white = make(1, 1, F16, _own)
	rd.texture_clear(t.white, Color(0, 0, 0, 1), 0, 1, 0, 1)
	t.black = make(1, 1, F16, _own)
	for n: String in ["g_height", "g_height_max", "g_biome_a", "g_biome_b"]:
		_maps[n] = RenderingServer.texture_get_rd_texture(World.textures[n].get_rid())
	_show_sun.call_deferred(t.sun)

func _show_sun(r: RID) -> void:
	if not _dead: sun_tex.texture_rd_rid = r

func _make_sized() -> void:
	t.solid = make(size.x, size.y, RenderingDevice.DATA_FORMAT_R32_SFLOAT, _sized)
	t.vel = make(size.x, size.y, F16, _sized)
	t.sharp = make(size.x, size.y, F16, _sized)
	var g := Vector2i(ceili(size.x / float(TILE)), ceili(size.y / float(TILE)))
	t.tiles = make(g.x, g.y, F16, _sized); t.near = make(g.x, g.y, F16, _sized)
	for i in LEVELS:
		var s := _level(i)
		t["down%d" % i] = make(s.x, s.y, R11, _sized)
		if i < LEVELS - 1: t["up%d" % i] = make(s.x, s.y, R11, _sized)
	var h := _half()
	for n: String in ["gi0", "gi1", "gia", "gib", "mirror", "mirror0", "mirror1"]: t[n] = make(h.x, h.y, F16, _sized)
	for n: String in ["z0", "z1"]: t[n] = make(h.x, h.y, RenderingDevice.DATA_FORMAT_R32_SFLOAT, _sized)
	var q := _level(1)
	t.rays0 = make(q.x, q.y, R11, _sized); t.rays1 = make(q.x, q.y, R11, _sized)

func _half() -> Vector2i: return Vector2i(ceili(size.x / 2.0), ceili(size.y / 2.0))

func _level(i: int) -> Vector2i:
	return Vector2i(maxi(size.x >> (i + 1), 1), maxi(size.y >> (i + 1), 1))

func before_water(data: RenderData) -> void:
	if skip.has("all"): return
	var buf := begin(data)
	_pushed = buf != null
	if not _pushed: return
	var p := camera_params()
	var a := project(nozzle); var b := project(plume_end)
	# The plume may reach past the camera; keep the part in front of it.
	if a.z > 3.5 and b.z < 3.0: b = project(nozzle.lerp(plume_end, (a.z - 3.0) / (a.z - b.z)))
	var hot := heat if a.z > 1.0 and b.z > 1.0 else 0.0
	var fy := proj.y.y * 0.5
	p.append_array([0.045 * bloom, 0.17 * flare * _sun_near(), split, grey, grade, night, rain, clampf(speed / 300.0, 0.0, 1.0),
		a.x, a.y, a.z, 0.62 * fy / maxf(a.z, 1.0), b.x, b.y, b.z, 1.5 * fy / maxf(b.z, 1.0), hot, 0, 0, 0])
	_light_params(p)
	upload(p)
	go("pre", [t.solid], [buf.get_depth_layer(0), buf.get_velocity_layer(0)], size)

func _sun_uv() -> Vector3: return project(cam.origin + sun_dir * 20000.0)

## 1 with the sun in the picture, falling to 0 well outside it.
func _sun_near() -> float:
	if not shafts or skip.has("rays"): return 0.0
	var s := _sun_uv()
	if s.z <= 0.0: return 0.0
	var out := maxf(absf(s.x - 0.5), absf(s.y - 0.5)) - 0.5
	return clampf(1.0 - out / 0.35, 0.0, 1.0) * clampf(sun_strength, 0.0, 1.0)

func _render_callback(_type: int, data: RenderData) -> void:
	if not _pushed or not ok or _dead: return
	_pushed = false
	var buf := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buf == null or buf.get_internal_size() != size: return
	var color := buf.get_color_layer(0); var depth := buf.get_depth_layer(0)
	_light(buf, color, depth)
	_blur(color, depth, buf.get_velocity_layer(0))
	_bloom()
	_sun(depth)
	var glow: RID = t.up0 if bloom > 0.0 and not skip.has("bloom") else t.black
	go("compose", [color], [t.sharp, glow, t.rays1, depth], size)
	cut = false

func _light_params(p: PackedFloat32Array) -> void:
	var b := jet_box.basis; var o := jet_box.origin
	p.append_array([rays, steps, 1.0 if mirrors and sky else 0.0, 1.0 if full_mirrors else 0.0,
		sun_dir.x, sun_dir.y, sun_dir.z, World.SIZE, sun_color.x, sun_color.y, sun_color.z, wet,
		b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z,
		mini(rooms.size(), 8), 0, 0, 0])
	p.resize((15 + 16) * 4)
	for r: AABB in rooms.slice(0, 8):
		var c := r.get_center(); var e := r.size * 0.5
		p.append_array([c.x, c.y, c.z, 0, e.x, e.y, e.z, 0])

## Our own rays: contact shade, bounced light and terrain mirrored in paint and wet ground.
func _light(buf: RenderSceneBuffersRD, color: RID, depth: RID) -> void:
	if skip.has("light") or (rays <= 0 and not mirrors): return
	var h := _half()
	var vis: RID = t.white; var pano: RID = t.black; var normals: RID = t.black; var ssr: RID = t.black
	if sky:
		if sky.sun_vis is Texture2DRD and sky.sun_vis.texture_rd_rid.is_valid(): vis = sky.sun_vis.texture_rd_rid
		if sky.pano_tex.texture_rd_rid.is_valid(): pano = sky.pano_tex.texture_rd_rid
	if full_mirrors:
		if buf.has_texture("forward_clustered", "normal_roughness"): normals = buf.get_texture("forward_clustered", "normal_roughness")
		if buf.has_texture("rb_ssr", "final"): ssr = buf.get_texture("rb_ssr", "final")
	var now := _flip; _flip = 1 - _flip
	go("half_z", [t["z%d" % now]], [depth], h)
	go("trace", [t["gi%d" % now], t["mirror%d" % now]], [depth, t.solid, buf.get_velocity_layer(0), color, t["gi%d" % _flip], t["z%d" % _flip],
		_maps.g_height, _maps.g_height_max, _maps.g_biome_a, _maps.g_biome_b, vis, pano, normals, ssr, t["mirror%d" % _flip]], h)
	if mirrors and (jet_box.basis.x != Vector3.ZERO or full_mirrors):
		go("smooth", [t.gia], [t["mirror%d" % now], t["z%d" % now]], h, floats([2, 0, 0, 0]))
		go("smooth", [t.mirror], [t.gia, t["z%d" % now]], h, floats([1, 0, 0, 0]))
	go("smooth", [t.gia], [t["gi%d" % now], t["z%d" % now]], h, floats([1, 0, 0, 0]))
	go("smooth", [t.gib], [t.gia, t["z%d" % now]], h, floats([2, 0, 0, 0]))
	go("apply", [color], [t.gib, t.mirror, t["z%d" % now], depth, t.solid], size, floats([0.9, 0.28, 1.0 if not skip.has("mirror") and mirrors and (jet_box.basis.x != Vector3.ZERO or full_mirrors) else 0.0, show_]))

func _blur(color: RID, depth: RID, motion: RID) -> void:
	var open := 0.0 if cut or skip.has("blur") else clampf(shutter / maxf(dt, 0.001), 0.0, 4.0)
	if open <= 0.0:
		go("copy", [t.sharp], [color], size)
		return
	go("velocity", [t.vel, t.tiles], [depth, motion, t.solid], size, floats([open, TILE, 0, 0]), TILE)
	var g := Vector2i(ceili(size.x / float(TILE)), ceili(size.y / float(TILE)))
	go("neighbour", [t.near], [t.tiles], g)
	go("blur", [t.sharp], [color, t.vel, t.near], size, floats([samples, 0, 0, 0]))

func _bloom() -> void:
	if (bloom <= 0.0 or skip.has("bloom")) and _sun_near() <= 0.0: return
	for i in levels:
		go("down", [t["down%d" % i]], [t.sharp if i == 0 else t["down%d" % (i - 1)]], _level(i), floats([1.0 if i == 0 else 0.0, 1.2, 14.0, 0]))
	for i in range(levels - 2, -1, -1):
		var wide: RID = t["down%d" % (levels - 1)] if i == levels - 2 else t["up%d" % (i + 1)]
		go("up", [t["up%d" % i]], [t["down%d" % i], wide], _level(i), floats([0.62, 0, 0, 0]))

func _sun(depth: RID) -> void:
	var s := _sun_uv()
	var veil: RID = t.white
	if sky and sky.veil_tex.texture_rd_rid.is_valid(): veil = sky.veil_tex.texture_rd_rid
	var on := 1.0 if s.z > 0.0 and flare > 0.0 else 0.0
	go("sun", [t.sun], [depth, veil], Vector2i.ONE, floats([s.x, s.y, on, 1.0 - exp(-dt * 14.0)]), 1)
	if _sun_near() <= 0.0: return
	var q := _level(1)
	go("rays", [t.rays0], [t.down0, depth], q, floats([s.x, s.y, 0.0, 0.7]))
	go("rays", [t.rays1], [t.rays0, depth], q, floats([s.x, s.y, 1.0, 0.7]))

func free_gpu() -> void:
	sun_tex.texture_rd_rid = RID()
	sky = null
	super()
