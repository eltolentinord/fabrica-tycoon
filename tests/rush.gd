extends Node
## Cola de ocho pedidos individuales, incluidas todas las ampliaciones del comedor.
const Profile := preload("res://tests/test_profile.gd")
const Economy := preload("res://scripts/economy/branch_economy.gd")

func _ready() -> void:
	if not Profile.isolated():
		get_tree().quit(2)
		return
	Engine.physics_ticks_per_second = 30
	var errors := 0
	for branch in Economy.IDS:
		if not await run_rush(branch):
			push_error("Servicio incompleto en " + branch)
			errors += 1
	await Profile.drain_audio(get_tree())
	print("COLA · FALLOS ", errors)
	get_tree().quit(1 if errors else 0)


func run_rush(branch: String) -> bool:
	seed(230)
	GameState._reset_runtime_state()
	GameState.money = 1000000
	GameState.unlock_branch(branch, Economy.PRICES[Economy.IDS.find(branch)])
	GameState.enter_branch(branch)
	for pad in GameState.config.pads:
		if pad.id in ["pad_mixer","pad_counter","pad_oven","pad_renovation"]:
			GameState.mark_pad_purchased(pad)
	for n in [3,4]:
		GameState.mark_pad_purchased({"id":"pad_table_%d" % n, "type":"unlock"})
	var shop: Node = load("res://scenes/main.tscn").instantiate()
	add_child(shop)
	shop._spawn_timer = 1000
	var order := {"id":"vecino", "min_quality":1, "patience":50, "bulk_count":1, "dine_in":true}
	var guests := []
	for i in shop.MAX_QUEUE:
		shop.counter.add_product(GameState.get_base_product())
		var lane := 9.55 if branch == "donuts_3" else 9.30
		var start := Vector3(-0.8 - i*1.12,0.06,lane)
		shop._spawn_pedestrian_customer(order,start,Vector3(14,0.06,lane),null)
		guests.append(shop._customer_queue.back())
	for frame in range(30*65):
		await get_tree().physics_frame
		if shop._visible_customer_count() == 0:
			break
	var clean_exit: bool = shop._customer_queue.is_empty()
	for guest in guests:
		if guest.state != guest.State.IDLE:
			print("Cliente pendiente ",guest.state," en ",guest.position," destino ",guest.target_pos," mesa ",guest._table_pos)
			clean_exit = false
	var tips := 0
	for table in shop._dining_tables._tables:
		if table.tip > 0:
			tips += 1
	print(branch," ventas ",GameState.units_sold," mesas ",tips," salidas ",guests.size()-shop._visible_customer_count())
	var ok: bool = clean_exit and GameState.units_sold == guests.size() and tips == shop._dining_tables.base_count+2
	shop.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	return ok
