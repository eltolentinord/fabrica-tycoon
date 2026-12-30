extends Node3D
## Máquina genérica reutilizable configurable desde factory_config.json.
## Soporta recetas con varios ingredientes, cantidades de salida, colisión física,
## barra de vida, desgaste al trabajar, reparación y modelos .glb animados.

signal tapped(machine_id: String)

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var body_col: CollisionShape3D = $BodyCollision/CollisionShape3D
@onready var input_zone: Area3D = $InputZone
@onready var input_col: CollisionShape3D = $InputZone/CollisionShape3D
@onready var input_pad: MeshInstance3D = $InputZone/PadMesh
@onready var output_zone: Area3D = $OutputZone
@onready var output_col: CollisionShape3D = $OutputZone/CollisionShape3D
@onready var output_pad: MeshInstance3D = $OutputZone/PadMesh
@onready var repair_zone: Area3D = $RepairZone
@onready var repair_col: CollisionShape3D = $RepairZone/CollisionShape3D
@onready var input_stack: Node3D = $InputStack
@onready var output_stack: Node3D = $OutputStack
@onready var progress_bg: MeshInstance3D = $ProgressBg
@onready var progress_fill: MeshInstance3D = $ProgressBg/ProgressFill
@onready var health_bg: MeshInstance3D = $HealthBg
@onready var health_fill: MeshInstance3D = $HealthBg/HealthFill
@onready var title_label: Label3D = $TitleLabel
@onready var repair_label: Label3D = $RepairLabel
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer

var machine_id: String = ""
var machine_title: String = "Máquina"
var inputs: Dictionary = {}
var input_type: String = ""
var output_type: String = ""
var output_qty: int = 1
var process_time: float = 2.0
var max_input: int = 6
var max_output: int = 6
var body_color: Color = Color(0.2, 0.6, 0.9)
var is_source: bool = false
var infinite_source: bool = false
var natural_zone: bool = false

## Datos que main asigna antes de add_child() para elegir modelo/malla.
var pending_data: Dictionary = {}

## Modelos 3D compartidos: cada .glb se parsea una vez y se duplica por máquina.
static var _model_cache: Dictionary = {}
const BEACON_GREEN := Color(0.32, 0.92, 0.52)
const BEACON_RED := Color(1.0, 0.26, 0.2)

var _has_model: bool = false
var _model_meshes: Array[MeshInstance3D] = []
var _beacon_mat: StandardMaterial3D = null
var _alarm_light: OmniLight3D = null
var _blink_t: float = 0.0
var _producing: bool = false
var _reconstructing: bool = false
var _anim_player: AnimationPlayer = null
var _anim_state: String = ""
var _output_preview: Node3D = null
var _work_smoke: CPUParticles3D = null
var _upgrade_badge: Sprite3D = null
var _upgrade_badge_cooldown: float = 0.0
var _sign_holder: Node3D = null
var _can_upgrade_self: bool = false
var _max_upgrade_level: int = 5
var _identity_root: Node3D = null
var _crown_node: Node3D = null
var _drone_node: Node3D = null
var _cached_player: Node3D = null
var _anim_parts: Dictionary = {}

var max_health: float = 100.0
var health: float = 100.0
var wear_per_second: float = 3.2
var repair_cost: int = 10
var is_broken: bool = false

var input_items: Array[String] = []
var output_items: Array[String] = []
var _progress_timer: float = 0.0
var _turbo_timer: float = 0.0
var _player_in_input: Node3D = null
var _player_in_output: Node3D = null
var _player_in_repair: Node3D = null
var _repair_stand_t: float = 0.0
var _transfer_timer: float = 0.0
var _sfx_transfer_cd: float = 0.0
var _repair_try_timer: float = 0.0
var _auto_repair_timer: float = 0.0


func _ready() -> void:
	_setup_visuals()
	input_zone.body_entered.connect(_on_input_entered)
	input_zone.body_exited.connect(_on_input_exited)
	output_zone.body_entered.connect(_on_output_entered)
	output_zone.body_exited.connect(_on_output_exited)
	repair_zone.body_entered.connect(_on_repair_entered)
	repair_zone.body_exited.connect(_on_repair_exited)
	if not GameState.machine_upgraded.is_connected(_on_machine_upgraded):
		GameState.machine_upgraded.connect(_on_machine_upgraded)
	if not GameState.pad_purchased.is_connected(_on_global_pad_purchased):
		GameState.pad_purchased.connect(_on_global_pad_purchased)
	title_label.font = BrandStyle.font_black()
	repair_label.font = BrandStyle.font_black()
	call_deferred("_apply_global_upgrade_visuals")


func setup(id: String, data: Dictionary, play_pop: bool = true) -> void:
	machine_id = id
	machine_title = str(data.get("title", "Máquina"))
	is_source = bool(data.get("source", false))
	infinite_source = bool(data.get("infinite_source", false))
	natural_zone = bool(data.get("natural_zone", false))
	output_type = str(data.get("output_type", ""))
	output_qty = maxi(1, int(data.get("output_qty", 1)))
	process_time = maxf(0.3, float(data.get("process_time", 2.0)))

	inputs.clear()
	var raw_inputs: Variant = data.get("inputs", {})
	if raw_inputs is Dictionary:
		for key in raw_inputs:
			inputs[str(key)] = maxi(1, int(raw_inputs[key]))
	if inputs.is_empty():
		var legacy: String = str(data.get("input_type", ""))
		if legacy != "":
			inputs[legacy] = maxi(1, int(data.get("input_qty", 1)))
	input_type = "" if inputs.is_empty() else str(inputs.keys()[0])

	max_input = maxi(1, int(data.get("max_input", 6)))
	max_output = maxi(1, int(data.get("max_output", 6)))
	body_color = Color(str(data.get("color", "#0284C7")))
	max_health = maxf(20.0, float(data.get("max_health", 100.0)))
	health = max_health
	wear_per_second = 0.0
	repair_cost = 0
	is_broken = false

	var pos_arr: Array = data.get("position", [0.0, 0.0, 0.0])
	if pos_arr.size() >= 3:
		position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))

	if is_node_ready():
		_apply_config()
		_add_machine_identity()
		_decorate_pad_icons()
		_apply_level_tier_visuals()
		_update_health_bar()
		if infinite_source:
			_setup_infinite_source_visuals()
		if play_pop:
			_play_pop_in()


func _setup_visuals() -> void:
	body_mesh.mesh = null
	body_mesh.position = Vector3.ZERO

	var model := _instantiate_model()
	if model != null:
		body_mesh.add_child(model)
		_has_model = true
		_collect_meshes(model, _model_meshes)
		_setup_beacon(model)
		_setup_animations(model)
		_cache_custom_machine_parts(model)
	else:
		# Respaldo: caja de color plano si el modelo no carga.
		var body_box := BoxMesh.new()
		body_box.size = Vector3(1.5, 1.3, 1.5)
		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = body_color
		body_mat.roughness = 0.82
		body_mat.metallic_specular = 0.15
		body_box.material = body_mat
		body_mesh.mesh = body_box
		body_mesh.position = Vector3(0.0, 0.65, 0.0)

	var b_shape := BoxShape3D.new()
	b_shape.size = Vector3(1.55, 1.45, 1.55)
	body_col.shape = b_shape
	body_col.position = Vector3(0.0, 0.72, 0.0)

	var zone_shape := BoxShape3D.new()
	zone_shape.size = Vector3(1.35, 1.4, 1.35)
	input_col.shape = zone_shape
	input_col.position = Vector3(0.0, 0.7, 0.0)
	output_col.shape = zone_shape
	output_col.position = Vector3(0.0, 0.7, 0.0)

	var rep_shape := BoxShape3D.new()
	rep_shape.size = Vector3(2.6, 1.4, 2.6)
	repair_col.shape = rep_shape
	repair_col.position = Vector3(0.0, 0.7, 0.0)

	var pad_tex: Texture2D = TextureLoader.from_file("res://assets/textures/tex_concrete.png")
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.90, 0.88, 0.84)
	rim_mat.roughness = 0.88
	rim_mat.metallic_specular = 0.08

	var in_pad_mesh := BoxMesh.new()
	in_pad_mesh.size = Vector3(1.22, 0.06, 1.22)
	var in_mat := StandardMaterial3D.new()
	in_mat.albedo_color = Color(0.26, 0.72, 0.96)
	if pad_tex != null:
		in_mat.albedo_texture = pad_tex
	in_mat.roughness = 0.88
	in_mat.metallic_specular = 0.08
	in_pad_mesh.material = in_mat
	input_pad.mesh = in_pad_mesh
	input_pad.position = Vector3(0.0, 0.120, 0.0)
	var in_rim := MeshInstance3D.new()
	var in_rim_box := BoxMesh.new()
	in_rim_box.size = Vector3(1.32, 0.04, 1.32)
	in_rim_box.material = rim_mat
	in_rim.mesh = in_rim_box
	in_rim.position = Vector3(0.0, -0.01, 0.0)
	input_pad.add_child(in_rim)

	var out_pad_mesh := BoxMesh.new()
	out_pad_mesh.size = Vector3(1.22, 0.06, 1.22)
	var out_mat := StandardMaterial3D.new()
	out_mat.albedo_color = Color(0.22, 0.80, 0.44)
	if pad_tex != null:
		out_mat.albedo_texture = pad_tex
	out_mat.roughness = 0.88
	out_mat.metallic_specular = 0.08
	out_pad_mesh.material = out_mat
	output_pad.mesh = out_pad_mesh
	output_pad.position = Vector3(0.0, 0.120, 0.0)
	var out_rim := MeshInstance3D.new()
	var out_rim_box := BoxMesh.new()
	out_rim_box.size = Vector3(1.32, 0.04, 1.32)
	out_rim_box.material = rim_mat
	out_rim.mesh = out_rim_box
	out_rim.position = Vector3(0.0, -0.01, 0.0)
	output_pad.add_child(out_rim)

	var in_off := Vector3(-1.42, 0.0, 0.0)
	var out_off := Vector3(0.0, 0.0, 1.45)
	var in_arr: Array = pending_data.get("input_offset", [])
	if in_arr.size() >= 3:
		in_off = Vector3(float(in_arr[0]), float(in_arr[1]), float(in_arr[2]))
	var out_arr: Array = pending_data.get("output_offset", [])
	if out_arr.size() >= 3:
		out_off = Vector3(float(out_arr[0]), float(out_arr[1]), float(out_arr[2]))
	input_zone.position = in_off
	output_zone.position = out_off
	input_stack.position = in_off + Vector3(0.0, 0.08, 0.0)
	output_stack.position = out_off + Vector3(0.0, 0.08, 0.0)

	# Barra de progreso 3D
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(1.4, 0.16, 0.16)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.15, 0.18, 0.22)
	bg_box.material = bg_mat
	progress_bg.mesh = bg_box
	progress_bg.position = Vector3(0.0, 1.92, 0.0)
	progress_bg.scale = Vector3(0.78, 0.58, 0.58)

	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(1.32, 0.12, 0.18)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(0.25, 0.72, 1.0)
	fill_mat.emission_enabled = true
	fill_mat.emission = Color(0.2, 0.55, 0.95)
	fill_mat.emission_energy_multiplier = 0.6
	fill_box.material = fill_mat
	progress_fill.mesh = fill_box
	progress_fill.scale = Vector3(0.01, 1.0, 1.0)

	# Barra de vida 3D
	var h_bg_box := BoxMesh.new()
	h_bg_box.size = Vector3(1.5, 0.14, 0.14)
	var h_bg_mat := StandardMaterial3D.new()
	h_bg_mat.albedo_color = Color(0.12, 0.12, 0.15)
	h_bg_box.material = h_bg_mat
	health_bg.mesh = h_bg_box
	health_bg.position = Vector3(0.0, 2.08, 0.0)
	health_bg.scale = Vector3(0.78, 0.55, 0.55)

	var h_fill_box := BoxMesh.new()
	h_fill_box.size = Vector3(1.42, 0.1, 0.16)
	var h_fill_mat := StandardMaterial3D.new()
	h_fill_mat.albedo_color = Color(0.25, 0.9, 0.35)
	h_fill_box.material = h_fill_mat
	health_fill.mesh = h_fill_box

	title_label.position = Vector3(0.0, 3.28, 0.0)
	title_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title_label.no_depth_test = false
	title_label.font_size = 30
	title_label.pixel_size = 0.0048
	title_label.outline_size = 11
	title_label.modulate = Color(1.0, 0.98, 0.92)
	title_label.outline_modulate = Color(0.10, 0.14, 0.22)

	repair_label.position = Vector3(0.0, 3.88, 0.0)
	repair_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	repair_label.font_size = 30
	repair_label.outline_size = 7
	repair_label.modulate = Color(1.0, 0.3, 0.25)
	repair_label.visible = false

	_apply_config()
	_update_health_bar()


	_setup_work_smoke()
	_setup_tap_and_badge()
	_add_machine_identity()


func _decorate_pad_icons() -> void:
	# Icono 3D profesional + etiqueta corta en los pads de entrada y salida de cada máquina
	if input_type != "" and not is_source:
		var in_qty: int = int(inputs.get(input_type, 1))
		var in_short: String = GameState.get_item_name(input_type).replace("Dona ", "").to_upper()
		_add_pad_badge(input_pad, input_type, ("×%d" % in_qty) if in_qty > 1 else in_short, Color(0.10, 0.24, 0.42))
	if output_type != "":
		var out_short: String = GameState.get_item_name(output_type).replace("Dona ", "").to_upper()
		_add_pad_badge(output_pad, output_type, out_short, Color(0.08, 0.28, 0.14))


func _add_pad_badge(pad: MeshInstance3D, item_type: String, label_txt: String, outline_col: Color) -> void:
	if pad == null or item_type == "":
		return
	var ic: Node3D = GameState.create_item_visual(item_type, Vector3(0.38, 0.16, 0.38), 0.55)
	ic.name = "PadIcon_" + item_type
	ic.position = Vector3(-0.18, 0.085, -0.18)
	ic.rotation_degrees = Vector3(22.0, 45.0, 0.0)
	pad.add_child(ic)

	var lbl := Label3D.new()
	lbl.name = "PadBadgeLabel"
	lbl.text = label_txt
	lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	lbl.position = Vector3(0.22, 0.055, 0.22)
	lbl.font_size = 26
	lbl.pixel_size = 0.0066
	lbl.outline_size = 11
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.outline_modulate = outline_col
	pad.add_child(lbl)


func _setup_tap_and_badge() -> void:
	var tap_area := Area3D.new()
	tap_area.input_ray_pickable = true
	var tap_col := CollisionShape3D.new()
	var tap_shape := BoxShape3D.new()
	tap_shape.size = Vector3(1.9, 1.8, 1.9)
	tap_col.shape = tap_shape
	tap_col.position = Vector3(0.0, 0.9, 0.0)
	tap_area.add_child(tap_col)
	tap_area.input_event.connect(func(_cam: Node, event: InputEvent, _pos: Vector3, _norm: Vector3, _idx: int) -> void:
		if _can_upgrade_self and not natural_zone and not is_source and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit(machine_id)
	)
	add_child(tap_area)

	_upgrade_badge = Sprite3D.new()
	_upgrade_badge.name = "UpgradeArrowBadge"
	_upgrade_badge.texture = TextureLoader.from_file("res://assets/ui/upgrade_arrow_badge.png")
	_upgrade_badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_upgrade_badge.no_depth_test = true
	_upgrade_badge.pixel_size = 0.0034
	_upgrade_badge.render_priority = 12
	_upgrade_badge.position = Vector3(0.0, 4.32, 0.0)
	_upgrade_badge.visible = false
	add_child(_upgrade_badge)


func _add_machine_identity() -> void:
	if machine_id == "":
		return
	if _has_model and str(pending_data.get("model", "")) != "":
		return
	if _identity_root != null and is_instance_valid(_identity_root):
		_identity_root.queue_free()
	_identity_root = Node3D.new()
	_identity_root.name = "MachineIdentity"
	body_mesh.add_child(_identity_root)
	var cream := Color(0.97, 0.83, 0.59)
	var metal := Color(0.58, 0.67, 0.69)
	var accent := body_color
	match machine_id:
		"flour_silo":
			_add_identity_cylinder(0.58, 0.86, Vector3(0.0, 0.86, 0.0), cream, "tex_cream_wall.png")
			_add_identity_cylinder(0.63, 0.10, Vector3(0.0, 1.34, 0.0), accent, "tex_steel.png")
			_add_identity_cylinder(0.12, 0.54, Vector3(0.25, 1.58, 0.0), metal, "tex_rust_metal.png")
			_add_identity_box(Vector3(0.16, 0.38, 0.66), Vector3(0.54, 0.77, 0.0), Color(0.88, 0.69, 0.35), "tex_hazard.png")
		"mixer":
			_add_identity_cylinder(0.50, 0.34, Vector3(0.0, 1.08, 0.0), Color(0.94, 0.76, 0.46), "tex_steel.png")
			_add_identity_cylinder(0.09, 0.66, Vector3(0.0, 1.42, 0.0), metal, "tex_rust_metal.png")
			_add_identity_box(Vector3(0.76, 0.10, 0.15), Vector3(0.0, 1.32, 0.0), accent, "tex_hazard.png")
			_add_identity_cylinder(0.20, 0.10, Vector3(0.0, 1.76, 0.0), Color(0.98, 0.87, 0.63), "tex_cream_tile.png")
		"oven":
			_add_identity_box(Vector3(0.84, 0.70, 0.76), Vector3(0.0, 1.08, 0.05), Color(0.82, 0.30, 0.24), "tex_rust_metal.png")
			_add_identity_box(Vector3(0.52, 0.34, 0.06), Vector3(0.0, 1.04, 0.47), Color(0.33, 0.22, 0.18), "tex_steel.png")
			_add_identity_box(Vector3(0.26, 0.36, 0.12), Vector3(0.0, 1.83, -0.08), metal, "tex_steel.png")
			_add_identity_cylinder(0.10, 0.18, Vector3(0.0, 2.08, -0.08), Color(0.30, 0.28, 0.27), "tex_concrete.png")
		"glazer":
			_add_identity_box(Vector3(1.02, 0.24, 0.78), Vector3(0.0, 1.52, 0.0), Color(0.96, 0.55, 0.68), "tex_pink_wall.png")
			for nozzle_x in [-0.30, 0.0, 0.30]:
				_add_identity_cylinder(0.045, 0.30, Vector3(nozzle_x, 1.26, 0.24), Color(0.95, 0.92, 0.80), "tex_steel.png")
			_add_identity_box(Vector3(0.15, 0.32, 0.10), Vector3(0.48, 1.22, -0.20), accent, "tex_hazard.png")
		"decorator":
			_add_identity_cylinder(0.52, 0.12, Vector3(0.0, 1.62, 0.0), Color(0.98, 0.81, 0.30), "tex_cream_tile.png")
			_add_identity_cylinder(0.08, 0.74, Vector3(0.0, 1.96, 0.0), metal, "tex_steel.png")
			for sprinkle_x in [-0.33, -0.11, 0.11, 0.33]:
				_add_identity_box(Vector3(0.07, 0.23, 0.07), Vector3(sprinkle_x, 1.48, 0.0), Color(0.98, 0.54, 0.30) if sprinkle_x < 0.0 else Color(0.50, 0.75, 0.88), "tex_rust_metal.png")


func _add_identity_box(size: Vector3, pos: Vector3, tint: Color, texture_file: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_identity_mesh(mesh, pos, tint, texture_file)


func _add_identity_cylinder(radius: float, height: float, pos: Vector3, tint: Color, texture_file: String) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	_add_identity_mesh(mesh, pos, tint, texture_file)


func _add_identity_mesh(mesh: Mesh, pos: Vector3, tint: Color, texture_file: String) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.62
	mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	var texture_path := "res://assets/textures/" + texture_file
	mat.albedo_texture = TextureLoader.from_file(texture_path)
	mesh.surface_set_material(0, mat)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	_identity_root.add_child(instance)


func _setup_work_smoke() -> void:
	_work_smoke = CPUParticles3D.new()
	_work_smoke.amount = 8
	_work_smoke.lifetime = 0.85
	_work_smoke.emitting = false
	_work_smoke.direction = Vector3(0.0, 1.0, 0.0)
	_work_smoke.spread = 22.0
	_work_smoke.initial_velocity_min = 0.9
	_work_smoke.initial_velocity_max = 1.6
	_work_smoke.gravity = Vector3(0.0, 0.25, 0.0)
	var puff := SphereMesh.new()
	puff.radius = 0.11
	puff.height = 0.22
	puff.radial_segments = 6
	puff.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.96, 0.98)
	mat.roughness = 0.9
	puff.material = mat
	_work_smoke.mesh = puff
	_work_smoke.position = Vector3(0.0, 1.55, 0.0)
	add_child(_work_smoke)


func _apply_config() -> void:
	var short: String = _short_title(machine_title)
	var out_name: String = GameState.get_item_name(output_type) if output_type != "" else ""
	if inputs.is_empty():
		title_label.text = "%s\n→ %s" % [short, out_name]
	else:
		var in_name: String = GameState.get_item_name(input_type)
		title_label.text = "%s\n%s → %s" % [short, in_name, out_name]
	_set_body_color(body_color)
	var has_input: bool = not inputs.is_empty()
	input_zone.visible = has_input
	input_zone.monitoring = has_input
	input_stack.visible = has_input

	_can_upgrade_self = int(pending_data.get("upgrade_base_price", 0)) > 0
	_max_upgrade_level = int(pending_data.get("max_level", 5))
	if pending_data.has("input_world_pos"):
		input_zone.global_position = pending_data["input_world_pos"]
		input_stack.global_position = pending_data["input_world_pos"] + Vector3(0.0, 0.08, 0.0)
	if pending_data.has("output_world_pos"):
		output_zone.global_position = pending_data["output_world_pos"]
		output_stack.global_position = pending_data["output_world_pos"] + Vector3(0.0, 0.08, 0.0)

	if _output_preview != null and is_instance_valid(_output_preview):
		_output_preview.queue_free()
		_output_preview = null
	if output_type != "":
		_output_preview = GameState.create_item_visual(output_type, Vector3(0.55, 0.24, 0.55), 0.35)
		_output_preview.position = Vector3(0.0, 2.48, 0.0)
		_output_preview.scale = Vector3(0.86, 0.86, 0.86)
		add_child(_output_preview)


func _short_title(full_title: String) -> String:
	var base := full_title
	for suffix in [" Turbo", " Robusta", " Directa"]:
		if base.ends_with(suffix):
			base = base.substr(0, base.length() - suffix.length())
			break
	const SHORT := {
		"Taller de Cascos": "Cascos",
		"Forja de Armas": "Armas",
		"Prensa de Blindaje": "Blindaje",
		"Banco de Cohetes": "Cohetes",
		"Ensambladora de Vehículos": "Vehículos",
		"Fábrica de Tanques": "Tanques",
		"Laboratorio de Energía": "Energía",
		"Forja Láser": "Láser",
		"Montículo de Chatarra": "Chatarra",
		"Restos de Motor": "Motores",
		"Tanque Quemado": "Blindaje",
		"Robot Caído": "Núcleos",
	}
	if SHORT.has(base):
		return str(SHORT[base])
	return base


func _set_body_color(col: Color) -> void:
	if _has_model:
		_tint_accents(col)
		return
	if body_mesh.mesh == null:
		return
	var mat := body_mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if mat != null:
		mat.albedo_color = col


## --- Modelo, acentos de color y baliza -------------------------------------

func _model_path() -> String:
	var model_id: String = str(pending_data.get("model", ""))
	if model_id == "":
		return "res://assets/models/machine.glb"
	if not model_id.ends_with(".glb"):
		model_id += ".glb"
	return "res://assets/models/" + model_id


func _instantiate_model() -> Node3D:
	var path := _model_path()
	if not _model_cache.has(path):
		var gltf := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path(path)
		if gltf.append_from_file(abs_path, gltf_state) != OK:
			push_warning("No se pudo cargar " + path + ", usando caja.")
			return null
		var gen_m := gltf.generate_scene(gltf_state)
		if gen_m != null:
			GameState.normalize_scene_materials(gen_m)
		_model_cache[path] = gen_m
	if _model_cache[path] == null:
		return null
	return (_model_cache[path] as Node3D).duplicate() as Node3D


func _collect_meshes(root: Node, out: Array[MeshInstance3D]) -> void:
	if root is MeshInstance3D:
		out.append(root)
	for child in root.get_children():
		_collect_meshes(child, out)


## Recorre las superficies y recolorea solo los materiales de acento azul,
## así cada tipo de máquina conserva su color de configuración.
func _tint_accents(col: Color) -> void:
	var nm := StandardMaterial3D.new()
	nm.albedo_color = col
	nm.roughness = 0.80
	nm.metallic_specular = 0.18
	for mi in _model_meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in range(mesh.get_surface_count()):
			var m := mesh.surface_get_material(i)
			if m == null:
				continue
			if m.resource_name.contains("Blue") or m.resource_name.contains("Accent"):
				mi.set_surface_override_material(i, nm)


func _setup_beacon(model: Node3D) -> void:
	var beacon := model.find_child("BeaconDome", true, false) as MeshInstance3D
	if beacon != null:
		_beacon_mat = StandardMaterial3D.new()
		_beacon_mat.albedo_color = BEACON_GREEN
		_beacon_mat.emission_enabled = true
		_beacon_mat.emission = BEACON_GREEN
		_beacon_mat.emission_energy_multiplier = 0.35
		_beacon_mat.roughness = 0.55
		beacon.material_override = _beacon_mat

		_alarm_light = OmniLight3D.new()
		_alarm_light.light_color = BEACON_GREEN
		_alarm_light.light_energy = 0.0
		_alarm_light.omni_range = 2.6
		_alarm_light.omni_attenuation = 1.4
		_alarm_light.position = beacon.get_aabb().get_center() + Vector3(0.0, 0.16, 0.0)
		body_mesh.add_child(_alarm_light)


## --- Animaciones del modelo ----------------------------------------------

func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _setup_animations(model: Node3D) -> void:
	_anim_player = _find_animation_player(model)
	if _anim_player == null:
		return
	for anim_name in _anim_player.get_animation_list():
		var anim := _anim_player.get_animation(anim_name)
		if anim != null:
			anim.loop_mode = Animation.LOOP_LINEAR
	_play_anim("idle")


func _cache_custom_machine_parts(model: Node3D) -> void:
	_anim_parts.clear()
	if model == null:
		return
	const PART_NAMES := [
		"Whisk", "Turntable", "SprinkleArm", "GlazeWaterfall", "OvenGlow",
		"RollerL", "RollerR", "CrankGear", "HopperCorn",
		"CrankWheel", "RollerPress", "HopperBerries", "PulpDrop",
		"RoasterDrum", "FireGlow", "PressHead", "ScrewSpin",
		"TruffleWheel", "RibbonSpool", "ClawArm",
	]
	for pname in PART_NAMES:
		var node := model.find_child(pname, true, false)
		if node != null:
			_anim_parts[pname] = node
	var og := _anim_parts.get("OvenGlow") as MeshInstance3D
	if og != null and og.mesh != null:
		var omat := og.mesh.surface_get_material(0) as StandardMaterial3D
		if omat != null and omat.emission_enabled:
			_anim_parts["OvenGlowMat"] = omat
	var fg := _anim_parts.get("FireGlow") as MeshInstance3D
	if fg != null and fg.mesh != null:
		var fmat := fg.get_active_material(0) as StandardMaterial3D
		if fmat != null and fmat.emission_enabled:
			_anim_parts["FireGlowMat"] = fmat


func _animate_custom_machine_parts(delta: float) -> void:
	var whisk := _anim_parts.get("Whisk") as Node3D
	if whisk != null:
		whisk.rotate_y(delta * 9.0)
	var turntable := _anim_parts.get("Turntable") as Node3D
	if turntable != null:
		turntable.rotate_y(delta * 3.5)
	var arm := _anim_parts.get("SprinkleArm") as Node3D
	if arm != null:
		arm.position.y = 1.50 + sin(_blink_t * 10.0) * 0.08
	var wf := _anim_parts.get("GlazeWaterfall") as Node3D
	if wf != null:
		wf.scale.y = 0.85 + sin(_blink_t * 8.0) * 0.18
	var omat := _anim_parts.get("OvenGlowMat") as StandardMaterial3D
	if omat != null:
		omat.emission_energy_multiplier = 0.65 + sin(_blink_t * 6.0) * 0.35
	var roller_l := _anim_parts.get("RollerL") as Node3D
	var roller_r := _anim_parts.get("RollerR") as Node3D
	if roller_l != null:
		roller_l.rotate_z(delta * 8.5)
	if roller_r != null:
		roller_r.rotate_z(-delta * 8.5)
	var crank := _anim_parts.get("CrankGear") as Node3D
	if crank != null:
		crank.rotate_x(delta * 6.0)
	var hcorn := _anim_parts.get("HopperCorn") as Node3D
	if hcorn != null:
		hcorn.position.y = 1.12 + absf(sin(_blink_t * 14.0)) * 0.10
		hcorn.rotate_y(delta * 3.2)
	# Animaciones propias de strawberry_juicer.glb (Heladería Pop)
	var crank_wheel := _anim_parts.get("CrankWheel") as Node3D
	if crank_wheel != null:
		crank_wheel.rotate_x(delta * 5.2)
	var roller_press := _anim_parts.get("RollerPress") as Node3D
	if roller_press != null:
		roller_press.rotate_x(delta * 7.8)
	var hberries := _anim_parts.get("HopperBerries") as Node3D
	if hberries != null:
		hberries.position.y = 1.62 + absf(sin(_blink_t * 12.0)) * 0.08
		hberries.rotate_y(delta * 2.4)
	var pulp_drop := _anim_parts.get("PulpDrop") as Node3D
	if pulp_drop != null:
		pulp_drop.position.y = 0.16 - fposmod(_blink_t * 1.4, 0.24)
	# Animaciones propias de cacao_roaster.glb (Chocolatería Real)
	var rdrum := _anim_parts.get("RoasterDrum") as Node3D
	if rdrum != null:
		rdrum.rotate_x(delta * 2.8)
	var fmat := _anim_parts.get("FireGlowMat") as StandardMaterial3D
	if fmat != null:
		fmat.emission_energy_multiplier = 1.6 + sin(_blink_t * 9.0) * 0.65
	# Animaciones propias de choco_bar_press.glb / choco_truffle_wheel.glb / choco_gift_atelier.glb
	var press_head := _anim_parts.get("PressHead") as Node3D
	if press_head != null:
		press_head.position.y = 0.80 + absf(sin(_blink_t * 3.4)) * 0.28
	var screw_spin := _anim_parts.get("ScrewSpin") as Node3D
	if screw_spin != null:
		screw_spin.rotate_y(delta * 4.0)
	var twheel := _anim_parts.get("TruffleWheel") as Node3D
	if twheel != null:
		twheel.rotate_x(delta * 2.4)
	var rspool := _anim_parts.get("RibbonSpool") as Node3D
	if rspool != null:
		rspool.rotate_z(delta * 3.2)
	var claw := _anim_parts.get("ClawArm") as Node3D
	if claw != null:
		claw.position.y = 1.24 + sin(_blink_t * 4.8) * 0.14
		claw.rotation.z = sin(_blink_t * 3.2) * 0.12


func _play_anim(anim_name: String) -> void:
	if _anim_player == null or _anim_state == anim_name:
		return
	var resolved := ""
	if _anim_player.has_animation(anim_name):
		resolved = anim_name
	else:
		for anim in _anim_player.get_animation_list():
			if anim_name in anim:
				resolved = anim
				break
	if resolved == "":
		return
	_anim_state = anim_name
	_anim_player.play(resolved, 0.2)


func _update_model_anim() -> void:
	if _anim_player == null:
		return
	if is_broken:
		_play_anim("idle")
	elif _producing:
		if _anim_player.has_animation("work") or _has_anim_containing("work"):
			_play_anim("work")
		else:
			_play_anim("idle")
	else:
		_play_anim("idle")


func _has_anim_containing(text: String) -> bool:
	for anim in _anim_player.get_animation_list():
		if text in anim:
			return true
	return false


func _set_alarm(active: bool) -> void:
	if _beacon_mat == null:
		return
	var col: Color = BEACON_RED if active else BEACON_GREEN
	_beacon_mat.albedo_color = col
	_beacon_mat.emission = col
	if _alarm_light != null:
		_alarm_light.light_color = col
		if not active:
			_alarm_light.light_energy = 0.0


## Parpadeo de la baliza: lento en reposo, rápido mientras produce, urgente si está rota.
func _update_beacon(delta: float) -> void:
	if _beacon_mat == null:
		return
	_blink_t += delta
	if is_broken:
		var k: float = 0.5 + 0.5 * sin(_blink_t * 11.0)
		_beacon_mat.emission_energy_multiplier = 0.45 + k * 1.35
		if _alarm_light != null:
			_alarm_light.light_energy = 0.25 + k * 0.9
	elif _producing:
		var k2: float = 0.5 + 0.5 * sin(_blink_t * 6.5)
		_beacon_mat.emission_energy_multiplier = 0.35 + k2 * 0.75
		if _alarm_light != null:
			_alarm_light.light_energy = k2 * 0.4
	else:
		var k3: float = 0.5 + 0.5 * sin(_blink_t * 1.6)
		_beacon_mat.emission_energy_multiplier = 0.25 + k3 * 0.25
		if _alarm_light != null:
			_alarm_light.light_energy = 0.0


func _play_pop_in() -> void:
	scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.15, 1.15, 1.15), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.1)


func _process(delta: float) -> void:
	_update_beacon(delta)

	if _output_preview != null and is_instance_valid(_output_preview):
		_output_preview.rotate_y(delta * 1.6)
		_output_preview.position.y = 2.48 + sin(_blink_t * 2.8) * 0.05
	if _crown_node != null and is_instance_valid(_crown_node):
		_crown_node.rotate_y(delta * 1.6)
	if _drone_node != null and is_instance_valid(_drone_node):
		_drone_node.position = Vector3(cos(_blink_t * 2.6) * 0.92, 2.08 + sin(_blink_t * 4.0) * 0.08, sin(_blink_t * 2.6) * 0.92)
		_drone_node.rotate_y(delta * 4.0)
	if _work_smoke != null:
		_work_smoke.emitting = _producing and not is_broken
	if _producing and not is_broken:
		var pulse: float = sin(_blink_t * 7.5) * 0.030
		var lvl_sc: float = _get_level_scale()
		body_mesh.scale = Vector3(lvl_sc * (1.0 + pulse), lvl_sc * (1.0 - pulse * 1.2), lvl_sc * (1.0 + pulse))
		_animate_custom_machine_parts(delta)
	elif not _reconstructing:
		var rest_sc: float = _get_level_scale()
		var target_v := Vector3(rest_sc, rest_sc, rest_sc)
		if not body_mesh.scale.is_equal_approx(target_v):
			body_mesh.scale = body_mesh.scale.lerp(target_v, clampf(delta * 10.0, 0.0, 1.0))
	if _sign_holder != null:
		GameState.animate_sign_board(_sign_holder, _blink_t, 2.75)
	if _upgrade_badge_cooldown > 0.0:
		_upgrade_badge_cooldown = maxf(0.0, _upgrade_badge_cooldown - delta)
	if _upgrade_badge != null:
		var can_afford_upg: bool = (
			_can_upgrade_self
			and not natural_zone
			and not is_source
			and _upgrade_badge_cooldown <= 0.0
			and GameState.get_machine_level(machine_id) < _max_upgrade_level
			and GameState.money >= GameState.get_machine_upgrade_price(machine_id, false)
		)
		_upgrade_badge.visible = can_afford_upg
		if can_afford_upg:
			var bob_y: float = 4.32 + sin(_blink_t * 5.2) * 0.14
			var pulse_s: float = 1.0 + sin(_blink_t * 5.2) * 0.08
			_upgrade_badge.position.y = bob_y
			_upgrade_badge.scale = Vector3(pulse_s, pulse_s, pulse_s)
	_handle_player_transfers(delta)
	if is_broken:
		_producing = false
		_update_model_anim()
		if GameState.auto_repair_enabled:
			_auto_repair_timer += delta
			if _auto_repair_timer >= 2.5:
				_auto_repair_timer = 0.0
				_repair_complete()
				_spawn_pop_text("AUTO-FIX", Color(0.32, 0.96, 0.62), global_position + Vector3(0.0, 2.2, 0.0))
				return
		_handle_repair(delta)
		return
	_auto_repair_timer = 0.0
	if _turbo_timer > 0.0:
		_turbo_timer = maxf(0.0, _turbo_timer - delta)
	_handle_production(delta)
	_update_model_anim()


func _handle_repair(delta: float) -> void:
	if _player_in_repair == null:
		_repair_stand_t = 0.0
		return
	if _player_in_repair is CharacterBody3D:
		var pv: Vector3 = (_player_in_repair as CharacterBody3D).velocity
		if (pv.x * pv.x + pv.z * pv.z) >= 0.09:
			_repair_stand_t = 0.0
			return
	if _repair_stand_t < 0.22:
		_repair_stand_t += delta
		return
	_repair_try_timer -= delta
	if _repair_try_timer > 0.0:
		return
	_repair_try_timer = 0.25

	if repair_cost <= 0 or GameState.money >= repair_cost:
		if repair_cost > 0:
			GameState.spend_money(repair_cost)
		_repair_complete()
	else:
		repair_label.text = "REPARAR $" + GameState.format_money(repair_cost)


func _repair_complete() -> void:
	is_broken = false
	health = max_health
	repair_label.visible = false
	_set_body_color(body_color)
	_set_alarm(false)
	_update_health_bar()
	activate_turbo(8.0)
	_play_sfx("repair")
	Input.vibrate_handheld(35)
	_pulse_body()


func _count_input(item_type: String) -> int:
	var count: int = 0
	for it in input_items:
		if it == item_type:
			count += 1
	return count


func _handle_player_transfers(delta: float) -> void:
	if _player_in_input == null and _player_in_output == null:
		return

	_sfx_transfer_cd = maxf(0.0, _sfx_transfer_cd - delta)
	_transfer_timer -= delta
	if _transfer_timer > 0.0:
		return
	_transfer_timer = 0.07

	if _player_in_input != null and not inputs.is_empty():
		for item_type in inputs.keys():
			if _player_in_input.has_method("has_item") and _player_in_input.has_item(item_type):
				var taken: String = _player_in_input.take_item(item_type)
				if taken != "":
					GameState.spawn_item_arc(
						get_parent(),
						taken,
						_player_in_input.global_position + Vector3(0.0, 1.1, 0.0),
						input_stack.global_position + Vector3(0.0, 0.25, 0.0),
						0.22
					)
					input_items.append(taken)
					_rebuild_stack(input_stack, input_items)
					if _sfx_transfer_cd <= 0.0:
						_sfx_transfer_cd = 0.14
						_play_sfx("drop", randf_range(0.92, 1.08), -5.0)
					_bounce_pad(input_pad)
				break

	if _player_in_output != null and output_type != "" and (infinite_source or output_items.size() > 0):
		if _player_in_output.has_method("can_pick_up") and _player_in_output.can_pick_up(output_type):
			var item_out: String = output_type if infinite_source else output_items.pop_back()
			GameState.spawn_item_arc(
				get_parent(),
				item_out,
				output_stack.global_position + Vector3(0.0, 0.25, 0.0),
				_player_in_output.global_position + Vector3(0.0, 1.2, 0.0),
				0.20
			)
			_player_in_output.add_item(item_out)
			if not infinite_source:
				_rebuild_stack(output_stack, output_items)
			if _sfx_transfer_cd <= 0.0:
				_sfx_transfer_cd = 0.14
				_play_sfx("pickup", randf_range(0.92, 1.08), -5.0)
			_bounce_pad(output_pad)
			_spawn_pop_text("+1", Color(0.22, 0.92, 0.48), output_zone.global_position)


func _can_produce() -> bool:
	if inputs.is_empty():
		return true
	for item_type in inputs.keys():
		if _count_input(item_type) < int(inputs[item_type]):
			return false
	return true


func _consume_inputs() -> void:
	for item_type in inputs.keys():
		var remaining: int = int(inputs[item_type])
		while remaining > 0:
			var idx: int = input_items.find(item_type)
			if idx == -1:
				break
			input_items.remove_at(idx)
			remaining -= 1
	_rebuild_stack(input_stack, input_items)


func _handle_production(delta: float) -> void:
	if infinite_source:
		progress_bg.visible = false
		_producing = false
		return
	if not _can_produce():
		progress_bg.visible = false
		_progress_timer = 0.0
		_producing = false
		return

	progress_bg.visible = true
	_producing = true
	var dyn_spd: float = 1.0
	if GameState.active_dynamics != null and is_instance_valid(GameState.active_dynamics) and GameState.active_dynamics.has_method("get_machine_speed_bonus"):
		dyn_spd = float(GameState.active_dynamics.call("get_machine_speed_bonus"))
	var effective_time: float = maxf(0.20, process_time / (GameState.machine_speed_mult * GameState.get_machine_speed_mult(machine_id) * dyn_spd))
	if _turbo_timer > 0.0:
		effective_time = maxf(0.14, effective_time * 0.5)
	_progress_timer += delta
	var ratio: float = clampf(_progress_timer / effective_time, 0.02, 1.0)
	progress_fill.scale = Vector3(ratio, 1.0, 1.0)

	if _progress_timer >= effective_time:
		_progress_timer = 0.0
		if not inputs.is_empty():
			_consume_inputs()
		var dyn_out: int = 0
		if GameState.active_dynamics != null and is_instance_valid(GameState.active_dynamics) and GameState.active_dynamics.has_method("get_output_bonus"):
			dyn_out = int(GameState.active_dynamics.call("get_output_bonus"))
		var total_out: int = output_qty + GameState.machine_output_bonus + dyn_out
		for i in range(total_out):
			if output_items.size() < (max_output + GameState.machine_cap_bonus + GameState.get_machine_cap_bonus(machine_id)):
				output_items.append(output_type)
		GameState.spawn_item_arc(
			get_parent(),
			output_type,
			global_position + Vector3(0.0, 1.05, 0.0),
			output_stack.global_position + Vector3(0.0, 0.25, 0.0),
			0.24
		)
		_rebuild_stack(output_stack, output_items)
		_pulse_body()
		_spawn_produce_puff()
		if output_type == GameState.get_raw_sellable_item():
			GameState.report_mission_event("produce_masa", total_out)
		# Solo suena suavemente si el jugador está junto a la máquina (evita pitidos al aire!)
		if _cached_player == null or not is_instance_valid(_cached_player):
			_cached_player = get_tree().get_first_node_in_group("player") as Node3D
		if _cached_player != null and _cached_player.global_position.distance_to(global_position) <= 5.5:
			_play_sfx("produce", randf_range(0.94, 1.05), -11.0)


func _break_machine() -> void:
	is_broken = true
	_producing = false
	progress_bg.visible = false
	_set_body_color(Color(0.55, 0.18, 0.18))
	_set_alarm(true)
	repair_label.text = "¡REPARAR! $" + GameState.format_money(repair_cost)
	repair_label.visible = true
	_play_sfx("break")


func _update_health_bar() -> void:
	health_bg.visible = false


func activate_turbo(duration: float = 8.0) -> void:
	_turbo_timer = maxf(_turbo_timer, duration)
	_spawn_pop_text("¡TURBO ×2!", Color(1.0, 0.88, 0.22), global_position + Vector3(0.0, 2.55, 0.0))


func _on_machine_upgraded(upgraded_id: String) -> void:
	if upgraded_id != machine_id:
		return
	activate_turbo(8.0)
	# Oculta de inmediato la flecha verde tras mejorar (y durante 18 s si aún sobra dinero)
	_upgrade_badge_cooldown = 18.0
	if _upgrade_badge != null:
		_upgrade_badge.visible = false
	play_upgrade_reconstruction()


func _get_level_scale() -> float:
	var lvl: int = GameState.get_machine_level(machine_id)
	return 1.0 + clampf(float(maxi(0, lvl - 1)) * 0.01, 0.0, 0.09)


func play_upgrade_reconstruction() -> void:
	_reconstructing = true
	var lvl: int = GameState.get_machine_level(machine_id)
	var final_sc: float = _get_level_scale()
	title_label.text = "%s · Nv.%d" % [machine_title.to_upper(), lvl]
	_play_sfx("upgrade")
	_spawn_upgrade_particles()
	_spawn_pop_text("¡NV.%d!" % lvl, Color(1.0, 0.88, 0.24), global_position + Vector3(0.0, 1.4, 0.0))

	var tw := create_tween()
	tw.tween_property(body_mesh, "scale", Vector3(final_sc * 1.24, final_sc * 0.42, final_sc * 1.24), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(body_mesh, "rotation:y", body_mesh.rotation.y + TAU, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(body_mesh, "scale", Vector3(final_sc * 0.88, final_sc * 1.32, final_sc * 0.88), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(body_mesh, "scale", Vector3(final_sc, final_sc, final_sc), 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_reconstructing = false
		body_mesh.rotation.y = 0.0
		_apply_level_tier_visuals()
	)


func _on_global_pad_purchased(_pd: Dictionary) -> void:
	_apply_global_upgrade_visuals()


func _apply_global_upgrade_visuals() -> void:
	if is_source or natural_zone:
		return
	var old_g := body_mesh.get_node_or_null("GlobalUpgrades")
	if old_g != null:
		body_mesh.remove_child(old_g)
		old_g.queue_free()
	var g := Node3D.new()
	g.name = "GlobalUpgrades"
	body_mesh.add_child(g)
	# Turbo velocidad global: difusores celeste brillante en los lados.
	if GameState.machine_speed_mult > 1.02:
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.24, 0.86, 1.0); tmat.emission_enabled = true; tmat.emission = Color(0.18, 0.78, 1.0); tmat.emission_energy_multiplier = 0.50
		for sx in [-0.88, 0.88]:
			var vent := MeshInstance3D.new()
			var vb := CylinderMesh.new(); vb.top_radius = 0.14; vb.bottom_radius = 0.18; vb.height = 0.48; vb.material = tmat
			vent.mesh = vb; vent.position = Vector3(sx, 0.88, -0.35); vent.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			g.add_child(vent)
	# Doble/Triple tanda (machine_output_bonus > 0): tolva dorada doble frontal.
	if GameState.machine_output_bonus > 0:
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(1.0, 0.82, 0.20); gmat.metallic = 0.62; gmat.roughness = 0.28
		var bar := MeshInstance3D.new()
		var bb := BoxMesh.new(); bb.size = Vector3(0.86, 0.20, 0.26); bb.material = gmat
		bar.mesh = bb; bar.position = Vector3(0.0, 1.62, 0.42)
		g.add_child(bar)
		for hx in [-0.26, 0.26]:
			var noz := MeshInstance3D.new()
			var nm := CylinderMesh.new(); nm.top_radius = 0.10; nm.bottom_radius = 0.14; nm.height = 0.24; nm.material = gmat
			noz.mesh = nm; noz.position = Vector3(hx, 1.78, 0.42)
			g.add_child(noz)
	# Bandejas/Tolvas XXL (machine_cap_bonus > 0): depósito lateral reforzado.
	if GameState.machine_cap_bonus > 0:
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.76, 0.80, 0.86); bmat.metallic = 0.45; bmat.roughness = 0.36
		var bin := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.42, 0.72, 0.64); bm.material = bmat
		bin.mesh = bm; bin.position = Vector3(0.0, 0.56, -0.92)
		g.add_child(bin)
	# Desgaste reducido (wear_mult < 0.99): escudos cromados frontales.
	if GameState.wear_mult < 0.99:
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(0.86, 0.90, 0.94); cmat.metallic = 0.72; cmat.roughness = 0.24
		for sx in [-0.58, 0.58]:
			var plate := MeshInstance3D.new()
			var pm := BoxMesh.new(); pm.size = Vector3(0.18, 0.76, 0.08); pm.material = cmat
			plate.mesh = pm; plate.position = Vector3(sx, 0.62, 0.72)
			g.add_child(plate)
	_drone_node = null
	# Auto-reparación activa: mini dron esmeralda giratorio.
	if GameState.auto_repair_enabled:
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.22, 0.96, 0.56); emat.emission_enabled = true; emat.emission = Color(0.18, 0.92, 0.50); emat.emission_energy_multiplier = 0.75
		var drone := Node3D.new()
		drone.name = "AutoRepairDrone"
		drone.position = Vector3(0.92, 2.08, 0.0)
		g.add_child(drone)
		_drone_node = drone
		var core := MeshInstance3D.new()
		var cs := SphereMesh.new(); cs.radius = 0.14; cs.height = 0.28; cs.material = emat
		core.mesh = cs; drone.add_child(core)
		var ring := MeshInstance3D.new()
		var rt := TorusMesh.new(); rt.inner_radius = 0.18; rt.outer_radius = 0.23; rt.material = emat
		ring.mesh = rt; drone.add_child(ring)


func _apply_level_tier_visuals() -> void:
	var old_tier := body_mesh.get_node_or_null("TierVisuals")
	_crown_node = null
	if old_tier != null:
		body_mesh.remove_child(old_tier)
		old_tier.queue_free()
	var lvl: int = GameState.get_machine_level(machine_id)
	if lvl <= 1 or is_source or natural_zone:
		return
	var tier := Node3D.new()
	tier.name = "TierVisuals"
	body_mesh.add_child(tier)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.95, 0.74, 0.18)
	gold.metallic = 0.56; gold.roughness = 0.30
	var glow_col := Color(1.0, 0.80, 0.22) if lvl >= 10 else Color(0.28, 0.88, 1.0)
	var accent_glow := StandardMaterial3D.new()
	accent_glow.albedo_color = glow_col
	accent_glow.emission_enabled = true; accent_glow.emission = glow_col; accent_glow.emission_energy_multiplier = 0.55

	# Nv.2+: zócalo dorado bajo y limpio bajo la máquina (cero cortes con el modelo 3D)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(1.84, 0.06, 1.48); bm.material = gold
	base.mesh = bm; base.position = Vector3(0.0, 0.03, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tier.add_child(base)

	# Nv.3+: remaches de bronce en las 4 esquinas del zócalo
	if lvl >= 3:
		for sx in [-0.86, 0.86]:
			for sz in [-0.68, 0.68]:
				var stud := MeshInstance3D.new()
				var sm := SphereMesh.new(); sm.radius = 0.075; sm.height = 0.12; sm.material = gold
				stud.mesh = sm; stud.position = Vector3(sx, 0.09, sz)
				tier.add_child(stud)

	# Nv.4+: farolillos/postes bajos dorados en las esquinas del zócalo (sin tapar ni atravesar el cuerpo)
	if lvl >= 4:
		for sx in [-0.86, 0.86]:
			for sz in [-0.68, 0.68]:
				var post := MeshInstance3D.new()
				var pm := CylinderMesh.new(); pm.top_radius = 0.045; pm.bottom_radius = 0.06; pm.height = 0.20; pm.material = gold
				post.mesh = pm; post.position = Vector3(sx, 0.16, sz)
				tier.add_child(post)
				var orb := MeshInstance3D.new()
				var om := SphereMesh.new(); om.radius = 0.055; om.height = 0.11; om.material = accent_glow if lvl >= 6 else gold
				orb.mesh = om; orb.position = Vector3(sx, 0.29, sz)
				tier.add_child(orb)

	# Nv.6+: ribete luminoso fino a ras del suelo (reemplaza la placa celeste que cortaba la máquina!)
	if lvl >= 6:
		var rim := MeshInstance3D.new()
		var rb := BoxMesh.new(); rb.size = Vector3(1.92, 0.028, 1.56); rb.material = accent_glow
		rim.mesh = rb; rim.position = Vector3(0.0, 0.022, 0.0)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tier.add_child(rim)

	# Nv.8+: 4 gemas-estrella orbitando suavemente fuera de la base
	if lvl >= 8:
		var orbit := Node3D.new(); orbit.name = "CrownRing"; orbit.position = Vector3(0.0, 0.34, 0.0)
		tier.add_child(orbit)
		_crown_node = orbit
		for gi in range(4):
			var ang: float = float(gi) * (TAU / 4.0)
			var gem := MeshInstance3D.new()
			var gm := BoxMesh.new(); gm.size = Vector3(0.11, 0.11, 0.11); gm.material = accent_glow
			gem.mesh = gm
			gem.position = Vector3(cos(ang) * 1.12, 0.0, sin(ang) * 0.96)
			gem.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			orbit.add_child(gem)

	# Nv.10 (MÁX): aura circular dorada apoyada en el suelo alrededor del pedestal
	if lvl >= 10:
		var halo := MeshInstance3D.new()
		var hm := TorusMesh.new(); hm.inner_radius = 1.08; hm.outer_radius = 1.16; hm.rings = 28; hm.ring_segments = 8; hm.material = gold
		halo.mesh = hm; halo.position = Vector3(0.0, 0.032, 0.0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tier.add_child(halo)


func _spawn_upgrade_particles() -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.92
	burst.amount = 22
	burst.lifetime = 0.65
	burst.direction = Vector3(0.0, 1.0, 0.0)
	burst.spread = 70.0
	burst.initial_velocity_min = 2.6
	burst.initial_velocity_max = 5.2
	burst.gravity = Vector3(0.0, -7.0, 0.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.16, 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.86, 0.24)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.78, 0.18)
	mat.emission_energy_multiplier = 0.55
	bm.material = mat
	burst.mesh = bm
	get_parent().add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 1.15, 0.0)
	burst.emitting = true
	get_tree().create_timer(0.9).timeout.connect(burst.queue_free)


func _spawn_produce_puff() -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.85
	puff.amount = 6
	puff.lifetime = 0.42
	puff.direction = Vector3(0.0, 1.0, 0.0)
	puff.spread = 55.0
	puff.initial_velocity_min = 1.2
	puff.initial_velocity_max = 2.2
	puff.gravity = Vector3(0.0, -3.5, 0.0)
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = body_color.lightened(0.28)
	mat.roughness = 0.72
	sm.material = mat
	puff.mesh = sm
	get_parent().add_child(puff)
	puff.global_position = output_stack.global_position + Vector3(0.0, 0.45, 0.0)
	puff.emitting = true
	get_tree().create_timer(0.6).timeout.connect(puff.queue_free)


func _pulse_body() -> void:
	if _reconstructing:
		return
	var sc: float = _get_level_scale()
	var tw := body_mesh.create_tween()
	tw.tween_property(body_mesh, "scale", Vector3(sc * 1.10, sc * 0.90, sc * 1.10), 0.07)
	tw.tween_property(body_mesh, "scale", Vector3(sc, sc, sc), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _bounce_pad(pad: MeshInstance3D) -> void:
	if pad == null:
		return
	var tw := pad.create_tween()
	tw.tween_property(pad, "scale", Vector3(1.12, 1.0, 1.12), 0.06)
	tw.tween_property(pad, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK)


func _spawn_pop_text(txt: String, col: Color, world_pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 10
	lbl.modulate = col
	lbl.outline_modulate = Color(0.08, 0.14, 0.10)
	get_parent().add_child(lbl)
	lbl.global_position = world_pos + Vector3(0.0, 1.35, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.85, 0.45)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45)
	tw.chain().tween_callback(lbl.queue_free)


func _rebuild_stack(container: Node3D, items: Array[String]) -> void:
	var vis_count: int = mini(items.size(), 40)
	while container.get_child_count() > vis_count:
		var last := container.get_child(container.get_child_count() - 1)
		container.remove_child(last)
		last.queue_free()

	for i in range(vis_count):
		var item_type: String = items[i]
		var existing: Node = container.get_child(i) if i < container.get_child_count() else null
		var col: int = i % 2
		var row: int = floori(float(i) / 2.0)
		var pos := Vector3((col - 0.5) * 0.48, 0.08 + row * 0.15, 0.0)
		if existing != null and str(existing.get_meta("item_type", "")) == item_type:
			(existing as Node3D).position = pos
			continue
		var item_vis: Node3D = GameState.create_item_visual(item_type, Vector3(0.42, 0.14, 0.42), 0.45)
		item_vis.set_meta("item_type", item_type)
		item_vis.position = pos
		if existing != null:
			container.remove_child(existing)
			existing.queue_free()
			container.add_child(item_vis)
			container.move_child(item_vis, i)
		else:
			container.add_child(item_vis)


func _play_sfx(kind: String, pitch: float = 1.0, volume_db: float = -2.0) -> void:
	sfx_player.stream = SoundFX.get_tone(kind)
	sfx_player.pitch_scale = pitch
	sfx_player.volume_db = volume_db
	sfx_player.play()


## --- API para jugador / ayudante / cintas --------------------------------

func needs_item(item_type: String) -> bool:
	return inputs.has(item_type) and _count_input(item_type) < int(inputs[item_type])


func can_accept(item_type: String) -> bool:
	return inputs.has(item_type) and input_items.size() < (max_input + GameState.machine_cap_bonus + GameState.get_machine_cap_bonus(machine_id))


func add_input_item(item_type: String) -> bool:
	if not can_accept(item_type):
		return false
	input_items.append(item_type)
	_rebuild_stack(input_stack, input_items)
	return true


func _setup_infinite_source_visuals() -> void:
	if natural_zone:
		title_label.visible = false
		health_bg.visible = false
		progress_bg.visible = false
		body_mesh.scale = Vector3(1.18, 1.18, 1.18)
	input_zone.visible = false
	input_col.set_deferred("disabled", true)
	var sample: Array[String] = [output_type, output_type, output_type, output_type, output_type, output_type]
	_rebuild_stack(output_stack, sample)
	var lbl := Label3D.new()
	lbl.text = "∞ " + GameState.get_item_name(output_type).to_upper()
	lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	lbl.position = Vector3(0.0, 0.055, 0.0)
	lbl.font_size = 32
	lbl.pixel_size = 0.0072
	lbl.outline_size = 11
	lbl.modulate = Color(1.0, 0.96, 0.55)
	lbl.outline_modulate = Color(0.16, 0.28, 0.12)
	output_pad.add_child(lbl)


func take_output_item() -> String:
	if infinite_source:
		return output_type
	if output_items.is_empty():
		return ""
	var item_out: String = output_items.pop_back()
	_rebuild_stack(output_stack, output_items)
	return item_out


func _on_input_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_input = body
		_transfer_timer = 0.0


func _on_input_exited(body: Node3D) -> void:
	if body == _player_in_input:
		_player_in_input = null


func _on_output_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_output = body
		_transfer_timer = 0.0


func _on_output_exited(body: Node3D) -> void:
	if body == _player_in_output:
		_player_in_output = null


func _on_repair_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_repair = body
		_repair_try_timer = 0.0


func _on_repair_exited(body: Node3D) -> void:
	if body == _player_in_repair:
		_player_in_repair = null
