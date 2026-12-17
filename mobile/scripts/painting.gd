extends Control
var kind=""
var shade=Color.WHITE
var dark=false
var primary=Color("e41c36")
var plain_stage=false
var stage_color=Color.TRANSPARENT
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

# Studio Rouge. Sizes are relative to the preview so this also fits
# landscape editing, small displays and the full-height phone layout.
func studio():
	var w=size.x
	var h=size.y
	if plain_stage:
		box(0,0,w,h,4,stage_color)
		return
	var hero=kind=="spotlight"
	var foot=60+(h-65)*0.94 if hero else h*0.945
	var cx=w*0.725 if hero else w/2
	var cy=(foot+60)/2 if hero else h*0.49
	var radius=minf(w*0.262,(foot-62)*0.432) if hero else minf(w*0.4,h*0.465)
	if not hero:
		box(0,0,w,h,20,stage_color if stage_color.a>0 else ("232d42" if dark else "e3ecf8"))
	var center=Vector2(cx,cy)
	var glow=Color("ffffff10" if hero or dark else "ffffff58")
	draw_circle(center,radius,glow,true,-1,true)
	draw_circle(center,radius*0.82,glow,true,-1,true)
	draw_arc(center,radius*1.08,0,TAU,104,Color("ffffff40" if hero or dark else "ffffffb8"),1.4,true)
	for side in [-1,1]:
		for i in 5:
			for j in 4:
				var pos=center+Vector2(side*(radius*0.85+j*9),radius*0.47+i*9.0)
				if pos.x>8 and pos.x<w-8 and pos.y<foot-6:
					draw_circle(pos,1.45,Color("ffffff34" if hero or dark else "ffffffca"),true,-1,true)
	if hero:
		sparkle(cx-radius*0.83,cy-radius*0.63,8)
		sparkle(cx+radius*0.87,cy-radius*0.46,6)
		sparkle(cx+radius*0.72,cy-radius*0.67,3)
		var base=radius*0.77
		oval(cx,foot+7,base+4,base*0.14,Color(primary.darkened(.4),.4))
		oval(cx,foot+4,base,base*0.14,primary.lightened(.61))
		oval(cx,foot,base,base*0.14,primary.lightened(.96))
		oval(cx,foot,base*0.88,base*0.109,primary.lightened(.85))
		oval(cx,foot,base*0.51,base*0.077,Color(primary.darkened(.33),.21))

static var portrait_light

func _draw():
	if kind in ["spotlight","portrait_stage"]:
		studio()
		return
	if kind=="portrait_light":
		if not portrait_light:
			var g=Gradient.new()
			g.colors=PackedColorArray([Color("bdd9ff4f"),Color("bdd9ff00")])
			portrait_light=GradientTexture2D.new()
			portrait_light.gradient=g
			portrait_light.fill=GradientTexture2D.FILL_RADIAL
			portrait_light.fill_from=Vector2(0.5,0.5)
			portrait_light.fill_to=Vector2(0.5,1.0)
			portrait_light.width=128
			portrait_light.height=128
		draw_texture_rect(portrait_light,Rect2(Vector2.ZERO,size),false)
		return
	if kind=="hanger":
		draw_arc(Vector2(17,10),4,PI,TAU+1.4,18,shade,2.7,true)
		line([Vector2(18,14),Vector2(18,17),Vector2(3,26),Vector2(3,28),Vector2(33,28),Vector2(33,26),Vector2(18,17)],shade,2.7)
		return
	if kind=="pedestal":
		oval(size.x/2,24,size.x*0.47,11,"3288ae30")
		oval(size.x/2,19,size.x*0.44,12,"9ddbdd" if not dark else "527d99")
		oval(size.x/2,16,size.x*0.44,12,"ffffff" if not dark else "7fa9bd")
		oval(size.x/2,15,size.x*0.41,10,"d5f8f6" if not dark else "507389")
		oval(size.x/2,15,size.x*0.22,5,"16648235")
		return
	if kind=="pointer":
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(20,0),Vector2(8,12)]),Color.WHITE)
		return
	if kind in ["studio","plaza"]: return backdrop()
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
	elif kind=="dots":
		gradient("223656" if dark else "c3effe","17263d" if dark else "f0fbff")
		for i in int(w/16)+1:
			for j in int(h/16)+1: draw_circle(Vector2(i*16,j*16),1.3,Color("ffffff65"))
	elif kind=="contact":
		for i in range(10): oval(w*.5,h*.5,w*(.5-i*.036),h*(.5-i*.039),"0000000b" if dark else "13161d06")
	elif kind=="shadow":
		for i in range(7): oval(w*0.5,h*0.5,w*(0.5-i*0.042),h*(0.5-i*0.04),"2886ad0c")
	elif kind=="star":
		var a=PackedVector2Array()
		for i in 10: a.append(size/2+Vector2.UP.rotated(i*PI/5)*w*(0.255 if i%2 else 0.49))
		draw_colored_polygon(a,shade)
	elif kind=="back":
		line([Vector2(24,8),Vector2(12,19),Vector2(24,30)],shade,4)

func backdrop():
	var w=size.x
	var h=size.y
	if kind=="studio":
		gradient("364977" if dark else "93ede2","101e35" if dark else "ffffff")
		if not dark:
			oval(w*0.9,h*0.39,w*1.1,h*0.28,"ecffbf7a")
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
