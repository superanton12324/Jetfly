class_name JetParked
extends Node3D
## Cheap static jet for the apron, on its wheels. The origin is 1.95 m above the ground, like JetVisual.
## For many jets use JetParked.shared_mesh() in a MultiMesh: about 15k triangles, 5 surfaces, materials included.

static var _mesh: Mesh

static func shared_mesh() -> Mesh:
	if _mesh == null:
		var root: Node = (load("res://jet/jet_parked.glb") as PackedScene).instantiate()
		var src: MeshInstance3D = root.find_children("*", "MeshInstance3D", true, false)[0]
		_mesh = src.mesh.duplicate()
		for i in _mesh.get_surface_count():
			_mesh.surface_set_material(i, JetMaterials.get_material(src.mesh.surface_get_material(i).resource_name))
		root.free()
	return _mesh

func _ready() -> void:
	($Mesh as MeshInstance3D).mesh = shared_mesh()
