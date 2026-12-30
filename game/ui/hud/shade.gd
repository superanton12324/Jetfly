extends Node2D
## Soft shade behind the groups of readings, so they stay easy to read over bright sky, snow and salt. In the cockpit: a tinted glass.
var hud: Node

func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = preload("res://ui/hud/shade.gdshader")

func _process(_d: float) -> void:
	queue_redraw()

func _patch(mid: Vector2, half: Vector2, share := 1.0, least := 0.0) -> void:
	draw_rect(Rect2(mid - half, half * 2.0), Color(half.x / 2048.0, half.y / 2048.0, least, share))

func _draw() -> void:
	if hud.state == null:
		return
	var size := get_viewport_rect().size
	var mid := size * 0.5
	if hud.state.crashed:
		_patch(Vector2(mid.x, size.y * 0.36 + 72.0), Vector2(620, 230), 1.0, 0.62)
	if hud.cockpit:
		var g: Vector3 = hud.glass
		if g.z > 0.0:
			_patch(Vector2(g.x, g.y), Vector2(g.z, g.z) * 1.45, 0.75)
	else:
		var dx := minf(mid.x - 56.0, 1000.0)
		for side: float in [-1.0, 1.0]:
			_patch(Vector2(mid.x + side * (dx - 10.0), mid.y + 20.0), Vector2(250, 420))
		_patch(Vector2(mid.x, 20.0 + hud.safe_top), Vector2(420, 130))
		_patch(Vector2(mid.x + dx - 70.0, size.y - 50.0), Vector2(330, 170))
	if not hud.combat.is_empty():
		_patch(Vector2(mid.x, size.y - 60.0), Vector2(480, 130))
	if not hud.challenge.is_empty() or not hud.combat.is_empty():
		_patch(Vector2(130, 120.0 + hud.safe_top), Vector2(400, 260))
