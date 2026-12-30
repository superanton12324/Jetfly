extends SceneTree
func _init():
	for c in ["AreaLight3D","ReflectionProbe","SpotLight3D"]:
		print(c, " ", ClassDB.class_exists(c))
		if ClassDB.class_exists(c):
			for p in ClassDB.class_get_property_list(c, true): print("   ", p.name)
	print(ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_count"), " ", ProjectSettings.get_setting("rendering/reflections/reflection_atlas/reflection_size"))
	quit()
