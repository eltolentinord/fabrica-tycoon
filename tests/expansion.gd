extends Node
## Compras locales sucesivas, reservas llenas, muelle y restauración del inventario.
const Profile := preload("res://tests/test_profile.gd")
const Economy := preload("res://scripts/economy/branch_economy.gd")
var errors := 0


func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		errors += 1


func _ready() -> void:
	if not Profile.isolated():
		get_tree().quit(2)
		return
	await get_tree().process_frame
	for branch in Economy.IDS:
		await exercise(branch)
	await Profile.drain_audio(get_tree())
	print("AMPLIACIÓN · FALLOS ",errors)
	get_tree().quit(1 if errors else 0)


func exercise(branch: String) -> void:
	GameState._reset_runtime_state()
	GameState.money = 20000000
	GameState.unlock_branch(branch,Economy.PRICES[Economy.IDS.find(branch)])
	GameState.enter_branch(branch)
	GameState.tutorial_step = 6
	for pad in GameState.config.pads:
		GameState.mark_upgrade_card_seen(pad.id)
	var shop: Node = load("res://scenes/main.tscn").instantiate()
	add_child(shop)
	var plan: RefCounted = shop.plot_manager._interior
	var player: Node3D = shop.player
	var dock: Node3D = shop._plantation
	shop._spawn_timer = 500
	check(plan._rooms == 1 and not plan._open and shop._dining_tables._tables.is_empty(),"Taller inicial "+branch)
	if branch=="donuts_3":
		player.position = dock.DOCK_LOAD_POS
		for i in GameState.max_carry:
			player.add_item("cacao")
		dock._update_barge(0.02)
		check(player.carried_items.is_empty() and dock.cargo_state().dock == GameState.max_carry,"Descargar todo en el muelle")
		for i in 15:
			dock._update_barge(0.2)
		check(dock._barge_cargo == dock._barge_max and dock._dock_stock == GameState.max_carry-dock._barge_max,"Reserva del muelle")
		var saved: Dictionary = shop.Inventory.capture(shop)
		check(saved.cargo.dock == GameState.max_carry,"Guardar carga en tránsito")
		dock._update_barge(5.0)
		check(dock._pending_roast == 15,"Conservar entrega anterior al tostador")
		player.position = Vector3(-10.12,0,-2.15)
	var stages := 1
	for step in 12:
		if GameState.is_pad_purchased("pad_decorator"):
			break
		var pad: Node3D = shop._active_pad
		var id: String = pad.pad_data.target
		if id in ["oven","glazer","decorator"]:
			stages += 1
			var xyz: Array = GameState.get_machine_config(id).position
			var future := Vector3(xyz[0],0,xyz[2])
			check(shop._npc_nav._grid.is_point_solid(shop._npc_nav._world_to_cell_clamped(Vector3(future.x,0,-1.45))),"Cierre de obra "+id+" "+branch)
		check(shop._npc_nav.is_walkable(pad.position),"Acceso a "+pad.pad_data.id+" "+branch)
		pad._complete_purchase()
		shop._rebuild_npc_nav()
		check(plan._rooms == stages,"Número de salas "+id)
		if id == "counter":
			check(plan._open and shop._dining_tables._tables.size()>=2,"Mostrador y comedor")
		if id == "mixer" and branch=="donuts_3":
			dock._update_barge(0.1)
			check(shop._machines.front().input_items.size()==15 and dock._pending_roast == 0,"Cacao al instalar el tostador")
		await get_tree().process_frame
	check(stages == 4 and shop._machines.size()==4,"Todas las salas "+branch)
	for m in shop._machines:
		check(shop._npc_nav.is_walkable(m.input_zone.global_position) and shop._npc_nav.is_walkable(m.output_zone.global_position),"Bandejas accesibles "+m.machine_id+" "+branch)
		var item: String = m.inputs.keys().front()
		var limit: int = m.max_input+GameState.machine_cap_bonus
		m.input_items.clear()
		m.add_input_item(item,limit)
		for i in GameState.max_carry:
			player.add_item(item)
		m._on_input_entered(player)
		m._handle_player_transfers(0.1)
		m._on_input_exited(player)
		check(player.carried_items.is_empty() and m.input_items.size()==limit+GameState.max_carry,"Entrega completa "+m.machine_id)
		check(m.input_stack.get_node(NodePath(item)).multimesh.visible_instance_count==8,"Altura limitada "+m.machine_id)
		check(not m.wants_delivery(item) and m.can_accept(item),"Reposición automática acotada")
		m._handle_production(12.0)
		check(m.input_items.size()==limit+GameState.max_carry-int(m.inputs[item]),"Procesar la reserva")
	var shopfront: Node3D = shop.counter
	for item in [GameState.get_base_product(),GameState.get_mid_product(),GameState.get_top_product()]:
		shopfront.add_product(item,shopfront.max_items)
		for i in GameState.max_carry:
			player.add_item(item)
		shopfront._on_drop_entered(player)
		shopfront._try_take_from_player()
		shopfront._on_drop_exited(player)
		check(player.carried_items.is_empty() and shopfront.get_stock_count(item)==shopfront.max_items+GameState.max_carry,"Vitrina sin tope "+item)
		check(shopfront.sell_item_type(item).sold,"Venta de la reserva "+item)
	shop._spawn_drive_thru(false)
	for i in GameState.max_carry:
		player.add_item(GameState.get_base_product())
	shop._drive_thru._receive_order_stock()
	check(shop._drive_thru.stock.size()==GameState.max_carry and player.carried_items.is_empty(),"Ventanilla en espera")
	if branch == "donuts_3":
		var dyn: Node = shop._branch_dynamics
		player.position = dyn._vault_pos + Vector3.RIGHT
		for i in GameState.max_carry:
			player.add_item(dyn.contract_item)
		dyn._process(0.2)
		check(player.carried_items.is_empty() and dyn._deposits[dyn.contract_item] == GameState.max_carry-1 and dyn.contract_have == 1,"Excedente del contrato")
	var state: Dictionary = shop.Inventory.capture(shop)
	shop._drive_thru.stock.clear()
	shopfront.stored_items.clear()
	shop._machines.front().input_items.clear()
	shop.Inventory.restore(shop,state)
	check(shop.Inventory.capture(shop) == state,"Restaurar todos los excedentes "+branch)
	print(branch," · salas ",stages," · stock ",state.stock.size())
	shop.queue_free()
	await get_tree().process_frame
