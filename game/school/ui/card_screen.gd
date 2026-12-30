extends "res://ui/menu/screen.gd"
## Form 12: the grade after a lesson, over the still picture.
const Lessons := preload("res://school/lessons.gd")
const Emblem := preload("res://school/ui/emblem.gd")
const Save := preload("res://school/save.gd")
const W := 640.0
var glass: ColorRect
var medal := preload("res://ui/menu/medal_view.gd").new()
var again: Control
var next: Control
var home: Control
var c := {}
var r := {}
var _next_id: StringName
var _t := 0.0
var _talk := 0.0

func school() -> Node: return get_tree().get_first_node_in_group("school")

func build() -> void:
	glass = add_glass()
	glass.show_behind_parent = true
	add_child(medal)
	next = Item.make("Next Lesson", func() -> void: menu.leave(func() -> void: Game.start_challenge(_next_id)), "primary", 32)
	again = Item.make("Again", func() -> void: menu.leave(Game.restart), "plain", 32)
	home = Item.make("Menu", func() -> void: menu.leave(Game.to_menu, "back"), "plain", 32)
	for b: Control in [next, again, home]: add_child(b)

func open() -> void:
	r = menu.result.r
	c = Lessons.find(menu.result.id)
	var i := Lessons.index(menu.result.id)
	_next_id = Lessons.LIST[i + 1].id if i + 1 < Lessons.LIST.size() else &""
	next.visible = _next_id != &""
	first = next if next.visible and int(r.rank) > 0 else again
	medal.reveal(int(r.rank))
	layout(size)
	queue_redraw()

func on_back() -> void: menu.leave(Game.to_menu, "back")

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W, sz.y)
	put(medal, W - 72 - 180, 56, 190, 190)
	var x := float(S.MARGIN)
	for b: Control in [next, again, home]:
		if b.visible:
			var w := 210.0 if b == next else 136.0
			put(b, x, sz.y - 148, w, 62)
			x += w + 12.0

func _process(dt: float) -> void:
	if not visible: return
	_t += dt
	var now: Dictionary = school().radio.now if school() else {}
	_talk = move_toward(_talk, 0.0 if now.is_empty() else 1.0, dt * 8.0)
	queue_redraw()

func _draw() -> void:
	if c.is_empty(): return
	var x := float(S.MARGIN); var e := W - S.MARGIN
	S.vline(self, W, 0, size.y, S.LINE_STRONG)
	S.text(self, S.body(), Vector2(x, 104), "Form 12" if c.title == "Form 12" else "Form 12: %s" % c.title, 24, S.MUTED)
	S.text(self, S.display(), Vector2(x - 2, 172), ["Attended", "Bronze", "Silver", "Gold"][int(r.rank)], 64)
	S.text(self, S.digits(), Vector2(x - 2, 244), "%d" % r.score, 56)
	S.text(self, S.body(), Vector2(x + 14 + S.digits().get_string_size(str(r.score), HORIZONTAL_ALIGNMENT_LEFT, -1, 56).x, 244), "of 100", 22, S.MUTED)
	var y := 268.0
	for l: Dictionary in r.lines:
		S.text(self, S.body(), Vector2(x, y + 25), l.label, S.T_BODY, S.MUTED)
		S.text(self, S.digits(), Vector2(e, y + 25), l.value, S.T_BODY, S.TEXT, 1)
		S.hline(self, x, e, y + 35)
		y += 36.0
	S.text(self, S.bold(), Vector2(x, y + 28), "Did the pupil return?   Yes", S.T_BODY, S.ACCENT)
	if c.id == &"school_8" and int(r.rank) > 0:
		S.text(self, S.body(), Vector2(x, y + 58), "New paint: Prize Turnip. Logbook, page Hangar.", S.T_BODY)
	elif int(r.rank) == 0: S.text(self, S.body(), Vector2(x, y + 58), "Fly at least half of it yourself to pass.", S.T_BODY)
	elif int(r.rank) == 2 and int(r.score) >= 85: S.text(self, S.body(), Vector2(x, y + 58), "Gold needs a flight without a crash.", S.T_BODY)
	var now: Dictionary = school().radio.now if school() else {}
	if not now.is_empty() and Save.option("subtitles"):
		var at := Vector2(x, size.y - 232.0)
		Emblem.draw(self, at + Vector2(34, 18), 30.0, _talk, _t)
		var ty := at.y + 12.0
		for l in preload("res://school/hud.gd").fold(now.text, S.body(), S.T_BODY, e - x - 90): S.text(self, S.body(), Vector2(x + 84, ty), l, S.T_BODY); ty += 26.0
	keys_line(self, x, size.y - 40, [["R", "Back", "Again"], ["Esc", "B", "Menu"]])
