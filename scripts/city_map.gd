extends Node3D
## Ciudad Donut — Mapa callejero casual con UI limpia, jerarquía clara y sistema visual uniforme.
## Conserva el mapa res://assets/ui/ciudad_donut_map.jpg, las posiciones de edificios y toda la lógica de GameState.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")
const MAP_ART_PATH := "res://assets/ui/ciudad_donut_map.jpg"
const MAP_ASPECT := 1344.0 / 756.0  # 16:9 vertical (756x1344)

@onready var sun_light: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var camera_rig: Node3D = $CameraRig
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var hud: CanvasLayer = $HUD

# --- Tokens de diseño unificados (Bakery Pop limpio, estilo claridad casual) ---
const SURFACE := Color(1.0, 0.976, 0.902, 0.98)       # #FFF9E6 Vanilla Cream
const SURFACE_SUBTLE := Color(1.0, 0.976, 0.902, 0.94)
const SURFACE_PRESSED := Color(0.955, 0.910, 0.800, 0.99)
const INK := BrandStyle.COCOA                          # #4A2A1E
const INK_SOFT := BrandStyle.COCOA_SOFT
const BORDER_SOFT := Color(0.290, 0.165, 0.118, 0.92)  # #4A2A1E crisp outline
const BORDER_ACTIVE := BrandStyle.GOLD
const SHADOW_SOFT := Color(0.18, 0.08, 0.04, 0.28)
const TRACK_BG := Color(0.29, 0.17, 0.12, 0.16)
const ACCENT_ENTER := BrandStyle.MINT                  # #49D08A
const ACCENT_ENTER_LIP := BrandStyle.MINT_DARK         # #228B56
const ACCENT_BUY := BrandStyle.GOLD                    # #F4A226
const ACCENT_BUY_LIP := BrandStyle.GOLD_DARK           # #B86D0D
const ACCENT_LOCKED := Color(0.84, 0.80, 0.74)
const ACCENT_LOCKED_LIP := Color(0.62, 0.56, 0.50)
const ACCENT_CITY := Color(1.0, 0.87, 0.62)
const GRASS_BG := Color(0.47, 0.78, 0.31)              # #78C850

const RADIUS_CARD := 18
const RADIUS_PILL := 99
const RADIUS_BTN := 12

const BRANCHES := [
	{
		"id": "donuts_1",
		"name": "La Donutería",
		"short": "Donut",
		"config": "res://data/factory_config.json",
		"price": 0,
		"icon": "donut",
		"accent": Color(0.97, 0.46, 0.64),
		"hitbox": Rect2(0.03, 0.20, 0.51, 0.26),
		"badge_uv": Vector2(0.24, 0.476),
	},
	{
		"id": "donuts_2",
		"name": "Heladería Pop",
		"short": "Helado",
		"config": "res://data/branches/heladeria_2.json",
		"price": 500000,
		"icon": "icecream",
		"accent": Color(0.66, 0.50, 0.88),
		"hitbox": Rect2(0.46, 0.36, 0.52, 0.30),
		"badge_uv": Vector2(0.76, 0.680),
	},
	{
		"id": "donuts_3",
		"name": "Chocolatería Real",
		"short": "Choco",
		"config": "res://data/branches/chocolateria_3.json",
		"price": 2500000,
		"icon": "choco",
		"accent": Color(0.32, 0.48, 0.78),
		"hitbox": Rect2(0.02, 0.54, 0.53, 0.30),
		"badge_uv": Vector2(0.255, 0.856),
	},
]

var _pad_totals: Dictionary = {}
var _scroll: ScrollContainer = null
var _map_stage: Control = null
var _map_tex_rect: TextureRect = null
var _fx_layer: _SparkleFx = null
var _shop_widgets: Array[Dictionary] = []
var _dock_buttons: Dictionary = {}

var _money_lbl: Label = null
var _shops_lbl: Label = null
var _level_sum_lbl: Label = null
var _emp_title_lbl: Label = null
var _emp_pct_lbl: Label = null
var _emp_bonus_lbl: Label = null
var _emp_bar_fill: Panel = null
var _emp_bar_bg: Control = null
var _mission_lbl: Label = null
var _quick_btn: Button = null
var _quick_btn_lbl: Label = null
var _music_btn: Button = null
var _settings_overlay: Control = null
var _sfx_toggle_btn: Button = null
var _mus_toggle_btn: Button = null
var _gfx_btn: Button = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _transition_rect: ColorRect = null

var _entering: bool = false
var _time: float = 0.0
var _last_vp: Vector2 = Vector2.ZERO
var _initial_scroll_done: bool = false


func _ready() -> void:
	# Desactivamos la escena 3D residual de city_map.tscn para ahorrar GPU y batería.
	if sun_light != null:
		sun_light.visible = false
	if camera != null:
		camera.current = false
	RenderingServer.set_default_clear_color(GRASS_BG)

	_load_pad_totals()
	_build_root_ui()
	_layout_map(true)
	_refresh_all()
	GameState.play_music("donuts_1", -9.5)


func _load_pad_totals() -> void:
	for b in BRANCHES:
		var bid: String = str(b["id"])
		var path: String = str(b["config"])
		var total: int = 12
		if FileAccess.file_exists(path):
			var f := FileAccess.open(path, FileAccess.READ)
			if f != null:
				var parsed: Variant = JSON.parse_string(f.get_as_text())
				if parsed is Dictionary:
					var pads: Array = parsed.get("pads", [])
					if pads.size() > 0:
						total = pads.size()
		_pad_totals[bid] = total


func _get_branch_stats(b: Dictionary) -> Dictionary:
	var bid: String = str(b["id"])
	var unlocked: bool = GameState.is_branch_unlocked(bid)
	var price: int = int(b["price"])
	var total_pads: int = maxi(1, int(_pad_totals.get(bid, 12)))

	var pads_count: int = 0
	var mach_sum: int = 0
	var trim_lv: int = 1
	var ws_lv: int = 1
	var wc_lv: int = 1

	if bid == GameState.current_branch_id:
		pads_count = GameState.purchased_pads.size()
		for k in GameState.machine_levels.keys():
			var mv: Variant = GameState.machine_levels[k]
			mach_sum += int(mv.get("total", 0)) if mv is Dictionary else int(mv)
		trim_lv = GameState.trimmer_level
		ws_lv = GameState.worker_speed_level
		wc_lv = GameState.worker_carry_level
	else:
		var snap: Dictionary = GameState.branch_states.get(bid, {})
		var arr: Array = snap.get("purchased_pads", [])
		pads_count = arr.size()
		var ml: Dictionary = snap.get("machine_levels", {})
		for k in ml.keys():
			var mv2: Variant = ml[k]
			mach_sum += int(mv2.get("total", 0)) if mv2 is Dictionary else int(mv2)
		trim_lv = clampi(int(snap.get("trimmer_level", 1)), 1, GameState.MAX_TRIMMER_LEVEL)
		ws_lv = clampi(int(snap.get("worker_speed_level", 1)), 1, GameState.MAX_WORKER_LEVEL)
		wc_lv = clampi(int(snap.get("worker_carry_level", 1)), 1, GameState.MAX_WORKER_LEVEL)

	var lv: int = 1 + pads_count + mach_sum + (trim_lv - 1) + (ws_lv - 1) + (wc_lv - 1)
	var pad_pct: float = clampf(float(pads_count) / float(total_pads), 0.0, 1.0)
	return {
		"unlocked": unlocked,
		"price": price,
		"can_buy": (not unlocked) and GameState.money >= price,
		"pads_count": pads_count,
		"total_pads": total_pads,
		"level": lv,
		"pct": pad_pct,
	}


# --- Helpers de estilo unificado ---

func _soft_surface(bg: Color = SURFACE, border: Color = BORDER_SOFT, radius: int = RADIUS_CARD, border_w: int = 3, shadow: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = border_w
	s.border_width_right = border_w
	s.border_width_top = border_w
	s.border_width_bottom = border_w + (3 if border_w >= 2 else 0)
	s.set_corner_radius_all(radius)
	if shadow > 0:
		s.shadow_color = SHADOW_SOFT
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 4)
	return s


func _tactile_button(bg: Color, lip_col: Color, radius: int = RADIUS_BTN, lip: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = lip_col
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 2 + lip
	s.set_corner_radius_all(radius)
	return s


func _make_label(txt: String, size: int, col: Color = INK, bold_black: bool = true) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	var f: FontFile = BrandStyle.font_black() if bold_black else BrandStyle.font_bold()
	if f != null:
		l.add_theme_font_override("font", f)
	return l


func _apply_subtle_shadow(lbl: Label, col: Color = Color(0.10, 0.24, 0.14, 0.45)) -> void:
	lbl.add_theme_color_override("font_shadow_color", col)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 1)


func _build_root_ui() -> void:
	var bg := ColorRect.new()
	bg.color = GRASS_BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(bg)

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = false
	hud.add_child(_scroll)

	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(center_wrap)

	_map_stage = Control.new()
	_map_stage.mouse_filter = Control.MOUSE_FILTER_PASS
	center_wrap.add_child(_map_stage)

	_map_tex_rect = TextureRect.new()
	_map_tex_rect.texture = TextureLoader.from_file(MAP_ART_PATH)
	_map_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_map_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_stage.add_child(_map_tex_rect)

	_fx_layer = _SparkleFx.new()
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_stage.add_child(_fx_layer)

	_build_shop_overlays()
	_build_top_hud()
	_build_bottom_area()
	_build_toast()
	_build_settings_popup()

	_transition_rect = ColorRect.new()
	_transition_rect.color = Color(1.0, 0.97, 0.92, 0.0)
	_transition_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_transition_rect)


# --- Indicadores compactos e integrados de cada negocio ---

func _build_shop_overlays() -> void:
	for b in BRANCHES:
		# Hitbox táctil invisible sobre todo el edificio + chef (sin alterar posiciones ni tamaños).
		var hit_btn := Button.new()
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		hit_btn.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		hit_btn.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		hit_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		hit_btn.pressed.connect(_on_branch_clicked.bind(b))
		_map_stage.add_child(hit_btn)

		# Tarjeta única compacta: icono + nombre + Nv.X + micro-barra + botón principal uniforme.
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(204.0, 72.0)
		card.size = Vector2(204.0, 72.0)
		card.pivot_offset = Vector2(102.0, 36.0)
		var cs := _soft_surface(SURFACE, BORDER_SOFT, RADIUS_CARD, 2, 6)
		cs.content_margin_left = 10
		cs.content_margin_right = 10
		cs.content_margin_top = 7
		cs.content_margin_bottom = 8
		card.add_theme_stylebox_override("panel", cs)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		_map_stage.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 5)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)

		# Fila superior: icono pequeño + nombre del negocio + nivel discreto
		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 5)
		top_row.alignment = BoxContainer.ALIGNMENT_CENTER
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_row)

		var ic := BrandStyle.make_icon_rect("icon_" + str(b["icon"]), 24.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_row.add_child(ic)

		var name_lbl := _make_label(str(b["name"]), 12, INK, true)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(name_lbl)

		var lv_lbl := _make_label("Nv.1", 11, INK_SOFT, false)
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(lv_lbl)

		# Micro-barra de progreso integrada (3 px, discreta)
		var bar_bg := Panel.new()
		bar_bg.custom_minimum_size = Vector2(0.0, 4.0)
		var bgs := StyleBoxFlat.new()
		bgs.bg_color = TRACK_BG
		bgs.set_corner_radius_all(2)
		bar_bg.add_theme_stylebox_override("panel", bgs)
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(bar_bg)

		var bar_fill := Panel.new()
		bar_fill.position = Vector2.ZERO
		bar_fill.size = Vector2(24.0, 4.0)
		var bfs := StyleBoxFlat.new()
		bfs.bg_color = b["accent"]
		bfs.set_corner_radius_all(2)
		bar_fill.add_theme_stylebox_override("panel", bfs)
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.add_child(bar_fill)

		# Botón principal uniforme (Entrar / Abrir · $precio)
		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(0.0, 30.0)
		act_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		act_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		act_btn.pressed.connect(_on_branch_clicked.bind(b))
		vb.add_child(act_btn)
		BrandStyle.add_specular_shine(act_btn, 8, 0.25)

		var act_lbl := _make_label("Entrar", 13, Color.WHITE, true)
		act_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		act_lbl.offset_bottom = -2.0
		act_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_apply_subtle_shadow(act_lbl)
		act_btn.add_child(act_lbl)

		_shop_widgets.append({
			"data": b,
			"hit_btn": hit_btn,
			"card": card,
			"icon": ic,
			"lv_lbl": lv_lbl,
			"bar_bg": bar_bg,
			"bar_fill": bar_fill,
			"act_btn": act_btn,
			"act_lbl": act_lbl,
		})


# --- HUD superior compacto con jerarquía clara (principal -> secundario) ---

func _build_top_hud() -> void:
	var top_root := VBoxContainer.new()
	top_root.anchor_left = 0.0
	top_root.anchor_right = 1.0
	top_root.offset_left = 14.0
	top_root.offset_right = -14.0
	top_root.offset_top = 14.0
	top_root.add_theme_constant_override("separation", 8)
	top_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top_root)

	# Fila 1: Dinero (principal) | Resumen compacto | Música | Ajustes
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	row1.alignment = BoxContainer.ALIGNMENT_CENTER
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_root.add_child(row1)

	# Pill Dinero protagonista en crema limpio con moneda dorada
	var money_panel := PanelContainer.new()
	money_panel.custom_minimum_size = Vector2(148.0, 46.0)
	var mps := _soft_surface(SURFACE, BORDER_SOFT, RADIUS_PILL, 2, 6)
	mps.content_margin_left = 7
	mps.content_margin_right = 14
	mps.content_margin_top = 5
	mps.content_margin_bottom = 5
	money_panel.add_theme_stylebox_override("panel", mps)
	row1.add_child(money_panel)

	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_panel.add_child(mrow)

	var coin_ic := BrandStyle.make_icon_rect("icon_coin", 34.0)
	coin_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(coin_ic)

	_money_lbl = _make_label("0", 21, INK, true)
	_money_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mrow.add_child(_money_lbl)

	# Espaciador flexible para mantener limpio el centro superior
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.add_child(spacer)

	# Pill secundaria agrupada: sucursales (3/3) y nivel total (Nv.167)
	var stats_panel := PanelContainer.new()
	stats_panel.custom_minimum_size = Vector2(0.0, 46.0)
	var sps := _soft_surface(SURFACE_SUBTLE, BORDER_SOFT, RADIUS_PILL, 2, 4)
	sps.content_margin_left = 11
	sps.content_margin_right = 12
	sps.content_margin_top = 5
	sps.content_margin_bottom = 5
	stats_panel.add_theme_stylebox_override("panel", sps)
	row1.add_child(stats_panel)

	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	srow.alignment = BoxContainer.ALIGNMENT_CENTER
	stats_panel.add_child(srow)

	var st_ic := BrandStyle.make_icon_rect("icon_city", 24.0)
	st_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(st_ic)
	_shops_lbl = _make_label("1/3", 14, INK, true)
	srow.add_child(_shops_lbl)

	var dot := _make_label("·", 14, INK_SOFT, true)
	srow.add_child(dot)

	var star_ic := BrandStyle.make_icon_rect("icon_star", 22.0)
	star_ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(star_ic)
	_level_sum_lbl = _make_label("Nv.1", 14, INK, true)
	srow.add_child(_level_sum_lbl)

	# Botones utilitarios uniformes (44x44): música y ajustes en un solo sitio
	_music_btn = _make_round_icon_button("music", func() -> void:
		GameState.music_muted = not GameState.music_muted
		GameState.apply_audio_settings()
		SoundFX.play_one_shot(self, "ui_open" if not GameState.music_muted else "ui_close", 1.0, -4.0)
		_refresh_all()
	)
	_music_btn.name = "MusicBtn"
	row1.add_child(_music_btn)

	var gear_btn := _make_round_icon_button("gear", _toggle_settings)
	gear_btn.name = "SettingsBtn"
	row1.add_child(gear_btn)

	# Fila 2: Barra compacta de Imperio + acceso rápido discreto (sin tapar el mapa)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_root.add_child(row2)

	var emp_panel := PanelContainer.new()
	emp_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emp_panel.custom_minimum_size = Vector2(0.0, 34.0)
	var eps := _soft_surface(SURFACE_SUBTLE, BORDER_SOFT, RADIUS_PILL, 1, 4)
	eps.content_margin_left = 12
	eps.content_margin_right = 12
	eps.content_margin_top = 4
	eps.content_margin_bottom = 4
	emp_panel.add_theme_stylebox_override("panel", eps)
	row2.add_child(emp_panel)

	var erow := HBoxContainer.new()
	erow.add_theme_constant_override("separation", 8)
	erow.alignment = BoxContainer.ALIGNMENT_CENTER
	emp_panel.add_child(erow)

	_emp_title_lbl = _make_label("Imperio 1", 12, INK, true)
	erow.add_child(_emp_title_lbl)

	var ebg := Panel.new()
	ebg.custom_minimum_size = Vector2(80.0, 8.0)
	ebg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ebg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ebgs := StyleBoxFlat.new()
	ebgs.bg_color = TRACK_BG
	ebgs.set_corner_radius_all(4)
	ebg.add_theme_stylebox_override("panel", ebgs)
	erow.add_child(ebg)
	_emp_bar_bg = ebg

	_emp_bar_fill = Panel.new()
	_emp_bar_fill.position = Vector2.ZERO
	_emp_bar_fill.size = Vector2(24.0, 8.0)
	var ebfs := StyleBoxFlat.new()
	ebfs.bg_color = ACCENT_ENTER
	ebfs.set_corner_radius_all(4)
	_emp_bar_fill.add_theme_stylebox_override("panel", ebfs)
	ebg.add_child(_emp_bar_fill)

	_emp_pct_lbl = _make_label("0%", 12, INK, true)
	erow.add_child(_emp_pct_lbl)

	_emp_bonus_lbl = _make_label("+0%", 12, ACCENT_ENTER_LIP, true)
	erow.add_child(_emp_bonus_lbl)

	# Acceso rápido discreto ("Jugar" / "Abrir") alineado en la fila superior
	_quick_btn = Button.new()
	_quick_btn.custom_minimum_size = Vector2(82.0, 34.0)
	_quick_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_quick_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_quick_btn.pressed.connect(_on_quick_jump_pressed)
	_quick_btn_lbl = _make_label("Jugar ›", 13, Color.WHITE, true)
	_quick_btn_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quick_btn_lbl.offset_bottom = -2.0
	_quick_btn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_quick_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_quick_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_subtle_shadow(_quick_btn_lbl)
	_quick_btn.add_child(_quick_btn_lbl)
	BrandStyle.add_specular_shine(_quick_btn, 10, 0.25)
	row2.add_child(_quick_btn)


func _make_round_icon_button(icon_kind: String, cb: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(44.0, 44.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _soft_surface(SURFACE, BORDER_SOFT, RADIUS_PILL, 2, 4))
	btn.add_theme_stylebox_override("hover", _soft_surface(Color.WHITE, BORDER_ACTIVE, RADIUS_PILL, 2, 5))
	btn.add_theme_stylebox_override("pressed", _soft_surface(SURFACE_PRESSED, BORDER_SOFT, RADIUS_PILL, 2, 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(cb)

	var ic := BrandStyle.make_icon_rect("icon_" + icon_kind, 26.0)
	ic.name = "Icon"
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 8.0
	ic.offset_top = 8.0
	ic.offset_right = -8.0
	ic.offset_bottom = -8.0
	btn.add_child(ic)
	return btn


# --- Zona inferior: misión discreta + dock uniforme de 4 botones ---

func _build_bottom_area() -> void:
	var bottom_root := VBoxContainer.new()
	bottom_root.anchor_left = 0.0
	bottom_root.anchor_right = 1.0
	bottom_root.anchor_top = 1.0
	bottom_root.anchor_bottom = 1.0
	bottom_root.offset_left = 14.0
	bottom_root.offset_right = -14.0
	bottom_root.offset_top = -54.0
	bottom_root.offset_bottom = -18.0
	bottom_root.add_theme_constant_override("separation", 8)
	bottom_root.alignment = BoxContainer.ALIGNMENT_END
	bottom_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom_root)

	# Pill sutil con la misión activa (secundaria, centrada, sin robar protagonismo)
	var m_wrap := HBoxContainer.new()
	m_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	m_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_root.add_child(m_wrap)

	var m_pill := PanelContainer.new()
	var ms := _soft_surface(SURFACE_SUBTLE, BORDER_SOFT, RADIUS_PILL, 1, 3)
	ms.content_margin_left = 12
	ms.content_margin_right = 12
	ms.content_margin_top = 3
	ms.content_margin_bottom = 3
	m_pill.add_theme_stylebox_override("panel", ms)
	m_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_wrap.add_child(m_pill)

	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m_pill.add_child(mrow)

	var mic := _CleanIcon.new()
	mic.icon_kind = "flag"
	mic.custom_minimum_size = Vector2(14.0, 14.0)
	mic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mrow.add_child(mic)

	_mission_lbl = _make_label("Misión", 12, INK_SOFT, false)
	mrow.add_child(_mission_lbl)


func _make_dock_button(key: String, label_txt: String, icon_kind: String, is_active: bool, cb: Callable) -> Button:
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0.0, 56.0)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var bg: Color = ACCENT_CITY if is_active else Color(1.0, 1.0, 1.0, 0.0)
	var brd: Color = Color(0.92, 0.62, 0.24, 0.55) if is_active else Color(0.0, 0.0, 0.0, 0.0)
	btn.add_theme_stylebox_override("normal", _soft_surface(bg, brd, 14, 1 if is_active else 0, 0))
	btn.add_theme_stylebox_override("hover", _soft_surface(ACCENT_CITY if is_active else Color(0.96, 0.92, 0.85, 0.9), brd, 14, 1 if is_active else 0, 0))
	btn.add_theme_stylebox_override("pressed", _soft_surface(SURFACE_PRESSED, BORDER_SOFT, 14, 1, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.pressed.connect(cb)

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_top = 5.0
	vb.offset_bottom = -4.0
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)

	var ic := BrandStyle.make_icon_rect("icon_" + icon_kind, 32.0)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(ic)

	var lbl := _make_label(label_txt, 11, INK if is_active else INK_SOFT, is_active)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	_dock_buttons[key] = btn
	return btn


func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.anchor_top = 1.0
	_toast_panel.anchor_bottom = 1.0
	_toast_panel.offset_left = -220.0
	_toast_panel.offset_right = 220.0
	_toast_panel.offset_top = -172.0
	_toast_panel.offset_bottom = -132.0
	var ts := _soft_surface(SURFACE, BORDER_SOFT, RADIUS_PILL, 2, 6)
	ts.content_margin_left = 16
	ts.content_margin_right = 16
	_toast_panel.add_theme_stylebox_override("panel", ts)
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_toast_panel)

	_toast_lbl = _make_label("", 13, INK, true)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_lbl)


func _build_settings_popup() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	hud.add_child(_settings_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.18, 0.12, 0.08, 0.42)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -165.0
	card.offset_right = 165.0
	card.offset_top = -136.0
	card.offset_bottom = 136.0
	var cs := _soft_surface(SURFACE, BORDER_SOFT, 22, 2, 10)
	cs.content_margin_left = 20
	cs.content_margin_right = 20
	cs.content_margin_top = 18
	cs.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", cs)
	_settings_overlay.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var head := _make_label("Ajustes", 20, INK, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(head)

	_mus_toggle_btn = Button.new()
	_mus_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_mus_toggle_btn.pressed.connect(func() -> void:
		GameState.music_muted = not GameState.music_muted
		GameState.apply_audio_settings()
		_refresh_all()
	)
	vb.add_child(_mus_toggle_btn)

	_sfx_toggle_btn = Button.new()
	_sfx_toggle_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_sfx_toggle_btn.pressed.connect(func() -> void:
		GameState.sfx_muted = not GameState.sfx_muted
		GameState.apply_audio_settings()
		_refresh_all()
	)
	vb.add_child(_sfx_toggle_btn)

	_gfx_btn = Button.new()
	_gfx_btn.custom_minimum_size = Vector2(0.0, 44.0)
	_gfx_btn.pressed.connect(func() -> void:
		GameState.gfx_quality = (GameState.gfx_quality + 1) % 3
		GameState.apply_graphics_quality()
		GameState.save_game()
		_refresh_all()
	)
	vb.add_child(_gfx_btn)

	var close_btn := Button.new()
	close_btn.text = "Cerrar"
	close_btn.custom_minimum_size = Vector2(0.0, 44.0)
	close_btn.add_theme_stylebox_override("normal", _tactile_button(BrandStyle.STRAWBERRY, BrandStyle.STRAWBERRY_DARK, RADIUS_BTN, 3))
	close_btn.add_theme_stylebox_override("hover", _tactile_button(BrandStyle.STRAWBERRY.lightened(0.07), BrandStyle.STRAWBERRY_DARK, RADIUS_BTN, 3))
	close_btn.add_theme_stylebox_override("pressed", _tactile_button(BrandStyle.STRAWBERRY.darkened(0.06), BrandStyle.STRAWBERRY_DARK, RADIUS_BTN, 1))
	close_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	close_btn.add_theme_color_override("font_color", Color.WHITE)
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.pressed.connect(_toggle_settings)
	vb.add_child(close_btn)


func _toggle_settings() -> void:
	if _settings_overlay == null:
		return
	_settings_overlay.visible = not _settings_overlay.visible
	SoundFX.play_one_shot(self, "ui_open" if _settings_overlay.visible else "ui_close", 1.0, -4.0)
	_refresh_all()


func _refresh_all() -> void:
	var unlocked_cnt: int = 0
	var lv_sum: int = 0
	var total_pct_sum: float = 0.0
	var next_buy_branch: Dictionary = {}

	for w in _shop_widgets:
		var b: Dictionary = w["data"]
		var st: Dictionary = _get_branch_stats(b)
		var unlocked: bool = bool(st["unlocked"])
		var can_buy: bool = bool(st["can_buy"])
		var price: int = int(st["price"])
		var lv: int = int(st["level"])
		var pct: float = float(st["pct"])

		if unlocked:
			unlocked_cnt += 1
			total_pct_sum += pct
		elif next_buy_branch.is_empty():
			next_buy_branch = b
		lv_sum += lv

		(w["lv_lbl"] as Label).text = "Nv.%d" % lv
		var bar_bg: Control = w["bar_bg"]
		var bar_w: float = maxf(60.0, bar_bg.size.x)
		var fill_w: float = 0.0 if (not unlocked or pct <= 0.01) else maxf(8.0, bar_w * pct)
		(w["bar_fill"] as Panel).size = Vector2(fill_w, 4.0)

		var act_btn: Button = w["act_btn"]
		var act_lbl: Label = w["act_lbl"]
		var ic := w["icon"] as TextureRect
		if unlocked:
			act_btn.add_theme_stylebox_override("normal", _tactile_button(ACCENT_ENTER, ACCENT_ENTER_LIP, RADIUS_BTN, 4))
			act_btn.add_theme_stylebox_override("hover", _tactile_button(ACCENT_ENTER.lightened(0.08), ACCENT_ENTER_LIP, RADIUS_BTN, 4))
			act_btn.add_theme_stylebox_override("pressed", _tactile_button(ACCENT_ENTER.darkened(0.08), ACCENT_ENTER_LIP, RADIUS_BTN, 1))
			act_lbl.text = "Entrar"
			act_lbl.add_theme_color_override("font_color", Color.WHITE)
			_apply_subtle_shadow(act_lbl)
			if ic != null:
				ic.modulate = Color(1.0, 1.0, 1.0, 1.0)
		else:
			var btn_col: Color = ACCENT_BUY if can_buy else ACCENT_LOCKED
			var btn_lip: Color = ACCENT_BUY_LIP if can_buy else ACCENT_LOCKED_LIP
			act_btn.add_theme_stylebox_override("normal", _tactile_button(btn_col, btn_lip, RADIUS_BTN, 4))
			act_btn.add_theme_stylebox_override("hover", _tactile_button(btn_col.lightened(0.08), btn_lip, RADIUS_BTN, 4))
			act_btn.add_theme_stylebox_override("pressed", _tactile_button(btn_col.darkened(0.08), btn_lip, RADIUS_BTN, 1))
			act_lbl.text = "Abrir · $%s" % GameState.format_money(price) if can_buy else "$%s" % GameState.format_money(price)
			act_lbl.add_theme_color_override("font_color", INK)
			act_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			if ic != null:
				ic.modulate = Color(0.75, 0.72, 0.68, 0.80) if not can_buy else Color(1.0, 1.0, 1.0, 1.0)

	if _money_lbl != null:
		_money_lbl.text = GameState.format_money(GameState.money)
	if _shops_lbl != null:
		_shops_lbl.text = "%d/%d" % [unlocked_cnt, BRANCHES.size()]
	if _level_sum_lbl != null:
		_level_sum_lbl.text = "Nv.%d" % lv_sum

	var emp_mult: float = GameState.get_empire_bonus_mult()
	var emp_pct: int = int(round((emp_mult - 1.0) * 100.0))
	var global_pct: float = clampf(total_pct_sum / float(BRANCHES.size()), 0.0, 1.0)
	if _emp_title_lbl != null:
		_emp_title_lbl.text = "Imperio %d" % unlocked_cnt
	if _emp_pct_lbl != null:
		_emp_pct_lbl.text = "%d%%" % int(round(global_pct * 100.0))
	if _emp_bonus_lbl != null:
		_emp_bonus_lbl.text = "+%d%%" % emp_pct
		_emp_bonus_lbl.visible = emp_pct > 0
	if _emp_bar_fill != null and _emp_bar_bg != null:
		var bw: float = maxf(0.0, _emp_bar_bg.size.x * global_pct)
		_emp_bar_fill.size = Vector2(maxf(8.0, bw) if global_pct > 0.01 else 0.0, 8.0)

	if _mission_lbl != null:
		var m_info: Dictionary = GameState.get_current_mission()
		var m_target: int = maxi(1, int(m_info.get("target", 1)))
		var m_prog: int = clampi(int(m_info.get("progress", 0)), 0, m_target)
		var m_lbl_txt: String = str(m_info.get("label", "Listo"))
		_mission_lbl.text = "%s · %d/%d" % [m_lbl_txt, m_prog, m_target]

	if _music_btn != null:
		var mic := _music_btn.get_node_or_null("Icon") as TextureRect
		if mic != null:
			mic.modulate = Color(0.55, 0.50, 0.48, 0.55) if GameState.music_muted else Color(1.0, 1.0, 1.0, 1.0)

	if _quick_btn != null and _quick_btn_lbl != null:
		var can_unlock_next: bool = (not next_buy_branch.is_empty()) and GameState.money >= int(next_buy_branch["price"])
		var q_col: Color = ACCENT_BUY if can_unlock_next else ACCENT_ENTER
		var q_lip: Color = ACCENT_BUY_LIP if can_unlock_next else ACCENT_ENTER_LIP
		_quick_btn.add_theme_stylebox_override("normal", _tactile_button(q_col, q_lip, RADIUS_PILL, 3))
		_quick_btn.add_theme_stylebox_override("hover", _tactile_button(q_col.lightened(0.08), q_lip, RADIUS_PILL, 3))
		_quick_btn.add_theme_stylebox_override("pressed", _tactile_button(q_col.darkened(0.08), q_lip, RADIUS_PILL, 1))
		_quick_btn_lbl.text = "Abrir ›" if can_unlock_next else "Jugar ›"
		_quick_btn_lbl.add_theme_color_override("font_color", INK if can_unlock_next else Color.WHITE)
		_quick_btn_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0) if can_unlock_next else Color(0.10, 0.24, 0.14, 0.45))

	if _mus_toggle_btn != null:
		_style_settings_btn(_mus_toggle_btn, "Música: " + ("Apagada" if GameState.music_muted else "Encendida"), not GameState.music_muted)
	if _sfx_toggle_btn != null:
		_style_settings_btn(_sfx_toggle_btn, "Sonidos: " + ("Apagados" if GameState.sfx_muted else "Encendidos"), not GameState.sfx_muted)
	if _gfx_btn != null:
		var gnames := ["Rápida", "Media", "Alta"]
		_gfx_btn.text = "Gráficos: " + gnames[clampi(GameState.gfx_quality, 0, 2)]
		_gfx_btn.add_theme_stylebox_override("normal", _tactile_button(BrandStyle.SKY, BrandStyle.SKY.darkened(0.24), RADIUS_BTN, 3))
		_gfx_btn.add_theme_stylebox_override("hover", _tactile_button(BrandStyle.SKY.lightened(0.07), BrandStyle.SKY.darkened(0.24), RADIUS_BTN, 3))
		_gfx_btn.add_theme_stylebox_override("pressed", _tactile_button(BrandStyle.SKY.darkened(0.08), BrandStyle.SKY.darkened(0.24), RADIUS_BTN, 1))
		_gfx_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_gfx_btn.add_theme_color_override("font_color", Color.WHITE)
		_gfx_btn.add_theme_font_size_override("font_size", 15)


func _style_settings_btn(btn: Button, txt: String, is_on: bool) -> void:
	var bg: Color = ACCENT_ENTER if is_on else ACCENT_LOCKED
	var lip: Color = ACCENT_ENTER_LIP if is_on else ACCENT_LOCKED_LIP
	btn.text = txt
	btn.add_theme_stylebox_override("normal", _tactile_button(bg, lip, RADIUS_BTN, 3))
	btn.add_theme_stylebox_override("hover", _tactile_button(bg.lightened(0.07), lip, RADIUS_BTN, 3))
	btn.add_theme_stylebox_override("pressed", _tactile_button(bg.darkened(0.08), lip, RADIUS_BTN, 1))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color.WHITE if is_on else INK)
	btn.add_theme_font_size_override("font_size", 15)


func _layout_map(force_scroll: bool = false) -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x <= 10.0 or vp.y <= 10.0:
		return
	_last_vp = vp

	var map_w: float = vp.x
	var map_h: float = map_w * MAP_ASPECT
	if vp.x > vp.y * 0.96:
		map_w = maxf(480.0, vp.y * 0.72)
		map_h = map_w * MAP_ASPECT

	_map_stage.custom_minimum_size = Vector2(map_w, map_h)
	_map_stage.size = Vector2(map_w, map_h)
	_map_tex_rect.position = Vector2.ZERO
	_map_tex_rect.size = Vector2(map_w, map_h)
	_fx_layer.position = Vector2.ZERO
	_fx_layer.size = Vector2(map_w, map_h)

	for w in _shop_widgets:
		var b: Dictionary = w["data"]
		var hb: Rect2 = b["hitbox"]
		var hit_btn: Button = w["hit_btn"]
		hit_btn.position = Vector2(hb.position.x * map_w, hb.position.y * map_h)
		hit_btn.size = Vector2(hb.size.x * map_w, hb.size.y * map_h)

		var card: Control = w["card"]
		var buv: Vector2 = b["badge_uv"]
		card.position = Vector2(
			clampf(buv.x * map_w - card.size.x * 0.5, 12.0, map_w - card.size.x - 12.0),
			buv.y * map_h - card.size.y * 0.5
		)

	if force_scroll or not _initial_scroll_done:
		_initial_scroll_done = true
		call_deferred("_apply_initial_scroll", map_h, vp.y)

	call_deferred("_refresh_all")


func _apply_initial_scroll(map_h: float, vp_y: float) -> void:
	if _scroll == null:
		return
	var excess: float = maxf(0.0, map_h - vp_y)
	if excess > 0.0:
		_scroll.scroll_vertical = int(round(excess * 0.36))
	else:
		_scroll.scroll_vertical = 0


func _process(delta: float) -> void:
	_time += delta
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp != _last_vp:
		_layout_map(false)

	if _fx_layer != null:
		_fx_layer.t = _time
		_fx_layer.queue_redraw()


func _on_quick_jump_pressed() -> void:
	for b in BRANCHES:
		var bid: String = str(b["id"])
		if not GameState.is_branch_unlocked(bid) and GameState.money >= int(b["price"]):
			_on_branch_clicked(b)
			return
	_on_branch_clicked(BRANCHES[0])


func _on_branch_clicked(b: Dictionary) -> void:
	if _entering:
		return
	var bid: String = str(b["id"])
	if GameState.is_branch_unlocked(bid):
		SoundFX.play_one_shot(self, "ui_open", 1.0, -3.0)
		_bounce_card(bid)
		_enter_branch(b)
		return

	var price: int = int(b["price"])
	if GameState.unlock_branch(bid, price):
		SoundFX.play_one_shot(self, "upgrade", 1.0, -2.0)
		_bounce_card(bid)
		_refresh_all()
		_show_toast("¡Abierta %s! Bono Imperio activo." % str(b["name"]))
	else:
		SoundFX.play_one_shot(self, "ui_close", 0.85, -4.0)
		_show_toast("Necesitas $%s para abrir %s" % [GameState.format_money(price), str(b["name"])])


func _bounce_card(bid: String) -> void:
	for w in _shop_widgets:
		if str(w["data"]["id"]) == bid:
			var card: Control = w["card"]
			var tw := create_tween()
			tw.tween_property(card, "scale", Vector2(1.06, 1.06), 0.08).set_trans(Tween.TRANS_QUAD)
			tw.tween_property(card, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)
			return


func _enter_branch(b: Dictionary) -> void:
	_entering = true
	GameState.enter_branch(str(b["id"]), str(b.get("name", "La Donutería")))
	var tw := create_tween()
	tw.tween_property(_transition_rect, "color:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		get_tree().change_scene_to_file("res://scenes/ui/loading_screen.tscn")
	)


func _show_toast(msg: String) -> void:
	if _toast_panel == null or _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_toast_panel):
			_toast_panel.visible = false
	)


# --- Destellos suaves y discretos sobre el mapa ---

class _SparkleFx extends Control:
	var t: float = 0.0
	const SPOTS := [
		Vector2(0.17, 0.22), Vector2(0.39, 0.27),
		Vector2(0.73, 0.37), Vector2(0.89, 0.45),
		Vector2(0.14, 0.56), Vector2(0.36, 0.61),
	]

	func _draw() -> void:
		for i in range(SPOTS.size()):
			var uv: Vector2 = SPOTS[i]
			var ph: float = fposmod(t * 0.55 + float(i) * 0.41, 1.0)
			var a: float = sin(ph * PI)
			if a < 0.14:
				continue
			var pos := Vector2(uv.x * size.x, uv.y * size.y - ph * 8.0)
			var r: float = (4.5 + float(i % 2) * 1.8) * a
			var col := Color(1.0, 0.98, 0.84, a * 0.58)
			draw_line(pos + Vector2(-r, 0), pos + Vector2(r, 0), col, 2.0)
			draw_line(pos + Vector2(0, -r), pos + Vector2(0, r), col, 2.0)
			draw_circle(pos, r * 0.24, Color(1.0, 1.0, 1.0, a * 0.72))


# --- Iconografía vectorial limpia y consistente ---

class _CleanIcon extends Control:
	var icon_kind: String = "coin"
	const OUT := Color(0.30, 0.17, 0.13, 0.78)

	func _draw() -> void:
		var c := size * 0.5
		var r: float = minf(size.x, size.y) * 0.44
		var lw: float = clampf(r * 0.14, 1.4, 2.4)
		match icon_kind:
			"coin":
				draw_circle(c, r, Color(0.76, 0.50, 0.08))
				draw_circle(c, r * 0.86, Color(0.99, 0.80, 0.20))
				draw_circle(c, r * 0.62, Color(0.90, 0.62, 0.10))
				draw_circle(c, r * 0.50, Color(1.0, 0.88, 0.34))
				var gm := PackedVector2Array([
					c + Vector2(0.0, -r * 0.30),
					c + Vector2(r * 0.22, 0.0),
					c + Vector2(0.0, r * 0.30),
					c + Vector2(-r * 0.22, 0.0),
				])
				draw_colored_polygon(gm, Color(0.82, 0.54, 0.08))
				draw_arc(c, r * 0.72, -2.55, -1.55, 8, Color(1.0, 1.0, 0.88, 0.80), maxf(1.4, r * 0.11))
			"donut":
				draw_circle(c, r, Color(0.86, 0.56, 0.28))
				draw_circle(c, r * 0.88, Color(0.97, 0.48, 0.68))
				draw_circle(c, r * 0.33, Color(1.0, 0.96, 0.90))
				draw_arc(c, r * 0.33, 0.0, TAU, 16, Color(0.78, 0.36, 0.52, 0.55), lw * 0.7)
				draw_circle(c + Vector2(-r * 0.42, -r * 0.28), r * 0.11, Color(1.0, 0.92, 0.30))
				draw_circle(c + Vector2(r * 0.42, -r * 0.18), r * 0.11, Color(0.38, 0.88, 1.0))
				draw_circle(c + Vector2(r * 0.18, r * 0.44), r * 0.11, Color(0.46, 0.92, 0.56))
			"icecream":
				var cone := PackedVector2Array([
					c + Vector2(-r * 0.46, r * 0.06),
					c + Vector2(r * 0.46, r * 0.06),
					c + Vector2(0.0, r * 0.94),
				])
				draw_colored_polygon(cone, Color(0.90, 0.66, 0.34))
				draw_circle(c + Vector2(0.0, -r * 0.16), r * 0.54, Color(0.98, 0.54, 0.74))
				draw_circle(c + Vector2(0.0, -r * 0.46), r * 0.38, Color(0.99, 0.95, 0.90))
				draw_circle(c + Vector2(r * 0.20, -r * 0.72), r * 0.18, Color(0.92, 0.20, 0.32))
			"choco":
				draw_rect(Rect2(c.x - r * 0.74, c.y - r * 0.48, r * 1.48, r * 1.12), Color(0.36, 0.18, 0.10), true)
				for gx in [-0.30, 0.30]:
					for gy in [-0.14, 0.24]:
						draw_rect(Rect2(c.x + gx * r - r * 0.24, c.y + gy * r - r * 0.14, r * 0.48, r * 0.30), Color(0.54, 0.28, 0.14), true)
				var cr := PackedVector2Array([
					c + Vector2(-r * 0.42, -r * 0.36),
					c + Vector2(-r * 0.42, -r * 0.80),
					c + Vector2(-r * 0.15, -r * 0.56),
					c + Vector2(0.0, -r * 0.88),
					c + Vector2(r * 0.15, -r * 0.56),
					c + Vector2(r * 0.42, -r * 0.80),
					c + Vector2(r * 0.42, -r * 0.36),
				])
				draw_colored_polygon(cr, Color(0.98, 0.78, 0.20))
			"store":
				draw_rect(Rect2(c.x - r * 0.68, c.y - r * 0.18, r * 1.36, r * 0.84), Color(0.98, 0.90, 0.76), true)
				draw_rect(Rect2(c.x - r * 0.20, c.y + r * 0.18, r * 0.40, r * 0.48), Color(0.52, 0.30, 0.18), true)
				var rf := PackedVector2Array([
					c + Vector2(-r * 0.82, -r * 0.12),
					c + Vector2(-r * 0.56, -r * 0.68),
					c + Vector2(r * 0.56, -r * 0.68),
					c + Vector2(r * 0.82, -r * 0.12),
				])
				draw_colored_polygon(rf, BrandStyle.STRAWBERRY)
			"city":
				draw_circle(c + Vector2(0.0, r * 0.24), r * 0.66, Color(0.36, 0.74, 0.32))
				draw_rect(Rect2(c.x - r * 0.50, c.y - r * 0.22, r * 1.0, r * 0.68), Color(1.0, 0.96, 0.88), true)
				draw_rect(Rect2(c.x - r * 0.16, c.y + r * 0.10, r * 0.32, r * 0.36), Color(0.52, 0.30, 0.18), true)
				var crf := PackedVector2Array([
					c + Vector2(-r * 0.66, -r * 0.16),
					c + Vector2(0.0, -r * 0.78),
					c + Vector2(r * 0.66, -r * 0.16),
				])
				draw_colored_polygon(crf, Color(0.96, 0.48, 0.32))
			"star":
				var pts := PackedVector2Array()
				for k in range(10):
					var ang: float = -PI * 0.5 + float(k) * (PI / 5.0)
					var rr: float = r * 0.94 if k % 2 == 0 else r * 0.44
					pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
				draw_colored_polygon(pts, BrandStyle.GOLD)
			"flag":
				draw_line(c + Vector2(-r * 0.40, -r * 0.76), c + Vector2(-r * 0.40, r * 0.78), OUT, lw)
				var fl := PackedVector2Array([
					c + Vector2(-r * 0.36, -r * 0.72),
					c + Vector2(r * 0.72, -r * 0.34),
					c + Vector2(-r * 0.36, r * 0.08),
				])
				draw_colored_polygon(fl, BrandStyle.STRAWBERRY)
			"gear":
				for k in range(8):
					var a: float = float(k) * (TAU / 8.0)
					draw_circle(c + Vector2(cos(a), sin(a)) * (r * 0.66), r * 0.24, OUT)
				draw_circle(c, r * 0.66, OUT)
				draw_circle(c, r * 0.28, SURFACE)
			"music", "music_off":
				draw_circle(c + Vector2(-r * 0.26, r * 0.38), r * 0.26, OUT)
				draw_rect(Rect2(c.x - r * 0.08, c.y - r * 0.56, lw * 1.15, r * 0.94), OUT)
				draw_line(c + Vector2(-r * 0.02, -r * 0.52), c + Vector2(r * 0.48, -r * 0.28), OUT, lw * 1.55)
				if icon_kind == "music_off":
					draw_line(c + Vector2(-r * 0.62, -r * 0.62), c + Vector2(r * 0.62, r * 0.62), BrandStyle.STRAWBERRY, lw * 1.4)
			"lock":
				draw_arc(c + Vector2(0.0, -r * 0.16), r * 0.34, PI, TAU, 12, Color(0.56, 0.50, 0.44), lw * 1.25)
				draw_rect(Rect2(c.x - r * 0.52, c.y - r * 0.12, r * 1.04, r * 0.78), Color(0.96, 0.76, 0.20), true)
				draw_circle(c + Vector2(0.0, r * 0.26), r * 0.13, Color(0.46, 0.30, 0.08))
