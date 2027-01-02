extends Node3D
## Dinámicas interactivas únicas por sucursal (NO presentes en La Donutería):
## - Heladería Pop (donuts_2): Estación Criogénica (Cold Level + Modo Crío).
## - Chocolatería Real (donuts_3): Bóveda de Contratos Reales + Caldera Dorada (Hora Dorada).

signal dynamics_updated(info: Dictionary)

var _player: Node3D = null
var _branch_id: String = "donuts_1"
var _time: float = 0.0
var _sfx: AudioStreamPlayer = null

# Heladería Pop: Frío + Estación Criogénica
var cold_level: float = 100.0
var cryo_timer: float = 0.0
var _ice_node: Node3D = null
var _ice_crystal: Node3D = null
var _ice_lbl: Label3D = null
var _ice_pad_pos := Vector3(-1.5, 0.105, -4.89)

# Chocolatería Real: Bóveda de Contratos + Caldera Dorada
var contract_item: String = "barra_clasica"
var contract_need: int = 4
var contract_have: int = 0
var contract_reward: int = 18000
var contract_rank: int = 1
var _vault_node: Node3D = null
var _vault_lbl: Label3D = null
var _vault_icon_holder: Node3D = null
var _vault_pos := Vector3(-8.32, 0.105, -8.02)
var _vault_cd: float = 0.0
var _deposits := {}

var boiler_charge: float = 0.0
var golden_hour_timer: float = 0.0
var _boiler_node: Node3D = null
var _boiler_core: MeshInstance3D = null
var _boiler_lbl: Label3D = null
var _boiler_pos := Vector3(-2.14, 0.105, -8.02)
var _ui_emit_timer: float = 0.0


func setup(player_ref: Node3D) -> void:
	_player = player_ref
	_branch_id = GameState.current_branch_id
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	GameState.pad_purchased.connect(_on_purchase)
	if GameState.is_pad_purchased("pad_oven"):
		_open_workshop()


func _on_purchase(pad: Dictionary) -> void:
	if pad.id == "pad_oven":
		_open_workshop()


func _open_workshop() -> void:
	if _branch_id == "donuts_2":
		_build_ice_station()
	elif _branch_id == "donuts_3":
		_build_contract_vault()
		_build_golden_boiler()
		_roll_new_contract()
	for station in [_ice_node,_boiler_node,_vault_node]:
		if station:
			var body := StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var radius := CylinderShape3D.new()
			radius.radius = 0.64
			radius.height = 1.55
			shape.shape = radius
			shape.position.y = 0.78
			body.add_child(shape)
			station.add_child(body)
	_emit_state()


func on_sale_completed() -> void:
	if _branch_id == "donuts_3" and golden_hour_timer <= 0.0:
		boiler_charge = minf(100.0, boiler_charge + 14.0)
		_emit_state()


func get_machine_speed_bonus() -> float:
	if _branch_id == "donuts_2":
		if cryo_timer > 0.0:
			return 1.5
		if cold_level <= 10.0:
			return 0.78
	elif _branch_id == "donuts_3":
		var rank_bonus: float = 1.0 + float(contract_rank - 1) * 0.08
		if golden_hour_timer > 0.0:
			return 2.0 * rank_bonus
		return rank_bonus
	return 1.0


func get_sale_mult_bonus() -> float:
	if _branch_id == "donuts_2" and cryo_timer > 0.0:
		return 1.4
	if _branch_id == "donuts_3" and golden_hour_timer > 0.0:
		return 2.0
	return 1.0


func get_output_bonus() -> int:
	if _branch_id == "donuts_3" and golden_hour_timer > 0.0:
		return 1
	return 0


func _mat(col: Color, rough: float = 0.55, emit: bool = false, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.55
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


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 12
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_ice_station() -> void:
	_ice_node = Node3D.new()
	_ice_node.name = "IceStation"
	_ice_node.position = _ice_pad_pos
	add_child(_ice_node)

	var base := preload("res://scripts/city/model.gd").new()
	base.tube(Vector3(0,0.044,0),1.2,0.058,"47bacc",1,Vector3.ZERO,24)
	base.tube(Vector3(0,0.085,0),1.138,0.045,"e1fffd",1,Vector3.ZERO,24)
	base.tube(Vector3(0,0.233,0),0.801,0.275,"355692",0.847)
	base.tube(Vector3(0,0.439,0),0.686,0.212,"30c7ca")
	base.ring(Vector3(0,0.557,0),0.674,0.075,"fff9de")
	base.tube(Vector3(0,0.583,0),0.611,0.082,"78ddff")
	for i in 8:
		var a := TAU*i/8.0
		base.ball(Vector3(cos(a)*0.947,0.116,sin(a)*0.947),Vector3(0.131,0.066,0.131),"698acd")
	base.build(_ice_node,"Criostato")
	_ice_crystal = Node3D.new()
	_ice_crystal.position = Vector3(0.0, 1.15, 0.0)
	_ice_node.add_child(_ice_crystal)
	var crystal := preload("res://scripts/city/model.gd").new()
	for i in 3:
		var a := (i-1)*0.32
		var off := Vector3(a,-absf(a)*0.39,0)
		var radius := 0.32-absf(a)*0.45
		var c := "56ccff" if i==1 else "378ae3"
		crystal.tube(off,radius,0.513,c,0.784,Vector3(0,0,-a),6)
		crystal.tube(off+Vector3(a*0.452,0.409,0),radius*0.812,0.323,"b0f8ff",0.043,Vector3(0,0,-a),6)
		crystal.tube(off-Vector3(a*0.439,0.323,0),radius*0.344,0.192,"4a99d7",2.97,Vector3(0,0,-a),6)
	crystal.build(_ice_crystal,"Cristales")

	_ice_lbl = Label3D.new()
	_ice_lbl.font = BrandStyle.font_black()
	_ice_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_ice_lbl.font_size = 42
	_ice_lbl.outline_size = 11
	_ice_lbl.modulate = Color(0.82, 0.98, 1.0)
	_ice_lbl.outline_modulate = Color(0.06, 0.24, 0.42)
	_ice_lbl.position = Vector3(0.0, 2.05, 0.0)
	_ice_node.add_child(_ice_lbl)


func _build_contract_vault() -> void:
	_vault_node = Node3D.new()
	_vault_node.name = "ContractVault"
	_vault_node.position = _vault_pos
	add_child(_vault_node)

	var gold := _mat(Color(0.96, 0.78, 0.22), 0.28, false, 0.65)
	var navy := _mat(Color(0.14, 0.24, 0.50), 0.48)
	var marble := _mat(Color(0.94, 0.90, 0.82), 0.42)
	var velvet := _mat(Color(0.66, 0.10, 0.18), 0.80)

	# Pedestal escalonado octogonal elegante (sin cubo gigante ni aro neón chillón)
	var ring := _cyl(_vault_node, 1.05, 0.045, Vector3(0.0, 0.022, 0.0), gold)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(_vault_node, 0.88, 0.10, Vector3(0.0, 0.09, 0.0), marble)
	_cyl(_vault_node, 0.62, 0.66, Vector3(0.0, 0.46, 0.0), navy)
	for px in [-0.46, 0.46]:
		for pz in [-0.40, 0.40]:
			_cyl(_vault_node, 0.065, 0.72, Vector3(px, 0.48, pz), gold)
	_cyl(_vault_node, 0.76, 0.10, Vector3(0.0, 0.84, 0.0), gold)
	_cyl(_vault_node, 0.60, 0.08, Vector3(0.0, 0.92, 0.0), velvet)
	# Arco dorado fino enmarcando el pedido flotante
	var arch := MeshInstance3D.new()
	var am := TorusMesh.new(); am.inner_radius = 0.44; am.outer_radius = 0.50; am.rings = 18; am.ring_segments = 8; am.material = gold
	arch.mesh = am; arch.position = Vector3(0.0, 1.38, -0.22); arch.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_vault_node.add_child(arch)

	_vault_icon_holder = Node3D.new()
	_vault_icon_holder.position = Vector3(0.0, 1.38, 0.0)
	_vault_node.add_child(_vault_icon_holder)

	_vault_lbl = Label3D.new()
	_vault_lbl.font = BrandStyle.font_black()
	_vault_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_vault_lbl.font_size = 26
	_vault_lbl.pixel_size = 0.0052
	_vault_lbl.outline_size = 10
	_vault_lbl.modulate = Color(1.0, 0.92, 0.42)
	_vault_lbl.outline_modulate = Color(0.16, 0.10, 0.02)
	_vault_lbl.position = Vector3(0.0, 2.24, 0.0)
	_vault_node.add_child(_vault_lbl)


func _build_golden_boiler() -> void:
	_boiler_node = Node3D.new()
	_boiler_node.name = "GoldenBoiler"
	_boiler_node.position = _boiler_pos
	add_child(_boiler_node)

	var gold := _mat(Color(0.96, 0.78, 0.22), 0.28, false, 0.65)
	var copper := _mat(Color(0.72, 0.38, 0.18), 0.34, false, 0.58)
	var marble := _mat(Color(0.94, 0.90, 0.82), 0.44)
	var dark_choco := _mat(Color(0.28, 0.14, 0.08), 0.28)

	# Caldera de templado chocolatera en cobre y latón (aro discreto + bandas + mirilla + caño)
	var ring := _cyl(_boiler_node, 1.02, 0.045, Vector3(0.0, 0.022, 0.0), gold)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(_boiler_node, 0.82, 0.12, Vector3(0.0, 0.09, 0.0), marble)
	_cyl(_boiler_node, 0.60, 0.96, Vector3(0.0, 0.62, 0.0), copper)
	for hy in [0.32, 0.64, 0.98]:
		var hoop := MeshInstance3D.new()
		var hm := TorusMesh.new(); hm.inner_radius = 0.57; hm.outer_radius = 0.635; hm.rings = 18; hm.ring_segments = 8; hm.material = gold
		hoop.mesh = hm; hoop.position = Vector3(0.0, hy, 0.0)
		_boiler_node.add_child(hoop)
	# Cúpula superior y chimenea de vapor dorada
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new(); dm.radius = 0.58; dm.height = 0.52; dm.radial_segments = 16; dm.rings = 8; dm.material = copper
	dome.mesh = dm; dome.position = Vector3(0.0, 1.08, 0.0)
	_boiler_node.add_child(dome)
	_cyl(_boiler_node, 0.14, 0.48, Vector3(0.0, 1.50, 0.0), gold)
	_cyl(_boiler_node, 0.22, 0.07, Vector3(0.0, 1.76, 0.0), gold)
	# Mirilla frontal luminosa de chocolate dorado
	_boiler_core = _cyl(_boiler_node, 0.26, 0.14, Vector3(0.0, 0.72, 0.54), _mat(Color(1.0, 0.62, 0.14), 0.22, true))
	_boiler_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	# Caño vertedor lateral con chorro de chocolate oscuro
	var spout := _cyl(_boiler_node, 0.07, 0.34, Vector3(0.68, 0.62, 0.0), gold)
	spout.rotation_degrees = Vector3(0.0, 0.0, 72.0)
	_cyl(_boiler_node, 0.045, 0.42, Vector3(0.84, 0.36, 0.0), dark_choco)
	_cyl(_boiler_node, 0.20, 0.08, Vector3(0.84, 0.18, 0.0), dark_choco)

	_boiler_lbl = Label3D.new()
	_boiler_lbl.font = BrandStyle.font_black()
	_boiler_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_boiler_lbl.font_size = 26
	_boiler_lbl.pixel_size = 0.0052
	_boiler_lbl.outline_size = 10
	_boiler_lbl.modulate = Color(1.0, 0.88, 0.36)
	_boiler_lbl.outline_modulate = Color(0.22, 0.08, 0.02)
	_boiler_lbl.position = Vector3(0.0, 2.24, 0.0)
	_boiler_node.add_child(_boiler_lbl)


func contract_state() -> Dictionary:
	return {"item":contract_item,"rank":contract_rank,"have":contract_have,"stock":_deposits.duplicate(),"reward":contract_reward}


func restore_contract(state: Dictionary) -> void:
	if state.is_empty() or not _vault_node:
		return
	_deposits = state.get("stock",{}).duplicate()
	contract_rank = maxi(1,int(state.rank))
	_roll_new_contract(str(state.item))
	contract_have = clampi(int(state.have),0,contract_need-1)
	contract_reward = int(state.reward)
	_refresh_labels()
	_emit_state()


func _roll_new_contract(saved_item := "") -> void:
	var opts := [GameState.get_base_product()]
	if GameState.is_pad_purchased("pad_glazer"):
		opts.append(GameState.get_mid_product())
	if GameState.is_pad_purchased("pad_decorator"):
		opts.append(GameState.get_top_product())
	contract_item = saved_item if saved_item in opts else str(opts.pick_random())
	contract_need = clampi(3 + contract_rank, 4, 8)
	contract_have = 0
	var base_v: int = maxi(400, GameState.get_item_base_value(contract_item))
	contract_reward = int(round(float(base_v * contract_need) * 2.2 * GameState.sell_value_mult))
	if _vault_icon_holder != null:
		for ch in _vault_icon_holder.get_children():
			ch.queue_free()
		var vis: Node3D = GameState.create_item_visual(contract_item, Vector3(0.62, 0.24, 0.62), 0.4)
		_vault_icon_holder.add_child(vis)
	_refresh_labels()


func _process(delta: float) -> void:
	if not _ice_node and not _boiler_node:
		return
	_time += delta
	_ui_emit_timer += delta
	var ppos: Vector3 = _player.global_position if _player != null else Vector3(999.0, 0.0, 999.0)

	if _branch_id == "donuts_2":
		if _ice_crystal != null:
			_ice_crystal.rotate_y(delta * (3.2 if cryo_timer > 0.0 else 1.2))
			_ice_crystal.position.y = 1.15 + sin(_time * 2.8) * 0.09
		if cryo_timer > 0.0:
			cryo_timer = maxf(0.0, cryo_timer - delta)
			cold_level = 100.0
		else:
			var drain: float = 5.2 if GameState.heat_wave_active else 2.2
			cold_level = maxf(0.0, cold_level - drain * delta)
		if ppos.distance_to(_ice_pad_pos) < 1.85 and (cold_level < 85.0 or cryo_timer <= 0.0):
			cold_level = 100.0
			cryo_timer = 14.0
			_play("fever_chime")
			_spawn_pop("MODO CRÍO ×1.5!", _ice_pad_pos + Vector3(0.0, 2.3, 0.0), Color(0.45, 0.96, 1.0))
			_emit_state()
		_refresh_labels()

	elif _branch_id == "donuts_3":
		if _vault_icon_holder != null:
			_vault_icon_holder.rotate_y(delta * 1.5)
			_vault_icon_holder.position.y = 1.38 + sin(_time * 2.4) * 0.08
		if golden_hour_timer > 0.0:
			golden_hour_timer = maxf(0.0, golden_hour_timer - delta)
			boiler_charge = (golden_hour_timer / 18.0) * 100.0
		if _boiler_core != null:
			_boiler_core.scale.y = 0.35 + (boiler_charge / 100.0) * 1.05
		if _player and ppos.distance_to(_vault_pos) < 1.52 and _player.has_item(contract_item):
			_deposits[contract_item] = int(_deposits.get(contract_item,0)) + _player.unload(contract_item,_vault_pos+Vector3.UP*1.1)
			_play("drop")
		_vault_cd -= delta
		if _vault_cd <= 0 and int(_deposits.get(contract_item,0)) > 0:
			_vault_cd = 0.18
			_deposits[contract_item] -= 1
			contract_have += 1
			if contract_have >= contract_need:
				var prize := contract_reward
				contract_rank += 1
				_roll_new_contract()
				GameState.add_money(prize)
				_play("cash")
				_spawn_pop("CONTRATO +$%s!" % GameState.format_money(prize),_vault_pos+Vector3.UP*2.6,Color("ffdd42"))
			_emit_state()
		if ppos.distance_to(_boiler_pos) < 1.85 and boiler_charge >= 100.0 and golden_hour_timer <= 0.0:
			golden_hour_timer = 18.0
			_play("fever_chime")
			_spawn_pop("HORA DORADA ×2!", _boiler_pos + Vector3(0.0, 2.5, 0.0), Color(1.0, 0.88, 0.22))
			_emit_state()
		_refresh_labels()

	if _ui_emit_timer >= 0.35:
		_ui_emit_timer = 0.0
		_emit_state()


func _refresh_labels() -> void:
	if _ice_lbl != null:
		if cryo_timer > 0.0:
			_ice_lbl.text = "CRÍO ×1.5  %ds" % int(ceil(cryo_timer))
			_ice_lbl.modulate = Color(0.55, 1.0, 1.0)
		elif cold_level <= 20.0:
			_ice_lbl.text = "¡RECARGAR FRÍO!"
			_ice_lbl.modulate = Color(1.0, 0.42, 0.32)
		else:
			_ice_lbl.text = "FRÍO %d%%" % int(round(cold_level))
			_ice_lbl.modulate = Color(0.84, 0.96, 1.0)
	if _vault_lbl != null:
		_vault_lbl.text = "CONTRATO %d/%d\n+$%s" % [contract_have, contract_need, GameState.format_money(contract_reward)]
		var reserved := 0
		for n in _deposits.values():
			reserved += int(n)
		if reserved:
			_vault_lbl.text += " · ×%d" % reserved
	if _boiler_lbl != null:
		if golden_hour_timer > 0.0:
			_boiler_lbl.text = "HORA DORADA %ds" % int(ceil(golden_hour_timer))
			_boiler_lbl.modulate = Color(1.0, 0.96, 0.42)
		elif boiler_charge >= 100.0:
			_boiler_lbl.text = "¡ACTIVAR ×2!"
			_boiler_lbl.modulate = Color(0.42, 1.0, 0.56)
		else:
			_boiler_lbl.text = "CALDERA %d%%" % int(round(boiler_charge))
			_boiler_lbl.modulate = Color(1.0, 0.82, 0.38)


func _emit_state() -> void:
	if _branch_id == "donuts_2":
		dynamics_updated.emit({
			"mode": "cold",
			"cold": cold_level,
			"cryo_left": cryo_timer,
		})
	elif _branch_id == "donuts_3":
		dynamics_updated.emit({
			"mode": "royal",
			"contract_have": contract_have,
			"contract_need": contract_need,
			"contract_reward": contract_reward,
			"contract_rank": contract_rank,
			"boiler": boiler_charge,
			"golden_left": golden_hour_timer,
		})
	else:
		dynamics_updated.emit({"mode": "classic"})


func _play(tone: String) -> void:
	if _sfx != null:
		_sfx.stream = SoundFX.get_tone(tone)
		_sfx.play()


func _spawn_pop(txt: String, world_pos: Vector3, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 12
	lbl.modulate = col
	lbl.outline_modulate = Color(0.12, 0.08, 0.06)
	get_parent().add_child(lbl)
	lbl.global_position = world_pos
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", world_pos.y + 1.1, 0.85)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85)
	tw.chain().tween_callback(lbl.queue_free)

