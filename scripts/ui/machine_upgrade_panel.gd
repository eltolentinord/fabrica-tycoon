extends Control
## Panel táctil de mejora de máquina sobre carta ilustrada (upgrade_card_frame.png):
## 3 tarjetas (Velocidad, Capacidad, Valor), una aleatoria HOT (-30% descuento).

signal closed

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")
const CARD_FRAME_PATH := "res://assets/ui/upgrade_card_frame.png"
const CARD_ASPECT := 897.0 / 668.0  # proporción natural alto / ancho del PNG

# Límites exactos medidos del pergamino crema interior (x: 0.159..0.840, y: 0.167..0.893) + holgura
const PAD_X_FRAC := 0.185
const PAD_TOP_FRAC := 0.188
const PAD_BOT_FRAC := 0.125

var _machine_id: String = ""
var _hot_index: int = 0
var _card_root: Control = null
var _inner_margin: MarginContainer = null
var _title_lbl: Label = null
var _stats_lbl: Label = null
var _cards_box: VBoxContainer = null
var _card_tex: Texture2D = null


func _ready() -> void:
	visible = false
	_build_ui()


func open_for(machine_id: String) -> void:
	_machine_id = machine_id
	_hot_index = randi() % 3
	_layout_card()
	visible = true
	_card_root.pivot_offset = _card_root.custom_minimum_size*0.5
	_card_root.scale = Vector2.ONE*0.85
	create_tween().tween_property(_card_root,"scale",Vector2.ONE,0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_refresh()
	SoundFX.play_one_shot(self, "ui_open", 1.0, -3.0)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.08, 0.06, 0.12, 0.62)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)

	_card_root = Control.new()
	_card_root.mouse_filter = Control.MOUSE_FILTER_STOP
	cc.add_child(_card_root)

	if _card_tex == null:
		_card_tex = TextureLoader.from_file(CARD_FRAME_PATH)
	var bg := TextureRect.new()
	bg.texture = _card_tex
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card_root.add_child(bg)

	_inner_margin = MarginContainer.new()
	_inner_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inner_margin.clip_contents = true
	_card_root.add_child(_inner_margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_inner_margin.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_override("font", BrandStyle.font_black())
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", BrandStyle.COCOA)
	header_row.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.custom_minimum_size = Vector2(44.0, 44.0)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	BrandStyle.style_button(close_btn, BrandStyle.STRAWBERRY, BrandStyle.STRAWBERRY_DARK, Color.WHITE, 22, 13)
	close_btn.pressed.connect(_close)
	header_row.add_child(close_btn)

	_stats_lbl = Label.new()
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 14)
	_stats_lbl.add_theme_color_override("font_color", BrandStyle.COCOA_SOFT)
	vbox.add_child(_stats_lbl)

	var sep := HSeparator.new()
	sep.modulate = Color(0.76, 0.56, 0.36, 0.45)
	vbox.add_child(sep)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_cards_box)

	_layout_card()


func _layout_card() -> void:
	if _card_root == null or _inner_margin == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 10.0:
		vp = Vector2(720.0, 1280.0)
	var card_w: float = minf(600.0, maxf(320.0, vp.x - 24.0))
	var card_h: float = minf(vp.y - 44.0, card_w * CARD_ASPECT)
	card_w = card_h / CARD_ASPECT
	_card_root.custom_minimum_size = Vector2(card_w, card_h)
	_inner_margin.add_theme_constant_override("margin_left", int(ceil(card_w * PAD_X_FRAC)))
	_inner_margin.add_theme_constant_override("margin_right", int(ceil(card_w * PAD_X_FRAC)))
	_inner_margin.add_theme_constant_override("margin_top", int(ceil(card_h * PAD_TOP_FRAC)))
	_inner_margin.add_theme_constant_override("margin_bottom", int(ceil(card_h * PAD_BOT_FRAC)))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 22 if card_w >= 500.0 else 18)


func _refresh() -> void:
	if _cards_box == null:
		return
	for ch in _cards_box.get_children():
		ch.queue_free()

	var m_data: Dictionary = GameState.get_machine_config(_machine_id)
	var m_title: String = str(m_data.get("title", _machine_id))
	var lvl: int = GameState.get_machine_level(_machine_id)
	var max_lvl: int = int(m_data.get("max_level", 10))
	_title_lbl.text = "%s\nNivel %d/%d" % [m_title, lvl, max_lvl]
	if _stats_lbl != null:
		var tot_spd: float = GameState.machine_speed_mult * GameState.get_machine_speed_mult(_machine_id)
		var out_qty: int = int(m_data.get("output_qty", 1)) + GameState.machine_output_bonus
		var cap_add: int = GameState.machine_cap_bonus + GameState.get_machine_cap_bonus(_machine_id)
		var auto_txt: String = " · Auto-Rep" if GameState.auto_repair_enabled else ""
		_stats_lbl.text = "Vel ×%.2f · Tanda ×%d · Cap +%d%s" % [tot_spd, out_qty, cap_add, auto_txt]

	var specs := [
		{"stat": "speed",    "code": "VEL", "bg": BrandStyle.SKY,   "lip": BrandStyle.SKY.darkened(0.32),   "name": "Velocidad", "desc": "+15% velocidad"},
		{"stat": "capacity", "code": "CAP", "bg": BrandStyle.AMBER, "lip": BrandStyle.AMBER.darkened(0.32), "name": "Capacidad", "desc": "+1 salida máx."},
		{"stat": "value",    "code": "VAL", "bg": BrandStyle.MINT,  "lip": BrandStyle.MINT_DARK,            "name": "Valor",     "desc": "+10% valor venta"},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var stat: String = str(sp["stat"])
		var is_hot: bool = (i == _hot_index)
		var price: int = GameState.get_machine_upgrade_price(_machine_id, is_hot)
		var stat_lvl: int = GameState.get_machine_stat_level(_machine_id, stat)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_bg := Color(1.0, 0.91, 0.93) if is_hot else Color(0.98, 0.94, 0.87)
		var card_border := BrandStyle.STRAWBERRY if is_hot else Color(0.76, 0.60, 0.42)
		var cst := BrandStyle.card_box(card_bg, card_border, 15, 3)
		cst.shadow_size = 2
		cst.shadow_offset = Vector2(0, 2)
		cst.content_margin_left = 10
		cst.content_margin_right = 10
		cst.content_margin_top = 12
		cst.content_margin_bottom = 12
		card.add_theme_stylebox_override("panel", cst)
		_cards_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		card.add_child(row)

		var pill := BrandStyle.make_tag_badge(str(sp["code"]), sp["bg"], sp["lip"], 44.0, 42.0, 13)
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		row.add_child(pill)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2)
		row.add_child(info)

		var title_row := HBoxContainer.new()
		title_row.add_theme_constant_override("separation", 5)
		info.add_child(title_row)

		var t_lbl := Label.new()
		t_lbl.text = "%s Nv.%d" % [str(sp["name"]), stat_lvl]
		t_lbl.add_theme_font_size_override("font_size", 16)
		t_lbl.add_theme_color_override("font_color", BrandStyle.STRAWBERRY_DARK if is_hot else BrandStyle.COCOA)
		title_row.add_child(t_lbl)

		if is_hot:
			var hot_pill := BrandStyle.make_tag_badge("-30%", BrandStyle.STRAWBERRY, BrandStyle.STRAWBERRY_DARK, 44.0, 20.0, 10)
			hot_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			title_row.add_child(hot_pill)

		var d_lbl := Label.new()
		d_lbl.text = str(sp["desc"])
		d_lbl.add_theme_font_size_override("font_size", 13)
		d_lbl.add_theme_color_override("font_color", BrandStyle.COCOA_SOFT)
		info.add_child(d_lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(92.0, 46.0)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		BrandStyle.style_button(btn, BrandStyle.MINT, BrandStyle.MINT_DARK, Color.WHITE, 16, 11)
		if lvl >= max_lvl:
			btn.text = "MÁX"
			btn.disabled = true
		else:
			btn.text = "$" + GameState.format_money(price)
			btn.disabled = GameState.money < price
			btn.pressed.connect(func() -> void:
				if GameState.buy_machine_upgrade(_machine_id, stat, is_hot):
					_hot_index = randi() % 3
					_refresh()
			)
		row.add_child(btn)


func _close() -> void:
	SoundFX.play_one_shot(self, "ui_close", 1.0, -4.0)
	visible = false
	closed.emit()
