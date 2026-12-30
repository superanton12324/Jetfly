extends RefCounted
## Recognises aerobatic figures from how the jet turns, and draws how they should look.
const NAMES := {"roll": "Roll", "loop": "Loop", "immelmann": "Immelmann", "split_s": "Split-S"}
const HOW := {
	"roll": "Roll once all the way round, and keep the nose straight ahead",
	"loop": "Pull up and all the way round in a circle",
	"immelmann": "Pull up into a half loop, and roll level at the top",
	"split_s": "Roll onto your back, and pull down into a half loop",
}
# History, one entry each 1/20 second: turned pitch, turned roll (degrees), heading, height, level, highest, lowest
var _pitch := PackedFloat32Array()
var _roll := PackedFloat32Array()
var _head := PackedVector2Array()
var _alt := PackedFloat32Array()
var _level := PackedByteArray()
var _basis := Basis.IDENTITY
var _clock := 0.0
var _p := 0.0
var _r := 0.0

func reset(b: Basis) -> void:
	_pitch.clear(); _roll.clear(); _head.clear(); _alt.clear(); _level.clear()
	_basis = b; _p = 0.0; _r = 0.0; _clock = 0.0

## Adds the motion of this step. Returns true when there is a new entry to look at.
func add(dt: float, s: JetState) -> bool:
	var q := (s.basis * _basis.inverse()).orthonormalized().get_rotation_quaternion()
	if q.w < 0.0:
		q = -q
	var turn := Vector3(q.x, q.y, q.z) * 2.0
	_basis = s.basis
	_p += rad_to_deg(turn.dot(s.basis.x))
	_r += rad_to_deg(turn.dot(-s.basis.z))
	_clock += dt
	if _clock < 0.05:
		return false
	_clock -= 0.05
	var v := s.velocity.normalized()
	_pitch.append(_p); _roll.append(_r); _alt.append(s.position.y)
	_head.append(Vector2(v.x, v.z).normalized())
	_level.append(1 if absf(v.y) < 0.30 and s.basis.y.y > 0.88 else 0)
	if _pitch.size() > 1000:
		_pitch = _pitch.slice(200); _roll = _roll.slice(200); _head = _head.slice(200); _alt = _alt.slice(200); _level = _level.slice(200)
	return true

## Quality 0..1 of the figure if it ends right now, or -1.
func judge(kind: String) -> float:
	var n := _pitch.size() - 1
	if n < 20 or _level[n] == 0:
		return -1.0
	var best := -1.0
	var hi := -1e9; var lo := 1e9; var steep := 0
	for i in range(n, maxi(n - 900, 0), -1):
		hi = maxf(hi, _alt[i]); lo = minf(lo, _alt[i])
		if _level[i] == 0:
			steep += 1
			continue
		if steep < 12:
			continue
		var pitch := _pitch[n] - _pitch[i]; var roll := absf(_roll[n] - _roll[i])
		var side := rad_to_deg(absf(_head[n].angle_to(_head[i])))
		var up := _alt[n] - _alt[i]
		var q := -1.0
		match kind:
			"roll":
				if absf(roll - 360.0) < 45.0 and absf(pitch) < 75.0 and side < 40.0 and n - i < 300:
					q = 1.0 - 0.35 * side / 25.0 - 0.45 * absf(up) / 160.0 - 0.2 * absf(roll - 360.0) / 45.0
			"loop":
				if pitch > 315.0 and pitch < 410.0 and roll < 90.0 and side < 50.0 and hi - _alt[i] > 150.0:
					q = 1.0 - 0.35 * side / 30.0 - 0.4 * absf(up) / 350.0 - 0.25 * roll / 70.0
			"immelmann":
				if absf(pitch - 180.0) < 55.0 and absf(roll - 180.0) < 55.0 and side > 135.0 and up > 200.0:
					q = 1.0 - 0.5 * (180.0 - side) / 35.0 - 0.25 * absf(roll - 180.0) / 50.0 - 0.25 * (hi - _alt[n]) / 200.0
			"split_s":
				if absf(pitch - 180.0) < 55.0 and absf(roll - 180.0) < 55.0 and side > 135.0 and up < -200.0:
					q = 1.0 - 0.5 * (180.0 - side) / 35.0 - 0.25 * absf(roll - 180.0) / 50.0 - 0.25 * (hi - _alt[i]) / 200.0
		if q > -1.0:
			best = maxf(best, clampf(q, 0.25, 1.0))
	return best

## The ideal figure as poses, from the entry at the origin flying along -Z.
static func poses(kind: String, r := 620.0) -> Array[Transform3D]:
	var o: Array[Transform3D] = []
	var lead := 500.0
	for i in 10:
		o.append(Transform3D(Basis.IDENTITY, Vector3(0, 0, -lead * i / 10.0)))
	var at := Vector3(0, 0, -lead)
	match kind:
		"roll":
			for i in 61:
				var a := i / 60.0
				o.append(Transform3D(Basis(Vector3.FORWARD, a * TAU), at + Vector3(0, sin(a * PI) * 25.0, -1100.0 * a)))
		"loop", "immelmann":
			var part := TAU if kind == "loop" else PI
			var n := 80 if kind == "loop" else 40
			for i in n + 1:
				var a := part * i / n
				o.append(Transform3D(Basis(Vector3.RIGHT, a), at + Vector3(0, (1.0 - cos(a)) * r, -sin(a) * r)))
			if kind == "immelmann":
				var top := o[-1]
				for i in range(1, 31):
					var fwd := -top.basis.z
					o.append(Transform3D(top.basis.rotated(fwd, PI * i / 30.0), top.origin + fwd * 500.0 * i / 30.0))
		"split_s":
			for i in range(1, 31):
				o.append(Transform3D(Basis(Vector3.FORWARD, PI * i / 30.0), at + Vector3(0, 0, -500.0 * i / 30.0)))
			var from := o[-1]
			for i in range(1, 41):
				var a := PI * i / 40.0
				o.append(Transform3D(from.basis.rotated(Vector3.RIGHT, -a), from.origin + Vector3(0, -(1.0 - cos(a)) * r, -sin(a) * r)))
	var last := o[-1]
	for i in range(1, 11):
		o.append(Transform3D(last.basis, last.origin - last.basis.z * 50.0 * i))
	return o
