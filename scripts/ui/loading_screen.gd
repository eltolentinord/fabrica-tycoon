extends Control
## Pantalla de carga animada al entrar a una sucursal desde el mapa de ciudad.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")
# Cargar el código en el hilo principal. Los GLB sí se leen en segundo plano.
const SHOP := preload("res://scenes/main.tscn")
var _requests: Array[String] = []
var _completed := 0
const MIN_LOAD_TIME := 0.80

const TIPS := [
	"Cada sucursal tiene su propia huerta, máquinas y mejoras de productividad",
	"En Heladería Pop, aprovecha la Ola de Calor ×1.5 y sirve rápido (+40%)",
	"En Chocolatería Real, encadena ventas para subir el Combo hasta ×2.0",
	"Las mejoras Doble Tanda y Auto-Mecánico disparan toda tu producción",
	"Desbloquear más sucursales activa el Bono Imperio (+15% y +35%) en todas",
]

var _bg: TextureRect = null
var _title_box: VBoxContainer = null
var _bar_fill: Panel = null
var _bar_bg: Panel = null
var _pct_label: Label = null
var _tip_label: Label = null
var _fade_rect: ColorRect = null
var _sparkles: Array[Dictionary] = []

var _elapsed: float = 0.0
var _display_progress: float = 0.0
var _target_progress: float = 0.0
var _done_loading: bool = false
var _transitioning: bool = false
var _tip_timer: float = 0.0
var _tip_idx: int = 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_tip_idx = randi() % TIPS.size()
	_build_ui()
	_spawn_sparkles()
	var paths := ["res://assets/world/local_1.glb", "res://assets/models/player.glb", "res://assets/models/customer.glb"]
	if GameState.current_branch_id == "donuts_3":
		paths.append("res://assets/world/choco_palace.glb")
	for path in paths:
		if GameState.request_model(path):
			_requests.append(path)
	# Fade-in suave desde el mapa
	_fade_rect.color = Color(0.16, 0.09, 0.07, 1.0)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.30)


func _build_ui() -> void:
	# Fondo ilustrado con efecto Ken Burns
	var bg_holder := Control.new()
	bg_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_holder.clip_contents = true
	add_child(bg_holder)

	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var tex: Texture2D = TextureLoader.from_file("res://assets/ui/loading_bg.jpg")
	if tex != null:
		_bg.texture = tex
	else:
		bg_holder.add_child(_make_fallback_color())
	_bg.pivot_offset = Vector2(360.0, 640.0)
	bg_holder.add_child(_bg)

	# Encabezado superior en el degradado crema limpio
	_title_box = VBoxContainer.new()
	_title_box.anchor_left = 0.08
	_title_box.anchor_right = 0.92
	_title_box.anchor_top = 0.055
	_title_box.anchor_bottom = 0.22
	_title_box.add_theme_constant_override("separation", 6)
	_title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_title_box)

	var branch_name: String = GameState.pending_branch_name if GameState.pending_branch_name != "" else "LA DONUTERÍA"
	var title_lbl := Label.new()
	title_lbl.text = branch_name
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 50)
	title_lbl.add_theme_color_override("font_color", BrandStyle.STRAWBERRY)
	title_lbl.add_theme_color_override("font_outline_color", BrandStyle.CREAM)
	title_lbl.add_theme_constant_override("outline_size", 14)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.306, 0.173, 0.133, 0.48))
	title_lbl.add_theme_constant_override("shadow_offset_y", 5)
	_title_box.add_child(title_lbl)

	var sub_pill := PanelContainer.new()
	sub_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sp_style := BrandStyle.card_box(BrandStyle.COCOA, BrandStyle.GOLD, 20, 3)
	sp_style.border_width_left = 2
	sp_style.border_width_right = 2
	sp_style.border_width_top = 2
	sp_style.content_margin_left = 22
	sp_style.content_margin_right = 22
	sp_style.content_margin_top = 6
	sp_style.content_margin_bottom = 6
	sub_pill.add_theme_stylebox_override("panel", sp_style)
	_title_box.add_child(sub_pill)

	var sub_lbl := Label.new()
	sub_lbl.text = "PREPARANDO TU FÁBRICA..."
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 17)
	sub_lbl.add_theme_color_override("font_color", BrandStyle.GOLD)
	sub_pill.add_child(sub_lbl)

	# Zona inferior de progreso (sobre el degradado cálido cacao)
	var bottom := VBoxContainer.new()
	bottom.anchor_left = 0.08
	bottom.anchor_right = 0.92
	bottom.anchor_top = 0.80
	bottom.anchor_bottom = 0.96
	bottom.add_theme_constant_override("separation", 12)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bottom)

	var tip_row := HBoxContainer.new()
	tip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tip_row.add_theme_constant_override("separation", 10)
	bottom.add_child(tip_row)

	tip_row.add_child(BrandStyle.make_tag_badge("TIP", BrandStyle.GOLD, BrandStyle.GOLD_DARK, 48.0, 28.0, 13, BrandStyle.COCOA))

	_tip_label = Label.new()
	_tip_label.text = TIPS[_tip_idx]
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_label.add_theme_font_size_override("font_size", 18)
	_tip_label.add_theme_color_override("font_color", BrandStyle.CREAM)
	_tip_label.add_theme_color_override("font_outline_color", BrandStyle.COCOA)
	_tip_label.add_theme_constant_override("outline_size", 6)
	var fbold := BrandStyle.font_bold()
	if fbold != null:
		_tip_label.add_theme_font_override("font", fbold)
	tip_row.add_child(_tip_label)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(0.0, 40.0)
	bar_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(bar_wrap)

	_bar_bg = Panel.new()
	_bar_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = BrandStyle.COCOA
	bg_style.border_color = BrandStyle.GOLD
	bg_style.set_border_width_all(3)
	bg_style.border_width_bottom = 5
	bg_style.set_corner_radius_all(20)
	_bar_bg.add_theme_stylebox_override("panel", bg_style)
	bar_wrap.add_child(_bar_bg)

	_bar_fill = Panel.new()
	_bar_fill.position = Vector2(5.0, 5.0)
	_bar_fill.size = Vector2(0.0, 28.0)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = BrandStyle.STRAWBERRY
	fill_style.set_corner_radius_all(14)
	fill_style.border_color = BrandStyle.STRAWBERRY.lightened(0.35)
	fill_style.border_width_top = 4
	_bar_fill.add_theme_stylebox_override("panel", fill_style)
	bar_wrap.add_child(_bar_fill)

	_pct_label = Label.new()
	_pct_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pct_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pct_label.text = "0%"
	_pct_label.add_theme_font_size_override("font_size", 19)
	_pct_label.add_theme_color_override("font_color", BrandStyle.CREAM)
	_pct_label.add_theme_color_override("font_outline_color", BrandStyle.COCOA)
	_pct_label.add_theme_constant_override("outline_size", 6)
	bar_wrap.add_child(_pct_label)

	# Capa de transición fade
	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.16, 0.09, 0.07, 0.0)
	add_child(_fade_rect)


func _make_fallback_color() -> ColorRect:
	var c := ColorRect.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.color = Color(0.95, 0.84, 0.70)
	return c


func _spawn_sparkles() -> void:
	var colors := [
		Color(1.0, 0.92, 0.45, 0.85),
		Color(1.0, 0.56, 0.72, 0.80),
		Color(0.56, 0.90, 0.84, 0.80),
		Color(1.0, 1.0, 1.0, 0.75),
	]
	var vp_size := get_viewport_rect().size
	if vp_size.x < 10.0:
		vp_size = Vector2(720.0, 1280.0)
	for i in range(18):
		var sp := ColorRect.new()
		var sz: float = randf_range(6.0, 12.0)
		sp.size = Vector2(sz, sz)
		sp.rotation = randf() * TAU
		sp.color = colors[i % colors.size()]
		sp.position = Vector2(randf_range(24.0, vp_size.x - 24.0), randf_range(80.0, vp_size.y - 80.0))
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sp)
		move_child(sp, 1)
		_sparkles.append({
			"node": sp,
			"speed": randf_range(26.0, 62.0),
			"spin": randf_range(-1.8, 1.8),
			"sway": randf_range(12.0, 28.0),
			"phase": randf() * TAU,
			"base_x": sp.position.x,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	_tip_timer += delta
	if _tip_timer >= 2.2:
		_tip_timer = 0.0
		_tip_idx = (_tip_idx + 1) % TIPS.size()
		_tip_label.text = TIPS[_tip_idx]

	# Zoom Ken Burns suave en la ilustración
	if _bg != null:
		_bg.pivot_offset = _bg.size * 0.5
		var z: float = 1.0 + clampf(_elapsed / 4.0, 0.0, 1.0) * 0.075
		_bg.scale = Vector2(z, z)

	# Flotación sutil del título
	if _title_box != null:
		_title_box.position.y = _title_box.get_parent_area_size().y * 0.055 + sin(_elapsed * 2.6) * 5.0

	# Chispas pastel subiendo
	var vh: float = maxf(600.0, size.y)
	for s in _sparkles:
		var n: ColorRect = s["node"]
		n.position.y -= float(s["speed"]) * delta
		n.position.x = float(s["base_x"]) + sin(_elapsed * 1.9 + float(s["phase"])) * float(s["sway"])
		n.rotation += float(s["spin"]) * delta
		if n.position.y < -20.0:
			n.position.y = vh + 16.0

	# Carga real en hilo + tiempo mínimo para disfrutar la animación
	var actual := float(_completed)
	var total := _completed + _requests.size()
	for i in range(_requests.size() - 1, -1, -1):
		var progress := [0.0]
		var path := _requests[i]
		var status := ResourceLoader.load_threaded_get_status(path, progress)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			actual += float(progress[0])
			continue
		# Cada solicitud se consume una sola vez. El modelo tiene respaldo local.
		GameState.finish_model_request(path)
		_requests.remove_at(i)
		_completed += 1
		actual += 1.0
	var real_p := actual / total if total > 0 else 1.0
	var timed_p: float = clampf(_elapsed / MIN_LOAD_TIME, 0.0, 1.0)
	_target_progress = minf(real_p, timed_p) if _requests.is_empty() else minf(real_p * 0.92, timed_p)
	_display_progress = move_toward(_display_progress, _target_progress, maxf(delta * 0.95, absf(_target_progress - _display_progress) * delta * 6.0))

	if _bar_bg != null and _bar_fill != null:
		var max_w: float = maxf(0.0, _bar_bg.size.x - 10.0)
		_bar_fill.size.x = max_w * _display_progress
		_pct_label.text = "%d%%" % int(round(_display_progress * 100.0))

	if not _done_loading and _requests.is_empty() and _elapsed >= MIN_LOAD_TIME and _display_progress >= 0.985:
		_done_loading = true
		_transition_to_game()


func _transition_to_game() -> void:
	if _transitioning:
		return
	_transitioning = true
	set_process(false)
	_pct_label.text = "100%"
	var max_w: float = maxf(0.0, _bar_bg.size.x - 10.0)
	_bar_fill.size.x = max_w
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 1.0, 0.24)
	tw.tween_callback(func() -> void:
		get_tree().change_scene_to_packed(SHOP)
	)
