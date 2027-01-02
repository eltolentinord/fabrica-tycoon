extends RefCounted

const Model := preload("res://scripts/city/model.gd")
const CREAM := "fff2cf"
const BERRY := "ec3768"
const TEAL := "12b6bf"
const GOLD := "ffb02c"
const COCOA := "6e3345"
const GLASS := "254b66"

static func _window(m: Model, x: float, z: float, w: float, trim: String, door := false) -> void:
	var y := 1.01 if door else 1.21
	var h := 1.98 if door else 1.52
	m.box(Vector3(x,y,z), Vector3(w+0.18,h+0.18,0.16), trim)
	m.box(Vector3(x,y,z+0.085), Vector3(w,h,0.12), GLASS)
	m.box(Vector3(x,y+0.25*h,z+0.15),Vector3(w,0.48*h,0.012),"4189a9")
	m.box(Vector3(x,y+0.336*h,z+0.16),Vector3(w,0.055,0.04),trim)
	m.box(Vector3(x,y,z+0.15), Vector3(0.07,h,0.055), trim)
	if door:
		m.box(Vector3(x,0.14,z+0.33), Vector3(w+0.33,0.16,0.67), CREAM)
		m.box(Vector3(x,0.055,z+0.68), Vector3(w+0.65,0.1,0.39), "dfb087")
		for side in [-1,1]:
			m.box(Vector3(x+side*0.14,1,z+0.23),Vector3(0.06,0.41,0.1),GOLD)
	else:
		m.box(Vector3(x,0.45,z+0.22),Vector3(w+0.34,0.15,0.42),CREAM)
		for j in 3:
			m.ball(Vector3(x+(j-1)*w*0.3,0.68,z+0.17),Vector3(0.36,0.31,0.25),["ffc342","ff719d","89ead2"][j])
	m.box(Vector3(x-w*0.25,y+0.28,z+0.154),Vector3(0.105,0.61,0.02),"85d7eb",Vector3(0,0,-0.42))

static func _awning(m: Model, x: float, z: float, y: float, n: int, color: String) -> void:
	for i in n:
		var px := x+(i-(n-1)*0.5)*0.49
		var col := CREAM if i%2 else color
		m.box(Vector3(px,y,z),Vector3(0.491,0.18,1.12),col,Vector3(0.35,0,0))
		m.ball(Vector3(px,y-0.25,z+0.49),Vector3(0.52,0.51,0.28),col)

static func _donut(m: Model) -> void:
	m.soft(Vector3(0,1.5,0),Vector3(6.55,3,4.5),0.45,"ffb07e")
	for y in [0.25,2.87]:
		m.soft(Vector3(0,y,0),Vector3(6.72,0.34,4.66),0.48,BERRY)
	for side in [-1,1]:
		_window(m,side*2.11,2.3,1.57,CREAM)
		m.tube(Vector3(side*3.18,1.55,2.22),0.18,2.9,CREAM)
	_window(m,0,2.3,1.34,COCOA,true)
	for i in 3:
		m.box(Vector3(3.29,1.34,i*1.36-1.36),Vector3(0.18,1.76,1.25),CREAM)
		m.box(Vector3(3.38,1.34,i*1.36-1.36),Vector3(0.08,1.52,1.04),GLASS)
		m.box(Vector3(3.45,1.68,i*1.36-1.36),Vector3(0.07,0.09,1.04),CREAM)
	_awning(m,0,2.78,2.53,13,BERRY)
	m.soft(Vector3(0,3.1,0),Vector3(7.06,0.34,4.98),0.55,CREAM)
	m.soft(Vector3(0,3.35,0),Vector3(6.92,0.34,4.81),0.48,BERRY)
	m.soft(Vector3(0,3.55,0),Vector3(6.53,0.18,4.46),0.47,"ff89a9")
	for i in 7:
		m.ball(Vector3(3.347,3.22,(i-3)*0.557),Vector3(0.359,0.512+(i%3)*0.25,0.594),"ff89a9")
	for s in [-1,1]:
		for i in 5:
			var p := Vector3(s*(1.866+0.21*(i%4)),3.658,-0.81+0.618*i)
			m.box(p,Vector3(0.356,0.071,0.113),[CREAM,"51eddc","ffdc34"][i%3],Vector3(0,i*1.18,0))
	for i in 12:
		m.ball(Vector3(i*0.56-3.08,3.38,2.37),Vector3(0.68,0.56+sin(i*4.0)*0.21,0.39),"ff89a9")
	for x in [-2.69,2.69]:
		m.tube(Vector3(x,3.79,-1.42),0.36,0.6,COCOA)
		m.tube(Vector3(x,4.12,-1.42),0.43,0.18,CREAM)
	# Rosquilla inclinada hacia la cámara con cobertura y confites independientes.
	var tilt := Vector3(1.034,0.41,0)
	var axis := Basis.from_euler(tilt)
	var center := Vector3(0,4.78,0.24)
	m.ring(center,1.226,0.663,"e6842b",tilt)
	m.ring(center+axis.y*0.22,1.204,0.63,"ff4983",tilt)
	for i in 32:
		var a := TAU*i/32
		var v := Vector3(cos(a),0,sin(a))
		var point := center+axis*(v*(1.19+0.31*sin(i*2.41))+Vector3.UP*(0.809-0.072*absf(sin(i*2.41))))
		m.ball(point,Vector3(0.29,0.106,0.103),[CREAM,"51edf0","ffd339","9443ac"][i%4],(axis*Basis(Vector3.UP,a*3)).get_euler())

static func _pop(m: Model) -> void:
	# Quiosco de helados Art Déco con dos miradores curvos.
	m.soft(Vector3(0,1.44,-0.37),Vector3(5.85,2.88,3.15),0.46,"8be6df")
	for side in [-1,1]:
		m.soft(Vector3(side*2.95,1.496,-0.986),Vector3(0.138,1.804,1.42),0.067,"297b9e")
		for k in 4:
			m.box(Vector3(2.966*side,1.98-0.35*k,-0.986),Vector3(0.21,0.084,1.37),CREAM)
	for x in [-2.0,2.0]:
		m.tube(Vector3(x,1.32,0.8),1.26,2.64,"24adb9",1,Vector3.ZERO,20)
		m.tube(Vector3(x,1.36,0.8),1.29,1.55,GLASS,1,Vector3.ZERO,20)
		for i in 6:
			var a := (i-2.5)*0.64
			m.tube(Vector3(x+sin(a)*1.31,1.36,0.8+cos(a)*1.31),0.057,1.62,CREAM)
		for y in [0.56,2.15,2.81]:
			m.tube(Vector3(x,y,0.8),1.41,0.18,CREAM,1,Vector3.ZERO,20)
		m.tube(Vector3(x,2.53,0.8),1.38,0.5,TEAL,1,Vector3.ZERO,20)
		m.ball(Vector3(x,2.95,0.8),Vector3(2.74,0.84,2.74),"83edec")
	m.box(Vector3(0,1.44,1.23),Vector3(2.21,2.88,1.73),CREAM)
	_window(m,0,2.12,1.51,"be437a",true)
	_awning(m,0,2.53,2.49,5,"ff6d95")
	for i in 3:
		m.soft(Vector3(0,2.91+i*0.22,-0.54),Vector3(6.35-0.44*i,0.26,3.72-i*0.42),0.896,[TEAL,CREAM,"4ecfd4"][i])
	for x in [-2.035,2.035]:
		for k in 3:
			m.soft(Vector3(x,3.65+k*0.183,-0.73),Vector3(0.252,0.626+k*0.36,1.24-k*0.29),0.121,["fff4ce","ff7bb5",CREAM][k],Vector3(0,0,-x*0.149))
		for k in 5:
			var a := (k-2)*0.601
			m.ball(Vector3(x+sin(a)*1.293,2.49,0.81+cos(a)*1.293),Vector3.ONE*0.174,"ffe78d")
	m.tube(Vector3(0,4.13,0),0.38,1.87,"ec8d3e",2.55)
	for i in 4:
		m.ring(Vector3(0,3.65+i*0.36,0),0.53+i*0.108,0.045,"ffcb69")
	for i in 3:
		m.ball(Vector3((i-1)*0.61,5.28+0.77*(i%2),0),Vector3.ONE*(1.69-i*0.05),["ff8fad",CREAM,"ab77e8"][i])
	for i in 11:
		var a := TAU*i/11
		var pos := Vector3(0.479*cos(a),6.06+0.635,0.479*sin(a))
		m.box(pos,Vector3(0.196,0.102,0.086),[BERRY,"a95631",TEAL][i%3],Vector3(0,a,0))
	for j in 6:
		m.tube(Vector3(0.893+0.087*j,5.447+0.239*j,-0.158),0.137,0.29,CREAM if j%2 else "aa5628",1,Vector3(0,0,-0.35))
	m.ball(Vector3(0,6.91,0),Vector3.ONE*0.56,"f42c56")
	m.tube(Vector3(0.12,7.25,0),0.046,0.48,"398750",1,Vector3(0,0,-0.46))

static func _palace(m: Model) -> void:
	m.soft(Vector3(0,1.7,0),Vector3(6.07,3.4,4.1),0.19,COCOA)
	for z in [-1.474,-0.38,0.682]:
		m.box(Vector3(3.053,1.407,z),Vector3(0.153,2.101,0.858),GOLD)
		m.box(Vector3(3.151,1.407,z),Vector3(0.106,1.906,0.695),GLASS)
		m.box(Vector3(3.218,1.56,z),Vector3(0.076,0.086,0.695),GOLD)
		m.box(Vector3(3.223,1.45,z),Vector3(0.067,1.906,0.078),GOLD)
	for y in [0.23,2.75,3.42]:
		m.box(Vector3(0,y,0),Vector3(6.43,0.22,4.31),GOLD)
	for side in [-1,1]:
		var x: float = side*2.78
		m.tube(Vector3(x,1.91,1.54),0.89,3.8,"914453",1,Vector3.ZERO,8)
		m.tube(Vector3(x,1.74,1.54),0.91,1.81,GLASS,1,Vector3.ZERO,8)
		for y in [0.31,0.84,2.63,3.56,3.98]:
			m.tube(Vector3(x,y,1.54),1.01,0.18,GOLD,1,Vector3.ZERO,8)
		for j in [-1,0,1]:
			m.tube(Vector3(x+sin(j*0.785)*0.9,1.72,1.54+cos(j*0.785)*0.9),0.07,1.74,GOLD)
		m.ball(Vector3(x,4.05,1.54),Vector3(2.03,2.14,2.03),"36345f")
		for j in 8:
			var a := j*TAU/8.0
			var v := Vector3(sin(a),0,cos(a))
			m.box(Vector3(x,4.56,1.54)+v*0.83,Vector3(0.074,1.02,0.069),GOLD,Vector3(-0.478,a,0))
			m.box(Vector3(x,5.008,1.54)+v*0.36,Vector3(0.074,0.752,0.069),GOLD,Vector3(-1.116,a,0))
		m.tube(Vector3(x,5.15,1.54),0.14,0.69,GOLD,0.1)
		m.ball(Vector3(x,5.49,1.54),Vector3.ONE*0.29,GOLD)
		_window(m,side*1.46,2.09,0.54,GOLD)
	_window(m,0,2.09,1.62,GOLD,true)
	_awning(m,0,2.56,2.52,5,"953d5b")
	m.soft(Vector3(0,3.68,-0.28),Vector3(5.94,0.44,3.57),0.265,"4e2c43")
	for x in 5:
		for z in 3:
			var center := Vector3((x-2)*1.15,3.95,z*1.13-1.4)
			m.soft(center,Vector3(1.06,0.39,1.04),0.175,"92513c")
			m.soft(center+Vector3.UP*0.203,Vector3(0.799,0.094,0.781),0.148,"a35b42")
	# Corona sobre un cojín de terciopelo.
	m.soft(Vector3(0,4.16,0.906),Vector3(3.16,0.28,2.3),0.591,"b42252")
	m.soft(Vector3(0,4.285,0.906),Vector3(3.16,0.066,2.299),0.585,"ffd783")
	m.tube(Vector3(0,4.39,0.93),1.01,0.61,GOLD,1.23)
	m.ring(Vector3(0,4.21,0.93),1.05,0.1,"ffda6d")
	for i in 7:
		var a := TAU*i/7
		var p := Vector3(sin(a),0,cos(a))
		m.tube(Vector3(0,5.09,0.93)+p*1.09,0.51,0.99,GOLD,0.09)
		m.ball(Vector3(0,5.56,0.93)+p*1.09,Vector3.ONE*0.3,"ffe682")
		m.ball(Vector3(0,4.52,0.93)+p*1.16,Vector3(0.27,0.34,0.27),"ea3968")

static func build(parent: Node3D, index: int, pos: Vector3, tier: int) -> Node3D:
	var m := Model.new()
	m.soft(Vector3(0,0.058,0.392),Vector3(7.403,0.139,5.69),0.611,[COCOA,"25899c","5e2c3d"][index])
	m.soft(Vector3(0,0.14,0.392),Vector3(7.347,0.115,5.622),0.599,[CREAM,"fff3de",GOLD][index])
	# Al comprar terreno el propio edificio crece sobre el jardín. Las parcelas
	# bloqueadas muestran la fachada insignia de la sucursal por descubrir.
	var shell := Model.new()
	match index:
		0: _donut(shell)
		1: _pop(shell)
		2: _palace(shell)
	var extent: float = [1.0,0.772,0.824,0.888,0.91,0.962,1.0,1.0][tier]
	if tier in [1,2,3]:
		for side in [-1,1]:
			for j in 5:
				var p := Vector3(3.403*side,0.435,-1.526+0.854*j)
				m.ball(p,Vector3(0.586,0.629,0.959),"43ad64")
				m.ball(p+Vector3.UP*0.337,Vector3.ONE*0.216,[CREAM,BERRY,GOLD][j%3])
	if tier >= 2:
		var sill := Vector3(0,0.218,2.99)
		m.soft(sill,Vector3(2.016,0.098,0.896),0.147,[BERRY,TEAL,"b62651"][index])
		for side in [-1,1]:
			m.box(sill+Vector3(0.833*side,0.056,0),Vector3(0.045,0.019,0.724),GOLD)
	if tier >= 3:
		for side in [-1,1]:
			var pipe := Vector3(side*2.261,3.918,-1.415)
			var trim: String = [COCOA,TEAL,"373259"][index]
			m.tube(pipe,0.301,1.25,trim,0.875)
			m.tube(pipe+Vector3.UP*0.631,0.33,0.141,GOLD)
			m.tube(pipe+Vector3.UP*0.711,0.217,0.028,GLASS)
			if tier >= 5:
				m.tube(pipe+Vector3.UP*0.844,0.417,0.273,trim,0.13)
				m.ball(pipe+Vector3.UP*1.041,Vector3.ONE*0.207,GOLD)
	for side in [-1,1]:
		m.tube(Vector3(1.29*side,0.37,2.99),0.27,0.62,"c56544",1.26)
		m.ball(Vector3(1.29*side,0.89,2.99),Vector3(0.82,1,0.82),"58bb44")
		if tier >= 1:
			for j in 3:
				m.ball(Vector3(1.29*side+(j-1)*0.19,1.21,3.18),Vector3.ONE*0.23,CREAM if j%2 else BERRY)
		if tier >= 4:
			m.tube(Vector3(side*2.73,1.02,3.39),0.06,2,COCOA)
			m.tube(Vector3(side*2.73,2.07,3.39),0.91,0.55,[BERRY,TEAL,GOLD][index],0.12)
			m.tube(Vector3(side*2.73,0.76,3.39),0.57,0.1,CREAM)
			for j in [-1,1]:
				m.tube(Vector3(side*2.73+j*0.7,0.29,3.39),0.23,0.51,COCOA)
				m.tube(Vector3(side*2.73+j*0.7,0.57,3.39),0.29,0.14,GOLD)
		if tier >= 7:
			m.tube(Vector3(2*side,4.71,-1.31),0.05,2.82,GOLD)
			m.box(Vector3(2.43*side,5.79,-1.31),Vector3(0.82,0.62,0.08),BERRY)
			m.ball(Vector3(2*side,6.14,-1.31),Vector3.ONE*0.24,GOLD)
	var plot := m.build(parent,["Donuteria","Pop","Real"][index],pos)
	var building := shell.build(plot,"Edificio")
	building.scale = Vector3(extent,0.49+extent*0.51,0.56+extent*0.44)
	building.position.z = (1.0-building.scale.z)*2.38
	return plot
