extends SceneTree
func _initialize() -> void:
	for n in ["chassis_0", "wheel_2", "rwing_4"]:
		var ps: PackedScene = load("res://assets/models/car/%s.glb" % n)
		var root := ps.instantiate()
		_dump(root, 0)
		root.free()
	quit()
func _dump(n: Node, d: int) -> void:
	var s := "  ".repeat(d) + n.name + " " + n.get_class()
	if n is MeshInstance3D:
		var m: Mesh = n.mesh
		s += " surf=%d aabb=%s" % [m.get_surface_count(), m.get_aabb()]
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			s += " [%s]" % (mat.resource_name if mat else "-")
	if n is Node3D:
		s += " pos=%s" % n.position
	print(s)
	for c in n.get_children():
		_dump(c, d + 1)
