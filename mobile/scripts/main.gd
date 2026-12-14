extends Control
const D=preload("res://scripts/avatar_data.gd")
const Portrait=preload("res://scripts/portrait.gd")
const Stage=preload("res://scripts/stage.gd")
const Paint=preload("res://scripts/painting.gd")
const Bold=preload("res://art/Bold.ttf")
const Regular=preload("res://art/Regular.ttf")
const WHITE="ffffff"
const BLUE="069fe1"
const INK="373c43"
const ITEMS=["Atelier","Bibliothèque","Partage","Studio photo","Arcade","Réglages"]
const TINT=["ff9851","1db5f5","21c5a6","ff6b92","9873ef","729cb9"]
var page
var view
var W=432.0
var H=900.0
var scale_ui=1.0
var route=""
var dark=false
var db={"version":1,"looks":[],"people":[],"draft":{},"scores":{},"points":0,"settings":{"dark":false,"music":true,"sounds":true,"quality":1,"accent":"079fe3"}}
var native
var accent=BLUE
var card="ffffff"
var ink=INK
var selected=-1
var menu = {}
var closet=preload("res://scripts/wardrobe.gd").new()
var soundtrack=preload("res://scripts/soundtrack.gd").new()
func _ready():
	var saved=Store.load_db()
	if saved: db=saved
	add_child(soundtrack)
	soundtrack.set_enabled(db.settings.music)
	menu={"Atelier":editor,"Dressing":closet.build,"Bibliothèque":library,"Fiche":profile,"Partage":sharing,"Réglages":settings,"Importation":preview_import,"Studio photo":studio,"Arcade":arcade,"Partie":play}
	if Engine.has_singleton("Plaza"):
		native=Engine.get_singleton("Plaza")
		native.connect("received",received)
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
	s.shadow_color=Color("10628332")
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
	if parent is Button and parent.accessibility_name.is_empty() and l.text!="✓": parent.accessibility_name=l.text
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	l.add_theme_font_override("font",Bold if bold else Regular)
	var font=Bold if bold else Regular
	while fs>13 and font.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w: fs-=1
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(c))
	return place(parent,l,x,y,w,h)

func btn(parent,txt,x,y,w,h,action,c=WHITE,fg=INK,fs=16,r=20):
	var b=Button.new()
	b.focus_mode=FOCUS_ALL if OS.get_name()!="Android" else FOCUS_NONE
	b.accessibility_name={"↶":"Annuler la modification","↷":"Rétablir la modification","‹":"Précédent","›":"Suivant","−":"Diminuer","+":"Augmenter"}.get(txt,txt)
	b.text=txt
	b.clip_text=true
	b.add_theme_font_override("font",Bold)
	while fs>13 and Bold.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w-4: fs-=1
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size",fs)
	for state in ["normal","hover","pressed","focus","disabled"]:
		var bg=Color(c)
		var front=Color(fg)
		if bg.a>0.95 and front==Color.WHITE and bg.srgb_to_linear().get_luminance()>0.18:
			front=Color("152f3e")
		var s=style(bg.darkened(0.05) if state=="pressed" else bg,r,3 if state!="pressed" else 1,1)
		if state=="focus":
			s.set_border_width_all(3)
			s.border_color=Color("008aca")
		s.content_margin_left=1
		s.content_margin_right=1
		s.content_margin_top=1
		s.content_margin_bottom=1
		b.add_theme_stylebox_override(state,s)
		b.add_theme_color_override("font_"+("color" if state=="normal" else state+"_color"),front)
	b.pivot_offset=Vector2(w,h)/2
	b.button_down.connect(func(): b.scale=Vector2.ONE*0.95)
	b.button_up.connect(func(): b.scale=Vector2.ONE)
	b.pressed.connect(func(): tone(620); action.call())
	return place(parent,b,x,y,w,h)

func stage(parent,x,y,w,h):
	var v=Stage.new()
	parent.add_child(v)
	v.position=Vector2(x,y)
	return v.setup(w,h,[1.0,1.65,2.2][int(db.settings.quality)])

func go(dst):
	if is_instance_valid(toast_node): toast_node.queue_free()
	route=dst
	if OS.get_name()=="Android" and dst not in ["Atelier","Dressing","Studio photo","Arcade","Partie"] and W>H: DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	dark=db.settings.dark
	ink="f1faff" if dark else INK
	card="334766" if dark else WHITE
	accent=db.settings.accent
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	view=null
	page=place(self,Control.new(),0,0,W,H)
	if dst=="Accueil": home()
	else:
		paint(page,"studio" if dst in ["Atelier","Dressing"] else "plaza",0,0,W,H)
		btn(page,"",15,15,46,46,navigate_back,card).accessibility_name="Retour"
		paint(page,"back",19,19,38,38,accent)
		label(page,Games.NAMES[game_id] if dst=="Partie" else dst,68,10,W-136,56,25,ink)
		if menu.has(dst): menu[dst].call()
	page.modulate.a=0.2
	page.create_tween().tween_property(page,"modulate:a",1.0,0.17)

func home():
	paint(page,"plaza",0,0,W,H)
	var people=active()
	var floor_y=H*0.442
	view=stage(page,0,66,W,floor_y-48)
	var pl=[[0.104,0.656,0.35,0.44],[0.896,0.656,0.36,-0.44],[0.234,0.878,0.645,0.24],[0.766,0.878,0.65,-0.28],[0.5,1.0,1.0,0.0]]
	for i in 5:
		var q=pl[i]
		var x=W*q[0]
		var y=floor_y*q[1]
		var h=min(H*0.26,242.0)*q[2]
		var sh=paint(page,"shadow",x-h*0.27,y-h*0.054,h*0.54,h*0.11)
		page.move_child(sh,view.get_index())
		var index=[3,4,1,2,0][i]
		var d=people[index] if index<people.size() else demo(i)
		view.put(d,x,y-66,h,q[3])
	var profile=glass(page,16,16,46,46,go.bind("Bibliothèque"),12)
	paint(profile,"brand",3,3,40,40,accent)
	label(page,"Mii Plaza",73,13,200,49,26,ink,true,0)
	var score=glass(page,W-95,17,78,44,go.bind("Arcade"),19)
	paint(score,"star",8,10,23,23,"f9b817")
	label(score,db.points,31,0,40,42,16,ink)
	var bubble=glass(page,W/2-104,84,208,46,go.bind("Atelier") if db.draft else new_avatar,19)
	label(bubble,"Reprendre le brouillon" if db.draft else "Créer un Mii",5,0,198,45,16,ink)
	panel(page,W/2-80,71,77,22,"37404a",11)
	label(page,"Atelier",W/2-80,71,77,22,13,WHITE)
	paint(page,"pointer",W/2-10,127,20,13)
	var y0=H*0.475
	var side=min(126.0,(H-y0-162)/2.0)
	var gap=14.0
	for i in 6:
		var x=(W-side*3-2*gap)/2+(side+gap)*(i%3)
		var y=y0+(side+gap)*int(i/3)
		var tile=glass(page,x,y,side,side,go.bind(ITEMS[i]),19)
		panel(tile,6,6,side-12,side-12,Color(TINT[i]).lightened(0.91) if not dark else "334766",14)
		var icon=paint(tile,ITEMS[i],side/2-36,side/2-45,72,72,TINT[i])
		icon.pivot_offset=Vector2(36,36)
		icon.scale=Vector2.ONE*0.86
		panel(tile,6,6,side-12,side*0.37,"ffffff32",15)
		label(tile,ITEMS[i],1,side-30,side-2,24,14,ink)
	var y2=H-78
	var quick_y=(y0+2*side+gap+y2-48)/2
	var shortcut=glass(page,W/2-127,quick_y,254,48,open_dressing,24)
	paint(shortcut,"hanger",21,6,36,36,accent)
	label(shortcut,"Dressing",58,0,146,46,18,ink)
	label(shortcut,"›",203,0,36,44,28,ink)
	panel(page,0,y2,W,88,"ffffffc9" if not dark else "182639",0,5)
	var actions=[new_avatar,filter_by.bind(1),pick.bind("camera"),go.bind("Studio photo"),setting_home.bind("music"),setting_home.bind("dark")]
	var names=["Nouveau","Favoris","QR","Photo","Musique","Jour" if dark else "Nuit"]
	for i in 6:
		var b=btn(page,"",10+i*(W-20)/6.0,y2+3,(W-20)/6,68,actions[i],"00000000")
		for state in ["normal","hover","pressed"]: b.add_theme_stylebox_override(state,style("00000000"))
		var icon=paint(b,["plus","star","qr","camera","note","moon"][i],(W-20)/12-15,8,30,30,["ff8a2c","ffbc16","45b74b","16a8d1","f24983" if db.settings.music else "8b96ae","7064d1"][i])
		label(b,names[i],0,39,(W-20)/6,22,12,ink,false)

func open_dressing():
	if a.is_empty() or not db.draft or db.draft!=a:
		a=db.draft.duplicate(true) if db.draft else current().duplicate(true)
		edit_id=int(db.get("draft_index",-1)) if db.draft else selected
		if edit_id>=db.people.size(): edit_id=-1
		history.clear()
		future.clear()
	cat=7
	key="height"
	zoom=1
	angle=0
	detail_mode=""
	closet.start(self,true)

func setting_home(k):
	db.settings[k]=not db.settings[k]
	save()
	go("Accueil")

func glass(parent,x,y,w,h,callback,r=16):
	var b=btn(parent,"",x,y,w,h,callback,card,ink,16,r)
	b.add_theme_stylebox_override("normal",style("96a7ab" if not dark else "173350",r,5))
	panel(b,0,0,w,h-2,"d4dcdf" if not dark else "294563",r,0,1)
	panel(b,2,2,w-4,h-6,"f3f5f4" if not dark else "324764",r-2,0,2)
	panel(b,3,3,w-6,(h-5)*0.43,"ffffffb3" if not dark else "ffffff26",r-2)
	return b

func demo(i):
	var d=D.fresh([1,6,4,2,0,5,3,7][i%8])
	classic(d,i)
	return d

func active():
	return db.people.filter(func(a): return not a.get("trash",false))

func shots():
	for dst in OS.get_environment("PLAZA_SHOT").split(","):
		go(dst)
		await get_tree().create_timer(1.15).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/workspace/out/"+dst+".png")
	get_tree().quit()

# Starter portraits only. Existing profiles, drafts and CharInfo keep their traits.
func classic(d,i=4):
	i=posmod(i,8)
	d.face=[9,1,7,1,1,9,4,7][i]
	d.hair=[78,76,51,72,62,85,29,96][i]
	d.hair_color=[3,8,7,1,1,6,3,0][i]
	d.skin=[0,4,0,6,0,3,7,4][i]
	d.color=[7,1,8,3,5,4,0,2][i]
	d.eye=[25,32,18,60,2,34,32,25][i]
	d.iris=[1,0,48,1,0,10,1,0][i]
	d.eye_rot=D.C.EYE_ZERO[d.eye]
	d.eye_size=4 if i==2 else 3
	d.eye_tall=[3,3,3,4,3,4,3,3][i]
	d.eye_y=[13,12,13,13,13,13,13,12][i]
	d.eye_gap=4 if i==2 else 3
	d.brow=[7,17,7,7,17,7,7,7][i]
	d.brow_rot=D.C.BROW_ZERO[d.brow]
	d.brow_size=[3,3,3,2,3,3,2,3][i]
	d.brow_tall=0
	d.brow_gap=3
	d.brow_color=[3,0,6,1,1,5,3,0][i]
	d.brow_y=[11,11,9,11,11,11,11,11][i]
	d.nose=[1,1,1,0,1,1,0,1][i]
	d.nose_size=[1,2,1,1,1,1,1,2][i]
	d.nose_y=9
	d.mouth=[19,22,19,19,19,22,5,19][i]
	d.mouth_size=3
	d.mouth_tall=[3,2,2,3,3,3,4,3][i]
	d.mouth_y=[12,13,12,12,12,12,12,13][i]
	d.lip=0
	d.pose=0
	d.mood=0
	d.makeup=[1,0,0,4,0,1,4,0][i]
	d.glasses=12 if i==2 else 0
	d.glass_y=11
	return d

const Store=preload("res://scripts/store.gd")
const CATS=["Visage","Cheveux","Sourcils","Yeux","Nez","Bouche","Détails","Corps","Profil"]
const GROUPS=[["face","lines","makeup"],["hair","flip"],["brow","brow_size","brow_tall","brow_gap","brow_rot","brow_y"],["eye","eye_size","eye_tall","eye_gap","eye_rot","eye_y"],["nose","nose_size","nose_y"],["mouth","mouth_size","mouth_tall","mouth_y"],["glasses","glass_size","glass_y","beard","stache","stache_size","stache_y","mole","mole_size","mole_x","mole_y"],["height","weight","shirt","accessory","pose","mood"],["personality"]]
const FEATURES={
"face":["Forme",11,"Faceline"],"lines":["Traits",11,"Faceline"],"makeup":["Maquillage",11,"FaceMake"],
"hair":["Coupe",131,"Hair1"],"flip":["Miroir",1],"eye":["Yeux",79,"Eye"],"brow":["Sourcils",27,"Eyebrow"],"nose":["Nez",17,"Noseline"],"mouth":["Bouche",51,"Mouth"],"glasses":["Lunettes",19,"Glass"],"beard":["Barbe",5],"stache":["Moustache",5,"Mustache"],"mole":["Grain",1],"height":["Taille",127],"weight":["Corpulence",127],"shirt":["Tenue",11,D.Outfit.TOPS],"accessory":["Accessoires",5,["Aucun","Bijoux","Casque","Nœud","Casquette","Bonnet"]],"pose":["Pose",3,D.POSES],"mood":["Expression",4,D.MOODS],"personality":["Caractère",5,D.PERSONALITIES]}
const LIMITS={"size":["Taille",8],"tall":["Étirement",6],"gap":["Écart",12],"rot":["Rotation",11],"y":["Hauteur",18],"x":["Position",16]}
const PALETTES={"skin":D.SKIN,"hair_color":D.HAIR,"iris":D.EYES,"brow_color":D.HAIR,"lip":D.LIPS,"frame":D.HAIR,"beard_color":D.HAIR,"color":D.COLORS}
var a={}
var history=[]
var future=[]
var locked=[]
const TABS=[
	["face","lines","makeup"], ["hair","flip"], ["brow"], ["eye"], ["nose"], ["mouth"],
	["glasses","beard","stache","mole"], ["height","shirt","accessory","pose","mood"], ["personality"]]
const ADJUST={
	"eye":["eye_size","eye_tall","eye_gap","eye_rot","eye_y"],
	"brow":["brow_size","brow_tall","brow_gap","brow_rot","brow_y"],
	"nose":["nose_size","nose_y"],"mouth":["mouth_size","mouth_tall","mouth_y"],
	"glasses":["glass_size","glass_y"],"stache":["stache_size","stache_y"],
	"mole":["mole_size","mole_x","mole_y"],"height":["height","weight"]}
var detail_mode=""
var prior_mode=""
var color_page=0
var cat=3
var key="eye"
var offset=0
var angle=0.0
var zoom=1.0
var model
var picker
var touches={}
var edit_id=-1
var toast_node
var thumbs={}
var load_queue=[]
var baking=false

func save():
	if not Store.save(db): toast("Écriture impossible")

func toast(txt):
	if is_instance_valid(toast_node): toast_node.queue_free()
	var top=13 if route in ["Dressing","Atelier","Studio photo"] else H-126
	toast_node=panel(self,13,top,W-26,48,"192b3def",19,6)
	label(toast_node,txt,6,0,W-38,48,14,WHITE)
	var t=toast_node.create_tween()
	t.tween_interval(1.7)
	t.tween_property(toast_node,"modulate:a",0,0.22)
	t.tween_callback(toast_node.queue_free)

func field(parent,txt,hint,x,y,w,action,n=24):
	var e=LineEdit.new()
	e.text=txt
	e.placeholder_text=hint
	e.max_length=n
	e.add_theme_font_override("font",Regular)
	e.add_theme_font_size_override("font_size",16)
	e.add_theme_color_override("font_color",Color(ink))
	e.add_theme_color_override("font_placeholder_color",Color("82929d"))
	e.add_theme_color_override("caret_color",Color(accent))
	var bg=style(card,12,2,1)
	bg.content_margin_left=11
	e.add_theme_stylebox_override("normal",bg)
	e.text_changed.connect(action)
	e.text_submitted.connect(func(_value): e.release_focus())
	return place(parent,e,x,y,w,41)

func reset_avatar():
	remember()
	a=demo(4)
	a.name="Mon Mii"
	draft()
	angle=0
	zoom=1
	offset=int(min(a[key],limit(key)[1])/12)*12
	go("Atelier")

func new_avatar():
	detail_mode=""
	key="eye"
	cat=3
	edit_id=-1
	a=demo(4)
	a.name="Mon Mii"
	offset=int(min(a[key],limit(key)[1])/12)*12
	history.clear()
	future.clear()
	zoom=1
	angle=0
	go("Atelier")

func editor():
	var rotate_button=btn(page,"",67,16,42,42,turn_screen,card,ink,18)
	panel(rotate_button,9,12,24,18,ink,4)
	panel(rotate_button,12,15,18,12,card,2)
	panel(rotate_button,19,24,4,2,ink,1)
	if a.is_empty():
		a=db.draft.duplicate(true) if db.draft else demo(4)
		edit_id=int(db.get("draft_index",-1)) if db.draft else -1
		if edit_id>=db.people.size(): edit_id=-1
	offset=int(min(a[key],limit(key)[1])/12)*12
	var wide=W>H
	var left=W*0.425 if wide else 0
	var rail=96 if wide else 0
	var right=W-left
	var top=70 if wide else H*0.495
	var avail=H-top-67
	var vw=left-rail if wide else W
	var vh=H-139 if wide else top-130
	var start=70 if wide else 119
	view=stage(page,rail,start,vw,vh)
	var sh=paint(page,"shadow",rail+vw/2-67,start+vh-30,134,28)
	page.move_child(sh,view.get_index())
	update_face()
	btn(page,"Aléatoire",W-109,16,96,43,shuffle_avatar,card,ink,14)
	for i in 8:
		var w=46 if wide else (W-16)/8
		var bh=min(63.0,(vh-8)/4) if wide else 46
		var b=btn(page,"",5+(i%2)*w if wide else 8+i*w,70+int(i/2)*bh if wide else 70,w-2,bh-3,change_cat.bind(i),"f5dd42" if i==cat else "86be25",WHITE,16,9)
		panel(b,1,1,w-4,bh*0.44,"ffffff38",8)
		b.accessibility_name=CATS[i]
		var icon=min(40,bh-3)
		var glyph=paint(b,"cat"+str(i),w/2-icon/2,(bh-icon)/2,40,40,INK if i==cat else WHITE)
		glyph.scale=Vector2.ONE*icon/40.0
	btn(page,"−",rail+10,start+9,42,42,zoom_by.bind(-0.2),card,ink,26)
	btn(page,"+",rail+10,start+58,42,42,zoom_by.bind(0.2),card,ink,26)
	undo_btn=btn(page,"↶",rail+vw-52,start+9,42,42,undo.bind(false),card,ink,23)
	redo_btn=btn(page,"↷",rail+vw-52,start+58,42,42,undo.bind(true),card,ink,23)
	sync_history()
	var y=start+vh-47
	btn(page,"Profil",rail+9,y,75,42,change_cat.bind(8),"fbda35" if cat==8 else card,INK if cat==8 else ink,15)
	btn(page,"Fixé" if cat in locked else "Fixer",rail+vw-80,y,71,42,toggle_lock,"ffda48" if cat in locked else card,INK if cat in locked else ink,14)
	picker=place(page,Control.new(),left,top,right,avail)
	draw_picker()
	btn(page,"Réinitialiser",12,H-59,W*0.28,47,reset_avatar,card,ink,13)
	btn(page,"Dressing",20+W*0.28,H-59,W*0.26,47,closet.start.bind(self),"0ba7dc",WHITE,16)
	btn(page,"Enregistrer",28+W*0.54,H-59,W*0.46-40,47,commit_avatar,"78bd29",WHITE,17)

func change_cat(i):
	detail_mode=""
	cat=i
	key=GROUPS[i][0]
	offset=int(min(a[key],limit(key)[1])/12)*12
	go("Atelier")

func toggle_lock():
	if cat in locked: locked.erase(cat)
	else: locked.append(cat)
	go("Atelier")

func zoom_by(delta):
	zoom=clampf(zoom+delta,0.6,2.1)
	update_face()

func update_face():
	if not is_instance_valid(view): return
	view.clear()
	var vh=view.size.y
	var height_factor=0.82 if cat in [7,8] else 1.33
	if a.accessory>=4: height_factor=0.77 if cat in [7,8] else 1.02
	var h=vh*height_factor*zoom
	var bottom=vh/2+h*(0.535 if cat in [7,8] else (0.735 if a.accessory>=4 else 0.69))
	model=view.put(a,view.size.x/2,bottom,h,angle)

func limit(k):
	if k in FEATURES:
		return FEATURES[k].duplicate()
	if k=="mole_y": return ["Hauteur",30]
	if k=="glass_y": return ["Hauteur",20]
	if k=="glass_size": return ["Taille",7]
	if k=="eye_rot": return ["Rotation",7]
	return LIMITS[k.get_slice("_",1)]

func palette_key():
	if key.begins_with("glass"): return "frame"
	return ["skin","hair_color","brow_color","iris","skin","lip","beard_color","color","color"][cat]

func draw_picker():
	for n in picker.get_children():
		picker.remove_child(n)
		n.queue_free()
	var w=picker.size.x
	var h=picker.size.y
	panel(picker,8,0,w-16,h-1,"ffffff95" if not dark else "254469cd",18,3,1)
	if cat==8 and detail_mode!="colors":
		field(picker,a.name,"Prénom",18,12,w/2-25,write_text.bind("name"))
		field(picker,a.nick,"Surnom",w/2+3,12,w/2-21,write_text.bind("nick"))
		field(picker,a.birthday,"Anniversaire (JJ/MM)",18,60,w*0.5-15,write_text.bind("birthday"),5)
		btn(picker,D.PERSONALITIES[a.personality],w/2+10,60,w/2-28,42,choose.bind(key,(int(a.personality)+1)%6),card,ink,14)
		label(picker,"Couleur préférée",15,112,w-30,32,17,ink)
		palette(157,w,6)
		return
	if detail_mode=="colors":
		colors_panel(w,h)
		return
	var spec=limit(key)
	var tabs=TABS[cat].duplicate()
	if key in ADJUST and cat!=7 and cat!=6: tabs.append("adjust")
	var step=(w-28)/tabs.size()
	for i in tabs.size():
		var tab=tabs[i]
		var title={"adjust":"Ajuster","accessory":"Access.","height":"Corps","mood":"Humeur"}.get(tab,"")
		if not title: title=limit(tab)[0]
		var active_tab=(tab=="adjust" if detail_mode=="adjust" and cat!=6 else tab==key)
		var action=toggle_adjust if tab=="adjust" else set_feature.bind(tab)
		btn(picker,title,16+i*step,7,step-4,40,action,"ffde40" if active_tab else card,INK if active_tab else ink,14 if tabs.size()>3 else 16,13)
	var opts=spec[2] if spec.size()==3 else null
	var gh=h-117
	var bottom=h-56
	if detail_mode=="adjust" or key=="height":
		adjustments(w,h)
		palette(bottom,w,6)
		return
	if opts is String:
		var paged=spec[1]>=12
		var start=94 if paged else 18
		var cols=4 if spec[1]>=7 else (3 if spec[1] in [2,4,5] else 2)
		var rows=ceil(min(12,spec[1]+1)/float(cols))
		var tw=(w-start-13)/cols
		var th=(gh-4*rows+3)/rows
		if paged:
			panel(picker,16,56,70,gh,"ffde40",12,3,1)
			btn(picker,"▲",23,61,56,41,shift_page.bind(-12),"fff4aa",INK,15,12)
			label(picker,"%d / %d"%[int(offset/12)+1,ceil((spec[1]+1)/12.0)],16,55+(gh-32)/2,70,32,13)
			btn(picker,"▼",23,gh+10,56,41,shift_page.bind(12),"fff4aa",INK,15,12)
		for j in 12:
			var id=j+offset
			if id>spec[1]: break
			var x=start+tw*(j%cols)
			var y=56+(th+4)*int(j/cols)
			var b=glass(picker,x,y,tw-5,th,choose.bind(key,id),12)
			b.accessibility_name=spec[0]+" "+str(id+1)
			if id==a[key]: panel(b,1,1,tw-7,th-3,"bded76",10,0,2)
			if key in ["hair","face","makeup","lines","glasses","stache","nose"]:
				var d=a.duplicate(true)
				d[key]=id
				thumbnail(b,d,tw-5,th,true)
			else:
				var tex=Portrait.texture_for(opts+"_%d"%id)
				if tex:
					var item=TextureRect.new()
					item.texture=tex
					if key in ["eye","mouth"]:
						var mat=ShaderMaterial.new()
						mat.shader=preload("res://scripts/channels.gdshader")
						mat.set_shader_parameter("tint",D.color(a,palette_key(),PALETTES[palette_key()]))
						mat.set_shader_parameter("mode",1 if key=="eye" else 2)
						mat.set_shader_parameter("upper",D.upper_lip(a))
						item.material=mat
					item.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
					item.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					if key=="brow": item.modulate=D.color(a,"brow_color",D.HAIR)
					item.mouse_filter=MOUSE_FILTER_IGNORE
					place(b,item,6,3,tw-17,th-7)
				else:
					var d=a.duplicate(true)
					d[key]=id
					thumbnail(b,d,tw-5,th,true)
	else:
		if not opts:
			opts=["Non","Oui"] if spec[1]==1 else ["Aucune","1","2","3","4","5"]
		var cols=3 if opts.size()>4 else 2
		var rows=ceil(opts.size()/float(cols))
		var tw=(w-30)/cols
		var th=(gh+4)/rows
		for i in opts.size():
			var selected_option=i==a[key]
			var tile=btn(picker,"",18+tw*(i%cols),55+int(i/cols)*th,tw-6,th-6,choose.bind(key,i),"bded76" if selected_option else card,INK)
			var d=a.duplicate(true)
			d[key]=i
			var txt=opts[i]
			if key=="accessory" and i==3 and db.points<10: txt+=" ★"
			var tight=th<84
			thumbnail(tile,d,tw*(0.46 if tight else 1.0)-6,th-(6 if tight else 30),key not in ["pose","shirt"])
			label(tile,txt,tw*0.43 if tight else 0,0 if tight else th-32,tw*(0.57 if tight else 1.0)-7,th-6 if tight else 23,12 if tight else 14,INK if selected_option else ink)
	palette(bottom,w,6)

func toggle_adjust():
	detail_mode="" if detail_mode=="adjust" else "adjust"
	draw_picker()

func adjustments(w,h):
	var fields=ADJUST[key]
	var step=min(60.0,(h-113)/fields.size())
	var y=52+(h-113-step*fields.size())/2
	for k in fields:
		var spec=limit(k)
		var cy=y+step/2
		label(picker,spec[0],19,cy-16,88,32,14,ink,true,0)
		var number=label(picker,str(a[k]),106,cy-16,34,32,14,ink)
		var sz=min(44,step-1)
		btn(picker,"−",143,cy-sz/2,40,sz,choose.bind(k,max(0,a[k]-1)),card,ink,19,11)
		btn(picker,"+",w-59,cy-sz/2,40,sz,choose.bind(k,min(spec[1],a[k]+1)),card,ink,19,11)
		var slider=HSlider.new()
		slider.max_value=spec[1]
		slider.value=a[k]
		for part in ["slider","grabber_area","grabber_area_highlight"]:
			var track=style("9fb8c8" if part=="slider" else "73be30",5)
			track.content_margin_top=5
			track.content_margin_bottom=5
			slider.add_theme_stylebox_override(part,track)
		slider.drag_started.connect(remember)
		slider.value_changed.connect(move_slider.bind(k,number))
		slider.drag_ended.connect(finish_slider)
		place(picker,slider,193,cy-step/2,w-262,step)
		y+=step

func move_slider(v,k,number):
	a[k]=int(v)
	number.text=str(a[k])
	update_face()

func finish_slider(_changed):
	draft()
	draw_picker()

func swatch(k,i,x,y,w,h):
	var c=D.tone(i,PALETTES[k],k)
	var b=btn(picker,"",x,y,w,h,choose.bind(k,i),c,WHITE,15,min(16,h/2))
	b.accessibility_name="Couleur "+str(i+1)
	if a[k]==i and not a.custom.has(k):
		label(b,"✓",0,0,w,h,19,INK if c.get_luminance()>0.45 else WHITE)

const QUICK_COLORS={
	"iris":[8,9,10,11,12,13], "lip":[1,19,20,21,22,23],
	"frame":[8,14,15,16,17,18], "skin":[0,1,2,3,4,5],
	"color":[0,1,2,3,4,5,6,7,8,9,10,11]}
func palette(y,w,cols):
	var k=palette_key()
	var adjust=cat==6 and key in ADJUST
	var available=w-(196 if adjust else 119)
	var step=available/cols
	var quick=QUICK_COLORS.get(k,[8,1,2,3,4,7])
	for i in min(quick.size(),12 if cat==8 else cols):
		swatch(k,quick[i],17+step*(i%cols),y+int(i/cols)*46,step-4,40)
	var x=17+available
	var b=btn(picker,"Plus",x,y,84,40,open_colors,card,ink,14,13)
	b.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	b.text="Plus   "
	panel(b,7,7,26,26,D.color(a,k,PALETTES[k]),13,1,1)
	if adjust:
		btn(picker,"Modèles" if detail_mode=="adjust" else "Ajuster",x+90,y,72,40,toggle_adjust,"ffde40",INK,13,13)

func open_colors():
	prior_mode=detail_mode
	color_page=int(a[palette_key()]/20)
	detail_mode="colors"
	draw_picker()

func shift_colors(step):
	color_page=posmod(color_page+step,5)
	draw_picker()

func close_colors():
	detail_mode=prior_mode
	draw_picker()

func colors_panel(w,h):
	var k=palette_key()
	var count=PALETTES[k].size() if k in ["skin","color"] else 100
	btn(picker,"‹ Retour",17,8,90,40,close_colors,card,ink,15,12)
	label(picker,"Nuancier",109,7,w-218,42,18,ink)
	var color=ColorPickerButton.new()
	color.color=D.color(a,k,PALETTES[k])
	color.edit_alpha=false
	color.picker_created.connect(func(): color.get_picker().color_modes_visible=false)
	color.pressed.connect(remember)
	color.color_changed.connect(func(c): a.custom[k]=c.to_html(false); update_face())
	color.popup_closed.connect(func(): draft(); draw_picker())
	place(picker,color,w-98,8,80,40)
	var cols=6 if count==12 else 5
	var rows=4 if count==100 else 2
	var tw=(w-28)/cols
	var th=(h-108)/rows
	for j in min(20,count):
		swatch(k,j+20*color_page,17+tw*(j%cols),55+th*int(j/cols),tw-6,th-6)
	if count==100:
		btn(picker,"‹",18,h-52,75,41,shift_colors.bind(-1),"ffde40",INK,25)
		btn(picker,"›",w-93,h-52,75,41,shift_colors.bind(1),"ffde40",INK,25)
		label(picker,"%d – %d  /  100"%[1+20*color_page,20+20*color_page],100,h-52,w-200,41,16,ink)
	else:
		label(picker,"Touche la couleur en haut pour la personnaliser",15,h-52,w-30,41,14,ink)

func shift_page(dir):
	offset=posmod(offset+dir,int(ceil((limit(key)[1]+1)/12.0))*12)
	draw_picker()

func set_feature(k):
	if k=="shirt":
		closet.start(self)
		return
	detail_mode=""
	key=k
	offset=int(min(a[k],limit(k)[1])/12)*12
	draw_picker()

var undo_btn
var redo_btn
func sync_history():
	if route!="Atelier" or not is_instance_valid(undo_btn): return
	undo_btn.disabled=history.is_empty()
	redo_btn.disabled=future.is_empty()
	for button in [undo_btn,redo_btn]: button.modulate.a=0.46 if button.disabled else 1.0

func remember():
	history.append(a.duplicate(true))
	if history.size()>60: history.pop_front()
	future.clear()

func draft():
	sync_history()
	db.draft=a.duplicate(true)
	db.draft_index=edit_id
	save()

func write_text(value,k):
	a[k]=value
	draft()

func choose(k,v):
	if k=="accessory" and v==3 and db.points<10:
		toast("Gagne 10 étoiles pour débloquer le nœud")
		return
	remember()
	a[k]=v
	a.custom.erase(k)
	draft()
	update_face()
	draw_picker()

func shuffle_avatar():
	remember()
	for i in 9:
		if i in locked: continue
		for k in GROUPS[i]:
			if k in ["face","hair","eye","brow","nose","mouth","shirt","pose","height","weight","personality"]:
				a[k]=randi_range(0,limit(k)[1])
		var color=["skin","hair_color","brow_color","iris","","lip","frame","color",""][i]
		if color!="":
			a[color]=randi()%(8 if color in ["hair_color","brow_color"] else PALETTES[color].size())
			a.custom.erase(color)
	draft()
	update_face()
	set_feature(key)

func undo(reverse):
	var before=future if reverse else history
	var after=history if reverse else future
	if before.is_empty(): return
	after.append(a)
	a=before.pop_back()
	draft()
	go("Atelier")

func commit_avatar():
	if a.name.strip_edges()=="":
		change_cat(8)
		toast("Ajoute un prénom")
		return
	if a.birthday!="":
		var parts=a.birthday.split("/")
		if parts.size()!=2 or not a.birthday.replace("/","").is_valid_int() or int(parts[1]) not in range(1,13) or int(parts[0]) not in range(1,[0,31,29,31,30,31,30,31,31,30,31,30,31][int(parts[1])]+1):
			change_cat(8)
			toast("Anniversaire attendu au format JJ/MM")
			return
	var d=a.duplicate(true)
	if Store.valid_avatar(d).is_empty():
		toast("Vérifie les réglages du profil")
		return
	if edit_id>=0:
		for k in ["fav","group","trash","stats"]: d[k]=db.people[edit_id].get(k,{"fav":false,"group":"","trash":false,"stats":{}}[k])
		db.people[edit_id]=d
	else:
		d.merge({"fav":false,"group":"","trash":false,"stats":{}})
		db.people.append(d)
		edit_id=db.people.size()-1
	selected=edit_id
	db.draft={}
	a={}
	history.clear()
	future.clear()
	save()
	filter_id=0
	lib_page=0
	search=""
	go("Bibliothèque")

func thumbnail(parent,d,w,h,close=false,garment=-1):
	var img=TextureRect.new()
	img.mouse_filter=MOUSE_FILTER_IGNORE
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(parent,img,2,2,w-4,h-4)
	var code=hash([d,close,garment])
	if code in thumbs: img.texture=thumbs[code]
	else:
		load_queue.append([img,d.duplicate(true),code,close,garment])
		if not baking: bake.call_deferred()

func bake():
	if baking: return
	baking=true
	var tmp=stage(self,-500,-500,120,120)
	tmp.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	while load_queue.size():
		var request=load_queue.pop_front()
		if not is_instance_valid(request[0]) or not request[0].is_inside_tree(): continue
		if not thumbs.has(request[2]):
			tmp.clear()
			var garment=request[4]
			if garment>=0:
				var pixels=[253,472,518,253,213][garment]
				var bottom=[138,124,96,138,113][garment]
				var mannequin=tmp.put(request[1],60,bottom,pixels,-0.38 if garment==2 else 0,true)
				mannequin.find_child("Neck",true,false).visible=false
				if garment==1 or garment==2:
					for arm in mannequin.arms: arm.visible=false
			elif request[1].accessory>=4 and request[3]:
				tmp.put(request[1],60,179,156,0)
			else:
				tmp.put(request[1],60,205 if request[3] else 151,212 if request[3] else 144,0)
			await RenderingServer.frame_post_draw
			if thumbs.size()>120: thumbs.erase(thumbs.keys()[0])
			thumbs[request[2]]=ImageTexture.create_from_image(tmp.texture.get_image())
		if is_instance_valid(request[0]): request[0].texture=thumbs[request[2]]
	tmp.queue_free()
	baking=false

var filters=["Tous","Favoris","Groupes","Corbeille"]
var filter_id=0
var search=""
var lib_page=0
var shelf
var group_filter=""
var library_ids=[]
var sort_alpha=false
func library():
	field(page,search,"Rechercher un Mii",15,76,W-140,func(t): search=t; lib_page=0; fill_shelf())
	btn(page,"A → Z" if not sort_alpha else "Récents",W-117,75,102,43,func(): sort_alpha=not sort_alpha; fill_shelf(),card,ink,14)
	for i in 4:
		btn(page,filters[i],14+i*(W-25)/4,128,(W-25)/4-4,41,filter_by.bind(i),accent if filter_id==i else card,WHITE if filter_id==i else ink,14)
	shelf=place(page,Control.new(),0,178,W,H-255)
	fill_shelf()
	btn(page,"+   Créer",15,H-63,W/2-20,48,new_avatar,"79bb2d",WHITE,17)
	btn(page,"Importer",W/2+5,H-63,W/2-20,48,go.bind("Partage"),card,ink,17)

func filter_by(i):
	filter_id=i
	lib_page=0
	group_filter=""
	go("Bibliothèque")

func fill_shelf():
	for child in shelf.get_children():
		shelf.remove_child(child)
		child.queue_free()
	library_ids=[]
	var groups=[]
	for i in db.people.size():
		var d=db.people[i]
		if (filter_id==3)!=d.trash: continue
		if filter_id==1 and not d.fav: continue
		if filter_id==2:
			if d.group=="": continue
			if not d.group in groups: groups.append(d.group)
			if group_filter!="" and d.group!=group_filter: continue
		if search.to_lower() in (d.name+" "+d.nick+" "+d.group).to_lower(): library_ids.push_front(i)
	if sort_alpha: library_ids.sort_custom(func(i,j): return db.people[i].name.naturalnocasecmp_to(db.people[j].name)<0)
	var empty=library_ids.is_empty()
	var top=0
	if filter_id==2 and groups:
		groups.push_front("")
		btn(shelf,group_filter if group_filter!="" else "Tous les groupes  ›",25,0,W-50,41,cycle_group.bind(groups),card,ink)
		top=51
	var demos=empty and db.people.is_empty() and search=="" and filter_id==0
	if demos:
		label(shelf,"Choisis un modèle pour commencer",10,0,W-20,43,17,ink)
		top=50
	elif empty:
		var hints=["Crée un Mii ou importe un fichier.","Ouvre une fiche pour ajouter un favori.","Nomme une collection sur la fiche d’un Mii.","Les Mii supprimés pourront être restaurés ici."]
		label(shelf,"Aucun résultat" if search else ["Bibliothèque vide","Aucun favori","Aucune collection","Corbeille vide"][filter_id],0,81,W,46,21,ink)
		label(shelf,"Essaie un autre nom." if search else hints[filter_id],10,128,W-20,44,15,ink,false)
		if search: btn(shelf,"Effacer la recherche",W/2-118,188,236,48,clear_search,card,ink)
		return
	var per=9
	var count=8 if demos else library_ids.size()
	lib_page=clampi(lib_page,0,int((count-1)/per))
	var tw=(W-30)/3
	var th=min(176.0,(shelf.size.y-53-top)/3)
	for j in min(per,count-lib_page*per):
		var id=-1-j if demos else library_ids[lib_page*per+j]
		var d=demo(j) if demos else db.people[id]
		var b=glass(shelf,18+(j%3)*tw,top+int(j/3)*th,tw-7,th-9,show_id.bind(id))
		thumbnail(b,d,tw-7,th-46)
		label(b,d.name,2,th-48,tw-11,32,15,ink)
		if d.get("fav",false): paint(b,"star",8,7,21,21,"ffb916")
	if count>per:
		btn(shelf,"‹",51,shelf.size.y-47,63,43,shift_lib.bind(-1),card,ink,24)
		label(shelf,"%d / %d"%[lib_page+1,ceil(count/float(per))],125,shelf.size.y-47,W-250,43,15,ink)
		btn(shelf,"›",W-114,shelf.size.y-47,63,43,shift_lib.bind(1),card,ink,24)

func clear_search():
	search=""
	lib_page=0
	go("Bibliothèque")

func cycle_group(groups):
	group_filter=groups[(groups.find(group_filter)+1)%groups.size()]
	fill_shelf()

func shift_lib(delta):
	lib_page+=delta
	fill_shelf()

func show_id(id):
	if id<0:
		a=demo(-1-id)
		edit_id=-1
		history.clear()
		future.clear()
		go("Atelier")
	else:
		selected=id
		go("Fiche")

func profile():
	var d=db.people[selected]
	view=stage(page,0,66,W,H*0.36)
	view.put(d,W/2,H*0.351,H*0.33,0)
	var y=67+H*0.36
	label(page,d.name,10,y,W-20,36,23,ink)
	label(page,"%s    %s    %s"%[d.nick,D.PERSONALITIES[d.personality],d.birthday],10,y+35,W-20,26,15,ink)
	field(page,d.group,"Nom de la collection",25,y+69,W-50,func(t): d.group=t; save())
	var stats=[]
	for k in d.stats: stats.append(k+" "+str(d.stats[k]))
	label(page,"  ·  ".join(stats) if stats else "Aucun record",9,y+115,W-18,30,13,ink)
	var actions=["Modifier","Dupliquer","Retirer des favoris" if d.fav else "Ajouter aux favoris","Partager","Photo","Corbeille"] if not d.trash else ["Restaurer"]
	for i in actions.size():
		btn(page,actions[i],18+i%2*(W-27)/2,y+152+int(i/2)*56,(W-27)/2-8,46,profile_action.bind(i),card,ink,15)
	btn(page,"Bibliothèque",W/2-111,H-62,222,48,go.bind("Bibliothèque"),accent,WHITE)

func profile_action(i):
	var d=db.people[selected]
	if d.trash: i=5
	match i:
		0,1:
			a=d.duplicate(true)
			edit_id=selected if i==0 else -1
			if i==1:
				a=Store.valid_avatar(a)
				a.name=a.name.left(17)+" copie"
				a.raw=""
			history.clear()
			future.clear()
			angle=0
			zoom=1
			go("Atelier")
		2:
			d.fav=not d.fav
			save()
			go("Fiche")
		3: go("Partage")
		4:
			cast.clear()
			go("Studio photo")
		5:
			d.trash=not d.trash
			save()
			selected=-1
			filter_by(0)

func navigate_back():
	match route:
		"Dressing": closet.back()
		"Atelier":
			if detail_mode=="colors": close_colors()
			elif detail_mode=="adjust": toggle_adjust()
			else: go("Accueil")
		"Fiche": go("Bibliothèque")
		"Partie": go("Arcade")
		"Importation": go("Réglages" if pending.has("people") else "Partage")
		"Accueil": get_tree().quit()
		_: go("Accueil")

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: navigate_back()
	if what==NOTIFICATION_APPLICATION_PAUSED and page: save()

func _input(event):
	if event is InputEventMouseButton and not event.pressed and photo_moved:
		photo_moved=false
	if event is InputEventScreenTouch:
		if event.pressed: touches[event.index]=event.position
		else: touches.erase(event.index)
	if event is InputEventScreenDrag:
		if touches.size()==2 and route=="Atelier" and touches.has(event.index):
			var other=touches.values()[0] if touches.keys()[0]!=event.index else touches.values()[1]
			var delta=event.position.distance_to(other)-touches[event.index].distance_to(other)
			zoom_by(delta/scale_ui/200.0)
		touches[event.index]=event.position
	if event is InputEventMouseMotion and event.button_mask&1 and touches.size()<2:
		var p=(event.position-position)/scale_ui
		if route=="Studio photo": move_photo(p)
		if route=="Atelier" and view.get_rect().has_point(p):
			angle+=event.relative.x/scale_ui*0.018
			model.rotation.y=angle

var pending={}
var qr_bytes=PackedByteArray()

func current():
	if selected<0 or selected>=db.people.size() or db.people[selected].trash:
		selected=-1
		for i in db.people.size():
			if not db.people[i].trash:
				selected=i
				break
	return db.people[selected] if selected!=-1 else demo(4)

func cycle_share(delta):
	var ids=[]
	for i in db.people.size():
		if not db.people[i].trash: ids.append(i)
	if ids.is_empty(): return
	selected=ids[posmod(ids.find(selected)+delta,ids.size())]
	go("Partage")

func sharing():
	var d=current()
	var y=76
	var panel1=glass(page,16,y,W-32,101,go.bind("Bibliothèque"))
	thumbnail(panel1,d,96,98)
	var many=active().size()>1
	var room=W-(244 if many else 154)
	label(panel1,d.name,97,8,room,42,20,ink,true,0)
	if many:
		for i in 2:
			btn(page,["‹","›"][i],W-124+50*i,y+26,45,46,cycle_share.bind(-1 if not i else 1),card,ink,23)
	label(panel1,"Bibliothèque   ›",97,44,room,40,15,ink,false,0)
	y+=111
	var x=W/2
	if native:
		var code="MP1:"+Marshalls.raw_to_base64(Store.encode(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE))
		qr_bytes=Marshalls.base64_to_raw(native.makeqr(code))
		var image=Image.new()
		if image.load_png_from_buffer(qr_bytes)==OK:
			var qr=TextureRect.new()
			qr.texture=ImageTexture.create_from_image(image)
			qr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			qr.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
			var edge=min(300,H-556)
			place(page,qr,x-edge/2,y,edge,edge)
			y+=edge+6
	else:
		var p=glass(page,x-70,y+22,140,130,func(): toast("QR disponible sur Android"))
		paint(p,"Partage",34,27,72,72,"24c998")
		label(page,"QR disponible dans l’application Android",10,y+157,W-20,48,15,ink)
		y+=215
	for i in 3:
		btn(page,["QR PNG",".miiplaza",".charinfo"][i],13+(W-20)/3*i,y,(W-20)/3-6,45,export_one.bind(i),card,ink,15)
	label(page,"Recevoir un Mii",10,y+58,W-20,38,19,ink)
	btn(page,"Scanner un QR",16,y+104,x-20,49,pick.bind("camera"),accent,WHITE)
	btn(page,"QR en image",x+5,y+104,x-21,49,pick.bind("image"),card,ink)
	btn(page,"Ouvrir un fichier",16,y+164,W-32,47,pick.bind("avatar"),card,ink)
	label(page,"Codes Plaza, 3DS et Wii U standards",12,y+219,W-24,29,14,ink,false)
	label(page,".charinfo conserve les traits compatibles uniquement",8,y+250,W-16,28,13,ink,false)
	btn(page,"Réglages et sauvegarde  ›",W/2-145,H-60,290,45,go.bind("Réglages"),card,ink,15)

func pick(kind):
	if native:
		native.pick(kind)
		return
	if kind=="music":
		var picker=FileDialog.new()
		picker.access=FileDialog.ACCESS_FILESYSTEM
		picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
		picker.filters=PackedStringArray(["*.mp3,*.ogg ; MP3 et Ogg Vorbis"])
		picker.file_selected.connect(func(path): import_music(path,path.get_file()); picker.queue_free())
		picker.canceled.connect(picker.queue_free)
		add_child(picker)
		picker.popup_centered_ratio()
		return
	if kind in ["camera","image"]:
		toast("Lecture de QR disponible sur Android")
		return
	var f=FileDialog.new()
	f.access=FileDialog.ACCESS_FILESYSTEM
	f.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	f.use_native_dialog=true
	f.file_selected.connect(func(path):
		var stream=FileAccess.open(path,FileAccess.READ)
		if stream and stream.get_length()<=5000000: received(kind,Marshalls.raw_to_base64(stream.get_buffer(stream.get_length())))
		else: toast("Fichier illisible ou trop volumineux"))
	add_child(f)
	f.popup_centered_ratio()

func import_music(path,title):
	var err=soundtrack.import_file(path,title)
	if err!="": return toast(err)
	db.settings.music=true
	soundtrack.set_enabled(true)
	save()
	if route=="Réglages": go(route)
	toast("Musique importée")

func default_music():
	if not soundtrack.reset(): return toast("Suppression impossible")
	go("Réglages")
	toast("Musique par défaut rétablie")

func received(kind,value):
	if kind=="music":
		var parts=value.split("\n",true,1)
		if parts.size()==2 and parts[0].get_file()=="plaza-incoming.audio":
			import_music(parts[0],parts[1])
			DirAccess.remove_absolute(parts[0])
		return
	if kind in ["error","info"]:
		toast(value)
		return
	var raw=Marshalls.base64_to_raw(value.trim_prefix("MP1:"))
	if kind=="backup":
		pending=Store.restore(raw.get_string_from_utf8())
	elif kind=="code":
		pending=Store.decode(raw.decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	else:
		pending=D.parse_char(raw) if raw.size()==88 else Store.decode(raw.get_string_from_utf8())
	if pending.is_empty():
		toast("Données invalides ou format non pris en charge")
		return
	go("Importation")

func preview_import():
	if pending.has("people"):
		label(page,"%d Mii à restaurer"%pending.people.size(),5,180,W-10,52,21,ink)
		label(page,"La sauvegarde remplacera la bibliothèque actuelle.",5,246,W-10,42,14,ink)
		btn(page,"Remplacer ma bibliothèque",26,312,W-52,51,restore_db,"de6358",WHITE)
	else:
		view=stage(page,0,96,W,H*0.49)
		view.put(pending,W/2,H*0.47,H*0.43,0)
		var dup=db.people.any(func(d): return Store.encode(d)==Store.encode(pending))
		label(page,pending.name,10,H*0.63,W-20,45,24,ink)
		label(page,"Déjà présent dans la bibliothèque" if dup else "Nouveau Mii",5,H*0.7,W-10,37,16,ink)
		btn(page,"Importer une copie" if dup else "Importer",32,H-143,W-64,51,accept_import,accent,WHITE)
	btn(page,"Annuler",32,H-76,W-64,48,navigate_back,card,ink)

func accept_import():
	a=pending.duplicate(true)
	edit_id=-1
	pending={}
	commit_avatar()

func restore_db():
	db=pending
	pending={}
	selected=-1
	cast.clear()
	a={}
	edit_id=-1
	history.clear()
	future.clear()
	thumbs.clear()
	save()
	go("Bibliothèque")

func export_one(id):
	var d=current()
	match id:
		0:
			if qr_bytes.size(): deliver("Mii-Plaza.png",qr_bytes,"image/png","share")
			else: toast("QR disponible dans l’application Android")
		1: deliver("Avatar.miiplaza",Store.encode(d).to_utf8_buffer(),"application/octet-stream","share")
		2: deliver("Avatar.charinfo",D.char_bytes(d),"application/octet-stream","share")

func deliver(filename,bytes,mime,op):
	if native: native.deliver(filename,mime,Marshalls.raw_to_base64(bytes),op)
	else:
		var f=FileAccess.open("user://"+filename,FileAccess.WRITE)
		if f:
			f.store_buffer(bytes)
			f.close()
			toast("Enregistré dans user://"+filename)
		else: toast("Écriture impossible")

func settings():
	var rows=[["Thème nocturne","dark"],["Effets sonores","sounds"],["Musique","music"],["Qualité 3D","quality"]]
	for i in rows.size():
		var pair=rows[i]
		var y=79+57*i
		var b=glass(page,17,y,W-34,51,setting.bind(pair[1]))
		label(b,pair[0],17,0,W-180,48,16,ink,true,0)
		var value=db.settings[pair[1]]
		var info=["Éco","Normal","Élevé"][int(value)] if i==3 else ("Oui" if value else "Non")
		panel(b,W-147,8,98,33,("245669" if dark else "d6f3ee") if value else ("243650" if dark else "e5edf1"),17)
		label(b,info,W-147,0,98,48,16,ink)
	for i in 7:
		var color=["108dce","775bd4","079777","ce557e","cf6228","375680","a17c35"][i]
		btn(page,"✓" if color==accent or (i==0 and accent in ["079fe3","069fe1"]) else ("★" if i==6 and db.points<20 else ""),21+i*(W-34)/7,312,(W-34)/7-7,41,set_accent.bind(i,color),color,WHITE,20)
	panel(page,17,367,W-34,119,card,19,3)
	label(page,soundtrack.title.left(33),27,368,W-54,30,17,ink)
	label(page,"MP3 ou Ogg Vorbis  ·  32 Mio maximum",27,395,W-54,27,13,ink,false)
	btn(page,"Importer une musique",25,428,W/2+12,47,pick.bind("music"),"0878ac",WHITE,15)
	var reset=btn(page,"Par défaut",W/2+45,428,W/2-70,47,default_music,card,ink,15)
	reset.disabled=not soundtrack.custom
	if reset.disabled: reset.modulate.a=0.52
	label(page,"Mii, tenues et records",10,490,W-20,40,18,ink)
	btn(page,"Sauvegarder",17,534,W/2-22,48,backup,card,ink)
	btn(page,"Restaurer",W/2+5,534,W/2-22,48,pick.bind("backup"),card,ink)
	btn(page,"Voir le projet sur GitHub",17,596,W-34,46,open_repo,card,ink,15)
	label(page,"Mii Plaza    ·    "+ProjectSettings.get_setting("application/config/version"),5,H-110,W-10,32,15,ink)
	label(page,"CorbetQ   ·   Timiimiimii   ·   Godot",5,H-76,W-10,29,14,ink,false)
	label(page,"Projet indépendant, sans affiliation à Nintendo",5,H-47,W-10,26,13,ink,false)

func open_repo():
	OS.shell_open("https://github.com/CorbetQ/Godot-Mii-3.5.2")

func backup():
	deliver("Plaza-sauvegarde.json",JSON.stringify(db).to_utf8_buffer(),"application/json","save")

func setting(k):
	if k=="quality": db.settings[k]=(int(db.settings[k])+1)%3
	else: db.settings[k]=not db.settings[k]
	save()
	go("Réglages")

func set_accent(i,c):
	if i>5 and db.points<20:
		toast("Le thème doré se débloque à 20 étoiles")
		return
	db.settings.accent=c
	save()
	go("Réglages")

var cast=[]
var who=0
var scene_id=0
var diorama
const Diorama=preload("res://scripts/diorama.gd")
var frame_id=0
var lighting=0
var effect=0
var sticker=false
var timer_on=false
var caption=""
var shot_size=1080
var photo_vp
var canvas
var photo_rect
var scene
var caption_label
var taking=false
var photo_tab=0
var photo_bar
var next_person=0

func add_actor(d):
	cast.append({"d":d.duplicate(true),"x":210.0,"y":365.0,"h":285.0,"angle":0.0})
	who=cast.size()-1

func arrange():
	var n=cast.size()
	for i in n:
		var row=1 if n>4 and i>=4 else 0
		var cols=n-4 if row else min(4,n)
		cast[i].x=420.0*(i%4+0.5)/cols
		cast[i].y=252 if n>4 and row==0 else 374
		cast[i].h=[0,303,272,236,190,164,164,158,156][n]
		cast[i].angle=0.14*(210-cast[i].x)/110

func studio():
	if cast.is_empty():
		add_actor(current())
		arrange()
	var wide=W>H
	var edge=min(W-26,H-393) if not wide else H-88
	var left=(W-edge)/2 if not wide else 14.0
	photo_rect=Rect2(left,73,edge,edge)
	panel(page,left-5,68,edge+10,edge+10,card,11,6)
	photo_vp=SubViewport.new()
	photo_vp.size=Vector2i(840,840)
	photo_vp.transparent_bg=true
	photo_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	page.add_child(photo_vp)
	canvas=place(photo_vp,Control.new(),0,0,420,420)
	canvas.scale=Vector2.ONE*2
	var screen=TextureRect.new()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.texture=photo_vp.get_texture()
	place(page,screen,left,73,edge,edge)
	photo_bar=place(page,Control.new(),edge+26 if wide else 9,72 if wide else edge+85,W-edge-36 if wide else W-18,H-76 if wide else H-edge-90)
	render_scene()
	draw_controls()
	btn(page,"Pivoter",W-100,16,86,42,turn_screen,card,ink,14)
	btn(page,"‹",left+7,83,42,42,select_photo_person.bind(-1),card,ink,22)
	btn(page,"›",left+edge-49,83,42,42,select_photo_person.bind(1),card,ink,22)

func turn_screen():
	if OS.get_name()=="Android": DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE if W<H else DisplayServer.SCREEN_PORTRAIT)
	else: get_window().size=Vector2i(get_window().size.y,get_window().size.x)

func render_scene():
	for n in canvas.get_children():
		canvas.remove_child(n)
		n.queue_free()
	scene=stage(canvas,0,0,420,420)
	scene.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	scene.vp.get_child(1).rotation_degrees.y=[-31,46,8][lighting]
	scene.vp.get_child(1).light_color=Color(["fff6e7","ffbb88","bbdcff"][lighting])
	for p in cast: scene.put(p.d,p.x,p.y,p.h,p.angle)
	diorama=null
	if scene_id!=5:
		diorama=Diorama.new()
		scene.vp.add_child(diorama)
		diorama.build(scene,scene_id,lighting)
	if effect and scene_id!=5: panel(canvas,0,0,420,420,["00000000","ffbf7433","4370eb30","ef639622"][effect],0)
	if frame_id:
		var frame=panel(canvas,0,0,420,420,"00000000",1,0,11)
		frame.get_theme_stylebox("panel").border_color=Color(["ffffff","fffaf7","f5c641","352e56"][frame_id])
	if sticker:
		for q in [Vector2(19,31),Vector2(350,331),Vector2(308,359)]: paint(canvas,"star",q.x,q.y,36,36,"ffcf34")
	caption_label=label(canvas,caption,16,366,388,46,25,WHITE)
	caption_label.add_theme_color_override("font_outline_color",Color("3c305c"))
	caption_label.add_theme_constant_override("outline_size",6)

	freeze_preview(scene.vp)

# The set is static. Redraw it on changes, not at screen refresh rate.
func freeze_preview(viewport):
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(viewport):
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func select_photo_person(delta):
	if taking: return
	var list=active()
	next_person=posmod(next_person+delta,list.size() if list else 8)
	cast[who].d=(list[next_person] if list else demo(next_person)).duplicate(true)
	render_scene()
	draw_controls()

func select_photo_tab(index):
	photo_tab=index
	draw_controls()

const SET_NAMES=["Plage","Parc","Ville","Studio","Espace","Transparent"]
const SET_THUMBS=[preload("res://art/set0.webp"),preload("res://art/set1.webp"),preload("res://art/set2.webp"),preload("res://art/set3.webp"),preload("res://art/set4.webp")]

func choose_set(id):
	if taking or id==scene_id: return
	if id==4 and db.points<5: return toast("Décor espace à 5 étoiles")
	scene_id=id
	render_scene()
	draw_controls()

func set_picker(w,step):
	var tw=(w-8)/3
	var h=step*1.5-7
	for i in 6:
		var on=scene_id==i
		var b=btn(photo_bar,"",7+i%3*tw,step+1+int(i/3)*step*1.5,tw-6,h,choose_set.bind(i),"ffe058" if on else card,ink,14,12)
		var pw=tw-18
		if i<5:
			var preview=TextureRect.new()
			preview.texture=SET_THUMBS[i]
			preview.mouse_filter=MOUSE_FILTER_IGNORE
			preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			place(b,preview,6,5,pw,h-27)
		else:
			for z in 40:
				panel(b,6+z%10*pw/10,5+int(z/10)*(h-27)/4,pw/10+0.5,(h-27)/4+0.5,"b6c8d6" if (z+int(z/10))%2 else "e5eef5",0)
		var title="Espace · 5 ★" if i==4 and db.points<5 else SET_NAMES[i]
		label(b,title,2,h-23,tw-10,23,14,INK if on else ink)
		if on:
			panel(b,8,7,23,23,"ffe058",12)
			label(b,"✓",8,7,23,23,15,INK)
			b.accessibility_name=title+", sélectionné"

func draw_controls():
	for n in photo_bar.get_children():
		photo_bar.remove_child(n)
		n.queue_free()
	var w=photo_bar.size.x
	var step=clampf((photo_bar.size.y-103)/4,49,68)
	var d=cast[who].d
	var controls=[
		"%d/%d  ·  %s"%[who+1,cast.size(),d.name.left(11)],"+ Ajouter","Retirer",
		SET_NAMES[scene_id],D.POSES[d.pose],D.MOODS[d.mood],
		["Jour","Soleil","Soir"][lighting],["Sans filtre","Chaud","Froid","Rosé"][effect],["Sans cadre","Blanc","Or","Indigo"][frame_id],
		"− Taille","+ Taille","Tourner","Étoiles "+("✓" if sticker else "–"),"3 s "+("✓" if timer_on else "–"),str(shot_size)+" px"]
	panel(photo_bar,1,1,w-2,step*4-3,"254469dc" if dark else "ffffffcb",18,3,1)
	for i in 3:
		var on=photo_tab==i
		btn(photo_bar,["Personnages","Décors","Effets"][i],7+i*(w-8)/3,6,(w-8)/3-6,step-8,select_photo_tab.bind(i),"ffe058" if on else card,INK if on else ink,16,15)
	if photo_tab==1: set_picker(w,step)
	var rows=[[[0,1,2],[4,5],[9,10,11]],[],[[6,7],[8,12],[13,14]]][photo_tab]
	for row in rows.size():
		var ids=rows[row]
		var tw=(w-8)/ids.size()
		for j in ids.size():
			var id=ids[j]
			var txt=controls[id]
			if id in [3,4,5,6,7,8]: txt=["Fond","Pose","Humeur","Lumière","Filtre","Cadre"][id-3]+" · "+txt
			var b=btn(photo_bar,txt,7+j*tw,(row+1)*step+1,tw-6,step-8,photo_action.bind(id),card,ink,14,14)
			if (id==2 and cast.size()==1) or (id==7 and scene_id==5):
				b.disabled=true
				b.modulate.a=0.5
	field(photo_bar,caption,"Texte de la photo",5,step*4+4,w-10,func(t): caption=t; caption_label.text=t)
	btn(photo_bar,"Photo PNG",4,step*4+52,w/2-8,47,capture.bind("photo"),accent,WHITE)
	btn(photo_bar,"Partager",w/2+4,step*4+52,w/2-8,47,capture.bind("share"),card,ink)

func photo_action(id):
	if taking: return
	var p=cast[who]
	match id:
		0: who=(who+1)%cast.size()
		1:
			if cast.size()==8: return toast("8 Mii maximum")
			var list=active()
			next_person+=1
			add_actor(list[next_person%list.size()] if list else demo(next_person))
			arrange()
		2:
			if cast.size()>1:
				cast.remove_at(who)
				who=0
				arrange()
		4: p.d.pose=(int(p.d.pose)+1)%4
		5: p.d.mood=(int(p.d.mood)+1)%5
		6: lighting=(lighting+1)%3
		7: effect=(effect+1)%4
		8: frame_id=(frame_id+1)%4
		9,10: p.h=clampf(p.h+(-20 if id==9 else 20),70,450)
		11: p.angle+=PI/8
		12: sticker=not sticker
		13: timer_on=not timer_on
		14: shot_size=2160 if shot_size==1080 else 1080
	if id not in [0,13,14]: render_scene()
	draw_controls()

var photo_moved=false
func move_photo(pos):
	if not photo_rect.has_point(pos) or taking: return
	photo_moved=true
	scene.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	var p=cast[who]
	var q=(pos-photo_rect.position)/photo_rect.size*420
	p.x=q.x
	p.y=clampf(q.y+p.h/2,50,430)
	if diorama: diorama.position_actor(who,p.x,p.y)
	else: scene.actors[who].position=Vector3((p.x-210)/100,(210-p.y)/100,p.y/100)

func capture(op):
	if taking: return
	taking=true
	var start=page
	if timer_on:
		for i in [3,2,1]:
			toast("Photo dans %d…"%i)
			await get_tree().create_timer(1).timeout
			if not is_instance_valid(start) or start!=page:
				taking=false
				return
	render_scene()
	photo_vp.size=Vector2i.ONE*shot_size
	canvas.scale=Vector2.ONE*shot_size/420.0
	scene.vp.size=photo_vp.size
	scene.vp.msaa_3d=Viewport.MSAA_DISABLED
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(start) and start==page:
		var bytes=photo_vp.get_texture().get_image().save_png_to_buffer()
		photo_vp.size=Vector2i(840,840)
		canvas.scale=Vector2.ONE*2
		render_scene()
		deliver("Plaza-%d.png"%int(Time.get_unix_time_from_system()),bytes,"image/png",op)
	taking=false

const Games=preload("res://scripts/arcade.gd")
var game_id=0
var level=0
var music_time=0.0
var note=0

func arcade():
	var wide=W>H
	var side=(W-50)/3 if wide else W-40
	var hh=H-170 if wide else (H-275)/3
	btn(page,"Pivoter",W-100,16,86,42,turn_screen,card,ink,14)
	for i in 3:
		var b=glass(page,20+i*(side+5) if wide else 20,79 if wide else 90+i*(hh+11),side,hh,open_game.bind(i),22)
		panel(b,7,7,side-14,hh-15,Color(TINT[i+2]).lightened(0.83),17)
		var pic=paint(b,["Bibliothèque","Atelier","Arcade"][i],16 if not wide else side/2-36,hh/2-38 if not wide else 21,72,72,TINT[i+2])
		var x=94 if not wide else 0
		var y=hh/2-44 if not wide else 103
		label(b,Games.NAMES[i],x,y,side-x,36,19,INK)
		label(b,["Trouve le portrait","Associe les paires","Glisse et attrape"][i],x,y+41,side-x,28,15,INK,false)
	label(page,"%d étoiles   •   Meilleurs scores par niveau"%db.points,8,H-82,W-16,40,16,ink)
	if not wide: label(page,"5   Espace      10   Nœud      20   Thème or",4,H-131,W-8,41,14,ink,false)

func open_game(i):
	game_id=i
	go("Partie")

func difficulty(i):
	level=i
	go("Partie")

func play():
	var game=Games.new()
	page.add_child(game)
	game.open(self,game_id,level)

var sounds={}
func tone(f,music=false):
	if not music and not db.settings.sounds: return
	var id=str(f)+str(music)
	if not sounds.has(id):
		var sample=AudioStreamWAV.new()
		sample.mix_rate=22050
		sample.format=AudioStreamWAV.FORMAT_16_BITS
		var n=13500 if music else 2050
		var raw=PackedByteArray()
		raw.resize(n*2)
		for i in n:
			var t=float(i)/22050
			var env=min(1.0,i/99.0)*pow(1.0-float(i)/n,3)
			raw.encode_s16(i*2,int(5000*env*(sin(TAU*f*t)+0.23*sin(TAU*f*2*t))))
		sample.data=raw
		sounds[id]=sample
	var player=AudioStreamPlayer.new()
	add_child(player)
	player.stream=sounds[id]
	player.volume_db=-9 if music else -3
	player.finished.connect(player.queue_free)
	player.play()

func _process(dt):
	if soundtrack.enabled!=db.settings.music: soundtrack.set_enabled(db.settings.music)
	if db.settings.music and not soundtrack.stream:
		music_time-=dt
		if music_time<=0:
			tone([392,494,587,740,659,494,440,523,659,784,659,523,440,392,330,294][note%16],true)
			music_time=0.52 if note%4==3 else 0.32
			note+=1
