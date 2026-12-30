extends CanvasLayer
## Messages of explore/: a stunt with its chain, a letter, an event. Same type and colours as the game's HUD.
const S := preload("res://ui/shared/style.gd")
const Catalog := preload("res://explore/catalog.gd")
const STUNT_TIME := 2.6
const LETTER_TIME := 11.0

var runner: Node
var stunt := {}; var stunt_t := 99.0
var letter := {}; var letter_t := 99.0
var note := ""; var note_sub := ""; var note_t := 99.0
var over := {}; var over_t := 99.0
var photo := false
var _queue: Array[Dictionary] = []
var _face := Control.new()

func _ready() -> void:
	layer = 2
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_paint)
	add_child(_face)

func clear() -> void:
	stunt_t = 99.0; letter_t = 99.0; note_t = 99.0; over_t = 99.0; _queue.clear(); photo = false

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_H: photo = not photo

func show_stunt(d: Dictionary) -> void: stunt = d; stunt_t = 0.0; over_t = 99.0
func show_over(total: int, count: int, best: bool) -> void: over = {"total": total, "count": count, "best": best}; over_t = 0.0
func show_note(t: String, sub := "") -> void: note = t; note_sub = sub; note_t = 0.0
func show_letter(d: Dictionary) -> void:
	if letter_t < LETTER_TIME - 1.5: _queue.append(d)
	else: letter = d; letter_t = 0.0

func _process(dt: float) -> void:
	visible = Game.mode == Game.Mode.FREE_ROAM and not photo and not get_tree().paused
	if not visible: return
	stunt_t += dt; letter_t += dt; note_t += dt; over_t += dt
	if letter_t > LETTER_TIME and not _queue.is_empty(): letter = _queue.pop_front(); letter_t = 0.0
	if stunt_t < STUNT_TIME or letter_t < LETTER_TIME or note_t < 6.0 or over_t < 3.0 or runner.stunts.chain > 0 or runner.radio > 0.0 or runner.event_line() != "" or _face.has_meta("dirty"):
		_face.queue_redraw()

static func _fade(t: float, sec: float, a := 0.18, b := 0.5) -> float:
	return clampf(t / a, 0.0, 1.0) * clampf((sec - t) / b, 0.0, 1.0)

func _paint() -> void:
	var sz := _face.size; var c := sz.x * 0.5
	var busy := false
	var y := sz.y * 0.30
	if stunt_t < STUNT_TIME:
		busy = true
		var a := _fade(stunt_t, STUNT_TIME)
		var pop := 1.0 + 0.22 * pow(maxf(1.0 - stunt_t / 0.22, 0.0), 2.0)
		var col: Color = [S.TEXT, S.GOLD, S.ACCENT][stunt.tier]
		_shadow(S.display(), Vector2(c, y), stunt.name, roundi(56 * pop), Color(col, a))
		var sub: String = "%s   +%d" % [stunt.word, stunt.points]
		if stunt.note != "": sub += "   " + stunt.note
		_shadow(S.bold(), Vector2(c, y + 32), sub, 21, Color(S.TEXT, a * 0.95))
		if stunt.fresh: _shadow(S.bold(), Vector2(c, y + 58), stunt.fresh, 18, Color(S.GOLD, a))
	if runner.stunts.chain > 1 or (runner.stunts.chain == 1 and stunt_t >= STUNT_TIME):
		busy = true
		var left: float = clampf(runner.stunts.chain_left / 15.0, 0.0, 1.0)
		var w := 170.0; var at := Vector2(c, sz.y * 0.30 - 62.0)
		var t := "CHAIN x%d     %d" % [mini(runner.stunts.chain, 8), runner.stunts.chain_total] if runner.stunts.chain > 1 else "%d" % runner.stunts.chain_total
		_shadow(S.bold(), at, t, 22, S.TEXT)
		_face.draw_rect(Rect2(at.x - w * 0.5, at.y + 9, w, 3), Color(S.INK, 0.55))
		_face.draw_rect(Rect2(at.x - w * 0.5, at.y + 9, w * left, 3), S.ACCENT if left > 0.3 else S.DANGER)
	elif over_t < 3.0:
		busy = true
		var a := _fade(over_t, 3.0)
		_shadow(S.display(), Vector2(c, sz.y * 0.30 - 50), "%d points" % over.total, 40, Color(S.TEXT, a))
		_shadow(S.bold(), Vector2(c, sz.y * 0.30 - 24), ("BEST CHAIN SO FAR, %d STUNTS" if over.best else "%d STUNTS IN A ROW") % over.count, 18, Color(S.GOLD if over.best else S.TEXT, a))
	if note_t < 6.0:
		busy = true
		var a := _fade(note_t, 6.0)
		_shadow(S.display(), Vector2(c, sz.y * 0.30 + 104), note, 34, Color(S.TEXT, a))
		_shadow(S.body(), Vector2(c, sz.y * 0.30 + 130), note_sub, 20, Color(S.TEXT, a))
	if letter_t < LETTER_TIME:
		busy = true
		_letter(sz)
	if runner.radio > 0.0:
		busy = true
		var p := Vector2(sz.x * 0.5 - 60, sz.y - 54)
		_shadow(S.bold(), p + Vector2(-14, 5), "UNKNOWN BEACON", 17, S.TEXT, 1)
		for i in 10:
			var on: bool = runner.radio * 10.0 > i
			_face.draw_rect(Rect2(p.x + i * 13, p.y - 4 - i, 8, 9 + i), S.ACCENT if on else Color(S.TEXT, 0.25))
	var ev: String = runner.event_line()
	if ev != "":
		busy = true
		_shadow(S.bold(), Vector2(c, 60.0 if Game.jet.camera_rig.mode == &"cockpit" else sz.y - 88), ev, 21, S.TEXT)
		_marker(sz)
	if busy: _face.set_meta("dirty", true)
	elif _face.has_meta("dirty"): _face.remove_meta("dirty")

## Where the event is: a small frame on it, or an arrow at the edge of the view.
func _marker(sz: Vector2) -> void:
	var at: Vector3 = runner.events.target()
	var cam := get_viewport().get_camera_3d()
	if at == Vector3.INF or cam == null: return
	var l := cam.global_transform.affine_inverse() * at
	var p := cam.unproject_position(at) if l.z < -1.0 else Vector2.INF
	var box := Rect2(sz.x * 0.13, sz.y * 0.15, sz.x * 0.74, sz.y * 0.66)
	if p != Vector2.INF and box.has_point(p):
		for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var k := p + Vector2(q[0], q[1]) * 15.0
			for col: Array in [[Color(S.INK, 0.6), 4.0], [S.ACCENT, 2.0]]:
				_face.draw_polyline(PackedVector2Array([k - Vector2(q[0] * 7.0, 0), k, k - Vector2(0, q[1] * 7.0)]), col[0], col[1], true)
		return
	var d := Vector2(l.x, -l.y).normalized()
	if d == Vector2.ZERO: d = Vector2.DOWN
	var h := box.size * 0.5
	var k2 := minf(h.x / maxf(absf(d.x), 0.001), h.y / maxf(absf(d.y), 0.001))
	var e := box.get_center() + d * k2; var o := d.orthogonal()
	var tri := PackedVector2Array([e + d * 13.0, e - d * 7.0 + o * 10.0, e - d * 7.0 - o * 10.0])
	_face.draw_colored_polygon(tri, S.ACCENT)
	_face.draw_polyline(tri + PackedVector2Array([tri[0]]), Color(S.INK, 0.7), 2.0, true)

## A letter slides in from the right: paper, stamp, what it says and what came with it.
func _letter(sz: Vector2) -> void:
	var a := _fade(letter_t, LETTER_TIME, 0.35, 0.6)
	var w := minf(440.0, sz.x * 0.30); var x := sz.x - 176.0 - w + (1.0 - ease(a, 0.4)) * 80.0
	var f := S.body(); var fs := 21
	var h := f.get_multiline_string_size(letter.text, HORIZONTAL_ALIGNMENT_LEFT, w - 48, fs).y
	var tall := h + 128.0 + (30.0 if letter.gift != "" else 0.0)
	var y := sz.y * 0.5 - tall * 0.5
	var paper := Color(0.90, 0.865, 0.78, a * 0.96); var ink := Color(0.10, 0.10, 0.12, a)
	_face.draw_rect(Rect2(x + 5, y + 7, w, tall), Color(0, 0, 0, 0.28 * a))
	_face.draw_rect(Rect2(x, y, w, tall), paper)
	var k := 0.0      # air mail edge
	while k < w - 18.0:
		_face.draw_colored_polygon(PackedVector2Array([Vector2(x + k + 6, y), Vector2(x + k + 18, y), Vector2(x + k + 12, y + 8), Vector2(x + k, y + 8)]), Color(0.10, 0.17, 0.32, a) if int(k / 26.0) % 2 == 0 else Color(0.88, 0.52, 0.05, a))
		k += 26.0
	S.text(_face, S.display(), Vector2(x + 24, y + 54), letter.name, 34, ink)
	S.text(_face, S.bold(), Vector2(x + 24, y + 78), "LETTER %d OF %d" % [letter.number, Catalog.SECRETS.size()], 15, Color(ink, 0.6 * a))
	var sr := Rect2(x + w - 66, y + 22, 42, 50)
	_face.draw_rect(sr, Color(0.86, 0.55, 0.08, a)); _face.draw_rect(sr.grow(-4), Color(0.10, 0.16, 0.30, a), false, 1.5)
	var m := sr.get_center()
	_face.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -13), m + Vector2(9, 0), m + Vector2(3, 0), m + Vector2(3, 13), m + Vector2(-3, 13), m + Vector2(-3, 0), m + Vector2(-9, 0)]), Color(0.10, 0.16, 0.30, a))
	_face.draw_multiline_string(f, Vector2(x + 24, y + 112), letter.text, HORIZONTAL_ALIGNMENT_LEFT, w - 48, fs, -1, ink)
	if letter.gift != "":
		S.text(_face, S.bold(), Vector2(x + 24, y + tall - 22), letter.gift, 18, Color(0.62, 0.30, 0.02, a))

func _shadow(f: Font, p: Vector2, t: String, fs: int, col: Color, align := 0) -> void:
	S.text(_face, f, p + Vector2(1.5, 2.0), t, fs, Color(S.INK, 0.75 * col.a), align)
	S.text(_face, f, p, t, fs, col, align)
