extends SceneTree
## Prueba externa del paquete. Ejecutar con el PCK como proyecto y un perfil
## temporal bajo /tmp. El archivo de prueba queda fuera del juego distribuido.
var errors := 0

func _initialize() -> void:
	run.call_deferred()


func verify(ok: bool, task: String) -> void:
	if not ok:
		push_error(task)
		errors += 1


func run() -> void:
	if OS.get_environment("CIUDAD_TEST") != "1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		quit(2)
		return
	var state = root.get_node("GameState")
	verify(FileAccess.file_exists("res://project.binary"),"Falta la configuración exportada")
	verify(not ResourceLoader.exists("res://tests/shift.tscn"),"Se incluyeron escenas de pruebas")
	state._reset_runtime_state()
	change_scene_to_file("res://scenes/city_map.tscn")
	await scene_changed
	await create_timer(0.41).timeout
	verify(current_scene.district.shops.size() == 3, "Fachadas del mapa")
	unload_current_scene()
	await process_frame
	state.money = 1000000
	for bid in ["donuts_1", "donuts_2", "donuts_3"]:
		if not state.is_branch_unlocked(bid):
			state.unlocked_branches.append(bid)
		state.enter_branch(bid)
		for pad in state.config.pads:
			if pad.id in ["pad_mixer","pad_counter","pad_oven","pad_renovation","pad_glazer","pad_decorator"]:
				state.mark_pad_purchased(pad)
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		await create_timer(0.41).timeout
		var shop = current_scene
		verify(shop._machines.size()==4 and shop.counter!=null, "Producción de "+bid)
		verify(shop.plot_manager.get_node("Acabados").visible, "Reforma de "+bid)
		for machine in shop._machines:
			verify(machine._has_model and not machine._anim_parts.is_empty(), machine.machine_id)
		verify(state._music_player.playing,"Música de "+bid)
		print("PCK · ",bid," · ",shop._machines.size()," máquinas")
		unload_current_scene()
		await process_frame
	state._music_player.stop()
	state._music_player.stream = null
	await create_timer(0.4).timeout
	print("PAQUETE · FALLOS ",errors)
	quit(1 if errors else 0)
