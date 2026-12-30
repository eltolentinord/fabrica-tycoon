class_name BrandStyle
extends RefCounted
## Sistema visual unificado "Bakery Pop" para La Donutería:
## tipografía Lato-Black/Bold, bordes táctiles biselados y badges sin emojis.

const TextureLoader := preload("res://scripts/utils/texture_loader.gd")

const CREAM := Color("#FFF9E6")             # Vanilla Cream
const CREAM_DARK := Color("#F4E8CC")
const BISCUIT_LIP := Color("#D9C09C")       # Biscuit bottom bevel
const COCOA := Color("#4A2A1E")             # Rich Cocoa outline/text
const COCOA_SOFT := Color("#6E4636")
const STRAWBERRY := Color("#FF6B8B")        # Strawberry Pink
const STRAWBERRY_DARK := Color("#B83254")
const MINT := Color("#49D08A")              # Glossy Mint Green
const MINT_DARK := Color("#228B56")
const GOLD := Color("#F4A226")              # Caramel Gold
const GOLD_DARK := Color("#B86D0D")
const SKY := Color("#3BA3E6")
const AMBER := Color("#F58F29")
const VIOLET := Color("#945CDB")
const GRASS := Color("#78C850")
const GRASS_DARK := Color("#468728")

static var _font_black: FontFile = null
static var _font_bold: FontFile = null
static var _global_theme: Theme = null
static var _icon_cache: Dictionary = {}


static func get_icon_texture(icon_name: String) -> Texture2D:
	if _icon_cache.has(icon_name):
		return _icon_cache[icon_name] as Texture2D
	var path := "res://assets/ui/icons/%s.png" % icon_name
	var tex: Texture2D = TextureLoader.from_file(path)
	if tex != null:
		_icon_cache[icon_name] = tex
	return tex


static func make_icon_rect(icon_name: String, icon_size: float = 28.0) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_icon_texture(icon_name)
	tr.custom_minimum_size = Vector2(icon_size, icon_size)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


static func make_pastry_card(radius: int = 20, lip: int = 5, bg: Color = CREAM, border: Color = COCOA) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = 3
	s.border_width_right = 3
	s.border_width_top = 3
	s.border_width_bottom = 3 + lip
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.22, 0.10, 0.05, 0.26)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	return s


static func add_specular_shine(ctrl: Control, radius: int = 12, alpha: float = 0.28) -> void:
	if ctrl == null or ctrl.has_node("_SpecularShine"):
		return
	var shine := Panel.new()
	shine.name = "_SpecularShine"
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.set_anchors_preset(Control.PRESET_TOP_WIDE)
	shine.offset_left = 6
	shine.offset_right = -6
	shine.offset_top = 3
	shine.offset_bottom = 14
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 1.0, 1.0, alpha)
	st.set_corner_radius_all(radius)
	shine.add_theme_stylebox_override("panel", st)
	ctrl.add_child(shine)


static func make_glossy_btn(btn: Button, bg: Color, lip_col: Color, font_col: Color, font_size: int, radius: int = 16) -> void:
	style_button(btn, bg, lip_col, font_col, font_size, radius)
	add_specular_shine(btn, max(6, radius - 4), 0.26)


static func font_black() -> FontFile:
	if _font_black == null:
		_font_black = _load_font("res://assets/fonts/Lato-Black.ttf")
	return _font_black


static func font_bold() -> FontFile:
	if _font_bold == null:
		_font_bold = _load_font("res://assets/fonts/Lato-Bold.ttf")
	return _font_bold


static func _load_font(res_path: String) -> FontFile:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as FontFile
		if loaded != null:
			return loaded
	if FileAccess.file_exists(res_path):
		var f := FontFile.new()
		f.data = FileAccess.get_file_as_bytes(res_path)
		if f.data.size() > 0:
			return f
	push_warning("BrandStyle: no se pudo cargar fuente " + res_path)
	return null


static func apply_global_theme(root_window: Window) -> void:
	if root_window == null:
		return
	if _global_theme == null:
		_global_theme = Theme.new()
		var fb := font_bold()
		var fk := font_black()
		if fb != null:
			_global_theme.default_font = fb
		if fk != null:
			_global_theme.set_font("font", "Button", fk)
			_global_theme.set_font("font", "Label", fk)
	root_window.theme = _global_theme


static func card_box(bg: Color = CREAM, border: Color = COCOA, radius: int = 20, lip: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = 3
	s.border_width_right = 3
	s.border_width_top = 3
	s.border_width_bottom = 3 + lip
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.18, 0.08, 0.05, 0.24)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 4)
	return s


static func button_box(bg: Color, lip_col: Color, radius: int = 16, lip: int = 5) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = lip_col
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 2 + lip
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func style_button(btn: Button, bg: Color, lip_col: Color, font_col: Color, font_size: int, radius: int = 16) -> void:
	var norm := button_box(bg, lip_col, radius, 4)
	var hov := button_box(bg.lightened(0.08), lip_col, radius, 4)
	var prs := button_box(bg.darkened(0.06), lip_col, radius, 1)
	prs.content_margin_top = 11
	prs.content_margin_bottom = 5
	var dis := button_box(Color(0.76, 0.74, 0.72), Color(0.56, 0.54, 0.52), radius, 3)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.94, 0.92))
	btn.add_theme_font_size_override("font_size", font_size)
	var fk := font_black()
	if fk != null:
		btn.add_theme_font_override("font", fk)


static func make_coin_badge(diameter: float = 34.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(diameter, diameter)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := StyleBoxFlat.new()
	s.bg_color = GOLD
	s.border_color = GOLD_DARK
	s.set_border_width_all(3)
	s.set_corner_radius_all(int(diameter * 0.5))
	p.add_theme_stylebox_override("panel", s)
	var l := Label.new()
	l.text = "$"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(diameter * 0.58))
	l.add_theme_color_override("font_color", COCOA)
	var fk := font_black()
	if fk != null:
		l.add_theme_font_override("font", fk)
	p.add_child(l)
	return p


static func make_tag_badge(txt: String, bg: Color, border_col: Color, min_w: float = 54.0, height: float = 44.0, font_size: int = 16, text_col: Color = Color.WHITE) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(min_w, height)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border_col
	s.border_width_left = 2
	s.border_width_right = 2
	s.border_width_top = 2
	s.border_width_bottom = 4
	s.set_corner_radius_all(12)
	s.content_margin_left = 8
	s.content_margin_right = 8
	p.add_theme_stylebox_override("panel", s)
	var l := Label.new()
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", text_col)
	if text_col == Color.WHITE:
		l.add_theme_color_override("font_outline_color", border_col.darkened(0.25))
		l.add_theme_constant_override("outline_size", 3)
	var fk := font_black()
	if fk != null:
		l.add_theme_font_override("font", fk)
	p.add_child(l)
	return p
