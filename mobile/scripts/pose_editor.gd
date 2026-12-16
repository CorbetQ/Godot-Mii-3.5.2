extends "res://scripts/plaza_module.gd"
const Track=preload("res://scripts/pose_track.gd")
const Library=preload("res://scripts/pose_library.gd")
const Strip=preload("res://scripts/pose_strip.gd")
const Backdrop=preload("res://scripts/pose_backdrop.gd")
const BODY_TABS=["Bras","Jambes","Tête","Buste","Flexion"]
const FACE_TABS=["Yeux","Sourcils","Bouche","Détails"]
const BODY_SLIDERS=[[0,1,15,16],[2,3,17,18],[4,13,14,31],[19,20,21,31],[32,33,34,35]]
const SPEEDS=[0.25,0.5,1.0,1.5,2.0]
const HISTORY=35
var track={}
var bound
var pose=Track.REST.duplicate()
var at=0
var zone=0
var section=[0,0,0,0]
var rig
var zoomed=false
var yaw=0.0
var slot=0
var page_mode=""
var strip
var play_button
var tools
var speed=2
var playing=false
var play_at=0.0
var undo_stack=[]
var redo_stack=[]
var undo_button
var redo_button
var clipboard=[]
var updating=false
var controls={}
var changing=false
var pending_save=0.0
var feature=10
var first=0
var key_button
var hint
var moving=false
var moved=false
var mouth_offset=false
var body_stage
var curve_points=[]
var handles=false
var held=-1

static func apply_pose(a,values):
	Track.apply(a,values)

func poses():
	if not is_same(bound,ui.db):
		bound=ui.db
		if not bound.has("sequences"): Track.restore(bound)
		track=bound.pose_work.duplicate(true) if bound.pose_work else Track.fresh()
		at=0
		undo_stack.clear()
		redo_stack.clear()
		clipboard.clear()
		slot=0
		page_mode=""
	playing=false
	moving=false
	changing=false
	pose=Track.sample(track,at)
	match page_mode:
		"gallery": return gallery()
		"projects": return projects()
		"overwrite","erase": return confirm_project()
		"tools": return more_tools()
		"curve": return curve_editor()
		"use": return use_pose()
	undo_button=ui.btn(p,"↶",67,11,45,44,history.bind(false),ui.visuals.skin.deep,ui.WHITE,26)
	redo_button=ui.btn(p,"↷",w-113,11,45,44,history.bind(true),ui.visuals.skin.deep,ui.WHITE,26)
	update_history()
	stage_preview(78,h-540)
	strip=ui.place(p,Strip.new(),15,h-456,w-30,50)
	strip.setup(ui,track)
	strip.scrubbed.connect(scrub)
	var y=h-401
	button("‹",y,jump.bind(-1),false,16,46).accessibility_name="Clé précédente"
	play_button=button("Lire",y,play,false,69,85)
	button("›",y,jump.bind(1),false,161,46).accessibility_name="Clé suivante"
	button("＋ Clé",y,add_key,true,214,(w-237)*0.45).accessibility_name="Ajouter une image clé"
	key_button=button("Copier",y,copy_or_paste,false,221+(w-237)*0.45,(w-237)*0.55)
	row(["Corps","Visage","Animation","Modèles"],h-345,switch_zone,zone)
	tools=ui.place(p,Control.new(),0,h-289,w,218)
	row(["Projets","Outils","Utiliser   ›"],h-63,action,2)
	draw_tools()
	show_at(at)

func stage_preview(y,height):
	var box=ui.panel(p,16,y,w-32,height,ui.surface,18)
	box.clip_contents=true
	var backdrop=ui.place(box,Backdrop.new(),0,0,box.size.x,height)
	backdrop.dark=ui.dark
	backdrop.tint=Color(ui.surface)
	backdrop.paper=Color(ui.card)
	ui.visuals.skin.tone(ui,backdrop,ui.card,box.size.x,height,ui.visuals.skin.Role.STAGE)
	backdrop.zoom=zoomed
	backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE
	body_stage=ui.stage(box,0,0,box.size.x,height)
	rig=body_stage.put(person,box.size.x/2,height*0.86,height*0.72,yaw)
	if zoomed: body_stage.fit_portrait(rig)
	body_stage.mouse_filter=Control.MOUSE_FILTER_STOP
	body_stage.gui_input.connect(rotate_view)
	if not zoomed:
		ui.btn(box,"Tourner" if handles else "Articuler",9,height-51,100,42,toggle_handles,ui.RED if handles else ui.card,ui.WHITE if handles else ui.ink,14)
		body_stage.draw.connect(draw_targets)
	if ui.active().size()>1:
		for i in 2:
			ui.btn(box,["‹","›"][i],9+i*(box.size.x-60),height*0.5-22,42,44,choose.bind(i*2-1),ui.card,ui.ink,23)
	ui.label(box,person.name,13,3,box.size.x*0.42,33,15,ui.ink,true,0)
	ui.btn(box,"Corps" if zoomed else "Zoom",box.size.x-85,height-51,76,42,toggle_zoom,ui.card,ui.ink,14)
	apply_pose(rig,pose)

func toggle_handles():
	handles=not handles
	held=-1
	yaw=0.0
	refresh()

func project(point):
	return body_stage.vp.get_camera_3d().unproject_position(point)*body_stage.size/Vector2(body_stage.vp.size)

func tip(index):
	var node=rig.palms[index] if index<2 else rig.legs[index-2].get_child(0).get_child(-1)
	return project(node.global_position)

func draw_targets():
	if not handles or playing: return
	for i in 4:
		var point=tip(i)
		body_stage.draw_circle(point,10,Color.WHITE,true,-1,true)
		body_stage.draw_circle(point,7,Color(ui.visuals.skin.marker) if held==i else Color(ui.visuals.skin.deep),true,-1,true)

# Solve the planar two-link chain from the actual projected bind lengths.
# The hip rotates about a common root, so its lateral offset matters too.
func reach(index,target):
	var arm=index<2
	var i=index%2
	var side=i*2-1
	var limb=rig.arms[i] if arm else rig.legs[i]
	var delta=target-project(limb.global_position)
	var unit=limb.global_basis.get_scale()*body_stage.units
	var offset=Vector2(0,0.224*unit.y)
	var length=offset.y
	if not arm:
		var leg=limb.get_child(0)
		var scale_px=leg.global_basis.get_scale()*body_stage.units
		offset=Vector2(0.116*scale_px.x,-leg.position.y*unit.y-0.23*scale_px.y)
		length=0.23*scale_px.y
	var upper=offset.length()
	var initial=atan2(offset.x,offset.y)
	var fold=acos(clampf((delta.length_squared()-upper*upper-length*length)/(2*upper*length),-1,1))
	var direction=atan2(delta.x*side,delta.y)
	var limit=Track.CHANNELS[index]
	var best=INF
	for signum in [-1,1]:
		var elbow=clampf(initial+signum*fold,deg_to_rad(-125),deg_to_rad(125))
		var rest=offset+Vector2(sin(elbow),cos(elbow))*length
		var root_angle=clampf(direction-atan2(rest.x,rest.y),deg_to_rad(limit[1]),deg_to_rad(limit[2]))
		var cost=rest.rotated(-root_angle).distance_to(Vector2(delta.x*side,delta.y))
		if cost<best:
			best=cost
			pose[index]=roundi(rad_to_deg(root_angle))
			pose[index+32]=roundi(rad_to_deg(elbow))
	pose[index+15]=0
	apply_pose(rig,pose)
	body_stage.queue_redraw()

func rotate_view(e):
	if handles and not zoomed:
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed:
				pause()
				if not can_add(): return
				var distance=36.0
				for i in 4:
					var d=e.position.distance_to(tip(i))
					if d<distance:
						distance=d
						held=i
				if held>=0: remember()
			elif held>=0:
				store_pose(pose)
				held=-1
				flush()
		if e is InputEventMouseMotion and held>=0: reach(held,e.position)
		return
	if e is InputEventMouseMotion and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		yaw=wrapf(yaw+e.relative.x*0.014,-PI,PI)
		rig.rotation.y=yaw
	if e is InputEventMouseButton and e.double_click:
		yaw=0
		rig.rotation.y=0

func toggle_zoom():
	zoomed=not zoomed
	refresh()

func switch_zone(i):
	zone=i
	if i<2: zoomed=i==1
	refresh()

func select_section(i):
	mouth_offset=false
	section[zone]=i
	draw_tools()

func control(k,y):
	var def=Track.CHANNELS[k]
	title(def[0],y,15,10,95)
	var bar=ui.place(p,HSlider.new(),110,y,w-193,44)
	bar.min_value=def[1]
	bar.max_value=def[2]
	bar.step=1
	ui.style_slider(bar)
	bar.value=pose[k]
	bar.accessibility_name=def[0]
	var value=title(str(roundi(pose[k])),y,15,w-77,62)
	controls[k]=[bar,value]
	bar.value_changed.connect(adjust.bind(k))
	bar.drag_ended.connect(func(_changed): changing=false; flush())

func draw_tools():
	for item in tools.get_children():
		tools.remove_child(item)
		item.queue_free()
	var parent=p
	p=tools
	controls.clear()
	hint=null
	var group=section[zone]
	match zone:
		0:
			row(BODY_TABS,0,select_section,group)
			for j in 4: control(BODY_SLIDERS[group][j],49+41*j)
		1:
			row(FACE_TABS,0,select_section,group)
			match group:
				0:
					row(["Les deux","Œil G","Œil D"],55,choose_eyes)
					control(5,109)
					control(6,160)
				1:
					button("Choisir les sourcils   ›",54,open_gallery.bind(12))
					for j in 3: control([7,22,23][j],99+j*39)
				2:
					button("Choisir la bouche   ›",54,open_gallery.bind(8),false,16,w-165)
					button("Angle" if mouth_offset else "Hauteur",54,toggle_mouth,false,w-140,124)
					for j in 3: control([9,24,25 if mouth_offset else 26][j],99+j*39)
				3:
					for j in 4: control([27,28,29,30][j],49+j*41)
		2:
			draw_animation()
		3:
			row(["Expressions","Postures","Animations"],0,select_section,group)
			var names=Library.NAMES[group]
			for i in names.size():
				button(names[i],55+int(i/3)*53,preset.bind(i),false,16+i%3*(w-24)/3,(w-48)/3)
	p=parent

func toggle_mouth():
	mouth_offset=not mouth_offset
	draw_tools()

func draw_animation():
	var index=Track.previous(track,at)
	var f=track.frames[index]
	var exact=f.at==at
	row(["− 1 s","Durée · %d s"%track.duration,"+ 1 s"],0,duration)
	row(["Boucle" if track.loop else "Une fois","× "+str(SPEEDS[speed]).replace(".",","),Track.CURVES[f.curve]],54,play_settings)
	var step=(w-24)/3
	button("Retirer",109,remove_key,false,16,step-8).disabled=not exact or index==0
	button("Annuler" if moving else "Déplacer",109,arm_move,moving,16+step,step-8).disabled=not exact or index==0
	button("Miroir",109,tool.bind(0),false,16+step*2,step-8)
	hint=title("Transition après la clé %d   ·   "%(index+1)+Track.CURVES[f.curve] if exact else "Modifie la pose pour créer une clé ici",164,15)

	if moving: hint.text="Glisse sur la piste pour déplacer cette clé."

func arm_move():
	pause()
	moving=not moving
	moved=false
	draw_tools()

func update_history():
	if page_mode!="": return
	undo_button.disabled=undo_stack.is_empty()
	redo_button.disabled=redo_stack.is_empty()

func remember():
	undo_stack.append([track.duplicate(true),at])
	if undo_stack.size()>HISTORY: undo_stack.pop_front()
	redo_stack.clear()
	if page_mode=="": update_history()

func history(forward):
	var src=redo_stack if forward else undo_stack
	if not src: return
	var target=undo_stack if forward else redo_stack
	target.append([track,at])
	var item=src.pop_back()
	track=item[0]
	at=item[1]
	save_work()
	refresh()

func save_work():
	ui.db.pose_work=track
	pending_save=0.35

func flush():
	if pending_save>0:
		pending_save=0
		ui.save()

func show_at(value):
	at=clampi(roundi(value),0,Track.END)
	pose=Track.sample(track,at)
	apply_pose(rig,pose)
	if handles: body_stage.queue_redraw()
	strip.at=at
	strip.track=track
	strip.queue_redraw()
	updating=true
	for k in controls:
		controls[k][0].value=roundi(pose[k])
		controls[k][1].text=str(roundi(pose[k]))
	updating=false
	key_button.text="Coller" if clipboard else "Copier"

func pause():
	playing=false
	play_button.text="Lire"

func scrub(value,finished):
	pause()
	changing=false
	if moving:
		var i=Track.previous(track,at)
		if i>0 and track.frames[i].at==at:
			var last=track.frames[i+1].at-1 if i+1<track.frames.size() else Track.END
			value=clampi(value,track.frames[i-1].at+1,last)
			if not moved and value!=at:
				remember()
				moved=true
			track.frames[i].at=value
			save_work()
		if finished: moving=false
	show_at(value)
	if finished and zone==2: draw_tools()

func play():
	moving=false
	if playing:
		pause()
		if zone==2: draw_tools()
		return
	if track.frames.size()==1: return ui.toast("Ajoute une clé ou choisis un modèle animé")
	play_at=at if at<Track.END else 0
	playing=true
	play_button.text="Pause"
	show_at(play_at)

func tick(dt):
	if ui.route!="Poses": return
	if pending_save>0:
		if pending_save<=dt: flush()
		else: pending_save-=dt
	if not playing: return
	play_at+=1000.0*dt*SPEEDS[speed]/track.duration
	if play_at>=Track.END:
		if track.loop: play_at=fmod(play_at,Track.END)
		else:
			play_at=Track.END
			pause()
	show_at(play_at)
	if zone==2 and not playing: draw_tools()

func jump(direction):
	moving=false
	var i=Track.previous(track,at)
	if direction>0: i=mini(i+1,track.frames.size()-1)
	elif at==track.frames[i].at: i=maxi(i-1,0)
	scrub(track.frames[i].at,true)

func can_add():
	if track.frames.size()<Track.MAX_KEYS or track.frames[Track.previous(track,at)].at==at: return true
	ui.toast("48 clés maximum")
	return false

func store_pose(values):
	moving=false
	if not Track.insert(track,at,values): return
	save_work()
	show_at(at)
	if zone==2: draw_tools()

func adjust(value,k):
	if updating: return
	pause()
	if not can_add(): return show_at(at)
	if not changing: remember()
	changing=Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	pose[k]=value
	store_pose(pose)

func add_key():
	moving=false
	pause()
	var i=Track.previous(track,at)
	if track.frames.size()>=Track.MAX_KEYS: return ui.toast("48 clés maximum")
	var target=at
	if track.frames[i].at==at:
		var next=track.frames[i+1].at if i+1<track.frames.size() else Track.END+1
		target=mini(at+200,Track.END) if next>Track.END else int((next+at)/2)
		if target<=at: return ui.toast("Place le curseur entre deux clés")
	remember()
	at=target
	store_pose(pose)
	ui.tone(731)

func copy_or_paste():
	pause()
	if not clipboard:
		clipboard=Track.rounded(pose)
		key_button.text="Coller"
		ui.toast("Pose copiée. Déplace le curseur pour la coller.")
	elif can_add():
		remember()
		store_pose(clipboard)
		clipboard.clear()
		key_button.text="Copier"

func remove_key():
	moving=false
	pause()
	var i=Track.previous(track,at)
	if i==0 or track.frames[i].at!=at: return
	remember()
	track.frames.remove_at(i)
	save_work()
	scrub(track.frames[i-1].at,true)

func duration(i):
	moving=false
	pause()
	if i==1: return ui.toast("Durée de 1 à 12 secondes")
	var n=clampi(track.duration+i-1,1,12)
	if n==track.duration: return
	remember()
	track.duration=n
	save_work()
	strip.queue_redraw()
	draw_tools()

func play_settings(i):
	moving=false
	pause()
	if i==1: speed=(speed+1)%SPEEDS.size()
	else:
		remember()
		if i==0: track.loop=not track.loop
		else:
			var f=track.frames[Track.previous(track,at)]
			f.curve=(f.curve+1)%Track.CURVES.size()
			if f.curve==5: f.ease=[15,85]
			else: f.erase("ease")
		save_work()
	draw_tools()

func preset(i):
	pause()
	var group=section[3]
	if group!=2 and not can_add(): return
	remember()
	if group==2:
		track=Library.sequence(i)
		at=0
		save_work()
		show_at(0)
		if ui.db.settings.motion: play()
	else: store_pose(Library.preset(pose,group,i))

func page_next(mode):
	flush()
	page_mode=mode
	refresh()

func action(i):
	page_next(["projects","tools","use"][i])

func choose_eyes(i):
	open_gallery([9,10,11][i])

func open_gallery(k):
	feature=k
	zoomed=true
	first=maxi(0,int(pose[10 if k==9 else k]/20)*20)
	page_next("gallery")

func gallery():
	var kind={8:"Bouche",9:"Les deux yeux",10:"Œil gauche",11:"Œil droit",12:"Sourcils"}[feature]
	var index=10 if feature==9 else feature
	var count=Track.CHANNELS[index][2]+1
	var field={8:"Mouth",10:"Eye",11:"Eye",12:"Eyebrow"}[index]
	var current=pose[index]
	if feature==9 and pose[10]!=pose[11]: current=-2
	title(kind,74,22)
	stage_preview(124,h-554)
	var step=(w-24)/5
	for i in mini(20,count-first):
		var id=first+i
		var b=button("",h-418+int(i/5)*65,select_shape.bind(id),false,16+i%5*step,step-8,58)
		b.accessibility_name=kind+" "+str(id+1)
		b.add_theme_stylebox_override("normal",ui.style(ui.muted_theme if id==current else ui.card,12,1,1))
		var tex=ui.place(b,TextureRect.new(),5,4,b.size.x-10,50)
		tex.texture=ui.Portrait.texture_for(field+"_"+str(id))
		tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex.flip_h=feature==11
		tex.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/channels.gdshader")
		mat.set_shader_parameter("mode",2 if feature==8 else (3 if feature==12 else 1))
		mat.set_shader_parameter("tint",Data.color(person,"lip",Data.LIPS) if feature==8 else (Data.color(person,"brow_color",Data.HAIR) if feature==12 else Data.color(person,"iris",Data.EYES)))
		mat.set_shader_parameter("upper",Data.upper_lip(person))
		tex.material=mat
		if id==current: ui.highlight(b)
	button("‹",h-149,turn_page.bind(-20),false,16,58).disabled=first==0
	title("%d – %d   /   %d"%[first+1,mini(count,first+20),count],h-149,16,77,w-154)
	button("›",h-149,turn_page.bind(20),false,w-74,58).disabled=first+20>=count
	button("Origine",h-79,select_shape.bind(-1),false,16,(w-40)/2)
	button("Terminé",h-79,back,true,(w+8)/2,(w-40)/2)

func turn_page(delta):
	first+=delta
	refresh()

func select_shape(id):
	if not can_add(): return
	remember()
	if feature==9:
		pose[10]=id
		pose[11]=id
	else: pose[feature]=id
	if feature in [9,10]: pose[5]=0
	if feature in [9,11]: pose[6]=0
	Track.insert(track,at,pose)
	save_work()
	refresh()

func more_tools():
	title("Sur la clé actuelle",79,21)
	button("Miroir gauche / droite",137,tool.bind(0))
	row(["Réinitialiser le corps","Effacer l’expression"],194,clear_part)
	button("Revenir à la pose de repos",251,pose_action.bind(0))
	button("Copier cette pose",308,copy_current)
	title("Sur toute l’animation",366,21)
	button("Inverser le temps",424,reverse_track)
	button("Fermer la boucle",481,tool.bind(1))
	button("Nouvelle animation",538,tool.bind(2))
	button("Courbe de la clé   ›",h-135,edit_curve)
	button("Retour au montage",h-69,back,true)

func edit_curve():
	curve_points=track.frames[Track.previous(track,at)].get("ease",[15,85]).duplicate()
	page_next("curve")

func curve_editor():
	title("Vitesse entre les clés",87,23)
	var graph=ui.panel(p,22,153,w-44,h-529,ui.card,19)
	graph.draw.connect(draw_curve.bind(graph))
	var y=h-343
	title("Ajuste les deux points de contrôle de la courbe.",y-14,15)
	slider("Départ",y+41,curve_points[0],0,100,adjust_curve.bind(0,graph))
	slider("Arrivée",y+106,curve_points[1],0,100,adjust_curve.bind(1,graph))
	title("La courbe s’applique après la clé active.",h-180,15)
	button("Appliquer la courbe",h-122,apply_curve,true)
	button("Annuler",h-66,back)

func adjust_curve(value,i,graph):
	curve_points[i]=value
	graph.queue_redraw()

func draw_curve(graph):
	var extent=graph.size-Vector2(48,48)
	var origin=Vector2(24,graph.size.y-24)
	for i in 5:
		var tint=Color(Color(ui.ink),0.14)
		var left=origin-Vector2(0,extent.y*i/4)
		var bottom=origin+Vector2(extent.x*i/4,0)
		graph.draw_line(left,left+Vector2(extent.x,0),tint,1)
		graph.draw_line(bottom,bottom-Vector2(0,extent.y),tint,1)
	var line=PackedVector2Array()
	for i in 81: line.append(origin+extent*Vector2(i/80.0,-Track.bezier(i/80.0,curve_points)))
	graph.draw_polyline(line,Color(ui.tab_tint),4,true)
	for i in 2:
		var control_point=origin+extent*Vector2((i+1)/3.0,-curve_points[i]*0.01)
		graph.draw_line(line[i*80],control_point,Color(ui.ink),2,true)
		graph.draw_circle(control_point,7,Color(ui.tab_tint),true,-1,true)

func apply_curve():
	remember()
	var f=track.frames[Track.previous(track,at)]
	f.curve=5
	f.ease=curve_points.duplicate()
	save_work()
	page_next("")

func copy_current():
	clipboard=Track.rounded(pose)
	page_next("")
	ui.toast("Déplace le curseur puis touche Coller")

func reverse_track():
	var frames=track.frames
	if frames[-1].at<1000 and frames.size()==Track.MAX_KEYS: return ui.toast("Ferme la boucle avant d’inverser")
	remember()
	if frames[-1].at<1000: Track.insert(track,1000,frames[-1].v)
	frames.reverse()
	for i in frames.size():
		frames[i].at=1000-frames[i].at
		if i+1<frames.size():
			frames[i].curve=[0,1,3,2,4,5][frames[i+1].curve]
			if frames[i].curve==5:
				var controls_next=frames[i+1].ease
				frames[i].ease=[100-controls_next[1],100-controls_next[0]]
			else: frames[i].erase("ease")
	at=1000-at
	save_work()
	page_next("")

func clear_part(i):
	if not can_add(): return
	remember()
	Track.insert(track,at,Library.preset(pose,1-i,8))
	save_work()
	back()

func tool(i):
	if page_mode=="": pause()
	if i==0 and not can_add(): return
	if i==1 and track.frames.size()>=Track.MAX_KEYS and track.frames[-1].at<1000: return ui.toast("48 clés maximum")
	remember()
	match i:
		0: Track.insert(track,at,Track.mirror(pose))
		1:
			Track.insert(track,1000,track.frames[0].v)
			track.loop=true
			at=1000
		2:
			track=Track.fresh()
			at=0
	save_work()
	page_next("")

func projects():
	title("Mes animations",75,21)
	ui.field(p,track.name,"Nom de l’animation",16,132,w-32,rename_track)
	var step=(h-259)/Track.SLOTS
	for i in Track.SLOTS:
		var file=ui.db.sequences[i]
		var y=188+step*i
		var box=ui.panel(p,16,y,w-32,step-8,ui.card,15,2,1)
		var cy=box.size.y/2
		var label="Libre" if not file else file.name
		var desc="Emplacement %d"%(i+1) if not file else "%d s    ·    %d clé%s"%[file.duration,file.frames.size(),"s" if file.frames.size()>1 else ""]
		ui.label(box,label,12,cy-30,box.size.x-209,32,17,ui.ink,true,0)
		ui.label(box,desc,12,cy+1,box.size.x-209,27,14,ui.ink,false,0)
		if file:
			ui.btn(box,"Ouvrir",box.size.x-198,cy-22,72,44,recall.bind(i),ui.accent,ui.WHITE,14)
			ui.btn(box,"Écrire",box.size.x-121,cy-22,64,44,request_save.bind(i),ui.surface,ui.ink,14)
			ui.btn(box,"×",box.size.x-52,cy-22,42,44,ask_erase.bind(i),ui.surface,ui.ink,22).accessibility_name="Effacer "+file.name
		else:
			ui.btn(box,"Enregistrer ici",box.size.x-154,cy-22,143,44,request_save.bind(i),ui.accent,ui.WHITE,15)
	button("Retour au montage",h-64,back)

func rename_track(value):
	track.name=value
	save_work()

func request_save(i):
	slot=i
	if ui.db.sequences[i]: page_next("overwrite")
	else: pose_action(1)

func ask_erase(i):
	slot=i
	page_next("erase")

func confirm_project():
	var action_name="Remplacer" if page_mode=="overwrite" else "Effacer"
	title(action_name+" cette animation ?",h/2-145,23)
	title(ui.db.sequences[slot].name,h/2-86,20)
	button(action_name,h/2,commit_project,true)
	button("Annuler",h/2+57,back)

func commit_project():
	if page_mode=="overwrite": return pose_action(1)
	var old=ui.db.sequences[slot]
	ui.db.sequences[slot]={}
	if not Store.save(ui.db):
		ui.db.sequences[slot]=old
		return ui.toast("Écriture impossible")
	page_next("projects")

func recall(i):
	if not ui.db.sequences[i]: return
	remember()
	slot=i
	track=ui.db.sequences[i].duplicate(true)
	at=0
	save_work()
	page_next("")

func pose_action(i):
	if i==2:
		ui.cast.clear()
		ui.add_actor(person)
		ui.cast[0].custom_pose=pose.duplicate()
		ui.arrange()
		ui.photo_tab=0
		ui.go("Studio photo")
	elif i==1:
		track.name=track.name.strip_edges()
		if not track.name: track.name="Animation %d"%(slot+1)
		var old=ui.db.sequences[slot]
		ui.db.sequences[slot]=track.duplicate(true)
		save_work()
		if not Store.save(ui.db):
			ui.db.sequences[slot]=old
			return ui.toast("Écriture impossible")
		pending_save=0
		page_next("")
		ui.toast("Animation enregistrée · %d"%(slot+1))
	else:
		if not can_add(): return
		remember()
		Track.insert(track,at,Track.REST)
		save_work()
		page_next("")

func use_pose():
	title(track.name,81,22)
	stage_preview(138,h-524)
	title("%d s   ·   %d clé%s"%[track.duration,track.frames.size(),"s" if track.frames.size()>1 else ""],h-377,16)
	button("Figer dans le Studio photo",h-318,pose_action.bind(2))
	button("Tourner un film   ·   MP4",h-254,send_film,true)
	button("Partager un QR d’animation",h-190,send_code)
	button("Retour au montage",h-70,back)

func send_film():
	ui.modules["Cinéma"].open_animation(ui,track)

func send_code():
	ui.modules["QR animation"].open(ui,track)

func back():
	if ui.route=="Fusion": return super.back()
	if page_mode in ["overwrite","erase"]: return page_next("projects")
	if page_mode!="": return page_next("")
	if playing: return pause()
	super.back()

func leave():
	flush()
	page_mode=""
	playing=false
