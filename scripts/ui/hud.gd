extends CanvasLayer
## HUD principal: contador de dinero arriba a la derecha, capacidad de carga y joystick virtual.

const VIRTUAL_JOYSTICK_SCENE := preload("res://scenes/ui/virtual_joystick.tscn")
const MACHINE_UPGRADE_PANEL_SCENE := preload("res://scenes/ui/machine_upgrade_panel.tscn")
const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

const QUALITY_NAMES := ["RÁPIDA", "MEDIA", "ALTA"]

var joystick: Control
var _top_bar: VBoxContainer = null
var _carry_gauge: ProgressBar
var _nav_buttons: Array[Button] = []
var _brand := preload("res://scripts/world/shop_art.gd").new()
var _money_panel: PanelContainer = null
var _money_label: Label
var _carry_label: Label
var _event_pill: PanelContainer = null
var _event_label: Label = null
var _dyn_pill: PanelContainer = null
var _dyn_label: Label = null
var _fiesta_pill: PanelContainer = null
var _fiesta_label: Label = null
var _fishing_panel: PanelContainer = null
var _fishing_title: Label = null
var _fishing_track: Control = null
var _fishing_good_zone: ColorRect = null
var _fishing_perf_zone: ColorRect = null
var _fishing_needle: Panel = null
var _fishing_pull_btn: Button = null
var _fishing_on_pull: Callable = Callable()
var _tutorial_panel: Control = null
var _tutorial_label: Label = null
var _last_tutorial_msg: String = ""
var _dismissed_tutorial_msgs: Dictionary = {}
var _upgrade_panel: Control = null
var _menu_panel: PanelContainer = null
var _confirm_reset_box: HBoxContainer = null
var _reset_trigger_btn: Button = null
var _mission_panel: PanelContainer = null
var _mission_label: Label = null
var _mission_reward_label: Label = null
var _mission_bar: ProgressBar = null
var _w_spd_btn: Button = null
var _w_cap_btn: Button = null
var _displayed_money: float = 0.0
var _last_money: int = 0
var _money_tween: Tween = null
var _banner_tex_cache: Texture2D = null


func _ready() -> void:
	_build_hud()
	_top_bar.minimum_size_changed.connect(_layout_responsive,CONNECT_DEFERRED)
	GameState.money_changed.connect(_on_money_changed)
	GameState.carry_changed.connect(_on_carry_changed)
	GameState.mission_updated.connect(func(_info: Dictionary) -> void: _refresh_mission_ui())
	GameState.mission_completed.connect(_on_mission_completed)
	GameState.workers_upgraded.connect(_refresh_worker_buttons)
	GameState.branch_event_changed.connect(_refresh_event_badge)
	_on_money_changed(GameState.money)
	_on_carry_changed(GameState.carry_count, GameState.max_carry)
	_refresh_event_badge()
	_refresh_mission_ui()
	_refresh_worker_buttons()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_layout_responsive)
	call_deferred("_layout_responsive")


func _build_hud() -> void:
	joystick = VIRTUAL_JOYSTICK_SCENE.instantiate()
	add_child(joystick)

	_top_bar = VBoxContainer.new()
	_top_bar.anchor_left = 1.0
	_top_bar.anchor_right = 1.0
	_top_bar.anchor_top = 0.0
	_top_bar.anchor_bottom = 0.0
	_top_bar.offset_left = -268.0
	_top_bar.offset_right = -18.0
	_top_bar.offset_top = 24.0
	_top_bar.offset_bottom = 170.0
	_top_bar.add_theme_constant_override("separation", 8)
	add_child(_top_bar)
	var top_bar := _top_bar

	# Píldora de dinero estilo Bakery Pop (crema biselada + moneda dorada)
	_money_panel = PanelContainer.new()
	var money_style := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.COCOA, 24, 5)
	money_style.content_margin_left = 10
	money_style.content_margin_right = 18
	money_style.content_margin_top = 8
	money_style.content_margin_bottom = 8
	_money_panel.add_theme_stylebox_override("panel", money_style)
	top_bar.add_child(_money_panel)

	var money_row := HBoxContainer.new()
	money_row.add_theme_constant_override("separation", 10)
	_money_panel.add_child(money_row)

	money_row.add_child(BrandStyle.make_icon_rect("icon_coin", 38.0))

	_money_label = Label.new()
	_money_label.text = "0"
	_money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_money_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_money_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_money_label.add_theme_font_size_override("font_size", 30)
	_money_label.add_theme_color_override("font_color", BrandStyle.COCOA)
	money_row.add_child(_money_label)

	# Panel de capacidad de carga
	var carry_panel := PanelContainer.new()
	var carry_style := BrandStyle.card_box(BrandStyle.CREAM_DARK, BrandStyle.COCOA, 18, 4)
	carry_style.content_margin_left = 14
	carry_style.content_margin_right = 14
	carry_style.content_margin_top = 6
	carry_style.content_margin_bottom = 6
	carry_panel.add_theme_stylebox_override("panel", carry_style)
	top_bar.add_child(carry_panel)

	_carry_label = Label.new()
	_carry_label.text = "Carga: 0/5"
	_carry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_carry_label.add_theme_font_size_override("font_size", 20)
	_carry_label.add_theme_color_override("font_color", BrandStyle.COCOA_SOFT)
	var carry_row := HBoxContainer.new()
	carry_row.add_theme_constant_override("separation",9)
	carry_panel.add_child(carry_row)
	carry_row.add_child(_carry_label)
	_carry_gauge = ProgressBar.new()
	_carry_gauge.show_percentage = false
	_carry_gauge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_carry_gauge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_carry_gauge.custom_minimum_size = Vector2(65,15)
	_carry_gauge.add_theme_stylebox_override("background",BrandStyle.button_box(Color("e4c9aa"),Color("ceac89"),8,1))
	_carry_gauge.add_theme_stylebox_override("fill",BrandStyle.button_box(Color(_brand.accent),Color(_brand.dark),8,1))
	carry_row.add_child(_carry_gauge)

	_event_pill = PanelContainer.new()
	_event_pill.visible = false
	top_bar.add_child(_event_pill)

	_event_label = Label.new()
	_event_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_label.add_theme_font_size_override("font_size", 16)
	_event_label.add_theme_color_override("font_color", Color.WHITE)
	_event_pill.add_child(_event_label)

	_dyn_pill = PanelContainer.new()
	_dyn_pill.visible = false
	top_bar.add_child(_dyn_pill)

	_dyn_label = Label.new()
	_dyn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dyn_label.add_theme_font_size_override("font_size", 15)
	_dyn_label.add_theme_color_override("font_color", Color.WHITE)
	_dyn_pill.add_child(_dyn_label)

	var menu_btn := Button.new()
	menu_btn.icon = BrandStyle.get_icon_texture("icon_gear")
	menu_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_btn.expand_icon = true
	menu_btn.tooltip_text = "Ajustes"
	menu_btn.position = Vector2(24.0, 36.0)
	menu_btn.custom_minimum_size = Vector2(64.0, 64.0)
	menu_btn.size = Vector2(64.0, 64.0)
	_style_button(menu_btn, 32)
	add_child(menu_btn)
	var map := Button.new()
	map.name = "Mapa"
	map.position = Vector2(101,36)
	map.custom_minimum_size = Vector2(108,64)
	map.text = "Mapa"
	BrandStyle.style_button(map,Color("088994" if _brand.ice else _brand.accent),BrandStyle.COCOA,Color.WHITE,22,18)
	map.pressed.connect(func() -> void:
		GameState.save_game()
		get_tree().change_scene_to_file("res://scenes/city_map.tscn")
	)
	add_child(map)
	var zoom := Button.new()
	zoom.name = "Zoom"
	zoom.position = Vector2(222,36)
	zoom.custom_minimum_size = Vector2(88,64)
	zoom.text = "1×"
	BrandStyle.style_button(zoom,BrandStyle.CREAM,BrandStyle.COCOA,BrandStyle.COCOA,23,18)
	zoom.pressed.connect(func() -> void:
		get_parent().switch_zoom()
		zoom.text = "0,7×" if get_parent()._wide_view else "1×"
		SoundFX.play_one_shot(self,"tick")
	)
	add_child(zoom)
	_nav_buttons.assign([menu_btn,map,zoom])

	_menu_panel = PanelContainer.new()
	_menu_panel.position = Vector2(24.0, 110.0)
	_menu_panel.custom_minimum_size = Vector2(256.0, 0.0)
	var m_style := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.COCOA, 22, 6)
	m_style.content_margin_left = 14
	m_style.content_margin_right = 14
	m_style.content_margin_top = 14
	m_style.content_margin_bottom = 14
	_menu_panel.add_theme_stylebox_override("panel", m_style)
	_menu_panel.visible = false
	add_child(_menu_panel)

	var menu_vbox := VBoxContainer.new()
	menu_vbox.add_theme_constant_override("separation", 10)
	_menu_panel.add_child(menu_vbox)

	var sound_btn := Button.new()
	sound_btn.custom_minimum_size = Vector2(226.0, 48.0)
	sound_btn.text = "Sonido: OFF" if GameState.sfx_muted else "Sonido: ON"
	_apply_toggle_style(sound_btn, not GameState.sfx_muted, 18)
	sound_btn.pressed.connect(func() -> void:
		GameState.sfx_muted = not GameState.sfx_muted
		GameState.apply_audio_settings()
		sound_btn.text = "Sonido: OFF" if GameState.sfx_muted else "Sonido: ON"
		_apply_toggle_style(sound_btn, not GameState.sfx_muted, 18)
		GameState.save_game()
	)
	menu_vbox.add_child(sound_btn)

	var music_btn := Button.new()
	music_btn.custom_minimum_size = Vector2(226.0, 48.0)
	music_btn.text = "Música: OFF" if GameState.music_muted else "Música: ON"
	_apply_toggle_style(music_btn, not GameState.music_muted, 18)
	music_btn.pressed.connect(func() -> void:
		GameState.music_muted = not GameState.music_muted
		GameState.apply_audio_settings()
		music_btn.text = "Música: OFF" if GameState.music_muted else "Música: ON"
		_apply_toggle_style(music_btn, not GameState.music_muted, 18)
		SoundFX.play_one_shot(self, "ui_open" if not GameState.music_muted else "ui_close")
		GameState.save_game()
	)
	menu_vbox.add_child(music_btn)

	var quality_btn := Button.new()
	quality_btn.custom_minimum_size = Vector2(226.0, 48.0)
	BrandStyle.style_button(quality_btn, BrandStyle.CREAM_DARK, BrandStyle.COCOA_SOFT, BrandStyle.COCOA, 18, 14)
	quality_btn.text = "Calidad: " + QUALITY_NAMES[GameState.gfx_quality]
	quality_btn.pressed.connect(_toggle_quality.bind(quality_btn))
	menu_vbox.add_child(quality_btn)

	_w_spd_btn = Button.new()
	_w_spd_btn.custom_minimum_size = Vector2(226.0, 48.0)
	BrandStyle.style_button(_w_spd_btn, BrandStyle.SKY, BrandStyle.SKY.darkened(0.32), Color.WHITE, 16, 14)
	_w_spd_btn.pressed.connect(func() -> void:
		if GameState.upgrade_worker_speed():
			_refresh_worker_buttons()
	)
	menu_vbox.add_child(_w_spd_btn)

	_w_cap_btn = Button.new()
	_w_cap_btn.custom_minimum_size = Vector2(226.0, 48.0)
	BrandStyle.style_button(_w_cap_btn, BrandStyle.AMBER, BrandStyle.AMBER.darkened(0.32), Color.WHITE, 16, 14)
	_w_cap_btn.pressed.connect(func() -> void:
		if GameState.upgrade_worker_carry():
			_refresh_worker_buttons()
	)
	menu_vbox.add_child(_w_cap_btn)

	_reset_trigger_btn = Button.new()
	_reset_trigger_btn.text = "Reiniciar partida"
	_reset_trigger_btn.custom_minimum_size = Vector2(226.0, 46.0)
	BrandStyle.style_button(_reset_trigger_btn, BrandStyle.CREAM_DARK, BrandStyle.STRAWBERRY_DARK, BrandStyle.STRAWBERRY_DARK, 17, 14)
	menu_vbox.add_child(_reset_trigger_btn)

	_confirm_reset_box = HBoxContainer.new()
	_confirm_reset_box.add_theme_constant_override("separation", 8)
	_confirm_reset_box.visible = false
	menu_vbox.add_child(_confirm_reset_box)

	var yes_btn := Button.new()
	yes_btn.text = "Sí, borrar"
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes_btn.custom_minimum_size = Vector2(0.0, 46.0)
	BrandStyle.style_button(yes_btn, BrandStyle.STRAWBERRY, BrandStyle.STRAWBERRY_DARK, Color.WHITE, 16, 14)
	yes_btn.pressed.connect(func() -> void: GameState.reset_game())
	_confirm_reset_box.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "Cancelar"
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no_btn.custom_minimum_size = Vector2(0.0, 46.0)
	BrandStyle.style_button(no_btn, BrandStyle.CREAM_DARK, BrandStyle.COCOA_SOFT, BrandStyle.COCOA, 16, 14)
	no_btn.pressed.connect(func() -> void:
		_confirm_reset_box.visible = false
		_reset_trigger_btn.visible = true
	)
	_confirm_reset_box.add_child(no_btn)

	_reset_trigger_btn.pressed.connect(func() -> void:
		_reset_trigger_btn.visible = false
		_confirm_reset_box.visible = true
	)

	menu_btn.pressed.connect(func() -> void:
		_menu_panel.visible = not _menu_panel.visible
		SoundFX.play_one_shot(self, "ui_open" if _menu_panel.visible else "ui_close", 1.0, -4.0)
		if _menu_panel.visible:
			_menu_panel.scale = Vector2.ONE*0.87
			create_tween().tween_property(_menu_panel,"scale",Vector2.ONE,0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _menu_panel.visible and _upgrade_info_card != null and is_instance_valid(_upgrade_info_card):
			_upgrade_info_card.queue_free()
		if not _menu_panel.visible:
			_confirm_reset_box.visible = false
			_reset_trigger_btn.visible = true
	)

	_tutorial_panel = Control.new()
	_tutorial_panel.anchor_left = 0.5
	_tutorial_panel.anchor_right = 0.5
	_tutorial_panel.anchor_top = 0.0
	_tutorial_panel.anchor_bottom = 0.0
	# Compacta y arriba (no tapa el centro de la fábrica) pero conserva la × obligatoria.
	_tutorial_panel.offset_left = -228.0
	_tutorial_panel.offset_right = 228.0
	_tutorial_panel.offset_top = 92.0
	_tutorial_panel.offset_bottom = 188.0
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_tutorial_panel.visible = false
	add_child(_tutorial_panel)

	var banner := Panel.new()
	banner.add_theme_stylebox_override("panel",BrandStyle.card_box(BrandStyle.CREAM,BrandStyle.COCOA,22,4))
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.add_child(banner)

	_tutorial_label = Label.new()
	var emblem := BrandStyle.make_icon_rect("icon_icecream" if _brand.ice else ("icon_choco" if _brand.royal else "icon_donut"),62)
	emblem.position = Vector2(17,16)
	emblem.size = Vector2(62,62)
	_tutorial_panel.add_child(emblem)
	_tutorial_label.anchor_left = 0.153
	_tutorial_label.anchor_right = 0.875
	_tutorial_label.anchor_top = 0.03
	_tutorial_label.anchor_bottom = 0.94
	_tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tutorial_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tutorial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tutorial_label.add_theme_font_size_override("font_size", 19)
	_tutorial_label.add_theme_color_override("font_color", BrandStyle.COCOA)
	_tutorial_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.add_child(_tutorial_label)

	var close_btn := _make_close_x_button(dismiss_tutorial_banner)
	close_btn.anchor_left = 0.92
	close_btn.anchor_right = 0.92
	close_btn.offset_top = 17
	close_btn.offset_bottom = 65
	_tutorial_panel.add_child(close_btn)
	_menu_panel.z_index = 4

	_upgrade_panel = MACHINE_UPGRADE_PANEL_SCENE.instantiate()
	add_child(_upgrade_panel)
	_upgrade_panel.z_index = 8

	# Objetivo activo y premio.
	_mission_panel = PanelContainer.new()
	_mission_panel.anchor_left = 1.0
	_mission_panel.anchor_right = 1.0
	_mission_panel.anchor_top = 1.0
	_mission_panel.anchor_bottom = 1.0
	_mission_panel.offset_left = -318.0
	_mission_panel.offset_right = -24.0
	_mission_panel.offset_top = -126.0
	_mission_panel.offset_bottom = -36.0
	var mp_style := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.COCOA, 24, 5)
	mp_style.content_margin_left = 14
	mp_style.content_margin_right = 14
	mp_style.content_margin_top = 10
	mp_style.content_margin_bottom = 10
	_mission_panel.add_theme_stylebox_override("panel", mp_style)
	add_child(_mission_panel)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 6)
	_mission_panel.add_child(mv)

	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 8)
	mv.add_child(mh)

	_mission_label = Label.new()
	_mission_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_label.add_theme_font_size_override("font_size", 19)
	_mission_label.add_theme_color_override("font_color", BrandStyle.COCOA)
	_mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_label.add_theme_color_override("font_outline_color", BrandStyle.MINT_DARK)
	_mission_label.add_theme_constant_override("outline_size", 0)
	mh.add_child(_mission_label)

	_mission_reward_label = Label.new()
	_mission_reward_label.add_theme_font_size_override("font_size", 20)
	_mission_reward_label.add_theme_color_override("font_color", Color("067c50"))
	_mission_reward_label.add_theme_color_override("font_outline_color", BrandStyle.COCOA)
	_mission_reward_label.add_theme_constant_override("outline_size", 0)
	mh.add_child(_mission_reward_label)

	_mission_bar = ProgressBar.new()
	_mission_bar.show_percentage = false
	_mission_bar.custom_minimum_size = Vector2(0.0, 14.0)
	var mb_bg := StyleBoxFlat.new()
	mb_bg.bg_color = Color("ecd3b8")
	mb_bg.set_corner_radius_all(7)
	var mb_fill := StyleBoxFlat.new()
	mb_fill.bg_color = Color(_brand.accent)
	mb_fill.border_color = Color(_brand.light)
	mb_fill.border_width_top = 3
	mb_fill.set_corner_radius_all(7)
	_mission_bar.add_theme_stylebox_override("background", mb_bg)
	_mission_bar.add_theme_stylebox_override("fill", mb_fill)
	mv.add_child(_mission_bar)
	_build_fishing_ui()


func _build_fishing_ui() -> void:
	_fishing_panel = PanelContainer.new()
	_fishing_panel.anchor_left = 0.5
	_fishing_panel.anchor_right = 0.5
	_fishing_panel.anchor_top = 1.0
	_fishing_panel.anchor_bottom = 1.0
	_fishing_panel.offset_left = -210.0
	_fishing_panel.offset_right = 210.0
	_fishing_panel.offset_top = -320.0
	_fishing_panel.offset_bottom = -168.0
	var fps := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.STRAWBERRY, 22, 6)
	fps.content_margin_left = 16
	fps.content_margin_right = 16
	fps.content_margin_top = 12
	fps.content_margin_bottom = 12
	_fishing_panel.add_theme_stylebox_override("panel", fps)
	_fishing_panel.visible = false
	add_child(_fishing_panel)

	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	_fishing_panel.add_child(fv)

	_fishing_title = Label.new()
	_fishing_title.text = "PESCA DE FRESAS"
	_fishing_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fishing_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fishing_title.add_theme_font_size_override("font_size", 16)
	_fishing_title.add_theme_color_override("font_color", BrandStyle.COCOA)
	fv.add_child(_fishing_title)

	_fishing_track = Control.new()
	_fishing_track.custom_minimum_size = Vector2(0.0, 28.0)
	_fishing_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_child(_fishing_track)

	var track_bg := Panel.new()
	track_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var tb_st := StyleBoxFlat.new()
	tb_st.bg_color = BrandStyle.COCOA
	tb_st.set_corner_radius_all(12)
	track_bg.add_theme_stylebox_override("panel", tb_st)
	_fishing_track.add_child(track_bg)

	_fishing_good_zone = ColorRect.new()
	_fishing_good_zone.color = BrandStyle.SKY
	_fishing_track.add_child(_fishing_good_zone)

	_fishing_perf_zone = ColorRect.new()
	_fishing_perf_zone.color = BrandStyle.MINT
	_fishing_track.add_child(_fishing_perf_zone)

	_fishing_needle = Panel.new()
	_fishing_needle.size = Vector2(10.0, 32.0)
	var ns := StyleBoxFlat.new()
	ns.bg_color = BrandStyle.GOLD
	ns.border_color = Color.WHITE
	ns.set_border_width_all(2)
	ns.set_corner_radius_all(5)
	_fishing_needle.add_theme_stylebox_override("panel", ns)
	_fishing_track.add_child(_fishing_needle)

	_fishing_pull_btn = Button.new()
	_fishing_pull_btn.text = "¡TIRAR!"
	_fishing_pull_btn.custom_minimum_size = Vector2(0.0, 48.0)
	BrandStyle.style_button(_fishing_pull_btn, BrandStyle.MINT, BrandStyle.MINT_DARK, Color.WHITE, 21, 14)
	_fishing_pull_btn.pressed.connect(func() -> void:
		if _fishing_on_pull.is_valid():
			_fishing_on_pull.call()
	)
	fv.add_child(_fishing_pull_btn)


func update_fishing_ui(visible_now: bool, cursor_t: float, good_half: float, perf_half: float, is_golden: bool, on_pull: Callable) -> void:
	if _fishing_panel == null:
		return
	_fishing_panel.visible = visible_now
	_fishing_on_pull = on_pull
	if not visible_now:
		return
	_fishing_title.text = "¡FRESA DORADA! ×6 +$3.5K" if is_golden else "PESCA · VERDE ×3 · AZUL ×2"
	_fishing_title.add_theme_color_override("font_color", BrandStyle.GOLD_DARK if is_golden else BrandStyle.COCOA)
	var tw: float = maxf(180.0, _fishing_track.size.x)
	var th: float = maxf(24.0, _fishing_track.size.y)
	_fishing_good_zone.position = Vector2(tw * clampf(0.5 - good_half, 0.0, 1.0), 3.0)
	_fishing_good_zone.size = Vector2(tw * minf(1.0, good_half * 2.0), th - 6.0)
	_fishing_perf_zone.position = Vector2(tw * clampf(0.5 - perf_half, 0.0, 1.0), 2.0)
	_fishing_perf_zone.size = Vector2(tw * minf(1.0, perf_half * 2.0), th - 4.0)
	_fishing_needle.position = Vector2(tw * clampf(cursor_t, 0.0, 1.0) - 5.0, -2.0)


func _layout_responsive() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 10.0:
		vp = Vector2(720.0, 1280.0)
	var safe_top := 0.0
	var safe_bottom_edge := 0.0
	if OS.get_name() in ["Android","iOS"]:
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		safe_top = safe.position.y*vp.y/screen.y
		safe_bottom_edge = (screen.y-safe.end.y)*vp.y/screen.y
	for button in _nav_buttons:
		button.position.y = 24.0 + safe_top
	if _top_bar != null:
		var tb_w: float = clampf(vp.x * 0.42, 198.0, 268.0)
		_top_bar.offset_right = -18.0
		_top_bar.offset_left = -18.0 - tb_w
		_top_bar.offset_top = 24.0 + safe_top
		_top_bar.offset_bottom = _top_bar.offset_top + _top_bar.get_combined_minimum_size().y
	if _menu_panel != null:
		_menu_panel.position = Vector2(18.0, 116.0+safe_top)
		_menu_panel.custom_minimum_size = Vector2(minf(248.0, vp.x - 36.0), 0.0)
	if _mission_panel != null:
		var mp_w: float = clampf(vp.x * 0.54, 332.0, 392.0)
		_mission_panel.offset_right = -18.0
		_mission_panel.offset_left = -18.0 - mp_w
		_mission_panel.offset_bottom = -24.0 - safe_bottom_edge
		_mission_panel.offset_top = -114.0 - safe_bottom_edge
	if _fishing_panel != null:
		var fw: float = minf(420.0, vp.x - 28.0)
		var joy_r: float = clampf(vp.x * 0.115, 62.0, 84.0)
		var joy_y_from_bot: float = clampf(vp.y * 0.13, 120.0, 182.0)
		var safe_bottom: float = maxf(140.0, joy_y_from_bot + joy_r + 16.0)
		_fishing_panel.offset_left = -fw * 0.5
		_fishing_panel.offset_right = fw * 0.5
		_fishing_panel.offset_bottom = -safe_bottom
		_fishing_panel.offset_top = _fishing_panel.offset_bottom - 156.0
	var top_bottom: float = 178.0
	if _top_bar != null:
		top_bottom = maxf(160.0, _top_bar.offset_top + _top_bar.get_combined_minimum_size().y + 12.0)
	if _tutorial_panel != null:
		var bw: float = minf(572.0, vp.x - 80.0)
		var bh: float = clampf(bw * 0.24, 78.0, 98.0)
		_tutorial_panel.offset_left = -bw * 0.5
		_tutorial_panel.offset_right = bw * 0.5
		_tutorial_panel.offset_top = top_bottom
		_tutorial_panel.offset_bottom = top_bottom + bh
		_tutorial_panel.pivot_offset = Vector2(bw * 0.5, bh * 0.5)
	if _upgrade_info_card != null and is_instance_valid(_upgrade_info_card):
		var uw: float = minf(560.0, vp.x - 20.0)
		var uh := 118.0
		_upgrade_info_card.offset_left = -uw * 0.5
		_upgrade_info_card.offset_right = uw * 0.5
		_upgrade_info_card.offset_top = top_bottom
		_upgrade_info_card.offset_bottom = top_bottom + uh
		_upgrade_info_card.pivot_offset = Vector2(uw * 0.5, uh * 0.5)


func _refresh_mission_ui() -> void:
	if _mission_label == null:
		return
	var m: Dictionary = GameState.get_current_mission()
	_mission_label.text = "%s (%d/%d)" % [str(m["label"]), int(m["progress"]), int(m["target"])]
	_mission_reward_label.text = "+$" + GameState.format_money(int(m["reward"]))
	_mission_bar.max_value = float(maxi(1, int(m["target"])))
	_mission_bar.value = float(int(m["progress"]))


func _on_mission_completed(_title: String, _reward: int) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = "SFX"
	p.stream = SoundFX.get_tone("buy")
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	if _mission_panel != null:
		_mission_panel.pivot_offset = _mission_panel.size * 0.5
		var tw := _mission_panel.create_tween()
		tw.tween_property(_mission_panel, "scale", Vector2(1.12, 1.12), 0.12)
		tw.tween_property(_mission_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	_refresh_mission_ui()


func _refresh_worker_buttons() -> void:
	if _w_spd_btn != null:
		if GameState.worker_speed_level >= GameState.MAX_WORKER_LEVEL:
			_w_spd_btn.text = "Efic. ayudantes MÁX"
			_w_spd_btn.disabled = true
		else:
			var sp: int = GameState.get_worker_speed_price()
			_w_spd_btn.text = "Efic. Nv.%d  $%s" % [GameState.worker_speed_level + 1, GameState.format_money(sp)]
			_w_spd_btn.disabled = GameState.money < sp
	if _w_cap_btn != null:
		if GameState.worker_carry_level >= GameState.MAX_WORKER_LEVEL:
			_w_cap_btn.text = "Carga ayudantes MÁX"
			_w_cap_btn.disabled = true
		else:
			var cp: int = GameState.get_worker_carry_price()
			_w_cap_btn.text = "Carga Nv.%d  $%s" % [GameState.worker_carry_level + 1, GameState.format_money(cp)]
			_w_cap_btn.disabled = GameState.money < cp


func _get_banner_texture() -> Texture2D:
	if _banner_tex_cache != null:
		return _banner_tex_cache
	if ResourceLoader.exists("res://assets/ui/alert_banner.png"):
		_banner_tex_cache = load("res://assets/ui/alert_banner.png") as Texture2D
	if _banner_tex_cache == null:
		_banner_tex_cache = TextureLoader.from_file("res://assets/ui/alert_banner.png")
	return _banner_tex_cache


func _make_close_x_button(on_pressed: Callable) -> Button:
	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.anchor_left = 0.88
	close_btn.anchor_right = 0.88
	close_btn.anchor_top = 0.06
	close_btn.anchor_bottom = 0.06
	close_btn.offset_left = -21.0
	close_btn.offset_right = 21.0
	close_btn.offset_top = 0.0
	close_btn.offset_bottom = 42.0
	BrandStyle.style_button(close_btn, BrandStyle.STRAWBERRY, BrandStyle.STRAWBERRY_DARK, Color.WHITE, 23, 21)
	close_btn.pressed.connect(on_pressed)
	return close_btn


func set_tutorial_text(txt: String) -> void:
	if _tutorial_panel == null or _tutorial_label == null:
		return
	if txt == "":
		_last_tutorial_msg = ""
		if _tutorial_panel.visible:
			_fade_out_tutorial()
		return
	if _dismissed_tutorial_msgs.has(txt):
		return
	if txt != _last_tutorial_msg:
		_last_tutorial_msg = txt
		_tutorial_label.text = txt
		if _upgrade_info_card == null or not is_instance_valid(_upgrade_info_card):
			_tutorial_panel.visible = true
			_tutorial_panel.pivot_offset = _tutorial_panel.size * 0.5
			_tutorial_panel.modulate.a = 0.0
			_tutorial_panel.scale = Vector2(0.88, 0.88)
			var show_tween := create_tween().set_parallel(true)
			show_tween.tween_property(_tutorial_panel, "modulate:a", 1.0, 0.22)
			show_tween.tween_property(_tutorial_panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func dismiss_tutorial_banner() -> void:
	if _last_tutorial_msg != "":
		_dismissed_tutorial_msgs[_last_tutorial_msg] = true
	if _tutorial_panel != null and _tutorial_panel.visible:
		_fade_out_tutorial()


func _fade_out_tutorial() -> void:
	var hide_tween := create_tween().set_parallel(true)
	hide_tween.tween_property(_tutorial_panel, "modulate:a", 0.0, 0.22)
	hide_tween.tween_property(_tutorial_panel, "scale", Vector2(0.92, 0.92), 0.22)
	hide_tween.chain().tween_callback(func() -> void:
		if is_instance_valid(_tutorial_panel):
			_tutorial_panel.visible = false
			_tutorial_panel.modulate.a = 1.0
			_tutorial_panel.scale = Vector2.ONE
	)


func open_machine_upgrade(machine_id: String) -> void:
	if _upgrade_panel != null and _upgrade_panel.has_method("open_for"):
		_upgrade_panel.open_for(machine_id)


func _toggle_quality(btn: Button) -> void:
	GameState.gfx_quality = (GameState.gfx_quality + 2) % 3
	GameState.apply_graphics_quality()
	btn.text = "Calidad: " + QUALITY_NAMES[GameState.gfx_quality]
	GameState.save_game()


func _apply_toggle_style(btn: Button, is_on: bool, font_size: int) -> void:
	if is_on:
		BrandStyle.style_button(btn, BrandStyle.MINT, BrandStyle.MINT_DARK, Color.WHITE, font_size, 14)
	else:
		BrandStyle.style_button(btn, BrandStyle.CREAM_DARK, BrandStyle.COCOA_SOFT, BrandStyle.COCOA, font_size, 14)


func _style_button(btn: Button, font_size: int = 22) -> void:
	BrandStyle.style_button(btn, BrandStyle.CREAM, BrandStyle.COCOA, BrandStyle.COCOA, font_size, 18)


func _on_money_changed(new_amount: int) -> void:
	if new_amount > _last_money and _money_panel != null:
		_money_panel.pivot_offset = _money_panel.size * 0.5
		var ptw := _money_panel.create_tween()
		ptw.tween_property(_money_panel, "scale", Vector2(1.12, 1.12), 0.08)
		ptw.tween_property(_money_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_last_money = new_amount
	_refresh_worker_buttons()
	if _money_tween != null and _money_tween.is_valid():
		_money_tween.kill()
	_money_tween = create_tween()
	_money_tween.tween_method(_set_displayed_money, _displayed_money, float(new_amount), 0.25)


func _set_displayed_money(val: float) -> void:
	_displayed_money = val
	_money_label.text = GameState.format_money(int(round(val)))


func _refresh_event_badge() -> void:
	if _event_pill == null or _event_label == null:
		return
	if GameState.heat_wave_active:
		var ps := BrandStyle.card_box(BrandStyle.AMBER, BrandStyle.STRAWBERRY_DARK, 16, 4)
		ps.content_margin_left = 12; ps.content_margin_right = 12
		ps.content_margin_top = 4; ps.content_margin_bottom = 4
		_event_pill.add_theme_stylebox_override("panel", ps)
		_event_label.text = "OLA DE CALOR ×1.5  (%ds)" % int(ceil(GameState.heat_wave_time_left))
		_event_pill.visible = true
		call_deferred("_layout_responsive")
	elif GameState.get_combo_mult() > 1.0:
		var ps := BrandStyle.card_box(BrandStyle.VIOLET, BrandStyle.COCOA, 16, 4)
		ps.content_margin_left = 12; ps.content_margin_right = 12
		ps.content_margin_top = 4; ps.content_margin_bottom = 4
		_event_pill.add_theme_stylebox_override("panel", ps)
		_event_label.text = "COMBO ×%.1f  (%d)" % [GameState.get_combo_mult(), GameState.combo_count]
		_event_pill.visible = true
		call_deferred("_layout_responsive")
	elif GameState.get_empire_bonus_mult() > 1.0:
		var ps := BrandStyle.card_box(BrandStyle.GOLD, BrandStyle.GOLD_DARK, 16, 4)
		ps.content_margin_left = 12; ps.content_margin_right = 12
		ps.content_margin_top = 4; ps.content_margin_bottom = 4
		_event_pill.add_theme_stylebox_override("panel", ps)
		_event_label.text = "IMPERIO +%d%%" % int(round((GameState.get_empire_bonus_mult() - 1.0) * 100.0))
		_event_label.add_theme_color_override("font_color", BrandStyle.COCOA)
		_event_pill.visible = true
		call_deferred("_layout_responsive")
		return
	else:
		_event_pill.visible = false
		call_deferred("_layout_responsive")
	_event_label.add_theme_color_override("font_color", Color.WHITE)


func set_fiesta_ui(visible_now: bool, got: int, need: int, secs_left: float, reward: int) -> void:
	if _fiesta_pill == null:
		_fiesta_pill = PanelContainer.new()
		_fiesta_pill.anchor_left = 1.0
		_fiesta_pill.anchor_right = 1.0
		_fiesta_pill.anchor_top = 1.0
		_fiesta_pill.anchor_bottom = 1.0
		_fiesta_pill.offset_left = -318.0
		_fiesta_pill.offset_right = -18.0
		_fiesta_pill.offset_top = -170.0
		_fiesta_pill.offset_bottom = -126.0
		var fs := BrandStyle.card_box(BrandStyle.STRAWBERRY, BrandStyle.GOLD, 16, 4)
		fs.content_margin_left = 12
		fs.content_margin_right = 12
		fs.content_margin_top = 4
		fs.content_margin_bottom = 4
		_fiesta_pill.add_theme_stylebox_override("panel", fs)
		add_child(_fiesta_pill)
		_fiesta_label = Label.new()
		_fiesta_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fiesta_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_fiesta_label.add_theme_font_size_override("font_size", 15)
		_fiesta_label.add_theme_color_override("font_color", Color.WHITE)
		_fiesta_label.add_theme_color_override("font_outline_color", BrandStyle.COCOA)
		_fiesta_label.add_theme_constant_override("outline_size", 4)
		_fiesta_pill.add_child(_fiesta_label)
	_fiesta_pill.visible = visible_now
	if visible_now and _fiesta_label != null:
		_fiesta_label.text = "¡FIESTA %d/%d! %ds · +$%s" % [got, need, maxi(0, int(ceil(secs_left))), GameState.format_money(reward)]


func update_dynamics_ui(info: Dictionary) -> void:
	if _dyn_pill == null or _dyn_label == null:
		return
	var mode: String = str(info.get("mode", "classic"))
	if mode == "cold":
		var cryo_left: float = float(info.get("cryo_left", 0.0))
		var cold: float = float(info.get("cold", 100.0))
		var bg := BrandStyle.SKY
		var lip := BrandStyle.SKY.darkened(0.32)
		if cryo_left > 0.0:
			_dyn_label.text = "MODO CRÍO ×1.5  (%ds)" % int(ceil(cryo_left))
		elif cold <= 20.0:
			bg = BrandStyle.STRAWBERRY; lip = BrandStyle.STRAWBERRY_DARK
			_dyn_label.text = "¡FRÍO %d%%! RECARGA" % int(round(cold))
		else:
			_dyn_label.text = "FRÍO %d%%" % int(round(cold))
		var ps := BrandStyle.card_box(bg, lip, 14, 3)
		ps.content_margin_left = 10; ps.content_margin_right = 10
		ps.content_margin_top = 4; ps.content_margin_bottom = 4
		_dyn_pill.add_theme_stylebox_override("panel", ps)
		_dyn_label.add_theme_color_override("font_color", Color.WHITE)
		_dyn_pill.visible = true
		call_deferred("_layout_responsive")
	elif mode == "royal":
		var gl: float = float(info.get("golden_left", 0.0))
		var boiler: float = float(info.get("boiler", 0.0))
		var ch: int = int(info.get("contract_have", 0))
		var cn: int = int(info.get("contract_need", 4))
		var bg := BrandStyle.COCOA
		var lip := BrandStyle.GOLD
		if gl > 0.0:
			bg = BrandStyle.GOLD; lip = BrandStyle.GOLD_DARK
			_dyn_label.text = "HORA DORADA ×2 (%ds)" % int(ceil(gl))
			_dyn_label.add_theme_color_override("font_color", BrandStyle.COCOA)
		elif boiler >= 100.0:
			bg = BrandStyle.MINT; lip = BrandStyle.MINT_DARK
			_dyn_label.text = "¡CALDERA LISTA ×2!"
			_dyn_label.add_theme_color_override("font_color", Color.WHITE)
		else:
			_dyn_label.text = "CONTRATO %d/%d · CAL %d%%" % [ch, cn, int(round(boiler))]
			_dyn_label.add_theme_color_override("font_color", BrandStyle.GOLD)
		var ps := BrandStyle.card_box(bg, lip, 14, 3)
		ps.content_margin_left = 10; ps.content_margin_right = 10
		ps.content_margin_top = 4; ps.content_margin_bottom = 4
		_dyn_pill.add_theme_stylebox_override("panel", ps)
		_dyn_pill.visible = true
		call_deferred("_layout_responsive")
	else:
		_dyn_pill.visible = false
		call_deferred("_layout_responsive")


func _on_carry_changed(current_count: int, max_count: int) -> void:
	_carry_label.text = "Carga %d/%d" % [current_count, max_count]
	_carry_gauge.max_value = max_count
	_carry_gauge.value = current_count


func _set_alerts_suppressed(suppressed: bool) -> void:
	if suppressed:
		if _tutorial_panel != null:
			_tutorial_panel.visible = false
		if _upgrade_info_card != null and is_instance_valid(_upgrade_info_card):
			_upgrade_info_card.visible = false
	else:
		if _upgrade_info_card != null and is_instance_valid(_upgrade_info_card):
			_upgrade_info_card.visible = true
		elif _tutorial_panel != null and _last_tutorial_msg != "" and not _dismissed_tutorial_msgs.has(_last_tutorial_msg):
			_tutorial_panel.visible = true


func show_offline_popup(amount: int, elapsed_seconds: int) -> void:
	if amount <= 0:
		return
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.65)
	add_child(backdrop)
	_set_alerts_suppressed(true)
	backdrop.tree_exited.connect(func() -> void: _set_alerts_suppressed(false))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	var vp_w: float = get_viewport().get_visible_rect().size.x
	panel.custom_minimum_size = Vector2(minf(520.0, maxf(300.0, vp_w - 40.0)), 290.0)
	var style := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.COCOA, 26, 7)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)

	var header_wrap := Control.new()
	var hw: float = minf(440.0, maxf(260.0, vp_w - 84.0))
	header_wrap.custom_minimum_size = Vector2(hw, hw * (296.0 / 960.0))
	header_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(header_wrap)

	var h_img := TextureRect.new()
	h_img.texture = _get_banner_texture()
	h_img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	h_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h_img.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_wrap.add_child(h_img)

	var title := Label.new()
	title.text = "¡BIENVENIDO!"
	title.anchor_left = 0.16; title.anchor_right = 0.85
	title.anchor_top = 0.26; title.anchor_bottom = 0.76
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", BrandStyle.COCOA)
	header_wrap.add_child(title)

	var off_close := _make_close_x_button(func() -> void:
		backdrop.queue_free()
	)
	header_wrap.add_child(off_close)

	var mins: int = maxi(1, floori(float(elapsed_seconds) / 60.0))
	var info := Label.new()
	info.text = "Tu fábrica produjo durante %d min offline:" % mins
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 22)
	info.add_theme_color_override("font_color", BrandStyle.COCOA_SOFT)
	vbox.add_child(info)

	var reward_lbl := Label.new()
	reward_lbl.text = "+$" + GameState.format_money(amount)
	reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reward_lbl.add_theme_font_size_override("font_size", 52)
	reward_lbl.add_theme_color_override("font_color", BrandStyle.MINT)
	reward_lbl.add_theme_color_override("font_outline_color", BrandStyle.MINT_DARK)
	reward_lbl.add_theme_constant_override("outline_size", 4)
	vbox.add_child(reward_lbl)

	var claim_btn := Button.new()
	claim_btn.text = "CONTINUAR"
	claim_btn.custom_minimum_size = Vector2(260.0, 68.0)
	claim_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	BrandStyle.style_button(claim_btn, BrandStyle.MINT, BrandStyle.MINT_DARK, Color.WHITE, 26, 20)
	claim_btn.pressed.connect(func() -> void:
		backdrop.queue_free()
	)
	vbox.add_child(claim_btn)


func show_machine_selector(pad_data: Dictionary, on_selected: Callable) -> void:
	var choices: Array = pad_data.get("choices", [])
	if choices.is_empty():
		on_selected.call(str(pad_data.get("target", "")))
		return

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.0, 0.0, 0.0, 0.7)
	add_child(backdrop)
	_set_alerts_suppressed(true)
	backdrop.tree_exited.connect(func() -> void: _set_alerts_suppressed(false))

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.add_child(center)

	var panel := PanelContainer.new()
	var vp_w: float = get_viewport().get_visible_rect().size.x
	panel.custom_minimum_size = Vector2(minf(580.0, maxf(320.0, vp_w - 36.0)), 380.0)
	var style := BrandStyle.card_box(BrandStyle.CREAM, BrandStyle.COCOA, 26, 7)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	var header := Label.new()
	header.text = "ELIGE TU MÁQUINA"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 32)
	header.add_theme_color_override("font_color", BrandStyle.STRAWBERRY)
	vbox.add_child(header)

	for choice_id in choices:
		var m_id: String = str(choice_id)
		var m_data: Dictionary = GameState.get_machine_config(m_id)
		if m_data.is_empty():
			continue

		var card := PanelContainer.new()
		var card_style := BrandStyle.card_box(BrandStyle.CREAM_DARK, BrandStyle.COCOA_SOFT, 16, 4)
		card_style.set_content_margin_all(16)
		card.add_theme_stylebox_override("panel", card_style)
		vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(20.0, 64.0)
		swatch.color = Color(str(m_data.get("color", "#FFFFFF")))
		row.add_child(swatch)

		var info_box := VBoxContainer.new()
		info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info_box)

		var m_title := Label.new()
		m_title.text = str(m_data.get("title", m_id))
		m_title.add_theme_font_size_override("font_size", 24)
		m_title.add_theme_color_override("font_color", BrandStyle.COCOA)
		info_box.add_child(m_title)

		var m_desc := Label.new()
		m_desc.text = str(m_data.get("desc", ""))
		m_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m_desc.add_theme_font_size_override("font_size", 18)
		m_desc.add_theme_color_override("font_color", BrandStyle.COCOA_SOFT)
		info_box.add_child(m_desc)

		var pick_btn := Button.new()
		pick_btn.text = "ELEGIR"
		pick_btn.custom_minimum_size = Vector2(130.0, 60.0)
		BrandStyle.style_button(pick_btn, BrandStyle.MINT, BrandStyle.MINT_DARK, Color.WHITE, 20, 16)
		pick_btn.pressed.connect(func() -> void:
			backdrop.queue_free()
			on_selected.call(m_id)
		)
		row.add_child(pick_btn)


var _upgrade_info_card: Control = null


func show_upgrade_info_card(pad_data: Dictionary) -> void:
	if _upgrade_info_card != null and is_instance_valid(_upgrade_info_card):
		_upgrade_info_card.queue_free()
	var title_txt: String = str(pad_data.get("title", "MEJORA"))
	var price_val: int = int(pad_data.get("price", 0))
	var desc_txt: String = str(pad_data.get("desc", _default_upgrade_desc(str(pad_data.get("target", "")))))

	var vp_w: float = get_viewport().get_visible_rect().size.x
	if vp_w < 10.0:
		vp_w = 720.0
	var uw: float = minf(560.0, vp_w - 20.0)
	var uh := 118.0

	var card := Control.new()
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.0
	card.anchor_bottom = 0.0
	var top_bottom: float = 180.0
	if _top_bar != null:
		top_bottom = maxf(160.0, _top_bar.offset_top + _top_bar.get_combined_minimum_size().y + 12.0)
	card.offset_left = -uw * 0.5
	card.offset_right = uw * 0.5
	card.offset_top = top_bottom
	card.offset_bottom = top_bottom + uh
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(card)
	_upgrade_info_card = card
	if _tutorial_panel != null:
		_tutorial_panel.visible = false
	card.tree_exited.connect(func() -> void:
		if (_upgrade_info_card == null or not is_instance_valid(_upgrade_info_card) or _upgrade_info_card == card) and _tutorial_panel != null and is_instance_valid(_tutorial_panel) and _last_tutorial_msg != "" and not _dismissed_tutorial_msgs.has(_last_tutorial_msg):
			_tutorial_panel.visible = true
	)

	var bg := Panel.new()
	bg.add_theme_stylebox_override("panel", BrandStyle.card_box())
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title := Label.new()
	title.text = "%s   ·   $%s" % [title_txt, GameState.format_money(price_val)]
	title.position = Vector2(19, 9)
	title.size = Vector2(uw - 88, 37)
	title.add_theme_font_size_override("font_size", 22 if title_txt.length() < 24 else 19)
	title.add_theme_color_override("font_color", BrandStyle.STRAWBERRY_DARK)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title)
	var description := Label.new()
	description.text = desc_txt
	description.position = Vector2(19, 44)
	description.size = Vector2(uw - 90, 64)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 18)
	description.add_theme_color_override("font_color", BrandStyle.COCOA)
	description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(description)

	var close_btn := _make_close_x_button(func() -> void:
		if is_instance_valid(card):
			var out_tw := card.create_tween().set_parallel(true)
			out_tw.tween_property(card, "modulate:a", 0.0, 0.18)
			out_tw.tween_property(card, "scale", Vector2(0.92, 0.92), 0.18)
			out_tw.chain().tween_callback(card.queue_free)
	)
	card.add_child(close_btn)

	close_btn.position = Vector2(uw-68, 29)
	close_btn.size = Vector2(52,52)
	# Cerrar con la X o despejar la zona de trabajo tras mostrar el aviso.
	var dismiss := card.create_tween()
	dismiss.tween_interval(6.0)
	dismiss.tween_property(card,"modulate:a",0.0,0.22)
	dismiss.tween_callback(card.queue_free)
	card.pivot_offset = Vector2(uw * 0.5, uh * 0.5)
	card.scale = Vector2(0.86, 0.86)
	card.modulate.a = 0.0
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.18)


func _default_upgrade_desc(target: String) -> String:
	match target:
		"carry": return "Aumenta la cantidad máxima de productos que puedes cargar."
		"speed": return "Camina y reparte pedidos más rápido."
		"machine_speed": return "Acelera la producción de todas las máquinas."
		"machine_output": return "Cada máquina fabrica unidades adicionales por ciclo."
		"machine_capacity": return "Amplía las pilas de entrada y salida en toda la fábrica."
		"machine_wear": return "Reduce el desgaste y las paradas por avería."
		"auto_repair": return "Las máquinas averiadas se reparan solas y gratis."
		"worker_boost": return "Los ayudantes trabajan más ágil, cargan más y la fábrica produce +8% más rápido."
		"harvest_speed": return "Cosecha exterior mucho más rápida y con mejor rendimiento."
		"counter_stock": return "El equipo repone más unidades por variedad. Tú puedes entregar toda tu carga."
		"sell_value": return "Incrementa el valor de venta de todos tus productos."
		"marketing": return "Trae clientes más seguido al mostrador."
		"tip_bonus_extra": return "Aumenta las propinas de clientes rápidos y mesas."
		"player_pro": return "Sube tu capacidad de carga y tu velocidad."
		"empire_boost": return "Potencia ventas, máquinas y flujo de clientes."
		_: return "Mejora permanente para tu fábrica."


