extends Node3D
## Estanque Pastel de Pesca de Fresas (Heladería Pop — donuts_2):
## Minijuego animado con agua con olas/espuma por shader, muelle detallado,
## lanzamiento en arco, pique con "!" y salto de fresas hacia la mano del jugador.
## TODAS las fresas, olas y salpicaduras quedan estrictamente dentro de POND_SAFE_R.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")
const POND_CENTER := Vector3(-20.4, 0.0, -1.5)
const POND_WATER_R := 4.25
const POND_SAFE_R := 3.45 # Radio estricto para fresas/trozos dentro del agua
const DOCK_POS := Vector3(-15.5, 0.0, -1.5)

enum FishState { IDLE, CASTING, WAITING, BITE, REELING }

var _player: CharacterBody3D = null
var _hud_ref: Node = null
var _pond_berries: Array[Dictionary] = []
var _lilies: Array[Dictionary] = []
var _fountain_drops: Array[Dictionary] = []
var _water_mat: ShaderMaterial = null
var _rod_node: Node3D = null
var _rod_tip: Node3D = null
var _rod_base_rot := Vector3(38.0, 0.0, -8.0)
var _bobber: Node3D = null
var _bite_mark: Label3D = null
var _bite_halo: MeshInstance3D = null
var _line_mesh: MeshInstance3D = null
var _upgrade_pad: Area3D = null
var _upgrade_plate_mat: StandardMaterial3D = null
var _upgrade_title_lbl: Label3D = null
var _upgrade_price_lbl: Label3D = null
var _upgrade_player_inside: Node3D = null
var _upgrade_pay_cd: float = 0.0
var _upgrade_stand_t: float = 0.0
var _sfx: AudioStreamPlayer = null
var _time: float = 0.0
var _mat_cache: Dictionary = {}

# Estado del minijuego de pesca
var _state: int = FishState.IDLE
var _is_fishing: bool = false # True cuando la barra activa está esperando el tirón
var _state_t: float = 0.0
var _cast_from: Vector3 = Vector3.ZERO
var _cursor_t: float = 0.5
var _cursor_dir: float = 1.0
var _hooked_golden: bool = false
var _hooked_berry_idx: int = -1
var _recast_cd: float = 0.0
var _bite_target_pos: Vector3 = Vector3(-19.5, 0.30, -1.5)
var _caught_streak: int = 0
var _ripple_cd: float = 0.0
var _jump_cd: float = 1.8
var _reel_qty: int = 0
var _reel_label: String = ""
var _reel_col: Color = Color.WHITE
var _mesh_cache: Dictionary = {}
var _bite_elapsed: float = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _is_fishing or _state != FishState.BITE:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_pull_pressed()
	elif event is InputEventScreenTouch and event.pressed:
		_on_pull_pressed()


func setup(player_ref: CharacterBody3D) -> void:
	_player = player_ref
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX"
	add_child(_sfx)
	_build_pond_and_dock()
	_build_swimming_berries()
	_build_fishing_gear()
	_build_upgrade_pad()
	_apply_visual_tier()
	if not GameState.trimmer_upgraded.is_connected(_on_upgraded):
		GameState.trimmer_upgraded.connect(_on_upgraded)
	if not GameState.money_changed.is_connected(_on_money_changed):
		GameState.money_changed.connect(_on_money_changed)
	_refresh_upgrade_pad()


func set_hud_ref(hud: Node) -> void:
	_hud_ref = hud


func _clamp_to_pond(pos: Vector3, max_r: float = POND_SAFE_R) -> Vector3:
	var dx: float = pos.x - POND_CENTER.x
	var dz: float = pos.z - POND_CENTER.z
	var d: float = sqrt(dx * dx + dz * dz)
	if d > max_r and d > 0.001:
		var s: float = max_r / d
		return Vector3(POND_CENTER.x + dx * s, pos.y, POND_CENTER.z + dz * s)
	return pos


func _make_water_shader() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_back;
uniform float u_time = 0.0;
uniform vec2 u_bobber = vec2(0.0, 0.0);
uniform float u_bite = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float wave1 = sin(r * 16.0 - u_time * 3.4 + sin(ang * 3.0 + u_time) * 0.6);
	float wave2 = sin(p.x * 11.0 + u_time * 2.1) * cos(p.y * 10.0 - u_time * 1.7);
	float shimmer = smoothstep(0.55, 0.96, wave1 * 0.55 + wave2 * 0.45);
	float shore = smoothstep(0.84, 0.99, r);
	float bd = length(p - u_bobber);
	float bob_ring = smoothstep(0.18, 0.02, abs(fract(bd * 4.5 - u_time * 1.8) - 0.5)) * smoothstep(0.55, 0.0, bd);
	vec3 deep = vec3(0.18, 0.72, 0.88);
	vec3 shallow = vec3(0.42, 0.90, 0.96);
	vec3 berry_glow = vec3(1.0, 0.72, 0.84);
	vec3 col = mix(deep, shallow, smoothstep(0.0, 0.82, r));
	col = mix(col, berry_glow, 0.14 + 0.12 * sin(u_time * 1.4 + r * 3.0));
	col += vec3(0.85, 0.98, 1.0) * shimmer * 0.24;
	col = mix(col, vec3(0.98, 0.99, 1.0), shore * 0.78);
	col = mix(col, vec3(1.0, 0.96, 0.72), bob_ring * (0.28 + u_bite * 0.55));
	ALBEDO = col;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _build_pond_and_dock() -> void:
	var grass_mat := _mat(Color(0.52, 0.86, 0.54), "tex_grass_soft.png", 0.90)
	var fence_mat := _mat(Color(0.99, 0.96, 0.94), "", 0.78)
	var pink_cap := _mat(Color(0.98, 0.42, 0.66), "", 0.62)
	var cream_stone := _mat(Color(0.98, 0.93, 0.90), "tex_concrete.png", 0.82)
	var blush_stone := _mat(Color(0.98, 0.80, 0.86), "tex_concrete.png", 0.80)
	var wood_mat := _mat(Color(0.76, 0.52, 0.32), "tex_wood.png", 0.82)
	var wood_dark := _mat(Color(0.54, 0.35, 0.20), "tex_wood.png", 0.86)
	var reed_mat := _mat(Color(0.30, 0.70, 0.36), "", 0.84)
	var lantern_mat := _mat(Color(1.0, 0.90, 0.46), "", 0.25)
	lantern_mat.emission_enabled = true; lantern_mat.emission = Color(1.0, 0.80, 0.30); lantern_mat.emission_energy_multiplier = 0.85

	_box(self, Vector3(16.8, 0.02, 13.4), Vector3(-19.8, 0.01, -1.2), grass_mat)

	# Borde hueco en torus (deja ver el agua animada por dentro sin taparla!)
	var rim_outer := MeshInstance3D.new()
	var rt1 := TorusMesh.new()
	rt1.inner_radius = POND_WATER_R - 0.18
	rt1.outer_radius = POND_WATER_R + 0.62
	rt1.rings = 32; rt1.ring_segments = 14
	rt1.material = cream_stone
	rim_outer.mesh = rt1
	rim_outer.position = POND_CENTER + Vector3(0.0, 0.19, 0.0)
	rim_outer.scale = Vector3(1.0, 0.55, 1.0)
	rim_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim_outer)
	var rim_pink := MeshInstance3D.new()
	var rt2 := TorusMesh.new()
	rt2.inner_radius = POND_WATER_R - 0.08
	rt2.outer_radius = POND_WATER_R + 0.52
	rt2.rings = 32; rt2.ring_segments = 12
	rt2.material = pink_cap
	rim_pink.mesh = rt2
	rim_pink.position = POND_CENTER + Vector3(0.0, 0.30, 0.0)
	rim_pink.scale = Vector3(1.0, 0.32, 1.0)
	rim_pink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rim_pink)
	for si in range(20):
		var a: float = float(si) * (TAU / 20.0)
		var sp := POND_CENTER + Vector3(cos(a) * (POND_WATER_R + 0.42), 0.36, sin(a) * (POND_WATER_R + 0.42))
		var st := _sphere(self, 0.26 + (0.06 if si % 2 == 0 else 0.0), sp, cream_stone if si % 2 == 0 else blush_stone)
		st.scale = Vector3(1.4, 0.52, 1.05)
		st.rotation.y = -a
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if si % 5 == 0:
			# Juncos tiernos en la orilla exterior (nunca bloquean el muelle)
			if cos(a) < 0.72:
				var rp := POND_CENTER + Vector3(cos(a) * (POND_WATER_R + 0.84), 0.0, sin(a) * (POND_WATER_R + 0.84))
				for ri in range(3):
					var rblade := _cyl(self, 0.055, 0.85 + float(ri) * 0.22, rp + Vector3(float(ri - 1) * 0.14, 0.42, sin(float(ri)) * 0.12), reed_mat, 0.015)
					rblade.rotation.z = float(ri - 1) * 0.18
					rblade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Agua animada con shader de olas, brillo y espuma (NO tapada por ningún cilindro)
	_water_mat = _make_water_shader()
	var water_mesh := MeshInstance3D.new()
	var wcm := CylinderMesh.new()
	wcm.top_radius = POND_WATER_R; wcm.bottom_radius = POND_WATER_R; wcm.height = 0.06; wcm.radial_segments = 36
	wcm.material = _water_mat
	water_mesh.mesh = wcm
	water_mesh.position = POND_CENTER + Vector3(0.0, 0.29, 0.0)
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mesh)

	# Muelle de madera con tablones, pilotes, cuerdas y farol cálido
	_box(self, Vector3(2.85, 0.18, 3.0), Vector3(-15.2, 0.12, -1.5), wood_dark)
	for pi in range(6):
		var px: float = -16.42 + float(pi) * 0.48
		_box(self, Vector3(0.41, 0.10, 3.12), Vector3(px, 0.26, -1.5), wood_mat)
		if pi % 2 == 1:
			_box(self, Vector3(0.41, 0.102, 3.12), Vector3(px, 0.26, -1.5), _mat(Color(0.82, 0.58, 0.36), "tex_wood.png", 0.80))
	var posts := [Vector3(-16.3, 0.48, -2.85), Vector3(-14.1, 0.48, -2.85), Vector3(-16.3, 0.48, -0.15), Vector3(-14.1, 0.48, -0.15)]
	for pp in posts:
		_cyl(self, 0.13, 0.90, pp, wood_dark)
		_sphere(self, 0.15, pp + Vector3(0.0, 0.48, 0.0), pink_cap)
	# Cuerdas horizontales a los lados del muelle
	_box(self, Vector3(2.25, 0.06, 0.06), Vector3(-15.2, 0.62, -2.85), _mat(Color(0.96, 0.88, 0.72), "", 0.88))
	_box(self, Vector3(2.25, 0.06, 0.06), Vector3(-15.2, 0.62, -0.15), _mat(Color(0.96, 0.88, 0.72), "", 0.88))
	# Balde pastel + farol de pesca en el muelle
	_cyl(self, 0.20, 0.32, Vector3(-14.4, 0.47, -2.35), _mat(Color(0.98, 0.52, 0.72), "", 0.5), 0.25)
	_cyl(self, 0.05, 1.45, Vector3(-16.3, 1.15, -2.85), wood_dark)
	_box(self, Vector3(0.32, 0.06, 0.06), Vector3(-16.46, 1.82, -2.85), wood_dark)
	_sphere(self, 0.15, Vector3(-16.58, 1.66, -2.85), lantern_mat)

	for sx in [-10.2, -11.4, -12.6, -13.8]:
		_cyl(self, 0.48, 0.06, Vector3(sx, 0.03, -3.5), cream_stone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Arco pastel en la puerta oeste
	_box(self, Vector3(0.38, 2.55, 0.38), Vector3(-11.12, 1.275, -1.75), fence_mat)
	_box(self, Vector3(0.38, 2.55, 0.38), Vector3(-11.12, 1.275, -5.25), fence_mat)
	_box(self, Vector3(0.46, 0.34, 3.96), Vector3(-11.12, 2.60, -3.5), pink_cap)

	# Cartel vertical elevado junto al muelle (NUNCA tapado por el muelle ni por el muro)
	var sign_post := _cyl(self, 0.08, 1.9, Vector3(-15.5, 0.95, -4.4), wood_dark)
	sign_post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sign_board := _box(self, Vector3(0.14, 0.62, 2.8), Vector3(-15.5, 2.38, -4.4), pink_cap)
	sign_board.rotation_degrees = Vector3(0.0, -45.0, 0.0)
	var sign_lbl := Label3D.new()
	sign_lbl.font = BrandStyle.font_black()
	sign_lbl.text = "PESCA DE FRESAS"
	sign_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_lbl.position = Vector3(-15.22, 2.40, -4.12)
	sign_lbl.no_depth_test = true
	sign_lbl.font_size = 34; sign_lbl.pixel_size = 0.0068; sign_lbl.outline_size = 11
	sign_lbl.modulate = Color(1.0, 0.94, 0.96); sign_lbl.outline_modulate = Color(0.55, 0.08, 0.28)
	add_child(sign_lbl)

	# Vallas perimetrales con colisión
	var fences := [
		[Vector3(-19.6, 0.50, -7.7), Vector3(16.4, 1.0, 0.24), true],
		[Vector3(-27.8, 0.50, -1.2), Vector3(0.24, 1.0, 13.2), false],
		[Vector3(-19.6, 0.50, 5.3), Vector3(16.4, 1.0, 0.24), true],
	]
	for seg in fences:
		var cpos: Vector3 = seg[0]
		var csize: Vector3 = seg[1]
		var is_x: bool = seg[2]
		_box(self, csize * Vector3(1.0, 0.62, 1.0), Vector3(cpos.x, 0.31, cpos.z), fence_mat)
		_box(self, Vector3(csize.x, 0.14, csize.z + 0.06) if is_x else Vector3(csize.x + 0.06, 0.14, csize.z), Vector3(cpos.x, 0.68, cpos.z), pink_cap)
		var fbody := StaticBody3D.new(); fbody.position = cpos
		var fcol := CollisionShape3D.new(); var fsh := BoxShape3D.new(); fsh.size = csize; fcol.shape = fsh; fbody.add_child(fcol); add_child(fbody)

	# Colisión del agua para que nadie camine dentro del estanque
	var pbody := StaticBody3D.new()
	pbody.position = POND_CENTER + Vector3(0.0, 0.6, 0.0)
	var pcol := CollisionShape3D.new()
	var psh := CylinderShape3D.new(); psh.radius = POND_WATER_R - 0.1; psh.height = 1.2; pcol.shape = psh
	pbody.add_child(pcol); add_child(pbody)


func _build_swimming_berries() -> void:
	for i in range(9):
		var is_g: bool = (i == 0)
		var vis: Node3D = GameState.create_item_visual("fresa", Vector3(0.60, 0.60, 0.60) if is_g else Vector3(0.48, 0.48, 0.48))
		if is_g:
			_tint_golden(vis)
		add_child(vis)
		var ang: float = float(i) * (TAU / 9.0)
		var rad: float = randf_range(1.05, POND_SAFE_R - 0.25)
		var pos := _clamp_to_pond(POND_CENTER + Vector3(cos(ang) * rad, 0.40, sin(ang) * rad))
		vis.position = pos
		_pond_berries.append({
			"node": vis,
			"angle": ang,
			"radius": rad,
			"speed": randf_range(0.42, 0.85) * (1.0 if i % 2 == 0 else -1.0),
			"golden": is_g,
			"phase": randf() * TAU,
			"pos": pos,
			"jump_t": -1.0,
		})


func _tint_golden(node: Node) -> void:
	if node is MeshInstance3D:
		var gm := _mat(Color(1.0, 0.84, 0.18), "", 0.26)
		gm.metallic = 0.72; gm.emission_enabled = true; gm.emission = Color(1.0, 0.74, 0.12); gm.emission_energy_multiplier = 0.65
		(node as MeshInstance3D).material_override = gm
	for ch in node.get_children():
		_tint_golden(ch)


func _build_fishing_gear() -> void:
	_bobber = Node3D.new()
	_bobber.visible = false
	add_child(_bobber)
	_sphere(_bobber, 0.18, Vector3(0.0, 0.08, 0.0), _mat(Color(0.98, 0.22, 0.36), "", 0.32))
	_sphere(_bobber, 0.13, Vector3(0.0, -0.04, 0.0), _mat(Color(1.0, 1.0, 1.0), "", 0.42))
	_cyl(_bobber, 0.028, 0.24, Vector3(0.0, 0.24, 0.0), _mat(Color(1.0, 0.90, 0.28), "", 0.30))

	_bite_mark = Label3D.new()
	_bite_mark.font = BrandStyle.font_black()
	_bite_mark.text = "¡PICA!"
	_bite_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bite_mark.no_depth_test = true
	_bite_mark.font_size = 44; _bite_mark.outline_size = 12
	_bite_mark.modulate = Color(1.0, 0.92, 0.22); _bite_mark.outline_modulate = Color(0.55, 0.08, 0.22)
	_bite_mark.visible = false
	add_child(_bite_mark)

	_bite_halo = _cyl(self, 0.72, 0.03, POND_CENTER + Vector3(0.0, 0.33, 0.0), _mat(Color(1.0, 0.92, 0.28), "", 0.25))
	_bite_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bite_halo.visible = false

	_line_mesh = MeshInstance3D.new()
	var lcm := CylinderMesh.new(); lcm.top_radius = 0.016; lcm.bottom_radius = 0.016; lcm.height = 1.0
	lcm.material = _mat(Color(1.0, 1.0, 1.0), "", 0.25)
	_line_mesh.mesh = lcm
	_line_mesh.visible = false
	add_child(_line_mesh)

	if _player == null:
		return
	var body := _player.get_node_or_null("BodyMesh") as Node3D
	if body == null:
		return
	_rod_node = Node3D.new()
	_rod_node.name = "FishingRod"
	_rod_node.position = Vector3(0.32, 1.02, 0.35)
	_rod_node.rotation_degrees = _rod_base_rot
	_rod_node.visible = false
	body.add_child(_rod_node)
	var pole := _cyl(_rod_node, 0.044, 2.35, Vector3(0.0, 0.0, 1.12), _mat(Color(0.86, 0.62, 0.32), "", 0.55), 0.018)
	pole.name = "RodPole"
	pole.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_rod_tip = Node3D.new(); _rod_tip.position = Vector3(0.0, 0.0, 2.28); _rod_node.add_child(_rod_tip)
	var reel := _cyl(_rod_node, 0.11, 0.12, Vector3(0.0, -0.10, 0.28), _mat(Color(0.96, 0.42, 0.66), "", 0.35))
	reel.name = "RodReel"; reel.rotation.z = PI * 0.5


func _build_upgrade_pad() -> void:
	_upgrade_pad = Area3D.new()
	_upgrade_pad.name = "RodUpgradePad"
	_upgrade_pad.position = Vector3(-13.8, 0.0, 2.6)
	add_child(_upgrade_pad)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new(); sh.size = Vector3(2.2, 1.5, 2.2); col.shape = sh; col.position = Vector3(0.0, 0.75, 0.0)
	_upgrade_pad.add_child(col)
	_upgrade_plate_mat = _mat(Color(0.96, 0.30, 0.56), "", 0.72)
	_box(_upgrade_pad, Vector3(2.15, 0.06, 2.15), Vector3(0.0, 0.11, 0.0), _upgrade_plate_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(_upgrade_pad, Vector3(2.32, 0.04, 2.32), Vector3(0.0, 0.095, 0.0), _mat(Color(0.98, 0.98, 1.0), "", 0.85)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upgrade_title_lbl = Label3D.new(); _upgrade_title_lbl.font = BrandStyle.font_black()
	_upgrade_title_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0); _upgrade_title_lbl.position = Vector3(-0.08, 0.22, -0.08)
	_upgrade_title_lbl.font_size = 30; _upgrade_title_lbl.pixel_size = 0.0070; _upgrade_title_lbl.outline_size = 11
	_upgrade_title_lbl.modulate = Color.WHITE; _upgrade_title_lbl.outline_modulate = Color(0.25, 0.06, 0.16)
	_upgrade_pad.add_child(_upgrade_title_lbl)
	_upgrade_price_lbl = Label3D.new(); _upgrade_price_lbl.font = BrandStyle.font_black()
	_upgrade_price_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0); _upgrade_price_lbl.position = Vector3(0.32, 0.22, 0.32)
	_upgrade_price_lbl.font_size = 44; _upgrade_price_lbl.pixel_size = 0.0070; _upgrade_price_lbl.outline_size = 12
	_upgrade_price_lbl.modulate = Color(1.0, 0.92, 0.38); _upgrade_price_lbl.outline_modulate = Color(0.25, 0.06, 0.16)
	_upgrade_pad.add_child(_upgrade_price_lbl)
	_upgrade_pad.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_upgrade_player_inside = b; _upgrade_pay_cd = 0.0
	)
	_upgrade_pad.body_exited.connect(func(b: Node3D) -> void:
		if b == _upgrade_player_inside:
			_upgrade_player_inside = null
	)


func _refresh_upgrade_pad() -> void:
	if _upgrade_title_lbl == null:
		return
	var lvl: int = GameState.trimmer_level
	if lvl >= GameState.MAX_TRIMMER_LEVEL:
		_upgrade_pad.visible = false; _upgrade_pad.monitoring = false
		return
	_upgrade_pad.visible = true; _upgrade_pad.monitoring = true
	var p: int = GameState.get_trimmer_upgrade_price()
	_upgrade_title_lbl.text = "CAÑA NV.%d" % (lvl + 1)
	_upgrade_price_lbl.text = "$" + GameState.format_money(p)
	_upgrade_plate_mat.albedo_color = Color(0.96, 0.30, 0.56) if GameState.money >= p else Color(0.38, 0.36, 0.38)


func _on_money_changed(_v: int) -> void:
	_refresh_upgrade_pad()


func _on_upgraded(new_lvl: int) -> void:
	_refresh_upgrade_pad()
	_apply_visual_tier()
	if _player != null:
		_play_sfx("upgrade", 1.0 + float(new_lvl) * 0.04)
		_spawn_ripple(_clamp_to_pond(POND_CENTER), Color(1.0, 0.88, 0.28), 3.6)
		_spawn_float_text("CAÑA NV.%d!" % new_lvl, _clamp_to_pond(POND_CENTER + Vector3(0.0, 2.2, 0.0)), Color(1.0, 0.90, 0.32))


func _apply_visual_tier() -> void:
	var lvl: int = GameState.trimmer_level
	if _rod_node != null:
		var pole := _rod_node.get_node_or_null("RodPole") as MeshInstance3D
		if pole != null and pole.mesh != null:
			var pmat := pole.mesh.surface_get_material(0) as StandardMaterial3D
			if pmat != null:
				if lvl >= 6:
					pmat.albedo_color = Color(1.0, 0.82, 0.20); pmat.metallic = 0.65
				elif lvl >= 4:
					pmat.albedo_color = Color(0.28, 0.90, 1.0); pmat.metallic = 0.35
				elif lvl >= 2:
					pmat.albedo_color = Color(0.98, 0.42, 0.68); pmat.metallic = 0.20
				else:
					pmat.albedo_color = Color(0.86, 0.62, 0.32); pmat.metallic = 0.0
	var old_d := get_node_or_null("PondTierDecor")
	if old_d != null:
		remove_child(old_d)
		old_d.queue_free()
	_lilies.clear()
	_fountain_drops.clear()
	var grp := Node3D.new(); grp.name = "PondTierDecor"; add_child(grp)
	var lily_mat := _mat(Color(0.26, 0.78, 0.42), "", 0.72)
	var flower_mat := _mat(Color(1.0, 0.68, 0.82), "", 0.55)
	var lily_spots := [Vector3(-18.6, 0.33, -3.2), Vector3(-22.2, 0.33, -3.0), Vector3(-21.8, 0.33, 0.4), Vector3(-18.5, 0.33, 0.5)]
	for li in range(mini(lily_spots.size(), maxi(1, lvl))):
		var lp := Node3D.new()
		lp.position = _clamp_to_pond(lily_spots[li], POND_SAFE_R - 0.1)
		grp.add_child(lp)
		_cyl(lp, 0.52, 0.04, Vector3.ZERO, lily_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if li % 2 == 0 or lvl >= 4:
			_sphere(lp, 0.18, Vector3(0.0, 0.10, 0.0), flower_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lilies.append({"node": lp, "base_y": 0.33, "phase": float(li) * 1.4})
	if lvl >= 3:
		var gold := _mat(Color(1.0, 0.82, 0.20), "", 0.28)
		gold.metallic = 0.55; gold.emission_enabled = true; gold.emission = Color(1.0, 0.72, 0.14); gold.emission_energy_multiplier = 0.45
		_cyl(grp, 0.46, 0.95, POND_CENTER + Vector3(0.0, 0.55, 0.0), gold)
		_sphere(grp, 0.30, POND_CENTER + Vector3(0.0, 1.18, 0.0), _mat(Color(0.60, 0.96, 1.0), "", 0.18))
		for fi in range(6):
			var d := _sphere(grp, 0.09, POND_CENTER + Vector3(0.0, 1.25, 0.0), _mat(Color(0.75, 0.97, 1.0), "", 0.2))
			d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fountain_drops.append({"node": d, "ang": float(fi) * (TAU / 6.0), "t": float(fi) / 6.0})


func _good_half() -> float:
	return clampf(0.25 + float(GameState.trimmer_level - 1) * 0.025, 0.25, 0.42)


func _perf_half() -> float:
	return clampf(0.105 + float(GameState.trimmer_level - 1) * 0.016, 0.105, 0.22)


func _process(delta: float) -> void:
	_time += delta
	if _water_mat != null:
		_water_mat.set_shader_parameter("u_time", _time)
		var b_uv := Vector2(
			(_bite_target_pos.x - POND_CENTER.x) / POND_WATER_R,
			(_bite_target_pos.z - POND_CENTER.z) / POND_WATER_R
		)
		_water_mat.set_shader_parameter("u_bobber", b_uv)
		_water_mat.set_shader_parameter("u_bite", 1.0 if _state == FishState.BITE else 0.0)

	if _upgrade_player_inside != null and GameState.trimmer_level < GameState.MAX_TRIMMER_LEVEL:
		var standing := true
		if _upgrade_player_inside is CharacterBody3D:
			var pv: Vector3 = (_upgrade_player_inside as CharacterBody3D).velocity
			standing = (pv.x * pv.x + pv.z * pv.z) < 0.09
		if not standing:
			_upgrade_stand_t = 0.0
		elif _upgrade_stand_t < 0.22:
			_upgrade_stand_t += delta
		else:
			_upgrade_pay_cd -= delta
			if _upgrade_pay_cd <= 0.0:
				_upgrade_pay_cd = 0.65 if GameState.upgrade_trimmer() else 0.3
	else:
		_upgrade_stand_t = 0.0

	# Nenúfares y gotas de fuente animadas
	for l in _lilies:
		var ln: Node3D = l["node"]
		ln.position.y = float(l["base_y"]) + sin(_time * 2.2 + float(l["phase"])) * 0.03
		ln.rotation.y += delta * 0.22
	for fd in _fountain_drops:
		var ft: float = fmod(float(fd["t"]) + delta * 1.15, 1.0)
		fd["t"] = ft
		var ang: float = float(fd["ang"]) + _time * 0.6
		var rad: float = 0.18 + ft * 1.15
		var fy: float = 1.25 + sin(ft * PI) * 0.85 - ft * 0.90
		(fd["node"] as Node3D).position = _clamp_to_pond(POND_CENTER + Vector3(cos(ang) * rad, fy, sin(ang) * rad), POND_SAFE_R - 0.3)

	# Fresas nadando y saltando alegremente (estrictamente dentro del estanque!)
	_jump_cd -= delta
	if _jump_cd <= 0.0 and not _pond_berries.is_empty():
		_jump_cd = randf_range(1.6, 2.8)
		var ji: int = randi() % _pond_berries.size()
		if float(_pond_berries[ji]["jump_t"]) < 0.0:
			_pond_berries[ji]["jump_t"] = 0.0

	for i in range(_pond_berries.size()):
		var b: Dictionary = _pond_berries[i]
		b["angle"] = float(b["angle"]) + float(b["speed"]) * delta
		var ang: float = float(b["angle"])
		var rad: float = minf(POND_SAFE_R - 0.15, float(b["radius"]))
		var base_pos := _clamp_to_pond(POND_CENTER + Vector3(cos(ang) * rad, 0.38 + sin(_time * 4.0 + float(b["phase"])) * 0.06, sin(ang) * rad))

		# La fresa enganchada se acerca al corcho durante la espera/pique!
		if (_state == FishState.WAITING or _state == FishState.BITE) and i == _hooked_berry_idx:
			var cur: Vector3 = b["pos"]
			base_pos = _clamp_to_pond(cur.lerp(_bite_target_pos + Vector3(0.0, 0.08, 0.0), clampf(delta * 4.0, 0.0, 1.0)))

		var jt: float = float(b["jump_t"])
		var extra_y: float = 0.0
		var n: Node3D = b["node"]
		if jt >= 0.0:
			jt += delta * 1.9
			if jt >= 1.0:
				b["jump_t"] = -1.0
				_spawn_ripple(base_pos, Color(0.95, 0.99, 1.0), 1.45)
			else:
				b["jump_t"] = jt
				extra_y = sin(jt * PI) * 0.95
				n.rotation.z = sin(jt * PI * 2.0) * 0.45
		else:
			n.rotation.z = 0.0
		var np := _clamp_to_pond(Vector3(base_pos.x, base_pos.y + extra_y, base_pos.z))
		b["pos"] = np
		n.position = np
		n.rotate_y(delta * (2.6 if bool(b["golden"]) else 1.4))

	if _recast_cd > 0.0:
		_recast_cd -= delta

	var dist_pond: float = Vector2(_player.global_position.x - POND_CENTER.x, _player.global_position.z - POND_CENTER.z).length() if _player != null else 999.0
	var near_dock: bool = _player != null and dist_pond <= POND_WATER_R + 2.35 and _player.global_position.x < -11.4 and _player.can_pick_up("fresa")

	if near_dock and _state == FishState.IDLE and _recast_cd <= 0.0:
		_start_fishing()
	elif not near_dock and _state != FishState.IDLE and _state != FishState.REELING:
		_stop_fishing()

	var in_pond_zone: bool = _player != null and _player.global_position.x < -11.4
	if _rod_node != null:
		_rod_node.visible = in_pond_zone
		if in_pond_zone and _player.has_method("get_right_hand_local_pos"):
			_rod_node.position = _player.get_right_hand_local_pos()
			if _state == FishState.IDLE:
				_rod_node.rotation_degrees = _rod_base_rot + Vector3(sin(_time * 2.5) * 2.5, 0.0, 0.0)

	match _state:
		FishState.CASTING:
			_state_t += delta
			var ct: float = clampf(_state_t / 0.20, 0.0, 1.0)
			if _rod_node != null:
				# Látigo hacia atrás -> lanzamiento ágil hacia adelante
				var whip: float = lerpf(-34.0, 52.0, ct) if ct > 0.25 else lerpf(10.0, -34.0, ct / 0.25)
				_rod_node.rotation_degrees = Vector3(whip, 0.0, -8.0)
			if _bobber != null:
				var bp := _cast_from.lerp(_bite_target_pos, ct)
				bp.y += sin(ct * PI) * 2.15
				_bobber.global_position = bp
			_update_fishing_line(false)
			if ct >= 1.0:
				_state = FishState.WAITING
				_state_t = 0.0
				_spawn_ripple(_bite_target_pos, Color(0.95, 0.99, 1.0), 1.9)
				_spawn_splash(_bite_target_pos, Color(0.68, 0.95, 1.0))
				_play_sfx("drop", 1.15)
		FishState.WAITING:
			_state_t += delta
			_ripple_cd -= delta
			if _ripple_cd <= 0.0:
				_ripple_cd = 0.55
				_spawn_ripple(_bite_target_pos, Color(0.92, 0.99, 1.0), 1.35)
			if _rod_node != null:
				_rod_node.rotation_degrees = _rod_base_rot + Vector3(sin(_time * 2.5) * 3.0, 0.0, 0.0)
			if _bobber != null:
				_bobber.global_position = _bite_target_pos + Vector3(0.0, sin(_time * 5.0) * 0.07, 0.0)
			_update_fishing_line(false)
			if _state_t >= maxf(0.14, 0.24 / maxf(1.0, GameState.harvest_speed_mult)):
				_enter_bite_state()
		FishState.BITE:
			_is_fishing = true
			_bite_elapsed += delta
			_ripple_cd -= delta
			if _ripple_cd <= 0.0:
				_ripple_cd = 0.36
				_spawn_ripple(_bite_target_pos, Color(1.0, 0.88, 0.24) if _hooked_golden else Color(0.98, 0.98, 1.0), 1.75)
			if _rod_node != null:
				_rod_node.rotation_degrees = Vector3(54.0 + sin(_time * 18.0) * 7.5, 0.0, -8.0)
			if _bite_mark != null:
				_bite_mark.visible = true
				_bite_mark.global_position = _bite_target_pos + Vector3(0.0, 1.15 + absf(sin(_time * 11.0)) * 0.26, 0.0)
			if _bite_halo != null:
				_bite_halo.visible = true
				_bite_halo.global_position = Vector3(_bite_target_pos.x, 0.33, _bite_target_pos.z)
				var hs: float = 0.95 + sin(_time * 10.0) * 0.25
				_bite_halo.scale = Vector3(hs, 1.0, hs)
			var spd: float = (1.38 if _hooked_golden else 0.94) + float(maxi(0, GameState.trimmer_level - 4)) * 0.04
			_cursor_t += _cursor_dir * delta * spd
			if _cursor_t >= 1.0:
				_cursor_t = 1.0; _cursor_dir = -1.0
			elif _cursor_t <= 0.0:
				_cursor_t = 0.0; _cursor_dir = 1.0
			# Auto-recogida suave si el jugador sigue junto al muelle 3.0s sin pulsar (evita bloqueos)
			if Input.is_action_just_pressed("ui_accept") or (_bite_elapsed >= 3.0 and absf(_cursor_t - 0.5) <= _good_half()):
				_on_pull_pressed()
			if _hud_ref != null and _hud_ref.has_method("update_fishing_ui"):
				_hud_ref.update_fishing_ui(true, _cursor_t, _good_half(), _perf_half(), _hooked_golden, _on_pull_pressed)
			_update_fishing_line(true)
		FishState.REELING:
			_state_t += delta
			var rt: float = clampf(_state_t / 0.24, 0.0, 1.0)
			if _rod_node != null:
				_rod_node.rotation_degrees = Vector3(lerpf(56.0, -28.0, rt), 0.0, -8.0)
			if _bobber != null and _rod_tip != null:
				_bobber.global_position = _bite_target_pos.lerp(_rod_tip.global_position, rt) + Vector3(0.0, sin(rt * PI) * 1.1, 0.0)
			_update_fishing_line(true)
			if rt >= 1.0:
				_finish_reel()
		_:
			if _hud_ref != null and _hud_ref.has_method("update_fishing_ui"):
				_hud_ref.update_fishing_ui(false, 0.5, 0.2, 0.08, false, Callable())


func _start_fishing() -> void:
	_state = FishState.CASTING
	_is_fishing = false
	_state_t = 0.0
	_cursor_t = randf_range(0.05, 0.95)
	_cursor_dir = 1.0 if randf() < 0.5 else -1.0
	var gold_chance: float = clampf(0.14 + float(GameState.trimmer_level - 1) * 0.03, 0.14, 0.35)
	_hooked_golden = randf() < gold_chance
	_hooked_berry_idx = 0 if _hooked_golden else (1 + (randi() % maxi(1, _pond_berries.size() - 1)))
	var ang: float = randf() * TAU
	var rad: float = randf_range(0.8, POND_SAFE_R - 0.55)
	_bite_target_pos = _clamp_to_pond(POND_CENTER + Vector3(cos(ang) * rad, 0.34, sin(ang) * rad))
	if _rod_node != null:
		_rod_node.visible = true
		_rod_node.rotation_degrees = _rod_base_rot
	if _player != null:
		var pb := _player.get_node_or_null("BodyMesh") as Node3D
		if pb != null:
			var to_pond := _bite_target_pos - _player.global_position
			pb.rotation.y = atan2(to_pond.x, to_pond.z)
	_cast_from = _rod_tip.global_position if _rod_tip != null else DOCK_POS + Vector3(0.0, 1.5, 0.0)
	if _bobber != null:
		_bobber.visible = true
		_bobber.global_position = _cast_from
	if _line_mesh != null:
		_line_mesh.visible = true
	if _bite_mark != null:
		_bite_mark.visible = false
	if _bite_halo != null:
		_bite_halo.visible = false
	_play_sfx("water_cast", randf_range(0.95, 1.08))


func _enter_bite_state() -> void:
	_state = FishState.BITE
	_is_fishing = true
	_state_t = 0.0
	_bite_elapsed = 0.0
	_ripple_cd = 0.0
	_spawn_splash(_bite_target_pos, Color(1.0, 0.88, 0.24) if _hooked_golden else Color(0.65, 0.96, 1.0))
	_play_sfx("water_bite", 1.18 if _hooked_golden else 1.0)


func _stop_fishing() -> void:
	_state = FishState.IDLE
	_is_fishing = false
	_hooked_berry_idx = -1
	if _rod_node != null:
		_rod_node.visible = _player != null and _player.global_position.x < -11.4
	if _bobber != null:
		_bobber.visible = false
	if _line_mesh != null:
		_line_mesh.visible = false
	if _bite_mark != null:
		_bite_mark.visible = false
	if _bite_halo != null:
		_bite_halo.visible = false
	if _hud_ref != null and _hud_ref.has_method("update_fishing_ui"):
		_hud_ref.update_fishing_ui(false, 0.5, 0.2, 0.08, false, Callable())


func _update_fishing_line(is_taut: bool) -> void:
	if _rod_tip == null or _bobber == null or _line_mesh == null:
		return
	var bpos: Vector3 = _bobber.global_position
	if is_taut and _state == FishState.BITE:
		bpos = _bite_target_pos + Vector3(0.0, sin(_time * (18.0 if _hooked_golden else 10.0)) * 0.11 - 0.04, 0.0)
		_bobber.global_position = bpos
	var a: Vector3 = _rod_tip.global_position
	var dist: float = a.distance_to(bpos)
	if dist < 0.08:
		_line_mesh.visible = false
		return
	_line_mesh.visible = true
	var mid: Vector3 = (a + bpos) * 0.5
	_line_mesh.global_position = mid
	_line_mesh.look_at(bpos, Vector3.UP)
	_line_mesh.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	_line_mesh.scale = Vector3(1.0, dist, 1.0)


func _on_pull_pressed() -> void:
	if not _is_fishing or _player == null:
		return
	var err: float = absf(_cursor_t - 0.5)
	var base_bonus: int = maxi(0, GameState.harvest_yield_bonus + int(floor(float(GameState.trimmer_level - 1) * 0.35)))
	var qty: int = 1 + base_bonus
	var label_txt := "¡BIEN!"
	var col := Color(0.95, 0.95, 0.98)
	if err <= _perf_half():
		qty = (6 if _hooked_golden else 3) + base_bonus
		label_txt = "¡DORADA ×%d +$3.5K!" % qty if _hooked_golden else "¡PERFECTO ×%d!" % qty
		col = Color(1.0, 0.88, 0.22) if _hooked_golden else Color(0.32, 0.96, 0.56)
		_caught_streak += 1
		if _hooked_golden:
			GameState.add_money(3500)
		else:
			GameState.add_money(450 * _caught_streak)
		_play_sfx("fish_catch", 1.14 if _hooked_golden else 1.04)
	elif err <= _good_half():
		qty = (3 if _hooked_golden else 2) + base_bonus
		label_txt = "¡BUENA ×%d!" % qty
		col = Color(0.42, 0.90, 1.0)
		_play_sfx("fish_catch", 0.96)
	else:
		_caught_streak = 0
		_play_sfx("reel_tick", 0.90)

	# Entrega inmediata (garantiza que las pruebas y combos registren al instante) + animación de recogida!
	var splash_pos := _clamp_to_pond(_bite_target_pos, POND_SAFE_R - 0.35)
	_spawn_splash(splash_pos, Color(1.0, 0.86, 0.26) if _hooked_golden else Color(0.55, 0.92, 1.0))
	_spawn_ripple(splash_pos, Color(1.0, 0.86, 0.26) if _hooked_golden else Color(0.95, 0.99, 1.0), 2.8)

	var got := 0
	for bi in range(qty):
		if _player.can_pick_up("fresa"):
			GameState.spawn_item_arc(get_parent(), "fresa", splash_pos + Vector3(0.0, 0.42, 0.0), _player.global_position + Vector3(0.0, 1.25, 0.0), 0.26 + float(bi) * 0.045)
			_player.add_item("fresa")
			got += 1
	if got > 0:
		GameState.report_mission_event("harvest", got)
	_spawn_float_text(label_txt, splash_pos + Vector3(0.0, 1.75, 0.0), col)

	_reel_qty = qty
	_reel_label = label_txt
	_reel_col = col
	_is_fishing = false
	_state = FishState.REELING
	_state_t = 0.0
	if _bite_mark != null:
		_bite_mark.visible = false
	if _bite_halo != null:
		_bite_halo.visible = false
	if _hud_ref != null and _hud_ref.has_method("update_fishing_ui"):
		_hud_ref.update_fishing_ui(false, 0.5, 0.2, 0.08, false, Callable())


func _finish_reel() -> void:
	_stop_fishing()
	_recast_cd = maxf(0.24, 0.48 / maxf(1.0, GameState.harvest_speed_mult))


func _spawn_ripple(wpos: Vector3, col: Color, target_scale: float = 2.0) -> void:
	var rp := _cyl(self, 0.34, 0.02, _clamp_to_pond(Vector3(wpos.x, 0.325, wpos.z), POND_SAFE_R - 0.15), _mat(col, "", 0.25))
	rp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := rp.create_tween().set_parallel(true)
	tw.tween_property(rp, "scale", Vector3(target_scale, 0.4, target_scale), 0.48)
	tw.tween_property(rp, "position:y", 0.275, 0.48)
	tw.chain().tween_callback(rp.queue_free)


func _spawn_splash(wpos: Vector3, col: Color) -> void:
	for _i in range(8):
		var drop := _sphere(self, 0.12, wpos, _mat(col, "", 0.28))
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var off := Vector3(randf_range(-0.72, 0.72), randf_range(0.75, 1.48), randf_range(-0.72, 0.72))
		var land := _clamp_to_pond(wpos + Vector3(off.x, 0.0, off.z), POND_SAFE_R - 0.2)
		var tw := drop.create_tween()
		tw.tween_property(drop, "position", _clamp_to_pond(wpos + off * 0.5, POND_SAFE_R - 0.2) + Vector3(0.0, off.y, 0.0), 0.18)
		tw.tween_property(drop, "position", land, 0.22)
		tw.tween_callback(drop.queue_free)


# --- API compatible con helper.gd y main.gd ---

func get_nearest_ripe_plant_index(_from_pos: Vector3, _max_dist: float = 999.0) -> int:
	return 0


func get_plant_position(_idx: int) -> Vector3:
	return DOCK_POS


func harvest_plant_for_worker(_idx: int) -> bool:
	_spawn_splash(_clamp_to_pond(POND_CENTER + Vector3(2.2, 0.3, 0.0)), Color(0.55, 0.92, 1.0))
	_spawn_ripple(_clamp_to_pond(POND_CENTER + Vector3(2.2, 0.3, 0.0)), Color(0.95, 0.99, 1.0), 1.8)
	return true


func _mat(col: Color, tex_file: String, rough: float) -> StandardMaterial3D:
	var key := "%s|%s|%.2f" % [col.to_html(), tex_file, rough]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough
	if tex_file != "":
		m.albedo_texture = TextureLoader.from_file("res://assets/textures/" + tex_file)
		m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3(0.4, 0.4, 0.4)
	_mat_cache[key] = m
	return m


func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; bm.material = mat; mi.mesh = bm; mi.position = pos; parent.add_child(mi); return mi


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, r2: float = -1.0) -> MeshInstance3D:
	var top_r: float = r if r2 < 0.0 else r2
	var key := "C|%.3f|%.3f|%.3f|%d" % [top_r, r, h, mat.get_instance_id()]
	var cm := _mesh_cache.get(key) as CylinderMesh
	if cm == null:
		cm = CylinderMesh.new(); cm.top_radius = top_r; cm.bottom_radius = r; cm.height = h; cm.radial_segments = 14; cm.material = mat
		_mesh_cache[key] = cm
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.position = pos; parent.add_child(mi); return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var key := "S|%.3f|%d" % [r, mat.get_instance_id()]
	var sm := _mesh_cache.get(key) as SphereMesh
	if sm == null:
		sm = SphereMesh.new(); sm.radius = r; sm.height = r * 2.0; sm.radial_segments = 10; sm.rings = 6; sm.material = mat
		_mesh_cache[key] = sm
	var mi := MeshInstance3D.new(); mi.mesh = sm; mi.position = pos; parent.add_child(mi); return mi


func _play_sfx(tone: String, pitch: float = 1.0) -> void:
	if _sfx != null:
		_sfx.stream = SoundFX.get_tone(tone)
		_sfx.pitch_scale = pitch
		_sfx.play()


func _spawn_float_text(txt: String, wpos: Vector3, col: Color) -> void:
	var lbl := Label3D.new(); lbl.font = BrandStyle.font_black()
	lbl.text = txt; lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; lbl.no_depth_test = true
	lbl.font_size = 40; lbl.outline_size = 11; lbl.modulate = col; lbl.outline_modulate = Color(0.24, 0.06, 0.14)
	get_parent().add_child(lbl); lbl.global_position = wpos
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", wpos.y + 1.0, 0.80)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.80)
	tw.chain().tween_callback(lbl.queue_free)
