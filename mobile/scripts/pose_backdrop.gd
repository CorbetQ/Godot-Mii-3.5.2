extends Control
var dark=false
var zoom=false
func _draw():
	var top=Color("2d3344" if dark else "ebf4ff")
	var bottom=Color("222836" if dark else "f9f8ff")
	for i in 56:
		draw_rect(Rect2(0,size.y*i/56,size.x,size.y/56+1),top.lerp(bottom,i/55.0))
	var ink=Color("aec9e51f" if dark else "6a83ad21")
	for i in range(-14,15):
		for j in range(1,ceili(size.y/20.0)):
			draw_circle(Vector2(size.x/2+i*20,20*j),1.2,ink)
	if not zoom:
		draw_set_transform(Vector2(size.x/2,size.y*0.86),0,Vector2(1,0.19))
		var r=minf(size.y*0.34,size.x*0.33)
		draw_circle(Vector2.ZERO,r,Color("ffffff0b" if dark else "ffffffbb"))
		draw_arc(Vector2.ZERO,r,0,TAU,92,ink,3.0,true)
		for j in 17: draw_circle(Vector2.ZERO,r*(0.39-j*0.018),Color("27345408" if not dark else "090a170b"))
