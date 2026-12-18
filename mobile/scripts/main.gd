extends Control
const D=preload("res://scripts/avatar_data.gd")
const Portrait=preload("res://scripts/portrait.gd")
const Reveal=preload("res://scripts/reveal.gd")
const Stage=preload("res://scripts/stage.gd")
const Paint=preload("res://scripts/painting.gd")
const Bold=preload("res://art/Bold.ttf")
const Regular=preload("res://art/Regular.ttf")
const WHITE="ffffff"
const BLUE="069fe1"
const INK="222934"
var RED="e41c36"
var muted_theme="ffe7eb"
var tab_tint="bd142e"
var visuals=preload("res://scripts/console_visuals.gd").new()
var experience=preload("res://scripts/experience.gd").new()
var safe_area=Rect2()
var split_layout=false
var surface="f1f3f5"
var contrast=false
var reading=false
var canvas_color="fcfcfd"
var hub=preload("res://scripts/hub.gd").new()
var running_game
const PART_ICONS=["face","hair","brows","eyes","nose","mouth","glasses","body"]
var page
var view
var W=432.0
var H=900.0
var scale_ui=1.0
var route=""
var dark=false
const Options=preload("res://scripts/options.gd")
var prefs=preload("res://scripts/preferences.gd").new()
var db={"version":1,"looks":[],"people":[],"draft":{},"scores":{},"points":0,"settings":Options.DEFAULTS.duplicate()}
var native
var insets=PackedInt32Array()
var face_creator=preload("res://scripts/face2mii.gd").new()
var updates=preload("res://scripts/updates.gd").new()
var accent=BLUE
var card="ffffff"
var ink=INK
var selected=-1
var menu = {}
var performance=preload("res://scripts/performance.gd").new()
var reaction=0
var closet=preload("res://scripts/wardrobe.gd").new()
var soundtrack=preload("res://scripts/soundtrack.gd").new()
const Creator=preload("res://scripts/creator.gd")
var modules={}
var duo=preload("res://scripts/duo.gd").new()
var life=preload("res://scripts/life.gd").new()

func add_module(module,routes):
	for dst in routes:
		modules[dst]=module
		menu[dst]=module.draw.bind(self)

func _ready():
	hub.ui=self
	var saved=Store.load_db()
	if saved: db=saved
	selected=db.get("selected",-1)
	experience.init(self)
	add_child(soundtrack)
	apply_preferences()
	setup_modules()
	if Engine.has_singleton("Plaza"):
		native=Engine.get_singleton("Plaza")
		experience.configure()
		# Wait for the next Godot frame. A document picker can return before the GL surface resumes.
		native.connect("received",received,CONNECT_DEFERRED)
	add_child(updates)
	updates.setup(self)
	resize_ui()
	get_viewport().size_changed.connect(resize_ui)
	go("Ma Plaza" if db.settings.live else "Accueil")
	if OS.get_environment("PLAZA_SHOT")!="": shots()

func setup_modules():
	menu={"Créer":hub.create,"Outils":prefs.tools.bind(self),"Choisir un Mii":library,"Face2Mii":face_creator.draw.bind(self),"Mises à jour":updates.draw,"Animations":performance.build,"Atelier":editor,"Dressing":closet.build,"Bibliothèque":library,"Fiche":profile,"Partage":sharing,"Réglages":settings,"Importation":preview_import,"Studio photo":studio,"Arcade":arcade,"Partie":play}
	add_module(preload("res://scripts/style_room.gd").new(),["Style"])
	modules.Style.ui=self
	add_module(preload("res://scripts/couture.gd").new(),["Couture"])
	add_module(preload("res://scripts/animation_share.gd").new(),["QR animation"])
	add_module(Creator.new(),["Fusion","Poses"])
	add_module(preload("res://scripts/cinema.gd").new(),["Cinéma"])
	add_module(preload("res://scripts/party.gd").new(),["Mii Party","Qui est-ce ?"])
	add_module(preload("res://scripts/memes.gd").new(),["Mèmes"])
	add_module(preload("res://scripts/screen_reader.gd").new(),["Console2Mii"])
	add_module(preload("res://scripts/local_share.gd").new(),["Wi-Fi local"])
	add_module(preload("res://scripts/pass.gd").new(),["PlazaPass"])
	add_module(duo,["Entre amis","Voisins","Souvenirs","Défis"])
	add_module(life,["Ma Plaza","Maison","Caractère","Journal","Collection"])

# All positions are in surface pixels. Insets may already be included in
# the safe rectangle, or clipped out of the window on older Android versions.
static func content_rect(s,safe,bars,cutouts):
	if safe.size.x<1 or safe.size.y<1: safe=Rect2(Vector2.ZERO,s)
	var top=safe.position.y
	var bottom=safe.end.y
	if bars.size()==4 and absf(bars[0]-s.x)<2 and absf(bars[1]-s.y)<2:
		top=maxf(top,bars[2])
		bottom=minf(bottom,s.y-bars[3])
	if s.y>s.x:
		for cut in cutouts:
			if cut.position.y<=s.y*0.12: top=maxf(top,cut.end.y)
		top+=ceilf(s.x/432.0*6.0)
	if top>=bottom: return safe
	return Rect2(safe.position.x,top,safe.size.x,bottom-top)

func resize_ui(previous=Rect2()):
	var s=get_viewport_rect().size
	var safe=Rect2(Vector2.ZERO,s)
	if OS.get_name()=="Android":
		safe=safe.intersection(Rect2(DisplayServer.get_display_safe_area()))
		safe=content_rect(s,safe,insets,DisplayServer.get_display_cutouts())
	if route=="Partie" and is_instance_valid(running_game) and running_game.playing:
		# A changed inset or window size must not rebuild a live round.
		scale_ui=minf(safe.size.x/W,safe.size.y/H)
		scale=Vector2.ONE*scale_ui
		position=safe.get_center()-size*scale_ui*0.5
		return
	safe_area=safe
	layout_for_route()
	if page and not safe.is_equal_approx(previous): refresh_size.call_deferred()

func layout_for_route():
	var safe=safe_area
	if not safe.has_area(): return
	var landscape=safe.size.x>safe.size.y
	var editor_wide=landscape and route in ["Atelier","Dressing","Studio photo","Arcade","Partie","Animations"]
	split_layout=not editor_wide and safe.size.x/safe.size.y>0.88
	if split_layout:
		var factor=minf(safe.size.x/746.0,safe.size.y/766.0)
		var width=clampf(safe.size.x/factor*0.54,432,570)
		safe.position.x+=safe.size.x-width*factor
		safe.size.x=width*factor
	var retractable=db.settings.collapse and hub.has_bar() and safe.size.x<=safe.size.y
	# Keep the minimum usable page height when the grip is shown. Both
	# states use the same scale so the tab labels stay in the same place.
	var allowance=hub.GRIP_HEIGHT if retractable else 0
	scale_ui=min(safe.size.x/432.0,safe.size.y/(766.0+allowance))
	if safe.size.x>safe.size.y: scale_ui=min(safe.size.x/780.0,safe.size.y/432.0)
	scale=Vector2.ONE*scale_ui
	position=safe.position
	size=safe.size/scale_ui
	W=size.x
	H=size.y-(allowance if experience.unfolded else 0)

func refresh_size():
	if route=="Partie" and is_instance_valid(running_game) and running_game.playing: return
	go(route)

func place(parent,node,x,y,w,h):
	if node is TextureRect and node.get_script()==null: visuals.sprite(node,w,h)
	if node is ColorPickerButton: visuals.skin.picker(self,node)
	parent.add_child(node)
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	return node

func paint(parent,id,x,y,w,h,c=WHITE):
	var p=Paint.new(id,c)
	p.dark=dark
	p.primary=Color(RED)
	if id=="portrait_stage" and db.settings.console:
		p.plain_stage=db.settings.console in [8,9]
		p.stage_color=Color(surface)
		visuals.skin.tone(self,p,surface,w,h,visuals.skin.Role.STAGE)
	return place(parent,p,x,y,w,h)

func style(c,r=20,shadow=0,border=0):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(c)
	if visuals.pixels():
		r=2 if r>0 else 0
		s.anti_aliasing=false
		shadow=0
		if border: border=2
	s.set_corner_radius_all(r)
	s.shadow_size=shadow
	s.shadow_offset=Vector2(0,shadow*0.52)
	s.shadow_color=Color("06122129" if dark else "1a254717")
	s.set_border_width_all(border)
	s.border_color=Color("4b5260" if dark else "e0e4e9")
	visuals.skin.box(s,r,shadow,border)
	return s

func panel(parent,x,y,w,h,c=WHITE,r=20,shadow=0,border=0):
	var n=Panel.new()
	n.mouse_filter=MOUSE_FILTER_IGNORE
	n.add_theme_stylebox_override("panel",style(c,r,shadow,border))
	if r==0 and c==canvas_color:
		visuals.skin.tone(self,n,c,w,h,visuals.skin.Role.PAPER)
	elif r==0 and c==RED:
		visuals.skin.tone(self,n,c,w,h,visuals.skin.Role.HEADER)
	elif r>0 and (border or shadow or w>80):
		visuals.skin.tone(self,n,c,w,h)
	return place(parent,n,x,y,w,h)

func legible_on(color,preferred=WHITE):
	var luminance=Color(color).srgb_to_linear().get_luminance()
	var fg=Color(preferred).srgb_to_linear().get_luminance()
	if (maxf(fg,luminance)+0.05)/(minf(fg,luminance)+0.05)>=4.5: return Color(preferred)
	return Color.BLACK if luminance>0.179 else Color.WHITE

func type_size(fs,height):
	if fs>=13 and fs<=21 and height>=22:
		return maxi(fs,mini(maxi(fs,15)+(2 if reading else 0),int(height*0.78)))
	return fs

func focus_ring(radius,background):
	var ring=style("00000000",radius)
	ring.set_border_width_all(3)
	ring.border_color=legible_on(background,visuals.skin.marker)
	ring.draw_center=false
	return ring

func label(parent,txt,x,y,w,h,fs=16,c=INK,bold=true,align=1):
	var l=Label.new()
	l.text=str(txt)
	if parent is Button and parent.accessibility_name.is_empty() and l.text!="✓": parent.accessibility_name=l.text
	l.mouse_filter=MOUSE_FILTER_IGNORE
	l.horizontal_alignment=align
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.clip_text=true
	var font=visuals.PIXEL if visuals.pixels() else (Bold if bold else Regular)
	l.add_theme_font_override("font",font)
	if visuals.pixels(): fs=mini(int(fs*1.28),maxi(fs,int(h*0.91)))
	fs=type_size(fs,h)
	while fs>13 and font.get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w: fs-=1
	l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(c))
	return place(parent,l,x,y,w,h)

func btn(parent,txt,x,y,w,h,action,c=WHITE,fg=INK,fs=16,r=12):
	var b=Button.new()
	b.focus_mode=FOCUS_ALL
	b.accessibility_name={"↶":"Annuler la modification","↷":"Rétablir la modification","‹":"Précédent","›":"Suivant","−":"Diminuer","+":"Augmenter"}.get(txt,txt)
	b.text=txt
	b.clip_text=true
	var font=visuals.PIXEL if visuals.pixels() else Bold
	b.add_theme_font_override("font",font)
	if visuals.pixels(): fs=mini(int(fs*1.22),maxi(fs,int(h*0.91)))
	fs=type_size(fs,h)
	while fs>13 and font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w-4: fs-=1
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size",fs)
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var bg=Color(c)
		var front=Color(fg)
		var fill=bg.darkened(0.08) if state.ends_with("pressed") else bg
		if state.ends_with("pressed") and bg==Color(card): fill=Color(visuals.skin.pressed)
		if fill.a>0.95: front=legible_on(fill,fg)
		var s=style(fill,r,3 if not state.ends_with("pressed") and bg.a>0 else 0,1 if bg==Color(card) else 0)
		if visuals.pixels() and bg.a>0.95 and state!="focus":
			s.set_border_width_all(2)
			s.border_width_bottom=4
			s.border_color=Color(visuals.skin.edge)
			s.anti_aliasing=false
		if contrast and bg in [Color(card),Color(surface)]:
			s.set_border_width_all(2)
			s.border_color=Color("c4d2e6" if dark else "53627a")
		if state=="disabled": front.a=0.63
		if state=="focus":
			s=focus_ring(r,bg if bg.a>0.95 else Color(card))
		s.content_margin_left=1
		s.content_margin_right=1
		s.content_margin_top=1
		s.content_margin_bottom=1
		b.add_theme_stylebox_override(state,s)
		b.add_theme_color_override("font_"+("color" if state=="normal" else state+"_color"),front)
	visuals.skin.tone(self,b,c,w,h)
	b.pivot_offset=Vector2(w,h)/2
	if db.settings.motion: b.button_down.connect(func(): b.scale=Vector2.ONE*0.96)
	b.button_up.connect(func(): b.scale=Vector2.ONE)
	b.pressed.connect(func(): experience.signal_press(txt,Color(c)==Color(accent)); action.call())
	return place(parent,b,x,y,w,h)

var thumb
func thumb_texture():
	if not thumb:
		thumb=GradientTexture2D.new()
		thumb.width=24
		thumb.height=24
		thumb.fill=GradientTexture2D.FILL_RADIAL
		thumb.fill_from=Vector2(0.5,0.5)
		thumb.fill_to=Vector2(1.0,0.5)
		var gradient=Gradient.new()
		gradient.offsets=PackedFloat32Array([0.0,0.55,0.62,0.86,0.95,1.0])
		gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(visuals.skin.marker),Color(visuals.skin.marker),Color(Color(visuals.skin.marker),0.),Color(Color(visuals.skin.marker),0.)])
		thumb.gradient=gradient
	return thumb

func style_slider(bar,half_height=3):
	bar.add_theme_stylebox_override("slider",style(visuals.skin.line,4))
	bar.get_theme_stylebox("slider").content_margin_top=half_height
	bar.get_theme_stylebox("slider").content_margin_bottom=half_height
	for state in ["grabber_area","grabber_area_highlight"]: bar.add_theme_stylebox_override(state,style(visuals.skin.marker,4))
	for state in ["grabber","grabber_highlight"]: bar.add_theme_icon_override(state,thumb_texture())

func stage(parent,x,y,w,h,quality=db.settings.quality):
	var v=Stage.new()
	parent.add_child(v)
	v.position=Vector2(x,y)
	v.setup(w,h,[1.0,1.65,2.2][int(quality)],int(quality))
	# Map the 240-line reference raster to a 432-point phone. Keep the
	# backing size of offscreen atlases and export targets independent.
	if v.console==4 and minf(w,h)>144 and v.get_viewport()==get_viewport():
		v.vp.size=Vector2i((v.size*(240.0/432.0)).round())
	if quality==2 and db.settings.smooth and db.settings.console not in [1,2,3,4,8]: v.vp.msaa_3d=Viewport.MSAA_4X
	return v

func go(dst,returning=false):
	if route=="Partage": model_share.leave()
	if prefs.bench.running: prefs.bench.stop()
	if route in ["Réglages","Choisir un Mii"] and dst not in ["Réglages","Choisir un Mii"]: prefs.inspector.select(-1)
	if is_instance_valid(hub.dialog): hub.close_dialog()
	if route=="Partie" and is_instance_valid(running_game):
		running_game=null
		resize_ui(Rect2(position,size*scale_ui))
	if dst=="Réglages" and route not in ["Réglages","Importation","Outils","Choisir un Mii"] and not returning: prefs.section=""
	if dst=="Outils" and route=="Accueil": prefs.reset_guide()
	if route=="Choisir un Mii" and dst!=route: restore_filters()
	hub.change_page(dst)
	if route=="Importation" and dst!=route:
		pending={}
		import_qr=false
	if route=="Face2Mii" and dst!=route: face_creator.release(self)
	if route in modules and dst!=route: modules[route].leave()
	if is_instance_valid(toast_node): toast_node.queue_free()
	if dst=="Partage" and route!=dst:
		share_tab=1 if inbox_requested else 0
		console_tab=false
	if route=="Partage" and dst!="Partage": clear_qr()
	inbox_requested=false
	route=dst
	if OS.get_name()=="Android" and not db.settings.rotate and dst not in ["Atelier","Dressing","Studio photo","Arcade","Partie","Animations"] and W>H: DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)
	if not (dst=="Partie" and is_instance_valid(running_game)): layout_for_route()
	RED=experience.BASE[db.settings.theme]
	dark=db.settings.dark or db.settings.console==8
	contrast=db.settings.contrast
	reading=db.settings.reading
	ink="f7f8fb" if dark else INK
	card="242934" if dark else WHITE
	canvas_color="131822" if dark else "f3f6fa"
	surface="303744" if dark else "f1f3f5"
	if contrast:
		ink=WHITE if dark else "060b13"
		canvas_color="02050c" if dark else "e9eef5"
		card="141b26" if dark else WHITE
	visuals.theme()
	# Extend the dock colour behind Android's gesture area. Keep all touch
	# targets inside the safe rectangle, even on edge-to-edge displays.
	var has_dock=W<=H and hub.has_bar()
	var bottom=card if has_dock and (not db.settings.collapse or experience.unfolded) else canvas_color
	RenderingServer.set_default_clear_color(Color(bottom))
	if native:
		native.navigationtheme(dark,"#"+Color(bottom).to_html(false))
		if native.has_method("cameratheme"): native.cameratheme("#"+RED,db.settings.console)
	muted_theme=Color(card).lerp(Color(RED),0.23 if dark else 0.095).to_html(false)
	tab_tint=Color(RED).lightened(0.61).to_html(false) if dark else Color(RED).darkened(0.13).to_html(false)
	accent=RED if db.settings.accent in ["079fe3","069fe1","e41c36"] else db.settings.accent
	if db.settings.console: accent=RED
	if db.settings.console==8: tab_tint=ink
	if db.settings.console==9: tab_tint="44f5e1" if dark else "006e85"
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	view=null
	page=place(self,Control.new(),0,0,W,size.y)
	visuals.page_filter()
	panel(page,0,0,W,size.y,canvas_color,0)
	var minimal=db.settings.console in [8,9]
	var header=canvas_color if minimal else RED
	if position.y>0: panel(page,0,-position.y/scale_ui,W,position.y/scale_ui+1,header,0)
	if split_layout: experience.sidebar((position.x-safe_area.position.x)/scale_ui)
	if dst=="Atelier" and visuals.editor.enabled(self): editor()
	elif dst=="Accueil": hub.home()
	else:
		var head=panel(page,0,0,W,66,header,0)
		if minimal: visuals.skin.tone(self,head,header,W,66,visuals.skin.Role.HEADER)
		btn(page,"‹",14,11,45,44,navigate_back,card if minimal else WHITE,ink if minimal else INK,30).accessibility_name="Retour"
		var heading=Games.NAMES[game_id] if dst=="Partie" else dst
		if dst=="Réglages" and prefs.section: heading=prefs.section
		if dst=="Créer": heading="Créer un Mii"
		if dst=="Outils": heading="Tous les outils"
		if dst=="Atelier": heading="Atelier · "+CATS[cat]
		label(page,heading,110,5,W-220,56,24,ink if minimal else WHITE)
		if dst in ["Créer","Outils","Bibliothèque","Partage","Réglages","Fiche","Importation","Mises à jour"]:
			var top_home=btn(page,"",W-60,11,45,44,go.bind("Accueil"),card if minimal else WHITE)
			top_home.accessibility_name="Accueil"
			symbol(top_home,"home",9,8,27,tab_tint if minimal else RED)
		if menu.has(dst): menu[dst].call()
		if has_dock: hub.dock()
	if hub.moving_from>=0 or not db.settings.motion or not db.settings.effects: return
	if not has_dock:
		page.position.y=8.0
		page.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(page,"position:y",0.0,0.17)
	page.modulate.a=0.28
	page.create_tween().tween_property(page,"modulate:a",1.0,0.12)

func symbol(parent,id,x,y,side,tint=""):
	var icon=TextureRect.new()
	icon.texture=load("res://art/rouge/"+id+".svg")
	icon.self_modulate=Color(tint if tint!="" else (WHITE if dark else RED))
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=MOUSE_FILTER_IGNORE
	return place(parent,icon,x,y,side,side)

func switch_icon(b,x,y,on):
	panel(b,x,y,46,26,accent if on else (Color(ink).lerp(Color(card),0.44)),13)
	panel(b,x+(23 if on else 3),y+3,20,20,WHITE,10,1)

func highlight(button):
	button.accessibility_description="Sélectionné"
	for state in ["normal","hover","pressed","hover_pressed"]:
		var s=button.get_theme_stylebox(state).duplicate()
		s.border_color=Color(visuals.skin.indicator if db.settings.console==4 else visuals.skin.marker)
		s.set_border_width_all(4 if db.settings.console==4 else 3)
		button.add_theme_stylebox_override(state,s)

func tab(parent,txt,x,y,w,h,action,on,vertical=false):
	var strong=on and db.settings.console!=0
	var b=btn(parent,txt,x,y,w,h,action,RED if strong else (muted_theme if on else card),WHITE if strong else (tab_tint if on else ink),14)
	if on:
		var mark=visuals.skin.indicator if strong else RED
		if vertical: panel(b,2,3,4,h-7,mark,2)
		else: panel(b,(w-32)/2,h-7,32,3,mark,2)
		b.accessibility_name=txt+", sélectionné"
	return b

func edit_featured():
	if db.draft:
		if a!=db.draft or edit_id!=int(db.get("draft_index",-1)):
			a=db.draft.duplicate(true)
			begin_editor(1)
			edit_id=int(db.get("draft_index",-1))
			if edit_id>=db.people.size(): edit_id=-1
			history.clear()
			future.clear()
		go("Atelier")
	elif not active().is_empty():
		current()
		profile_action(0)
	else:
		new_avatar(demo(4).name)

func react(host):
	var animator=host.animate()
	animator.play(reaction%animator.NAMES.size())
	reaction+=1

func open_tool(dst):
	if dst=="Couture":
		modules.Couture.direct=true
		open_dressing()
		go("Couture")
	elif dst=="Face2Mii": face_creator.start(self)
	else: go(dst)

func open_dressing():
	if a.is_empty() or not db.draft or db.draft!=a or edit_id!=int(db.get("draft_index",-1)):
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
	set_preference(k,not db.settings[k],"Accueil")

func glass(parent,x,y,w,h,callback,r=12):
	return btn(parent,"",x,y,w,h,callback,card,ink,16,r)

func demo(i):
	var d=D.fresh([1,6,4,2,0,5,3,7][i%8])
	classic(d,i)
	return d

# Only new creations opt into the new collection. Existing and imported
# portraits keep every underlying console trait until that part is edited.
func starter(i):
	var d=demo(i)
	d.island_face=d.face+1
	d.island_eye=d.eye+1
	d.island_brow=d.brow+1
	d.island_nose=d.nose+1
	d.island_mouth=d.mouth+1
	d.glasses3d=d.glasses
	d.glasses=0
	d.makeup=0
	d.legacy_hair=IslandHair.catalog().AllLegacy.find(float(d.hair))+1
	if not d.legacy_hair: d.island_hair=1
	preload("res://scripts/island_clothes.gd").select(d.outfit,0,1)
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
const EditorCatalog=preload("res://scripts/editor_catalog.gd")
const Island=preload("res://scripts/island.gd")
const IslandHair=preload("res://scripts/island_hair.gd")
const REAR_VIEW=["island_back","hair_pin","hair_part"]
const FEATURES={
"island_hair":["Modernes",IslandHair.SHAVED,"MiiHairAll"],"legacy_hair":["Rétro",129,"MiiHairAllLegacy"],
"island_front":["Franges",83,"MiiHairFront"],"island_back":["Nuques",58,"MiiHairBack"],
"hair_pin":["Position",12,"MiiHairBack"],"hair_part":["Attaches",25,"MiiHairParts"],
"island_face":["Formes",16,"MiiHead"],"wrinkle_up":["Front",8,"WrinkleUpper"],"wrinkle_low":["Joues",14,"WrinkleLower"],"blush3d":["Fard",10,"MakeLower"],
"island_eye":["Yeux",80,"Eye"],"lash":["Cils",6,"EyelashUpper"],"lid":["Plis",4,"EyelidUpper"],"sparkle":["Reflets",9,"Highlight"],
"hide_eyeshadow":["Fard",1,["Avec fard","Transparent"]],
"island_brow":["Formes",42,"Eyebrow"],"island_nose":["Nez",31,"MiiNose"],"island_mouth":["Bouche",55,"Mouth"],
"island_stache":["Moustache",15,"Mustache"],"stubble3d":["Duvet",14,"BeardShort"],
"hair_tone":["Nuances",5,["Unie","Pointes","Frange","Moitié","Racines","Nuque"]],
"ears":["Oreilles",4,["Sans","Classiques","Rondes","Pointues","Carrées"]],
"island_beard":["Barbe",13,"IslandBeard"],
"glasses3d":["Lunettes",19,"IslandFrames"],
"glass_tint":["Verres",3,["Clairs","Fumés","Soleil","Opaques"]],
"flip":["Miroir",1,["Normal","Inversé"]],"mole":["Grain",1,["Sans","Avec"]],
"height":["Taille",127],"weight":["Corpulence",127],"shirt":["Tenue",11],
"pose":["Pose",3,D.POSES],"mood":["Expression",4,D.MOODS],"personality":["Caractère",5,D.PERSONALITIES]}
const LIMITS={"size":["Taille",8],"tall":["Étirement",6],"gap":["Écart",12],"rot":["Rotation",11],"y":["Hauteur",18],"x":["Position",16]}
const PALETTES={"eyeshadow":D.EYES,"tips":D.HAIR,"skin":D.SKIN,"hair_color":D.HAIR,"iris":D.EYES,"brow_color":D.HAIR,"lip":D.LIPS,"frame":D.HAIR,"beard_color":D.HAIR,"color":D.COLORS}
var a={}
var history=[]
var future=[]
var locked=[]
const TABS=[
	["island_face","ears","blush3d","wrinkle_up","wrinkle_low"], ["island_hair","legacy_hair"],
	["island_brow"], ["island_eye","lash","lid","sparkle","hide_eyeshadow"], ["island_nose"],
	["island_mouth","island_stache"], ["glasses3d","glass_tint","island_beard","stubble3d","mole"],
	["height","pose","mood"], ["personality"]]
const ADJUST={
	"island_eye":["eye_size","eye_tall","eye_gap","eye_rot","eye_y"],
	"island_brow":["brow_size","brow_tall","brow_gap","brow_rot","brow_y"],
	"island_nose":["nose_size","nose_y"],"island_mouth":["mouth_size","mouth_tall","mouth_y"],
	"island_stache":["stache_size","stache_y"],"glasses3d":["glass_size","glass_y"],
	"mole":["mole_size","mole_x","mole_y"],"height":["height","weight"]}
var last_feature={}
var hair_tabs={}
var last_page={}
var preview_turn
var detail_mode=""
var prior_mode=""
var color_page=0
var cat=3
var key="island_eye"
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

func celebrate(parent,at,span,hearts=false):
	if db.settings.motion:
		preload("res://scripts/celebration.gd").new().begin(parent,at,span,hearts)

func toast(txt):
	if is_instance_valid(toast_node): toast_node.queue_free()
	var top=13 if route in ["Dressing","Atelier","Studio photo"] else H-139
	toast_node=panel(self,13,top,W-26,48,visuals.skin.deep,19,6)
	label(toast_node,txt,6,0,W-38,48,14,WHITE)
	var t=toast_node.create_tween()
	t.tween_interval(1.7)
	t.tween_property(toast_node,"modulate:a",0,0.22)
	t.tween_callback(toast_node.queue_free)

func field(parent,txt,hint,x,y,w,action,n=24):
	var e=LineEdit.new()
	e.text=txt
	e.placeholder_text=hint
	e.accessibility_name=hint
	e.max_length=n
	e.add_theme_font_override("font",visuals.PIXEL if visuals.pixels() else Regular)
	e.add_theme_font_size_override("font_size",18 if reading else 16)
	e.add_theme_color_override("font_color",Color(ink))
	e.add_theme_color_override("font_placeholder_color",Color(ink if contrast else ("bfcde0" if dark else "566377")))
	e.add_theme_color_override("caret_color",Color(visuals.skin.marker))
	e.add_theme_color_override("selection_color",Color(Color(visuals.skin.marker),0.32))
	visuals.skin.tone(self,e,card,w,41)
	var bg=style(card,12,2,1)
	bg.content_margin_left=11
	if contrast: bg.border_color=Color(ink)
	e.add_theme_stylebox_override("normal",bg)
	e.add_theme_stylebox_override("focus",focus_ring(12,card))
	e.text_changed.connect(action)
	e.text_submitted.connect(func(_value): e.release_focus())
	return place(parent,e,x,y,w,41)

func reset_avatar():
	remember()
	a=starter(4)
	begin_editor(cat)
	a.name="Mon Mii"
	draft()
	angle=0
	zoom=1
	offset=EditorCatalog.page_of(self,key)
	go("Atelier")

func protect_draft(action):
	if not db.draft: return action.call()
	hub.confirm("Un brouillon est en cours","Le brouillon de "+db.draft.name+" sera remplacé. Pour le garder, annule et enregistre-le dans l’Atelier.","Remplacer le brouillon",replace_draft.bind(action))

func replace_draft(action):
	var before=db.draft
	db.draft={}
	if not Store.save(db):
		db.draft=before
		return toast("Espace insuffisant · Brouillon conservé")
	action.call()

func start_creation(initial_name="Mon Mii",generated={},target=-1):
	protect_draft(new_avatar.bind(initial_name,generated,target))

func new_avatar(initial_name="Mon Mii",generated={},target=-1):
	detail_mode=""
	cat=3 if generated.is_empty() else 1
	key=TABS[cat][0]
	edit_id=target
	a=starter(4) if generated.is_empty() else generated.duplicate(true)
	a.name=initial_name
	begin_editor(cat)
	offset=EditorCatalog.page_of(self,key)
	history.clear()
	future.clear()
	zoom=1
	angle=0
	go("Atelier")
	draft()

func editor():
	typing_key=""
	if a.is_empty():
		a=db.draft.duplicate(true) if db.draft else starter(4)
		begin_editor(1 if db.draft else 3)
		edit_id=int(db.get("draft_index",-1)) if db.draft else -1
		if edit_id>=db.people.size(): edit_id=-1
	offset=last_page.get(key,EditorCatalog.page_of(self,key))
	if visuals.editor.enabled(self):
		visuals.editor.build(self)
		return
	var back_to_console=db.settings.console in [5,6,7]
	var rotate_button=btn(page,"",67,12,42,42,visuals.editor.toggle.bind(self) if back_to_console else turn_screen,card,ink,18)
	rotate_button.accessibility_name="Revenir à l’éditeur console" if back_to_console else "Pivoter"
	symbol(rotate_button,"handheld" if back_to_console else "rotate",7,7,28,ink)
	var wide=W>H
	var left=W*0.425 if wide else 0
	var rail=96 if wide else 0
	var right=W-left
	var top=70 if wide else H*0.495
	var avail=H-top-67
	if wide and detail_mode=="adjust" and avail<305:
		# Give the five rows 40 logical pixels on a short landscape screen.
		avail=H-top-57
	var vw=left-rail if wide else W
	var vh=H-139 if wide else top-130
	var lower_tools=not wide and db.settings.console in [8,9]
	var start=70 if wide or lower_tools else 119
	paint(page,"portrait_stage",rail+13,start+4,vw-26,vh-9)
	view=stage(page,rail,start,vw,vh)
	if cat in [7,8]:
		var sh=paint(page,"shadow",rail+vw/2-67,start+vh-34,134,28)
		page.move_child(sh,view.get_index())
	update_face()
	btn(page,"Aléatoire",W-109,11,96,44,shuffle_avatar,card,ink,14)
	for i in 8:
		var w=46 if wide else (W-16)/8
		var bh=min(63.0,(vh-8)/4) if wide else 46
		var b=btn(page,"",5+(i%2)*w if wide else 8+i*w,70+int(i/2)*bh if wide else (top-49 if lower_tools else 70),w-2,bh-3,change_cat.bind(i),RED if i==cat else surface,WHITE,16,10)
		b.accessibility_name=CATS[i]
		if db.settings.console in [8,9] and i==cat: highlight(b)
		var icon=minf(30,bh-9)
		symbol(b,PART_ICONS[i],(w-2-icon)/2,(bh-3-icon)/2,icon,WHITE if i==cat else ink)
	btn(page,"−",rail+10,start+9,42,42,zoom_by.bind(-0.2),card,ink,26)
	btn(page,"+",rail+10,start+58,42,42,zoom_by.bind(0.2),card,ink,26)
	undo_btn=btn(page,"↶",rail+vw-52,start+9,42,42,undo.bind(false),card,ink,23)
	redo_btn=btn(page,"↷",rail+vw-52,start+58,42,42,undo.bind(true),card,ink,23)
	sync_history()
	var y=start+vh-47
	var profile=btn(page,"Profil",rail+9,y,75,42,change_cat.bind(8),RED if cat==8 else card,WHITE if cat==8 else ink,15)
	profile.accessibility_name="Modifier le prénom et le profil"
	var lock=btn(page,"Verrouillé" if cat in locked else "Verrouiller",rail+vw-109,y,100,42,toggle_lock,RED if cat in locked else card,WHITE if cat in locked else ink,14)
	lock.accessibility_name=("Déverrouiller " if cat in locked else "Verrouiller ")+CATS[cat]+" pour le mode aléatoire"
	preview_turn=null
	if cat==1:
		preview_turn=btn(page,"Face" if cos(angle)<0 else "Dos",rail+9,start+107,42,42,turn_preview,card,ink,13)
		preview_turn.accessibility_name="Tourner le Mii"
	if cat==7:
		btn(page,"Animer",rail+vw-84,start+108,75,42,performance.open.bind(self,a),card,ink,14)
	picker=place(page,Control.new(),left,top,right,avail)
	draw_picker()
	btn(page,"Réinitialiser",12,H-59,W*0.28,47,hub.confirm.bind("Réinitialiser le Mii ?","Le modèle de départ remplacera tes modifications dans l’Atelier.","Réinitialiser le Mii",reset_avatar),card,ink,13)
	btn(page,"Dressing",20+W*0.28,H-59,W*0.26,47,open_island_closet,card,ink,16)
	btn(page,"Enregistrer",28+W*0.54,H-59,W*0.46-40,47,commit_avatar,accent,WHITE,17)

func open_island_closet():
	closet.start(self,false,true)

func turn_preview():
	angle=0.0 if cos(angle)<0 else PI-0.18
	model.rotation.y=angle
	sync_turn_label()

func sync_turn_label():
	var text="Face" if cos(angle)<0 else "Dos"
	if visuals.editor.enabled(self): preview_turn.get_child(1).text=text
	else: preview_turn.text=text

func begin_editor(i):
	visuals.editor.advanced=false
	last_feature.clear()
	hair_tabs.clear()
	last_page.clear()
	locked.clear()
	detail_mode=""
	cat=i
	key=EditorCatalog.initial(self,i)
	offset=EditorCatalog.page_of(self,key)
	angle=0.0
	zoom=1.0

func change_cat(i):
	last_feature[cat]=key
	if cat==1: hair_tabs[EditorCatalog.section(key)]=key
	if key in REAR_VIEW or cat==1: angle=0
	detail_mode=""
	cat=i
	key=last_feature.get(i,EditorCatalog.initial(self,i))
	if key in REAR_VIEW: angle=PI-0.18
	offset=last_page.get(key,EditorCatalog.page_of(self,key))
	go("Atelier")

func toggle_lock():
	if cat in locked: locked.erase(cat)
	else: locked.append(cat)
	go("Atelier")
	toast("Cette catégorie ne changera plus en mode aléatoire" if cat in locked else "Catégorie déverrouillée")

func zoom_by(delta):
	zoom=clampf(zoom+delta,0.6,2.1)
	update_face()

func update_face():
	if not is_instance_valid(view): return
	view.clear()
	var vh=view.size.y
	var height_factor=0.82 if cat in [7,8] else 1.25
	if a.accessory>=4 or a.outfit.hat or a.outfit.model: height_factor=0.77 if cat in [7,8] else 1.02
	var h=vh*height_factor*zoom
	var bottom=vh/2+h*(0.535 if cat in [7,8] else (0.735 if a.accessory>=4 else 0.69))
	var displayed=EditorCatalog.preview(self,a)
	model=view.put(displayed,view.size.x/2,bottom,h,angle)
	if (a.outfit.hat>=4 or a.outfit.model or a.back_hair or a.ears or a.island_face or IslandHair.active(a)) and zoom==1.0:
		if cat in [7,8]: view.fit_full_body(model,12)
		else: view.fit_portrait(model,cat==1)
	if cat in [7,8] and db.settings.motion: model.animate()

func limit(k):
	if k in FEATURES:
		return FEATURES[k].duplicate()
	if k=="mole_y": return ["Hauteur",30]
	if k=="glass_y": return ["Hauteur",20]
	if k=="glass_size": return ["Taille",7]
	if k=="eye_rot": return ["Rotation",7]
	return LIMITS[k.get_slice("_",1)]

func palette_key():
	if key=="hide_eyeshadow": return "eyeshadow"
	if key=="hair_tone" and a.hair_tone: return "tips"
	if key=="island_stache": return "beard_color"
	if key.begins_with("glass"): return "frame"
	return ["skin","hair_color","brow_color","iris","skin","lip","beard_color","color","color"][cat]

func draw_picker():
	for n in picker.get_children():
		picker.remove_child(n)
		n.queue_free()
	if visuals.editor.enabled(self): return visuals.editor.choices(self)
	plaza_picker(picker.size.x,picker.size.y)

func plaza_picker(w,h):
	panel(picker,14,h-63,w-28,1,visuals.skin.line,0)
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
	EditorCatalog.draw(self,w,h)

func toggle_adjust():
	detail_mode="" if detail_mode=="adjust" else "adjust"
	if W>H: go("Atelier")
	else: draw_picker()

func reset_adjustments():
	var changed=false
	var defaults=D.fresh()
	for k in ADJUST[key]:
		if a[k]==defaults[k]: continue
		if not changed: remember()
		a[k]=defaults[k]
		changed=true
	if changed:
		draft()
		update_face()
		draw_picker()

func adjustments(w,h):
	var fields=ADJUST[key]
	var top=49
	var step=minf(60.0,(h-top-56)/fields.size())
	var y=top+(h-top-56-step*fields.size())/2
	for k in fields:
		var spec=limit(k)
		var cy=y+step/2
		label(picker,spec[0],19,cy-16,88,32,14,ink,true,0)
		var number=label(picker,str(a[k]),106,cy-16,34,32,14,ink)
		var sz=clampf(step-2,40,44)
		btn(picker,"−",143,cy-sz/2,40,sz,choose.bind(k,max(0,a[k]-1)),card,ink,19,11).accessibility_name="Diminuer · "+spec[0]
		btn(picker,"+",w-59,cy-sz/2,40,sz,choose.bind(k,min(spec[1],a[k]+1)),card,ink,19,11).accessibility_name="Augmenter · "+spec[0]
		var slider=HSlider.new()
		slider.accessibility_name=spec[0]
		slider.max_value=spec[1]
		slider.value=a[k]
		style_slider(slider,5)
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
	b.material=null
	var part={"tips":"Deuxième couleur","skin":"Peau","hair_color":"Cheveux","brow_color":"Sourcils","iris":"Yeux","eyeshadow":"Fard","lip":"Lèvres","frame":"Lunettes","beard_color":"Barbe","color":"Tenue"}.get(k,"Couleur")
	b.accessibility_name="Fard d’origine" if k=="eyeshadow" and i==100 else part+", teinte "+str(i+1)
	if a[k]==i and not a.custom.has(k):
		b.accessibility_description="Sélectionnée"
		label(b,"✓",0,0,w,h,19,legible_on(c))

const QUICK_COLORS={
	"eyeshadow":[100,23,33,42,50,59],
	"tips":[8,7,35,43,51,60],
	"iris":[8,9,10,11,12,13], "lip":[1,19,20,21,22,23],
	"frame":[8,14,15,16,17,18], "skin":[0,1,2,3,4,5],
	"color":[0,1,2,3,4,5,6,7,8,9,10,11]}
func palette(y,w,cols):
	var k=palette_key()
	if k=="lip" and Island.lipstick_hidden(a):
		var main_width=w-34-(106 if detail_mode!="adjust" else 0)
		var button=btn(picker,"Retrouver ma couleur",17,y,main_width,42,choose.bind("hide_lipstick",0),card,ink,15)
		panel(button,12,10,22,22,D.color(a,k,PALETTES[k]),11,1,1)
		button.accessibility_description="Réafficher le rouge à lèvres de ce Mii"
		if detail_mode!="adjust": btn(picker,"Ajuster",w-115,y,98,42,toggle_adjust,card,ink,15)
		return
	var adjust=key in ADJUST and key!="height" and detail_mode!="adjust"
	var available=w-(168 if adjust else 119)
	cols=mini(cols,int(available/44))
	var step=available/cols
	var quick=QUICK_COLORS.get(k,[8,1,2,3,4,7])
	for i in min(quick.size(),12 if cat==8 else cols):
		swatch(k,quick[i],17+step*(i%cols),y+int(i/cols)*46,step-4,40)
	var x=17+available
	var b=btn(picker,"Plus",x,y,66 if adjust else 84,40,open_colors,card,ink,14,13)
	b.alignment=HORIZONTAL_ALIGNMENT_RIGHT
	b.text="Plus " if adjust else "Plus   "
	panel(b,5,9,22,22,D.color(a,k,PALETTES[k]),11,1,1)
	if adjust:
		btn(picker,"Ajuster",x+70,y,68,40,toggle_adjust,surface,ink,13,13)

func open_colors():
	prior_mode=detail_mode
	color_page=0 if a[palette_key()]==100 else int(a[palette_key()]/20)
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
	color.accessibility_name="Personnaliser la couleur"
	color.color=D.color(a,k,PALETTES[k])
	color.edit_alpha=false
	color.picker_created.connect(func(): color.get_picker().color_modes_visible=false)
	color.pressed.connect(remember)
	color.color_changed.connect(func(c):
		if k=="tips" and not a.hair_tone: a.hair_tone=1
		if k=="eyeshadow": a.hide_eyeshadow=0
		a.custom[k]=c.to_html(false)
		update_face())
	color.popup_closed.connect(func(): draft(); draw_picker())
	place(picker,color,w-98,8,80,40)
	var cols=6 if count==12 else 5
	var rows=4 if count==100 else 2
	var tw=(w-28)/cols
	var th=(h-108)/rows
	for j in min(20,count):
		swatch(k,j+20*color_page,17+tw*(j%cols),55+th*int(j/cols),tw-6,th-6)
	if count==100:
		btn(picker,"‹",18,h-52,75,41,shift_colors.bind(-1),surface,ink,25)
		btn(picker,"›",w-93,h-52,75,41,shift_colors.bind(1),surface,ink,25)
		label(picker,"%d – %d  /  100"%[1+20*color_page,20+20*color_page],100,h-52,w-200,41,16,ink)
	else:
		label(picker,"Touche la couleur en haut pour la personnaliser",15,h-52,w-30,41,14,ink)

func page_to(first):
	offset=first
	last_page[key]=offset
	detail_mode=""
	draw_picker()

func shift_page(dir):
	page_to(posmod(offset+dir,EditorCatalog.pages(self,key)*6))

func set_feature(k):
	if k=="shirt":
		open_island_closet()
		return
	detail_mode=""
	var turn=(key in REAR_VIEW)!=(k in REAR_VIEW)
	key=k
	last_feature[cat]=key
	if cat==1: hair_tabs[EditorCatalog.section(key)]=key
	if turn:
		angle=PI-0.18 if key in REAR_VIEW else 0
		if is_instance_valid(preview_turn): sync_turn_label()
	if turn or cat in [3,5]: update_face()
	offset=last_page.get(k,EditorCatalog.page_of(self,k))
	draw_picker()

var typing_key=""
var undo_btn
var redo_btn
func sync_history():
	if route!="Atelier" or not is_instance_valid(undo_btn): return
	undo_btn.disabled=history.is_empty()
	redo_btn.disabled=future.is_empty()
	for button in [undo_btn,redo_btn]: button.modulate.a=0.46 if button.disabled else 1.0

func remember():
	typing_key=""
	history.append(a.duplicate(true))
	if history.size()>60: history.pop_front()
	future.clear()

func draft():
	sync_history()
	db.draft=a.duplicate(true)
	db.draft_index=edit_id
	save()

func write_text(value,k):
	if value==a[k]: return
	if typing_key!=k: remember()
	typing_key=k
	a[k]=value
	draft()

func apply_option(d,k,v):
	if k in IslandHair.KEYS:
		IslandHair.select(d,k,v)
		return
	if k=="accessory":
		D.Outfit.set_head(d,0 if not v else D.Outfit.ACCESSORIES.hat.size()-1+v)
		return
	if k=="eyeshadow": d.hide_eyeshadow=0
	if k=="hide_lipstick":
		d.island_mouth=Island.mouth_shape(d.island_mouth)
	elif k=="island_mouth" and d.island_mouth>55:
		d.hide_lipstick=1
	d[k]=v
	match k:
		"island_stache": d.stache=0
		"island_beard","stubble3d": d.beard=0
		"glasses3d": d.glasses=0
		"glass_tint":
			if d.glasses and not d.glasses3d:
				d.glasses3d=d.glasses
				d.glasses=0

func resume_cut():
	var cut=IslandHair.cut_id(a)
	if not cut: return
	var target="legacy_hair" if cut>IslandHair.SHAVED else "island_hair"
	choose(target,cut-IslandHair.SHAVED if target=="legacy_hair" else cut)
	last_page.erase(target)
	set_feature(target)

func resume_composition():
	if not a.island_front and not a.island_back: return
	choose("island_front",maxi(a.island_front,1))
	last_page.erase("island_front")
	set_feature("island_front")

func choose(k,v):
	var next=a.duplicate(true)
	apply_option(next,k,v)
	if k=="tips" and not next.hair_tone: next.hair_tone=1
	next.custom.erase(k)
	if next==a: return
	remember()
	var old_pin=a.hair_pin
	a=next
	if k in ["hair_pin","hair_part","island_front","island_back"] and IslandHair.hidden_tie(a):
		toast("Attache masquée par le chapeau")
	elif k=="hair_part" and old_pin and old_pin!=a.hair_pin and a.hair_pin:
		toast("Position adaptée · "+IslandHair.TITLES[a.hair_pin])
	draft()
	update_face()
	draw_picker()

func shuffle_avatar():
	remember()
	for i in 9:
		if i in locked: continue
		var field_key=["island_face","island_hair","island_brow","island_eye","island_nose","island_mouth","","height","personality"][i]
		if i==1 and IslandHair.composed(a):
			for k in ["island_front","island_back"]: apply_option(a,k,randi_range(1,limit(k)[1]))
		elif field_key:
			apply_option(a,field_key,randi_range(1 if i<6 else 0,limit(field_key)[1]))
		if i==7:
			a.pose=randi_range(0,3)
			a.weight=randi_range(0,127)
		var color=["skin","hair_color","brow_color","iris","","lip","beard_color","color",""][i]
		if color!="":
			a[color]=randi()%(8 if color in ["hair_color","brow_color"] else PALETTES[color].size())
			a.custom.erase(color)
	draft()
	last_page.clear()
	update_face()
	set_feature(key)
	if db.settings.motion: model.animate().play(18)

func undo(reverse):
	var before=future if reverse else history
	var after=history if reverse else future
	if before.is_empty(): return
	after.append(a)
	a=before.pop_back()
	last_page.clear()
	draft()
	go("Atelier")

const Budget=preload("res://scripts/storage_budget.gd")

func room_for_mii(notify=true):
	var r=Budget.measure(db,native)
	if r.left>0: return true
	if notify: toast("Mesure indisponible · Vérifie le stockage" if r.left<0 else "Plus de place · Réglages › Sauvegardes › Stockage")
	return false

func commit_avatar(independent=false):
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
	# A failed write must leave the old Mii and the editor draft intact.
	var before=db.people[edit_id] if edit_id>=0 else null
	var draft_before=db.draft
	if edit_id>=0:
		for k in ["fav","group","trash","stats"]: d[k]=db.people[edit_id].get(k,{"fav":false,"group":"","trash":false,"stats":{}}[k])
		if before.has("closet"): d.closet=before.closet
		db.people[edit_id]=d
	else:
		if not room_for_mii(): return
		d.merge({"fav":false,"group":"","trash":false,"stats":{}})
		db.people.append(d)
	var previous_selection=db.get("selected",-1)
	db.selected=edit_id if edit_id>=0 else db.people.size()-1
	if not independent: db.draft={}
	if not Store.save(db):
		db.selected=previous_selection
		if edit_id>=0: db.people[edit_id]=before
		else: db.people.pop_back()
		db.draft=draft_before
		return toast("Enregistrement impossible · Vérifie l’espace libre")
	if edit_id<0: edit_id=db.people.size()-1
	selected=edit_id
	a={}
	history.clear()
	future.clear()
	sort_alpha=false
	filter_by(0)
	var slot=library_ids.find(selected)
	if slot>=0 and slot<9:
		var tile=shelf.get_child(slot)
		celebrate(tile,tile.size*0.5,tile.size.x*0.43)

const FeaturePreview=preload("res://scripts/feature_preview.gd")
func thumbnail(parent,d,w,h,close=false,garment=-1,full_body=false,rear=false,feature=""):
	var img=TextureRect.new()
	img.mouse_filter=MOUSE_FILTER_IGNORE
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	place(parent,img,2,2,w-4,h-4)
	if feature: FeaturePreview.decorate(img)
	if full_body and dark:
		paint(img,"portrait_light",0,0,img.size.x,img.size.y).show_behind_parent=true
	var large=full_body and w>200
	var visual=d.duplicate()
	for k in ["name","stats","nick","group","trash","fav","closet","raw","birthday"]: visual.erase(k)
	var aspect=1.0
	if feature and feature!="hair_pin": aspect=snappedf(clampf(img.size.x/img.size.y,1,1.5),0.05)
	var code=JSON.stringify(["profiles-v2" if db.settings.console==4 else "profiles-v1",db.settings.console,feature,aspect,visual,close,garment,full_body,large,rear,db.settings.quality,db.settings.occlusion,db.settings.smooth], "",true).sha256_text()
	if full_body and not thumbs.has(code): experience.load_portrait(code)
	if code in thumbs: img.texture=thumbs[code]
	else:
		load_queue.append([img,d.duplicate(true),code,close,garment,full_body,large,rear,feature,aspect])
		if not baking: bake.call_deferred()

func bake():
	if baking: return
	baking=true
	var tmp=stage(self,-500,-500,120,120)
	tmp.lighting.glasshouse(db.settings.quality>0 and db.settings.occlusion)
	tmp.mask_side=256
	tmp.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var normal_size=tmp.vp.size
	while load_queue.size():
		if tmp.console!=db.settings.console or tmp.quality!=db.settings.quality:
			# A visit to Display can interrupt a long queue of library cards.
			bake.call_deferred()
			break
		var request=load_queue.pop_front()
		if not is_instance_valid(request[0]) or not request[0].is_inside_tree(): continue
		if not thumbs.has(request[2]):
			tmp.clear()
			tmp.vp.size=normal_size*2 if request[6] else normal_size
			var garment=request[4]
			var feature=request[8]
			tmp.mask_side=512 if feature and feature not in FeaturePreview.HAIR else 256
			if feature:
				tmp.vp.size=Vector2i(roundi(normal_size.x*request[9]),normal_size.y)
				FeaturePreview.render(tmp,request[1],feature,request[7])
			elif garment>=0:
				var pixels=[253,472,518,253,213][garment]
				var bottom=[138,124,96,138,113][garment]
				var separate=garment in [0,1,2] and request[1].outfit.island_top and not request[1].outfit.island_suit
				if separate:
					pixels=[213,365,620][garment]
					bottom=[114,114,84][garment]
				var mannequin=tmp.put(request[1],60,bottom,pixels,(-0.66 if separate else -0.38) if garment==2 else 0.0,true)
				if separate:
					var prefix=["ClothTops","ClothBottoms","ClothShoes"][garment]
					for part in mannequin.get_node("Island").get_children():
						part.visible=part.name.begins_with(prefix)
				mannequin.find_child("Neck",true,false).visible=false
				if garment==1 or garment==2:
					for arm in mannequin.arms: arm.visible=false
			elif request[5]:
				tmp.fit_full_body(tmp.put(request[1],60,120,120),6.0)
			elif (request[1].outfit.hat>=4 or request[1].outfit.model or request[1].back_hair or request[1].ears or request[1].island_face or IslandHair.active(request[1]) or request[7]) and request[3]:
				tmp.fit_portrait(tmp.put(request[1],60,120,120,PI-0.18 if request[7] else 0.0))
			elif (request[1].accessory>=4 or request[1].outfit.hat) and request[3]:
				tmp.put(request[1],60,179,156,0)
			else:
				tmp.put(request[1],60,205 if request[3] else 151,212 if request[3] else 144,0)
			await RenderingServer.frame_post_draw
			if thumbs.size()>120: thumbs.erase(thumbs.keys()[0])
			if tmp.console!=db.settings.console: continue
			var pixels=tmp.texture.get_image()
			if garment in [0,1,2] and request[1].outfit.island_top and not request[1].outfit.island_suit:
				var crop=pixels.get_used_rect().grow(6).intersection(Rect2i(Vector2i.ZERO,pixels.get_size()))
				if crop.has_area(): pixels=pixels.get_region(crop)
			thumbs[request[2]]=ImageTexture.create_from_image(pixels)
			if request[5]: experience.remember(request[2],pixels)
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
var old_filters=[]
var picker_origin="Partage"

func choose_avatar():
	picker_origin=route
	if active().is_empty(): return go("Créer")
	old_filters=[filter_id,search,lib_page,group_filter,sort_alpha]
	filter_id=0
	search=""
	lib_page=0
	group_filter=""
	go("Choisir un Mii")

func restore_filters():
	if not old_filters: return
	filter_id=old_filters[0]
	search=old_filters[1]
	lib_page=old_filters[2]
	group_filter=old_filters[3]
	sort_alpha=old_filters[4]
	old_filters=[]

func library():
	var picking=route=="Choisir un Mii"
	var query=field(page,search,"Rechercher un Mii",15,76,W-140,func(t): search=t; lib_page=0; fill_shelf())
	query.clear_button_enabled=true
	btn(page,"Tri · A → Z" if sort_alpha else "Tri · Récents",W-117,75,102,43,func(): sort_alpha=not sort_alpha; lib_page=0; go(route),card,ink,14)
	var tabs=3 if picking else 4
	for i in tabs:
		tab(page,filters[i],14+i*(W-25)/tabs,128,(W-25)/tabs-4,41,filter_by.bind(i),filter_id==i)
	shelf=place(page,Control.new(),0,178,W,H-(246 if picking else 320))
	fill_shelf()
	if picking:
		btn(page,"Annuler",17,H-61,W-34,47,go.bind(picker_origin),card,ink)
		return
	var bw=(W-46)/3
	btn(page,"Modèles",15,H-136,bw,48,go.bind("Créer"),card,ink,16)
	btn(page,"Face2Mii",23+bw,H-136,bw,48,face_creator.start.bind(self),card,ink,16)
	btn(page,"Importer",31+2*bw,H-136,bw,48,open_inbox,accent,WHITE,16)

func filter_by(i):
	search=""
	filter_id=i
	lib_page=0
	group_filter=""
	go(route if route=="Choisir un Mii" else "Bibliothèque")

func fill_shelf():
	for child in shelf.get_children():
		shelf.remove_child(child)
		child.queue_free()
	library_ids=[]
	var query=prefs.fold(search.strip_edges())
	var groups=[]
	for i in db.people.size():
		var d=db.people[i]
		if (filter_id==3)!=d.trash: continue
		if filter_id==1 and not d.fav: continue
		if filter_id==2:
			if d.group=="": continue
			if not d.group in groups: groups.append(d.group)
			if group_filter!="" and d.group!=group_filter: continue
		if query.is_empty() or query in prefs.fold(d.name+" "+d.nick+" "+d.group): library_ids.append(i)
	library_ids.reverse()
	if sort_alpha: library_ids.sort_custom(func(i,j): return db.people[i].name.naturalnocasecmp_to(db.people[j].name)<0)
	var empty=library_ids.is_empty()
	var top=0
	if filter_id==2 and groups:
		groups.push_front("")
		btn(shelf,group_filter if group_filter!="" else "Tous les groupes  ›",25,0,W-50,41,cycle_group.bind(groups),card,ink)
		top=51
	var demos=empty and db.people.is_empty() and query.is_empty() and filter_id==0
	if demos:
		label(shelf,"Choisis un modèle pour commencer",10,0,W-20,43,17,ink)
		top=50
	elif empty:
		var hints=["Crée un Mii ou importe un fichier.","Ouvre une fiche pour ajouter un favori.","Nomme une collection sur la fiche d’un Mii.","Les Mii supprimés pourront être restaurés ici."]
		label(shelf,"Aucun résultat" if query else ["Bibliothèque vide","Aucun favori","Aucune collection","Corbeille vide"][filter_id],0,81,W,46,21,ink)
		label(shelf,"Essaie un autre nom." if query else hints[filter_id],10,128,W-20,44,15,ink,false)
		if query: btn(shelf,"Effacer la recherche",W/2-118,188,236,48,clear_search,card,ink)
		elif filter_id in [1,2]: btn(shelf,"Voir tous les Mii",W/2-118,188,236,48,filter_by.bind(0),accent,WHITE)
		elif not filter_id: btn(shelf,"Ouvrir la corbeille",W/2-118,188,236,48,filter_by.bind(3),card,ink)
		return
	var per=9
	var count=8 if demos else library_ids.size()
	lib_page=clampi(lib_page,0,int((count-1)/per))
	var available=shelf.size.y-top-(53 if count>per else 0)
	var tw=(W-30)/3
	var th=minf(181.0,available/3.0)
	for j in min(per,count-lib_page*per):
		var id=-1-j if demos else library_ids[lib_page*per+j]
		var d=starter(j) if demos else db.people[id]
		var single=count==1 and query.is_empty()
		var width=tw-7
		var height=th-9
		var x=(W-mini(3,count)*tw)/2+3.5+(j%3)*tw
		var y=top+int(j/3)*th
		if single:
			width=minf(244.0,minf(W-46,available-78))
			height=width+50
			x=(W-width)/2
			y=top+maxf(0,(available-height)*0.42)
		var b=glass(shelf,x,y,width,height,show_id.bind(id),18 if single else 12)
		b.accessibility_name=d.name+(", favori" if d.get("fav",false) else "")
		if route=="Choisir un Mii" and selected==id:
			highlight(b)
			b.accessibility_name+=", sélectionné"
		var caption=44 if single else 32
		thumbnail(b,d,width,height-caption-5,false,-1,true)
		label(b,d.name,4,height-caption-6,width-8,caption,20 if single else 15,ink)
		if d.get("fav",false):
			var side=28 if single else 19
			symbol(b,"star",8,7,side)
	if count>per:
		btn(shelf,"‹",30,shelf.size.y-47,63,43,shift_lib.bind(-1),card,ink,24).disabled=lib_page==0
		label(shelf,"%d – %d sur %d Mii"%[lib_page*per+1,mini(count,(lib_page+1)*per),count],98,shelf.size.y-47,W-196,43,15,ink)
		btn(shelf,"›",W-93,shelf.size.y-47,63,43,shift_lib.bind(1),card,ink,24).disabled=(lib_page+1)*per>=count

func clear_search():
	search=""
	lib_page=0
	go(route)

func cycle_group(groups):
	group_filter=groups[(groups.find(group_filter)+1)%groups.size()]
	fill_shelf()

func shift_lib(delta):
	lib_page+=delta
	fill_shelf()

func show_id(id):
	if id<0:
		var model=starter(-1-id)
		start_creation(model.name,model)
		return
	if route=="Choisir un Mii" and picker_origin=="Réglages" and prefs.section=="Explorateur":
		prefs.inspector.select(id)
		go(picker_origin)
		return
	selected=id
	if not db.people[id].trash:
		db.selected=id
		save()
	var zoom_in=route=="Choisir un Mii" and picker_origin=="Ma Plaza"
	go(picker_origin if route=="Choisir un Mii" else "Fiche")
	if zoom_in: life.meet(0)

func profile():
	var d=db.people[selected]
	paint(page,"portrait_stage",14,72,W-28,H*0.36-6)
	view=stage(page,0,66,W,H*0.36)
	var subject=view.put(d,W/2,H*0.351,H*0.33,0)
	view.fit_full_body(subject,H*0.016)
	if db.settings.motion: subject.animate()
	else: freeze_preview(view.vp)
	var y=67+H*0.36
	label(page,d.name,10,y,W-20,36,23,ink)
	label(page,"%s    %s    %s"%[d.nick,D.PERSONALITIES[d.personality],d.birthday],10,y+35,W-20,26,15,ink)
	field(page,d.group,"Nom de la collection",25,y+69,W-50,func(t): d.group=t; save())
	var stats=[]
	for k in Games.NAMES:
		if k in d.stats: stats.append(k+" "+str(d.stats[k]))
	label(page,"  ·  ".join(stats) if stats else "Aucun record",9,y+115,W-18,30,13,ink)
	if d.trash:
		label(page,"Ce Mii est dans la corbeille.",12,y+168,W-24,36,17,ink)
		btn(page,"Restaurer ce Mii",18,H-77,W-36,53,profile_action.bind(5),accent,WHITE,17)
		return
	var resume=db.draft and db.get("draft_index",-1)==selected
	var actions=["Reprendre" if resume else "Modifier","Dupliquer","Retirer des favoris" if d.fav else "Ajouter aux favoris","Partager","Studio photo","Corbeille"]
	var icons=["editor","plus","star","share","photo","trash"]
	var step=clampf((H-104-y-152)/3,54,71)
	for i in actions.size():
		var width=(W-46)/2
		var b=btn(page,"",18+i%2*(width+10),y+152+int(i/2)*step,width,step-7,profile_action.bind(i),card,ink,15)
		var tint=(tab_tint) if i==5 or (i==2 and d.fav) else ink
		symbol(b,icons[i],12,(step-29)/2,22,tint)
		label(b,actions[i],40,0,width-48,step-7,15,tint)
		b.accessibility_name=actions[i]
	btn(page,"Retour à la bibliothèque",18,H-72,W-36,52,go.bind("Bibliothèque"),accent,WHITE)

func profile_action(i):
	var d=db.people[selected]
	if d.trash: i=5
	match i:
		0,1:
			if i==0 and db.draft and db.get("draft_index",-1)==selected: return edit_featured()
			protect_draft(edit_profile.bind(i==1))
		2:
			d.fav=not d.fav
			save()
			go("Fiche")
			if db.settings.motion: view.actors[0].animate().play(17 if d.fav else 8)
			if d.fav: celebrate(view,view.size*0.5,view.size.y*0.38,true)
		3: go("Partage")
		4:
			cast.clear()
			go("Studio photo")
		5:
			if d.trash: return move_to_trash()
			hub.confirm("Mettre à la corbeille ?","Tu pourras retrouver "+d.name+" dans Bibliothèque › Corbeille et le restaurer.","Mettre à la corbeille",move_to_trash)

func edit_profile(copy):
	a=db.people[selected].duplicate(true)
	begin_editor(1)
	edit_id=-1 if copy else selected
	if copy:
		a=Store.valid_avatar(a)
		a.name=a.name.left(17)+" copie"
		a.raw=""
	history.clear()
	future.clear()
	angle=0
	zoom=1
	detail_mode=""
	go("Atelier")
	if copy: draft()

func move_to_trash():
	var d=db.people[selected]
	d.trash=not d.trash
	var previous=db.get("selected",-1)
	var old_index=db.get("draft_index",-1)
	# Editing a retired profile must never save into the hidden trash.
	if d.trash and old_index==selected: db.draft_index=-1
	if not d.trash: db.selected=selected
	elif previous==selected: db.selected=-1
	if not Store.save(db):
		d.trash=not d.trash
		db.selected=previous
		db.draft_index=old_index
		return toast("Impossible d’enregistrer ce changement")
	if d.trash and edit_id==selected: edit_id=-1
	selected=db.selected
	if d.trash: go("Bibliothèque")
	else: filter_by(0)
	toast("Mii dans la corbeille" if d.trash else "Mii restauré")

func exit_editor(keep):
	# A draft is separate from the library, even when editing an existing Mii.
	var previous=db.draft
	var previous_id=db.get("draft_index",-1)
	db.draft=a.duplicate(true) if keep else {}
	db.draft_index=edit_id if keep else -1
	if not Store.save(db):
		db.draft=previous
		db.draft_index=previous_id
		return toast("Écriture impossible · L’Atelier reste ouvert")
	if not keep:
		a={}
		edit_id=-1
		history.clear()
		future.clear()
	hub.back()
	toast("Brouillon enregistré" if keep else "Brouillon supprimé")

func navigate_back():
	if is_instance_valid(hub.dialog): return hub.dismiss.call()
	var focus=get_viewport().gui_get_focus_owner()
	if focus is LineEdit and focus.has_focus():
		focus.release_focus()
		DisplayServer.virtual_keyboard_hide()
		return
	if route in modules: return modules[route].back()
	match route:
		"Choisir un Mii": go(picker_origin)
		"Outils":
			if prefs.guide_term: prefs.clear_term()
			else: hub.back()
		"Face2Mii": face_creator.leave(self)
		"Mises à jour": hub.back("Réglages")
		"Réglages": prefs.back()
		"Animations": go(performance.origin,true)
		"Dressing": closet.back()
		"Atelier":
			if detail_mode=="colors": close_colors()
			elif detail_mode=="pages": page_to(offset)
			elif detail_mode=="adjust": toggle_adjust()
			else:
				var detail="Garde ce Mii pour le terminer plus tard ou supprime cet essai."
				if edit_id>=0: detail="Supprimer le brouillon laisse le Mii de ta bibliothèque intact."
				hub.confirm("Quitter l’Atelier ?",detail,"Enregistrer le brouillon",exit_editor.bind(true),
					"Continuer à modifier",Callable(),false,"Supprimer le brouillon",exit_editor.bind(false))
		"Fiche": go("Bibliothèque")
		"Partage":
			if share_tab==5 and link.step>=0: link.turn(self,link.step-1)
			elif share_tab==5: select_share(0)
			elif share_tab==4: select_share(5 if console_tab else 3)
			elif share_tab in [2,3,model_share.TAB]: select_share(0)
			else: hub.back()
		"Partie":
			if is_instance_valid(running_game) and running_game.playing: running_game.pause_game()
			else: go("Arcade")
		"Importation": go("Réglages" if pending.has("people") else "Partage")
		"Accueil": get_tree().quit()
		_: hub.back()

func _notification(what):
	if what==NOTIFICATION_WM_GO_BACK_REQUEST: navigate_back()
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_OS_MEMORY_WARNING] and prefs.bench.running:
		prefs.bench.cancel()
	if what==NOTIFICATION_OS_MEMORY_WARNING:
		thumbs.clear()
		preload("res://scripts/palette.gd").pool.clear()
		preload("res://scripts/body.gd").cache.clear()
		preload("res://scripts/portrait.gd").textures.clear()
	if what==NOTIFICATION_APPLICATION_PAUSED and page:
		if route=="Wi-Fi local": modules[route].suspend()
		if route=="Partie" and is_instance_valid(running_game): running_game.pause_game()
		save()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE and route!="Accueil":
		get_viewport().set_input_as_handled()
		navigate_back()
		return
	if is_instance_valid(hub.dialog): return
	if event is InputEventMouseButton and not event.pressed and photo_moved:
		photo_moved=false
	if route=="Ma Plaza" and is_instance_valid(life.city): life.city.gesture(event)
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
			if is_instance_valid(preview_turn): sync_turn_label()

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
	db.selected=selected
	save()
	if share_tab==5: console_gender=ConsoleMii.gender(current())
	go("Partage")

var model_share=preload("res://scripts/model_share.gd").new()
var link=preload("res://scripts/console_link.gd").new()
var console_tab=false
var import_system=""
var import_qr=false
var play_import=false
var share_tab=0

func console_code():
	console_switch2=link.target==link.SWITCH_2
	select_share(4)

var inbox_requested=false
func open_inbox():
	if route=="Partage": return select_share(1)
	inbox_requested=true
	go("Partage")

func select_share(id):
	if id!=share_tab: clear_qr()
	console_tab=id==5 or (id==4 and share_tab==5)
	share_tab=id
	go("Partage")

func action_row(icon,title,y,h,action):
	var b=glass(page,16,y,W-32,h,action,13)
	symbol(b,icon,16,h/2-16,32)
	label(b,title,66,0,W-150,h,17,ink,true,0)
	label(b,"›",W-78,0,35,h,23,ink)
	return b

func sharing():
	var d=current()
	var current_tab=2 if console_tab else int(share_tab==1)
	for i in 3:
		var action=link.open.bind(self) if i==2 else select_share.bind(i)
		tab(page,["Envoyer","Recevoir","Consoles"][i],15+i*(W-24)/3,80,(W-24)/3-6,45,action,i==current_tab)
	if share_tab==5: return link.show(self)
	if share_tab==model_share.TAB: return model_share.draw(self,d)
	var room=H-220
	if share_tab==1:
		var y=140+room*0.34
		symbol(page,"receive",W/2-42,140+room*0.105-36,72)
		label(page,"Mii, tenue ou animation",8,y-69,W-16,40,22,ink)
		label(page,"QR Plaza, Switch 2, Wii U et 3DS",8,y-33,W-16,30,15,ink,false)
		var stride=room*0.16
		action_row("wifi","Recevoir en Wi-Fi local",y+8,stride-10,modules["Wi-Fi local"].open.bind(self,true))
		for i in 3:
			action_row(["scan","gallery","file"][i],["Scanner un QR","QR en image","Ouvrir un fichier"][i],y+8+(i+1)*stride,stride-10,pick.bind(["camera","image","avatar"][i]))
		return
	if share_tab==3:
		console_preview(d)
		return
	if share_tab in [2,4]:
		show_qr(d,share_tab==4)
		return
	var h=room*0.265
	var preview=glass(page,16,140,W-32,h,choose_avatar)
	paint(preview,"portrait_stage",6,6,W-44,h-59)
	var portrait=stage(preview,0,2,W-32,h-50)
	var host=portrait.put(d,(W-32)/2,h-55,h-62,-0.10)
	portrait.fit_full_body(host,8)
	if db.settings.motion: host.animate()
	else: freeze_preview(portrait.vp)
	var choosing=selected>=0
	var change="Changer de Mii" if choosing else "Créer mon Mii"
	preview.accessibility_name=d.name+", "+change
	label(preview,d.name if choosing else "Modèle · "+d.name,16,h-49,W-211,38,19,ink,true,0)
	panel(preview,W-196,h-49,149,36,muted_theme,18)
	label(preview,change+"  ›",W-196,h-49,149,36,15,tab_tint)
	if active().size()>1:
		for i in 2:
			btn(page,["‹","›"][i],27 if i==0 else W-73,140+h/2-26,46,48,cycle_share.bind(-1 if i==0 else 1),card,ink,25)
	var rows=[
		["wifi","Envoyer en Wi-Fi local",modules["Wi-Fi local"].open.bind(self,false)],
		["qr","QR Mii Plaza",select_share.bind(2)],
		["gallery","QR d’animation",go.bind("QR animation")],
		["handheld","QR Nintendo Switch 2",open_console.bind(true)],
		["arcade","Convertir vers Wii U / 3DS",open_console.bind(false)],
		["file","Fichier Mii Plaza",export_one.bind(1)],
		["brand","Fichier CharInfo",export_one.bind(2)],
		["quality","Modèle 3D (.glb)",model_share.open.bind(self)]
	]
	var step=(H-242-h)/rows.size()
	for i in rows.size():
		var entry=rows[i]
		action_row(entry[0],entry[1],153+h+i*step,step-6,entry[2])

const ConsoleMii=preload("res://scripts/console_mii.gd")
var console_gender=0
var console_switch2=false

func open_console(switch2=false):
	console_switch2=switch2
	console_gender=ConsoleMii.gender(current())
	select_share(3)

func set_console_gender(id):
	console_gender=id
	go("Partage")

func console_preview(d):
	var converted=ConsoleMii.convert(d,console_switch2)
	label(page,"QR Nintendo Switch 2" if console_switch2 else "Convertir pour Wii U / 3DS",16,136,W-32,38,22,ink)
	var h=minf(340,(H-487))
	var width=(W-44)/2
	for i in 2:
		var avatar=d if i==0 else converted
		var tile=panel(page,16+i*(width+12),187,width,h,card,18,0,1)
		label(tile,["Original","Aperçu console"][i],6,7,width-12,31,15,ink)
		var portrait=stage(tile,0,39,width,h-82)
		var actor=portrait.put(avatar,width/2,h-86,h-91)
		portrait.fit_full_body(actor,6)
		label(tile,avatar.name,6,h-41,width-12,33,17,ink)
	var y=200+h
	label(page,"Genre sur la console",16,y,W-32,27,15,ink)
	for i in 2:
		tab(page,["Masculin","Féminin"][i],16+i*(W-24)/2,y+34,(W-40)/2,45,set_console_gender.bind(i),console_gender==i)
	label(page,"Palette étendue et montures Switch 2 conservées." if console_switch2 else "Les formes et couleurs sont adaptées à la console.",10,y+89,W-20,25,14,ink,false)
	label(page,"Tenue et anniversaire exclus. L’original est conservé.",10,y+112,W-20,25,14,ink,false)
	btn(page,"Retour",16,y+151,108,52,select_share.bind(0),card,ink)
	btn(page,"Générer le QR",135,y+151,W-151,52,select_share.bind(4),accent,WHITE)

var qr_simple=PackedByteArray()
var qr_marked=PackedByteArray()
var qr_card=PackedByteArray()
var use_card=true

func clear_qr():
	qr_bytes=PackedByteArray()
	qr_simple=PackedByteArray()
	qr_marked=PackedByteArray()
	qr_card=PackedByteArray()
	use_card=true

func choose_qr(card_selected):
	use_card=card_selected
	go("Partage")

func draw_qr(parent,image,x,y,w,h):
	var qr=TextureRect.new()
	qr.texture=ImageTexture.create_from_image(image)
	qr.set_meta("unfiltered",true)
	qr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	qr.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	qr.mouse_filter=MOUSE_FILTER_IGNORE
	place(parent,qr,x,y,w,h)
	visuals.protect(qr)
	return qr

func make_card(avatar):
	var image=Image.new()
	if image.load_png_from_buffer(qr_marked)!=OK: return PackedByteArray()
	# Render the portrait independently of screen size and theme. The QR
	# itself stays at 1:1, including its four-module white border.
	var vp=SubViewport.new()
	vp.size=Vector2i(1680,900) if console_switch2 else Vector2i(840,1740)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	page.add_child(vp)
	var portrait=Stage.new()
	if console_switch2:
		# A landscape card keeps the QR isolated from the portrait, as on the console.
		panel(vp,0,0,1680,900,WHITE,0)
		panel(vp,0,0,780,900,"087047",0)
		panel(vp,50,48,680,804,WHITE,28)
		vp.add_child(portrait)
		portrait.position=Vector2(70,62)
		portrait.setup(640,632,1.0,db.settings.quality)
		label(vp,avatar.name,65,694,650,126,60,"161616")
		draw_qr(vp,image,831,51,798,798)
	else:
		panel(vp,0,0,840,1740,WHITE,0)
		vp.add_child(portrait)
		portrait.setup(840,812,1.0,db.settings.quality)
		panel(vp,27,812,786,786,"404040",0)
		draw_qr(vp,image,30,815,780,780)
		label(vp,avatar.name,23,1600,794,117,68,"161616")
	portrait.fit_portrait(portrait.put(avatar,portrait.size.x/2,1474,1440))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp) or not vp.is_inside_tree(): return PackedByteArray()
	var bytes=vp.get_texture().get_image().save_png_to_buffer()
	vp.queue_free()
	return bytes

func show_qr(d,console):
	var avatar=ConsoleMii.convert(d,console_switch2) if console else d
	var with_card=console and use_card
	var top=193 if console else 184
	var height=floorf(minf(596,H-407) if with_card else minf(W-56,H-446))
	var width=roundf(height*840.0/1740.0) if with_card else height
	if with_card and console_switch2:
		width=floorf(minf(W-40,(H-412)*1680.0/900))
		height=roundf(width*900/1680)
		top+=floorf((H-382-height)/2)
		label(page,"Nintendo Switch 2",14,top-55,W-28,42,21,ink)
	var x=(W-width)/2
	if console:
		for i in 2:
			tab(page,["Carte Mii","QR simple"][i],16+i*(W-24)/2,136,(W-40)/2,44,choose_qr.bind(i==0),use_card==(i==0))
	else:
		label(page,"Mii Plaza   ·   "+avatar.name,12,136,W-24,39,20,ink)
	var y=top+height+6
	var hint="Le QR Plaza inclut le profil et la tenue."
	if console: hint="Pour agrandir le code, choisis « QR simple »." if with_card else "Scanne ce code dans l’éditeur Mii de ta console."
	label(page,hint,10,y,W-20,36,15,ink,false)
	btn(page,"Retour",16,y+43,107,50,select_share.bind(5 if console_tab else (3 if console else 0)),card,ink)
	var save_qr=btn(page,"Enregistrer",132,y+43,W-280,50,save_code.bind("save"),card,ink,15)
	var share=btn(page,"Partager",W-139,y+43,123,50,save_code.bind("share"),accent,WHITE,15)
	save_qr.disabled=true
	share.disabled=true
	panel(page,x-4,top-4,width+8,height+8,WHITE,10,2,1)
	qr_bytes=PackedByteArray()
	if native and qr_simple.is_empty():
		if console:
			var payload=ConsoleMii.payload(avatar,console_gender)
			var pngs
			if console_switch2:
				var base=ConsoleMii.payload(ConsoleMii.convert(avatar),console_gender)
				pngs=native.switchqr(base,payload)
			else:
				pngs=native.consoleqr(payload)
			var parts=pngs.split(":")
			if parts.size()==2:
				qr_simple=Marshalls.base64_to_raw(parts[0])
				qr_marked=Marshalls.base64_to_raw(parts[1])
		else:
			var code=Store.plaza_qr(Store.file_bytes(d).compress(FileAccess.COMPRESSION_DEFLATE))
			qr_simple=Marshalls.base64_to_raw(native.makeqr(code))
	if with_card and qr_card.is_empty() and not qr_marked.is_empty():
		var target=page
		var bytes=await make_card(avatar)
		if not is_instance_valid(target) or page!=target: return
		qr_card=bytes
	var image=Image.new()
	var bytes=qr_card if with_card else qr_simple
	if not bytes.is_empty() and image.load_png_from_buffer(bytes)==OK:
		qr_bytes=bytes
		draw_qr(page,image,x,top,width,height)
		save_qr.disabled=false
		share.disabled=false
	else:
		symbol(page,"qr",W/2-38,top+height/2-61,76,RED)
		label(page,"Conversion impossible" if native else "QR sur Android",x,top+height/2+27,width,34,15,INK)

func save_code(op):
	if qr_bytes.is_empty(): return
	var filename="Mii-Plaza.png"
	if share_tab==4:
		if console_switch2: filename="Carte-Mii-Switch-2.png" if use_card else "Mii-Switch-2.png"
		else: filename="Carte-Mii.png" if use_card else "Mii-WiiU-3DS.png"
	deliver(filename,qr_bytes,"image/png",op)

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
	if kind=="inspect_json": f.filters=PackedStringArray(["*.json,*.miiplaza ; JSON ou fichier Mii Plaza"])
	if kind=="inspect_file": f.filters=PackedStringArray(["*.miiplaza ; Fichier Mii Plaza"])
	if kind=="extra_piece": f.filters=PackedStringArray(["*.glb ; Modèle 3D GLB"])
	f.file_selected.connect(func(path):
		var stream=FileAccess.open(path,FileAccess.READ)
		if stream and kind=="backup": read_backup(path)
		elif stream and stream.get_length()<=5000000: received(kind,Marshalls.raw_to_base64(stream.get_buffer(stream.get_length())))
		else: toast("Fichier illisible ou trop volumineux")
		f.queue_free())
	f.canceled.connect(f.queue_free)
	add_child(f)
	f.popup_centered_ratio()

func import_music(path,title):
	var err=soundtrack.import_file(path,title)
	if err!="": return toast(err)
	db.settings.music=true
	if not db.settings.music_level: db.settings.music_level=Options.DEFAULTS.music_level
	apply_preferences()
	save()
	if route=="Réglages": go(route)
	toast("Musique importée")

func default_music():
	if not soundtrack.reset(): return toast("Suppression impossible")
	prefs.open("Son et musique")
	toast("Musique par défaut rétablie")

func read_backup(path):
	var length=Budget.file_size(path)
	if length<=0 or length>Budget.memory_budget(native):
		return toast("Sauvegarde vide ou trop grande pour cet appareil")
	preview_backup(Store.read_file(path))

func preview_backup(incoming):
	if not incoming: return toast("Sauvegarde invalide · La bibliothèque reste intacte")
	pending=incoming
	prefs.section="Sauvegardes"
	prefs.recovering=false
	import_qr=false
	play_import=false
	go("Importation")

func received(kind,value):
	if kind=="backup_file":
		if value.get_file()=="plaza-incoming.json":
			read_backup(value)
			DirAccess.remove_absolute(value)
		return
	if kind=="extra_animation": return modules["QR animation"].receive_code(self,value)
	if kind=="extra_look":
		var raw_look=Marshalls.base64_to_raw(value.trim_prefix("LOOK1:")).decompress_dynamic(2048,FileAccess.COMPRESSION_DEFLATE)
		var look=D.Outfit.saved(JSON.parse_string(raw_look.get_string_from_utf8()))
		if not look: return toast("Tenue invalide")
		modules.Couture.look=look
		modules.Couture.incoming=true
		go("Couture")
		return
	if kind.begins_with("extra_"):
		if route in modules: modules[route].receive(kind,value)
		return
	if kind=="insets":
		var layout=value.split_floats(",")
		if layout.size()==4:
			var previous=Rect2(position,size*scale_ui)
			insets=PackedInt32Array(layout)
			resize_ui(previous)
		return
	if kind.begins_with("face_"):
		face_creator.received(self,kind,value)
		return
	if kind.begins_with("update_"):
		updates.native_status(kind.trim_prefix("update_"),value)
		return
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
	if kind=="inspect_json":
		if route=="Réglages" and prefs.section=="Explorateur": prefs.inspector.load_json(raw)
		return
	if kind=="inspect_file":
		if route=="Réglages" and prefs.section=="Explorateur": prefs.inspector.load_file(raw)
		return
	if kind=="avatar" and raw.size() in [74,76]: kind="wii"
	if kind=="wii":
		pending=link.Wii.decode(raw)
	elif kind in ["ver3","switch2","uds"]:
		pending=D.parse_char(raw) if raw.size()==88 and raw[40]<=1 else {}
	elif kind=="backup":
		if raw.size()>Budget.memory_budget(native): return toast("Sauvegarde trop grande pour cet appareil")
		return preview_backup(Store.restore(raw.get_string_from_utf8()))
	elif kind=="code":
		pending=Store.decode(raw.decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	else:
		pending=D.parse_char(raw) if raw.size()==88 else Store.decode(raw.get_string_from_utf8())
	if pending.is_empty():
		toast("Données invalides ou format non pris en charge")
		return
	import_qr=kind in ["code","ver3","switch2"]
	play_import=import_qr
	import_system={"wii":"Wii","uds":"Mii Maker · UDS","ver3":"Wii U / 3DS","switch2":"Nintendo Switch 2"}.get(kind,"")
	go("Importation")

func preview_import():
	if pending.has("people"): return prefs.preview(self)
	var duplicate_found=db.people.any(func(d): return Store.encode(d)==Store.encode(pending))
	var y=H-217
	var area=Rect2(18,86,W-36,y-94)
	var show=Reveal.new()
	show.setup(self,area,pending,true)
	view=show.stage
	var badge=import_system if import_system else ("QR Mii Plaza" if import_qr else "Mii Plaza")
	var chip=panel(show,(W-230)/2,14,194,33,visuals.skin.deep,17)
	label(chip,badge,7,0,180,33,15,WHITE)
	var prompt=place(page,Control.new(),0,y,W,136)
	label(prompt,pending.name,16,0,W-32,49,32,ink)
	label(prompt,"Ce Mii existe déjà. Créer une copie ?" if duplicate_found else "Enregistrer ce Mii dans la bibliothèque ?",10,46,W-20,34,17,ink,false)
	btn(prompt,"Importer une copie" if duplicate_found else "Enregistrer",22,91,W-44,52,accept_import,accent,WHITE,18,16)
	btn(page,"Annuler",22,H-62,W-44,47,navigate_back,card,ink,16,16)
	show.start_qr(prompt,chip)
	if not db.settings.motion or not play_import:
		show.complete()
	else:
		show.skip=btn(page,"",area.position.x,area.position.y,area.size.x,area.size.y,show.complete,"00000000")
		show.skip.accessibility_name="Passer le saut"
	play_import=false

func accept_import():
	if route!="Importation" or pending.is_empty() or pending.has("people"): return
	a=pending.duplicate(true)
	edit_id=-1
	commit_avatar(true)

func restore_db():
	if route!="Importation" or not pending.has("people"): return
	if pending.people.size()>db.people.size() and not prefs.recovering:
		var estimate=Budget.measure(pending,native)
		if estimate.total<pending.people.size() or (estimate.memory>0 and estimate.current+Budget.PROJECTS>estimate.memory) or estimate.available<estimate.reserve+estimate.overhead:
			return toast("Capacité insuffisante · Vérifie le stockage")
	if not Store.replace(db,pending): return toast("Restauration impossible · Vérifie l’espace libre")
	db=pending
	pending={}
	apply_preferences()
	# Drop every reference to the old roster and its slot indices.
	selected=db.get("selected",-1)
	hub.trail.clear()
	cast.clear()
	who=0
	next_person=0
	caption=""
	a={}
	edit_id=-1
	history.clear()
	future.clear()
	thumbs.clear()
	load_queue.clear()
	duo=preload("res://scripts/duo.gd").new()
	life=preload("res://scripts/life.gd").new()
	closet=preload("res://scripts/wardrobe.gd").new()
	performance=preload("res://scripts/performance.gd").new()
	setup_modules()
	filter_by(0)
	toast("Bibliothèque restaurée · Retour possible dans Réglages")

func export_one(id):
	var d=current()
	match id:
		1: deliver("Avatar.miiplaza",Store.file_bytes(d),"application/octet-stream","share")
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
	prefs.draw(self)

func backup():
	# Stream from the private save on Android without creating a second
	# base64 copy on each side of the JNI bridge.
	if Budget.bridge(native,"exportbackup"):
		if not Store.save(db): return toast("Écriture impossible · Vérifie le stockage")
		native.exportbackup(ProjectSettings.globalize_path(Store.SAVE))
	else:
		deliver("Plaza-sauvegarde.json",JSON.stringify(db).to_utf8_buffer(),"application/json","save")

func apply_preferences():
	experience.configure()
	visuals.install(self)
	RenderingServer.global_shader_parameter_set("contact_light",1.0 if db.settings.occlusion else 0.0)
	if OS.get_name()=="Android":
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR if db.settings.rotate else DisplayServer.SCREEN_PORTRAIT)
	timer_on=db.settings.timer
	shot_size=db.settings.photo_size
	soundtrack.volume_db=-10+volume_offset(db.settings.music_level)
	soundtrack.set_enabled(db.settings.music)

func volume_offset(level):
	return linear_to_db(maxf(1,level)/80.0)

func save_preferences(values,destination):
	var before=db.settings
	db.settings=values
	var ok=Store.save(db)
	if not ok: db.settings=before
	apply_preferences()
	if destination: go(destination)
	if not ok: toast("Préférences non enregistrées · Vérifie l’espace libre")
	return ok

func set_preference(k,value,destination="Réglages"):
	var values=db.settings.duplicate()
	values[k]=value
	if k in ["music","sounds"] and value and not values[k+"_level"]:
		values[k+"_level"]=Options.DEFAULTS[k+"_level"]
	return save_preferences(values,destination)

func setting(k):
	set_preference(k,not db.settings[k])

func set_accent(i,c):
	if i>5 and db.points<20:
		toast("Le thème doré se débloque à 20 étoiles")
		return
	set_preference("accent",c)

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
var photo_tab=1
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
	var edge=min(W-26,H-417) if not wide else H-88
	var left=(W-edge)/2 if not wide else 14.0
	photo_rect=Rect2(left,73,edge,edge)
	panel(page,left-5,68,edge+10,edge+10,surface,13,2)
	photo_vp=SubViewport.new()
	photo_vp.size=Vector2i(840,840)
	photo_vp.transparent_bg=true
	photo_vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	page.add_child(photo_vp)
	if visuals.pixels(): visuals.attach(photo_vp,false,420)
	canvas=place(photo_vp,Control.new(),0,0,420,420)
	canvas.scale=Vector2.ONE*2
	var screen=TextureRect.new()
	screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	screen.texture=photo_vp.get_texture()
	place(page,screen,left,73,edge,edge)
	photo_bar=place(page,Control.new(),edge+26 if wide else 9,72 if wide else edge+85,W-edge-36 if wide else W-18,H-76 if wide else H-edge-90)
	render_scene()
	draw_controls()
	btn(page,"Pivoter",W-100,11,86,44,turn_screen,card,ink,14)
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
	if scene_id==5: scene.lighting.photo(scene_id,lighting)
	for p in cast: scene.put(p.d,p.x,p.y,p.h,p.angle)
	diorama=null
	if scene_id!=5:
		diorama=Diorama.new()
		# Ink is computed on transparent pixels. In a fully opaque set the
		# silhouette would disappear against a similarly coloured prop.
		# Keep the tabletop and its contact shadows on a separate plane.
		var scenery=scene
		if visuals.pixels():
			scenery=stage(canvas,0,0,420,420)
			scenery.actors=scene.actors.duplicate()
			canvas.move_child(scenery,0)
		scenery.vp.add_child(diorama)
		diorama.build(scenery,scene_id,lighting)
		if scenery!=scene:
			scene.vp.get_child(0).transform=scenery.vp.get_child(0).transform
			scene.lighting.photo(scene_id,lighting)
			freeze_preview(scenery.vp)
	for i in cast.size():
		if cast[i].get("clip",-1)<0 and cast[i].has("custom_pose"):
			Creator.apply_pose(scene.actors[i],cast[i].custom_pose)
		if cast[i].get("clip",-1)>=0:
			var movement=scene.actors[i].animate()
			movement.paused=true
			movement.sample(cast[i].clip,cast[i].phase)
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
	cast[who].clip=-1
	cast[who].d=(list[next_person] if list else demo(next_person)).duplicate(true)
	render_scene()
	draw_controls()

func select_photo_tab(index):
	photo_tab=index
	draw_controls()

const SET_NAMES=preload("res://scripts/scene_light.gd").SETS
const SET_THUMBS=[preload("res://art/set0.webp"),preload("res://art/set1.webp"),preload("res://art/set2.webp"),preload("res://art/set3.webp"),preload("res://art/set4.webp")]

func choose_set(id):
	if taking or id==scene_id: return
	if id==4 and db.points<5: return toast("Décor espace à 5 étoiles")
	scene_id=id
	render_scene()
	draw_controls()

func set_picker(w,step):
	var tw=(w-126)/2
	var h=step-5
	for i in 6:
		var on=scene_id==i
		var b=btn(photo_bar,"",122+i%2*tw,step+int(i/2)*step,tw-6,h,choose_set.bind(i),card,ink,14,12)
		var pw=tw-18
		if i<5:
			var preview=TextureRect.new()
			preview.texture=SET_THUMBS[i]
			preview.mouse_filter=MOUSE_FILTER_IGNORE
			preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			place(b,preview,6,4,pw,h-24)
		else:
			for z in 40:
				panel(b,6+z%10*pw/10,5+int(z/10)*(h-27)/4,pw/10+0.5,(h-27)/4+0.5,"b6c8d6" if (z+int(z/10))%2 else "e5eef5",0)
		var title="Espace · 5 ★" if i==4 and db.points<5 else SET_NAMES[i]
		label(b,title,2,h-22,tw-10,22,14,ink)
		if on:
			highlight(b)
			panel(b,8,7,21,21,RED,11)
			label(b,"✓",8,7,21,21,14,WHITE)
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
		SET_NAMES[scene_id],
		"Mème" if d.has("meme_id") and d.pose==0 else D.POSES[d.pose],
		"Mème" if d.has("meme_id") and d.mood==0 else D.MOODS[d.mood],
		["Jour","Soleil","Soir"][lighting],["Sans filtre","Chaud","Froid","Rosé"][effect],["Sans cadre","Blanc","Or","Indigo"][frame_id],
		"− Taille","+ Taille","Tourner","Étoiles "+("✓" if sticker else "–"),"3 s "+("✓" if timer_on else "–"),str(shot_size)+" px"]
	var heading=SET_NAMES[scene_id] if photo_tab==1 else d.name
	var frozen=cast[who].get("clip",-1)
	if photo_tab==0 and cast[who].has("custom_pose"):
		heading+=" · Pose personnalisée"
		controls[4]="Rétablir"
		controls[5]="Rétablir"
	if photo_tab==0 and frozen>=0:
		heading+=" · "+performance.Motion.NAMES[frozen]
		controls[4]="Rétablir"
		controls[5]="Rétablir"
	label(photo_bar,heading,9,0,w-138,step-5,19,ink,true,0)
	if photo_tab==0:
		btn(photo_bar,"Animer",w-112,0,102,step-7,performance.open.bind(self,d),accent,WHITE,15)
	else: label(photo_bar,["%d / %d"%[who+1,cast.size()],"%d / 6"%(scene_id+1),str(shot_size)+" px"][photo_tab],w-122,0,110,step-5,15,ink,false,2)
	for i in 3:
		tab(photo_bar,["Personnages","Décors","Effets"][i],4,step*(i+1),109,step-6,select_photo_tab.bind(i),photo_tab==i,true)
	if photo_tab==1: set_picker(w,step)
	var rows=[[[0,1,2],[4,5],[9,10,11]],[],[[6,7],[8,12],[13,14]]][photo_tab]
	for row in rows.size():
		var ids=rows[row]
		var tw=(w-126)/ids.size()
		for j in ids.size():
			var id=ids[j]
			var txt=controls[id]
			if id==0: txt="Suivant"
			if id in [4,5,6,7,8]: txt=["Pose","Humeur","Lumière","Filtre","Cadre"][id-4]+" · "+txt
			var b=btn(photo_bar,txt,122+j*tw,(row+1)*step,tw-6,step-6,photo_action.bind(id),card,ink,14,12)
			if id==0: b.accessibility_name="Personnage suivant"
			if (id in [0,2] and cast.size()==1) or (id==7 and scene_id==5):
				b.disabled=true
				b.modulate.a=0.56
	field(photo_bar,caption,"Texte de la photo",5,step*4+4,w-10,func(t): caption=t; caption_label.text=t)
	btn(photo_bar,"Partager",4,step*4+52,w*0.4-8,47,capture.bind("share"),card,ink)
	btn(photo_bar,"Photo PNG",w*0.4+4,step*4+52,w*0.6-8,47,capture.bind("photo"),accent,WHITE)

func photo_action(id):
	if taking: return
	var p=cast[who]
	if id in [4,5] and (p.has("custom_pose") or p.get("clip",-1)>=0):
		p.erase("custom_pose")
		p.clip=-1
		render_scene()
		draw_controls()
		return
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
	if id==13: set_preference("timer",timer_on,"")
	elif id==14: set_preference("photo_size",shot_size,"")
	elif id!=0: render_scene()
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
	if diorama:
		diorama.position_actor(who,p.x,p.y)
		if diorama.stage!=scene: diorama.stage.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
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
	var cols=3 if wide else 2
	var rows=2 if wide else 3
	var gap=12
	var tw=(W-32-gap*(cols-1))/cols
	var th=(H-(134 if wide else 226)-gap*(rows-1))/rows
	btn(page,"Pivoter",W-100,11,86,44,turn_screen,card,ink,14)
	var tones=["bfe8ff","ffdf99","adedd7","ffd890","e1ceff","ffc3d5"]
	for slot in 6:
		var i=[3,4,5,0,1,2][slot]
		var b=glass(page,16+slot%cols*(tw+gap),82+int(slot/cols)*(th+gap),tw,th,open_game.bind(i),16)
		b.accessibility_name=Games.NAMES[i]
		var ph=th-65
		var art=panel(b,6,6,tw-12,ph,tones[i],12)
		var pw=art.size.x
		if i==3:
			Games.Meme.place_scene(self,art,3,Rect2(0,0,pw,ph))
		else:
			var v=stage(art,0,0,pw,ph)
			var figure=demo([0,2,4,0,1,6][i])
			figure.pose=[1,0,2,0,3,2][i]
			var px=minf(ph*1.35,pw*0.98)
			v.put(figure,pw/2,px+ph*0.07,px,0.12)
			match i:
				0: label(art,"?",pw*0.72,ph*0.10,38,44,30,"1654ac")
				1:
					for x in [9,pw-39]:
						var tile=panel(art,x,ph/2-19,30,38,"ffffff",5)
						symbol(tile,"star",3,7,24)
				2:
					for j in 5: panel(art,9+j%2*(pw-39),5+j*ph*0.16,18+j*2,18+j*2,"f56576" if j==2 else "07a8ed",14)
				4:
					symbol(art,"music",10,9,31,"6630ab")
					symbol(art,"music",pw-40,ph-40,29,"6630ab")
				5:
					panel(art,pw/2-57,ph-22,114,11,"ffffff",6)
					panel(art,pw/2-17,ph-22,34,11,"078858",6)
					panel(art,pw/2+6,ph-28,7,23,RED,4)
		var record=0
		for k in 3: record=max(record,int(db.scores.get(Games.NAMES[i]+" "+str(k+1),0)))
		label(b,Games.NAMES[i],3,th-57,tw-6,29,18,ink)
		label(b,"Record  ·  %d"%record if record else ("40 scènes  ›" if i==3 else "Jouer  ›"),2,th-31,tw-4,25,14,tab_tint)
	label(page,"%d étoiles   ·   5 Espace    10 Nœud    20 Or"%db.points,8,H-(48 if wide else 133),W-16,42,15,ink)

func open_game(i):
	game_id=i
	go("Partie")

func difficulty(i):
	level=i
	go("Partie")

func play():
	running_game=Games.new()
	page.add_child(running_game)
	running_game.open(self,game_id,level)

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
	player.volume_db=(-9 if music else -3)+volume_offset(db.settings.music_level if music else db.settings.sounds_level)
	player.finished.connect(player.queue_free)
	player.play()

func _process(dt):
	if prefs.bench.running: prefs.bench.tick(dt)
	else: experience.adapt(dt)
	if route in modules: modules[route].tick(dt)
	if route=="Animations": performance.tick()
	if soundtrack.enabled!=db.settings.music: soundtrack.set_enabled(db.settings.music)
	if db.settings.music and not soundtrack.stream and not (route=="Cinéma" and is_instance_valid(modules["Cinéma"].monitor)):
		music_time-=dt
		if music_time<=0:
			tone([392,494,587,740,659,494,440,523,659,784,659,523,440,392,330,294][note%16],true)
			music_time=0.52 if note%4==3 else 0.32
			note+=1
