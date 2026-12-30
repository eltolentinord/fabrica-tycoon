extends Area3D
## Casilla de compra (Buy Pad) en el suelo.
## Descuenta dinero progresivamente al pararse encima, guarda progreso parcial y dispara evento al llegar a 0.

signal completed(pad_data: Dictionary)

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var base_mesh: MeshInstance3D = $BaseMesh
@onready var fill_mesh: MeshInstance3D = $FillMesh
@onready var price_label: Label3D = $PriceLabel
@onready var title_label: Label3D = $TitleLabel
@onready var tick_sound: AudioStreamPlayer = $TickSound

const STAND_DELAY := 0.22

var pad_data: Dictionary = {}
var _total_price: int = 10
var _paid: int = 0
var _player_inside: Node3D = null
var _stand_timer: float = 0.0
var _is_completed: bool = false
var _pay_accumulator: float = 0.0
var _coin_timer: float = 0.0
var _tick_timer: float = 0.0
var _holo: MeshInstance3D = null
var _holo_time: float = 0.0
var _sign_holder: Node3D = null
var _plate_mat: StandardMaterial3D = null
var _border_mat: StandardMaterial3D = null


func _ready() -> void:
	_setup_visuals()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func setup(data: Dictionary) -> void:
	pad_data = data
	_total_price = maxi(1, int(data.get("price", 10)))
	var pad_id: String = str(data.get("id", ""))
	_paid = clampi(GameState.get_pad_paid(pad_id), 0, _total_price)
	var pos_arr: Array = data.get("position", [0.0, 0.0, 0.0])
	if pos_arr.size() >= 3:
		position = Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
	if is_node_ready():
		_apply_pad_appearance()
		_refresh_ui()
		_play_pop_in()


func _setup_visuals() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.2, 1.5, 2.2)
	collision_shape.shape = shape
	collision_shape.position = Vector3(0.0, 0.75, 0.0)

	# Borde blanco limpio estilo arcade-idle (elevado sobre el piso y=0.095)
	var base_box := BoxMesh.new()
	base_box.size = Vector3(2.24, 0.04, 2.24)
	_border_mat = StandardMaterial3D.new()
	_border_mat.albedo_color = Color(0.94, 0.95, 0.97)
	_border_mat.roughness = 0.85
	_border_mat.metallic_specular = 0.05
	base_box.material = _border_mat
	base_mesh.mesh = base_box
	base_mesh.position = Vector3(0.0, 0.115, 0.0)

	# Placa interior de color (verde cuando alcanza el dinero, gris pizarra cuando falta)
	var inner_plate := MeshInstance3D.new()
	var inner_box := BoxMesh.new()
	inner_box.size = Vector3(2.04, 0.05, 2.04)
	_plate_mat = StandardMaterial3D.new()
	_plate_mat.albedo_color = Color(0.18, 0.76, 0.34)
	_plate_mat.roughness = 0.85
	_plate_mat.metallic_specular = 0.05
	inner_box.material = _plate_mat
	inner_plate.mesh = inner_box
	inner_plate.position = Vector3(0.0, 0.125, 0.0)
	add_child(inner_plate)

	# Barra de progreso al pagar
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(2.04, 0.055, 2.04)
	var fill_mat := StandardMaterial3D.new()
	fill_mat.albedo_color = Color(0.24, 0.88, 0.42)
	fill_mat.roughness = 0.80
	fill_mat.metallic_specular = 0.05
	fill_box.material = fill_mat
	fill_mesh.mesh = fill_box
	fill_mesh.position = Vector3(0.0, 0.130, 0.0)

	# 4 esquinas blancas [  ] en el suelo alrededor de la casilla
	var corner_mat := StandardMaterial3D.new()
	corner_mat.albedo_color = Color(0.96, 0.97, 0.99)
	corner_mat.roughness = 0.85
	corner_mat.metallic_specular = 0.05
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var bar_x := MeshInstance3D.new()
			var bx_mesh := BoxMesh.new()
			bx_mesh.size = Vector3(0.42, 0.04, 0.08)
			bx_mesh.material = corner_mat
			bar_x.mesh = bx_mesh
			bar_x.position = Vector3(sx * 1.05, 0.120, sz * 1.24)
			add_child(bar_x)

			var bar_z := MeshInstance3D.new()
			var bz_mesh := BoxMesh.new()
			bz_mesh.size = Vector3(0.08, 0.04, 0.42)
			bz_mesh.material = corner_mat
			bar_z.mesh = bz_mesh
			bar_z.position = Vector3(sx * 1.24, 0.120, sz * 1.05)
			add_child(bar_z)

	# Textos e icono de billete planos pegados al suelo, orientados a la cámara isométrica (-90, 45, 0)
	var bill_icon: Node3D = GameState.create_item_visual("cash_bill", Vector3(0.42, 0.10, 0.24), 0.50)
	bill_icon.position = Vector3(-0.32, 0.18, 0.42)
	bill_icon.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	add_child(bill_icon)

	title_label.font = BrandStyle.font_black()
	title_label.rotation_degrees = Vector3(-65.0, 45.0, 0.0)
	title_label.position = Vector3(-0.24, 0.292, -0.24)
	title_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	title_label.no_depth_test = false
	title_label.font_size = 34
	title_label.pixel_size = 0.0072
	title_label.outline_size = 12
	title_label.modulate = Color(1.0, 1.0, 1.0)
	title_label.outline_modulate = Color(0.10, 0.14, 0.22)

	price_label.font = BrandStyle.font_black()
	price_label.rotation_degrees = Vector3(-65.0, 45.0, 0.0)
	price_label.position = Vector3(0.28, 0.292, 0.22)
	price_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	price_label.no_depth_test = false
	price_label.font_size = 50
	price_label.pixel_size = 0.0072
	price_label.outline_size = 14
	price_label.modulate = Color(0.98, 0.96, 0.55)
	price_label.outline_modulate = Color(0.10, 0.14, 0.22)

	_apply_pad_appearance()
	_refresh_ui()
	_play_pop_in()
	if not GameState.money_changed.is_connected(_on_money_changed):
		GameState.money_changed.connect(_on_money_changed)


func _apply_pad_appearance() -> void:
	var pad_type: String = str(pad_data.get("type", ""))
	if _border_mat != null:
		if pad_type == "upgrade":
			_border_mat.albedo_color = Color(0.96, 0.84, 0.36)
		elif pad_type == "choice":
			_border_mat.albedo_color = Color(0.22, 0.72, 0.90)
		else:
			_border_mat.albedo_color = Color(0.94, 0.95, 0.97)
	title_label.text = str(pad_data.get("title", "COMPRAR")).to_upper()
	var width := title_label.font.get_string_size(title_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title_label.font_size).x
	title_label.pixel_size = minf(0.0095,2.68/maxf(1,width))
	_update_affordability_color()


func _on_money_changed(_new_money: int) -> void:
	_update_affordability_color()


func _update_affordability_color() -> void:
	if _plate_mat == null:
		return
	var remaining: int = maxi(0, _total_price - _paid)
	if GameState.money >= remaining:
		_plate_mat.albedo_color = Color(0.16, 0.78, 0.32)
	else:
		_plate_mat.albedo_color = Color(0.36, 0.35, 0.34)


func _play_pop_in() -> void:
	scale = Vector3(0.05, 0.05, 0.05)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(1.08, 1.08, 1.08), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector3.ONE, 0.1)


func _refresh_ui() -> void:
	var remaining: int = maxi(0, _total_price - _paid)
	price_label.text = "$" + GameState.format_money(remaining)
	var ratio: float = clampf(float(_paid) / float(maxi(1, _total_price)), 0.0, 1.0)
	fill_mesh.visible = ratio > 0.01
	fill_mesh.scale = Vector3(maxf(0.01, ratio), 1.0, maxf(0.01, ratio))
	_update_affordability_color()


func _process(delta: float) -> void:
	if _holo != null:
		_holo_time += delta
		_holo.rotation.y += delta * 1.1
		_holo.rotation.x = 0.5
		_holo.position.y = 1.9 + sin(_holo_time * 2.2) * 0.07
	if _sign_holder != null:
		GameState.animate_sign_board(_sign_holder, _holo_time, 1.05)

	if _is_completed or _player_inside == null:
		return

	if not _is_player_standing(_player_inside):
		_stand_timer = 0.0
		_pay_accumulator = 0.0
		return

	if _stand_timer < STAND_DELAY:
		_stand_timer += delta
		return

	var remaining: int = _total_price - _paid
	if remaining <= 0:
		_complete_purchase()
		return

	if GameState.money <= 0:
		return

	var pay_rate: float = maxf(12.0, float(_total_price) * 1.4)
	_pay_accumulator += pay_rate * delta
	var chunk: int = int(_pay_accumulator)
	if chunk <= 0:
		return

	_pay_accumulator -= float(chunk)
	var to_spend: int = mini(chunk, remaining)
	var spent: int = GameState.spend_money(to_spend)
	if spent > 0:
		_paid += spent
		GameState.set_pad_paid(str(pad_data.get("id", "")), _paid)
		_refresh_ui()

		_coin_timer += delta
		_tick_timer += delta
		if _coin_timer >= 0.05:
			_coin_timer = 0.0
			_spawn_flying_coin()
		if _tick_timer >= 0.20:
			_tick_timer = 0.0
			tick_sound.stream = SoundFX.get_tone("tick")
			tick_sound.volume_db = -8.0
			tick_sound.pitch_scale = lerpf(0.90, 1.14, clampf(float(_paid) / float(maxi(1, _total_price)), 0.0, 1.0))
			tick_sound.play()

		if _paid >= _total_price:
			_complete_purchase()


func _spawn_flying_coin() -> void:
	if _player_inside == null:
		return
	var coin := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 0.06
	cyl.radial_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.18)
	mat.roughness = 0.3
	cyl.material = mat
	coin.mesh = cyl
	get_parent().add_child(coin)

	var start_pos: Vector3 = _player_inside.global_position + Vector3(0.0, 1.0, 0.0)
	var end_pos: Vector3 = global_position + Vector3(randf_range(-0.3, 0.3), 0.2, randf_range(-0.3, 0.3))
	coin.global_position = start_pos

	var tw := coin.create_tween()
	tw.tween_property(coin, "global_position", end_pos, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(coin.queue_free)


func _complete_purchase() -> void:
	if _is_completed:
		return
	_is_completed = true
	Input.vibrate_handheld(45)
	tick_sound.stream = SoundFX.get_tone("buy")
	tick_sound.pitch_scale = 1.0
	tick_sound.play()

	GameState.mark_pad_purchased(pad_data)
	completed.emit(pad_data)

	var tw := create_tween()
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


func _is_player_standing(body: Node3D) -> bool:
	if body is CharacterBody3D:
		var v: Vector3 = (body as CharacterBody3D).velocity
		return (v.x * v.x + v.z * v.z) < 0.09
	return true


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_player_inside = body
		_stand_timer = 0.0
		_coin_timer = 0.05
		_tick_timer = 0.09


func _on_body_exited(body: Node3D) -> void:
	if body == _player_inside:
		_player_inside = null
		_stand_timer = 0.0
		_pay_accumulator = 0.0
