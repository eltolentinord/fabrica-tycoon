extends Node
## Inspección cercana de las máquinas de zona 4.

var main: Node = null

const ROW := [
	["laser_forge_directa", Vector3(-3.4, 0.0, -1.0)],
	["core_lab_turbo", Vector3(0.0, 0.0, -1.0)],
	["tank_factory_robusta", Vector3(3.4, 0.0, -1.0)],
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

	main.player.position = Vector3(0.0, 0.0, 3.2)

	var feeds := {
		"core_lab_turbo": ["scrap_core"],
		"laser_forge_directa": ["core_refined", "ingot"],
		"tank_factory_robusta": ["armor_plate", "engine_part"],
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
