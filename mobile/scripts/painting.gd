extends Control
var kind=""
var shade=Color.WHITE
var dark=false
var t=0.0
var tex
func _init(type="",c=Color.WHITE):
	kind=type
	shade=Color(c)
	mouse_filter=MOUSE_FILTER_IGNORE

func oval(x,y,w,h,c):
	draw_set_transform(Vector2(x,y),0,Vector2(w,h)/32.0)
	draw_circle(Vector2.ZERO,32,Color(c),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func line(points,c,r):
	var p=PackedVector2Array(points)
	draw_polyline(p,Color(c),r,true)
	for q in p: draw_circle(q,r*0.49,Color(c),true,-1,true)

func box(x,y,w,h,r,c):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(c)
	s.set_corner_radius_all(r)
	draw_style_box(s,Rect2(x,y,w,h))

func gradient(top,bottom):
	var g=Gradient.new()
	g.colors=PackedColorArray([Color(top),Color(bottom)])
	tex=GradientTexture2D.new()
	tex.gradient=g
	tex.fill_to=Vector2(0,1)
	tex.width=16
	tex.height=256
	draw_texture_rect(tex,Rect2(Vector2.ZERO,size),false)

func sparkle(x,y,r):
	var a=PackedVector2Array()
	for i in 8: a.append(Vector2(x,y)+Vector2.RIGHT.rotated(i*PI/4)*r*(0.29 if i%2 else 1.0))
	draw_colored_polygon(a,Color.WHITE)

func cloud(x,y,r):
	for q in [Vector2(-0.74,0),Vector2(-0.1,-0.25),Vector2(0.55,-0.05),Vector2(0.94,0.12)]:
		oval(x+q.x*r,y+q.y*r,r*0.74,r*0.49,"ffffffd8")

func _draw():
	var w=size.x
	var h=size.y
	if kind=="sky":
		gradient("193454" if dark else "58c9fd","354369" if dark else "c3f6ff")
		for i in 16:
			var x=fmod(i*173+31,w)
			var y=fmod(i*47+76,h*0.61)
			var r=4+i%5*4
			draw_circle(Vector2(x,y),r,Color("ffffff19"),true,-1,true)
			draw_arc(Vector2(x,y),r,0,TAU,48,Color("ffffff50"),1.1,true)
			draw_arc(Vector2(x,y),r*0.79,3.54,4.52,10,Color("ffffffbd"),2,true)
		if not dark:
			cloud(15,h*0.27,65)
			cloud(w-16,h*0.23,54)
			cloud(116,h*0.29,32)
		for p in [Vector2(64,131),Vector2(354,157),Vector2(291,98),Vector2(103,206),Vector2(404,99)]: sparkle(p.x,p.y,6)
		oval(w/2,h*0.68,w*1.04,h*0.38,"41668b" if dark else "ffffff")
		oval(w/2,h*0.68,w*1.02,h*0.376,"36567d" if dark else "d3f6ff")
		oval(w/2,h*0.67,w*0.88,h*0.35,"334965" if dark else "f4fdff")
		for i in range(1,5):
			draw_set_transform(Vector2(w/2,h*0.411),0,Vector2(1,0.26))
			draw_arc(Vector2.ZERO,64*i,0,TAU,120,Color("a4ddf955"),4,true)
		draw_set_transform(Vector2.ZERO)
	elif kind=="dots":
		gradient("223656" if dark else "c3effe","17263d" if dark else "f0fbff")
		for i in int(w/16)+1:
			for j in int(h/16)+1: draw_circle(Vector2(i*16,j*16),1.3,Color("ffffff65"))
	elif kind=="shadow":
		for i in range(7): oval(w*0.5,h*0.5,w*(0.5-i*0.042),h*(0.5-i*0.04),"2886ad0c")
	elif kind=="star":
		var a=PackedVector2Array()
		for i in 10: a.append(size/2+Vector2.UP.rotated(i*PI/5)*w*(0.255 if i%2 else 0.49))
		draw_colored_polygon(a,shade)
	elif kind=="back":
		line([Vector2(24,8),Vector2(12,19),Vector2(24,30)],shade,4)
	else: icon()

func icon():
	var c=shade
	var b=c.darkened(0.24)
	var l=c.lightened(0.38)
	var white=Color.WHITE
	match kind:
		"Atelier":
			oval(36,38,28,28,b)
			oval(36,35,28,28,c)
			oval(36,25,24,17,l)
			for i in [26,46]: oval(i,32,3.4,6,b)
			draw_arc(Vector2(36,37),12,0.32,2.82,24,b,3.5,true)
			line([Vector2(48,57),Vector2(69,36)],white,14)
			line([Vector2(48,57),Vector2(69,36)],"ff9c34",9)
			line([Vector2(67,38),Vector2(70,35)],"fb635a",9)
			line([Vector2(45,60),Vector2(48,57)],"644843",5)
		"Bibliothèque":
			box(5,15,37,32,7,b)
			box(5,22,62,38,7,b)
			box(12,13,48,37,6,"e3f7ff")
			box(15,9,42,36,5,white)
			for i in [29,43]: oval(i,21,2.5,4,c)
			draw_arc(Vector2(36,23),7,0.4,2.7,20,c,2,true)
			box(4,34,64,28,7,c)
			box(6,35,60,8,4,l)
			box(26,45,20,5,2,white)
		"Partage":
			for p in [Vector2(53,15),Vector2(53,56)]:
				line([Vector2(17,36),p],b,9)
				line([Vector2(17,34),p-Vector2(0,2)],c,8)
			for p in [Vector2(17,35),Vector2(53,14),Vector2(53,56)]:
				oval(p.x,p.y+2,12,12,b)
				oval(p.x,p.y,12,12,c)
				oval(p.x-2,p.y-4,7,5,l)
		"Studio photo":
			box(20,9,30,18,6,b)
			box(4,18,64,43,10,b)
			box(4,16,64,41,10,c)
			box(6,17,60,13,6,l)
			oval(36,37,17,17,white)
			oval(36,37,13,13,"344879")
			oval(36,37,9,9,"389fe1")
			oval(33,33,4,4,white)
			oval(58,24,3,3,white)
		"Arcade":
			for i in [-1,1]:
				line([Vector2(36+15*i,30),Vector2(36+23*i,49)],b,25)
				line([Vector2(36+15*i,26),Vector2(36+23*i,45)],c,25)
			box(11,14,50,33,13,c)
			box(14,15,44,7,4,l)
			line([Vector2(13,31),Vector2(29,31)],white,5)
			line([Vector2(21,23),Vector2(21,39)],white,5)
			oval(47,34,4,4,"ffe35a")
			oval(55,26,4,4,white)
		"Réglages":
			for i in 8:
				var p=Vector2.RIGHT.rotated(i*PI/4)
				line([Vector2(36,36)+p*16,Vector2(36,36)+p*26],c,12)
			oval(36,36,25,25,c)
			oval(36,36,16,16,b)
			oval(36,36,12,12,white)
			oval(36,36,7,7,l)
