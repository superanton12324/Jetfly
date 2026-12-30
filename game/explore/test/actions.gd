extends SceneTree
## Prints what is bound to the menu actions.
func _initialize() -> void:
	load("res://flight/controls.gd").ensure_actions()
	for a in ["ui_accept", "ui_cancel", "ui_down"]:
		for e in InputMap.action_get_events(a): print(a, "  ", e.as_text(), "  device ", e.device)
	quit()
