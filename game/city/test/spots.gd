extends SceneTree
func _initialize() -> void:
	var f := FileAccess.open_compressed("res://city/data/places.bin", FileAccess.READ, FileAccess.COMPRESSION_ZSTD); var o: Dictionary = bytes_to_var(f.get_buffer(f.get_length()))
	print(o.spots, "\nsteam ", o.steam.size(), " pads ", o.pads, " jets ", o.jets.size(), " ships ", o.ships)
	quit()
