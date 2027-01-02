extends "res://scripts/world/shop_art.gd"
## Una parcela por compra. Los muros y el suelo comparten los mismos linderos.
const Architecture := preload("res://scripts/world/workshop_architecture.gd")
const AREAS := ["mixer","oven","glazer","decorator"]
const AISLE := -1.45
const FRONT := 0.63
var _floor: Node3D
var _renovation: Node3D
var _edges: Node3D
var _architect := Architecture.new()
var _bounds: Array
var _north: float
var _south: float
var _rooms := 0
var _open := false


func assemble(parent: Node3D) -> void:
	_bounds = [-12.0,-5.24,0.81,6.63,12.6] if royal else [-11.12,-4.29,0.86,5.84,11.1]
	_north = -9.76 if royal else -7.08
	_south = 8.36 if royal else 7.04
	_floor = Node3D.new()
	_floor.name = "Pavimento"
	parent.add_child(_floor)
	_renovation = Node3D.new()
	_renovation.name = "Acabados"
	parent.add_child(_renovation)
	_renovation.hide()
	_open = GameState.is_pad_purchased("pad_counter")
	var count := 1
	for i in range(1,4):
		if GameState.is_pad_purchased("pad_"+AREAS[i]):
			count = i+1
	while _rooms < count:
		_add_room(false)
	if _open:
		_store(false)
	if GameState.is_pad_purchased("pad_renovation"):
		_renovate(false)
	_boundary()


func expand(slot: String, animate: bool) -> void:
	if slot == "renovation" and not _renovation.visible:
		_renovate(animate)
	elif slot == "counter" and not _open:
		_open = true
		_store(animate)
		_boundary()
	elif AREAS.find(slot) >= _rooms:
		while _rooms <= AREAS.find(slot):
			_add_room(animate)
		_boundary()


func _reveal(root: Node3D, animate: bool) -> void:
	if not animate:
		return
	root.position.y = -1.76
	root.create_tween().tween_property(root,"position:y",0.0,0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _add_room(animate: bool) -> void:
	var i := _rooms
	var left: float = _bounds[i]
	var right: float = _bounds[i+1]
	var wing := Node3D.new()
	wing.name = AREAS[i]
	_floor.add_child(wing)
	_tile(wing,left,right,_north,FRONT if i==0 else AISLE,false)
	_rooms += 1
	_architect.build_bay(wing,i,left,right,_north)
	if i == 0:
		_architect.gate(wing,left)
	_reveal(wing,animate)


func _store(animate: bool) -> void:
	var store := Node3D.new()
	store.name = "Tienda"
	_floor.add_child(store)
	_tile(store,_bounds[1],_bounds[4],AISLE,FRONT,true)
	_tile(store,_bounds[0],_bounds[4],FRONT,_south,true)
	_architect.cafe(store,_bounds[0],_bounds[4],_south)
	_reveal(store,animate)


func _tile(wing: Node3D, a: float, b: float, z0: float, z1: float, public_area: bool) -> void:
	var m := Model.new()
	var center := Vector3((a+b)*0.5,0.034,(z0+z1)*0.5)
	m.box(center,Vector3(b-a,0.13,z1-z0),"bd8666" if not ice else "74cdd4")
	var cols := ceili((b-a)/(1.42 if royal or ice else (2.18 if public_area else 1.07)))
	var rows := ceili((z1-z0)/(1.37 if royal or ice else (0.61 if public_area else 1.07)))
	var w := (b-a)/cols
	var h := (z1-z0)/rows
	for j in rows:
		for i in cols:
			var p := Vector3(a+(i+0.5)*w,0.103,z0+(j+0.5)*h)
			var tone := (i+j)%2
			var col: String
			if royal:
				col = ["fff1d2","fce2b8"][tone] if public_area else ["f9d6ad","ffe5bc"][tone]
			elif ice:
				col = ["ccf7f4","c3f1f1"][tone] if public_area else ["92e3f5","abf2f3"][tone]
			else:
				col = ["ffcc91","f7c28d","ffda9f"][(2*i+j+i*j)%3] if public_area else [CREAM,"ffdabc"][tone]
			m.box(p,Vector3(w-0.014,0.012,h-0.014),col)
			if royal and i and j:
				m.box(p+Vector3(-w*0.5,0.009,-h*0.5),Vector3(0.143,0.004,0.143),trim,Vector3(0,PI/4,0))
			if ice:
				for k in 2:
					m.box(p+Vector3(sin(i+j*k)*0.37,0.008,0.29-k*0.67),Vector3(0.131,0.003,0.061),["ffbcbe","6fc4dc"][k],Vector3(0,1.1*i+0.4*j,0))
	if not public_area:
		var x := center.x
		if royal:
			# Rosetón bajo el equipo y su pareja de estaciones auxiliares.
			var r := Vector3(x,0,-4.8)
			for k in 3:
				m.tube(r+Vector3.UP*(0.113+k*0.004),1.695-k*0.093,0.005,[dark,BRASS,"d99b66"][k],1,Vector3(0,PI/8,0),8)
			for j in 8:
				var angle := j*PI/4
				var p := r+Vector3(cos(angle)*1.396,0.128,sin(angle)*1.396)
				m.box(p,Vector3(0.186,0.005,0.186),CREAM,Vector3(0,PI/4,0))
			var stripe := Vector3(x,0.114,-8.097)
			m.soft(stripe,Vector3(b-a-0.62,0.008,2.508),0.705,BRASS)
			m.soft(stripe+Vector3.UP*0.006,Vector3(b-a-0.745,0.008,2.371),0.623,"e6ae7f")
		if ice:
			for k in 3:
				m.tube(Vector3(x,0.112+k*0.003,-4.17),2.29-k*0.09,0.004,[dark,CREAM,"b6f8f8"][k],1,Vector3.ZERO,32)
		else:
			for side in [-1,1]:
				m.box(Vector3(x+side*((b-a)*0.5-0.13),0.113,(_north+AISLE)*0.5),Vector3(0.066,0.005,AISLE-_north),BRASS if royal else accent)
			m.box(Vector3(x,0.113,AISLE-0.12),Vector3(b-a-0.2,0.005,0.078),BRASS if royal else accent)
	elif z0 == FRONT:
		# La franja de servicio enlaza las salidas de la línea con las tres bandejas.
		var till: Array = GameState.get_machine_config("counter").position
		for k in 3:
			m.soft(Vector3(till[0],0.113+0.004*k,till[2]-1.78),Vector3(9.67-0.16*k,0.005,2.18-0.16*k),0.76,[dark,BRASS if royal else CREAM,"f5bb83" if royal else light][k])
	m.build(wing,"Suelo").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _boundary() -> void:
	if _edges:
		_edges.get_parent().remove_child(_edges)
		_edges.queue_free()
	_edges = Node3D.new()
	_edges.name = "Limites"
	_floor.add_child(_edges)
	var left: float = _bounds.front()
	var right: float = _bounds.back()
	var edge: float = _bounds[_rooms]
	var gate_z := -2.0 if royal else -3.5
	var front := _south if _open else FRONT
	var m := Model.new()
	_edge(m,left,_north,edge,_north,false)
	_edge(m,left,_north,left,gate_z-1.76,false)
	_edge(m,left,gate_z+1.76,left,front,false)
	if _rooms < 4:
		_edge(m,edge,_north,edge,AISLE if _open else FRONT,true)
		if _open:
			_edge(m,edge,AISLE,right,AISLE,true)
		_architect.garden(m,edge,right,_north,AISLE)
	if _open:
		_edge(m,right,_north if _rooms==4 else AISLE,right,_south,true)
		_edge(m,left,_south,1.92 if royal else -0.25,_south,true)
	else:
		_edge(m,left,FRONT,edge,FRONT,true)
		_architect.garden(m,left,right,FRONT,_south)
	m.build(_edges,"Antepechos")


func _edge(m: Model,x1: float,z1: float,x2: float,z2: float,rail: bool) -> void:
	var p := Vector3((x1+x2)*0.5,0,(z1+z2)*0.5)
	var size := Vector3(maxf(0.42,absf(x1-x2)),1.8,maxf(0.42,absf(z2-z1)))
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	wall.position = p + Vector3.UP*0.9
	wall.add_child(col)
	_edges.add_child(wall)
	if rail:
		_architect.railing(m,p,size)


func _renovate(animate: bool) -> void:
	_renovation.show()
	var rug := Model.new()
	var p := Vector3(-5.16,0,5.6) if royal else (Vector3(-6.3,0,2.6) if ice else Vector3(-4.9,0,2))
	var w := 9.4 if royal else 7.53
	for j in 4:
		var inset: float = [0,0.086,0.235,0.303][j]
		var color: String = [dark,accent,light,accent][j]
		rug.soft(p+Vector3.UP*(0.113+j*0.004),Vector3(w-inset,0.009,3.21-inset),1.4 if ice else 0.52,color)
	for side in [-1,1]:
		for k in range(-2,3):
			rug.box(p+Vector3((w*0.5-0.33)*side,0.132,k*0.43),Vector3(0.16,0.004,0.16),light,Vector3(0,PI/4,0))
	rug.build(_renovation,"Alfombra").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bistro_details()
	_architect.loggia(_renovation,_bounds[0],_south)
	_reveal(_renovation,animate)


func _bistro_details() -> void:
	var m := Model.new()
	for i in 3:
		var p := Vector3(-8.59+i*3.391,0.644 if royal else 0.78,8.4 if royal else 7.0)
		m.soft(p-Vector3.UP*0.168,Vector3(2.6,0.322,0.613),0.145,trim)
		for j in 8:
			var a := p + Vector3((j-3.5)*0.287,0,0)
			m.ball(a,Vector3(0.428,0.514,0.528),"49ad58" if j%2 else "77bf42")
			m.ball(a+Vector3(0,0.225,0.111),Vector3.ONE*0.191,[CREAM,accent,BRASS][j%3])
		if royal:
			for side in [-1,1]:
				m.tube(p+Vector3(1.354*side,0.452,0),0.055,1.056,INK)
				m.ball(p+Vector3(1.354*side,1.044,0),Vector3.ONE*0.329,"fff1a6")
	m.build(_renovation,"Jardineras")
