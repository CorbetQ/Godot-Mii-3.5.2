extends Control
const D=preload("res://scripts/avatar_data.gd")
const Portrait=preload("res://scripts/portrait.gd")
const Stage=preload("res://scripts/stage.gd")
const Paint=preload("res://scripts/painting.gd")
const Bold=preload("res://art/Bold.ttf")
const Regular=preload("res://art/Regular.ttf")
const WHITE="ffffff"
const BLUE="069fe1"
const INK="235478"
const ITEMS=["Atelier","Bibliothèque","Partage","Studio photo","Arcade","Réglages"]
const TINT=["ff9851","1db5f5","21c5a6","ff6b92","9873ef","729cb9"]
var page
var view
var W=432.0
var H=900.0
var scale_ui=1.0
var route=""
var dark=false
var db={"version":1,"people":[],"draft":{},"scores":{},"points":0,"settings":{"dark":false,"music":false,"sounds":true,"quality":1,"accent":"079fe3"}}
var native
var accent=BLUE
var card="ffffff"
var ink=INK
var selected=-1
var menu = {}
func _ready():
	Portrait.open()
	resize_ui()
	get_viewport().size_changed.connect(resize_ui)
	go("Accueil")
	if OS.get_environment("PLAZA_SHOT")!="": shots()

func resize_ui():
	var s=get_viewport_rect().size
	var safe=Rect2(Vector2.ZERO,s)
	if OS.get_name()=="Android":
		safe=safe.intersection(Rect2(DisplayServer.get_display_safe_area()))
		if safe.size.x<1: safe=Rect2(Vector2.ZERO,s)
	scale_ui=min(safe.size.x/432.0,safe.size.y/766.0)
	if safe.size.x>safe.size.y: scale_ui=min(safe.size.x/780.0,safe.size.y/432.0)
	scale=Vector2.ONE*scale_ui
	position=safe.position
	size=safe.size/scale_ui
	W=size.x
	H=size.y
	if page: go.call_deferred(route)

func place(parent,node,x,y,w,h):
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	return node

func paint(parent,id,x,y,w,h,c=WHITE):
	var p=Paint.new(id,c)
	p.dark=dark
	return place(parent,p,x,y,w,h)

func style(c,r=20,shadow=0,border=0):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(c)
	s.set_corner_radius_all(r)
	s.shadow_size=shadow
	s.shadow_offset=Vector2(0,shadow*0.52)
	s.shadow_color=Color("166e9f38")
	s.set_border_width_all(border)
	s.border_color=Color("ffffffae")
	return s

func panel(parent,x,y,w,h,c=WHITE,r=20,shadow=0,border=0):
	var n=Panel.new()
	n.mouse_filter=MOUSE_FILTER_IGNORE
	n.add_theme_stylebox_override("panel",style(c,r,shadow,border))
	return place(parent,n,x,y,w,h)

func label(parent,txt,x,y,w,h,fs=16,c=INK,bold=true,align=1):
	var l=Label.new()
	l.text=str(txt)
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.add_theme_font_override("font",Bold if bold else Regular)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(c))
	return place(parent,l,x,y,w,h)

func btn(parent,txt,x,y,w,h,action,c=WHITE,fg=INK,fs=16,r=20):
	var b=Button.new()
	b.focus_mode=FOCUS_NONE
	b.text=txt
	b.clip_text=true
	b.add_theme_font_override("font",Bold)
	b.add_theme_font_size_override("font_size",fs)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var s=style(Color(c).darkened(0.1) if state=="pressed" else c,r,5 if state!="pressed" else 1,1)
		s.content_margin_left=1
		s.content_margin_right=1
		b.add_theme_stylebox_override(state,s)
		b.add_theme_color_override("font_"+("color" if state=="normal" else state+"_color"),Color(fg))
	b.pivot_offset=Vector2(w,h)/2
	b.button_down.connect(func(): b.scale=Vector2.ONE*0.95)
	b.button_up.connect(func(): b.scale=Vector2.ONE)
	b.pressed.connect(func(): action.call())
	return place(parent,b,x,y,w,h)

func stage(parent,x,y,w,h):
	var v=Stage.new()
	parent.add_child(v)
	v.position=Vector2(x,y)
	return v.setup(w,h,[1.0,1.65,2.2][int(db.settings.quality)])

func go(dst):
	route=dst
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	view=null
	page=place(self,Control.new(),0,0,W,H)
	if dst=="Accueil": home()
	else:
		paint(page,"dots",0,0,W,H)
		btn(page,"",15,15,46,46,go.bind("Accueil"),card)
		paint(page,"back",19,19,38,38,accent)
		label(page,dst,68,10,W-136,56,25,ink)
		if menu.has(dst): menu[dst].call()
	page.modulate.a=0.2
	page.create_tween().tween_property(page,"modulate:a",1.0,0.17)

func home():
	paint(page,"sky",0,0,W,H)
	var logo=label(page,"Mii Plaza",18,15,260,65,41,WHITE,true,0)
	logo.add_theme_color_override("font_shadow_color",Color("1889bb9a"))
	logo.add_theme_constant_override("shadow_offset_y",3)
	panel(page,W-103,29,84,38,"ffffffdb",20,3)
	paint(page,"star",W-93,36,24,24,"ffb916")
	label(page,db.points,W-65,29,40,38,18)
	var floor_y=H*0.464
	view=stage(page,0,66,W,floor_y-50)
	var pl=[[0.114,0.676,0.46,0.32],[0.88,0.67,0.45,-0.4],[0.233,0.893,0.624,0.26],[0.768,0.892,0.625,-0.22],[0.501,1,1,0]]
	var people=active()
	for i in 5:
		var q=pl[i]
		var x=W*q[0]
		var y=floor_y*q[1]
		var h=min(H*0.304,266.0)*q[2]
		var sh=paint(page,"shadow",x-h*0.31,y-h*0.069,h*0.62,h*0.137)
		page.move_child(sh,view.get_index())
		var d=people[i] if i<people.size() else D.fresh([1,3,4,0,2][i])
		if i>=people.size() and Portrait.available(): classic(d,i)
		view.put(d,x,y-66,h,q[3],true,true)
	var yy=floor_y+9
	var bar=btn(page,"＋   Créer un avatar",W/2-114,yy,228,48,go.bind("Atelier"),accent,WHITE,19,26)
	var y0=yy+70
	var cw=(W-60)/3
	var ch=min((H-y0-70)/2.0,151)
	for i in 6:
		var x=18+(cw+12)*(i%3)
		var y=y0+(ch+13)*int(i/3)
		var tile=btn(page,"",x,y,cw,ch,go.bind(ITEMS[i]),card,ink,16,24)
		panel(tile,4,4,cw-8,ch-8,"ffffff12" if dark else "eff9ff",21)
		panel(tile,5,5,cw-10,ch*0.55,"ffffff23" if dark else WHITE,20)
		var icon=paint(tile,ITEMS[i],cw/2-36,ch*0.418-36,72,72,TINT[i])
		label(tile,ITEMS[i],0,ch-42,cw,32,15,ink)
	var count=active().size()
	label(page,("Ma place  •  %d avatar%s"%[count,"s" if count>1 else ""]) if count else "Ma place  •  Invités de démonstration",0,H-48,W,42,14,"e6f4ff" if dark else "588aa8",false)

func active():
	return db.people.filter(func(a): return not a.get("trash",false))

func shots():
	for dst in OS.get_environment("PLAZA_SHOT").split(","):
		go(dst)
		await get_tree().create_timer(0.55).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/workspace/out/"+dst+".png")
	get_tree().quit()

func classic(d,i=4):
	d.hair=[24,17,40,44,33,12,29,53][i%8]
	d.eye=[8,14,9,4,2,7,10,15][i%8]
	d.mouth=[5,1,5,21,5,1,2,23][i%8]
	d.mood=0
	d.brow=12
	d.brow_y=10
	d.nose=[1,4,1,1,1,9,4,1][i%8]
	d.pose=0
	d.glasses=0 if i==4 else int(i==2)
	d.hair_color=[2,0,3,1,1,3,4,1][i%8]
	d.skin=[0,3,0,1,0,1,2,3][i%8]
	d.color=[7,1,8,3,5,4,0,2][i%8]
	return d
