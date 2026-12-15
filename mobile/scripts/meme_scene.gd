extends Control
# Original static tableaux. Every actor uses a copy of a Plaza model.
const TITLES=[
	"Wide Putin","Nice","Frappe-moi, je t’empoisonne","Distracted Boyfriend",
	"Drake Hotline Bling","This Is Fine","Woman Yelling at a Cat","Mind Blown",
	"Doge","Stonks","Change My Mind","Two Buttons",
	"Side-Eyeing Chloe","Hide the Pain Harold","Disaster Girl","Salt Bae",
	"Success Kid","Coffin Dance","Pablo Escobar Waiting","Confused Math Lady",
	"Le double qui pointe du doigt","Pop Cat","Keyboard Cat","Is This a Pigeon?",
	"They Don’t Know","Always Has Been","Flex Tape","Here We Go Again",
	"The Dress","C’est pas faux","Le plan en quatre étapes","Roll Safe",
	"T’es pas net, Baptiste","Allô quoi","Les calculs sont pas bons, Kevin","La marmotte qui crie",
	"Ice Bucket Challenge","Sad Keanu","Bongo Cat","Rickroll"
]
const Cast=preload("res://scripts/meme_cast.gd")
const SETS=[preload("res://art/meme_a.png"),preload("res://art/meme_b.png")]
# Bounds measured on the two environment sheets. Inset each tile by two texels.
const X=[0,350,701,1051,1402]
const Y=[[0,229,445,657,889,1122],[0,224,447,672,897,1122]]
const FONT=preload("res://art/Bold.ttf")
var id:int
var foreground=false

static func place_scene(ui,parent,idx,rect):
	var k=minf(rect.size.x/400.0,rect.size.y/252.0)
	var holder=ui.place(parent,Control.new(),rect.get_center().x-200*k,rect.get_center().y-126*k,400,252)
	holder.mouse_filter=MOUSE_FILTER_IGNORE
	holder.scale=Vector2.ONE*k
	holder.clip_contents=true
	var bg=new()
	bg.id=idx
	ui.place(holder,bg,0,0,400,252)
	bg.mouse_filter=MOUSE_FILTER_IGNORE
	var stage=ui.stage(holder,0,0,400,252)
	bg.actors(stage)
	var top=new()
	top.id=idx
	top.foreground=true
	top.mouse_filter=MOUSE_FILTER_IGNORE
	ui.place(holder,top,0,0,400,252)
	return holder

# One cast layout per painting. Each entry is [centre, baseline, height, yaw].
const LAYOUT=[
	[[200,231,195,0]],
	[[162,332,305,0]],
	[[87,252,205,0.3],[305,251,219,-0.35]],
	[[204,245,210,-0.42],[321,242,196,-0.4],[68,335,295,0.4]],
	[[92,181,173,-0.6],[92,312,177,0.48]],
	[[169,270,217,0]],
	[[84,290,245,0.52],[162,260,195,0.43]],
	[[200,293,223,0]],
	[[337,256,158,-0.5]],
	[[99,296,256,0.26]],
	[[97,240,219,0.34]],
	[[299,318,283,-0.4]],
	[[207,432,412,-0.34]],
	[[129,322,290,0.28]],
	[[96,358,309,0.35]],
	[[152,267,230,-0.1]],
	[[200,336,313,0]],
	[[55,240,140,0],[150,236,136,0],[248,237,136,0],[346,240,140,0]],
	[[213,219,174,0.27]],
	[[208,395,365,-0.2]],
	[[94,237,194,0.42],[305,237,194,-0.42]],
	[[58,247,153,0.65]],
	[[343,234,168,-0.55]],
	[[108,297,251,0.61]],
	[[238,216,135,-0.4],[325,216,129,0.5],[77,260,188,0]],
	[[170,306,191,-0.55],[312,273,218,-0.6]],
	[[102,259,209,0.25]],
	[[200,313,247,2.65]],
	[[60,258,160,0.3],[341,259,155,-0.44]],
	[[192,278,215,0]],
	[[65,257,159,0.42]],
	[[185,370,350,-0.1]],
	[[90,263,186,0.42]],
	[[190,360,340,0.08]],
	[[295,300,258,-0.25]],
	[[55,244,167,0.3]],
	[[199,258,191,0]],
	[[170,245,186,-0.1]],
	[[342,250,169,-0.45]],
	[[203,275,236,-0.18]],
]

func actors(v):
	var cast=LAYOUT[id]
	for i in cast.size():
		var a=cast[i]
		var d=Cast.create(id)
		if i>0 and id not in [4,17,20]: d=Cast.supporting(id,i)
		if id==4 and i==0:
			d.eye=60
			d.mouth=23
			d.mood=0
			d.pose=3
		var person=v.put(d,a[0],a[1],a[2],a[3])
		if id==0: person.scale.x*=2.32
		if id==20 and i==1:
			person.arms[0].rotation_degrees.z=-96
			person.arms[1].rotation_degrees.z=15
		if id==3: person.head.rotation.y=-0.42 if i==0 else -0.12
		if id==15: bend(person,d,Vector3(0.82,1.56,0.17))
		if id==31: bend(person,d,Vector3(0.55,1.63,0.43))
		if id==26: bend(person,d,Vector3(1.0,1.22,0.33))

# These three tableaux need a bent elbow for the salt, patch and temple gestures.
# Anchor the forearm to the actual 3D sleeve so it stays attached at each scale.
func bend(person,d,wrist):
	var arm=person.arms[1]
	arm.rotation_degrees=Vector3(0,0,111 if id!=26 else 93)
	var palm=person.palms[1]
	var elbow=person.shoulders.transform*arm.transform*palm.position
	var direction=wrist-elbow
	var skin=Cast.D.color(d,"skin",Cast.D.SKIN)
	var bone=person.ball(person,(elbow+wrist)*0.5,Vector3(0.078,direction.length()*0.5+0.04,0.078),skin,0.0,person.Palette.Finish.SKIN)
	bone.quaternion=Quaternion(Vector3.UP,direction.normalized())
	person.ball(person,wrist,Vector3(0.096,0.093,0.096),skin,0.0,person.Palette.Finish.SKIN)

func box(x,y,w,h,c,r=0):
	if r==0: draw_rect(Rect2(x,y,w,h),Color(c))
	else:
		var style=StyleBoxFlat.new()
		style.bg_color=Color(c)
		style.set_corner_radius_all(r)
		draw_style_box(style,Rect2(x,y,w,h))

func dot(x,y,r,c):
	draw_circle(Vector2(x,y),r,Color(c),true,-1,true)

func line(x,y,a,b,c,r=3):
	draw_line(Vector2(x,y),Vector2(a,b),Color(c),r,true)

func poly(pts,c):
	var arr=PackedVector2Array()
	for i in range(0,pts.size(),2): arr.append(Vector2(pts[i],pts[i+1]))
	draw_colored_polygon(arr,Color(c))

func text(s,x,y,fs,col="ffffff"):
	if col=="ffffff" or id in [1,3,8,23,27,28,33,39]:
		var edge="1c132dbe" if Color(col).get_luminance()>0.44 else "fffffff0"
		draw_string_outline(FONT,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,Color(edge))
	draw_string(FONT,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(col))

func _draw():
	if foreground:
		front()
		return
	var sheet=int(id/20)
	var row=int((id%20)/4)
	var col=id%4
	var src=Rect2(Vector2(X[col],Y[sheet][row]),Vector2(X[col+1]-X[col],Y[sheet][row+1]-Y[sheet][row]))
	draw_texture_rect_region(SETS[sheet],Rect2(0,0,400,252),src.grow(-2))
	box(0,0,400,252,"19173d26")
	match id:
		4: box(0,126,400,126,"ffd03666")
		6: box(203,0,197,252,"ffeeef44")
		18,37:
			for i in 3: box(52,119+i*24,292,20,"8a573e",4)
			for x in [72,310]: box(x,174,12,50,"4a4650")
		11:
			box(18,16,185,158,"455766",14)
			box(28,26,165,138,"bac8d1",10)
			for i in 2:
				dot(70+78*i,107,35,"383444")
				dot(70+78*i,98,31,"f53343")
				dot(59+78*i,89,9,"ff9586")
		25:
			for p in [[170,165,57],[312,114,65]]: dot(p[0],p[1],p[2],"ffffff95")
		26:
			box(208,33,179,174,"363e54",9)
			box(216,42,162,154,"299be1",6)
			dot(247,92,30,"202d43")
			for i in 7: line(250,91,157+i*6,186+i*8,"94f7ff",5)
		30:
			box(131,12,247,216,"364761",12)
			box(139,20,231,200,"ffffff",5)
			line(254,21,254,219,"354356",3)
			line(139,118,368,118,"354356",3)
		32:
			box(203,200,176,10,"31183266",5)
			for i in 4: dot(281+i*12,154,42-i*4,"ff5f21")
			poly([246,167,294,57,347,173],"ff8d22")
			poly([273,173,314,117,322,173],"ffdf7b")
func mug(x,y,c):
	dot(x+37,y+12,14,c)
	dot(x+37,y+12,8,"70492f")
	box(x,y,37,31,c,7)
	box(x+3,y,31,5,"563736",3)

func animal(x,y,r,fur,open=false):
	for i in [-1,1]:
		poly([x+i*0.9*r,y,x+i*0.82*r,y-r*1.23,x+i*0.1*r,y-0.8*r],fur)
		poly([x+i*0.76*r,y-0.56*r,x+i*0.77*r,y-r,x+i*0.4*r,y-0.65*r],"eb927b")
	dot(x,y,r,fur)
	for i in [-1,1]:
		dot(x+i*0.42*r,y-0.22*r,0.12*r,"262335")
		dot(x+i*0.42*r-2,y-0.25*r,0.04*r,"ffffff")
		for n in 2: line(x+i*r*0.57,y+r*0.16+n*7,x+i*r*1.17,y+r*0.10+n*12,"73594b",2)
	dot(x,y+0.06*r,0.10*r,"61413d")
	if open:
		dot(x,y+0.5*r,0.42*r,"442632")
		dot(x,y+0.7*r,0.20*r,"ff8394")
	else:
		for i in [-1,1]: line(x,y+0.11*r,x+i*0.16*r,y+0.21*r,"5c413a",3)

func front():
	match id:
		0: box(0,0,400,9,"21212b"); box(0,243,400,9,"21212b")
		1:
			text("69",276,102,71,"ffe97a")
			dot(309,177,27,"f9b37c")
			dot(316,169,18,"267ccf")
			for i in 3: line(295+i*16,166,290+i*17,129+i*4,"ffc596",11)
		2:
			box(155,158,64,84,"a2ff84",12); box(172,131,30,31,"e1ffbf",4)
			box(170,125,34,11,"693c33",3); box(164,176,46,46,"251c36",10)
			text("!",181,212,37,"beff62"); text("?!",178,76,45)
		3: text("?!",334,45,34,"bb0a34")
		4:
			box(0,124,400,4,"ffffff")
			line(251,31,320,93,"c51834",17); line(320,31,251,93,"c51834",17)
			line(240,185,272,215,"19884a",17); line(263,215,334,152,"19884a",17)
		5,10,13,15:
			box(0,194,400,58,"975333")
			for j in 4: box(0,206+j*14,400,2,"733c2c")
			box(0,194,400,7,"ecac7a")
			if id==5: mug(218,173,"fff0be")
			if id==10:
				box(155,115,223,105,"fffef2",4)
				text("PROUVEZ-MOI",171,154,24,"392f34")
				text("LE CONTRAIRE",169,190,24,"392f34")
				mug(49,171,"f4f4f4")
			if id==13:
				mug(60,191,"ffffff")
				box(211,111,169,105,"adb9c4",10); dot(294,163,14,"f9fafc")
			if id==15:
				box(215,204,143,23,"f9f0e5",11); box(225,193,118,25,"bc583f",12)
				for i in 26: dot(222+(i*19)%37,138+i*2.15,1.8,"ffffff")
		6:
			animal(304,142,65,"fffdf9")
			box(203,189,197,63,"847357")
			box(218,189,159,38,"fafafa",18)
			for i in 9: dot(241+i*13,208+i%3*3,9,"8dbc3c")
			box(199,0,5,252,"ffffff")
		7:
			for i in 17:
				var a=i*PI/16
				line(200+79*cos(a),114-79*sin(a),200+133*cos(a),114-133*sin(a),"ffbf60",5)
			for i in 7: dot(134+i*22,33+i%3*6,19,"ffcae5")
		8:
			for sign in [-1,1]:
				poly([205+sign*74,103,205+sign*70,33,205+sign*24,82],"cf772b")
				poly([205+sign*67,94,205+sign*65,51,205+sign*32,84],"ffdbac")
			dot(205,138,84,"eea844")
			dot(205,171,56,"ffebc4")
			for sign in [-1,1]:
				dot(205+sign*39,120,14,"fff5df")
				dot(199+sign*39,120,11,"362227")
				dot(196+sign*39,116,3,"ffffff")
				dot(205+sign*18,158,25,"fff5d5")
				line(205,161,205+sign*16,174,"733f2b",4)
			dot(205,152,13,"392931")
			text("wow",16,75,31,"b123b3"); text("such",310,58,26,"116dfb"); text("very",29,212,24,"197c49")
		9:
			for a in [[153,173,217,101],[212,101,267,130],[262,131,351,53]]: line(a[0],a[1],a[2],a[3],"ffab20",14)
			poly([314,39,376,29,364,91],"ffab20")
		11:
			text("A",61,64,27,"202638"); text("B",140,64,27,"202638")
			poly([346,68,335,95,358,96],"71cfff"); dot(347,96,12,"71cfff")
		12: text("…",35,104,53)
		14: line(232,220,410,171,"ffd634",12)
		16:
			line(99,207,146,238,"46a99c",42)
			dot(99,191,37,"ffc28c")
			for i in 4: box(69+i*15,156,15,34,"ffdbac",7)
			box(67,216,54,45,"46a99c",10)
		17:
			poly([13,58,44,12,353,12,387,58,365,91,34,91],"533323")
			box(22,54,358,7,"ffd274"); box(194,19,9,65,"ffd274"); box(172,36,55,9,"ffd274")
			for x in [55,150,248,346]: box(x-36,128,72,17,"1c2030",7)
		18: draw_arc(Vector2(343,51),31,0,TAU,40,Color.WHITE,4); line(343,51,343,29,"ffffff"); line(343,51,364,51,"ffffff")
		19:
			text("√(x + y)",12,80,34); text("πr²",306,71,34); text("x = ?",273,202,38)
			for a in [[32,200,119,200],[119,200,32,119],[32,119,32,200]]: line(a[0],a[1],a[2],a[3],"ffffff",2)
		20: text("?!",179,77,39)
		21: animal(200,138,103,"fff5eb",true)
		22,38:
			animal(200,109,77,"fff8e6")
			if id==22:
				box(50,159,300,88,"283141",10)
				for i in 14:
					box(60+20*i,167,18,72,"ffffff",2)
					if i%7 not in [2,6]: box(72+20*i,167,11,36,"292336")
			else:
				for x in [113,287]:
					box(x-53,174,106,82,"b66341",10); box(x-55,157,110,45,"fff3cc",20)
			for x in [124,276]: dot(x,152 if x==124 else 187,24,"fff6ef")
		23:
			for s in [-1,1]:
				dot(293+28*s,80,29,"ff9b24"); dot(293+20*s,116,20,"ffbd46")
			line(293,80,293,124,"513832",7); text("?",194,63,41,"343053")
		24: mug(93,173,"e94651"); text("…",33,60,31)
		25: text("?",92,156,40); text("!",239,68,36)
		26: poly([180,115,234,80,265,131,208,169],"1c1e26")
		27: text("GROVE ST.",22,45,19,"243d28")
		28:
			poly([167,20,233,20,221,110,272,230,128,230,176,110],"5065df")
			for i in 6: box(171-i*6,43+i*31,58+i*12,13,"302c3f",5)
			text("?",97,90,35); text("?",279,84,38)
		29:
			box(29,12,102,68,"f4dfb1",20); text("Quoi ?",44,52,24,"392b21")
			box(279,37,62,81,"888395",12); box(282,51,56,17,"2f3441",6)
			line(311,37,311,118,"c6bfc7",8)
		30:
			for i in 4:
				var x=153+i%2*114
				var y=55+int(i/2)*94
				text(str(i+1),x,y,22,"252735")
				text(["+","=","?!","?!"][i],x+34,y+33,34,"e52c47")
		32: box(224,175,137,19,"823f2b",5); box(240,195,104,9,"45271e",4); text("3:00",29,42,26)
		33: box(255,87,44,107,"272235",13); box(260,97,34,78,"5adef0",7); dot(271,188,23,"fbc29c"); text("?!",27,118,43,"e44075")
		34:
			box(26,38,151,178,"262c41",17); box(37,54,128,49,"daf9ab",6)
			text("2 + 2 = 5",44,87,24,"314038")
			for i in 12: box(42+i%4*31,119+int(i/4)*30,25,20,"f1885d" if i==11 else "ffffff",4)
		35:
			for u in [-1,1]:
				dot(186+60*u,64,28,"955634")
				dot(186+60*u,64,17,"fcbe85")
			dot(186,136,90,"b88b60")
			for u in [-1,1]: dot(186+u*38,108,10,"322924")
			dot(186,158,51,"eaba82")
			dot(186,173,38,"382638")
			dot(186,129,15,"5d3935")
			box(171,138,29,16,"fffde1",4)
			for i in 3: line(285,152,352+i*8,88+i*56,"ffffff",7)
		36:
			poly([134,0,265,0,250,42,149,42],"61708b")
			for i in 13: dot(123+(i*43)%157,47+(i*67)%127,6,"b5f7ffaa")
			for i in 4: box(126+43*i,28+i%2*24,23,23,"e7feff",4)
		37: poly([194,151,236,163,207,182],"f9d687"); dot(264,206,8,"6f6972"); line(265,205,284,190,"6f6972",8)
		39:
			box(163,120,7,134,"464254")
			box(149,92,34,54,"626173",14)
			for i in 5: box(153,101+i*7,26,3,"c5c6e0")
			text("♪",302,99,44,"45396c"); text("♫",49,148,34,"45396c")
