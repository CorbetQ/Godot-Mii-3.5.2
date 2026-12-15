extends "res://scripts/plaza_module.gd"
# Preview and export sample the same timeline on a fixed clock.
const Films=preload("res://scripts/film_data.gd")
const Social=preload("res://scripts/neighbors.gd")
const FPS=15
const SHOT=3
const CAMERA=["Fixe","Travelling","Zoom"]
var cuts=[
	{"clip":0,"reply":17,"camera":0,"set_id":1,"text":"Bonjour !"},
	{"clip":5,"reply":21,"camera":1,"set_id":2,"text":""},
	{"clip":6,"reply":23,"camera":2,"set_id":0,"text":"Fin"}]
var idx=0
var frame=0
var playing=false
var exporting=false
var guest=-1
var camera
var caption
var vp
var message
var cursor
var elapsed=0.0
var generation=0
var background=-1
var mode="edit"
var project_name="Mon film"
var project_status=""
var slot=-1
var play_button
var cast_results
var cast_page=0
var cast_query=""

func draw(app):
	if playing: stop()
	prepare(app)
	if not ui.db.has("films"): Films.restore(ui.db)
	if not Social.pair(ui.db,ui.selected,guest): guest=-1
	match mode:
		"projects": return projects()
		"replace","erase": return confirm_slot()
		"clip","reply": return gestures()
		"host","guest": return casting()
	row([person.name+"   ›",ui.db.people[guest].name+"   ›" if guest>=0 else "+   Inviter"],76,choose_cast)
	var side=minf(w-32,h-486)
	vp=SubViewport.new()
	vp.size=Vector2i(480,480)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	p.add_child(vp)
	var output=ui.place(p,TextureRect.new(),(w-side)/2,130,side,side)
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	output.texture=vp.get_texture()
	background=-1
	caption=ui.label(vp,"",10,406,460,62,24,ui.WHITE)
	caption.add_theme_color_override("font_outline_color",Color("221a35"))
	caption.add_theme_constant_override("outline_size",7)
	var y=139+side
	row(["1    0–3 s","2    3–6 s","3    6–9 s"],y,select_cut,idx)
	cursor=ui.panel(p,16,y+48,5,4,ui.RED,2)
	var cut=cuts[idx]
	ui.field(p,cut.text,"Dialogue de ce plan",16,y+62,w-32,func(v): cut.text=v; caption.text=v,30)
	var moves=[Motion.NAMES[cut.clip]+"   ›"]
	if guest>=0: moves.append(Motion.NAMES[cut.reply]+"   ›")
	row(moves,y+113,choose_move)
	row([CAMERA[cut.camera]+"   ›","Décor · "+ui.SET_NAMES[cut.set_id]+"  ›"],y+169,change)
	message=title("3 plans   ·   9 secondes   ·   sans son",y+222,14)
	var step=(w-24)/3
	button("Projets",h-67,show_mode.bind("projects"),false,16,step-8)
	play_button=button("Lecture",h-67,start.bind(0),true,16+step,step-8)
	button("Export MP4",h-67,start.bind(1),false,16+2*step,step-8)
	sample(idx*SHOT*FPS+18)

func show_mode(next):
	mode=next
	refresh()

func choose_cast(i):
	cast_page=0
	cast_query=""
	show_mode(["host","guest"][i])

func casting():
	title("Premier rôle" if mode=="host" else "Second rôle",81,23)
	var field=ui.field(p,cast_query,"Nom, surnom ou groupe",16,136,w-32,filter_cast)
	field.clear_button_enabled=true
	cast_results=ui.place(p,Control.new(),0,190,w,h-268)
	if mode=="guest": button("Tourner en solo",h-67,pick.bind(-1))
	else: button("Retour au montage",h-67,back)
	fill_cast()

func filter_cast(value):
	cast_query=value
	cast_page=0
	fill_cast()

func move_cast(delta):
	cast_page+=delta
	fill_cast()

func fill_cast():
	for child in cast_results.get_children():
		cast_results.remove_child(child)
		child.queue_free()
	var ids=[]
	var key=cast_query.to_lower().strip_edges()
	for id in Social.neighbors(ui.db,guest if mode=="host" else ui.selected):
		var d=ui.db.people[id]
		if key in (d.name+" "+d.nick+" "+d.group).to_lower(): ids.append(id)
	if not ids:
		ui.label(cast_results,"Aucun résultat" if key else "Ajoute un Mii à ta bibliothèque.",16,86,w-32,64,18,ui.ink)
		return
	var step=(cast_results.size.y-59)/5
	for i in mini(5,ids.size()-cast_page*5):
		var id=ids[i+cast_page*5]
		var d=ui.db.people[id]
		var b=ui.btn(cast_results,"",16,i*step,w-32,step-8,pick.bind(id),ui.card,ui.ink)
		b.accessibility_name=d.name
		var face=ui.panel(b,9,b.size.y/2-32,64,64,ui.surface,18)
		ui.thumbnail(face,d,64,64,true)
		ui.label(b,d.name,88,0,b.size.x-166,b.size.y,18,ui.ink,true,0)
		ui.label(b,"N° %d  ›"%(id+1),b.size.x-86,0,81,b.size.y,15,ui.ink)
	var y=cast_results.size.y-48
	ui.btn(cast_results,"‹",16,y,58,46,move_cast.bind(-1),ui.card,ui.ink,24).disabled=cast_page==0
	ui.label(cast_results,"%d / %d"%[cast_page+1,ceili(ids.size()/5.0)],80,y,w-160,46,16,ui.ink)
	ui.btn(cast_results,"›",w-74,y,58,46,move_cast.bind(1),ui.card,ui.ink,24).disabled=(cast_page+1)*5>=ids.size()

func pick(id):
	if mode=="host": ui.selected=id
	else: guest=id
	show_mode("edit")

func choose_move(i):
	show_mode(["clip","reply"][i])

func gestures():
	var d=person if mode=="clip" else ui.db.people[guest]
	title("Plan %d    ·    %s"%[idx+1,d.name],82,22)
	var step=(h-208)/8
	for i in Motion.NAMES.size():
		button(Motion.NAMES[i],139+int(i/3)*step,set_move.bind(i),cuts[idx][mode]==i,16+i%3*(w-24)/3,(w-48)/3,step-10)
	button("Retour au montage",h-64,back)

func set_move(i):
	cuts[idx][mode]=i
	show_mode("edit")

func change(i):
	if i==0: cuts[idx].camera=(cuts[idx].camera+1)%3
	else: cuts[idx].set_id=(cuts[idx].set_id+1)%(5 if ui.db.points>=5 else 4)
	refresh()

func select_cut(i):
	idx=i
	refresh()

func projects():
	title(project_status if project_status else "Mes projets",79,23)
	project_status=""
	ui.field(p,project_name,"Titre du montage en cours",16,139,w-32,func(v): project_name=v)
	var step=(h-282)/Films.SLOTS
	for i in Films.SLOTS:
		var file=ui.db.films[i]
		var box=ui.panel(p,16,203+i*step,w-32,step-11,ui.card,18,2,1)
		var heading="Libre" if not file else file.title
		ui.label(box,"%d    %s"%[i+1,heading],15,7,w-62,35,19,ui.ink,true,0)
		var y=box.size.y-56
		if file:
			var names=ui.db.people[file.host].name
			if file.guest>=0: names+=" et "+ui.db.people[file.guest].name
			ui.label(box,names,15,43,w-62,31,16,ui.ink,false,0)
			var col=(box.size.x-16)/3
			for k in 3:
				ui.btn(box,["Ouvrir","Remplacer","Effacer"][k],12+k*col,y,col-8,43,manage.bind(i,k),ui.accent if k==0 else ui.surface,ui.WHITE if k==0 else ui.ink,15)
		else:
			ui.btn(box,"Enregistrer ici",12,y,box.size.x-24,43,manage.bind(i,1),ui.surface,ui.ink,16)
	button("Retour au montage",h-67,back,true)

func manage(i,action):
	slot=i
	var file=ui.db.films[i]
	if action==0:
		if not Social.active(ui.db,file.host) or (file.guest>=0 and not Social.active(ui.db,file.guest)):
			return ui.toast("Restaure d’abord les acteurs de la corbeille")
		ui.selected=file.host
		guest=file.guest
		cuts=file.cuts.duplicate(true)
		idx=0
		project_name=file.title
		show_mode("edit")
	elif action==1 and need_person(): return
	elif file: show_mode("replace" if action==1 else "erase")
	else: store_slot()

func confirm_slot():
	var action="Remplacer" if mode=="replace" else "Effacer"
	title(action+" ce projet ?",h/2-135,23)
	title(ui.db.films[slot].title,h/2-70,19)
	button(action,h/2+12,store_slot,true)
	button("Annuler",h/2+73,back)

func store_slot():
	var file={}
	if mode!="erase":
		project_name=project_name.strip_edges()
		if not project_name: project_name="Mon film"
		file={"title":project_name,"host":ui.selected,"guest":guest,"cuts":cuts.duplicate(true)}
	var before=ui.db.films[slot]
	ui.db.films[slot]=file
	if not Store.save(ui.db):
		ui.db.films[slot]=before
		return ui.toast("Écriture impossible")
	project_status="Projet enregistré" if file else "Projet effacé"
	show_mode("projects")

func build_set(id):
	if background>=0:
		vp.remove_child(scene)
		scene.queue_free()
	scene=ui.stage(vp,0,0,420,420)
	vp.move_child(scene,0)
	scene.scale=Vector2.ONE*480/420
	if guest<0: scene.put(person,210,356,265)
	else:
		scene.put(person,118,346,239,0.22)
		scene.put(ui.db.people[guest],302,346,239,-0.22)
	backdrop(id)
	camera=scene.vp.get_child(0)
	for actor in scene.actors: actor.animate().paused=true
	background=id

func sample(n):
	var cut=cuts[int(n/(SHOT*FPS))]
	var t=(n%(SHOT*FPS))/float(SHOT*FPS-1)
	if background!=cut.set_id: build_set(cut.set_id)
	scene.actors[0].motion.sample(cut.clip,t)
	if guest>=0: scene.actors[1].motion.sample(cut.reply,t)
	var zoom=0.48 if guest>=0 else 1.26
	camera.size=4.2
	if cut.camera==2: camera.size-=zoom*smoothstep(0,1,t)
	if cut.camera==1: camera.size-=0.32 if guest>=0 else 0.72
	camera.position.x=(0.16 if guest>=0 else 0.49)*(2*t-1) if cut.camera==1 else 0.0
	caption.text=cut.text
	cursor.size.x=maxf(3,(w-32)*(n+1)/(cuts.size()*SHOT*FPS))

func start(i):
	if playing:
		stop()
		return refresh()
	if i and not ui.native: return ui.toast("L’export MP4 nécessite Android")
	exporting=i==1
	playing=true
	frame=0
	elapsed=0
	generation+=1
	for b in p.get_children():
		if b is Button and b.position.y>66: b.disabled=b!=play_button
		if b is LineEdit: b.editable=false
	play_button.text="Annuler" if exporting else "Arrêter"
	if exporting: export_frame(generation)
	else: sample(0)

func export_frame(token):
	sample(frame)
	message.text="Encodage sur l’appareil   ·   %d %%"%int(100*frame/(cuts.size()*SHOT*FPS))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if token!=generation or not exporting: return
	var bytes=vp.get_texture().get_image().save_jpg_to_buffer(0.94)
	ui.native.movieframe(generation,frame,Marshalls.raw_to_base64(bytes),frame+1==cuts.size()*SHOT*FPS)

func receive(kind,value):
	if not exporting or int(value)!=generation: return
	if kind=="extra_next":
		frame+=1
		export_frame(generation)
	elif kind in ["extra_movie","extra_failed"]:
		if kind=="extra_movie": completed()
		exporting=false
		playing=false
		refresh()
		if kind=="extra_failed": ui.toast("Encodage indisponible sur cet appareil")

func tick(dt):
	if not playing or exporting: return
	elapsed+=dt
	frame=floori(elapsed*FPS)
	if frame>=cuts.size()*SHOT*FPS:
		completed()
		playing=false
		refresh()
	else:
		sample(frame)
		message.text="Lecture   ·   %.1f / 9 s"%elapsed

func stop():
	if exporting: ui.native.cancelmovie(generation)
	generation+=1
	playing=false
	exporting=false

func completed():
	if guest>=0: Social.record(ui,ui.selected,guest,5)

func back():
	if playing:
		stop()
		refresh()
	elif mode=="edit": super.back()
	elif mode in ["replace","erase"]: show_mode("projects")
	else: show_mode("edit")

func leave():
	stop()
	mode="edit"
	guest=-1
