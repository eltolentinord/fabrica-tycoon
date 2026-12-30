extends Node3D
## Ventanilla real de Drive-Thru estilo Pizza Ready!:
## Reutiliza gourmet_car.glb, recibe pedidos en lote (x3-x5) de cualquier producto vendible,
## deja una montaña independiente de billetes verdes con bono x1.6 y pitch ascendente.

const CAR_SCRIPT := preload("res://scripts/world/car.gd")

const WINDOW_POS := Vector3(11.6, 0.0, 10.6)
const DROP_POS := Vector3(10.6, 0.0, 8.90)
const CASH_POS := Vector3(13.15, 0.0, 8.90)
const DROP_RADIUS := 2.60
const CASH_RADIUS := 2.60
const LANE_Z := 12.25
const ROAD_IN_Z := 14.50
const ROAD_OUT_Z := 17.10

var _player: Node3D = null
var _cars: Array[Dictionary] = []
var _spawn_cd: float = 0.25
var _serve_cd: float = 0.0
var _pending_cash: int = 0
var _cash_pitch_step: int = 0
var _cash_pitch_idle: float = 0.0
var _cash_stack: Node3D = null
var _drop_plate: MeshInstance3D = null
var _cash_plate: MeshInstance3D = null
var _order_lbl: Label3D = null
var _cash_lbl: Label3D = null
var _built: bool = false


func setup(player_ref: Node3D, play_pop: bool = true) -> void:
	_player = player_ref
	if _built:
		return
	_built = true
	_build_booth(play_pop)
	_init_drive_thru_cars()


func is_built() -> bool:
	return _built


func _build_booth(play_pop: bool) -> void:
	var btheme := GameState.get_branch_theme()
	var main_col := Color(0.92, 0.34, 0.32)
	var acc_col := Color(0.98, 0.82, 0.24)
	if btheme == "strawberry":
		main_col = Color(0.98, 0.42, 0.66)
		acc_col = Color(0.42, 0.90, 0.86)
	elif btheme == "cacao":
		main_col = Color(0.16, 0.30, 0.66)
		acc_col = Color(0.96, 0.78, 0.22)

	var m_main := _mat(main_col, 0.62)
	var m_cream := _mat(Color(0.98, 0.96, 0.91), 0.72)
	var m_acc := _mat(acc_col, 0.48)
	var m_dark := _mat(Color(0.24, 0.22, 0.26), 0.78)
	var m_glass := _mat(Color(0.62, 0.90, 1.0), 0.20, 0.14)
	var m_drop := _mat(Color(0.20, 0.62, 0.96), 0.74)
	var m_cash := _mat(Color(0.18, 0.76, 0.34), 0.74)

	# Carril asfaltado del Drive-Thru junto a la ventanilla
	var lane := _box(self, Vector3(11.4, 0.03, 2.45), Vector3(13.2, 0.052, LANE_Z), _mat(Color(0.24, 0.27, 0.33), 0.92))
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for dx in [9.4, 11.4, 13.4, 15.4]:
		var ar := _box(self, Vector3(0.70, 0.02, 0.16), Vector3(dx, 0.070, LANE_Z), m_acc)
		ar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var booth := Node3D.new()
	booth.name = "DriveThruBooth"
	booth.position = WINDOW_POS
	add_child(booth)

	# Caseta con toldo rayado, ventanilla de vidrio y letrero brillante
	_box(booth, Vector3(3.1, 1.10, 1.35), Vector3(0.0, 0.55, 0.0), m_main)
	_box(booth, Vector3(3.25, 0.12, 1.52), Vector3(0.0, 1.14, 0.0), m_cream)
	_box(booth, Vector3(2.45, 0.92, 0.10), Vector3(0.0, 1.62, 0.52), m_glass)
	for px in [-1.42, 1.42]:
		_box(booth, Vector3(0.22, 1.25, 1.25), Vector3(px, 1.72, 0.0), m_cream)
	for si in range(5):
		var aw := _box(booth, Vector3(0.66, 0.22, 1.95), Vector3(-1.32 + float(si) * 0.66, 2.38, 0.18), m_main if si % 2 == 0 else m_cream)
		aw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(booth, Vector3(2.90, 0.56, 0.18), Vector3(0.0, 2.86, 0.10), m_dark)

	var sign_lbl := Label3D.new()
	sign_lbl.font = BrandStyle.font_black()
	sign_lbl.text = "DRIVE-THRU"
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.position = Vector3(0.0, 3.48, 0.22)
	sign_lbl.font_size = 34
	sign_lbl.no_depth_test = true
	sign_lbl.pixel_size = 0.0068
	sign_lbl.outline_size = 10
	sign_lbl.modulate = acc_col.lightened(0.22)
	sign_lbl.outline_modulate = Color(0.14, 0.08, 0.06)
	booth.add_child(sign_lbl)

	# Alfombra azul de entrega (jugador coloca productos aquí)
	_drop_plate = _box(self, Vector3(1.85, 0.05, 1.65), DROP_POS + Vector3(0.0, 0.075, 0.0), m_drop)
	_drop_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dlbl := Label3D.new()
	dlbl.font = BrandStyle.font_black()
	dlbl.text = "AUTOS"
	dlbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	dlbl.position = DROP_POS + Vector3(0.0, 0.135, 0.0)
	dlbl.font_size = 28
	dlbl.pixel_size = 0.0068
	dlbl.outline_size = 9
	dlbl.modulate = Color.WHITE
	dlbl.outline_modulate = Color(0.06, 0.18, 0.36)
	add_child(dlbl)

	# Alfombra verde independiente para la montaña de billetes del Drive-Thru
	_cash_plate = _box(self, Vector3(1.85, 0.05, 1.65), CASH_POS + Vector3(0.0, 0.075, 0.0), m_cash)
	_cash_plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cash_stack = Node3D.new()
	_cash_stack.position = CASH_POS + Vector3(0.0, 0.10, 0.0)
	add_child(_cash_stack)

	_cash_lbl = Label3D.new()
	_cash_lbl.font = BrandStyle.font_black()
	_cash_lbl.text = "$"
	_cash_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_cash_lbl.position = CASH_POS + Vector3(0.0, 0.135, 0.0)
	_cash_lbl.font_size = 34
	_cash_lbl.pixel_size = 0.0068
	_cash_lbl.outline_size = 9
	_cash_lbl.modulate = Color(1.0, 0.96, 0.56)
	_cash_lbl.outline_modulate = Color(0.06, 0.24, 0.10)
	add_child(_cash_lbl)

	# Indicador flotante del pedido del coche líder
	_order_lbl = Label3D.new()
	_order_lbl.font = BrandStyle.font_black()
	_order_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_order_lbl.no_depth_test = true
	_order_lbl.font_size = 34
	_order_lbl.pixel_size = 0.0068
	_order_lbl.outline_size = 11
	_order_lbl.modulate = Color(1.0, 0.94, 0.42)
	_order_lbl.outline_modulate = Color(0.24, 0.10, 0.04)
	_order_lbl.position = Vector3(WINDOW_POS.x, 2.35, LANE_Z)
	_order_lbl.visible = false
	add_child(_order_lbl)

	if play_pop:
		booth.scale = Vector3(0.1, 0.1, 0.1)
		var tw := booth.create_tween()
		tw.tween_property(booth, "scale", Vector3(1.14, 1.14, 1.14), 0.22).set_trans(Tween.TRANS_BACK)
		tw.tween_property(booth, "scale", Vector3.ONE, 0.12)


func _init_drive_thru_cars() -> void:
	for i in range(2):
		var c := Node3D.new()
		c.set_script(CAR_SCRIPT)
		c.name = "DriveThruCar_%d" % i
		add_child(c)
		_cars.append({
			"node": c,
			"active": false,
			"waiting": false,
			"leaving": false,
			"need": 0,
			"got": 0,
			"slot": -1,
		})


func get_lead_waiting_car() -> Dictionary:
	for cd in _cars:
		if bool(cd["active"]) and bool(cd["waiting"]) and int(cd["slot"]) == 0:
			return cd
	return {}


func _process(delta: float) -> void:
	if not _built:
		return
	if _cash_pitch_idle > 0.0:
		_cash_pitch_idle -= delta
		if _cash_pitch_idle <= 0.0:
			_cash_pitch_step = 0
	if _serve_cd > 0.0:
		_serve_cd -= delta

	# Despacha nuevos coches al carril Drive-Thru (máx. 2 en cola)
	_spawn_cd -= delta
	if _spawn_cd <= 0.0:
		_spawn_cd = 5.5
		_try_spawn_car()

	# Comprueba si el coche llegó a la ventanilla
	var lead_found := false
	for cd in _cars:
		if not bool(cd["active"]):
			continue
		var car_n: Node3D = cd["node"]
		if bool(cd["leaving"]):
			if int(car_n.get("state")) == 0: # IDLE
				cd["active"] = false
				cd["leaving"] = false
				cd["slot"] = -1
			continue
		var slot: int = int(cd["slot"])
		if int(car_n.get("state")) == 2: # PARKED
			car_n.rotation.y = -PI * 0.5  # mirando a la izquierda hacia la salida
			if slot == 0:
				cd["waiting"] = true
				lead_found = true
				_order_lbl.visible = true
				_order_lbl.text = "AUTO %d/%d" % [int(cd["got"]), int(cd["need"])]
				_order_lbl.position.y = 2.35 + sin(Time.get_ticks_msec() * 0.006) * 0.08
	if not lead_found:
		_order_lbl.visible = false

	# Interacción automática fluida del jugador con la ventanilla y el dinero
	if _player != null and is_instance_valid(_player):
		var ppos: Vector3 = _player.global_position
		if lead_found and _serve_cd <= 0.0 and Vector2(ppos.x - DROP_POS.x, ppos.z - DROP_POS.z).length() <= DROP_RADIUS:
			_try_serve_from_player()
		if _pending_cash > 0 and Vector2(ppos.x - CASH_POS.x, ppos.z - CASH_POS.z).length() <= CASH_RADIUS:
			_collect_cash()


func _try_spawn_car() -> void:
	var busy_slots: Array[int] = []
	var free_cd: Dictionary = {}
	for cd in _cars:
		if bool(cd["active"]):
			if not bool(cd["leaving"]):
				busy_slots.append(int(cd["slot"]))
		elif free_cd.is_empty():
			free_cd = cd
	if free_cd.is_empty():
		return
	var target_slot: int = 0 if not (0 in busy_slots) else (1 if not (1 in busy_slots) else -1)
	if target_slot < 0:
		return

	var need_qty: int = randi_range(3, 5)
	var stop_x: float = WINDOW_POS.x + float(target_slot) * 4.5
	var car_n: Node3D = free_cd["node"]
	var start_pos := Vector3(26.0, 0.075, LANE_Z)
	var path: Array[Vector3] = [Vector3(stop_x + 2.0, 0.075, LANE_Z)]
	free_cd["active"] = true
	free_cd["waiting"] = false
	free_cd["leaving"] = false
	free_cd["need"] = need_qty
	free_cd["got"] = 0
	free_cd["slot"] = target_slot
	car_n.call("dispatch", start_pos, path, target_slot, Vector3(stop_x, 0.075, LANE_Z), Vector3(-28.0, 0.075, ROAD_OUT_Z))


func _try_serve_from_player() -> void:
	var lead: Dictionary = get_lead_waiting_car()
	if lead.is_empty() or _player == null:
		return
	var sell_opts := [GameState.get_top_product(), GameState.get_mid_product(), GameState.get_base_product()]
	for it in sell_opts:
		if it != "" and _player.call("has_item", it):
			var taken: String = str(_player.call("take_item", it))
			if taken != "":
				_serve_cd = 0.14
				_deliver_one_to_lead(taken, _player.global_position + Vector3(0.0, 1.15, 0.0))
				return


func _deliver_one_to_lead(item_type: String, from_pos: Vector3) -> void:
	var lead: Dictionary = get_lead_waiting_car()
	if lead.is_empty():
		return
	lead["got"] = int(lead["got"]) + 1
	GameState.spawn_item_arc(get_parent(), item_type, from_pos, Vector3(WINDOW_POS.x, 1.35, LANE_Z), 0.24)
	SoundFX.play_one_shot(self, "drop", 1.08, -3.0, 0.04)
	var base_p: int = maxi(12, GameState.get_item_base_value(item_type))
	var val: int = int(round(float(base_p) * GameState.get_item_value_mult(item_type) * GameState.sell_value_mult * GameState.get_active_sale_event_mult() * 1.6))
	_pending_cash += val
	_rebuild_cash_stack()
	if int(lead["got"]) >= int(lead["need"]):
		_complete_lead_car(lead)


func _complete_lead_car(lead: Dictionary) -> void:
	lead["waiting"] = false
	lead["leaving"] = true
	var car_n: Node3D = lead["node"]
	SoundFX.play_one_shot(self, "cash", 1.18, -2.0, 0.04)
	GameState.report_mission_event("sell", int(lead["need"]))
	var out_path: Array[Vector3] = [
		Vector3(WINDOW_POS.x - 4.2, 0.075, LANE_Z),
		Vector3(WINDOW_POS.x - 5.6, 0.075, ROAD_OUT_Z),
		Vector3(-26.0, 0.075, ROAD_OUT_Z),
	]
	car_n.call("drive_away", out_path)
	# Avanza el segundo coche en fila hacia la ventanilla
	for cd in _cars:
		if bool(cd["active"]) and not bool(cd["leaving"]) and int(cd["slot"]) == 1:
			cd["slot"] = 0
			var c2: Node3D = cd["node"]
			var p2: Array[Vector3] = [Vector3(WINDOW_POS.x + 1.0, 0.075, LANE_Z)]
			c2.call("dispatch", c2.global_position, p2, 0, Vector3(WINDOW_POS.x, 0.075, LANE_Z), Vector3(-28.0, 0.075, ROAD_OUT_Z))
			break


func _collect_cash() -> void:
	var amount: int = _pending_cash
	if amount <= 0:
		return
	_pending_cash = 0
	_rebuild_cash_stack()
	GameState.add_money(amount)
	var pitch: float = clampf(1.0 + float(_cash_pitch_step) * 0.06, 1.0, 1.42)
	_cash_pitch_step = mini(_cash_pitch_step + 1, 7)
	_cash_pitch_idle = 1.6
	SoundFX.play_one_shot(self, "cash", pitch, -1.0, 0.03)
	var lbl := Label3D.new()
	lbl.font = BrandStyle.font_black()
	lbl.text = "+$%s AUTO!" % GameState.format_money(amount)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 44
	lbl.outline_size = 12
	lbl.modulate = Color(0.32, 0.98, 0.50)
	lbl.outline_modulate = Color(0.06, 0.22, 0.10)
	get_parent().add_child(lbl)
	lbl.global_position = CASH_POS + Vector3(0.0, 1.4, 0.0)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.1, 0.70)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.70)
	tw.chain().tween_callback(lbl.queue_free)
	if _player != null:
		var cnt: int = clampi(ceili(float(amount) / 20.0), 3, 7)
		for bi in range(cnt):
			GameState.spawn_item_arc(get_parent(), "cash_bill", CASH_POS + Vector3(randf_range(-0.25, 0.25), 0.3, randf_range(-0.25, 0.25)), _player.global_position + Vector3(0.0, 1.15, 0.0), 0.25 + float(bi) * 0.03)


func _rebuild_cash_stack() -> void:
	if _cash_stack == null:
		return
	for ch in _cash_stack.get_children():
		ch.queue_free()
	if _pending_cash <= 0:
		return
	var bill_count: int = clampi(ceili(float(_pending_cash) / 14.0), 1, 24)
	for i in range(bill_count):
		var bill: Node3D = GameState.create_item_visual("cash_bill", Vector3(0.44, 0.10, 0.24), 0.45)
		var col: int = i % 2
		var row: int = floori(float(i) / 2.0)
		bill.position = Vector3((float(col) - 0.5) * 0.50, 0.06 + float(row) * 0.095, 0.0)
		_cash_stack.add_child(bill)


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi
