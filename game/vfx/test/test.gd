extends Node3D
## Effects test. A scripted jet flies straight with a chosen state, the camera rides along or stands still.
##   tools/gd run res://vfx/test/test.tscn --fixed-fps 60 -- --case=ab --at=0.5,2 --rel=6,2,16 --name=x
## --batch=file: one line of options per case, all in one run.
## case: ab dry g mach contrail dust touch crash splash ring hit    rel: camera in jet space (or --cam world)
## --pos=x,+h,z --head=deg --speed=m/s --only=sky,terrain (what to load) --nojet (no jet model) --crop=w,h
const Vfx := preload("res://vfx/jet_vfx.tscn")
var a: Dictionary
var jet := Node3D.new()
var state := JetState.new()
var vfx: Node3D
var cam := Camera3D.new()
var t := 0.0
var pos: Vector3
var vel: Vector3
var times: PackedFloat64Array
var n := 0
var case_ := "ab"
var fx: Node3D
var lines: PackedStringArray

func opt(k: String, d: String) -> String: return a.get(k, d)

func _ready() -> void:
	a = Shot.args
	get_viewport().scaling_3d_scale = 0.67
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	case_ = opt("case", "ab")
	seed(int(opt("seed", "7")))
	for m: String in opt("only", "sky,terrain").split(","):
		var p := "res://%s/%s.tscn" % [m, m]
		if ResourceLoader.exists(p): add_child(load(p).instantiate())
	pos = Shot.vec(opt("pos", "0,+400,3000"))
	jet.set_script(preload("res://vfx/test/holder.gd")); jet.state = state
	add_child(jet)
	if not a.has("nojet"):
		var v: Node3D = load("res://jet/jet_visual.tscn").instantiate(); jet.add_child(v)
		if v.has_method("bind"): v.bind(state)
		jet.set_meta("visual", v)
	vfx = Vfx.instantiate(); jet.add_child(vfx); vfx.bind(state)
	Game.jet = jet
	jet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.near = 0.3; cam.far = 60000.0; cam.fov = float(opt("fov", "60")); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam); cam.make_current()
	if a.has("batch"):
		lines = FileAccess.get_file_as_string(a.batch).strip_edges().split("\n")
		_next()
	else:
		_start()

func _next() -> void:
	var l := lines[0]; lines.remove_at(0)
	a = Shot.args.duplicate()
	for w in l.split(" ", false):
		var kv := w.trim_prefix("--").split("=", true, 1)
		if kv[0] == "set":
			var q := kv[1].split(":"); Settings.set_value(q[0], str_to_var(q[1]), false)
		else: a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	case_ = opt("case", "ab"); pos = Shot.vec(opt("pos", "0,+400,3000"))
	seed(int(opt("seed", "7")))
	_start()

func _start() -> void:
	if fx and is_instance_valid(fx): fx.queue_free()
	fx = null; t = -float(opt("lead", "0.5")) if a.has("batch") else 0.0; n = 0; times.clear()
	state.crashed = false; state.afterburner = 0.0; state.g_load = 1.0; state.aoa = 2.0
	if jet.has_meta("visual"): jet.get_meta("visual").visible = true
	cam.fov = float(opt("fov", "60"))
	vfx.restart()
	for s in opt("at", "1").split(","): times.append(float(s))
	var h := deg_to_rad(float(opt("head", "0")))
	vel = Vector3(sin(h), 0, -cos(h)) * float(opt("speed", {"mach": "332", "touch": "75", "crash": "160", "splash": "160", "dust": "240"}.get(case_, "220")))
	vfx.visible = not a.has("hide")   # for timing without the effects
	_step(0.0)

func _step(dt: float) -> void:
	pos += vel * dt
	var s := state
	var b := Basis.looking_at(vel.normalized(), Vector3.UP)
	s.gear = 0.0; s.on_ground = false; s.throttle = 1.0; s.engine_rpm = 1.0
	var pitch := 0.0
	match case_:
		"ab": s.afterburner = float(opt("ab", "1"))
		"g": s.g_load = float(opt("g", "8")); s.aoa = 14.0; pitch = 14.0; b = b.rotated(vel.normalized(), -1.2)
		"mach": s.afterburner = 1.0
		"dust": pos.y = lerpf(pos.y, World.surface_at(pos.x, pos.z) + float(opt("agl", "8")), 1.0 if dt == 0.0 else 0.2)
		"touch":
			var g := World.surface_at(pos.x, pos.z) + 1.95
			pos.y = g + maxf(0.0, 0.5 - t) * 3.0; s.on_ground = t > 0.5; s.gear = 1.0; pitch = 9.0 if t < 2.0 else maxf(0.0, 9.0 - (t - 2.0) * 9.0); s.throttle = 0; s.engine_rpm = 0.3; s.aoa = 9.0
			if s.on_ground: pos.y = g - 0.05
		"crash", "splash":
			if t > 0.4 and not s.crashed:
				s.crashed = true; pos.y = World.surface_at(pos.x, pos.z); s.velocity = vel; vel = vel.normalized() * 0.001
				if jet.has_meta("visual"): jet.get_meta("visual").visible = false
	b = b * Basis(Vector3.RIGHT, deg_to_rad(pitch))
	if not s.crashed: s.velocity = vel
	s.position = pos; s.basis = b; s.airspeed = vel.length(); s.mach = float(opt("mach", str(s.airspeed / 338.0)))
	s.altitude = pos.y; s.agl = pos.y - World.surface_at(pos.x, pos.z)
	jet.global_transform = Transform3D(b, pos)
	var rel := opt("rel", "5,2.2,17").split_floats(",")
	if a.has("cam"):
		cam.global_position = Shot.vec(a.cam)
		cam.look_at(Shot.vec(a.look) if a.has("look") else pos + Vector3.UP * float(opt("up", "0")))
	else:
		var f := vel.normalized(); var side := f.cross(Vector3.UP).normalized()
		cam.global_position = pos + side * rel[0] + Vector3.UP * rel[1] - f * rel[2]
		if s.crashed: cam.global_position.y = maxf(cam.global_position.y, World.surface_at(cam.global_position.x, cam.global_position.z) + 2.0)
		var l := opt("aim", "0,0.5,0").split_floats(",")
		cam.look_at(pos + side * l[0] + Vector3.UP * l[1] - f * l[2])

func _process(dt: float) -> void:
	t += dt
	if t < 0.0 and case_ in ["crash", "splash", "touch", "ring", "hit"]:
		_step(0.0); return
	_step(dt)
	if case_ == "ring" and fx == null and t > 0.3:
		fx = load("res://vfx/ring_burst.tscn").instantiate(); add_child(fx); fx.global_transform = jet.global_transform; fx.play(28.0)
	if case_ == "hit" and fx == null and t > 0.3:
		fx = load("res://vfx/target_hit.tscn").instantiate(); fx.auto_free = false; add_child(fx); fx.global_position = Shot.vec(opt("target", opt("pos", ""))); fx.play(float(opt("size", "3")))
	if n < times.size() and t >= times[n] and not Shot.active:
		n += 1
		_save("shots/vfx_%s_%d.png" % [opt("name", case_), n], n == times.size())

func _save(path: String, last: bool) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	if last:
		if lines.is_empty(): get_tree().quit()
		else: _next()
