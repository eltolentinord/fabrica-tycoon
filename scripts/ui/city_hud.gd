extends Control
const Economy := preload("res://scripts/economy/branch_economy.gd")
const DockIcon := preload("res://scripts/ui/dock_icon.gd")
const INK := Color("492939")
const CREAM := Color("fff9e8")
const ROSE := Color("ed4269")
const GREEN := Color("0da971")
const BLUE := Color("387ecf")
const GOLD := Color("ffba32")
const TYPE := ["Tienda","Ayudantes","Mejoras","Más","Metas","Ajustes"]
const GOALS := [5,20,60,150,350,700]
const BRANCH_TINT := [ROSE,Color("119fa9"),Color("8b496e")]
signal visit(index: int)
signal refresh_city
var cards: Array[Button] = []
var _money: Button
var _level: Button
var _gift: Button
var _sheet: ColorRect
var _list: VBoxContainer
var _toast: Label
var _toast_tw: Tween
var _tab := -1
var _badges: Array[Panel] = []
var _dock: Panel
var _settings: Button
var _top := 0.0
var _bottom := 0.0
var _branch := 0
var _changing := false
var _balance: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_branch = Economy.IDS.find(GameState.current_branch_id)
	for i in 3:
		var card := _button(self,"",CREAM,_action.bind(i))
		card.name = Economy.IDS[i]
		card.size = Vector2(309,82)
		card.pivot_offset = card.size/2
		_icon(card,Economy.ICONS[i],57,Vector2(9,10))
		_label(card,Economy.NAMES[i],19 if i==2 else 21,INK,Vector2(67,6),Vector2(176,33))
		_label(card,"",18,INK,Vector2(67,37),Vector2(176,30))
		var badge := _label(card,"",34,Color.WHITE,Vector2(243,10),Vector2(55,55))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cards.append(card)
	_money = _button(self,"",CREAM,show_sheet.bind(0))
	_money.size = Vector2(216,72)
	_money.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_icon(_money,"coin",56,Vector2(5,4))
	_level = _button(self,"",CREAM,show_sheet.bind(3))
	_level.size = Vector2(175,72)
	_level.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_icon(_level,"star",58,Vector2(5,4))
	_gift = _button(self,"Metas",GOLD,show_sheet.bind(4))
	_gift.size = Vector2(138,72)
	_gift.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gift.add_theme_font_size_override("font_size",21)
	_icon(_gift,"city",44,Vector2(9,11))
	_settings = _button(self,"",CREAM,show_sheet.bind(5))
	_settings.size = Vector2(76,72)
	_icon(_settings,"gear",53,Vector2(12,6))
	_dock = Panel.new()
	_dock.add_theme_stylebox_override("panel",BrandStyle.card_box(CREAM,INK,34,6))
	add_child(_dock)
	for i in 4:
		var btn := _button(_dock,"",CREAM,show_sheet.bind(i))
		btn.name = TYPE[i]
		btn.set_anchor(SIDE_LEFT,i/4.0)
		btn.set_anchor(SIDE_RIGHT,(i+1)/4.0)
		btn.offset_left = 9
		btn.offset_right = -9
		btn.offset_top = 9
		btn.offset_bottom = 119
		for state in ["normal","hover"]:
			btn.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		var art := DockIcon.new()
		art.kind = i
		art.mouse_filter = MOUSE_FILTER_IGNORE
		btn.add_child(art)
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		art.offset_bottom = -30
		var name_lbl := _label(btn,TYPE[i],22,INK,Vector2(0,68),Vector2(0,33))
		name_lbl.anchor_right = 1
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badges.append(_badge(btn))
	_badges.append(_badge(_gift))
	_sheet = ColorRect.new()
	_sheet.color = Color(0.12,0.052,0.14,0.58)
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet.hide()
	_sheet.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventScreenTouch and e.pressed: close_sheet()
	)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",BrandStyle.card_box(CREAM,INK,34,8))
	_sheet.add_child(panel)
	panel.set_anchors_preset(PRESET_CENTER)
	panel.offset_left = -320
	panel.offset_right = 320
	panel.offset_top = -441
	panel.offset_bottom = 441
	panel.pivot_offset = Vector2(320,441)
	var margin := MarginContainer.new()
	for s in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+s,25)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",15)
	scroll.add_child(_list)
	_toast = _label(self,"",23,CREAM,Vector2.ZERO,Vector2(614,72))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_stylebox_override("normal",BrandStyle.card_box(INK,INK,22,2))
	_toast.hide()
	resized.connect(_layout)
	_layout()
	GameState.money_changed.connect(_money_changed)
	GameState.offline_earnings_ready.connect(_offline)
	refresh()
	var pending := GameState.consume_pending_offline()
	if pending: _offline(pending.amount,pending.seconds)
	if GameState._save_blocked: toast("Guardado bloqueado. Se conserva tu archivo original.")

func _layout() -> void:
	if not _dock: return
	if OS.get_name() in ["Android","iOS"]:
		var safe := DisplayServer.get_display_safe_area()
		var screen := DisplayServer.screen_get_size()
		_top = safe.position.y*size.y/screen.y
		_bottom = (screen.y-safe.end.y)*size.y/screen.y
	_dock.size = Vector2(minf(790,size.x-40),132)
	_dock.position = Vector2((size.x-_dock.size.x)/2,size.y-_bottom-155)
	var row := Vector2((size.x-656)/2,24+_top)
	_money.position = row
	_level.position = row+Vector2(232,0)
	_gift.position = row+Vector2(425,0)
	_settings.position = row+Vector2(580,0)
	_toast.position = Vector2((size.x-614)/2,_top+117)

func _button(parent: Node, txt: String, tint: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = FOCUS_NONE
	BrandStyle.style_button(b,tint,INK,INK if tint in [CREAM,GOLD] else Color.WHITE,26,23)
	parent.add_child(b)
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size*0.5
		b.scale = Vector2.ONE*0.95
	)
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b,"scale",Vector2.ONE,0.15).set_trans(Tween.TRANS_BACK)
	)
	b.pressed.connect(action)
	return b

func _icon(parent: Control, id: String, px: int, pos: Vector2) -> void:
	var tex := BrandStyle.make_icon_rect("icon_"+id,px)
	tex.position = pos
	parent.add_child(tex)

func _badge(b: Control) -> Panel:
	var dot := Panel.new()
	dot.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(dot)
	dot.add_theme_stylebox_override("panel",BrandStyle.card_box(ROSE,CREAM,14,0))
	dot.size = Vector2(23,23)
	dot.position = Vector2(103,3)
	return dot

func _label(parent: Node, title: String, px: int, color: Color, pos: Vector2, extent: Vector2) -> Label:
	var l := Label.new()
	l.text = title
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color",color)
	l.add_theme_font_size_override("font_size",px)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = extent
	parent.add_child(l)
	return l

func _money_changed(_amount: int) -> void:
	if not _changing: refresh()

func refresh() -> void:
	_money.text = "$"+GameState.format_money(GameState.money)
	if is_instance_valid(_balance): _balance.text = _money.text+"   "
	var lv := 0
	for i in 3:
		var id: String = Economy.IDS[i]
		var open := GameState.is_branch_unlocked(id)
		var card := cards[i]
		var sub := card.get_child(2) as Label
		var action := card.get_child(3) as Label
		var price: int = Economy.PRICES[i]
		var tint := GOLD if GameState.money>=price else Color("765d78")
		if open:
			var n := Economy.level(GameState.branch_view(id))
			lv += n
			var rate := int(GameState.branch_rate(id)*60)
			sub.text = "Nv. %d  ·  " % n + ("$%s/min" % GameState.format_money(rate) if rate>0 else "Entrar")
			tint = GREEN
		else:
			sub.text = "Abrir  ·  $"+GameState.format_money(price)
		sub.add_theme_color_override("font_color",BRANCH_TINT[i])
		action.text = "›" if open else "+"
		action.add_theme_stylebox_override("normal",BrandStyle.button_box(tint,tint.darkened(0.22),19,5))
	_level.text = "Nv. %d" % lv
	for d in _badges: d.hide()
	var next := GameState.get_next_unpurchased_pad()
	if next and GameState.money>=next.price-GameState.get_pad_paid(next.id): _badges[0].show()
	for pad in GameState.config.pads:
		if pad.get("always_visible",false) and not GameState.is_pad_purchased(pad.id) and GameState.can_build(pad) and GameState.money>=pad.price-GameState.get_pad_paid(pad.id):
			_badges[1].show()
	for mid in Economy.LINE:
		if GameState.is_pad_purchased("pad_"+mid) and GameState.money>=GameState.get_machine_upgrade_price(mid) and GameState.get_machine_level(mid)<int(GameState.get_machine_config(mid).max_level):
			_badges[2].show()
	_badges[4].visible = GameState.claimed_goals<GOALS.size() and GameState.units_sold>=GOALS[GameState.claimed_goals]
	refresh_city.emit()

func _action(i: int) -> void:
	if GameState.is_branch_unlocked(Economy.IDS[i]):
		visit.emit(i)
	else:
		_branch = i
		show_sheet(0)

func close_sheet() -> void:
	_branch = Economy.IDS.find(GameState.current_branch_id)
	_tab = -1
	_sheet.hide()
	SoundFX.play_one_shot(self,"ui_close")

func show_sheet(tab: int) -> void:
	if not _sheet.visible:
		SoundFX.play_one_shot(self,"ui_open")
		_sheet.show()
		var panel: Control = _sheet.get_child(0)
		panel.scale = Vector2.ONE*0.86
		panel.create_tween().tween_property(panel,"scale",Vector2.ONE,0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_sheet.modulate.a = 0
		_sheet.create_tween().tween_property(_sheet,"modulate:a",1.0,0.17)
	_tab = tab
	var height: float = [596,794,866,572,660,471][tab]
	var card: Control = _sheet.get_child(0)
	card.offset_top = -height/2
	card.offset_bottom = height/2
	card.pivot_offset.y = height/2
	(_list.get_parent() as ScrollContainer).scroll_vertical = 0
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var header := HBoxContainer.new()
	_list.add_child(header)
	var title := _label(header,"Ciudad Donut" if tab == 3 else TYPE[tab],36,INK,Vector2.ZERO,Vector2.ZERO)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	_balance = _label(header,_money.text+"   ",24,INK,Vector2.ZERO,Vector2.ZERO)
	_button(header,"×",ROSE,close_sheet).custom_minimum_size = Vector2(65,65)
	if tab in [0,1,2,4]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		_list.add_child(row)
		for i in 3:
			var b := _button(row,["Donas","Helados","Chocolate"][i],BRANCH_TINT[i] if i==_branch else CREAM,_select.bind(i))
			b.custom_minimum_size.y = 68
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size",22)
		_note(Economy.NAMES[_branch],28)
		if not GameState.is_branch_unlocked(Economy.IDS[_branch]):
			_note(["","Pesca fresas, bate helados y vende más durante la ola de calor.","Tuesta cacao, prensa tabletas y encadena ventas para subir tu multiplicador."][_branch])
			_buy("Abrir por $"+GameState.format_money(Economy.PRICES[_branch]),_unlock,GOLD)
			return
		_note("Turno delegado  ·  $%s/min" % GameState.format_money(int(60*GameState.branch_rate(GameState.current_branch_id))))
	match tab:
		0:
			var pad := GameState.get_next_unpurchased_pad()
			if pad:
				_note("Próxima construcción",23)
				_pad_button(pad)
			else: _note("Todas las instalaciones están construidas.")
			_buy("Entrar al local",func() -> void: visit.emit(_branch),GREEN)
		1:
			for pad in GameState.config.pads:
				if not pad.id.begins_with("pad_worker_"): continue
				if GameState.is_pad_purchased(pad.id): _note(pad.title+"   ·   En plantilla")
				elif GameState.can_build(pad): _pad_button(pad)
				else:
					var needed := []
					for p in GameState.config.pads:
						if p.id in Economy.requirements(pad) and not GameState.is_pad_purchased(p.id): needed.append(p.title.to_lower())
					_note(pad.title+"   ·   Requiere "+", ".join(needed))
			if GameState.worker_speed_level < GameState.MAX_WORKER_LEVEL:
				_buy("Ritmo del equipo  ·  $"+GameState.format_money(GameState.get_worker_speed_price()),_train.bind(true),BLUE)
			if GameState.worker_carry_level < GameState.MAX_WORKER_LEVEL:
				_buy("Carga del equipo  ·  $"+GameState.format_money(GameState.get_worker_carry_price()),_train.bind(false),BLUE)
		2:
			_note("Velocidad +15 %   ·   Capacidad +1   ·   Valor +10 %",20)
			if not GameState.is_pad_purchased("pad_mixer"):
				_note("Construye tu primera máquina para mejorar la línea.")
				_buy("Ver tienda",show_sheet.bind(0),ROSE)
			for mid in Economy.LINE:
				if not GameState.is_pad_purchased("pad_"+mid): continue
				var data := GameState.get_machine_config(mid)
				var n := GameState.get_machine_level(mid)
				if n>=int(data.max_level):
					_note(data.title+"  ·  Nivel máximo")
					continue
				_note("%s  ·  Nv. %d  ·  $%s" % [data.title,n,GameState.format_money(GameState.get_machine_upgrade_price(mid))])
				var row := HBoxContainer.new()
				_list.add_child(row)
				for i in 3:
					var b := _button(row,["Velocidad","Capacidad","Valor"][i],[BLUE,GOLD,GREEN][i],_upgrade.bind(mid,["speed","capacity","value"][i]))
					b.custom_minimum_size.y = 61
					b.size_flags_horizontal = SIZE_EXPAND_FILL
					b.add_theme_font_size_override("font_size",21)
		3:
			_note("%d de 3 locales   ·   Bonificación de venta +%d %%" % [GameState.unlocked_branches.size(),roundi((GameState.get_empire_bonus_mult()-1)*100)])
			_note("Cada local produce mientras estás en el mapa o en otra sucursal. Al cerrar el juego se cuentan hasta dos horas.")
			_buy("Metas de ventas",show_sheet.bind(4),GOLD)
			_buy("Ajustes",show_sheet.bind(5),BLUE)
		4:
			var goal := GameState.get_current_mission()
			_note("%s   %d/%d   ·   +$%s" % [goal.label,goal.progress,goal.target,GameState.format_money(goal.reward)])
			var index := GameState.claimed_goals
			if index<GOALS.size():
				_note("Ventas acumuladas   %d/%d" % [GameState.units_sold,GOALS[index]],27)
				var bar := ProgressBar.new()
				bar.max_value = GOALS[index]
				bar.value = GameState.units_sold
				bar.custom_minimum_size.y = 28
				_list.add_child(bar)
				var btn := _buy("Cobrar $"+GameState.format_money(_reward()),_claim,GOLD)
				btn.disabled = GameState.units_sold < GOALS[index]
			else: _note("¡Completaste todas las metas de ventas!")
			_buy("Jugar",func() -> void: visit.emit(_branch),GREEN)
		5:
			_buy("Música   ·   "+("No" if GameState.music_muted else "Sí"),_toggle.bind(0),ROSE)
			_buy("Efectos   ·   "+("No" if GameState.sfx_muted else "Sí"),_toggle.bind(1),GREEN)
			_buy("Calidad   ·   "+["Rápida","Media","Alta"][GameState.gfx_quality],_toggle.bind(2),BLUE)

func _note(txt: String, px := 22) -> void:
	var l := _label(_list,txt,px,INK,Vector2.ZERO,Vector2.ZERO)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.y = 45

func _buy(txt: String, action: Callable, tint: Color) -> Button:
	var b := _button(_list,txt,tint,action)
	b.custom_minimum_size.y = 76
	b.add_theme_font_size_override("font_size",23)
	return b

func _pad_button(pad: Dictionary) -> void:
	var price := int(pad.price)-GameState.get_pad_paid(pad.id)
	_buy(pad.title+"   ·   $"+GameState.format_money(price),_build.bind(pad.id),GREEN)

func _select(i: int) -> void:
	_branch = i
	if GameState.is_branch_unlocked(Economy.IDS[i]):
		GameState.enter_branch(Economy.IDS[i],Economy.NAMES[i])
		refresh()
	show_sheet(_tab)
	SoundFX.play_one_shot(self,"tick")

func _unlock() -> void:
	_changing = true
	var ok := GameState.unlock_branch(Economy.IDS[_branch],Economy.PRICES[_branch])
	if ok: GameState.enter_branch(Economy.IDS[_branch],Economy.NAMES[_branch])
	_finish(ok,"¡Nuevo local en Ciudad Donut!")

func _build(pid: String) -> void:
	_changing = true
	_finish(GameState.buy_from_city(pid),"¡Compra completada!")

func _train(speed: bool) -> void:
	_changing = true
	_finish(GameState.upgrade_worker_speed() if speed else GameState.upgrade_worker_carry(),"¡Equipo mejorado!")

func _upgrade(mid: String, stat: String) -> void:
	_changing = true
	_finish(GameState.buy_machine_upgrade(mid,stat),"¡Máquina mejorada!")

func _toggle(i: int) -> void:
	if i==0: GameState.music_muted = not GameState.music_muted
	if i==1: GameState.sfx_muted = not GameState.sfx_muted
	if i==2: GameState.gfx_quality = (GameState.gfx_quality+1)%3
	GameState.apply_graphics_quality()
	GameState.apply_audio_settings()
	GameState.save_game()
	refresh()
	show_sheet(5)
	SoundFX.play_one_shot(self,"tick")

func _reward() -> int:
	return GameState.get_item_base_value(GameState.get_base_product())*(4+GameState.claimed_goals*4)

func _claim() -> void:
	var i := GameState.claimed_goals
	if i>=GOALS.size() or GameState.units_sold<GOALS[i]: return
	var amount := _reward()
	GameState.claimed_goals += 1
	GameState.add_money(amount)
	_finish(true,"+$"+GameState.format_money(amount)+"   ·   ¡Meta alcanzada!")

func _finish(ok: bool, msg: String) -> void:
	_changing = false
	if ok:
		refresh()
		show_sheet(_tab)
		for i in 6:
			var c := BrandStyle.make_icon_rect("icon_coin",42)
			add_child(c)
			c.position = size*0.5+Vector2(randf_range(-132,132),randf_range(-30,120))
			var tw := c.create_tween()
			tw.tween_property(c,"position",_money.position+Vector2(19,14),0.52).set_delay(i*0.056).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_callback(c.queue_free)
	toast(msg if ok else "Te faltan monedas para esta compra")
	SoundFX.play_one_shot(self,"upgrade" if ok else "ui_close")

func _offline(amount: int, _seconds: int) -> void:
	toast("Ingresos sin conexión    +$"+GameState.format_money(amount))
	SoundFX.play_one_shot(self,"cash")

func toast(msg: String) -> void:
	if _toast_tw: _toast_tw.kill()
	_toast.text = msg
	_toast.show()
	_toast.modulate.a = 0
	_toast_tw = create_tween()
	_toast_tw.tween_property(_toast,"modulate:a",1.0,0.15)
	_toast_tw.tween_interval(2.2)
	_toast_tw.tween_property(_toast,"modulate:a",0.0,0.25)
	_toast_tw.tween_callback(_toast.hide)
