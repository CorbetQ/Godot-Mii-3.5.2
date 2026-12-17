extends RefCounted

# A tab always has the same location, label and action. Deep tools have a
# separate return path so that Back restores the list or profile of origin.
const TABS=["Accueil","Bibliothèque","Créer","Partage","Réglages"]
const ICONS=["home","library","plus","share","settings"]
const TILES=["Atelier","Dressing","Studio photo","Ma Plaza","Arcade","Tous les outils"]
const MARKS=["editor","closet","photo","brand","arcade","search"]
var ui
var trail=[]
var dialog
var dismiss
var restore_focus

func change_page(dst):
	var src=ui.route
	if dst==src: return
	if dst=="Accueil": trail.clear()
	elif dst in trail: trail.resize(trail.find(dst))
	elif src=="Collection" and dst=="Défis":
		trail.append(src)
	elif src in ["Outils","Créer","Ma Plaza","Fiche","Bibliothèque"] or (src=="Réglages" and (ui.prefs.section=="Guide des outils" or dst in ["Outils","Ma Plaza","Studio photo","Mises à jour"])):
		trail.append(src)

func back(fallback="Accueil"):
	ui.go(trail.back() if trail else fallback,true)

func tab(id):
	trail.clear()
	if id==1: return ui.filter_by(0)
	if id==4: ui.prefs.section=""
	if id==3 and ui.route=="Partage": return ui.select_share(0)
	ui.go(TABS[id])

const BAR_HEIGHT=76
const GRIP_HEIGHT=48
const FOLDED_OFFSET=BAR_HEIGHT-4
var moving_from=-1.0

func has_bar():
	return ui.route in TABS or ui.route=="Arcade"

func dock():
	# Clip to the actual safe area. On edge-to-edge displays the pixels
	# below it are visible behind Android's gesture indicator.
	var collapsible=ui.db.settings.collapse
	var opened=not collapsible or ui.experience.unfolded
	var height=BAR_HEIGHT+(GRIP_HEIGHT if collapsible else 0)
	var frame=ui.place(ui.page,Control.new(),0,ui.size.y-height,ui.W,height)
	frame.name="Navigation"
	frame.clip_contents=true
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var target=0 if opened else FOLDED_OFFSET
	var drawer=ui.place(frame,Control.new(),0,target,ui.W,height)
	drawer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if collapsible:
		var handle=ui.btn(drawer,"",ui.W/2-48,1,96,44,toggle_dock.bind(drawer),ui.card,ui.ink,14,22)
		handle.accessibility_name="Masquer la navigation" if opened else "Afficher la navigation"
		ui.panel(handle,27,19,42,5,ui.ink,3)
	var page=ui.place(drawer,Control.new(),0,height-BAR_HEIGHT,ui.W,BAR_HEIGHT)
	page.name="Tabs"
	page.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var bar=ui.panel(page,0,0,ui.W,BAR_HEIGHT,ui.card,0)
	ui.visuals.skin.tone(ui,bar,ui.card,ui.W,BAR_HEIGHT,ui.visuals.skin.Role.BAR)
	ui.panel(page,0,0,ui.W,1,ui.visuals.skin.line,0)
	var span=(ui.W-6)/5
	for i in 5:
		var extra=8.0
		var width=span+extra*2 if i==1 else (span-extra if i in [0,2] else span)
		var start=3+i*span+[0,-extra,extra,0,0][i]
		var b=ui.btn(page,"",start,4,width,68,tab.bind(i),"00000000")
		var active=TABS[i]==ui.route
		var tint=ui.tab_tint if active else ui.ink
		if ui.db.settings.console==8 and active:
			ui.panel(b,width/2-24,1,48,36,ui.ink,1)
			ui.symbol(b,ICONS[i],width/2-14,6,28,ui.canvas_color)
		elif ui.db.settings.console==9:
			var disc=ui.panel(b,width/2-19,0,38,38,ui.card,20,1,1)
			var colors=["00a692","e3494d","f8851e","0088de","727b85"]
			if active:
				var outline=disc.get_theme_stylebox("panel")
				outline.border_color=Color(ui.visuals.skin.marker)
				outline.set_border_width_all(3)
			ui.symbol(b,ICONS[i],width/2-12,7,24,Color(colors[i]).lightened(.27 if ui.dark else 0.).to_html(false))
		else:
			if active and i!=2:
				ui.panel(b,width/2-27,1,54,36,ui.muted_theme,18)
			if i==2:
				ui.panel(b,(width-48)/2,0,48,37,ui.RED,17)
				ui.symbol(b,"plus",width/2-13,5,26,ui.WHITE)
			else:
				ui.symbol(b,ICONS[i],width/2-14,6,28,tint)
		if active: ui.panel(b,width/2-11,62,22,3,tint,2)
		ui.label(b,TABS[i],0,38,width,23,13,tint)
		b.accessibility_name=TABS[i]+(", sélectionné" if active else "")
		b.disabled=not opened
		if not opened: b.focus_mode=Control.FOCUS_NONE
	if moving_from>=0 and ui.db.settings.motion and ui.db.settings.effects:
		drawer.position.y=moving_from
		var slide=drawer.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		slide.tween_property(drawer,"position:y",target,0.19)
		if not opened: slide.tween_callback(page.hide)
	else:
		page.visible=opened

func toggle_dock(drawer):
	# A fresh layout reserves the grip above the tabs on every route.
	# A second press continues from the current animation position.
	var restore=drawer.get_child(0).has_focus()
	moving_from=drawer.position.y
	ui.experience.unfolded=not ui.experience.unfolded
	ui.go(ui.route,true)
	moving_from=-1.0
	if restore: ui.page.get_node("Navigation").get_child(0).get_child(0).grab_focus()

func home():
	if ui.db.settings.console in [8,9]: return ui.visuals.home.build(ui,self)
	if ui.db.settings.console==5: return ui.visuals.editor.channel_home(ui)
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var end=minf(h*0.45,464)
	var draft=not ui.db.draft.is_empty()
	var person=ui.db.draft if draft else ui.current()
	var first=not draft and ui.selected<0
	var hero=ui.panel(page,0,-28,w,end+28,ui.RED,28)
	var landscape=ui.db.settings.console in [1,2,3,4]
	if landscape: ui.visuals.backdrop(page,w,end)
	elif ui.db.settings.console>=6:
		ui.visuals.skin.tone(ui,hero,ui.RED,w,end+28,ui.visuals.skin.Role.HERO)
		ui.panel(page,0,0,w,72,ui.RED,0)
	else: ui.paint(page,"spotlight",0,0,w,end).clip_contents=true
	ui.symbol(page,"brand",18,16,42,ui.WHITE)
	ui.label(page,"Mii Plaza",68,13,w-238,46,26,ui.WHITE,true,0)
	var music=ui.db.settings.music
	var song=ui.btn(page,"",w-151,15,45,44,ui.setting_home.bind("music"),ui.visuals.skin.deep,ui.WHITE,16,22)
	song.accessibility_name="Couper la musique" if music else "Activer la musique"
	ui.symbol(song,"music" if music else "muted",10,10,24,ui.WHITE)
	var score=ui.btn(page,"",w-96,15,80,44,ui.go.bind("Arcade"),ui.WHITE,ui.INK,16,22)
	ui.symbol(score,"star",10,10,24,ui.RED)
	ui.label(score,ui.db.points,35,0,39,44,16,ui.INK)
	score.accessibility_name="Arcade, %d étoiles"%ui.db.points
	var cy=(end+57)/2
	if landscape:
		ui.panel(page,22,cy-113,166,111,"101428",5)
		ui.panel(page,25,cy-110,160,105,ui.RED,4)
	var status="BROUILLON" if draft else ("MODÈLE" if first else "MON MII")
	if not draft and not first and ui.active().size()>1:
		ui.btn(page,"Changer de Mii  ›",23,cy-118,164,42,ui.choose_avatar,ui.visuals.skin.deep,ui.WHITE,15,21)
	else:
		ui.label(page,status,34 if landscape else 24,cy-101,w*0.42,30,15,ui.WHITE,true,0)
	ui.label(page,person.name,33 if landscape else 22,cy-76,151 if landscape else w*0.46,68,47,ui.WHITE,true,0)
	var title="Reprendre  ›" if draft else ("Créer mon Mii" if first else "Modifier  ›")
	ui.btn(page,title,23,cy+13,164,50,ui.go.bind("Créer") if first else ui.edit_featured,ui.WHITE,ui.INK,17,25)
	ui.btn(page,"Animations",23,cy+72,164,45,ui.performance.open.bind(ui,person),ui.visuals.skin.deep,ui.WHITE,16,22)
	var vw=w*0.55
	var vh=end-65
	ui.view=ui.stage(page,w-vw,60,vw,vh)
	ui.view.lighting.glasshouse(ui.db.settings.quality>0 and ui.db.settings.occlusion)
	var size_px=minf(vh*0.90,vw*1.38)
	var y=vh*0.94
	var host=ui.view.put(person,vw/2,y,size_px,-0.09)
	ui.view.fit_full_body(host,vh*0.06)
	if ui.db.settings.motion:
		host.animate()
		var hit=ui.btn(page,"",w-vw+20,66,vw-20,vh-10,ui.react.bind(host),"00000000")
		hit.accessibility_name="Faire réagir le Mii"
	else: ui.freeze_preview(ui.view.vp)
	var gap=12.0
	var tw=(w-48)/2
	var th=(h-76-end-36-gap*2)/3
	var actions=[ui.edit_featured,ui.open_dressing,ui.go.bind("Studio photo"),ui.go.bind("Ma Plaza"),ui.go.bind("Arcade"),ui.go.bind("Outils")]
	for i in 6:
		var tile=ui.btn(page,"",18+(tw+gap)*(i%2),end+18+(th+gap)*int(i/2),tw,th,actions[i],ui.card,ui.ink,16,18)
		tile.accessibility_name=TILES[i]
		var disc=minf(62,th*0.56)
		var side=roundf(disc*0.66)
		var top=(th-disc-32)*0.5
		if landscape and not ui.contrast:
			var badge=ui.panel(tile,0,0,tw,th,ui.card,1)
			var art=ShaderMaterial.new()
			art.shader=ui.visuals.home.ART
			art.set_shader_parameter("extent",Vector2(tw,th))
			art.set_shader_parameter("index",i)
			badge.material=art
		elif not ui.visuals.pixels(): ui.panel(tile,(tw-disc)/2,top,disc,disc,ui.muted_theme,roundi(disc*0.5))
		var tint=ui.tab_tint
		if landscape and not ui.dark and not ui.contrast:
			match ui.db.settings.console:
				1: tint=["8a0434","002a88","503000","003b00","440096","0057a4"][i]
				2,4: tint=["a81f68","1543ae","993c11","016b40","552399","075d73"][i]
		var mark=ui.symbol(tile,MARKS[i],(tw-side)/2,top+(disc-side)/2,side,tint)
		if ui.db.settings.motion and ui.db.settings.effects:
			mark.pivot_offset=Vector2.ONE*side/2
			mark.scale=Vector2.ONE*0.77
			mark.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(mark,"scale",Vector2.ONE,0.22).set_delay(i*0.028)
		ui.label(tile,TILES[i],2,top+disc+3,tw-4,26,17,ui.ink)
	dock()

func create():
	var p=ui.page
	var w=ui.W
	var room=ui.H-76-82
	var muted="bec7d5" if ui.dark else "566175"
	var top=82.0
	var draft=ui.db.draft
	if draft:
		var b=ui.btn(p,"",17,top,w-34,66,ui.edit_featured,ui.muted_theme)
		ui.symbol(b,"editor",16,17,32,ui.visuals.skin.marker)
		ui.label(b,"Reprendre le brouillon",61,7,w-137,26,17,ui.ink,true,0)
		ui.label(b,draft.name,61,32,w-137,24,15,muted,false,0)
		ui.label(b,"›",w-80,6,35,54,30,ui.ink)
		top+=78
	ui.label(p,"Partir d’un modèle",19,top,w-40,33,21,ui.ink,true,0)
	var stride=clampf(room*0.122,72,93)
	var row=minf((ui.H-76-top-62-3*stride)/2,179)
	var tw=(w-26)/4
	for i in 8:
		var d=ui.starter(i)
		var b=ui.glass(p,17+(i%4)*tw,top+41+int(i/4)*row,tw-8,row-9,ui.show_id.bind(-1-i),15)
		ui.thumbnail(b,d,tw-8,row-46,false,-1,true)
		ui.label(b,d.name,2,row-42,tw-12,30,15,ui.ink)
		b.accessibility_name="Créer à partir de "+d.name
	top+=51+row*2
	var actions=[
		["scan","Face2Mii","Prendre une photo ou ouvrir la galerie",ui.face_creator.start.bind(ui)],
		["receive","Importer un Mii","Scanner un QR ou choisir un fichier",ui.open_inbox],
		["face","Fusionner deux Mii","Mélanger leurs traits dans l’Atelier",ui.go.bind("Fusion")]]
	for i in actions.size():
		var entry=actions[i]
		var height=stride-8
		var b=ui.glass(p,17,top+stride*i,w-34,height,entry[3],16)
		ui.symbol(b,entry[0],17,height/2-15,30,ui.visuals.skin.marker)
		ui.label(b,entry[1],61,height/2-26,w-134,28,17,ui.ink,true,0)
		ui.label(b,entry[2],61,height/2,w-134,25,14,muted,false,0)
		ui.label(b,"›",w-80,0,35,height,30,muted)

func close_dialog():
	if not is_instance_valid(dialog): return
	dialog.queue_free()
	dialog=null
	dismiss=Callable()
	if is_instance_valid(restore_focus) and restore_focus.is_inside_tree(): restore_focus.grab_focus()

func answer(action):
	close_dialog()
	if action.is_valid(): action.call()

func confirm(title,detail,accept,action,cancel="Annuler",on_cancel=Callable(),resume=false,alternative="",on_alternative=Callable()):
	close_dialog()
	if is_instance_valid(ui.toast_node): ui.toast_node.queue_free()
	restore_focus=ui.get_viewport().gui_get_focus_owner()
	if restore_focus: restore_focus.release_focus()
	var shade=ColorRect.new()
	shade.color=Color(Color(ui.visuals.skin.deep).darkened(0.67),0.6)
	dialog=ui.place(ui.page,shade,0,0,ui.W,ui.size.y)
	dismiss=answer.bind(on_cancel)
	var w=minf(ui.W-40,414.0)
	var height=257 if alternative.is_empty() else 316
	var panel=ui.panel(dialog,(ui.W-w)/2,(ui.H-height)/2,w,height,ui.card,22,6)
	ui.label(panel,title,12,16,w-24,38,21,ui.ink)
	var desc=ui.label(panel,detail,19,55,w-38,64,16,ui.ink,false)
	desc.add_theme_font_size_override("font_size",16)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if ui.db.settings.motion and ui.db.settings.effects:
		panel.pivot_offset=panel.size/2
		panel.scale=Vector2.ONE*0.94
		panel.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(panel,"scale",Vector2.ONE,0.21)
	var ok=ui.btn(panel,accept,18,129,w-36,49,answer.bind(action),ui.RED,ui.WHITE,16,15)
	var buttons=[ok]
	if alternative:
		buttons.append(ui.btn(panel,alternative,18,188,w-36,49,answer.bind(on_alternative),ui.card,"ff969c" if ui.dark else "b71430",16,15))
	var no=ui.btn(panel,cancel,18,height-69,w-36,49,dismiss,ui.surface,ui.ink,16,15)
	buttons.append(no)
	# Keep keyboard focus in the modal until an explicit decision.
	for i in buttons.size():
		var b=buttons[i]
		for dir in ["focus_next","focus_neighbor_bottom","focus_neighbor_right"]:
			b.set(dir,b.get_path_to(buttons[(i+1)%buttons.size()]))
		for dir in ["focus_previous","focus_neighbor_top","focus_neighbor_left"]:
			b.set(dir,b.get_path_to(buttons[i-1]))
	if resume: dismiss=answer.bind(action)
	if OS.get_name()!="Android": (ok if resume else no).grab_focus()
