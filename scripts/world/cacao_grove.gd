extends Node3D
## Hacienda Imperial del Cacao (Chocolatería Real — donuts_3):
##  1) PLANTA GIGANTE DE CACAO animada con brazos que lanzan frutos en arco parabólico.
##  2) Círculo de aterrizaje en el suelo que se encoge progresivamente hasta el centro.
##  3) El jugador atrapa el cacao con su canasta frontal orientada hacia el fruto.
##  4) Barcaza imperial en el muelle (+25% bono), río de chocolate con cascada y mejoras de planta.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")
const ZONE_MAX_X := -12.2
const RIVER_X := -16.0
const DOCK_LOAD_POS := Vector3(-19.5, 0.0, 2.8)
const BARGE_DOCK_Z := 2.8
const BARGE_DROP_Z := -7.0
const TOTEM_POS := Vector3(-31.6, 0.0, -3.2)
const GIANT_PLANT_POS := Vector3(-26.8, 0.42, -7.8)
const UPGRADE_PAD_POS := Vector3(-23.6, 0.0, 4.8)

# Zona abierta de captura frente a la planta gigante (plana, sin árboles ni estorbos).
const ARENA_MIN_X := -30.2
const ARENA_MAX_X := -22.2
const ARENA_MIN_Z := -3.2
const ARENA_MAX_Z := 3.4
const CATCH_RADIUS := 1.38
const MAX_ACTIVE_PODS := 2
const MAX_FEVER_PODS := 3

# Arbustos auxiliares flanqueando la terraza para empleados COSECHADOR (no estorban la arena).
const HELPER_SPOTS := [
	Vector3(-21.8, 0.0, -4.4),
	Vector3(-31.8, 0.0, -4.4),
]

enum BargeState { AT_DOCK, SAILING_OUT, UNLOADING, RETURNING }
enum ThrowPhase { IDLE, WINDUP, LAUNCH, RECOVER }

var _player: CharacterBody3D = null
var _helper_bushes: Array[Dictionary] = []
var _fever_rings: Array[MeshInstance3D] = []
var _totem_gem: MeshInstance3D = null
var _river_mat: ShaderMaterial = null
var _fall_mat: ShaderMaterial = null
var _barge: Node3D = null
var _barge_cargo_node: Node3D = null
var _barge_lbl: Label3D = null
var _barge_state: int = BargeState.AT_DOCK
var _barge_cargo: int = 0
var _dock_stock := 0
var _pending_roast := 0
var _dock_label: Label3D
var _barge_max: int = 12
var _barge_wait_t: float = 0.0
var _barge_load_cd: float = 0.0
var _barge_z: float = BARGE_DOCK_Z

# Planta gigante animada de cacao
var _plant_root: Node3D = null
var _plant_body: Node3D = null
var _plant_crown: Node3D = null
var _plant_arm_l: Node3D = null
var _plant_arm_r: Node3D = null
var _plant_hand_pod_l: Node3D = null
var _plant_hand_pod_r: Node3D = null
var _plant_hanging_pods: Array[Node3D] = []
var _plant_status_lbl: Label3D = null
var _plant_throw_phase: int = ThrowPhase.IDLE
var _plant_phase_t: float = 0.0
var _plant_throw_arm: int = 0
var _pending_throw_target := Vector3.ZERO
var _pending_throw_golden: bool = false
var _throw_cd: float = 1.25
var _flying_pods: Array[Dictionary] = []
var _missed_pods: Array[Dictionary] = []

var _upgrade_pad: Area3D = null
var _upgrade_plate_mat: StandardMaterial3D = null
var _upgrade_title_lbl: Label3D = null
var _upgrade_price_lbl: Label3D = null
var _upgrade_player_inside: Node3D = null
var _upgrade_pay_cd: float = 0.0
var _upgrade_stand_t: float = 0.0
var _streak: int = 0
var _fever_charge: int = 0
var _fever_left: float = 0.0
var _caught_total: int = 0
var _missed_total: int = 0
var _time: float = 0.0
var _mat_cache: Dictionary = {}


func setup(player_ref: CharacterBody3D) -> void:
	_player = player_ref
	_build_terraces_and_river()
	_build_barge_and_dock()
	_build_central_totem()
	_build_arena_markers()
	_build_giant_cacao_plant()
	_build_helper_bushes()
	_build_upgrade_pad()
	_apply_visual_tier()
	if not GameState.trimmer_upgraded.is_connected(_on_upgraded):
		GameState.trimmer_upgraded.connect(_on_upgraded)
	if not GameState.money_changed.is_connected(_on_money_changed):
		GameState.money_changed.connect(_on_money_changed)
	_refresh_upgrade_pad()


func _make_chocolate_river_shader(is_waterfall: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
uniform float u_time = 0.0;
uniform float u_gold = 0.0;
void fragment() {
	vec2 uv = UV;
	float flow = %s;
	float s1 = sin(uv.x * 16.0 + sin(flow * 5.0) * 1.2);
	float s2 = cos(flow * 10.0 - uv.x * 9.0);
	float ribbon = smoothstep(0.35, 0.92, s1 * 0.55 + s2 * 0.45);
	float bank = smoothstep(0.38, 0.50, abs(uv.x - 0.5));
	float crest = smoothstep(0.84, 0.99, s1 * 0.5 + s2 * 0.5);
	vec3 dark_ch = vec3(0.055, 0.015, 0.005);
	vec3 milk_ch = vec3(0.195, 0.068, 0.020);
	vec3 cream_sw = vec3(0.54, 0.31, 0.14);
	vec3 gold_ch = vec3(0.88, 0.56, 0.08);
	vec3 base = mix(dark_ch, milk_ch, ribbon);
	base = mix(base, gold_ch, u_gold * (0.45 + 0.35 * ribbon));
	base = mix(base, cream_sw, bank * 0.36 + crest * 0.48);
	ALBEDO = base;
	ROUGHNESS = 0.22;
	METALLIC = 0.04;
	SPECULAR = 0.65;
}
""" % ("uv.y - u_time * 0.85" if is_waterfall else "uv.y * 4.5 - u_time * 0.36")
	var sm := ShaderMaterial.new()
	sm.shader = sh
	return sm


func _build_terraces_and_river() -> void:
	var grass_low := _mat(Color(0.28, 0.56, 0.28), "tex_grass_soft.png", 0.90)
	var grass_hi := _mat(Color(0.34, 0.64, 0.32), "tex_grass_soft.png", 0.88)
	var stone := _mat(Color(0.84, 0.78, 0.68), "tex_concrete.png", 0.86)
	var navy := _mat(Color(0.14, 0.24, 0.50), "", 0.58)
	var gold := _mat(Color(0.95, 0.76, 0.22), "", 0.30, 0.62)

	# Terraza inferior amplia (arena limpia de captura frente a la planta gigante).
	_box(self, Vector3(16.0, 0.08, 20.6), Vector3(-26.3, -0.02, -3.4), grass_low).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Terraza norte elevada donde reina la Planta Gigante de Cacao.
	_box(self, Vector3(15.2, 0.42, 7.2), Vector3(-26.0, 0.21, -9.4), grass_hi).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(self, Vector3(15.3, 0.10, 0.32), Vector3(-26.0, 0.40, -5.85), gold).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := _box(self, Vector3(3.4, 0.16, 2.2), Vector3(-26.8, 0.21, -5.0), stone)
	ramp.rotation_degrees = Vector3(12.0, 0.0, 0.0)
	ramp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Senderos limpios que llegan hasta el borde de la arena (sin cortar el césped central).
	_box(self, Vector3(3.0, 0.04, 1.4), Vector3(-20.4, 0.03, -2.0), stone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(self, Vector3(2.8, 0.04, 1.4), Vector3(-20.8, 0.03, 2.8), stone).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Balaustrada perimetral azul y oro.
	var fences := [
		[Vector3(-26.3, 0.56, -13.5), Vector3(16.0, 1.12, 0.30), true],
		[Vector3(-34.2, 0.56, -3.4), Vector3(0.30, 1.12, 20.6), false],
		[Vector3(-26.3, 0.56, 6.7), Vector3(16.0, 1.12, 0.30), true],
	]
	for seg in fences:
		var cpos: Vector3 = seg[0]
		var csize: Vector3 = seg[1]
		var is_x: bool = seg[2]
		_box(self, Vector3(csize.x, 0.72, csize.z), Vector3(cpos.x, 0.36, cpos.z), navy)
		_box(self, Vector3(csize.x, 0.14, csize.z + 0.08) if is_x else Vector3(csize.x + 0.08, 0.14, csize.z), Vector3(cpos.x, 0.78, cpos.z), gold)
		var fbody := StaticBody3D.new()
		fbody.position = cpos
		var fcol := CollisionShape3D.new()
		var fsh := BoxShape3D.new()
		fsh.size = csize
		fcol.shape = fsh
		fbody.add_child(fcol)
		add_child(fbody)

	# Río de chocolate fundido animado y cascada norte.
	_river_mat = _make_chocolate_river_shader(false)
	var river := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(4.1, 0.06, 22.8)
	rm.material = _river_mat
	river.mesh = rm
	river.position = Vector3(RIVER_X, 0.05, -2.2)
	river.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)

	_fall_mat = _make_chocolate_river_shader(true)
	var fall := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(3.6, 2.75, 0.20)
	fm.material = _fall_mat
	fall.mesh = fm
	fall.position = Vector3(RIVER_X, 1.38, -12.95)
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fall)
	var foam_mat := _mat(Color(0.92, 0.80, 0.64), "", 0.65)
	for fx in [-17.1, -16.3, -15.6, -14.9]:
		var foam := _sphere(self, 0.42, Vector3(fx, 0.10, -12.70), foam_mat)
		foam.scale = Vector3(1.2, 0.42, 0.9)
		foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for rseg in [[Vector3(RIVER_X, 0.6, -8.9), Vector3(4.2, 1.4, 9.6)], [Vector3(RIVER_X, 0.6, 4.6), Vector3(4.2, 1.4, 9.2)]]:
		var rb := StaticBody3D.new()
		rb.position = rseg[0]
		var rc := CollisionShape3D.new()
		var rsh := BoxShape3D.new()
		rsh.size = rseg[1]
		rc.shape = rsh
		rb.add_child(rc)
		add_child(rb)


func _build_arena_markers() -> void:
	var arena_cx: float = (ARENA_MIN_X + ARENA_MAX_X) * 0.5
	var arena_cz: float = (ARENA_MIN_Z + ARENA_MAX_Z) * 0.5
	var lawn := _mat(Color(0.36, 0.70, 0.34), "tex_grass_soft.png", 0.88)
	var border_gold := _mat(Color(0.96, 0.78, 0.24), "", 0.35, 0.45)
	_box(self, Vector3(8.8, 0.04, 7.2), Vector3(arena_cx, 0.025, arena_cz), lawn).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Esquinas doradas suaves delimitando el área donde aterrizan las frutas.
	for sx in [ARENA_MIN_X - 0.3, ARENA_MAX_X + 0.3]:
		for sz in [ARENA_MIN_Z - 0.25, ARENA_MAX_Z + 0.25]:
			var post := _cyl(self, 0.14, 0.16, Vector3(sx, 0.08, sz), border_gold)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sign_lbl := Label3D.new()
	sign_lbl.font = BrandStyle.font_black()
	sign_lbl.text = "¡ATRAPA EL CACAO!"
	sign_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	sign_lbl.position = Vector3(arena_cx, 0.12, ARENA_MAX_Z + 1.05)
	sign_lbl.font_size = 34
	sign_lbl.pixel_size = 0.0072
	sign_lbl.outline_size = 11
	sign_lbl.modulate = Color(1.0, 0.92, 0.40)
	sign_lbl.outline_modulate = Color(0.12, 0.16, 0.30)
	add_child(sign_lbl)


func _build_giant_cacao_plant() -> void:
	_plant_root = Node3D.new()
	_plant_root.name = "GiantCacaoPlant"
	_plant_root.position = GIANT_PLANT_POS
	add_child(_plant_root)

	var gold := _mat(Color(0.96, 0.78, 0.22), "", 0.28, 0.65)
	var stone := _mat(Color(0.84, 0.78, 0.68), "tex_concrete.png", 0.80)
	var trunk_mat := _mat(Color(0.46, 0.26, 0.14), "tex_wood.png", 0.84)
	var bark_lite := _mat(Color(0.60, 0.38, 0.20), "", 0.78)
	var leaf_dark := _mat(Color(0.15, 0.50, 0.22), "", 0.78)
	var leaf_mid := _mat(Color(0.24, 0.68, 0.28), "", 0.74)
	var leaf_bright := _mat(Color(0.40, 0.82, 0.34), "", 0.70)
	var eye_white := _mat(Color(0.98, 0.98, 0.96), "", 0.40)
	var eye_dark := _mat(Color(0.10, 0.12, 0.16), "", 0.30)
	var pod_amber := _mat(Color(0.82, 0.38, 0.12), "", 0.48)
	var pod_gold := _mat(Color(1.0, 0.78, 0.18), "", 0.32, 0.38)
	var pod_crimson := _mat(Color(0.76, 0.22, 0.14), "", 0.50)

	# Pedestal real circular
	_cyl(_plant_root, 2.10, 0.28, Vector3(0.0, 0.14, 0.0), stone, 1.92)
	var trim := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 1.92
	tm.outer_radius = 2.12
	tm.rings = 24
	tm.ring_segments = 8
	tm.material = gold
	trim.mesh = tm
	trim.position = Vector3(0.0, 0.28, 0.0)
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plant_root.add_child(trim)

	# Colisión sólida del tronco gigante para que jugador/empleados rodeen el macetero.
	var pbody := StaticBody3D.new()
	pbody.position = Vector3(0.0, 1.2, 0.0)
	var pcol := CollisionShape3D.new()
	var psh := CylinderShape3D.new()
	psh.radius = 1.45
	psh.height = 2.4
	pcol.shape = psh
	pbody.add_child(pcol)
	_plant_root.add_child(pbody)

	# Cuerpo animado principal (squash & stretch al lanzar)
	_plant_body = Node3D.new()
	_plant_body.name = "PlantBody"
	_plant_body.position = Vector3(0.0, 0.24, 0.0)
	_plant_root.add_child(_plant_body)

	# Raíces escultóricas en 4 ángulos
	for ri in range(4):
		var ang: float = float(ri) * (PI * 0.5) + PI * 0.25
		var root_m := _box(_plant_body, Vector3(0.55, 0.44, 0.95), Vector3(cos(ang) * 1.05, 0.22, sin(ang) * 1.05), trunk_mat)
		root_m.rotation.y = -ang + PI * 0.5
		root_m.rotation.x = 0.32

	# Tronco bulboso low-poly y faja dorada
	_cyl(_plant_body, 1.15, 1.30, Vector3(0.0, 0.65, 0.0), trunk_mat, 0.92)
	_cyl(_plant_body, 0.94, 1.55, Vector3(0.0, 2.00, 0.0), bark_lite, 0.72)
	var belt := MeshInstance3D.new()
	var bt := TorusMesh.new()
	bt.inner_radius = 0.92
	bt.outer_radius = 1.04
	bt.rings = 20
	bt.ring_segments = 8
	bt.material = gold
	belt.mesh = bt
	belt.position = Vector3(0.0, 0.88, 0.0)
	_plant_body.add_child(belt)

	# Rostro simpático y expresivo mirando hacia el sur (+Z)
	for sx in [-0.34, 0.34]:
		_sphere(_plant_body, 0.20, Vector3(sx, 1.72, 0.80), eye_white)
		_sphere(_plant_body, 0.11, Vector3(sx, 1.72, 0.95), eye_dark)
		var brow := _box(_plant_body, Vector3(0.30, 0.075, 0.08), Vector3(sx, 2.02, 0.84), leaf_dark)
		brow.rotation.z = -0.18 if sx < 0.0 else 0.18
	var smile := MeshInstance3D.new()
	var sm := TorusMesh.new()
	sm.inner_radius = 0.20
	sm.outer_radius = 0.26
	sm.rings = 14
	sm.ring_segments = 6
	sm.material = eye_dark
	smile.mesh = sm
	smile.position = Vector3(0.0, 1.40, 0.86)
	smile.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	smile.scale = Vector3(1.1, 0.45, 0.55)
	_plant_body.add_child(smile)

	# Corona frondosa elevada con 8 hojas puntiagudas de cacao (sin tapar el rostro).
	_plant_crown = Node3D.new()
	_plant_crown.name = "PlantCrown"
	_plant_crown.position = Vector3(0.0, 3.05, 0.0)
	_plant_body.add_child(_plant_crown)
	_sphere(_plant_crown, 1.48, Vector3(0.0, 0.52, 0.0), leaf_dark).scale = Vector3(1.18, 0.72, 1.18)
	_sphere(_plant_crown, 1.02, Vector3(0.0, 1.10, -0.08), leaf_mid).scale = Vector3(1.08, 0.78, 1.08)
	for li in range(8):
		var la: float = float(li) * (TAU / 8.0)
		var frond_piv := Node3D.new()
		frond_piv.position = Vector3(cos(la) * 1.15, 0.48 + float(li % 2) * 0.24, sin(la) * 1.15)
		frond_piv.rotation.y = -la + PI * 0.5
		_plant_crown.add_child(frond_piv)
		var leaf := _sphere(frond_piv, 0.52, Vector3(0.0, 0.05, 0.55), leaf_bright if li % 2 == 0 else leaf_mid)
		leaf.scale = Vector3(0.68, 0.22, 1.85)
		leaf.rotation.x = 0.34

	# Frutos visibles colgando bajo la copa alrededor de los hombros
	_plant_hanging_pods.clear()
	var hang_offsets := [
		[Vector3(-0.98, -0.34, 0.88), pod_amber],
		[Vector3(0.98, -0.30, 0.86), pod_gold],
		[Vector3(-1.38, -0.22, 0.05), pod_crimson],
		[Vector3(1.38, -0.24, 0.10), pod_amber],
		[Vector3(0.0, -0.38, 1.18), pod_gold],
		[Vector3(-0.48, -0.22, -1.12), pod_crimson],
	]
	for ho in hang_offsets:
		var hp := _make_cacao_pod_mesh(0.32, ho[1])
		hp.position = ho[0]
		hp.rotation_degrees = Vector3(8.0, 0.0, 12.0 if (ho[0] as Vector3).x < 0.0 else -12.0)
		_plant_crown.add_child(hp)
		_plant_hanging_pods.append(hp)

	# Brazos articulados animados para lanzar cacao hacia arriba
	_plant_arm_l = _build_throw_arm(-1.0, leaf_dark, leaf_bright, pod_amber)
	_plant_arm_l.position = Vector3(-1.05, 2.02, 0.18)
	_plant_body.add_child(_plant_arm_l)
	_plant_hand_pod_l = _plant_arm_l.get_node_or_null("HandPod") as Node3D

	_plant_arm_r = _build_throw_arm(1.0, leaf_dark, leaf_bright, pod_gold)
	_plant_arm_r.position = Vector3(1.05, 2.02, 0.18)
	_plant_body.add_child(_plant_arm_r)
	_plant_hand_pod_r = _plant_arm_r.get_node_or_null("HandPod") as Node3D

	_plant_status_lbl = Label3D.new()
	_plant_status_lbl.font = BrandStyle.font_black()
	_plant_status_lbl.text = "PLANTA DEL CACAO"
	_plant_status_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_plant_status_lbl.position = Vector3(0.0, 5.15, 0.0)
	_plant_status_lbl.font_size = 30
	_plant_status_lbl.pixel_size = 0.0062
	_plant_status_lbl.outline_size = 11
	_plant_status_lbl.modulate = Color(1.0, 0.92, 0.36)
	_plant_status_lbl.outline_modulate = Color(0.12, 0.14, 0.28)
	_plant_root.add_child(_plant_status_lbl)


func _build_throw_arm(side: float, stem_mat: Material, leaf_mat: Material, pod_mat: Material) -> Node3D:
	var arm := Node3D.new()
	arm.name = "ThrowArm_L" if side < 0.0 else "ThrowArm_R"
	var upper := _cyl(arm, 0.24, 1.35, Vector3(side * 0.58, 0.0, 0.20), stem_mat, 0.18)
	upper.rotation_degrees = Vector3(0.0, -18.0 * side, 90.0 * side)
	var forearm := _cyl(arm, 0.18, 1.15, Vector3(side * 1.18, 0.24, 0.62), leaf_mat, 0.15)
	forearm.rotation_degrees = Vector3(-52.0, 0.0, 14.0 * side)
	# Mano en forma de hoja ahuecada
	var cup := _sphere(arm, 0.34, Vector3(side * 1.24, 0.52, 0.98), leaf_mat)
	cup.scale = Vector3(1.15, 0.45, 1.15)
	var hand_pod := _make_cacao_pod_mesh(0.32, pod_mat)
	hand_pod.name = "HandPod"
	hand_pod.position = Vector3(side * 1.24, 0.78, 0.98)
	hand_pod.visible = false
	arm.add_child(hand_pod)
	return arm


func _make_cacao_pod_mesh(base_r: float, pod_mat: Material) -> Node3D:
	var root := Node3D.new()
	var body := _sphere(root, base_r * 0.76, Vector3.ZERO, pod_mat)
	body.scale = Vector3(0.84, 1.38, 0.84)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ridge := _mat(Color(0.98, 0.76, 0.24), "", 0.40, 0.25)
	for ax in [-0.28, 0.28]:
		var rb := _sphere(root, base_r * 0.32, Vector3(ax * base_r, 0.0, base_r * 0.30), ridge)
		rb.scale = Vector3(0.55, 1.55, 0.55)
		rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stem := _cyl(root, base_r * 0.14, base_r * 0.42, Vector3(0.0, base_r * 1.15, 0.0), _mat(Color(0.24, 0.58, 0.22), "", 0.82))
	stem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


func _build_helper_bushes() -> void:
	_helper_bushes.clear()
	var leaf := _mat(Color(0.20, 0.58, 0.26), "", 0.82)
	var pod_m := _mat(Color(0.82, 0.38, 0.12), "", 0.52)
	for i in range(HELPER_SPOTS.size()):
		var pos: Vector3 = HELPER_SPOTS[i]
		var bush := Node3D.new()
		bush.name = "HelperCacaoBush_%d" % i
		bush.position = pos
		add_child(bush)
		_sphere(bush, 0.72, Vector3(0.0, 0.52, 0.0), leaf).scale = Vector3(1.15, 0.82, 1.15)
		var pods := Node3D.new()
		bush.add_child(pods)
		for px in [-0.30, 0.30]:
			var hp := _make_cacao_pod_mesh(0.20, pod_m)
			hp.position = Vector3(px, 0.74, 0.34)
			pods.add_child(hp)
		_helper_bushes.append({"node": bush, "pods": pods, "pos": pos, "ready": true, "cd": 0.0})


func _build_barge_and_dock() -> void:
	var wood := _mat(Color(0.52, 0.30, 0.14), "tex_wood.png", 0.78)
	var wood_dk := _mat(Color(0.36, 0.20, 0.09), "tex_wood.png", 0.84)
	var gold := _mat(Color(0.96, 0.78, 0.22), "", 0.28, 0.68)
	var navy := _mat(Color(0.14, 0.25, 0.52), "", 0.55)

	_box(self, Vector3(2.8, 0.22, 2.8), DOCK_LOAD_POS + Vector3(0.0, 0.08, 0.0), wood)
	for plank_i in range(5):
		_box(self, Vector3(2.78, 0.03, 0.42), DOCK_LOAD_POS + Vector3(0.0, 0.20, -1.04 + float(plank_i) * 0.52), wood_dk).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dock_ring := MeshInstance3D.new()
	var drm := TorusMesh.new()
	drm.inner_radius = 0.85
	drm.outer_radius = 0.96
	drm.rings = 20
	drm.ring_segments = 8
	drm.material = gold
	dock_ring.mesh = drm
	dock_ring.position = DOCK_LOAD_POS + Vector3(0.0, 0.23, 0.0)
	dock_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dock_ring)
	for pz in [1.55, 4.05]:
		_cyl(self, 0.13, 0.88, Vector3(-18.15, 0.44, pz), wood_dk)
		_sphere(self, 0.15, Vector3(-18.15, 0.90, pz), gold)
	var dlbl := Label3D.new()
	_dock_label = dlbl
	dlbl.font = BrandStyle.font_black()
	dlbl.text = "CARGAR BARCA"
	dlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	dlbl.position = DOCK_LOAD_POS + Vector3(0.0, 1.75, 0.0)
	dlbl.font_size = 26
	dlbl.pixel_size = 0.0056
	dlbl.outline_size = 10
	dlbl.modulate = Color(1.0, 0.92, 0.38)
	dlbl.outline_modulate = Color(0.14, 0.08, 0.04)
	add_child(dlbl)

	_box(self, Vector3(1.6, 0.9, 1.6), Vector3(-13.2, 0.45, BARGE_DROP_Z), navy)
	_box(self, Vector3(1.8, 0.14, 1.8), Vector3(-13.2, 0.96, BARGE_DROP_Z), gold)

	_barge = Node3D.new()
	_barge.name = "ImperialBarge"
	_barge.position = Vector3(RIVER_X, 0.10, BARGE_DOCK_Z)
	add_child(_barge)
	_box(_barge, Vector3(1.78, 0.30, 2.95), Vector3(0.0, 0.15, 0.0), wood)
	_box(_barge, Vector3(1.92, 0.07, 3.08), Vector3(0.0, 0.32, 0.0), gold)
	_cyl(_barge, 0.70, 0.30, Vector3(0.0, 0.15, -1.52), wood)
	_cyl(_barge, 0.70, 0.30, Vector3(0.0, 0.15, 1.52), wood)
	for sx in [-0.70, 0.70]:
		_cyl(_barge, 0.045, 0.56, Vector3(sx, 0.56, 0.92), gold)
	_box(_barge, Vector3(1.62, 0.09, 1.08), Vector3(0.0, 0.86, 0.92), navy)
	_box(_barge, Vector3(1.70, 0.04, 1.14), Vector3(0.0, 0.91, 0.92), gold)
	_barge_cargo_node = Node3D.new()
	_barge_cargo_node.position = Vector3(0.0, 0.42, -0.35)
	_barge.add_child(_barge_cargo_node)
	_barge_lbl = Label3D.new()
	_barge_lbl.font = BrandStyle.font_black()
	_barge_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_barge_lbl.position = Vector3(0.0, 1.65, 0.0)
	_barge_lbl.font_size = 24
	_barge_lbl.pixel_size = 0.0052
	_barge_lbl.outline_size = 9
	_barge_lbl.modulate = Color(1.0, 0.94, 0.42)
	_barge_lbl.outline_modulate = Color(0.14, 0.08, 0.02)
	_barge.add_child(_barge_lbl)
	_refresh_barge_cargo()


func cargo_state() -> Dictionary:
	# Al volver, lo que aún navegaba sale de nuevo del muelle, sin pagar dos veces.
	return {"dock":_dock_stock + _barge_cargo, "arrival":_pending_roast}


func restore_cargo(data: Dictionary) -> void:
	_dock_stock = maxi(0,int(data.get("dock",0)))
	_pending_roast = maxi(0,int(data.get("arrival",0)))
	_barge_cargo = 0
	_refresh_barge_cargo()


func _refresh_barge_cargo() -> void:
	if _dock_label:
		_dock_label.text = "MUELLE ×%d" % _dock_stock if _dock_stock else "CARGAR BARCA"
	if _barge_cargo_node == null:
		return
	for ch in _barge_cargo_node.get_children():
		ch.queue_free()
	for i in range(mini(_barge_cargo, 10)):
		var pod: Node3D = GameState.create_item_visual("cacao", Vector3(0.42, 0.42, 0.42), 0.48)
		pod.position = Vector3(float((i % 3) - 1) * 0.34, float(floori(float(i) / 3.0)) * 0.16, float((i % 2) - 0.5) * 0.24)
		_barge_cargo_node.add_child(pod)
	if _barge_lbl != null:
		if _barge_state == BargeState.AT_DOCK:
			_barge_lbl.text = "BARCA %d/%d" % [_barge_cargo, _barge_max]
		elif _barge_state == BargeState.SAILING_OUT:
			_barge_lbl.text = "RUMBO AL TOSTADOR"
		elif _barge_state == BargeState.UNLOADING:
			_barge_lbl.text = "¡DESCARGANDO!"
		else:
			_barge_lbl.text = "REGRESANDO..."


func _build_central_totem() -> void:
	var totem := Node3D.new()
	totem.name = "FeverTotem"
	totem.position = TOTEM_POS
	add_child(totem)
	var navy := _mat(Color(0.14, 0.22, 0.48), "", 0.52)
	var gold := _mat(Color(0.98, 0.78, 0.20), "", 0.28, 0.65)
	_cyl(totem, 0.68, 0.26, Vector3(0.0, 0.13, 0.0), gold)
	_cyl(totem, 0.34, 2.0, Vector3(0.0, 1.12, 0.0), navy, 0.24)
	_fever_rings.clear()
	for ri in range(5):
		var rm := StandardMaterial3D.new()
		rm.albedo_color = Color(0.28, 0.28, 0.38)
		rm.roughness = 0.42
		var ring := _cyl(totem, 0.46 - float(ri) * 0.025, 0.14, Vector3(0.0, 0.48 + float(ri) * 0.32, 0.0), rm)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fever_rings.append(ring)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.98, 0.76, 0.16)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.66, 0.10)
	gm.emission_energy_multiplier = 0.5
	_totem_gem = _sphere(totem, 0.34, Vector3(0.0, 2.48, 0.0), gm)
	_totem_gem.scale = Vector3(0.85, 1.25, 0.85)
	_totem_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_upgrade_pad() -> void:
	_upgrade_pad = Area3D.new()
	_upgrade_pad.name = "PlantUpgradePad"
	_upgrade_pad.position = UPGRADE_PAD_POS
	add_child(_upgrade_pad)
	var col := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.2, 1.5, 2.2)
	col.shape = sh
	col.position = Vector3(0.0, 0.75, 0.0)
	_upgrade_pad.add_child(col)
	_upgrade_plate_mat = _mat(Color(0.92, 0.70, 0.16), "", 0.55)
	_box(_upgrade_pad, Vector3(2.15, 0.06, 2.15), Vector3(0.0, 0.09, 0.0), _upgrade_plate_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box(_upgrade_pad, Vector3(2.32, 0.04, 2.32), Vector3(0.0, 0.075, 0.0), _mat(Color(0.98, 0.94, 0.84), "", 0.82)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upgrade_title_lbl = Label3D.new()
	_upgrade_title_lbl.font = BrandStyle.font_black()
	_upgrade_title_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_upgrade_title_lbl.position = Vector3(-0.08, 0.22, -0.08)
	_upgrade_title_lbl.font_size = 30
	_upgrade_title_lbl.pixel_size = 0.0070
	_upgrade_title_lbl.outline_size = 11
	_upgrade_title_lbl.modulate = Color.WHITE
	_upgrade_title_lbl.outline_modulate = Color(0.10, 0.14, 0.28)
	_upgrade_pad.add_child(_upgrade_title_lbl)
	_upgrade_price_lbl = Label3D.new()
	_upgrade_price_lbl.font = BrandStyle.font_black()
	_upgrade_price_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	_upgrade_price_lbl.position = Vector3(0.32, 0.22, 0.32)
	_upgrade_price_lbl.font_size = 44
	_upgrade_price_lbl.pixel_size = 0.0070
	_upgrade_price_lbl.outline_size = 12
	_upgrade_price_lbl.modulate = Color(1.0, 0.92, 0.38)
	_upgrade_price_lbl.outline_modulate = Color(0.10, 0.14, 0.28)
	_upgrade_pad.add_child(_upgrade_price_lbl)
	_upgrade_pad.body_entered.connect(func(b: Node3D) -> void:
		if b.is_in_group("player"):
			_upgrade_player_inside = b
			_upgrade_pay_cd = 0.0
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
		_upgrade_pad.visible = false
		_upgrade_pad.monitoring = false
		return
	_upgrade_pad.visible = true
	_upgrade_pad.monitoring = true
	var p: int = GameState.get_trimmer_upgrade_price()
	_upgrade_title_lbl.text = "PLANTA NV.%d" % (lvl + 1)
	_upgrade_price_lbl.text = "$" + GameState.format_money(p)
	_upgrade_plate_mat.albedo_color = Color(0.18, 0.56, 0.92) if GameState.money >= p else Color(0.36, 0.36, 0.40)


func _on_money_changed(_v: int) -> void:
	_refresh_upgrade_pad()


func _on_upgraded(new_lvl: int) -> void:
	_refresh_upgrade_pad()
	_apply_visual_tier()
	if _plant_body != null:
		var tw := _plant_body.create_tween()
		tw.tween_property(_plant_body, "scale", Vector3(1.16, 0.88, 1.16), 0.14)
		tw.tween_property(_plant_body, "scale", Vector3.ONE, 0.24).set_trans(Tween.TRANS_BACK)
	SoundFX.play_one_shot(self, "upgrade", 1.0 + float(new_lvl) * 0.04, -2.0)
	_spawn_float_text("¡PLANTA NV.%d!" % new_lvl, GIANT_PLANT_POS + Vector3(0.0, 5.2, 0.0), Color(1.0, 0.88, 0.26))


func _apply_visual_tier() -> void:
	var lvl: int = GameState.trimmer_level
	_barge_max = 12 + (lvl - 1) * 3
	if _plant_root != null:
		var sc: float = 1.0 + clampf(float(lvl - 1) * 0.025, 0.0, 0.175)
		_plant_root.scale = Vector3(sc, sc, sc)
	var old_b := get_node_or_null("GroveTierDecor")
	if old_b != null:
		remove_child(old_b)
		old_b.queue_free()
	if lvl < 2:
		return
	var grp := Node3D.new()
	grp.name = "GroveTierDecor"
	add_child(grp)
	var gold := _mat(Color(0.98, 0.80, 0.22), "", 0.28, 0.65)
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.64, 0.16)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.52, 0.10)
	fire.emission_energy_multiplier = 0.85
	var spots := [Vector3(-23.2, 0.42, -7.8), Vector3(-30.4, 0.42, -7.8), Vector3(-21.2, 0.0, 4.4), Vector3(-32.2, 0.0, 5.2)]
	for bi in range(clampi(lvl, 0, spots.size())):
		var bp: Vector3 = spots[bi]
		_cyl(grp, 0.34, 0.75, bp + Vector3(0.0, 0.38, 0.0), gold)
		_sphere(grp, 0.22, bp + Vector3(0.0, 0.92, 0.0), fire)


func _throw_interval() -> float:
	if _fever_left > 0.0:
		return 0.98
	var lvl_f: float = float(GameState.trimmer_level - 1)
	var spd_m: float = maxf(1.0, GameState.harvest_speed_mult)
	return maxf(1.42, (2.35 - lvl_f * 0.10) / sqrt(spd_m))


func _flight_time() -> float:
	if _fever_left > 0.0:
		return 1.38
	var lvl_f: float = float(GameState.trimmer_level - 1)
	return clampf(1.88 - lvl_f * 0.06, 1.40, 1.88)


func _golden_chance() -> float:
	if _fever_left > 0.0:
		return 0.55
	return clampf(0.12 + float(GameState.trimmer_level - 1) * 0.035, 0.12, 0.36)


func _pick_landing_spot() -> Vector3:
	var fallback := Vector3(randf_range(ARENA_MIN_X, ARENA_MAX_X), 0.0, randf_range(ARENA_MIN_Z, ARENA_MAX_Z))
	if _player == null:
		return fallback
	var ppos := _player.global_position
	for _attempt in range(12):
		var cand := Vector3(randf_range(ARENA_MIN_X, ARENA_MAX_X), 0.0, randf_range(ARENA_MIN_Z, ARENA_MAX_Z))
		var d: float = Vector2(cand.x - ppos.x, cand.z - ppos.z).length()
		var ok_dist: bool = (d >= 2.1 and d <= 5.6) or ppos.x > -20.5
		if not ok_dist:
			continue
		var clear_other := true
		for fp in _flying_pods:
			if (fp["land"] as Vector3).distance_to(cand) < 2.2:
				clear_other = false
				break
		if clear_other:
			return cand
	return fallback


func _start_plant_throw(target_world: Vector3, is_golden: bool) -> void:
	_plant_throw_phase = ThrowPhase.WINDUP
	_plant_phase_t = 0.0
	_plant_throw_arm = 1 - _plant_throw_arm
	_pending_throw_target = target_world
	_pending_throw_golden = is_golden
	if _plant_hand_pod_l != null:
		_plant_hand_pod_l.visible = (_plant_throw_arm == 0)
	if _plant_hand_pod_r != null:
		_plant_hand_pod_r.visible = (_plant_throw_arm == 1)


func force_launch_pod(target_world: Vector3, is_golden: bool = false) -> void:
	_spawn_flying_pod(target_world, is_golden)


func get_active_pods_count() -> int:
	return _flying_pods.size()


func _spawn_flying_pod(land_pos: Vector3, is_golden: bool) -> void:
	var arm_node: Node3D = _plant_arm_l if _plant_throw_arm == 0 else _plant_arm_r
	var start_pos: Vector3 = GIANT_PLANT_POS + Vector3(-1.35 if _plant_throw_arm == 0 else 1.35, 3.65, 1.05)
	if arm_node != null and is_instance_valid(arm_node):
		start_pos = arm_node.global_position + Vector3(-1.1 if _plant_throw_arm == 0 else 1.1, 1.05, 0.85)

	var pod_mat := _mat(Color(1.0, 0.80, 0.16), "", 0.25, 0.55) if is_golden else _mat(Color(0.84, 0.36, 0.12), "", 0.44)
	var pod := _make_cacao_pod_mesh(0.36 if is_golden else 0.32, pod_mat)
	pod.position = start_pos
	add_child(pod)

	# Anillo guía exterior (radio de captura) + punto central objetivo.
	var outer_mat := StandardMaterial3D.new()
	outer_mat.albedo_color = Color(1.0, 0.96, 0.84, 0.42)
	outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var outer_ring := MeshInstance3D.new()
	var om := TorusMesh.new()
	om.inner_radius = CATCH_RADIUS - 0.10
	om.outer_radius = CATCH_RADIUS
	om.rings = 28
	om.ring_segments = 6
	om.material = outer_mat
	outer_ring.mesh = om
	outer_ring.position = Vector3(land_pos.x, 0.085, land_pos.z)
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outer_ring)

	var center_mat := StandardMaterial3D.new()
	center_mat.albedo_color = Color(1.0, 0.84, 0.22) if is_golden else Color(1.0, 0.96, 0.86)
	center_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var center_dot := _cyl(self, 0.26, 0.03, Vector3(land_pos.x, 0.08, land_pos.z), center_mat)
	center_dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Círculo indicador que se encoge progresivamente hacia el centro al caer la fruta.
	var shrink_mat := StandardMaterial3D.new()
	shrink_mat.albedo_color = Color(1.0, 0.80, 0.18) if is_golden else Color(0.98, 0.68, 0.24)
	shrink_mat.emission_enabled = true
	shrink_mat.emission = shrink_mat.albedo_color
	shrink_mat.emission_energy_multiplier = 0.72
	shrink_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shrink_ring := MeshInstance3D.new()
	var sm := TorusMesh.new()
	sm.inner_radius = 0.56
	sm.outer_radius = 0.68
	sm.rings = 28
	sm.ring_segments = 6
	sm.material = shrink_mat
	shrink_ring.mesh = sm
	shrink_ring.position = Vector3(land_pos.x, 0.11, land_pos.z)
	shrink_ring.scale = Vector3(3.2, 1.0, 3.2)
	shrink_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shrink_ring)

	# Sombra proyectada bajo la fruta para reforzar la altura en cámara isométrica.
	var shad_mat := StandardMaterial3D.new()
	shad_mat.albedo_color = Color(0.06, 0.12, 0.06, 0.36)
	shad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shadow_blob := _cyl(self, 0.34, 0.02, Vector3(start_pos.x, 0.075, start_pos.z), shad_mat)
	shadow_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	SoundFX.play_one_shot(self, "water_cast", 1.18 if is_golden else 0.96, -5.0, 0.05)

	_flying_pods.append({
		"pod": pod,
		"outer_ring": outer_ring,
		"outer_mat": outer_mat,
		"center_dot": center_dot,
		"shrink_ring": shrink_ring,
		"shrink_mat": shrink_mat,
		"shadow": shadow_blob,
		"start": start_pos,
		"land": Vector3(land_pos.x, 0.0, land_pos.z),
		"t": 0.0,
		"duration": _flight_time(),
		"arc_h": randf_range(3.3, 4.1),
		"golden": is_golden,
	})


func _update_plant_animation(delta: float) -> void:
	if _plant_body == null:
		return
	var damp: float = 1.0 - exp(-10.0 * delta)
	var sway: float = sin(_time * 2.1) * 0.055
	var arm_l_rot := Vector3(0.0, 0.0, -0.18 + sway)
	var arm_r_rot := Vector3(0.0, 0.0, 0.18 - sway)
	var target_scale := Vector3.ONE

	if _plant_crown != null:
		_plant_crown.rotation.z = sin(_time * 1.8) * 0.035
		_plant_crown.position.y = 2.95 + sin(_time * 2.6) * 0.05
	for hi in range(_plant_hanging_pods.size()):
		var hp: Node3D = _plant_hanging_pods[hi]
		if is_instance_valid(hp):
			hp.rotation.z = sin(_time * 2.4 + float(hi)) * 0.12

	match _plant_throw_phase:
		ThrowPhase.WINDUP:
			_plant_phase_t += delta
			var k: float = clampf(_plant_phase_t / 0.26, 0.0, 1.0)
			if _plant_throw_arm == 0:
				arm_l_rot = Vector3(-0.35 * k, 0.22 * k, 0.55 * k)
			else:
				arm_r_rot = Vector3(-0.35 * k, -0.22 * k, -0.55 * k)
			target_scale = Vector3(1.13, 0.85, 1.13)
			if _plant_phase_t >= 0.26:
				_plant_throw_phase = ThrowPhase.LAUNCH
				_plant_phase_t = 0.0
				if _plant_hand_pod_l != null:
					_plant_hand_pod_l.visible = false
				if _plant_hand_pod_r != null:
					_plant_hand_pod_r.visible = false
				_spawn_flying_pod(_pending_throw_target, _pending_throw_golden)
		ThrowPhase.LAUNCH:
			_plant_phase_t += delta
			var k2: float = clampf(_plant_phase_t / 0.20, 0.0, 1.0)
			if _plant_throw_arm == 0:
				arm_l_rot = Vector3(0.55 * k2, -0.10 * k2, -0.95 * k2)
			else:
				arm_r_rot = Vector3(0.55 * k2, 0.10 * k2, 0.95 * k2)
			target_scale = Vector3(0.89, 1.18, 0.89)
			if _plant_phase_t >= 0.20:
				_plant_throw_phase = ThrowPhase.RECOVER
				_plant_phase_t = 0.0
		ThrowPhase.RECOVER:
			_plant_phase_t += delta
			if _plant_phase_t >= 0.34:
				_plant_throw_phase = ThrowPhase.IDLE
				_plant_phase_t = 0.0

	if _plant_arm_l != null:
		_plant_arm_l.rotation = _plant_arm_l.rotation.lerp(arm_l_rot, damp * 1.6)
	if _plant_arm_r != null:
		_plant_arm_r.rotation = _plant_arm_r.rotation.lerp(arm_r_rot, damp * 1.6)
	_plant_body.scale = _plant_body.scale.lerp(target_scale, damp * 1.4)


func _update_flying_pods(delta: float) -> void:
	var soonest_t := -1.0
	var soonest_target := Vector3.ZERO
	var basket_pos: Vector3 = _player.get_catch_basket_world_pos() if (_player != null and _player.has_method("get_catch_basket_world_pos")) else (
		_player.global_position if _player != null else Vector3(999.0, 0.0, 999.0)
	)
	var player_pos: Vector3 = _player.global_position if _player != null else Vector3(999.0, 0.0, 999.0)

	for i in range(_flying_pods.size() - 1, -1, -1):
		var fp: Dictionary = _flying_pods[i]
		var dur: float = float(fp["duration"])
		var t: float = float(fp["t"]) + delta / maxf(0.2, dur)
		fp["t"] = t
		var start: Vector3 = fp["start"]
		var land: Vector3 = fp["land"]
		var pod: Node3D = fp["pod"]
		var shrink_ring: MeshInstance3D = fp["shrink_ring"]
		var shrink_mat: StandardMaterial3D = fp["shrink_mat"]
		var outer_mat: StandardMaterial3D = fp["outer_mat"]
		var shadow: Node3D = fp["shadow"]
		var is_golden: bool = bool(fp["golden"])

		var tc: float = clampf(t, 0.0, 1.0)
		var pos := Vector3(
			lerpf(start.x, land.x, tc),
			lerpf(start.y, 0.85, tc) + sin(tc * PI) * float(fp["arc_h"]),
			lerpf(start.z, land.z, tc)
		)
		pod.position = pos
		pod.rotate_x(delta * 5.2)
		pod.rotate_y(delta * 3.8)
		if is_golden:
			var gp: float = 1.0 + sin(_time * 12.0) * 0.12
			pod.scale = Vector3(gp, gp, gp)

		# El círculo se encoge lineal/suavemente exactamente hasta llegar al centro en t=1.0.
		var ring_sc: float = lerpf(3.2, 0.36, tc)
		shrink_ring.scale = Vector3(ring_sc, 1.0, ring_sc)
		shadow.position = Vector3(pos.x, 0.075, pos.z)
		var sh_sc: float = lerpf(0.45, 1.25, tc)
		shadow.scale = Vector3(sh_sc, 1.0, sh_sc)

		var d_basket: float = Vector2(basket_pos.x - land.x, basket_pos.z - land.z).length()
		var d_body: float = Vector2(player_pos.x - land.x, player_pos.z - land.z).length()
		var in_zone: bool = (d_basket <= CATCH_RADIUS) or (d_body <= 0.95)
		if in_zone:
			shrink_mat.albedo_color = Color(0.16, 0.94, 0.48)
			shrink_mat.emission = Color(0.16, 0.94, 0.48)
			outer_mat.albedo_color = Color(0.20, 0.96, 0.54, 0.72)
		elif tc > 0.62:
			shrink_mat.albedo_color = Color(1.0, 0.36, 0.24)
			shrink_mat.emission = Color(1.0, 0.32, 0.20)
			outer_mat.albedo_color = Color(1.0, 0.45, 0.30, 0.58)
		else:
			var base_c := Color(1.0, 0.80, 0.18) if is_golden else Color(0.98, 0.68, 0.24)
			shrink_mat.albedo_color = base_c
			shrink_mat.emission = base_c
			outer_mat.albedo_color = Color(1.0, 0.96, 0.84, 0.42)

		if tc > soonest_t:
			soonest_t = tc
			soonest_target = pos if tc > 0.55 else land + Vector3(0.0, 1.4, 0.0)

		if tc >= 1.0:
			_resolve_pod_landing(fp, in_zone)
			_flying_pods.remove_at(i)

	if _player != null and _player.has_method("orient_basket_toward"):
		_player.orient_basket_toward(soonest_target, soonest_t >= 0.0, delta)


func _resolve_pod_landing(fp: Dictionary, caught: bool) -> void:
	var pod: Node3D = fp["pod"]
	var land: Vector3 = fp["land"]
	var is_golden: bool = bool(fp["golden"])
	for key in ["outer_ring", "center_dot", "shrink_ring", "shadow"]:
		var n: Node = fp[key]
		if is_instance_valid(n):
			n.queue_free()

	if caught and _player != null and _player.can_pick_up("cacao"):
		if is_instance_valid(pod):
			pod.queue_free()
		_caught_total += 1
		_streak += 1
		var qty: int = maxi(1, GameState.get_trimmer_yield())
		if is_golden:
			qty *= 3
		var got := 0
		for _k in range(qty):
			if _player.can_pick_up("cacao"):
				_player.add_item("cacao")
				got += 1
		if _player.has_method("play_basket_catch_pulse"):
			_player.play_basket_catch_pulse()
		GameState.report_mission_event("harvest", got)
		_add_fever(2 if is_golden else 1)
		var bonus_cash: int = (6000 if is_golden else 0) + (800 * _streak if _streak >= 2 else 0)
		if bonus_cash > 0:
			GameState.add_money(bonus_cash)
		_spawn_shockwave(land, Color(1.0, 0.86, 0.22) if is_golden else Color(0.24, 0.96, 0.52), 2.4 if is_golden else 1.8)
		_spawn_catch_burst(land + Vector3(0.0, 0.85, 0.0), Color(1.0, 0.84, 0.20) if is_golden else Color(0.24, 0.96, 0.54))
		SoundFX.play_one_shot(self, "treasure_chime" if is_golden else "pickup", 1.0 + float(mini(_streak, 6)) * 0.04, -2.0)
		if is_golden:
			_spawn_float_text("¡DORADO +%d +$%s!" % [got, GameState.format_money(bonus_cash)], land + Vector3(0.0, 2.1, 0.0), Color(1.0, 0.90, 0.22))
		elif _streak >= 2:
			_spawn_float_text("+%d ¡RACHA ×%d!" % [got, _streak], land + Vector3(0.0, 2.0, 0.0), Color(0.32, 0.98, 0.60))
		else:
			_spawn_float_text("+%d CACAO" % got, land + Vector3(0.0, 1.85, 0.0), Color(0.32, 0.98, 0.60))
	else:
		# Fallo: la fruta cae al suelo, rebota, no cuenta como recogida y reinicia la racha.
		_missed_total += 1
		if not caught:
			_streak = 0
		_spawn_shockwave(land, Color(1.0, 0.40, 0.28), 1.5)
		SoundFX.play_one_shot(self, "drop", 0.72, -5.0, 0.04)
		var miss_txt := "¡CANASTA LLENA!" if (caught and _player != null and not _player.can_pick_up("cacao")) else "¡SE CAYÓ!"
		_spawn_float_text(miss_txt, land + Vector3(0.0, 1.4, 0.0), Color(1.0, 0.52, 0.36))
		if is_instance_valid(pod):
			pod.position = Vector3(land.x, 0.22, land.z)
			_missed_pods.append({"node": pod, "t": 0.0, "base_y": 0.22})


func _update_missed_pods(delta: float) -> void:
	for i in range(_missed_pods.size() - 1, -1, -1):
		var mp: Dictionary = _missed_pods[i]
		var t: float = float(mp["t"]) + delta
		mp["t"] = t
		var n: Node3D = mp["node"]
		if not is_instance_valid(n):
			_missed_pods.remove_at(i)
			continue
		if t < 0.28:
			var b: float = sin((t / 0.28) * PI) * 0.45
			n.position.y = float(mp["base_y"]) + b
			n.scale = Vector3(1.18, 0.78, 1.18) if t > 0.22 else Vector3.ONE
		else:
			var fade: float = clampf(1.0 - (t - 0.28) / 0.55, 0.02, 1.0)
			n.scale = Vector3(fade, fade * 0.7, fade)
		if t >= 0.85:
			n.queue_free()
			_missed_pods.remove_at(i)


func _spawn_catch_burst(wpos: Vector3, col: Color) -> void:
	var burst := CPUParticles3D.new()
	burst.one_shot = true
	burst.explosiveness = 0.90
	burst.amount = 10
	burst.lifetime = 0.48
	burst.direction = Vector3(0.0, 1.0, 0.0)
	burst.spread = 65.0
	burst.initial_velocity_min = 1.8
	burst.initial_velocity_max = 3.6
	burst.gravity = Vector3(0.0, -6.5, 0.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.14, 0.14)
	bm.material = _mat(col, "", 0.35)
	burst.mesh = bm
	add_child(burst)
	burst.global_position = wpos
	burst.emitting = true
	get_tree().create_timer(0.65).timeout.connect(burst.queue_free)


func _add_fever(amount: int) -> void:
	if _fever_left > 0.0:
		return
	_fever_charge = mini(5, _fever_charge + amount)
	if _fever_charge >= 5:
		_fever_charge = 0
		_fever_left = 8.5
		GameState.add_money(12000)
		_spawn_shockwave(TOTEM_POS, Color(1.0, 0.84, 0.16), 4.2)
		_spawn_float_text("¡LLUVIA REAL +$12K!", GIANT_PLANT_POS + Vector3(0.0, 5.4, 0.0), Color(1.0, 0.92, 0.22))
		SoundFX.play_one_shot(self, "fever_chime", 1.0, -2.0)


func _update_barge(delta: float) -> void:
	if _barge == null:
		return
	_barge.position.y = 0.12 + sin(_time * 2.6) * 0.04
	if _pending_roast > 0:
		_deliver_cacao()
	if _player != null and _player.global_position.distance_to(DOCK_LOAD_POS) <= 2.3 and _player.has_item("cacao"):
		_dock_stock += _player.unload("cacao",DOCK_LOAD_POS+Vector3.UP*0.5)
		_refresh_barge_cargo()
		SoundFX.play_one_shot(self,"drop",1.0,-5.0)
	match _barge_state:
		BargeState.AT_DOCK:
			if _dock_stock > 0 and _barge_cargo < _barge_max:
				_barge_load_cd -= delta
				_barge_wait_t = 0.70
				if _barge_load_cd <= 0.0:
					_barge_load_cd = 0.12
					_dock_stock -= 1
					_barge_cargo += 1
					GameState.spawn_item_arc(get_parent(),"cacao",DOCK_LOAD_POS+Vector3.UP*0.5,_barge.global_position+Vector3.UP*0.7,0.22)
					_refresh_barge_cargo()
					if _barge_cargo >= _barge_max:
						_launch_barge()
			elif _barge_cargo > 0:
				_barge_wait_t -= delta
				if _barge_wait_t <= 0.0:
					_launch_barge()
		BargeState.SAILING_OUT:
			_barge_z = move_toward(_barge_z, BARGE_DROP_Z, delta * 3.6)
			_barge.position.z = _barge_z
			if absf(_barge_z - BARGE_DROP_Z) < 0.05:
				_barge_state = BargeState.UNLOADING
				_barge_wait_t = 0.55
				_unload_barge_into_roaster()
		BargeState.UNLOADING:
			_barge_wait_t -= delta
			if _barge_wait_t <= 0.0:
				_barge_state = BargeState.RETURNING
				_refresh_barge_cargo()
		BargeState.RETURNING:
			_barge_z = move_toward(_barge_z, BARGE_DOCK_Z, delta * 4.2)
			_barge.position.z = _barge_z
			if absf(_barge_z - BARGE_DOCK_Z) < 0.05:
				_barge_state = BargeState.AT_DOCK
				_refresh_barge_cargo()


func _launch_barge() -> void:
	_barge_state = BargeState.SAILING_OUT
	_play_barge_sfx("barge_horn", 1.0)
	_spawn_float_text("¡BARCA EN CAMINO!", _barge.global_position + Vector3(0.0, 2.2, 0.0), Color(1.0, 0.90, 0.30))
	_refresh_barge_cargo()


func _unload_barge_into_roaster() -> void:
	var delivered: int = _barge_cargo
	var bonus_pods: int = maxi(1, int(round(float(delivered) * 0.25)))
	var total_pods: int = delivered + bonus_pods
	_barge_cargo = 0
	var cash: int = 1200 * delivered
	_pending_roast += total_pods
	_deliver_cacao()
	GameState.add_money(cash)
	_add_fever(1)
	_play_barge_sfx("barge_unload", 1.02)
	_spawn_float_text("¡BARCA +%d CACAO +$%s!" % [total_pods, GameState.format_money(cash)], _barge.global_position + Vector3(0.0, 2.4, 0.0), Color(0.45, 0.96, 1.0))
	_refresh_barge_cargo()


func _deliver_cacao() -> void:
	var roaster := _find_roaster_machine()
	if not roaster or not roaster.add_input_item("cacao",_pending_roast):
		return
	for i in mini(5,_pending_roast):
		GameState.spawn_item_arc(get_parent(),"cacao",Vector3(-13.2,1.0,BARGE_DROP_Z),roaster.input_stack.global_position+Vector3.UP*0.3,0.28+0.06*i)
	_pending_roast = 0


func _play_barge_sfx(tone: String, pitch: float) -> void:
	if _player != null and _barge != null:
		var d: float = _player.global_position.distance_to(_barge.global_position)
		if d > 11.0:
			return
		SoundFX.play_one_shot(self, tone, pitch, lerpf(-2.0, -10.0, clampf(d / 11.0, 0.0, 1.0)))


func _find_roaster_machine() -> Node3D:
	var parent := get_parent()
	if parent == null:
		return null
	var ms = parent.get("_machines")
	if ms is Array:
		for m in ms:
			if is_instance_valid(m) and str(m.get("machine_id")) == "mixer":
				return m as Node3D
	return null


func _process(delta: float) -> void:
	_time += delta
	if _river_mat != null:
		_river_mat.set_shader_parameter("u_time", _time)
		_river_mat.set_shader_parameter("u_gold", 1.0 if _fever_left > 0.0 else 0.0)
	if _fall_mat != null:
		_fall_mat.set_shader_parameter("u_time", _time)
		_fall_mat.set_shader_parameter("u_gold", 1.0 if _fever_left > 0.0 else 0.0)

	_update_barge(delta)
	_update_plant_animation(delta)
	_update_flying_pods(delta)
	_update_missed_pods(delta)

	# Regenerar arbustos auxiliares de empleados
	for b in _helper_bushes:
		if not bool(b["ready"]):
			b["cd"] = float(b["cd"]) - delta
			if float(b["cd"]) <= 0.0:
				b["ready"] = true
				(b["pods"] as Node3D).visible = true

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

	for ri in range(_fever_rings.size()):
		var rm := _fever_rings[ri].mesh.surface_get_material(0) as StandardMaterial3D
		if rm != null:
			var lit: bool = (_fever_left > 0.0) or (ri < _fever_charge)
			rm.albedo_color = Color(1.0, 0.86, 0.20) if lit else Color(0.28, 0.28, 0.38)
			rm.emission_enabled = lit
			if lit:
				rm.emission = Color(1.0, 0.72, 0.12)
				rm.emission_energy_multiplier = 1.1 if _fever_left > 0.0 else 0.65
	if _totem_gem != null:
		_totem_gem.position.y = 2.48 + sin(_time * (8.0 if _fever_left > 0.0 else 3.0)) * 0.12
		_totem_gem.rotate_y(delta * (5.2 if _fever_left > 0.0 else 1.4))

	if _fever_left > 0.0:
		_fever_left = maxf(0.0, _fever_left - delta)

	# Lanzamiento automático cuando el jugador entra a la hacienda con espacio en la canasta.
	var in_grove: bool = _player != null and _player.global_position.x < ZONE_MAX_X
	var can_catch: bool = _player != null and _player.can_pick_up("cacao")
	if _plant_status_lbl != null:
		if not can_catch and in_grove:
			_plant_status_lbl.text = "¡LLEVA A LA BARCA!"
			_plant_status_lbl.modulate = Color(1.0, 0.60, 0.28)
		elif _fever_left > 0.0:
			_plant_status_lbl.text = "¡LLUVIA REAL!"
			_plant_status_lbl.modulate = Color(1.0, 0.94, 0.22)
		elif _streak >= 2:
			_plant_status_lbl.text = "RACHA ×%d" % _streak
			_plant_status_lbl.modulate = Color(0.32, 0.98, 0.60)
		else:
			_plant_status_lbl.text = "PLANTA DEL CACAO"
			_plant_status_lbl.modulate = Color(1.0, 0.92, 0.36)

	var max_pods: int = MAX_FEVER_PODS if _fever_left > 0.0 else MAX_ACTIVE_PODS
	if in_grove and can_catch and _plant_throw_phase == ThrowPhase.IDLE and _flying_pods.size() < max_pods:
		_throw_cd -= delta
		if _throw_cd <= 0.0:
			_throw_cd = _throw_interval()
			_start_plant_throw(_pick_landing_spot(), randf() < _golden_chance())
	elif not in_grove:
		_throw_cd = 0.85


func _spawn_shockwave(pos: Vector3, col: Color, target_scale: float = 2.8) -> void:
	var wave := _cyl(self, 0.9, 0.05, pos + Vector3(0.0, 0.12, 0.0), _mat(col, "", 0.28))
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wtw := wave.create_tween().set_parallel(true)
	wtw.tween_property(wave, "scale", Vector3(target_scale, 1.0, target_scale), 0.35)
	wtw.tween_property(wave, "position:y", 0.22, 0.35)
	wtw.chain().tween_callback(wave.queue_free)


# API compatible con helper.gd (COSECHADOR)
func get_nearest_ripe_plant_index(from_pos: Vector3, max_dist: float = 999.0) -> int:
	var best := -1
	var best_d := max_dist
	for i in range(_helper_bushes.size()):
		if not bool(_helper_bushes[i]["ready"]):
			continue
		var d: float = from_pos.distance_to(_helper_bushes[i]["pos"])
		if d < best_d:
			best_d = d
			best = i
	return best


func get_plant_position(idx: int) -> Vector3:
	if idx >= 0 and idx < _helper_bushes.size():
		return _helper_bushes[idx]["pos"]
	return HELPER_SPOTS[0]


func harvest_plant_for_worker(idx: int) -> bool:
	if idx < 0 or idx >= _helper_bushes.size() or not bool(_helper_bushes[idx]["ready"]):
		return false
	var b: Dictionary = _helper_bushes[idx]
	b["ready"] = false
	b["cd"] = maxf(2.0, 4.2 / maxf(1.0, GameState.harvest_speed_mult))
	(b["pods"] as Node3D).visible = false
	return true


func _mat(col: Color, tex_file: String, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%s|%.2f|%.2f" % [col.to_html(), tex_file, rough, metal]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex_file != "":
		m.albedo_texture = TextureLoader.from_file("res://assets/textures/" + tex_file)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.4, 0.4, 0.4)
	_mat_cache[key] = m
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


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, r2: float = -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r if r2 < 0.0 else r2
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = 14
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _spawn_float_text(txt: String, wpos: Vector3, col: Color) -> void:
	var lbl := Label3D.new()
	lbl.font = BrandStyle.font_black()
	lbl.text = txt
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 40
	lbl.outline_size = 11
	lbl.modulate = col
	lbl.outline_modulate = Color(0.10, 0.14, 0.28)
	get_parent().add_child(lbl)
	lbl.global_position = wpos
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "global_position:y", wpos.y + 1.1, 0.85)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.85)
	tw.chain().tween_callback(lbl.queue_free)

