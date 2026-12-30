extends Control
## The five most important controls, on the very first flight. Each one fades when it has been used.
const S := preload("res://ui/shared/style.gd")
const Widget := preload("res://ui/menu/widget.gd")
## Text, key, mouse, pad, actions
const LINES := [
	["Speed up", "Shift", "RT", ["throttle_up"]],
	["Nose up", "S or mouse", "LS down", ["pitch_up"]],
	["Turn", "A and D or mouse", "LS", ["turn_left", "turn_right", "roll_left", "roll_right"]],
	["Gear up", "G", "X", ["gear"]],
	["Change camera", "C", "Y", ["camera_next"]],
]
const COL := 206.0
const H := 78.0
var menu: Node
var _done := [0.0, 0.0, 0.0, 0.0, 0.0]
var _hit := [false, false, false, false, false]
var _t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := ColorRect.new()
	g.name = "Glass"
	g.color = S.GLASS
	g.material = S.glass_material()
	g.show_behind_parent = true
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(g)
	modulate.a = 0.0

## Low in the middle, between the HUD's map and its engine readings.
func _origin() -> Vector2:
	return Vector2((size.x - COL * 5.0) * 0.5, size.y - H - 40.0).round()

func _process(dt: float) -> void:
	visible = not get_tree().paused
	if not visible:
		return
	_t += dt
	var left := 0
	for i in 5:
		for a: String in LINES[i][3]:
			if Input.is_action_pressed(a):
				_hit[i] = true
		# With the mouse the nose follows the pointer, so those lines go by themselves.
		if i in [1, 2] and _t > 14.0:
			_hit[i] = true
		_done[i] = move_toward(_done[i], 1.0 if _hit[i] else 0.0, dt * 2.5)
		left += 0 if _hit[i] else 1
	var over := left == 0 or _t > 40.0
	modulate.a = move_toward(modulate.a, 0.0 if over or menu.stack.size() > 0 else 1.0, dt * (1.2 if over else 4.0))
	$Glass.position = _origin()
	$Glass.size = Vector2(COL * 5.0, H)
	if over and modulate.a <= 0.0:
		if not Shot.active:
			menu.remember("hint_seen", true)
		menu.hint = null
		queue_free()
	queue_redraw()

func _draw() -> void:
	var o := _origin()
	S.corners(self, Rect2(o, Vector2(COL * 5.0, H)), 12, S.LINE_STRONG)
	for i in 5:
		var x := o.x + COL * (i + 0.5)
		var a := 1.0 - 0.7 * float(_done[i])
		if i > 0:
			S.vline(self, o.x + COL * i, o.y + 16, o.y + H - 16, S.LINE)
		S.text(self, S.bold(), Vector2(x, o.y + 34), LINES[i][2] if Widget.pad_live else LINES[i][1], S.T_BODY + 1, Color(S.ACCENT, a), 0)
		S.text(self, S.body(), Vector2(x, o.y + 60), LINES[i][0], S.T_SMALL + 1, Color(S.TEXT, a), 0)
