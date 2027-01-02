extends Node
const Profile := preload("res://tests/test_profile.gd")
const Demo := preload("res://tests/showcase.gd")

func _ready() -> void:
	if not Profile.isolated():
		get_tree().quit(1)
		return
	GameState._reset_runtime_state()
	var args := OS.get_cmdline_user_args()
	var choice := "city" if args.is_empty() else args[0]
	if choice not in ["city", "start", "start_2", "start_3", "press_3", "donuts_1", "donuts_2", "donuts_3"]:
		get_tree().quit(1)
		return
	var scene: Node
	if choice == "city":
		scene = load("res://scenes/city_map.tscn").instantiate()
		add_child(scene)
	elif choice.begins_with("start") or choice == "press_3":
		if choice != "start":
			var branch := "donuts_"+choice.right(1)
			GameState.unlocked_branches.append(branch)
			GameState.enter_branch(branch)
		if choice == "press_3":
			for pad in GameState.config.pads:
				if pad.id in ["pad_mixer","pad_counter","pad_oven"]:
					GameState.mark_pad_purchased(pad)
		scene = load("res://scenes/main.tscn").instantiate()
		add_child(scene)
	else:
		scene = Demo.make_shop(self, choice)
	if choice == "press_3":
		scene.switch_zoom()
		scene.camera.size = scene._zoom_size
	for i in 7:
		await RenderingServer.frame_post_draw
	await snap(choice)
	if choice=="city" and scene.get("ui") != null:
		scene.ui.show_sheet(0)
		for i in 9:
			await RenderingServer.frame_post_draw
		await snap("shop")
	elif choice.begins_with("donuts"):
		scene.player.position = scene._machines[1].position+Vector3(1.5,0,1.5)
		scene.camera_rig.position = scene.player.position
		for i in 8:
			await RenderingServer.frame_post_draw
		await snap(choice+"_machines")
		scene.switch_zoom()
		scene.camera.size = scene._zoom_size
		scene.player.position = Vector3(0.22,0,0.7)
		scene.camera_rig.position = scene.player.position
		await RenderingServer.frame_post_draw
		await snap(choice+"_wide")
	scene.queue_free()
	await get_tree().process_frame
	await Profile.drain_audio(get_tree())
	get_tree().quit()

func snap(id: String) -> void:
	await RenderingServer.frame_post_draw
	print(id," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_viewport().get_texture().get_image().save_png("/tmp/"+id+".png")
