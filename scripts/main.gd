extends Node3D
## Escena principal de La Donutería: fábrica low-poly con cámara isométrica,
## máquinas de producción, tienda, clientes y trabajadores especializados.

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const BUY_PAD_SCENE := preload("res://scenes/buy_pad.tscn")
const MACHINE_SCENE := preload("res://scenes/machine.tscn")
const COUNTER_SCENE := preload("res://scenes/counter.tscn")
const CUSTOMER_SCENE := preload("res://scenes/customer.tscn")
const HELPER_SCENE := preload("res://scenes/helper.tscn")
const CORN_PLANTATION_SCRIPT := preload("res://scripts/world/corn_plantation.gd")
const STRAWBERRY_GARDEN_SCRIPT := preload("res://scripts/world/strawberry_garden.gd")
const CACAO_GROVE_SCRIPT := preload("res://scripts/world/cacao_grove.gd")
const UPGRADE_PROPS_SCRIPT := preload("res://scripts/world/upgrade_props.gd")
var _upgrade_props: Node3D = null
const DINING_TABLES_SCRIPT := preload("res://scripts/world/dining_tables.gd")
const DRIVE_THRU_SCRIPT := preload("res://scripts/world/drive_thru.gd")
const CAR_SCRIPT := preload("res://scripts/world/car.gd")
var _drive_thru: Node3D = null
var _fiesta_active: bool = false
var _fiesta_cd: float = 42.0
var _fiesta_time_left: float = 0.0
var _fiesta_got: int = 0
var _fiesta_need: int = 6
var _fiesta_reward: int = 1800
const BRANCH_DYNAMICS_SCRIPT := preload("res://scripts/world/branch_dynamics.gd")
const NPC_NAVIGATOR_SCRIPT := preload("res://scripts/utils/npc_navigator.gd")
const WORKER_UNIFORM := preload("res://scripts/utils/worker_uniform.gd")
const MAX_CUSTOMERS := 12
const MAX_VISIBLE_CUSTOMERS := 6
const MAX_QUEUE := 8
const MAX_CARS := 3
const MAX_VISIBLE_CARS := 2

@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var plot_manager: Node3D = $World/PlotManager
@onready var hud: CanvasLayer = $HUD

var player: CharacterBody3D = null
var counter: Node3D = null
var _machines: Array[Node3D] = []
var _active_pad: Node3D = null
var _helpers: Array[Node3D] = []
var _plantation: Node3D = null
var _dining_tables: Node3D = null
var _branch_dynamics: Node3D = null
var _worker_previews: Dictionary = {}
var _spawned_worker_pads: Dictionary = {}
var _guide_arrow: Node3D = null
var _customer_pool: Array[Node3D] = []
var _customer_queue: Array[Node3D] = []
var _car_pool: Array[Node3D] = []
var _parking_busy: Array[bool] = [false, false, false]
var _spawn_timer: float = 1.5
var _upgrade_pad_cursor: int = 0
var _heat_wave_cooldown: float = 42.0
var _heat_wave_active_left: float = 0.0
var _ui_poll_cd: float = 0.0
var _last_tut_text: String = ""
var _cam_shake: float = 0.0
var _cam_look_ahead: Vector3 = Vector3.ZERO
var _npc_nav = null
var _nav_dirty: bool = true


const Inventory := preload("res://scripts/economy/inventory.gd")

func _store_inventory() -> void:
	GameState.inventory = Inventory.capture(self)

func _ready() -> void:
	GameState.active_shop = true
	_setup_lighting_and_env()
	_setup_camera()
	if GameState.gfx_quality>0: _setup_dust()
	_spawn_player()
	_setup_plantation()
	_setup_dining_tables()
	_setup_branch_dynamics()
	_npc_nav = NPC_NAVIGATOR_SCRIPT.new()
	_setup_guide_arrow()
	_init_customer_pool()
	_init_car_pool()
	_restore_purchased_unlocks()
	Inventory.restore(self,GameState.inventory)
	GameState.before_save.connect(_store_inventory)
	if not GameState.sale_completed.is_connected(_on_sale_for_fiesta):
		GameState.sale_completed.connect(_on_sale_for_fiesta)
	_rebuild_npc_nav()
	_spawn_always_visible_worker_pads()
	_spawn_next_buy_pad()
	_update_tutorial()
	GameState.play_music(GameState.current_branch_id, -6.5)

	GameState.offline_earnings_ready.connect(hud.show_offline_popup)
	var offline: Dictionary = GameState.consume_pending_offline()
	if not offline.is_empty():
		hud.show_offline_popup(int(offline["amount"]), int(offline["seconds"]))


func _setup_lighting_and_env() -> void:
	# Iluminación de estudio diurno cálido adaptada al tema de la sucursal.
	var btheme: String = GameState.get_branch_theme()
	sun_light.rotation_degrees = Vector3(-48.0, 38.0, 0.0)
	if btheme == "strawberry":
		sun_light.light_color = Color(1.0, 0.92, 0.94)
		sun_light.light_energy = 0.80
	elif btheme == "cacao":
		sun_light.light_color = Color(1.0, 0.92, 0.78)
		sun_light.light_energy = 0.82
	else:
		sun_light.light_color = Color(1.0, 0.94, 0.84)
		sun_light.light_energy = 0.78
	sun_light.light_angular_distance = 1.2
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun_light.directional_shadow_max_distance = 58.0
	sun_light.directional_shadow_blend_splits = false
	sun_light.shadow_bias = 0.032
	sun_light.shadow_normal_bias = 0.72
	sun_light.shadow_blur = 1.2
	sun_light.shadow_opacity = 0.70

	# Cielo alegre azul claro estilo hyper-casual.
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.62, 0.90)
	sky_mat.sky_horizon_color = Color(0.76, 0.88, 0.96)
	sky_mat.sky_curve = 0.18
	sky_mat.ground_bottom_color = Color(0.34, 0.42, 0.36)
	sky_mat.ground_horizon_color = Color(0.72, 0.82, 0.88)
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.10
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 0.48
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.84
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.14
	# Sin bloom molesto sobre suelos o carteles.
	env.glow_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.82, 0.90)
	env.fog_light_energy = 0.75
	env.fog_density = 0.0035
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.2
	world_env.environment = env

	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		sun_light.light_energy *= 0.72
		env.ambient_light_energy = 0.38
		env.adjustment_saturation = 1.02
	if DisplayServer.get_name() != "headless": _setup_post_process()


func _setup_post_process() -> void:
	# Capa 0: debajo del HUD, encima del 3D. Solo viñeta (sin copiar la pantalla).
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/grade.gdshader")
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


var _zoom_size := 16.0
var _wide_view := false

func _resize_camera() -> void:
	var vp := get_viewport().get_visible_rect().size
	_zoom_size = maxf(16.2,9.1*vp.y/vp.x)*(1.52 if _wide_view else 1.0)

func switch_zoom() -> void:
	_wide_view = not _wide_view
	_resize_camera()

func _setup_camera() -> void:
	camera_rig.rotation_degrees = Vector3(-40.0, 45.0, 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	get_viewport().size_changed.connect(_resize_camera)
	_resize_camera()
	camera.size = _zoom_size
	camera.near = 0.1
	camera.far = 120.0
	camera.position = Vector3(0.0, 0.0, 26.0)
	camera.current = true


## --- Decoración del patio ------------------------------------------------

func _setup_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 40
	dust.lifetime = 10.0
	dust.preprocess = 10.0
	dust.explosiveness = 0.0
	dust.local_coords = false
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(11.0, 2.0, 10.0)
	pmat.direction = Vector3(0.3, 1.0, 0.1)
	pmat.spread = 40.0
	pmat.initial_velocity_min = 0.1
	pmat.initial_velocity_max = 0.35
	pmat.gravity = Vector3(0.02, -0.01, 0.0)
	pmat.scale_min = 0.5
	pmat.scale_max = 1.6
	pmat.color = Color(1.0, 0.95, 0.8, 0.55)
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.8, 0.0))
	ramp.set_color(1, Color(1.0, 0.95, 0.8, 0.0))
	ramp.add_point(0.25, Color(1.0, 0.95, 0.8, 0.55))
	ramp.add_point(0.7, Color(1.0, 0.95, 0.8, 0.45))
	var ramp_tex := GradientTexture2D.new()
	ramp_tex.gradient = ramp
	ramp_tex.width = 64
	ramp_tex.height = 1
	ramp_tex.fill_from = Vector2(0.0, 0.0)
	ramp_tex.fill_to = Vector2(1.0, 0.0)
	pmat.color_ramp = ramp_tex
	dust.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(1.0, 0.96, 0.82, 0.6)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.vertex_color_use_as_albedo = true
	dmat.disable_receive_shadows = true
	quad.material = dmat
	dust.draw_pass_1 = quad
	dust.position = Vector3(-4.0, 2.2, 0.0)
	add_child(dust)


## Amplía el terreno al comprar una zona: abre la valla compartida y añade
## los muros exteriores de la nueva zona y sus montículos de chatarra.
func _expand_zone(_zone_id: int, _animate: bool = true) -> void:
	pass


func _machine_exists(machine_id: String) -> bool:
	for m in _machines:
		if is_instance_valid(m) and m.machine_id == machine_id:
			return true
	return false


func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.position = Vector3(-9.46,0,-3.42) if not GameState.is_pad_purchased("pad_oven") else Vector3(0,0,-1.8)
	if GameState.current_branch_id=="donuts_3" and not GameState.is_pad_purchased("pad_oven"):
		player.position = Vector3(-10.12,0,-2.15)
	camera_rig.position = player.position
	add_child(player)
	player.setup_camera_rig(camera_rig)
	hud.joystick.direction_changed.connect(player.set_move_input)


func _setup_guide_arrow() -> void:
	_guide_arrow = Node3D.new()
	var cone_inst := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.26
	cone.height = 0.55
	cone.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.16)
	mat.roughness = 0.75
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.55, 0.05)
	mat.emission_energy_multiplier = 0.35
	cone.material = mat
	cone_inst.mesh = cone
	cone_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_guide_arrow.add_child(cone_inst)
	add_child(_guide_arrow)


func nudge_camera(strength: float = 0.14) -> void:
	_cam_shake = maxf(_cam_shake, clampf(strength, 0.0, 0.35))


func _process(delta: float) -> void:
	camera.size = lerpf(camera.size,_zoom_size,1-exp(-7*delta))
	sun_light.shadow_enabled = GameState.gfx_quality>0
	if player != null:
		var bounds: Dictionary = plot_manager.get_camera_bounds()
		var bmin: Vector3 = bounds["min"]
		var bmax: Vector3 = bounds["max"]
		var dt_built: bool = (_drive_thru != null and _drive_thru.has_method("is_built") and bool(_drive_thru.call("is_built")))
		var max_px: float = maxf(bmax.x - 0.5, 14.8) if dt_built else (bmax.x - 0.5)
		var max_pz: float = maxf(bmax.z - 0.5, 10.6) if dt_built else (bmax.z - 0.5)
		player.global_position.x = clampf(player.global_position.x, bmin.x + 0.5, max_px)
		player.global_position.z = clampf(player.global_position.z, bmin.z + 0.5, max_pz)
		# Anticipación suave de cámara según velocidad real (estable en cualquier FPS).
		var des_ahead := Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.08
		if des_ahead.length() > 0.55:
			des_ahead = des_ahead.normalized() * 0.55
		_cam_look_ahead = _cam_look_ahead.lerp(des_ahead, 1.0 - exp(-5.0 * delta))
		var target_cam: Vector3 = player.global_position + _cam_look_ahead
		target_cam.x = clampf(target_cam.x, bmin.x, bmax.x)
		target_cam.z = clampf(target_cam.z, bmin.z, bmax.z)
		target_cam.y = player.global_position.y * 0.35
		camera_rig.position = camera_rig.position.lerp(target_cam, 1.0 - exp(-8.5 * delta))
		if _cam_shake > 0.002:
			camera.h_offset = randf_range(-_cam_shake, _cam_shake)
			camera.v_offset = randf_range(-_cam_shake, _cam_shake)
			_cam_shake = maxf(0.0, _cam_shake - delta * 1.4)
		elif camera.h_offset != 0.0 or camera.v_offset != 0.0:
			camera.h_offset = 0.0
			camera.v_offset = 0.0
		_ui_poll_cd -= delta
		if _ui_poll_cd <= 0.0:
			_ui_poll_cd = 0.14
			if _nav_dirty:
				_rebuild_npc_nav()
			_update_guide_arrow()
			_update_tutorial()

	if counter != null and plot_manager.is_slot_built("counter"):
		var gimmick: String = str(GameState.get_branch_meta().get("gimmick", ""))
		if gimmick == "heat_wave":
			if GameState.heat_wave_active:
				_heat_wave_active_left -= delta
				if _heat_wave_active_left <= 0.0:
					GameState.set_heat_wave(false, 0.0)
					_heat_wave_cooldown = 62.0
					sun_light.light_color = Color(1.0, 0.92, 0.94)
				else:
					GameState.set_heat_wave(true, _heat_wave_active_left)
			else:
				_heat_wave_cooldown -= delta
				if _heat_wave_cooldown <= 0.0:
					_heat_wave_active_left = 25.0
					GameState.set_heat_wave(true, _heat_wave_active_left)
					sun_light.light_color = Color(1.0, 0.84, 0.66)
		elif gimmick == "combo" and GameState.combo_timer > 0.0:
			GameState.combo_timer = maxf(0.0, GameState.combo_timer - delta)
			if GameState.combo_timer <= 0.0:
				GameState.combo_count = 0
				GameState.branch_event_changed.emit()

		# Evento periódico "Pedido Fiesta" estilo Pizza Ready!
		_update_fiesta_event(delta)

		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var interval: float = GameState.get_customer_interval()
			if GameState.heat_wave_active:
				interval *= 0.65
			_spawn_timer = interval
			_try_spawn_customer()


var _tap_index := -1
var _tap_origin := Vector2.ZERO


# El ratón de escritorio también genera eventos táctiles. Resolver en la suelta
# evita abrir una mejora al arrastrar el mando virtual por encima de la máquina.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag and event.index == _tap_index:
		if event.position.distance_to(_tap_origin) > 20:
			_tap_index = -1
		return
	if not event is InputEventScreenTouch:
		return
	if event.pressed:
		_tap_index = event.index
		_tap_origin = event.position
		return
	if event.index != _tap_index:
		return
	_tap_index = -1
	if event.canceled or event.position.distance_to(_tap_origin) > 20:
		return
	var nearest := ""
	var radius := maxf(42, get_viewport().get_visible_rect().size.y / camera.size)
	for machine in _machines:
		if not machine._can_upgrade_self or machine.natural_zone or machine.is_source:
			continue
		var center := camera.unproject_position(machine.global_position + Vector3.UP)
		var distance := center.distance_to(event.position)
		if machine._upgrade_badge.visible:
			var badge := camera.unproject_position(machine._upgrade_badge.global_position)
			distance = minf(distance, badge.distance_to(event.position))
		if distance < radius:
			nearest = machine.machine_id
			radius = distance
	if not nearest.is_empty():
		hud.open_machine_upgrade(nearest)
		get_viewport().set_input_as_handled()


func _update_guide_arrow() -> void:
	if _guide_arrow == null or player == null:
		return
	var target_pos: Variant = _find_guide_target()
	if target_pos == null:
		_guide_arrow.visible = false
		return

	var dest: Vector3 = target_pos
	var diff: Vector3 = dest - player.global_position
	diff.y = 0.0
	if diff.length() < 1.3:
		_guide_arrow.visible = false
		return

	_guide_arrow.visible = true
	var dir: Vector3 = diff.normalized()
	_guide_arrow.global_position = player.global_position + dir * 1.15 + Vector3(0.0, 0.35, 0.0)
	_guide_arrow.look_at(_guide_arrow.global_position + dir, Vector3.UP)


func _find_guide_target() -> Variant:
	for m in _machines:
		if is_instance_valid(m) and m.is_broken:
			return m.global_position

	if _needs_first_harvest() and player.can_pick_up(GameState.get_harvest_item()):
		var field: int = _plantation.get_nearest_ripe_plant_index(player.global_position)
		if field >= 0: return _plantation.get_plant_position(field)
	# Prioridades interactivas únicas por sucursal
	if _branch_dynamics != null and is_instance_valid(_branch_dynamics):
		if GameState.current_branch_id == "donuts_2" and float(_branch_dynamics.get("cold_level")) <= 25.0 and float(_branch_dynamics.get("cryo_timer")) <= 0.0:
			return Vector3(-1.5, 0.0, -4.2)
		if GameState.current_branch_id == "donuts_3":
			if float(_branch_dynamics.get("boiler_charge")) >= 100.0 and float(_branch_dynamics.get("golden_hour_timer")) <= 0.0:
				return Vector3(0.0, 0.0, -9.2)
			var c_item: String = str(_branch_dynamics.get("contract_item"))
			if c_item != "" and c_item in player.carried_items:
				return Vector3(-4.8, 0.0, -7.8)

	if GameState.current_branch_id == "donuts_1" and GameState.tutorial_step == 2 and player.has_item("maiz"):
		for machine in _machines:
			if machine.machine_id == "mixer" and machine.can_accept("maiz"):
				return machine.input_zone.global_position
	if _active_pad != null and is_instance_valid(_active_pad):
		var remaining: int = maxi(0, _active_pad._total_price - _active_pad._paid)
		if GameState.money >= remaining:
			return _active_pad.global_position

	if counter != null and counter.pending_cash > 0:
		return counter.cash_zone.global_position

	if not player.carried_items.is_empty():
		var item_type: String = player.carried_items[player.carried_items.size() - 1]
		for m in _machines:
			if is_instance_valid(m) and m.can_accept(item_type) and (m.needs_item(item_type) or not GameState.is_sellable(item_type)):
				return m.input_zone.global_position
		if counter != null and GameState.is_sellable(item_type):
			if counter.has_method("get_drop_zone_for"):
				return counter.get_drop_zone_for(item_type).global_position
			return counter.drop_zone.global_position

	var best_m: Node3D = null
	for m in _machines:
		if is_instance_valid(m) and m.can_take_output() and (m.infinite_source or not m.output_items.is_empty()):
			best_m = m
			if GameState.is_sellable(m.output_type):
				break
	if best_m != null:
		return best_m.output_zone.global_position

	if _plantation != null and _plantation.has_method("get_nearest_ripe_plant_index"):
		var pidx: int = _plantation.get_nearest_ripe_plant_index(player.global_position)
		if pidx >= 0:
			return _plantation.get_plant_position(pidx)

	return null


## --- Clientes -------------------------------------------------------------

func _init_customer_pool() -> void:
	for i in range(MAX_CUSTOMERS):
		var cust := CUSTOMER_SCENE.instantiate()
		add_child(cust)
		cust.purchased_item.connect(_on_customer_left)
		cust.left_queue.connect(_on_customer_left)
		cust.exited_map.connect(_on_customer_exited_map)
		if cust.has_method("set_navigator_ref"):
			cust.set_navigator_ref(_npc_nav)
		if cust.has_method("set_helpers_ref"):
			cust.set_helpers_ref(_helpers)
		_customer_pool.append(cust)


func _rebuild_npc_nav() -> void:
	if _npc_nav == null:
		return
	_nav_dirty = false
	_npc_nav.rebuild(self, GameState.current_branch_id)
	for h in _helpers:
		if is_instance_valid(h) and h.has_method("set_navigator_ref"):
			h.set_navigator_ref(_npc_nav)
	for c in _customer_pool:
		if is_instance_valid(c) and c.has_method("set_navigator_ref"):
			c.set_navigator_ref(_npc_nav)


func _init_car_pool() -> void:
	for i in range(MAX_CARS):
		var c := Node3D.new()
		c.set_script(CAR_SCRIPT)
		add_child(c)
		_car_pool.append(c)


func _visible_customer_count() -> int:
	var n: int = 0
	for c in _customer_pool:
		if c.visible:
			n += 1
	return n


func _visible_car_count() -> int:
	var n: int = 0
	for c in _car_pool:
		if c.visible:
			n += 1
	return n


func _try_spawn_customer() -> void:
	if not GameState.is_pad_purchased("pad_oven"):
		return
	if _customer_queue.size() >= MAX_QUEUE or _visible_customer_count() >= MAX_VISIBLE_CUSTOMERS:
		return
	var pick: Dictionary = GameState.pick_customer()
	if pick.is_empty():
		return
	var rank: Dictionary = (pick["data"] as Dictionary).duplicate()
	rank["id"] = str(pick["id"])
	var by_car: bool = bool(rank.get("arrives_by_car", false))
	# Cliente VIP dorado (~15%, máximo 1 activo a la vez, paga x2.8 + propina!)
	if not by_car and randf() < 0.15 and not _has_active_vip():
		rank["is_vip"] = true
		rank["uniform"] = "#F59E0B"
		rank["cap"] = "#FEF08A"
		rank["mult"] = float(rank.get("mult", 1.0)) * 2.8
		rank["tip"] = float(rank.get("tip", 0.0)) + 0.50
		rank["insignia"] = 3

	if by_car:
		if _visible_car_count() >= MAX_VISIBLE_CARS:
			return
		var park_idx: int = -1
		for pi in range(3):
			if not _parking_busy[pi]:
				park_idx = pi
				break
		if park_idx == -1:
			return
		var car_node: Node3D = null
		for c in _car_pool:
			if c.state == 0: # IDLE
				car_node = c
				break
		if car_node == null:
			return
		_parking_busy[park_idx] = true
		var park_xs := [-8.8, -5.8, -2.8]
		var park_pos := Vector3(float(park_xs[park_idx]), 0.075, 10.85)
		var c_spawn := Vector3(-34.0, 0.075, 14.50)
		var c_exit := Vector3(34.0, 0.075, 17.10)
		var c_path: Array[Vector3] = [Vector3(park_pos.x, 0.075, 14.50)]
		car_node.dispatch(c_spawn, c_path, park_idx, park_pos, c_exit)
		var on_parked := func(parked_car: Node3D) -> void:
			_spawn_pedestrian_customer(rank, parked_car.global_position + Vector3(0.0, 0.0, -1.85), parked_car.global_position + Vector3(0.0, 0.0, -1.85), parked_car)
		car_node.parked.connect(on_parked, CONNECT_ONE_SHOT)
		return

	var left_spawn: Vector3 = plot_manager.get_anchor_position("CustomerSpawn_Left", Vector3(-15.0, 0.0, 8.5))
	var right_spawn: Vector3 = plot_manager.get_anchor_position("CustomerSpawn_Right", Vector3(15.0, 0.0, 8.5))
	var approach_z: float = 9.55 if GameState.current_branch_id == "donuts_3" else 9.30
	if GameState.current_branch_id == "donuts_3":
		# En Chocolatería Real el río ocupa X:-19.8..-12.2: mantener spawn/salida sobre el bulevar sur transitable.
		left_spawn = Vector3(-10.5, 0.06, approach_z)
		right_spawn = Vector3(15.0, 0.06, approach_z)
	else:
		left_spawn = Vector3(left_spawn.x, 0.06, approach_z)
		right_spawn = Vector3(right_spawn.x, 0.06, approach_z)
	var spawn_pos: Vector3 = left_spawn if randf() < 0.5 else right_spawn
	var leave_pos: Vector3 = right_spawn if randf() < 0.5 else left_spawn
	_spawn_pedestrian_customer(rank, spawn_pos, leave_pos, null)


func _spawn_pedestrian_customer(rank: Dictionary, spawn_pos: Vector3, leave_pos: Vector3, car_ref: Node3D) -> void:
	if _customer_queue.size() >= MAX_QUEUE:
		if car_ref != null:
			_release_car(car_ref)
		return
	for cust in _customer_pool:
		if cust.state == cust.State.IDLE:
			var slot_idx: int = _customer_queue.size()
			_customer_queue.append(cust)
			cust.assigned_car = car_ref
			# Enrutar por el carril exterior de la acera DIRECTO hasta la X del propio turno (cero vueltas en U ni atropellar la cola!).
			var lane_z: float = 9.55 if GameState.current_branch_id == "donuts_3" else 9.30
			var slot_pos: Vector3 = counter.get_queue_slot_position(slot_idx) if counter != null else Vector3(5.6, 0.06, 7.80)
			cust.enter_waypoints.assign([
				Vector3(spawn_pos.x, 0.06, lane_z),
				Vector3(slot_pos.x, 0.06, lane_z),
			])
			cust.exit_waypoints.clear()
			cust.activate(spawn_pos, counter, slot_idx, leave_pos, rank)
			cust.dining_ref = _dining_tables
			return
	if car_ref != null:
		_release_car(car_ref)


func _on_customer_exited_map(customer: Node3D) -> void:
	if customer.assigned_car != null and is_instance_valid(customer.assigned_car):
		_release_car(customer.assigned_car)
		customer.assigned_car = null


func _release_car(car_node: Node3D) -> void:
	var pidx: int = int(car_node.parking_index)
	if pidx >= 0 and pidx < _parking_busy.size():
		_parking_busy[pidx] = false
	var out_path: Array[Vector3] = [
		Vector3(car_node.global_position.x, 0.075, 17.10),
		Vector3(14.0, 0.075, 17.10),
	]
	car_node.drive_away(out_path)


func _set_tut(msg: String) -> void:
	if msg == _last_tut_text:
		return
	_last_tut_text = msg
	hud.set_tutorial_text(msg)


func _needs_first_harvest() -> bool:
	return GameState.current_branch_id == "donuts_1" and GameState.mission_index == 0 and not GameState.is_pad_purchased("pad_oven")


func _update_tutorial() -> void:
	if player == null:
		return
	var bid: String = GameState.current_branch_id
	if bid != "donuts_1":
		var bname: String = str(GameState.get_branch_meta().get("name", "SUCURSAL"))
		var harvest_lbl: String = str(GameState.get_branch_meta().get("harvest_label", "INGREDIENTE"))
		if not GameState.is_pad_purchased("pad_mixer"):
			_set_tut("%s\nRecoge %s en el oeste y abre tu primera máquina" % [bname, harvest_lbl.to_lower()])
		elif not GameState.is_pad_purchased("pad_counter"):
			_set_tut("%s\nAbre el mostrador para empezar a vender" % bname)
		elif not GameState.is_pad_purchased("pad_oven"):
			_set_tut("Completa la primera línea\nConstruye "+str(GameState.get_machine_config("oven").title).to_lower())
		elif bid == "donuts_2":
			_set_tut("HELADERÍA POP\nPesca fresas y aprovecha la Ola ×1.5")
		else:
			_set_tut("CHOCOLATERÍA REAL\n¡Atrapa el cacao de la planta gigante y carga la barca!")
		return
	if GameState.is_pad_purchased("pad_oven") and GameState.tutorial_step<5:
		GameState.set_tutorial_step(5)
	if GameState.tutorial_step >= 6:
		_set_tut("")
		return
	if _needs_first_harvest():
		_set_tut("CAPÍTULO 1 · El primer ingrediente\nCruza el arco y recoge 8 mazorcas")
		return
	if GameState.tutorial_step == 0:
		GameState.set_tutorial_step(1)
	if GameState.tutorial_step == 1:
		_set_tut("CAPÍTULO 1 · A moler el maíz\nConstruye la trituradora ($25)")
		if GameState.is_pad_purchased("pad_mixer"):
			GameState.set_tutorial_step(2)
	elif GameState.tutorial_step == 2:
		_set_tut("CAPÍTULO 1 · Manos a la masa\nEntrega maíz a la trituradora")
		for machine in _machines:
			if machine.machine_id == "mixer" and (not machine.output_items.is_empty() or machine.input_items.size() >= 2):
				GameState.set_tutorial_step(3)
				break
	elif GameState.tutorial_step == 3:
		_set_tut("CAPÍTULO 2 · Abrimos las puertas\nAbre la tienda del barrio ($10)")
		if GameState.is_pad_purchased("pad_counter"):
			GameState.set_tutorial_step(4)
	elif GameState.tutorial_step == 4:
		_set_tut("CAPÍTULO 2 · El horno encendido\nConstruye el horno ($120) y hornea donas")
		if GameState.is_pad_purchased("pad_oven"):
			GameState.set_tutorial_step(5)
	elif GameState.tutorial_step == 5:
		_set_tut("CAPÍTULO 3 · El barrio vuelve\nEntrega una dona en el mostrador")
		if counter != null and (counter.pending_cash > 0 or not counter.stored_items.is_empty()):
			GameState.set_tutorial_step(6)
			_set_tut("¡La Donutería volvió a abrir! Sigue mejorando tu fábrica.")
			return


func _available_outputs() -> Array:
	var out: Array = []
	for m in _machines:
		if is_instance_valid(m) and str(m.output_type) != "" and not (m.output_type in out):
			out.append(m.output_type)
	if counter != null:
		for it in counter.stored_items:
			if not (it in out):
				out.append(it)
	return out


func _on_customer_left(customer: Node3D) -> void:
	var idx: int = _customer_queue.find(customer)
	if idx == -1:
		return
	_customer_queue.remove_at(idx)
	for i in range(_customer_queue.size()):
		_customer_queue[i].set_queue_slot(i)


## --- Desbloqueos ----------------------------------------------------------

func _restore_purchased_unlocks() -> void:
	var pads: Array = GameState.config.get("pads", [])
	for item in pads:
		if item is Dictionary:
			var pid: String = str(item.get("id", ""))
			var ptype: String = str(item.get("type", ""))
			if GameState.is_pad_purchased(pid):
				if str(item.get("type", "")) == "upgrade":
					_upgrade_pad_cursor += 1
				if ptype == "unlock":
					_apply_unlock(item, false)
				elif ptype == "choice":
					var chosen_id: String = GameState.get_chosen_machine(pid, str(item.get("target", "")))
					_spawn_machine(chosen_id, false)
				_spawn_upgrade_decor_if_needed(pid, false)
	if GameState.is_pad_purchased("pad_worker_cleaner"):
		_apply_unlock(_make_cleaner_pad_data(), false)
	if GameState.is_pad_purchased("pad_drive_thru"):
		_spawn_drive_thru(false)
	for tnum in [3, 4]:
		if GameState.is_pad_purchased("pad_table_%d" % tnum):
			_spawn_extra_table(tnum, false)


func _setup_plantation() -> void:
	_plantation = Node3D.new()
	var bid: String = GameState.current_branch_id
	if bid == "donuts_2":
		_plantation.name = "StrawberryGarden"
		_plantation.set_script(STRAWBERRY_GARDEN_SCRIPT)
	elif bid == "donuts_3":
		_plantation.name = "CacaoGrove"
		_plantation.set_script(CACAO_GROVE_SCRIPT)
	else:
		_plantation.name = "CornPlantation"
		_plantation.set_script(CORN_PLANTATION_SCRIPT)
	add_child(_plantation)
	_plantation.setup(player)
	if _plantation.has_method("set_hud_ref"):
		_plantation.set_hud_ref(hud)


func _setup_branch_dynamics() -> void:
	_branch_dynamics = Node3D.new()
	_branch_dynamics.name = "BranchDynamics"
	_branch_dynamics.set_script(BRANCH_DYNAMICS_SCRIPT)
	add_child(_branch_dynamics)
	_branch_dynamics.setup(player)
	GameState.active_dynamics = _branch_dynamics
	if hud != null and hud.has_method("update_dynamics_ui"):
		_branch_dynamics.dynamics_updated.connect(hud.update_dynamics_ui)


func _exit_tree() -> void:
	GameState.active_shop = false
	if GameState.active_dynamics == _branch_dynamics:
		GameState.active_dynamics = null


func _has_active_vip() -> bool:
	for c in _customer_pool:
		if is_instance_valid(c) and c.visible and bool(c.rank_data.get("is_vip", false)):
			return true
	return false


func _update_fiesta_event(delta: float) -> void:
	if _fiesta_active:
		_fiesta_time_left -= delta
		if hud != null and hud.has_method("set_fiesta_ui"):
			hud.call("set_fiesta_ui", true, _fiesta_got, _fiesta_need, _fiesta_time_left, _fiesta_reward)
		if _fiesta_time_left <= 0.0:
			_fiesta_active = false
			_fiesta_cd = 48.0
			if hud != null and hud.has_method("set_fiesta_ui"):
				hud.call("set_fiesta_ui", false, 0, _fiesta_need, 0.0, _fiesta_reward)
	else:
		_fiesta_cd -= delta
		if _fiesta_cd <= 0.0:
			start_fiesta_event()


func start_fiesta_event() -> void:
	_fiesta_active = true
	_fiesta_got = 0
	_fiesta_need = 6
	_fiesta_time_left = 26.0
	_fiesta_reward = 1800 if GameState.current_branch_id == "donuts_1" else (9000 if GameState.current_branch_id == "donuts_2" else 32000)
	SoundFX.play_one_shot(self, "ui_open", 1.15, -3.0)
	if hud != null and hud.has_method("set_fiesta_ui"):
		hud.call("set_fiesta_ui", true, _fiesta_got, _fiesta_need, _fiesta_time_left, _fiesta_reward)


func _on_sale_for_fiesta(qty: int) -> void:
	if not _fiesta_active:
		return
	_fiesta_got += maxi(1, qty)
	if _fiesta_got >= _fiesta_need:
		_fiesta_active = false
		_fiesta_cd = 52.0
		GameState.add_money(_fiesta_reward)
		SoundFX.play_one_shot(self, "upgrade", 1.12, -1.5)
		nudge_camera(0.18)
		if hud != null and hud.has_method("set_fiesta_ui"):
			hud.call("set_fiesta_ui", false, 0, _fiesta_need, 0.0, _fiesta_reward)
		if hud != null and hud.has_method("set_tutorial_text"):
			hud.call("set_tutorial_text", "¡FIESTA COMPLETA! +$" + GameState.format_money(_fiesta_reward))
	elif hud != null and hud.has_method("set_fiesta_ui"):
		hud.call("set_fiesta_ui", true, _fiesta_got, _fiesta_need, _fiesta_time_left, _fiesta_reward)


func _setup_dining_tables() -> void:
	_dining_tables = Node3D.new()
	_dining_tables.name = "DiningTables"
	_dining_tables.set_script(DINING_TABLES_SCRIPT)
	add_child(_dining_tables)
	_dining_tables.setup(player)
	for cust in _customer_pool:
		if is_instance_valid(cust):
			cust.dining_ref = _dining_tables
	for h in _helpers:
		if is_instance_valid(h) and h.has_method("set_dining_ref"):
			h.set_dining_ref(_dining_tables)


func _are_pad_requirements_met(pad_data: Dictionary) -> bool:
	return GameState.can_build(pad_data)


func _spawn_always_visible_worker_pads() -> void:
	var pads: Array = GameState.config.get("pads", [])
	for raw in pads:
		if not (raw is Dictionary) or not bool(raw.get("always_visible", false)):
			continue
		var pid: String = str(raw.get("id", ""))
		if GameState.is_pad_purchased(pid) or _spawned_worker_pads.has(pid):
			continue
		if not _are_pad_requirements_met(raw):
			continue
		var pad_data: Dictionary = raw.duplicate(true)
		var pad := BUY_PAD_SCENE.instantiate()
		add_child(pad)
		pad.setup(pad_data)
		pad.completed.connect(_on_buy_pad_completed)
		_spawned_worker_pads[pid] = pad
		var pos_arr: Array = pad_data.get("position", [0.0, 0.0, 0.0])
		if pos_arr.size() >= 3:
			var preview_pos := Vector3(float(pos_arr[0]), 0.0, float(pos_arr[2]) - 1.55)
			if _npc_nav.is_walkable(preview_pos):
				_spawn_worker_preview(pid, preview_pos, pad_data)
	_spawn_cleaner_pad_if_ready()
	_spawn_expansion_pads_if_ready()


func _make_cleaner_pad_data() -> Dictionary:
	var cpos := Vector3(-4.2, 0.0, 5.2)
	var cprice := 1800
	if GameState.current_branch_id == "donuts_2":
		cpos = Vector3(-4.8, 0.0, 5.4)
		cprice = 9500
	elif GameState.current_branch_id == "donuts_3":
		cpos = Vector3(-10.5, 0.0, 5.6)
		cprice = 28000
	return {
		"id": "pad_worker_cleaner",
		"type": "unlock",
		"always_visible": true,
		"target": "worker_cleaner",
		"title": "LIMPIADOR",
		"price": cprice,
		"role_name": "LIMPIEZA",
		"role_color": "#2DD4BF",
		"role_mode": "cleaner",
		"role_items": [],
		"position": [cpos.x, cpos.y, cpos.z],
	}


func _spawn_cleaner_pad_if_ready() -> void:
	var cid := "pad_worker_cleaner"
	if GameState.is_pad_purchased(cid) or _spawned_worker_pads.has(cid):
		return
	if not GameState.is_pad_purchased("pad_renovation"):
		return
	var pad_data := _make_cleaner_pad_data()
	var pos_arr: Array = pad_data["position"]
	var pad := BUY_PAD_SCENE.instantiate()
	add_child(pad)
	pad.setup(pad_data)
	pad.completed.connect(_on_buy_pad_completed)
	_spawned_worker_pads[cid] = pad
	var preview_pos := Vector3(float(pos_arr[0])+1.51,0,float(pos_arr[2]))
	if _npc_nav.is_walkable(preview_pos): _spawn_worker_preview(cid,preview_pos,pad_data)


func _get_extra_table_pos(table_num: int) -> Vector3:
	if GameState.current_branch_id == "donuts_2":
		return Vector3(-8.0, 0.0, 5.0) if table_num == 3 else Vector3(-1.8, 0.0, 2.4)
	if GameState.current_branch_id == "donuts_3":
		return Vector3(-10.35, 0.0, 2.1) if table_num == 3 else Vector3(-2.2, 0.0, 2.1)
	return Vector3(-7.8, 0.0, 4.8) if table_num == 3 else Vector3(-1.0, 0.0, 3.6)


func _spawn_expansion_pads_if_ready() -> void:
	# Drive-Thru: disponible en cuanto existen mostrador y horno/batidora/prensa.
	if not GameState.is_pad_purchased("pad_drive_thru") and not _spawned_worker_pads.has("pad_drive_thru"):
		if GameState.is_pad_purchased("pad_counter") and GameState.is_pad_purchased("pad_oven"):
			var dt_pos := Vector3(9.18,0,1.28) if GameState.current_branch_id != "donuts_3" else Vector3(9.22,0,-2.59)
			var dt_price := 3200 if GameState.current_branch_id == "donuts_1" else (16000 if GameState.current_branch_id == "donuts_2" else 55000)
			var dt_pad_data := {
				"id": "pad_drive_thru",
				"type": "unlock",
				"always_visible": true,
				"target": "drive_thru",
				"title": "DRIVE-THRU",
				"price": dt_price,
				"position": [dt_pos.x, dt_pos.y, dt_pos.z],
			}
			var dt_pad := BUY_PAD_SCENE.instantiate()
			add_child(dt_pad)
			dt_pad.setup(dt_pad_data)
			dt_pad.completed.connect(_on_buy_pad_completed)
			_spawned_worker_pads["pad_drive_thru"] = dt_pad

	# Mesas 3 y 4 desbloqueables tras renovar el comedor.
	if GameState.is_pad_purchased("pad_renovation"):
		for tnum in [3, 4]:
			var tid := "pad_table_%d" % tnum
			if GameState.is_pad_purchased(tid) or _spawned_worker_pads.has(tid):
				continue
			if tnum == 4 and not GameState.is_pad_purchased("pad_table_3"):
				continue
			var tpos := _get_extra_table_pos(tnum)
			var base_p := 1200 if GameState.current_branch_id == "donuts_1" else (6500 if GameState.current_branch_id == "donuts_2" else 22000)
			var t_data := {
				"id": tid,
				"type": "unlock",
				"always_visible": true,
				"target": "table_%d" % tnum,
				"title": "MESA %d" % _dining_tables.display_number(tnum),
				"price": base_p * (1 if tnum == 3 else 2),
				"position": [tpos.x, tpos.y, tpos.z],
			}
			var t_pad := BUY_PAD_SCENE.instantiate()
			add_child(t_pad)
			t_pad.setup(t_data)
			t_pad.completed.connect(_on_buy_pad_completed)
			_spawned_worker_pads[tid] = t_pad


func _spawn_drive_thru(play_pop: bool) -> void:
	if _drive_thru != null and is_instance_valid(_drive_thru):
		return
	_drive_thru = Node3D.new()
	_drive_thru.name = "DriveThru"
	_drive_thru.set_script(DRIVE_THRU_SCRIPT)
	add_child(_drive_thru)
	_drive_thru.call("setup", player, play_pop)


func _spawn_extra_table(table_num: int, play_pop: bool) -> void:
	if _dining_tables != null and _dining_tables.has_method("unlock_extra_table"):
		_dining_tables.call("unlock_extra_table", table_num, _get_extra_table_pos(table_num), play_pop)
		_nav_dirty = true


func _spawn_worker_preview(pad_id: String, pos: Vector3, pad_data: Dictionary) -> void:
	var root := Node3D.new()
	root.name = "Preview_" + pad_id
	root.position = pos
	var col := Color(str(pad_data.get("role_color", "#F59E0B")))
	var rname: String = str(pad_data.get("role_name", pad_id))
	var model := WORKER_UNIFORM.create_employee_model(col, rname, GameState.current_branch_id)
	if model != null:
		root.add_child(model)
		var ap := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null:
			WORKER_UNIFORM.inject_missing_rest_tracks(model, ap, ["idle"])
			for an in ap.get_animation_list():
				if "idle" in an and not ("carry" in an):
					ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
					ap.play(an)
					break

	add_child(root)
	_worker_previews[pad_id] = root


func _resolve_pad_data(raw_data: Dictionary) -> Dictionary:
	return raw_data.duplicate(true)


func _spawn_next_buy_pad() -> void:
	var raw_data: Dictionary = GameState.get_next_unpurchased_pad()
	if raw_data.is_empty():
		_active_pad = null
		return
	var pad_data: Dictionary = _resolve_pad_data(raw_data)
	var pad := BUY_PAD_SCENE.instantiate()
	add_child(pad)
	pad.setup(pad_data)
	pad.completed.connect(_on_buy_pad_completed)
	_active_pad = pad
	# Primera vez que aparece una plataforma de mejora sin objeto físico: mostrar tarjeta explicativa.
	if str(pad_data.get("type", "")) == "upgrade":
		var pid: String = str(pad_data.get("id", ""))
		if not GameState.has_seen_upgrade_card(pid):
			GameState.mark_upgrade_card_seen(pid)
			hud.call_deferred("show_upgrade_info_card", pad_data)


func _on_buy_pad_completed(pad_data: Dictionary) -> void:
	if bool(pad_data.get("always_visible", false)):
		var wpid: String = str(pad_data.get("id", ""))
		_spawned_worker_pads.erase(wpid)
		if _worker_previews.has(wpid):
			var prev: Node3D = _worker_previews[wpid]
			if is_instance_valid(prev):
				prev.queue_free()
			_worker_previews.erase(wpid)
		_apply_unlock(pad_data, true)
		_spawn_always_visible_worker_pads()
		return
	_active_pad = null
	var ptype: String = str(pad_data.get("type", ""))
	if ptype == "choice":
		var pid: String = str(pad_data.get("id", ""))
		hud.show_machine_selector(pad_data, func(chosen_id: String) -> void:
			GameState.set_chosen_machine(pid, chosen_id)
			_spawn_machine(chosen_id, true)
			_spawn_always_visible_worker_pads()
			_spawn_next_buy_pad()
		)
		return
	if ptype == "unlock":
		_apply_unlock(pad_data, true)
		nudge_camera(0.16)
	_spawn_upgrade_decor_if_needed(str(pad_data.get("id", "")), true)
	_spawn_always_visible_worker_pads()
	_spawn_next_buy_pad()


func _spawn_upgrade_decor_if_needed(pad_id: String, play_pop: bool) -> void:
	if _upgrade_props == null:
		_upgrade_props = UPGRADE_PROPS_SCRIPT.new()
		_upgrade_props.name = "UpgradeProps"
		add_child(_upgrade_props)
	if player != null and _upgrade_props.has_method("set_player_ref"):
		_upgrade_props.call("set_player_ref", player)
	if pad_id in ["pad_upg_espresso_bar", "pad_h_topping_bar", "pad_c_choco_fountain"]:
		_spawn_espresso_bar(Vector3(-10.1, 0.0, 2.0), play_pop)
	elif pad_id in ["pad_upg_donut_empire", "pad_h_golden_sundae", "pad_c_royal_crown"]:
		_spawn_golden_trophy(Vector3(9.8, 0.0, 1.8), play_pop)
	else:
		_upgrade_props.call("spawn_for_pad", pad_id, play_pop)


func _spawn_espresso_bar(pos: Vector3, play_pop: bool) -> void:
	if has_node("EspressoBar"):
		return
	var root := Node3D.new()
	root.name = "EspressoBar"
	root.position = pos
	add_child(root)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.68, 0.28, 0.48) if GameState.current_branch_id == "donuts_2" else (Color(0.14, 0.28, 0.62) if GameState.current_branch_id == "donuts_3" else Color(0.42, 0.25, 0.17))
	wood_mat.roughness = 0.85
	var cream_mat := StandardMaterial3D.new()
	cream_mat.albedo_color = Color(0.96, 0.90, 0.80)
	cream_mat.roughness = 0.72
	var chrome_mat := StandardMaterial3D.new()
	chrome_mat.albedo_color = Color(0.82, 0.84, 0.88)
	chrome_mat.metallic = 0.55
	chrome_mat.roughness = 0.32
	var coffee_mat := StandardMaterial3D.new()
	coffee_mat.albedo_color = Color(0.24, 0.13, 0.08)
	coffee_mat.roughness = 0.45

	_add_decor_box(root, Vector3(0.95, 0.86, 1.85), Vector3(0.0, 0.43, 0.0), wood_mat)
	_add_decor_box(root, Vector3(1.06, 0.09, 1.96), Vector3(0.0, 0.90, 0.0), cream_mat)
	_add_decor_box(root, Vector3(0.58, 0.52, 0.72), Vector3(-0.08, 1.20, -0.32), chrome_mat)
	_add_decor_box(root, Vector3(0.42, 0.14, 0.62), Vector3(0.18, 1.02, -0.32), coffee_mat)
	for cz in [0.28, 0.58]:
		_add_decor_cyl(root, 0.09, 0.16, Vector3(0.12, 1.03, cz), cream_mat)
		_add_decor_cyl(root, 0.07, 0.03, Vector3(0.12, 1.11, cz), coffee_mat)
	var lbl := Label3D.new()
	var bar_txt := "CAFÉ +25%"
	if GameState.current_branch_id == "donuts_2":
		bar_txt = "TOPPINGS +30%"
	elif GameState.current_branch_id == "donuts_3":
		bar_txt = "FUENTE +35%"
	lbl.text = bar_txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 28
	lbl.outline_size = 9
	lbl.modulate = Color(1.0, 0.92, 0.62)
	lbl.outline_modulate = Color(0.20, 0.10, 0.06)
	lbl.position = Vector3(0.0, 2.02, 0.0)
	root.add_child(lbl)

	if play_pop:
		root.scale = Vector3(0.1, 0.1, 0.1)
		var tw := root.create_tween()
		tw.tween_property(root, "scale", Vector3(1.14, 1.14, 1.14), 0.22).set_trans(Tween.TRANS_BACK)
		tw.tween_property(root, "scale", Vector3.ONE, 0.12)


func _spawn_golden_trophy(pos: Vector3, play_pop: bool) -> void:
	if has_node("GoldenTrophy"):
		return
	var root := Node3D.new()
	root.name = "GoldenTrophy"
	root.position = pos
	add_child(root)

	var marble := StandardMaterial3D.new()
	marble.albedo_color = Color(0.96, 0.93, 0.88)
	marble.roughness = 0.45
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.82, 0.18)
	gold.metallic = 0.72
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.98, 0.72, 0.12)
	gold.emission_energy_multiplier = 0.38

	_add_decor_cyl(root, 0.56, 0.16, Vector3(0.0, 0.08, 0.0), marble)
	_add_decor_cyl(root, 0.40, 0.78, Vector3(0.0, 0.55, 0.0), marble)
	_add_decor_cyl(root, 0.52, 0.12, Vector3(0.0, 0.98, 0.0), gold)

	var donut := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.20
	torus.outer_radius = 0.46
	torus.rings = 16
	torus.ring_segments = 12
	torus.material = gold
	donut.mesh = torus
	donut.position = Vector3(0.0, 1.56, 0.0)
	donut.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	root.add_child(donut)
	var spin := donut.create_tween().set_loops()
	spin.tween_property(donut, "rotation:y", TAU, 4.0).as_relative()

	var lbl := Label3D.new()
	lbl.text = "COPA POP" if GameState.current_branch_id == "donuts_2" else ("CORONA REAL" if GameState.current_branch_id == "donuts_3" else "FRANQUICIA")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 0.90, 0.32)
	lbl.outline_modulate = Color(0.24, 0.14, 0.04)
	lbl.position = Vector3(0.0, 2.38, 0.0)
	root.add_child(lbl)

	if play_pop:
		root.scale = Vector3(0.1, 0.1, 0.1)
		var tw := root.create_tween()
		tw.tween_property(root, "scale", Vector3(1.16, 1.16, 1.16), 0.24).set_trans(Tween.TRANS_BACK)
		tw.tween_property(root, "scale", Vector3.ONE, 0.12)


func _add_decor_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)


func _add_decor_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)


func _apply_unlock(pad_data: Dictionary, play_pop: bool) -> void:
	var target: String = str(pad_data.get("target", ""))
	if target.begins_with("zone_"):
		_expand_zone(int(target.substr(5)), play_pop)
		return
	if target == "renovation":
		plot_manager.unlock_slot("renovation", play_pop)
		return
	if target == "drive_thru":
		_spawn_drive_thru(play_pop)
		return
	if target.begins_with("table_"):
		_spawn_extra_table(int(target.substr(6)), play_pop)
		return
	if target.begins_with("worker_"):
		_spawn_helper(pad_data, play_pop)
		return
	if target == "helper_1" or target == "conveyor_bridge":
		return
	var m_data: Dictionary = GameState.get_machine_config(target)
	if m_data.is_empty():
		return
	if bool(m_data.get("counter", false)):
		_spawn_counter(pad_data, play_pop)
	else:
		_spawn_machine(target, play_pop)


func _spawn_machine(machine_id: String, play_pop: bool) -> void:
	var raw_data: Dictionary = GameState.get_machine_config(machine_id)
	if raw_data.is_empty() or bool(raw_data.get("is_plantation", false)):
		return
	var m_data: Dictionary = raw_data.duplicate(true)
	var slot_id: String = str(m_data.get("slot", ""))
	if slot_id != "" and plot_manager.has_slot(slot_id):
		plot_manager.unlock_slot(slot_id, play_pop)
	var machine := MACHINE_SCENE.instantiate()
	machine.pending_data = m_data
	add_child(machine)
	machine.setup(machine_id, m_data, play_pop)
	_machines.append(machine)
	_nav_dirty = true


func _spawn_counter(_pad_data: Dictionary, play_pop: bool) -> void:
	if plot_manager.has_slot("counter"):
		plot_manager.unlock_slot("counter", play_pop)
	var c_data: Dictionary = GameState.get_machine_config("counter")
	var pos_arr: Array = c_data.get("position", [5.6, 0.0, 5.75])
	var spawn_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	counter = COUNTER_SCENE.instantiate()
	# Cola exterior ordenada sobre la acera con holgura suficiente (> radio de separación entre clientes).
	var q_start_offset: float = -3.30 if GameState.current_branch_id == "donuts_3" else -3.60
	for i in range(8):
		counter.queue_positions.append(Vector3(spawn_pos.x + q_start_offset + float(i) * 1.05, 0.06, 7.80))
	add_child(counter)
	counter.setup(spawn_pos, play_pop)
	counter.rotation.y = 0.0
	for h in _helpers:
		if is_instance_valid(h):
			h.set_counter_ref(counter)
	_nav_dirty = true


func _spawn_helper(pad_data: Dictionary, play_pop: bool) -> void:
	var pos_arr: Array = pad_data.get("position", [-8.8, 0.0, -1.2])
	var rest_pos := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	# Evitar que un empleado aparezca exactamente encima del jugador al entrar a la sucursal.
	if player != null and is_instance_valid(player) and rest_pos.distance_to(player.global_position) < 1.35:
		var push_dir := Vector3(rest_pos.x - player.global_position.x, 0.0, rest_pos.z - player.global_position.z)
		if push_dir.length_squared() < 0.01:
			push_dir = Vector3(1.0, 0.0, 1.0)
		rest_pos = player.global_position + push_dir.normalized() * 1.65
		rest_pos.y = 0.0
	var helper := HELPER_SCENE.instantiate()
	add_child(helper)
	helper.setup(_machines, counter, rest_pos, play_pop, pad_data)
	helper.set_plantation_ref(_plantation)
	if helper.has_method("set_peers_ref"):
		helper.set_peers_ref(_helpers)
	if helper.has_method("set_customers_ref"):
		helper.set_customers_ref(_customer_pool)
	if helper.has_method("set_navigator_ref"):
		helper.set_navigator_ref(_npc_nav)
	if helper.has_method("set_dining_ref"):
		helper.set_dining_ref(_dining_tables)
	_helpers.append(helper)
