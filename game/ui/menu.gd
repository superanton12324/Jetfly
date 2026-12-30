extends CanvasLayer
## Main menu, pause and results. Owns Esc and Start in every mode.
## Test: --mode=menu --screen=main|roam|challenges|settings|controls  (--tab=1, --pick=<id>)
##       --mode=free --screen=pause|result|hint
const S := preload("res://ui/shared/style.gd")
const Widget := preload("res://ui/menu/widget.gd")
const Controls := preload("res://flight/controls.gd")
const SCREENS := {
	"main": "res://ui/menu/main_screen.gd", "roam": "res://ui/menu/roam_screen.gd",
	"challenges": "res://ui/menu/challenges_screen.gd", "settings": "res://ui/menu/settings_screen.gd",
	"controls": "res://ui/menu/controls_screen.gd", "credits": "res://ui/menu/credits_screen.gd", "combat": "res://ui/menu/combat_screen.gd", "aircraft": "res://ui/menu/aircraft_screen.gd", "pause": "res://ui/menu/pause_screen.gd",
	"result": "res://ui/menu/result_screen.gd", "logbook": "res://explore/ui/logbook_screen.gd",
	"school": "res://school/ui/school_screen.gd", "school_card": "res://school/ui/card_screen.gd",
}
const MEMORY := "user://menu.cfg"

var root := Control.new()         # theme and size for all screens
var stage: Node3D                 # hangar and live views, exists only in the menu
var hint: Control
var stack: Array[String] = []
var result := {}                  # last finished challenge: id and result
var _screens := {}
var _shown: Control
var _veil := ColorRect.new()
var _busy := false
var _guard := 0                   # until then (ms) a held trigger or Enter must not press anything
var _run := 0                     # counts starts, so a late result of an old run is dropped

func _ready() -> void:
	Controls.ensure_actions()
	for k: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:      # the engine binds only keys to these
		var e := InputEventJoypadButton.new()
		e.button_index = k[1]; e.device = -1
		if not InputMap.action_has_event(k[0], e): InputMap.action_add_event(k[0], e)
	for n: Control in [root, _veil]:
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(n)
	root.theme = S.theme()
	_veil.color = S.INK
	_veil.modulate.a = 0.0
	Game.mode_changed.connect(_on_mode)
	Game.pause_changed.connect(_on_pause)
	Game.challenge_finished.connect(_on_finished)
	root.resized.connect(_layout)

func _layout() -> void:
	for s: Control in _screens.values():
		if s.visible:
			s.layout(s.size)
			s.queue_redraw()

# --- modes ---

func _on_mode(m: int) -> void:
	_run += 1
	result = {}
	stack.clear()
	_show("")
	if hint:
		hint.queue_free()
		hint = null
	if m == Game.Mode.MENU:
		if stage == null:
			stage = load("res://ui/menu/stage.gd").new()
			add_child(stage)
			move_child(stage, 0)
		stage.show_hangar()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		go("main")
		var want: String = Shot.args.get("screen", "main")
		if want in ["roam", "challenges", "combat", "aircraft", "settings", "controls", "logbook", "school", "credits"]:
			go(want)
	else:
		if stage:
			stage.queue_free()
			stage = null
		_play_tests()
		_maybe_hint()
	_veil_to(0.0, 0.5)

func _on_pause(paused: bool) -> void:
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not stack.is_empty() and Game.mode != Game.Mode.MENU:
		stack.clear()
		_show("")

func _on_finished(id: StringName, r: Dictionary) -> void:
	var run := _run
	await get_tree().create_timer(1.4, false).timeout
	if run != _run or not stack.is_empty():
		return
	result = {"id": id, "r": r}
	_guard = Time.get_ticks_msec() + 700
	Game.set_paused(true)
	go("result")

func resume() -> void:
	Game.set_paused(false)

## Fades to dark, runs the change, and the mode change fades in again.
func leave(change: Callable, sound := "start") -> void:
	if _busy:
		return
	_busy = true
	Widget.sound(sound)
	await _veil_to(1.0, S.SLOW)
	await get_tree().process_frame
	_busy = false
	change.call()

func _veil_to(a: float, sec: float) -> void:
	var t := create_tween()
	t.tween_property(_veil, "modulate:a", a, sec)
	await t.finished

# --- screens ---

func go(id: String) -> void:
	stack.append(id)
	_show(id)

func back() -> void:
	if stack.size() > 1:
		Widget.sound("back")
		stack.pop_back()
		_show(stack.back())

func _show(id: String) -> void:
	var old := _shown
	_shown = null
	if old:
		old.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		old.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		old.close()
		var t := create_tween()
		t.tween_property(old, "modulate:a", 0.0, S.FAST)
		t.tween_callback(func(): if old != _shown: old.visible = false)
	if id == "":
		return
	if not _screens.has(id):
		var n: Control = load(SCREENS[id]).new()
		n.menu = self
		n.set_anchors_preset(Control.PRESET_FULL_RECT)
		_screens[id] = n
		root.add_child(n)
		n.build()
	var s: Control = _screens[id]
	_shown = s
	s.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	s.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	s.visible = true
	s.modulate.a = 0.0
	s.layout(root.size)
	Widget.quiet = true
	s.open()
	if s.first and s.first.is_inside_tree():
		s.first.grab_focus()
	Widget.quiet = false
	create_tween().tween_property(s, "modulate:a", 1.0, S.SLOW)

# --- input ---

func _input(e: InputEvent) -> void:
	var pad := e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5)
	if e is InputEventMouse or e is InputEventKey or pad:
		if pad != Widget.pad_live and _shown:
			_shown.queue_redraw()
		Widget.pad_live = pad
		Widget.mouse_live = e is InputEventMouse
	if Time.get_ticks_msec() < _guard and not e is InputEventMouseMotion:
		get_viewport().set_input_as_handled()
		return
	if e.is_echo() or not (e is InputEventKey or e is InputEventJoypadButton):
		return
	if _busy:
		get_viewport().set_input_as_handled()
		return
	if _shown == null:
		if Game.mode != Game.Mode.MENU and e.is_action_pressed("pause"):
			get_viewport().set_input_as_handled()
			Widget.sound("click")
			Game.set_paused(true)
			go("pause")
		return
	var used := true
	if e.is_action_pressed("ui_cancel"):
		_shown.on_back()
	elif e.is_action_pressed("pause") and _shown == _screens.get("pause"):
		resume()
	elif e.is_action_pressed("restart") and stack.back() in ["pause", "result", "school_card"]:
		leave(Game.restart)
	elif e.is_action_pressed("yaw_left") or e.is_action_pressed("yaw_right"):
		_shown.on_step(-1 if e.is_action_pressed("yaw_left") else 1)
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not Shot.active and _shown == null and not _busy \
			and Game.mode != Game.Mode.MENU and stack.is_empty():
		Game.set_paused(true)
		go("pause")

# --- first flight ---

func remember(key: String, value: Variant) -> void:
	if Shot.active:
		return
	var c := ConfigFile.new()
	c.load(MEMORY)
	c.set_value("menu", key, value)
	c.save(MEMORY)

func recall(key: String, default: Variant) -> Variant:
	var c := ConfigFile.new()
	c.load(MEMORY)
	return c.get_value("menu", key, default)

func _maybe_hint() -> void:
	var test: bool = Shot.args.get("screen", "") == "hint"
	if test or (not Shot.active and Game.challenge_id != &"combat" and not String(Game.challenge_id).begins_with("school_") and not recall("hint_seen", false)):
		hint = load("res://ui/menu/hint.gd").new()
		hint.menu = self
		root.add_child(hint)

func _play_tests() -> void:
	match Shot.args.get("screen", ""):
		"pause":
			Shot.args.erase("screen")
			await get_tree().create_timer(1.0).timeout
			Game.set_paused(true)
			go("pause")
			if Shot.args.has("then"): go(Shot.args.then)
		"result":
			var fail: bool = Shot.args.has("fail")
			var r := {"success": not fail, "time": 74.31, "score": 0.0, "value": 74.31, "medal": "none" if fail else "silver", "medal_rank": 0 if fail else 2,
				"best": 81.4, "new_best": not fail, "splits": [9.1, 18.4, 27.9, 36.0, 45.2, 55.8, 64.9, 74.31], "reason": "You hit the ground" if fail else "",
				"next_goal": "" if fail else "Gold at 1:10.00. You need 4.31 s more.", "details": [{"label": "Rings hit", "value": "7 of 8"}, {"label": "Penalty time", "value": "5 s"}, {"label": "Course length", "value": "14.2 km"}]}
			_on_finished(StringName(Shot.args.get("pick", "ring_lagoon")), r)
