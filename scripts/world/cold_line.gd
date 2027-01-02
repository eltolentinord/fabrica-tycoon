extends RefCounted
## Estaciones de la Heladería. El pivote de cada grupo coincide con su eje mecánico.
const Model := preload("res://scripts/city/model.gd")
const CREAM := "fff4cf"
const STEEL := "536382"
const AQUA := "13bfce"
const ROSE := "f25283"
const DARK := "793437"

static func create(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "LineaPop"
	var m := Model.new()
	var tint := AQUA if id=="oven" else (DARK if id=="glazer" else ROSE)
	m.soft(Vector3(0,0.18,0),Vector3(1.56,0.36,1.46),0.226,STEEL)
	m.soft(Vector3(0,0.43,0),Vector3(1.62,0.18,1.5),0.226,CREAM)
	m.soft(Vector3(0,0.71,0),Vector3(1.52,0.41,1.38),0.226,tint)
	for i in 4:
		m.box(Vector3(0.76,0.72,0.16*i-0.24),Vector3(0.055,0.23,0.087),STEEL)
	for i in 3:
		m.tube(Vector3(i*0.24-0.24,0.72,0.72),0.079,0.066,["ffbf35","6ef092",CREAM][i],1,Vector3(PI/2,0,0))
	if id == "strawberry_juicer":
		_juicer(root,m)
		m.build(root,"Exprimidor")
		return root
	m.soft(Vector3(0,1.31,-0.51),Vector3(1.02,1.39,0.32),0.226,tint)
	m.soft(Vector3(0,1.95,-0.14),Vector3(1.48,0.23,1.08),0.226,CREAM)
	m.soft(Vector3(0,2.11,-0.14),Vector3(1.36,0.14,0.96),0.226,tint)
	var turn := Model.new()
	if id == "oven":
		m.tube(Vector3(0,1.1,0.12),0.46,0.49,"6ad6f4",1.34)
		m.ring(Vector3(0,1.35,0.12),0.6,0.057,CREAM)
		m.tube(Vector3(0,1.35,0.12),0.54,0.035,"f58baa")
		turn.tube(Vector3.ZERO,0.057,0.52,STEEL)
		for i in 2:
			turn.ring(Vector3(0,-0.16,0),0.21,0.033,CREAM,Vector3(PI/2,i*PI/2,0))
			turn.ball(Vector3((i-0.5)*0.82,-0.19,0),Vector3(0.21,0.12,0.21),ROSE)
		turn.build(root,"Whisk",Vector3(0,1.59,0.12))
	else:
		turn.tube(Vector3.ZERO,0.63,0.095,STEEL)
		for j in 3:
			var axis := Vector3(sin(j*TAU/3),0,cos(j*TAU/3))*0.38
			turn.tube(axis+Vector3.UP*0.14,0.097,0.19,"ffa02f",1.52)
			turn.ball(axis+Vector3.UP*0.29,Vector3.ONE*0.33,CREAM if j==0 else tint)
		turn.build(root,"Turntable",Vector3(0,0.99,0.09))
		var head := Model.new()
		if id=="glazer":
			m.tube(Vector3(0,2.28,0),0.31,0.24,DARK,1.55)
			m.ring(Vector3(0,2.39,0),0.48,0.045,CREAM)
			for i in 3:
				head.tube(Vector3((i-1)*0.1,-0.21,0),0.047,0.44,DARK)
			head.build(root,"GlazeWaterfall",Vector3(0,1.84,0.36))
		else:
			for i in 3:
				var c: String = ["ffbb24","45c7dd","ff5e92"][i]
				m.tube(Vector3((i-1)*0.43,2.31,-0.11),0.156,0.38,c)
				head.tube(Vector3((i-1)*0.33,0.09,0),0.045,0.33,c,2.0)
			head.build(root,"SprinkleArm",Vector3(0,1.5,0.26))
	for side in [-1,1]:
		m.tube(Vector3(side*0.594,1.406,-0.446),0.083,0.956,CREAM)
		m.tube(Vector3(side*0.594,1.39,-0.446),0.093,0.544,AQUA)
	if id == "oven":
		for i in 3:
			m.ball(Vector3((i-1)*0.357,2.281,-0.164),Vector3.ONE*0.415,[ROSE,CREAM,"b787e1"][i])
	m.build(root,"Chasis")
	return root


static func _juicer(root: Node3D,m: Model) -> void:
	var side_axis := Vector3(0,0,PI/2)
	m.soft(Vector3(0,1.043,0),Vector3(1.64,0.304,1.48),0.247,AQUA)
	m.tube(Vector3(0,1.412,0),0.412,0.642,CREAM,1.964)
	m.ring(Vector3.UP*1.737,0.806,0.071,ROSE)
	m.tube(Vector3.UP*1.721,0.762,0.046,DARK)
	var fruit := Model.new()
	for i in 8:
		var t := Vector3(cos(i*2.528)*0.479,0.226+0.119*(i%2),sin(i*2.528)*0.479)
		fruit.ball(t,Vector3(0.389,0.476,0.344),"fb4365",Vector3(0,-i*2.528,0.4))
		fruit.tube(t+Vector3.UP*0.193,0.157,0.116,"60cf75",0.36)
		fruit.ball(t+Vector3(0.064,0.036,0.16),Vector3.ONE*0.063,CREAM)
	fruit.build(root,"HopperBerries",Vector3.UP*1.62)
	var gear := Model.new()
	gear.tube(Vector3.ZERO,0.363,0.17,STEEL,1,side_axis)
	gear.tube(Vector3.RIGHT*0.094,0.28,0.114,CREAM,1,side_axis)
	for i in 4:
		gear.box(Vector3.RIGHT*0.166,Vector3(0.06,0.514,0.072),AQUA,Vector3(i*PI/4,0,0))
	gear.ball(Vector3(0.25,0.18,0),Vector3.ONE*0.175,ROSE)
	gear.build(root,"CrankWheel",Vector3(0.803,1.04,0))
	var roll := Model.new()
	roll.tube(Vector3.ZERO,0.134,1.14,ROSE,1,side_axis)
	for i in 5:
		roll.box(Vector3(0,0.139*cos(i*TAU/5),0.139*sin(i*TAU/5)),Vector3(1.077,0.059,0.069),CREAM)
	roll.build(root,"RollerPress",Vector3(0,1.096,0.725))
