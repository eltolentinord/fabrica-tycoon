extends Node
## Local en funcionamiento para inspeccionar la línea sin tocar una partida real.
var branch_id := "donuts_1"

func _ready() -> void:
	if not is_test_profile():
		get_tree().quit(2)
		return
	var shop := make_shop(self, branch_id)
	shop.switch_zoom()

static func is_test_profile() -> bool:
	return OS.get_environment("CIUDAD_TEST") == "1" and OS.get_user_data_dir().begins_with("/tmp/")

static func make_shop(parent: Node, branch: String) -> Node:
	GameState._reset_runtime_state()
	if not GameState.is_branch_unlocked(branch):
		GameState.unlocked_branches.append(branch)
	GameState.enter_branch(branch)
	GameState.tutorial_step = 6
	for pad in GameState.config.pads:
		if pad.id in ["pad_mixer", "pad_counter", "pad_oven", "pad_glazer", "pad_decorator", "pad_renovation"] or pad.id.begins_with("pad_worker_"):
			GameState.mark_pad_purchased(pad)
		elif pad.type == "upgrade":
			GameState.mark_upgrade_card_seen(pad.id)
	var shop: Node = load("res://scenes/main.tscn").instantiate()
	parent.add_child(shop)
	shop.player.position = Vector3(1.5,0,3.25)
	shop.camera_rig.position = shop.player.position
	for machine in shop._machines:
		for item in machine.inputs:
			for j in 5:
				machine.add_input_item(item)
	for i in 3:
		for product in ["base_product", "mid_product", "top_product"]:
			shop.counter.add_product(GameState.get_branch_meta()[product])
		var arrival := Vector3(2.2 + i*2.15,0.06,9.55)
		var profiles := GameState.get_customers()
		var key: String = profiles.keys()[i % profiles.size()]
		var rank: Dictionary = profiles[key].duplicate()
		rank.id = key
		shop._spawn_pedestrian_customer(rank,arrival,Vector3(14,0.06,9.55),null)
	return shop
