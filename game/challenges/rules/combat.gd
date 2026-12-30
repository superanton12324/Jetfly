extends "res://challenges/rules/rule.gd"
## Waves of drones, interceptors and ground sites. Gun, heat-seeking missiles, bombs and flares.
## The HUD reads weapon_status(). Helpers: challenges/combat/ (unit.gd = one enemy, missiles.gd = guided missiles).
const Gun := preload("res://challenges/gun.gd")
const Unit := preload("res://challenges/combat/unit.gd")
const Missiles := preload("res://challenges/combat/missiles.gd")
const REARM := {"missiles": 11.0, "bombs": 9.0, "flares": 7.0}     # seconds for one more
const CONE := 0.24                 # half angle of the seeker, radians
const REACH := 5200.0
const LOCK_TIME := 1.1
const BLAST := 48.0
## [name, x, z of the middle, [kind, dx, dz], ...]
const WAVES: Array = [
	["Drones over the salt flat", 10500, 0, ["drone", -500, 300], ["drone", 700, -300], ["drone", 100, -1300]],
	["Convoy in Death Valley", 10400, -2300, ["truck", 0, 0], ["truck", 60, -130], ["truck", 130, -250], ["radar", -700, -900], ["drone", 300, 900]],
	["Raid on the Red Canyon", 9300, 8300, ["bunker", 0, 0], ["truck", 230, 160], ["launcher", -900, 500], ["interceptor", 700, -900]],
	["The valley strikes back", 10500, -1500, ["launcher", -500, 700], ["launcher", 700, -1300], ["radar", 100, -300], ["interceptor", -900, -900], ["interceptor", 1100, 700]],
	["Last stand in the Autumn Forests", 10300, -7500, ["interceptor", -1200, 0], ["interceptor", 1200, 0], ["interceptor", 0, -1500], ["launcher", -900, 900], ["launcher", 1000, 800], ["bunker", 100, 700]],
]

var craft := Fleet.current()       # the aircraft: what it carries and what it can take
var full := {"missiles": craft.missiles, "bombs": craft.bombs, "flares": craft.flares, "gun": craft.rounds}
var gun: Node3D
var hits := 0                      # the sound module listens to this
var missiles: Node3D
var units: Array[RefCounted] = []
var wave := 0
var left := 0
var hull := craft.hits
var kills := 0
var weapon := 0                    # 0 = missiles, 1 = bombs
var stock := {"missiles": craft.missiles, "bombs": craft.bombs, "flares": craft.flares}
var rounds := float(craft.rounds)
var target: RefCounted
var lock := 0.0
var locked := false
var fire := false                  # tests press these
var _pad_was := Vector2i.ONE       # shoulder buttons in the last step
var _status := {}
var _wave_time := 0.0
var _pause := 2.0                  # until the next wave
var _tick := 0
var _owed := 0.0
var _station := 0
var _due := {"missiles": 0.0, "bombs": 0.0, "flares": 0.0}
var _bombs: Array[Dictionary] = []
var _flares: Array[Dictionary] = []
var _smoke: VfxPool
var _hits: Array[Node] = []
var _next_hit := 0
var _blasts: Array[Node] = []
var _next_blast := 0
var _pip: MeshInstance3D
var _beep := 0.0
var _sound: Node
var _me: JetState

func prepare() -> void:
	with_guide = false
	start = Transform3D(Basis(), Vector3(9800, World.surface_at(9800, 5200) + 520.0, 5200))
	start_speed = c.speed
	gun = Gun.new()
	g.stage.add_child(gun)
	missiles = Missiles.new()
	g.stage.add_child(missiles)
	_smoke = VfxPool.new(120, "puff", VfxPool.book("puff"))
	g.stage.add_child(_smoke)
	for i in 6:
		_hits.append(_effect("res://vfx/target_hit.tscn"))
	for i in 4:
		_blasts.append(_effect("res://vfx/explosion.tscn"))
	var body := CapsuleMesh.new(); body.radius = 0.24; body.height = 2.3
	for i in 8:
		_bombs.append({"live": false, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "node": _shape(body, Unit.paint(Color(0.22, 0.24, 0.18)))})
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 12; ball.rings = 6
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color(1.0, 0.85, 0.6); hot.emission_enabled = true
	hot.emission = Color(1.0, 0.7, 0.4); hot.emission_energy_multiplier = 14.0
	for i in 12:
		_flares.append({"age": 99.0, "pos": Vector3.ZERO, "vel": Vector3.ZERO, "puff": 0.0, "node": _shape(ball, hot)})
	_pip = Gun.pip()
	g.stage.add_child(_pip)
	_sound = g.get_parent().get_node_or_null("Audio") if g.get_parent() else null
	g.show_time = false
	g.total = WAVES.size()
	g.objective = "Get ready"
	_status = {"weapon": "Missiles", "missiles": craft.missiles, "bombs": craft.bombs, "flares": craft.flares, "gun": craft.rounds, "lock": 0.0, "locked": false,
		"target_pos": Vector3.ZERO, "target_name": "", "target_dist": 0.0, "threat": false, "threat_dir": Vector3.ZERO,
		"wave": 1, "waves": WAVES.size(), "enemies_left": 0, "score": 0, "hull": 1.0}

func weapon_status() -> Dictionary:
	return _status

func _effect(path: String) -> Node3D:
	var n: Node3D = load(path).instantiate()
	n.auto_free = false
	g.stage.add_child(n)
	return n

func _shape(mesh: Mesh, mat: Material) -> Node3D:
	var root := Node3D.new()
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var m := MeshInstance3D.new()
	m.mesh = mesh; m.material_override = mat
	m.rotation.x = PI * 0.5
	root.add_child(m)
	root.visible = false
	g.stage.add_child(root)
	return root

func _play(n: String, db := 0.0, pitch := 1.0) -> void:
	if _sound and _sound.has_method("sfx"):
		_sound.sfx(n, db, pitch)

func _spark(p: Vector3, size: float) -> void:
	if g.stage.is_inside_tree():
		var n: Node3D = _hits[_next_hit]
		_next_hit = (_next_hit + 1) % _hits.size()
		n.global_position = p
		n.play(size)

func _blast(p: Vector3, v := Vector3.ZERO) -> void:
	if g.stage.is_inside_tree():
		var n: Node3D = _blasts[_next_blast]
		_next_blast = (_next_blast + 1) % _blasts.size()
		n.explode(p, World.water_level_at(p.x, p.z) > World.NO_WATER, v)
	_play("explosion_near" if _me and p.distance_to(_me.position) < 700.0 else "explosion_far", -4.0, randf_range(0.92, 1.08))

# ---- waves

func _next_wave() -> void:
	var w: Array = WAVES[wave]
	wave += 1
	for u in units:
		u.node.queue_free()
	units.clear()
	for e: Array in w.slice(3):
		var x: float = w[1] + e[1]; var z: float = w[2] + e[2]
		var u := Unit.new()
		var air: bool = Unit.KINDS[e[0]].air
		var p := Vector3(x, World.surface_at(x, z) + 550.0 + 90.0 * units.size(), z) if air else _spot(Vector2(x, z)) + Vector3.UP * 2.5
		u.setup(e[0], p, g.stage)
		u.phase = units.size() * 1.7
		u.wait = 7.0 + units.size() * 3.0
		units.append(u)
	left = units.size()
	_wave_time = 0.0
	g.progress = wave - 1
	g.say("Wave %d of %d: %s" % [wave, WAVES.size(), w[0]], 4.0)
	_words()

func _words() -> void:
	g.objective = "Wave %d of %d, %d enem%s left" % [wave, WAVES.size(), left, "y" if left == 1 else "ies"]

## Flattest dry place near the wish.
func _spot(w: Vector2) -> Vector3:
	return preload("res://challenges/rules/targets.gd").place(w)

func hurt(u: RefCounted, damage: int) -> void:
	if u.life <= 0:
		return
	hits += 1
	u.life -= damage
	if u.life > 0:
		return
	u.node.visible = false
	left -= 1; kills += 1
	g.score += u.points
	if u == target:
		target = null; lock = 0.0; locked = false
	_blast(u.pos, u.vel)
	g.say("%s destroyed   +%d" % [u.name, u.points], 1.8)
	_words()
	if left == 0: _cleared()

func _cleared() -> void:
	var bonus := maxi(300 - int(_wave_time), 50) + roundi(150.0 * hull / craft.hits)      # the same for every aircraft, however tough
	g.score += bonus
	g.split(wave - 1, WAVES.size())
	g.progress = wave
	_pause = 5.0
	if wave < WAVES.size():
		hull = mini(hull + 1, craft.hits)
		g.say("Wave %d cleared   +%d" % [wave, bonus], 3.5)
		g.objective = "Next wave on its way"

func details() -> Array:
	return [{"label": "Waves cleared", "value": "%d of %d" % [wave if left == 0 else maxi(wave - 1, 0), WAVES.size()]},
		{"label": "Enemies destroyed", "value": str(kills)}, {"label": "Hits taken", "value": str(craft.hits - hull)}]

# ---- the player's weapons

func shoot() -> bool:
	if weapon == 1:
		return _drop_bomb()
	if stock.missiles < 1:
		g.say("No missiles, next one in %d s" % ceili(_rearm_time("missiles") - _due.missiles), 1.2)
	elif not locked or target == null:
		g.say("No lock yet, keep the target in front of you", 1.2)
	else:
		var from: Vector3 = _me.position + _me.basis * craft.stations[_station % craft.stations.size()]
		if missiles.launch(from, _me.velocity - _me.basis.y * 6.0 - _me.basis.z * 25.0, target, true):
			_station = (_station + 1) % craft.stations.size()
			stock.missiles -= 1
			_play("ab_ignite", -2.0, 1.5)
			return true
	return false

func _drop_bomb() -> bool:
	if stock.bombs < 1:
		g.say("No bombs, next one in %d s" % ceili(_rearm_time("bombs") - _due.bombs), 1.2)
		return false
	for b in _bombs:
		if not b.live:
			b.live = true
			b.pos = _me.position + _me.basis * craft.stations[craft.stations.size() - 2 + _station % 2]
			b.vel = _me.velocity - _me.basis.y * 4.0
			b.node.visible = true
			_station = (_station + 1) % craft.stations.size()
			stock.bombs -= 1
			_play("clunk_small", -2.0)
			return true
	return false

func next_weapon() -> void:
	weapon = 1 - weapon
	g.say("Missiles" if weapon == 0 else "Bombs", 1.0)

func drop_flares() -> int:
	if stock.flares < 1:
		g.say("No flares", 1.0)
		return 0
	stock.flares -= 1
	var n := 0
	for f in _flares:
		if f.age > 4.0 and n < 4:
			f.age = 0.0; f.pos = _me.position + _me.basis * Vector3(0, -0.8, 5.0)
			f.vel = _me.velocity * 0.75 + _me.basis * Vector3((n - 1.5) * 16.0, -12.0 - 5.0 * absf(n - 1.5), 6.0)
			f.node.visible = true
			n += 1
	_play("hydraulics", -8.0, 1.6)
	var fooled: int = missiles.flare(_me.position - _me.velocity.normalized() * 60.0)
	if fooled > 0:
		g.say("Missile decoyed", 1.6)
	return fooled

func _keys() -> void:
	if g.manual:
		return
	if Input.is_action_just_pressed("missile"): shoot()
	# Most gamepads have no paddles: with weapons on board the shoulder buttons do their work
	var pad := Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER); var pad2 := Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	if Input.is_action_just_pressed("weapon_next") or pad and not _pad_was.x: next_weapon()
	if Input.is_action_just_pressed("flare") or pad2 and not _pad_was.y: drop_flares()
	_pad_was = Vector2i(int(pad), int(pad2))

func _missile_hit(s: RefCounted) -> void:
	if s.ours:
		hurt(s.unit, 6)
		return
	_spark(s.pos, 3.0)
	_play("explosion_near", -2.0)
	hull -= 1
	if "camera_rig" in Game.jet and Game.jet.camera_rig:
		Game.jet.camera_rig.jolt(1.5)
	if hull <= 0:
		_shot_down()
	else:
		g.say("You are hit! %d more and you go down" % hull, 2.5)

func _shot_down() -> void:
	g.fail("You were shot down")
	if "model" in Game.jet and Game.jet.model.has_method("hit_something"):
		Game.jet.model.hit_something("missile")

func _missile_lost(s: RefCounted) -> void:
	_spark(s.pos, 1.5)

func _gun_hit(a: Vector3, b: Vector3) -> bool:
	for u in units:
		if u.life > 0 and absf(a.x - u.pos.x) < 90.0 and absf(a.z - u.pos.z) < 90.0 \
				and Geometry3D.get_closest_point_to_segment(u.pos, a, b).distance_to(u.pos) < u.size:
			_spark(u.pos, 1.0)
			hurt(u, craft.gun_damage)
			return true
	return false

func _gun_ground(p: Vector3) -> void:
	if gun.shots % 5 == 0:
		_spark(p, 0.7)

func _seek(dt: float) -> void:
	if _tick % 6 == 0:
		var best: RefCounted = null; var least := CONE
		var nose := -_me.basis.z
		for u in units:
			if u.life <= 0:
				continue
			var to: Vector3 = u.pos - _me.position
			var far := to.length()
			var angle := nose.angle_to(to)
			if u == target:
				angle *= 0.6                     # hold on to the one we have
			if far < REACH and angle < least and Course.hidden(_me.position, u.pos + Vector3.UP * 9.0) < 0.0:
				least = angle; best = u
		if best != target:
			target = best; lock = 0.0
	lock = clampf(lock + dt / LOCK_TIME, 0.0, 1.0) if target else 0.0
	locked = lock >= 1.0
	_beep -= dt
	if target and weapon == 0 and _beep <= 0.0:
		_beep = 0.11 if locked else lerpf(0.5, 0.2, lock)
		_play("lock_tick", -11.0, 1.35 if locked else 1.0)

## Aircraft that carry more also get the next one sooner.
func _rearm_time(k: String) -> float:
	return REARM[k] * clampf(6.0 / full[k], 0.6, 2.0) if k != "flares" else REARM[k]

func _rearm(dt: float) -> void:
	var home := _me.on_ground and _me.airspeed < 60.0
	for k: String in REARM:
		if stock[k] >= full[k]:
			_due[k] = 0.0
			continue
		_due[k] += dt * (12.0 if home else 1.0)
		if _due[k] >= _rearm_time(k):
			_due[k] = 0.0
			stock[k] += 1
	if not gun.firing:
		rounds = minf(rounds + dt * (200.0 if home else 9.0), full.gun)
	if home and hull < craft.hits:
		hull = craft.hits
		g.say("Repaired, rearming", 2.5)

func _bomb_fell(_p: Vector3) -> void: pass

func _bombs_and_flares(dt: float) -> void:
	for b in _bombs:
		if not b.live:
			continue
		b.vel += Vector3(0, -9.81 * dt, 0)
		b.pos += b.vel * dt
		b.node.transform = Transform3D(Basis.looking_at(b.vel.normalized(), Vector3.UP if absf(b.vel.normalized().y) < 0.98 else Vector3.RIGHT), b.pos)
		if b.pos.y < World.surface_at(b.pos.x, b.pos.z):
			b.live = false
			b.node.visible = false
			_blast(b.pos)
			_bomb_fell(b.pos)
			for u in units:
				if u.life > 0 and u.pos.distance_to(b.pos) < BLAST:
					hurt(u, 12)
	for f in _flares:
		if f.age > 4.0:
			continue
		f.age += dt
		f.vel = f.vel * (1.0 - 0.7 * dt) + Vector3(0, -9.81 * dt, 0)
		f.pos += f.vel * dt
		f.node.position = f.pos
		f.node.visible = f.age < 3.2
		f.puff -= dt
		if f.puff <= 0.0 and f.age < 3.2 and _smoke.is_inside_tree():
			f.puff = 0.09
			_smoke.emit(f.pos, f.vel * 0.2, Vector2(0.8, 4.5), 2.6, 1.5, Color(0.86, 0.86, 0.86, 0.4), Color(0.5, 0, 0.1, 0.5))
	_smoke.tick(dt)

# ---- the enemies

func _fly(u: RefCounted, dt: float) -> void:
	u.phase += dt
	var me := _me.position
	var to_me: Vector3 = me - u.pos
	var way: Vector3 = u.vel.normalized()
	var goal: Vector3 = u.home + Vector3(cos(u.phase * 0.09) * 1500.0, sin(u.phase * 0.13) * 120.0, sin(u.phase * 0.09) * 1500.0) - u.pos
	var pull: float = 1.8
	if u.kind == "interceptor" and to_me.length() < 7000.0:
		goal = to_me - _me.velocity.normalized() * 700.0      # tries to get behind us
		pull = 3.2
	if u.chased:
		# Break across the missile's path, up and down in turn.
		var side := way.cross(Vector3.UP).normalized() * (1.0 if sin(u.home.x) > 0.0 else -1.0)
		goal = side + Vector3.UP * 0.5 * sin(u.phase * 1.4) + way * 0.2
		pull = u.pull
	_steer(u, goal, pull, dt)

## Turns one aircraft towards goal with at most pull g, keeps it off the ground and moves it.
func _steer(u: RefCounted, goal: Vector3, pull: float, dt: float) -> void:
	var way: Vector3 = u.vel.normalized()
	goal = goal.normalized()
	# Stay clear of the ground, looking four seconds ahead.
	var ahead: Vector3 = u.pos + u.vel * 4.0
	var floor_ := maxf(World.surface_at(ahead.x, ahead.z), World.surface_at(u.pos.x, u.pos.z)) + 170.0
	if minf(u.pos.y, ahead.y) < floor_:
		goal = (goal * Vector3(1, 0, 1) + Vector3.UP * 0.9).normalized(); pull = maxf(pull, 5.0)
	goal.y = clampf(goal.y, -0.5, 0.75)
	var angle := way.angle_to(goal)
	if angle > 0.001 and angle < 3.1:
		var most: float = pull * 9.81 / u.speed * dt
		var turned := way.slerp(goal.normalized(), minf(most / angle, 1.0)).normalized()
		var right := way.cross(Vector3.UP).normalized()
		u.bank = lerpf(u.bank, clampf((turned - way).dot(right) / dt * u.speed / 9.81 * 0.5, -1.35, 1.35), minf(dt * 3.0, 1.0))
		way = turned
	elif angle >= 3.1:
		way = way.rotated(Vector3.UP, 0.02)
	u.vel = way * u.speed
	u.pos += u.vel * dt
	u.place()

func _shoot_back(u: RefCounted, dt: float) -> void:
	u.wait -= dt
	if u.wait > 0.0 or not u.kind in ["interceptor", "launcher"]:
		return
	u.wait = 1.0
	var flying := 0
	for s in missiles.shots:
		flying += int(s.live and not s.ours)
	var to: Vector3 = _me.position - u.pos
	if flying > wave / 3 or to.length() < 900.0 or to.length() > 5500.0 or _me.agl < 45.0 or _me.on_ground:
		return
	var from: Vector3 = u.pos + Vector3.UP * (4.0 if not u.air else -1.5)
	if u.air and u.vel.angle_to(to) > 0.5 or Course.hidden(from + Vector3.UP * 8.0, _me.position) > 0.0:
		return
	var v: Vector3 = u.vel + u.vel.normalized() * 40.0 if u.air else (to.normalized() + Vector3.UP * 0.7).normalized() * 90.0
	if missiles.launch(from, v, u, false):
		u.wait = 15.0 - wave
		g.say("Missile launch! Flares or a hard turn", 2.0)
		_play("warn_turn" if _sound == null else "beep", -4.0, 1.5)

func tick(dt: float, s: JetState, _from: Vector3) -> void:
	_me = s
	_tick += 1
	_wave_time += dt
	if left == 0:
		_pause -= dt
		if _pause <= 0.0:
			if wave >= WAVES.size():
				g.finish(g.score, details())
				return
			_next_wave()
	_fight(dt, s)

func _going() -> bool: return g.phase == g.RUN

## One step of everything that flies, shoots or falls.
func _fight(dt: float, s: JetState) -> void:
	_keys()
	_seek(dt)
	_rearm(dt)
	for u in units:
		if u.life <= 0:
			continue
		if u.air:
			if _tick % 12 == 0:
				u.chased = missiles.chasing(u)
			_fly(u, dt)
		elif u.turning:
			u.turning.rotate_y(dt * 1.5)
		_shoot_back(u, dt)
	missiles.step(dt, s.position, s.velocity, _missile_hit, _missile_lost)
	if not _going():
		return
	_bombs_and_flares(dt)
	_owed += dt
	if _tick % 2 == 0:
		var want: bool = (fire or (not g.manual and Input.is_action_pressed("fire"))) and rounds >= 1.0
		var before: int = gun.shots
		gun.step(_owed, s, want, _gun_hit, _gun_ground)
		rounds -= gun.shots - before
		_owed = 0.0
	if _tick % 4 == 0:
		_aim()
	_tell()

## The marker shows where bombs or rounds go. Against aircraft it allows for their speed: lay it on the target and fire.
func _aim() -> void:
	g.has_aim = false
	if weapon == 1:
		var p := _me.position; var v := _me.velocity - _me.basis.y * 4.0
		for i in 80:
			var q := p + v * 0.25 + Vector3(0, -0.3066, 0)
			v.y -= 2.4525
			var ground := World.surface_at(q.x, q.z)
			if q.y < ground:
				g.aim_point = p.lerp(q, clampf((p.y - ground) / maxf(p.y - q.y, 0.01), 0.0, 1.0))
				g.has_aim = p.distance_to(_me.position) < 7000.0
				return
			p = q
	elif target and target.air and target.pos.distance_to(_me.position) < 1800.0:
		var t: float = target.pos.distance_to(_me.position) / 1200.0
		g.aim_point = Gun.muzzle(_me) + (_me.velocity - _me.basis.z * Gun.MUZZLE - target.vel) * t + Vector3(0, -4.905 * t * t, 0)
		g.has_aim = true
	else:
		gun.predict(_me)
		g.has_aim = gun.has_aim and gun.aim_point.distance_to(_me.position) < 3000.0
		g.aim_point = gun.aim_point

func _tell() -> void:
	var near: RefCounted = target
	if near == null:
		var least := 1e9
		for u in units:
			var d: float = u.pos.distance_to(_me.position)
			if u.life > 0 and d < least:
				least = d; near = u
	g.has_next = near != null
	var st := _status
	if near:
		g.next_point = near.pos
	st.target_pos = target.pos if target else Vector3.ZERO
	st.target_name = target.name if target else ""
	st.target_dist = target.pos.distance_to(_me.position) if target else 0.0
	st.weapon = "Missiles" if weapon == 0 else "Bombs"
	st.missiles = stock.missiles; st.bombs = stock.bombs; st.flares = stock.flares; st.gun = int(rounds)
	st.lock = lock; st.locked = locked
	var m: RefCounted = missiles.threat(_me.position)
	st.threat = m != null
	st.threat_dir = (m.pos - _me.position).normalized() if m else Vector3.ZERO
	st.wave = maxi(wave, 1); st.enemies_left = left; st.score = g.score; st.hull = float(hull) / craft.hits

func frame(_dt: float) -> void:
	gun.draw()
	_pip.visible = g.has_aim and _going()
	if _pip.visible:
		_pip.position = g.aim_point
