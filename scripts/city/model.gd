extends RefCounted
## Un lote por objeto que se mueve como una unidad. Los colores se hornean en los vértices.
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
static var _templates := {}
static var _material: StandardMaterial3D

func _append(key: String, pos: Vector3, size: Vector3, tint: String, rot: Vector3) -> void:
	_append_arrays(_templates[key], Transform3D(Basis.from_euler(rot).scaled_local(size), pos), Color(tint))


func _append_arrays(arrays: Array, transform: Transform3D, color: Color) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var base := _vertices.size()
	var normal_basis := transform.basis.inverse().transposed()
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		color = color.lerp(color.srgb_to_linear(), 0.59)
	else:
		color = color.srgb_to_linear()
	for i in points.size():
		_vertices.append(transform * points[i])
		_normals.append((normal_basis * normals[i]).normalized())
		_colors.append(color)
	if arrays[Mesh.ARRAY_INDEX] == null:
		for i in points.size():
			_indices.append(base + i)
	else:
		for index in arrays[Mesh.ARRAY_INDEX]:
			_indices.append(base + index)


## Solo para piezas rígidas con colores lisos. Conserva el pivote del conjunto.
func add_solid_parts(node: Node3D, parent_transform := Transform3D.IDENTITY) -> void:
	var local := parent_transform * node.transform
	if node is MeshInstance3D and node.mesh:
		for i in node.mesh.get_surface_count():
			var material := node.get_active_material(i) as StandardMaterial3D
			if material:
				_append_arrays(node.mesh.surface_get_arrays(i), local, material.albedo_color)
	for child in node.get_children():
		if child is Node3D and child.visible:
			add_solid_parts(child, local)


func box(p: Vector3, size: Vector3, color: String, rot := Vector3.ZERO) -> void:
	if not _templates.has("box"):
		_templates.box = BoxMesh.new().get_mesh_arrays()
	_append("box", p, size, color, rot)

func ball(p: Vector3, size: Vector3, color: String, rot := Vector3.ZERO) -> void:
	if not _templates.has("ball"):
		var sphere := SphereMesh.new()
		sphere.radial_segments = 8
		sphere.rings = 4
		_templates.ball = sphere.get_mesh_arrays()
	_append("ball", p, size, color, rot)

func tube(p: Vector3, radius: float, height: float, color: String, top := 1.0, rot := Vector3.ZERO, sides := 12) -> void:
	var key := "pipe%s/%s" % [top, sides]
	if not _templates.has(key):
		var c := CylinderMesh.new()
		c.radial_segments = sides
		c.rings = 0
		c.bottom_radius = 1.0
		c.top_radius = top
		c.height = 1.0
		_templates[key] = c.get_mesh_arrays()
	_append(key, p, Vector3(radius, height, radius), color, rot)

func ring(p: Vector3, radius: float, width: float, color: String, rot := Vector3.ZERO, segments := 24) -> void:
	var key := "ring%s/%s" % [width / radius,segments]
	if not _templates.has(key):
		var t := TorusMesh.new()
		t.inner_radius = 1.0 - width / radius
		t.outer_radius = 1.0 + width / radius
		t.rings = segments
		t.ring_segments = 6 if segments <= 12 else 10
		_templates[key] = t.get_mesh_arrays()
	_append(key, p, Vector3.ONE * radius, color, rot)

func to_mesh() -> ArrayMesh:
	if not _material:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = false
		_material.roughness = 0.76
		_material.metallic_specular = 0.24
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _vertices
	data[Mesh.ARRAY_NORMAL] = _normals
	data[Mesh.ARRAY_COLOR] = _colors
	data[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	mesh.surface_set_material(0, _material)
	return mesh


func build(parent: Node3D, label: String, pos := Vector3.ZERO) -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = to_mesh()
	obj.name = label
	obj.position = pos
	parent.add_child(obj)
	return obj


## Perfiles con cantos redondeados. Los cuatro arcos comparten las normales
## entre la bisagra vertical, el bisel y las tapas para reflejar la luz sin aristas.
func soft(p: Vector3, size: Vector3, radius: float, color: String, rot := Vector3.ZERO) -> void:
	var r := minf(radius, minf(size.x, size.z) * 0.499)
	var bevel := minf(size.y * 0.44, minf(0.075, r * 0.72))
	var h := size.y * 0.5
	var axis := Basis.from_euler(rot)
	var tint := Color(color)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		tint = tint.lerp(tint.srgb_to_linear(), 0.59)
	else:
		tint = tint.srgb_to_linear()
	var first := _vertices.size()
	var steps := 3 if r > 0.14 else 2
	var count := 4 * (steps + 1)
	for corner in 4:
		var x := (1 if corner == 0 or corner == 3 else -1) * (size.x * 0.5 - r)
		var z := (1 if corner <= 1 else -1) * (size.z * 0.5 - r)
		for i in steps + 1:
			var angle := (corner + float(i) / steps) * PI / 2.0
			var radial := Vector3(cos(angle), 0, sin(angle))
			var base := Vector3(x, 0, z) + radial * r
			var start := _vertices.size()
			for side in [-1.0, 1.0]:
				var y: float = h * side
				var edge: float = (h - bevel) * side
				for inner in ([true, false] if side < 0 else [false, true]):
					var pos := base + Vector3.UP * edge
					var normal := radial
					if inner:
						pos = base - radial * bevel + Vector3.UP * y
						normal = Vector3.UP * side
					_vertices.append(p + axis * pos)
					_normals.append(axis * normal)
					_colors.append(tint)
			var following := first + (start - first + 4) % (4 * count)
			for j in 3:
				var a := start + j
				var b := following + j
				_indices.append_array(PackedInt32Array([a,b,a+1,a+1,b,b+1]))
			if start > first and following > first:
				_indices.append_array(PackedInt32Array([first,following,start,first+3,start+3,following+3]))
