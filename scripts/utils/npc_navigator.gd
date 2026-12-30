class_name NpcNavigator
extends RefCounted
## Navegación 2D A* compartida para trabajadores y clientes.
## Construye un grid ligero con AStarGrid2D leyendo los StaticBody3D reales
## (muros, máquinas, mostrador, mesas, río y barandillas) SOLO cuando el mapa cambia.

const CELL_SIZE := 0.50
const DEFAULT_PAD := 0.36

var _grid := AStarGrid2D.new()
var _origin := Vector2(-18.0, -9.0)
var _ready: bool = false
var _branch_id: String = "donuts_1"


func is_ready() -> bool:
	return _ready


func rebuild(scene_root: Node, branch_id: String, radius_pad: float = DEFAULT_PAD) -> void:
	if scene_root == null:
		return
	_branch_id = branch_id
	var min_xz := Vector2(-34.0, -14.5) if branch_id == "donuts_3" else Vector2(-21.0, -9.0)
	var max_xz := Vector2(15.5, 13.0) if branch_id == "donuts_3" else Vector2(15.0, 13.0)
	var size_i := Vector2i(
		maxi(8, int(ceil((max_xz.x - min_xz.x) / CELL_SIZE))),
		maxi(8, int(ceil((max_xz.y - min_xz.y) / CELL_SIZE)))
	)
	_origin = min_xz
	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(Vector2i.ZERO, size_i)
	_grid.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()

	# Recolectar StaticBody3D físicos de capa 1 (ignora capa 2 exclusiva del jugador).
	_rasterize_static_bodies(scene_root, radius_pad)

	# En Chocolatería Real (donuts_3), bloquear el río de chocolate salvo el puente dorado.
	if branch_id == "donuts_3":
		for cx in range(size_i.x):
			var wx: float = _origin.x + (float(cx) + 0.5) * CELL_SIZE
			if wx >= -19.85 and wx <= -12.15:
				for cz in range(size_i.y):
					var wz: float = _origin.y + (float(cz) + 0.5) * CELL_SIZE
					if wz < -3.05 or wz > -0.95:
						_grid.set_point_solid(Vector2i(cx, cz), true)
					else:
						_grid.set_point_solid(Vector2i(cx, cz), false)
		# Garantizar acceso despejado en ambos extremos del puente.
		for cx in range(size_i.x):
			var wx: float = _origin.x + (float(cx) + 0.5) * CELL_SIZE
			if wx >= -21.2 and wx <= -10.8:
				for cz in range(size_i.y):
					var wz: float = _origin.y + (float(cz) + 0.5) * CELL_SIZE
					if wz >= -2.9 and wz <= -1.1:
						_grid.set_point_solid(Vector2i(cx, cz), false)

	_ready = true


func _rasterize_static_bodies(node: Node, pad: float) -> void:
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		if sb.is_visible_in_tree() and (sb.collision_layer & 1) != 0:
			for ch in sb.get_children():
				if ch is CollisionShape3D:
					var cs := ch as CollisionShape3D
					if not cs.disabled and cs.shape != null:
						_mark_shape(cs, pad)
	for ch in node.get_children():
		_rasterize_static_bodies(ch, pad)


func _mark_shape(cs: CollisionShape3D, pad: float) -> void:
	var xf: Transform3D = cs.global_transform
	var shape: Shape3D = cs.shape
	var reg: Rect2i = _grid.region
	if shape is BoxShape3D:
		var sz: Vector3 = (shape as BoxShape3D).size
		# Ignorar losas planas de suelo o dinteles muy altos.
		if sz.y < 0.32 or (xf.origin.y - sz.y * 0.5) > 1.85:
			return
		var hx: float = sz.x * 0.5 + pad
		var hz: float = sz.z * 0.5 + pad
		var inv_xf: Transform3D = xf.affine_inverse()
		var b_min_x := 1e9
		var b_max_x := -1e9
		var b_min_z := 1e9
		var b_max_z := -1e9
		for sx in [-hx, hx]:
			for sz_c in [-hz, hz]:
				var wp: Vector3 = xf * Vector3(sx, 0.0, sz_c)
				b_min_x = minf(b_min_x, wp.x)
				b_max_x = maxf(b_max_x, wp.x)
				b_min_z = minf(b_min_z, wp.z)
				b_max_z = maxf(b_max_z, wp.z)
		var c0 := _world_to_cell_clamped(Vector3(b_min_x, 0.0, b_min_z))
		var c1 := _world_to_cell_clamped(Vector3(b_max_x, 0.0, b_max_z))
		for cx in range(c0.x, mini(reg.size.x, c1.x + 1)):
			var wx: float = _origin.x + (float(cx) + 0.5) * CELL_SIZE
			for cz in range(c0.y, mini(reg.size.y, c1.y + 1)):
				var wz: float = _origin.y + (float(cz) + 0.5) * CELL_SIZE
				var lp: Vector3 = inv_xf * Vector3(wx, xf.origin.y, wz)
				if absf(lp.x) <= hx and absf(lp.z) <= hz:
					_grid.set_point_solid(Vector2i(cx, cz), true)
	elif shape is CylinderShape3D or shape is CapsuleShape3D:
		var rad: float = (shape as CylinderShape3D).radius if shape is CylinderShape3D else (shape as CapsuleShape3D).radius
		var h: float = (shape as CylinderShape3D).height if shape is CylinderShape3D else (shape as CapsuleShape3D).height
		if h < 0.32 or (xf.origin.y - h * 0.5) > 1.85:
			return
		var rp: float = rad + pad
		var c0 := _world_to_cell_clamped(Vector3(xf.origin.x - rp, 0.0, xf.origin.z - rp))
		var c1 := _world_to_cell_clamped(Vector3(xf.origin.x + rp, 0.0, xf.origin.z + rp))
		var rp2: float = rp * rp
		for cx in range(c0.x, mini(reg.size.x, c1.x + 1)):
			var wx: float = _origin.x + (float(cx) + 0.5) * CELL_SIZE
			for cz in range(c0.y, mini(reg.size.y, c1.y + 1)):
				var wz: float = _origin.y + (float(cz) + 0.5) * CELL_SIZE
				var dx: float = wx - xf.origin.x
				var dz: float = wz - xf.origin.z
				if dx * dx + dz * dz <= rp2:
					_grid.set_point_solid(Vector2i(cx, cz), true)


func _world_to_cell_clamped(wp: Vector3) -> Vector2i:
	var cx: int = int(floor((wp.x - _origin.x) / CELL_SIZE))
	var cz: int = int(floor((wp.z - _origin.y) / CELL_SIZE))
	return Vector2i(
		clampi(cx, 0, _grid.region.size.x - 1),
		clampi(cz, 0, _grid.region.size.y - 1)
	)


func _cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(
		_origin.x + (float(cell.x) + 0.5) * CELL_SIZE,
		0.0,
		_origin.y + (float(cell.y) + 0.5) * CELL_SIZE
	)


func _find_nearest_walkable(cell: Vector2i, max_ring: int = 6) -> Vector2i:
	if not _grid.is_point_solid(cell):
		return cell
	var sx: int = _grid.region.size.x
	var sy: int = _grid.region.size.y
	var best := cell
	var best_d2 := 1e9
	for r in range(1, max_ring + 1):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var cx: int = cell.x + dx
				var cz: int = cell.y + dz
				if cx < 0 or cz < 0 or cx >= sx or cz >= sy:
					continue
				var cand := Vector2i(cx, cz)
				if not _grid.is_point_solid(cand):
					var d2: float = float(dx * dx + dz * dz)
					if d2 < best_d2:
						best_d2 = d2
						best = cand
		if best_d2 < 1e8:
			return best
	return cell


func _has_line_of_sight(a: Vector2i, b: Vector2i) -> bool:
	var dx: int = b.x - a.x
	var dy: int = b.y - a.y
	var steps: int = maxi(absi(dx), absi(dy))
	if steps <= 1:
		return true
	for i in range(1, steps):
		var t: float = float(i) / float(steps)
		var cx: int = clampi(int(round(float(a.x) + float(dx) * t)), 0, _grid.region.size.x - 1)
		var cy: int = clampi(int(round(float(a.y) + float(dy) * t)), 0, _grid.region.size.y - 1)
		if _grid.is_point_solid(Vector2i(cx, cy)):
			return false
	return true


func is_walkable(wp: Vector3) -> bool:
	if not _ready:
		return true
	var c := _world_to_cell_clamped(wp)
	return not _grid.is_point_solid(c)


func find_path(from_world: Vector3, to_world: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	if not _ready:
		result.append(Vector3(to_world.x, 0.0, to_world.z))
		return result
	var s_cell := _find_nearest_walkable(_world_to_cell_clamped(from_world), 6)
	var g_cell := _find_nearest_walkable(_world_to_cell_clamped(to_world), 6)
	if s_cell == g_cell:
		result.append(Vector3(to_world.x, 0.0, to_world.z))
		return result
	if _has_line_of_sight(s_cell, g_cell):
		result.append(Vector3(to_world.x, 0.0, to_world.z))
		return result

	var raw_pts: Array[Vector2i] = _grid.get_id_path(s_cell, g_cell)
	if raw_pts.is_empty():
		result.append(Vector3(to_world.x, 0.0, to_world.z))
		return result

	# Simplificación por línea de visión: convierte escalones en rutas limpias y naturales.
	var anchor_i: int = 0
	var count: int = raw_pts.size()
	while anchor_i < count - 1:
		var furthest: int = anchor_i + 1
		for probe in range(count - 1, anchor_i + 1, -1):
			if _has_line_of_sight(raw_pts[anchor_i], raw_pts[probe]):
				furthest = probe
				break
		if furthest < count - 1:
			result.append(_cell_to_world(raw_pts[furthest]))
		anchor_i = furthest

	result.append(Vector3(to_world.x, 0.0, to_world.z))
	return result

