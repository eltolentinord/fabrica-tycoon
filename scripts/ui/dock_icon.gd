extends Control

var kind := 0
const INK := Color("552e40")
const HONEY := Color("ffb632")
const SNOW := Color("fff9e6")

func _tile(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_rect(Rect2(x-2,y-2,w+4,h+4),INK)
	draw_rect(Rect2(x,y,w,h),c)

func _dot(p:Vector2,r:float,c:Color) -> void:
	draw_circle(p,r+2.5,INK)
	draw_circle(p,r,c)

func _draw() -> void:
	draw_set_transform(size*0.5-Vector2(32,32))
	match kind:
		0:
			_tile(10,19,44,38,HONEY)
			_tile(18,34,13,21,Color("5085bd"))
			_tile(36,34,12,12,Color("6ecde9"))
			for i in 5:
				var c := Color("ff5276") if not i%2 else SNOW
				var x := 6+i*11
				_tile(x,10,9,14,c)
				_dot(Vector2(x+4.5,24),5,c)
				draw_rect(Rect2(x,17,9,8),c)
		1:
			_dot(Vector2(40,31),18,Color("be704d"))
			_tile(30,15,26,9,Color("57c9cd"))
			_dot(Vector2(23,34),19,Color("ffc292"))
			_tile(6,15,34,10,Color("ff6581"))
			_dot(Vector2(12,14),8,SNOW)
			_dot(Vector2(32,14),8,SNOW)
			_dot(Vector2(22,10),9,SNOW)
			for x in [15,31]: draw_circle(Vector2(x,34),2.8,INK)
			draw_arc(Vector2(23,38),5,0,PI,10,INK,2.7,true)
		2:
			for i in 2:
				var y := 42-21*i
				var pts := PackedVector2Array([Vector2(6,y),Vector2(32,y-16),Vector2(58,y),Vector2(58,y+13),Vector2(32,y-1),Vector2(6,y+13),Vector2(6,y)])
				draw_colored_polygon(pts,HONEY if i else Color("45d491"))
				draw_polyline(pts,INK,4,true)
				draw_polyline(PackedVector2Array([Vector2(11,y+2),Vector2(32,y-11),Vector2(52,y+2)]),SNOW,3,true)
		3:
			_dot(Vector2(32,32),25,Color("a97bed"))
			for x in [19,32,45]: draw_circle(Vector2(x,32),4,SNOW)
