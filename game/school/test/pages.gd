extends SceneTree
## The school page with keyboard only, then with a gamepad only, from the main menu into a lesson and back; and the two settings.
##   tools/gd script res://school/test/pages.gd -- --test --mode=menu --only=jet,challenges,hud,menu,audio,explore,school
var bad := 0
func _initialize() -> void: _go.call_deferred()
func check(ok: bool, what: String) -> void:
	if not ok: bad += 1
	print("  %s %s" % ["ok " if ok else "BAD", what])
func wait(sec: float) -> void: await create_timer(sec, true, false, true).timeout
func key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = k; e.keycode = k; e.pressed = down
		Input.parse_input_event(e); await process_frame
	await wait(0.35)
func pad(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e); await process_frame
	await wait(0.35)
func _go() -> void:
	await process_frame
	var Save: GDScript = load("res://school/save.gd")
	Save.use("user://test_school.cfg"); load("res://explore/save.gd").use("user://test_explore_school.cfg")
	var main: Node = load("res://main/main.tscn").instantiate(); root.add_child(main)
	await wait(1.0)
	var game := root.get_node("Game"); var menu: Node = main.nodes.menu; var g: Node = main.nodes.school
	var page := func() -> String: return menu.stack.back() if not menu.stack.is_empty() else ""
	var focus := func() -> Control: return root.gui_get_focus_owner()
	check(focus.call().text == "Flight School", "a new player starts on Flight School")
	await key(KEY_DOWN)
	check(focus.call().text == "Free Roam", "one key further is Free Roam, nothing is forced")
	await key(KEY_UP); await key(KEY_ENTER)
	check(page.call() == "school", "Enter opens the page")
	await key(KEY_DOWN); await key(KEY_DOWN)
	var s: Control = menu._screens.school
	check(s.pick == &"school_3", "down, down chooses lesson 3")
	await key(KEY_RIGHT)
	check(focus.call() == s.start, "right leads to Start")
	await key(KEY_UP)
	check(focus.call() == s.voice, "up from Start is the voice")
	var v: float = Save.option("voice")
	await key(KEY_LEFT)
	check(is_equal_approx(Save.option("voice"), v - 0.1), "left makes the voice quieter")
	await key(KEY_UP)
	check(focus.call() == s.subs, "up again is the subtitles")
	await key(KEY_ENTER)
	check(Save.option("subtitles") == false, "Enter turns the subtitles off")
	await key(KEY_ENTER); await key(KEY_DOWN); await key(KEY_DOWN)
	check(Save.option("subtitles") == true and focus.call() == s.start, "on again, and back at Start")
	await key(KEY_ENTER); await wait(1.2)
	check(g.phase == g.FLY and g.lesson.id == &"school_3", "Enter starts lesson 3")
	game.to_menu(); await wait(0.6); await key(KEY_ENTER)
	for i in 3: await key(KEY_UP)
	check(focus.call() == s.kind, "up from the first lesson is the choice of school")
	await key(KEY_RIGHT); await key(KEY_DOWN)
	check(s.pick == &"school_c1" and focus.call() == s.rows[&"school_c1"], "right, down: Combat School, lesson 1")
	await key(KEY_DOWN); await key(KEY_RIGHT); await key(KEY_ENTER); await wait(1.2)
	check(g.phase == g.FLY and g.lesson.id == &"school_c2" and g.range_ != null, "Enter starts combat lesson 2, with weapons")
	game.to_menu(); await wait(0.6)
	check(g.range_ == null, "the weapons are put away in the menu")
	check(focus.call().text == "Flight School", "the menu remembers the last choice of this session")
	load("res://ui/menu/widget.gd").pad_live = true
	await pad(JOY_BUTTON_A)
	check(page.call() == "school", "gamepad: A opens the page")
	await pad(JOY_BUTTON_DPAD_DOWN); await pad(JOY_BUTTON_A)
	check(focus.call() == s.start and s.pick == &"school_2", "gamepad: A on lesson 2 leads to Start")
	await pad(JOY_BUTTON_A); await wait(1.2)
	check(g.phase == g.FLY and g.lesson.id == &"school_2", "gamepad: A starts lesson 2")
	check(g.pad() and g.hud.keys() == ["D-pad right"], "the HUD shows the gamepad's button: %s" % [g.hud.keys()])
	await pad(JOY_BUTTON_START)
	check(paused and page.call() == "pause", "Start pauses")
	await pad(JOY_BUTTON_B)
	check(not paused and g.phase == g.FLY, "B goes on")
	g.coach.hands = 80.5; await wait(0.4)
	check(paused and page.call() == "pause", "nobody at the controls for 80 s: the pause page opens")
	await key(KEY_ESCAPE)
	check(not paused and g.phase == g.FLY, "Esc goes on")
	await key(KEY_C)
	check(g.hud.keys()[0] == "D", "a key press brings the keyboard's text back: %s" % [g.hud.keys()])
	print("PAGES problems=%d" % bad)
	quit(1 if bad else 0)
