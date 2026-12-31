extends RefCounted
## La protección se comprueba antes de reiniciar o escribir una partida de prueba.
static func isolated() -> bool:
	return OS.get_environment("CIUDAD_TEST") == "1" and OS.get_user_data_dir().begins_with("/tmp/")


static func drain_audio(tree: SceneTree) -> void:
	SoundFX.stop_all()
	GameState._music_player.stop()
	GameState._music_player.stream = null
	# Con --fixed-fps el simulador puede avanzar varios segundos antes de que
	# termine un búfer del mezclador, que funciona en tiempo real.
	var deadline := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < deadline:
		await tree.process_frame
		OS.delay_msec(10)
