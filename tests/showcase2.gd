extends Node
## Exhibición de las máquinas de zonas 2-4 en fila.

var main: Node = null

const ROW := [
	["refinery_turbo", Vector3(-6.0, 0.0, -2.4)],
	["plate_mill_robusta", Vector3(-4.0, 0.0, -2.4)],
	["rocket_bench_turbo", Vector3(-2.0, 0.0, -2.4)],
	["vehicle_assembler_directa", Vector3(0.0, 0.0, -2.4)],
	["tank_factory_robusta", Vector3(2.0, 0.0, -2.4)],
	["core_lab_turbo", Vector3(4.0, 0.0, -2.4)],
	["laser_forge_directa", Vector3(6.0, 0.0, -2.4)],
]


func _ready() -> void:
	GameState.money = 999999
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().create_timer(0.4).timeout

	for entry in ROW:
		main._spawn_machine(entry[0], false)
	await get_tree().create_timer(0.3).timeout

	for entry in ROW:
		var m = _find(entry[0])
		if m != null:
			m.position = entry[1]

	var feeds := {
		"refinery_turbo": ["scrap_engine", "scrap_engine"],
		"plate_mill_robusta": ["scrap_armor", "scrap_armor"],
		"rocket_bench_turbo": ["ingot", "engine_part"],
		"vehicle_assembler_directa": ["ingot", "engine_part"],
		"tank_factory_robusta": ["armor_plate", "engine_part"],
		"core_lab_turbo": ["scrap_core"],
		"laser_forge_directa": ["core_refined", "ingot"],
	}
	for mid in feeds:
		var m = _find(mid)
		if m == null:
			continue
		for i in range(4):
			for item in feeds[mid]:
				m.add_input_item(item)


func _find(machine_id: String) -> Node:
	for m in main._machines:
		if is_instance_valid(m) and m.machine_id == machine_id:
			return m
	return null
