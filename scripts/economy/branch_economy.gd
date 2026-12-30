extends RefCounted
## La plaza muestra el rendimiento medio del turno delegado, sin eventos temporales.
const IDS := ["donuts_1","donuts_2","donuts_3"]
const NAMES := ["La Donutería","Heladería Pop","Chocolatería Real"]
const ICONS := ["donut","icecream","choco"]
const PRICES := [0,44000,440000] # 400 unidades premium del local anterior.
const LINE := ["mixer","oven","glazer","decorator"]

static func level(state: Dictionary) -> int:
	var n: int = 1 + state.get("purchased_pads",[]).size()
	for k in ["trimmer_level","worker_speed_level","worker_carry_level"]:
		n += int(state.get(k,1))-1
	for stats in state.get("machine_levels",{}).values():
		n += int(stats.get("total",0)) if stats is Dictionary else int(stats)
	return n

static func rate(cfg: Dictionary, state: Dictionary, empire: float) -> float:
	var pads: Array = state.get("purchased_pads",[])
	if not "pad_counter" in pads: return 0
	var levels: Dictionary = state.get("machine_levels",{})
	var speed := 1.0
	var batch := 0
	var sale := empire
	var marketing := 0
	var workers := 0
	for pad in cfg.pads:
		if not pad.id in pads: continue
		if pad.id.begins_with("pad_worker_"): workers += 1
		var amount := float(pad.get("amount",1))
		match pad.target:
			"machine_speed": speed *= amount
			"machine_output": batch += int(amount)
			"sell_value": sale *= amount
			"worker_boost": speed *= 1.08
			"marketing": marketing += int(amount)
			"empire_boost":
				sale *= amount
				speed *= 1.25
				marketing += 2
	# Un solo flujo de ingredientes. Cada etapa depende del caudal de la anterior.
	var rates := {}
	var values := {}
	var revenue := 0.0
	var demand := 1.0/maxf(0.7,float(cfg.game.customer_interval)-0.35*marketing)
	var tool := int(state.get("trimmer_level",1))
	rates[cfg.branch.harvest_item] = 0.8+0.11*(tool-1)
	for mid in LINE:
		if not ("pad_"+mid) in pads: continue
		var m: Dictionary = cfg.machines[mid]
		var stats: Dictionary = levels.get(mid,{}) if levels.get(mid,{}) is Dictionary else {"speed":levels[mid]}
		if float(state.get("inventory",{}).get("line",{}).get(mid,{}).get("health",1))<=0 and not "pad_c_auto_engineer" in pads and not "pad_h_auto_repair" in pads: continue
		var cycles := speed*(1+0.15*float(stats.get("speed",0)))/float(m.process_time)
		var value := 1.0+0.1*float(stats.get("value",0))
		for ingredient in m.inputs:
			cycles = minf(cycles,float(rates.get(ingredient,0))/float(m.inputs[ingredient]))
			value *= float(values.get(ingredient,1))
		rates[m.output_type] = cycles*(int(m.output_qty)+batch)
		values[m.output_type] = value
		var price := float(cfg.items[m.output_type].base_value)
		revenue = maxf(revenue,minf(demand,rates[m.output_type])*price*value)
	var training := int(state.get("worker_speed_level",1))+int(state.get("worker_carry_level",1))-2
	var uptime := minf(0.82,0.12+workers*(0.12+0.004*training))
	return revenue*sale*uptime

static func requirements(pad: Dictionary) -> Array:
	if not pad.get("requires_pads",[]).is_empty(): return pad.requires_pads
	match pad.id:
		"pad_worker_corn": return ["pad_mixer","pad_counter","pad_oven"]
		"pad_worker_dough": return ["pad_oven","pad_renovation"]
		"pad_worker_baker": return ["pad_glazer"]
		"pad_worker_seller": return ["pad_decorator"]
	return []
