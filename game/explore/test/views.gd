extends SceneTree
## Writes a view file for water/test/sheet.tscn from sites.json: one near and one far view of every place.
##   tools/gd script res://explore/test/views.gd -- --out=<file>
const V := {   # id: [side metres, height, hour, weather]
	"duck": [70, 34, 15, 0], "moon": [240, 150, 22.5, 0], "suitcases": [95, 45, 16, 0],
	"arrow": [170, 120, 15, 0], "hare": [330, 520, 14, 0], "scarecrows": [75, 32, 22.5, 0], "wrong_valley": [230, 330, 12, 0], "mailbox": [48, 26, 13, 0],
	"serpent": [75, 26, 15, 0], "upside_down": [52, 14, 14, 0], "port_patience": [95, 42, 16, 0], "tea_dial": [190, 130, 16.5, 0], "organ": [250, 80, 16, 0],
	"paper_plane": [62, 38, 15, 0], "lamp": [190, 110, 23, 0], "traffic_light": [62, 24, 15, 0], "breakfast": [62, 42, 15, 0], "smoke_rings": [900, 420, 17.5, 0],
	"lanterns": [240, 100, 22.5, 0], "kite": [95, 90, 15, 3], "last_stop": [105, 42, 22.5, 0]}
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	await process_frame
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://explore/sites.json"))
	s["smoke_rings"] = {"pos": [-11000.0, 1250.0, 11000.0], "yaw": 0.0}
	var out := "res://shots/explore_views.txt"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	var t := ""
	for id: String in V:
		var p: Array = s[id].pos; var v: Array = V[id]
		var yaw: float = s[id].get("yaw", 0.0) if id in ["organ", "upside_down"] else 0.6
		var f := Vector2(-sin(yaw), -cos(yaw))
		for k in 2:
			var m := 1.0 if k == 0 else 3.4
			var h: float = p[1] + v[1] * (1.0 if k == 0 else 2.4)
			t += "%s_%s %.1f,%.1f,%.1f %.1f,%.1f,%.1f %s %d fov=62\n" % [id, "near" if k == 0 else "far", p[0] + f.x * v[0] * m, h, p[2] + f.y * v[0] * m, p[0], p[1] + (8.0 if id != "smoke_rings" else 420.0), p[2], v[2], v[3]]
	var file := FileAccess.open(out, FileAccess.WRITE); file.store_string(t); file.close()
	print("views written")
	quit()
