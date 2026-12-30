extends "res://challenges/rules/combat.gd"
## The weapons of Combat for the combat school: same gun, missiles, bombs, flares and HUD, but the targets are Krogh's (foe.gd),
## his rockets have corks, and nothing is ever over: school.gd decides what comes next. Hosted by the challenges node, stepped by school.gd.
const Foe := preload("res://school/foe.gd")
const Fireworks := preload("res://school/fireworks.gd")
const REFILL := {"missiles": 5.0, "bombs": 4.0, "flares": 4.0}
var school: Node3D
var fireworks := Fireworks.new()
var need := 0                      # targets of this step
var down := 0
var evaded := 0                    # rounds of rockets that missed
var alive := false
var aim_ok := false
var aim_at := Vector3.ZERO
var near: RefCounted               # nearest target still standing
var used := {"missiles": 0, "bombs": 0}
var _step := {}
var _wait := 6.0
var _in_air := false
var _bonked := false
var _high := 0.0
var _sinking: Array[Dictionary] = []
var _puff := 0.0
var _burst := 0.0                  # how long the trigger has been held
var _shots0 := 0

func prepare() -> void:
	super()
	g.stage.add_child(fireworks)
	fireworks.sound = func(n: String, db: float, pitch: float, delay: float) -> void: school.sound(n, db, pitch, delay)
	g.total = 0; g.objective = ""
	_status.weapon = "Gun"

func _going() -> bool: return alive

# ---- a step begins

func begin_step(s: Dictionary, l: Dictionary, st: JetState) -> void:
	clear_step()
	_step = s; _me = st; alive = true
	var a: Dictionary = l.get("arms", {}).duplicate(); a.merge(s.get("arms", {}), true)
	full = {"missiles": int(a.get("missiles", 0)), "bombs": int(a.get("bombs", 0)), "flares": int(a.get("flares", 0)), "gun": int(a.get("gun", 0))}
	for k: String in REFILL: stock[k] = full[k]; _due[k] = 0.0
	rounds = float(full.gun)
	weapon = (1 - int(s.weapon)) if s.kind == "pick" else int(s.get("weapon", 1 if full.bombs > 0 and full.missiles == 0 else 0))
	_wait = float(s.get("wait", 5.0))
	for f: Array in s.get("foes", []): _add(f, st)
	need = 0
	for u in units: need += 0 if u.get_meta("keep", false) else 1
	left = need
	_tell()

func clear_step() -> void:
	for u in units: if is_instance_valid(u.node): u.node.queue_free()
	units.clear()
	for b in _bombs: b.live = false; b.node.visible = false
	for m in missiles.shots: if m.live: missiles._end(m)
	target = null; lock = 0.0; locked = false; need = 0; down = 0; left = 0; evaded = 0; near = null
	_in_air = false; _bonked = false; _high = 0.0; _burst = 0.0; alive = false; aim_ok = false; gun.firing = false

## [kind, place, how]. place: [x, above ground, z] or {"rel": [right, up, ahead]}. how: course, shoots, keep (does not count).
func _add(f: Array, st: JetState) -> void:
	var kind: String = f[0]; var how: Dictionary = f[2] if f.size() > 2 else {}
	var flat: bool = Foe.SORTS[kind].get("flat", false)
	var d := Vector3(st.velocity.x, 0, st.velocity.z); d = d.normalized() if d.length() > 10.0 else Vector3(-st.basis.z.x, 0, -st.basis.z.z).normalized()
	var p: Vector3
	if f[1] is Dictionary: p = st.position + d.cross(Vector3.UP) * f[1].rel[0] + Vector3.UP * f[1].rel[1] + d * f[1].rel[2]
	else: p = Vector3(f[1][0], World.surface_at(f[1][0], f[1][2]) + f[1][1], f[1][2])
	if flat:
		if World.water_level_at(p.x, p.z) == World.NO_WATER: p = _spot(Vector2(p.x, p.z))
		p.y = World.surface_at(p.x, p.z) + float(Foe.SORTS[kind].mid)
	else: p.y = maxf(p.y, World.surface_at(p.x, p.z) + 200.0)
	var u := Foe.new()
	u.way = d.rotated(Vector3.UP, deg_to_rad(how.get("turn", 0.0)))
	u.vel = u.way * float(Foe.SORTS[kind].get("speed", 0.0))
	u.setup(kind, p, g.stage)
	u.course = how.get("course", "still" if kind == "bertha" else "circle"); u.shoots = how.get("shoots", false)
	u.side = 1.0 if units.size() % 2 == 0 else -1.0
	u.phase = units.size() * 1.7; u.next_shot = 9.0 + units.size() * 4.0
	if how.get("keep", false): u.set_meta("keep", true)
	units.append(u)

# ---- every step of the clock

func step_all(dt: float, st: JetState) -> void:
	_me = st; _tick += 1
	g.message_time = maxf(g.message_time - dt, 0.0)
	if g.message_time == 0.0: g.message = ""
	if alive:
		_fight(dt, st)
		_rockets(dt)
		_manners(dt)
	else:
		gun.step(dt, st, false, func(_a: Vector3, _b: Vector3) -> bool: return false, func(_p: Vector3) -> void: pass)
		for m in missiles.shots: m.trail.cut(dt)
		_smoke.tick(dt)
	_burn(dt)
	fireworks.tick(dt)

func _count_shots() -> void:
	school.tally.shots += gun.shots - _shots0; _shots0 = gun.shots

func _manners(dt: float) -> void:
	_count_shots()
	_burst = _burst + dt if gun.firing else maxf(_burst - dt * 2.0, 0.0)
	if _burst > 2.6: _burst = -6.0; school.remark("c_burst", 20.0)

func _aim() -> void:
	super()
	aim_ok = g.has_aim and (weapon == 1 or full.gun > 0); aim_at = g.aim_point

func _tell() -> void:
	super()
	near = target
	if near == null:
		var least := 1e9
		for u in units:
			var d: float = u.pos.distance_to(_me.position)
			if u.life > 0 and not u.get_meta("keep", false) and d < least: least = d; near = u
	_status.weapon = ("Missiles" if weapon == 0 else "Bombs") if full.missiles + full.bombs > 0 else "Gun"
	_status.heading = school.lesson.get("title", "")
	var n := need - down
	_status.left_text = "" if need == 0 else "%d %s left" % [n, "target" if n == 1 else "targets"]

func _keys() -> void:
	if school.goal.kind == "again": return
	super()

# ---- the pupil's weapons

func _rearm_time(k: String) -> float: return REFILL.get(k, 5.0)

func shoot() -> bool:
	var k := "missiles" if weapon == 0 else "bombs"
	if full[k] == 0:
		g.say("No %s this time" % k, 1.2)
		return false
	if weapon == 0 and stock.missiles > 0 and not locked: school.remark("c_nolock", 12.0)
	if super():
		used[k] += 1; school.tally[k] += 1
		return true
	return false

func drop_flares() -> int:
	if full.flares == 0:
		g.say("No flares this time", 1.2)
		return 0
	return super()

func next_weapon() -> void:
	super()
	_play("click", -4.0)

func _bomb_fell(p: Vector3) -> void:
	var least := 1e9
	for u in units: if u.life > 0: least = minf(least, Vector2(u.pos.x - p.x, u.pos.z - p.z).length())
	if least < 1e8: school.note("bomb", clampf(1.0 - (least - 14.0) / 80.0, 0.0, 1.0))
	if least > BLAST and least < 1e8: school.remark("c_wide", 6.0)

func hurt(u: RefCounted, damage: int) -> void:
	if u.life <= 0: return
	hits += 1; school.tally.hits += 1
	if damage >= 12 and u.flat: damage = 40      # one good bomb is enough, also for the barn and the ship
	u.life -= damage
	if u.life > 0: return
	if u == target: target = null; lock = 0.0; locked = false
	if u.kind != "hulk": u.node.visible = false
	_blast(u.pos, u.vel)
	_spectacle(u)
	if u.get_meta("keep", false): return
	down += 1; left = need - down; kills += 1
	g.say("%s: gone" % u.name, 1.8)
	school.foe_down(u, down, need)

## The bigger the thing, the longer it goes on.
func _spectacle(u: RefCounted) -> void:
	var p: Vector3 = u.pos
	match u.kind:
		"silo":
			for i in 3: _later_blast(p + Vector3(randfn(0, 14), 0, randfn(0, 14)), 0.35 + i * 0.6)
			fireworks.show_off(p, 22, 10.0, 26.0, 330.0)
		"bertha":
			for i in 9: fireworks.burst(p + Vector3(randfn(0, 30), randfn(0, 22), randfn(0, 30)), randf_range(110, 210), i * 0.32, [0, 1, 5][i % 3])
		"flyer":
			for i in 6: fireworks.burst(p + Vector3(randfn(0, 25), randfn(0, 25), randfn(0, 25)) + u.vel * 0.2 * i, 120.0, i * 0.35)
		"queen":
			for i in 10: fireworks.burst(p + Vector3(randfn(0, 40), randfn(0, 30), randfn(0, 40)), randf_range(130, 230), i * 0.3, 0 if i % 2 == 0 else -1)
		"ace":
			for i in 4: fireworks.burst(p + Vector3(randfn(0, 25), randfn(0, 20), randfn(0, 25)), 130.0, i * 0.35, 0)
		"barn": for i in 2: _later_blast(p + Vector3(randfn(0, 10), 0, randfn(0, 10)), 0.3 + i * 0.45)
		"thrower": for i in 5: fireworks.rocket(p, randf_range(130, 260), 80.0, i * 0.25)
		"hulk":
			_sinking.append({"u": u, "t": 0.0, "roll": 0.42})
			for i in 6: _later_blast(p + u.node.basis * Vector3(0, 0, -26.0 + i * 10.0) + Vector3.UP * 4.0, 0.5 + i * 0.5)
			fireworks.show_off(p, 14, 9.0, 18.0, 300.0)

var _later: Array[Dictionary] = []
func _later_blast(p: Vector3, sec: float) -> void: _later.append({"p": p, "t": sec})

## What burns, sinks or goes off a little later.
func _burn(dt: float) -> void:
	for l in _later: l.t -= dt
	for l in _later: if l.t <= 0.0: _blast(l.p)
	_later = _later.filter(func(l: Dictionary) -> bool: return l.t > 0.0)
	for s in _sinking:
		s.t += dt
		if not is_instance_valid(s.u.node): s.t = 99.0; continue
		var k := smoothstep(1.0, 16.0, s.t)
		s.u.node.rotation.z = s.roll * k; s.u.node.rotation.x = -0.16 * k
		s.u.node.position.y = s.u.pos.y - s.u.mid - 26.0 * k * k
		if s.t > 17.0: s.u.node.visible = false
	_sinking = _sinking.filter(func(s: Dictionary) -> bool: return s.t < 17.0)
	_puff -= dt
	if _puff <= 0.0:
		_puff = 0.14
		for u in units:
			if u.life > 0 and u.life < Foe.SORTS[u.kind].life and _smoke.is_inside_tree():
				_smoke.emit(u.pos + Vector3.UP * u.size * 0.3, u.vel * 0.25 + Vector3(1, 5, 0), Vector2(1.5, 9.0), 2.6, 0.8, Color(0.06, 0.055, 0.05, 0.6), Color(1.5, 0, 0.05, 0.7))

# ---- the other side

func _fly(u: RefCounted, dt: float) -> void:
	u.phase += dt
	var to_me: Vector3 = _me.position - u.pos; var far := to_me.length()
	if u.course == "still":
		u.pos = u.home + Vector3(0, sin(u.phase * 0.5) * 4.0, 0); u.vel = Vector3.ZERO; u.place()
		if far > 7000.0: u.home = _ahead(3000.0, 0.0)
		return
	# Nobody has to search the whole sky: whoever is far behind turns up ahead again
	var behind: bool = to_me.normalized().dot(_me.velocity.normalized()) > 0.5
	if far > 5200.0 or u.course == "line" and behind and far > 900.0:
		u.pos = _ahead(1700.0, 160.0 * u.side); u.home = u.pos
		u.way = Vector3(_me.velocity.x, 0, _me.velocity.z).normalized().rotated(Vector3.UP, 0.12 * u.side); u.vel = u.way * u.speed
		return
	var way: Vector3 = u.vel.normalized()
	if u.chased and u.course != "line":
		_steer(u, way.cross(Vector3.UP).normalized() * u.side + Vector3.UP * 0.4 * sin(u.phase * 1.4) + way * 0.4, u.pull, dt)
		return
	match u.course:
		"line":
			if maxf(absf(u.pos.x), absf(u.pos.z)) > 12500.0: u.way = Vector3(-u.pos.x, 0, -u.pos.z).normalized()
			_steer(u, u.way.rotated(Vector3.UP, 0.22 * sin(u.phase * 0.35)) + Vector3.UP * clampf((u.home.y - u.pos.y) * 0.004, -0.2, 0.2), 1.2, dt)
		"dodge":
			var hunted: bool = far < 1500.0 and (-to_me).normalized().dot(-_me.basis.z) > 0.9
			if hunted and fmod(u.phase, 9.0) < 5.5:
				if fmod(u.phase, 9.0) < dt * 1.5: u.side = -u.side
				_steer(u, way.cross(Vector3.UP).normalized() * u.side + way * 0.5 + Vector3.UP * 0.15 * u.side, u.pull, dt)
			else: _round(u, dt)
		"hunt":
			if far < 6000.0 and fmod(u.phase, 26.0) < 17.0: _steer(u, to_me - _me.velocity.normalized() * 700.0, u.pull, dt)
			else: _round(u, dt)
		_: _round(u, dt)

func _round(u: RefCounted, dt: float) -> void:
	var goal: Vector3 = u.home + Vector3(cos(u.phase * 0.11 * u.side), 0.06 * sin(u.phase * 0.2), sin(u.phase * 0.11 * u.side)) * 1000.0 - u.pos
	_steer(u, goal, 1.8, dt)

func _ahead(far: float, right: float) -> Vector3:
	var d := Vector3(_me.velocity.x, 0, _me.velocity.z).normalized()
	if maxf(absf(_me.position.x), absf(_me.position.z)) > 9500.0: d = d.rotated(Vector3.UP, clampf(d.signed_angle_to(Vector3(-_me.position.x, 0, -_me.position.z), Vector3.UP), -0.7, 0.7))
	var p := _me.position + d * far + d.cross(Vector3.UP) * right
	p.y = clampf(_me.position.y, World.surface_at(p.x, p.z) + 300.0, World.surface_at(p.x, p.z) + 1600.0)
	return p

func _flying() -> int:
	var n := 0
	for s in missiles.shots: n += int(s.live and not s.ours and not s.fooled)
	return n

func _shoot_back(u: RefCounted, dt: float) -> void:
	if not u.shoots: return
	u.next_shot -= dt
	if u.next_shot > 0.0 or _flying() > 0: return
	var to: Vector3 = _me.position - u.pos
	u.next_shot = 1.0
	if to.length() < 900.0 or to.length() > 4500.0 or _me.agl < 90.0 or _me.on_ground: return
	if u.air and u.vel.angle_to(to) > 0.6: return
	u.next_shot = 14.0
	_throw(u.pos + Vector3.UP * 4.0, u.vel + u.vel.normalized() * 40.0 if u.air else (to.normalized() + Vector3.UP * 0.6).normalized() * 90.0)
	school.remark("c_incoming", 0.0, 3)

func _throw(from: Vector3, v: Vector3) -> void:
	missiles.launch(from, v, null, false)
	_play("beep", -4.0, 1.5)

## Practice rockets: step kind dodge. salvo at once, n times. With a radar on watch, one comes whenever the pupil stays too high.
func _rockets(dt: float) -> void:
	if _step.has("radar"):
		_high = _high + dt if _me.agl > 95.0 and school.goal.time > 5.0 else maxf(_high - dt, 0.0)
		if _high > 2.5 and _flying() == 0:
			_high = -5.0
			var d := _me.velocity.normalized()
			_throw(_me.position + d * 2600.0 - Vector3.UP * (_me.agl - 8.0), -d * 90.0 + Vector3.UP * 60.0)
			school.remark("c_seen", 6.0, 3)
	if school.goal.kind != "dodge": return
	if _in_air:
		if _flying() > 0: return
		_in_air = false; _wait = 3.0
		if _bonked: return
		evaded += 1
		if _step.get("party", false):
			for m in missiles.shots:
				if m.live and not m.ours: fireworks.burst(m.pos, 150.0, 0.3 + randf() * 1.4); missiles._end(m)
			for i in 8: fireworks.burst(_me.position + _me.velocity * (1.6 + i * 0.25) + Vector3(randfn(0, 260), 120 + randfn(0, 90), randfn(0, 260)), randf_range(110, 190), 0.8 + i * 0.35)
		school.dodged(evaded, int(_step.n))
		return
	if evaded >= int(_step.n): return
	_wait -= dt
	if _wait > 0.0 or school.radio.busy() and school.goal.time < 40.0: return
	var d := _me.velocity.normalized(); var side := Vector3(-d.z, 0, d.x).normalized() * (1.0 if evaded % 2 == 0 else -1.0)
	var n := int(_step.get("salvo", 1))
	for i in n:
		var a := side.rotated(Vector3.UP, (i - (n - 1) * 0.5) * 0.45)
		_throw(_me.position + a * 1500.0 - d * float(_step.get("back", 1100.0)) + Vector3.UP * (90.0 + 25.0 * i), (d - a * 0.5).normalized() * 250.0)
	_in_air = true; _bonked = false
	school.launched(evaded)

func _missile_hit(s: RefCounted) -> void:
	if s.ours: hurt(s.unit, 6); return
	_bonked = true
	_play("clunk_down", 2.0, 1.5)
	if "camera_rig" in Game.jet and Game.jet.camera_rig: Game.jet.camera_rig.jolt(1.0)
	school.corked()

func _missile_lost(s: RefCounted) -> void:
	_spark(s.pos, 1.5)

func frame(dt: float) -> void:
	gun.draw()
	_pip.visible = alive and aim_ok
	if _pip.visible: _pip.position = aim_at
	var _d := dt
