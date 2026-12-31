extends Node3D
## El dependiente ocupa el espacio entre dos bandejas y saluda a quien paga.
const Model := preload("res://scripts/city/model.gd")
var _body: Node3D
var _anim: AnimationPlayer
var _idle := ""
var _serve := ""
var _gesture: Tween

func _ready() -> void:
	var color: String = {"donuts_1":"ed4269","donuts_2":"15b8c4","donuts_3":"ab4963"}[GameState.current_branch_id]
	_body = WorkerUniform.create_employee_model(Color(color),"CAJA",GameState.current_branch_id)
	add_child(_body)
	_body.position = Vector3(-1.78,0,-1.02)
	var body := StaticBody3D.new()
	body.position = _body.position+Vector3.UP*0.77
	add_child(body)
	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.29
	shape.height = 1.52
	col.shape = shape
	body.add_child(col)
	_anim = _body.find_child("AnimationPlayer",true,false)
	if _anim:
		WorkerUniform.inject_missing_rest_tracks(_body,_anim,["idle"])
		for clip in _anim.get_animation_list():
			if "idle" in clip and not "carry" in clip: _idle = clip
			if "drop" in clip: _serve = clip
		if _idle:
			_anim.get_animation(_idle).loop_mode = Animation.LOOP_LINEAR
			_anim.play(_idle)
	var m := Model.new()
	preload("res://scripts/world/shop_art.gd").shadow(self,Vector2(1.35,1.23),_body.position)
	m.box(Vector3(-1.78,1.04,-0.12),Vector3(0.72,0.15,0.55),"394462")
	m.box(Vector3(-1.78,1.26,0.02),Vector3(0.66,0.43,0.15),"394462",Vector3(-0.23,0,0))
	m.box(Vector3(-1.78,1.26,0.11),Vector3(0.54,0.32,0.04),"70ebbe",Vector3(-0.23,0,0))
	m.soft(Vector3(0,0.132,1.893),Vector3(8.68,0.019,2.106),0.56,"fff0cb")
	m.soft(Vector3(0,0.146,1.893),Vector3(8.5,0.018,1.94),0.52,color)
	for i in 8:
		var p := Vector3(i*1.04-3.62,0.159,1.88)
		m.tube(p,0.287,0.008,"ffefcb",1,Vector3.ZERO,16)
		m.tube(p+Vector3.UP*0.006,0.205,0.011,color)
	m.build(self,"Caja")

func hand_over(guest: Node3D) -> void:
	if _gesture: _gesture.kill()
	if _anim and _serve: _anim.play(_serve,0.1)
	var diff := guest.global_position-_body.global_position
	_gesture = create_tween()
	_gesture.tween_property(_body,"rotation",Vector3(0.16,atan2(diff.x,diff.z),0),0.16)
	_gesture.tween_interval(0.18)
	_gesture.tween_property(_body,"rotation",Vector3.ZERO,0.27)
	_gesture.tween_callback(func() -> void:
		if _anim and _idle: _anim.play(_idle,0.14)
	)
