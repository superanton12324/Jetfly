extends CanvasLayer
## The picture while the game loads. The scenes are read in the background, so the window keeps answering.
## On the first start of a version the Mac also compiles the graphics programs, which can take minutes.
const S := preload("res://ui/shared/style.gd")
const MARK := "user://prepared.cfg"
const NAMES := {
	"sky": "sky", "terrain": "land", "water": "sea and rivers", "vegetation": "forests", "airbase": "air base",
	"landmarks": "landmarks", "settlements": "towns", "city": "the big city", "ambient": "birds and weather", "explore": "secrets", "fx": "effects",
	"jet": "jet", "challenges": "challenges", "hud": "instruments", "menu": "hangar", "audio": "sound", "school": "flight school",
}
var first := false
var _bar: ColorRect
var _what: Label
var _version := ""

func _init() -> void:
	layer = 120
	_version = "%s %s" % [ProjectSettings.get_setting("application/config/version", "1"), Engine.get_version_info().string]
	var c := ConfigFile.new()
	first = Shot.args.has("loading") or OS.has_feature("template") and (c.load(MARK) != OK or c.get_value("graphics", "version", "") != _version)

func _ready() -> void:
	var back := ColorRect.new()
	back.color = S.INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_label("JETFLY", S.T_TITLE, -190.0, S.TEXT, S.display())
	_what = _label("", S.T_BODY, 30.0, S.MUTED, S.body())
	if first:
		_label("The first start prepares the graphics for your computer. This can take up to 10 minutes, but only once. The picture may stand still for a while: that is normal.", S.T_BODY, 74.0, S.ACCENT, S.body())
	for k in 2:
		var r := ColorRect.new()
		r.color = S.LINE if k == 0 else S.ACCENT
		r.set_anchors_preset(Control.PRESET_CENTER)
		r.position = Vector2(-240, 8)
		r.size = Vector2(480 if k == 0 else 0, 4)
		back.add_child(r)
		_bar = r

func _label(t: String, size: int, y: float, c: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	l.anchor_top = 0.5; l.anchor_bottom = 0.5
	l.offset_top = y; l.offset_bottom = y + size * 1.4
	add_child(l)
	return l

## Reads every scene and returns them, so that putting the world together afterwards is quick.
func read(paths: Dictionary) -> Dictionary:
	var out := {}
	var n := 0
	for k: String in paths:
		_what.text = "Loading %s" % NAMES.get(k, k)
		_bar.size.x = 480.0 * n / paths.size()
		await get_tree().process_frame
		await get_tree().process_frame
		if ResourceLoader.load_threaded_request(paths[k]) == OK:
			while ResourceLoader.load_threaded_get_status(paths[k]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			out[k] = ResourceLoader.load_threaded_get(paths[k])
		n += 1
	_what.text = "Putting the world together"
	_bar.size.x = 480.0
	await get_tree().process_frame
	await get_tree().process_frame
	return out

## Two pictures, so that the text is on the screen before the next slow piece. Nothing is drawn or compiled
## behind other windows, so the start waits there until the window can be seen.
func _show(text: String, how_far: float) -> void:
	var t := Time.get_ticks_msec()
	_what.text = text
	_bar.size.x = 480.0 * how_far
	for i in 2:
		await get_tree().process_frame
		while not Shot.active and not DisplayServer.window_can_draw():
			await get_tree().process_frame
	t = Time.get_ticks_msec() - t
	if Shot.args.has("loading-times") and t > 300: printerr("%6d ms  %s %.3f" % [t, text, how_far])

func step(doing: String, k: String) -> void:
	await queue_empty("%s: %s" % [doing, NAMES.get(k, k)], _held.size() / float(NAMES.size()))

func part(how_far: float, _what_it_is := "") -> void:
	var t := Time.get_ticks_msec()
	await _show("Preparing the graphics: %d %%" % int(how_far * 100.0), how_far)
	if Shot.args.has("loading-times") and Time.get_ticks_msec() - t > 1000: printerr("           ", _what_it_is)

## Draws a small empty 3D picture with the game's own picture settings before any material is read. Godot then turns on the
## larger set of graphics programs at once. Turned on later, it compiles that set for every material in one go,
## with a frozen window (measured 30 Dec 2026: 4.5 minutes). Now each material is compiled in the background as it is read.
func open_3d() -> void:
	var world := Node3D.new()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ssr_enabled = true
	var cam := Camera3D.new()
	var ball := MeshInstance3D.new()
	ball.mesh = BoxMesh.new()
	ball.position.z = -5.0
	for n: Node in [env, cam, ball, DirectionalLight3D.new()]: world.add_child(n)
	add_child(world)
	cam.make_current()
	for i in 4: await _show("Starting the graphics", 0.0)
	world.queue_free()

## Waits until the graphics card's compiler has nothing left to do, while the window keeps answering. The compiler takes its work in
## order and cannot be asked how much is left, so a thread hands it a tiny new program and waits for that one.
func queue_empty(text: String, how_far: float) -> void:
	var th := Thread.new()
	th.start(_probe)
	var t := Time.get_ticks_msec()
	while th.is_alive():
		var sec := (Time.get_ticks_msec() - t) / 1000
		await _show(text if sec < 3 else "%s, %d seconds" % [text, sec], how_far)
	th.wait_to_finish()
	await _show(text, how_far)
	if Shot.args.has("loading-times") and Time.get_ticks_msec() - t > 300: printerr("%6d ms  waited alive: %s" % [Time.get_ticks_msec() - t, text])

static func _probe() -> void:
	var rd := RenderingServer.create_local_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new()
	src.source_compute = "#version 450\nlayout(local_size_x = 1) in;\nlayout(set = 0, binding = 0, std430) buffer B { uint v[]; };\nvoid main() { v[0] = v[1] * %du; }" % (randi() % 1000000000)
	var spirv := rd.shader_compile_spirv_from_source(src, false)
	if spirv.compile_error_compute == "":
		var s := rd.shader_create_from_spirv(spirv)
		if s.is_valid():
			rd.free_rid(rd.compute_pipeline_create(s))
			rd.free_rid(s)
	rd.free()

## The modules sleep out of sight until all are there, and are then shown one by one.
var _held: Array[Dictionary] = []
func hold(n: Node, k: String) -> void:
	var h := {"node": n, "name": k, "mode": n.process_mode}
	n.process_mode = Node.PROCESS_MODE_DISABLED
	if n is Node3D and k != "sky":
		h.seen = n.visible
		n.visible = false
	_held.append(h)

func let_go() -> void:
	for h in _held:
		if h.has("seen"):
			h.node.visible = h.seen
			await _show("Showing the %s" % NAMES.get(h.name, h.name), 1.0)
	for h in _held:
		h.node.process_mode = h.mode

func finish() -> void:
	for i in 4:
		await get_tree().process_frame
	if first:
		var c := ConfigFile.new()
		c.set_value("graphics", "version", _version)
		c.save(MARK)
	# A test: how long the start took, and which pieces of it held the window
	if Shot.args.has("loading-times"):
		printerr("%6d ms  READY, window seen: %s" % [Time.get_ticks_msec(), DisplayServer.window_can_draw()])
		hide()
		await get_tree().create_timer(3.0).timeout
		get_viewport().get_texture().get_image().save_png(Shot.args.get("loading-times"))
		get_tree().quit()
	queue_free()
