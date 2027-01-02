extends CharacterBody3D
## Empleado de fábrica con uniforme corporativo reutilizando player.glb (sin modificar el modelo).
## Movimiento físico real (CharacterBody3D + move_and_slide), pathfinding AStarGrid2D bajo demanda,
## evasión lateral entre NPCs, velocidad humana acotada y máquina de estados de animación.

const ANIM_BLEND := 0.16
const WORKER_UNIFORM := preload("res://scripts/utils/worker_uniform.gd")
const NPC_NAVIGATOR := preload("res://scripts/utils/npc_navigator.gd")
const WALK_MIN_SPEED := 0.25
const STUCK_REPATH_TIME := 0.65
const SIDESTEP_DURATION := 0.45
const WAYPOINT_ARRIVE := 0.40
const FINAL_ARRIVE := 0.48
const LOOP_ANIMS := ["idle", "walk", "run", "idle_carry", "walk_carry"]

enum WorkState { IDLE, MOVING, WORKING, WAITING }

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var visor_mesh: MeshInstance3D = $BodyMesh/VisorMesh
@onready var carry_anchor: Node3D = $BodyMesh/CarryAnchor

var move_speed: float = 3.10
var task_time: float = 0.52
var action_speed_mult: float = 1.0
var max_carry: int = 5
var carried_items: Array[String] = []
var _carried_visuals: Array[Node3D] = []
var role_items: Array[String] = []
var role_mode: String = ""
var role_name: String = ""
var role_color: Color = Color(0.96, 0.68, 0.22)

var _role_label: Label3D = null
var _tray_mesh: MeshInstance3D = null
var _model_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _work_state: WorkState = WorkState.IDLE
var _work_anim_kind: String = "pickup"
var _work_timer: float = 0.0
var _upgrade_badge: Node3D = null

var _machines_ref: Array[Node3D] = []
var _counter_ref: Node3D = null
var _plantation_ref: Node3D = null
var _dining_ref: Node3D = null
var _peers_ref: Array[Node3D] = []
var _customers_ref: Array[Node3D] = []
var _nav_ref = null
var _player_ref: Node3D = null

var _target_plant_idx: int = -1
var _target_dirty_table_idx: int = -1
var _wobble_x: float = 0.0
var _wobble_vx: float = 0.0
var _target_node: Node3D = null
var _target_pos: Vector3 = Vector3.ZERO
var _is_delivering: bool = false
var _wait_timer: float = 0.0
var _vel: Vector3 = Vector3.ZERO
var _motion_time: float = 0.0
var _squash_tw: Tween = null

var _path := PackedVector3Array()
var _path_idx: int = 0
var _best_wp_dist: float = 1e9
var _stuck_timer: float = 0.0
var _sidestep_timer: float = 0.0
var _sidestep_sign: float = 1.0
var _repath_cd: float = 0.0
var _last_real_speed: float = 0.0
var _stuck_events: int = 0


func _ready() -> void:
	preload("res://scripts/world/shop_art.gd").shadow(self)
	# Capa 4 para NPC empleado: choca sólido con todos los muros/máquinas/mesas (capa 1),
	# sin bloquear ni atascar físicamente al jugador en puertas o el puente de cacao.
	collision_layer = 4
	collision_mask = 1
	wall_min_slide_angle = 0.0
	_setup_collision()
	_setup_visuals()
	_apply_worker_upgrades()
	if not GameState.workers_upgraded.is_connected(_apply_worker_upgrades):
		GameState.workers_upgraded.connect(_apply_worker_upgrades)


func _setup_collision() -> void:
	if collision_shape == null:
		return
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.50
	collision_shape.shape = cap
	collision_shape.position = Vector3(0.0, 0.75, 0.0)


func _apply_worker_upgrades() -> void:
	move_speed = clampf(GameState.get_worker_move_speed(), GameState.WORKER_BASE_WALK_SPEED, GameState.WORKER_MAX_WALK_SPEED)
	task_time = GameState.get_worker_task_time()
	action_speed_mult = GameState.get_worker_action_speed_mult()
	max_carry = GameState.get_worker_max_carry()
	if not is_node_ready():
		return
	_refresh_upgrade_badge()


func _refresh_upgrade_badge() -> void:
	if _tray_mesh != null and _tray_mesh.mesh != null:
		var tmat := _tray_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if tmat != null:
			if GameState.worker_carry_level >= 5 or GameState.worker_carry_bonus > 0:
				tmat.albedo_color = Color(0.98, 0.80, 0.22)
				tmat.metallic = 0.48
			elif GameState.worker_carry_level >= 2:
				tmat.albedo_color = Color(0.84, 0.90, 0.96)
				tmat.metallic = 0.18
			else:
				tmat.albedo_color = Color(0.96, 0.94, 0.90)
				tmat.metallic = 0.0
	if _upgrade_badge != null and is_instance_valid(_upgrade_badge):
		_upgrade_badge.queue_free()
		_upgrade_badge = null
	var lvl: int = maxi(GameState.worker_speed_level, GameState.worker_carry_level)
	if lvl <= 1 and GameState.worker_carry_bonus <= 0:
		return
	# Insignia sutil de rango en el pecho del uniforme (sin aros flotantes cerca del mentón).
	_upgrade_badge = Node3D.new()
	_upgrade_badge.name = "UniformRankBadge"
	body_mesh.add_child(_upgrade_badge)
	var badge_col := Color(0.98, 0.80, 0.20) if (lvl >= 5 or GameState.worker_carry_bonus > 0) else Color(0.32, 0.84, 0.96)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = badge_col
	bmat.metallic = 0.52
	bmat.roughness = 0.32
	var pin := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.14, 0.065, 0.03)
	pm.material = bmat
	pin.mesh = pm
	pin.position = Vector3(0.14, 0.88, 0.22)
	_upgrade_badge.add_child(pin)
	if lvl >= 5 or GameState.worker_carry_bonus > 0:
		var bar2 := MeshInstance3D.new()
		var pm2 := BoxMesh.new()
		pm2.size = Vector3(0.14, 0.035, 0.03)
		pm2.material = bmat
		bar2.mesh = pm2
		bar2.position = Vector3(0.14, 0.81, 0.22)
		_upgrade_badge.add_child(bar2)


func setup(machines: Array[Node3D], counter_node: Node3D, start_pos: Vector3, play_pop: bool = true, role_cfg: Dictionary = {}) -> void:
	_machines_ref = machines
	_counter_ref = counter_node
	position = start_pos
	role_items.clear()
	for it in role_cfg.get("role_items", []):
		role_items.append(str(it))
	role_mode = str(role_cfg.get("role_mode", ""))
	role_name = str(role_cfg.get("role_name", ""))
	if role_cfg.has("role_color"):
		role_color = Color(str(role_cfg["role_color"]))
	if is_node_ready():
		_apply_role_visuals()
		# Mostrar el puesto al contratar sin cubrir las bandejas durante el turno.
		_role_label.visible = play_pop and role_name != ""
		if _role_label.visible:
			var label_tw := create_tween()
			label_tw.tween_interval(2.9)
			label_tw.tween_property(_role_label,"modulate:a",0.0,0.45)
			label_tw.tween_callback(_role_label.hide)
		_apply_worker_upgrades()
		if play_pop:
			scale = Vector3(0.05, 0.05, 0.05)
			var tw := create_tween()
			tw.tween_property(self, "scale", Vector3(1.12, 1.12, 1.12), 0.20).set_trans(Tween.TRANS_BACK)
			tw.tween_property(self, "scale", Vector3.ONE, 0.10)


func _setup_visuals() -> void:
	body_mesh.mesh = null
	body_mesh.position = Vector3.ZERO
	visor_mesh.visible = false

	_rebuild_employee_model()

	carry_anchor.position = Vector3(0.0, 0.72, 0.50)
	_tray_mesh = MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.46, 0.04, 0.46)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.96, 0.94, 0.90)
	tmat.roughness = 0.48
	tm.material = tmat
	_tray_mesh.mesh = tm
	_tray_mesh.visible = false
	carry_anchor.add_child(_tray_mesh)

	_role_label = Label3D.new()
	_role_label.font = BrandStyle.font_black()
	_role_label.text = role_name
	_role_label.visible = role_name != ""
	_role_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_role_label.font_size = 28
	_role_label.pixel_size = 0.0067
	_role_label.outline_size = 10
	_role_label.modulate = role_color.lightened(0.32)
	_role_label.outline_modulate = Color(0.08, 0.14, 0.22)
	_role_label.position = Vector3(0.0, 2.26, 0.0)
	add_child(_role_label)


func _rebuild_employee_model() -> void:
	if _model_root != null and is_instance_valid(_model_root):
		_model_root.queue_free()
		_model_root = null
	_anim_player = null
	_current_anim = ""
	var model := WORKER_UNIFORM.create_employee_model(role_color, role_name, GameState.current_branch_id)
	if model != null:
		_model_root = model
		body_mesh.add_child(_model_root)
		_anim_player = _find_animation_player(_model_root)
		if _anim_player != null:
			_anim_player.playback_default_blend_time = ANIM_BLEND
			_setup_loops()
			WORKER_UNIFORM.inject_missing_rest_tracks(_model_root, _anim_player, ["idle", "idle_carry"])
			_play_anim("idle", 0.0)


func _apply_role_visuals() -> void:
	if _model_root != null and is_instance_valid(_model_root):
		WORKER_UNIFORM.apply_uniform(_model_root, role_color, role_name, GameState.current_branch_id)
	if _role_label != null:
		_role_label.text = role_name
		_role_label.visible = role_name != ""
		_role_label.modulate = role_color.lightened(0.32)


func set_counter_ref(counter_node: Node3D) -> void:
	_counter_ref = counter_node


func set_plantation_ref(plant_node: Node3D) -> void:
	_plantation_ref = plant_node


func set_dining_ref(dining_node: Node3D) -> void:
	_dining_ref = dining_node


func set_peers_ref(peers: Array[Node3D]) -> void:
	_peers_ref = peers


func set_customers_ref(customers: Array[Node3D]) -> void:
	_customers_ref = customers


func set_navigator_ref(nav) -> void:
	_nav_ref = nav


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


func _resolve_anim(anim_query: String) -> String:
	if _anim_player == null:
		return ""
	if _anim_player.has_animation(anim_query):
		return anim_query
	for an in _anim_player.get_animation_list():
		if an.get_basename() == anim_query or an.ends_with(anim_query) or anim_query in an:
			return an
	return ""


func _play_anim(anim_query: String, blend: float = ANIM_BLEND, force: bool = false) -> void:
	if _anim_player == null:
		return
	var resolved := _resolve_anim(anim_query)
	if resolved == "":
		return
	if not force and resolved == _current_anim and _anim_player.is_playing():
		return
	_current_anim = resolved
	_anim_player.play(resolved, blend)


func _pulse_squash(sx: float, sy: float, sz: float) -> void:
	if _squash_tw != null and _squash_tw.is_valid():
		_squash_tw.kill()
	body_mesh.scale = Vector3(sx, sy, sz)
	_squash_tw = create_tween()
	_squash_tw.tween_property(body_mesh, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_player_ref = get_tree().get_first_node_in_group("player") as Node3D

	if _repath_cd > 0.0:
		_repath_cd = maxf(0.0, _repath_cd - delta)
	if _sidestep_timer > 0.0:
		_sidestep_timer = maxf(0.0, _sidestep_timer - delta)

	_motion_time += delta
	_last_real_speed = 0.0

	match _work_state:
		WorkState.WORKING:
			velocity = Vector3.ZERO
			_vel = _vel.move_toward(Vector3.ZERO, GameState.WORKER_DECEL * delta)
			_face_point(_target_pos, delta)
			_work_timer -= delta
			if _anim_player != null:
				_anim_player.speed_scale = action_speed_mult
			if _work_timer <= 0.0:
				_complete_work_task()
		WorkState.WAITING:
			velocity = Vector3.ZERO
			_vel = _vel.move_toward(Vector3.ZERO, GameState.WORKER_DECEL * delta)
			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_work_state = WorkState.IDLE
		WorkState.IDLE:
			velocity = Vector3.ZERO
			_vel = _vel.move_toward(Vector3.ZERO, GameState.WORKER_DECEL * delta)
			_pick_next_task()
			if _target_node != null or _target_plant_idx >= 0 or _target_dirty_table_idx >= 0:
				_request_path_to(_target_pos)
				_work_state = WorkState.MOVING
			else:
				_work_state = WorkState.WAITING
				_wait_timer = 0.42
		WorkState.MOVING:
			if _target_plant_idx < 0 and _target_dirty_table_idx < 0 and (_target_node == null or not is_instance_valid(_target_node)):
				_work_state = WorkState.IDLE
				return
			# Actualizar ligeramente si el objetivo móvil cambió de sitio.
			var arrived := _step_along_path(delta)
			if arrived:
				_begin_work_task()

	# Actualiza postura y animaciones solo si está visible (optimización móvil).
	if is_visible_in_tree():
		_update_animation_and_pose(delta)


func _update_animation_and_pose(delta: float) -> void:
	var carrying: bool = not carried_items.is_empty()
	var damp: float = 1.0 - exp(-12.0 * delta)
	if _work_state == WorkState.WORKING:
		_play_anim(_work_anim_kind, 0.10)
		body_mesh.position.y = lerpf(body_mesh.position.y, 0.0, damp)
		body_mesh.rotation.x = lerpf(body_mesh.rotation.x, 0.06, damp)
		return

	var moving_now: bool = _last_real_speed > WALK_MIN_SPEED
	var target_anim := "idle"
	if carrying:
		target_anim = "walk_carry" if moving_now else "idle_carry"
	elif moving_now:
		target_anim = "walk"
	_play_anim(target_anim, ANIM_BLEND)

	if _anim_player != null:
		if moving_now:
			# Sincroniza cadencia con la velocidad real post-colisión (nunca corre en el sitio!).
			_anim_player.speed_scale = clampf(_last_real_speed / 3.10, 0.55, 1.32)
		else:
			_anim_player.speed_scale = 1.0

	var spd_ratio: float = clampf(_last_real_speed / maxf(1.0, move_speed), 0.0, 1.0)
	var bob: float = sin(_motion_time * 9.5) * 0.025 * spd_ratio if moving_now else 0.0
	body_mesh.position.y = lerpf(body_mesh.position.y, bob, damp)
	body_mesh.rotation.x = lerpf(body_mesh.rotation.x, 0.04 * spd_ratio if moving_now else 0.0, damp)

	# Wobble ligero en la torre de productos de cada empleado
	var tgt_wx: float = sin(_motion_time * 7.5) * 0.08 * spd_ratio if moving_now else 0.0
	_wobble_vx += (tgt_wx - _wobble_x) * 32.0 * delta
	_wobble_vx *= exp(-7.0 * delta)
	_wobble_x += _wobble_vx * delta
	var n_vis: int = _carried_visuals.size()
	if n_vis > 1:
		for wi in range(n_vis):
			var wv: Node3D = _carried_visuals[wi]
			if is_instance_valid(wv):
				var hf: float = float(wi) / float(n_vis)
				wv.rotation.z = _wobble_x * (0.4 + 1.1 * hf * hf)


func _pick_next_task() -> void:
	if carried_items.is_empty():
		_is_delivering = false
		_target_plant_idx = -1
		_target_dirty_table_idx = -1
		if role_mode == "cleaner":
			if _dining_ref != null and _dining_ref.has_method("get_nearest_dirty_table_index"):
				var di: int = int(_dining_ref.call("get_nearest_dirty_table_index", global_position))
				if di >= 0:
					_target_dirty_table_idx = di
					_target_pos = _dining_ref.call("get_seat_position", di) + Vector3(0.45, 0.0, 0.0)
			return
		var harvest_it: String = GameState.get_harvest_item()
		if harvest_it in role_items and _needs_restock(harvest_it) and _plantation_ref != null and _plantation_ref.has_method("get_nearest_ripe_plant_index"):
			var pidx: int = _plantation_ref.get_nearest_ripe_plant_index(global_position)
			if pidx >= 0:
				_target_plant_idx = pidx
				_target_pos = _plantation_ref.get_plant_position(pidx)
				_target_node = null
				return
		_target_node = _find_best_pickup_machine()
		if _target_node != null:
			_target_pos = _target_node.output_zone.global_position
	else:
		_is_delivering = true
		_target_plant_idx = -1
		var item_type: String = carried_items[0]
		_target_node = _find_delivery_target(item_type)
		if _target_node != null:
			if _target_node == _counter_ref:
				if _counter_ref.has_method("get_drop_zone_for"):
					_target_pos = _counter_ref.get_drop_zone_for(item_type).global_position
				else:
					_target_pos = _counter_ref.drop_zone.global_position
			else:
				_target_pos = _target_node.input_zone.global_position


func _needs_restock(item: String) -> bool:
	if is_instance_valid(_counter_ref) and _counter_ref.wants_delivery(item):
		return true
	if role_mode != "counter":
		for m in _machines_ref:
			if is_instance_valid(m) and m.wants_delivery(item):
				return true
	return false


func _find_best_pickup_machine() -> Node3D:
	var needs_flour := false
	var needs_dough := false
	for m in _machines_ref:
		if not is_instance_valid(m):
			continue
		if m.machine_id == "mixer" and m.input_items.size() < 2:
			needs_flour = true
		elif m.machine_id == "oven" and m.input_items.size() < 1:
			needs_dough = true

	var best: Node3D = null
	var best_score: float = -1e9
	for m in _machines_ref:
		if not is_instance_valid(m) or (not m.infinite_source and m.output_items.is_empty()):
			continue
		if not role_items.is_empty() and not (m.output_type in role_items):
			continue
		if not m.can_take_output() or not _needs_restock(m.output_type):
			continue
		var score: float = 10.0 if m.infinite_source else float(m.output_items.size())
		score -= global_position.distance_to(m.global_position) * 0.22
		for peer in _peers_ref:
			if peer != self and is_instance_valid(peer) and peer.get("_target_node") == m:
				score -= 4.5
		if m.machine_id == "flour_silo" and needs_flour:
			score += 20.0
		elif m.machine_id == "mixer" and needs_dough:
			score += 18.0
		elif GameState.is_sellable(m.output_type):
			if role_mode == "counter" and _counter_ref != null and _counter_ref.has_method("get_stock_count"):
				var stock: int = _counter_ref.get_stock_count(m.output_type)
				score += 25.0 if stock == 0 else (12.0 if stock < 4 else 6.0)
			else:
				score += 6.0
		if score > best_score:
			best_score = score
			best = m
	return best


func _find_delivery_target(item_type: String) -> Node3D:
	if role_mode == "counter" and _counter_ref != null and GameState.is_sellable(item_type):
		return _counter_ref

	var base_prod: String = GameState.get_base_product()
	var mid_prod: String = GameState.get_mid_product()
	var top_prod: String = GameState.get_top_product()
	if item_type == base_prod:
		var empty_m: Node3D = null
		for m in _machines_ref:
			if is_instance_valid(m) and m.has_method("can_accept") and m.can_accept(item_type) and m.input_items.is_empty():
				empty_m = m
				break
		if empty_m != null:
			return empty_m
		if _counter_ref != null and GameState.is_sellable(item_type) and _counter_ref.has_method("get_stock_count"):
			if _counter_ref.get_stock_count(base_prod) < 3:
				return _counter_ref
		var need_m: Node3D = null
		var min_in: int = 3 if _counter_ref == null or _counter_ref.wants_delivery(item_type) else 1000000
		for m in _machines_ref:
			if is_instance_valid(m) and m.has_method("can_accept") and m.can_accept(item_type):
				if m.input_items.size() < min_in:
					min_in = m.input_items.size()
					need_m = m
		if need_m != null:
			return need_m
		if _counter_ref != null and GameState.is_sellable(item_type):
			return _counter_ref

	if item_type in [mid_prod, top_prod] and _counter_ref != null:
		return _counter_ref

	for m in _machines_ref:
		if is_instance_valid(m) and m.has_method("can_accept") and m.can_accept(item_type):
			return m
	if GameState.is_sellable(item_type) and _counter_ref != null:
		return _counter_ref
	return null


func _begin_work_task() -> void:
	_work_state = WorkState.WORKING
	_work_anim_kind = "drop" if _is_delivering else "pickup"
	_work_timer = task_time
	_vel = Vector3.ZERO
	velocity = Vector3.ZERO
	_stuck_timer = 0.0
	_stuck_events = 0
	_play_anim(_work_anim_kind, 0.10, true)


func _complete_work_task() -> void:
	if _target_dirty_table_idx >= 0 and _dining_ref != null and _dining_ref.has_method("clean_table_for_worker"):
		_dining_ref.call("clean_table_for_worker", _target_dirty_table_idx, self)
		_pulse_squash(1.10, 0.90, 1.10)
		_target_dirty_table_idx = -1
		_target_node = null
		_work_state = WorkState.WAITING
		_wait_timer = 0.22
		return
	if _target_plant_idx >= 0 and _plantation_ref != null and _plantation_ref.has_method("harvest_plant_for_worker"):
		if _plantation_ref.harvest_plant_for_worker(_target_plant_idx):
			var yield_n: int = maxi(1, GameState.get_trimmer_yield())
			var harvest_it: String = GameState.get_harvest_item()
			for _i in range(yield_n):
				if carried_items.size() < max_carry:
					carried_items.append(harvest_it)
			_rebuild_stack()
			_pulse_squash(1.08, 0.92, 1.08)
		_target_plant_idx = -1
		_target_node = null
		if carried_items.size() < max_carry:
			var next_idx: int = _plantation_ref.get_nearest_ripe_plant_index(global_position)
			if next_idx >= 0:
				_target_plant_idx = next_idx
				_target_pos = _plantation_ref.get_plant_position(next_idx)
				_request_path_to(_target_pos)
				_work_state = WorkState.MOVING
				return
		_work_state = WorkState.WAITING
		_wait_timer = 0.25
		return

	if not _is_delivering and _target_node != null and _target_node.has_method("take_output_item"):
		var max_take: int = max_carry
		var base_p: String = GameState.get_base_product()
		if role_mode != "counter" and _target_node.output_type == base_p and _counter_ref != null and _counter_ref.has_method("get_stock_count"):
			if _counter_ref.get_stock_count(base_p) < 4:
				max_take = mini(max_take, 2)
		var taken_now: int = 0
		while carried_items.size() < max_carry and taken_now < max_take:
			var item: String = _target_node.take_output_item()
			if item == "":
				break
			carried_items.append(item)
			taken_now += 1
		if taken_now > 0:
			GameState.spawn_item_arc(get_parent(),carried_items[0],_target_node.output_zone.global_position+Vector3.UP*0.31,carry_anchor.global_position,0.18)
			_pulse_squash(1.08, 0.92, 1.08)
		_rebuild_stack()
	elif _is_delivering and _target_node != null:
		var delivered_any := false
		while not carried_items.is_empty():
			var item: String = carried_items[0]
			var delivered: bool = false
			if _target_node == _counter_ref and _counter_ref.has_method("add_product"):
				delivered = _counter_ref.add_product(item)
			elif _target_node.has_method("add_input_item"):
				delivered = _target_node.add_input_item(item)
			if not delivered:
				break
			if not delivered_any:
				GameState.spawn_item_arc(get_parent(),item,carry_anchor.global_position,_target_pos+Vector3.UP*0.27,0.2)
			carried_items.pop_front()
			delivered_any = true
		if delivered_any:
			_pulse_squash(0.93, 1.08, 0.93)
		_rebuild_stack()

	_target_node = null
	_work_state = WorkState.WAITING
	_wait_timer = 0.16


func _request_path_to(dest: Vector3) -> void:
	_path.clear()
	_path_idx = 0
	_best_wp_dist = 1e9
	_stuck_timer = 0.0
	if _nav_ref != null and _nav_ref.is_ready():
		_path = _nav_ref.find_path(global_position, dest)
	else:
		_path.append(Vector3(dest.x, 0.0, dest.z))


func _face_point(world_pos: Vector3, delta: float) -> void:
	var diff: Vector3 = world_pos - global_position
	diff.y = 0.0
	if diff.length_squared() < 0.002:
		return
	var target_yaw: float = atan2(diff.x, diff.z)
	body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, target_yaw, 1.0 - exp(-GameState.WORKER_TURN_RATE * delta))


func _compute_npc_avoidance(move_dir: Vector3) -> Vector3:
	var push := Vector3.ZERO
	# Separación lateral y regla de paso por la derecha entre trabajadores.
	for peer in _peers_ref:
		if peer == self or not is_instance_valid(peer):
			continue
		var od: Vector3 = global_position - peer.global_position
		od.y = 0.0
		var olen: float = od.length()
		if olen > 0.03 and olen < 1.25:
			var n: Vector3 = od / olen
			push += n * (1.25 - olen) * 1.45
			# Si vienen de frente, ceder ligeramente a la derecha para evitar bloqueos permanentes.
			var p_vel: Variant = peer.get("_vel")
			if p_vel is Vector3 and (p_vel as Vector3).length_squared() > 0.05:
				var ahead_dot: float = move_dir.dot(-n)
				if ahead_dot > 0.45:
					var side := Vector3(-move_dir.z, 0.0, move_dir.x)
					push += side * 0.75 * (1.25 - olen)

	# Separación suave frente a clientes activos.
	for cust in _customers_ref:
		if not is_instance_valid(cust) or not cust.visible:
			continue
		var cd: Vector3 = global_position - cust.global_position
		cd.y = 0.0
		var clen: float = cd.length()
		if clen > 0.03 and clen < 1.05:
			var cn: Vector3 = cd / clen
			push += cn * (1.05 - clen) * 1.25
			if move_dir.dot(-cn) > 0.50:
				push += Vector3(-move_dir.z, 0.0, move_dir.x) * 0.55 * (1.05 - clen)

	# Separación suave frente al jugador.
	if _player_ref != null and is_instance_valid(_player_ref):
		var pd: Vector3 = global_position - _player_ref.global_position
		pd.y = 0.0
		var plen: float = pd.length()
		if plen > 0.03 and plen < 1.05:
			push += (pd / plen) * (1.05 - plen) * 1.10
	return push


func _step_along_path(delta: float) -> bool:
	if _path.is_empty():
		_request_path_to(_target_pos)
	var final_diff: Vector3 = _target_pos - global_position
	final_diff.y = 0.0
	var final_dist: float = final_diff.length()
	if final_dist <= FINAL_ARRIVE:
		_vel = _vel.move_toward(Vector3.ZERO, GameState.WORKER_DECEL * delta)
		velocity = Vector3.ZERO
		return true

	# Avanzar al siguiente waypoint intermedio al acercarse.
	while _path_idx < _path.size() - 1:
		var wp_chk: Vector3 = _path[_path_idx] - global_position
		wp_chk.y = 0.0
		if wp_chk.length() <= WAYPOINT_ARRIVE:
			_path_idx += 1
			_best_wp_dist = 1e9
			_stuck_timer = 0.0
		else:
			break

	var wp: Vector3 = _path[mini(_path_idx, _path.size() - 1)]
	var diff: Vector3 = wp - global_position
	diff.y = 0.0
	var dist: float = diff.length()
	var dir: Vector3 = diff / maxf(dist, 0.001)

	# Evasión suave entre NPCs + desvío temporal si una colisión detiene el avance.
	var steer: Vector3 = dir + _compute_npc_avoidance(dir)
	if _sidestep_timer > 0.0:
		var side := Vector3(-dir.z, 0.0, dir.x) * _sidestep_sign
		steer = dir * 0.45 + side * 0.95
	steer.y = 0.0
	if steer.length_squared() > 0.001:
		dir = steer.normalized()

	var target_spd: float = move_speed * clampf(final_dist / 1.10, 0.42, 1.0)
	var desired_vel := Vector3(dir.x * target_spd, 0.0, dir.z * target_spd)
	_vel.x = move_toward(_vel.x, desired_vel.x, GameState.WORKER_ACCEL * delta)
	_vel.z = move_toward(_vel.z, desired_vel.z, GameState.WORKER_ACCEL * delta)
	velocity.x = _vel.x
	velocity.z = _vel.z
	velocity.y = 0.0

	var prev_pos := global_position
	move_and_slide()
	if GameState.current_branch_id == "donuts_3":
		var by := _get_choco_bridge_height(global_position.x, global_position.z)
		position.y = lerpf(position.y, by, 1.0 - exp(-18.0 * delta)) if absf(position.y - by) < 1.8 else by
	else:
		position.y = 0.0

	var disp := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z)
	_last_real_speed = disp.length() / maxf(delta, 0.0001)

	# Re-sincronizar velocidad con el deslizamiento real contra paredes/máquinas.
	if delta > 0.0001 and _last_real_speed < Vector2(_vel.x, _vel.z).length() * 0.55:
		_vel.x = lerpf(_vel.x, disp.x / delta, 0.45)
		_vel.z = lerpf(_vel.z, disp.y / delta, 0.45)

	if _last_real_speed > 0.20:
		var yaw: float = atan2(disp.x, disp.y)
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, yaw, 1.0 - exp(-GameState.WORKER_TURN_RATE * delta))

	# Detección de atasco y recuperación SIN desactivar colisiones.
	if dist < _best_wp_dist - 0.05:
		_best_wp_dist = dist
		_stuck_timer = 0.0
	else:
		_stuck_timer += delta
		if _stuck_timer >= STUCK_REPATH_TIME:
			_stuck_timer = 0.0
			_stuck_events += 1
			if final_dist <= 1.25 and _stuck_events >= 2:
				return true
			if _repath_cd <= 0.0:
				_repath_cd = 0.70
				_request_path_to(_target_pos)
			_sidestep_sign = -_sidestep_sign
			_sidestep_timer = SIDESTEP_DURATION
	return false


func _get_choco_bridge_height(wx: float, wz: float) -> float:
	if wz >= -3.95 and wz <= -0.05 and wx >= -20.25 and wx <= -11.75:
		if wx < -17.35:
			return clampf((wx - (-20.2)) / 2.85, 0.0, 1.0) * 1.52
		elif wx > -14.65:
			return clampf(((-11.8) - wx) / 2.85, 0.0, 1.0) * 1.52
		return 1.52
	return 0.0


func _move_toward(dest: Vector3, delta: float) -> bool:
	# Compatibilidad para pruebas aisladas que fijan destino directo.
	if _target_pos.distance_squared_to(dest) > 0.04 or _path.is_empty():
		_target_pos = dest
		_request_path_to(dest)
	return _step_along_path(delta)


func _rebuild_stack() -> void:
	for vis in _carried_visuals:
		if is_instance_valid(vis):
			vis.queue_free()
	_carried_visuals.clear()
	if _tray_mesh != null:
		_tray_mesh.visible = not carried_items.is_empty()
	for i in range(carried_items.size()):
		var item_vis: Node3D = GameState.create_item_visual(carried_items[i], Vector3(0.38, 0.14, 0.38), 0.45)
		item_vis.position = Vector3(0.0, 0.08 + float(i) * 0.14, 0.0)
		carry_anchor.add_child(item_vis)
		_carried_visuals.append(item_vis)
