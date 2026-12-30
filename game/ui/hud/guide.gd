extends "res://ui/hud/symbols.gd"
## Aim circle of mouse flight and the way to the next point. Separate, so the cockpit glass does not cut them off.

func _paint() -> void:
	st = hud.state
	var cam := get_viewport().get_camera_3d()
	if st == null or cam == null or st.crashed:
		return
	setup_camera(cam)
	set_clip(Vector4.ZERO)
	_aim()
	_next_point()
	_pipper()

func _aim() -> void:
	var d: Vector3 = hud.aim
	if d == Vector3.ZERO:
		return
	var p := project(d)
	if p == Vector2.INF:
		return
	p = p.clamp(Vector2(30, 30), size - Vector2(30, 30))
	ring(p, 17.0, Color(S.TEXT, 0.95), 2.0)
	ring(p, 0.8, Color(S.TEXT, 0.95), 2.0)

## Diamond on the next point, or an arrow towards it when it is outside the picture.
func _next_point() -> void:
	var info: Dictionary = hud.challenge
	if info.is_empty() or not info.has_next or String(hud.combat.get("target_name", "")) != "":      # a target in the seeker has its own box
		return
	var dist: float = st.position.distance_to(info.next_point)
	var c := Color(S.ACCENT, 0.95)
	var dir: Vector3 = info.next_point - _eye
	var p := project(dir)
	if p != Vector2.INF and Rect2(Vector2(190, 110), size - Vector2(380, 230)).has_point(p):
		c.a *= smoothstep(150.0, 400.0, dist)
		poly(PackedVector2Array([p + Vector2(0, -9), p + Vector2(9, 0), p + Vector2(0, 9), p + Vector2(-9, 0)]), c, 1.8, true)
		label(p + Vector2(0, 30), distance_text(dist), 17, c, 0)
		return
	var at := _inv * dir
	var v := Vector2(at.x, -at.y)
	v = v.normalized() if v.length() > 0.01 else Vector2.DOWN
	p = _half + v * Vector2(minf(_half.x - 250.0, 520.0), _half.y - 175.0)
	var n := v.orthogonal()
	poly(PackedVector2Array([p + v * 15.0, p - v * 6.0 + n * 11.0, p - v * 1.0, p - v * 6.0 - n * 11.0]), c, 2.2, true)
	label(p - v * 36.0 + Vector2(0, 6), distance_text(dist), 17, c, 0)

## Where the gun would hit now.
func _pipper() -> void:
	var info: Dictionary = hud.challenge
	if info.is_empty() or not info.has_aim:
		return
	var p := project(info.aim_point - _eye)
	if p == Vector2.INF:
		return
	var c := Color(S.ACCENT, 0.95)
	ring(p, 13.0, c, 1.8)
	ring(p, 1.0, c, 2.0)
	for v: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		line(p + v * 13.0, p + v * 19.0, c, 1.8)
