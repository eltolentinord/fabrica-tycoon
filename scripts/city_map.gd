extends Node3D
const District := preload("res://scripts/city/district.gd")
@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var sun: DirectionalLight3D = $SunLight
@onready var hud: CanvasLayer = $HUD
var district := District.new()

func _ready() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff8fa")
	env.ambient_light_energy = 0.44
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	$WorldEnvironment.environment = env
	sun.rotation_degrees = Vector3(-52,-25,0)
	sun.light_color = Color("fff2d9")
	sun.light_energy = 0.57
	sun.shadow_enabled = GameState.gfx_quality > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 77
	sun.shadow_opacity = 0.72
	sun.shadow_blur = 1.4
	sun.shadow_normal_bias = 0.6
	sun.shadow_bias = 0.025
	$CameraRig.rotation_degrees = Vector3(-47,27,0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 37.3
	camera.far = 89
	camera.position.z = 42
	camera.current = true
	add_child(district)
	district.setup()
	_build_ui()

const CityHUD := preload("res://scripts/ui/city_hud.gd")
const Economy := preload("res://scripts/economy/branch_economy.gd")
var ui := CityHUD.new()
var _leaving := false
var _hotspots: Array[Rect2] = []

func _build_ui() -> void:
	ui.refresh_city.connect(_refresh)
	ui.visit.connect(_visit)
	hud.add_child(ui)
	get_viewport().size_changed.connect(_layout)
	_layout()
	GameState.play_music("donuts_1",-10.0)
	ui.modulate.a = 0
	create_tween().tween_property(ui,"modulate:a",1.0,0.24)

func _refresh() -> void:
	sun.shadow_enabled = GameState.gfx_quality>0
	for i in 3:
		var bid: String = Economy.IDS[i]
		var tier := 0
		if GameState.is_branch_unlocked(bid):
			var snapshot := GameState.branch_view(bid)
			var bought: Array = snapshot.get("purchased_pads",[])
			tier = 1
			for pad in ["pad_counter","pad_oven","pad_renovation","pad_glazer","pad_decorator"]:
				if pad in bought:
					tier += 1
			if tier == 6 and Economy.level(snapshot)>=11:
				tier = 7
		district.set_tier(i,tier,ui.is_node_ready())

func _layout() -> void:
	if _leaving: return
	var vp := get_viewport().get_visible_rect().size
	camera.size = maxf(36.9,20.72*vp.y/vp.x)
	_hotspots.clear()
	for i in 3:
		var center := camera.unproject_position(District.PLOTS[i])
		var px := vp.y/camera.size
		var card := ui.cards[i]
		card.position.x = clampf(center.x-(126 if i==0 else 160),14,vp.x-323)
		card.position.y = minf(center.y+[2.95,3.7,4.05][i]*px,ui._dock.position.y-94)
		_hotspots.append(Rect2(center-Vector2(3.75,5.53)*px,Vector2(7.5,8.25)*px))

func _unhandled_input(event: InputEvent) -> void:
	if _leaving: return
	if event.is_action_pressed("ui_cancel") and ui._sheet.visible:
		ui.close_sheet()
	elif event is InputEventScreenTouch and event.pressed and not ui._sheet.visible:
		for i in 3:
			if _hotspots[i].has_point(event.position):
				ui._action(i)
				break

func _visit(index: int) -> void:
	var bid: String = Economy.IDS[index]
	if _leaving or not GameState.is_branch_unlocked(bid): return
	_leaving = true
	GameState.enter_branch(bid,Economy.NAMES[index])
	SoundFX.play_one_shot(self,"ui_open")
	var fade := ColorRect.new()
	hud.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(1,0.95,0.82,0)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(ui,"modulate:a",0.0,0.21)
	tw.tween_property($CameraRig,"position",District.PLOTS[index]+Vector3.UP*1.4,0.57)
	tw.tween_property(camera,"size",12.0,0.59)
	tw.tween_property(fade,"color:a",1.0,0.22).set_delay(0.38)
	tw.chain().tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/ui/loading_screen.tscn"))
