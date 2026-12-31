extends "res://scripts/world/shop_art.gd"
## Cuatro aparatos de esmalte, con ejes independientes para la producción.
const RED := "e93955"
const ORANGE := "ff9142"
const HONEY := "ffcc56"

func create(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Obrador"
	var m := Model.new()
	var c: String = {"corn_grinder":"ec9031","oven":RED,"glazer":"ec678f","decorator":"ad64c9"}[id]
	m.soft(Vector3(0,0.216,0),Vector3(1.88,0.19,1.718),0.303,INK)
	m.soft(Vector3(0,0.487,0),Vector3(1.936,0.466,1.763),0.314,c)
	m.soft(Vector3(0,0.711,0),Vector3(1.988,0.121,1.805),0.3,CREAM)
	m.soft(Vector3(0,0.777,0),Vector3(1.914,0.072,1.737),0.312,trim)
	for i in 4:
		m.box(Vector3(0.964,0.478,0.279-i*0.18),Vector3(0.028,0.209,0.067),INK)
	for i in 3:
		m.tube(Vector3(-0.461+i*0.261,0.49,0.882),0.092,0.075,[HONEY,"a3fba4",CREAM][i],1,Vector3(PI/2,0,0))
	m.box(Vector3(0.387,0.483,0.884),Vector3(0.42,0.181,0.055),INK)
	m.box(Vector3(0.387,0.483,0.918),Vector3(0.33,0.088,0.028),"57d9cc")
	if id=="oven":
		_oven(m,root)
	elif id=="corn_grinder":
		_mill(m,root)
	else:
		_finishing(m,root,c,id=="glazer")
	m.build(root,"Esmalte")
	return root


func _oven(m: Model, root: Node3D) -> void:
	m.soft(Vector3(0,1.238,0),Vector3(1.825,0.975,1.63),0.32,RED)
	m.soft(Vector3(0,1.722,0),Vector3(1.874,0.119,1.674),0.322,CREAM)
	m.soft(Vector3(0,1.806,0),Vector3(1.779,0.151,1.589),0.326,"ff7377")
	m.soft(Vector3(0,1.235,0.812),Vector3(1.449,0.8,0.156),0.075,INK)
	m.soft(Vector3(0,1.215,0.89),Vector3(1.263,0.541,0.073),0.035,"ab3d36")
	var glow := MeshInstance3D.new()
	var slot := BoxMesh.new()
	slot.size = Vector3(1.147,0.342,0.037)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(ORANGE)
	mat.emission_enabled = true
	mat.emission = Color("ff7615")
	slot.material = mat
	glow.mesh = slot
	glow.position = Vector3(0,1.178,0.928)
	glow.name = "OvenGlow"
	root.add_child(glow)
	for i in 3:
		m.ring(Vector3((i-1)*0.35,1.16,0.96),0.102,0.052,HONEY, Vector3(1.29,0,0))
	m.box(Vector3(0,1.5,0.942),Vector3(1.24,0.072,0.1),CREAM)
	m.tube(Vector3(0.907,1.283,0.063),0.311,0.106,INK,1,Vector3(0,0,PI/2))
	m.tube(Vector3(0.967,1.283,0.063),0.238,0.044,CREAM,1,Vector3(0,0,PI/2))
	var hand := Model.new()
	hand.box(Vector3(0,0.087,0),Vector3(0.038,0.179,0.051),RED)
	hand.build(root,"CrankGear",Vector3(1.002,1.283,0.063))
	m.tube(Vector3(-0.516,2.038,-0.438),0.154,0.448,INK)
	m.tube(Vector3(-0.516,2.226,-0.438),0.217,0.119,BRASS)
	pastry(m,Vector3(0.108,1.93,0.031),1.27,"ff86ab")


func _mill(m: Model, root: Node3D) -> void:
	m.soft(Vector3(0,0.966,0),Vector3(1.674,0.33,1.529),0.15,RED)
	m.tube(Vector3(0,1.407,0),0.427,0.566,HONEY,1.744)
	m.ring(Vector3(0,1.71,0),0.74,0.071,CREAM)
	m.tube(Vector3(0,1.689,0),0.673,0.062,"ac532c")
	var corn := Model.new()
	for i in 7:
		var a := i*2.4
		corn.ball(Vector3(0.358*cos(a),0.609+0.058*(i%3),0.358*sin(a)),Vector3(0.227,0.542,0.235),HONEY if i%2 else ORANGE,Vector3(0,-a,-0.678))
	corn.build(root,"HopperCorn",Vector3(0,1.12,0))
	var gear := Model.new()
	for i in 8:
		var a := i*TAU/8.0
		gear.box(Vector3(0,0.291*cos(a),0.291*sin(a)),Vector3(0.122,0.136,0.118),BRASS,Vector3(a,0,0))
	gear.tube(Vector3.ZERO,0.284,0.141,BRASS,1,Vector3(0,0,PI/2))
	gear.tube(Vector3(0.082,0,0),0.153,0.05,INK,1,Vector3(0,0,PI/2))
	gear.build(root,"CrankGear",Vector3(0.887,1.105,0))
	for side in [-1,1]:
		var roller := Model.new()
		roller.tube(Vector3.ZERO,0.141,0.355,"705367",1,Vector3(PI/2,0,0))
		roller.box(Vector3(0,0,0.181),Vector3(0.243,0.047,0.062),CREAM)
		roller.build(root,"RollerL" if side<0 else "RollerR",Vector3(0.177*side,1.043,0.715))


func _finishing(m: Model, root: Node3D, c: String, glaze: bool) -> void:
	m.soft(Vector3(0,1.354,-0.609),Vector3(1.148,1.352,0.427),0.15,c)
	m.soft(Vector3(0,1.918,-0.065),Vector3(1.66,0.229,1.42),0.202,CREAM)
	m.soft(Vector3(0,2.064,-0.065),Vector3(1.58,0.165,1.37),0.223,c)
	var turn := Model.new()
	turn.tube(Vector3.ZERO,0.716,0.155,INK)
	turn.tube(Vector3.UP*0.078,0.681,0.071,BRASS)
	for i in 3:
		var a := i*TAU/3.0
		pastry(turn,Vector3(cos(a)*0.381,0.169,sin(a)*0.381),0.82,"ff8cb5" if glaze else "955233")
	turn.build(root,"Turntable",Vector3(0,0.936,0.097))
	var nozzle := Model.new()
	if glaze:
		m.tube(Vector3(0,2.251,-0.076),0.409,0.251,INK,1.161)
		m.ring(Vector3(0,2.381,-0.076),0.482,0.053,BRASS)
		m.tube(Vector3(0,2.392,-0.076),0.449,0.04,"ff8cb5")
		for i in 3:
			nozzle.tube(Vector3((i-1)*0.129,-0.321,0),0.057,0.642,"ff86a6",1.3)
		nozzle.build(root,"GlazeWaterfall",Vector3(0,1.835,0.425))
	else:
		for i in 3:
			var tint: String = [HONEY,"6bdddd",RED][i]
			var p := Vector3(0.401*(i-1),2.342,0)
			m.tube(p,0.17,0.495,tint)
			m.tube(p+Vector3.UP*0.245,0.187,0.08,CREAM)
			nozzle.tube(Vector3((i-1)*0.269,0.128,0),0.067,0.44,tint,1.91)
		nozzle.build(root,"SprinkleArm",Vector3(0,1.5,0.364))
