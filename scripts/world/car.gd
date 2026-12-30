extends Node3D
## Coche reutilizable (pool de 3, máx. 2 visibles) para clientes Gourmet.
## Carga gourmet_car.glb con ruedas giratorias y colores pastel variados.

signal parked(car: Node3D)
signal departed(car: Node3D)

enum State { IDLE, DRIVING_IN, PARKED, DRIVING_OUT }

static var _car_template: Node3D = null
const CAR_COLORS := [Color(0.36, 0.84, 0.74), Color(0.96, 0.62, 0.68), Color(0.46, 0.74, 0.96)]

var state: State = State.IDLE
var parking_index: int = -1
var parking_pos: Vector3 = Vector3.ZERO
var _waypoints: Array[Vector3] = []
var _exit_pos: Vector3 = Vector3(16.0, 0.0, 12.5)
var _speed: float = 6.5
var _wheels: Array[Node3D] = []


func _ready() -> void:
	_build_car_visual()
	visible = false
	set_process(false)


func _build_car_visual() -> void:
	if _car_template == null:
		var abs_path: String = ProjectSettings.globalize_path("res://assets/models/gourmet_car.glb")
		if FileAccess.file_exists(abs_path):
			var gltf := GLTFDocument.new()
			var gltf_state := GLTFState.new()
			if gltf.append_from_file(abs_path, gltf_state) == OK:
				_car_template = gltf.generate_scene(gltf_state) as Node3D

	if _car_template != null:
		var inst := _car_template.duplicate() as Node3D
		GameState.normalize_scene_materials(inst)
		add_child(inst)
		_tint_body_pastel(inst, CAR_COLORS[randi() % CAR_COLORS.size()])
		for wn in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
			var w := inst.find_child(wn, true, false) as Node3D
			if w != null:
				_wheels.append(w)
	else:
		_build_placeholder_car()


func _tint_body_pastel(root: Node, tint: Color) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var m := mi.get_active_material(i)
				if m is StandardMaterial3D:
					var mname: String = m.resource_name.to_lower()
					if "mintbody" in mname:
						var dup := m.duplicate() as StandardMaterial3D
						dup.albedo_color = tint
						mi.set_surface_override_material(i, dup)
					elif "mintdark" in mname:
						var dup := m.duplicate() as StandardMaterial3D
						dup.albedo_color = tint.darkened(0.22)
						mi.set_surface_override_material(i, dup)
	for ch in root.get_children():
		_tint_body_pastel(ch, tint)


func _build_placeholder_car() -> void:
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.6, 2.6)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.88, 0.80)
	mat.roughness = 0.45
	bm.material = mat
	body.mesh = bm
	body.position = Vector3(0.0, 0.45, 0.0)
	add_child(body)

	var cabin := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.3, 0.5, 1.3)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.68, 0.90, 0.96)
	cmat.roughness = 0.2
	cm.material = cmat
	cabin.mesh = cm
	cabin.position = Vector3(0.0, 0.95, -0.1)
	add_child(cabin)


func dispatch(spawn_pos: Vector3, path_pts: Array[Vector3], park_idx: int, park_pos: Vector3, exit_pos: Vector3) -> void:
	global_position = spawn_pos
	parking_index = park_idx
	parking_pos = park_pos
	_exit_pos = exit_pos
	_waypoints = path_pts.duplicate()
	_waypoints.append(park_pos)
	state = State.DRIVING_IN
	visible = true
	set_process(true)


func drive_away(path_pts: Array[Vector3]) -> void:
	_waypoints = path_pts.duplicate()
	_waypoints.append(_exit_pos)
	state = State.DRIVING_OUT


func _process(delta: float) -> void:
	if state == State.IDLE or state == State.PARKED:
		return
	if _waypoints.is_empty():
		if state == State.DRIVING_IN:
			state = State.PARKED
			rotation.y = PI
			parked.emit(self)
		elif state == State.DRIVING_OUT:
			state = State.IDLE
			visible = false
			set_process(false)
			departed.emit(self)
		return

	var dest: Vector3 = _waypoints[0]
	var diff: Vector3 = dest - global_position
	diff.y = 0.0
	var dist: float = diff.length()
	if dist <= 0.2:
		global_position = dest
		_waypoints.remove_at(0)
		return
	var dir: Vector3 = diff / dist
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 8.0, 0.0, 1.0))
	global_position += dir * minf(_speed * delta, dist)
	for w in _wheels:
		w.rotate_x(delta * (_speed / 0.28))
