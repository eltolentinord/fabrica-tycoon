extends "res://scripts/world/shop_art.gd"
## El pavimento queda bajo las bases interactivas. Toda la decoración comparte
## el contorno de las paredes existentes y deja libre la circulación del equipo.
var _renovation: Node3D

func assemble(parent: Node3D) -> void:
	var floor_mesh := Model.new()
	if royal:
		_marquetry(floor_mesh)
	elif ice:
		_terrazzo(floor_mesh)
	else:
		_parquet(floor_mesh)
	var floor_node := floor_mesh.build(parent,"Pavimento")
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_renovation = Node3D.new()
	_renovation.name = "Acabados"
	parent.add_child(_renovation)
	_renovation.visible = false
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
	rug.build(parent,"Alfombra").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if royal:
		for side in [-1,1]:
			_chocolate_gallery(parent,side)
		var arch := Model.new()
		for sign_side in [-1,1]:
			var pos := Vector3(-12,0,-2.09+sign_side*1.95)
			arch.tube(pos+Vector3.UP*0.48,0.49,0.97,dark,0.85)
			for ht in [0.96,2.92,3.13]:
				arch.tube(pos+Vector3.UP*ht,0.427,0.17,BRASS)
			arch.ball(pos+Vector3.UP*3.89,Vector3.ONE*0.51,BRASS)
		arch.soft(Vector3(-12,3.68,-2.09),Vector3(0.82,0.46,4.85),0.3,dark)
		arch.soft(Vector3(-12,3.94,-2.09),Vector3(0.85,0.134,4.95),0.3,BRASS)
		arch.build(parent,"Arcada")
	else:
		for j in 4:
			_shop_window(parent,[-7.59,-1.62,3.37,8.4][j],j)
		_shop_window(parent,-10.89,4,true)
		_shop_window(parent,-10.89,5,true)
		var decor := Model.new()
		for zz in [-5.75,-1.17]:
			plant(decor,Vector3(-10.72,0.113,zz),1.63)
		for z in [-5.24,-1.76]:
			for h in [0.76,1.28]:
				decor.box(Vector3(-10.89,h,z),Vector3(0.047,0.16,0.27),BRASS)
		decor.build(parent,"Porche")
	_bistro_details(parent)


func renovate(animate: bool) -> void:
	_renovation.visible = true
	if animate:
		_renovation.position.y = -0.8
		_renovation.create_tween().tween_property(_renovation,"position:y",0.0,0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _parquet(m: Model) -> void:
	var palette := ["f2bb82","f9c88f","ffc996","f6c48d","f9c185","ffd09b"]
	m.box(Vector3(0,0.08,0),Vector3(22.2,0.044,14.1),"c38969")
	for row in 20:
		var z := (row-9.5)*0.7
		var start := -11.05
		var col := 0
		while start < 11.02:
			var width := minf(11.05-start,3.24 if col>0 else 1.15+0.92*(row%3))
			var x := start + width*0.5
			m.box(Vector3(x,0.103,z),Vector3(width-0.016,0.01,0.68),palette[(row+col*7+row*col)%6])
			if width>1.24 and (row+col*3)%4==0:
				m.box(Vector3(x+0.22,0.109,z-0.17),Vector3(0.63,0.002,0.021),"ffe0b0")
				m.box(Vector3(x-0.28,0.109,z+0.11),Vector3(0.38,0.002,0.021),"e5aa79")
			start += width
			col += 1
	# Zócalo esmaltado a lo largo de todo el obrador.
	m.box(Vector3(0,0.111,-4.44),Vector3(22.02,0.008,5.08),"d69576")
	for x in 22:
		for z in 5:
			m.box(Vector3(x-10.5,0.115,-6.47+z),Vector3(0.983,0.008,0.982),CREAM if (x+z)%2 else "ffe2c0")
	for i in 22:
		m.box(Vector3(i-10.5,0.12,-1.97),Vector3(0.996,0.009,0.106),accent if i%2 else CREAM)


func _terrazzo(m: Model) -> void:
	m.box(Vector3(0,0.092,0),Vector3(22.1,0.026,14.0),"88d3d3")
	for i in 14:
		for j in 9:
			var p := Vector3((i-6.5)*1.575,0.105,(j-4.0)*1.55)
			m.box(p,Vector3(1.555,0.009,1.53),"d8faf2" if (i+j)%2 else "c9f4ed")
			for k in 3:
				var a := (i*0.853+j*0.212+k*2.093)*3.471
				var v := Vector3(cos(a)*0.51,0.006,sin(a*0.83)*0.61)
				m.box(p+v,Vector3(0.117,0.002,0.061),["89d9d6","ffc9ba","a9c5e9"][k],Vector3(0,a,0))
	for h in 3:
		m.tube(Vector3(0.48,0.112+h*0.004,-2.74),3.08-h*0.13,0.006,["79d7d8",CREAM,"9ae6e1"][h],1,Vector3.ZERO,44)


func _marquetry(m: Model) -> void:
	m.box(Vector3(0.26,0.067,-0.67),Vector3(24.52,0.016,18.1),"b87c4b")
	for i in 16:
		for j in 12:
			var p := Vector3(-11.23+1.52*i,0.075,-8.966+1.5*j)
			m.box(p,Vector3(1.506,0.008,1.485),"f5cf9e" if (j+i)%2 else "ffdfb7")
			m.box(p+Vector3(0.757,0.007,0.744),Vector3(0.231,0.005,0.231),dark,Vector3(0,PI/4,0))
			m.box(p+Vector3(0.757,0.011,0.744),Vector3(0.129,0.002,0.129),BRASS,Vector3(0,PI/4,0))
	for side in [-1,1]:
		m.box(Vector3(side*1.09,0.125,-3.1),Vector3(0.05,0.004,13.81),BRASS)
		for i in 16:
			m.box(Vector3(side*0.97,0.126,-9.32+i*0.826),Vector3(0.111,0.004,0.111),"ffd68b",Vector3(0,PI/4,0))


func _shop_window(parent: Node3D, x: float, index: int, west := false) -> void:
	var m := Model.new()
	var size := 4.78 if not west else 4.16
	var back := Vector3(0,1.39,0)
	var frame := dark if ice else trim
	m.soft(back,Vector3(size,2.68,0.28),0.1,frame)
	m.box(back+Vector3(0,0.1,0.151),Vector3(size-0.17,2.38,0.035),light)
	var showcase := index%2==0
	# Ventanales con marcos y travesaños o estantes llenos de ingredientes.
	if not showcase:
		m.box(Vector3(0,1.72,0.195),Vector3(size-0.53,1.71,0.107),"6ebed5")
		for k in 3:
			m.box(Vector3(0,1.87+k*0.266,0.251),Vector3(size-0.56,0.266,0.018),["98e3ed","86d7ea","6ac1e1"][k])
		for i in 3:
			m.ball(Vector3(-0.97+i*0.36,1.945+0.091*(i%2),0.265),Vector3(0.64,0.336,0.08),"f4ffff")
		for i in 5:
			m.box(Vector3((i-2)*(size-0.47)/4.0,1.706,0.28),Vector3(0.088,1.75,0.12),CREAM)
		m.box(Vector3(0,1.86,0.28),Vector3(size-0.5,0.095,0.122),CREAM)
		for s in [-1,1]:
			plant(m,Vector3(s*(size*0.5-0.64),1.01,0.392),0.94)
	else:
		m.box(Vector3(0,1.66,0.172),Vector3(size-0.4,1.8,0.086),dark)
		for shelf in 2:
			var top := 1.04+shelf*0.736
			m.soft(Vector3(0,top-0.055,0.427),Vector3(size-0.3,0.103,0.61),0.05,table)
			for k in 7:
				var p := Vector3((k-3)*(size-0.59)/7.0,top,0.405)
				if k==0 or k==6:
					plant(m,p,0.77)
				elif shelf==0 and not ice:
					pastry(m,p+Vector3.UP*0.078,0.79,"ff91ac" if k%2 else "954043")
				else:
					var color: String = [light,"ffde70",accent,"ff9e75",CREAM][k-1]
					m.tube(p+Vector3.UP*0.198,0.18,0.401,color,1.0)
					m.tube(p+Vector3.UP*0.418,0.194,0.075,BRASS if not ice else CREAM)
					m.box(p+Vector3(0,0.202,0.177),Vector3(0.18,0.157,0.03),CREAM if k%2 else accent)
	for i in 4:
		var px := (i-1.5)*(size-0.12)/4.0
		m.soft(Vector3(px,0.535,0.283),Vector3((size-0.19)/4.0,0.76,0.366),0.065,accent if ice else trim)
		m.box(Vector3(px,0.523,0.477),Vector3((size-0.85)/4.0,0.529,0.042),light if ice else "e19255")
		m.box(Vector3(px,0.69,0.527),Vector3(0.374,0.065,0.087),frame)
	m.soft(Vector3(0,0.945,0.365),Vector3(size+0.05,0.12,0.692),0.06,CREAM)
	m.soft(Vector3(0,2.72,0.08),Vector3(size+0.04,0.189,0.578),0.08,table)
	var count := 9
	for i in count:
		var color := accent if i%2==0 else CREAM
		var w := size/count
		var p := Vector3((i-4)*w,2.748,0.45)
		m.box(p,Vector3(w,0.114,0.891),color,Vector3(0.212,0,0))
		m.ball(p+Vector3(0,-0.114,0.374),Vector3(w,0.329,0.203),color)
	var at := Vector3(x,0,-7.02) if not west else Vector3(x-0.22,0,0.483+4.23*(index-4))
	var backdrop := m.build(parent,"Alacena" if showcase else "Ventana",at)
	if west:
		backdrop.rotation.y = PI/2
	var extra := Model.new()
	for i in 3:
		var line := Vector3((i-1)*1.354,2.598,0.946)
		extra.tube(line,0.034,0.529,dark)
		extra.tube(line-Vector3.UP*0.252,0.243,0.241,BRASS if not ice else trim,0.32)
		extra.ball(line-Vector3.UP*0.363,Vector3.ONE*0.225,"fff8bb")
	extra.build(_renovation,"Lámparas",at).rotation.y = backdrop.rotation.y


func _chocolate_gallery(parent: Node3D, side: int) -> void:
	var m := Model.new()
	for col in 2:
		var x := -1.539+3.078*col
		m.soft(Vector3(x,1.66,0),Vector3(2.994,3.12,0.355),0.16,INK)
		for j in 2:
			var y := 1.21+0.85*j
			m.box(Vector3(x,y,0.15),Vector3(2.8,0.097,0.691),BRASS)
			for i in 5:
				var p := Vector3(x+(i-2)*0.506,y+0.291,0.244)
				m.soft(p,Vector3(0.413,0.464,0.39),0.035,[accent,"623148",dark,"9c5031"][(i+j)%4])
				m.box(p,Vector3(0.094,0.481,0.406),BRASS)
				m.box(p,Vector3(0.422,0.076,0.412),BRASS)
		m.soft(Vector3(x,0.71,0.2),Vector3(2.939,0.882,0.528),0.117,accent)
		for i in [-1,1]:
			m.box(Vector3(x+i*1.419,1.718,0.273),Vector3(0.112,2.948,0.125),BRASS)
			plant(m,Vector3(x+i*1.078,1.263,0.452),0.99)
		m.soft(Vector3(x,3.31,0),Vector3(3.22,0.214,0.86),0.13,BRASS)
		m.tube(Vector3(x,3.16,0.428),0.292,0.076,BRASS,1,Vector3(PI/2,0,0))
	m.build(parent,"BibliotecaDeCacao",Vector3(-11.95,0,-7.09 if side < 0 else 3.78)).rotation.y = PI/2


func _bistro_details(parent: Node3D) -> void:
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
