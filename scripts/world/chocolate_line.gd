extends "res://scripts/world/shop_art.gd"
## El origen de cada pieza móvil coincide con el eje mecánico en machine.gd.
const ENAMEL := "303157"
const COPPER := "d26d3c"
const CHOCOLATE := "71372c"
const RASPBERRY := "cf2858"
const MINT := "61ebca"
const AXLE := Vector3(0,0,PI/2)
const FRONT := Vector3(PI/2,0,0)


func create(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Confitería"
	var m := Model.new()
	var finish: String = {"cacao_roaster":COPPER,"choco_bar_press":ENAMEL,"choco_truffle_wheel":"128780","choco_gift_atelier":RASPBERRY}[id]
	m.soft(Vector3(0,0.193,0),Vector3(1.994,0.425,1.773),0.19,finish)
	m.soft(Vector3(0,0.396,0),Vector3(2.045,0.114,1.833),0.225,BRASS)
	m.soft(Vector3(0,0.462,0),Vector3(1.948,0.105,1.741),0.208,ENAMEL)
	m.soft(Vector3(0,0.188,0.863),Vector3(1.41,0.279,0.117),0.042,INK)
	for j in 3:
		m.tube(Vector3(-0.49+j*0.231,0.199,0.939),0.077,0.067,[MINT,BRASS,CREAM][j],1,FRONT)
	for j in 4:
		m.box(Vector3(0.209+j*0.111,0.191,0.93),Vector3(0.051,0.124,0.046),BRASS)
	match id:
		"cacao_roaster": _roaster(root,m)
		"choco_bar_press": _press(root,m)
		"choco_truffle_wheel": _wheel(root,m)
		"choco_gift_atelier": _ribbon(root,m)
	m.build(root,"Chasis")
	return root


func _roaster(root: Node3D,m: Model) -> void:
	for side in [-1,1]:
		var p := Vector3(side*0.739,1.333,0.134)
		m.soft(p-Vector3.UP*0.363,Vector3(0.185,0.948,0.867),0.089,ENAMEL)
		m.tube(p,0.421,0.204,ENAMEL,1,AXLE)
		m.tube(p,0.342,0.231,BRASS,1,AXLE)
		m.tube(p,0.219,0.274,CHOCOLATE,1,AXLE)
		m.tube(p,0.129,0.311,CREAM,1,AXLE)
	var drum := Model.new()
	drum.tube(Vector3.ZERO,0.564,1.351,COPPER,1,AXLE,20)
	for x in [-0.542,0.542]:
		drum.tube(Vector3(x,0,0),0.609,0.094,BRASS,1,AXLE,20)
	for j in 12:
		var a := j*TAU/12.0
		var p := Vector3(0,cos(a),sin(a))*0.569
		drum.box(p,Vector3(0.979,0.048,0.123),CHOCOLATE if j%3 else BRASS,Vector3(a,0,0))
	drum.build(root,"RoasterDrum",Vector3(0,1.333,0.134))
	m.tube(Vector3(-0.554,1.265,-0.55),0.17,1.51,BRASS)
	m.tube(Vector3(-0.554,1.945,-0.55),0.18,0.532,COPPER,2.62)
	m.tube(Vector3(-0.554,2.22,-0.55),0.516,0.087,BRASS)
	m.tube(Vector3(-0.554,2.274,-0.55),0.416,0.033,CHOCOLATE)
	for k in 7:
		m.ball(Vector3(-0.554+0.265*sin(k*2.4),2.314+0.053*(k%2),-0.55+0.244*cos(k*2.4)),Vector3(0.194,0.123,0.298),["8a4434","ac5e33"][k%2],Vector3(0,k,0))
	var fire := MeshInstance3D.new()
	fire.name = "FireGlow"
	var grate := BoxMesh.new()
	grate.size = Vector3(1.049,0.215,0.186)
	fire.position = Vector3(0,0.632,0.621)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ffc069")
	mat.emission_enabled = true
	mat.emission = Color("ff6822")
	grate.material = mat
	fire.mesh = grate
	root.add_child(fire)
	for i in 6:
		m.box(Vector3((i-2.5)*0.182,0.632,0.736),Vector3(0.051,0.247,0.06),ENAMEL)


func _press(root: Node3D,m: Model) -> void:
	for x in [-0.766,0.766]:
		m.tube(Vector3(x,1.079,0.087),0.111,1.347,BRASS)
		for y in [0.639,1.525]:
			m.tube(Vector3(x,y,0.087),0.196,0.248,COPPER)
	m.soft(Vector3(0,1.694,0.085),Vector3(1.949,0.32,0.746),0.212,ENAMEL)
	m.soft(Vector3(0,1.841,0.085),Vector3(1.878,0.08,0.704),0.19,BRASS)
	m.tube(Vector3(0,1.704,0.464),0.231,0.105,BRASS,1,FRONT)
	m.tube(Vector3(0,1.704,0.534),0.178,0.054,CREAM,1,FRONT)
	m.box(Vector3(0.035,1.755,0.568),Vector3(0.041,0.174,0.045),RASPBERRY,Vector3(0,0,-0.53))
	var head := Model.new()
	head.soft(Vector3.ZERO,Vector3(1.121,0.211,0.948),0.118,COPPER)
	head.soft(Vector3.DOWN*0.091,Vector3(1.198,0.098,1.04),0.087,BRASS)
	head.tube(Vector3.UP*0.401,0.139,0.722,BRASS)
	head.build(root,"PressHead",Vector3(0,1.044,0.086))
	var handle := Model.new()
	handle.tube(Vector3.ZERO,0.191,0.291,COPPER)
	handle.tube(Vector3.ZERO,0.048,1.122,BRASS,1,AXLE)
	for x in [-0.548,0.548]:
		handle.ball(Vector3(x,0,0),Vector3.ONE*0.247,RASPBERRY)
	handle.build(root,"ScrewSpin",Vector3(0,2.0,0.086))
	m.soft(Vector3(0,0.537,0.25),Vector3(1.164,0.082,1.165),0.067,CREAM)
	for i in 9:
		m.soft(Vector3((i%3-1)*0.333,0.62,0.107+floorf(i/3.0)*0.27),Vector3(0.304,0.112,0.248),0.044,CHOCOLATE)


func _wheel(root: Node3D,m: Model) -> void:
	m.tube(Vector3(0,0.557,0.063),0.801,0.192,COPPER,1.12)
	m.tube(Vector3(0,0.671,0.063),0.836,0.063,CHOCOLATE)
	for x in [-0.644,0.644]:
		m.soft(Vector3(x,1.022,0.061),Vector3(0.198,1.012,0.346),0.089,"199c93")
		m.tube(Vector3(x,1.391,0.061),0.268,0.269,BRASS,1,AXLE)
	var wheel := Model.new()
	wheel.tube(Vector3.ZERO,0.129,1.422,BRASS,1,AXLE)
	for j in 8:
		var a := j*TAU/8.0
		var p := Vector3(0,cos(a),sin(a))
		for x in [-0.441,0.441]:
			wheel.box(p*0.304+Vector3.RIGHT*x,Vector3(0.079,0.578,0.069),BRASS,Vector3(a,0,0))
		wheel.tube(p*0.604,0.058,0.945,BRASS,1,AXLE)
		for k in [-1,0,1]:
			var center: Vector3 = p*0.614+Vector3.RIGHT*k*0.28
			wheel.ball(center,Vector3.ONE*0.283,["9b4e34",CHOCOLATE,"fff0bd"][(j+k+1)%3])
			wheel.ball(center+p*0.129,Vector3.ONE*0.106,[RASPBERRY,BRASS][j%2])
	wheel.build(root,"TruffleWheel",Vector3(0,1.391,0.061))


func _ribbon(root: Node3D,m: Model) -> void:
	m.soft(Vector3(-0.66,1.239,-0.481),Vector3(0.405,1.452,0.446),0.154,RASPBERRY)
	m.soft(Vector3(-0.236,1.899,-0.43),Vector3(1.148,0.254,0.477),0.152,BRASS)
	m.soft(Vector3(0,1.909,-0.128),Vector3(0.502,0.26,0.883),0.165,RASPBERRY)
	var spool := Model.new()
	spool.tube(Vector3.ZERO,0.298,0.327,RASPBERRY,1,FRONT)
	for z in [-0.191,0.191]:
		spool.tube(Vector3(0,0,z),0.394,0.06,BRASS,1,FRONT)
		for j in 4:
			spool.tube(Vector3(0.233*sin(j*PI/2),0.233*cos(j*PI/2),z),0.072,0.08,INK,1,FRONT)
	spool.build(root,"RibbonSpool",Vector3(-0.62,1.785,-0.058))
	var arm := Model.new()
	arm.tube(Vector3.UP*0.375,0.072,0.79,BRASS)
	arm.soft(Vector3.UP*0.073,Vector3(0.719,0.179,0.274),0.096,ENAMEL)
	for j in [-1,1]:
		arm.soft(Vector3(j*0.369,-0.028,0),Vector3(0.083,0.329,0.196),0.033,BRASS,Vector3(0,0,0.286*j))
		m.ring(Vector3(j*0.135,1.115,0.264),0.126,0.052,RASPBERRY,FRONT,12)
	arm.build(root,"ClawArm",Vector3(0,1.324,0.214))
	m.soft(Vector3(0,0.742,0.228),Vector3(0.925,0.45,0.866),0.097,COPPER)
	m.soft(Vector3(0,0.941,0.228),Vector3(0.987,0.119,0.914),0.091,RASPBERRY)
	m.box(Vector3(0,0.764,0.228),Vector3(0.136,0.505,0.922),BRASS)
	m.box(Vector3(0,0.764,0.228),Vector3(1.0,0.514,0.134),BRASS)
