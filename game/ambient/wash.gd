extends Node3D
## What a very low pass leaves behind: dust and snow that hang in the air for a while, and leaves from the tree tops.
## vfx/jet_vfx.gd makes the short burst right behind the jet, water/wake.gd the spray.
const Trees := preload("res://vegetation/tree_query.gd")
const Blast := preload("res://vfx/explosion.gd")
var _dust: VfxPool; var _leaves: VfxPool
var _last := Vector3.INF; var _owed := 0.0; var _owed_tree := 0.0

func build() -> void:
	_dust = VfxPool.new(110, "puff", VfxPool.book("puff", {"has_motion": false})); _leaves = VfxPool.new(420, "flake")
	add_child(_dust); add_child(_leaves)
	Trees._nz(0.0, 0.0, 100.0)      # loads its noise now, not in the first low pass

func clear() -> void:
	_dust.clear(); _leaves.clear(); _last = Vector3.INF

func tick(dt: float, s: JetState) -> void:
	_dust.tick(dt); _leaves.tick(dt)
	if s == null or s.crashed or s.on_ground: _last = Vector3.INF; return
	var p := s.position; var step := p.distance_to(_last); var from := _last
	_last = p
	var speed := s.velocity.length()
	if step > 200.0 or dt <= 0.0 or s.agl > 60.0 or speed < 60.0: return
	var dir := s.velocity / speed; var side := Vector3(-dir.z, 0, dir.x)
	var low := smoothstep(48.0, 10.0, s.agl) * smoothstep(60.0, 150.0, speed)
	var b := World.biome_at(p.x, p.z)
	var loose := clampf(b[2] + b[3] * 0.8 + b[4] * 0.4 + b[6] * 0.5 + b[1] * smoothstep(1150.0, 1400.0, p.y), 0.0, 1.0)
	_owed = minf(_owed + step / 15.0 * loose, 6.0)
	while _owed > 1.0:
		_owed -= 1.0
		var q := from.lerp(p, randf()) - dir * 12.0 + side * randfn(0, 7.0)
		if low < 0.05 or World.water_level_at(q.x, q.z) > -900.0: continue
		q.y = World.height_at(q.x, q.z) + 1.5
		var c: Color = Blast.ground_tint(q); c.a = 0.42 * low * randf_range(0.6, 1.0)
		_dust.emit(q, dir * speed * randf_range(0.05, 0.16) + side * randfn(0, 5.0) + Vector3.UP * randf_range(1.5, 5.0), Vector2(7, randf_range(26, 44)), randf_range(6.0, 10.0), 0.8, c, Color(0.9, 0, 0.12, 0.7))
	if b[0] + b[7] + b[1] + b[6] < 0.3: return
	_owed_tree = minf(_owed_tree + step / 9.0, 3.0)
	while _owed_tree > 1.0:
		_owed_tree -= 1.0
		var q := from.lerp(p, randf()) + side * randfn(0, 6.0)
		var t := Trees.tree_in_cell(floori(q.x / 8.0), floori(q.z / 8.0))
		if t.is_empty() or t.kind < 2: continue
		var top: float = t.pos.y + float(Trees.HARD.get(t.kind, [6.0])[0]) * 2.0 * float(t.scale)
		if p.y - top > 22.0: continue
		var red := randf() < b[7]
		for i in 8:
			var c := Color(0.70, 0.29, 0.07).lerp(Color(0.80, 0.55, 0.15), randf()) if red else Color(0.30, 0.42, 0.12).lerp(Color(0.58, 0.64, 0.26), randf())
			c.a = 0.95
			_leaves.emit(Vector3(t.pos.x + randfn(0, 2.0), top - randf() * 2.5, t.pos.z + randfn(0, 2.0)), dir * speed * randf_range(0.08, 0.3) + side * randfn(0, 6.0) + Vector3.UP * randf_range(6, 20), Vector2(randf_range(0.4, 0.75), 0.0), randf_range(3.0, 6.0), 1.1, c, Color(-1.8, 0.65, 0, 0.8))
