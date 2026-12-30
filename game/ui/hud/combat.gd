extends "res://ui/hud/symbols.gd"
## Combat: weapons and ammunition, target box and lock ring, way to the target, missile warning, wave and score.
## Everything comes from hud.combat = weapon_status() of the node in group "challenges".
const ROUND := Color(0.98, 0.42, 0.26)     # locked on

func _paint() -> void:
	st = hud.state
	var w: Dictionary = hud.combat
	var cam := get_viewport().get_camera_3d()
	if st == null or cam == null or w.is_empty() or st.crashed:
		return
	setup_camera(cam)
	set_clip(Vector4.ZERO)
	_score(w)
	_weapons(w)
	if String(w.get("target_name", "")) != "":
		_target(w)
	if w.get("threat", false):
		_threat(w.get("threat_dir", Vector3.ZERO))

func _score(w: Dictionary) -> void:
	var p := Vector2(minf(56.0, size.x * 0.04), 62.0 + hud.safe_top)
	if w.has("heading"):                     # combat school: the lesson, what is left, and how much the jet can still take
		label(p, String(w.heading).to_upper(), 34, S.TEXT, -1, S.display())
		label(p + Vector2(0, 32), String(w.left_text), 20, S.ACCENT, -1, S.bold())
		return
	label(p, "WAVE %d" % int(w.get("wave", 1)), 34, S.TEXT, -1, S.display())
	var n := int(w.get("enemies_left", 0))
	label(p + Vector2(0, 32), "%d %s left" % [n, "enemy" if n == 1 else "enemies"], 20, S.ACCENT, -1, S.bold())
	label(p + Vector2(0, 62), "SCORE  %d" % int(w.get("score", 0)), 21, S.TEXT, -1, S.bold())

## Four cells low in the middle. The chosen weapon has the bracket; missiles and bombs are drawn one by one.
func _weapons(w: Dictionary) -> void:
	var chosen := String(w.get("weapon", "")).to_lower()
	var y := size.y - 46.0
	var x := _half.x - 270.0
	for d: Array in [["GUN", "gun"], ["MISSILES", "missiles"], ["BOMBS", "bombs"], ["FLARES", "flares"]]:
		var n := int(w.get(d[1], 0))
		var on: bool = chosen != "" and (chosen.contains(d[1].trim_suffix("s")))
		var c := S.ACCENT if on else S.TEXT
		if n == 0:
			c = Color(c, 0.45)
		label(Vector2(x + 12, y - 22), d[0], 15, Color(c, c.a * (1.0 if on else 0.84)))
		label(Vector2(x + 12, y + 3), str(n), 23, c)
		if d[1] in ["missiles", "bombs"]:
			for i in mini(n, 10):
				var q := Vector2(x + 50 + i * (8 if n < 10 else 7), y + 2)
				line(q, q + Vector2(4, -13), c, 2.6 if d[1] == "bombs" else 1.6)
		if on:
			line(Vector2(x, y - 38), Vector2(x, y + 10), c, 2.0)
			line(Vector2(x, y - 38), Vector2(x + 9, y - 38), c, 2.0)
			line(Vector2(x, y + 10), Vector2(x + 9, y + 10), c, 2.0)
		x += 138.0

func _target(w: Dictionary) -> void:
	var locked: bool = w.get("locked", false)
	var c := ROUND if locked else S.ACCENT
	var text_ := "%s  %s" % [String(w.target_name).to_upper(), distance_text(float(w.get("target_dist", 0.0)))]
	var dir: Vector3 = w.get("target_pos", Vector3.ZERO) - _eye
	var p := project(dir)
	if p == Vector2.INF or not Rect2(Vector2(190, 90), size - Vector2(380, 220)).has_point(p):
		var v := _side(dir)
		p = _half + v * Vector2(minf(_half.x - 250.0, 520.0), _half.y - 175.0)
		var n := v.orthogonal()
		for k in 2:
			var o := p - v * 9.0 * k
			poly(PackedVector2Array([o - v * 9.0 + n * 12.0, o + v * 5.0, o - v * 9.0 - n * 12.0]), c, 2.4)
		label(p - v * 42.0 + Vector2(0, 6), text_, 17, c, 0)
		return
	var b := 19.0
	for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		line(p + e * b, p + Vector2(e.x * (b - 9.0), e.y * b), c, 2.0)
		line(p + e * b, p + Vector2(e.x * b, e.y * (b - 9.0)), c, 2.0)
	label(p + Vector2(0, b + 40.0), text_, 17, c, 0)
	var k := clampf(float(w.get("lock", 0.0)), 0.0, 1.0)
	if locked:
		var r := 34.0
		poly(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)]), c, 2.4, true)
		label(p + Vector2(0, -r - 10.0), "LOCKED", 19, c, 0, S.bold())
	elif k > 0.01:
		# The ring draws in towards the box and grows whole as the lock builds up.
		var r := lerpf(92.0, 32.0, k)
		ring(p, r, Color(c, 0.35), 1.4)
		var last := p + Vector2(0, -r)
		var n := maxi(int(40 * k), 1)
		for i in n:
			var q := p + Vector2(0, -r).rotated(TAU * k * (i + 1) / n)
			line(last, q, c, 2.4)
			last = q

## Direction on the screen towards something that may be outside the picture.
func _side(dir: Vector3) -> Vector2:
	var at := _inv * dir
	var v := Vector2(at.x, -at.y)
	return v.normalized() if v.length() > 0.01 else Vector2.DOWN

## threat_dir points from the jet to the missile. The clock position is seen from the pilot's seat, 12 = straight ahead.
func _threat(dir: Vector3) -> void:
	var c := S.DANGER
	if fmod(Time.get_ticks_msec() * 0.001, 0.4) > 0.27:
		c.a = 0.5
	var y := size.y * 0.30
	var half := S.bold().get_string_size("MISSILE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x * 0.5 + 16.0
	for e: float in [-1.0, 1.0]:
		var x := _half.x + e * half
		line(Vector2(x, y - 29), Vector2(x, y + 8), c, 2.6)
		line(Vector2(x, y - 29), Vector2(x - e * 10, y - 29), c, 2.6)
		line(Vector2(x, y + 8), Vector2(x - e * 10, y + 8), c, 2.6)
	label(Vector2(_half.x, y), "MISSILE", 34, c, 0, S.bold())
	if dir.length() < 0.01:
		return
	var near: Vector3 = hud.jet_basis().inverse() * dir
	var hour := posmod(roundi(atan2(near.x, -near.z) / TAU * 12.0), 12)
	label(Vector2(_half.x, y + 36), "%d O'CLOCK" % (12 if hour == 0 else hour), 20, Color(S.TEXT, 0.95), 0, S.bold())
	# Seen from above: ahead is up on the screen, so a missile from behind points down.
	var v := Vector2(near.x, near.z).normalized() if Vector2(near.x, near.z).length() > 0.01 else Vector2.DOWN
	var n := v.orthogonal()
	for i in 3:
		var o := _half + v * (150.0 + i * 15.0)
		var s := 15.0 + i * 5.0
		poly(PackedVector2Array([o + n * s - v * s * 0.5, o + v * s * 0.4, o - n * s - v * s * 0.5]), Color(c, c.a * (1.0 - i * 0.22)), 3.0)
