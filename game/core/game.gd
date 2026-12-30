extends Node
## Mode switching. main.gd reacts to mode_changed and builds or resets the scene.
enum Mode { MENU, FREE_ROAM, CHALLENGE }

signal mode_changed(mode: Mode)
signal jet_spawned(jet: Node3D)
signal pause_changed(paused: bool)
signal challenge_finished(id: StringName, result: Dictionary)

## Free-roam start points. pos.y is height above ground; speed 0 = parked on the runway.
const SPAWNS := {
	&"runway": {"name": "The Runway", "pos": Vector3(0, 0, 1350), "heading": 0.0, "speed": 0.0},
	&"air": {"name": "Above the Base", "pos": Vector3(0, 900, 4200), "heading": 0.0, "speed": 210.0},
	&"alps": {"name": "The Alps", "pos": Vector3(-1500, 700, -6500), "heading": 340.0, "speed": 210.0},
	&"death_valley": {"name": "Death Valley", "pos": Vector3(6500, 700, 800), "heading": 80.0, "speed": 210.0},
	&"canyon": {"name": "The Red Canyon", "pos": Vector3(6800, 600, 8200), "heading": 130.0, "speed": 200.0},
	&"lagoon": {"name": "The Lagoon", "pos": Vector3(-8000, 350, 2200), "heading": 270.0, "speed": 200.0},
	&"fjord": {"name": "The Fjord", "pos": Vector3(-7000, 700, -7000), "heading": 310.0, "speed": 200.0},
	&"volcano": {"name": "Volcano Island", "pos": Vector3(-8000, 800, 9500), "heading": 250.0, "speed": 210.0},
	&"city": {"name": "Brasswick", "pos": Vector3(-4400, 520, 7200), "heading": 182.0, "speed": 190.0},
	&"city_airport": {"name": "Harbour Airport", "pos": Vector3(-500, 0, 14600), "heading": 270.0, "speed": 0.0},
	&"autumn": {"name": "The Autumn Forests", "pos": Vector3(6500, 700, -8000), "heading": 40.0, "speed": 200.0},
}

var mode: Mode = Mode.MENU
var spawn: StringName = &"runway"
var challenge_id: StringName = &""
var jet: Node3D = null          # has .state: JetState and reset(xform: Transform3D, speed: float)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func start_free_roam(spawn_id: StringName = &"runway") -> void:
	spawn = spawn_id
	challenge_id = &""
	_set_mode(Mode.FREE_ROAM)

func start_challenge(id: StringName) -> void:
	challenge_id = id
	_set_mode(Mode.CHALLENGE)

func restart() -> void:
	_set_mode(mode)

func to_menu() -> void:
	_set_mode(Mode.MENU)

func set_paused(p: bool) -> void:
	get_tree().paused = p
	pause_changed.emit(p)

func register_jet(j: Node3D) -> void:
	jet = j
	jet_spawned.emit(j)

## World transform for a start point.
func spawn_transform(id: StringName) -> Transform3D:
	var s: Dictionary = SPAWNS.get(id, SPAWNS[&"runway"])
	var p: Vector3 = s.pos
	var ground := World.surface_at(p.x, p.z)
	return Transform3D(Basis(Vector3.UP, -deg_to_rad(s.heading)), Vector3(p.x, ground + p.y, p.z))

func _set_mode(m: Mode) -> void:
	set_paused(false)
	mode = m
	mode_changed.emit(m)
