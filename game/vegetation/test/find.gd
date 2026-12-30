extends Node
## Finds places worth a picture and prints them as view lines: tools/gd run res://vegetation/test/find.tscn [-- --at=x,z]
const T := preload("res://vegetation/tree_query.gd")
func _ready() -> void:
	if Shot.args.has("at"):
		var p: PackedStringArray = Shot.args.at.split(",")
		var x := float(p[0]); var z := float(p[1])
		print("AT ", T._ground(x, z), " water ", T._water(x, z), " tree ", T.tree_in_cell(floori(x / 8.0), floori(z / 8.0)))
	var found := {}
	var r := RandomNumberGenerator.new(); r.seed = 5
	for i in 60000:
		var x := r.randf_range(-15500, 15500); var z := r.randf_range(-15500, 15500)
		if T._keep_clear(x, z) or World.height_at(x, z) < 1.0: continue
		var g := T._ground(x, z)
		var k := ""
		if g.clear: continue
		if g.w[0] > 0.7 and g.tree < 0.1 and g.st0 < 0.1 and g.awet < 0.5 and g.big > -0.1 and g.town < 0.03:
			var f := T.field_at(x, z); var fh := T._hash(f[0] * 91.7, f[1] * 91.7)
			if f[2] < 30.0 or f[2] > 45.0 or g.road > 90.0 and i % 2 == 0: continue
			if fh.x > 0.62: k = "strips"
			else:
				var q: float = f[0]
				k = "barley" if q < 0.13 else ("wheat" if q < 0.30 else ("rape" if q < 0.37 else (("maize" if f[1] < 0.45 else ("sun" if f[1] < 0.58 else "beet")) if q < 0.48 else ("plough" if q < 0.68 else "pasture"))))
				if q > 0.68 and fposmod(f[1] * 91.0, 1.0) > (0.55 if g.town > 0.02 else 0.90): k = "orchard"
		elif g.w[0] > 0.5 and g.road < 9.0 and g.road_w > 2.2 and g.grove > 0.55 and g.tree < 0.2: k = "avenue"
		elif g.w[1] > 0.7 and g.h > 950.0 and g.h < 1250.0 and g.st0 < 0.9 and g.tree > 0.15: k = "treeline"
		elif g.w[5] > 0.7 and g.h > 560.0 and g.h < 680.0 and g.st0 < 0.7 and g.tree > 0.3: k = "fjordline"
		elif g.w[2] > 0.8 and g.h > 230.0 and g.st0 < 0.3: k = "joshua"
		elif g.w[2] > 0.8 and g.flow > 0.4: k = "wash"
		elif g.w[3] > 0.8 and g.clump > 0.8 and g.st0 < 0.3: k = "cactus"
		elif g.w[3] > 0.8 and g.stream < 10.0: k = "wadi"
		elif g.w[4] > 0.8 and g.h < 5.0 and g.st0 < 0.2 and g.clump > 0.6: k = "beach"
		elif g.w[6] > 0.8 and g.tree > 0.95 and g.h > 60.0 and g.st0 < 0.35: k = "emergent"
		elif g.w[7] > 0.8 and g.tree > 0.3 and g.tree < 0.7: k = "autedge"
		elif g.stream < 6.0 and g.w[0] > 0.7: k = "brook"
		elif g.gap > 0.8 and g.tree > 0.9: k = "gap"
		elif g.town > 0.15: k = "town"
		if k != "" and found.get(k, 0) < 3:
			found[k] = found.get(k, 0) + 1
			var a := r.randf() * TAU
			if k in ["treeline", "fjordline"]:
				# Seen from out in the air, on the downhill side.
				var dn := Vector2(World.height_at(x - 8, z) - World.height_at(x + 8, z), World.height_at(x, z - 8) - World.height_at(x, z + 8)).normalized() * 260.0
				print("%s%d %d,%d,%d %d,+0,%d 14 0" % [k, found[k], x + dn.x, g.h + 40.0, z + dn.y, x, z])
				continue
			print("%s%d %d,+22,%d %d,+0,%d 15 0" % [k, found[k], x - cos(a) * 60.0, z - sin(a) * 60.0, x + cos(a) * 60.0, z + sin(a) * 60.0])
	get_tree().quit()
