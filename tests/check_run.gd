extends Node
const Profile := preload("res://tests/test_profile.gd")
## Ejecutar con CIUDAD_TEST=1 y XDG_DATA_HOME temporal.
const Econ := preload("res://scripts/economy/branch_economy.gd")
var failures := 0

func check(ok: bool, scenario: String) -> void:
	if not ok:
		failures += 1
		push_error(scenario)

func _ready() -> void:
	if not Profile.isolated():
		print("Se necesita CIUDAD_TEST=1 y XDG_DATA_HOME dentro de /tmp")
		get_tree().quit(2)
		return
	seed(85)
	GameState._reset_runtime_state()
	var city = load("res://scenes/city_map.tscn").instantiate()
	add_child(city)
	await get_tree().process_frame
	var ui = city.ui
	for card in ui.cards:
		check(ui.get_global_rect().encloses(card.get_global_rect()),"Cartel dentro de la pantalla")
		check(not card.get_global_rect().intersects(ui._dock.get_global_rect()),"Cartel fuera de la barra")
	for i in 6:
		ui.show_sheet(i)
		await get_tree().process_frame
		check(ui.get_global_rect().encloses(ui._sheet.get_child(0).get_global_rect()),"Panel dentro de la pantalla")
		ui.close_sheet()
	check(not GameState.buy_from_city("pad_oven"),"No saltar el mostrador")
	check(not GameState.buy_from_city("pad_worker_corn"),"No contratar antes de abrir")
	GameState.spend_money(10)
	GameState.set_pad_paid("pad_mixer",10)
	ui.show_sheet(0)
	ui._build("pad_mixer")
	check(GameState.money==10 and GameState.is_pad_purchased("pad_mixer"),"Compra parcial")
	ui._build("pad_counter")
	check(GameState.money==0 and GameState.branch_rate("donuts_1")==0,"Sin horno no se cobra")
	GameState.report_mission_event("harvest",8)
	check(GameState.money==250,"Financiación del horno")
	ui._build("pad_oven")
	check(GameState.money==130 and GameState.branch_rate("donuts_1")>0,"Primera línea")
	var starting_rate := GameState.branch_rate("donuts_1")
	var initial_balance := GameState.money
	GameState._idle_time = 3.0
	GameState._fraction = 0.0
	GameState.active_shop = true
	GameState._idle_time = 4.0
	GameState.active_shop = false
	check(GameState.money - initial_balance == floori(starting_rate * 3.0), "No cobrar el turno activo dos veces")
	ui.show_sheet(4)
	GameState.report_mission_event("sell",5)
	var reward: int = ui._reward()
	var balance := GameState.money
	ui._claim()
	ui._claim()
	check(GameState.claimed_goals == 1 and GameState.money == balance + reward, "Recompensa de ventas única")
	ui.show_sheet(5)
	ui._toggle(0)
	ui._toggle(1)
	ui._toggle(2)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "Silenciar música")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "Silenciar efectos")
	check(GameState.gfx_quality == 0 and not city.sun.shadow_enabled, "Modo rápido")
	ui._toggle(0)
	ui._toggle(1)
	ui._toggle(2)
	ui._toggle(2)
	ui.show_sheet(0)
	GameState.money = 2000000
	for i in [1,2]:
		ui._select(i)
		var before := GameState.money
		ui._unlock()
		check(GameState.current_branch_id==Econ.IDS[i] and GameState.money==before-Econ.PRICES[i],"Comprar local")
		for pid in ["pad_mixer","pad_counter","pad_oven"]: ui._build(pid)
	ui.close_sheet()
	city.queue_free()
	await get_tree().process_frame
	for bid in Econ.IDS:
		await exercise(bid)
	GameState.active_shop = false
	GameState._fraction = 0
	GameState._last_saved_unix = int(Time.get_unix_time_from_system())-9000
	var cash := GameState.money
	var rate := 0.0
	for bid in Econ.IDS: rate += GameState.branch_rate(bid)
	GameState._compute_offline_earnings()
	GameState._compute_offline_earnings()
	check(absi(GameState.money-cash-floori(7200*rate))<=1,"Tope de 2 h sin duplicar")
	var before := GameState.money
	GameState.load_game()
	check(GameState.money==before and GameState.current_branch_id=="donuts_3","Recarga de sucursal")
	var legacy := {"version":3, "money":531, "purchased_pads":["pad_mixer"], "pad_paid":{"pad_counter":4}}
	var file := FileAccess.open(GameState.SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(legacy))
	file.close()
	GameState.load_game()
	check(GameState.current_branch_id == "donuts_1" and GameState.money == 531, "Saldo histórico")
	check(GameState.is_pad_purchased("pad_mixer") and GameState.get_pad_paid("pad_counter") == 4, "Compras históricas")
	await Profile.drain_audio(get_tree())
	print("FALLOS ",failures)
	get_tree().quit(1 if failures else 0)

func exercise(bid: String) -> void:
	GameState.enter_branch(bid)
	print("LOCAL ",bid," tasa ",GameState.branch_rate(bid))
	for pid in ["pad_renovation","pad_upg_carry","pad_glazer","pad_upg_speed","pad_decorator"]:
		GameState.buy_from_city(pid)
	var rate := GameState.branch_rate(bid)
	check(GameState.buy_from_city("pad_worker_corn"),"Contrato "+bid)
	check(GameState.branch_rate(bid)>rate,"Aumento de ingresos")
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	print("  límites ",main.plot_manager.get_camera_bounds()," slots ",main.plot_manager._slots.keys())
	check(main.plot_manager.is_slot_built("counter"),"Apertura del mostrador "+bid)
	check(main._machines.size()==4 and main._helpers.size()==1,"Restaurar máquinas y equipo "+bid)
	check(main.plot_manager.has_node("Pavimento"),"Pavimento del local "+bid)
	check(main.plot_manager.get_node("Acabados").visible,"Renovación visible "+bid)
	check(main.counter.desk_mesh.mesh != null,"Vitrina "+bid)
	check(main.player.find_child("Toque",true,false) != null,"Uniforme de cocina "+bid)
	check(main.hud._carry_gauge.max_value == GameState.max_carry,"Capacidad en HUD "+bid)
	GameState.mission_index = 1
	GameState.mission_progress = 0
	for m in main._machines:
		check(m._has_model,"Malla "+m.machine_id)
		check(m.has_node("BancoDeTrabajo"),"Base de "+m.machine_id)
		check(not m._anim_parts.is_empty(),"Piezas móviles de "+m.machine_id)
		check(m.input_pad.has_node("Muestra") and m.output_pad.has_node("Muestra"),"Bandejas de "+m.machine_id)
		for item in m.inputs:
			for j in int(m.inputs[item]): check(m.add_input_item(item),"Entrada "+item)
		m._handle_production(m.process_time+0.1)
		check(m.output_items.has(m.output_type) and m.input_items.is_empty(),"Procesar "+m.machine_id)
		check(not m.output_pad.get_node("Muestra").visible and m.input_pad.get_node("Muestra").visible, "Sustitución de muestra por lote real "+m.machine_id)
		var stack := m.output_stack.get_node_or_null(NodePath(m.output_type)) as MultiMeshInstance3D
		check(stack != null and stack.visible and stack.multimesh.visible_instance_count == m.output_items.size(), "Unidades visibles "+m.output_type)
		check(m.can_take_output(), "Línea abierta "+bid)
		var old := GameState.get_machine_speed_mult(m.machine_id)
		check(GameState.buy_machine_upgrade(m.machine_id,"speed"),"Comprar "+m.machine_id)
		check(old<GameState.get_machine_speed_mult(m.machine_id),"Velocidad "+m.machine_id)
	check(GameState.mission_progress==1,"Misión de ingrediente intermedio")
	var mixer = main._machines.front()
	for item in mixer.inputs:
		for j in int(mixer.inputs[item]): mixer.add_input_item(item)
	var inputs: Array = mixer.input_items.duplicate()
	var outputs: Array = mixer.output_items.duplicate()
	while mixer.output_items.size()<mixer.max_output:
		mixer.output_items.append(mixer.output_type)
	mixer._handle_production(5.0)
	check(inputs==mixer.input_items and GameState.mission_progress==1,"Sin pérdida con salida llena")
	mixer.output_items.pop_back()
	GameState.machine_output_bonus += 1
	mixer._handle_production(5.0)
	check(inputs==mixer.input_items and mixer.output_items.size()==mixer.max_output-1, "Reservar el lote completo")
	GameState.machine_output_bonus -= 1
	mixer.output_items.assign(outputs)
	check(main.counter.max_items==int(GameState.config.machines.counter.max_items),"Capacidad del mostrador")
	check(not GameState.buy_machine_upgrade("dummy","speed"),"Máquina inexistente")
	check(GameState.buy_machine_upgrade("mixer","value") and GameState.get_item_value_mult(GameState.get_base_product())>1.0,"Valor del ingrediente")
	main.switch_zoom()
	check(main._zoom_size>19.0,"Zoom general")
	main.switch_zoom()
	main._spawn_timer=1000
	var rank := {"id":"regular","min_quality":1,"patience":36,"dine_in":true}
	for i in 6: main.counter.add_product(GameState.get_base_product())
	main._spawn_pedestrian_customer(rank,Vector3(-9,0.06,9.3),Vector3(14,0.06,9.3),null)
	var c = main._customer_queue.front()
	var seen := {}
	for i in 2820:
		await get_tree().physics_frame
		seen[c.state]=true
		if c.state==c.State.IDLE: break
	print("  recorrido ",seen," fin ",c.position," caja ",GameState.till," empleado ",main._helpers[0].position)
	check(seen.has(c.State.WAITING) and seen.has(c.State.HAPPY) and seen.has(c.State.DINING) and seen.has(c.State.LEAVING) and seen.has(c.State.IDLE),"Recorrido "+bid)
	check(GameState.till>0 and GameState.units_sold>0,"Cobro "+bid)
	var base_tables: int = main._dining_tables._tables.size()
	var tip: int = main._dining_tables._tables[0].tip
	check(tip > 0,"Propina pendiente")
	for n in [3,4]:
		var pad = main._spawned_worker_pads["pad_table_%d" % n]
		check(pad.title_label.text == "MESA %d" % (base_tables + n - 2), "Número de mesa "+bid)
		for machine in main._machines:
			for zone in [machine, machine.input_zone, machine.output_zone]:
				var diff: Vector3 = (zone.position if zone == machine else zone.global_position) - pad.position
				check(maxf(absf(diff.x), absf(diff.z)) >= 1.8, "Espacio para mesa %d en %s junto a %s" % [n, bid, machine.machine_id])
		GameState.spend_money(pad._total_price)
		pad._complete_purchase()
	check(main._dining_tables._tables.size() == base_tables + 2, "Dos ampliaciones "+bid)
	var amount := GameState.till
	var stock: Array = main.counter.stored_items.duplicate()
	main.player.add_item(GameState.get_harvest_item())
	var carried: Array = main.player.carried_items.duplicate()
	GameState.save_game()
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	GameState.load_game()
	check(GameState.till==amount,"Caja guardada")
	check(GameState.inventory.stock==stock and GameState.inventory.player==carried,"Carga y bandejas guardadas")
	var fresh = load("res://scenes/main.tscn").instantiate()
	add_child(fresh)
	check(fresh.counter.stored_items==stock and fresh.player.carried_items==carried,"Restauración del inventario")
	check(fresh._dining_tables._tables.size() == base_tables + 2, "Restaurar las mesas")
	check(fresh._dining_tables._tables[0].tip == tip and fresh._dining_tables._tables[0].dirty, "Restaurar propinas")
	check(fresh.counter.pending_cash==amount,"Billetes restaurados")
	fresh.counter._player_in_cash = fresh.player
	var balance := GameState.money
	fresh.counter._collect_cash()
	check(GameState.till==0 and GameState.money==balance+amount,"Recogida de billetes")
	fresh._dining_tables.clean_table_for_worker(0, fresh._helpers.front())
	check(GameState.money == balance + amount + tip, "Limpieza y propina")
	await get_tree().create_timer(0.55).timeout
	fresh.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
