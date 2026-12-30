extends CharacterBody3D
## Cliente reutilizable (pooling). Camina por waypoints hacia la cola de la armería,
## muestra burbuja con el producto que pide, paga según su rango, deja propina si
## lo atiendes rápido y se retira (o se va enfadado si se acaba su paciencia).
## Usa el modelo animado customer.glb (idle / walk / walk_carry / happy).
## Tiene colisión propia (cápsula) para no atravesar al jugador ni a otros clientes.

signal purchased_item(customer: Node3D)
signal left_queue(customer: Node3D)
signal exited_map(customer: Node3D)

enum State { IDLE, ENTERING, WAITING, HAPPY, TO_TABLE, DINING, LEAVING }

const ANIM_BLEND := 0.15
const HAPPY_DURATION := 1.0
## Animaciones cíclicas: el .glb no guarda el flag de bucle, se marca aquí.
const LOOP_ANIMS := ["idle", "walk", "walk_carry"]
const TURN_RATE := 9.0
const MAX_SERVING_SLOTS := 3
const MAX_ORDER_QTY := 4
const BUY_INTERVAL := 0.28
const STUCK_TIME := 0.70
const SIDESTEP_TIME := 0.45
const WALK_MIN_SPEED := 0.22
const CUST_ACCEL := 14.0
const CUST_DECEL := 18.0
const WORKER_UNIFORM := preload("res://scripts/utils/worker_uniform.gd")

@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var bubble_bg: MeshInstance3D = $BubbleBg
@onready var bubble_icon: MeshInstance3D = $BubbleBg/BubbleIcon
@onready var carried_item_mesh: MeshInstance3D = $CarriedItemMesh

## Plantilla compartida: el .glb se parsea una sola vez y se duplica por cliente.
static var _model_template: Node3D = null
static var _vip_visual: Node3D = null
var _rank_mat_cache: Dictionary = {}
static var _insignia_box_mesh: BoxMesh = null
var _carry_box_mesh: BoxMesh = null

var state: State = State.IDLE
var queue_index: int = 0
var target_pos: Vector3 = Vector3.ZERO
var exit_pos: Vector3 = Vector3(12.0, 0.0, 10.0)
var move_speed: float = 2.9

var rank_id: String = "vecino"
var rank_data: Dictionary = {}
var min_quality: int = 1
var enter_waypoints: Array[Vector3] = []
var exit_waypoints: Array[Vector3] = []
var assigned_car: Node3D = null
var dining_ref: Node3D = null
var _table_idx: int = -1
var _table_pos: Vector3 = Vector3.ZERO
var _table_waypoints: Array[Vector3] = []
var _dining_timer: float = 0.0
var _last_paid_price: int = 18
var rank_mult: float = 1.0
var patience: float = 45.0
var wants: Array[String] = []
var requests: Array[String] = []
var bulk_count: int = 1

var _counter: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _happy_timer: float = 0.0
var _carrying: bool = false
var _purchase_pending: bool = false
var _last_dist: float = 1e9
var _stuck_t: float = 0.0
var _sidestep_t: float = 0.0
var _sidestep_sign: float = 1.0
var _repath_cd: float = 0.0
var _nav_path := PackedVector3Array()
var _nav_idx: int = 0
var _nav_goal := Vector3(1e9, 0.0, 1e9)
var _nav_ref = null
var _helpers_ref: Array[Node3D] = []
var _patience_left: float = 45.0
var _front_timer: float = 0.0
var _buy_cd: float = 0.0
var _bought_count: int = 0
var _impatient_popup_cd: float = 0.0
var _tip_window: float = 8.0
var _tip_bonus: float = 0.25
var _queue_announced: bool = false
var _bubble_bg_mat: StandardMaterial3D = null
var _name_label: Label3D = null
var _insignia_nodes: Array[Node3D] = []
var _move_vel: Vector3 = Vector3.ZERO
var _walk_t: float = 0.0
var _player_ref: Node3D = null


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1
	wall_min_slide_angle = 0.0
	_setup_visuals()
	deactivate()


func set_navigator_ref(nav) -> void:
	_nav_ref = nav


func set_helpers_ref(helpers: Array[Node3D]) -> void:
	_helpers_ref = helpers


func _setup_visuals() -> void:
	body_mesh.mesh = null
	body_mesh.position = Vector3.ZERO

	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.28
	cap_shape.height = 1.10
	collision_shape.shape = cap_shape
	collision_shape.position = Vector3(0.0, 0.55, 0.0)

	var model := _instantiate_model()
	if model != null:
		body_mesh.add_child(model)
		_anim_player = _find_animation_player(model)
		if _anim_player != null:
			_anim_player.playback_default_blend_time = ANIM_BLEND
			_setup_loops()
			WORKER_UNIFORM.inject_missing_rest_tracks(model, _anim_player, ["idle"])
			_anim_player.animation_finished.connect(_on_animation_finished)
			_play_anim("idle", 0.0)
	else:
		# Respaldo: cápsula simple si el modelo no carga.
		var cap := CapsuleMesh.new()
		cap.radius = 0.34
		cap.height = 1.2
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.42, 0.82, 0.92)
		cap.material = mat
		body_mesh.mesh = cap
		body_mesh.position = Vector3(0.0, 0.6, 0.0)

	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(0.75, 0.48, 0.08)
	_bubble_bg_mat = StandardMaterial3D.new()
	_bubble_bg_mat.albedo_color = Color(0.84, 0.76, 0.64)
	_bubble_bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_box.material = _bubble_bg_mat
	bubble_bg.mesh = bg_box
	bubble_bg.position = Vector3(0.0, 1.82, 0.0)

	var frame := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = Vector3(0.83, 0.56, 0.05)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.90, 0.48, 0.56)
	frame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame_box.material = frame_mat
	frame.mesh = frame_box
	frame.position = Vector3(0.0, 0.0, -0.02)
	bubble_bg.add_child(frame)

	bubble_icon.mesh = null
	bubble_icon.position = Vector3(0.0, 0.0, 0.08)

	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 44
	_name_label.outline_size = 13
	_name_label.modulate = Color(1.0, 0.94, 0.45)
	_name_label.outline_modulate = Color(0.20, 0.10, 0.14)
	_name_label.position = Vector3(0.0, 2.30, 0.0)
	_name_label.text = ""
	_name_label.visible = false
	add_child(_name_label)

	var carry_box := BoxMesh.new()
	carry_box.size = Vector3(0.34, 0.20, 0.34)
	var carry_mat := StandardMaterial3D.new()
	carry_mat.albedo_color = Color(0.4, 0.8, 0.4)
	carry_box.material = carry_mat
	_carry_box_mesh = carry_box
	carried_item_mesh.mesh = carry_box
	carried_item_mesh.position = Vector3(0.0, 0.70, 0.30)
	carried_item_mesh.visible = false
	for child in carried_item_mesh.get_children():
		child.queue_free()


## --- Modelo y animaciones -------------------------------------------------

func _instantiate_model() -> Node3D:
	if _model_template == null:
		var gltf := GLTFDocument.new()
		var gltf_state := GLTFState.new()
		var abs_path: String = ProjectSettings.globalize_path("res://assets/models/customer.glb")
		if gltf.append_from_file(abs_path, gltf_state) != OK:
			push_warning("No se pudo cargar customer.glb.")
			return null
		_model_template = gltf.generate_scene(gltf_state)
		if _model_template == null:
			return null
		GameState.normalize_scene_materials(_model_template)
	return _model_template.duplicate() as Node3D


func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _setup_loops() -> void:
	for anim_name in _anim_player.get_animation_list():
		for loop_name in LOOP_ANIMS:
			if loop_name in anim_name:
				_anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
				break


func _inject_missing_rest_tracks(model_root: Node) -> void:
	# customer.glb no incluye keyframes de piernas ni rotación de cadera en idle,
	# por lo que al llegar a la cola el cliente quedaba congelado en plena zancada.
	var skels := model_root.find_children("*", "Skeleton3D", true, false)
	if skels.is_empty():
		return
	var skeleton := skels[0] as Skeleton3D
	var all_tracks: Dictionary = {}
	for aname in _anim_player.get_animation_list():
		var anim: Animation = _anim_player.get_animation(aname)
		for ti in range(anim.get_track_count()):
			var tp: NodePath = anim.track_get_path(ti)
			var tt: int = anim.track_get_type(ti)
			if tt in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				all_tracks["%d|%s" % [tt, str(tp)]] = [tt, tp]
	var resolved := _resolve_anim("idle")
	if resolved == "":
		return
	var idle_anim: Animation = _anim_player.get_animation(resolved)
	var existing: Dictionary = {}
	for ti in range(idle_anim.get_track_count()):
		existing["%d|%s" % [idle_anim.track_get_type(ti), str(idle_anim.track_get_path(ti))]] = true
	for key in all_tracks.keys():
		if existing.has(key):
			continue
		var entry: Array = all_tracks[key]
		var tt: int = entry[0]
		var tp: NodePath = entry[1]
		var bone_name: String = str(tp.get_subname(0)) if tp.get_subname_count() > 0 else ""
		var bidx: int = skeleton.find_bone(bone_name)
		if bidx < 0:
			continue
		var rest: Transform3D = skeleton.get_bone_rest(bidx)
		var new_ti: int = idle_anim.add_track(tt)
		idle_anim.track_set_path(new_ti, tp)
		var end_t: float = maxf(0.1, idle_anim.length)
		if tt == Animation.TYPE_POSITION_3D:
			idle_anim.position_track_insert_key(new_ti, 0.0, rest.origin)
			idle_anim.position_track_insert_key(new_ti, end_t, rest.origin)
		elif tt == Animation.TYPE_ROTATION_3D:
			var q: Quaternion = rest.basis.get_rotation_quaternion()
			idle_anim.rotation_track_insert_key(new_ti, 0.0, q)
			idle_anim.rotation_track_insert_key(new_ti, end_t, q)
		elif tt == Animation.TYPE_SCALE_3D:
			var sc: Vector3 = rest.basis.get_scale()
			idle_anim.scale_track_insert_key(new_ti, 0.0, sc)
			idle_anim.scale_track_insert_key(new_ti, end_t, sc)


func _resolve_anim(anim_name: String) -> String:
	if _anim_player == null:
		return ""
	if _anim_player.has_animation(anim_name):
		return anim_name
	for anim in _anim_player.get_animation_list():
		if anim.get_basename() == anim_name or anim.ends_with(anim_name) or anim_name in anim:
			return anim
	return ""


func _play_anim(anim_name: String, blend: float = ANIM_BLEND, force: bool = false) -> void:
	if _anim_player == null:
		return
	var resolved := _resolve_anim(anim_name)
	if resolved == "":
		return
	if not force and resolved == _current_anim and _anim_player.is_playing():
		return
	_current_anim = resolved
	_anim_player.play(resolved, blend)


func _on_animation_finished(anim_name: String) -> void:
	if state == State.HAPPY and "happy" in anim_name:
		_start_leaving()


## --- Rango y uniforme -----------------------------------------------------

func _collect_meshes(root: Node, out: Array[MeshInstance3D]) -> void:
	if root is MeshInstance3D:
		out.append(root)
	for child in root.get_children():
		_collect_meshes(child, out)


## Recolorea uniforme y boina según el rango para distinguirlos a simple vista.
func _apply_rank_visuals() -> void:
	if not _has_model():
		return
	var uniform := Color(str(rank_data.get("uniform", "#4D7C0F")))
	var cap := Color(str(rank_data.get("cap", "#B91C1C")))
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(body_mesh, meshes)
	for mi in meshes:
		var mesh: Mesh = mi.mesh
		if mesh == null:
			continue
		for i in range(mesh.get_surface_count()):
			var m := mesh.surface_get_material(i)
			if m == null:
				continue
			var mname: String = m.resource_name
			var target: Color = uniform
			var found := false
			if mname.contains("HoodieGreen"):
				target = uniform
				found = true
			elif mname.contains("CapRed"):
				target = cap
				found = true
			if found:
				var col_val: Color = target.darkened(0.1) if mname.contains("Dark") else target
				var mkey: String = col_val.to_html(false)
				var nm: StandardMaterial3D = _rank_mat_cache.get(mkey) as StandardMaterial3D
				if nm == null:
					nm = StandardMaterial3D.new()
					nm.albedo_color = col_val
					nm.roughness = 0.8
					_rank_mat_cache[mkey] = nm
				mi.set_surface_override_material(i, nm)
	_apply_insignia(int(rank_data.get("insignia", 0)))
	_apply_vip_visual(bool(rank_data.get("is_vip", false)))


func _apply_vip_visual(is_vip: bool) -> void:
	if not is_vip:
		if _vip_visual != null:
			_vip_visual.visible = false
		return
	if _vip_visual == null:
		_vip_visual = Node3D.new()
		_vip_visual.name = "VipAura"
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(1.0, 0.84, 0.18)
		gold.metallic = 0.72
		gold.roughness = 0.24
		gold.emission_enabled = true
		gold.emission = Color(1.0, 0.76, 0.12)
		gold.emission_energy_multiplier = 0.65
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.56
		tm.outer_radius = 0.64
		tm.rings = 16
		tm.ring_segments = 6
		tm.material = gold
		ring.mesh = tm
		ring.position = Vector3(0.0, 0.08, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vip_visual.add_child(ring)
		var crown := MeshInstance3D.new()
		var cm := TorusMesh.new()
		cm.inner_radius = 0.18
		cm.outer_radius = 0.25
		cm.rings = 12
		cm.ring_segments = 6
		cm.material = gold
		crown.mesh = cm
		crown.position = Vector3(0.0, 1.98, 0.0)
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vip_visual.add_child(crown)
		var vlbl := Label3D.new()
		vlbl.font = BrandStyle.font_black()
		vlbl.text = "VIP ×3"
		vlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		vlbl.font_size = 28
		vlbl.pixel_size = 0.0058
		vlbl.outline_size = 9
		vlbl.modulate = Color(1.0, 0.92, 0.30)
		vlbl.outline_modulate = Color(0.32, 0.18, 0.04)
		vlbl.position = Vector3(0.0, 2.38, 0.0)
		_vip_visual.add_child(vlbl)
		add_child(_vip_visual)
	_vip_visual.visible = true


func _has_model() -> bool:
	for child in body_mesh.get_children():
		if child is Node3D:
			return true
	return false


## Galones dorados en el pecho según el rango.
func _apply_insignia(count: int) -> void:
	for n in _insignia_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_insignia_nodes.clear()
	if count <= 0:
		return
	if _insignia_box_mesh == null:
		var gold := StandardMaterial3D.new()
		gold.albedo_color = Color(0.98, 0.78, 0.18)
		gold.roughness = 0.35
		gold.metallic = 0.6
		_insignia_box_mesh = BoxMesh.new()
		_insignia_box_mesh.size = Vector3(0.16, 0.045, 0.035)
		_insignia_box_mesh.material = gold
	for i in range(mini(count, 6)):
		var bar := MeshInstance3D.new()
		bar.mesh = _insignia_box_mesh
		bar.position = Vector3(0.0, 0.88 - float(i) * 0.062, 0.185)
		body_mesh.add_child(bar)
		_insignia_nodes.append(bar)


## --- Ciclo de vida --------------------------------------------------------

func activate(spawn_pos: Vector3, counter_ref: Node3D, slot_idx: int, leave_pos: Vector3,
		rank: Dictionary = {}) -> void:
	_counter = counter_ref
	queue_index = slot_idx
	exit_pos = leave_pos
	rank_data = rank
	rank_id = str(rank.get("id", "private"))
	rank_mult = float(rank.get("mult", 1.0))
	patience = float(rank.get("patience", 45.0))
	bulk_count = maxi(1, int(rank.get("bulk", 1)))
	_tip_window = GameState.get_tip_window()
	_tip_bonus = GameState.get_tip_bonus() + float(rank.get("tip", 0.0))
	_build_requests(rank)

	global_position = spawn_pos
	target_pos = _counter.get_queue_slot_position(queue_index)
	state = State.ENTERING
	_carrying = false
	_happy_timer = 0.0
	_purchase_pending = false
	_queue_announced = false
	_patience_left = patience
	_front_timer = 0.0
	_buy_cd = 0.0
	_bought_count = 0
	_impatient_popup_cd = 0.0
	_table_idx = -1
	_table_waypoints.clear()
	_dining_timer = 0.0
	_last_paid_price = 0
	_reset_wait_pose()
	_reset_stuck()
	visible = true
	collision_shape.set_deferred("disabled", false)
	bubble_bg.visible = true
	carried_item_mesh.visible = false
	for child in carried_item_mesh.get_children():
		child.queue_free()
	_bubble_bg_mat.albedo_color = Color(0.84, 0.76, 0.64)
	_current_anim = ""
	_apply_rank_visuals()
	_update_request_visual()
	_face_point(target_pos, 1.0)
	_move_vel = Vector3.ZERO
	_walk_t = 0.0
	_play_anim("walk", 0.0)
	set_physics_process(true)


func _build_requests(rank: Dictionary) -> void:
	min_quality = int(rank.get("min_quality", 1))
	wants.clear()
	var req_item: String = GameState.get_base_product()
	if min_quality == 2:
		req_item = GameState.get_mid_product()
	elif min_quality >= 3:
		req_item = GameState.get_top_product()
	wants.append(req_item)
	requests.clear()
	var max_qty: int = maxi(MAX_ORDER_QTY, int(rank.get("bulk_count", bulk_count))) if GameState.is_pad_purchased("pad_oven") else 1
	var qty: int = randi_range(1, max_qty)
	for _i in range(qty):
		requests.append(req_item)


func _update_request_visual() -> void:
	if requests.is_empty():
		bubble_bg.visible = false
		if _name_label != null:
			_name_label.visible = false
			_name_label.text = ""
		return
	bubble_bg.visible = true
	var item_type: String = requests[0]
	for ch in bubble_icon.get_children():
		ch.queue_free()
	var icon_vis: Node3D = GameState.create_item_visual(item_type, Vector3(0.34, 0.14, 0.34), 0.4)
	icon_vis.rotation_degrees = Vector3(45.0, 0.0, 0.0)
	bubble_icon.add_child(icon_vis)
	if _name_label != null:
		var qty: int = requests.size()
		_name_label.text = "×%d" % qty
		_name_label.visible = true
		_name_label.modulate = Color(1.0, 0.90, 0.32) if qty > 1 else Color(0.98, 0.95, 0.88)


func deactivate() -> void:
	state = State.IDLE
	visible = false
	velocity = Vector3.ZERO
	collision_shape.set_deferred("disabled", true)
	_move_vel = Vector3.ZERO
	set_physics_process(false)
	if _anim_player != null:
		_anim_player.stop()
	_current_anim = ""


func set_queue_slot(new_idx: int) -> void:
	queue_index = new_idx
	if _counter != null and (state == State.ENTERING or state == State.WAITING):
		target_pos = _counter.get_queue_slot_position(queue_index)
		if global_position.distance_to(target_pos) > 0.15:
			state = State.ENTERING
			_reset_stuck()
			_play_anim("walk")


func _physics_process(delta: float) -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D
	match state:
		State.ENTERING:
			var dest: Vector3 = enter_waypoints[0] if not enter_waypoints.is_empty() else target_pos
			if _move_toward_target(dest, delta):
				if not enter_waypoints.is_empty():
					enter_waypoints.remove_at(0)
				else:
					state = State.WAITING
					_move_vel = Vector3.ZERO
					_front_timer = 0.0
					_impatient_popup_cd = 0.0
					_play_anim("idle")
		State.WAITING:
			velocity = Vector3.ZERO
			_move_vel = Vector3.ZERO
			if _counter != null:
				_face_point(_counter.global_position, delta)
			var idle_resolved: String = _resolve_anim("idle")
			if _anim_player != null:
				if idle_resolved != "" and (_current_anim != idle_resolved or not _anim_player.is_playing()):
					_play_anim("idle", 0.16, true)
				_anim_player.speed_scale = 1.0
			_front_timer += delta
			_patience_left -= delta
			_update_patience_visual()
			_update_waiting_animation(delta)
			if _patience_left <= 0.0:
				_leave_angry()
				return
			_buy_cd = maxf(0.0, _buy_cd - delta)
			if queue_index < MAX_SERVING_SLOTS and _buy_cd <= 0.0 and not requests.is_empty() and _counter != null:
				_try_buy()
		State.HAPPY:
			velocity = Vector3.ZERO
			_move_vel = Vector3.ZERO
			if _counter != null:
				_face_point(_counter.global_position, delta)
			_happy_timer -= delta
			if _happy_timer <= 0.0:
				if dining_ref != null and _carrying and randf() < 0.50 and dining_ref.has_method("try_reserve_table"):
					var t_idx: int = dining_ref.try_reserve_table()
					if t_idx >= 0:
						_table_idx = t_idx
						_table_pos = dining_ref.get_seat_position(t_idx)
						# Ruta dinámica segura por el pasillo frontal según sucursal (evita mostrador y murete).
						var door_x: float = (_counter.global_position.x - 4.4) if _counter != null else 0.52
						var lane_z: float = 3.55 if GameState.current_branch_id == "donuts_3" else 3.30
						var front_z: float = (_counter.global_position.z + 1.55) if _counter != null else 7.65
						_table_waypoints.assign([
							Vector3(door_x, 0.06, front_z),
							Vector3(door_x, 0.06, lane_z),
							Vector3(_table_pos.x, 0.06, lane_z),
							_table_pos,
						])
						collision_shape.set_deferred("disabled", true)
						state = State.TO_TABLE
						_play_anim("walk_carry")
						_announce_leave()
						if _purchase_pending:
							_purchase_pending = false
							purchased_item.emit(self)
						return
				_start_leaving()
		State.TO_TABLE:
			var tw_dest: Vector3 = _table_waypoints[0] if not _table_waypoints.is_empty() else _table_pos
			if _move_direct(tw_dest, delta, 0.14):
				if not _table_waypoints.is_empty():
					_table_waypoints.remove_at(0)
				if _table_waypoints.is_empty():
					state = State.DINING
					_dining_timer = 4.0
					_play_anim("idle")
					# Animación suave de sentarse en la silla
					var sit_tw := create_tween().set_parallel(true)
					sit_tw.tween_property(body_mesh, "position:y", -0.20, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					sit_tw.tween_property(body_mesh, "scale", Vector3(1.06, 0.86, 1.06), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					sit_tw.tween_property(carried_item_mesh, "position:y", 0.56, 0.22)
		State.DINING:
			velocity = Vector3.ZERO
			if dining_ref != null:
				_face_point(_table_pos + Vector3(-0.95, 0.0, 0.0), delta)
			_dining_timer -= delta
			var eat_ratio: float = clampf(_dining_timer / 4.0, 0.0, 1.0)
			if _dining_timer < 3.78:
				# Sentado comiendo: leve cabeceo y masticado
				body_mesh.position.y = -0.20 + absf(sin(_dining_timer * 5.2)) * 0.025
				body_mesh.rotation.x = 0.08 + sin(_dining_timer * 5.2) * 0.055
				body_mesh.scale = Vector3(1.06, 0.86, 1.06)
			# Las donas se van consumiendo durante la comida
			if carried_item_mesh.get_child_count() > 0:
				var target_vis: int = maxi(0, int(ceil(eat_ratio * float(clampi(_bought_count, 1, MAX_ORDER_QTY)))))
				for ci in range(carried_item_mesh.get_child_count()):
					var ch_n := carried_item_mesh.get_child(ci) as Node3D
					if ch_n != null:
						ch_n.visible = ci < target_vis
			if _dining_timer <= 0.0:
				# Se levanta y ya NO lleva donas (se las comió adentro)
				_reset_wait_pose()
				_carrying = false
				carried_item_mesh.visible = false
				for child in carried_item_mesh.get_children():
					child.queue_free()
				if dining_ref != null and _table_idx >= 0:
					var tip_rate: float = 0.40 + GameState.tip_bonus_extra
					var tip_amt: int = maxi(5, int(round(float(_last_paid_price) * tip_rate)))
					dining_ref.finish_dining_with_tip(_table_idx, tip_amt)
				_spawn_yum_popup()
				_table_idx = -1
				# Regresar por el mismo paso lateral despejado hacia la salida.
				var door_x2: float = (_counter.global_position.x - 4.4) if _counter != null else 0.52
				var lane_z2: float = 3.55 if GameState.current_branch_id == "donuts_3" else 3.30
				exit_waypoints.assign([
					Vector3(_table_pos.x, 0.06, lane_z2),
					Vector3(door_x2, 0.06, lane_z2),
					Vector3(door_x2, 0.06, 8.55),
				])
				collision_shape.set_deferred("disabled", false)
				_start_leaving()
		State.LEAVING:
			var l_dest: Vector3 = exit_waypoints[0] if not exit_waypoints.is_empty() else exit_pos
			if _move_toward_target(l_dest, delta):
				if not exit_waypoints.is_empty():
					exit_waypoints.remove_at(0)
				else:
					deactivate()
					exited_map.emit(self)


func _reset_wait_pose() -> void:
	body_mesh.position.y = 0.0
	body_mesh.rotation.x = 0.0
	body_mesh.rotation.z = 0.0
	body_mesh.scale = Vector3.ONE
	carried_item_mesh.position.y = 0.70
	bubble_bg.position.y = 1.82
	bubble_bg.scale = Vector3.ONE


func _spawn_yum_popup() -> void:
	var lbl := Label3D.new()
	lbl.text = "¡Qué rico!"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 38
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.88, 0.36)
	lbl.outline_modulate = Color(0.24, 0.12, 0.06)
	get_parent().add_child(lbl)
	lbl.global_position = global_position + Vector3(0.0, 2.0, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.75, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func _update_waiting_animation(delta: float) -> void:
	if _front_timer < 5.0:
		body_mesh.position.y = 0.0
		body_mesh.rotation.z = 0.0
		body_mesh.scale = Vector3.ONE
		bubble_bg.position.y = 1.82
		return

	if _front_timer < 10.0:
		# Impaciencia leve (5-10 s): golpecito de pies, vaivén suave y burbuja flotando.
		var t: float = _front_timer
		body_mesh.position.y = absf(sin(t * 7.0)) * 0.08
		body_mesh.rotation.z = sin(t * 5.2) * 0.065
		body_mesh.scale = Vector3.ONE
		bubble_bg.position.y = 1.82 + absf(sin(t * 4.6)) * 0.07
		return

	# Muy impaciente (>= 10 s): saltitos rápidos, sacudida lateral, squash & stretch y aviso periódico.
	var t2: float = _front_timer
	var bounce: float = absf(sin(t2 * 11.0))
	body_mesh.position.y = bounce * 0.16
	body_mesh.rotation.z = sin(t2 * 10.5) * 0.12
	var sq: float = (0.5 - bounce) * 0.08
	body_mesh.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0 + sq)
	bubble_bg.position.y = 1.82 + bounce * 0.12
	var pulse: float = 1.0 + absf(sin(t2 * 6.0)) * 0.14
	bubble_bg.scale = Vector3(pulse, pulse, 1.0)
	_impatient_popup_cd -= delta
	if _impatient_popup_cd <= 0.0:
		_impatient_popup_cd = 3.8
		_spawn_impatient_popup()


func _spawn_impatient_popup() -> void:
	var lbl := Label3D.new()
	lbl.text = "¡HEY!"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 38
	lbl.outline_size = 11
	lbl.modulate = Color(1.0, 0.56, 0.24)
	lbl.outline_modulate = Color(0.24, 0.08, 0.06)
	get_parent().add_child(lbl)
	lbl.global_position = global_position + Vector3(0.0, 2.55, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.65, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func _update_patience_visual() -> void:
	if _bubble_bg_mat == null:
		return
	var ratio: float = clampf(_patience_left / maxf(0.01, patience), 0.0, 1.0)
	if ratio > 0.5:
		_bubble_bg_mat.albedo_color = Color(0.84, 0.76, 0.64)
	elif ratio > 0.25:
		_bubble_bg_mat.albedo_color = Color(0.86, 0.72, 0.44)
	else:
		_bubble_bg_mat.albedo_color = Color(0.86, 0.46, 0.40)


func _try_buy() -> void:
	if not _counter.has_method("sell_item_type"):
		return
	var tip_mult: float = 1.0 + _tip_bonus if _front_timer <= patience * 0.5 else 1.0
	var res: Dictionary = _counter.sell_item_type(requests[0], rank_mult, tip_mult)
	if not bool(res.get("sold", false)):
		return
	var sold_item: String = str(res.get("item_type", requests[0]))
	_last_paid_price += maxi(1, int(res.get("price", 1)))
	_bought_count += 1
	_buy_cd = BUY_INTERVAL
	requests.remove_at(0)
	_front_timer = 0.0
	_impatient_popup_cd = 0.0
	_reset_wait_pose()
	if requests.is_empty():
		_complete_purchase(sold_item)
	else:
		_update_request_visual()
		var btw := bubble_bg.create_tween()
		btw.tween_property(bubble_bg, "scale", Vector3(1.16, 1.16, 1.16), 0.06)
		btw.tween_property(bubble_bg, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_BACK)


func _start_leaving() -> void:
	if state == State.LEAVING:
		return
	state = State.LEAVING
	_reset_wait_pose()
	_play_anim("walk_carry" if _carrying else "walk", 0.16, true)
	target_pos = exit_pos
	_reset_stuck()
	_face_point(exit_pos, 1.0)
	_announce_leave()
	if _purchase_pending:
		_purchase_pending = false
		purchased_item.emit(self)


func _leave_angry() -> void:
	if state == State.LEAVING:
		return
	state = State.LEAVING
	_reset_wait_pose()
	bubble_bg.visible = false
	if _name_label != null:
		_name_label.visible = false
		_name_label.text = ""
	_play_anim("walk", 0.16, true)
	target_pos = exit_pos
	_reset_stuck()
	_face_point(exit_pos, 1.0)
	_announce_leave()


## Avisa una única vez de que el cliente abandona la cola (libera el hueco).
func _announce_leave() -> void:
	if _queue_announced:
		return
	_queue_announced = true
	left_queue.emit(self)


func _reset_stuck() -> void:
	_last_dist = 1e9
	_stuck_t = 0.0
	_sidestep_t = 0.0
	_nav_path.clear()
	_nav_idx = 0
	_nav_goal = Vector3(1e9, 0.0, 1e9)


func _yaw_to(dir: Vector3) -> float:
	return atan2(dir.x, dir.z)


## Gira suavemente el cuerpo hacia un punto del mundo.
func _face_point(world_pos: Vector3, delta: float, rate: float = TURN_RATE) -> void:
	var diff: Vector3 = world_pos - global_position
	diff.y = 0.0
	if diff.length_squared() < 0.0004:
		return
	var target_yaw: float = _yaw_to(diff)
	body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, target_yaw, 1.0 - exp(-rate * delta))


func _compute_crowd_avoidance(move_dir: Vector3 = Vector3.ZERO) -> Vector3:
	var push := Vector3.ZERO
	var parent := get_parent()
	if parent != null:
		var pool = parent.get("_customer_pool")
		if pool is Array:
			for other in pool:
				if other == self or not is_instance_valid(other) or not other.visible:
					continue
				if other.state == State.DINING or other.state == State.TO_TABLE:
					continue
				var od: Vector3 = global_position - other.global_position
				od.y = 0.0
				var olen: float = od.length()
				if olen > 0.03 and olen < 0.96:
					var on: Vector3 = od / olen
					push += on * (0.96 - olen) * 1.65
					if move_dir.length_squared() > 0.1 and move_dir.dot(-on) > 0.50:
						push += Vector3(-move_dir.z, 0.0, move_dir.x) * 0.65 * (0.96 - olen)
	for h in _helpers_ref:
		if not is_instance_valid(h) or not h.visible:
			continue
		var hd: Vector3 = global_position - h.global_position
		hd.y = 0.0
		var hlen: float = hd.length()
		if hlen > 0.03 and hlen < 1.02:
			var hn: Vector3 = hd / hlen
			push += hn * (1.02 - hlen) * 1.35
			if move_dir.length_squared() > 0.1 and move_dir.dot(-hn) > 0.45:
				push += Vector3(-move_dir.z, 0.0, move_dir.x) * 0.65 * (1.02 - hlen)
	if _player_ref != null and is_instance_valid(_player_ref):
		var pd: Vector3 = global_position - _player_ref.global_position
		pd.y = 0.0
		var plen: float = pd.length()
		if plen > 0.04 and plen < 0.96:
			push += (pd / plen) * (0.96 - plen) * 1.15
	return push


func _move_direct(dest: Vector3, delta: float, arrive_dist: float = 0.14) -> bool:
	var diff: Vector3 = dest - global_position
	diff.y = 0.0
	var dist: float = diff.length()
	if dist <= arrive_dist:
		global_position.x = dest.x
		global_position.z = dest.z
		velocity = Vector3.ZERO
		_move_vel = Vector3.ZERO
		_play_anim("idle")
		if _anim_player != null:
			_anim_player.speed_scale = 1.0
		return true
	var dir: Vector3 = diff / dist
	var des_spd: float = move_speed * clampf(dist / 0.85, 0.45, 1.0)
	_move_vel.x = move_toward(_move_vel.x, dir.x * des_spd, CUST_ACCEL * delta)
	_move_vel.z = move_toward(_move_vel.z, dir.z * des_spd, CUST_ACCEL * delta)
	global_position.x += _move_vel.x * delta
	global_position.z += _move_vel.z * delta
	var real_spd: float = Vector2(_move_vel.x, _move_vel.z).length()
	_walk_t += delta
	body_mesh.position.y = sin(_walk_t * 10.0) * 0.022 * clampf(real_spd / move_speed, 0.0, 1.0)
	_play_anim("walk_carry" if _carrying else "walk")
	if _anim_player != null:
		_anim_player.speed_scale = clampf(real_spd / move_speed, 0.60, 1.18)
	body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, _yaw_to(dir), 1.0 - exp(-TURN_RATE * delta))
	return false


func _request_nav_path(goal: Vector3) -> void:
	_nav_goal = goal
	_nav_path.clear()
	_nav_idx = 0
	if _nav_ref != null and _nav_ref.is_ready():
		_nav_path = _nav_ref.find_path(global_position, goal)
	else:
		_nav_path.append(Vector3(goal.x, 0.0, goal.z))


func _move_toward_target(dest: Vector3, delta: float) -> bool:
	if _repath_cd > 0.0:
		_repath_cd = maxf(0.0, _repath_cd - delta)
	if _sidestep_t > 0.0:
		_sidestep_t = maxf(0.0, _sidestep_t - delta)

	var diff_goal: Vector3 = dest - global_position
	diff_goal.y = 0.0
	var goal_dist: float = diff_goal.length()
	var arrive_dist: float = 0.28 if (state == State.LEAVING and not exit_waypoints.is_empty()) else 0.18
	if goal_dist <= arrive_dist:
		velocity = Vector3.ZERO
		_move_vel = _move_vel.move_toward(Vector3.ZERO, CUST_DECEL * delta)
		global_position.x = dest.x
		global_position.z = dest.z
		_play_anim("idle")
		if _anim_player != null:
			_anim_player.speed_scale = 1.0
		return true

	# Pedir ruta A* solo cuando cambia el destino (nunca cada frame).
	if _nav_path.is_empty() or _nav_goal.distance_squared_to(dest) > 0.25:
		_request_nav_path(dest)

	while _nav_idx < _nav_path.size() - 1:
		var wpd: Vector3 = _nav_path[_nav_idx] - global_position
		wpd.y = 0.0
		if wpd.length() <= 0.36:
			_nav_idx += 1
			_last_dist = 1e9
			_stuck_t = 0.0
		else:
			break

	var wp: Vector3 = _nav_path[mini(_nav_idx, _nav_path.size() - 1)]
	var diff: Vector3 = wp - global_position
	diff.y = 0.0
	var dist: float = diff.length()
	var dir: Vector3 = diff / maxf(dist, 0.001)
	var steer := dir + _compute_crowd_avoidance(dir)
	if _sidestep_t > 0.0:
		steer = dir * 0.45 + Vector3(-dir.z, 0.0, dir.x) * _sidestep_sign * 0.95
	steer.y = 0.0
	if steer.length_squared() > 0.001:
		dir = steer.normalized()

	var des_spd: float = move_speed * clampf(goal_dist / 0.90, 0.40, 1.0)
	_move_vel.x = move_toward(_move_vel.x, dir.x * des_spd, CUST_ACCEL * delta)
	_move_vel.z = move_toward(_move_vel.z, dir.z * des_spd, CUST_ACCEL * delta)

	var prev_pos := global_position
	velocity = Vector3(_move_vel.x, 0.0, _move_vel.z)
	move_and_slide()

	var real_disp := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z)
	var real_spd: float = real_disp.length() / maxf(delta, 0.0001)
	var moving_now: bool = real_spd > WALK_MIN_SPEED
	_walk_t += delta
	body_mesh.position.y = sin(_walk_t * 10.0) * 0.022 * clampf(real_spd / move_speed, 0.0, 1.0) if moving_now else 0.0
	if moving_now:
		_play_anim("walk_carry" if _carrying else "walk")
		if _anim_player != null:
			_anim_player.speed_scale = clampf(real_spd / move_speed, 0.58, 1.18)
	else:
		_play_anim("idle")
		if _anim_player != null:
			_anim_player.speed_scale = 1.0

	# Re-sincronizar velocidad con el deslizamiento real si chocó con un obstáculo.
	if delta > 0.0001 and real_spd < Vector2(_move_vel.x, _move_vel.z).length() * 0.55:
		_move_vel.x = lerpf(_move_vel.x, real_disp.x / delta, 0.45)
		_move_vel.z = lerpf(_move_vel.z, real_disp.y / delta, 0.45)

	# Recuperación por desvío A* + paso lateral (SIN desactivar colisiones).
	if dist < _last_dist - 0.04:
		_last_dist = dist
		_stuck_t = 0.0
	else:
		_stuck_t += delta
		if _stuck_t >= STUCK_TIME:
			_stuck_t = 0.0
			_last_dist = dist
			_sidestep_sign = -_sidestep_sign
			_sidestep_t = SIDESTEP_TIME
			if _repath_cd <= 0.0:
				_repath_cd = 0.70
				_request_nav_path(dest)

	if real_spd > 0.18:
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, _yaw_to(Vector3(real_disp.x, 0.0, real_disp.y).normalized()), 1.0 - exp(-TURN_RATE * delta))
	elif _move_vel.length_squared() > 0.06:
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, _yaw_to(_move_vel.normalized()), 1.0 - exp(-TURN_RATE * 0.5 * delta))
	return false


func _complete_purchase(item_type: String) -> void:
	state = State.HAPPY
	_reset_wait_pose()
	_carrying = true
	_happy_timer = HAPPY_DURATION
	velocity = Vector3.ZERO
	bubble_bg.visible = false
	if _name_label != null:
		_name_label.visible = false
		_name_label.text = ""
	for child in carried_item_mesh.get_children():
		child.queue_free()
	var carry_qty: int = clampi(_bought_count, 1, MAX_ORDER_QTY)
	carried_item_mesh.mesh = null
	for ci in range(carry_qty):
		var item_vis: Node3D = GameState.create_item_visual(item_type, Vector3(0.34, 0.18, 0.34))
		item_vis.position = Vector3(0.0, float(ci) * 0.12, 0.0)
		carried_item_mesh.add_child(item_vis)
	carried_item_mesh.visible = true
	_play_anim("happy", 0.1)
	_spawn_happy_popup()
	# El hueco de la cola se libera cuando el cliente realmente se marcha,
	# así el siguiente no camina hacia encima de él mientras celebra.
	_purchase_pending = true


func _spawn_happy_popup() -> void:
	var lbl := Label3D.new()
	lbl.text = "¡DELI!"
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.42, 0.56)
	lbl.outline_modulate = Color(0.24, 0.08, 0.12)
	get_parent().add_child(lbl)
	lbl.global_position = global_position + Vector3(0.0, 2.0, 0.0)
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.9, 0.7)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(lbl.queue_free)
