extends Node
## Autoload global para el estado de juego: dinero, capacidad, mejoras, guardado y ganancias offline.

signal before_save
signal money_changed(new_amount: int)
signal carry_changed(current_count: int, max_count: int)
signal pad_purchased(pad_data: Dictionary)
signal offline_earnings_ready(amount: int, elapsed_seconds: int)
signal machine_upgraded(machine_id: String)
signal trimmer_upgraded(new_level: int)
signal mission_updated(info: Dictionary)
signal mission_completed(title: String, reward: int)
signal workers_upgraded()
signal tutorial_changed(step: int)
signal branch_event_changed()
signal sale_completed(qty: int)

const CONFIG_PATH := "res://data/factory_config.json"
const BRANCH_CONFIGS := {
	"donuts_1": "res://data/factory_config.json",
	"donuts_2": "res://data/branches/heladeria_2.json",
	"donuts_3": "res://data/branches/chocolateria_3.json",
}
const Economy := preload("res://scripts/economy/branch_economy.gd")
const SAVE_PATH := "user://save.json"
var _configs := {}
var active_shop := false:
	set(value):
		if active_shop != value:
			# Cerrar el turno anterior antes de cambiar qué local cobra por ventas reales.
			money += _settle_turn()
			active_shop = value
var _idle_time := 0.0
var _fraction := 0.0
var inventory := {}
var _autosave := 0.0
var till := 0
var units_sold := 0
var claimed_goals := 0
var _save_blocked := false
const MAX_OFFLINE_SECONDS := 7200
const SAVE_VERSION := 3

var config: Dictionary = {}
var current_branch_id: String = "donuts_1"
var branch_states: Dictionary = {}

var money: int = 40:
	set(value):
		money = maxi(0, value)
		money_changed.emit(money)

var max_carry: int = 14
var player_speed: float = 6.0
var carry_count: int = 0
var machine_speed_mult: float = 1.0
var sell_value_mult: float = 1.0
var marketing_level: int = 0
var wear_mult: float = 1.0
var tip_bonus_extra: float = 0.0
var counter_stock_bonus: int = 0
var machine_output_bonus: int = 0
var machine_cap_bonus: int = 0
var auto_repair_enabled: bool = false
var worker_speed_bonus: float = 0.0
var worker_task_bonus: float = 0.0
var worker_carry_bonus: int = 0
const WORKER_BASE_WALK_SPEED := 3.10
const WORKER_MAX_WALK_SPEED := 4.25
const WORKER_ACCEL := 14.0
const WORKER_DECEL := 18.0
const WORKER_TURN_RATE := 8.5
const WORKER_BASE_TASK_TIME := 0.52
const WORKER_MIN_TASK_TIME := 0.14
var harvest_speed_mult: float = 1.0
var harvest_yield_bonus: int = 0
var heat_wave_active: bool = false
var heat_wave_time_left: float = 0.0
var combo_count: int = 0
var combo_timer: float = 0.0
var active_dynamics: Node = null
var pending_branch_name: String = "LA DONUTERÍA"
var max_zone: int = 1
var gfx_quality: int = 2  # 2 = Alta (nativa + MSAA), 1 = Media (nativa + FXAA), 0 = Rápida (85% + FXAA)
var sfx_muted: bool = false
var music_muted: bool = false
var _music_player: AudioStreamPlayer = null
var _current_music_id: String = ""
var _music_tween: Tween = null
var trimmer_level: int = 1
const MAX_TRIMMER_LEVEL := 8
var worker_speed_level: int = 1
var worker_carry_level: int = 1
const MAX_WORKER_LEVEL := 8
var mission_index: int = 0
var mission_progress: int = 0
const MISSIONS := [
	{"event": "harvest", "target": 8, "reward": 250, "label": "Cosecha maíz"},
	{"event": "produce_masa", "target": 5, "reward": 500, "label": "Produce masa"},
	{"event": "sell", "target": 6, "reward": 1000, "label": "Vende donas"},
	{"event": "tip", "target": 2, "reward": 1800, "label": "Recoge propinas"},
	{"event": "upgrade", "target": 1, "reward": 3000, "label": "Haz una mejora"},
	{"event": "sell", "target": 15, "reward": 5000, "label": "Vende donas"},
]

var purchased_pads: Array[String] = []
var unlocked_branches: Array[String] = ["donuts_1"]
var pad_paid: Dictionary = {}
var chosen_machines: Dictionary = {}
var upgrade_levels: Dictionary = {}
var machine_levels: Dictionary = {}
var seen_upgrade_cards: Array[String] = []
var tutorial_step: int = 0
var _last_saved_unix: int = 0
var _pending_offline_amount: int = 0
var _pending_offline_seconds: int = 0
var _models: Dictionary = {}
var _shared_materials := {}
var _item_model_cache: Dictionary = {}

# Mantener PackedScene, no nodos huérfanos ni rutas absolutas que fallan en PCK.
func request_model(path: String) -> bool:
	return not _models.has(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK


func finish_model_request(path: String) -> void:
	var resource := ResourceLoader.load_threaded_get(path)
	if resource is PackedScene:
		_models[path] = resource


func model(path: String) -> Node3D:
	if not _models.has(path):
		_models[path] = load(path) if ResourceLoader.exists(path) else null
	var scene := _models[path] as PackedScene
	if scene == null:
		return null
	var root := scene.instantiate() as Node3D
	_normalize_materials_walk(root,false,_shared_materials)
	return root


func _ready() -> void:
	BrandStyle.apply_global_theme(get_tree().root)
	for bid in BRANCH_CONFIGS:
		var path: String = BRANCH_CONFIGS[bid]
		_configs[path] = JSON.parse_string(FileAccess.get_file_as_string(path))
	_load_config()
	money = get_start_money()
	load_game()
	_ensure_audio_buses()
	apply_graphics_quality()
	apply_audio_settings()


func _ensure_audio_buses() -> void:
	if AudioServer.get_bus_index("SFX") < 0:
		var fx := AudioServer.bus_count
		AudioServer.add_bus(fx)
		AudioServer.set_bus_name(fx,"SFX")
	if AudioServer.get_bus_index("Music") < 0:
		var idx: int = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Music")
		AudioServer.set_bus_send(idx, "Master")
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "CozyMusicPlayer"
		_music_player.bus = "Music"
		_music_player.volume_db = -6.5
		add_child(_music_player)


func apply_audio_settings() -> void:
	var m_idx: int = AudioServer.get_bus_index("Music")
	if m_idx >= 0:
		AudioServer.set_bus_mute(m_idx, music_muted)
	if _music_player != null:
		_music_player.stream_paused = music_muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index("SFX"), sfx_muted)


func play_music(track_id: String, volume_db: float = -6.5) -> void:
	_ensure_audio_buses()
	if _music_player == null:
		return
	if _current_music_id == track_id and _music_player.playing:
		if _music_tween != null and _music_tween.is_valid():
			_music_tween.kill()
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", volume_db, 0.45)
		return
	var stream := SoundFX.get_music(track_id)
	if stream == null:
		return
	_current_music_id = track_id
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_player.stream = stream
	_music_player.volume_db = -38.0
	_music_player.stream_paused = music_muted
	_music_player.play()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_player, "volume_db", volume_db, 0.75)


func apply_graphics_quality() -> void:
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	if gfx_quality >= 2:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	elif gfx_quality == 1:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	else:
		vp.scaling_3d_scale = 0.85
		vp.msaa_3d = Viewport.MSAA_DISABLED
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


func _load_config(path: String = "") -> void:
	var target_path: String = path if path != "" else str(BRANCH_CONFIGS.get(current_branch_id, CONFIG_PATH))
	config = _configs[target_path]


func branch_view(bid: String) -> Dictionary:
	return _snapshot_current_branch() if bid == current_branch_id else branch_states.get(bid,{})


func branch_rate(bid: String) -> float:
	if not is_branch_unlocked(bid): return 0
	return Economy.rate(_configs[BRANCH_CONFIGS[bid]],branch_view(bid),get_empire_bonus_mult())


func can_build(pad: Dictionary) -> bool:
	for pid in Economy.requirements(pad):
		if not is_pad_purchased(pid): return false
	return true


func buy_from_city(pid: String) -> bool:
	if active_shop or is_pad_purchased(pid): return false
	for pad in config.pads:
		if pad.id != pid: continue
		if pad.get("always_visible",false):
			if not can_build(pad): return false
		elif pid != get_next_unpurchased_pad().get("id",""): return false
		var cost := maxi(0,int(pad.price)-get_pad_paid(pid))
		if money < cost: return false
		spend_money(cost)
		mark_pad_purchased(pad)
		return true
	return false


func get_branch_meta() -> Dictionary:
	return config.get("branch", {})


func get_branch_theme() -> String:
	return str(get_branch_meta().get("theme", "donut"))


func get_harvest_item() -> String:
	return str(get_branch_meta().get("harvest_item", "maiz"))


func get_raw_sellable_item() -> String:
	return str(get_branch_meta().get("raw_sellable_item", "masa"))


func get_base_product() -> String:
	return str(get_branch_meta().get("base_product", "dona_simple"))


func get_mid_product() -> String:
	return str(get_branch_meta().get("mid_product", "dona_glaseada"))


func get_top_product() -> String:
	return str(get_branch_meta().get("top_product", "dona_premium"))


func get_tray_labels() -> Array:
	var raw: Array = get_branch_meta().get("tray_labels", ["SIMPLE", "GLASEADA", "PREMIUM"])
	return raw if raw.size() >= 3 else ["SIMPLE", "GLASEADA", "PREMIUM"]


func get_empire_bonus_mult() -> float:
	if unlocked_branches.size() >= 3:
		return 1.35
	if unlocked_branches.size() >= 2:
		return 1.15
	return 1.0


func get_combo_mult() -> float:
	if combo_timer <= 0.0:
		return 1.0
	if combo_count >= 12:
		return 2.0
	if combo_count >= 7:
		return 1.5
	if combo_count >= 3:
		return 1.2
	return 1.0


func register_sale_combo() -> void:
	if active_dynamics != null and is_instance_valid(active_dynamics) and active_dynamics.has_method("on_sale_completed"):
		active_dynamics.call("on_sale_completed")
	var gimmick: String = str(get_branch_meta().get("gimmick", ""))
	if gimmick != "combo":
		return
	combo_count += 1
	combo_timer = 11.0
	branch_event_changed.emit()


func set_heat_wave(active: bool, time_left: float) -> void:
	var prev_sec: int = int(ceil(heat_wave_time_left))
	var new_sec: int = int(ceil(maxf(0.0, time_left)))
	var changed: bool = (active != heat_wave_active) or (active and new_sec != prev_sec)
	heat_wave_active = active
	heat_wave_time_left = maxf(0.0, time_left)
	if changed:
		branch_event_changed.emit()


func get_active_sale_event_mult() -> float:
	var mult: float = get_empire_bonus_mult()
	if heat_wave_active:
		mult *= 1.5
	mult *= get_combo_mult()
	if active_dynamics != null and is_instance_valid(active_dynamics) and active_dynamics.has_method("get_sale_mult_bonus"):
		mult *= float(active_dynamics.call("get_sale_mult_bonus"))
	return mult


## --- Datos de configuración ----------------------------------------------

func get_game_data() -> Dictionary:
	return config.get("game", {})


func get_start_money() -> int:
	return int(get_game_data().get("start_money", 40))


func get_zones() -> Array:
	return config.get("zones", [])


func get_zone_rect(zone_id: int) -> Rect2:
	for z in get_zones():
		if z is Dictionary and int(z.get("id", 0)) == zone_id:
			var r: Array = z.get("rect", [-8.0, -8.0, 16.0, 16.0])
			if r.size() >= 4:
				return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
	return Rect2(-8.0, -8.0, 16.0, 16.0)


func get_items() -> Dictionary:
	return config.get("items", {})


func get_item_kind(item_type: String) -> String:
	var items: Dictionary = get_items()
	var item_data: Dictionary = items.get(item_type, {})
	return str(item_data.get("kind", ""))


func is_sellable(item_type: String) -> bool:
	var kind := get_item_kind(item_type)
	return kind == "part" or kind == "product"


func get_item_name(item_type: String) -> String:
	var items: Dictionary = get_items()
	var item_data: Dictionary = items.get(item_type, {})
	return str(item_data.get("name", item_type))


func get_item_quality(item_type: String) -> int:
	var items: Dictionary = get_items()
	var item_data: Dictionary = items.get(item_type, {})
	return int(item_data.get("quality", 0))


func get_machine_level(machine_id: String) -> int:
	var d: Dictionary = machine_levels.get(machine_id, {})
	return int(d.get("total", 0))


func get_machine_stat_level(machine_id: String, stat: String) -> int:
	var d: Dictionary = machine_levels.get(machine_id, {})
	return int(d.get(stat, 0))


func get_machine_speed_mult(machine_id: String) -> float:
	return 1.0 + 0.15 * float(get_machine_stat_level(machine_id, "speed"))


func get_machine_cap_bonus(machine_id: String) -> int:
	return get_machine_stat_level(machine_id, "capacity")


func get_machine_value_mult(machine_id: String) -> float:
	return 1.0 + 0.10 * float(get_machine_stat_level(machine_id, "value"))


func get_machine_upgrade_price(machine_id: String, is_hot: bool = false) -> int:
	var m: Dictionary = get_machine_config(machine_id)
	var base_p: float = float(m.get("upgrade_base_price", 30))
	var mult: float = float(m.get("upgrade_mult", 1.8))
	var lvl: int = get_machine_level(machine_id)
	var price: float = base_p * pow(mult, float(lvl))
	if is_hot:
		price *= 0.70
	return maxi(1, int(round(price)))


func buy_machine_upgrade(machine_id: String, stat: String, is_hot: bool = false) -> bool:
	var m: Dictionary = get_machine_config(machine_id)
	if not machine_id in Economy.LINE or not stat in ["speed","capacity","value"] or not is_pad_purchased("pad_"+machine_id):
		return false
	var max_lvl: int = int(m.get("max_level", 5))
	var lvl: int = get_machine_level(machine_id)
	if lvl >= max_lvl:
		return false
	var price: int = get_machine_upgrade_price(machine_id, is_hot)
	if money < price:
		return false
	spend_money(price)
	var d: Dictionary = machine_levels.get(machine_id, {}).duplicate()
	d[stat] = int(d.get(stat, 0)) + 1
	d["total"] = lvl + 1
	machine_levels[machine_id] = d
	machine_upgraded.emit(machine_id)
	report_mission_event("upgrade", 1)
	save_game()
	return true


func get_item_value_mult(item_type: String) -> float:
	var machines: Dictionary = config.get("machines", {})
	for mid in machines:
		var m: Dictionary = machines[mid]
		if str(m.get("output_type", "")) == item_type:
			# El valor añadido al ingrediente viaja hasta el producto que se vende.
			var value := get_machine_value_mult(str(mid))
			for ingredient in m.get("inputs",{}):
				if ingredient != get_harvest_item():
					value *= get_item_value_mult(ingredient)
			return value
	return 1.0


func get_trimmer_cut_time() -> float:
	var times := [1.35, 0.95, 0.68, 0.48, 0.34, 0.25, 0.19, 0.14]
	var base_t: float = float(times[clampi(trimmer_level - 1, 0, times.size() - 1)])
	return maxf(0.09, base_t / maxf(1.0, harvest_speed_mult))


func get_trimmer_yield() -> int:
	var yields := [1, 1, 1, 2, 3, 4, 5, 6]
	return int(yields[clampi(trimmer_level - 1, 0, yields.size() - 1)]) + harvest_yield_bonus


func get_trimmer_upgrade_price() -> int:
	if trimmer_level >= MAX_TRIMMER_LEVEL:
		return 0
	var scale_m: float = 1.0
	if current_branch_id == "donuts_2":
		scale_m = 4.0
	elif current_branch_id == "donuts_3":
		scale_m = 16.0
	var prices := [1500, 3500, 7500, 15000, 42000, 110000, 280000]
	return int(round(float(prices[clampi(trimmer_level - 1, 0, prices.size() - 1)]) * scale_m))


func upgrade_trimmer() -> bool:
	if trimmer_level >= MAX_TRIMMER_LEVEL:
		return false
	var price: int = get_trimmer_upgrade_price()
	if money < price:
		return false
	spend_money(price)
	trimmer_level += 1
	trimmer_upgraded.emit(trimmer_level)
	report_mission_event("upgrade", 1)
	save_game()
	return true


func get_worker_move_speed() -> float:
	# Velocidad humana realista y acotada: las mejoras aceleran tareas/producción, no hacen correr al absurdo.
	var speeds := [3.10, 3.24, 3.38, 3.52, 3.65, 3.78, 3.90, 4.00]
	var raw: float = float(speeds[clampi(worker_speed_level - 1, 0, speeds.size() - 1)]) + worker_speed_bonus
	return clampf(raw, WORKER_BASE_WALK_SPEED, WORKER_MAX_WALK_SPEED)


func get_worker_task_time() -> float:
	# Tiempo real de recogida/entrega en máquina o cosecha: mejora claramente con el nivel.
	var times := [0.52, 0.45, 0.39, 0.33, 0.28, 0.23, 0.19, 0.15]
	var raw: float = float(times[clampi(worker_speed_level - 1, 0, times.size() - 1)]) - worker_task_bonus
	return clampf(raw, WORKER_MIN_TASK_TIME, WORKER_BASE_TASK_TIME)


func get_worker_action_speed_mult() -> float:
	return clampf(1.0 + float(worker_speed_level - 1) * 0.06 + worker_task_bonus * 1.2, 1.0, 1.48)


func get_worker_max_carry() -> int:
	var caps := [5, 7, 10, 13, 17, 21, 25, 30]
	return int(caps[clampi(worker_carry_level - 1, 0, caps.size() - 1)]) + worker_carry_bonus


func _worker_price_scale() -> float:
	if current_branch_id == "donuts_2":
		return 3.5
	if current_branch_id == "donuts_3":
		return 14.0
	return 1.0


func get_worker_speed_price() -> int:
	if worker_speed_level >= MAX_WORKER_LEVEL:
		return 0
	var prices := [1500, 3500, 7500, 16000, 45000, 120000, 300000]
	return int(round(float(prices[clampi(worker_speed_level - 1, 0, prices.size() - 1)]) * _worker_price_scale()))


func get_worker_carry_price() -> int:
	if worker_carry_level >= MAX_WORKER_LEVEL:
		return 0
	var prices := [2000, 4500, 9500, 20000, 58000, 150000, 380000]
	return int(round(float(prices[clampi(worker_carry_level - 1, 0, prices.size() - 1)]) * _worker_price_scale()))


func upgrade_worker_speed() -> bool:
	if worker_speed_level >= MAX_WORKER_LEVEL:
		return false
	var p: int = get_worker_speed_price()
	if money < p:
		return false
	spend_money(p)
	worker_speed_level += 1
	workers_upgraded.emit()
	report_mission_event("upgrade", 1)
	save_game()
	return true


func upgrade_worker_carry() -> bool:
	if worker_carry_level >= MAX_WORKER_LEVEL:
		return false
	var p: int = get_worker_carry_price()
	if money < p:
		return false
	spend_money(p)
	worker_carry_level += 1
	workers_upgraded.emit()
	report_mission_event("upgrade", 1)
	save_game()
	return true


func has_any_upgrade_available() -> bool:
	if trimmer_level < MAX_TRIMMER_LEVEL:
		return true
	if worker_speed_level < MAX_WORKER_LEVEL or worker_carry_level < MAX_WORKER_LEVEL:
		return true
	var machines: Dictionary = config.get("machines", {})
	for mid in machines:
		var m: Dictionary = machines[mid]
		if m is Dictionary and m.has("upgrade_base_price"):
			var max_lvl: int = int(m.get("max_level", 5))
			if get_machine_level(str(mid)) < max_lvl:
				return true
	return false


func get_current_mission() -> Dictionary:
	var branch_missions: Array = get_branch_meta().get("missions", [])
	var pool: Array = branch_missions if not branch_missions.is_empty() else MISSIONS
	var idx: int = mini(mission_index, pool.size() - 1)
	var base: Dictionary = pool[idx]
	if str(base["event"]) == "upgrade" and not has_any_upgrade_available():
		idx = pool.size() - 1
		base = pool[idx]
	var extra_loops: int = maxi(0, mission_index - (pool.size() - 1))
	var tgt: int = int(base["target"]) + extra_loops * 5
	var rew_step: int = int(floor(float(base["reward"]) * 0.5))
	var rew: int = int(base["reward"]) + extra_loops * maxi(2500, rew_step)
	return {
		"event": str(base["event"]),
		"label": str(base["label"]),
		"target": tgt,
		"progress": mini(mission_progress, tgt),
		"reward": rew,
	}


func report_mission_event(event_name: String, amount: int = 1) -> void:
	if event_name == "sell":
		units_sold += amount
		sale_completed.emit(amount)
	var m: Dictionary = get_current_mission()
	if str(m["event"]) != event_name:
		return
	mission_progress += amount
	var tgt: int = int(m["target"])
	if mission_progress >= tgt:
		var rew: int = int(m["reward"])
		var label: String = str(m["label"])
		mission_progress = 0
		mission_index += 1
		add_money(rew)
		mission_completed.emit(label, rew)
		save_game()
	mission_updated.emit(get_current_mission())


func set_tutorial_step(step: int) -> void:
	if step > tutorial_step:
		tutorial_step = step
		tutorial_changed.emit(tutorial_step)
		save_game()


func get_customers() -> Dictionary:
	return config.get("customers", {})


func get_customer_data(customer_id: String) -> Dictionary:
	return get_customers().get(customer_id, {})


func has_seen_upgrade_card(pad_id: String) -> bool:
	return pad_id in seen_upgrade_cards


func mark_upgrade_card_seen(pad_id: String) -> void:
	if pad_id != "" and not (pad_id in seen_upgrade_cards):
		seen_upgrade_cards.append(pad_id)
		save_game()


## Elige un rango de cliente según el peso y las máquinas desbloqueadas.
func pick_customer() -> Dictionary:
	var has_glazer: bool = is_pad_purchased("pad_glazer")
	var has_decorator: bool = is_pad_purchased("pad_decorator")
	var list: Array = []
	var total: float = 0.0
	var customers: Dictionary = get_customers()
	for cid in customers:
		var c: Dictionary = customers[cid]
		var req_m: String = str(c.get("requires_machine", ""))
		if req_m != "" and not is_pad_purchased("pad_" + req_m):
			continue
		var w: float = float(c.get("weight", 1.0))
		var min_q: int = int(c.get("min_quality", 1))
		# Al inicio piden más producto clásico; al desbloquear variantes se equilibra hacia mayor valor.
		if min_q == 1:
			if has_glazer and has_decorator:
				w = 15.0
			elif has_glazer:
				w = 25.0
		elif min_q == 2 and has_glazer:
			w = 40.0 if has_decorator else 50.0
		elif min_q >= 3 and has_decorator:
			w = 45.0
		if w <= 0.0:
			continue
		list.append([str(cid), c, w])
		total += w
	if list.is_empty():
		return {}
	var roll: float = randf() * total
	for entry in list:
		roll -= float(entry[2])
		if roll <= 0.0:
			return {"id": entry[0], "data": entry[1]}
	return {"id": list[0][0], "data": list[0][1]}


func get_customer_interval() -> float:
	var base: float = float(get_game_data().get("customer_interval", 2.8))
	return maxf(0.7, base - float(marketing_level) * 0.35)


func get_tip_window() -> float:
	return float(get_game_data().get("tip_window", 8.0))


func get_tip_bonus() -> float:
	return float(get_game_data().get("tip_bonus", 0.25)) + tip_bonus_extra


## --- Dinero y carga -------------------------------------------------------

func set_carry_count(count: int) -> void:
	carry_count = clampi(count, 0, max_carry)
	carry_changed.emit(carry_count, max_carry)


func add_money(amount: int) -> void:
	if amount <= 0:
		return
	money += amount
	save_game()


func spend_money(amount: int) -> int:
	var spent: int = mini(money, maxi(0, amount))
	if spent > 0:
		money -= spent
	return spent


## --- Casillas -------------------------------------------------------------

func get_pad_paid(pad_id: String) -> int:
	return int(pad_paid.get(pad_id, 0))


func set_pad_paid(pad_id: String, amount: int) -> void:
	pad_paid[pad_id] = maxi(0, amount)


func is_pad_purchased(pad_id: String) -> bool:
	return pad_id in purchased_pads


func mark_pad_purchased(pad_data: Dictionary) -> void:
	var pad_id: String = str(pad_data.get("id", ""))
	if pad_id == "" or pad_id in purchased_pads: return
	purchased_pads.append(pad_id)
	pad_paid.erase(pad_id)
	if str(pad_data.get("type", "")) == "unlock" and pad_data.has("zone"):
		max_zone = maxi(max_zone, int(pad_data.get("zone", 1)))
	_apply_upgrade_if_needed(pad_data)
	if str(pad_data.get("type", "")) == "upgrade":
		report_mission_event("upgrade", 1)
	pad_purchased.emit(pad_data)
	save_game()


func _apply_upgrade_if_needed(pad_data: Dictionary) -> void:
	if str(pad_data.get("type", "")) != "upgrade":
		return
	var target: String = str(pad_data.get("target", ""))
	var amount: float = float(pad_data.get("amount", 1.0))
	match target:
		"carry":
			max_carry = mini(34, max_carry + int(amount))
			carry_changed.emit(carry_count, max_carry)
		"speed":
			player_speed += amount
		"machine_speed":
			machine_speed_mult *= amount
		"machine_output":
			machine_output_bonus += int(amount)
		"machine_capacity":
			machine_cap_bonus += int(amount)
		"machine_wear":
			wear_mult *= amount
		"auto_repair":
			auto_repair_enabled = true
		"worker_boost":
			worker_speed_bonus = minf(0.25, worker_speed_bonus + 0.20)
			worker_task_bonus += 0.08
			worker_carry_bonus += int(amount)
			machine_speed_mult *= 1.08
			workers_upgraded.emit()
		"harvest_speed":
			harvest_speed_mult *= amount
			harvest_yield_bonus += 1
		"sell_value":
			sell_value_mult *= amount
		"marketing":
			marketing_level += int(amount)
		"wear":
			wear_mult *= amount
		"tip_bonus_extra":
			tip_bonus_extra += amount
		"player_pro":
			max_carry = mini(34, max_carry + int(amount))
			player_speed += 1.4
			carry_changed.emit(carry_count, max_carry)
		"empire_boost":
			sell_value_mult *= amount
			machine_speed_mult *= 1.25
			marketing_level += 2
		"counter_stock":
			counter_stock_bonus += int(amount)


func set_chosen_machine(pad_id: String, machine_id: String) -> void:
	chosen_machines[pad_id] = machine_id
	save_game()


func get_chosen_machine(pad_id: String, fallback: String) -> String:
	return str(chosen_machines.get(pad_id, fallback))


func get_next_unpurchased_pad() -> Dictionary:
	var pads: Array = config.get("pads", [])
	for item in pads:
		if item is Dictionary:
			if bool(item.get("always_visible", false)):
				continue
			var pid: String = str(item.get("id", ""))
			if not is_pad_purchased(pid):
				return item
	return {}


func get_machine_config(machine_id: String) -> Dictionary:
	var machines: Dictionary = config.get("machines", {})
	return machines.get(machine_id, {})


## Casillas de una zona (para colocar montículos al desbloquear).
func get_zone_sources(zone_id: int) -> Array:
	var result: Array = []
	var machines: Dictionary = config.get("machines", {})
	for mid in machines:
		var m: Dictionary = machines[mid]
		if bool(m.get("source", false)) and int(m.get("zone", 1)) == zone_id:
			result.append(str(mid))
	return result


func get_counter_max_items() -> int:
	var c: Dictionary = get_machine_config("counter")
	return int(c.get("max_items", 12)) + counter_stock_bonus


## --- Ítems ----------------------------------------------------------------

func get_item_color(item_type: String) -> Color:
	var items: Dictionary = get_items()
	var item_data: Dictionary = items.get(item_type, {})
	var hex: String = str(item_data.get("color", "#FFFFFF"))
	return Color(hex)


func get_item_base_value(item_type: String) -> int:
	var items: Dictionary = get_items()
	var item_data: Dictionary = items.get(item_type, {})
	return int(item_data.get("base_value", 5))


func create_item_visual(item_type: String, box_size: Vector3 = Vector3(0.44, 0.16, 0.44), roughness: float = 0.5) -> Node3D:
	var inst := model("res://assets/models/" + item_type + ".glb")
	if inst != null:
		inst.scale = Vector3.ONE * box_size.x / 0.44
		return inst

	var proc_vis := _create_themed_item_visual(item_type, box_size.x / 0.44)
	if proc_vis != null:
		return proc_vis

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = get_item_color(item_type)
	mat.roughness = roughness
	box.material = mat
	mesh_inst.mesh = box
	return mesh_inst


func _proc_mat(col: Color, rough: float = 0.65, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.metallic_specular = 0.14
	return m


func _create_themed_item_visual(item_type: String, sc: float) -> Node3D:
	var known := ["fresa", "pulpa_fria", "helado_clasico", "helado_cubierto", "sundae_deluxe", "cacao", "grano_tostado", "barra_clasica", "bombon_relleno", "caja_lujo"]
	if not (item_type in known):
		return null
	var cache_key := "proc_" + item_type
	if not _item_model_cache.has(cache_key):
		var root := Node3D.new()
		root.name = "Item_" + item_type
		match item_type:
			"fresa":
				# Fresa cónica inconfundible (hombro ancho, punta abajo, semillitas doradas y hojas en estrella).
				var berry_mat := _proc_mat(Color(0.95, 0.16, 0.30), 0.48)
				var berry := MeshInstance3D.new()
				var cone := CylinderMesh.new()
				cone.top_radius = 0.165; cone.bottom_radius = 0.045; cone.height = 0.25; cone.radial_segments = 10
				cone.material = berry_mat
				berry.mesh = cone; berry.position = Vector3(0.0, 0.145, 0.0)
				root.add_child(berry)
				var shoulder := MeshInstance3D.new()
				var sph := SphereMesh.new()
				sph.radius = 0.16; sph.height = 0.16; sph.radial_segments = 10; sph.rings = 5
				sph.material = berry_mat
				shoulder.mesh = sph; shoulder.position = Vector3(0.0, 0.24, 0.0)
				root.add_child(shoulder)
				var seed_mat := _proc_mat(Color(1.0, 0.90, 0.36), 0.55)
				for sd in [Vector3(0.11, 0.19, 0.08), Vector3(-0.11, 0.19, 0.08), Vector3(0.0, 0.12, 0.10), Vector3(0.0, 0.20, -0.13)]:
					var sm := MeshInstance3D.new()
					var sbox := SphereMesh.new(); sbox.radius = 0.022; sbox.height = 0.044; sbox.radial_segments = 5; sbox.rings = 3; sbox.material = seed_mat
					sm.mesh = sbox; sm.position = sd
					root.add_child(sm)
				var leaf_mat := _proc_mat(Color(0.18, 0.72, 0.28), 0.74)
				var cap := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = 0.02; cy.bottom_radius = 0.15; cy.height = 0.075; cy.radial_segments = 6
				cy.material = leaf_mat
				cap.mesh = cy; cap.position = Vector3(0.0, 0.31, 0.0)
				root.add_child(cap)
			"pulpa_fria":
				var cup := MeshInstance3D.new()
				var cy := CylinderMesh.new()
				cy.top_radius = 0.19; cy.bottom_radius = 0.14; cy.height = 0.22; cy.radial_segments = 10
				cy.material = _proc_mat(Color(0.99, 0.62, 0.72), 0.58)
				cup.mesh = cy; cup.position = Vector3(0.0, 0.11, 0.0)
				root.add_child(cup)
				var rim := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = 0.21; rm.bottom_radius = 0.21; rm.height = 0.04; rm.radial_segments = 10
				rm.material = _proc_mat(Color(0.98, 0.96, 0.92), 0.72)
				rim.mesh = rm; rim.position = Vector3(0.0, 0.22, 0.0)
				root.add_child(rim)
			"helado_clasico":
				var cone := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.14; cm.bottom_radius = 0.05; cm.height = 0.18; cm.radial_segments = 10
				cm.material = _proc_mat(Color(0.84, 0.60, 0.30), 0.85)
				cone.mesh = cm; cone.position = Vector3(0.0, 0.09, 0.0)
				root.add_child(cone)
				var scoop := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.16; sp.height = 0.26; sp.radial_segments = 10; sp.rings = 6
				sp.material = _proc_mat(Color(0.99, 0.94, 0.80), 0.62)
				scoop.mesh = sp; scoop.position = Vector3(0.0, 0.23, 0.0)
				root.add_child(scoop)
			"helado_cubierto":
				var cone := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.14; cm.bottom_radius = 0.05; cm.height = 0.18; cm.radial_segments = 10
				cm.material = _proc_mat(Color(0.84, 0.60, 0.30), 0.85)
				cone.mesh = cm; cone.position = Vector3(0.0, 0.09, 0.0)
				root.add_child(cone)
				var scoop := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.165; sp.height = 0.27; sp.radial_segments = 10; sp.rings = 6
				sp.material = _proc_mat(Color(0.36, 0.19, 0.10), 0.42)
				scoop.mesh = sp; scoop.position = Vector3(0.0, 0.23, 0.0)
				root.add_child(scoop)
				var dip := MeshInstance3D.new()
				var dsp := SphereMesh.new()
				dsp.radius = 0.13; dsp.height = 0.10; dsp.radial_segments = 8; dsp.rings = 4
				dsp.material = _proc_mat(Color(0.98, 0.72, 0.24), 0.50)
				dip.mesh = dsp; dip.position = Vector3(0.0, 0.32, 0.0)
				root.add_child(dip)
			"sundae_deluxe":
				var bowl := MeshInstance3D.new()
				var bm := CylinderMesh.new()
				bm.top_radius = 0.21; bm.bottom_radius = 0.12; bm.height = 0.16; bm.radial_segments = 10
				bm.material = _proc_mat(Color(0.96, 0.90, 0.99), 0.48)
				bowl.mesh = bm; bowl.position = Vector3(0.0, 0.08, 0.0)
				root.add_child(bowl)
				var sw := MeshInstance3D.new()
				var ss := SphereMesh.new()
				ss.radius = 0.16; ss.height = 0.24; ss.radial_segments = 10; ss.rings = 6
				ss.material = _proc_mat(Color(0.92, 0.46, 0.96), 0.50)
				sw.mesh = ss; sw.position = Vector3(0.0, 0.21, 0.0)
				root.add_child(sw)
				var ch := MeshInstance3D.new()
				var csp := SphereMesh.new()
				csp.radius = 0.065; csp.height = 0.13; csp.radial_segments = 8; csp.rings = 4
				csp.material = _proc_mat(Color(0.96, 0.16, 0.26), 0.35)
				ch.mesh = csp; ch.position = Vector3(0.0, 0.34, 0.0)
				root.add_child(ch)
			"cacao":
				# Mazorca de cacao acanalada con puntas y tallo verde
				var pod_m := _proc_mat(Color(0.76, 0.34, 0.12), 0.58)
				var ridge_m := _proc_mat(Color(0.92, 0.62, 0.18), 0.52)
				var pod := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.13; sp.height = 0.36; sp.radial_segments = 10; sp.rings = 6; sp.material = pod_m
				pod.mesh = sp; pod.position = Vector3(0.0, 0.15, 0.0); pod.rotation_degrees = Vector3(0.0, 0.0, 72.0)
				root.add_child(pod)
				for ry in [-0.04, 0.04]:
					var rib := MeshInstance3D.new()
					var rsm := SphereMesh.new(); rsm.radius = 0.08; rsm.height = 0.30; rsm.radial_segments = 8; rsm.rings = 5; rsm.material = ridge_m
					rib.mesh = rsm; rib.position = Vector3(0.0, 0.15 + ry, 0.05); rib.rotation_degrees = Vector3(0.0, 0.0, 72.0)
					root.add_child(rib)
				var stem := MeshInstance3D.new()
				var scm := CylinderMesh.new(); scm.top_radius = 0.025; scm.bottom_radius = 0.032; scm.height = 0.10; scm.material = _proc_mat(Color(0.26, 0.56, 0.22), 0.8)
				stem.mesh = scm; stem.position = Vector3(-0.17, 0.22, 0.0); stem.rotation_degrees = Vector3(0.0, 0.0, 72.0)
				root.add_child(stem)
			"grano_tostado":
				# Saco de yute atado con cordón dorado y granos tostados asomando
				var sack_m := _proc_mat(Color(0.70, 0.52, 0.32), 0.86)
				var gold_m := _proc_mat(Color(0.96, 0.78, 0.22), 0.42, 0.45)
				var bean_m := _proc_mat(Color(0.32, 0.16, 0.08), 0.46)
				var body := MeshInstance3D.new()
				var bs := SphereMesh.new(); bs.radius = 0.16; bs.height = 0.24; bs.radial_segments = 10; bs.rings = 6; bs.material = sack_m
				body.mesh = bs; body.position = Vector3(0.0, 0.11, 0.0)
				root.add_child(body)
				var tie := MeshInstance3D.new()
				var tt := TorusMesh.new(); tt.inner_radius = 0.09; tt.outer_radius = 0.12; tt.material = gold_m
				tie.mesh = tt; tie.position = Vector3(0.0, 0.21, 0.0)
				root.add_child(tie)
				for bo in [Vector3(-0.04, 0.25, 0.02), Vector3(0.05, 0.26, -0.02), Vector3(0.0, 0.27, 0.04)]:
					var bean := MeshInstance3D.new()
					var bm := SphereMesh.new(); bm.radius = 0.045; bm.height = 0.07; bm.material = bean_m
					bean.mesh = bm; bean.position = bo
					root.add_child(bean)
			"barra_clasica":
				# Tableta segmentada 3×2 con papel aluminio dorado y fajilla azul real
				var choc_m := _proc_mat(Color(0.34, 0.17, 0.08), 0.38)
				var foil_m := _proc_mat(Color(0.98, 0.82, 0.28), 0.24, 0.72)
				var sleeve_m := _proc_mat(Color(0.16, 0.36, 0.78), 0.52)
				var base := MeshInstance3D.new()
				var bx := BoxMesh.new(); bx.size = Vector3(0.40, 0.06, 0.26); bx.material = choc_m
				base.mesh = bx; base.position = Vector3(0.0, 0.04, 0.0); root.add_child(base)
				for sx in [-0.12, 0.0]:
					for sz in [-0.06, 0.06]:
						var sq := MeshInstance3D.new()
						var sm := BoxMesh.new(); sm.size = Vector3(0.10, 0.045, 0.10); sm.material = choc_m
						sq.mesh = sm; sq.position = Vector3(sx, 0.085, sz); root.add_child(sq)
				var foil := MeshInstance3D.new()
				var fx := BoxMesh.new(); fx.size = Vector3(0.08, 0.075, 0.275); fx.material = foil_m
				foil.mesh = fx; foil.position = Vector3(0.07, 0.055, 0.0); root.add_child(foil)
				var sleeve_wrap := MeshInstance3D.new()
				var wx := BoxMesh.new(); wx.size = Vector3(0.16, 0.085, 0.285); wx.material = sleeve_m
				sleeve_wrap.mesh = wx; sleeve_wrap.position = Vector3(0.14, 0.055, 0.0); root.add_child(sleeve_wrap)
			"bombon_relleno":
				# Bombón gourmet en cápsula plisada oscura con copete y hoja de oro
				var cup_m := _proc_mat(Color(0.32, 0.14, 0.10), 0.72)
				var choc_m := _proc_mat(Color(0.52, 0.24, 0.10), 0.28)
				var gold_m := _proc_mat(Color(0.98, 0.80, 0.22), 0.24, 0.70)
				var cup := MeshInstance3D.new()
				var cy := CylinderMesh.new(); cy.top_radius = 0.16; cy.bottom_radius = 0.12; cy.height = 0.10; cy.radial_segments = 10; cy.material = cup_m
				cup.mesh = cy; cup.position = Vector3(0.0, 0.05, 0.0); root.add_child(cup)
				var truffle := MeshInstance3D.new()
				var sp := SphereMesh.new(); sp.radius = 0.135; sp.height = 0.19; sp.radial_segments = 12; sp.rings = 7; sp.material = choc_m
				truffle.mesh = sp; truffle.position = Vector3(0.0, 0.14, 0.0); root.add_child(truffle)
				var swirl := MeshInstance3D.new()
				var swm := TorusMesh.new(); swm.inner_radius = 0.04; swm.outer_radius = 0.07; swm.material = _proc_mat(Color(0.96, 0.88, 0.74), 0.42)
				swirl.mesh = swm; swirl.position = Vector3(0.0, 0.22, 0.0); root.add_child(swirl)
				var leaf := MeshInstance3D.new()
				var lm := BoxMesh.new(); lm.size = Vector3(0.06, 0.02, 0.05); lm.material = gold_m
				leaf.mesh = lm; leaf.position = Vector3(0.03, 0.25, 0.02); leaf.rotation_degrees = Vector3(12.0, 35.0, 0.0); root.add_child(leaf)
			"caja_lujo":
				# Cofre de regalo aterciopelado con tapa dorada, cintas y lazo doble
				var velvet_m := _proc_mat(Color(0.14, 0.26, 0.58), 0.50)
				var lid_m := _proc_mat(Color(0.66, 0.12, 0.22), 0.44)
				var gold_m := _proc_mat(Color(0.98, 0.80, 0.22), 0.24, 0.68)
				var box := MeshInstance3D.new()
				var bx := BoxMesh.new(); bx.size = Vector3(0.36, 0.14, 0.30); bx.material = velvet_m
				box.mesh = bx; box.position = Vector3(0.0, 0.07, 0.0); root.add_child(box)
				var lid := MeshInstance3D.new()
				var lx := BoxMesh.new(); lx.size = Vector3(0.40, 0.065, 0.34); lx.material = lid_m
				lid.mesh = lx; lid.position = Vector3(0.0, 0.165, 0.0); root.add_child(lid)
				var r1 := MeshInstance3D.new()
				var rx1 := BoxMesh.new(); rx1.size = Vector3(0.415, 0.21, 0.055); rx1.material = gold_m
				r1.mesh = rx1; r1.position = Vector3(0.0, 0.105, 0.0); root.add_child(r1)
				var r2 := MeshInstance3D.new()
				var rx2 := BoxMesh.new(); rx2.size = Vector3(0.055, 0.21, 0.355); rx2.material = gold_m
				r2.mesh = rx2; r2.position = Vector3(0.0, 0.105, 0.0); root.add_child(r2)
				for bsx in [-0.075, 0.075]:
					var loop := MeshInstance3D.new()
					var lt := TorusMesh.new(); lt.inner_radius = 0.03; lt.outer_radius = 0.06; lt.material = gold_m
					loop.mesh = lt; loop.position = Vector3(bsx, 0.23, 0.0); loop.rotation_degrees = Vector3(90.0, 0.0, bsx * 240.0); root.add_child(loop)
		for node in root.get_children():
			if node is MeshInstance3D:
				if node.mesh is TorusMesh:
					node.mesh.rings = 12
					node.mesh.ring_segments = 6
				if node.mesh is SphereMesh:
					node.mesh.radial_segments = mini(10,node.mesh.radial_segments)
					node.mesh.rings = mini(6,node.mesh.rings)
				if node.mesh is CylinderMesh:
					node.mesh.radial_segments = mini(12,node.mesh.radial_segments)
					node.mesh.rings = 0
		preload("res://scripts/utils/static_batch.gd").merge(root)
		_item_model_cache[cache_key] = root
	var inst := (_item_model_cache[cache_key] as Node3D).duplicate() as Node3D
	inst.scale = Vector3(sc, sc, sc)
	return inst


func create_sign_board(board_scale: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	holder.rotation_degrees = Vector3(-40.0, 45.0, 0.0)

	var frame_inst := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = Vector3(2.15 * board_scale, 0.90 * board_scale, 0.07)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.18, 0.20, 0.26)
	frame_mat.roughness = 0.90
	frame_mat.metallic_specular = 0.08
	frame_box.material = frame_mat
	frame_inst.mesh = frame_box
	holder.add_child(frame_inst)

	var face_inst := MeshInstance3D.new()
	var face_box := BoxMesh.new()
	face_box.size = Vector3(2.00 * board_scale, 0.76 * board_scale, 0.08)
	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.95, 0.92, 0.85)
	face_mat.roughness = 0.92
	face_mat.metallic_specular = 0.06
	face_box.material = face_mat
	face_inst.mesh = face_box
	face_inst.position = Vector3(0.0, 0.0, 0.005)
	holder.add_child(face_inst)

	return holder


func normalize_scene_materials(root: Node, is_sign: bool = false) -> void:
	if root == null:
		return
	var seen: Dictionary = {}
	_normalize_materials_walk(root, is_sign, seen)


func _normalize_materials_walk(node: Node, is_sign: bool, seen: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc: int = mi.mesh.get_surface_count()
			for i in range(sc):
				var mat: Material = mi.get_active_material(i)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					var key: int = sm.get_instance_id()
					if not seen.has(key):
						var dup := sm.duplicate() as StandardMaterial3D
						_tune_standard_material(dup, is_sign)
						seen[key] = dup
					mi.set_surface_override_material(i, seen[key] as Material)
	for ch in node.get_children():
		_normalize_materials_walk(ch, is_sign, seen)


func _tune_standard_material(sm: StandardMaterial3D, is_sign: bool) -> void:
	var mname: String = sm.resource_name.to_lower()
	if is_sign:
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		sm.roughness = 0.88
		sm.metallic = 0.0
		sm.metallic_specular = 0.10
		sm.emission_enabled = false
		if "cream" in mname or "white" in mname:
			sm.albedo_color = Color(
				sm.albedo_color.r * 0.84,
				sm.albedo_color.g * 0.81,
				sm.albedo_color.b * 0.76,
				sm.albedo_color.a
			)
		elif sm.albedo_color.r > 0.90 and sm.albedo_color.g > 0.90 and sm.albedo_color.b > 0.90:
			sm.albedo_color = Color(0.86, 0.82, 0.76, sm.albedo_color.a)
		return

	if "glass" in mname or "window" in mname:
		sm.roughness = clampf(sm.roughness, 0.28, 0.42)
		sm.metallic = 0.05
		sm.metallic_specular = 0.30
		sm.albedo_color = Color(0.56, 0.72, 0.82, sm.albedo_color.a)
		return

	if "gold" in mname:
		sm.roughness = clampf(sm.roughness, 0.32, 0.46)
		sm.metallic = clampf(sm.metallic, 0.38, 0.62)
		sm.metallic_specular = 0.48
		return

	if "metal" in mname or "steel" in mname or "chrome" in mname or sm.metallic > 0.25:
		sm.roughness = clampf(sm.roughness, 0.54, 0.72)
		sm.metallic = clampf(sm.metallic, 0.0, 0.32)
		sm.metallic_specular = 0.24
		return

	# Matte hyper-casual Pizza Ready! finish: vibrant, clean, zero plastic glare
	sm.roughness = maxf(sm.roughness, 0.90)
	sm.metallic = 0.0
	sm.metallic_specular = 0.08

	if "tile_mint" in mname:
		sm.albedo_texture = null
		sm.albedo_color = Color(0.84, 0.70, 0.52, sm.albedo_color.a)
		return
	elif "tile_cream" in mname:
		sm.albedo_texture = null
		sm.albedo_color = Color(0.95, 0.88, 0.74, sm.albedo_color.a)
		return

	# Enable world-space triplanar mapping on architectural/terrain textures so details stay crisp
	if sm.albedo_texture != null:
		if "wall_pink" in mname or "wall_cream" in mname:
			sm.uv1_triplanar = true
			sm.uv1_world_triplanar = true
			sm.uv1_scale = Vector3(0.48, 0.48, 0.48)
			if "wall_pink" in mname:
				sm.albedo_color = Color(0.92, 0.42, 0.38, sm.albedo_color.a)
			else:
				sm.albedo_color = Color(0.90, 0.84, 0.74, sm.albedo_color.a)
		elif "grass" in mname:
			sm.uv1_triplanar = true
			sm.uv1_world_triplanar = true
			sm.uv1_scale = Vector3(0.32, 0.32, 0.32)
			sm.albedo_color = Color(0.54, 0.82, 0.44, sm.albedo_color.a)
		elif "sidewalk" in mname or "concrete" in mname:
			sm.uv1_triplanar = true
			sm.uv1_world_triplanar = true
			sm.uv1_scale = Vector3(0.42, 0.42, 0.42)
			sm.albedo_color = Color(0.84, 0.82, 0.78, sm.albedo_color.a)
		elif "asphalt" in mname:
			sm.uv1_triplanar = true
			sm.uv1_world_triplanar = true
			sm.uv1_scale = Vector3(0.35, 0.35, 0.35)
		elif "wood" in mname:
			sm.uv1_triplanar = true
			sm.uv1_world_triplanar = true
			sm.uv1_scale = Vector3(0.75, 0.75, 0.75)

	# Soften blown-out whites/creams so tile/wall textures and shadows stay readable
	if "mat_white" in mname or "awning_white" in mname:
		sm.albedo_color = Color(
			minf(sm.albedo_color.r, 0.84),
			minf(sm.albedo_color.g, 0.81),
			minf(sm.albedo_color.b, 0.76),
			sm.albedo_color.a
		)
	elif sm.albedo_texture == null and sm.albedo_color.r > 0.88 and sm.albedo_color.g > 0.88 and sm.albedo_color.b > 0.88:
		sm.albedo_color = Color(
			sm.albedo_color.r * 0.85,
			sm.albedo_color.g * 0.83,
			sm.albedo_color.b * 0.79,
			sm.albedo_color.a
		)


func animate_sign_board(holder: Node3D, t: float, base_y: float) -> void:
	if holder == null:
		return
	holder.position.y = base_y + sin(t * 2.8) * 0.06
	var wl: Node3D = holder.get_meta("wing_l", null) as Node3D
	var wr: Node3D = holder.get_meta("wing_r", null) as Node3D
	if wl == null and not holder.has_meta("wings_checked"):
		wl = holder.find_child("Wing_L", true, false) as Node3D
		wr = holder.find_child("Wing_R", true, false) as Node3D
		holder.set_meta("wing_l", wl)
		holder.set_meta("wing_r", wr)
		holder.set_meta("wings_checked", true)
	var flap: float = sin(t * 6.5) * 0.25
	if wl != null and is_instance_valid(wl):
		wl.rotation.z = flap
	if wr != null and is_instance_valid(wr):
		wr.rotation.z = -flap


## --- Partida --------------------------------------------------------------

func _snapshot_current_branch() -> Dictionary:
	return {
		"inventory": inventory,
		"till": till,
		"units_sold": units_sold,
		"claimed_goals": claimed_goals,
		"purchased_pads": purchased_pads.duplicate(),
		"pad_paid": pad_paid.duplicate(),
		"chosen_machines": chosen_machines.duplicate(),
		"upgrade_levels": upgrade_levels.duplicate(),
		"machine_levels": machine_levels.duplicate(),
		"seen_upgrade_cards": seen_upgrade_cards.duplicate(),
		"tutorial_step": tutorial_step,
		"trimmer_level": trimmer_level,
		"worker_speed_level": worker_speed_level,
		"worker_carry_level": worker_carry_level,
		"mission_index": mission_index,
		"mission_progress": mission_progress,
		"last_saved_unix": int(Time.get_unix_time_from_system()),
	}


func _load_branch_snapshot(snap: Dictionary) -> void:
	purchased_pads.clear()
	inventory = snap.get("inventory",{})
	till = maxi(0,int(snap.get("till",0)))
	units_sold = maxi(0,int(snap.get("units_sold",0)))
	claimed_goals = maxi(0,int(snap.get("claimed_goals",0)))
	for pid in snap.get("purchased_pads", []):
		purchased_pads.append(str(pid))
	pad_paid = snap.get("pad_paid", {}).duplicate()
	chosen_machines = snap.get("chosen_machines", {}).duplicate()
	upgrade_levels = snap.get("upgrade_levels", {}).duplicate()
	machine_levels = snap.get("machine_levels", {}).duplicate()
	for k in machine_levels:
		if not machine_levels[k] is Dictionary:
			var old_level := maxi(0,int(machine_levels[k]))
			machine_levels[k] = {"total":old_level,"speed":old_level}
	seen_upgrade_cards.clear()
	for sid in snap.get("seen_upgrade_cards", []):
		seen_upgrade_cards.append(str(sid))
	tutorial_step = int(snap.get("tutorial_step", 0))
	trimmer_level = clampi(int(snap.get("trimmer_level", 1)), 1, MAX_TRIMMER_LEVEL)
	worker_speed_level = clampi(int(snap.get("worker_speed_level", 1)), 1, MAX_WORKER_LEVEL)
	worker_carry_level = clampi(int(snap.get("worker_carry_level", 1)), 1, MAX_WORKER_LEVEL)
	mission_index = maxi(0, int(snap.get("mission_index", 0)))
	mission_progress = maxi(0, int(snap.get("mission_progress", 0)))
	_last_saved_unix = int(snap.get("last_saved_unix", 0))


func enter_branch(branch_id: String, branch_name: String = "") -> void:
	if current_branch_id != "":
		branch_states[current_branch_id] = _snapshot_current_branch()
	current_branch_id = branch_id if BRANCH_CONFIGS.has(branch_id) else "donuts_1"
	pending_branch_name = branch_name if branch_name != "" else current_branch_id.to_upper()
	heat_wave_active = false
	heat_wave_time_left = 0.0
	combo_count = 0
	combo_timer = 0.0
	_load_config(str(BRANCH_CONFIGS.get(current_branch_id, CONFIG_PATH)))
	var snap: Dictionary = branch_states.get(current_branch_id, {})
	_load_branch_snapshot(snap)
	carry_count = 0
	_reapply_all_upgrades()
	carry_changed.emit(carry_count, max_carry)
	mission_updated.emit(get_current_mission())
	workers_upgraded.emit()
	save_game()


func _reset_runtime_state() -> void:
	current_branch_id = "donuts_1"
	branch_states.clear()
	_save_blocked = false
	inventory = {}
	till = 0
	units_sold = 0
	claimed_goals = 0
	_fraction = 0
	_idle_time = 0
	_load_config(CONFIG_PATH)
	purchased_pads.clear()
	unlocked_branches = ["donuts_1"]
	pad_paid.clear()
	chosen_machines.clear()
	upgrade_levels.clear()
	machine_levels.clear()
	seen_upgrade_cards.clear()
	tutorial_step = 0
	trimmer_level = 1
	worker_speed_level = 1
	worker_carry_level = 1
	mission_index = 0
	mission_progress = 0
	_last_saved_unix = 0
	_pending_offline_amount = 0
	_pending_offline_seconds = 0
	heat_wave_active = false
	heat_wave_time_left = 0.0
	combo_count = 0
	combo_timer = 0.0
	_reset_branch_runtime_stats()
	carry_count = 0
	money = get_start_money()
	carry_changed.emit(carry_count, max_carry)


func _reset_branch_runtime_stats() -> void:
	max_carry = 14
	player_speed = 6.0
	machine_speed_mult = 1.0
	sell_value_mult = 1.0
	marketing_level = 0
	wear_mult = 1.0
	tip_bonus_extra = 0.0
	counter_stock_bonus = 0
	machine_output_bonus = 0
	machine_cap_bonus = 0
	auto_repair_enabled = false
	worker_speed_bonus = 0.0
	worker_task_bonus = 0.0
	worker_carry_bonus = 0
	harvest_speed_mult = 1.0
	harvest_yield_bonus = 0
	max_zone = 1


func reset_game() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	_reset_runtime_state()
	get_tree().reload_current_scene()


func save_game() -> void:
	if _save_blocked: return
	before_save.emit()
	_autosave = 0
	_last_saved_unix = int(Time.get_unix_time_from_system())
	branch_states[current_branch_id] = _snapshot_current_branch()
	var d1: Dictionary = branch_states.get("donuts_1", _snapshot_current_branch())
	var payload := {
		"version": SAVE_VERSION,
		"fraction": _fraction,
		"current_branch_id": current_branch_id,
		"money": money,
		"unlocked_branches": unlocked_branches,
		"branch_states": branch_states,
		"purchased_pads": d1.get("purchased_pads", []),
		"pad_paid": d1.get("pad_paid", {}),
		"chosen_machines": d1.get("chosen_machines", {}),
		"upgrade_levels": d1.get("upgrade_levels", {}),
		"machine_levels": d1.get("machine_levels", {}),
		"seen_upgrade_cards": d1.get("seen_upgrade_cards", []),
		"tutorial_step": int(d1.get("tutorial_step", 0)),
		"gfx_quality": gfx_quality,
		"sfx_muted": sfx_muted,
		"music_muted": music_muted,
		"trimmer_level": int(d1.get("trimmer_level", 1)),
		"worker_speed_level": int(d1.get("worker_speed_level", 1)),
		"worker_carry_level": int(d1.get("worker_carry_level", 1)),
		"mission_index": int(d1.get("mission_index", 0)),
		"mission_progress": int(d1.get("mission_progress", 0)),
		"last_saved_unix": _last_saved_unix
	}
	var tmp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(tmp,FileAccess.WRITE)
	if file == null:
		push_error("No se pudo guardar la partida")
		return
	file.store_string(JSON.stringify(payload))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE_PATH)) != OK:
		push_error("No se pudo reemplazar la partida")


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not parsed is Dictionary or int(parsed.get("version",1)) > SAVE_VERSION:
		_save_blocked = true
		push_warning("Partida ilegible o de versión posterior. Se conserva el archivo original.")
		return
	var data: Dictionary = parsed
	_fraction = clampf(float(data.get("fraction",0)),0,1)
	money = maxi(0, int(data.get("money", get_start_money())))
	unlocked_branches.clear()
	for bid in data.get("unlocked_branches", ["donuts_1"]):
		if BRANCH_CONFIGS.has(bid) and not bid in unlocked_branches:
			unlocked_branches.append(str(bid))
	if not ("donuts_1" in unlocked_branches):
		unlocked_branches.append("donuts_1")

	gfx_quality = clampi(int(data.get("gfx_quality", 2)), 0, 2)
	sfx_muted = bool(data.get("sfx_muted", false))
	music_muted = bool(data.get("music_muted", false))
	branch_states = data.get("branch_states", {}).duplicate(true)
	if not branch_states.has("donuts_1"):
		branch_states["donuts_1"] = {
			"purchased_pads": data.get("purchased_pads", []).duplicate(),
			"pad_paid": data.get("pad_paid", {}).duplicate(),
			"chosen_machines": data.get("chosen_machines", {}).duplicate(),
			"upgrade_levels": data.get("upgrade_levels", {}).duplicate(),
			"machine_levels": data.get("machine_levels", {}).duplicate(),
			"seen_upgrade_cards": data.get("seen_upgrade_cards", []).duplicate(),
			"tutorial_step": int(data.get("tutorial_step", 0)),
			"trimmer_level": int(data.get("trimmer_level", 1)),
			"worker_speed_level": int(data.get("worker_speed_level", 1)),
			"worker_carry_level": int(data.get("worker_carry_level", 1)),
			"mission_index": int(data.get("mission_index", 0)),
			"mission_progress": int(data.get("mission_progress", 0)),
			"last_saved_unix": int(data.get("last_saved_unix", 0)),
		}
	current_branch_id = str(data.get("current_branch_id","donuts_1"))
	if not current_branch_id in unlocked_branches: current_branch_id = "donuts_1"
	_load_config()
	_load_branch_snapshot(branch_states.get(current_branch_id,{}))
	_reapply_all_upgrades()
	_last_saved_unix = int(data.get("last_saved_unix",_last_saved_unix))
	_compute_offline_earnings()


func _reapply_all_upgrades() -> void:
	_reset_branch_runtime_stats()
	var pads: Array = config.get("pads", [])
	for item in pads:
		if item is Dictionary and is_pad_purchased(str(item.get("id", ""))):
			if str(item.get("type", "")) == "unlock":
				max_zone = maxi(max_zone, int(item.get("zone", 1)))
			_apply_upgrade_if_needed(item)


func _process(delta: float) -> void:
	_autosave += delta
	if active_shop and _autosave>=15: save_game()
	_idle_time += delta
	if _idle_time < 5.0: return
	add_money(_settle_turn())


func _settle_turn() -> int:
	if _idle_time <= 0:
		return 0
	var seconds := _idle_time
	_idle_time = 0
	return _income(seconds, active_shop)


func _income(seconds: float, exclude_active: bool) -> int:
	var total := _fraction
	for bid in unlocked_branches:
		if exclude_active and bid == current_branch_id: continue
		total += seconds*branch_rate(bid)
	_fraction = total-floor(total)
	return floori(total)


func _compute_offline_earnings() -> void:
	if _last_saved_unix <= 0: return
	var elapsed := clampi(int(Time.get_unix_time_from_system())-_last_saved_unix,0,MAX_OFFLINE_SECONDS)
	if elapsed < 15: return
	_last_saved_unix = int(Time.get_unix_time_from_system())
	var earned := _income(elapsed,false)
	if earned > 0:
		_pending_offline_amount = earned
		_pending_offline_seconds = elapsed
		add_money(earned)


func consume_pending_offline() -> Dictionary:
	if _pending_offline_amount <= 0:
		return {}
	var res := {"amount": _pending_offline_amount, "seconds": _pending_offline_seconds}
	_pending_offline_amount = 0
	_pending_offline_seconds = 0
	return res


func _exit_tree() -> void:
	SoundFX.stop_all()
	if _music_player:
		_music_player.stop()
		_music_player.stream = null
	for root in _item_model_cache.values():
		root.free()
	_item_model_cache.clear()
	_models.clear()
	_shared_materials.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_compute_offline_earnings()
		var pending: Dictionary = consume_pending_offline()
		if not pending.is_empty():
			offline_earnings_ready.emit(int(pending["amount"]), int(pending["seconds"]))


func is_branch_unlocked(branch_id: String) -> bool:
	return branch_id in unlocked_branches


func unlock_branch(branch_id: String, price: int) -> bool:
	if is_branch_unlocked(branch_id):
		return true
	if not BRANCH_CONFIGS.has(branch_id) or price != Economy.PRICES[Economy.IDS.find(branch_id)] or money < price:
		return false
	money -= price
	unlocked_branches.append(branch_id)
	save_game()
	return true


func spawn_item_arc(parent: Node, item_type: String, from_pos: Vector3, to_pos: Vector3, duration: float = 0.24) -> void:
	if parent == null or item_type == "":
		return
	var vis: Node3D = create_item_visual(item_type, Vector3(0.42, 0.16, 0.42), 0.45)
	parent.add_child(vis)
	vis.global_position = from_pos
	var mid: Vector3 = from_pos.lerp(to_pos, 0.5) + Vector3(0.0, 0.95, 0.0)
	var tw := vis.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(vis, "global_position", mid, duration * 0.5)
	tw.parallel().tween_property(vis, "rotation:y", PI, duration)
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(vis, "global_position", to_pos, duration * 0.5)
	tw.tween_callback(vis.queue_free)


func format_money(amount: int) -> String:
	if amount >= 1_000_000_000:
		return "%.1fB" % (float(amount) / 1_000_000_000.0)
	if amount >= 1_000_000:
		return "%.1fM" % (float(amount) / 1_000_000.0)
	if amount >= 1_000:
		return "%.1fK" % (float(amount) / 1_000.0)
	return str(amount)
