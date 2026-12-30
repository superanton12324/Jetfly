extends "res://ui/hud/pen.gd"
## Words: warnings, crash message, challenge panel, countdown and the name of a new region.
const REGIONS: PackedStringArray = ["The Green Country", "The Alps", "Death Valley", "The Red Canyon", "The Lagoon", "The Fjord", "Volcano Island", "The Autumn Forests"]
const WARNINGS := {"PULL UP": "PULL UP", "STALL": "STALL", "GEAR": "GEAR", "TURN BACK": "TURN BACK"}
const Widget := preload("res://ui/menu/widget.gd")
const SHOW := 5.0

var hud: Node
var _region := ""
var _next := ""
var _held := 0.0
var _shown := SHOW
var _check := 0.0

func _ready() -> void:
	Game.mode_changed.connect(func(_m): _region = ""; _next = ""; _held = 0.0; _shown = SHOW)

func _process(d: float) -> void:
	_shown += d
	_check -= d
	var st: JetState = hud.state
	if st != null and Game.mode == Game.Mode.FREE_ROAM and _check <= 0.0:
		_check = 0.25
		var n := region_at(st.position.x, st.position.z)
		if n != _next:
			_next = n
			_held = 0.0
		_held += 0.25
		if n != "" and n != _region and _held >= 1.5 and not st.crashed:
			_region = n
			_shown = 0.0
	queue_redraw()

## Empty on borders, so that the name only changes well inside a region.
static func region_at(x: float, z: float) -> String:
	if Vector2(x, z).length() < 2600.0:
		return "The Base"
	if CityField.named(x, z):
		return CityField.NAME
	var w := World.biome_at(x, z)
	for i in w.size():
		if w[i] > 0.6:
			return REGIONS[i]
	return ""

func _word(p: Vector2, s: String, size: int, c: Color, font: Font = null) -> void:
	label(p, s, size, c, 0, font if font else S.bold())

func _paint() -> void:
	var st: JetState = hud.state
	if st == null:
		return
	var size := get_viewport_rect().size
	var mid := roundf(size.x * 0.5)
	var h := size.y
	set_clip(Vector4.ZERO)
	var info: Dictionary = hud.challenge
	if not info.is_empty() and hud.combat.is_empty():
		_challenge(info, Vector2(minf(56.0, size.x * 0.04), 58.0 + hud.safe_top))
	if st.crashed:
		_word(Vector2(mid, h * 0.36 + 72), "CRASHED", 62, S.DANGER, S.display())
		_word(Vector2(mid, h * 0.36 + 118), "PRESS BACK TO RESTART" if Widget.pad_live else "PRESS R TO RESTART", 24, S.TEXT)
		return
	var msg: bool = not info.is_empty() and info.message_time > 0.0 and info.message != ""
	if msg:
		_word(Vector2(mid, h * 0.23), info.message, 36, Color(S.TEXT, clampf(info.message_time * 3.0, 0, 1)), S.display())
	if not info.is_empty() and info.countdown > 0:
		_word(Vector2(mid, h * 0.37), str(info.countdown), 112, S.ACCENT, S.display())
	var warning := st.warning
	if warning == "" and st.stalling and not st.on_ground:
		warning = "STALL"
	if WARNINGS.has(warning):
		var y: float = h * 0.5 + (92.0 if hud.cockpit else 168.0)
		var hard := warning == "PULL UP" or warning == "STALL"
		var c := S.DANGER if hard else S.ACCENT
		if hard and fmod(Time.get_ticks_msec() * 0.001, 0.5) > 0.36:
			c.a = 0.55
		var text_: String = WARNINGS[warning]
		var half := S.bold().get_string_size(text_, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x * 0.5 + 14.0
		for e: float in [-1.0, 1.0]:
			var x := mid + e * half
			line(Vector2(x, y - 25), Vector2(x, y + 7), c, 2.2)
			line(Vector2(x, y - 25), Vector2(x - e * 9, y - 25), c, 2.2)
			line(Vector2(x, y + 7), Vector2(x - e * 9, y + 7), c, 2.2)
		_word(Vector2(mid, y), text_, 30, c)
	if _shown < SHOW and not msg and Game.mode == Game.Mode.FREE_ROAM:
		var a := smoothstep(0.0, 1.0, _shown) * (1.0 - smoothstep(SHOW - 1.5, SHOW, _shown))
		var y: float = 150.0 + hud.safe_top
		_word(Vector2(mid, y), _region, 52, Color(S.TEXT, a), S.display())
		var w := 30.0 + 80.0 * smoothstep(0.0, 1.6, _shown)
		line(Vector2(mid - w, y + 18), Vector2(mid + w, y + 18), Color(S.ACCENT, a), 1.6)

func _challenge(info: Dictionary, p: Vector2) -> void:
	label(p, str(info.objective), 19, Color(S.TEXT, 0.82), -1, S.bold())
	var y := p.y + 8.0
	if info.show_time:
		y += 40.0
		var t: float = info.time
		var cs := maxi(roundi(t * 100.0), 0)
		label(Vector2(p.x, y), "%d:%02d.%02d" % [cs / 6000, cs / 100 % 60, cs % 100], 42, S.TEXT)
		y += 4.0
	if info.total > 0:
		y += 30.0
		label(Vector2(p.x, y), "%d / %d" % [info.progress, info.total], 24, S.ACCENT)
		var w := 180.0
		line(Vector2(p.x, y + 12), Vector2(p.x + w, y + 12), Color(S.TEXT, 0.28), 3.0)
		if info.progress > 0:
			line(Vector2(p.x, y + 12), Vector2(p.x + w * clampf(float(info.progress) / info.total, 0, 1), y + 12), S.ACCENT, 3.0)
		y += 14.0
	if info.score != 0:
		y += 28.0
		label(Vector2(p.x, y), "SCORE  %d" % info.score, 21, S.TEXT, -1, S.bold())
	if info.exposure > 0.01:
		y += 32.0
		var c := S.DANGER if info.exposure > 0.6 else S.ACCENT
		label(Vector2(p.x, y), "DETECTED", 17, c, -1, S.bold())
		line(Vector2(p.x, y + 12), Vector2(p.x + 180, y + 12), Color(S.TEXT, 0.28), 5.0)
		line(Vector2(p.x, y + 12), Vector2(p.x + 180 * clampf(info.exposure, 0, 1), y + 12), c, 5.0)
