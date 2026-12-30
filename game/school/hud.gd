extends CanvasLayer
## What the school adds to the HUD: the radio line with Krogh's emblem, the one key that is needed now, a height gauge near the river, the skip hint.
const S := preload("res://ui/shared/style.gd")
const Emblem := preload("res://school/ui/emblem.gd")
const Controls := preload("res://flight/controls.gd")
const Save := preload("res://school/save.gd")
const Radio := preload("res://school/radio.gd")
const TEXT_SIZE := 24
const WIDE := 760.0

var g: Node3D
var photo := false
var _face := Control.new()
var _t := 0.0
var _say := ""
var _mute := false                # this line has no recording: always shown
var _say_a := 0.0
var _talk := 0.0
var _key_a := 0.0
var _flash := 0.0

func _ready() -> void:
	layer = 3
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)
	g.step_done.connect(func(_i: int, _h: String) -> void: _flash = 1.0; _key_a = 0.0)

func _unhandled_input(e: InputEvent) -> void:
	if g.running() and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H: photo = not photo

func _process(dt: float) -> void:
	if not g.running(): photo = false
	visible = g.running() and not photo and not get_tree().paused
	if not visible: return
	var real := dt / maxf(Engine.time_scale, 0.01)
	_t += real
	var n: Dictionary = g.radio.now
	if not n.is_empty(): _say = n.text; _mute = not ResourceLoader.exists(Radio.file(n.id))
	_say_a = move_toward(_say_a, 0.0 if n.is_empty() else 1.0, real * 6.0)
	_talk = move_toward(_talk, 0.0 if n.is_empty() else 1.0, real * 8.0)
	_key_a = move_toward(_key_a, 1.0 if g.phase == g.FLY else 0.0, real * 3.0)
	_flash = move_toward(_flash, 0.0, real * 1.6)
	_face.queue_redraw()

func _shadow(f: Font, p: Vector2, t: String, size: int, c: Color, align := -1) -> void:
	S.text(_face, f, p + Vector2(1.5, 1.5), t, size, Color(S.INK, 0.75 * c.a), align)
	S.text(_face, f, p, t, size, c, align)

## The text of an input action for the device in use.
static func key_text(action: StringName, pad: bool) -> String:
	for c in Controls.LIST:
		if c.action == action:
			if pad: return c.pad
			return Controls.keys(c)[0]
	return String(action)

func keys() -> Array:
	var out := []
	var s: Dictionary = g.goal.s
	var mouse: bool = Settings.get_value("mouse_flight") and Settings.get_value("assist")
	for a: StringName in s.get("keys", []):
		var t := key_text(a, g.pad())
		if g.pad() and a == &"H": continue
		if g.pad() and a == &"flare": t = "RB" if g.range_ else "D-pad up"
		if g.pad() and a == &"weapon_next" and g.range_: t = "LB"
		if a == &"fire" and not g.pad(): t = "Left mouse button" if mouse else t
		if s.get("auto_gear", false) and Settings.get_value("assist"): t = "Automatic"
		out.append(t)
	if mouse and not g.pad() and s.keys.any(func(a: StringName) -> bool: return a in [&"turn_left", &"turn_right", &"pitch_up", &"pitch_down"]) and g.goal.kind != "loop": out.append("Mouse")
	return out

func _box(r: Rect2, a: float) -> void:
	_face.draw_rect(r, Color(S.GLASS, 0.72 * a))
	S.corners(_face, r, 11, Color(S.LINE_STRONG, 0.42 * a))

func _paint() -> void:
	var sz := _face.size; var c := roundf(sz.x * 0.5)
	if g.blink > 0.0: _face.draw_rect(Rect2(Vector2.ZERO, sz), Color(S.INK, minf(g.blink * 1.4, 1.0)))
	var y := sz.y - (110.0 if g.range_ else 46.0)         # the weapons stand below it
	if _key_a > 0.0 and g.phase == g.FLY: y = _task(c, y, _key_a)
	if _say_a > 0.0 and (Save.option("subtitles") or _mute): _radio(c, y - 14.0, _say_a)
	if g.goal.s.get("low", false) and g.phase == g.FLY: _height(Vector2(c + 330.0, sz.y * 0.40))
	_skip(Vector2(minf(56.0, sz.x * 0.04), 150.0), sz)

## The wish in words, the key in a frame, and how far it is done.
func _task(c: float, y: float, a: float) -> float:
	var k := keys(); var f := S.bold(); var words: String = g.goal.s.text
	var w := S.body().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	var total := w + 14.0
	for t: String in k: total += f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 34.0
	var r := Rect2(roundf(c - total * 0.5 - 22.0), y - 50.0, total + 44.0, 54.0)
	_box(r, a)
	var x := r.position.x + 22.0; var base := r.position.y + 34.0
	var wave := 0.5 + 0.5 * sin(_t * 4.0) if g.coach.stuck > 8.0 else 0.0
	for t: String in k:
		var kw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 20.0
		_face.draw_rect(Rect2(x, base - 24.0, kw, 32.0), Color(S.ACCENT, a * (0.16 + 0.30 * wave)))
		S.frame(_face, Rect2(x, base - 24.0, kw, 32.0), Color(S.ACCENT, a), 1.5)
		S.text(_face, f, Vector2(x + 10.0, base), t, 22, Color(S.ACCENT, a))
		x += kw + 14.0
	S.text(_face, S.body(), Vector2(x, base), words, 23, Color(S.TEXT, a))
	_face.draw_rect(Rect2(r.position.x, r.end.y - 3.0, r.size.x, 3.0), Color(S.TEXT, 0.14 * a))
	_face.draw_rect(Rect2(r.position.x, r.end.y - 3.0, r.size.x * clampf(g.goal.progress, 0.0, 1.0), 3.0), Color(S.ACCENT, a))
	if _flash > 0.0: S.frame(_face, r.grow(4.0 + 10.0 * (1.0 - _flash)), Color(S.GOLD, _flash), 2.0)
	return r.position.y

func _radio(c: float, y: float, a: float) -> void:
	var f := S.body()
	var rows := fold(_say, f, TEXT_SIZE, WIDE - 128.0)
	var h: float = 42.0 + rows.size() * 30.0
	h = maxf(h, 88.0)
	var w := 0.0
	for l: String in rows: w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x)
	w = maxf(w + 128.0, 320.0)
	var r := Rect2(roundf(c - w * 0.5), roundf(y - h), w, h)
	_box(r, a)
	Emblem.draw(_face, r.position + Vector2(50.0, h * 0.5 + 6.0), 34.0, _talk, _t, a)
	S.text(_face, S.bold(), r.position + Vector2(104.0, 27.0), "KROGH", S.T_SMALL, Color(S.ACCENT, a))
	for i in 5:                                                      # the level of the radio
		var v := absf(sin(_t * (7.0 + i * 1.7) + i)) * _talk
		_face.draw_rect(Rect2(r.position.x + 164.0 + i * 6.0, r.position.y + 26.0 - 12.0 * v, 3.0, 1.0 + 12.0 * v), Color(S.ACCENT, 0.8 * a))
	for i in rows.size(): S.text(_face, f, r.position + Vector2(104.0, 56.0 + i * 30.0), rows[i], TEXT_SIZE, Color(S.TEXT, a))

static func fold(t: String, f: Font, size: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray(); var line := ""
	for w in t.split(" "):
		var next := w if line == "" else line + " " + w
		if f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide and line != "": out.append(line); line = w
		else: line = next
	out.append(line)
	return out

## Height over the water, 0 to 150 m, with the line one should stay under.
func _height(at: Vector2) -> void:
	var st: JetState = Game.jet.state
	var h := 190.0; var top := 150.0
	var y := func(m: float) -> float: return at.y + h * (1.0 - clampf(m / top, 0.0, 1.0))
	var good: bool = st.agl < 72.0
	_face.draw_rect(Rect2(at.x, y.call(62.0), 10.0, y.call(0.0) - y.call(62.0)), Color(S.ACCENT, 0.28))
	S.frame(_face, Rect2(at.x, at.y, 10.0, h), Color(S.TEXT, 0.5), 1.0)
	_face.draw_line(Vector2(at.x - 12.0, y.call(62.0)), Vector2(at.x + 22.0, y.call(62.0)), S.ACCENT, 2.0, true)
	_shadow(S.bold(), Vector2(at.x + 28.0, y.call(62.0) + 6.0), "STAY UNDER", S.T_SMALL, S.ACCENT)
	var m: float = y.call(st.agl); var col := S.TEXT if good else S.DANGER
	_face.draw_colored_polygon(PackedVector2Array([Vector2(at.x - 3.0, m), Vector2(at.x - 16.0, m - 7.0), Vector2(at.x - 16.0, m + 7.0)]), col)

func _skip(p: Vector2, sz: Vector2) -> void:
	p.y = sz.y * 0.205
	if g.phase == g.DOWN: return
	var t := "%s to go on" if g.phase == g.OVER else "%s to skip this part"
	t = t % ("Hold LS" if g.pad() else "Hold T")
	var a := 0.95 if g.help > 0.5 or g.skip_hold > 0.0 else 0.55
	_shadow(S.bold(), p, t, S.T_SMALL, Color(S.TEXT, a))
	var w := S.bold().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, S.T_SMALL).x
	if g.skip_hold > 0.0: _face.draw_rect(Rect2(p.x, p.y + 7.0, w * clampf(g.skip_hold / g.SKIP_HOLD, 0.0, 1.0), 3.0), S.ACCENT)
