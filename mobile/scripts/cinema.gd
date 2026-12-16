extends "res://scripts/plaza_module.gd"
# Preview and export sample the same timeline on a fixed clock.
const Films=preload("res://scripts/film_data.gd")
const Social=preload("res://scripts/neighbors.gd")
const Track=preload("res://scripts/pose_track.gd")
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
var single={}
var studio_id=1
var custom_role=""
var last_shot=-1
var audio=PackedByteArray()
var speaker=0
var monitor
var envelope=[]
var sound_gain=100
var muted_music=false

func open_animation(app,track):
	single=track.duplicate(true)
	guest=-1
	mode="single"
	app.go("Cinéma")

func length_seconds():
	return single.duration if single else cuts.size()*SHOT

func frames_total():
	return length_seconds()*FPS

func move_label(cut,role):
	var t=cut.get(role+"_track")
	return ("★ "+t.name if t else Motion.NAMES[cut[role]])+"   ›"

func draw(app):
	if playing: stop()
	prepare(app)
	if not ui.db.has("films"): Films.restore(ui.db)
	if not Social.pair(ui.db,ui.selected,guest): guest=-1
	match mode:
		"timeline": return timeline()
		"projects": return projects()
		"custom": return custom_moves()
		"replace","erase": return confirm_slot()
		"clip","reply": return gestures()
		"host","guest": return casting()
	if single: title(single.name if single.name else "Mon animation",76,21)
	else: row([person.name+"   ›",ui.db.people[guest].name+"   ›" if guest>=0 else "+   Inviter"],76,choose_cast)
	var side=minf(w-32,h-(375 if single else 486))
	vp=SubViewport.new()
	vp.size=Vector2i(480,480)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	p.add_child(vp)
	if ui.visuals.pixels(): ui.visuals.attach(vp)
	var output=ui.place(p,TextureRect.new(),(w-side)/2,130,side,side)
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	output.texture=vp.get_texture()
	background=-1
	last_shot=-1
	caption=ui.label(vp,"",10,406,460,62,24,ui.WHITE)
	caption.add_theme_color_override("font_outline_color",Color("221a35"))
	caption.add_theme_constant_override("outline_size",7)
	var y=139+side
	if single:
		cursor=ui.panel(p,16,y,5,4,ui.RED,2)
		button("Décor   ·   "+ui.SET_NAMES[studio_id]+"   ›",y+13,cycle_studio)
		message=button("Pistes   ·   Son et GIF   ›",y+64,show_mode.bind("timeline"))
		play_button=button("Lecture",h-130,start.bind(0),false,16,(w-40)/2)
		button("Exporter MP4",h-130,start.bind(1),true,(w+8)/2,(w-40)/2)
		button("Retour à la pose",h-68,back)
		sample(0)
		return
	row(["1    0–3 s","2    3–6 s","3    6–9 s"],y,select_cut,idx)
	cursor=ui.panel(p,16,y+48,5,4,ui.RED,2)
	var cut=cuts[idx]
	ui.field(p,cut.text,"Dialogue de ce plan",16,y+62,w-32,func(v): cut.text=v; caption.text=v,30)
	var moves=[move_label(cut,"clip")]
	if guest>=0: moves.append(move_label(cut,"reply"))
	row(moves,y+113,choose_move)
	row([CAMERA[cut.camera]+"   ›","Décor · "+ui.SET_NAMES[cut.set_id]+"  ›"],y+169,change)
	message=button("Pistes   ·   Son et GIF   ›",y+220,show_mode.bind("timeline"))
	var step=(w-24)/3
	button("Projets",h-67,show_mode.bind("projects"),false,16,step-8)
	play_button=button("Lecture",h-67,start.bind(0),true,16+step,step-8)
	button("Export MP4",h-67,start.bind(1),false,16+2*step,step-8)
	sample(idx*SHOT*FPS+18)

func timeline():
	title("Pistes du montage",76,23)
	var unit=(h-330.0)/8.0
	if single:
		title(single.name+"   ·   "+str(single.duration)+" s",130,18)
		button("Décor   ·   "+ui.SET_NAMES[studio_id]+"   ›",183,cycle_studio)
		title("Les clés se règlent dans Poses.",238,16)
	else:
		row(["0 – 3 s","3 – 6 s","6 – 9 s"],125,select_cut,idx)
		var step=(w-24)/3
		for i in 3:
			var cut=cuts[i]
			for j in 3:
				var active=j==0 or j==1 and guest>=0
				var caption_text=move_label(cut,["clip","reply"][j]) if active else ("+ Inviter" if j==1 else CAMERA[cut.camera])
				var x=16+i*step
				var y=176+j*unit
				var b=button("",y,track_cell.bind(i,j),false,x,step-8,unit-5)
				var who=person.name if j==0 else (ui.db.people[guest].name if guest>=0 else "Second rôle") if j==1 else "Caméra"
				ui.label(b,who,3,1,b.size.x-6,21,13,ui.accent)
				ui.label(b,caption_text,3,19,b.size.x-6,unit-25,15,ui.ink)
				b.accessibility_name="Plan %d, %s, %s"%[i+1,who,caption_text]
	var y=177+3*unit
	title("Son   ·   "+("Aucune piste" if not audio else "%.1f s   ·   extrait local"%minf(length_seconds(),audio.size()/88200.0)),y,18)
	row(["Importer","Dictaphone","Retirer"],y+43,audio_action)
	if audio:
		slider("Volume",y+96,sound_gain,0,150,volume)
		title("Synchroniser la bouche",y+140,16)
		var roles=["Personne",person.name]
		if guest>=0 and not single: roles.append(ui.db.people[guest].name)
		row(roles,y+182,set_speaker,speaker)
	else:
		title("L’audio reste ici jusqu’à la sortie du studio.",y+102,15)
		title("Le GIF est muet. Le MP4 inclut la piste.",y+135,15)
		button("Animations partagées   ·   QR   ›",y+182,ui.go.bind("QR animation"))
	title("Durée   ·   %d s     /     GIF 240 × 240"%length_seconds(),h-158,15)
	button("Exporter en GIF",h-114,export_gif,true)
	button("Retour au montage",h-61,back)

func track_cell(i,j):
	idx=i
	if j==1 and guest<0: choose_cast(1)
	elif j==2: change(0)
	else: choose_move(j)

func volume(value):
	sound_gain=value

func set_speaker(i):
	speaker=i
	refresh()

func audio_action(i):
	if i==2:
		audio.clear()
		envelope.clear()
		return set_speaker(0)
	if not ui.native or not ui.native.has_method("filmsound"): return ui.toast("Import audio sur Android")
	ui.native.filmsound(i==1)

func sound_data():
	if not audio: return PackedByteArray()
	var samples=audio.slice(0,88200*length_seconds())
	if sound_gain!=100:
		for i in range(0,samples.size(),2):
			samples.encode_s16(i,clampi(samples.decode_s16(i)*sound_gain/100,-32768,32767))
	return samples

func analyse_sound():
	envelope.clear()
	var stride=88200/FPS
	for first in range(0,audio.size(),stride):
		var power=0.0
		for offset in range(first,mini(first+stride,audio.size()),8):
			power+=pow(audio.decode_s16(offset)/32768.0,2.0)
		var peak=clampf(sqrt(power*8/stride)*6.0,0.0,1.0)
		if envelope: peak=maxf(peak,envelope[-1]*0.55)
		envelope.append(peak)

func speak(actor,i,n):
	if i+1!=speaker: return
	if n>=envelope.size() or envelope[n]<0.04:
		if actor.motion.face.lips and actor.motion.face.last_expression.is_empty():
			actor.motion.face.expression(0,0,0,0,-1,1.0)
		return
	var face=actor.motion.face
	if not face.lips: return
	face.lips[0].texture=face.mouth_texture(2)
	face.lips[0].scale=face.lips[2]*Vector2(1.0,0.38+1.25*envelope[n])
	face.last_expression=[]
	face.mask.render_target_update_mode=SubViewport.UPDATE_ONCE

func export_gif():
	if not ui.native: return ui.toast("Export GIF sur Android")
	show_mode("single" if single else "edit")
	start(2)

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

func cycle_studio():
	studio_id=(studio_id+1)%(5 if ui.db.points>=5 else 4)
	refresh()

func gestures():
	var d=person if mode=="clip" else ui.db.people[guest]
	title("Plan %d    ·    %s"%[idx+1,d.name],82,22)
	var step=(h-262)/8
	for i in Motion.NAMES.size():
		button(Motion.NAMES[i],139+int(i/3)*step,set_move.bind(i),not cuts[idx].has(mode+"_track") and cuts[idx][mode]==i,16+i%3*(w-24)/3,(w-48)/3,step-10)
	button("Mes animations   ›",h-119,open_custom,true)
	button("Retour au montage",h-64,back)

func open_custom():
	custom_role=mode
	show_mode("custom")

func custom_moves():
	title("Une animation pour ce plan",80,21)
	title("La durée sera adaptée aux 3 secondes du plan.",125,15)
	var step=(h-259)/7
	for i in 7:
		var file=ui.db.get("pose_work",{}) if i==0 else ui.db.get("sequences",[])[i-1] if ui.db.has("sequences") else {}
		var label="Brouillon" if i==0 else "Projet "+str(i)
		button(label+"   ·   "+(file.name if file else "Libre"),172+i*step,apply_custom.bind(file),false,16,w-32,step-9).disabled=not file
	button("Autres gestes",h-67,back)

func apply_custom(file):
	cuts[idx][custom_role+"_track"]=file.duplicate(true)
	show_mode("edit")

func set_move(i):
	cuts[idx].erase(mode+"_track")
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
	cursor.size.x=maxf(3,(w-32)*(n+1)/frames_total())
	if single:
		if background!=studio_id: build_set(studio_id)
		Track.apply(scene.actors[0],Track.sample(single,Track.END*n/float(frames_total()-1)))
		speak(scene.actors[0],0,n)
		return
	var shot=int(n/(SHOT*FPS))
	var cut=cuts[shot]
	var t=(n%(SHOT*FPS))/float(SHOT*FPS-1)
	# Rebuild the rig between shots to restore the neutral skeleton and mask.
	if last_shot!=shot:
		build_set(cut.set_id)
		last_shot=shot
	for i in scene.actors.size():
		var role=["clip","reply"][i]
		var custom=cut.get(role+"_track")
		if custom: Track.apply(scene.actors[i],Track.sample(custom,t*Track.END))
		else: scene.actors[i].motion.sample(cut[role],t)
		speak(scene.actors[i],i,n)
	var zoom=0.48 if guest>=0 else 1.26
	camera.size=4.2
	if cut.camera==2: camera.size-=zoom*smoothstep(0,1,t)
	if cut.camera==1: camera.size-=0.32 if guest>=0 else 0.72
	camera.position.x=(0.16 if guest>=0 else 0.49)*(2*t-1) if cut.camera==1 else 0.0
	caption.text=cut.text

func start(i):
	if playing:
		stop()
		return refresh()
	if i and not ui.native: return ui.toast("L’export MP4 nécessite Android")
	exporting=i>0
	if exporting and ui.native.has_method("movieoptions"):
		ui.native.movieoptions(i==2,Marshalls.raw_to_base64(sound_data()) if audio and i==1 else "")
	elif not exporting and audio:
		monitor=AudioStreamPlayer.new()
		var wav=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=44100
		wav.data=sound_data()
		monitor.stream=wav
		p.add_child(monitor)
		muted_music=ui.soundtrack.playing
		if muted_music: ui.soundtrack.stream_paused=true
		monitor.play()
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
	message.text="Encodage sur l’appareil   ·   %d %%"%int(100*frame/(frames_total()))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if token!=generation or not exporting: return
	var bytes=vp.get_texture().get_image().save_jpg_to_buffer(0.94)
	ui.native.movieframe(generation,frame,Marshalls.raw_to_base64(bytes),frame+1==frames_total())

func receive(kind,value):
	if kind in ["extra_voice","extra_sound"] and mode=="timeline":
		var pcm=Marshalls.base64_to_raw(value)
		if not pcm or pcm.size()%2 or pcm.size()>1058400: return ui.toast("Audio invalide")
		audio=pcm
		sound_gain=100
		analyse_sound()
		return set_speaker(1 if kind=="extra_voice" else 0)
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
	if frame>=frames_total():
		completed()
		playing=false
		refresh()
	else:
		sample(frame)
		message.text="Lecture   ·   %.1f / %d s"%[elapsed,length_seconds()]

func stop_audio():
	if is_instance_valid(monitor):
		monitor.stop()
		monitor.queue_free()
		monitor=null
	if muted_music:
		ui.soundtrack.stream_paused=false
		muted_music=false

func stop():
	stop_audio()
	if exporting: ui.native.cancelmovie(generation)
	generation+=1
	playing=false
	exporting=false

func completed():
	stop_audio()
	if guest>=0: Social.record(ui,ui.selected,guest,5)

func back():
	if playing:
		stop()
		refresh()
	elif mode=="timeline": show_mode("single" if single else "edit")
	elif mode=="single": ui.go("Poses")
	elif mode=="custom": show_mode(custom_role)
	elif mode=="edit": super.back()
	elif mode in ["replace","erase"]: show_mode("projects")
	else: show_mode("edit")

func leave():
	stop()
	audio.clear()
	speaker=0
	envelope.clear()
	single={}
	mode="edit"
	guest=-1
