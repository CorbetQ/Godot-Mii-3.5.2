extends RefCounted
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
var grid
var pending_redraw=false

func start(app):
	ui=app
	avatar=ui.a.duplicate(true)
	stack.clear()
	redo.clear()
	section=0
	dye=""
	angle=0.0
	brush="1"
	mirror=false
	close=false
	ui.go("Dressing")

func finish(apply):
	if apply and avatar!=ui.a:
		ui.remember()
		ui.a=avatar.duplicate(true)
		ui.draft()
	avatar={}
	stack.clear()
	redo.clear()
	ui.go("Atelier")

func back():
	if dye!="":
		dye=""
		draw()
	else: finish(false)

func remember():
	stack.append(avatar.duplicate(true))
	if stack.size()>48: stack.pop_front()
	redo.clear()

func undo(forward):
	var src=redo if forward else stack
	if src.is_empty(): return
	var target=stack if forward else redo
	target.append(avatar)
	avatar=src.pop_back()
	refresh()
	draw()

func enter_tab(index):
	section=index
	dye=""
	close=section==3
	if close: angle=0
	refresh()
	draw()

func toggle_zoom():
	close=not close
	refresh()

func rotate(event):
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		angle+=event.relative.x*0.018
		actor.rotation.y=angle

func build():
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var wide=w>h
	var split=w*0.415 if wide else 0
	var top=70 if wide else h*0.47
	var vw=split if wide else w
	var vh=h-137 if wide else top-74
	preview=ui.stage(page,0,68,vw,vh)
	var shadow=ui.paint(page,"shadow",vw/2-68,68+vh-29,136,28)
	page.move_child(shadow,preview.get_index())
	var drag=ui.place(page,Control.new(),0,68,vw,vh)
	drag.gui_input.connect(rotate)
	ui.btn(page,"↶",vw-57,83,44,44,undo.bind(false),ui.card,ui.ink,24)
	ui.btn(page,"↷",vw-57,135,44,44,undo.bind(true),ui.card,ui.ink,24)
	ui.btn(page,"Zoom",12,83,64,43,toggle_zoom,ui.card,ui.ink,14)
	ui.btn(page,"Surprise",w-107,16,92,43,shuffle,ui.card,ui.ink,14)
	pane=ui.place(page,Control.new(),split,top,w-split,h-top-67)
	ui.btn(page,"Annuler",14,h-59,w*0.36,47,finish.bind(false),ui.card,ui.ink,16)
	ui.btn(page,"Appliquer la tenue",w*0.36+25,h-59,w*0.64-39,47,finish.bind(true),"71b92e","ffffff",17)
	refresh()
	draw()

func refresh():
	pending_redraw=false
	if ui.route!="Dressing" or not is_instance_valid(preview): return
	preview.clear()
	var vh=preview.size.y
	var h=vh*(0.78 if avatar.accessory>=4 else 0.84)
	var bottom=vh*0.936
	if close:
		var ratio=0.88+avatar.height/530.0
		h=vh*[2.42,2.54,3.8,2.57,1.58][section]/ratio
		bottom=vh/2+h*[0.335,0.136,0.065,0.328,0.23][section]*ratio
	actor=preview.put(avatar,preview.size.x/2,bottom,h,angle,false,true)

func pick(id):
	remember()
	match section:
		0: avatar.shirt=id
		1: avatar.outfit.cut=id
		2: avatar.outfit.shoe=id
		4: Wear.look(avatar,id)
	refresh()
	draw()

func shuffle():
	remember()
	avatar.shirt=randi()%Wear.TOPS.size()
	avatar.outfit.cut=randi()%Wear.BOTTOMS.size()
	avatar.outfit.shoe=randi()%Wear.SHOES.size()
	for k in ["top","trim","pants","feet"]: avatar.outfit[k]=COLORS.pick_random()
	refresh()
	draw()

func draw():
	for n in pane.get_children():
		pane.remove_child(n)
		n.queue_free()
	var w=pane.size.x
	var h=pane.size.y
	ui.panel(pane,8,0,w-16,h-1,"254469dc" if ui.dark else "ffffffbb",20,4,1)
	if dye!="":
		palette(w,h)
		return
	var step=(w-28)/5.0
	for i in 5:
		var selected=i==section
		var inset=[0,-4,-10,10,5,0]
		ui.btn(pane,TABS[i],16+i*step+inset[i],8,step-4+inset[i+1]-inset[i],42,enter_tab.bind(i),"ffdf40" if selected else ui.card,ui.INK if selected else ui.ink,13 if i==2 else 14,12)
	if section==3:
		painter(w,h)
		return
	var names=[Wear.TOPS,Wear.BOTTOMS,Wear.SHOES,[],Wear.LOOKS][section]
	var selected_id=[avatar.shirt,avatar.outfit.cut,avatar.outfit.shoe,-1,-1][section]
	var tw=(w-29)/3.0
	var th=(h-119)/2.0
	for i in 6:
		var d=avatar.duplicate(true)
		d.pose=0
		d.weight=64
		d.height=64
		match section:
			0: d.shirt=i
			1: d.outfit.cut=i
			2: d.outfit.shoe=i
			4: Wear.look(d,i)
		var selected=i==selected_id or (section==4 and d.shirt==avatar.shirt and d.outfit==avatar.outfit)
		var b=ui.glass(pane,18+(i%3)*tw,59+int(i/3)*th,tw-7,th-6,pick.bind(i),14)
		if selected: ui.panel(b,1,1,tw-9,th-9,"bcea74",13,0,2)
		var title=names[i][0] if section==4 else names[i]
		ui.thumbnail(b,d,tw-7,th-29,false,false,section)
		ui.label(b,title,0,th-32,tw-7,23,14,ui.INK if selected else ui.ink)
	var keys=[["top","trim"],["pants","trim"],["feet","trim"],[],["top","pants","feet"]][section]
	var width=(w-30)/keys.size()
	for i in keys.size():
		var k=keys[i]
		var b=ui.btn(pane,"",18+width*i,h-57,width-6,45,open_dye.bind(k),ui.card,ui.ink)
		ui.panel(b,8,7,31,31,color_for(k),16,2,2)
		ui.label(b,COLOR_NAMES[k],39,0,width-48,45,13 if keys.size()>2 else 16,ui.ink)

func color_for(k):
	return Wear.top(avatar) if k=="top" else Color(avatar.outfit[k])

func open_dye(k):
	dye=k
	draw()

func change_color(value):
	remember()
	avatar.outfit[dye]=value
	dye=""
	refresh()
	draw()

func custom_color(c):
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
	custom.popup_closed.connect(back)
	ui.place(pane,custom,w-98,8,80,40)
	var tw=(w-30)/6
	var th=(h-109)/4
	for i in COLORS.size():
		var c=Color(COLORS[i])
		var b=ui.btn(pane,"",18+tw*(i%6),57+th*int(i/6),tw-6,th-6,change_color.bind(COLORS[i]),c,ui.ink,16,13)
		if color_for(dye).to_html(false)==COLORS[i]:
			ui.label(b,"✓",0,0,tw-6,th-6,21,ui.WHITE if c.get_luminance()<0.45 else ui.INK)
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

func painter(w,h):
	var side=floor(min(h-77,w-171)/Wear.SIDE)*Wear.SIDE
	var x=(w-side-128)/2
	var y=52+(h-52-side)/2
	ui.panel(pane,x-5,y-5,side+10,side+10,ui.card,8,3,1)
	grid=ui.place(pane,Grid.new(),x,y,side,side)
	grid.setup(avatar.outfit,Wear.top(avatar))
	grid.mirror=mirror
	grid.brush=brush
	grid.stroke_started.connect(remember)
	grid.painted.connect(paint_art)
	var left=x+side+15
	var step=min(50,(h-67)/6.0)
	var top=54+(h-54-step*6)/2
	for i in 4:
		var id=str(i+1)
		var c=color_for("ink"+id)
		ui.btn(pane,"✓" if brush==id else "",left+57*(i%2),top+step*int(i/2),52,step-4,tool.bind(id),c,ui.WHITE if c.get_luminance()<0.45 else ui.INK,17,12)
	if brush!="0":
		ui.btn(pane,"Encre "+brush,left,top+step*2,109,step-3,open_dye.bind("ink"+brush),ui.card,ui.ink,14,12)
	else:
		ui.label(pane,"Gomme",left,top+step*2,109,step,14,ui.ink)
	for i in 3:
		var on=(i==0 and brush=="0") or (i==1 and mirror)
		ui.btn(pane,["Gomme","Miroir","Effacer tout"][i],left,top+step*(i+3),109,step-3,[tool.bind("0"),toggle_mirror,clear_art][i],"ffdf40" if on else ui.card,ui.INK if on else ui.ink,14,12)
