extends SceneTree
## Is the choice kept, and does a bad value fall back? Run with a HOME of its own (see playtest/play), never the player's:
##   HOME=$TMPDIR/x tools/gd script res://fleet/test/saved.gd
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var s: Node = root.get_node("Settings")
	var fleet: GDScript = load("res://fleet/fleet.gd")      # by path: the names of autoloads are not known yet when this file is read
	print("home ", OS.get_user_data_dir())
	print("before: ", s.get_value("aircraft"), " -> ", fleet.chosen())
	if OS.get_environment("SETTO") != "": s.set_value("aircraft", OS.get_environment("SETTO"))
	print("after: ", fleet.chosen(), ", combat ", fleet.allowed(&"combat", fleet.chosen()), ", ring_base ", fleet.allowed(&"ring_base", fleet.chosen()))
	quit()
