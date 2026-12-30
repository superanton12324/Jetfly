extends Node3D
## Fireworks for the endings: everything is given to the particle pool at once, with a delay for each burst, so there is nothing to compute later.
const COLOURS := [Color(9, 5.0, 1.2), Color(9, 1.6, 0.7), Color(1.2, 6.5, 2.2), Color(1.6, 3.6, 9.5), Color(7.5, 1.6, 7.0), Color(8, 7.4, 6.2)]
var sound := Callable()            # name, volume, pitch, delay
var _sparks := VfxPool.new(1800, "spark", {"stretch": 0.05, "gravity": 5.0})
var _smoke := VfxPool.new(60, "puff", VfxPool.book("puff"))

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for p: VfxPool in [_smoke, _sparks]: add_child(p)
	_sparks.material_override.render_priority = 2

func tick(dt: float) -> void:
	_sparks.tick(dt); _smoke.tick(dt)

func clear() -> void:
	_sparks.clear(); _smoke.clear()

## One flower in the sky. size: metres it grows to.
func burst(at: Vector3, size := 130.0, delay := 0.0, colour := -1) -> void:
	var c: Color = COLOURS[colour if colour >= 0 else randi() % COLOURS.size()]; var c2: Color = COLOURS[randi() % COLOURS.size()]
	var two := randf() < 0.45
	for i in 84:
		var y := 1.0 - 2.0 * (i + 0.5) / 84.0; var a := i * 2.39996; var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(a) * r, y, sin(a) * r)
		var inner := two and i % 3 == 0
		_sparks.emit(at, d * size * (0.62 if inner else 1.15) * randf_range(0.94, 1.06), Vector2(1.5, 0.5) * size / 130.0, randf_range(1.9, 2.7), 1.0, c2 if inner else c, Color(1, 0, 0, 0), delay)
	_smoke.emit(at, Vector3(2, 0, 1), Vector2(size * 0.25, size * 0.9), 5.0, 1.0, Color(0.5, 0.5, 0.52, 0.22), Color(0.3, 0, 0.1, 0.7), delay + 0.15)
	if sound.is_valid(): sound.call("explosion_far", randf_range(-9.0, -5.0), randf_range(1.5, 2.1), delay + 0.02)

## A rocket that climbs from the ground and opens. Returns when it opens.
func rocket(from: Vector3, high: float, size := 130.0, delay := 0.0, colour := -1) -> float:
	var up := 1.25; var lean := Vector3(randfn(0, 0.10), 1, randfn(0, 0.10)).normalized()
	for i in 14:
		var k := i / 14.0
		_sparks.emit(from + lean * high * k, lean * high / up * 0.55, Vector2(1.0, 0.3), 0.55, 2.0, Color(9, 6, 3), Color(1, 0, 0, 0), delay + up * k)
	if sound.is_valid(): sound.call("ab_ignite", -12.0, 1.9, delay)
	burst(from + lean * high, size, delay + up, colour)
	return delay + up

## The whole shop goes up. n rockets over sec seconds, from around one place.
func show_off(from: Vector3, n := 14, sec := 7.0, wide := 90.0, high := 330.0) -> void:
	for i in n:
		var o := Vector3(randfn(0, wide), 0, randfn(0, wide))
		rocket(from + o, high * randf_range(0.6, 1.25), randf_range(90.0, 170.0), sec * pow(i / float(n), 0.8), i % COLOURS.size())
