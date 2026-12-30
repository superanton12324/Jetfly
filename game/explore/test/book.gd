extends "res://ui/menu/test/tour.gd"
## Opens the logbook from the main menu and from pause with real key and gamepad events, and saves pictures.
##   tools/gd run res://explore/test/book.tscn -- --shot=x --wait=100000 --quit=110 --mode=menu --explore=fill --tour=book,paused --name=x
var bad := 0

func check(what: String, ok: bool) -> void:
	print("CHECK ", "ok   " if ok else "FAIL ", what)
	if not ok: bad += 1

func book_page() -> Control: return menu._screens.get("logbook")

func book() -> void:
	await key(KEY_DOWN, 3)
	await key(KEY_ENTER)
	check("opens from the main menu", menu.stack.back() == "logbook")
	await pic("letters", 2.5)
	check("a row has the focus", get_viewport().gui_get_focus_owner() == book_page().cur)
	await key(KEY_DOWN, 13)
	await pic("hint", 1.0)
	await key(KEY_E)
	check("E turns the page", book_page().tabs.index == 1)
	await pic("stunts", 0.8)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	check("RB turns the page", book_page().tabs.index == 2)
	await pic("sightings", 0.6)
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await key(KEY_DOWN, 1)
	var id: StringName = book_page().cur.id
	await pad(JOY_BUTTON_A)
	check("A chooses the paint %s" % id, ExploreSave.choice("livery") == (id if ExploreSave.owns(id) else &"livery_standard"))
	await pic("hangar", 4.0)
	await key(KEY_DOWN, 1); await key(KEY_ENTER)
	await pic("hangar2", 4.0)
	await pad(JOY_BUTTON_B)
	check("B goes back", menu.stack.back() == "main")

func paused() -> void:
	Game.start_free_roam(&"air")
	await wait(3.0)
	await key(KEY_ESCAPE)
	await pic("pause", 0.8)
	var it: Array = menu._screens.pause.items
	await key(KEY_UP); print("Up from Resume with the logbook: ", it.find(get_viewport().gui_get_focus_owner()))
	it[0].grab_focus(); it[2].visible = false
	await key(KEY_UP); print("Up from Resume without it: ", it.find(get_viewport().gui_get_focus_owner()))
	it[2].visible = true; it[0].grab_focus()
	await key(KEY_DOWN, 2); await key(KEY_ENTER)
	check("opens from pause", menu.stack.back() == "logbook" and get_tree().paused)
	await pic("in_pause", 1.0)
	await key(KEY_ESCAPE)
	check("back to pause", menu.stack.back() == "pause")
	await key(KEY_ESCAPE)
	check("flies on", not get_tree().paused)
	await pic("on", 1.5)
	print("BOOK %s" % ("ALL OK" if bad == 0 else "%d FAILED" % bad))
