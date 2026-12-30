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
	first = c.load(MARK) != OK or c.get_value("graphics", "version", "") != _version

func _ready() -> void:
	var back := ColorRect.new()
	back.color = S.INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_label("JETFLY", S.T_TITLE, -190.0, S.TEXT, S.display())
	_what = _label("", S.T_BODY, 30.0, S.MUTED, S.body())
	if first:
		_label("The first start prepares the graphics for your computer. This can take 5 to 10 minutes, but only once.", S.T_BODY, 74.0, S.ACCENT, S.body())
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

func finish() -> void:
	for i in 4:
		await get_tree().process_frame
	if first:
		var c := ConfigFile.new()
		c.set_value("graphics", "version", _version)
		c.save(MARK)
	queue_free()
