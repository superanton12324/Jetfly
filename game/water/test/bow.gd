extends Node
## Prints cameras from which the rainbow in the mist of a fall should be seen. tools/gd run res://water/test/bow.tscn
func _ready() -> void:
	var sky: GDScript = load("res://sky/sky.gd")
	for f: Array in [["A", Vector3(-11333, 8, -10117)], ["B", Vector3(-10377, 8, -11423)], ["C", Vector3(8499, 268, -10748)]]:
		for h: float in [9.0, 11.0, 13.0, 15.0, 16.0, 17.0]:
			var a: Vector3 = -sky.sun_at(h)
			var el := asin(a.y); var az := atan2(a.z, a.x); var p := deg_to_rad(-6.0)
			var c := (cos(deg_to_rad(42.0)) - sin(p) * sin(el)) / (cos(p) * cos(el))
			if absf(c) > 1.0: continue
			for s: float in [-1.0, 1.0]:
				var z := az + s * acos(c); var l := Vector3(cos(z) * cos(p), sin(p), sin(z) * cos(p)); var q: Vector3 = f[1] - l * 130.0
				print("%s%d%s %.0f,%.0f,%.0f %.0f,%.0f,%.0f %.0f 0   look %.0f %.0f" % [f[0], int(h), "a" if s < 0.0 else "b", q.x, q.y, q.z, f[1].x, f[1].y + 8.0, f[1].z, h, l.x * 100, l.z * 100])
	get_tree().quit()
