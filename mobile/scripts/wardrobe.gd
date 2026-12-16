extends RefCounted
const Clothes=preload("res://scripts/island_clothes.gd")
const Wear=preload("res://scripts/outfit.gd")
const Grid=preload("res://scripts/pixel_grid.gd")
const TABS=["Hauts","Bas","Chaussures","Motif","Looks"]
const COLOR_NAMES={"top":"Haut","trim":"Détails","pants":"Bas","feet":"Chaussures"}
const COLORS=["fffdf8","b9c9d4","586378","252535","774233","d18b5d","ed404b","ff873e","ffca32","a5d034","23af7d","14bccc","228ae5","2540a1","8153cc","ef61a8","ffc8cc","ffdfb4","fff4ad","c5f2ca","a2f1e7","a8dbff","cebffa","ffc7ee"]
var ui
var avatar={}
var stack=[]
var redo=[]
var section=0
var dye=""
var brush="1"
var mirror=false
var close=false
var angle=0.0
var pane
var preview
var actor
var spin
var grid
var pending_redraw=false

var quick_entry=false
var island_only=false
var pages=[0,0,0,0,0]
var saved_mode=false
var deleting=false
var patterns=false
var filling=false
var prompt=""
var undo_buttons=[]
var zoom_button
var foot
var badge

func start(app,quick=false,island=false):
	ui=app
	island_only=island
	quick_entry=quick
	avatar=ui.a.duplicate(true)
	stack.clear()
	redo.clear()
	pages=[int(avatar.shirt/6),int(avatar.outfit.cut/6),int(avatar.outfit.shoe/6),0,0]
	section=4 if quick else 0
	if island_only: sync_pages()
	dye=""
	angle=0.0
	brush="1"
	mirror=false
	close=false
	saved_mode=false
	deleting=false
	patterns=false
	filling=false
	prompt=""
	ui.go("Dressing")

func finish(apply):
	if not apply and quick_entry and not ui.db.draft:
		ui.a={}
		ui.edit_id=-1
	var changed=apply and avatar!=ui.a
	if changed:
		ui.remember()
		ui.a=avatar.duplicate(true)
		ui.draft()
	avatar={}
	stack.clear()
	redo.clear()
	if quick_entry and not apply: ui.hub.back()
	else: ui.go("Atelier")
	if changed: ui.toast("Tenue appliquée · Pense à enregistrer ton Mii")

func back():
	if prompt!="": prompt=""
	elif dye!="": dye=""
	elif patterns: patterns=false
	elif deleting: deleting=false
	elif saved_mode:
		saved_mode=false
		pages[4]=0
	elif avatar!=ui.a: prompt="discard"
	else:
		finish(false)
		return
	draw()

func remember():
	stack.append(avatar.duplicate(true))
	if stack.size()>48: stack.pop_front()
	redo.clear()
	sync_buttons()

func sync_buttons():
	# Sewing also updates the history while the fitting controls are off screen.
	if ui.route!="Dressing": return
	for i in 2:
		var b=undo_buttons[i]
		b.disabled=(stack if i==0 else redo).is_empty() or prompt!=""
		b.modulate.a=0.45 if b.disabled else 1.0

func undo(forward):
	var src=redo if forward else stack
	if src.is_empty(): return
	var target=stack if forward else redo
	target.append(avatar)
	avatar=src.pop_back()
	sync_pages()
	refresh()
	draw()

func sync_pages():
	if island_only:
		for i in 5:
			pages[i]=int(maxi(0,avatar.outfit[Clothes.KEYS[i]]-(0 if i==4 else 1))/6)
		return
	pages[0]=int(avatar.shirt/6)
	pages[1]=int(avatar.outfit.cut/6)
	pages[2]=int(avatar.outfit.shoe/6)

func enter_tab(index):
	section=index
	dye=""
	patterns=false
	deleting=false
	if saved_mode: pages[4]=0
	saved_mode=false
	close=section==3 and not island_only
	if close: angle=0
	refresh()
	draw()

func toggle_zoom():
	close=not close
	refresh()

func stop_spin():
	if spin and spin.is_valid(): spin.kill()

func turn():
	stop_spin()
	angle=wrapf(angle+PI/2,-PI,PI)
	actor.rotation.y=angle

func rotate(event):
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		stop_spin()
		angle=wrapf(angle+event.relative.x*0.018,-PI,PI)
		actor.rotation.y=angle

func build():
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var wide=w>h
	var split=w*0.408 if wide else 0
	var top=70 if wide else h*0.465
	var vw=split if wide else w
	var vh=h-137 if wide else top-74
	ui.paint(page,"portrait_stage",14,75,vw-28,vh-12)
	foot=ui.paint(page,"shadow",vw/2-70,68+vh-34,140,24)
	preview=ui.stage(page,0,68,vw,vh)
	var drag=ui.place(page,Control.new(),0,68,vw,vh)
	drag.gui_input.connect(rotate)
	undo_buttons=[]
	for i in 2:
		undo_buttons.append(ui.btn(page,["↶","↷"][i],vw-60,82+i*55,47,47,undo.bind(i==1),ui.card,ui.ink,25,24))
	zoom_button=ui.btn(page,"Zoom",12,82,73,47,toggle_zoom,ui.card,ui.ink,15,23)
	ui.btn(page,"Tourner",12,137,73,47,turn,ui.card,ui.ink,14,23)
	ui.btn(page,"Tête",12,192 if island_only else 244,73,43,open_head,ui.accent,ui.WHITE,15,21)
	if not island_only:
		ui.btn(page,"Style +",vw-85,192,73,45,ui.go.bind("Style"),ui.accent,ui.WHITE,15,22)
		ui.btn(page,"Couture",12,192,73,45,ui.go.bind("Couture"),ui.card,ui.ink,14,22)
		if vh>=232:
			ui.btn(page,"Île  ›",vw-85,244,73,43,ui.modules.Style.open_collection,ui.accent if avatar.outfit.island_top else ui.card,ui.WHITE if avatar.outfit.island_top else ui.ink,15,22).accessibility_name="Collection Île"
	badge=ui.btn(page,"Surprise",w-107,11,92,44,shuffle,ui.card,ui.ink,14)
	pane=ui.place(page,Control.new(),split,top,w-split,h-top-67)
	ui.btn(page,"Annuler",14,h-59,w*0.32,48,cancel,ui.card,ui.ink,16)
	ui.btn(page,"Appliquer la tenue",w*0.32+25,h-59,w*0.68-39,48,apply_changes,ui.accent,ui.WHITE,17)
	refresh()
	draw()

func open_head():
	if not prompt:
		ui.modules.Style.open_head()

func cancel():
	if prompt!="":
		back()
		return
	if avatar==ui.a: finish(false)
	else:
		prompt="discard"
		draw()

func apply_changes():
	if prompt=="": finish(true)
	else: back()

func refresh():
	pending_redraw=false
	if ui.route!="Dressing" or not is_instance_valid(preview): return
	preview.clear()
	zoom_button.text="Entier" if close else "Zoom"
	foot.visible=not close
	var vh=preview.size.y
	var ratio=ui.Stage.Puppet.height_ratio(avatar.height)
	var h=(vh-24)*(0.86 if avatar.accessory>=4 else 0.90)/(1.0+(ratio-1.0)*0.49)
	var bottom=vh-21
	if close:
		h=vh*[2.42,2.54,3.8,2.57,1.58][section]/ratio
		bottom=vh/2+h*[0.335,0.136,0.065,0.328,0.23][section]*ratio
	actor=preview.put(avatar,preview.size.x/2,bottom,h,angle)
	if not close and (island_only or Wear.head_id(avatar) or avatar.outfit.model):
		preview.fit_full_body(actor,18)
	if not close and ui.db.settings.motion: actor.animate()

func configure(d,id):
	if island_only:
		Clothes.select(d.outfit,section,id)
		return
	Clothes.reset(d.outfit)
	match section:
		0: d.shirt=id
		1: d.outfit.cut=id
		2: d.outfit.shoe=id
		4:
			if saved_mode:
				d.accessory=ui.db.looks[id].get("accessory",0)
				d.shirt=ui.db.looks[id].shirt
				d.outfit=ui.db.looks[id].outfit.duplicate()
			else: Wear.look(d,id)

var removal=-1
func pick(id):
	if deleting:
		removal=id
		prompt="delete"
		draw()
		return
	remember()
	configure(avatar,id)
	sync_pages()
	refresh()
	if not close and ui.db.settings.motion:
		actor.motion.play(16)
		actor.motion.speed=1.6
	draw()

func shuffle():
	if prompt!="": return
	remember()
	if island_only:
		for slot in [1,2,0]:
			Clothes.select(avatar.outfit,slot,randi_range(1,Clothes.TITLES[slot].size()))
	else:
		Clothes.reset(avatar.outfit)
		avatar.shirt=randi()%Wear.TOPS.size()
		avatar.outfit.cut=randi()%Wear.BOTTOMS.size()
		avatar.outfit.shoe=randi()%Wear.SHOES.size()
	for k in ["top","trim","pants","feet"]: avatar.outfit[k]=COLORS.pick_random()
	sync_pages()
	refresh()
	if not close and ui.db.settings.motion:
		actor.motion.play(15)
		actor.rotation.y=angle-TAU
		spin=actor.create_tween()
		spin.tween_property(actor,"rotation:y",angle,0.61).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	draw()

func save_look():
	var look=Wear.snapshot(avatar)
	if look in ui.db.looks:
		show_saved(true)
		pages[4]=int(ui.db.looks.find(look)/6)
		draw()
		ui.toast("Cette tenue est déjà dans Mes tenues")
		return
	elif ui.db.looks.size()>=Wear.MAX_SAVED:
		ui.toast("12 tenues · Retire une tenue pour libérer une place")
		show_saved(true)
		return
	else:
		ui.db.looks.push_front(look)
		ui.save()
	show_saved(true)

func show_saved(on):
	saved_mode=on
	deleting=false
	pages[4]=0
	draw()

func manage():
	deleting=not deleting
	draw()

func remove_look():
	ui.db.looks.remove_at(removal)
	ui.save()
	deleting=false
	prompt=""
	pages[4]=min(pages[4],max(0,int((ui.db.looks.size()-1)/6)))
	draw()

func page_by(delta,count):
	pages[section]=posmod(pages[section]+delta,count)
	draw()

func draw():
	for n in pane.get_children():
		pane.remove_child(n)
		n.queue_free()
	var w=pane.size.x
	var h=pane.size.y
	sync_buttons()
	badge.disabled=prompt!=""
	ui.panel(pane,12,0,w-24,1,ui.surface,0)
	if prompt!="":
		var leave=prompt=="discard"
		ui.label(pane,"Abandonner les modifications ?" if leave else "Retirer la tenue %d ?"%(removal+1),14,h/2-105,w-28,46,19,ui.ink)
		ui.label(pane,"Les tenues mémorisées seront conservées." if leave else "Ton Mii gardera ses vêtements.",12,h/2-61,w-24,38,15,ui.ink,false)
		ui.btn(pane,"Continuer à modifier" if leave else "Garder",36,h/2,w-72,47,back,ui.card,ui.ink,16)
		ui.btn(pane,"Abandonner" if leave else "Retirer",36,h/2+57,w-72,47,finish.bind(false) if leave else remove_look,"be394a",ui.WHITE)
		return
	if dye!="":
		palette(w,h)
		return
	if patterns:
		stamps(w,h)
		return
	if island_only: return draw_island(w,h)
	var rail=section!=3 and h>=328
	var offset_y=7 if not rail else 47
	if rail:
		ui.label(pane,avatar.name,16,0,w-182,42,21,ui.ink,true,0)
		ui.label(pane,"Mes tenues" if saved_mode else TABS[section],w-161,0,144,42,15,ui.ink,false,2)
	var step=(w-28)/5.0
	var inset=[0,-4,-12,12,6,0]
	for i in 5:
		if rail:
			var stride=(h-108)/5
			ui.tab(pane,TABS[i],10,offset_y+i*stride,109,stride-4,enter_tab.bind(i),i==section,true)
		else:
			ui.tab(pane,TABS[i],16+i*step+inset[i],8,step-4+inset[i+1]-inset[i],44,enter_tab.bind(i),i==section)
	if section==3:
		if avatar.outfit.island_top:
			ui.label(pane,"Motifs de la collection Île",12,h*0.36,w-24,42,18,ui.ink)
			ui.btn(pane,"Choisir un imprimé",24,h*0.36+55,w-48,46,ui.modules.Style.open_collection.bind(4),ui.accent,ui.WHITE)
			return
		painter(w,h)
		return
	var names=ui.db.looks if saved_mode else [Wear.TOPS,Wear.BOTTOMS,Wear.SHOES,[],Wear.LOOKS][section]
	var count=ceili(names.size()/6.0)
	var cols=2 if rail else 3
	var first=128 if rail else 18
	var y0=offset_y if rail else 59
	var tw=(w-first-11)/cols
	var th=(h-y0-60)/(3 if rail else 2)
	var selected_look=Wear.snapshot(avatar)
	for i in 6:
		var id=pages[section]*6+i
		if id>=names.size(): break
		var d=avatar.duplicate(true)
		d.pose=0
		d.weight=64
		d.height=64
		configure(d,id)
		var selected=Wear.snapshot(d)==selected_look
		var b=ui.glass(pane,first+(i%cols)*tw,y0+int(i/cols)*th,tw-7,th-6,pick.bind(id),15)
		if selected: ui.highlight(b)
		var title=("Tenue %d"%(id+1) if saved_mode else names[id][0]) if section==4 else names[id]
		if section==4 and (Wear.head_id(d) or d.outfit.model):
			ui.thumbnail(b,d,tw-7,th-29,false,-1,true)
			ui.label(b,title,0,th-32,tw-7,23,14,ui.ink)
		elif th<90:
			ui.thumbnail(b,d,tw*0.43,th-6,false,section)
			ui.label(b,title,tw*0.44,0,tw*0.56-9,th-6,13,ui.ink)
		else:
			ui.thumbnail(b,d,tw-7,th-29,false,section)
			ui.label(b,title,0,th-32,tw-7,23,14,ui.ink)
		if selected or deleting:
			ui.panel(b,6,6,24,24,"c6334e" if deleting else "327b39",12,1)
			ui.label(b,"×" if deleting else "✓",6,4,24,26,17,ui.WHITE)
	if saved_mode and not deleting and not names.is_empty() and names.size()<Wear.MAX_SAVED and pages[4]*6+6>names.size():
		var index=names.size()%6
		var b=ui.btn(pane,"",first+index%cols*tw,y0+int(index/cols)*th,tw-7,th-6,save_look,"31516e" if ui.dark else "d6f1f8",ui.ink,14,14)
		ui.label(b,"+",0,th*0.5-37,tw-7,38,28,ui.ink)
		ui.label(b,"Mémoriser",0,th*0.5,tw-7,28,14,ui.ink)
	if names.is_empty():
		ui.label(pane,"Aucune tenue mémorisée",14,h/2-34,w-28,38,19,ui.ink)
		ui.label(pane,"Garde la tenue affichée pour un autre Mii.",14,h/2+3,w-28,38,15,ui.ink,false)
	var y=h-56
	var start=16
	if count>1:
		ui.btn(pane,"‹",16,y,44,45,page_by.bind(-1,count),ui.card,ui.ink,26,14)
		ui.label(pane,"%d / %d"%[pages[section]+1,count],61,y,45,45,14,ui.ink)
		ui.btn(pane,"›",107,y,44,45,page_by.bind(1,count),ui.card,ui.ink,26,14)
		start=159
	var width=(w-12-start)/2
	if section==4:
		ui.btn(pane,"Catalogue" if saved_mode else "Mes tenues",start,y,width-6,45,show_saved.bind(not saved_mode),ui.card,ui.ink,14,14)
		if saved_mode and not names.is_empty():
			ui.btn(pane,"Terminé" if deleting else "Retirer…",start+width,y,width-6,45,manage,ui.card,ui.ink,14,14)
		else:
			ui.btn(pane,"Mémoriser",start+width,y,width-6,45,save_look,ui.accent,ui.WHITE,14,14)
	else:
		for i in 2:
			var k=["top","pants","feet"][section] if not i else "trim"
			var b=ui.btn(pane,"",start+width*i,y,width-6,45,open_dye.bind(k),ui.card,ui.ink,14,14)
			ui.panel(b,8,9,27,27,color_for(k),14,2,2)
			ui.label(b,"Couleur" if not i else "Détails",35,0,width-44,45,14,ui.ink)

func draw_island(w,h):
	var dx=(w-20)/5.0
	for i in 5:
		ui.tab(pane,["Hauts","Bas","Pieds","Tenues","Motifs"][i],13+i*dx,6,dx-6,43,enter_tab.bind(i),i==section)
	var patterns_tab=section==4
	var count=18 if patterns_tab else Clothes.TITLES[section].size()
	var total=ceili(count/6.0)
	var first=pages[section]*6
	var tw=(w-20)/3
	var th=(h-116)/2
	for i in 6:
		var n=first+i
		if n>=count: break
		var id=n if patterns_tab else n+1
		var text=("Uni" if not id else "Motif %02d"%id) if patterns_tab else Clothes.TITLES[section][n]
		var b=ui.glass(pane,13+(i%3)*tw,56+int(i/3)*th,tw-6,th-6,pick.bind(id))
		b.accessibility_name=text
		var d=avatar.duplicate(true)
		configure(d,id)
		d.pose=0
		d.weight=64
		d.height=64
		ui.thumbnail(b,d,tw-6,th-29,false,[0,1,2,4,0][section])
		ui.label(b,text,2,th-29,tw-10,21,13,ui.ink)
		if d.outfit==avatar.outfit: ui.highlight(b)
	var y=h-54
	if total>1:
		ui.btn(pane,"‹",13,y,44,44,page_by.bind(-1,total),ui.card,ui.ink,23)
		ui.label(pane,"%d / %d"%[pages[section]+1,total],60,y,57,44,15,ui.ink)
		ui.btn(pane,"›",120,y,44,44,page_by.bind(1,total),ui.card,ui.ink,23)
	if patterns_tab:
		ui.label(pane,"Pour la tenue classique",172,y,w-185,44,14,ui.ink)
	elif section==3:
		ui.btn(pane,"Reprendre mes pièces",172,y,w-185,44,resume_pieces,ui.card,ui.ink,14).disabled=not avatar.outfit.island_suit
	else:
		var k=["top","pants","feet"][section]
		var b=ui.btn(pane,"Couleur",172,y,w-185,44,open_dye.bind(k),ui.card,ui.ink,15)
		ui.panel(b,9,9,26,26,color_for(k),13,1,1)

func resume_pieces():
	remember()
	avatar.outfit.island_suit=0
	enter_tab(0)

func color_for(k):
	return Wear.top(avatar) if k=="top" else Color(avatar.outfit[k])

func open_dye(k):
	dye=k
	draw()

func change_color(value):
	remember()
	if dye in ["top","pants","feet"]: avatar.outfit.island_print=0
	avatar.outfit[dye]=value
	dye=""
	refresh()
	draw()

func close_custom():
	if ui.route=="Dressing" and dye!="":
		dye=""
		draw.call_deferred()

func custom_color(c):
	if dye=="": return
	if dye in ["top","pants","feet"]: avatar.outfit.island_print=0
	avatar.outfit[dye]=c.to_html(false)
	request_refresh()

func palette(w,h):
	ui.btn(pane,"‹ Retour",17,8,89,41,back,ui.card,ui.ink,15,12)
	var name=COLOR_NAMES.get(dye,"Encre "+dye.right(1))
	ui.label(pane,name,110,7,w-220,42,18,ui.ink)
	var custom=ColorPickerButton.new()
	custom.color=color_for(dye)
	custom.edit_alpha=false
	custom.pressed.connect(remember)
	custom.color_changed.connect(custom_color)
	custom.popup_closed.connect(close_custom)
	ui.place(pane,custom,w-98,8,80,40)
	var tw=(w-30)/6
	var th=(h-109)/4
	for i in COLORS.size():
		var c=Color(COLORS[i])
		var b=ui.btn(pane,"",18+tw*(i%6),57+th*int(i/6),tw-6,th-6,change_color.bind(COLORS[i]),c,ui.ink,16,13)
		if color_for(dye).to_html(false)==COLORS[i]:
			ui.label(b,"✓",0,0,tw-6,th-6,21,ui.WHITE if c.srgb_to_linear().get_luminance()<0.18 else ui.INK)
	if dye=="top":
		ui.btn(pane,"Suivre la couleur préférée",24,h-50,w-48,40,change_color.bind(""),ui.card,ui.ink,15)
	else:
		ui.label(pane,"Touche la couleur en haut pour la personnaliser",14,h-50,w-28,41,14,ui.ink)

func request_refresh():
	if not pending_redraw:
		pending_redraw=true
		refresh.call_deferred()

func paint_art(art):
	avatar.outfit.art=art
	request_refresh()

func tool(id):
	brush=id
	draw()

func toggle_mirror():
	mirror=not mirror
	draw()

func clear_art():
	if avatar.outfit.art=="": return
	remember()
	avatar.outfit.art=""
	refresh()
	draw()

func toggle_fill():
	filling=not filling
	draw()

func templates():
	patterns=true
	draw()

func stamp(id):
	remember()
	avatar.outfit.art=Wear.pattern(id)
	patterns=false
	refresh()
	draw()

func fabric():
	return Color(avatar.outfit.trim) if avatar.shirt==7 else Wear.top(avatar)

func stamps(w,h):
	ui.btn(pane,"‹ Retour",17,8,90,44,back,ui.card,ui.ink,15,12)
	ui.label(pane,"Modèles de motif",112,8,w-134,44,18,ui.ink)
	var tw=(w-29)/3
	var th=(h-62)/2
	for i in 6:
		var b=ui.glass(pane,18+(i%3)*tw,59+int(i/3)*th,tw-7,th-6,stamp.bind(i),14)
		var side=min(tw-18,th-34)
		var sample=ui.place(b,Grid.new(),(tw-7-side)/2,4,side,side)
		var outfit=avatar.outfit.duplicate()
		outfit.art=Wear.pattern(i)
		sample.setup(outfit,fabric())
		sample.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.label(b,Wear.PATTERNS[i][0],0,th-32,tw-7,23,14,ui.ink)

func painter(w,h):
	var side=floor(min(h-77,w-197)/Wear.SIDE)*Wear.SIDE
	var x=(w-side-161)/2
	var y=52+(h-52-side)/2
	ui.panel(pane,x-5,y-5,side+10,side+10,ui.card,8,3,1)
	grid=ui.place(pane,Grid.new(),x,y,side,side)
	grid.setup(avatar.outfit,fabric())
	grid.mirror=mirror
	grid.brush=brush
	grid.filling=filling
	grid.stroke_started.connect(remember)
	grid.painted.connect(paint_art)
	var left=x+side+14
	var step=min(57,(h-61)/5.0)
	var top=55+(h-55-step*5)/2
	for i in 4:
		var id=str(i+1)
		var c=color_for("ink"+id)
		ui.btn(pane,"✓" if brush==id else "",left+50*(i%2),top+step*int(i/2),46,step-4,tool.bind(id),c,ui.WHITE if c.srgb_to_linear().get_luminance()<0.18 else ui.INK,17,12)
	ui.btn(pane,"Gomme",left+100,top,55,step-4,tool.bind("0"),ui.accent if brush=="0" else ui.card,ui.WHITE if brush=="0" else ui.ink,12,12)
	ui.btn(pane,"Effacer",left+100,top+step,55,step-4,clear_art,ui.card,ui.ink,12,12)
	if brush!="0":
		ui.btn(pane,"Couleur de l’encre "+brush,left,top+step*2,155,step-4,open_dye.bind("ink"+brush),ui.card,ui.ink,14,12)
	else:
		ui.label(pane,"Gomme active",left,top+step*2,155,step-4,14,ui.ink)
	for i in 2:
		var on=filling if i==0 else mirror
		ui.btn(pane,["Remplir","Miroir"][i]+(" ✓" if on else ""),left+79*i,top+step*3,76,step-4,[toggle_fill,toggle_mirror][i],ui.accent if on else ui.card,ui.WHITE if on else ui.ink,13,12)
	ui.btn(pane,"Modèles de motif",left,top+step*4,155,step-4,templates,ui.accent,ui.WHITE,14,12)
