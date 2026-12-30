extends "res://ui/menu/screen.gd"
## Shown over the still picture when a challenge ends.
const W := 640.0
var glass: ColorRect
var medal := preload("res://ui/menu/medal_view.gd").new()
var again: Control
var next: Control
var home: Control
var c := {}
var r := {}
var _next_id: StringName

func build() -> void:
	glass = add_glass()
	glass.show_behind_parent = true
	add_child(medal)
	again = Item.make("Again", func(): menu.leave(Game.restart), "primary", 32)
	next = Item.make("Next", func(): menu.leave(func(): Game.start_challenge(_next_id)), "plain", 32)
	home = Item.make("Menu", func(): menu.leave(Game.to_menu, "back"), "plain", 32)
	for b in [again, next, home]:
		add_child(b)

func open() -> void:
	r = menu.result.r
	c = Catalog.find(menu.result.id)
	_next_id = &""
	var all := Catalog.all()
	var i := all.find(c)
	for k in range(1, all.size()):
		var n: StringName = all[(i + k) % all.size()].id
		if n != &"combat" and Progress.is_unlocked(n):
			_next_id = n
			break
	next.visible = _next_id != &"" and r.success and menu.result.id != &"combat"
	medal.visible = r.success
	first = again
	if r.success:
		medal.reveal(int(r.medal_rank))
	layout(size)
	queue_redraw()

func on_back() -> void:
	menu.leave(Game.to_menu, "back")

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, W, sz.y)
	put(medal, W - 72 - 190, 60, 210, 210)
	var x := float(S.MARGIN)
	for b: Control in [again, next, home]:
		if b.visible:
			put(b, x, sz.y - 148, 156, 62)
			x += 168

func _draw() -> void:
	if c.is_empty():
		return
	var x := float(S.MARGIN)
	var e := W - S.MARGIN
	S.vline(self, W, 0, size.y, S.LINE_STRONG)
	S.text(self, S.body(), Vector2(x, 104), c.title, 24, S.MUTED)
	if not r.success:
		S.text(self, S.display(), Vector2(x - 2, 176), "Not This Time", 76)
		S.text(self, S.body(), Vector2(x, 222), r.get("reason", ""), 24)
	else:
		S.text(self, S.display(), Vector2(x - 2, 172), Catalog.MEDAL_NAMES[r.medal], 64 if r.medal != "none" else 46)
		S.text(self, S.digits(), Vector2(x - 2, 252), Catalog.format_result(c, r.value), 60)
		var old: float = r.get("best", 0.0)
		if r.get("new_best", false):
			S.text(self, S.bold(), Vector2(x, 292), "New record" + (", was %s" % Catalog.format_result(c, old) if old > 0.0 else ""), 22, S.ACCENT)
		elif old > 0.0:
			S.text(self, S.body(), Vector2(x, 292), "Your best is %s" % Catalog.format_result(c, old), 22, S.MUTED)
	if r.get("next_goal", "") != "":
		S.text(self, S.body(), Vector2(x, 328), r.next_goal, S.T_BODY)
	_table(x, e, 356.0, size.y - 176.0)
	keys_line(self, x, size.y - 40, [["R", "Back", "Again"], ["Esc", "B", "Menu"]])

## What the challenge reports, then the split times in three columns, as many as there is room for.
func _table(x: float, e: float, y: float, bottom: float) -> void:
	for l: Dictionary in r.get("details", []):
		if y + 36.0 > bottom:
			return
		S.text(self, S.body(), Vector2(x, y + 25), String(l.get("label", "")), S.T_BODY, S.MUTED)
		S.text(self, S.digits(), Vector2(e, y + 25), str(l.get("value", "")), S.T_BODY, S.TEXT, 1)
		S.hline(self, x, e, y + 35)
		y += 36
	var s: Array = r.get("splits", [])
	if s.size() < 2:
		return
	y += 20
	var lines := mini(ceili(s.size() / 3.0), int((bottom - y) / 30.0))
	var col := (e - x - 48.0) / 3.0
	for i in mini(s.size(), lines * 3):
		@warning_ignore("integer_division")
		var p := Vector2(x + (i / lines) * (col + 24.0), y + (i % lines) * 30.0 + 21.0)
		S.text(self, S.body(), p, str(i + 1), S.T_SMALL, S.MUTED)
		S.text(self, S.digits(), p + Vector2(col, 0), S.time_text(s[i]), S.T_SMALL, S.TEXT, 1)
		S.hline(self, p.x, p.x + col, p.y + 8)
