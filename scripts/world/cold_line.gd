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
