extends Node
const Profile := preload("res://tests/test_profile.gd")
## Turnos sin inventario inicial ni intervención del jugador.
const Economy := preload("res://scripts/economy/branch_economy.gd")

func _ready() -> void:
	if not Profile.isolated():
		get_tree().quit(2)
		return
	Engine.physics_ticks_per_second = 30
	var errors := 0
	for branch in Economy.IDS:
		if not OS.get_cmdline_user_args().is_empty() and not branch in OS.get_cmdline_user_args():
			continue
		var ok := await run_shift(branch)
		if not ok:
			errors += 1
			push_error("El equipo no llegó a vender en " + branch)
	await Profile.drain_audio(get_tree())
	print("TURNOS · FALLOS ", errors)
	get_tree().quit(1 if errors else 0)

func run_shift(branch: String) -> bool:
	seed(132)
	GameState._reset_runtime_state()
	GameState.money = 10000000
	GameState.unlock_branch(branch, Economy.PRICES[Economy.IDS.find(branch)])
	GameState.enter_branch(branch)
	GameState.tutorial_step = 6
	for pad in GameState.config.pads:
		if pad.id in ["pad_mixer","pad_counter","pad_oven","pad_glazer","pad_decorator","pad_renovation"] or pad.id.begins_with("pad_worker_"):
			GameState.mark_pad_purchased(pad)
	var shop: Node = load("res://scenes/main.tscn").instantiate()
	add_child(shop)
	print("Turno ",branch," con ",shop._helpers.size()," empleados")
	for i in range(30*150):
		await get_tree().physics_frame
		if i%600 == 599 or GameState.units_sold > 0:
			var summary := []
			for worker in shop._helpers:
				summary.append([worker.role_name,worker.position.snapped(Vector3.ONE*0.1),worker.carried_items.size()])
			print((i+1)/30," s  ",summary," stock ",shop.counter.stored_items.size()," ventas ",GameState.units_sold)
		if GameState.units_sold > 0:
			break
	if GameState.units_sold == 0:
		for worker in shop._helpers:
			if worker.get_slide_collision_count():
				print(worker.get_slide_collision(0).get_collider().get_path())
			print(worker.role_name, " destino ",worker._target_pos," ruta ",worker._path," velocidad ",worker._last_real_speed)
	var success := GameState.units_sold > 0 and GameState.till > 0
	shop.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return success
