extends Node3D
## Puts the modules together and follows Game.mode.
## Test arguments: --only=terrain,sky  --mode=free|menu|challenge:<id>  --spawn=<id>  --fake (stand-in jet)
const WORLD_MODULES := {
	"sky": "res://sky/sky.tscn", "terrain": "res://terrain/terrain.tscn", "water": "res://water/water.tscn",
	"vegetation": "res://vegetation/vegetation.tscn", "airbase": "res://airbase/airbase.tscn",
	"landmarks": "res://landmarks/landmarks.tscn", "settlements": "res://settlements/settlements.tscn",
	"city": "res://city/city.tscn",
	"ambient": "res://ambient/ambient.tscn", "explore": "res://explore/explore.tscn", "fx": "res://fx/postfx.tscn",
}
const PLAY_MODULES := {
	"jet": "res://flight/jet.tscn", "challenges": "res://challenges/challenges.tscn",
	"hud": "res://ui/hud.tscn", "menu": "res://ui/menu.tscn", "audio": "res://audio/audio.tscn", "school": "res://school/school.tscn",
}
var nodes := {}

func _ready() -> void:
	var a: Dictionary = Shot.args
	var only: PackedStringArray = a.only.split(",") if a.has("only") else PackedStringArray()
	# Tests start at once; a player sees the loading screen (tests can ask for it with --loading)
	var loading: CanvasLayer
	var kept := {}
	if not Shot.active or a.has("loading"):
		loading = preload("res://main/loading.gd").new()
		add_child(loading)
		_close_fast = true
		var paths := {}
		for set_: Dictionary in [WORLD_MODULES, PLAY_MODULES]:
			for k: String in set_:
				if (only.is_empty() or only.has(k)) and ResourceLoader.exists(set_[k]):
					paths[k] = set_[k]
		if loading.first:
			_apply_settings()
			await loading.open_3d()
			get_viewport().disable_3d = true
		kept = await loading.read(paths)
	for set_ in [WORLD_MODULES, PLAY_MODULES]:
		for k: String in set_:
			if not only.is_empty() and not only.has(k):
				continue
			var path: String = set_[k]
			if k == "jet" and a.has("fake"):
				path = "res://core/fake_jet.tscn"
			if ResourceLoader.exists(path):
				if loading and loading.first: await loading.step("Building", k)
				var n: Node = load(path).instantiate()
				nodes[k] = n
				add_child(n)
				if loading and loading.first: loading.hold(n, k)
	if not nodes.has("sky"):
		_standin_light()
	if loading and loading.first:
		await loading.queue_empty("Preparing the graphics", 0.0)
		get_viewport().disable_3d = false
		var first_draw: Node3D = preload("res://main/warmup.gd").new()
		add_child(first_draw)
		await first_draw.run(self, loading)
		await loading.let_go()
	if not Shot.active:
		var rest := preload("res://main/unseen.gd").new()
		for k: String in WORLD_MODULES:
			if nodes.has(k): rest.world.append(nodes[k])
		if not rest.world.is_empty(): add_child(rest)
	Settings.changed.connect(func(_k, _v): _apply_settings())
	_apply_settings()
	var m: String = a.get("mode", "free" if Shot.active else "menu")
	if m == "free":
		Game.start_free_roam(StringName(a.get("spawn", "runway")))
	elif m.begins_with("challenge:"):
		Game.start_challenge(StringName(m.get_slice(":", 1)))
	else:
		Game.to_menu()
	if loading:
		var warmup: Node3D = preload("res://main/warmup.gd").new()
		add_child(warmup)
		await warmup.run(self)
		loading.finish()

var _close_fast := false
## During the first few sessions the Mac keeps compiling graphics in the background, and Godot waits for all of it before it closes:
## the window stood frozen for minutes (measured 30 Dec 2026). Everything is saved at once in play, so end right away.
func _exit_tree() -> void:
	Updater.on_quit()
	if _close_fast:
		OS.kill(OS.get_process_id())

func _apply_settings() -> void:
	var vp := get_viewport()
	# Large screens: keep the drawn picture near 1.6 million points, MetalFX fills in the rest
	var size := Vector2(get_window().size)
	var most := sqrt(1.6e6 / maxf(size.x * size.y, 1.0))
	vp.scaling_3d_scale = clampf(minf(Settings.get_value("render_scale"), most), 0.4, 1.0)
	if not get_window().size_changed.is_connected(_apply_settings):
		get_window().size_changed.connect(_apply_settings)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if OS.get_name() == "macOS" else Viewport.SCALING_3D_MODE_FSR2
	RenderingServer.global_shader_parameter_set("g_rt_quality", Settings.get_value("raytracing") * 0.5)
	if Shot.active:
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.get_value("vsync") else DisplayServer.VSYNC_DISABLED)
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.get_value("fullscreen") else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

## Plain sun and sky for tests that leave the sky module out.
func _standin_light() -> void:
	var l := DirectionalLight3D.new()
	l.shadow_enabled = true
	l.directional_shadow_max_distance = 1500.0
	add_child(l)
	l.look_at_from_position(Vector3(0.4, 0.6, 0.7), Vector3.ZERO)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_SKY
	e.environment.sky = Sky.new()
	e.environment.sky.sky_material = ProceduralSkyMaterial.new()
	e.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	add_child(e)
	RenderingServer.global_shader_parameter_set("g_sun_dir", Vector3(0.4, 0.6, 0.7).normalized())
