extends "res://scripts/world/shop_art.gd"
## Fachadas interiores a escala de personaje. Cada crujía usa su propio lote de color.
const NAVY := "283051"
const TEAL := "126d85"
const GLASS := "7acde4"
const HONEY := "ffd773"
const BERRY := "d82759"
const FACE := Vector3(PI/2,0,0)


func build_bay(parent: Node3D, i: int, left: float, right: float, z: float) -> void:
	var m := Model.new()
	var width := right-left
	var center := Vector3((left+right)*0.5,0,z)
	if royal:
		_palace(m,i,width)
	elif ice:
		_icehouse(m,i,width)
	else:
		_bakery(m,i,width)
	m.build(parent,["Obrador","Producción","Acabado","Especialidades"][i],center)
	if royal or ice:
		return
	# Aspas de ventilación del horno y el molino.
	if i < 2:
		var blades := Model.new()
		for k in 6:
			var a := k*TAU/6.0
			blades.soft(Vector3(cos(a),sin(a),0)*0.231,Vector3(0.356,0.068,0.165),0.069,CREAM,Vector3(PI/2,0,a+0.41))
		blades.tube(Vector3(0,0,0.044),0.107,0.12,BRASS,1,FACE)
		var rotor := blades.build(parent,"Aspas",center+Vector3(0,2.975,0.756))
		rotor.create_tween().set_loops().tween_property(rotor,"rotation:z",TAU,8.5).from(0.0)


func _palace(m: Model, i: int, w: float) -> void:
	# Galería de arcos de chocolate, vidrieras de caramelo y cubierta de pizarra.
	var h := 3.38 if i in [0,3] else 3.09
	m.soft(Vector3(0,h*0.5,-0.12),Vector3(w,h,0.59),0.15,NAVY)
	for y in [0.18,0.88,h-0.14,h+0.18]:
		m.soft(Vector3(0,y,0),Vector3(w,0.142,0.72),0.06,BRASS)
	var dx := w*0.282
	for side in [-1,1]:
		_arched_glass(m,side*dx,1.85,0.18,0.595)
		var foot := Vector3(side*(w/2-0.287),0,0.17)
		_column(m,foot,h)
		var lid := foot+Vector3.UP*(h+0.28)
		m.tube(lid,0.48,0.32,trim,0.84)
		m.ball(lid+Vector3.UP*0.28,Vector3(0.78,0.86,0.78),accent)
		m.ball(lid+Vector3.UP*0.78,Vector3.ONE*0.229,BRASS)
	# Cúpula central y nervaduras de latón.
	var dome := Vector3(0,h+0.27,-0.16)
	m.tube(dome,1.48,0.23,BRASS,0.96,Vector3.ZERO,20)
	m.tube(dome+Vector3.UP*0.245,1.42,0.38,"42416c",0.9,Vector3.ZERO,20)
	m.tube(dome+Vector3.UP*0.657,1.28,0.45,NAVY,0.717,Vector3.ZERO,20)
	m.tube(dome+Vector3.UP*1.01,0.929,0.26,"49436e",0.426,Vector3.ZERO,20)
	for k in 10:
		var a := k*TAU/10.0
		var v := Vector3(sin(a),0,cos(a))
		m.box(dome+v*1.36+Vector3.UP*0.27,Vector3(0.052,0.41,0.068),BRASS,Vector3(-0.35,a,0))
		m.box(dome+v*1.11+Vector3.UP*0.654,Vector3(0.052,0.605,0.064),BRASS,Vector3(-0.69,a,0))
		m.box(dome+v*0.66+Vector3.UP*1.027,Vector3(0.057,0.617,0.064),BRASS,Vector3(-1.109,a,0))
	m.tube(dome+Vector3.UP*1.18,0.427,0.15,BRASS,0.76)
	m.ball(dome+Vector3.UP*1.48,Vector3(0.47,0.6,0.47),HONEY)
	m.soft(Vector3(0,1.85,0.245),Vector3(1.69,2.63,0.23),0.11,trim)
	m.soft(Vector3(0,1.87,0.32),Vector3(1.5,2.49,0.204),0.092,accent)
	for s in [-1,1]:
		m.box(Vector3(0.592*s,1.94,0.45),Vector3(0.043,2.15,0.034),HONEY)
	_crest(m,Vector3(0,2.52,0.47),i,0.86)
	# Banco de bombones bajo cada vidriera.
	for side in [-1,1]:
		var p := Vector3(side*dx,0,0.31)
		m.soft(p+Vector3.UP*0.562,Vector3(1.35,0.95,0.59),0.087,dark)
		m.soft(p+Vector3.UP*1.017,Vector3(1.41,0.128,0.65),0.086,BRASS)
		for k in 3:
			var box_pos := p+Vector3((k-1)*0.406,1.27,0.04)
			m.soft(box_pos,Vector3(0.354,0.376,0.38),0.048,[accent,"52283c","a44734"][k])
			m.box(box_pos,Vector3(0.076,0.388,0.389),HONEY)
			m.box(box_pos,Vector3(0.362,0.062,0.391),HONEY)


func _arched_glass(m: Model,x: float,y: float,z: float,r: float) -> void:
	var p := Vector3(x,y,z)
	for k in 3:
		var rad := r-0.087*k
		var col: String = [BRASS,INK,"47b8bc"][k]
		m.tube(p,rad,0.073,col,1,FACE,20)
		m.box(p-Vector3.UP*0.448,Vector3(rad*2,0.9,0.073),col)
		p.z += 0.052
	m.box(p,Vector3(0.052,1.24,0.084),HONEY)
	for q in [-1,1]:
		m.box(p+Vector3(0.17*q,0,0),Vector3(0.055,0.52,0.069),"acf3df",Vector3(0,0,q*0.73))
	m.box(p+Vector3(0,-0.24,0.01),Vector3(0.872,0.04,0.096),BRASS)


func _column(m: Model,p: Vector3,h: float) -> void:
	m.tube(p+Vector3.UP*h/2,0.191,h,CREAM,0.87)
	for y in [0.43,h-0.38]:
		m.tube(p+Vector3.UP*y,0.309,0.64,dark,0.96)
		for sign_side in [-1,1]:
			m.tube(p+Vector3.UP*(y+0.295*sign_side),0.329,0.139,BRASS,1)
	m.tube(p+Vector3.UP*(h*0.63),0.206,0.12,trim)


func _crest(m: Model,p: Vector3,i: int,s: float) -> void:
	m.tube(p,0.721*s,0.129,HONEY,1,FACE,20)
	m.tube(p+Vector3.BACK*0.054,0.64*s,0.148,dark,1,FACE,20)
	p.z += 0.17
	match i:
		0: # mazorca estriada
			for j in range(-2,3):
				m.ball(p+Vector3(j*0.108,0,0.06-0.024*abs(j))*s,Vector3(0.18,0.83-j*j*0.093,0.2)*s,[trim,BRASS,HONEY,BRASS,trim][j+2])
			for side in [-1,1]:
				m.ball(p+Vector3(0.144*side,0.355,0.1)*s,Vector3(0.342,0.164,0.095)*s,"6ad89a",Vector3(0,0,0.369*side))
		1:
			for k in 6:
				m.soft(p+Vector3((k%2-0.5)*0.33,(floorf(k/2.0)-1)*0.27,0)*s,Vector3(0.306,0.238,0.157)*s,0.059,BRASS)
		2:
			m.ball(p,Vector3(0.77,0.662,0.245)*s,trim)
			m.ball(p+Vector3(0,0.224,0.09)*s,Vector3(0.62,0.282,0.164)*s,HONEY)
			m.ball(p+Vector3(0,0.367,0.14)*s,Vector3.ONE*0.186,BERRY)
		_:
			m.soft(p+Vector3.DOWN*0.063,Vector3(0.785,0.59,0.157)*s,0.064,accent)
			m.box(p+Vector3.DOWN*0.057,Vector3(0.088,0.622,0.183)*s,HONEY)
			for q in [-1,1]:
				m.ring(p+Vector3(q*0.14,0.32,0)*s,0.134*s,0.048*s,BRASS,FACE,12)


func _bakery(m: Model,i: int,w: float) -> void:
	# Panadería de ladrillo con mirador central, cubierta de teja y ventilador.
	m.box(Vector3(0,1.37,-0.16),Vector3(w,2.74,0.49),"bc5b47")
	for y in range(1,6):
		for j in 6:
			var x := (j-2.5)*w/6
			m.box(Vector3(x,y*0.44,0.095),Vector3(w/6-0.027,0.417,0.049),["e28966","d97756","f09265"][(j+y)%3])
	m.soft(Vector3(0,0.621,0.22),Vector3(w-0.17,1.155,0.649),0.144,dark)
	for j in 6:
		var p := Vector3((j-2.5)*(w-0.26)/6,0.618,0.57)
		m.soft(p,Vector3((w-0.45)/6,0.85,0.106),0.043,"dd8851")
		m.box(p+Vector3(0,0.25,0.075),Vector3(0.324,0.071,0.088),HONEY)
	m.soft(Vector3(0,1.128,0.254),Vector3(w-0.08,0.143,0.82),0.087,CREAM)
	for side in [-1,1]:
		var x: float = side*(w/2-0.199)
		m.box(Vector3(x,1.45,0.135),Vector3(0.289,2.825,0.51),trim)
		m.box(Vector3(x,1.43,0.409),Vector3(0.154,2.81,0.058),HONEY)
		plant(m,Vector3(x*0.84,1.197,0.446),0.811)
	var width := w*0.607
	m.soft(Vector3(0,1.917,0.19),Vector3(width,1.54,0.204),0.082,CREAM)
	m.box(Vector3(0,1.937,0.272),Vector3(width-0.256,1.26,0.073),"653039" if i%2==0 else GLASS)
	if i%2==0:
		for k in 2:
			m.soft(Vector3(0,1.26+k*0.594,0.431),Vector3(width,0.114,0.453),0.055,BRASS)
			for j in 5:
				pastry(m,Vector3((j-2)*width*0.17,1.405+k*0.594,0.45),0.69,["ff699d","a74a42","ffcc54"][(j+k)%3])
	else:
		for k in [-1,0,1]:
			m.box(Vector3(k*width/4,1.914,0.323),Vector3(0.084,1.276,0.089),CREAM)
		m.box(Vector3(0,2.19,0.35),Vector3(width,0.095,0.069),CREAM)
	for k in 3:
		var p := Vector3(0,2.62+k*0.25,0.21-k*0.41)
		m.soft(p,Vector3(w,0.216,0.766),0.095,[BERRY,"f64261","ff7982"][k],Vector3(0.43,0,0))
	for j in 11:
		var color := CREAM if j%2 else accent
		var end := Vector3((j-5)*w/11,2.472,0.612)
		m.ball(end,Vector3(w/11,0.315,0.216),color)
		m.box(end+Vector3(0,0.105,-0.052),Vector3(w/11,0.09,0.212),color)
	if i<2:
		m.tube(Vector3(0,2.975,0.187),0.704,0.898,CREAM,1,FACE,18)
		m.tube(Vector3(0,2.975,0.66),0.594,0.084,BRASS,1,FACE,18)
		m.tube(Vector3(0,2.975,0.704),0.49,0.072,dark,1,FACE,18)
	else:
		for j in 3:
			m.ball(Vector3((j-1)*0.58,3.11,0),Vector3.ONE*(1.0-abs(j-1)*0.14),[CREAM,"fd6583",HONEY][j])
	var chimney := Vector3(-w*0.355,3.044,-0.683)
	m.tube(chimney,0.311,1.74,trim,0.95)
	for y in [0.3,0.69,0.881]:
		m.tube(chimney+Vector3.UP*y,0.377,0.122,CREAM if y<0.8 else BERRY)
	m.tube(chimney+Vector3.UP*0.946,0.227,0.032,INK)


func _icehouse(m: Model,i: int,w: float) -> void:
	# Barra de batidos retro. Tanques de sabores enmarcados por dos tubos curvos.
	var flavours := ["ff6694","b091fd","ffbd4f","6fe7be"]
	var fruit: String = flavours[i]
	m.soft(Vector3(0,1.48,-0.16),Vector3(w,2.96,0.453),0.219,TEAL)
	m.soft(Vector3(0,1.57,0.078),Vector3(w-0.23,2.43,0.129),0.063,"92e2ff")
	for j in 7:
		m.box(Vector3((j-3)*0.429,1.78,0.171),Vector3(0.051,2.06,0.091),CREAM)
	for side in [-1,1]:
		var p := Vector3((w*0.5-0.788)*side,0,0.107)
		var tint: String = fruit if side<0 else flavours[(i+1)%4]
		m.tube(p+Vector3.UP*1.56,0.466,2.712,tint)
		for y in [0.48,2.68]:
			m.tube(p+Vector3.UP*y,0.544,0.356,CREAM)
			m.tube(p+Vector3.UP*(y+0.12),0.555,0.105,accent)
		m.box(p+Vector3(0,1.54,0.47),Vector3(0.065,1.692,0.034),CREAM)
		for j in 5:
			m.box(p+Vector3(0.116,1.016+0.25*j,0.441),Vector3(0.208 if j%2 else 0.29,0.044,0.052),CREAM)
		m.tube(p+Vector3.UP*0.888,0.505,0.207,TEAL)
		m.tube(p+Vector3(0,0.876,0.554),0.112,0.323,BRASS,1,FACE)
		m.tube(p+Vector3(0,0.759,0.677),0.09,0.247,BRASS)
	m.soft(Vector3(0,0.337,0),Vector3(w,0.61,1.036),0.499,accent)
	m.soft(Vector3(0,0.637,0.17),Vector3(w,0.116,0.968),0.475,CREAM)
	for k in 3:
		m.soft(Vector3(0,2.855+k*0.161,0),Vector3(w-0.045,0.169,1.72-0.13*k),0.858,[fruit,CREAM,accent][k])
	var p := Vector3(0,1.764,0.234)
	m.tube(p,0.92,0.21,CREAM,1,FACE,20)
	m.tube(p+Vector3.BACK*0.125,0.793,0.118,TEAL,1,FACE,20)
	for j in 6:
		m.box(p+Vector3(0,0,0.208),Vector3(0.114,1.32,0.112),light,Vector3(0,0,j*PI/3))
		m.ball(p+Vector3(cos(j*PI/3)*0.608,sin(j*PI/3)*0.608,0.209),Vector3.ONE*0.216,CREAM)
	for j in 3:
		var t := Vector3((j-1)*0.766,3.313+(0.25 if j==1 else 0.0),-0.134)
		m.ball(t,Vector3.ONE*1.04,[fruit,CREAM,flavours[(i+1)%4]][j])
	m.ball(Vector3(0,4.095,-0.141),Vector3.ONE*0.415,BERRY)
	m.tube(Vector3(0.081,4.363,-0.128),0.039,0.344,"367959",1,Vector3(0,0,-0.434))


func gate(parent: Node3D,x: float) -> void:
	var m := Model.new()
	var z := -2.0 if royal else -3.5
	var left := -9.76 if royal else -7.08
	for ends in [[left,z-1.76],[z+1.76,0.63]]:
		var w: float = ends[1]-ends[0]
		var p := Vector3(0,0,(ends[1]+ends[0])*0.5)
		m.soft(p+Vector3.UP*1.048,Vector3(0.43,2.094,w),0.152,NAVY if royal else dark)
		for y in [0.28,1.12,2.13]:
			m.soft(p+Vector3.UP*y,Vector3(0.62,0.131,w),0.118,BRASS if royal else CREAM)
		var n := maxi(1,floori(w/0.679))
		for j in n:
			var a := p+Vector3(0.192,1.624,(j-(n-1)*0.5)*(w/n))
			m.soft(a,Vector3(0.204,0.762,0.556),0.072,accent if j%2 else light)
			m.box(a+Vector3(0.144,0,0),Vector3(0.068,0.316,0.316),HONEY if royal else CREAM,Vector3(PI/4,0,0))
	if royal:
		for side in [-1,1]:
			_column(m,Vector3(0,0,z+side*1.848),3.0)
		for k in 13:
			var angle := PI*(k+0.5)/13.0
			var p := Vector3(0,2.67+sin(angle)*0.97,z+1.877*cos(angle))
			m.box(p,Vector3(0.61,0.406,0.537),trim if k%2 else HONEY,Vector3(PI/2-angle,0,0))
		var crown := Vector3(0,3.769,z)
		m.tube(crown,0.774,0.545,BRASS,1.162)
		m.tube(crown+Vector3.UP*0.18,0.861,0.162,accent,1.055)
		for k in 7:
			var p := crown+Vector3(cos(k*TAU/7),0,sin(k*TAU/7))*0.763
			m.tube(p+Vector3.UP*0.432,0.286,0.572,BRASS,0.014)
			m.ball(p+Vector3.UP*0.691,Vector3.ONE*0.19,HONEY)
		m.ball(crown+Vector3(0.702,0.13,0.439),Vector3.ONE*0.422,"35eac8")
	m.build(parent,"Portal",Vector3(x,0,0))


func cafe(parent: Node3D,left: float,right: float,south: float) -> void:
	var m := Model.new()
	var z := (0.63+south)*0.5
	var depth := south-0.63
	m.soft(Vector3(left,0.708,z),Vector3(0.442,1.387,depth),0.16,NAVY if royal else dark)
	m.soft(Vector3(left,1.44,z),Vector3(0.68,0.134,depth),0.16,BRASS if royal else CREAM)
	for j in 6:
		var pos := Vector3(left,0,0.63+(j+0.5)*depth/6)
		m.soft(pos+Vector3(0.21,0.837,0),Vector3(0.11,0.885,depth/6-0.14),0.047,accent)
		if j%2==1:
			plant(m,pos+Vector3.UP*1.5,1.34)
	# Baliza en la esquina de la tienda, fuera de la cola.
	var corner := Vector3(right,0,south-0.671)
	m.tube(corner+Vector3.UP*0.503,0.415,0.98,dark)
	m.tube(corner+Vector3.UP*1.012,0.473,0.172,HONEY)
	m.tube(corner+Vector3.UP*1.63,0.09,1.272,trim)
	if ice:
		m.tube(corner+Vector3.UP*1.937,0.092,1.516,"e79743",7.25)
		m.ball(corner+Vector3.UP*2.777,Vector3.ONE*1.329,accent)
		m.ball(corner+Vector3.UP*3.51,Vector3.ONE*0.957,"ff8eaa")
		m.ball(corner+Vector3.UP*4.047,Vector3.ONE*0.342,BERRY)
	elif royal:
		_crest(m,corner+Vector3.UP*2.305,3,1.31)
	else:
		m.ring(corner+Vector3.UP*2.305,0.631,0.281,trim,Vector3(1,0.69,0))
		m.ring(corner+Vector3(0.081,2.396,0.109),0.63,0.266,accent,Vector3(1,0.69,0))
	if royal:
		var center := Vector3(0.511,0,1.356)
		for layer in 4:
			var inset := [0.0,0.075,0.179,0.265]
			var size := Vector3(1.875-inset[layer],0.003,6.172-inset[layer])
			m.soft(center+Vector3.UP*(0.113+layer*0.004),size,0.469,[dark,BRASS,accent,"ae244b"][layer])
		for j in range(-3,4):
			var pos := center+Vector3(0,0.131,j*0.728)
			m.box(pos,Vector3(0.363,0.005,0.363),"d4475a",Vector3(0,PI/4,0))
			m.box(pos+Vector3.UP*0.004,Vector3(0.149,0.005,0.149),HONEY,Vector3(0,PI/4,0))
	m.build(parent,"Café")


func loggia(parent: Node3D,x: float,south: float) -> void:
	var m := Model.new()
	for j in 3:
		var p := Vector3(x,0,0.68+(south-0.68)*j/2)
		if royal:
			_column(m,p,3.22)
		else:
			m.tube(p+Vector3.UP*1.57,0.117,3.13,accent)
			m.ball(p+Vector3.UP*3.229,Vector3.ONE*0.47,HONEY)
	var w := south-0.62
	var p := Vector3(x+0.233,3.119,0.62+w/2)
	m.soft(p,Vector3(1.496,0.245,w+0.624),0.452,NAVY if royal else dark)
	for j in 13:
		var col := (HONEY if royal else CREAM) if j%2==0 else accent
		var v := p+Vector3(0.249,0.18,(j-6)*(w+0.4)/13)
		m.box(v,Vector3(1.648,0.118,(w+0.414)/13),col,Vector3(0,0,-0.238))
		m.ball(v+Vector3(0.773,-0.283,0),Vector3(0.229,0.411,(w+0.412)/13),col)
		if j%3==0:
			m.tube(v+Vector3(0.664,-0.549,0),0.034,0.689,dark)
			m.tube(v+Vector3(0.664,-0.921,0),0.243,0.241,BRASS,0.318)
			m.ball(v+Vector3(0.664,-1.038,0),Vector3.ONE*0.241,"fff8bb")
	m.build(parent,"Galería")


func railing(m: Model,p: Vector3,size: Vector3) -> void:
	var axis := Vector3.RIGHT if size.x>size.z else Vector3.BACK
	var length := maxf(size.x,size.z)
	var n := ceili(length/2.52)
	var w := length/n
	var span := Vector3(size.x,0.247,size.z)
	m.soft(p+Vector3.UP*0.19,span,0.093,NAVY if royal else dark)
	span.y = 0.094
	m.soft(p+Vector3.UP*0.496,span,0.05,BRASS if royal else CREAM)
	for i in n+1:
		var base := p+axis*(i*w-length/2)
		m.soft(base+Vector3.UP*0.398,Vector3(0.429,0.692,0.429),0.087,NAVY if royal else accent)
		m.tube(base+Vector3.UP*0.759,0.247,0.106,BRASS if royal else CREAM)
		if i%2==0:
			m.ball(base+Vector3.UP*0.907,Vector3.ONE*0.268,"fff7b7")
		if i<n:
			for j in [0.25,0.5,0.75]:
				m.tube(base+axis*(w*j)+Vector3.UP*0.383,0.046,0.209,trim if royal else accent)


func garden(m: Model,left: float,right: float,back: float,front: float) -> void:
	# Jardín temporal en las parcelas disponibles para construir.
	var cx := (right+left)*0.5
	var cz := (front+back)*0.5
	var w := right-left
	var h := front-back
	m.soft(Vector3(cx,0.049,cz),Vector3(w-1.074,0.116,h-1.08),0.834,"88cc61" if not ice else "5fceaa")
	m.soft(Vector3(cx,0.109,cz),Vector3(w-1.348,0.038,h-1.349),0.754,"73bc56" if not ice else "62bc97")
	if back>0:
		for k in 7:
			var paving := Vector3(0.69,0.141,front-0.48-k*(h-1.03)/7)
			m.soft(paving,Vector3(1.631,0.066,0.531),0.19,CREAM if k%2 else table)
	var n := maxi(1,floori(w/3.9))
	for j in n:
		var x := left+(j+0.5)*w/n
		for k in 2:
			var p := Vector3(x+(k-0.5)*1.21,0.15,cz+(k-0.5)*(h-3.379))
			if (back<0 and p.x < left+4.66) or (back>0 and absf(p.x-0.69)<1.62):
				continue
			m.tube(p,0.899,0.106,"54a351")
			if not k and j%2==0:
				m.tube(p+Vector3.UP*0.769,0.159,1.51,"996142",0.73)
				m.ball(p+Vector3.UP*1.48,Vector3(1.74,1.691,1.68),"409668")
				m.ball(p+Vector3.UP*2.011,Vector3(1.451,1.36,1.44),"77ca58")
			for b in 5:
				var a := b*TAU/5
				var t := p+Vector3(sin(a)*0.616,0.218,cos(a)*0.516)
				m.ball(t,Vector3(0.791,0.734,0.704),"3b9b62" if b%2 else "58bc65")
				m.ball(t+Vector3.UP*0.372,Vector3.ONE*0.198,[CREAM,accent,HONEY][b%3])
