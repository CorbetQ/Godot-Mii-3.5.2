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
const PALETTES=[
	["f2e6d3","ab7351"],["71d9f9","267ccf"],["faaf60","e65043"],["ffe39b","eb8e6e"],
	["ffd95c","ffad17"],["ff9e4f","9e3928"],["f4ccc7","829668"],["122344","5a2cb2"],
	["fff2c6","f5b25c"],["173e7a","071633"],["abdcf5","779f4c"],["f29c65","be5466"],
	["a7bbca","516175"],["e6f4f4","98bbb9"],["90cfed","778f65"],["59607a","151426"],
	["9ee6ff","d9bb8c"],["8ad1e8","e4ae78"],["b3ccb8","698580"],["3d624c","17302c"],
	["efb69a","9c4a49"],["ffe7c6","d38f73"],["b1c8f2","755e9a"],["92cdff","d5ecff"],
	["61378b","221633"],["182554","030614"],["7cc6e2","426bb1"],["f9c790","cd7264"],
	["ddd1bc","ab8b83"],["7e6582","4f3946"],["dbecf8","9dacbc"],["c1a08f","5b474e"],
	["7a586b","212135"],["fff6cd","f2a394"],["73dce3","22739f"],["a4daff","699969"],
	["56c6ff","87efdf"],["a8b8b8","64747e"],["ffdae2","ffc0d3"],["e6e8fe","8580cf"]
]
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
	bg.actors(ui,stage)
	var top=new()
	top.id=idx
	top.foreground=true
	top.mouse_filter=MOUSE_FILTER_IGNORE
	ui.place(holder,top,0,0,400,252)
	return holder

func actors(ui,v):
	# demo, centre, ground, height, pose, expression, yaw, top, width
	var cast=[
		[[4,200,234,201,0,3,0,"161d2e",2.32]],
		[[6,162,326,312,2,4,0,"184586"]],
		[[1,93,260,203,3,3,0.3,"513784"],[4,294,266,233,1,2,-0.35,"f95a21"]],
		[[4,204,245,210,0,2,-0.72,"39a6dd"],[0,321,242,196,3,3,-0.4,"46b4c6"],[5,68,335,295,0,0,0.4,"eb243f"]],
		[[1,92,181,173,3,3,-0.6,"e42541"],[1,92,312,177,1,1,0.48,"e42541"]],
		[[4,169,299,231,0,0,0,"e9b33a"]],
		[[0,84,290,245,3,2,0.52,"161419"],[5,162,260,195,0,2,0.43,"f3b77b"]],
		[[2,200,293,223,2,2,0,"5f4cbd"]],
		[[6,333,262,123,1,2,-0.5,"ffa443"]],[[4,99,296,256,0,3,0.26,"17274a"]],
		[[4,97,240,219,0,0,0.34,"313a4b"]],
		[[2,299,318,283,0,2,-0.4,"2877ca"]],
		[[5,207,432,412,0,3,-0.34,"ed95cb"]],
		[[4,129,322,290,0,0,0.28,"e5eeff"]],
		[[0,96,358,309,0,0,0.35,"383a4e"]],
		[[1,152,265,231,3,3,0.17,"fcfaff"]],
		[[4,200,336,313,0,3,0,"46a99c"]],
		[[1,55,240,140,2,0,0,"181d28"],[1,150,236,136,2,0,0,"181d28"],[1,248,237,136,2,0,0,"181d28"],[1,346,240,140,2,0,0,"181d28"]],
		[[6,213,219,174,0,3,0.27,"e8e4de"]],
		[[0,208,395,365,0,3,-0.2,"37203a"]],
		[[4,94,237,194,3,2,0.7,"ee3843"],[4,305,237,194,3,2,-0.7,"ee3843"]],
		[[2,41,261,116,2,2,0.65,"7565d6"]],[[1,340,211,148,3,1,-0.55,"f7744d"]],[[4,108,297,251,1,0,0.61,"182044"]],
		[[0,238,216,135,2,1,-0.4,"1cd6ea"],[1,325,216,129,2,1,0.5,"fe6599"],[4,77,260,188,0,0,0,"30354c"]],
		[[4,170,306,191,1,2,-0.55,"f5f7fc"],[1,312,273,218,0,3,-0.6,"e5ebf5"]],
		[[4,102,270,218,3,1,0.54,"202d43"]],
		[[1,200,313,247,0,0,PI,"ffffff"]],
		[[0,60,258,160,1,2,0.3,"728df3"],[6,341,259,155,1,2,-0.44,"ffc52f"]],
		[[6,192,278,215,0,2,0,"8a4d39"]],
		[[4,65,257,159,1,0,0.42,"42465c"]],
		[[1,187,372,342,0,0,0.22,"232c39"]],
		[[4,90,263,186,0,0,0.42,"4c677f"]],
		[[5,190,360,340,0,2,0.08,"ec4584"]],
		[[6,295,300,258,3,2,-0.25,"ec562e"]],
		[[0,52,244,131,2,2,0.3,"e75c2e"]],[[3,199,258,191,2,2,0,"2b4a8f"]],
		[[4,170,245,186,0,3,-0.1,"292c3c"]],
		[[4,352,254,157,2,1,-0.45,"6552ab"]],[[6,203,275,236,3,0,-0.18,"222b3b"]]
	][id]
	for a in cast:
		var d=ui.demo(a[0])
		d.pose=a[4]
		d.mood=a[5]
		d.custom.color=a[7]
		d.glasses=0
		if id in [15,17]: d.glasses=2; d.custom.frame="080d15"
		if id==13: d.custom.hair_color="fff9eb"; d.beard=5; d.custom.beard_color="f8eadb"
		if id in [8,21,22,35,38]: d.accessory=2
		if id in [29,37]: d.beard=4; d.hair=51
		if id==39: d.custom.hair_color="aa542f"
		var person=v.put(d,a[1],a[2],a[3],a[6])
		if a.size()>8: person.scale.x*=a[8]
		if id==37: person.head.rotation.x=-0.26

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
	draw_string(FONT,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(col))

func _draw():
	if not foreground:
		var cols=PALETTES[id]
		for y in range(0,252,3): draw_rect(Rect2(0,y,400,3),Color(cols[0]).lerp(Color(cols[1]),y/252.0))
		back()
	else: front()

func back():
	match id:
		0:
			for i in 5:
				var p=i*31
				for x in [p,381-p]:
					box(x,0,20,216-i*18,"916247")
					box(x+4,0,5,216-i*18,"f6d8a6")
				box(158+i*8,9+i*8,84-i*16,6,"fffdf1",3)
			poly([0,252,174,124,226,124,400,252],"bc2f37")
			line(24,252,176,129,"ffd568",4)
			line(376,252,224,129,"ffd568",4)
		1,2,16,31,34,36:
			for a in 14:
				var p=Vector2(200,143)+Vector2(390,0).rotated(a*TAU/14)
				var q=Vector2(200,143)+Vector2(390,0).rotated(a*TAU/14+0.15)
				poly([200,143,p.x,p.y,q.x,q.y],"ffffff25")
		3,27:
			for i in 12:
				var x=i*36
				box(x,30+i*47%50,34,114,"ffecce")
				box(x+6,72+i*47%30,21,45,"547d9a")
			box(0,142,400,110,"968f8c")
			poly([25,252,175,141,225,141,375,252],"434759")
			for i in 4: box(192,148+i*29,12,16,"fff0a8")
			for x in [8,61,340,390]:
				box(x,61,11,101,"84553a")
				dot(x,64,35,"478e6c")
		4: box(0,126,400,126,"ffe449")
		5,14:
			if id==14:
				box(198,74,182,117,"b66146")
				poly([180,80,288,19,397,80],"434057")
				for x in [226,316]: box(x,92,35,51,"ffe494")
			for i in 12:
				var x=12+35*i
				if id==14 and i<6: continue
				var y=157 if id==14 else 210
				dot(x,y,36,"ff5b27")
				poly([x-33,y,x+13,11+i*23%72,x+32,y],"ff5b27")
				poly([x-21,y,x+12,y-89,x+17,y],"ffdd51")
			if id==14: box(0,182,400,70,"79a255")
		6: box(203,0,197,252,"fff5df")
		7,25:
			for i in 95: dot((i*37)%400,(i*71)%251,1+i%2,"ffffffbd")
			if id==25:
				dot(28,53,102,"789aff")
				dot(28,53,93,"2980d0")
				poly([9,-2,86,17,94,58,43,60,37,110,4,91],"63c79c")
				for p in [[170,165,57],[312,114,65]]: dot(p[0],p[1],p[2],"ffffff")
		9:
			for i in 9:
				box(i*46,0,1,252,"ffffff35")
				box(0,i*32,400,1,"ffffff35")
				box(17+i*45,218-i*15,21,58+i*15,"3582cd")
		10,18,35,37:
			dot(326,35,29,"fff6b8")
			for i in 7: dot(i*68,146+i*15%36,74,"53956c")
			box(0,177,400,81,"a3c976")
			if id in [18,37]:
				for i in 3: box(52,119+i*24,292,20,"8a573e",4)
				for x in [72,310]: box(x,174,12,50,"4a4650")
		11:
			box(18,16,185,158,"455766",14)
			box(28,26,165,138,"bac8d1",10)
			for i in 2:
				dot(70+78*i,107,35,"383444")
				dot(70+78*i,98,31,"f53343")
				dot(59+78*i,89,9,"ff9586")
		12:
			box(16,12,368,150,"526477",42)
			box(31,26,338,107,"c3eafa",26)
			line(50,0,153,252,"263443",27)
		13: box(24,0,96,226,"ffffff86")
		17:
			for i in 8: dot(i*60,180,51,"5b9669")
		19:
			for i in 15: line(i*29,0,i*29,252,"ffffff16",1)
		23:
			for x in [27,110,255,325]: dot(x,90+x%60,47,"ffffff8c")
		24:
			for i in 11:
				dot(15+i*39,19+i%2*13,8,["fa5486","20d7fb","fee538"][i%3])
			box(0,213,400,39,"4e305e")
			line(151,0,151,213,"8756a2",6)
			text("♪",263,72,37)
			text("♫",351,103,30)
		26:
			box(208,33,179,174,"363e54",9)
			box(216,42,162,154,"299be1",6)
			dot(247,92,30,"202d43")
			for i in 7: line(250,91,157+i*6,186+i*8,"94f7ff",5)
		29:
			for i in 8:
				for j in 4: box(j*110-i%2*55,i*34,107,31,"ffffff16",6)
		30:
			box(131,12,247,216,"364761",12)
			box(139,20,231,200,"ffffff",5)
			line(254,21,254,219,"354356",3)
			line(139,118,368,118,"354356",3)
		32:
			box(0,173,400,79,"584b59")
			for i in 4: dot(281+i*12,154,42-i*4,"ff5f21")
			poly([246,167,294,57,347,173],"ff8d22")
			poly([273,173,314,117,322,173],"ffdf7b")
		39:
			for i in 7:
				for j in 5: box(10+i*59,6+j*57,48,44,"ffffff83",4)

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
			box(0,194,400,58,"965238")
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
				for i in 28: dot(245+(i*17)%47,75+i*4,2,"ffffff")
				line(212,147,223,55,"f6ad71",21); line(219,54,258,75,"ffc284",18)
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
			animal(205,145,86,"e8a343")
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
		20: line(142,158,182,152,"ffcb91",13); line(258,158,218,152,"ffcb91",13); text("?!",179,77,39)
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
		26: poly([198,83,271,48,301,112,224,149],"1c1e26"); line(142,162,248,95,"f4ae75",22)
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
		31:
			line(253,253,325,223,"232c39",49)
			line(320,235,332,135,"a35732",29)
			line(333,133,267,107,"b8673a",18)
			dot(267,107,11,"b8673a")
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
