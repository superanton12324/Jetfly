extends Node
## Works out where everything stands and saves it: tools/gd run res://settlements/bake.tscn
func _ready() -> void:
	var t := Time.get_ticks_msec()
	var K = load("res://settlements/kit.gd").new()
	var P = load("res://settlements/placer.gd").new(K, World.land)
	var o: Dictionary = P.build()
	o.key = FileAccess.get_md5("res://world/maps/land.json") + FileAccess.get_md5("res://world/maps/height.bin")
	var f := FileAccess.open("res://settlements/baked.bin", FileAccess.WRITE)
	f.store_buffer(var_to_bytes(o))
	print("BAKED ms ", Time.get_ticks_msec() - t, " bytes ", f.get_length()); print(P.counts)
	get_tree().quit()
