extends Node3D
## All guided missiles, ours and theirs, in fixed slots. combat.gd steps them and hears about hits.
const SLOTS := 10
const NEAR := 11.0                 # metres that count as a hit
const FLARE_REACH := 2600.0        # a flare fools missiles closer than this

class Missile extends RefCounted:
	var live := false
	var ours := false
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var age := 0.0
	var unit: RefCounted           # what we chase, null = nothing (or the player for theirs)
	var fooled := false
	var bait := Vector3.ZERO
	var closest := 1e9
	var node: Node3D
	var trail: VfxRibbon

var shots: Array[Missile] = []

func _init() -> void:
	var body := CylinderMesh.new(); body.top_radius = 0.10; body.bottom_radius = 0.11; body.height = 3.1; body.radial_segments = 12
	var fin := BoxMesh.new(); fin.size = Vector3(0.9, 0.03, 0.4)
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.82, 0.82, 0.80); white.roughness = 0.5
	var glow := SphereMesh.new(); glow.radius = 0.28; glow.height = 1.5; glow.radial_segments = 12; glow.rings = 6
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.75, 0.42); hot.emission_enabled = true
	hot.emission = Color(1.0, 0.62, 0.28); hot.emission_energy_multiplier = 9.0
	for i in SLOTS:
		var s := Missile.new()
		s.node = Node3D.new()
		s.node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		s.node.visible = false
		add_child(s.node)
		_part(s.node, body, white, Vector3.ZERO, Vector3(PI * 0.5, 0, 0))
		_part(s.node, fin, white, Vector3(0, 0, 1.2), Vector3.ZERO)
		_part(s.node, fin, white, Vector3(0, 0, 1.2), Vector3(0, 0, PI * 0.5))
		_part(s.node, glow, hot, Vector3(0, 0, 2.1), Vector3(PI * 0.5, 0, 0))
		s.trail = VfxRibbon.new(120, 13.0, {"albedo": Vector3(0.88, 0.88, 0.88), "opacity": 0.75, "life": 5.0, "width0": 0.35, "width1": 4.0})
		add_child(s.trail)
		shots.append(s)

static func _part(to: Node3D, mesh: Mesh, mat: Material, at: Vector3, turn: Vector3) -> void:
	var m := MeshInstance3D.new()
	m.mesh = mesh; m.material_override = mat; m.position = at; m.rotation = turn
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(m)

func launch(from: Vector3, v: Vector3, unit: RefCounted, ours: bool) -> Missile:
	for s in shots:
		if s.live or s.trail.visible:
			continue
		s.live = true; s.ours = ours; s.pos = from; s.vel = v; s.unit = unit
		s.age = 0.0; s.fooled = false; s.closest = 1e9
		s.trail.clear()
		s.node.visible = true
		return s
	return null

## Ours: quick, 30 g. Theirs: slow, 11 g, so that a hard turn or a flare shakes them off.
## hit.call(shot) when it reaches its target, lost.call(shot) when it strikes the ground or gives up.
func step(dt: float, me: Vector3, my_vel: Vector3, hit: Callable, lost: Callable) -> void:
	for s in shots:
		if not s.live:
			s.trail.cut(dt)
			continue
		s.age += dt
		var top := 760.0 if s.ours else 400.0
		var burn := 3.2 if s.ours else 7.0
		var v := s.vel.length()
		v = move_toward(v, top, dt * 240.0) if s.age < burn else maxf(v - dt * 38.0, 150.0)
		var way := s.vel.normalized()
		var goal := Vector3.ZERO; var goal_vel := Vector3.ZERO; var chase := true
		if s.fooled:
			s.bait += Vector3(0, -14.0, 0) * dt
			goal = s.bait
		elif s.ours:
			chase = s.unit != null and s.unit.life > 0
			if chase:
				goal = s.unit.pos; goal_vel = s.unit.vel
		else:
			goal = me; goal_vel = my_vel
		var a := s.pos
		if chase and s.age > 0.25:
			var to := goal - a
			var far := to.length()
			# Aim where the target will be, not where it is.
			var lead := (to + goal_vel * minf(far / v, 4.0)).normalized()
			var angle := way.angle_to(lead)
			if angle > 1.9 and far > 60.0:
				s.fooled = true; s.bait = a + way * 5000.0      # it has flown past and sees nothing more
			elif angle > 0.0005:
				var most := (30.0 if s.ours else 11.0) * 9.81 / v * dt
				way = way.slerp(lead, minf(most / angle, 1.0)).normalized()
		s.vel = way * v
		var b := a + s.vel * dt
		s.pos = b
		if chase and not s.fooled:
			var gap := Geometry3D.get_closest_point_to_segment(goal, a, b).distance_to(goal)
			s.closest = minf(s.closest, gap)
			if gap < NEAR + (s.unit.size * 0.5 if s.ours else 0.0):
				_end(s); hit.call(s)
				continue
		if s.age > (11.0 if s.ours else 13.0) or b.y < World.surface_at(b.x, b.z):
			_end(s); lost.call(s)
			continue
		s.node.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT), b)
		s.trail.push(b - way * 2.0, 1.0 if s.age < burn else 0.25, dt)

func _end(s: Missile) -> void:
	s.live = false
	s.node.visible = false

## Returns how many missiles fell for it.
func flare(at: Vector3) -> int:
	var n := 0
	for s in shots:
		if s.live and not s.ours and not s.fooled and s.pos.distance_to(at) < FLARE_REACH:
			s.fooled = true; s.bait = at
			n += 1
	return n

## The nearest missile that still follows the player, or null.
func threat(me: Vector3) -> Missile:
	var best: Missile = null; var near := 1e9
	for s in shots:
		if s.live and not s.ours and not s.fooled and s.pos.distance_to(me) < near:
			near = s.pos.distance_to(me); best = s
	return best

func chasing(u: RefCounted) -> bool:
	for s in shots:
		if s.live and s.ours and not s.fooled and s.unit == u:
			return true
	return false
