extends RefCounted
## Materiales compartidos entre el obrador, las mesas y la vitrina.
const Model := preload("res://scripts/city/model.gd")
const CREAM := "fff4d8"
const BRASS := "ffbe55"
const INK := "422641"

var ice := GameState.current_branch_id == "donuts_2"
var royal := GameState.current_branch_id == "donuts_3"
var accent := "21c3cc" if ice else ("a42750" if royal else "f74570")
var light := "adf6f1" if ice else ("f4ce87" if royal else "ffb3b5")
var dark := "216687" if ice else ("44243d" if royal else "a33646")
var trim := "9665ce" if ice else ("cf8939" if royal else "b36640")
var table := "fdfff9" if ice else ("ffe1a3" if royal else "ffde9c")
static var _contact: PlaneMesh

## Una sola textura de caída suave incluso con las sombras del sol desactivadas.
static func shadow(parent: Node3D, size := Vector2(1.32, 1.15), offset := Vector3.ZERO) -> void:
	if not _contact:
		var shade := Gradient.new()
		shade.offsets = PackedFloat32Array([0.0,0.39,0.72,1.0])
		shade.colors = PackedColorArray([Color("34183191"),Color("42203870"),Color("58302e36"),Color("59332e00")])
		var tex := GradientTexture2D.new()
		tex.width = 64
		tex.height = 64
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5,0.5)
		tex.fill_to = Vector2(1,0.5)
		tex.gradient = shade
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact = PlaneMesh.new()
		_contact.size = Vector2.ONE
		_contact.material = mat
	var s := MeshInstance3D.new()
	s.name = "SombraDeApoyo"
	s.mesh = _contact
	s.position = offset + Vector3(0,0.139,0)
	s.scale = Vector3(size.x,1,size.y)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(s)


func plant(m: Model, p: Vector3, scale := 1.0) -> void:
	m.tube(p+Vector3.UP*0.19*scale,0.18*scale,0.38*scale,CREAM,1.37)
	m.tube(p+Vector3.UP*0.34*scale,0.26*scale,0.09*scale,BRASS)
	for i in 7:
		var a := i*2.4
		var h := 0.31 + 0.12*(i%3)
		m.ball(p+Vector3(cos(a)*0.17,0.38+h*0.34,sin(a)*0.17)*scale,Vector3(0.18,h,0.24)*scale,
				["24785e","56c96a","94da56"][i%3],Vector3(0,-a,-0.8 if i%3 else -0.26))


func pastry(m: Model, p: Vector3, scale: float, color: String) -> void:
	m.ring(p,0.23*scale,0.115*scale,"d97b32",Vector3.ZERO,12)
	m.ring(p+Vector3.UP*0.066*scale,0.23*scale,0.114*scale,color,Vector3.ZERO,12)
	for i in 7:
		var a := float(i)*TAU/7.0
		m.box(p+Vector3(0.224*cos(a),0.18,0.224*sin(a))*scale,Vector3(0.10,0.034,0.047)*scale,
				[CREAM,"6ae5d3","ffda4d"][i%3],Vector3(0,a*0.7,0))


func service_tray(parent: MeshInstance3D, item: String, incoming: bool, till := false) -> void:
	var m := Model.new()
	var edge := "179478" if till or not incoming else dark
	var plate := "37ce88" if till else ("b6f5d7" if not incoming else light)
	var r := 0.76 if till else 0.68
	m.tube(Vector3(0,0.115,0),r,0.046,edge,1,Vector3.ZERO,24)
	m.tube(Vector3(0,0.147,0),r-0.035,0.022,CREAM,1,Vector3.ZERO,24)
	m.tube(Vector3(0,0.164,0),r-0.092,0.016,plate,1,Vector3.ZERO,24)
	if not till:
		# Dos cheurones hacia dentro o fuera, visibles al retirar la última pieza.
		for side in [-1,1]:
			var d := -1.0 if incoming else 1.0
			m.box(Vector3(side*0.098,0.184,0.385),Vector3(0.254,0.021,0.079),edge,Vector3(0,side*d*0.48,0))
	parent.position = Vector3.ZERO
	parent.mesh = m.to_mesh()
	parent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var icon := GameState.create_item_visual(item,Vector3(0.62,0.22,0.62))
	icon.name = "Muestra"
	icon.position = Vector3(0,0.195,-0.09)
	icon.rotation_degrees = Vector3(14,35,0)
	parent.add_child(icon)


func furniture(parent: Node3D) -> void:
	var m := Model.new()
	var frame := BRASS if royal else dark
	m.tube(Vector3(0,0.195,0),0.32,0.105,frame,0.73)
	m.tube(Vector3(0,0.44,0),0.092,0.53,frame,0.72)
	m.tube(Vector3(0,0.693,0),0.615,0.11,frame,1.04,Vector3.ZERO,20)
	m.tube(Vector3(0,0.765,0),0.646,0.094,table,0.97,Vector3.ZERO,20)
	m.tube(Vector3(0,0.819,0),0.584,0.02,CREAM,1,Vector3.ZERO,20)
	for side in [-1,1]:
		var x: float = side*0.958
		m.tube(Vector3(x,0.225,0),0.247,0.17,frame,0.72)
		m.tube(Vector3(x,0.34,0),0.082,0.29,frame)
		m.soft(Vector3(x,0.46,0),Vector3(0.61,0.21,0.68),0.21,accent)
		m.soft(Vector3(x,0.555,0),Vector3(0.58,0.073,0.65),0.2,light)
		m.soft(Vector3(x+0.252*side,0.75,0),Vector3(0.16,0.55,0.71),0.079,accent,Vector3(0,0,-side*0.12))
		m.soft(Vector3(x+0.29*side,1.012,0),Vector3(0.176,0.07,0.71),0.08,frame if royal else light)
	plant(m,Vector3(-0.21,0.83,-0.3),0.56)
	m.tube(Vector3(0.19,0.852,0.18),0.222,0.033,light,1,Vector3.ZERO,16)
	m.tube(Vector3(0.19,0.934,0.18),0.092,0.155,accent,1.27)
	m.tube(Vector3(0.19,1.012,0.18),0.09,0.012,INK)
	m.ring(Vector3(0.3,0.94,0.18),0.059,0.024,accent,Vector3(PI/2,0,0))
	if ice:
		# Sombrilla de gajos, desplazada para ver los platos y las propinas.
		var center := Vector3(-0.63,0,-0.65)
		m.tube(center+Vector3.UP,0.046,2.17,CREAM)
		for i in 10:
			var a := TAU*i/10.0
			var off := Vector3(cos(a),0,sin(a))
			var c := "ff779b" if i%2 else CREAM
			m.ball(center+off*0.54+Vector3.UP*2.05,Vector3(1.4,0.16,0.72),c,Vector3(0,-a,-0.32))
		m.ball(center+Vector3.UP*2.32,Vector3.ONE*0.215,BRASS)
	m.build(parent,"Bistró")
	shadow(parent,Vector2(3.35,1.94))


func counter(parent: MeshInstance3D) -> void:
	var m := Model.new()
	m.soft(Vector3(0,0.236,0),Vector3(8.58,0.27,1.26),0.25,dark)
	m.soft(Vector3(0,0.502,0),Vector3(8.65,0.53,1.29),0.25,accent)
	m.soft(Vector3(0,0.285,0),Vector3(8.69,0.063,1.32),0.27,BRASS if royal else light)
	m.soft(Vector3(0,0.764,0),Vector3(8.72,0.11,1.33),0.24,trim)
	m.soft(Vector3(0,0.867,0),Vector3(8.85,0.16,1.43),0.28,table)
	for i in 28:
		var x := (i-13.5)*0.288
		if royal:
			m.box(Vector3(x,0.52,0.649),Vector3(0.034,0.37,0.048),BRASS)
		elif ice:
			m.ball(Vector3(x,0.638,0.636),Vector3(0.32,0.365,0.1),CREAM if i%2 else light)
		else:
			m.tube(Vector3(x,0.52,0.647),0.137,0.379,dark if i%2 else accent)
	# Mueble expositor, bandejas de distinto acabado y guardas de latón.
	for i in 3:
		var x := (i-1)*3.5
		var c: String = [trim,accent,dark][i]
		m.soft(Vector3(x,0.972,0),Vector3(1.62,0.088,1.13),0.21,c)
		m.soft(Vector3(x,1.018,0),Vector3(1.49,0.048,0.99),0.177,CREAM)
		for side in [-1,1]:
			m.tube(Vector3(x+0.755*side,1.23,0.49),0.041,0.52,BRASS)
			m.ball(Vector3(x+0.755*side,1.511,0.49),Vector3.ONE*0.14,BRASS)
		m.box(Vector3(x,1.48,0.49),Vector3(1.5,0.052,0.063),BRASS if royal else dark)
		m.soft(Vector3(x,0.533,0.73),Vector3(1.4,0.395,0.089),0.044,CREAM)
		for j in i+1:
			m.box(Vector3(x+0.32*(j-i*0.5),0.532,0.78),Vector3(0.167,0.167,0.04),c,Vector3(0,0,PI*0.25))
	# Accesorios de caja y pedidos para llevar.
	plant(m,Vector3(2.46,0.95,0.1),1.18)
	for i in 3:
		var p := Vector3(1.445,1.048+i*0.187,0.026)
		m.soft(p,Vector3(0.89,0.18,0.64),0.062,light if i%2 else accent)
		m.box(p+Vector3.UP*0.056,Vector3(0.92,0.052,0.66),CREAM)
		m.box(p,Vector3(0.106,0.207,0.669),BRASS)
	parent.mesh = m.to_mesh()
	shadow(parent,Vector2(10.9,2.5))


func station(parent: Node3D, id: String) -> void:
	shadow(parent,Vector2(3.38,3.09))
	var m := Model.new()
	var width := 2.26 if royal else 2.007
	m.soft(Vector3(0,0.155,0),Vector3(width,0.095,width-0.16),0.38,dark)
	m.soft(Vector3(0,0.2,0),Vector3(width-0.065,0.053,width-0.226),0.346,BRASS if royal else CREAM)
	if royal:
		# Base de latón, caldera lateral y tuberías vistas.
		m.soft(Vector3(0,0.304,0),Vector3(2.1,0.167,1.847),0.27,INK)
		m.soft(Vector3(0,0.392,0),Vector3(2.08,0.065,1.79),0.25,BRASS)
		for n in range(-3,4):
			m.box(Vector3(0.195*n,0.302,0.923),Vector3(0.085,0.124,0.055),BRASS)
		var side := -1 if id=="choco_bar_press" else 1
		var p := Vector3(0.666*side,0.456,-0.699)
		m.tube(p+Vector3.UP*0.54,0.242,1.089,accent)
		for h in [0.05,0.813,1.087]:
			m.tube(p+Vector3.UP*h,0.262,0.071,BRASS)
		m.ball(p+Vector3.UP*1.105,Vector3(0.467,0.36,0.467),trim)
		m.tube(p+Vector3.UP*1.389,0.064,0.358,BRASS)
		m.tube(p+Vector3(-0.217*side,1.57,0),0.061,0.534,BRASS,1,Vector3(0,0,PI/2))
	m.build(parent,"BancoDeTrabajo")
