extends Node
## Escena de exhibición: coloca las máquinas nuevas en fila para revisarlas.

var main: Node = null


func _ready() -> void:
	GameState.money = 999999
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().create_timer(0.4).timeout

	# fila principal
	main._spawn_machine("smelter_turbo", false)
	main._spawn_machine("helmet_forge_robusta", false)
	main._spawn_machine("rifle_forge_turbo", false)
	main._spawn_machine("armor_press_directa", false)

	# fuentes de zona 2 y 4
	main._spawn_machine("engine_pile", false)
	main._spawn_machine("armor_pile", false)
	main._spawn_machine("core_pile", false)
	await get_tree().create_timer(0.2).timeout

	_place("engine_pile", Vector3(-6.2, 0.0, 1.8))
	_place("armor_pile", Vector3(-3.2, 0.0, 1.8))
	_place("core_pile", Vector3(-0.2, 0.0, 1.8))

	main._spawn_counter({}, false)
	await get_tree().create_timer(0.2).timeout

	# dar materia a las máquinas para que animen "work"
	var smelter = _find("smelter_turbo")
	if smelter != null:
		for i in range(6):
			smelter.add_input_item("scrap_common")
	var helmet = _find("helmet_forge_robusta")
	if helmet != null:
		for i in range(3):
			helmet.add_input_item("ingot")
	var rifle = _find("rifle_forge_turbo")
	if rifle != null:
		for i in range(3):
			rifle.add_input_item("ingot")
	var press = _find("armor_press_directa")
	if press != null:
		for i in range(4):
			press.add_input_item("ingot")

	for i in range(3):
		main.counter.add_product("ingot")
	main._try_spawn_customer()
	main._try_spawn_customer()

	# A los 12 s mostramos el selector de máquinas para revisar el HUD.
	await get_tree().create_timer(40.0).timeout
	var pad_data := {
		"type": "choice",
		"title": "ELIGE MÁQUINA",
		"choices": ["smelter_turbo", "smelter_robusta", "smelter_directa"],
	}
	main.hud.show_machine_selector(pad_data, func(_id: String) -> void: pass)


func _place(machine_id: String, pos: Vector3) -> void:
	var m = _find(machine_id)
	if m != null:
		m.position = pos


func _find(machine_id: String) -> Node:
	for m in main._machines:
		if is_instance_valid(m) and m.machine_id == machine_id:
			return m
	return null
