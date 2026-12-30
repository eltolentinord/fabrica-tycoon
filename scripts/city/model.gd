extends RefCounted
## Un lote por objeto que se mueve como una unidad. Los colores se hornean en los vértices.
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()
static var _templates := {}
static var _material: StandardMaterial3D

func _append(key: String, pos: Vector3, size: Vector3, tint: String, rot: Vector3) -> void:
	var arrays: Array = _templates[key]
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var base := _vertices.size()
	var basis := Basis.from_euler(rot)
	var color := Color(tint)
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		color = color.lerp(color.srgb_to_linear(),0.59)
	else:
		color = color.srgb_to_linear()
	for i in points.size():
		_vertices.append(pos + basis * (points[i] * size))
		_normals.append(basis * (normals[i] / size).normalized())
		_colors.append(color)
	for index in indices:
		_indices.append(base + index)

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

func ring(p: Vector3, radius: float, width: float, color: String, rot := Vector3.ZERO) -> void:
	var key := "ring%s" % (width / radius)
	if not _templates.has(key):
		var t := TorusMesh.new()
		t.inner_radius = 1.0 - width / radius
		t.outer_radius = 1.0 + width / radius
		t.rings = 24
		t.ring_segments = 10
		_templates[key] = t.get_mesh_arrays()
	_append(key, p, Vector3.ONE * radius, color, rot)

func build(parent: Node3D, label: String, pos := Vector3.ZERO) -> MeshInstance3D:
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
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = _material
	obj.name = label
	obj.position = pos
	parent.add_child(obj)
	return obj
