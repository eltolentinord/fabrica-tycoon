class_name UpgradeProps
extends Node3D
## Muestra un objeto 3D físico, animado y temático en la tienda para CADA mejora comprada.
## Todos los props usan caché compartida de materiales/mallas y se ubican fuera de los pasillos.

var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _spawned: Dictionary = {}
var _spinners: Array[Dictionary] = []
var _blinkers: Array[Dictionary] = []
var _labels: Array[Dictionary] = []
var _player_ref: Node3D = null
var _label_poll_cd: float = 0.0
var _time: float = 0.0


func set_player_ref(p: Node3D) -> void:
	_player_ref = p


func _process(delta: float) -> void:
	if not _spinners.is_empty() or not _blinkers.is_empty():
		_time += delta
		for sp in _spinners:
			var n: Node3D = sp["node"]
			if is_instance_valid(n):
				n.rotate_y(delta * float(sp["speed"]))
		for bl in _blinkers:
			var m: StandardMaterial3D = bl["mat"]
			var base_e: float = float(bl["base"])
			m.emission_energy_multiplier = base_e * (0.45 + 0.55 * (0.5 + 0.5 * sin(_time * float(bl["freq"]) + float(bl["phase"]))))
	if _player_ref != null and not _labels.is_empty():
		_label_poll_cd -= delta
		if _label_poll_cd <= 0.0:
			_label_poll_cd = 0.16
			var ppos: Vector3 = _player_ref.global_position
			for ld in _labels:
				var l: Label3D = ld["lbl"]
				if is_instance_valid(l):
					var d_sq: float = ppos.distance_squared_to(ld["pos"])
					l.visible = d_sq <= 90.25  # < 9.5 m para mantener la vista limpia


func spawn_for_pad(pad_id: String, play_pop: bool = true) -> void:
	if _spawned.has(pad_id):
		return
	var branch := GameState.current_branch_id
	var theme := GameState.get_branch_theme()
	var is_choco := (branch == "donuts_3")
	var slot_info := _resolve_prop_spec(pad_id, theme, is_choco)
	if slot_info.is_empty():
		return
	_spawned[pad_id] = true

	var prop := Node3D.new()
	prop.name = "UpgProp_" + pad_id
	prop.position = slot_info["pos"]
	prop.rotation_degrees = Vector3(0.0, float(slot_info.get("rot_y", 0.0)), 0.0)
	add_child(prop)

	var kind: String = str(slot_info["kind"])
	var lbl_txt: String = str(slot_info.get("label", ""))
	var palette := _get_palette(theme)

	match kind:
		"carry_rack":
			_build_carry_rack(prop, palette)
		"speed_mat":
			_build_speed_mat(prop, palette, is_choco)
		"recipe_lectern":
			_build_recipe_lectern(prop, palette)
		"neon_sign":
			_build_neon_sign(prop, palette, lbl_txt)
		"turbo_unit":
			_build_turbo_unit(prop, palette)
		"double_mold":
			_build_mold_rack(prop, palette, false)
		"triple_arch":
			_build_overhead_arch(prop, palette, lbl_txt, Color(0.28, 0.94, 0.68))
		"lube_station":
			_build_lube_station(prop, palette)
		"xxl_shelf":
			_build_xxl_shelf(prop, palette)
		"auto_drone":
			_build_auto_drone(prop, palette)
		"cart_dock":
			_build_cart_dock(prop, palette)
		"harvest_rack":
			_build_harvest_rack(prop, palette, theme)
		"super_case":
			_build_super_case(prop, palette)
		"vip_tip_jar":
			_build_vip_tip_jar(prop, palette)
		"player_pro":
			_build_player_pro_locker(prop, palette)
		"overclock_arch":
			_build_overhead_arch(prop, palette, "24/7 TURBO", Color(1.0, 0.84, 0.24))

	if lbl_txt != "" and kind != "speed_mat" and kind != "neon_sign" and kind != "triple_arch" and kind != "overclock_arch":
		var l3 := Label3D.new()
		l3.font = BrandStyle.font_black()
		l3.text = lbl_txt
		l3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l3.position = Vector3(0.0, float(slot_info.get("label_y", 2.05)), 0.0)
		l3.font_size = 24
		l3.pixel_size = 0.0062
		l3.outline_size = 8
		l3.modulate = palette["gold"].lightened(0.25)
		l3.outline_modulate = Color(0.18, 0.10, 0.06)
		l3.visible = false
		prop.add_child(l3)
		_labels.append({"lbl": l3, "pos": prop.position})

	if play_pop:
		prop.scale = Vector3(0.08, 0.08, 0.08)
		var tw := prop.create_tween()
		tw.tween_property(prop, "scale", Vector3(1.16, 1.16, 1.16), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(prop, "scale", Vector3.ONE, 0.12)


func _get_palette(theme: String) -> Dictionary:
	if theme == "strawberry":
		return {
			"primary": Color(0.98, 0.42, 0.66),
			"secondary": Color(0.46, 0.90, 0.86),
			"dark": Color(0.56, 0.22, 0.42),
			"cream": Color(1.0, 0.96, 0.95),
			"gold": Color(1.0, 0.84, 0.24),
			"neon": Color(1.0, 0.46, 0.78),
		}
	if theme == "cacao":
		return {
			"primary": Color(0.16, 0.34, 0.72),
			"secondary": Color(0.52, 0.26, 0.14),
			"dark": Color(0.10, 0.18, 0.38),
			"cream": Color(0.96, 0.92, 0.82),
			"gold": Color(0.98, 0.78, 0.20),
			"neon": Color(1.0, 0.82, 0.24),
		}
	return {
		"primary": Color(0.94, 0.46, 0.38),
		"secondary": Color(0.36, 0.78, 0.66),
		"dark": Color(0.42, 0.25, 0.18),
		"cream": Color(0.98, 0.94, 0.86),
		"gold": Color(0.98, 0.80, 0.20),
		"neon": Color(1.0, 0.74, 0.24),
	}


func _resolve_prop_spec(pad_id: String, theme: String, is_choco: bool) -> Dictionary:
	# EspressoBar/GoldenTrophy ya los construye main.gd; aquí cubrimos TODO el resto de compras.
	match pad_id:
		"pad_upg_carry":
			var p := Vector3(-11.09, 0.0, 4.44) if is_choco else Vector3(-10.25, 0.0, 4.4)
			var l := "HIELERA+" if theme == "strawberry" else ("COFRE+" if theme == "cacao" else "BANDEJA+")
			return {"kind": "carry_rack", "pos": p, "rot_y": 90.0, "label": l, "label_y": 1.65}
		"pad_upg_speed":
			var p := Vector3(-2.6, 0.092, 0.8) if is_choco else (Vector3(-1.2, 0.092, 1.35) if theme == "strawberry" else Vector3(-2.6, 0.092, 0.2))
			return {"kind": "speed_mat", "pos": p, "rot_y": 0.0, "label": ""}
		"pad_upg_value":
			var p := Vector3(11.71, 0.0, 4.53) if is_choco else Vector3(10.56, 0.0, 3.56)
			return {"kind": "recipe_lectern", "pos": p, "rot_y": 0.0, "label": "RECETA+", "label_y": 1.85}
		"pad_upg_marketing":
			var p := Vector3(13.39, 0.0, 6.98) if is_choco else Vector3(12.45, 0.0, 7.34)
			var l := "NEÓN POP" if theme == "strawberry" else ("PRENSA VIP" if theme == "cacao" else "ABIERTO VIP")
			return {"kind": "neon_sign", "pos": p, "rot_y": 0.0, "label": l}
		"pad_upg_turbo_ovens", "pad_h_turbocool", "pad_c_turbine":
			var p := Vector3(-5.48, 0.0, -8.18) if is_choco else Vector3(-5.4, 0.0, -6.40)
			var l := "FRÍO TURBO" if theme == "strawberry" else ("TURBINA" if theme == "cacao" else "TURBO")
			return {"kind": "turbo_unit", "pos": p, "rot_y": 0.0, "label": l, "label_y": 2.20}
		"pad_prod_double_bake", "pad_h_double_scoop", "pad_c_double_mold":
			var p := Vector3(5.69, 0.0, -8.19) if is_choco else Vector3(0.4, 0.0, -6.38)
			return {"kind": "double_mold", "pos": p, "rot_y": 0.0, "label": "DOBLE ×2", "label_y": 1.95}
		"pad_prod_lubrication", "pad_h_steel_blades", "pad_c_diamond_gears":
			var p := Vector3(11.6, 0.0, -6.6) if is_choco else Vector3(10.22, 0.0, -4.8)
			return {"kind": "lube_station", "pos": p, "rot_y": -90.0, "label": "MANT.-45%", "label_y": 1.85}
		"pad_prod_xxl_trays", "pad_h_xxl_hoppers", "pad_c_vault_trays":
			var p := Vector3(-10.49, 0.0, -8.249) if is_choco else Vector3(-8.9, 0.0, -6.36)
			return {"kind": "xxl_shelf", "pos": p, "rot_y": 0.0, "label": "STOCK XXL", "label_y": 2.38}
		"pad_prod_super_motors":
			return {"kind": "turbo_unit", "pos": Vector3(5.6, 0.0, -6.40), "rot_y": 0.0, "label": "MOTOR II", "label_y": 2.20}
		"pad_prod_auto_repair", "pad_h_auto_repair", "pad_c_auto_engineer":
			var p := Vector3(11.6, 0.0, -3.2) if is_choco else Vector3(10.22, 0.0, -2.0)
			return {"kind": "auto_drone", "pos": p, "rot_y": -90.0, "label": "AUTO-FIX", "label_y": 2.08}
		"pad_prod_worker_carts", "pad_h_worker_carts", "pad_c_royal_team":
			var p := Vector3(11.6, 0.0, 0.4) if is_choco else Vector3(10.22, 0.0, 0.1)
			return {"kind": "cart_dock", "pos": p, "rot_y": -90.0, "label": "EQUIPO+", "label_y": 1.78}
		"pad_prod_fast_harvest", "pad_h_vacuum_pro", "pad_c_shaker_pro":
			var p := Vector3(-11.25, 0.0, -6.47) if is_choco else Vector3(-10.45, 0.0, -5.85)
			var l := "CAÑA PRO" if theme == "strawberry" else ("CACAO PRO" if theme == "cacao" else "CORTE PRO")
			return {"kind": "harvest_rack", "pos": p, "rot_y": 90.0, "label": l, "label_y": 1.92}
		"pad_prod_super_counter", "pad_h_mega_case", "pad_c_grand_display":
			var p := Vector3(11.42, 0.0, 6.01) if is_choco else Vector3(10.15, 0.0, 5.75)
			return {"kind": "super_case", "pos": p, "rot_y": 0.0, "label": "VITRINA+", "label_y": 1.90}
		"pad_upg_vip_tips", "pad_h_vip_tips", "pad_c_gold_tips":
			var p := Vector3(1.025, 0.0, 6.74) if is_choco else Vector3(0.45, 0.0, 6.15)
			return {"kind": "vip_tip_jar", "pos": p, "rot_y": 0.0, "label": "TIP VIP", "label_y": 1.78}
		"pad_upg_golden_tools":
			return {"kind": "player_pro", "pos": Vector3(-10.25, 0.0, -0.45), "rot_y": 90.0, "label": "PRO", "label_y": 2.05}
		"pad_prod_triple_line", "pad_h_triple_scoop", "pad_c_triple_mold":
			var p := Vector3(0.386, 0.0, -8.42) if is_choco else Vector3(3.491, 0.0, -6.09)
			return {"kind": "triple_arch", "pos": p, "rot_y": 0.0, "label": "LÍNEA ×3"}
		"pad_prod_overclock_247":
			return {"kind": "overclock_arch", "pos": Vector3(0.0, 0.0, -6.58), "rot_y": 0.0, "label": "24/7"}
	return {}


func _build_carry_rack(root: Node3D, pal: Dictionary) -> void:
	var m_dark := _mat(pal["dark"], 0.78)
	var m_prim := _mat(pal["primary"], 0.55)
	var m_cream := _mat(pal["cream"], 0.70)
	_box(root, Vector3(1.50, 0.14, 0.72), Vector3(0.0, 0.07, 0.0), m_dark)
	_box(root, Vector3(1.36, 0.72, 0.62), Vector3(0.0, 0.48, 0.0), m_prim)
	_box(root, Vector3(1.44, 0.12, 0.68), Vector3(0.0, 0.88, 0.0), m_cream)
	for ix in [-0.38, 0.0, 0.38]:
		_box(root, Vector3(0.30, 0.16, 0.36), Vector3(ix, 1.02, 0.0), _mat(pal["gold"], 0.38, 0.35))
		_box(root, Vector3(0.28, 0.14, 0.34), Vector3(ix, 1.18, 0.0), m_cream)


func _build_speed_mat(root: Node3D, pal: Dictionary, is_choco: bool) -> void:
	var len_x: float = 10.2 if is_choco else (5.4 if GameState.current_branch_id == "donuts_2" else 8.8)
	var m_base := _mat(pal["primary"].darkened(0.18), 0.76)
	var m_arr := _mat(pal["gold"], 0.35, 0.25, 0.45)
	_box(root, Vector3(len_x, 0.018, 1.08), Vector3.ZERO, m_base, false)
	for i in range(5):
		var ax: float = -len_x * 0.4 + float(i) * (len_x * 0.2)
		var bar1 := _box(root, Vector3(0.42, 0.022, 0.14), Vector3(ax, 0.008, -0.18), m_arr, false)
		bar1.rotation_degrees = Vector3(0.0, -32.0, 0.0)
		var bar2 := _box(root, Vector3(0.42, 0.022, 0.14), Vector3(ax, 0.008, 0.18), m_arr, false)
		bar2.rotation_degrees = Vector3(0.0, 32.0, 0.0)


func _build_recipe_lectern(root: Node3D, pal: Dictionary) -> void:
	var m_dark := _mat(pal["dark"], 0.78)
	var m_gold := _mat(pal["gold"], 0.28, 0.60)
	var m_cream := _mat(pal["cream"], 0.72)
	_cyl(root, 0.34, 0.10, Vector3(0.0, 0.05, 0.0), m_gold)
	_cyl(root, 0.09, 1.05, Vector3(0.0, 0.58, 0.0), m_dark)
	var desk := _box(root, Vector3(0.86, 0.08, 0.60), Vector3(0.0, 1.12, 0.0), m_dark)
	desk.rotation_degrees = Vector3(26.0, 0.0, 0.0)
	var page_l := _box(root, Vector3(0.34, 0.06, 0.46), Vector3(-0.18, 1.19, 0.02), m_cream, false)
	page_l.rotation_degrees = Vector3(26.0, 0.0, -6.0)
	var page_r := _box(root, Vector3(0.34, 0.06, 0.46), Vector3(0.18, 1.19, 0.02), m_cream, false)
	page_r.rotation_degrees = Vector3(26.0, 0.0, 6.0)
	var seal := _sphere(root, 0.09, Vector3(0.0, 1.32, 0.14), m_gold, false)
	_spinners.append({"node": seal, "speed": 1.6})


func _build_neon_sign(root: Node3D, pal: Dictionary, txt: String) -> void:
	var m_metal := _mat(Color(0.24, 0.26, 0.32), 0.45, 0.45)
	var m_neon := _mat(pal["neon"], 0.22, 0.0, 0.85)
	_blinkers.append({"mat": m_neon, "base": 0.85, "freq": 3.4, "phase": 0.0})
	_cyl(root, 0.14, 0.14, Vector3(0.0, 0.07, 0.0), m_metal)
	_cyl(root, 0.06, 2.35, Vector3(0.0, 1.24, 0.0), m_metal)
	_box(root, Vector3(1.62, 0.68, 0.16), Vector3(0.0, 2.48, 0.0), m_metal, false)
	_box(root, Vector3(1.74, 0.78, 0.10), Vector3(0.0, 2.48, -0.02), m_neon, false)
	var l3 := Label3D.new()
	l3.font = BrandStyle.font_black()
	l3.text = txt
	l3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l3.position = Vector3(0.0, 3.08, 0.0)
	l3.font_size = 28
	l3.pixel_size = 0.0064
	l3.outline_size = 9
	l3.modulate = Color.WHITE
	l3.outline_modulate = pal["dark"]
	root.add_child(l3)


func _build_turbo_unit(root: Node3D, pal: Dictionary) -> void:
	var m_body := _mat(pal["cream"], 0.60, 0.12)
	var m_acc := _mat(pal["primary"], 0.48)
	var m_steel := _mat(Color(0.76, 0.80, 0.86), 0.32, 0.58)
	_box(root, Vector3(1.38, 1.22, 0.68), Vector3(0.0, 0.61, 0.0), m_body)
	_box(root, Vector3(1.46, 0.16, 0.74), Vector3(0.0, 1.26, 0.0), m_acc)
	var fan := Node3D.new()
	fan.position = Vector3(0.0, 0.64, 0.37)
	root.add_child(fan)
	_box(fan, Vector3(0.84, 0.14, 0.06), Vector3.ZERO, m_steel, false)
	_box(fan, Vector3(0.14, 0.84, 0.06), Vector3.ZERO, m_steel, false)
	var ring := _torus(root, 0.42, 0.49, Vector3(0.0, 0.64, 0.36), m_acc)
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_spinners.append({"node": fan, "speed": 6.5})


func _build_mold_rack(root: Node3D, pal: Dictionary, _is_triple: bool) -> void:
	var m_steel := _mat(Color(0.78, 0.82, 0.88), 0.30, 0.58)
	var m_gold := _mat(pal["gold"], 0.28, 0.58)
	for sx in [-0.62, 0.62]:
		_box(root, Vector3(0.10, 1.44, 0.58), Vector3(sx, 0.72, 0.0), m_steel)
	for sy in [0.42, 0.90, 1.38]:
		_box(root, Vector3(1.36, 0.08, 0.56), Vector3(0.0, sy, 0.0), m_steel)
	for sx in [-0.34, 0.34]:
		_cyl(root, 0.18, 0.18, Vector3(sx, 0.56, 0.0), m_gold)
		_cyl(root, 0.18, 0.18, Vector3(sx, 1.04, 0.0), m_gold)


func _build_lube_station(root: Node3D, pal: Dictionary) -> void:
	var m_steel := _mat(Color(0.78, 0.82, 0.86), 0.30, 0.60)
	var m_sec := _mat(pal["secondary"], 0.48)
	var m_gold := _mat(pal["gold"], 0.30, 0.55)
	_box(root, Vector3(1.38, 0.12, 0.68), Vector3(0.0, 0.06, 0.0), m_steel)
	_cyl(root, 0.28, 0.76, Vector3(-0.32, 0.50, 0.0), m_sec)
	_cyl(root, 0.28, 0.76, Vector3(0.32, 0.50, 0.0), m_gold)
	_box(root, Vector3(0.10, 0.64, 0.10), Vector3(0.0, 0.98, 0.0), m_steel)
	_box(root, Vector3(0.72, 0.12, 0.08), Vector3(0.0, 1.24, 0.0), m_gold)


func _build_xxl_shelf(root: Node3D, pal: Dictionary) -> void:
	var m_dark := _mat(pal["dark"], 0.80)
	var m_cream := _mat(pal["cream"], 0.72)
	var m_prim := _mat(pal["primary"], 0.56)
	var m_sec := _mat(pal["secondary"], 0.56)
	for sx in [-0.82, 0.82]:
		_box(root, Vector3(0.10, 1.98, 0.62), Vector3(sx, 0.99, 0.0), m_dark)
	for sy in [0.44, 1.04, 1.64]:
		_box(root, Vector3(1.74, 0.08, 0.60), Vector3(0.0, sy, 0.0), m_dark)
	for ix in [-0.46, 0.0, 0.46]:
		_box(root, Vector3(0.38, 0.42, 0.44), Vector3(ix, 0.70, 0.0), m_cream if absf(ix) < 0.1 else m_prim)
		_box(root, Vector3(0.38, 0.42, 0.44), Vector3(ix, 1.30, 0.0), m_sec if absf(ix) < 0.1 else m_cream)
		_box(root, Vector3(0.36, 0.28, 0.40), Vector3(ix, 1.82, 0.0), m_prim)


func _build_auto_drone(root: Node3D, pal: Dictionary) -> void:
	var m_body := _mat(Color(0.24, 0.30, 0.42), 0.45, 0.48)
	var m_glow := _mat(Color(0.22, 0.94, 0.72), 0.20, 0.0, 0.90)
	_blinkers.append({"mat": m_glow, "base": 0.90, "freq": 4.2, "phase": 1.1})
	_box(root, Vector3(1.12, 1.18, 0.62), Vector3(0.0, 0.59, 0.0), m_body)
	_box(root, Vector3(0.84, 0.40, 0.08), Vector3(0.0, 0.78, 0.33), m_glow, false)
	var drone := Node3D.new()
	drone.position = Vector3(0.0, 1.56, 0.0)
	root.add_child(drone)
	_cyl(drone, 0.28, 0.18, Vector3.ZERO, _mat(pal["cream"], 0.45))
	_sphere(drone, 0.10, Vector3(0.0, 0.14, 0.0), m_glow, false)
	_box(drone, Vector3(0.86, 0.05, 0.12), Vector3(0.0, 0.04, 0.0), _mat(pal["gold"], 0.35, 0.45), false)
	_spinners.append({"node": drone, "speed": 2.4})


func _build_cart_dock(root: Node3D, pal: Dictionary) -> void:
	var m_dark := _mat(pal["dark"], 0.75)
	var m_prim := _mat(pal["primary"], 0.52)
	var m_cream := _mat(pal["cream"], 0.68)
	_box(root, Vector3(1.48, 0.10, 0.78), Vector3(0.0, 0.05, 0.0), m_dark, false)
	for cx in [-0.38, 0.38]:
		_box(root, Vector3(0.56, 0.42, 0.46), Vector3(cx, 0.42, 0.0), m_prim)
		_box(root, Vector3(0.58, 0.08, 0.50), Vector3(cx, 0.65, 0.0), m_cream)
		for wx in [-0.18, 0.18]:
			_cyl(root, 0.11, 0.08, Vector3(cx + wx, 0.18, 0.22), m_dark).rotation_degrees = Vector3(90.0, 0.0, 0.0)
			_cyl(root, 0.11, 0.08, Vector3(cx + wx, 0.18, -0.22), m_dark).rotation_degrees = Vector3(90.0, 0.0, 0.0)


func _build_harvest_rack(root: Node3D, pal: Dictionary, theme: String) -> void:
	var m_dark := _mat(pal["dark"], 0.78)
	var m_gold := _mat(pal["gold"], 0.28, 0.58)
	_box(root, Vector3(1.18, 0.16, 0.60), Vector3(0.0, 0.08, 0.0), m_dark)
	_box(root, Vector3(0.14, 1.38, 0.14), Vector3(-0.46, 0.74, 0.0), m_dark)
	_box(root, Vector3(0.14, 1.38, 0.14), Vector3(0.46, 0.74, 0.0), m_dark)
	_box(root, Vector3(1.12, 0.14, 0.20), Vector3(0.0, 1.44, 0.0), m_gold)
	if theme == "strawberry":
		var rod := _cyl(root, 0.04, 1.25, Vector3(0.0, 0.78, 0.0), m_gold)
		rod.rotation_degrees = Vector3(0.0, 0.0, 16.0)
	else:
		_cyl(root, 0.32, 0.20, Vector3(0.0, 0.30, 0.0), m_gold)


func _build_super_case(root: Node3D, pal: Dictionary) -> void:
	var m_base := _mat(pal["primary"], 0.56)
	var m_glass := _mat(Color(0.68, 0.92, 1.0, 0.55), 0.18, 0.12)
	m_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var m_gold := _mat(pal["gold"], 0.30, 0.55)
	_box(root, Vector3(1.92, 0.78, 0.96), Vector3(0.0, 0.39, 0.0), m_base)
	_box(root, Vector3(1.86, 0.54, 0.88), Vector3(0.0, 1.05, 0.0), m_glass, false)
	_box(root, Vector3(1.98, 0.08, 1.02), Vector3(0.0, 1.35, 0.0), m_gold)
	for ix in [-0.54, 0.0, 0.54]:
		_cyl(root, 0.18, 0.10, Vector3(ix, 0.85, 0.0), _mat(pal["cream"], 0.55))


func _build_vip_tip_jar(root: Node3D, pal: Dictionary) -> void:
	var m_marble := _mat(pal["cream"], 0.45)
	var m_gold := _mat(pal["gold"], 0.24, 0.65, 0.35)
	_cyl(root, 0.38, 0.16, Vector3(0.0, 0.08, 0.0), m_marble)
	_cyl(root, 0.26, 0.68, Vector3(0.0, 0.48, 0.0), m_marble)
	_cyl(root, 0.30, 0.48, Vector3(0.0, 1.06, 0.0), m_gold)
	var coin := _cyl(root, 0.20, 0.06, Vector3(0.0, 1.44, 0.0), m_gold)
	coin.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_spinners.append({"node": coin, "speed": 2.1})


func _build_player_pro_locker(root: Node3D, pal: Dictionary) -> void:
	var m_prim := _mat(pal["primary"], 0.48)
	var m_cream := _mat(pal["cream"], 0.65)
	var m_gold := _mat(pal["gold"], 0.28, 0.60)
	_box(root, Vector3(1.26, 1.62, 0.60), Vector3(0.0, 0.81, 0.0), m_prim)
	_box(root, Vector3(0.50, 1.38, 0.06), Vector3(-0.30, 0.82, 0.31), m_cream, false)
	_box(root, Vector3(0.50, 1.38, 0.06), Vector3(0.30, 0.82, 0.31), m_cream, false)
	_sphere(root, 0.14, Vector3(0.0, 1.78, 0.0), m_gold, false)


func _build_overhead_arch(root: Node3D, pal: Dictionary, txt: String, glow_col: Color) -> void:
	var m_post := _mat(pal["dark"], 0.65, 0.25)
	var m_glow := _mat(glow_col, 0.22, 0.0, 0.82)
	_blinkers.append({"mat": m_glow, "base": 0.82, "freq": 2.6, "phase": 0.5})
	var half_x: float = 9.4
	var arch_h: float = 3.58 if txt == "24/7 TURBO" else 3.02
	for sx in [-half_x, half_x]:
		_box(root, Vector3(0.24, arch_h, 0.24), Vector3(sx, arch_h * 0.5, 0.0), m_post, false)
	_box(root, Vector3(half_x * 2.0 + 0.3, 0.18, 0.24), Vector3(0.0, arch_h, 0.0), m_post, false)
	_box(root, Vector3(half_x * 1.9, 0.09, 0.30), Vector3(0.0, arch_h - 0.12, 0.0), m_glow, false)
	var l3 := Label3D.new()
	l3.font = BrandStyle.font_black()
	l3.text = txt
	l3.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l3.position = Vector3(0.0, arch_h + 0.42, 0.0)
	l3.font_size = 30
	l3.pixel_size = 0.0068
	l3.outline_size = 9
	l3.modulate = glow_col.lightened(0.25)
	l3.outline_modulate = Color(0.16, 0.10, 0.06)
	root.add_child(l3)


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0, emit: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f" % [col.to_html(true), rough, metal, emit]
	var existing := _mat_cache.get(key) as StandardMaterial3D
	if existing != null:
		return existing
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = emit
	_mat_cache[key] = m
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var key := "B|%.2f|%.2f|%.2f|%d" % [sz.x, sz.y, sz.z, mat.get_instance_id()]
	var bm := _mesh_cache.get(key) as BoxMesh
	if bm == null:
		bm = BoxMesh.new()
		bm.size = sz
		bm.material = mat
		_mesh_cache[key] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	# Optimización móvil: los adornos secundarios no duplican el pase de sombras.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (not cast_sh or sz.y <= 0.45 or sz.x <= 0.22 or sz.z <= 0.22) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "C|%.2f|%.2f|%d" % [r, h, mat.get_instance_id()]
	var cm := _mesh_cache.get(key) as CylinderMesh
	if cm == null:
		cm = CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 10
		cm.material = mat
		_mesh_cache[key] = cm
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (h <= 0.45 or r <= 0.16) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var key := "S|%.2f|%d" % [r, mat.get_instance_id()]
	var sm := _mesh_cache.get(key) as SphereMesh
	if sm == null:
		sm = SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 10
		sm.rings = 5
		sm.material = mat
		_mesh_cache[key] = sm
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	if not cast_sh or r <= 0.16:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _torus(parent: Node3D, r_in: float, r_out: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = 16
	tm.ring_segments = 8
	tm.material = mat
	mi.mesh = tm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

