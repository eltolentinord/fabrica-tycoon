extends CharacterBody3D
const ItemStack := preload("res://scripts/utils/item_stack.gd")
## Personaje principal controlado por joystick virtual táctil o teclado (WASD/flechas).
## Carga player.glb con su armature y reproduce las animaciones exportadas desde Blender:
## idle, walk, run, idle_carry, walk_carry, pickup, drop...

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var body_mesh: MeshInstance3D = $BodyMesh
@onready var visor_mesh: MeshInstance3D = $BodyMesh/VisorMesh
@onready var carry_anchor: Node3D = $BodyMesh/CarryAnchor

const ANIM_BLEND := 0.16
const RUN_SPEED_THRESHOLD := 7.0
const ONE_SHOT_MAX_TIME := 0.36
const ACCEL_RATE := 44.0
const DECEL_RATE := 36.0
const TURN_ACCEL_RATE := 66.0
const WALK_ANIM_MIN_SPEED := 0.35
## Animaciones cíclicas: el .glb no guarda el flag de bucle, se marca aquí.
const LOOP_ANIMS := ["idle", "walk", "run", "idle_carry", "walk_carry", "buy"]

var _move_input: Vector2 = Vector2.ZERO
var _last_input: Vector2 = Vector2.ZERO
var _camera_rig: Node3D = null
var carried_items: Array[String] = []
var _carried_visuals: Array[Node3D] = []
var _anim_player: AnimationPlayer = null
var _current_anim: String = ""
var _one_shot: String = ""
var _one_shot_timer: float = 0.0
var _money_anchor: Node3D = null
var _basket_node: Node3D = null
var _basket_items_anchor: Node3D = null
var _front_basket: Node3D = null
var _front_basket_items_anchor: Node3D = null
var _front_basket_tw: Tween = null
var _front_basket_base_pos := Vector3(0.0, 0.78, 0.62)
var _skeleton: Skeleton3D = null
var _hand_r_idx: int = -1
var _was_harvest_mode: bool = false
var _tray_mesh: MeshInstance3D = null
var _upgrade_gear: Node3D = null
var _motion_time: float = 0.0
var _smooth_vel: Vector3 = Vector3.ZERO
var _turn_bank: float = 0.0
var _squash_tw: Tween = null
var _prev_yaw: float = 0.0
var _wobble_x: float = 0.0
var _wobble_z: float = 0.0
var _wobble_vx: float = 0.0
var _wobble_vz: float = 0.0
var _prev_real_vel := Vector2.ZERO


func _ready() -> void:
	preload("res://scripts/world/shop_art.gd").shadow(self)
	add_to_group("player")
	collision_mask = collision_mask | 2
	_setup_placeholder_visuals()


func setup_camera_rig(rig: Node3D) -> void:
	_camera_rig = rig


func set_move_input(direction: Vector2) -> void:
	_move_input = direction


func _setup_placeholder_visuals() -> void:
	var cap_shape := CapsuleShape3D.new()
	cap_shape.radius = 0.42
	cap_shape.height = 1.5
	collision_shape.shape = cap_shape
	collision_shape.position = Vector3(0.0, 0.75, 0.0)

	body_mesh.mesh = null
	body_mesh.position = Vector3.ZERO
	visor_mesh.visible = false

	var model_inst := GameState.model("res://assets/models/player.glb")
	if model_inst:
		model_inst.scale = Vector3(1.14, 1.1, 1.14)
		body_mesh.add_child(model_inst)
		_anim_player = _find_animation_player(model_inst)
		var skels := model_inst.find_children("*", "Skeleton3D", true, false)
		if not skels.is_empty():
			_skeleton = skels[0] as Skeleton3D
			_hand_r_idx = _skeleton.find_bone("hand.R")
			WorkerUniform.dress_chef(model_inst, _skeleton)
		if _anim_player != null:
			_anim_player.playback_default_blend_time = ANIM_BLEND
			_setup_loops()
			_inject_missing_rest_tracks(model_inst)
			_anim_player.animation_finished.connect(_on_animation_finished)
			_play_anim("idle", 0.0)
	else:
		push_warning("No se pudo cargar player.glb, usando cápsula.")

	carry_anchor.position = Vector3(0.0, 0.72, 0.50)

	_tray_mesh = MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.52, 0.04, 0.52)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.98, 0.96, 0.92)
	tmat.roughness = 0.45
	tm.material = tmat
	_tray_mesh.mesh = tm
	_tray_mesh.visible = false
	carry_anchor.add_child(_tray_mesh)

	_money_anchor = Node3D.new()
	_money_anchor.position = Vector3(0.0, 0.78, -0.286)
	body_mesh.add_child(_money_anchor)
	_build_harvest_basket()
	GameState.money_changed.connect(func(_amt: int) -> void: _rebuild_money_stack())
	GameState.pad_purchased.connect(func(_pd: Dictionary) -> void: _refresh_upgrade_visuals())
	_rebuild_money_stack()
	_refresh_upgrade_visuals()


func _build_harvest_basket() -> void:
	_basket_node = Node3D.new()
	_basket_node.name = "HarvestBasket"
	_basket_node.position = Vector3(0.0, 0.72, -0.44)
	_basket_node.visible = false
	body_mesh.add_child(_basket_node)
	var wicker := StandardMaterial3D.new()
	wicker.albedo_color = Color(0.76, 0.50, 0.24)
	wicker.roughness = 0.86
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.56, 0.34, 0.14)
	rim_mat.roughness = 0.82
	var cloth_mat := StandardMaterial3D.new()
	cloth_mat.albedo_color = Color(0.98, 0.94, 0.84)
	cloth_mat.roughness = 0.92
	var body_cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 0.38; cm.bottom_radius = 0.28; cm.height = 0.50; cm.radial_segments = 14; cm.material = wicker
	body_cyl.mesh = cm; body_cyl.position = Vector3(0.0, 0.22, 0.0)
	_basket_node.add_child(body_cyl)
	var rim := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.34; tm.outer_radius = 0.42; tm.rings = 16; tm.ring_segments = 8; tm.material = rim_mat
	rim.mesh = tm; rim.position = Vector3(0.0, 0.47, 0.0)
	_basket_node.add_child(rim)
	var liner := MeshInstance3D.new()
	var lm := CylinderMesh.new(); lm.top_radius = 0.33; lm.bottom_radius = 0.30; lm.height = 0.08; lm.radial_segments = 12; lm.material = cloth_mat
	liner.mesh = lm; liner.position = Vector3(0.0, 0.44, 0.0)
	_basket_node.add_child(liner)
	# Correas simples que sujetan la canasta a los hombros
	for sx in [-0.22, 0.22]:
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new(); sm.size = Vector3(0.06, 0.56, 0.14); sm.material = rim_mat
		strap.mesh = sm; strap.position = Vector3(sx, 0.28, 0.28)
		_basket_node.add_child(strap)
	_basket_items_anchor = Node3D.new()
	_basket_items_anchor.position = Vector3(0.0, 0.52, 0.0)
	_basket_node.add_child(_basket_items_anchor)

	# Canasta frontal para atrapar cacao al vuelo en Chocolatería Real (donuts_3).
	_front_basket = Node3D.new()
	_front_basket.name = "FrontCatchBasket"
	_front_basket.position = _front_basket_base_pos
	_front_basket.visible = false
	body_mesh.add_child(_front_basket)
	var fb_body := MeshInstance3D.new()
	var fb_cm := CylinderMesh.new()
	fb_cm.top_radius = 0.44
	fb_cm.bottom_radius = 0.28
	fb_cm.height = 0.42
	fb_cm.radial_segments = 14
	fb_cm.material = wicker
	fb_body.mesh = fb_cm
	fb_body.position = Vector3(0.0, 0.0, 0.0)
	_front_basket.add_child(fb_body)
	var fb_rim := MeshInstance3D.new()
	var fb_tm := TorusMesh.new()
	fb_tm.inner_radius = 0.39
	fb_tm.outer_radius = 0.48
	fb_tm.rings = 16
	fb_tm.ring_segments = 8
	fb_tm.material = rim_mat
	fb_rim.mesh = fb_tm
	fb_rim.position = Vector3(0.0, 0.20, 0.0)
	_front_basket.add_child(fb_rim)
	var fb_liner := MeshInstance3D.new()
	var fb_lm := CylinderMesh.new()
	fb_lm.top_radius = 0.38
	fb_lm.bottom_radius = 0.26
	fb_lm.height = 0.08
	fb_lm.radial_segments = 12
	fb_lm.material = cloth_mat
	fb_liner.mesh = fb_lm
	fb_liner.position = Vector3(0.0, 0.14, 0.0)
	_front_basket.add_child(fb_liner)
	# Asas laterales sujetas a la altura de las manos del personaje.
	for sx in [-0.42, 0.42]:
		var handle := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.10, 0.08, 0.18)
		hm.material = rim_mat
		handle.mesh = hm
		handle.position = Vector3(sx, 0.14, -0.04)
		_front_basket.add_child(handle)
	_front_basket_items_anchor = Node3D.new()
	_front_basket_items_anchor.position = Vector3(0.0, 0.19, 0.0)
	_front_basket.add_child(_front_basket_items_anchor)


func uses_front_catch_basket() -> bool:
	return GameState.current_branch_id == "donuts_3" and is_harvest_mode()


func get_catch_basket_world_pos() -> Vector3:
	if _front_basket != null and _front_basket.visible:
		return _front_basket.global_position + Vector3(0.0, 0.18, 0.0)
	return global_position + Vector3(0.0, 0.90, 0.0)


func orient_basket_toward(target_world: Vector3, active: bool, delta: float) -> void:
	if _front_basket == null or not _front_basket.visible:
		return
	var damp: float = 1.0 - exp(-10.0 * delta)
	if not active:
		_front_basket.rotation.x = lerpf(_front_basket.rotation.x, 0.0, damp)
		_front_basket.rotation.y = lerpf(_front_basket.rotation.y, 0.0, damp)
		return
	var local_t: Vector3 = body_mesh.to_local(target_world) - _front_basket_base_pos
	var yaw_off: float = clampf(atan2(local_t.x, maxf(0.25, local_t.z)), -0.38, 0.38)
	var pitch_off: float = clampf(-0.18 if local_t.y > 0.6 else -0.08, -0.26, 0.05)
	_front_basket.rotation.y = lerpf(_front_basket.rotation.y, yaw_off, damp)
	_front_basket.rotation.x = lerpf(_front_basket.rotation.x, pitch_off, damp)


func play_basket_catch_pulse() -> void:
	if _front_basket == null or not _front_basket.visible:
		return
	if _front_basket_tw != null and _front_basket_tw.is_valid():
		_front_basket_tw.kill()
	_front_basket.scale = Vector3(1.18, 0.78, 1.18)
	_front_basket.position.y = _front_basket_base_pos.y - 0.10
	_front_basket_tw = create_tween().set_parallel(true)
	_front_basket_tw.tween_property(_front_basket, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_front_basket_tw.tween_property(_front_basket, "position:y", _front_basket_base_pos.y, 0.22).set_trans(Tween.TRANS_SPRING).set_ease(Tween.EASE_OUT)


func is_harvest_mode() -> bool:
	var carrying_raw: bool = not carried_items.is_empty() and (carried_items[0] in ["maiz", "fresa", "cacao"])
	return global_position.x < -11.4 or carrying_raw


func get_right_hand_local_pos() -> Vector3:
	if _skeleton != null and _hand_r_idx >= 0:
		var gt: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand_r_idx)
		return body_mesh.to_local(gt.origin)
	return Vector3(-0.42, 0.72, 0.12)


func _refresh_upgrade_visuals() -> void:
	# Bandeja evoluciona de crema -> azul -> dorada y más ancha al mejorar carga.
	if _tray_mesh != null and _tray_mesh.mesh != null:
		var carry_scale: float = 1.0 + clampf(float(GameState.max_carry - 14) / 20.0, 0.0, 0.45)
		_tray_mesh.scale = Vector3(carry_scale, 1.0, carry_scale)
		var tmat := _tray_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		if tmat != null:
			if GameState.max_carry >= 24:
				tmat.albedo_color = Color(1.0, 0.82, 0.22); tmat.metallic = 0.55
			elif GameState.max_carry >= 18:
				tmat.albedo_color = Color(0.38, 0.80, 0.98); tmat.metallic = 0.20
			else:
				tmat.albedo_color = Color(0.98, 0.96, 0.92); tmat.metallic = 0.0
	if _upgrade_gear != null and is_instance_valid(_upgrade_gear):
		if _upgrade_gear.get_parent() != null:
			_upgrade_gear.get_parent().remove_child(_upgrade_gear)
		_upgrade_gear.queue_free()
	_upgrade_gear = Node3D.new()
	_upgrade_gear.name = "PlayerUpgradeGear"
	body_mesh.add_child(_upgrade_gear)
	# Anillos luminosos de velocidad en las botas cuando se mejora speed.
	if GameState.player_speed > 6.1:
		var shoe_col := Color(1.0, 0.82, 0.18) if GameState.player_speed >= 7.5 else Color(0.30, 0.90, 1.0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = shoe_col; smat.emission_enabled = true; smat.emission = shoe_col; smat.emission_energy_multiplier = 0.65
		for sx in [-0.20, 0.20]:
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new(); tm.inner_radius = 0.13; tm.outer_radius = 0.175; tm.material = smat
			ring.mesh = tm; ring.position = Vector3(sx, 0.16, 0.0)
			_upgrade_gear.add_child(ring)
	# Mochila reforzada visible en la espalda al subir capacidad.
	if GameState.max_carry >= 16:
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = Color(1.0, 0.82, 0.20) if GameState.max_carry >= 22 else Color(0.24, 0.68, 0.94)
		pmat.roughness = 0.42; pmat.metallic = 0.35 if GameState.max_carry >= 22 else 0.1
		var pack := MeshInstance3D.new()
		var pb := BoxMesh.new(); pb.size = Vector3(0.46, 0.48, 0.20); pb.material = pmat
		pack.mesh = pb; pack.position = Vector3(0.0, 0.84, -0.34)
		_upgrade_gear.add_child(pack)
	# Corona/emblema dorado en la gorra cuando compras Equipo Pro o llegas a carga alta.
	if GameState.max_carry >= 22 or GameState.is_pad_purchased("pad_upg_golden_tools"):
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(1.0, 0.84, 0.22); gmat.metallic = 0.72; gmat.roughness = 0.26
		gmat.emission_enabled = true; gmat.emission = Color(1.0, 0.76, 0.12); gmat.emission_energy_multiplier = 0.40
		var halo := MeshInstance3D.new()
		var hm := TorusMesh.new(); hm.inner_radius = 0.24; hm.outer_radius = 0.29; hm.material = gmat
		halo.mesh = hm; halo.position = Vector3(0.0, 1.92, 0.0)
		_upgrade_gear.add_child(halo)


## --- Animaciones ---------------------------------------------------------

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
		var is_loop := false
		for loop_name in LOOP_ANIMS:
			if loop_name in anim_name:
				is_loop = true
				break
		if is_loop:
			_anim_player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR


func _inject_missing_rest_tracks(model_root: Node) -> void:
	# En player.glb, idle/idle_carry no tienen keyframes para las piernas ni rotación de cadera,
	# por lo que al parar de caminar el personaje quedaba congelado en medio de la zancada.
	var skel := model_root.find_child("*", true, false)
	if not (skel is Skeleton3D):
		var skels := model_root.find_children("*", "Skeleton3D", true, false)
		skel = skels[0] if not skels.is_empty() else null
	if not (skel is Skeleton3D):
		return
	var skeleton := skel as Skeleton3D
	var all_tracks: Dictionary = {}
	for aname in _anim_player.get_animation_list():
		var anim: Animation = _anim_player.get_animation(aname)
		for ti in range(anim.get_track_count()):
			var tp: NodePath = anim.track_get_path(ti)
			var tt: int = anim.track_get_type(ti)
			if tt in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
				all_tracks["%d|%s" % [tt, str(tp)]] = [tt, tp]
	for idle_name in ["idle", "idle_carry"]:
		var resolved := _resolve_anim(idle_name)
		if resolved == "":
			continue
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


func _resolve_anim(anim_query: String) -> String:
	if _anim_player == null:
		return ""
	if _anim_player.has_animation(anim_query):
		return anim_query
	for anim in _anim_player.get_animation_list():
		if anim.get_basename() == anim_query or anim.ends_with(anim_query) or anim_query in anim:
			return anim
	return ""


func _play_anim(anim_query: String, blend: float = ANIM_BLEND, force: bool = false) -> void:
	var resolved := _resolve_anim(anim_query)
	if resolved == "":
		return
	if not force and resolved == _current_anim and _anim_player.is_playing():
		return
	_current_anim = resolved
	_anim_player.play(resolved, blend)


func _play_one_shot(anim_query: String) -> void:
	var resolved := _resolve_anim(anim_query)
	if resolved == "":
		return
	# Si el jugador está caminando, evitar congelar la marcha en el último frame de pickup/drop.
	if _last_input.length_squared() > 0.04:
		return
	_one_shot = resolved
	_one_shot_timer = ONE_SHOT_MAX_TIME
	_current_anim = resolved
	_anim_player.play(resolved, 0.1)


func _update_locomotion_anim(actual_speed: float, force_return: bool = false) -> void:
	if _anim_player == null:
		return
	if _one_shot != "":
		if _one_shot_timer <= 0.0 or not _anim_player.is_playing() or actual_speed > WALK_ANIM_MIN_SPEED * 1.4:
			_one_shot = ""
			_one_shot_timer = 0.0
		else:
			_anim_player.speed_scale = 1.0
			return
	var moving: bool = actual_speed > WALK_ANIM_MIN_SPEED
	var carrying: bool = not carried_items.is_empty()
	var target := "idle"
	if carrying:
		target = "walk_carry" if moving else "idle_carry"
	elif moving:
		target = "run" if actual_speed >= RUN_SPEED_THRESHOLD * 0.85 else "walk"
	_play_anim(target, ANIM_BLEND, force_return)
	if moving:
		var ref_spd: float = maxf(2.5, GameState.player_speed)
		_anim_player.speed_scale = clampf(actual_speed / ref_spd * 1.05, 0.65, 1.32)
	else:
		_anim_player.speed_scale = 1.0


func _on_animation_finished(anim_name: String) -> void:
	if anim_name == _one_shot or (_one_shot != "" and _one_shot in anim_name):
		_one_shot = ""
		_one_shot_timer = 0.0
		var spd: float = Vector2(_smooth_vel.x, _smooth_vel.z).length()
		_update_locomotion_anim(spd, true)


func _pulse_squash(sx: float, sy: float, sz: float) -> void:
	if _squash_tw != null and _squash_tw.is_valid():
		_squash_tw.kill()
	body_mesh.scale = Vector3(sx, sy, sz)
	_squash_tw = create_tween()
	_squash_tw.tween_property(body_mesh, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## --- Movimiento ----------------------------------------------------------

func _read_keyboard_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if v.length_squared() > 1.0:
		v = v.normalized()
	return v


func _effective_input() -> Vector2:
	var input := _move_input
	var kb := _read_keyboard_input()
	if kb.length_squared() > input.length_squared():
		input = kb
	return input


func _physics_process(delta: float) -> void:
	var input := _effective_input()
	_last_input = input
	var move_vec: Vector3 = _compute_world_direction(input)
	var max_speed: float = GameState.player_speed
	var desired_vel := Vector3(move_vec.x * max_speed, 0.0, move_vec.z * max_speed)

	# Aceleración/frenado suave y cambio de dirección inmediato (cero sensación pesada).
	var horiz_cur := Vector2(_smooth_vel.x, _smooth_vel.z)
	var horiz_des := Vector2(desired_vel.x, desired_vel.z)
	var rate: float = DECEL_RATE
	if horiz_des.length_squared() > 0.001:
		var reversing: bool = horiz_cur.length_squared() > 0.25 and horiz_cur.normalized().dot(horiz_des.normalized()) < 0.1
		rate = TURN_ACCEL_RATE if reversing else ACCEL_RATE
	_smooth_vel.x = move_toward(_smooth_vel.x, desired_vel.x, rate * delta)
	_smooth_vel.z = move_toward(_smooth_vel.z, desired_vel.z, rate * delta)
	velocity.x = _smooth_vel.x
	velocity.z = _smooth_vel.z
	velocity.y = 0.0

	var prev_pos := global_position
	move_and_slide()
	if GameState.current_branch_id == "donuts_3":
		var target_y := _get_choco_bridge_height(global_position.x, global_position.z)
		position.y = lerpf(position.y, target_y, 1.0 - exp(-22.0 * delta)) if absf(position.y - target_y) < 1.8 else target_y
	else:
		position.y = 0.0

	# Velocidad real tras colisión (sincroniza animación y evita "correr en el sitio" contra paredes).
	var real_disp := Vector2(global_position.x - prev_pos.x, global_position.z - prev_pos.z)
	var real_speed: float = real_disp.length() / maxf(delta, 0.0001)
	if move_vec.length_squared() > 0.001:
		var target_yaw: float = atan2(move_vec.x, move_vec.z)
		var yaw_rate: float = 16.0 if real_speed > 0.6 else 10.0
		body_mesh.rotation.y = lerp_angle(body_mesh.rotation.y, target_yaw, 1.0 - exp(-yaw_rate * delta))
		var dyaw: float = wrapf(body_mesh.rotation.y - _prev_yaw, -PI, PI)
		_turn_bank = lerpf(_turn_bank, clampf(-dyaw * 0.65, -0.14, 0.14), 1.0 - exp(-10.0 * delta))
	else:
		_turn_bank = lerpf(_turn_bank, 0.0, 1.0 - exp(-10.0 * delta))
	_prev_yaw = body_mesh.rotation.y

	# Re-sincroniza velocidad suavizada con el deslizamiento real si chocó con un obstáculo.
	if delta > 0.0001 and real_speed < Vector2(_smooth_vel.x, _smooth_vel.z).length() * 0.55 and input.length_squared() > 0.01:
		_smooth_vel.x = lerpf(_smooth_vel.x, real_disp.x / delta, 0.45)
		_smooth_vel.z = lerpf(_smooth_vel.z, real_disp.y / delta, 0.45)

	_motion_time += delta
	if _one_shot != "":
		_one_shot_timer -= delta
	var speed_ratio: float = clampf(real_speed / maxf(1.0, max_speed), 0.0, 1.2)
	var moving: bool = real_speed > WALK_ANIM_MIN_SPEED
	var bob: float = sin(_motion_time * (10.0 + speed_ratio * 3.5)) * 0.032 * speed_ratio if moving else 0.0
	var lean_fwd: float = 0.045 * speed_ratio * (1.2 if not carried_items.is_empty() else 1.0)
	var damp := 1.0 - exp(-14.0 * delta)
	body_mesh.position.y = lerpf(body_mesh.position.y, bob, damp)
	body_mesh.rotation.z = lerpf(body_mesh.rotation.z, _turn_bank, damp)
	body_mesh.rotation.x = lerpf(body_mesh.rotation.x, lean_fwd, damp)

	# Stack Wobble estilo Pizza Ready!: inercia elástica progresiva en la pila que cargas.
	var cur_rv: Vector2 = real_disp / maxf(delta, 0.0001)
	var accel_x: float = clampf((cur_rv.x - _prev_real_vel.x) / maxf(delta, 0.016), -28.0, 28.0)
	var accel_z: float = clampf((cur_rv.y - _prev_real_vel.y) / maxf(delta, 0.016), -28.0, 28.0)
	_prev_real_vel = cur_rv
	var tgt_wx: float = clampf(-_turn_bank * 1.4 - accel_x * 0.008, -0.30, 0.30)
	var tgt_wz: float = clampf(0.08 * speed_ratio + accel_z * 0.008, -0.30, 0.30)
	_wobble_vx += (tgt_wx - _wobble_x) * 42.0 * delta
	_wobble_vz += (tgt_wz - _wobble_z) * 42.0 * delta
	_wobble_vx *= exp(-7.2 * delta)
	_wobble_vz *= exp(-7.2 * delta)
	_wobble_x += _wobble_vx * delta
	_wobble_z += _wobble_vz * delta
	var n_vis: int = _carried_visuals.size()
	if n_vis > 1:
		for wi in range(n_vis):
			var wv: Node3D = _carried_visuals[wi]
			if not is_instance_valid(wv):
				continue
			var h_fac: float = float(wi) / float(n_vis)
			var sq: float = h_fac * h_fac
			wv.rotation.z = _wobble_x * (0.4 + 1.3 * sq)
			wv.rotation.x = _wobble_z * (0.4 + 1.3 * sq)
			wv.position.x = sin(_wobble_x) * 0.14 * float(wi) * h_fac

	var harvest_now: bool = is_harvest_mode()
	var front_now: bool = uses_front_catch_basket()
	if _money_anchor != null:
		_money_anchor.visible = not harvest_now
	if _basket_node != null:
		_basket_node.visible = harvest_now and not front_now
	if _front_basket != null:
		_front_basket.visible = front_now
	if harvest_now != _was_harvest_mode:
		_was_harvest_mode = harvest_now
		_rebuild_carry_stack(false)
	_update_locomotion_anim(real_speed)


func _get_choco_bridge_height(wx: float, wz: float) -> float:
	if wz >= -3.95 and wz <= -0.05 and wx >= -20.25 and wx <= -11.75:
		if wx < -17.35:
			return clampf((wx - (-20.2)) / 2.85, 0.0, 1.0) * 1.52
		elif wx > -14.65:
			return clampf(((-11.8) - wx) / 2.85, 0.0, 1.0) * 1.52
		return 1.52
	return 0.0


func _compute_world_direction(input: Vector2) -> Vector3:
	if input.length_squared() < 0.0001:
		return Vector3.ZERO

	if _camera_rig != null:
		var cam_basis: Basis = _camera_rig.global_basis
		var right: Vector3 = Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var down: Vector3 = Vector3(cam_basis.z.x, 0.0, cam_basis.z.z).normalized()
		return right * input.x + down * input.y

	return Vector3(input.x, 0.0, input.y)


## --- Carga ---------------------------------------------------------------

func can_pick_up(item_type: String = "") -> bool:
	if carried_items.size() >= GameState.max_carry:
		return false
	if item_type != "" and not carried_items.is_empty() and carried_items[0] != item_type:
		return false
	return true


func add_item(item_type: String) -> bool:
	if not can_pick_up(item_type):
		return false
	carried_items.append(item_type)
	GameState.set_carry_count(carried_items.size())
	_rebuild_carry_stack(true)
	_pulse_squash(1.07, 0.93, 1.07)
	_play_one_shot("pickup")
	return true


func has_item(item_type: String) -> bool:
	return item_type in carried_items


func take_item(item_type: String) -> String:
	var idx: int = carried_items.rfind(item_type)
	if idx == -1:
		return ""
	carried_items.remove_at(idx)
	GameState.set_carry_count(carried_items.size())
	_rebuild_carry_stack(false)
	_pulse_squash(0.95, 1.05, 0.95)
	_play_one_shot("drop")
	return item_type


## Una entrega es una sola operación, aunque solo se representen unos pocos vuelos.
func unload(item_type: String, landing: Vector3) -> int:
	var amount := carried_items.count(item_type)
	if amount == 0:
		return 0
	for i in range(carried_items.size()-1, -1, -1):
		if carried_items[i] == item_type:
			carried_items.remove_at(i)
	GameState.set_carry_count(carried_items.size())
	_rebuild_carry_stack(false)
	_pulse_squash(0.95, 1.05, 0.95)
	for i in mini(4, amount):
		GameState.spawn_item_arc(get_parent(),item_type,global_position + Vector3.UP*(1.05+0.12*i),landing,0.18+0.055*i)
	return amount


func _rebuild_carry_stack(bounce_top: bool) -> void:
	var in_basket: bool = is_harvest_mode() and not carried_items.is_empty() and (carried_items[0] in ["maiz", "fresa", "cacao"])
	var use_front: bool = uses_front_catch_basket() and not carried_items.is_empty() and carried_items[0] == "cacao"
	if _tray_mesh != null:
		_tray_mesh.visible = (not carried_items.is_empty()) and (not in_basket) and (not use_front)
	var target_anchor: Node3D = carry_anchor
	if use_front and _front_basket_items_anchor != null:
		target_anchor = _front_basket_items_anchor
	elif in_basket and _basket_items_anchor != null:
		target_anchor = _basket_items_anchor

	# Mantener la parte común de la pila al cargar o entregar una unidad.
	while _carried_visuals.size() > carried_items.size():
		_carried_visuals.pop_back().queue_free()
	for i in range(carried_items.size()):
		var item_type: String = carried_items[i]
		var item_vis: Node3D = _carried_visuals[i] if i < _carried_visuals.size() else null
		if item_vis == null or item_vis.get_meta("product") != item_type:
			if item_vis:
				item_vis.queue_free()
			item_vis = GameState.create_item_visual(item_type, Vector3(0.44, 0.14, 0.44), 0.45)
			item_vis.set_meta("product", item_type)
			target_anchor.add_child(item_vis)
			if i < _carried_visuals.size():
				_carried_visuals[i] = item_vis
			else:
				_carried_visuals.append(item_vis)
		elif item_vis.get_parent() != target_anchor:
			item_vis.reparent(target_anchor, false)
		if use_front:
			var layer_f: int = floori(float(i) / 3.0)
			var slot_f: int = i % 3
			var ang_f: float = float(slot_f) * (TAU / 3.0) + float(layer_f) * 0.75
			var rad_f: float = 0.15 if carried_items.size() > 1 else 0.0
			item_vis.position = Vector3(cos(ang_f) * rad_f, 0.02 + float(layer_f) * 0.13, sin(ang_f) * rad_f)
		elif in_basket:
			# Acomoda la materia prima dentro y encima de la canasta en la espalda (compacta y ordenada).
			var layer: int = floori(float(i) / 3.0)
			var slot: int = i % 3
			var ang: float = float(slot) * (TAU / 3.0) + float(layer) * 0.7
			var rad: float = 0.13 if carried_items.size() > 1 else 0.0
			item_vis.position = Vector3(cos(ang) * rad, 0.04 + float(layer) * 0.14, sin(ang) * rad)
		else:
			item_vis.position = Vector3(0.0, 0.08 + float(i) * 0.15, 0.0)

		if bounce_top and i == carried_items.size() - 1:
			var target_scale := item_vis.scale
			item_vis.scale = target_scale * 0.2
			var tw := item_vis.create_tween()
			tw.tween_property(item_vis, "scale", target_scale * 1.2, 0.1).set_trans(Tween.TRANS_BACK)
			tw.tween_property(item_vis, "scale", target_scale, 0.08)


func _rebuild_money_stack() -> void:
	if _money_anchor == null:
		return
	var count := clampi(floori(log(1.0 + float(GameState.money) / 100.0)), 0, 5)
	ItemStack.bills(_money_anchor, count, 0.0, 0.063)
