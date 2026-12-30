extends Node3D
## Plantación natural exterior de maíz con físicas de resorte,
## podadora interactiva (con tiempo de corte y mejoras) y regeneración de plantas.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

const PLANT_REGROW_TIME := 5.0
const PLAYER_PUSH_RADIUS := 1.65
const PLAYER_CUT_RADIUS := 2.30
const PLANT_ZONE_MAX_X := -11.4

var _player: CharacterBody3D = null
var _plants: Array[Dictionary] = []
var _trimmer_node: Node3D = null
var _trimmer_blades: Node3D = null
var _active_plant_idx: int = -1
var _cut_progress: float = 0.0
var _cut_bar_bg: MeshInstance3D = null
var _cut_bar_fill: MeshInstance3D = null
var _upgrade_pad: Area3D = null
var _upgrade_plate_mat: StandardMaterial3D = null
var _upgrade_title_lbl: Label3D = null
var _upgrade_price_lbl: Label3D = null
var _upgrade_player_inside: Node3D = null
var _upgrade_stand_t: float = 0.0
var _upgrade_pay_cd: float = 0.0
var _sfx: AudioStreamPlayer = null
var _trimmer_sfx: AudioStreamPlayer = null
var _trimmer_sound_mode: String = ""
var _trimmer_base_y: float = 0.0
var _time: float = 0.0
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}
var _golden_idx: int = -1
var _golden_timer: float = 10.0
var _golden_ring: MeshInstance3D = null
var _cacao_streak: int = 0


func setup(player_ref: CharacterBody3D) -> void:
	_player = player_ref
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_trimmer_sfx = AudioStreamPlayer.new()
	_trimmer_sfx.bus = "SFX"
	add_child(_trimmer_sfx)
	_build_ground_and_fence()
	_build_corn_rows()
	_build_cut_progress_bar()
	_build_trimmer_attachment()
	_build_trimmer_upgrade_pad()
	if not GameState.trimmer_upgraded.is_connected(_on_trimmer_upgraded):
		GameState.trimmer_upgraded.connect(_on_trimmer_upgraded)
	if not GameState.money_changed.is_connected(_on_money_changed):
		GameState.money_changed.connect(_on_money_changed)
	_refresh_upgrade_pad()


func _build_ground_and_fence() -> void:
	var grass_mat := _mat(Color(0.46, 0.75, 0.34), "tex_grass_soft.png", 0.92)
	var soil_mat := _mat(Color(0.40, 0.26, 0.16), "tex_concrete.png", 0.95)
	var furrow_mat := _mat(Color(0.32, 0.20, 0.12), "tex_concrete.png", 0.96)
	var stone_mat := _mat(Color(0.84, 0.79, 0.70), "tex_concrete.png", 0.90)
	var fence_mat := _mat(Color(0.64, 0.42, 0.24), "tex_wood.png", 0.88)

	# Gran pradera exterior de la plantación (X: -28.0 .. -11.4, Z: -7.8 .. +5.4)
	_box(self, Vector3(16.8, 0.016, 13.4), Vector3(-19.8, 0.008, -1.2), grass_mat)
	# Tierra fértil de la plantación (X: -26.8 .. -14.2, Z: -6.8 .. +4.2)
	_box(self, Vector3(12.8, 0.032, 11.2), Vector3(-20.4, 0.016, -1.3), soil_mat)

	# Surcos oscuros para las 4 filas de cultivo
	for rz in [-5.4, -2.7, 0.0, 2.7]:
		_box(self, Vector3(11.8, 0.044, 0.85), Vector3(-20.4, 0.022, rz), furrow_mat)

	# Camino de piedras desde la fábrica hasta el centro de la plantación
	for sx in [-10.2, -11.2, -12.3, -13.4]:
		_cyl(self, 0.44, 0.055, Vector3(sx, 0.028, -3.5), stone_mat)

	# Arco de madera alineado con la abertura de la pared oeste (z: -5.25..-1.75).
	_box(self, Vector3(0.38, 2.55, 0.38), Vector3(-11.12, 1.275, -1.75), fence_mat)
	_box(self, Vector3(0.38, 2.55, 0.38), Vector3(-11.12, 1.275, -5.25), fence_mat)
	_box(self, Vector3(0.42, 0.30, 3.92), Vector3(-11.12, 2.58, -3.5), fence_mat)

	var theme: String = str(GameState.get_branch_meta().get("plantation_theme", "corn"))
	var sign_col := Color(1.0, 0.96, 0.55)
	var sign_out := Color(0.18, 0.28, 0.12)
	if theme == "strawberry":
		sign_col = Color(1.0, 0.84, 0.90)
		sign_out = Color(0.45, 0.08, 0.22)
	elif theme == "cacao":
		sign_col = Color(1.0, 0.88, 0.45)
		sign_out = Color(0.24, 0.12, 0.05)

	var sign_lbl := Label3D.new()
	sign_lbl.text = str(GameState.get_branch_meta().get("plantation_label", "PLANTACIÓN DE MAÍZ"))
	sign_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	sign_lbl.position = Vector3(-13.6, 0.185, -0.8)
	sign_lbl.font_size = 34
	sign_lbl.pixel_size = 0.0075
	sign_lbl.outline_size = 11
	sign_lbl.modulate = sign_col
	sign_lbl.outline_modulate = sign_out
	add_child(sign_lbl)

	# Árboles y arbustos low-poly enmarcando el exterior de la plantación
	var trunk_mat := _mat(Color(0.50, 0.34, 0.22), "tex_wood.png", 0.90)
	var canopy_dark := _mat(Color(0.30, 0.62, 0.28), "", 0.85)
	var canopy_light := _mat(Color(0.46, 0.78, 0.36), "", 0.82)
	var tree_spots := [
		Vector3(-29.2, 0.0, -7.2),
		Vector3(-29.4, 0.0, -1.2),
		Vector3(-29.2, 0.0, 4.8),
		Vector3(-24.2, 0.0, -9.2),
		Vector3(-18.2, 0.0, -9.2),
		Vector3(-12.5, 0.0, -9.2),
		Vector3(-23.5, 0.0, 6.8),
		Vector3(-17.5, 0.0, 6.8),
	]
	for ti in range(tree_spots.size()):
		var tp: Vector3 = tree_spots[ti]
		_cyl(self, 0.24, 1.35, tp + Vector3(0.0, 0.675, 0.0), trunk_mat)
		var cmat := canopy_light if ti % 2 == 0 else canopy_dark
		_sphere(self, 1.05, tp + Vector3(0.0, 1.95, 0.0), cmat)
		_sphere(self, 0.72, tp + Vector3(0.42, 2.38, -0.22), canopy_light)

	# Cerca de madera alrededor (Norte, Oeste, Sur) con colisión física
	var fences := [
		[Vector3(-19.6, 0.55, -7.7), Vector3(16.4, 1.1, 0.26), true],
		[Vector3(-27.8, 0.55, -1.2), Vector3(0.26, 1.1, 13.2), false],
		[Vector3(-19.6, 0.55, 5.3), Vector3(16.4, 1.1, 0.26), true],
	]
	for seg in fences:
		var cpos: Vector3 = seg[0]
		var csize: Vector3 = seg[1]
		var is_x: bool = seg[2]
		if is_x:
			for ry in [0.35, 0.72]:
				_box(self, Vector3(csize.x, 0.10, 0.10), Vector3(cpos.x, ry, cpos.z), fence_mat)
			var posts := int(csize.x / 2.2) + 1
			for i in range(posts):
				var px: float = cpos.x - csize.x * 0.5 + float(i) * (csize.x / float(maxi(1, posts - 1)))
				_box(self, Vector3(0.18, 0.98, 0.18), Vector3(px, 0.49, cpos.z), fence_mat)
		else:
			for ry in [0.35, 0.72]:
				_box(self, Vector3(0.10, 0.10, csize.z), Vector3(cpos.x, ry, cpos.z), fence_mat)
			var posts_z := int(csize.z / 2.2) + 1
			for i in range(posts_z):
				var pz: float = cpos.z - csize.z * 0.5 + float(i) * (csize.z / float(maxi(1, posts_z - 1)))
				_box(self, Vector3(0.18, 0.98, 0.18), Vector3(cpos.x, 0.49, pz), fence_mat)
		var fbody := StaticBody3D.new()
		fbody.position = cpos
		var fcol := CollisionShape3D.new()
		var fshape := BoxShape3D.new()
		fshape.size = csize
		fcol.shape = fshape
		fbody.add_child(fcol)
		add_child(fbody)


func _build_corn_rows() -> void:
	var theme: String = str(GameState.get_branch_meta().get("plantation_theme", "corn"))
	var stalk_mat := _mat(Color(0.28, 0.68, 0.25), "", 0.80)
	var leaf_mat := _mat(Color(0.42, 0.78, 0.32), "", 0.78)
	var cob_mat := _mat(Color(0.98, 0.80, 0.16), "", 0.66)
	var tassel_mat := _mat(Color(1.0, 0.88, 0.34), "", 0.74)
	var berry_mat := _mat(Color(0.96, 0.18, 0.32), "", 0.48)
	var bush_mat := _mat(Color(0.22, 0.62, 0.30), "", 0.82)
	var trunk_mat := _mat(Color(0.46, 0.28, 0.16), "tex_wood.png", 0.88)
	var pod_mat := _mat(Color(0.76, 0.34, 0.10), "", 0.58)
	var pod_gold := _mat(Color(0.96, 0.68, 0.16), "", 0.52)

	var xs := [-25.6, -23.8, -22.0, -20.2, -18.4, -16.6, -14.8]
	var zs := [-5.4, -2.7, 0.0, 2.7]
	var idx := 0
	for rz in zs:
		for rx in xs:
			var jitter_x := sin(float(idx) * 2.1) * 0.16
			var jitter_z := cos(float(idx) * 1.7) * 0.14
			var pivot := Node3D.new()
			pivot.name = "CornPlant_%d" % idx
			pivot.position = Vector3(rx + jitter_x, 0.03, rz + jitter_z)
			add_child(pivot)

			var cobs_grp := Node3D.new()
			cobs_grp.name = "Cobs"
			pivot.add_child(cobs_grp)

			if theme == "strawberry":
				var b_main := _sphere(pivot, 0.44, Vector3(0.0, 0.36, 0.0), bush_mat)
				b_main.scale = Vector3(1.18, 0.78, 1.18)
				var b_top := _sphere(pivot, 0.30, Vector3(0.18, 0.54, -0.10), leaf_mat)
				b_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for bp in [Vector3(-0.24, 0.54, 0.22), Vector3(0.24, 0.48, 0.26), Vector3(0.0, 0.68, -0.05), Vector3(-0.18, 0.46, -0.26)]:
					var berry := _sphere(cobs_grp, 0.125, bp, berry_mat)
					berry.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					berry.scale = Vector3(0.95, 1.18, 0.95)
			elif theme == "cacao":
				var trunk := _cyl(pivot, 0.11, 1.15, Vector3(0.0, 0.575, 0.0), trunk_mat)
				trunk.name = "Stem"
				var crown1 := _sphere(pivot, 0.58, Vector3(0.0, 1.38, 0.0), bush_mat)
				crown1.scale = Vector3(1.15, 0.84, 1.15)
				var crown2 := _sphere(pivot, 0.38, Vector3(0.28, 1.62, -0.16), leaf_mat)
				crown2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for pp in [[Vector3(0.18, 0.82, 0.12), pod_mat], [Vector3(-0.16, 0.70, -0.10), pod_gold], [Vector3(0.04, 1.02, -0.18), pod_mat]]:
					var pod := _sphere(cobs_grp, 0.13, pp[0], pp[1])
					pod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					pod.scale = Vector3(0.75, 1.48, 0.75)
			else:
				var stem := _cyl(pivot, 0.075, 1.48, Vector3(0.0, 0.74, 0.0), stalk_mat)
				stem.name = "Stem"
				var leaf_l := _sphere(pivot, 0.22, Vector3(-0.22, 0.84, 0.05), leaf_mat)
				leaf_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf_l.scale = Vector3(1.45, 0.25, 0.42)
				leaf_l.rotation.z = 0.45
				var leaf_r := _sphere(pivot, 0.22, Vector3(0.22, 1.04, -0.05), leaf_mat)
				leaf_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf_r.scale = Vector3(1.45, 0.25, 0.42)
				leaf_r.rotation.z = -0.45
				var leaf_f := _sphere(pivot, 0.18, Vector3(0.0, 0.62, 0.20), leaf_mat)
				leaf_f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				leaf_f.scale = Vector3(0.45, 0.26, 1.35)
				leaf_f.rotation.x = 0.45
				var cob1 := _sphere(cobs_grp, 0.13, Vector3(0.14, 0.84, 0.06), cob_mat)
				cob1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cob1.scale = Vector3(0.75, 1.50, 0.75)
				cob1.rotation.z = -0.35
				var cob2 := _sphere(cobs_grp, 0.12, Vector3(-0.13, 0.98, -0.06), cob_mat)
				cob2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				cob2.scale = Vector3(0.75, 1.42, 0.75)
				cob2.rotation.z = 0.35
				var tassel := _cyl(pivot, 0.06, 0.22, Vector3(0.0, 1.56, 0.0), tassel_mat)
				tassel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				tassel.scale = Vector3(1.1, 1.0, 1.1)

			_plants.append({
				"pivot": pivot,
				"cobs": cobs_grp,
				"pos": pivot.position,
				"ripe": true,
				"regrow": 0.0,
				"tilt_x": 0.0,
				"tilt_z": 0.0,
				"vel_x": 0.0,
				"vel_z": 0.0,
				"phase": float(idx) * 0.83,
				"base_h": randf_range(0.92, 1.12),
			})
			pivot.scale = Vector3.ONE * float(_plants[_plants.size() - 1]["base_h"])
			idx += 1


func _build_cut_progress_bar() -> void:
	_cut_bar_bg = MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(1.25, 0.14, 0.10)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.14, 0.16, 0.20)
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bgm.material = bg_mat
	_cut_bar_bg.mesh = bgm
	_cut_bar_bg.visible = false
	add_child(_cut_bar_bg)

	_cut_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(1.15, 0.09, 0.12)
	var f_mat := StandardMaterial3D.new()
	f_mat.albedo_color = Color(0.98, 0.82, 0.18)
	f_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.material = f_mat
	_cut_bar_fill.mesh = fm
	_cut_bar_fill.position = Vector3(0.0, 0.0, 0.01)
	_cut_bar_bg.add_child(_cut_bar_fill)


func _build_trimmer_attachment() -> void:
	if _player == null:
		return
	var body := _player.get_node_or_null("BodyMesh") as Node3D
	if body == null:
		return
	_trimmer_node = Node3D.new()
	_trimmer_node.name = "CornTrimmer"
	_trimmer_node.position = Vector3(0.0, 0.06, 0.78)
	_trimmer_node.visible = false
	_trimmer_base_y = _trimmer_node.position.y
	body.add_child(_trimmer_node)

	var theme: String = str(GameState.get_branch_meta().get("plantation_theme", "corn"))
	var grip_col := Color(0.92, 0.24, 0.22)
	var deck_col := Color(0.96, 0.76, 0.18)
	if theme == "strawberry":
		grip_col = Color(0.58, 0.28, 0.86)
		deck_col = Color(0.96, 0.38, 0.62)
	elif theme == "cacao":
		grip_col = Color(0.96, 0.76, 0.18)
		deck_col = Color(0.16, 0.36, 0.82)
	var handle_mat := _mat(Color(0.20, 0.22, 0.26), "", 0.60)
	var grip_mat := _mat(grip_col, "", 0.72)
	var deck_mat := _mat(deck_col, "", 0.45)
	var guard_mat := _mat(grip_col, "", 0.56)
	var engine_mat := _mat(Color(0.28, 0.30, 0.36), "", 0.48)
	var rubber_mat := _mat(Color(0.14, 0.14, 0.16), "", 0.90)
	var cream_mat := _mat(Color(0.96, 0.92, 0.82), "", 0.75)
	var chrome_mat := _mat(Color(0.86, 0.90, 0.94), "", 0.26)
	chrome_mat.metallic = 0.55

	# Falda protectora / parachoques inferior oscuro
	_cyl(_trimmer_node, 0.47, 0.09, Vector3(0.0, 0.06, 0.12), rubber_mat)
	# Carcasa principal redondeada (cambia de color con el nivel)
	var main_deck := _cyl(_trimmer_node, 0.42, 0.16, Vector3(0.0, 0.14, 0.12), deck_mat)
	main_deck.name = "MainDeck"
	# Cúpula superior del motor + escape cromado + tapa filtro
	_cyl(_trimmer_node, 0.22, 0.18, Vector3(0.0, 0.29, 0.08), engine_mat)
	_cyl(_trimmer_node, 0.13, 0.06, Vector3(0.0, 0.39, 0.08), guard_mat)
	var exhaust := _cyl(_trimmer_node, 0.042, 0.22, Vector3(0.19, 0.32, -0.02), chrome_mat)
	exhaust.rotation_degrees = Vector3(-25.0, 0.0, -30.0)
	_box(_trimmer_node, Vector3(0.14, 0.10, 0.12), Vector3(-0.18, 0.28, 0.10), cream_mat)

	# Deflector frontal rojo y parachoques metálico
	_box(_trimmer_node, Vector3(0.76, 0.11, 0.12), Vector3(0.0, 0.18, -0.18), guard_mat)
	_box(_trimmer_node, Vector3(0.58, 0.06, 0.10), Vector3(0.0, 0.12, 0.53), chrome_mat)

	# Ruedas traseras dobles con eje y tapacubos crema
	_cyl(_trimmer_node, 0.028, 0.90, Vector3(0.0, 0.12, -0.22), chrome_mat).rotation.z = PI * 0.5
	for side_x in [-0.46, 0.46]:
		var wheel := _cyl(_trimmer_node, 0.13, 0.09, Vector3(side_x, 0.12, -0.22), rubber_mat)
		wheel.rotation.z = PI * 0.5
		var hub := _cyl(_trimmer_node, 0.065, 0.105, Vector3(side_x, 0.12, -0.22), cream_mat)
		hub.rotation.z = PI * 0.5

	# Manillar doble en U con empuñadura y palanca aceleradora roja
	for side_x in [-0.18, 0.18]:
		var rail := _cyl(_trimmer_node, 0.026, 0.78, Vector3(side_x, 0.40, -0.34), handle_mat)
		rail.rotation.x = 0.78
	var bar_top := _cyl(_trimmer_node, 0.032, 0.44, Vector3(0.0, 0.67, -0.60), grip_mat)
	bar_top.rotation.z = PI * 0.5
	_box(_trimmer_node, Vector3(0.18, 0.03, 0.06), Vector3(0.11, 0.71, -0.58), chrome_mat)

	# Cabezal rotativo inferior con tuerca central cromada
	_trimmer_blades = Node3D.new()
	_trimmer_blades.name = "BladeDisc"
	_trimmer_blades.position = Vector3(0.0, 0.025, 0.12)
	_trimmer_node.add_child(_trimmer_blades)
	_cyl(_trimmer_blades, 0.09, 0.06, Vector3.ZERO, chrome_mat)
	_box(_trimmer_blades, Vector3(1.06, 0.032, 0.11), Vector3.ZERO, chrome_mat)
	_box(_trimmer_blades, Vector3(0.11, 0.032, 1.06), Vector3.ZERO, chrome_mat)
	_apply_trimmer_visual_level()


func _apply_trimmer_visual_level() -> void:
	if _trimmer_node == null:
		return
	var lvl: int = GameState.trimmer_level
	var sc: float = 1.0 + float(lvl - 1) * 0.11
	_trimmer_node.scale = Vector3(sc, sc, sc)
	# Limpiar extras anteriores de nivel
	var old_tier := _trimmer_node.get_node_or_null("TierExtras")
	if old_tier != null:
		old_tier.queue_free()
	var extras := Node3D.new()
	extras.name = "TierExtras"
	_trimmer_node.add_child(extras)
	# Color del cabezal evoluciona por nivel: Amarillo -> Naranja -> Rojo turbo -> Dorado PRO MAX
	var deck_col := Color(0.96, 0.76, 0.18)
	if lvl == 3:
		deck_col = Color(0.98, 0.50, 0.18)
	elif lvl == 4:
		deck_col = Color(0.94, 0.28, 0.26)
	elif lvl >= 5:
		deck_col = Color(1.0, 0.84, 0.20)
	var main_deck := _trimmer_node.get_node_or_null("MainDeck") as MeshInstance3D
	if main_deck != null and main_deck.mesh != null:
		var dm := main_deck.mesh.surface_get_material(0) as StandardMaterial3D
		if dm != null:
			dm.albedo_color = deck_col
			dm.metallic = 0.45 if lvl >= 5 else 0.0
	# Nv.3+: cuchillas diagonales extra
	if lvl >= 3 and _trimmer_blades != null:
		if _trimmer_blades.get_node_or_null("DiagBladeA") == null:
			var bm := _mat(Color(0.98, 0.88, 0.36) if lvl >= 5 else Color(0.86, 0.90, 0.94), "", 0.30)
			var ba := _box(_trimmer_blades, Vector3(1.04, 0.032, 0.085), Vector3(0.0, 0.025, 0.0), bm)
			ba.name = "DiagBladeA"
			ba.rotation.y = PI * 0.25
			var bb := _box(_trimmer_blades, Vector3(1.04, 0.032, 0.085), Vector3(0.0, 0.025, 0.0), bm)
			bb.name = "DiagBladeB"
			bb.rotation.y = -PI * 0.25
	# Nv.4+: faros frontales y barras laterales (materiales cacheados)
	if lvl >= 4:
		var lamp_mat := _mat(Color(1.0, 0.95, 0.62), "", 0.35)
		lamp_mat.emission_enabled = true
		lamp_mat.emission = Color(1.0, 0.86, 0.28)
		lamp_mat.emission_energy_multiplier = 0.65
		for sx in [-0.26, 0.26]:
			_sphere(extras, 0.075, Vector3(sx, 0.16, 0.46), lamp_mat)
		_box(extras, Vector3(0.82, 0.05, 0.14), Vector3(0.0, 0.18, -0.05), _mat(Color(1.0, 0.84, 0.22), "", 0.35))
	# Nv.5 PRO MAX: halo/aro dorado alrededor de la cosechadora
	if lvl >= 5:
		var gold_mat := _mat(Color(1.0, 0.86, 0.22), "", 0.28)
		gold_mat.metallic = 0.5
		gold_mat.emission_enabled = true
		gold_mat.emission = Color(1.0, 0.78, 0.14)
		gold_mat.emission_energy_multiplier = 0.45
		var halo := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.52
		torus.outer_radius = 0.58
		torus.material = gold_mat
		halo.mesh = torus
		halo.position = Vector3(0.0, 0.08, 0.12)
		extras.add_child(halo)


func _build_trimmer_upgrade_pad() -> void:
	_upgrade_pad = Area3D.new()
	_upgrade_pad.name = "PadUpgradeTrimmer"
	# Ubicada en el claro libre de la entrada (lejos de las plantas y del borde de la acera).
	_upgrade_pad.position = Vector3(-13.9, 0.0, 2.2)
	add_child(_upgrade_pad)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.5, 2.2)
	col.shape = shape
	col.position = Vector3(0.0, 0.75, 0.0)
	_upgrade_pad.add_child(col)

	var rim_mat := _mat(Color(0.98, 0.88, 0.42), "", 0.82)
	_box(_upgrade_pad, Vector3(2.24, 0.04, 2.24), Vector3(0.0, 0.165, 0.0), rim_mat)
	_upgrade_plate_mat = _mat(Color(0.18, 0.76, 0.34), "", 0.82)
	_box(_upgrade_pad, Vector3(2.04, 0.05, 2.04), Vector3(0.0, 0.175, 0.0), _upgrade_plate_mat)

	# 4 esquinas blancas [  ]
	var corner_mat := _mat(Color(0.96, 0.97, 0.99), "", 0.85)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(_upgrade_pad, Vector3(0.42, 0.04, 0.08), Vector3(sx * 1.05, 0.170, sz * 1.24), corner_mat)
			_box(_upgrade_pad, Vector3(0.08, 0.04, 0.42), Vector3(sx * 1.24, 0.170, sz * 1.05), corner_mat)

	# Icono 3D profesional de la podadora sobre la placa
	var icon_root := Node3D.new()
	icon_root.name = "TrimmerPadIcon"
	icon_root.position = Vector3(-0.46, 0.24, -0.46)
	icon_root.rotation_degrees = Vector3(18.0, 45.0, 0.0)
	_upgrade_pad.add_child(icon_root)
	var ic_deck := _cyl(icon_root, 0.22, 0.08, Vector3(0.0, 0.04, 0.0), _mat(Color(0.98, 0.78, 0.18), "", 0.55))
	ic_deck.name = "IconDeck"
	_box(icon_root, Vector3(0.54, 0.03, 0.08), Vector3(0.0, 0.01, 0.0), _mat(Color(0.88, 0.90, 0.94), "", 0.35))
	_box(icon_root, Vector3(0.08, 0.03, 0.54), Vector3(0.0, 0.01, 0.0), _mat(Color(0.88, 0.90, 0.94), "", 0.35))

	_upgrade_title_lbl = Label3D.new()
	_upgrade_title_lbl.font = BrandStyle.font_black()
	_upgrade_title_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_upgrade_title_lbl.position = Vector3(-0.08, 0.26, -0.08)
	_upgrade_title_lbl.font_size = 28
	_upgrade_title_lbl.pixel_size = 0.0068
	_upgrade_title_lbl.outline_size = 11
	_upgrade_title_lbl.modulate = Color.WHITE
	_upgrade_title_lbl.outline_modulate = Color(0.10, 0.14, 0.22)
	_upgrade_pad.add_child(_upgrade_title_lbl)

	_upgrade_price_lbl = Label3D.new()
	_upgrade_price_lbl.font = BrandStyle.font_black()
	_upgrade_price_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_upgrade_price_lbl.position = Vector3(0.32, 0.26, 0.32)
	_upgrade_price_lbl.font_size = 44
	_upgrade_price_lbl.pixel_size = 0.0068
	_upgrade_price_lbl.outline_size = 13
	_upgrade_price_lbl.modulate = Color(0.98, 0.96, 0.52)
	_upgrade_price_lbl.outline_modulate = Color(0.10, 0.14, 0.22)
	_upgrade_pad.add_child(_upgrade_price_lbl)

	_upgrade_pad.body_entered.connect(func(body: Node3D) -> void:
		if body.is_in_group("player"):
			_upgrade_player_inside = body
			_upgrade_pay_cd = 0.0
	)
	_upgrade_pad.body_exited.connect(func(body: Node3D) -> void:
		if body == _upgrade_player_inside:
			_upgrade_player_inside = null
	)


func _refresh_upgrade_pad() -> void:
	if _upgrade_title_lbl == null or _upgrade_price_lbl == null:
		return
	var lvl: int = GameState.trimmer_level
	if lvl >= GameState.MAX_TRIMMER_LEVEL:
		# Ya está al máximo: ocultar la plataforma de compra para no confundir al jugador.
		if _upgrade_pad != null:
			_upgrade_pad.visible = false
			_upgrade_pad.monitoring = false
		return
	if _upgrade_pad != null:
		_upgrade_pad.visible = true
		_upgrade_pad.monitoring = true
	var price: int = GameState.get_trimmer_upgrade_price()
	var tool_lbl: String = str(GameState.get_branch_meta().get("tool_label", "PODADORA"))
	_upgrade_title_lbl.text = "%s NV.%d" % [tool_lbl, lvl + 1]
	_upgrade_price_lbl.text = "$" + GameState.format_money(price)
	if _upgrade_plate_mat != null:
		_upgrade_plate_mat.albedo_color = Color(0.16, 0.78, 0.34) if GameState.money >= price else Color(0.36, 0.35, 0.34)


func _on_money_changed(_amt: int) -> void:
	_refresh_upgrade_pad()


func _on_trimmer_upgraded(new_lvl: int) -> void:
	_apply_trimmer_visual_level()
	_refresh_upgrade_pad()
	_play_sfx("upgrade")
	if _upgrade_pad != null:
		_spawn_burst(_upgrade_pad.global_position + Vector3(0.0, 0.4, 0.0), Color(1.0, 0.85, 0.22), 18)
		var tw := _upgrade_pad.create_tween()
		tw.tween_property(_upgrade_pad, "scale", Vector3(1.16, 1.0, 1.16), 0.10)
		tw.tween_property(_upgrade_pad, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK)
	if _player != null:
		_spawn_float_text("PODADORA NV.%d!" % new_lvl, _player.global_position + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.90, 0.28))


func _process(delta: float) -> void:
	_time += delta
	_handle_upgrade_pad(delta)
	_update_golden_berry(delta)
	_update_plants_physics(delta)
	_handle_player_trimmer(delta)


func _update_golden_berry(delta: float) -> void:
	if str(GameState.get_branch_meta().get("plantation_theme", "corn")) != "strawberry" or _plants.is_empty():
		return
	if _golden_ring == null:
		_golden_ring = _cyl(self, 0.85, 0.05, Vector3.ZERO, _mat(Color(1.0, 0.85, 0.16), "", 0.35))
		_golden_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_golden_ring.visible = false
	_golden_timer -= delta
	if _golden_idx >= 0:
		if not bool(_plants[_golden_idx]["ripe"]) or _golden_timer <= 0.0:
			_golden_idx = -1
			_golden_ring.visible = false
			_golden_timer = 15.0
		else:
			var gp: Vector3 = _plants[_golden_idx]["pos"]
			_golden_ring.position = Vector3(gp.x, 0.14 + sin(_time * 6.0) * 0.06, gp.z)
			_golden_ring.scale = Vector3.ONE * (1.0 + sin(_time * 8.0) * 0.12)
	elif _golden_timer <= 0.0:
		var cand: int = randi() % _plants.size()
		if bool(_plants[cand]["ripe"]):
			_golden_idx = cand
			_golden_ring.visible = true
			_golden_timer = 14.0
			_spawn_float_text("¡FRESA DORADA!", _plants[cand]["pos"] + Vector3(0.0, 1.8, 0.0), Color(1.0, 0.88, 0.22))


func _handle_upgrade_pad(delta: float) -> void:
	if _upgrade_player_inside == null:
		_upgrade_stand_t = 0.0
		return
	if GameState.trimmer_level >= GameState.MAX_TRIMMER_LEVEL:
		return
	if _upgrade_player_inside is CharacterBody3D:
		var v: Vector3 = (_upgrade_player_inside as CharacterBody3D).velocity
		if (v.x * v.x + v.z * v.z) >= 0.09:
			_upgrade_stand_t = 0.0
			return
	if _upgrade_stand_t < 0.22:
		_upgrade_stand_t += delta
		return
	_upgrade_pay_cd -= delta
	if _upgrade_pay_cd > 0.0:
		return
	if GameState.upgrade_trimmer():
		_upgrade_pay_cd = 0.65
	else:
		_upgrade_pay_cd = 0.3


func _update_plants_physics(delta: float) -> void:
	var ppos: Vector3 = _player.global_position if _player != null else Vector3(999.0, 0.0, 999.0)
	var player_near: bool = ppos.x < -8.5
	for i in range(_plants.size()):
		var p: Dictionary = _plants[i]
		var pivot: Node3D = p["pivot"]
		var pos: Vector3 = p["pos"]

		# Regeneración después del corte
		if not bool(p["ripe"]):
			var reg: float = float(p["regrow"]) - delta
			p["regrow"] = reg
			var ratio: float = clampf(1.0 - (reg / PLANT_REGROW_TIME), 0.0, 1.0)
			var base_h: float = float(p["base_h"])
			pivot.scale = Vector3(lerpf(0.65, base_h, ratio), lerpf(0.22, base_h, ratio), lerpf(0.65, base_h, ratio))
			var cobs: Node3D = p["cobs"]
			cobs.visible = ratio > 0.68
			if reg <= 0.0:
				p["ripe"] = true
				cobs.visible = true
				pivot.scale = Vector3.ONE * base_h
				var tw := pivot.create_tween()
				tw.tween_property(pivot, "scale", Vector3.ONE * (base_h * 1.18), 0.14).set_trans(Tween.TRANS_BACK)
				tw.tween_property(pivot, "scale", Vector3.ONE * base_h, 0.12)

		# Cuando el jugador está lejos en la tienda, usar solo brisa ligera.
		if not player_near and i != _active_plant_idx:
			pivot.rotation.x = sin(_time * 1.9 + float(p["phase"])) * 0.055
			pivot.rotation.z = cos(_time * 1.5 + float(p["phase"])) * 0.045
			continue

		# Brisa suave + resorte físico al pasar cerca el jugador
		var target_tx: float = sin(_time * 1.9 + float(p["phase"])) * 0.055
		var target_tz: float = cos(_time * 1.5 + float(p["phase"])) * 0.045
		var diff: Vector3 = pos - ppos
		diff.y = 0.0
		var dist: float = diff.length()
		if dist < PLAYER_PUSH_RADIUS and dist > 0.01:
			var push: float = (1.0 - dist / PLAYER_PUSH_RADIUS) * 0.55
			target_tx += (diff.z / dist) * push
			target_tz -= (diff.x / dist) * push

		# Vibración rápida mientras la podadora la corta
		if i == _active_plant_idx and bool(p["ripe"]):
			target_tx += sin(_time * 42.0) * 0.16
			target_tz += cos(_time * 38.0) * 0.16

		var vx: float = float(p["vel_x"])
		var vz: float = float(p["vel_z"])
		var tx: float = float(p["tilt_x"])
		var tz: float = float(p["tilt_z"])
		vx += (target_tx - tx) * 48.0 * delta
		vz += (target_tz - tz) * 48.0 * delta
		vx *= exp(-8.0 * delta)
		vz *= exp(-8.0 * delta)
		tx += vx * delta
		tz += vz * delta
		p["vel_x"] = vx
		p["vel_z"] = vz
		p["tilt_x"] = tx
		p["tilt_z"] = tz
		pivot.rotation.x = tx
		pivot.rotation.z = tz


func _handle_player_trimmer(delta: float) -> void:
	if _player == null:
		return
	var in_farm: bool = _player.global_position.x < PLANT_ZONE_MAX_X
	if _trimmer_node != null:
		_trimmer_node.visible = in_farm
	if not in_farm:
		_active_plant_idx = -1
		_cut_progress = 0.0
		_update_trimmer_sound("")
		if _trimmer_node != null:
			_trimmer_node.position.y = _trimmer_base_y
		if _cut_bar_bg != null:
			_cut_bar_bg.visible = false
		return

	if _trimmer_blades != null:
		var spin_spd: float = (15.0 + float(GameState.trimmer_level) * 3.8) if _active_plant_idx >= 0 else 6.0
		_trimmer_blades.rotate_y(delta * spin_spd)
	if _trimmer_node != null:
		var vib: float = sin(_time * 48.0) * (0.018 if _active_plant_idx >= 0 else 0.005)
		_trimmer_node.position.y = _trimmer_base_y + vib

	if not _player.can_pick_up(GameState.get_harvest_item()):
		_active_plant_idx = -1
		_cut_progress = 0.0
		_update_trimmer_sound("idle")
		if _cut_bar_bg != null:
			_cut_bar_bg.visible = false
		return

	var cut_radius: float = PLAYER_CUT_RADIUS + float(GameState.trimmer_level - 1) * 0.14
	var best_idx: int = get_nearest_ripe_plant_index(_player.global_position, cut_radius)
	if best_idx == -1:
		_active_plant_idx = -1
		_cut_progress = 0.0
		_update_trimmer_sound("idle")
		if _cut_bar_bg != null:
			_cut_bar_bg.visible = false
		return

	_update_trimmer_sound("cut")

	if best_idx != _active_plant_idx:
		_active_plant_idx = best_idx
		_cut_progress = 0.0

	var p: Dictionary = _plants[best_idx]
	var cut_time: float = GameState.get_trimmer_cut_time()
	_cut_progress += delta
	var ratio: float = clampf(_cut_progress / cut_time, 0.02, 1.0)

	if _cut_bar_bg != null and _cut_bar_fill != null:
		_cut_bar_bg.visible = true
		_cut_bar_bg.global_position = Vector3(p["pos"].x, 2.05, p["pos"].z)
		_cut_bar_bg.rotation_degrees = Vector3(-40.0, 45.0, 0.0)
		_cut_bar_fill.scale = Vector3(ratio, 1.0, 1.0)
		_cut_bar_fill.position.x = -0.575 * (1.0 - ratio)

	if _cut_progress >= cut_time:
		_cut_progress = 0.0
		_complete_harvest(best_idx, _player, GameState.get_trimmer_yield())
		_active_plant_idx = -1
		if _cut_bar_bg != null:
			_cut_bar_bg.visible = false


func _update_trimmer_sound(mode: String) -> void:
	if _trimmer_sfx == null:
		return
	if mode == "":
		if _trimmer_sfx.playing:
			_trimmer_sfx.stop()
		_trimmer_sound_mode = ""
		return
	var target_pitch: float = (1.02 if mode == "cut" else 0.94) + float(GameState.trimmer_level - 1) * 0.055
	var target_vol: float = -7.5 if mode == "cut" else -15.5
	if _trimmer_sound_mode != mode or not _trimmer_sfx.playing:
		_trimmer_sound_mode = mode
		_trimmer_sfx.stream = SoundFX.get_tone("trimmer_cut" if mode == "cut" else "trimmer_idle")
		_trimmer_sfx.pitch_scale = target_pitch
		_trimmer_sfx.volume_db = target_vol
		_trimmer_sfx.play()
	else:
		_trimmer_sfx.pitch_scale = target_pitch
		_trimmer_sfx.volume_db = target_vol


func _complete_harvest(plant_idx: int, receiver: Node3D, yield_qty: int) -> void:
	if plant_idx < 0 or plant_idx >= _plants.size():
		return
	var p: Dictionary = _plants[plant_idx]
	p["ripe"] = false
	p["regrow"] = PLANT_REGROW_TIME
	var cobs: Node3D = p["cobs"]
	cobs.visible = false
	var pivot: Node3D = p["pivot"]
	pivot.scale = Vector3(0.65, 0.22, 0.65)
	var harvest_it: String = GameState.get_harvest_item()
	var harvest_lbl: String = str(GameState.get_branch_meta().get("harvest_label", "MAÍZ"))
	var burst_col := GameState.get_item_color(harvest_it)
	var btheme_p: String = str(GameState.get_branch_meta().get("plantation_theme", "corn"))
	var bonus_qty: int = yield_qty
	if btheme_p == "strawberry" and plant_idx == _golden_idx:
		bonus_qty = maxi(5, yield_qty * 3)
		_golden_idx = -1
		if _golden_ring != null:
			_golden_ring.visible = false
		_golden_timer = 15.0
		GameState.add_money(2500)
		_spawn_float_text("¡DORADA +$2.5K!", p["pos"] + Vector3(0.0, 2.25, 0.0), Color(1.0, 0.88, 0.20))
	elif btheme_p == "cacao":
		_cacao_streak += 1
		for ni in range(_plants.size()):
			if ni != plant_idx and _plants[ni]["pos"].distance_to(p["pos"]) < 3.4:
				_plants[ni]["vel_x"] += randf_range(-4.5, 4.5)
				_plants[ni]["vel_z"] += randf_range(-4.5, 4.5)
		if _cacao_streak % 4 == 0:
			bonus_qty = maxi(4, yield_qty + 3)
			_spawn_float_text("¡COSECHA REAL ×%d!" % bonus_qty, p["pos"] + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.84, 0.24))
	_play_sfx("harvest", randf_range(0.90, 1.15))
	_spawn_burst(p["pos"] + Vector3(0.0, 0.85, 0.0), Color(0.45, 0.82, 0.30), 10)
	_spawn_burst(p["pos"] + Vector3(0.0, 0.95, 0.0), burst_col, 7)

	var got := 0
	for _i in range(bonus_qty):
		if receiver != null and receiver.has_method("can_pick_up") and receiver.can_pick_up(harvest_it):
			GameState.spawn_item_arc(
				get_parent(),
				harvest_it,
				p["pos"] + Vector3(0.0, 0.95, 0.0),
				receiver.global_position + Vector3(0.0, 1.15, 0.0),
				0.26
			)
			receiver.add_item(harvest_it)
			got += 1
	if got > 0:
		GameState.report_mission_event("harvest", got)
		_spawn_float_text("+%d %s" % [got, harvest_lbl], p["pos"] + Vector3(0.0, 1.65, 0.0), burst_col.lightened(0.28))


func get_nearest_ripe_plant_index(from_pos: Vector3, max_dist: float = 999.0) -> int:
	var best_idx: int = -1
	var best_d: float = max_dist
	for i in range(_plants.size()):
		var p: Dictionary = _plants[i]
		if not bool(p["ripe"]):
			continue
		var d: float = from_pos.distance_to(p["pos"])
		if d < best_d:
			best_d = d
			best_idx = i
	return best_idx


func get_plant_position(plant_idx: int) -> Vector3:
	if plant_idx < 0 or plant_idx >= _plants.size():
		return Vector3(-16.0, 0.0, -2.7)
	return _plants[plant_idx]["pos"]


func harvest_plant_for_worker(plant_idx: int) -> bool:
	if plant_idx < 0 or plant_idx >= _plants.size():
		return false
	var p: Dictionary = _plants[plant_idx]
	if not bool(p["ripe"]):
		return false
	p["ripe"] = false
	p["regrow"] = PLANT_REGROW_TIME
	(p["cobs"] as Node3D).visible = false
	(p["pivot"] as Node3D).scale = Vector3(0.65, 0.22, 0.65)
	_spawn_burst(p["pos"] + Vector3(0.0, 0.85, 0.0), Color(0.98, 0.82, 0.18), 6)
	return true


func _spawn_burst(world_pos: Vector3, col: Color, amount: int) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = amount
	p.lifetime = 0.50
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 38.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0.0, -8.5, 0.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.10, 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.72
	bm.material = m
	p.mesh = bm
	get_parent().add_child(p)
	p.global_position = Vector3(clampf(world_pos.x, -26.4, -14.0), world_pos.y, clampf(world_pos.z, -6.4, 3.8))
	p.emitting = true
	get_tree().create_timer(0.75).timeout.connect(p.queue_free)


func _spawn_float_text(txt: String, world_pos: Vector3, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.font = BrandStyle.font_black()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 42
	lbl.outline_size = 11
	lbl.modulate = col
	lbl.outline_modulate = Color(0.12, 0.16, 0.10)
	get_parent().add_child(lbl)
	lbl.global_position = world_pos
	var tw := lbl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "global_position:y", world_pos.y + 1.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)


func _play_sfx(kind: String, pitch: float = 1.0) -> void:
	if _sfx == null:
		return
	_sfx.stream = SoundFX.get_tone(kind)
	_sfx.pitch_scale = pitch
	_sfx.play()


func _mat(col: Color, tex_file: String, rough: float) -> StandardMaterial3D:
	var key := "%s|%s|%.2f" % [col.to_html(false), tex_file, rough]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.08
	if tex_file != "":
		var t: Texture2D = TextureLoader.from_file("res://assets/textures/" + tex_file)
		if t != null:
			m.albedo_texture = t
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_cache[key] = m
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "B|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, mat.get_instance_id()]
	var bm: BoxMesh = _mesh_cache.get(key) as BoxMesh
	if bm == null:
		bm = BoxMesh.new()
		bm.size = size
		bm.material = mat
		_mesh_cache[key] = bm
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = pos
	if size.y <= 0.10:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "C|%.3f|%.3f|%d" % [r, h, mat.get_instance_id()]
	var cm: CylinderMesh = _mesh_cache.get(key) as CylinderMesh
	if cm == null:
		cm = CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 8
		cm.material = mat
		_mesh_cache[key] = cm
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.position = pos
	if h <= 0.10:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "S|%.3f|%d" % [r, mat.get_instance_id()]
	var sm: SphereMesh = _mesh_cache.get(key) as SphereMesh
	if sm == null:
		sm = SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 8
		sm.rings = 5
		sm.material = mat
		_mesh_cache[key] = sm
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.position = pos
	if r <= 0.12:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

