extends "res://ui/menu/map_view.gd"
## The whole world with a stamp on every place already found.
var pick: StringName

func _draw() -> void:
	for id in ExploreSave.found_ids():
		var p := ExploreCatalog.site(id); var c := to_px(p.x, p.z); var on := id == pick
		var r := 8.0 if on else 5.0
		var d := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(d, S.ACCENT if on else S.TEXT)
		draw_polyline(d + PackedVector2Array([d[0]]), S.INK, 1.6, true)
		if on: draw_arc(c, 15.0, 0, TAU, 40, S.ACCENT, 2.0, true)
	S.corners(self, Rect2(Vector2.ZERO, size), 16.0, S.TEXT, 2.0)
