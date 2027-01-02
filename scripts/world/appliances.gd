extends RefCounted
## La maqueta utiliza la misma geometría que la máquina instalada.
const Model := preload("res://scripts/city/model.gd")

static func create(id: String) -> Node3D:
	match id:
		"cacao_roaster","choco_bar_press","choco_truffle_wheel","choco_gift_atelier":
			return preload("res://scripts/world/chocolate_line.gd").new().create(id)
		"strawberry_juicer","corn_grinder","oven","glazer","decorator":
			if GameState.current_branch_id == "donuts_2":
				return preload("res://scripts/world/cold_line.gd").create(id)
			return preload("res://scripts/world/bakery_line.gd").new().create(id)
	var file := "machine" if id.is_empty() else id.trim_suffix(".glb")
	return GameState.model("res://assets/models/"+file+".glb")


static func preview(parent: Node3D, target: String) -> void:
	if target not in ["mixer","oven","glazer","decorator"]:
		return
	var data := GameState.get_machine_config(target)
	var m := Model.new()
	var loc := Vector3(data.position[0],0,data.position[2])-parent.position
	var skin := preload("res://scripts/world/shop_art.gd").new()
	m.tube(Vector3.UP*0.142,1.258,0.163,skin.dark,1,Vector3.ZERO,28)
	m.tube(Vector3.UP*0.249,1.242,0.093,skin.BRASS,1,Vector3.ZERO,28)
	m.tube(Vector3.UP*0.313,1.16,0.077,skin.accent,1,Vector3.ZERO,28)
	m.tube(Vector3.UP*0.361,0.954,0.061,skin.CREAM,1,Vector3.ZERO,28)
	for j in 12:
		var a := TAU*j/12
		m.ball(Vector3(cos(a)*1.062,0.371,sin(a)*1.062),Vector3.ONE*0.102,"fff7ca")
	var base := m.build(parent,"Maqueta",loc)
	var appliance := create(data.model)
	appliance.scale = Vector3.ONE*0.708
	appliance.position.y = 0.497
	base.add_child(appliance)
	appliance.create_tween().set_loops().tween_property(appliance,"rotation:y",TAU,13.0).from(0.0)
	var float_anim := appliance.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_anim.tween_property(appliance,"position:y",0.647,1.28)
	float_anim.tween_property(appliance,"position:y",0.497,1.28)
