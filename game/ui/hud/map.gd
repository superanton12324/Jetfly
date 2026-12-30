extends Node2D
## Round mini-map, turned with the heading. The picture is the menu's baked map of the whole world.
const S := preload("res://ui/shared/style.gd")
const BAKE := "res://ui/menu/map_bake.gd"
const PLACES := "res://landmarks/places.json"
const RANGE := 6000.0

var hud: Node
var _tex: Texture2D
var _places := PackedVector2Array()
var _ring := PackedVector2Array()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in 72:
		_ring.append(Vector2.from_angle(TAU * i / 72.0))
	_load_places()
	if ResourceLoader.exists(BAKE):
		_tex = await load(BAKE).get_map(self)

func _load_places() -> void:
	if not FileAccess.file_exists(PLACES):
		return
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLACES))
	if j is Dictionary:
		j = j.get("places", j.values())
	if not j is Array:
		return
	for p in j:
		if not p is Dictionary:
			continue
		var at: Variant = p.get("pos", p.get("position", p.get("center")))
		if at is Array and at.size() >= 2:
			_places.append(Vector2(at[0], at[at.size() - 1]))
		elif p.has("x") and p.has("z"):
			_places.append(Vector2(p.x, p.z))

func _process(_d: float) -> void:
	queue_redraw()

func _draw() -> void:
	var st: JetState = hud.state
	if st == null:
		return
	var size := get_viewport_rect().size
	var r: float = 68.0 if hud.cockpit else 88.0
	var mid := Vector2(minf(56.0, size.x * 0.04) + r, size.y - 36.0 - r)
	var here := Vector2(st.position.x, st.position.z)
	var turn := deg_to_rad(st.heading)
	var k := r / RANGE
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for v in _ring:
		pts.append(mid + v * r)
		uvs.append((here + (v * RANGE).rotated(turn)) / World.SIZE + Vector2(0.5, 0.5))
	if _tex:
		draw_colored_polygon(pts, Color(1, 1, 1, 0.9), uvs, _tex)
	else:
		draw_colored_polygon(pts, S.GLASS)
	draw_arc(mid, r + 1.5, 0, TAU, 96, Color(S.INK, 0.6), 3.0, true)
	draw_arc(mid, r, 0, TAU, 96, S.LINE_STRONG, 1.3, true)
	var to_map := func(w: Vector2) -> Vector2: return (w - here).rotated(-turn) * k
	for p in _places:
		var q: Vector2 = to_map.call(p)
		if q.length() < r - 5.0:
			draw_circle(mid + q, 2.4, S.TEXT, true, -1.0, true)
	for id in ExploreSave.found_ids():      # letters already found, see explore/
		var f: Vector2 = to_map.call(Vector2(ExploreCatalog.site(id).x, ExploreCatalog.site(id).z))
		if f.length() < r - 5.0: draw_circle(mid + f, 3.0, S.ACCENT, true, -1.0, true)
	# Base: a short runway mark that stays on the rim when far away.
	var b: Vector2 = to_map.call(Vector2.ZERO)
	var far := b.length() > r - 9.0
	b = b.limit_length(r - 9.0)
	var run := Vector2(0, -7).rotated(-turn)
	draw_line(mid + b - run, mid + b + run, S.INK, 5.5, true)
	draw_line(mid + b - run, mid + b + run, Color(S.TEXT, 0.7 if far else 1.0), 2.5, true)
	var c: Vector2 = to_map.call(Vector2(CityField.MID.x, CityField.MID.z))      # the airport of the city, only when it is near
	if c.length() < r - 9.0:
		run = Vector2(-7, 0).rotated(-turn)
		draw_line(mid + c - run, mid + c + run, S.INK, 5.5, true); draw_line(mid + c - run, mid + c + run, S.TEXT, 2.5, true)
	var info: Dictionary = hud.challenge
	if not info.is_empty() and info.has_next:
		var q: Vector2 = to_map.call(Vector2(info.next_point.x, info.next_point.z))
		q = mid + q.limit_length(r - 7.0)
		draw_arc(q, 5.5, 0, TAU, 24, S.INK, 4.5, true)
		draw_arc(q, 5.5, 0, TAU, 24, S.ACCENT, 2.0, true)
	var north := mid + Vector2(0, -r).rotated(-turn)
	draw_circle(north, 9.0, Color(S.INK, 0.85), true, -1.0, true)
	S.text(self, S.bold(), north + Vector2(0, 5), "N", 14, S.TEXT, 0)
	var jet := PackedVector2Array([Vector2(0, -9), Vector2(7, 7), Vector2(0, 4), Vector2(-7, 7)])
	var shape := Transform2D(0.0, mid) * jet
	draw_polyline(shape + PackedVector2Array([shape[0]]), S.INK, 3.0, true)
	draw_colored_polygon(shape, S.ACCENT)
