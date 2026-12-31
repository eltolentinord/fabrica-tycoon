extends RefCounted
## Una instancia por tipo de producto y soporte. El inventario conserva todas las unidades.
const BILL := "cash_bill"

static func tray(parent: Node3D, items: Array[String], limit: int, spacing: float) -> void:
	var counts := {}
	for i in mini(limit, items.size()):
		counts[items[i]] = counts.get(items[i], 0) + 1
	# Las recetas actuales tienen una entrada. Agrupar por producto admite recetas mixtas.
	var start := 0
	for product in counts:
		var count: int = counts[product]
		_update(parent, product, count, start, Vector3(spacing, 0.15, 0.08), 0.42)
		start += count
	for child in parent.get_children():
		if child is MultiMeshInstance3D and not counts.has(child.name):
			child.hide()


static func bills(parent: Node3D, count: int, spacing: float, height := 0.095) -> void:
	_update(parent, BILL, count, 0, Vector3(spacing, height, 0.06 if spacing > 0 else 0.0), 0.44)


static func _update(parent: Node3D, product: String, count: int, start: int, layout: Vector3, width: float) -> void:
	var holder := parent.get_node_or_null(NodePath(product)) as MultiMeshInstance3D
	if count == 0:
		if holder:
			holder.hide()
		return
	if not holder:
		var mesh := GameState.item_mesh(product)
		if mesh == null:
			return
		holder = MultiMeshInstance3D.new()
		holder.name = product
		holder.multimesh = MultiMesh.new()
		holder.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		holder.multimesh.mesh = mesh
		parent.add_child(holder)
	var batch := holder.multimesh
	# La reserva crece por potencias de dos y se reutiliza al retirar mercancía.
	if batch.instance_count < count or holder.get_meta("start", -1) != start:
		batch.instance_count = maxi(batch.instance_count, nearest_po2(count))
		holder.set_meta("start", start)
		var basis := Basis.IDENTITY.scaled(Vector3.ONE * width / 0.44)
		for i in batch.instance_count:
			var index := start + i
			var x := (float(index % 2) - 0.5) * layout.x
			var row := floori(index * 0.5) if layout.x > 0 else index
			var pos := Vector3(x, layout.z + row * layout.y, 0)
			batch.set_instance_transform(i, Transform3D(basis, pos))
	batch.visible_instance_count = count
	holder.show()
