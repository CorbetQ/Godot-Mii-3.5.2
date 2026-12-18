extends RefCounted

# A close-up is a separate view of one member. The group, including positions,
# scale and frozen poses, stays available when switching back to Scene.
enum { SCENE, PORTRAIT, HEAD }
const MODES=["Scène","Portrait","Tête"]
const TABS=["Personnages","Décors","Effets","Texte"]
const CLEAR="00000000"
var ui
var bar
var mode=SCENE
var zoom=1.0
var pan=Vector2.ZERO
var yaw=0.0
var pitch=0.0
var countdown
var digits
var caption_top=false
var caption_size=25
var step=0.0
var top=0.0
var width=0.0
var panel_h=0.0
var detail=""
var checker
var picker
var adding=false
var options=[]
var results=[]
var cards
var offset=0
var anchor=Vector2.ZERO
var dragging=false
var pinching=false
var fitted

func reset_camera():
	zoom=1.0
	pan=Vector2.ZERO
	yaw=0.0
	pitch=0.0

func enter(app):
	ui=app
	options=[]
	results=[]
	picker=null
	detail=""
	dragging=false
	pinching=false
	var wide=ui.W>ui.H
	var side=minf(ui.W-448,ui.H-92) if wide else minf(ui.W-24,ui.H-404)
	var x=16.0 if wide else (ui.W-side)*0.5
	var y=(ui.H+66-side)*0.5 if wide else 78.0
	ui.photo_rect=Rect2(x,y,side,side)
	ui.panel(ui.page,x-4,y-4,side+8,side+8,ui.card,8,2,1)
	checker=TextureRect.new()
	checker.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	checker.texture=checks()
	checker.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	ui.place(ui.page,checker,x,y,side,side)
	var rotate=ui.glass(ui.page,ui.W-59,11,45,44,ui.turn_screen)
	rotate.accessibility_name="Pivoter"
	ui.symbol(rotate,"rotate",9,9,26,ui.tab_tint)
	var bx=side+32 if wide else 14.0
	var by=78 if wide else y+side+10
	bar=ui.place(ui.page,Control.new(),bx,by,ui.W-bx-14,ui.H-by-10)
	width=bar.size.x

func checks():
	var img=Image.create_empty(24,24,false,Image.FORMAT_RGB8)
	for i in 24:
		for j in 24:
			img.set_pixel(i,j,Color("c4d2df") if (i+j)%2 else Color("e6edf4"))
	return ImageTexture.create_from_image(img)

func clear(node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func icon(parent,key,name,x,y,w,h,fn,selected=false):
	var b=ui.btn(parent,"",x,y,w,h,fn,ui.muted_theme if selected else ui.card,ui.ink,16,14)
	b.accessibility_name=name
	var size=minf(25,h*0.52)
	ui.symbol(b,key,(w-size)*0.5,(h-size)*0.5,size,ui.tab_tint if selected else ui.ink)
	return b

func choice(parent,text,x,y,w,h,fn,on):
	var b=ui.btn(parent,text,x,y,w,h,fn,ui.muted_theme if on else ui.card,ui.tab_tint if on else ui.ink,15,12)
	if on:
		b.accessibility_description="Sélectionné"
		ui.panel(b,(w-22)/2,h-6,22,3,ui.RED,2)
	return b

func draw():
	clear(bar)
	checker.visible=ui.scene_id==5
	var height=bar.size.y
	var extra=clampf((height-306)/120.0,0.,1.)
	var rail=46+6*extra
	var tabs=46+10*extra
	var bottom=height-54-extra*6
	top=rail+tabs+8
	panel_h=bottom-top-14-6*extra
	step=(panel_h+6)/3
	# Permanent camera modes and shutter stay put when the tool changes.
	ui.panel(bar,0,0,width,rail,ui.surface,17,0,1)
	var cell=(width-6)/3
	for i in 3:
		var b=ui.btn(bar,"",3+i*cell,3,cell,rail-6,change_mode.bind(i),ui.accent if i==mode else CLEAR,ui.ink,16,14)
		var tint=ui.legible_on(ui.accent).to_html(false) if i==mode else ui.ink
		var text_w=[54,66,40][i]
		var left=(cell-text_w-26)*.5
		ui.symbol(b,["body","portrait","face"][i],left,(rail-28)/2,22,tint)
		ui.label(b,MODES[i],left+26,0,text_w,rail-6,16,tint)
		if mode==i: b.accessibility_description="Cadrage sélectionné"
	var x=0.0
	for i in 4:
		var w=width*[.34,.235,.215,.21][i]
		var on=ui.photo_tab==i
		var b=ui.btn(bar,TABS[i],x,rail,w,tabs,ui.select_photo_tab.bind(i),CLEAR,ui.tab_tint if on else ui.ink,16)
		if on:
			ui.panel(b,w/2-21,tabs-5,42,4,ui.RED,2)
			b.accessibility_description="Sélectionné"
		x+=w
	match ui.photo_tab:
		0:
			if detail: expressions()
			else: people()
		1: scenery()
		2: effects()
		3: legend()
	var height_btn=height-bottom
	ui.panel(bar,0,bottom-8,width,1,ui.visuals.skin.line,0)
	var timer=icon(bar,"countdown","Désactiver le retardateur" if ui.timer_on else "Activer le retardateur de 3 secondes",0,bottom,50,height_btn,ui.photo_action.bind(13),ui.timer_on)
	if ui.timer_on:
		timer.get_child(0).position.y=4
		ui.label(timer,"3 s",0,height_btn-25,50,23,14,ui.tab_tint)
	var size=ui.btn(bar,str(ui.shot_size)+" px",58,bottom,88,height_btn,ui.photo_action.bind(14),ui.card,ui.ink,15,14)
	size.accessibility_name="Résolution, "+str(ui.shot_size)+" pixels. Changer la taille"
	var shutter=ui.btn(bar,"",154,bottom,width-220,height_btn,ui.capture.bind("photo"),ui.accent,ui.WHITE,17,18)
	var white=ui.legible_on(ui.accent).to_html(false)
	var center=shutter.size.x/2
	ui.symbol(shutter,"photo",center-62,(height_btn-26)*.5,26,white)
	ui.label(shutter,"Photo PNG",center-30,0,98,height_btn,17,white)
	icon(bar,"share","Partager",width-58,bottom,58,height_btn,ui.capture.bind("share"))

func change_mode(value):
	if ui.taking or mode==value: return
	mode=value
	reset_camera()
	detail=""
	ui.render_scene()
	draw()

func scenery():
	var w=(width-16)/3
	var h=(panel_h-8)/2
	for i in 6:
		var active=i==ui.scene_id
		var locked=i==4 and ui.db.points<5
		var b=ui.glass(bar,(i%3)*(w+8),top+int(i/3)*(h+8),w,h,ui.choose_set.bind(i),14)
		var box=ui.panel(b,4,4,w-8,h-8,ui.surface,11)
		box.clip_children=CanvasItem.CLIP_CHILDREN_ONLY
		var image=TextureRect.new()
		image.texture=ui.SET_THUMBS[i] if i<5 else checker.texture
		image.mouse_filter=Control.MOUSE_FILTER_IGNORE
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if i==5: image.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		ui.place(box,image,0,0,w-8,h-8)
		var shadow=GradientTexture2D.new()
		shadow.fill_to=Vector2(0,1)
		shadow.gradient=Gradient.new()
		shadow.gradient.colors=PackedColorArray([Color("0a122300"),Color("081126f5")])
		var overlay=TextureRect.new()
		overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
		overlay.texture=shadow
		overlay.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		ui.place(box,overlay,0,h-8-minf(h-8,52),w-8,minf(h-8,52))
		var txt="Espace · 5 ★" if locked else ui.SET_NAMES[i]
		var title=ui.label(b,txt,4,h-32,w-8,27,15,ui.WHITE)
		title.add_theme_color_override("font_outline_color",Color("081126b0"))
		title.add_theme_constant_override("outline_size",3)
		if active:
			ui.highlight(b)
			ui.panel(b,8,7,22,22,ui.RED,11)
			ui.label(b,"✓",8,6,22,22,15,ui.WHITE)

func people():
	var entry=ui.cast[ui.who]
	var multiple=ui.cast.size()>1
	var h=step-6
	var left=52 if multiple else 0
	var w=width-(264 if multiple else 114)
	if multiple:
		ui.btn(bar,"‹",0,top,46,h,select.bind(-1),ui.card,ui.ink,24).accessibility_name="Mii précédent"
		ui.btn(bar,"›",left+w+6,top,46,h,select.bind(1),ui.card,ui.ink,24).accessibility_name="Mii suivant"
	var change=ui.glass(bar,left,top,w,h,open_picker.bind(false))
	var side=minf(h-2,50)
	var face=ui.place(change,Control.new(),4,(h-side)/2,side,side)
	face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.thumbnail(face,entry.d,side,side,true)
	if multiple:
		ui.label(change,"Mii %d / %d"%[ui.who+1,ui.cast.size()],side+6,h/2-19,w-side-25,17,13,ui.tab_tint,true,0)
		ui.label(change,entry.d.name,side+6,h/2-4,w-side-25,23,15,ui.ink,true,0)
	else:
		ui.label(change,entry.d.name,side+8,0,w-side-32,h,16,ui.ink,true,0)
	ui.label(change,"›",w-27,0,25,h,21,ui.tab_tint)
	change.accessibility_name=entry.d.name+", changer de Mii"
	if multiple:
		icon(bar,"trash","Retirer de la photo",width-46,top,46,h,ui.photo_action.bind(2))
	var add=ui.btn(bar,"+ Ajouter",width-(154 if multiple else 108),top,102 if multiple else 108,h,open_picker.bind(true),ui.muted_theme,ui.tab_tint)
	add.disabled=ui.cast.size()>=8
	var y=top+step
	var animated=entry.has("custom_pose") or entry.get("clip",-1)>=0
	var animated_name=ui.performance.Motion.NAMES[entry.clip] if entry.get("clip",-1)>=0 else "Personnalisée"
	var w2=(width-110)*.5
	if animated:
		ui.btn(bar,animated_name+"  ·  Rétablir",0,y,width-104,h,ui.photo_action.bind(4),ui.card,ui.ink,15)
	else:
		var pose="Mème" if entry.d.has("meme_id") and entry.d.pose==0 else ui.D.POSES[entry.d.pose]
		var first="Inclinaison" if mode==HEAD else "Pose"
		var mood="Mème" if entry.d.has("meme_id") and entry.d.mood==0 else ui.D.MOODS[entry.d.mood]
		ui.btn(bar,first if mode==HEAD else "Pose · "+pose,0,y,w2,h,open_detail.bind(first),ui.card,ui.ink,15)
		ui.btn(bar,"Humeur · "+mood,w2+6,y,w2,h,open_detail.bind("Humeur"),ui.card,ui.ink,15)
	ui.btn(bar,"Animer",width-98,y,98,h,ui.performance.open.bind(ui,entry.d),ui.card,ui.ink,15)
	y+=step
	var part=(width-68)/2
	ui.btn(bar,"−",0,y,48,h,ui.photo_action.bind(9),ui.card,ui.ink,23).accessibility_name="Réduire"
	ui.label(bar,"Zoom",48,y,part-96,h,15,ui.ink)
	ui.btn(bar,"+",part-48,y,48,h,ui.photo_action.bind(10),ui.card,ui.ink,23).accessibility_name="Agrandir"
	var cc=icon(bar,"center","Recentrer",part+9,y,50,h,recenter)
	cc.accessibility_description="Rétablir la composition et le zoom"
	var spin_x=part+68
	var l=icon(bar,"turn","Tourner à gauche",spin_x,y,48,h,turn.bind(-1))
	l.get_child(0).flip_h=true
	ui.label(bar,"Angle",spin_x+48,y,part-96,h,15,ui.ink)
	icon(bar,"turn","Tourner à droite",width-48,y,48,h,turn.bind(1))

func open_detail(value):
	detail=value
	draw()

func expressions():
	ui.btn(bar,"‹",0,top,48,step-6,open_detail.bind(""),ui.card,ui.ink,23).accessibility_name="Retour aux personnages"
	ui.label(bar,detail+" de "+ui.cast[ui.who].d.name,60,top,width-66,step-6,18,ui.ink,true,0)
	if detail=="Inclinaison":
		var names=["Vers le bas","Légère baisse","De face","Légère hausse","Vers le haut"]
		var w=(width+6)/3
		for i in names.size():
			choice(bar,names[i],i%3*w,top+step*(1+int(i/3)),w-6,step-6,tilt.bind(i),is_equal_approx(pitch,(i-2)*.15))
		return
	var pose=detail=="Pose"
	var names=ui.D.POSES if pose else ui.D.MOODS
	var k="pose" if pose else "mood"
	var columns=2 if pose else 3
	var w=(width+6)/columns
	for i in names.size():
		choice(bar,names[i],i%columns*w,top+step*(1+int(i/columns)),w-6,step-6,apply_expression.bind(k,i),ui.cast[ui.who].d[k]==i)

func tilt(id):
	pitch=(id-2)*.15
	detail=""
	ui.render_scene()
	draw()

func apply_expression(k,id):
	ui.cast[ui.who].d[k]=id
	detail=""
	ui.render_scene()
	draw()

func effects():
	var labels=["Lumière","Filtre","Cadre"]
	var choices=[["Jour","Soleil","Soir"],["Aucun","Chaud","Froid","Rosé"],["Aucun","Blanc","Or","Indigo"]]
	var current=[ui.lighting,ui.effect,ui.frame_id]
	for row in 3:
		var y=top+row*step
		ui.label(bar,labels[row],2,y,77,step-6,15,ui.ink,true,0)
		if row==1 and ui.scene_id==5:
			ui.label(bar,"Indisponible sur fond transparent",82,y,width-82,step-6,15,ui.ink,false)
			continue
		var w=(width-74)/choices[row].size()
		for i in choices[row].size():
			var b=choice(bar,choices[row][i],80+i*w,y,w-6,step-6,apply_effect.bind(row,i),current[row]==i)
			b.accessibility_name=labels[row]+", "+choices[row][i]

func apply_effect(row,i):
	match row:
		0: ui.lighting=i
		1: ui.effect=i
		2: ui.frame_id=i
	ui.render_scene()
	draw()

func legend():
	var field=ui.field(bar,ui.caption,"Texte de la photo",0,top,width-58,set_caption)
	field.size.y=step-6
	icon(bar,"trash","Effacer le texte",width-50,top,50,step-6,clear_caption)
	var w=(width-78)/2.
	ui.label(bar,"Position",0,top+step,75,step-6,15,ui.ink,true,0)
	for i in 2:
		choice(bar,["En haut","En bas"][i],84+i*w,top+step,w-6,step-6,change_text.bind(i),caption_top==(i==0))
	var third=(width-78)/3.
	ui.label(bar,"Taille",0,top+step*2,75,step-6,15,ui.ink,true,0)
	for i in 2:
		choice(bar,["Petite","Grande"][i],84+i*third,top+step*2,third-6,step-6,change_text.bind(i+2),caption_size==[18,25][i])
	choice(bar,"Étoiles",84+2*third,top+step*2,third-6,step-6,ui.photo_action.bind(12),ui.sticker)

func change_text(i):
	if i<2: caption_top=i==0
	else: caption_size=18 if i==2 else 25
	update_caption()
	draw()

func clear_caption():
	set_caption("")
	draw()

func set_caption(text):
	ui.caption=text
	update_caption()

func update_caption():
	if is_instance_valid(ui.caption_label): ui.caption_label.queue_free()
	ui.caption_label=ui.label(ui.canvas,ui.caption,16,9 if caption_top else 365,388,46,caption_size,ui.WHITE)
	ui.caption_label.add_theme_color_override("font_outline_color",Color("3c305c"))
	ui.caption_label.add_theme_constant_override("outline_size",6)

func select(direction):
	ui.who=posmod(ui.who+direction,ui.cast.size())
	reset_camera()
	if mode!=SCENE: ui.render_scene()
	draw()

func recenter():
	reset_camera()
	if mode==SCENE: ui.arrange()
	ui.render_scene()
	draw()

func turn(direction):
	if mode==SCENE: ui.cast[ui.who].angle+=direction*PI/8
	else: yaw+=direction*PI/12
	ui.render_scene()

func open_picker(add):
	if ui.taking: return
	adding=add
	options=ui.active()
	if not options:
		for i in 8: options.append(ui.demo(i))
	picker=ui.panel(ui.page,0,66,ui.W,ui.H-66,ui.canvas_color,0)
	picker.mouse_filter=Control.MOUSE_FILTER_STOP
	bar.hide()
	ui.label(picker,"Ajouter un Mii" if add else "Changer de Mii",16,6,ui.W-128,46,22,ui.ink,true,0)
	ui.btn(picker,"Annuler",ui.W-106,6,90,44,close_picker,ui.card,ui.ink)
	ui.field(picker,"","Rechercher un Mii",16,60,ui.W-32,filter_people)
	cards=ui.place(picker,Control.new(),16,112,ui.W-32,picker.size.y-122)
	filter_people("")

func filter_people(term):
	var query=term.strip_edges().to_lower()
	results=options if query.is_empty() else options.filter(func(d): return d.name.to_lower().contains(query))
	open_page(0)

func open_page(start):
	offset=start
	clear(cards)
	var wide=ui.W>ui.H
	var cols=5 if wide else 3
	var rows=2 if wide else 3
	var count=rows*cols
	var w=(cards.size.x+8)/cols
	var h=(cards.size.y-50)/rows
	if results.is_empty():
		ui.label(cards,"Aucun Mii trouvé",0,0,cards.size.x,cards.size.y,18,ui.ink)
		return
	for i in mini(count,results.size()-offset):
		var d=results[offset+i]
		var b=ui.glass(cards,i%cols*w,int(i/cols)*h,w-8,h-8,pick_person.bind(d))
		var slot=ui.place(b,Control.new(),4,3,w-16,h-37)
		slot.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.thumbnail(slot,d,w-16,h-37,true)
		ui.label(b,d.name,4,h-36,w-16,25,15,ui.ink)
	if results.size()>count:
		var y=cards.size.y-46
		ui.btn(cards,"‹",0,y,60,46,open_page.bind(offset-count),ui.card,ui.ink,24).disabled=offset==0
		ui.btn(cards,"›",cards.size.x-60,y,60,46,open_page.bind(offset+count),ui.card,ui.ink,24).disabled=offset+count>=results.size()
		ui.label(cards,"%d / %d"%[int(offset/count)+1,ceili(float(results.size())/count)],68,y,cards.size.x-136,46,17,ui.ink)

func pick_person(d):
	close_picker()
	if adding:
		if ui.cast.size()>=8: return
		ui.add_actor(d)
		ui.arrange()
		mode=SCENE
	else:
		var member=ui.cast[ui.who]
		member.erase("custom_pose")
		member.erase("clip")
		member.erase("phase")
		member.d=d.duplicate(true)
	reset_camera()
	ui.render_scene()
	draw()

func close_picker():
	picker.queue_free()
	picker=null
	options=[]
	results=[]
	bar.show()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): DisplayServer.virtual_keyboard_hide()

func back():
	if is_instance_valid(countdown):
		cancel_timer()
		return true
	if is_instance_valid(picker):
		close_picker()
		return true
	if detail:
		open_detail("")
		return true
	return false

# Fit AFTER applying a frozen animation, so even a tilted hat is included.
# Only this temporary actor changes. Do not remove anything from the Mii.
func fit_actor(actor):
	if mode==HEAD:
		for part in actor.get_children():
			if part is Node3D and part!=actor.head: part.hide()
	actor.rotation.y+=yaw
	actor.head.rotation.x+=pitch
	ui.scene.fit_studio(actor,mode==HEAD)
	fitted=actor.transform
	position_closeup()

func position_closeup():
	var actor=ui.scene.actors[0]
	actor.transform=fitted
	actor.scale*=zoom
	actor.position.x=fitted.origin.x*zoom+pan.x/100.
	var cy=0.0 if mode==HEAD else .41
	actor.position.y=cy+(fitted.origin.y-cy)*zoom-pan.y/100.
	ui.scene.vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func zoom_by(factor):
	if mode==SCENE:
		var p=ui.cast[ui.who]
		p.h=clampf(p.h*factor,70,450)
		var a=ui.scene.actors[ui.who]
		a.scale=Vector3.ONE*p.h/(ui.scene.units*2.59)
		ui.position_photo_actor(p)
	else:
		zoom=clampf(zoom*factor,.48,2.4)
		position_closeup()

func pinch(a,b,previous):
	if ui.taking or is_instance_valid(picker): return
	var rect=ui.photo_rect
	if not rect.has_point((a-ui.position)/ui.scale_ui) or not rect.has_point((b-ui.position)/ui.scale_ui): return
	var length=previous.distance_to(b)
	if length<15: return
	pinching=true
	dragging=false
	zoom_by(a.distance_to(b)/length)

func pointer(event):
	if ui.taking or is_instance_valid(picker): return
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
			zoom_by(1.1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.1)
		if event.button_index!=MOUSE_BUTTON_LEFT: return
		dragging=event.pressed and ui.touches.size()<2
		pinching=false
		if not dragging: return
		var point=event.position*420/ui.photo_rect.size
		if mode==SCENE:
			var closest=-1
			var distance=INF
			for i in ui.cast.size():
				var p=ui.cast[i]
				var delta=point-Vector2(p.x,p.y-.46*p.h)
				if absf(delta.x)>p.h*.32 or absf(delta.y)>p.h*.55: continue
				if delta.length_squared()<distance:
					closest=i
					distance=delta.length_squared()
			if closest<0:
				dragging=false
				return
			if closest!=ui.who:
				ui.who=closest
				ui.select_photo_tab(0)
			var p=ui.cast[ui.who]
			anchor=Vector2(p.x,p.y)-point
		else: anchor=pan-point
	elif event is InputEventMouseMotion and dragging and not pinching and ui.touches.size()<2 and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		var point=event.position*420/ui.photo_rect.size+anchor
		if mode==SCENE:
			var p=ui.cast[ui.who]
			p.x=clampf(point.x,0,420)
			p.y=clampf(point.y,50,430)
			ui.position_photo_actor(p)
		else:
			pan=point.clamp(Vector2.ONE*-190,Vector2.ONE*190)
			position_closeup()


# Keep the countdown outside the export viewport. Use the overlay identity
# to prevent a cancelled timer from firing after another shot has started.
func start_timer():
	countdown=ui.panel(ui.page,0,0,ui.W,ui.H,"10162759",0)
	countdown.mouse_filter=Control.MOUSE_FILTER_STOP
	var center=ui.photo_rect.get_center()
	ui.panel(countdown,center.x-53,center.y-53,106,106,"141a29db",53)
	digits=ui.label(countdown,"3",center.x-52,center.y-52,104,104,62,ui.WHITE)
	ui.btn(countdown,"Annuler la prise",(ui.W-224)/2,ui.H-78,224,56,cancel_timer,ui.card,ui.ink,17)
	return countdown


func cancel_timer():
	if is_instance_valid(countdown):
		countdown.queue_free()
		countdown=null
		ui.taking=false
