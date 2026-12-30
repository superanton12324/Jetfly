extends SceneTree
## Finds all places again on the current maps and writes placement.json and places.json:
##   tools/gd script res://landmarks/bake.gd
func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var t := Time.get_ticks_msec()
	var s: GDScript = load("res://landmarks/placer.gd")
	if s == null or not s.can_instantiate():
		quit(1); return
	var p = s.new()
	p.W = root.get_node("World")
	p.run()
	for id in p.order:
		var e: Dictionary = p.sites[id]
		print("%-16s %-20s %6d %5d %6d  r%-4d %s" % [id, e.name, e.pos[0], e.pos[1], e.pos[2], e.radius,
			"rough %.1f " % e.rough if e.has("rough") else ("len %d clear %d" % [e.length, e.deck - e.floor] if e.has("length") else ("fit %.1f %s" % [e.fit, e.gap] if e.has("fit") else ""))])
	print("bake ms ", Time.get_ticks_msec() - t)
	quit()
