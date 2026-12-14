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
	if kind in ["plus","qr","camera","note","moon"]: return shortcut()
	if kind.begins_with("scene"): return scenery(int(kind.substr(5)))
	if kind=="pointer":
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(20,0),Vector2(8,12)]),Color.WHITE)
		return
	if kind in ["studio","plaza"]: return backdrop()
	if kind.begins_with("cat"): return category(int(kind.substr(3)))
	var w=size.x
	var h=size.y
	if kind=="sky":
		gradient("14244e" if dark else "0ca5ed","415984" if dark else "d5fcff")
		for i in 24:
			var x=fmod(i*173+31,w)
			var y=fmod(i*47+76,h*0.29)
			var r=3+i%5*3
			if i%2==0:
				draw_circle(Vector2(x,y),r,Color("ffffff13"),true,-1,true)
				draw_arc(Vector2(x,y),r,0,TAU,48,Color("ffffff46"),1.1,true)
				draw_arc(Vector2(x,y),r*0.79,3.54,4.52,10,Color("ffffffaa"),1.5,true)
			else: sparkle(x,y,3+i%6)
		if not dark:
			cloud(32,h*0.204,44)
			cloud(w-16,h*0.155,47)
			cloud(105,h*0.225,20)
		for layer in 2:
			for i in 16:
				var hh=(15+abs(sin(i*22.2+layer*11))*63)*(1.0-layer*0.35)
				var x=i*33-16+layer*13
				var y=h*0.315-hh
				box(x,y,31,hh+40,5,"ffffff32" if layer==0 else "ffffff5a")
				for k in 3:
					for j in int(hh/12): box(x+5+k*8,y+7+11*j,4,6,1,"ffffff61")
		oval(w/2,h*0.458,w*0.91,h*0.19,"325b81" if dark else "b9e8ff")
		oval(w/2,h*0.448,w*0.88,h*0.176,"2f547c" if dark else "ffffff")
		oval(w/2,h*0.456,w*0.85,h*0.177,"41668b" if dark else "d8f6ff")
		oval(w/2,h*0.462,w*0.842,h*0.178,"334965" if dark else "f5fcff")
		for i in 9:
			var a=Vector2(w/2,h*0.404)
			draw_line(a,a+Vector2.RIGHT.rotated(i*TAU/9)*Vector2(390,133),Color("72c1ee2e"),1.1,true)
		for i in range(1,5):
			draw_set_transform(Vector2(w/2,h*0.404),0,Vector2(1,0.353))
			draw_arc(Vector2.ZERO,74*i,0,TAU,120,Color("78c9ee52"),4 if i==3 else 2,true)
		draw_set_transform(Vector2.ZERO)
	elif kind=="brand":
		for x in [13,27]: oval(x,15,2.4,4.4,shade)
		draw_arc(Vector2(20,19),10,0.4,2.74,24,shade,2.7,true)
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

func backdrop():
	var w=size.x
	var h=size.y
	if kind=="studio":
		gradient("364977" if dark else "93f39c","101e35" if dark else "ffffff")
		if not dark:
			oval(w*0.9,h*0.39,w*1.1,h*0.28,"fffca768")
			oval(w*0.12,h*0.51,w*1.19,h*0.15,"82f7ed50")
			oval(w/2,h*0.855,w*1.78,h*0.31,"ffffff9b")
			oval(w/2,h*0.953,w*1.48,h*0.34,"ffffffe0")
	else:
		gradient("234662" if dark else "e5f6f7","112132" if dark else "f9f9f6")
		oval(w*0.17,h*0.29,w*0.86,h*0.37,"ffffff53" if not dark else "ffffff07")
		oval(w*0.98,h*0.27,w*0.64,h*0.29,"def1ff5b" if not dark else "ffffff07")
		for j in 35:
			var r=4+j*0.12
			var y=h*0.063+j*h*0.013
			for i in int(w/(r*2))+2:
				oval(w/2+(i-int(w/(r*4))+0.5*(j%2))*r*2.6,y,r,r*0.67,Color(0.35,0.55,0.53,0.12*sin(j*PI/35)))
		for i in 12:
			oval(fmod(46+i*103,w),fmod(37+i*63,h),24+i*2,22+i*2,"ffffff22")

func category(id):
	var c=shade
	match id:
		0:
			oval(20,19,12,15,c)
			oval(20,17,9,11,"a3ce47")
			for i in [16,24]: oval(i,17,1.8,2.4,c)
			draw_arc(Vector2(20,20),5,0.35,2.8,12,c,1.6,true)
		1:
			oval(20,19,13,14,c)
			oval(20,23,10,9,"a3ce47")
			line([Vector2(7,18),Vector2(22,9),Vector2(32,18)],c,3)
		2:
			for i in [-1,1]: line([Vector2(20+i*4,21),Vector2(20+i*14,16)],c,5)
		3:
			for i in [-1,1]:
				oval(20+i*8,20,7.3,5.5,c)
				oval(20+i*8,20,2.6,4.6,"84b82c")
		4: line([Vector2(21,8),Vector2(15,26),Vector2(24,29)],c,4)
		5:
			oval(20,20,12,7,c)
			line([Vector2(7,19),Vector2(33,19)],"8ac137",1.8)
		6:
			for i in [-1,1]: draw_arc(Vector2(20+i*8.5,18),6.5,0,TAU,32,c,2.6,true)
			line([Vector2(17,17),Vector2(23,17)],c,2)
			oval(20,30,7,2.6,c)
		7:
			oval(20,9,5,5,c)
			box(15,15,10,14,4,c)
			for i in [-1,1]:
				line([Vector2(20+i*5,18),Vector2(20+i*8,25)],c,3)
				line([Vector2(20+i*3,26),Vector2(20+i*3,34)],c,3)

func scenery(id):
	var w=size.x
	var h=size.y
	if id==5: return
	gradient(["2abeea","67dfff","f49999","b098f7","17134f"][id],["fff8dc","f0ffd0","fdd482","ffe7ff","6362e4"][id])
	if id in [0,1,2]:
		oval(w*0.8,74,38,38,"fff9b3")
		cloud(47,64,38)
		cloud(w*0.66,106,29)
	match id:
		0:
			box(0,h*0.46,w,h*0.55,0,"22c8db")
			for i in 12:
				var x=fmod(i*129,w)
				var y=h*0.48+(i%6)*12
				box(x,y,30,3,2,"ffffff87")
			oval(w*0.5,h,w*1.1,h*0.35,"fffef3")
			oval(w*0.5,h+9,w*1.12,h*0.35,"ffe2a6")
			for i in [1,2,3]:
				line([Vector2(30,306),Vector2(33,221),Vector2(62,157)],"ac7449",17)
				oval(62+cos(i*2)*42,144+sin(i*2)*20,61,23,"259c68")
		1:
			oval(w/2,h,w*1.42,h*0.61,"88db6a")
			for i in [24,108,308,397]:
				box(i-8,161,16,130,6,"966744")
				oval(i,151,53,64,"51b45d")
				oval(i-8,132,44,45,"8dd750")
			oval(w/2,h,w*1.2,h*0.34,"c7ed84")
			for i in 22: oval(fmod(i*117,w),303+sin(i)*43,4,3,"ffffdd")
		2:
			for i in 10:
				var y=95+sin(i*6.66)*75+65
				box(i*46,y,47,310,4,"756392" if i%2 else "63577e")
				for j in 15: box(i*46+6+(j%3)*13,y+11+int(j/3)*20,7,10,1,"fff1ac")
			box(0,304,w,110,1,"fff2da")
		3:
			for i in 25:
				var r=9+(i%6)*4
				oval(fmod(123*i,w),fmod(63*i,h),r,r,"ffffff3a")
			oval(w/2,h*1.1,w,h*0.42,"ffe3fb")
		4:
			for i in 35: sparkle(fmod(117*i,w),fmod(59*i,h),4+i%3)
			oval(324,88,41,41,"ef8d92")
			draw_arc(Vector2(324,88),53,0.2,2.9,48,Color("fbe5ae"),4,true)
			oval(w/2,h+30,w*0.8,h*0.36,"b9bdff")

func shortcut():
	var c=shade
	match kind:
		"plus":
			box(1,1,28,28,8,c)
			line([Vector2(7,15),Vector2(23,15)],"ffffff",4)
			line([Vector2(15,7),Vector2(15,23)],"ffffff",4)
		"qr":
			for p in [Vector2(1,1),Vector2(17,1),Vector2(1,17)]:
				box(p.x,p.y,12,12,2,c)
				box(p.x+3,p.y+3,6,6,1,"ffffff")
				box(p.x+4,p.y+4,4,4,1,c)
			for p in [Vector2(17,17),Vector2(25,17),Vector2(21,21),Vector2(17,25),Vector2(25,25)]: box(p.x,p.y,4,4,0,c)
		"camera":
			box(0,6,30,21,5,c)
			box(8,3,14,6,2,c)
			oval(15,16,8,8,"ffffff")
			oval(15,16,5.6,5.6,c)
		"note":
			line([Vector2(10,23),Vector2(10,6),Vector2(26,3),Vector2(26,20)],c,3.8)
			oval(6,24,6,5,c)
			oval(22,21,6,5,c)
		"moon":
			oval(15,15,14,14,c)
			oval(21,10,12,12,"f8fbff" if not dark else "182639")
