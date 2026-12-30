extends Node
## Finds out what lights the hangar: switches one source off at a time and saves a picture of each.
func _ready() -> void:
	var m: Node = load("res://main/main.tscn").instantiate()
	add_child(m)
	await wait(4.0)
	await pic("d0")
	for h: float in [12.0, 22.5, 6.5, 17.0]:
		Settings.set_value("time_of_day", h, false)
		await wait(7.0)
		await pic("d%d" % roundi(h))
	Settings.set_value("weather", 3, false)
	await wait(8.0)
	await pic("d3")
	get_tree().quit()

func wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func pic(n: String) -> void:
	await wait(1.2)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("shots/ui_%s.png" % n)
