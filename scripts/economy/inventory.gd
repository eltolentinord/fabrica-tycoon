extends RefCounted
## Solo datos JSON. Las rutas de los actores y los objetos 3D se reconstruyen al entrar.
static func capture(shop: Node) -> Dictionary:
	var state := {"player":shop.player.carried_items.duplicate(),"workers":{},"line":{}}
	if shop._plantation.has_method("cargo_state"):
		state["cargo"] = shop._plantation.cargo_state()
	if shop._dining_tables:
		var tips := []
		for table in shop._dining_tables._tables:
			tips.append(table.tip)
		state["tips"] = tips
	if shop._branch_dynamics._vault_node:
		state["contract"] = shop._branch_dynamics.contract_state()
	if shop._drive_thru:
		state["drive_cash"] = shop._drive_thru._pending_cash
		state["drive_stock"] = shop._drive_thru.stock.duplicate()
	if shop.counter:
		state["stock"] = shop.counter.stored_items.duplicate()
	for helper in shop._helpers:
		state.workers[helper.role_name] = helper.carried_items.duplicate()
	for m in shop._machines:
		state.line[m.machine_id] = {
			"input":m.input_items.duplicate(),"output":m.output_items.duplicate(),
			"elapsed":m._progress_timer,"health":m.health
		}
	return state

static func restore(shop: Node, state: Dictionary) -> void:
	if state.is_empty(): return
	if shop._plantation.has_method("restore_cargo"):
		shop._plantation.restore_cargo(state.get("cargo",{}))
	if shop._dining_tables:
		var tips: Array = state.get("tips", [])
		for i in mini(tips.size(), shop._dining_tables._tables.size()):
			if int(tips[i]) > 0:
				shop._dining_tables.finish_dining_with_tip(i, int(tips[i]))
	shop._branch_dynamics.restore_contract(state.get("contract",{}))
	shop.player.carried_items.assign(state.get("player",[]))
	if shop._drive_thru:
		shop._drive_thru._pending_cash = int(state.get("drive_cash",0))
		shop._drive_thru._rebuild_cash_stack()
		shop._drive_thru.stock.assign(state.get("drive_stock",[]))
		shop._drive_thru.refresh_stock()
	if shop.counter:
		shop.counter.stored_items.assign(state.get("stock",[]))
		shop.counter._rebuild_product_stack()
	for helper in shop._helpers:
		helper.carried_items.assign(state.get("workers",{}).get(helper.role_name,[]))
		helper._rebuild_stack()
	for m in shop._machines:
		var stored: Dictionary = state.get("line",{}).get(m.machine_id,{})
		m.input_items.assign(stored.get("input",[]))
		m.output_items.assign(stored.get("output",[]))
		# Recuperar una partida guardada con masa en las manos y sin horno.
		if not m.can_take_output() and shop.player.has_item(m.output_type):
			m.output_items.append_array(shop.player.carried_items)
			shop.player.carried_items.clear()
		m._rebuild_stack(m.input_stack,m.input_items)
		m._rebuild_stack(m.output_stack,m.output_items)
		m._progress_timer = clampf(float(stored.get("elapsed",0)),0,m.process_time)
		m.health = clampf(float(stored.get("health",m.max_health)),0,m.max_health)
		if m.health<=0: m._break_machine()
		m._update_health_bar()
	shop.player._rebuild_carry_stack(false)
	GameState.set_carry_count(shop.player.carried_items.size())
