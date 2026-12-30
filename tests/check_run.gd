extends Node
## Prueba automática headless del re-tema PowerWAR.
## Verifica arranque, producción con receta múltiple, venta por rango, zonas.

var main: Node = null


func _ready() -> void:
	GameState.money = 999999
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout

	print("=== ARRANQUE ===")
	print("máquinas iniciales: ", _machine_ids())
	var pile = _find_machine("scrap_pile")
	print("montículo: ", pile != null)
	await get_tree().create_timer(5.0).timeout
	pile = _find_machine("scrap_pile")
	print("chatarra producida: ", pile.output_items.size() if pile != null else -1)

	print("=== FUNDIDORA (receta 2 chatarra -> lingote) ===")
	main._spawn_machine("smelter_turbo", false)
	await get_tree().create_timer(0.2).timeout
	var smelter = _find_machine("smelter_turbo")
	for i in range(4):
		smelter.add_input_item("scrap_common")
	print("entrada fundidora: ", smelter.input_items.size(), " / max ", smelter.max_input)
	await get_tree().create_timer(4.5).timeout
	print("lingotes producidos: ", smelter.output_items.size())
	print("entrada restante: ", smelter.input_items.size())

	print("=== ARMERÍA Y CLIENTE ===")
	main._spawn_counter({}, false)
	await get_tree().create_timer(0.2).timeout
	print("mostrador: ", main.counter != null, " max_items=", main.counter.max_items)
	for i in range(4):
		main.counter.add_product("ingot")
	main._try_spawn_customer()
	await get_tree().create_timer(6.0).timeout
	print("cola: ", main._customer_queue.size())
	print("dinero pendiente en caja: ", main.counter.pending_cash)
	print("stock armería: ", main.counter.stored_items.size())
	if main._customer_queue.size() > 0:
		var c = main._customer_queue[0]
		print("cliente: ", c.rank_id, " x", c.rank_mult, " pide ", c.requests,
			" paciencia ", c.patience, " estado ", c.state)

	print("=== MODELOS ANIMADOS ===")
	for mid in ["scrap_pile", "smelter_turbo", "helmet_forge_robusta", "rifle_forge_turbo",
			"armor_press_directa", "engine_pile", "armor_pile", "core_pile"]:
		if _find_machine(mid) == null:
			main._spawn_machine(mid, false)
	await get_tree().create_timer(0.4).timeout
	for mid in ["scrap_pile", "smelter_turbo", "helmet_forge_robusta", "rifle_forge_turbo",
			"armor_press_directa", "engine_pile", "armor_pile", "core_pile"]:
		var m = _find_machine(mid)
		if m == null:
			print("  FALTA ", mid)
			continue
		var anims: Array = []
		if m._anim_player != null:
			anims = m._anim_player.get_animation_list()
		print("  ", mid, " modelo=", m._has_model, " anims=", anims, " estado=", m._anim_state)

	print("=== ZONA 2 ===")
	main._expand_zone(2)
	await get_tree().create_timer(0.3).timeout
	print("máquinas tras zona 2: ", _machine_ids())

	print("=== ZONA 3 y 4 ===")
	main._expand_zone(3)
	main._expand_zone(4)
	await get_tree().create_timer(0.3).timeout
	print("máquinas tras zonas: ", _machine_ids())

	print("=== RANGOS ===")
	for i in range(6):
		var pick: Dictionary = GameState.pick_customer()
		print("  rango posible: ", pick.get("id", "?"))
	print("=== FIN ===")
	get_tree().quit()


func _find_machine(machine_id: String) -> Node:
	for m in main._machines:
		if is_instance_valid(m) and m.machine_id == machine_id:
			return m
	return null


func _machine_ids() -> Array:
	var ids: Array = []
	for m in main._machines:
		if is_instance_valid(m):
			ids.append(m.machine_id)
	return ids
