extends Node3D
## Mostrador de venta y casilla física de cobro.
## Recibe productos del jugador, los vende a los clientes y acumula billetes en el suelo.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

@onready var desk_mesh: MeshInstance3D = $DeskMesh
@onready var desk_col: CollisionShape3D = $DeskCollision/CollisionShape3D
@onready var drop_zone: Area3D = $DropZone
@onready var drop_col: CollisionShape3D = $DropZone/CollisionShape3D
@onready var drop_pad: MeshInstance3D = $DropZone/PadMesh
@onready var product_stack: Node3D = $ProductStack
@onready var cash_zone: Area3D = $CashZone
@onready var cash_col: CollisionShape3D = $CashZone/CollisionShape3D
@onready var cash_pad: MeshInstance3D = $CashZone/PadMesh
@onready var cash_stack: Node3D = $CashStack
@onready var title_label: Label3D = $TitleLabel
@onready var sfx_player: AudioStreamPlayer = $SfxPlayer

var stored_items: Array[String] = []
var max_items: int = 12
var pending_cash: int = 0
var queue_positions: Array[Vector3] = []
var _player_in_drop: Node3D = null
var _active_drop_pad: MeshInstance3D = null
var _player_in_cash: Node3D = null
var _transfer_timer: float = 0.0
var _collecting_cash: bool = false
var _sell_sfx_cd: float = 0.0
var _drop_zone_glaze: Area3D = null
var _drop_zone_prem: Area3D = null
var _drop_pad_glaze: MeshInstance3D = null
var _drop_pad_prem: MeshInstance3D = null
var _stack_glaze: Node3D = null
var _stack_prem: Node3D = null
var _drop_players: Dictionary = {}
var _tray_badges: Dictionary = {}


func _ready() -> void:
	max_items = GameState.get_counter_max_items()
	_setup_visuals()
	drop_zone.body_entered.connect(_on_drop_entered)
	drop_zone.body_exited.connect(_on_drop_exited)
	cash_zone.body_entered.connect(_on_cash_entered)
	cash_zone.body_exited.connect(_on_cash_exited)


func setup(pos: Vector3, play_pop: bool = true) -> void:
	position = pos
	if is_node_ready() and play_pop:
		_play_pop_in()


func _setup_visuals() -> void:
	# Mostrador largo con 3 bandejas separadas (Simple, Glaseada, Premium).
	var desk_box := BoxMesh.new()
	desk_box.size = Vector3(8.6, 0.86, 1.15)
	var desk_mat := StandardMaterial3D.new()
	desk_mat.albedo_color = Color(0.88, 0.76, 0.58)
	desk_mat.albedo_texture = TextureLoader.from_file("res://assets/textures/tex_wood.png")
	desk_mat.uv1_scale = Vector3(4.0, 1.0, 1.0)
	desk_mat.roughness = 0.86
	desk_mat.metallic_specular = 0.14
	desk_box.material = desk_mat
	desk_mesh.mesh = desk_box
	desk_mesh.position = Vector3(0.0, 0.43, 0.0)

	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(8.65, 1.4, 1.20)
	desk_col.shape = d_shape
	desk_col.position = Vector3(0.0, 0.7, 0.0)

	var zone_shape := BoxShape3D.new()
	zone_shape.size = Vector3(1.65, 1.4, 1.65)
	drop_col.shape = zone_shape
	drop_col.position = Vector3(0.0, 0.7, 0.0)
	cash_col.shape = zone_shape
	cash_col.position = Vector3(0.0, 0.7, 0.0)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.95, 0.96, 0.98)
	rim_mat.roughness = 0.85
	rim_mat.metallic_specular = 0.05

	var tlabels: Array = GameState.get_tray_labels()
	# Bandeja 1: base (también recibe producto intermedio al principio) — alineada con Horno (local x = -3.5)
	_style_drop_pad(drop_pad, str(tlabels[0]), Color(0.76, 0.52, 0.22), Color(0.38, 0.22, 0.06), rim_mat, GameState.get_base_product())
	drop_zone.position = Vector3(-3.5, 0.0, -1.85)
	product_stack.position = Vector3(-3.5, 0.96, 0.0)

	# Bandeja 2: media — alineada con Glaseadora (local x = 0.0)
	var gz := _create_extra_drop_zone("DropZoneGlaze", Vector3(0.0, 0.0, -1.85), zone_shape, str(tlabels[1]), Color(0.84, 0.36, 0.58), Color(0.42, 0.10, 0.24), rim_mat, GameState.get_mid_product())
	_drop_zone_glaze = gz["zone"]
	_drop_pad_glaze = gz["pad"]
	_stack_glaze = Node3D.new()
	_stack_glaze.name = "ProductStackGlaze"
	_stack_glaze.position = Vector3(0.0, 0.96, 0.0)
	add_child(_stack_glaze)

	# Bandeja 3: premium — alineada con Decoradora (local x = +3.5)
	var pz := _create_extra_drop_zone("DropZonePrem", Vector3(3.5, 0.0, -1.85), zone_shape, str(tlabels[2]), Color(0.56, 0.30, 0.80), Color(0.24, 0.10, 0.42), rim_mat, GameState.get_top_product())
	_drop_zone_prem = pz["zone"]
	_drop_pad_prem = pz["pad"]
	_stack_prem = Node3D.new()
	_stack_prem.name = "ProductStackPrem"
	_stack_prem.position = Vector3(3.5, 0.96, 0.0)
	add_child(_stack_prem)

	# Zona de cobro despejada en el extremo oeste del mostrador (junto al pasillo central).
	_style_drop_pad(cash_pad, "COBRAR", Color(0.18, 0.72, 0.36), Color(0.10, 0.24, 0.14), rim_mat, "cash_bill")
	cash_zone.position = Vector3(-5.85, 0.0, -0.85)
	cash_stack.position = Vector3(-5.85, 0.08, -0.85)

	_build_decor()
	_build_tray_badges()
	_refresh_upgrade_visuals()
	if not GameState.pad_purchased.is_connected(_on_counter_pad_purchased):
		GameState.pad_purchased.connect(_on_counter_pad_purchased)

	title_label.visible = false


func _on_counter_pad_purchased(_pd: Dictionary) -> void:
	_refresh_upgrade_visuals()


func _refresh_upgrade_visuals() -> void:
	var old := get_node_or_null("CounterUpgrades")
	if old != null:
		remove_child(old)
		old.queue_free()
	var grp := Node3D.new()
	grp.name = "CounterUpgrades"
	add_child(grp)
	# Valor de venta mejorado: moldura dorada frontal brillante.
	if GameState.sell_value_mult > 1.02:
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = Color(1.0, 0.82, 0.20); gmat.metallic = 0.65; gmat.roughness = 0.28
		var trim := MeshInstance3D.new()
		var tb := BoxMesh.new(); tb.size = Vector3(8.85, 0.14, 0.14); tb.material = gmat
		trim.mesh = tb; trim.position = Vector3(0.0, 0.88, 0.66)
		grp.add_child(trim)
	# Súper Vitrina (counter_stock_bonus > 0): alas laterales acristaladas de exhibición.
	if GameState.counter_stock_bonus > 0:
		var glass_mat := StandardMaterial3D.new()
		glass_mat.albedo_color = Color(0.68, 0.90, 1.0, 0.55); glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass_mat.roughness = 0.22
		var gold_mat := StandardMaterial3D.new()
		gold_mat.albedo_color = Color(1.0, 0.82, 0.22); gold_mat.metallic = 0.55; gold_mat.roughness = 0.30
		for sx in [-4.55, 4.55]:
			var shelf := MeshInstance3D.new()
			var sb := BoxMesh.new(); sb.size = Vector3(0.55, 0.92, 1.24); sb.material = gold_mat
			shelf.mesh = sb; shelf.position = Vector3(sx, 0.46, 0.0)
			grp.add_child(shelf)
			var dome := MeshInstance3D.new()
			var db := BoxMesh.new(); db.size = Vector3(0.50, 0.42, 1.12); db.material = glass_mat
			dome.mesh = db; dome.position = Vector3(sx, 1.12, 0.0)
			grp.add_child(dome)
	# Marketing (cartel/banderines luminosos creciendo según marketing_level).
	var m_lvl: int = mini(4, GameState.marketing_level)
	if m_lvl > 0:
		var pole_mat := StandardMaterial3D.new(); pole_mat.albedo_color = Color(0.28, 0.24, 0.26); pole_mat.roughness = 0.55
		var cols := [Color(0.98, 0.36, 0.56), Color(0.98, 0.80, 0.20), Color(0.26, 0.80, 0.98), Color(0.62, 0.38, 0.94)]
		for mi in range(m_lvl):
			var fx: float = -4.2 + float(mi) * 2.8
			var pole := MeshInstance3D.new()
			var pc := CylinderMesh.new(); pc.top_radius = 0.045; pc.bottom_radius = 0.055; pc.height = 1.9; pc.material = pole_mat
			pole.mesh = pc; pole.position = Vector3(fx, 1.85, -0.58)
			grp.add_child(pole)
			var fmat := StandardMaterial3D.new()
			fmat.albedo_color = cols[mi % cols.size()]; fmat.emission_enabled = true; fmat.emission = cols[mi % cols.size()]; fmat.emission_energy_multiplier = 0.42
			var flag := MeshInstance3D.new()
			var fb := BoxMesh.new(); fb.size = Vector3(0.56, 0.34, 0.06); fb.material = fmat
			flag.mesh = fb; flag.position = Vector3(fx + 0.28, 2.58, -0.58)
			grp.add_child(flag)


func _build_tray_badges() -> void:
	var defs := [
		[GameState.get_base_product(), Vector3(-3.5, 1.55, 0.0)],
		[GameState.get_mid_product(), Vector3(0.0, 1.55, 0.0)],
		[GameState.get_top_product(), Vector3(3.5, 1.55, 0.0)],
	]
	for d in defs:
		var lbl := Label3D.new()
		lbl.font = BrandStyle.font_black()
		lbl.name = "TrayBadge_" + str(d[0])
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.font_size = 30
		lbl.pixel_size = 0.0060
		lbl.outline_size = 11
		lbl.outline_modulate = Color(0.10, 0.12, 0.18)
		lbl.position = d[1]
		add_child(lbl)
		_tray_badges[str(d[0])] = lbl
	_update_tray_badges(0, 0, 0)


func _update_tray_badges(c_simple: int, c_glaze: int, c_prem: int) -> void:
	var counts := {
		GameState.get_base_product(): c_simple,
		GameState.get_mid_product(): c_glaze,
		GameState.get_top_product(): c_prem,
	}
	for k in counts.keys():
		var lbl: Label3D = _tray_badges.get(k) as Label3D
		if lbl == null:
			continue
		var n: int = int(counts[k])
		if n <= 0:
			lbl.text = "! 0"
			lbl.modulate = Color(1.0, 0.36, 0.32)
		else:
			lbl.text = "×%d" % n
			lbl.modulate = Color(1.0, 0.96, 0.80)


func _style_drop_pad(pad: MeshInstance3D, label_txt: String, fill_col: Color, outline_col: Color, rim_mat: Material, icon_item: String = "cash_bill") -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.38, 0.05, 1.38)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = fill_col
	mat.roughness = 0.88
	mat.metallic_specular = 0.06
	mesh.material = mat
	pad.mesh = mesh
	pad.position = Vector3(0.0, 0.120, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rim := MeshInstance3D.new()
	var rim_box := BoxMesh.new()
	rim_box.size = Vector3(1.52, 0.035, 1.52)
	rim_box.material = rim_mat
	rim.mesh = rim_box
	rim.position = Vector3(0.0, -0.008, 0.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad.add_child(rim)

	var ic_vis: Node3D = GameState.create_item_visual(icon_item, Vector3(0.40, 0.15, 0.40), 0.52)
	ic_vis.position = Vector3(-0.24, 0.09, -0.24)
	ic_vis.rotation_degrees = Vector3(22.0, 45.0, 0.0)
	pad.add_child(ic_vis)

	var lbl := Label3D.new()
	lbl.font = BrandStyle.font_black()
	lbl.text = label_txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, 0.26, -0.58)
	lbl.font_size = 24
	lbl.pixel_size = 0.0056
	lbl.outline_size = 10
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.outline_modulate = outline_col
	pad.add_child(lbl)


func _create_extra_drop_zone(zname: String, pos: Vector3, shape: Shape3D, label_txt: String, fill_col: Color, outline_col: Color, rim_mat: Material, icon_item: String = "cash_bill") -> Dictionary:
	var zone := Area3D.new()
	zone.name = zname
	zone.position = pos
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, 0.7, 0.0)
	zone.add_child(col)
	var pad := MeshInstance3D.new()
	pad.name = "PadMesh"
	_style_drop_pad(pad, label_txt, fill_col, outline_col, rim_mat, icon_item)
	zone.add_child(pad)
	zone.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_drop_players[zname] = body
			_player_in_drop = body
			_active_drop_pad = pad
			_transfer_timer = 0.0
	)
	zone.body_exited.connect(func(body: Node3D) -> void:
		if _drop_players.get(zname) == body:
			_drop_players.erase(zname)
			if _drop_players.is_empty():
				_player_in_drop = null
				_active_drop_pad = null
	)
	add_child(zone)
	return {"zone": zone, "pad": pad}


func get_drop_zone_for(item_type: String) -> Node3D:
	if item_type == GameState.get_mid_product() and _drop_zone_glaze != null:
		return _drop_zone_glaze
	if item_type == GameState.get_top_product() and _drop_zone_prem != null:
		return _drop_zone_prem
	return drop_zone


func _get_tray_stack_for(item_type: String) -> Node3D:
	if item_type == GameState.get_mid_product() and _stack_glaze != null:
		return _stack_glaze
	if item_type == GameState.get_top_product() and _stack_prem != null:
		return _stack_prem
	return product_stack


func _tray_bucket(item_type: String) -> String:
	if item_type == GameState.get_mid_product():
		return GameState.get_mid_product()
	if item_type == GameState.get_top_product():
		return GameState.get_top_product()
	return GameState.get_base_product()


func _build_decor() -> void:
	var decor := Node3D.new()
	decor.name = "Decor"
	add_child(decor)

	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.86, 0.82, 0.76)
	white_mat.albedo_texture = TextureLoader.from_file("res://assets/textures/tex_cream_tile.png")
	white_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	white_mat.roughness = 0.85
	white_mat.metallic_specular = 0.14

	var top := MeshInstance3D.new()
	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(8.75, 0.10, 1.28)
	top_mesh.material = white_mat
	top.mesh = top_mesh
	top.position = Vector3(0.0, 0.91, 0.0)
	decor.add_child(top)

	# 3 platos/bandejas de color sobre el mostrador para distinguir cada variedad.
	var tray_defs := [
		[-3.5, Color(0.95, 0.72, 0.30)],
		[0.0, Color(0.96, 0.50, 0.68)],
		[3.5, Color(0.68, 0.44, 0.92)],
	]
	for td in tray_defs:
		var plate := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(1.55, 0.05, 0.92)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = td[1]
		pmat.roughness = 0.68
		pm.material = pmat
		plate.mesh = pm
		plate.position = Vector3(float(td[0]), 0.965, 0.0)
		decor.add_child(plate)

	var reg_mat := StandardMaterial3D.new()
	reg_mat.albedo_color = Color(0.40, 0.72, 0.82)
	reg_mat.albedo_texture = TextureLoader.from_file("res://assets/textures/tex_steel.png")
	reg_mat.roughness = 0.68
	reg_mat.metallic_specular = 0.20
	var reg := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.55, 0.30, 0.48)
	rm.material = reg_mat
	reg.mesh = rm
	reg.position = Vector3(-4.0, 1.11, 0.0)
	decor.add_child(reg)


func _play_pop_in() -> void:
	scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.15, 1.15, 1.15), 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.1)


func _process(delta: float) -> void:
	if _cash_pitch_idle > 0.0:
		_cash_pitch_idle -= delta
		if _cash_pitch_idle <= 0.0:
			_cash_pitch_step = 0
	max_items = GameState.get_counter_max_items()
	var sh := get_node_or_null("SignBoardHolder") as Node3D
	if sh != null:
		GameState.animate_sign_board(sh, Time.get_ticks_msec() * 0.001, 2.75)
	if _player_in_cash != null and pending_cash > 0 and not _collecting_cash:
		_collect_cash()

	if _player_in_drop != null:
		_transfer_timer -= delta
		if _transfer_timer <= 0.0:
			_transfer_timer = 0.12
			_try_take_from_player()


func _try_take_from_player() -> void:
	if _player_in_drop == null or not _player_in_drop.has_method("has_item"):
		return
	for item in _player_in_drop.carried_items:
		var item_type: String = str(item)
		if item_type in ["masa", "pulpa_fria", "grano_tostado"] or not GameState.is_sellable(item_type):
			continue
		if _player_in_drop.has_item(item_type):
			var taken: String = _player_in_drop.take_item(item_type)
			if taken != "":
				var target_stack: Node3D = _get_tray_stack_for(taken)
				GameState.spawn_item_arc(
					get_parent(),
					taken,
					_player_in_drop.global_position + Vector3(0.0, 1.1, 0.0),
					target_stack.global_position + Vector3(0.0, 0.25, 0.0),
					0.22
				)
				var bounce_node: MeshInstance3D = _active_drop_pad if _active_drop_pad != null else drop_pad
				var dp_tw := bounce_node.create_tween()
				dp_tw.tween_property(bounce_node, "scale", Vector3(1.12, 1.0, 1.12), 0.06)
				dp_tw.tween_property(bounce_node, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK)
				stored_items.append(taken)
				_rebuild_product_stack()
				_play_sfx("drop", randf_range(0.92, 1.08), -4.5)
				return


func add_product(item_type: String) -> bool:
	if item_type in ["masa", "pulpa_fria", "grano_tostado"] or not GameState.is_sellable(item_type):
		return false
	stored_items.append(item_type)
	_rebuild_product_stack()
	return true


func has_product() -> bool:
	return stored_items.size() > 0


func has_product_for(item_type: String) -> bool:
	return item_type in stored_items


func get_stock_count(item_type: String) -> int:
	var n: int = 0
	for it in stored_items:
		if it == item_type:
			n += 1
	return n


func has_product_for_quality(min_quality: int, _allow_masa: bool = false) -> bool:
	for it in stored_items:
		if it in ["masa", "pulpa_fria", "grano_tostado"]:
			continue
		if GameState.get_item_quality(it) >= min_quality:
			return true
	return false


func sell_min_quality(min_quality: int, _allow_masa: bool = false, mult: float = 1.0, tip_mult: float = 1.0) -> Dictionary:
	var best_idx: int = -1
	var best_q: int = 999
	for i in range(stored_items.size()):
		var it: String = stored_items[i]
		if it in ["masa", "pulpa_fria", "grano_tostado"]:
			continue
		var q: int = GameState.get_item_quality(it)
		var ok: bool = (q >= min_quality)
		if ok and q < best_q:
			best_q = q
			best_idx = i
	if best_idx == -1:
		return {"sold": false}
	var item_type: String = stored_items[best_idx]
	stored_items.remove_at(best_idx)
	_rebuild_product_stack()
	var tray_stack: Node3D = _get_tray_stack_for(item_type)
	var front_window: Vector3 = Vector3(tray_stack.global_position.x, global_position.y + 0.95, global_position.z + 1.15)
	GameState.spawn_item_arc(get_parent(), item_type, tray_stack.global_position + Vector3(0.0, 0.2, 0.0), front_window, 0.22)
	var base_val: int = GameState.get_item_base_value(item_type)
	var m_mult: float = GameState.get_item_value_mult(item_type)
	var fresh_mult: float = 1.4 if (str(GameState.get_branch_meta().get("gimmick", "")) == "heat_wave" and tip_mult > 1.0) else 1.0
	var price: int = maxi(1, int(round(float(base_val) * m_mult * GameState.sell_value_mult * GameState.get_active_sale_event_mult() * fresh_mult * mult * tip_mult)))
	GameState.register_sale_combo()
	pending_cash += price
	_rebuild_cash_stack()
	_play_sale_fx(price)
	return {"sold": true, "item_type": item_type, "price": price}


## Vende una unidad del ítem pedido. `mult` es el multiplicador del rango del
## cliente y `tip_mult` la propina por atender rápido.
func sell_item_type(item_type: String, mult: float = 1.0, tip_mult: float = 1.0) -> Dictionary:
	var idx: int = stored_items.find(item_type)
	if idx == -1:
		return {"sold": false}
	stored_items.remove_at(idx)
	_rebuild_product_stack()
	var tray_stack: Node3D = _get_tray_stack_for(item_type)
	var front_window: Vector3 = Vector3(tray_stack.global_position.x, global_position.y + 0.95, global_position.z + 1.15)
	GameState.spawn_item_arc(get_parent(), item_type, tray_stack.global_position + Vector3(0.0, 0.2, 0.0), front_window, 0.22)
	var base_val: int = GameState.get_item_base_value(item_type)
	var m_mult: float = GameState.get_item_value_mult(item_type)
	var fresh_mult: float = 1.4 if (str(GameState.get_branch_meta().get("gimmick", "")) == "heat_wave" and tip_mult > 1.0) else 1.0
	var price: int = maxi(1, int(round(float(base_val) * m_mult * GameState.sell_value_mult * GameState.get_active_sale_event_mult() * fresh_mult * mult * tip_mult)))
	GameState.register_sale_combo()
	pending_cash += price
	_rebuild_cash_stack()
	_play_sale_fx(price)
	return {"sold": true, "item_type": item_type, "price": price}


func sell_one_product(mult: float = 1.0, tip_mult: float = 1.0) -> Dictionary:
	if stored_items.is_empty():
		return {"sold": false}
	var item_type: String = stored_items.pop_front()
	_rebuild_product_stack()
	var base_val: int = GameState.get_item_base_value(item_type)
	var price: int = maxi(1, int(round(float(base_val) * GameState.sell_value_mult * mult * tip_mult)))
	pending_cash += price
	_rebuild_cash_stack()
	_play_sale_fx(price)
	return {"sold": true, "item_type": item_type, "price": price}


func _play_sale_fx(price: int) -> void:
	GameState.report_mission_event("sell", 1)
	# Solo suena suavemente cuando estás cerca del mostrador y con pausa entre ventas
	var pl: Node3D = get_tree().get_first_node_in_group("player") as Node3D
	var now_s: float = float(Time.get_ticks_msec()) * 0.001
	if pl != null and pl.global_position.distance_to(global_position) <= 8.5 and now_s >= _sell_sfx_cd:
		_sell_sfx_cd = now_s + 0.55
		_play_sfx("sell", randf_range(0.95, 1.05), -9.0)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.06, 0.94, 1.06), 0.07)
	tw.tween_property(self, "scale", Vector3.ONE, 0.1)
	var lbl := Label3D.new()
	lbl.text = "+$" + GameState.format_money(price)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 52
	lbl.outline_size = 12
	lbl.modulate = Color(0.32, 0.94, 0.48)
	lbl.outline_modulate = Color(0.08, 0.18, 0.10)
	lbl.no_depth_test = true
	get_parent().add_child(lbl)
	lbl.global_position = global_position + Vector3(0.0, 1.85, 0.0)
	var ltw := lbl.create_tween()
	ltw.tween_property(lbl, "global_position:y", lbl.global_position.y + 0.9, 0.65)
	ltw.parallel().tween_property(lbl, "scale", Vector3(0.1, 0.1, 0.1), 0.65)
	ltw.tween_callback(lbl.queue_free)
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.95
	burst.amount = 7
	burst.lifetime = 0.45
	burst.direction = Vector3(0.0, 1.0, 0.0)
	burst.spread = 50.0
	burst.initial_velocity_min = 1.8
	burst.initial_velocity_max = 3.0
	burst.gravity = Vector3(0.0, -6.0, 0.0)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.09
	cm.bottom_radius = 0.09
	cm.height = 0.04
	cm.radial_segments = 6
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.98, 0.82, 0.20)
	cmat.roughness = 0.55
	cm.material = cmat
	burst.mesh = cm
	get_parent().add_child(burst)
	burst.global_position = global_position + Vector3(0.0, 1.1, 0.0)
	burst.emitting = true
	get_tree().create_timer(0.6).timeout.connect(burst.queue_free)


var _cash_pitch_step: int = 0
var _cash_pitch_idle: float = 0.0


func _collect_cash() -> void:
	if _collecting_cash or _player_in_cash == null:
		return
	_collecting_cash = true
	var amount: int = pending_cash
	pending_cash = 0
	GameState.add_money(amount)
	_rebuild_cash_stack()
	var pitch: float = clampf(1.0 + float(_cash_pitch_step) * 0.06, 1.0, 1.42)
	_cash_pitch_step = mini(_cash_pitch_step + 1, 7)
	_cash_pitch_idle = 1.6
	_play_sfx_oneshot("cash", pitch)
	_spawn_floating_cash_text("+$" + GameState.format_money(amount))
	_spawn_cash_flight(amount)
	var pad_tween := cash_pad.create_tween()
	pad_tween.tween_property(cash_pad, "scale", Vector3(1.16, 1.0, 1.16), 0.09)
	pad_tween.tween_property(cash_pad, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(0.08).timeout.connect(func() -> void: _collecting_cash = false)


func _spawn_cash_flight(amount: int) -> void:
	if amount <= 0:
		return
	var visual_count: int = clampi(ceili(float(amount) / 12.0), 3, 8)
	var destination: Vector3 = _player_in_cash.global_position + Vector3(0.0, 1.1, 0.0)
	for i in range(visual_count):
		var bill := GameState.create_item_visual("cash_bill", Vector3(0.38, 0.09, 0.21), 0.4)
		get_parent().add_child(bill)
		var start := cash_stack.global_position + Vector3(randf_range(-0.24, 0.24), 0.18 + float(i) * 0.035, randf_range(-0.20, 0.20))
		bill.global_position = start
		bill.rotation.y = randf_range(-0.6, 0.6)
		var mid := start.lerp(destination, 0.52) + Vector3(randf_range(-0.35, 0.35), randf_range(0.85, 1.35), randf_range(-0.25, 0.25))
		var fly := bill.create_tween()
		fly.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		fly.tween_property(bill, "global_position", mid, 0.24 + float(i) * 0.025)
		fly.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		fly.tween_property(bill, "global_position", destination, 0.25)
		fly.parallel().tween_property(bill, "rotation:y", bill.rotation.y + TAU, 0.49)
		fly.parallel().tween_property(bill, "scale", Vector3(0.05, 0.05, 0.05), 0.49)
		fly.tween_callback(bill.queue_free)


func _spawn_floating_cash_text(text_str: String) -> void:
	var lbl := Label3D.new()
	lbl.text = text_str
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 56
	lbl.outline_size = 12
	lbl.modulate = Color(0.3, 1.0, 0.45)
	get_parent().add_child(lbl)
	lbl.global_position = cash_stack.global_position + Vector3(0.0, 1.2, 0.0)

	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.4, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func get_queue_slot_position(slot_index: int) -> Vector3:
	if slot_index >= 0 and slot_index < queue_positions.size():
		return queue_positions[slot_index]
	var row: int = slot_index % 6
	var col: int = floori(float(slot_index) / 6.0)
	return global_position + Vector3(float(col) * 1.15, 0.0, 1.65 + float(row) * 1.25)


func _rebuild_product_stack() -> void:
	var simple_items: Array[String] = []
	var glaze_items: Array[String] = []
	var prem_items: Array[String] = []
	for it in stored_items:
		var bucket := _tray_bucket(it)
		if bucket == GameState.get_mid_product():
			glaze_items.append(it)
		elif bucket == GameState.get_top_product():
			prem_items.append(it)
		else:
			simple_items.append(it)
	_sync_tray_stack(product_stack, simple_items)
	if _stack_glaze != null:
		_sync_tray_stack(_stack_glaze, glaze_items)
	if _stack_prem != null:
		_sync_tray_stack(_stack_prem, prem_items)
	_update_tray_badges(simple_items.size(), glaze_items.size(), prem_items.size())


func _sync_tray_stack(container: Node3D, items: Array[String]) -> void:
	var vis_count: int = mini(items.size(), 24)
	while container.get_child_count() > vis_count:
		var last := container.get_child(container.get_child_count() - 1)
		container.remove_child(last)
		last.queue_free()

	for i in range(vis_count):
		var item_type: String = items[i]
		var existing: Node = container.get_child(i) if i < container.get_child_count() else null
		var col: int = i % 2
		var row: int = floori(float(i) / 2.0)
		var pos := Vector3((float(col) - 0.5) * 0.52, 0.08 + float(row) * 0.15, 0.0)
		if existing != null and str(existing.get_meta("item_type", "")) == item_type:
			(existing as Node3D).position = pos
			continue
		var item_vis: Node3D = GameState.create_item_visual(item_type, Vector3(0.42, 0.14, 0.42))
		item_vis.set_meta("item_type", item_type)
		item_vis.position = pos
		if existing != null:
			container.remove_child(existing)
			existing.queue_free()
			container.add_child(item_vis)
			container.move_child(item_vis, i)
		else:
			container.add_child(item_vis)


func _rebuild_cash_stack() -> void:
	for child in cash_stack.get_children():
		child.queue_free()
	if pending_cash <= 0:
		return
	var bill_count: int = clampi(ceili(float(pending_cash) / 8.0), 1, 24)
	for i in range(bill_count):
		var bill: Node3D = GameState.create_item_visual("cash_bill", Vector3(0.44, 0.10, 0.24), 0.45)
		var col: int = i % 2
		var row: int = floori(float(i) / 2.0)
		bill.position = Vector3((float(col) - 0.5) * 0.52, 0.06 + float(row) * 0.095, 0.0)
		cash_stack.add_child(bill)


func _play_sfx(kind: String, pitch: float = 1.0, volume_db: float = -2.0) -> void:
	sfx_player.stream = SoundFX.get_tone(kind)
	sfx_player.pitch_scale = pitch
	sfx_player.volume_db = volume_db
	sfx_player.play()


func _play_sfx_oneshot(kind: String, pitch: float = 1.0) -> void:
	SoundFX.play_one_shot(self, kind, pitch, -1.5, 0.03)


func _on_drop_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_drop_players["DropZoneSimple"] = body
		_player_in_drop = body
		_active_drop_pad = drop_pad
		_transfer_timer = 0.0


func _on_drop_exited(body: Node3D) -> void:
	if _drop_players.get("DropZoneSimple") == body:
		_drop_players.erase("DropZoneSimple")
		if _drop_players.is_empty():
			_player_in_drop = null
			_active_drop_pad = null


func _on_cash_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_in_cash = body


func _on_cash_exited(body: Node3D) -> void:
	if body == _player_in_cash:
		_player_in_cash = null

