extends "res://ui/menu/screen.gd"
var glass: ColorRect
var items: Array[Control] = []
var about: Label

func build() -> void:
	title = "Pause"
	glass = add_glass()
	glass.show_behind_parent = true
	about = add_text(S.T_BODY + 1)
	for d: Array in [["Resume", menu.resume], ["Restart", func(): menu.leave(Game.restart)], ["Aircraft", menu.go.bind("aircraft")], ["Logbook", menu.go.bind("logbook")], ["Settings", menu.go.bind("settings")],
			["Controls", menu.go.bind("controls")], ["Main Menu", func(): menu.leave(Game.to_menu, "back")]]:
		var i := Item.make(d[0], d[1], "menu", 38)
		items.append(i)
		add_child(i)

func open() -> void:
	first = items[0]
	items[2].visible = Game.mode == Game.Mode.FREE_ROAM      # only there may it change on the way
	layout(size)
	if Game.mode == Game.Mode.CHALLENGE:
		var c := Catalog.find(Game.challenge_id)
		if not c.is_empty():
			about.text = "%s\n%s     %s     %s" % [c.title, Catalog.medal_line(c, "gold"), Catalog.medal_line(c, "silver"), Catalog.medal_line(c, "bronze")]
		else: about.text = "Flight School\n%s" % preload("res://school/lessons.gd").find(Game.challenge_id).get("title", "")
	else:
		about.text = "Free Roam, %s\n%s" % [Game.SPAWNS[Game.spawn].name, Game.jet.craft.name if Game.jet else ""]

func on_back() -> void:
	menu.resume()

func layout(sz: Vector2) -> void:
	put(glass, 0, 0, 520, sz.y)
	put(about, S.MARGIN, 172, 390, 90)
	var y := sz.y * 0.5 - 110
	for i in items:
		if not i.visible: continue
		put(i, S.MARGIN, y, 380, 62)
		y += 62

func _draw() -> void:
	S.text(self, S.display(), Vector2(S.MARGIN - 2, 136), title, 84)
	S.vline(self, 520, 0, size.y, S.LINE_STRONG)
	keys_line(self, S.MARGIN, size.y - 60, [["Esc", "B", "Resume"], ["R", "Back", "Restart"]])
