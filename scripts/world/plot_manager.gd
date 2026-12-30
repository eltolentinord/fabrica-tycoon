class_name PlotManager
extends Node3D
## Gestiona Local 1 (Fábrica de Donas) importado desde local_1.glb:
## estados (hidden, locked_visible, pad_visible, built), revelado animado,
## apertura de puertas, colisiones y consultas de slots/anclajes.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

var _slots: Dictionary = {}
var _anchors: Dictionary = {}
var _upgrade_pads: Array[Node3D] = []

var _ground_ab: Node3D = null
var _ground_bu: Node3D = null
var _facade_ab: Node3D = null
var _facade_bu: Node3D = null
var _interior_ab: Node3D = null
var _interior_bu: Node3D = null
var _queue_ab: Node3D = null
var _queue_bu: Node3D = null
var _outdoor_ab: Node3D = null
var _outdoor_bu: Node3D = null
var _door_ent: Node3D = null
var _door_ext: Node3D = null
var _col_root: Node3D = null
var _bounds_min: Node3D = null
var _bounds_max: Node3D = null
var _mat_cache: Dictionary = {}
var _mesh_cache: Dictionary = {}


func _ready() -> void:
	_load_local()
	_apply_initial_state()


func _load_local() -> void:
	if GameState.current_branch_id == "donuts_3":
		_load_choco_palace()
		return
	var path := "res://assets/world/local_1.glb"
	var root := GameState.model(path)
	if root == null:
		push_warning("PlotManager: no se pudo cargar local_1.glb, usando suelo placeholder.")
		root = _create_placeholder_local()
	root.name = "Local_1"
	add_child(root)
	_register_nodes(root)
	_disable_ground_shadows(root)
	_convert_runtime_colliders(root)
	_build_storefront_refresh()


func _disable_ground_shadows(root: Node) -> void:
	for n_name in ["Ground_Abandoned", "Ground_Built", "Interior_Abandoned", "Interior_Built"]:
		var grp := _find_node(root, n_name)
		if grp != null:
			_disable_shadows_walk(grp)


func _disable_shadows_walk(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_disable_shadows_walk(ch)


func _build_storefront_refresh() -> void:
	# Ocultar geometría heredada rota de local_1.glb (pared norte aplastada, toldos y puertas frente al mostrador).
	_set_vis(_facade_ab, false)
	_set_vis(_facade_bu, false)
	_set_vis(_door_ent, false)
	_set_vis(_door_ext, false)
	var old_walls := _find_node(self, "BS_Walls")
	_set_vis(old_walls, false)

	var refresh := Node3D.new()
	refresh.name = "Storefront_Refresh"
	add_child(refresh)

	_build_refined_walls(refresh)
	_build_outer_ground_extension(refresh)
	_build_bakery_details(refresh)
	_field_gateway(refresh)
	preload("res://scripts/utils/static_batch.gd").merge(refresh)


# La misma insignia de la azotea marca el paso hacia la materia prima.
func _field_gateway(parent: Node3D) -> void:
	var m := preload("res://scripts/city/model.gd").new()
	var ice := GameState.get_branch_theme() == "strawberry"
	var accent := "13b6b8" if ice else "ec3768"
	var vanilla := "fff0cb"
	for side in [-1,1]:
		for y in [0.28,1.76,2.31]:
			m.box(Vector3(0,y,side*1.75),Vector3(0.46,0.17,0.46),vanilla if y!=1.76 else accent)
		m.box(Vector3(0.25,1.99,side*1.75),Vector3(0.23,0.32,0.28),"ffe091")
	for i in range(-4,5):
		var color := accent if i%2==0 else vanilla
		m.box(Vector3(0.06,2.8,i*0.46),Vector3(1.15,0.15,0.46),color,Vector3(0,0,-0.19))
		m.ball(Vector3(0.59,2.64,i*0.46),Vector3(0.26,0.35,0.46),color)
	if ice:
		for j in range(-1,2):
			var pos := Vector3(0,3.16+0.65*(1-abs(j)),j*0.49)
			m.ball(pos,Vector3.ONE*0.96,["fa657b","ffdf89","ac68e2"][j+1])
	else:
		var tilt := Vector3(0.93,0.84,0)
		var axis := Basis.from_euler(tilt)
		var p := Vector3(0,3.45,0)
		m.ring(p,0.63,0.28,"d68c4c",tilt)
		m.ring(p+axis.y*0.11,0.63,0.265,accent,tilt)
		for i in 14:
			var a := TAU*i/14.0
			var sprinkle := p+axis*Vector3(cos(a)*0.64,0.371,sin(a)*0.64)
			m.ball(sprinkle,Vector3(0.16,0.072,0.082),[vanilla,"ffce46","49edde"][i%3],axis.get_euler())
	m.build(parent,"EntradaHuerta",Vector3(-11.12,0,-3.5))


func _build_outer_ground_extension(parent: Node3D) -> void:
	# Ocultar props heredados desordenados (bancos sobre el bordillo, arbustos sobre la cola, árbol duplicado).
	_set_vis(_outdoor_ab, false)
	_set_vis(_outdoor_bu, false)

	# 1. Pradera exterior continua (170x170 m) para cubrir cualquier ángulo de cámara.
	var grass_mat := _finish_material(Color(0.49, 0.78, 0.39), "tex_grass_soft.png")
	grass_mat.uv1_triplanar = true
	grass_mat.uv1_world_triplanar = true
	grass_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)
	_finish_box(parent, Vector3(170.0, 0.10, 170.0), Vector3(-4.0, -0.052, 0.0), grass_mat)

	# Tapar la franja asfaltada vieja de local_1.glb (Z: 8.70..15.20) con acera/jardín donde corresponde.
	var grass_cover := _finish_material(Color(0.49, 0.78, 0.39), "tex_grass_soft.png")
	grass_cover.uv1_triplanar = true
	grass_cover.uv1_world_triplanar = true
	grass_cover.uv1_scale = Vector3(0.32, 0.32, 0.32)
	_finish_box(parent, Vector3(54.0, 0.05, 4.60), Vector3(0.0, 0.036, 10.90), grass_cover)

	# Acera comercial limpia frente al local (Z: 7.02..9.45) — cubre rayas viejas del bordillo.
	var paver_mat := _finish_material(Color(0.84, 0.82, 0.78), "tex_concrete.png")
	_finish_box(parent, Vector3(26.4, 0.06, 2.50), Vector3(0.0, 0.055, 8.24), paver_mat)

	# Bordillo de acera comercial (Z = 9.48)
	var curb_mat := _finish_material(Color(0.78, 0.76, 0.72), "tex_concrete.png")
	_finish_box(parent, Vector3(26.4, 0.13, 0.24), Vector3(0.0, 0.072, 9.48), curb_mat)

	# 2. ESTACIONAMIENTO PRIVADO FUERA DE LA CALLE (X: -11.4..-0.6, Z: 9.52..13.05).
	var lot_mat := _finish_material(Color(0.33, 0.36, 0.42), "tex_concrete.png")
	lot_mat.roughness = 0.92
	_finish_box(parent, Vector3(10.8, 0.05, 3.65), Vector3(-6.0, 0.048, 11.35), lot_mat)

	# Islas verdes y bordillos que separan el parqueo privado de la acera y del jardín.
	_finish_box(parent, Vector3(0.28, 0.15, 3.55), Vector3(-11.45, 0.09, 11.30), curb_mat)
	_finish_box(parent, Vector3(0.28, 0.15, 3.55), Vector3(-0.55, 0.09, 11.30), curb_mat)

	# Líneas nítidas de los 3 cajones privados (-8.8, -5.8, -2.8) + topes amarillos.
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.94, 0.92, 0.86)
	stripe_mat.roughness = 0.88
	stripe_mat.metallic_specular = 0.05
	var stop_mat := StandardMaterial3D.new()
	stop_mat.albedo_color = Color(0.98, 0.80, 0.20)
	stop_mat.roughness = 0.70
	for lx in [-10.3, -7.3, -4.3, -1.3]:
		_finish_box(parent, Vector3(0.14, 0.016, 2.35), Vector3(lx, 0.078, 10.85), stripe_mat)
	for px in [-8.8, -5.8, -2.8]:
		_finish_box(parent, Vector3(1.55, 0.10, 0.22), Vector3(px, 0.105, 9.85), stop_mat)

	# Señal azul de estacionamiento privado "P"
	var pole_mat := _finish_material(Color(0.28, 0.30, 0.34), "tex_steel.png")
	_finish_cylinder(parent, 0.05, 1.95, Vector3(-11.45, 1.00, 9.65), pole_mat)
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.14, 0.44, 0.86)
	sign_mat.roughness = 0.55
	_finish_box(parent, Vector3(0.64, 0.64, 0.08), Vector3(-11.45, 2.02, 9.65), sign_mat)
	var p_lbl := Label3D.new()
	p_lbl.text = "P"
	p_lbl.font_size = 58
	p_lbl.outline_size = 8
	p_lbl.modulate = Color(1.0, 1.0, 1.0)
	p_lbl.outline_modulate = Color(0.08, 0.20, 0.44)
	p_lbl.position = Vector3(-11.45, 2.02, 9.71)
	parent.add_child(p_lbl)

	# Paseo peatonal adoquinado desde el acceso del mostrador hasta el paso de cebra (X: 3.8..7.4).
	_finish_box(parent, Vector3(3.6, 0.055, 3.70), Vector3(5.6, 0.056, 11.35), paver_mat)
	_finish_box(parent, Vector3(0.18, 0.09, 3.65), Vector3(3.75, 0.072, 11.35), curb_mat)
	_finish_box(parent, Vector3(0.18, 0.09, 3.65), Vector3(7.45, 0.072, 11.35), curb_mat)

	# 3. CALLE REAL DE 2 CARRILES (Z: 13.20..18.40, COMPLETAMENTE SEPARADA DEL PARQUEO).
	var road_mat := _finish_material(Color(0.22, 0.26, 0.32), "tex_concrete.png")
	road_mat.roughness = 0.94
	_finish_box(parent, Vector3(168.0, 0.045, 5.20), Vector3(-4.0, 0.044, 15.80), road_mat)

	# Bordillo norte de la calle con abertura/rampa exacta para entrar al estacionamiento (X: -10.5..-1.1).
	_finish_box(parent, Vector3(77.5, 0.13, 0.24), Vector3(-49.25, 0.072, 13.18), curb_mat)
	_finish_box(parent, Vector3(81.1, 0.13, 0.24), Vector3(39.45, 0.072, 13.18), curb_mat)
	# Bordillo sur y acera sur de la calle
	_finish_box(parent, Vector3(168.0, 0.13, 0.24), Vector3(-4.0, 0.072, 18.42), curb_mat)
	_finish_box(parent, Vector3(168.0, 0.055, 1.35), Vector3(-4.0, 0.048, 19.15), paver_mat)

	# Línea central discontinua de doble carril (Z = 15.80)
	for rx in range(-84, 78, 5):
		if rx >= 2 and rx <= 8:
			continue
		_finish_box(parent, Vector3(2.4, 0.016, 0.18), Vector3(float(rx), 0.072, 15.80), stripe_mat)

	# Paso peatonal (cebra) estrictamente sobre la calle (Z: 13.38..18.22)
	for cw_i in range(5):
		var cx: float = 4.0 + float(cw_i) * 0.80
		_finish_box(parent, Vector3(0.44, 0.016, 4.75), Vector3(cx, 0.072, 15.80), stripe_mat)

	# 4. Mobiliario exterior ordenado en la terraza Sur-Oeste (fuera de la cola y paso peatonal).
	var wood_bench := _finish_material(Color(0.56, 0.36, 0.22), "tex_wood.png")
	var iron_mat := _finish_material(Color(0.22, 0.24, 0.28), "tex_steel.png")
	var lamp_glow := StandardMaterial3D.new()
	lamp_glow.albedo_color = Color(1.0, 0.88, 0.54)
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color(0.98, 0.72, 0.28)
	lamp_glow.emission_energy_multiplier = 0.50

	for bx in [-8.7, -4.3]:
		_add_exterior_bench(parent, Vector3(bx, 0.085, 7.66), wood_bench, iron_mat)

	var pot_mat := _finish_material(Color(0.84, 0.48, 0.38), "tex_cream_tile.png")
	var leaf_dark := _finish_material(Color(0.24, 0.52, 0.30), "tex_grass_soft.png")
	var leaf_light := _finish_material(Color(0.38, 0.72, 0.34), "tex_grass_soft.png")
	var flower_cols := [Color(0.96, 0.48, 0.62), Color(0.98, 0.80, 0.28), Color(0.74, 0.52, 0.92)]
	var flower_mats: Array[StandardMaterial3D] = []
	for fc in flower_cols:
		var fm := StandardMaterial3D.new()
		fm.albedo_color = fc
		fm.roughness = 0.80
		flower_mats.append(fm)
	for idx_p in range(3):
		var px: float = [-10.55, -6.5, -2.45][idx_p]
		_finish_box(parent, Vector3(1.10, 0.40, 0.56), Vector3(px, 0.28, 7.66), pot_mat)
		_finish_box(parent, Vector3(1.18, 0.08, 0.64), Vector3(px, 0.50, 7.66), pot_mat)
		for fi in range(3):
			var fx: float = px - 0.32 + float(fi) * 0.32
			_finish_sphere(parent, 0.22 if fi == 1 else 0.18, Vector3(fx, 0.70, 7.66), leaf_light if fi == 1 else leaf_dark)
			_finish_sphere(parent, 0.065, Vector3(fx, 0.88 if fi == 1 else 0.83, 7.72), flower_mats[(fi + idx_p) % flower_mats.size()])

	# Arbustos ornamentales en el jardín frontal separando el parqueo del paseo peatonal
	for sx in [1.6, 9.6]:
		_finish_sphere(parent, 0.58, Vector3(sx, 0.46, 11.35), leaf_dark)
		_finish_sphere(parent, 0.40, Vector3(sx + 0.42, 0.34, 11.55), leaf_light)

	# Farolas urbanas simétricas sobre el bordillo de la calle
	for lx in [-11.8, 11.8]:
		_finish_cylinder(parent, 0.12, 0.14, Vector3(lx, 0.14, 9.25), iron_mat)
		_finish_cylinder(parent, 0.06, 2.75, Vector3(lx, 1.55, 9.25), iron_mat)
		_finish_box(parent, Vector3(0.14, 0.08, 0.52), Vector3(lx, 2.92, 9.48), iron_mat)
		_finish_sphere(parent, 0.18, Vector3(lx, 2.86, 9.68), lamp_glow)

	# Buzón pastel rojo y papelera ordenados al extremo derecho (lejos de la cola x: 2.3..8.95)
	var mail_mat := StandardMaterial3D.new()
	mail_mat.albedo_color = Color(0.88, 0.26, 0.28)
	mail_mat.roughness = 0.55
	_finish_cylinder(parent, 0.06, 0.78, Vector3(10.65, 0.47, 7.85), iron_mat)
	_finish_box(parent, Vector3(0.42, 0.48, 0.52), Vector3(10.65, 1.04, 7.85), mail_mat)
	_finish_box(parent, Vector3(0.46, 0.08, 0.56), Vector3(10.65, 1.30, 7.85), mail_mat)
	_finish_cylinder(parent, 0.24, 0.74, Vector3(11.55, 0.45, 7.85), iron_mat)
	_finish_cylinder(parent, 0.27, 0.08, Vector3(11.55, 0.84, 7.85), pot_mat)


func _add_exterior_bench(parent: Node3D, pos: Vector3, wood_mat: Material, iron_mat: Material) -> void:
	# Banco limpio con patas de hierro, asiento de tablones y respaldo mirando hacia el sur (+Z).
	for sx in [-0.72, 0.72]:
		_finish_box(parent, Vector3(0.08, 0.42, 0.52), pos + Vector3(sx, 0.21, 0.0), iron_mat)
		_finish_box(parent, Vector3(0.08, 0.46, 0.08), pos + Vector3(sx, 0.62, -0.22), iron_mat)
		_finish_box(parent, Vector3(0.08, 0.06, 0.48), pos + Vector3(sx, 0.58, 0.0), iron_mat)
	_finish_box(parent, Vector3(1.75, 0.08, 0.52), pos + Vector3(0.0, 0.44, 0.02), wood_mat)
	_finish_box(parent, Vector3(1.75, 0.28, 0.07), pos + Vector3(0.0, 0.72, -0.20), wood_mat)


func _build_refined_walls(parent: Node3D) -> void:
	var btheme: String = GameState.get_branch_theme()
	var base_c := Color(0.36, 0.23, 0.18)
	var wall_c := Color(0.93, 0.87, 0.76)
	var trim_c := Color(0.48, 0.76, 0.68)
	var cap_c := Color(0.96, 0.91, 0.82)
	var glow_c := Color(0.96, 0.62, 0.22)
	if btheme == "strawberry":
		base_c = Color(0.68, 0.28, 0.46)
		wall_c = Color(0.99, 0.88, 0.92)
		trim_c = Color(0.66, 0.46, 0.92)
		cap_c = Color(1.0, 0.95, 0.97)
		glow_c = Color(1.0, 0.48, 0.74)
	elif btheme == "cacao":
		base_c = Color(0.14, 0.26, 0.56)
		wall_c = Color(0.94, 0.90, 0.82)
		trim_c = Color(0.94, 0.74, 0.18)
		cap_c = Color(0.20, 0.36, 0.74)
		glow_c = Color(1.0, 0.80, 0.24)
	var cocoa_mat := _finish_material(base_c, "tex_wood.png")
	var cream_wall := _finish_material(wall_c, "tex_cream_wall.png")
	var mint_trim := _finish_material(trim_c, "tex_mint_tile.png")
	var cap_cream := _finish_material(cap_c, "tex_concrete.png")
	var lamp_metal := _finish_material(Color(0.28, 0.25, 0.24), "tex_rust_metal.png")
	var lamp_glow := StandardMaterial3D.new()
	lamp_glow.albedo_color = glow_c.lightened(0.30)
	lamp_glow.roughness = 0.60
	lamp_glow.emission_enabled = true
	lamp_glow.emission = glow_c
	lamp_glow.emission_energy_multiplier = 0.52

	# 1. Pared Norte (fondo de cámara, z = -7.08, altura 1.75 m — enmarca las 4 máquinas sin taparlas).
	_add_wall_segment(parent, Vector3(-11.12, 0.0, -7.08), Vector3(11.12, 0.0, -7.08), 1.75, 0.34, cocoa_mat, cream_wall, mint_trim, cap_cream, false)

	# Pilastras que dividen la pared norte en 4 bahías exactas (Trituradora, Horno, Glaseadora, Decoradora).
	for px in [-11.08, -4.2, 0.9, 5.8, 11.08]:
		_finish_box(parent, Vector3(0.44, 1.84, 0.46), Vector3(px, 0.92, -7.06), cap_cream)
		_finish_box(parent, Vector3(0.50, 0.24, 0.50), Vector3(px, 0.12, -7.06), cocoa_mat)
		_finish_box(parent, Vector3(0.52, 0.10, 0.52), Vector3(px, 1.86, -7.06), cocoa_mat)

	# Apliques cálidos montados directamente en la cara interior de cada bahía de máquina.
	for sx in [-6.8, -1.6, 3.4, 8.2]:
		_finish_box(parent, Vector3(0.24, 0.34, 0.10), Vector3(sx, 1.24, -6.86), cocoa_mat)
		_finish_box(parent, Vector3(0.14, 0.06, 0.18), Vector3(sx, 1.38, -6.78), lamp_metal)
		_finish_sphere(parent, 0.11, Vector3(sx, 1.30, -6.76), lamp_glow)

	# 2. Pared Oeste (x = -11.12, altura 1.55 m) con abertura exacta de 3.50 m para la plantación (z: -5.25..-1.75).
	_add_wall_segment(parent, Vector3(-11.12, 0.0, -7.08), Vector3(-11.12, 0.0, -5.25), 1.55, 0.34, cocoa_mat, cream_wall, mint_trim, cap_cream, true)
	_add_wall_segment(parent, Vector3(-11.12, 0.0, -1.75), Vector3(-11.12, 0.0, 7.02), 1.55, 0.34, cocoa_mat, cream_wall, mint_trim, cap_cream, true)

	# 3. Murete bajo Este (lado cámara, x = +11.08, altura 0.50 m — encuadra sin tapar Decoradora ni Mostrador).
	if btheme != "strawberry":
		_add_wall_segment(parent, Vector3(11.08, 0.0, -7.08), Vector3(11.08, 0.0, 7.02), 0.50, 0.32, cocoa_mat, cream_wall, mint_trim, cap_cream, false)

	# 4. Murete bajo Sur-Oeste (z = +7.02, x: -11.12..-0.25, altura 0.48 m). Paso amplio de 1.55 m hacia el comedor.
	if btheme != "strawberry":
		_add_wall_segment(parent, Vector3(-11.12, 0.0, 7.02), Vector3(-0.25, 0.0, 7.02), 0.48, 0.32, cocoa_mat, cream_wall, mint_trim, cap_cream, true)
	else:
		# Colisión invisible del perímetro curvo sur para mantener el flujo limpio sin cajas rígidas.
		var sb_sw := StaticBody3D.new()
		sb_sw.name = "Col_RefinedWall"
		sb_sw.position = Vector3(-5.68, 0.75, 7.02)
		var cs_sw := CollisionShape3D.new()
		var bx_sw := BoxShape3D.new()
		bx_sw.size = Vector3(10.87, 1.5, 0.32)
		cs_sw.shape = bx_sw
		sb_sw.add_child(cs_sw)
		parent.add_child(sb_sw)

	# Pilares remate en las esquinas SW, entrada Sur y SE.
	_finish_box(parent, Vector3(0.44, 1.62, 0.44), Vector3(-11.12, 0.81, 7.02), cap_cream)
	_finish_box(parent, Vector3(0.50, 0.22, 0.50), Vector3(-11.12, 0.11, 7.02), cocoa_mat)
	for px in [-0.25, 11.08]:
		_finish_box(parent, Vector3(0.42, 0.68, 0.42), Vector3(px, 0.34, 7.02), cap_cream)
		_finish_box(parent, Vector3(0.48, 0.18, 0.48), Vector3(px, 0.09, 7.02), cocoa_mat)
		_finish_box(parent, Vector3(0.48, 0.08, 0.48), Vector3(px, 0.70, 7.02), cocoa_mat)
		# Farolillos laterales despejados en los bordes del acceso de clientes (cero estorbo en la cola).
		_finish_cylinder(parent, 0.065, 1.25, Vector3(px, 1.34, 7.02), lamp_metal)
		_finish_sphere(parent, 0.18, Vector3(px, 2.02, 7.02), lamp_glow)


func _add_wall_segment(
	parent: Node3D,
	a: Vector3,
	b: Vector3,
	height: float,
	thickness: float,
	base_mat: Material,
	body_mat: Material,
	trim_mat: Material,
	cap_mat: Material,
	add_collider: bool
) -> void:
	var center := (a + b) * 0.5
	var dx := absf(b.x - a.x)
	var dz := absf(b.z - a.z)
	var is_x := dx >= dz
	var length := maxf(dx, dz) + thickness * 0.25
	var sx := length if is_x else thickness
	var sz := thickness if is_x else length

	var base_h := minf(0.20, height * 0.36)
	var cap_h := minf(0.11, height * 0.20)
	var body_h := maxf(0.08, height - base_h - cap_h)

	_finish_box(parent, Vector3(sx, base_h, sz), Vector3(center.x, base_h * 0.5, center.z), base_mat)
	_finish_box(parent, Vector3(sx * 0.99, body_h, sz * 0.96), Vector3(center.x, base_h + body_h * 0.5, center.z), body_mat)
	if height >= 1.1:
		_finish_box(parent, Vector3(sx + 0.02, 0.075, sz + 0.03) if is_x else Vector3(sx + 0.03, 0.075, sz + 0.02), Vector3(center.x, base_h + body_h * 0.52, center.z), trim_mat)
	_finish_box(parent, Vector3(sx + 0.04, cap_h, sz + 0.06 if is_x else sz + 0.04), Vector3(center.x, base_h + body_h + cap_h * 0.5, center.z), cap_mat)

	if add_collider:
		var body := StaticBody3D.new()
		body.name = "Col_RefinedWall"
		body.position = Vector3(center.x, maxf(height, 1.5) * 0.5, center.z)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(sx, maxf(height, 1.5), sz)
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)


func _build_bakery_details(parent: Node3D) -> void:
	var wood_dark := _finish_material(Color(0.46, 0.32, 0.22), "tex_wood.png")
	var wood_light := _finish_material(Color(0.80, 0.65, 0.46), "tex_wood.png")
	var cocoa_mat := _finish_material(Color(0.32, 0.20, 0.16), "tex_wood.png")
	var btheme: String = GameState.get_branch_theme()
	var mat_col := Color(0.86, 0.48, 0.58)
	var carpet_col := Color(0.48, 0.76, 0.68)
	var dining_out := Color(0.18, 0.34, 0.30)
	if btheme == "strawberry":
		mat_col = Color(0.68, 0.44, 0.94)
		carpet_col = Color(0.96, 0.62, 0.76)
		dining_out = Color(0.48, 0.12, 0.28)
	elif btheme == "cacao":
		mat_col = Color(0.18, 0.38, 0.84)
		carpet_col = Color(0.94, 0.88, 0.78)
		dining_out = Color(0.46, 0.08, 0.14)
	var pink_soft := _finish_material(mat_col, "tex_pink_wall.png")
	var mint_soft := _finish_material(carpet_col, "tex_cream_tile.png" if btheme == "cacao" else "tex_mint_tile.png")
	var cream_soft := _finish_material(Color(0.88, 0.82, 0.72), "tex_cream_wall.png")
	var iron_mat := _finish_material(Color(0.26, 0.26, 0.28), "tex_steel.png")
	var flower_colors := [Color(0.92, 0.46, 0.58), Color(0.95, 0.78, 0.32), Color(0.72, 0.54, 0.88)]

	# Tapete de bienvenida centrado frente al mostrador (lado calle)
	_finish_box(parent, Vector3(2.8, 0.025, 0.9), Vector3(5.6, 0.013, 6.72), cocoa_mat)
	_finish_box(parent, Vector3(2.45, 0.03, 0.66), Vector3(5.6, 0.016, 6.72), pink_soft)

	# Árboles decorativos ordenados y simétricos (sin duplicar ni tapar la calle o parqueo)
	var tree_trunk := _finish_material(Color(0.50, 0.34, 0.22), "tex_wood.png")
	var tree_leaf_a := _finish_material(Color(0.36, 0.70, 0.32), "tex_grass_soft.png")
	var tree_leaf_b := _finish_material(Color(0.48, 0.80, 0.38), "tex_grass_soft.png")
	var tree_spots := [
		Vector3(-6.0, 0.0, -9.4), Vector3(-0.2, 0.0, -9.4), Vector3(5.6, 0.0, -9.4), Vector3(11.4, 0.0, -9.4),
		Vector3(13.4, 0.0, -4.5), Vector3(13.4, 0.0, 1.5), Vector3(13.4, 0.0, 6.4),
		Vector3(-13.8, 0.0, 7.6),
		Vector3(-12.0, 0.0, 21.4), Vector3(-3.0, 0.0, 21.4), Vector3(6.0, 0.0, 21.4), Vector3(14.0, 0.0, 21.4),
	]
	for ti in range(tree_spots.size()):
		var tp: Vector3 = tree_spots[ti]
		_finish_cylinder(parent, 0.22, 1.32, tp + Vector3(0.0, 0.66, 0.0), tree_trunk)
		_finish_sphere(parent, 1.02, tp + Vector3(0.0, 1.92, 0.0), tree_leaf_a if ti % 2 == 0 else tree_leaf_b)
		_finish_sphere(parent, 0.68, tp + Vector3(0.38, 2.34, -0.20), tree_leaf_b)

	var dining_pos := Vector3(-4.9, 0.105, 2.0)
	var raw_tc: Array = GameState.get_branch_meta().get("table_centers", [])
	if raw_tc.size() >= 2:
		var t0: Array = raw_tc[0]
		var t1: Array = raw_tc[1]
		dining_pos = Vector3((float(t0[0]) + float(t1[0])) * 0.5, 0.105, (float(t0[2]) + float(t1[2])) * 0.5)

	# Suelo distintivo por sucursal (Heladería: Pabellón costero curvo; Chocolatería: mármol azul/oro + alfombra roja).
	if btheme == "strawberry":
		_build_heladeria_pavilion(parent)
	elif btheme == "cacao":
		var cream_m := _finish_material(Color(0.95, 0.91, 0.82), "tex_cream_tile.png")
		var navy_m := _finish_material(Color(0.16, 0.26, 0.50), "tex_concrete.png")
		for ix in range(8):
			for iz in range(5):
				var tm := cream_m if (ix + iz) % 2 == 0 else navy_m
				_finish_box(parent, Vector3(2.75, 0.014, 2.75), Vector3(-9.6 + float(ix) * 2.75, 0.080, -5.5 + float(iz) * 2.75), tm)
		# Alfombra real carmesí más esbelta con ribete dorado (deja respirar el salón).
		var carpet_red := _finish_material(Color(0.70, 0.12, 0.22), "")
		var gold_trim := _finish_material(Color(0.96, 0.78, 0.22), "")
		_finish_box(parent, Vector3(2.8, 0.012, 10.6), Vector3(0.0, 0.089, -1.6), gold_trim)
		_finish_box(parent, Vector3(2.35, 0.012, 10.3), Vector3(0.0, 0.093, -1.6), carpet_red)
		# Columnas doradas en el fondo norte (sin tocar el mostrador ni los pasillos).
		for cx in [-2.3, 1.9]:
			_finish_cylinder(parent, 0.24, 2.25, Vector3(cx, 1.12, -6.9), gold_trim)

	# Alfombra pastel interior del área de comedor (centrada y simétrica con las 2 mesas)
	if btheme == "strawberry":
		# Terraza semicircular costera pastel con dos sombrillas rayadas
		var deck_w := _finish_material(Color(0.98, 0.82, 0.66), "tex_wood.png")
		var berry_rim := _finish_material(Color(0.98, 0.48, 0.70), "")
		_finish_cylinder(parent, 3.65, 0.022, dining_pos + Vector3(0.0, 0.002, 0.0), berry_rim)
		_finish_cylinder(parent, 3.38, 0.026, dining_pos + Vector3(0.0, 0.004, 0.0), deck_w)
	else:
		var rug_outer_mat: Material = _finish_material(Color(0.56, 0.10, 0.18), "tex_cream_tile.png") if btheme == "cacao" else cream_soft
		_finish_box(parent, Vector3(6.8, 0.018, 2.85), dining_pos, rug_outer_mat)
		_finish_box(parent, Vector3(6.4, 0.020, 2.45), dining_pos + Vector3(0.0, 0.004, 0.0), mint_soft)

	var dining_lbl := Label3D.new()
	dining_lbl.text = str(GameState.get_branch_meta().get("dining_label", "COMEDOR"))
	dining_lbl.font = BrandStyle.font_black()
	dining_lbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0)
	dining_lbl.position = Vector3(dining_pos.x, 0.132, dining_pos.z + 1.08)
	dining_lbl.font_size = 34
	dining_lbl.pixel_size = 0.0075
	dining_lbl.outline_size = 10
	dining_lbl.modulate = Color(1.0, 1.0, 1.0)
	dining_lbl.outline_modulate = dining_out
	parent.add_child(dining_lbl)

	# Jardineras con flores apoyadas directamente sobre el murete Sur-Oeste (sin flotar)
	var bush_mat := _finish_material(Color(0.26, 0.52, 0.32), "tex_grass_soft.png")
	var wall_flower_mats: Array[StandardMaterial3D] = []
	for fc2 in flower_colors:
		var fm2 := StandardMaterial3D.new()
		fm2.albedo_color = fc2
		fm2.roughness = 0.85
		wall_flower_mats.append(fm2)
	for box_x in [-8.6, -5.1, -1.6]:
		_finish_box(parent, Vector3(1.5, 0.24, 0.38), Vector3(box_x, 0.60, 7.02), wood_dark)
		for f_idx in range(4):
			var fx: float = box_x - 0.48 + float(f_idx) * 0.32
			_finish_sphere(parent, 0.13, Vector3(fx, 0.77, 7.02), bush_mat)
			_finish_sphere(parent, 0.06, Vector3(fx, 0.88, 7.04), wall_flower_mats[f_idx % wall_flower_mats.size()])

	# 2 Mesas bistró interiores simétricas + sacos de harina (EXCLUSIVO de La Donutería).
	if btheme == "donut":
		var table_donut_mat := StandardMaterial3D.new()
		table_donut_mat.albedo_color = Color(0.92, 0.46, 0.62)
		table_donut_mat.roughness = 0.72
		for table_x in [-6.7, -3.1]:
			var tz: float = 2.0
			_finish_cylinder(parent, 0.07, 0.72, Vector3(table_x, 0.36, tz), iron_mat)
			_finish_cylinder(parent, 0.28, 0.05, Vector3(table_x, 0.03, tz), iron_mat)
			_finish_cylinder(parent, 0.62, 0.07, Vector3(table_x, 0.74, tz), wood_light)
			_finish_cylinder(parent, 0.16, 0.03, Vector3(table_x + 0.08, 0.79, tz - 0.05), cream_soft)
			_finish_cylinder(parent, 0.09, 0.045, Vector3(table_x + 0.08, 0.825, tz - 0.05), table_donut_mat)
			var t_body := StaticBody3D.new()
			t_body.position = Vector3(table_x, 0.5, tz)
			var t_col := CollisionShape3D.new()
			var t_shape := CylinderShape3D.new()
			t_shape.radius = 0.56
			t_shape.height = 1.0
			t_col.shape = t_shape
			t_body.add_child(t_col)
			parent.add_child(t_body)
			for side in [-0.82, 0.82]:
				_finish_box(parent, Vector3(0.40, 0.06, 0.40), Vector3(table_x + side, 0.44, tz), wood_dark)
				_finish_box(parent, Vector3(0.06, 0.44, 0.40), Vector3(table_x + side + (0.17 if side > 0 else -0.17), 0.66, tz), wood_dark)
				_finish_cylinder(parent, 0.038, 0.44, Vector3(table_x + side, 0.22, tz), iron_mat)

		# Sacos de harina decorativos bien dentro de la esquina noroeste (sin tocar la pared)
		var sack_mat := _finish_material(Color(0.86, 0.80, 0.68), "tex_cream_wall.png")
		for s_idx in range(3):
			var sack := _finish_sphere(parent, 0.28, Vector3(-10.25 + float(s_idx) * 0.42, 0.25, -6.28), sack_mat)
			sack.scale = Vector3(1.0, 0.85, 1.15)

	# Bordillo y paso peatonal construidos en _build_outer_ground_extension().


func _build_heladeria_pavilion(parent: Node3D) -> void:
	# Arquitectura distintiva de Heladería Pop: pabellón costero redondeado con cúpulas helado,
	# mosaico diagonal menta/vainilla, medallón circular fresa, paletas arco y barandilla de paseo.
	var mint_tile := _finish_material(Color(0.58, 0.92, 0.86), "tex_mint_tile.png")
	var van_tile := _finish_material(Color(1.0, 0.97, 0.91), "tex_cream_tile.png")
	var pink_m := _finish_material(Color(0.98, 0.42, 0.66), "")
	var lav_m := _finish_material(Color(0.72, 0.54, 0.96), "")
	var sky_m := _finish_material(Color(0.38, 0.84, 0.98), "")
	var white_m := _finish_material(Color(1.0, 0.98, 0.96), "")
	var board_m := _finish_material(Color(0.94, 0.78, 0.58), "tex_wood.png")
	var waffle_m := _finish_material(Color(0.88, 0.64, 0.34), "tex_wood.png")
	var cherry_m := _finish_material(Color(0.92, 0.16, 0.28), "")
	var palm_m := _finish_material(Color(0.30, 0.72, 0.36), "")

	# 1. Plataforma circular/redondeada en esquinas tipo muelle costero (debajo de las baldosas para evitar z-fighting)
	for cpos in [Vector3(-11.0, 0.008, -7.0), Vector3(11.0, 0.008, -7.0), Vector3(-11.0, 0.008, 7.0), Vector3(11.0, 0.008, 7.0)]:
		_finish_cylinder(parent, 2.65, 0.11, cpos, board_m)
		_finish_cylinder(parent, 2.35, 0.12, cpos, pink_m)
	# Base principal menta/vainilla + medallón central circular de fresa
	for ix in range(8):
		for iz in range(5):
			var tm := mint_tile if (ix + iz) % 2 == 0 else van_tile
			_finish_box(parent, Vector3(2.75, 0.014, 2.75), Vector3(-9.6 + float(ix) * 2.75, 0.080, -5.5 + float(iz) * 2.75), tm)
	_finish_cylinder(parent, 2.65, 0.014, Vector3(0.4, 0.081, -0.4), pink_m)
	_finish_cylinder(parent, 2.22, 0.014, Vector3(0.4, 0.083, -0.4), van_tile)
	_finish_cylinder(parent, 1.45, 0.014, Vector3(0.4, 0.085, -0.4), sky_m)

	# 2. Tres torres-cúpula de helado (izquierda, centro, derecha) en el fondo curvo
	var dome_specs := [
		[Vector3(-10.8, 0.0, -7.0), pink_m, lav_m],
		[Vector3(0.0, 0.0, -7.2), sky_m, pink_m],
		[Vector3(10.8, 0.0, -7.0), lav_m, sky_m],
	]
	for ds in dome_specs:
		var dp: Vector3 = ds[0]
		_finish_cylinder(parent, 1.25, 2.25, dp + Vector3(0.0, 1.12, 0.0), white_m)
		_finish_cylinder(parent, 1.38, 0.18, dp + Vector3(0.0, 2.26, 0.0), ds[2])
		var scoop1 := _finish_sphere(parent, 1.15, dp + Vector3(0.0, 2.65, 0.0), ds[1])
		scoop1.scale = Vector3(1.0, 0.85, 1.0)
		_finish_sphere(parent, 0.62, dp + Vector3(0.0, 3.45, 0.0), van_tile)
		_finish_sphere(parent, 0.22, dp + Vector3(0.0, 4.02, 0.0), cherry_m)

	# 3. Toldo festoneado ondulado a lo largo de la pared norte (sin proyectar sombras pesadas)
	for bi in range(11):
		var bx: float = -9.6 + float(bi) * 1.92
		var col_b: Material = pink_m if bi % 2 == 0 else (white_m if bi % 4 == 1 else lav_m)
		var awn := _finish_box(parent, Vector3(1.88, 0.18, 1.55), Vector3(bx, 2.48, -6.45), col_b)
		awn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var scallop := _finish_cylinder(parent, 0.56, 0.22, Vector3(bx, 2.42, -5.68), col_b)
		scallop.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		scallop.scale = Vector3(1.5, 1.0, 0.48)
		scallop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 4. Barandilla costera abierta (reemplaza muretes cuadrados Sur-Oeste y Este, optimizada sin sombras!)
	for rx in range(-10, 0):
		var bal1 := _finish_cylinder(parent, 0.08, 0.64, Vector3(float(rx) + 0.4, 0.32, 7.02), white_m)
		bal1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish_box(parent, Vector3(10.8, 0.10, 0.18), Vector3(-5.6, 0.64, 7.02), pink_m)
	for rz in range(-6, 7):
		var bal2 := _finish_cylinder(parent, 0.08, 0.62, Vector3(11.08, 0.31, float(rz) + 0.4), white_m)
		bal2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_finish_box(parent, Vector3(0.18, 0.10, 14.0), Vector3(11.08, 0.62, 0.0), sky_m)

	# 5. Arco de paletas gemelas en la salida hacia la pesca de fresas
	for pz in [-5.25, -1.75]:
		_finish_cylinder(parent, 0.14, 0.85, Vector3(-11.12, 0.42, pz), board_m)
		var pop := _finish_box(parent, Vector3(0.42, 1.48, 0.68), Vector3(-11.12, 1.52, pz), pink_m if pz < -3.0 else sky_m)
		pop.scale = Vector3(1.0, 1.0, 1.0)
		_finish_sphere(parent, 0.34, Vector3(-11.12, 2.26, pz), pink_m if pz < -3.0 else sky_m)

	# 6. Escultura gigante de cono de helado en la esquina frontal derecha (silueta icónica!)
	var beacon := Node3D.new()
	beacon.position = Vector3(11.8, 0.0, 6.7)
	parent.add_child(beacon)
	_finish_cylinder(beacon, 0.68, 0.32, Vector3(0.0, 0.16, 0.0), white_m)
	var cone_m := CylinderMesh.new()
	cone_m.top_radius = 0.62
	cone_m.bottom_radius = 0.08
	cone_m.height = 1.65
	cone_m.radial_segments = 14
	cone_m.material = waffle_m
	var cone_i := MeshInstance3D.new()
	cone_i.mesh = cone_m
	cone_i.position = Vector3(0.0, 1.15, 0.0)
	beacon.add_child(cone_i)
	_finish_sphere(beacon, 0.66, Vector3(0.0, 2.15, 0.0), pink_m)
	_finish_sphere(beacon, 0.46, Vector3(0.0, 2.75, 0.0), van_tile)
	_finish_sphere(beacon, 0.18, Vector3(0.0, 3.22, 0.0), cherry_m)

	# 7. Palmeritas playeras en las esquinas exteriores (sin sombras pesadas en frondas)
	for pp in [Vector3(-12.6, 0.0, 7.6), Vector3(12.6, 0.0, -5.2), Vector3(12.6, 0.0, 2.6)]:
		_finish_cylinder(parent, 0.18, 1.85, pp + Vector3(0.0, 0.92, 0.0), board_m)
		for fi in range(4):
			var fa: float = float(fi) * (PI * 0.5) + 0.4
			var frond := _finish_sphere(parent, 0.52, pp + Vector3(cos(fa) * 0.65, 1.92, sin(fa) * 0.65), palm_m)
			frond.scale = Vector3(1.4, 0.28, 0.55)
			frond.rotation.y = -fa
			frond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _finish_material(tint: Color, texture_file: String) -> StandardMaterial3D:
	var key := "%s|%s" % [tint.to_html(false), texture_file]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.88
	material.metallic_specular = 0.14
	material.uv1_scale = Vector3(2.0, 2.0, 1.0)
	if texture_file != "":
		var path := "res://assets/textures/" + texture_file
		material.albedo_texture = TextureLoader.from_file(path)
	_mat_cache[key] = material
	return material


func _finish_box(parent: Node3D, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var key := "B|%.3f|%.3f|%.3f|%d" % [size.x, size.y, size.z, material.get_instance_id()]
	var mesh: BoxMesh = _mesh_cache.get(key) as BoxMesh
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		mesh.material = material
		_mesh_cache[key] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	# Suelos, rayas, bordillos, aceras y alfombras no deben proyectar sombras.
	if size.y <= 0.18:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _finish_cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var key := "C|%.3f|%.3f|%d" % [radius, height, material.get_instance_id()]
	var mesh: CylinderMesh = _mesh_cache.get(key) as CylinderMesh
	if mesh == null:
		mesh = CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = height
		mesh.radial_segments = 8
		mesh.material = material
		_mesh_cache[key] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	if height <= 0.16:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _finish_sphere(parent: Node3D, radius: float, pos: Vector3, material: Material) -> MeshInstance3D:
	var key := "S|%.3f|%d" % [radius, material.get_instance_id()]
	var mesh: SphereMesh = _mesh_cache.get(key) as SphereMesh
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 8
		mesh.rings = 4
		mesh.material = material
		_mesh_cache[key] = mesh
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	if radius <= 0.14:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _create_placeholder_local() -> Node3D:
	var root := Node3D.new()
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30.0, 0.2, 24.0)
	col.shape = shape
	body.add_child(col)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(30.0, 0.2, 24.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.88, 0.80)
	box.material = mat
	mi.mesh = box
	body.add_child(mi)
	root.add_child(body)
	return root


func _register_nodes(root: Node3D) -> void:
	_ground_ab = _find_node(root, "Ground_Abandoned")
	_ground_bu = _find_node(root, "Ground_Built")
	_facade_ab = _find_node(root, "Facade_Abandoned")
	_facade_bu = _find_node(root, "Facade_Built")
	_interior_ab = _find_node(root, "Interior_Abandoned")
	_interior_bu = _find_node(root, "Interior_Built")
	_queue_ab = _find_node(root, "QueueLane_Abandoned")
	_queue_bu = _find_node(root, "QueueLane_Built")
	_outdoor_ab = _find_node(root, "Outdoor_Decor_Abandoned")
	_outdoor_bu = _find_node(root, "Outdoor_Decor_Built")
	_door_ent = _find_node(root, "Door_Entrance")
	_door_ext = _find_node(root, "Door_Exit")
	_col_root = _find_node(root, "Collision")

	_collect_slots(root)

	var anc := _find_node(root, "Anchors")
	if anc != null:
		for ch in anc.get_children():
			if ch is Node3D:
				_anchors[ch.name] = ch
				if ch.name.begins_with("Pad_up_"):
					_upgrade_pads.append(ch)
				elif ch.name == "Camera_Bounds_Min":
					_bounds_min = ch
				elif ch.name == "Camera_Bounds_Max":
					_bounds_max = ch
		_upgrade_pads.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.name < b.name)


func _collect_slots(node: Node) -> void:
	if node is Node3D and node.name.begins_with("Slot_"):
		var sid: String = node.name.substr(5)
		_slots[sid] = {
			"node": node,
			"state": "locked_visible",
			"locked": _find_prefix_child(node, "Locked_"),
			"built": _find_prefix_child(node, "Built_Floor_"),
			"footprint": _find_prefix_child(node, "Footprint_"),
			"decor": _find_prefix_child(node, "Decor_Built_"),
		}
		return
	for ch in node.get_children():
		_collect_slots(ch)


func _apply_initial_state() -> void:
	_set_vis(_ground_ab, true)
	_set_vis(_ground_bu, false)
	_set_vis(_facade_ab, false)
	_set_vis(_facade_bu, false)
	_set_vis(_interior_ab, true)
	_set_vis(_interior_bu, false)
	_set_vis(_queue_ab, false)
	_set_vis(_queue_bu, false)
	_set_vis(_outdoor_ab, false)
	_set_vis(_outdoor_bu, false)

	for sid in _slots.keys():
		var s: Dictionary = _slots[sid]
		_set_slot_state(s, "hidden")


func _set_slot_state(s: Dictionary, st: String) -> void:
	s["state"] = st
	var locked: Node3D = s["locked"]
	var built: Node3D = s["built"]
	var fp: Node3D = s["footprint"]
	var decor: Node3D = s["decor"]
	if st == "hidden":
		_set_vis(locked, false); _set_vis(built, false); _set_vis(fp, false); _set_vis(decor, false)
	elif st == "locked_visible":
		if locked: locked.position.y = 0.0
		_set_vis(locked, true); _set_vis(built, false); _set_vis(fp, false); _set_vis(decor, false)
	elif st == "pad_visible":
		if locked: locked.position.y = 0.0
		_set_vis(locked, true); _set_vis(built, false); _set_vis(fp, true); _set_vis(decor, false)
	elif st == "built":
		_set_vis(locked, false)
		_set_vis(built, true); if built: built.scale = Vector3.ONE
		_set_vis(fp, false)
		_set_vis(decor, true); if decor: decor.scale = Vector3.ONE


## --- API Pública -----------------------------------------------------------

func has_slot(slot_id: String) -> bool:
	return _slots.has(slot_id)


func is_slot_built(slot_id: String) -> bool:
	return _slots.has(slot_id) and str(_slots[slot_id]["state"]) == "built"


func get_slot_transform(slot_id: String) -> Transform3D:
	if not _slots.has(slot_id):
		return Transform3D.IDENTITY
	return (_slots[slot_id]["node"] as Node3D).global_transform


func set_slot_pad_visible(_slot_id: String, _show_pad: bool) -> void:
	# Las casillas de compra ahora usan directamente sus placas en el suelo (buy_pad.gd).
	return


func unlock_slot(slot_id: String, animate: bool = true) -> void:
	if not _slots.has(slot_id):
		return
	var s: Dictionary = _slots[slot_id]
	if str(s["state"]) == "built":
		return
	_set_slot_state(s, "hidden")
	s["state"] = "built"

	if slot_id == "counter":
		_reveal_store_opening(animate)
	elif slot_id == "renovation":
		_reveal_renovation(animate)

	if animate:
		var m_cfg: Dictionary = GameState.get_machine_config(slot_id)
		var pos_arr: Array = m_cfg.get("position", [])
		if pos_arr.size() >= 3:
			_spawn_pastel_confetti(Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2])))


func _reveal_store_opening(_animate: bool) -> void:
	_set_vis(_facade_ab, false)
	_set_vis(_facade_bu, false)
	_set_vis(_queue_ab, false)
	_set_vis(_queue_bu, false)
	_set_vis(_door_ent, false)
	_set_vis(_door_ext, false)
	_disable_collider_token("Door_")


func _reveal_renovation(animate: bool) -> void:
	_set_vis(_ground_ab, false)
	_set_vis(_ground_bu, true)
	_set_vis(_interior_ab, false)
	_set_vis(_interior_bu, true)
	_set_vis(_outdoor_ab, false)
	_set_vis(_outdoor_bu, false)
	if animate:
		for grp in [_interior_bu]:
			if grp != null:
				grp.position.y = -0.35
				var tw := create_tween()
				tw.tween_property(grp, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _open_door_group(door_node: Node3D, animate: bool) -> void:
	if door_node == null:
		return
	for ch in door_node.get_children():
		if ch is Node3D:
			var ang: float = deg_to_rad(95.0) if ch.name.ends_with("_R") else deg_to_rad(-95.0)
			if not animate:
				ch.rotation.y = ang
				ch.visible = false
			else:
				var tw := create_tween()
				tw.tween_property(ch, "rotation:y", ang, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_callback(func() -> void: ch.visible = false)


func get_anchor(anchor_name: String) -> Node3D:
	return _anchors.get(anchor_name, null) as Node3D


func get_anchor_position(anchor_name: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	var n := get_anchor(anchor_name)
	return n.global_position if n != null else fallback


func get_upgrade_pad_position(index: int) -> Variant:
	if index >= 0 and index < _upgrade_pads.size():
		return _upgrade_pads[index].global_position
	return null


func _load_choco_palace() -> void:
	# Registra los anclajes estándar de local_1.glb pero oculta su carcasa y sus colisiones.
	var anchors := GameState.model("res://assets/world/local_1.glb")
	if anchors:
		anchors.name = "Local_1_HiddenAnchors"
		anchors.visible = false
		add_child(anchors)
		_register_nodes(anchors)

	var palace := GameState.model("res://assets/world/choco_palace.glb")
	if palace != null:
		palace.name = "ChocoPalace"
		add_child(palace)
		for mi in palace.find_children("*", "MeshInstance3D", true, false):
			var mn := str(mi.name)
			if mn.begins_with("Tile_") or mn.begins_with("Carpet") or mn.begins_with("ApseFloor") or mn.begins_with("ApseBorder") or mn.begins_with("PalaceFoundation") or mn.begins_with("PalaceSidewalk") or mn.begins_with("BridgeDeck") or mn.begins_with("BridgeRamp"):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var ext := Node3D.new(); ext.name = "ChocoEstateGround"; add_child(ext)
	var grass := _finish_material(Color(0.32, 0.60, 0.32), "tex_grass_soft.png")
	grass.uv1_triplanar = true; grass.uv1_world_triplanar = true; grass.uv1_scale = Vector3(0.28, 0.28, 0.28)
	_finish_box(ext, Vector3(190.0, 0.10, 190.0), Vector3(-6.0, -0.055, 0.0), grass)
	# Bulevar Real exterior y estacionamiento VIP (3 plazas)
	var road := _finish_material(Color(0.24, 0.26, 0.32), "tex_concrete.png")
	var stripe := StandardMaterial3D.new(); stripe.albedo_color = Color(0.95, 0.90, 0.72); stripe.roughness = 0.85
	_finish_box(ext, Vector3(170.0, 0.045, 5.2), Vector3(-4.0, 0.025, 15.8), road)
	for rx in range(-40, 32, 6):
		_finish_box(ext, Vector3(2.4, 0.016, 0.18), Vector3(float(rx), 0.052, 15.8), stripe)
	var lot := _finish_material(Color(0.30, 0.33, 0.40), "tex_concrete.png")
	_finish_box(ext, Vector3(11.4, 0.05, 3.6), Vector3(-6.0, 0.032, 12.2), lot)
	for lx in [-10.5, -7.5, -4.5, -1.5]:
		_finish_box(ext, Vector3(0.14, 0.016, 2.35), Vector3(lx, 0.062, 12.0), stripe)

	# Alfombra crema champán con ribete burdeos para las 3 mesas bistró del Salón Real
	var burg := _finish_material(Color(0.56, 0.10, 0.18), "tex_cream_tile.png")
	var champ := _finish_material(Color(0.95, 0.90, 0.80), "tex_cream_tile.png")
	var dpos := Vector3(-5.2, 0.085, 5.6)
	_finish_box(ext, Vector3(9.4, 0.016, 2.9), dpos, burg)
	_finish_box(ext, Vector3(9.0, 0.020, 2.5), dpos + Vector3(0.0, 0.004, 0.0), champ)
	var dlbl := Label3D.new(); dlbl.font = BrandStyle.font_black(); dlbl.text = "SALÓN REAL"
	dlbl.rotation_degrees = Vector3(-90.0, 45.0, 0.0); dlbl.position = Vector3(-5.2, 0.115, 6.68)
	dlbl.font_size = 32; dlbl.pixel_size = 0.0070; dlbl.outline_size = 10
	dlbl.modulate = Color.WHITE; dlbl.outline_modulate = Color(0.46, 0.08, 0.14)
	ext.add_child(dlbl)

	# Colisiones limpias del Palacio (sella por completo el ábside norte, paredes y río;
	# deja abierto el puente oeste Z:-3.85..-0.15 para ir a la arboleda de cacao).
	var walls := [
		[Vector3(-8.0, 1.5, -10.0), Vector3(8.8, 3.2, 0.7)],
		[Vector3(8.3, 1.5, -10.0), Vector3(8.8, 3.2, 0.7)],
		[Vector3(0.0, 1.5, -13.6), Vector3(9.0, 3.2, 0.9)],
		[Vector3(-4.15, 1.5, -11.8), Vector3(0.7, 3.2, 4.4)],
		[Vector3(4.15, 1.5, -11.8), Vector3(0.7, 3.2, 4.4)],
		[Vector3(12.6, 1.5, -0.8), Vector3(0.7, 3.2, 19.2)],
		[Vector3(-12.0, 1.5, -7.1), Vector3(0.7, 3.2, 6.4)],
		[Vector3(-12.0, 1.5, 4.18), Vector3(0.7, 3.2, 8.55)],
		[Vector3(-5.0, 1.5, 8.4), Vector3(14.8, 3.2, 0.65)],
	]
	for w in walls:
		var sb := StaticBody3D.new(); sb.position = w[0]
		var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = w[1]; cs.shape = bx
		sb.add_child(cs); ext.add_child(sb)

	# Límites sur/sureste solo para el jugador (capa 2) para que los clientes entren libres desde la calle
	for pw in [
		[Vector3(7.4, 1.5, 10.8), Vector3(11.4, 3.2, 0.6)],
		[Vector3(12.6, 1.5, 9.6), Vector3(0.7, 3.2, 2.8)],
		[Vector3(2.2, 1.5, 9.6), Vector3(0.7, 3.2, 2.8)],
	]:
		var psb := StaticBody3D.new()
		psb.collision_layer = 2
		psb.collision_mask = 0
		psb.position = pw[0]
		var pcs := CollisionShape3D.new(); var pbx := BoxShape3D.new(); pbx.size = pw[1]; pcs.shape = pbx
		psb.add_child(pcs); ext.add_child(psb)

	# Colisiones rotadas exactas para los 5 paneles del ábside octogonal norte
	for ai in range(5):
		var ang: float = deg_to_rad(180.0 + float(ai) * 36.0 + 18.0)
		var ab := StaticBody3D.new()
		ab.position = Vector3(cos(ang) * 4.2, 1.5, -9.6 + sin(ang) * 4.2)
		ab.rotation.y = -ang + PI * 0.5
		var ac := CollisionShape3D.new(); var ash := BoxShape3D.new(); ash.size = Vector3(3.35, 3.2, 0.65); ac.shape = ash
		ab.add_child(ac); ext.add_child(ab)

	# Barandillas del puente arqueado (el suelo lo sigue suavemente player.gd/helper.gd sin atoros en rampas!)
	for bseg in [
		[Vector3(-16.0, 1.40, -3.85), Vector3(8.4, 2.8, 0.24), 0.0],
		[Vector3(-16.0, 1.40, -0.15), Vector3(8.4, 2.8, 0.24), 0.0],
	]:
		var bb := StaticBody3D.new()
		bb.position = bseg[0]
		bb.rotation.z = float(bseg[2])
		var bc := CollisionShape3D.new()
		var bsh := BoxShape3D.new(); bsh.size = bseg[1]; bc.shape = bsh
		bb.add_child(bc); ext.add_child(bb)

	preload("res://scripts/utils/static_batch.gd").merge(ext)


func get_camera_bounds() -> Dictionary:
	if GameState.current_branch_id == "donuts_3":
		return {"min": Vector3(-34.5, 0.0, -14.8), "max": Vector3(15.5, 0.0, 15.8)}
	if _bounds_min != null and _bounds_max != null:
		var p1 := _bounds_min.global_position
		var p2 := _bounds_max.global_position
		return {
			"min": Vector3(minf(p1.x, p2.x), 0.0, minf(p1.z, p2.z)),
			"max": Vector3(maxf(p1.x, p2.x), 0.0, maxf(p1.z, p2.z)),
		}
	return {"min": Vector3(-13.0, 0.0, -8.0), "max": Vector3(13.0, 0.0, 13.0)}


func _convert_runtime_colliders(node: Node) -> void:
	for ch in node.get_children():
		_convert_runtime_colliders(ch)
	if node is MeshInstance3D and ("-colonly" in node.name or node.name.begins_with("Col_")):
		var mi := node as MeshInstance3D
		# Ignorar colisiones fantasma de local_1.glb (mostrador/silo antiguos y muros/puertas sur heredados).
		if "Col_Counter" in mi.name or "Col_Silo" in mi.name or "Col_Wall_South" in mi.name or "Col_Door_" in mi.name:
			mi.visible = false
			mi.queue_free()
			return
		if mi.mesh != null:
			var aabb: AABB = mi.mesh.get_aabb()
			var body := StaticBody3D.new()
			body.name = mi.name
			body.transform = mi.transform
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = aabb.size.max(Vector3(0.1, 0.1, 0.1))
			col.shape = shape
			col.position = aabb.get_center()
			body.add_child(col)
			mi.get_parent().add_child(body)
		mi.visible = false
		mi.queue_free()


func _disable_collider_token(token: String) -> void:
	if _col_root == null:
		return
	for ch in _col_root.get_children():
		if token in ch.name:
			for sub in ch.get_children():
				if sub is CollisionShape3D:
					(sub as CollisionShape3D).disabled = true


func _spawn_pastel_confetti(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 16
	p.lifetime = 0.55
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 70.0
	p.initial_velocity_min = 1.8
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0.0, -4.5, 0.0)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.14, 0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.62, 0.72)
	mat.roughness = 0.6
	mesh.material = mat
	p.mesh = mesh
	p.position = pos + Vector3(0.0, 0.25, 0.0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(0.7).timeout.connect(p.queue_free)


func _set_vis(node: Node3D, v: bool) -> void:
	if node != null:
		node.visible = v


func _find_node(root: Node, target: String) -> Node3D:
	if root is Node3D and (root.name == target or root.name.begins_with(target + ".")):
		return root as Node3D
	for ch in root.get_children():
		var found := _find_node(ch, target)
		if found != null:
			return found
	return null


func _find_prefix_child(root: Node, prefix: String) -> Node3D:
	for ch in root.get_children():
		if ch is Node3D and ch.name.begins_with(prefix):
			return ch as Node3D
	return null

