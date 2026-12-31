extends RefCounted
## Solo para decorado fijo. Cada grupo conserva el material y la política de sombras.
## Se limita el ámbito espacial para mantener la eliminación por frustum.
static func merge(root: Node3D, compact := false) -> void:
	var groups := {}
	for child in root.get_children():
		if not child is MeshInstance3D or child.get_child_count() or not child.visible: continue
		var mi := child as MeshInstance3D
		if not mi.mesh is PrimitiveMesh or mi.mesh.get_surface_count()!=1: continue
		var mat := mi.get_active_material(0) as StandardMaterial3D
		if not mat or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: continue
		var cell := Vector2i.ZERO if compact else Vector2i(floori(mi.position.x/8),floori(mi.position.z/8))
		var key := "%s_%d_%d" % [cell,mat.get_instance_id(),mi.cast_shadow]
		if not groups.has(key): groups[key] = []
		groups[key].append(mi)
	for group in groups.values():
		if group.size() < 2: continue
		var st := SurfaceTool.new()
		var first: MeshInstance3D = group[0]
		var result := MeshInstance3D.new()
		result.material_override = first.get_active_material(0)
		result.cast_shadow = first.cast_shadow
		for mi in group:
			st.append_from(mi.mesh,0,mi.transform)
			mi.free()
		result.mesh = st.commit()
		root.add_child(result)
