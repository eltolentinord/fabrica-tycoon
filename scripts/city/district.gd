extends Node3D
const Model := preload("res://scripts/city/model.gd")
const Shops := preload("res://scripts/city/storefronts.gd")
const PLOTS := [Vector3(-6.65,0,-8.03),Vector3(5.12,0,-1.74),Vector3(1.74,0,11.1)]
const ROAD := "687792"
const WHITE := "fff2d6"
const LAWN := "96d850"
const OAK := "975338"
const IRON := "334766"
const FOUNTAIN := Vector3(-6.6,0,0.78)
var shops: Array[Node3D] = []
var _tiers := [-1,-1,-1]
var _traffic: Array[Node3D] = []
var _jets: Array[Node3D] = []
var _walkers: Array[Dictionary] = []
var _time := 0.0

func setup() -> void:
	var m := Model.new()
	m.box(Vector3(0,-0.37,0),Vector3(104,0.2,110),LAWN)
	m.box(Vector3(-0.55,-0.21,-13.55),Vector3(3.46,0.13,34.6),ROAD)
	for z in [-12.7,5.36,17.9]:
		m.box(Vector3(0,-0.19,z),Vector3(76,0.13,3.46),ROAD)
		for i in range(-14,15):
			if abs(i)>1:
				m.box(Vector3(i*2.27,-0.116,z),Vector3(1.22,0.01,0.095),WHITE)
		for i in 7:
			for side in [-1,1]:
				m.box(Vector3(-0.55+side*2.51,-0.11,z-1.31+i*0.44),Vector3(1.1,0.016,0.22),WHITE)
				m.box(Vector3(-1.87+i*0.44,-0.11,z+side*2.5),Vector3(0.22,0.016,1.1),WHITE)
	for i in range(-16,9):
		var z := i*2.26
		if absf(z-5.36)>3.3 and absf(z+12.7)>3.3 and z<3.1:
			m.box(Vector3(-0.55,-0.139,z),Vector3(0.106,0.01,1.27),WHITE)
	for side in [-1,1]:
		for zone in [[-23.55,18.1],[-3.67,14.52]]:
			_block(m,Vector3(-0.55+side*17.78,0,zone[0]),32,zone[1])
	_block(m,Vector3(0,0,11.64),64,8.98)
	_block(m,Vector3(0,0,25.63),64,11.81)
	for p in PLOTS:
		m.box(p+Vector3(0,0.015,0.63),Vector3(7.46,0.04,6.76),"f8d69e")
		for i in 5:
			m.box(p+Vector3((i-2)*1.39,0.043,3.54),Vector3(1.29,0.02,0.87),"ffedcb")
	for row in range(2):
		for i in range(-4,5):
			if i == 0: continue
			_house(m,Vector3(i*4.65,0,-18-row*5.2),i+row*3)
	for i in range(5):
		_house(m,Vector3(-14.17,0,-8+i*4.6),i+6)
		_house(m,Vector3(13.68,0,-9+i*4.6),i+3)
		_house(m,Vector3(-9+i*4.8,0,23.33),i)
	_house(m,Vector3(5.37,0,-8.94),2)
	_house(m,Vector3(9.83,0,-8.94),3)
	_house(m,Vector3(-7.9,0,11.6),0)
	_house(m,Vector3(9,0,12.6),4)
	_fountain(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 429
	for p in [Vector3(-10.31,0,-7),Vector3(-9,0,-1),Vector3(-10.14,0,2.16),Vector3(-4.25,0,-1.2),Vector3(-10.48,0,-9.66),Vector3(2.98,0,-5.12),Vector3(7.69,0,-5.08),Vector3(9.25,0,-2.71),Vector3(9.22,0,1.63),Vector3(3,0,1.84),Vector3(-4.15,0,1.48),Vector3(-3.67,0,8.37),Vector3(-4.8,0,9.7),Vector3(5.88,0,8.69),Vector3(6.45,0,12.67),Vector3(-3.3,0,14),Vector3(6.9,0,14.35)]:
		_garden(m,p,rng)
	for i in range(-5,6):
		_garden(m,Vector3(i*3.67+1.15,0,-15.52),rng)
		_garden(m,Vector3(i*3.86,0,20.55),rng)
	for p in [Vector3(-3.3,0,-9.41),Vector3(-3.33,0,-4.44),Vector3(-10,0,-3.92),Vector3(2.61,0,-9.6),Vector3(7.87,0,2.51),Vector3(-2.36,0,14.91),Vector3(5.44,0,14.8),Vector3(5.6,0,7.92),Vector3(-8.78,0,2.82)]:
		_lamp(m,p)
	for p in [Vector3(-6.5,0,2.61),Vector3(-6.5,0,-1.53),Vector3(5.2,0,-5),Vector3(-1.48,0,7.92)]:
		for i in 3:
			m.box(p+Vector3(0,0.43,i*0.17-0.17),Vector3(1.64,0.09,0.14),"d98547")
		for x in [-0.61,0.61]:
			m.box(p+Vector3(x,0.22,0),Vector3(0.12,0.44,0.43),IRON)
	m.build(self,"Barrio")
	for i in 6:
		_car(i)
	for i in 8:
		_walker(i)

func set_tier(index: int, tier: int, animate := false) -> void:
	if _tiers[index] == tier: return
	_tiers[index] = tier
	if shops.size() <= index:
		shops.resize(3)
	if shops[index]:
		shops[index].queue_free()
	shops[index] = Shops.build(self,index,PLOTS[index]+Vector3.UP*0.05,tier)
	if animate:
		shops[index].scale = Vector3.ONE*0.75
		create_tween().tween_property(shops[index],"scale",Vector3.ONE,0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _block(m: Model, p: Vector3, w: float, d: float) -> void:
	m.box(p-Vector3.UP*0.12,Vector3(w,0.22,d),"e5b993")
	m.box(p-Vector3.UP*0.034,Vector3(w-0.16,0.069,d-0.16),"f6dfc2")
	m.box(p,Vector3(w-2.72,0.01,d-2.64),LAWN)
	for i in int(w/1.5):
		for side in [-1,1]:
			m.box(p+Vector3(i*1.5-w/2+0.76,0.004,side*(d/2-0.75)),Vector3(1.45,0.012,1.14),"ffedd5")

func _house(m: Model, p: Vector3, i: int) -> void:
	var col: String = ["ee9968","ffcc68","8bc4dd","dca3cf","69c9bb"][posmod(i,5)]
	var h := 3.35+posmod(i,3)*1.41
	m.box(p+Vector3.UP*0.014,Vector3(4.29,0.06,4.1),"779f49")
	m.box(p+Vector3.UP*(h/2),Vector3(4.01,h,3.85),col)
	m.box(p+Vector3.UP*h,Vector3(4.27,0.38,4.14),WHITE)
	m.box(p+Vector3.UP*(h+0.23),Vector3(3.75,0.14,3.63),col)
	m.box(p+Vector3(0.87,h+0.55,-0.64),Vector3(1.24,0.65,1.23),"fff5db")
	for j in int(h/1.4):
		for x in [-1.25,0,1.25]:
			var off := p+Vector3(x,j*1.45+0.89,1.94)
			m.box(off,Vector3(0.85,1,0.09),WHITE)
			m.box(off+Vector3(0,0,0.06),Vector3(0.69,0.84,0.04),"507598")
			m.box(p+Vector3(2.04,j*1.45+0.89,x),Vector3(0.1,0.94,0.75),"507598")

func _garden(m: Model,p: Vector3,rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(1.66,2.84)
	m.tube(p,1.13,0.049,"6eaf48")
	m.tube(p+Vector3.UP*0.68,0.2,1.35,OAK,0.65)
	m.ball(p+Vector3.UP*h,Vector3(2.11,h*1.04,2.11),"3db368")
	m.ball(p+Vector3(-0.46,h+0.42,-0.18),Vector3(1.45,h*0.75,1.48),"83cf45")
	m.ball(p+Vector3(0.49,h-0.19,0.39),Vector3(1.53,h*0.67,1.43),"62c74d")
	for i in 5:
		var k := p+Vector3(cos(i*1.25),0.21,sin(i*1.25))*0.87
		m.ball(k,Vector3(0.74,0.69,0.72),"48ad4e")
		m.ball(k+Vector3(0.12,0.31,0.02),Vector3.ONE*0.21,["ff5780","ffed88",WHITE][i%3])

func _lamp(m: Model,p: Vector3) -> void:
	m.tube(p+Vector3.UP*1.02,0.083,2.04,IRON)
	m.tube(p+Vector3.UP*0.23,0.19,0.45,IRON,0.65)
	m.tube(p+Vector3.UP*2.21,0.21,0.5,"ffed8a",1.22)
	m.tube(p+Vector3.UP*2.51,0.34,0.25,IRON,0.1)

func _fountain(m: Model) -> void:
	var p := FOUNTAIN
	m.tube(p,2.01,0.19,"edb078",1,Vector3.ZERO,32)
	m.tube(p,1.76,0.62,WHITE,1,Vector3.ZERO,32)
	m.tube(p+Vector3.UP*0.34,1.61,0.15,"3eccec",1,Vector3.ZERO,32)
	m.ring(p+Vector3.UP*0.42,1.73,0.13,WHITE)
	m.tube(p+Vector3.UP*0.85,0.31,1.21,WHITE,0.57)
	m.tube(p+Vector3.UP*1.37,0.37,0.31,WHITE,2.42)
	m.tube(p+Vector3.UP*1.56,0.79,0.14,"46d4f3")
	var drops := Model.new()
	for i in 8:
		var dir := Vector3(cos(i*PI/4),0,sin(i*PI/4))
		for j in 7:
			var t := j/6.0
			drops.ball(dir*(0.67+0.63*t)+Vector3.UP*(1.61-1.12*t*t),Vector3(0.132,0.16+t*0.26,0.132),"a8fcff")
		drops.ball(dir*1.32+Vector3.UP*0.44,Vector3(0.4,0.21,0.4),WHITE)
	_jets.append(drops.build(self,"Cascada",p))
	var jet := Model.new()
	jet.tube(Vector3.UP*0.56,0.11,1.12,"7cefff",0.73)
	jet.ball(Vector3.UP*1.15,Vector3.ONE*0.29,"d5ffff")
	_jets.append(jet.build(self,"Surtidor",p+Vector3.UP*1.6))

func _car(i: int) -> void:
	var m := Model.new()
	var col: String = ["ff6354","ffd347","65dedd","f2699b","ff9c39","99aaff"][i]
	m.ball(Vector3(0,0.03,0),Vector3(1.41,0.025,2.18),"444d72")
	m.box(Vector3(0,0.41,0),Vector3(1.03,0.45,1.84),col)
	m.box(Vector3(0,0.79,-0.13),Vector3(0.94,0.41,1.14),IRON)
	m.box(Vector3(0,1,-0.14),Vector3(1,0.12,1.15),col)
	m.box(Vector3(0,0.75,-0.12),Vector3(1,0.41,0.095),col)
	for s in [-1,1]:
		m.box(Vector3(0.32*s,0.48,0.94),Vector3(0.24,0.13,0.06),WHITE)
		for z in [-0.56,0.56]:
			m.tube(Vector3(0.51*s,0.24,z),0.24,0.13,"34344a",1,Vector3(0,0,PI/2))
	_traffic.append(m.build(self,"Coche"))

func _walker(i: int) -> void:
	var root := Node3D.new()
	add_child(root)
	var m := Model.new()
	var skin: String = ["ffbf88","c77a59","995338"][i%3]
	var col: String = ["eb4b62","506ee1","ffb130","008c92"][i%4]
	m.ball(Vector3.UP*0.024,Vector3(0.69,0.019,0.57),"d3ac83")
	m.tube(Vector3.UP*0.44,0.23,0.4,col,0.85)
	m.ball(Vector3.UP*0.84,Vector3(0.59,0.61,0.59),skin)
	m.ball(Vector3(0,1,-0.054),Vector3(0.63,0.41,0.63),COCOA_HAIR)
	if i%2:
		m.tube(Vector3.UP*1.12,0.34,0.15,col,0.75)
		m.box(Vector3(0,1.08,0.31),Vector3(0.47,0.05,0.24),col)
	var limbs: Array[Node3D] = []
	for s in [-1,1]:
		m.ball(Vector3(s*0.12,0.85,0.26),Vector3(0.055,0.083,0.042),IRON)
		var leg := Model.new()
		leg.box(Vector3(0,-0.13,0),Vector3(0.15,0.24,0.15),IRON)
		leg.ball(Vector3(0,-0.25,0.043),Vector3(0.19,0.14,0.25),WHITE)
		limbs.append(leg.build(root,"Pie",Vector3(0.104*s,0.32,0)))
		var arm := Model.new()
		arm.ball(Vector3(0,-0.12,0),Vector3(0.14,0.34,0.15),skin)
		limbs.append(arm.build(root,"Brazo",Vector3(0.23*s,0.58,0)))
	var body := m.build(root,"Vecino")
	_walkers.append({"root":root,"limbs":limbs,"body":body})

const COCOA_HAIR := "5a3744"
# Recorridos cerrados por los cuatro lados de cada manzana. Carriles separados.
func _process(delta: float) -> void:
	_time += delta
	_jets[0].scale.y = 1+sin(_time*6)*0.035
	_jets[1].scale.y = 1+sin(_time*4)*0.17
	for i in _traffic.size():
		var car := _traffic[i]
		# Cruce alternado en intervalos de 6 segundos.
		var d := fposmod(_time*3.45+(i/2)*13.8+(i%2)*6.9,41.4)
		# Los coches giran en el cruce. Nunca continúan bajo el palacio.
		if i%2:
			car.rotation.y = PI/2
			car.position = Vector3(d-20.7,-0.12,4.54)
		elif d<19.7:
			car.rotation.y = 0
			car.position = Vector3(0.22,-0.13,d-14.88)
		elif d<21.8:
			var a := (d-19.7)*PI/4.2
			car.rotation.y = -a
			car.position = Vector3(-1.12+1.34*cos(a),-0.12,4.82+1.34*sin(a))
		else:
			car.rotation.y = -PI/2
			car.position = Vector3(-1.12-(d-21.8),-0.12,6.16)
	for i in _walkers.size():
		var w := _walkers[i]
		var root: Node3D = w.root
		var left := -11.77 if i<4 else 1.58
		var right := -2.66 if i<4 else 10.95
		var back := -10.71 if i<4 else -6.57
		var depth := 3.30-back
		var span := right-left
		var loop := 2*(span+depth)
		var t := fposmod(_time*1.14+(i%4)*loop/4,loop)
		var start := Vector3(left,0,back)
		var dir := Vector3.RIGHT
		if t>=2*span+depth:
			start = Vector3(left,0,3.30)
			t -= 2*span+depth
			dir = Vector3.FORWARD
		elif t>=span+depth:
			start = Vector3(right,0,3.30)
			t -= span+depth
			dir = Vector3.LEFT
		elif t>=span:
			start = Vector3(right,0,back)
			t -= span
			dir = Vector3.BACK
		root.position = start+dir*t
		root.rotation.y = lerp_angle(root.rotation.y,atan2(dir.x,dir.z),1-exp(-14*delta))
		var swing := sin(_time*9+i)
		w.body.position.y = absf(swing)*0.045
		for j in 4:
			w.limbs[j].rotation.x = swing*(0.58 if j==0 or j==3 else -0.58)
