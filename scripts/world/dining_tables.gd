extends Node3D
## Gestiona las mesas iniciales y las ampliaciones del comedor.
## los clientes pueden sentarse a comer su dona y dejar propinas en billetes.

const TABLE_CENTERS := [Vector3(-6.7, 0.0, 2.0), Vector3(-3.1, 0.0, 2.0)]
const COLLECT_RADIUS := 2.35

var base_count := 0
var _player: Node3D = null
var _tables: Array[Dictionary] = []
var _sfx: AudioStreamPlayer = null
var _tip_pitch_step: int = 0
var _tip_pitch_idle: float = 0.0


func setup(player_ref: Node3D) -> void:
	_player = player_ref
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_tables.clear()
	var raw_centers: Array = GameState.get_branch_meta().get("table_centers", [])
	var centers: Array[Vector3] = []
	if raw_centers.size() >= 2:
		for rc in raw_centers:
			if rc is Array and rc.size() >= 3:
				centers.append(Vector3(float(rc[0]), float(rc[1]), float(rc[2])))
	if centers.is_empty():
		for c0 in TABLE_CENTERS:
			centers.append(c0)
	base_count = centers.size()
	var btheme: String = GameState.get_branch_theme()
	for i in range(centers.size()):
		var c: Vector3 = centers[i]
		_add_table_entry(c, btheme, false, false)
	_refresh_tip_visuals()
	if not GameState.pad_purchased.is_connected(_on_pad_purchased):
		GameState.pad_purchased.connect(_on_pad_purchased)


# Los identificadores 3 y 4 de las partidas antiguas designan dos ampliaciones.
func display_number(table_num: int) -> int:
	return base_count + (table_num - 2)


func unlock_extra_table(table_num: int, c: Vector3, play_pop: bool = true) -> void:
	if _tables.size() >= display_number(table_num):
		return
	_add_table_entry(c, GameState.get_branch_theme(), true, play_pop)
	_refresh_tip_visuals()


func _add_table_entry(c: Vector3, btheme: String, force_spawn_mesh: bool, play_pop: bool) -> void:
	var idx: int = _tables.size()
	var visual_grp: Node3D = null
	# Mesas temáticas visuales (en Donutería, mesas 0 y 1 vienen en local_1; 2 y 3 se construyen aquí).
	if btheme == "strawberry":
		visual_grp = _spawn_terrace_umbrella_table(c)
	elif btheme == "cacao":
		visual_grp = _spawn_royal_table(c)
	elif force_spawn_mesh:
		visual_grp = _spawn_bakery_bistro_table(c)
	if visual_grp != null and play_pop:
		visual_grp.scale = Vector3(0.1, 0.1, 0.1)
		var ptw := visual_grp.create_tween()
		ptw.tween_property(visual_grp, "scale", Vector3(1.16, 1.16, 1.16), 0.22).set_trans(Tween.TRANS_BACK)
		ptw.tween_property(visual_grp, "scale", Vector3.ONE, 0.12)

	var tip_anchor := Node3D.new()
	tip_anchor.name = "TipBills_%d" % idx
	tip_anchor.position = c + Vector3(0.0, 0.85, 0.0)
	tip_anchor.visible = false
	add_child(tip_anchor)
	for bi in range(3):
		var bill: Node3D = GameState.create_item_visual("cash_bill", Vector3(0.42, 0.10, 0.22), 0.45)
		bill.position = Vector3(0.0, float(bi) * 0.11, 0.0)
		bill.rotation.y = float(bi) * 0.25
		tip_anchor.add_child(bill)

	var trash_node := _build_trash_cluster(c)
	trash_node.visible = false
	add_child(trash_node)

	var dirty_lbl := Label3D.new()
	dirty_lbl.font = BrandStyle.font_black()
	dirty_lbl.text = "¡LIMPIAR!"
	dirty_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dirty_lbl.no_depth_test = true
	dirty_lbl.font_size = 28
	dirty_lbl.pixel_size = 0.0062
	dirty_lbl.outline_size = 9
	dirty_lbl.modulate = Color(1.0, 0.88, 0.28)
	dirty_lbl.outline_modulate = Color(0.45, 0.16, 0.06)
	dirty_lbl.position = c + Vector3(0.0, 1.78, 0.0)
	dirty_lbl.visible = false
	add_child(dirty_lbl)

	_tables.append({
		"center": c,
		"seat": c + Vector3(0.95, 0.0, 0.0),
		"busy": false,
		"dirty": false,
		"tip": 0,
		"tip_node": tip_anchor,
		"trash_node": trash_node,
		"dirty_lbl": dirty_lbl,
	})


func _spawn_bakery_bistro_table(c: Vector3) -> Node3D:
	var grp := Node3D.new()
	grp.position = c
	add_child(grp)
	var wood_dark := StandardMaterial3D.new(); wood_dark.albedo_color = Color(0.46, 0.30, 0.18); wood_dark.roughness = 0.82
	var wood_top := StandardMaterial3D.new(); wood_top.albedo_color = Color(0.84, 0.66, 0.44); wood_top.roughness = 0.72
	var iron := StandardMaterial3D.new(); iron.albedo_color = Color(0.24, 0.24, 0.28); iron.roughness = 0.55
	var cream := StandardMaterial3D.new(); cream.albedo_color = Color(0.96, 0.92, 0.84); cream.roughness = 0.62
	var pink := StandardMaterial3D.new(); pink.albedo_color = Color(0.96, 0.46, 0.64); pink.roughness = 0.55
	_cyl_part(grp, 0.28, 0.28, 0.05, Vector3(0.0, 0.025, 0.0), iron, 10)
	_cyl_part(grp, 0.07, 0.07, 0.72, Vector3(0.0, 0.36, 0.0), iron, 10)
	_cyl_part(grp, 0.62, 0.62, 0.08, Vector3(0.0, 0.74, 0.0), wood_top, 14)
	_cyl_part(grp, 0.16, 0.16, 0.03, Vector3(0.08, 0.79, -0.04), cream, 10)
	_cyl_part(grp, 0.09, 0.09, 0.04, Vector3(0.08, 0.825, -0.04), pink, 10)
	_box_part(grp, Vector3(0.40, 0.06, 0.40), Vector3(0.95, 0.44, 0.0), wood_dark)
	_box_part(grp, Vector3(0.06, 0.44, 0.40), Vector3(1.12, 0.66, 0.0), wood_dark)
	_cyl_part(grp, 0.04, 0.04, 0.44, Vector3(0.95, 0.22, 0.0), iron, 8)
	preload("res://scripts/utils/static_batch.gd").merge(grp, true)
	_add_table_collider(grp)
	return grp


func _on_pad_purchased(_pd: Dictionary) -> void:
	_refresh_tip_visuals()


func _refresh_tip_visuals() -> void:
	var old := get_node_or_null("TableTipJars")
	if old != null:
		remove_child(old)
		old.queue_free()
	if GameState.tip_bonus_extra <= 0.01:
		return
	var grp := Node3D.new()
	grp.name = "TableTipJars"
	add_child(grp)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.84, 0.20); gold.metallic = 0.65; gold.roughness = 0.28
	gold.emission_enabled = true; gold.emission = Color(1.0, 0.72, 0.12); gold.emission_energy_multiplier = 0.35
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.86, 0.96, 1.0, 0.65); glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; glass.roughness = 0.22
	for t in _tables:
		var c: Vector3 = t["center"]
		var jar := MeshInstance3D.new()
		var jm := CylinderMesh.new(); jm.top_radius = 0.11; jm.bottom_radius = 0.12; jm.height = 0.24; jm.material = glass
		jar.mesh = jm; jar.position = c + Vector3(-0.22, 0.90, 0.18)
		grp.add_child(jar)
		var rim := MeshInstance3D.new()
		var rm := CylinderMesh.new(); rm.top_radius = 0.13; rm.bottom_radius = 0.13; rm.height = 0.06; rm.material = gold
		rim.mesh = rm; rim.position = c + Vector3(-0.22, 1.04, 0.18)
		grp.add_child(rim)


func _spawn_terrace_umbrella_table(c: Vector3) -> Node3D:
	var grp := Node3D.new()
	grp.position = c
	add_child(grp)
	var white := StandardMaterial3D.new(); white.albedo_color = Color(0.98, 0.96, 0.94); white.roughness = 0.68
	var pink := StandardMaterial3D.new(); pink.albedo_color = Color(0.98, 0.42, 0.64); pink.roughness = 0.62
	var pole := MeshInstance3D.new(); var pcm := CylinderMesh.new(); pcm.top_radius = 0.05; pcm.bottom_radius = 0.06; pcm.height = 2.05; pcm.material = white; pole.mesh = pcm; pole.position = Vector3(0.0, 1.025, 0.0); grp.add_child(pole)
	var top := MeshInstance3D.new(); var tcm := CylinderMesh.new(); tcm.top_radius = 0.56; tcm.bottom_radius = 0.56; tcm.height = 0.09; tcm.material = pink; top.mesh = tcm; top.position = Vector3(0.0, 0.72, 0.0); grp.add_child(top)
	var umb := MeshInstance3D.new(); var ucm := CylinderMesh.new(); ucm.top_radius = 0.06; ucm.bottom_radius = 1.18; ucm.height = 0.44; ucm.radial_segments = 10; ucm.material = pink; umb.mesh = ucm; umb.position = Vector3(0.0, 2.05, 0.0); grp.add_child(umb)
	var seat := MeshInstance3D.new(); var scm := BoxMesh.new(); scm.size = Vector3(0.42, 0.40, 0.42); scm.material = white; seat.mesh = scm; seat.position = Vector3(0.95, 0.20, 0.0); grp.add_child(seat)
	preload("res://scripts/utils/static_batch.gd").merge(grp, true)
	_add_table_collider(grp)
	return grp


func _add_table_collider(grp: Node3D) -> void:
	var tb := StaticBody3D.new(); tb.position = Vector3(0.0, 0.5, 0.0)
	var tc := CollisionShape3D.new(); var sh := CylinderShape3D.new(); sh.radius = 0.56; sh.height = 1.0; tc.shape = sh
	tb.add_child(tc); grp.add_child(tb)


func _box_part(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz; bm.material = mat
	mi.mesh = bm; mi.position = pos; parent.add_child(mi)
	return mi


func _cyl_part(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = segs; cm.material = mat
	mi.mesh = cm; mi.position = pos; parent.add_child(mi)
	return mi


func _spawn_royal_table(c: Vector3) -> Node3D:
	var grp := Node3D.new()
	grp.position = c
	add_child(grp)
	var gold := StandardMaterial3D.new(); gold.albedo_color = Color(0.96, 0.78, 0.22); gold.metallic = 0.60; gold.roughness = 0.30
	var velvet := StandardMaterial3D.new(); velvet.albedo_color = Color(0.64, 0.11, 0.20); velvet.roughness = 0.80
	var cream := StandardMaterial3D.new(); cream.albedo_color = Color(0.97, 0.94, 0.88); cream.roughness = 0.50
	var navy := StandardMaterial3D.new(); navy.albedo_color = Color(0.14, 0.25, 0.52); navy.roughness = 0.68
	var flame := StandardMaterial3D.new(); flame.albedo_color = Color(1.0, 0.84, 0.30); flame.emission_enabled = true; flame.emission = Color(1.0, 0.72, 0.18); flame.emission_energy_multiplier = 0.85

	# Pedestal dorado escalonado y mantel circular burdeos con reborde dorado
	_cyl_part(grp, 0.30, 0.42, 0.08, Vector3(0.0, 0.04, 0.0), gold)
	_cyl_part(grp, 0.10, 0.14, 0.60, Vector3(0.0, 0.36, 0.0), gold)
	_cyl_part(grp, 0.20, 0.12, 0.08, Vector3(0.0, 0.62, 0.0), gold)
	_cyl_part(grp, 0.64, 0.68, 0.14, Vector3(0.0, 0.72, 0.0), velvet, 18)
	_cyl_part(grp, 0.66, 0.66, 0.035, Vector3(0.0, 0.77, 0.0), gold, 18)
	# Plato de porcelana y vela dorada central
	_cyl_part(grp, 0.22, 0.17, 0.03, Vector3(0.14, 0.805, 0.0), cream, 14)
	_cyl_part(grp, 0.045, 0.065, 0.10, Vector3(-0.22, 0.84, -0.14), gold, 10)
	_cyl_part(grp, 0.025, 0.025, 0.08, Vector3(-0.22, 0.92, -0.14), cream, 8)
	var fl := MeshInstance3D.new()
	var fs := SphereMesh.new()
	fs.rings = 4
	fs.radial_segments = 8
	fs.radius = 0.04; fs.height = 0.09; fs.material = flame
	fl.mesh = fs; fl.position = Vector3(-0.22, 0.99, -0.14); grp.add_child(fl)

	# Silla real esculpida (4 patas doradas, cojín azul marino y respaldo curvo con remate dorado)
	var chair := Node3D.new()
	chair.position = Vector3(0.95, 0.0, 0.0)
	grp.add_child(chair)
	for lx in [-0.17, 0.17]:
		for lz in [-0.17, 0.17]:
			_cyl_part(chair, 0.028, 0.022, 0.40, Vector3(lx, 0.20, lz), gold, 8)
	_box_part(chair, Vector3(0.46, 0.08, 0.46), Vector3(0.0, 0.41, 0.0), velvet)
	_box_part(chair, Vector3(0.42, 0.07, 0.42), Vector3(0.0, 0.47, 0.0), navy)
	for bz in [-0.17, 0.17]:
		_cyl_part(chair, 0.028, 0.028, 0.48, Vector3(0.19, 0.68, bz), gold, 8)
	_box_part(chair, Vector3(0.07, 0.34, 0.38), Vector3(0.19, 0.72, 0.0), navy)
	_cyl_part(chair, 0.036, 0.036, 0.44, Vector3(0.19, 0.92, 0.0), gold, 10).rotation.x = PI * 0.5
	preload("res://scripts/utils/static_batch.gd").merge(chair, true)
	preload("res://scripts/utils/static_batch.gd").merge(grp, true)
	_add_table_collider(grp)
	return grp


func _build_trash_cluster(c: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = c + Vector3(0.0, 0.78, 0.0)
	var plate_m := StandardMaterial3D.new()
	plate_m.albedo_color = Color(0.95, 0.92, 0.86)
	plate_m.roughness = 0.72
	var cup_m := StandardMaterial3D.new()
	cup_m.albedo_color = Color(0.94, 0.42, 0.48)
	cup_m.roughness = 0.65
	var crumb_m := StandardMaterial3D.new()
	crumb_m.albedo_color = Color(0.56, 0.36, 0.20)
	crumb_m.roughness = 0.90
	var p1 := _cyl_part(root, 0.18, 0.14, 0.045, Vector3(-0.18, 0.03, 0.10), plate_m, 10)
	p1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var p2 := _cyl_part(root, 0.15, 0.12, 0.045, Vector3(-0.14, 0.08, 0.08), plate_m, 10)
	p2.rotation.z = 0.18
	p2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cup := _cyl_part(root, 0.075, 0.055, 0.22, Vector3(0.18, 0.11, -0.10), cup_m, 8)
	cup.rotation.z = -0.35
	cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in range(3):
		var cr := _box_part(root, Vector3(0.08, 0.06, 0.08), Vector3(-0.04 + float(k) * 0.12, 0.04, 0.20 - float(k) * 0.08), crumb_m)
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func try_reserve_table() -> int:
	for i in range(_tables.size()):
		var t: Dictionary = _tables[i]
		if not bool(t["busy"]) and not bool(t["dirty"]) and int(t["tip"]) <= 0:
			t["busy"] = true
			return i
	return -1


func get_nearest_dirty_table_index(from_pos: Vector3) -> int:
	var best_idx: int = -1
	var best_d: float = 1e9
	for i in range(_tables.size()):
		var t: Dictionary = _tables[i]
		if bool(t["dirty"]) or int(t["tip"]) > 0:
			var d: float = from_pos.distance_squared_to(t["center"])
			if d < best_d:
				best_d = d
				best_idx = i
	return best_idx


func get_table_center(idx: int) -> Vector3:
	if idx < 0 or idx >= _tables.size():
		return TABLE_CENTERS[0]
	return _tables[idx]["center"]


func clean_table_for_worker(idx: int, cleaner_node: Node3D = null) -> bool:
	if idx < 0 or idx >= _tables.size():
		return false
	var t: Dictionary = _tables[idx]
	if not bool(t["dirty"]) and int(t["tip"]) <= 0:
		return false
	_clean_and_collect(idx, cleaner_node, true)
	return true


func get_seat_position(idx: int) -> Vector3:
	if idx < 0 or idx >= _tables.size():
		return TABLE_CENTERS[0]
	return _tables[idx]["seat"]


func finish_dining_with_tip(idx: int, tip_amount: int) -> void:
	if idx < 0 or idx >= _tables.size():
		return
	var t: Dictionary = _tables[idx]
	t["busy"] = false
	t["dirty"] = true
	var tip: int = int(t["tip"]) + maxi(5, tip_amount)
	t["tip"] = tip
	var tn: Node3D = t["tip_node"]
	tn.visible = true
	tn.scale = Vector3(0.1, 0.1, 0.1)
	var tw := tn.create_tween()
	tw.tween_property(tn, "scale", Vector3(1.22, 1.22, 1.22), 0.16).set_trans(Tween.TRANS_BACK)
	tw.tween_property(tn, "scale", Vector3.ONE, 0.12)
	var trash_vis: Node3D = t["trash_node"]
	trash_vis.visible = true
	trash_vis.scale = Vector3(0.1, 0.1, 0.1)
	trash_vis.create_tween().tween_property(trash_vis, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	var dl: Label3D = t["dirty_lbl"]
	dl.visible = true


func _process(delta: float) -> void:
	if _tip_pitch_idle > 0.0:
		_tip_pitch_idle -= delta
		if _tip_pitch_idle <= 0.0:
			_tip_pitch_step = 0
	var ppos: Vector3 = _player.global_position if _player != null else Vector3(999.0, 0.0, 999.0)
	var t_bob: float = sin(Time.get_ticks_msec() * 0.006) * 0.09
	for i in range(_tables.size()):
		var t: Dictionary = _tables[i]
		var tip: int = int(t["tip"])
		var is_dirty: bool = bool(t["dirty"])
		if tip <= 0 and not is_dirty:
			continue
		if tip > 0:
			(t["tip_node"] as Node3D).rotate_y(delta * 1.4)
		if is_dirty:
			var dl: Label3D = t["dirty_lbl"]
			dl.position.y = 1.78 + t_bob
		var d: float = ppos.distance_to(t["center"])
		if d <= COLLECT_RADIUS:
			_clean_and_collect(i, _player, false)


func _clean_and_collect(idx: int, actor: Node3D, by_worker: bool) -> void:
	var t: Dictionary = _tables[idx]
	var amount: int = int(t["tip"])
	var was_dirty: bool = bool(t["dirty"])
	if amount <= 0 and not was_dirty:
		return
	t["tip"] = 0
	t["dirty"] = false
	(t["tip_node"] as Node3D).visible = false
	(t["trash_node"] as Node3D).visible = false
	(t["dirty_lbl"] as Label3D).visible = false
	if was_dirty:
		_spawn_clean_sparkles(t["center"] + Vector3(0.0, 0.95, 0.0))
	if amount > 0:
		GameState.add_money(amount)
		GameState.report_mission_event("tip", 1)
		var pitch: float = clampf(1.0 + float(_tip_pitch_step) * 0.06, 1.0, 1.42)
		_tip_pitch_step = mini(_tip_pitch_step + 1, 7)
		_tip_pitch_idle = 1.6
		SoundFX.play_one_shot(self, "cash", pitch, -1.5 if not by_worker else -7.5, 0.04)
		if not by_worker:
			SoundFX.play_one_shot(self, "pickup", 1.25, -4.0, 0.05)
		var tag := "+$%s ¡LIMPIA!" % GameState.format_money(amount) if was_dirty else "+$%s PROPINA" % GameState.format_money(amount)
		_spawn_tip_text(tag, t["center"] + Vector3(0.0, 1.65, 0.0))
		if actor != null:
			var count: int = clampi(ceili(float(amount) / 10.0), 2, 5)
			for bi in range(count):
				GameState.spawn_item_arc(
					get_parent(),
					"cash_bill",
					t["center"] + Vector3(randf_range(-0.2, 0.2), 0.9, randf_range(-0.2, 0.2)),
					actor.global_position + Vector3(0.0, 1.15, 0.0),
					0.26 + float(bi) * 0.035
				)


func _spawn_clean_sparkles(wpos: Vector3) -> void:
	var sp_mat := StandardMaterial3D.new()
	sp_mat.albedo_color = Color(0.55, 0.98, 0.86)
	sp_mat.emission_enabled = true
	sp_mat.emission = Color(0.32, 0.94, 0.72)
	sp_mat.emission_energy_multiplier = 0.75
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	sm.radial_segments = 6
	sm.rings = 4
	sm.material = sp_mat
	for k in range(6):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = wpos
		get_parent().add_child(mi)
		var ang: float = float(k) * (TAU / 6.0)
		var dest := wpos + Vector3(cos(ang) * 0.85, randf_range(0.45, 0.95), sin(ang) * 0.85)
		var tw := mi.create_tween().set_parallel(true)
		tw.tween_property(mi, "position", dest, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "scale", Vector3.ONE * 0.05, 0.34)
		tw.chain().tween_callback(mi.queue_free)


func _spawn_tip_text(txt: String, world_pos: Vector3) -> void:
	var lbl := Label3D.new()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 44
	lbl.outline_size = 12
	lbl.modulate = Color(0.32, 0.96, 0.48)
	lbl.outline_modulate = Color(0.08, 0.18, 0.10)
	get_parent().add_child(lbl)
	lbl.global_position = world_pos
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", world_pos.y + 1.0, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)

