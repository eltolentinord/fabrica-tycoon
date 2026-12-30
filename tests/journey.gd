extends Node
## El controlador sobrevive a los cambios de escena para probar la misma ruta que el móvil.
var errors := 0

func _ready() -> void:
	if OS.get_environment("CIUDAD_TEST")!="1" or not OS.get_user_data_dir().begins_with("/tmp/"):
		get_tree().quit(2)
		return
	start.call_deferred()

func check(ok: bool, title: String) -> void:
	if not ok:
		push_error(title)
		errors += 1

func touch(p: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.pressed = pressed
	e.position = p
	get_viewport().push_input(e,true)

func tap(b: Button) -> void:
	var p := b.get_global_rect().get_center()
	touch(p,true)
	await get_tree().process_frame
	touch(p,false)
	await get_tree().process_frame

func start() -> void:
	var tree := get_tree()
	tree.current_scene = null
	GameState._reset_runtime_state()
	GameState.save_game()
	tree.change_scene_to_file("res://scenes/city_map.tscn")
	await tree.scene_changed
	await tree.create_timer(0.46).timeout
	var ui = tree.current_scene.ui
	await tap(ui._dock.get_child(0))
	check(ui._sheet.visible,"Abrir tienda")
	await tree.create_timer(0.35).timeout
	if ui._sheet.visible:
		await tap(ui._list.get_child(0).get_child(2))
		check(not ui._sheet.visible,"Cerrar tienda")
	if errors:
		tree.quit(1)
		return
	await tap(ui.cards[0])
	check(tree.current_scene._leaving,"Entrar por tarjeta")
	for i in 1200:
		await tree.process_frame
		if tree.current_scene and tree.current_scene.name=="Main": break
	var main := tree.current_scene
	if not main or main.name!="Main":
		push_error("No se ha cargado el local")
		tree.quit(1)
		return
	await tree.create_timer(0.3).timeout
	await tap(main.hud.get_node("Zoom"))
	check(main._wide_view,"Control de cámara")
	var origin: Vector3 = main.player.position
	touch(Vector2(200,950),true)
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2(119,869)
	get_viewport().push_input(drag,true)
	await tree.create_timer(0.9).timeout
	touch(drag.position,false)
	print("Entrada al campo ",origin," → ",main.player.position)
	check(main.player.position.x < -11.4,"Joystick y cruce del arco")
	main.player.position = main._plantation.get_plant_position(2)
	await tree.create_timer(1.8).timeout
	check(main.player.has_item("maiz"),"Cosecha del jugador")
	main.player.position = main._active_pad.position
	await tree.create_timer(1.8).timeout
	check(GameState.is_pad_purchased("pad_mixer") and GameState.money==10,"Pago sobre casilla")
	var line = main._machines.front()
	check(main.player.carried_items.size()+line.input_items.size()>=1,"Transferencia al construir")
	main.player.position = origin
	await tree.create_timer(0.15).timeout
	main.player.add_item("maiz")
	var items: Array = main.player.carried_items.duplicate()
	await tap(main.hud.get_node("Mapa"))
	await tree.create_timer(0.8).timeout
	check(tree.current_scene.name=="CityMap" and not GameState.active_shop,"Regreso al mapa")
	check(not items.is_empty() and items==GameState.inventory.get("player",[]),"Carga al salir")
	ui = tree.current_scene.ui
	await tap(ui._dock.get_child(0))
	await tree.create_timer(0.4).timeout
	var counter_button: Button
	for node in ui._list.get_children():
		if node is Button and "ABRIR TIENDA" in node.text:
			counter_button = node
	if counter_button:
		await tap(counter_button)
	check(GameState.is_pad_purchased("pad_counter") and GameState.money == 0,"Compra táctil desde el mapa")
	tree.unload_current_scene()
	SoundFX.stop_all()
	GameState._music_player.stop()
	await tree.create_timer(0.35).timeout
	print("VIAJE · FALLOS ",errors)
	tree.quit(1 if errors else 0)
