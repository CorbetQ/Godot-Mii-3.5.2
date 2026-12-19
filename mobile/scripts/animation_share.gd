extends "res://scripts/plaza_module.gd"
const Code=preload("res://scripts/animation_code.gd")
const Track=preload("res://scripts/pose_track.gd")
var mode="list"
var track={}
var bytes=PackedByteArray()
var actor
var clock=0.0
var playing=false
var direct=false
var slot=-1
var control
var incoming=false
var shelf=0
var archived=false

func open(app,project):
	direct=true
	incoming=false
	mode="code"
	track=project.duplicate(true)
	app.go("QR animation")

func receive_code(app,value):
	var data=Code.decode(value)
	if not data: return app.toast("QR d’animation invalide ou incompatible")
	direct=false
	incoming=true
	mode="preview"
	track=data
	app.go("QR animation")

func draw(app):
	prepare(app)
	if not app.db.has("sequences"): Track.restore(app.db)
	match mode:
		"list": library()
		"archive": archive()
		"preview": preview_animation()
		"code": qr()
		"select": destination()
		"replace": confirm_save()

func library():
	title("Quelle animation partager ?",80,21)
	var draft=ui.db.pose_work
	var step=(h-218)/7
	for i in 7:
		var t=draft if i==0 else ui.db.sequences[i-1]
		var y=139+step*i
		var b=button("",y,select.bind(i),false,16,w-32,step-8)
		var cy=b.size.y/2
		var heading="Brouillon" if i==0 else "Projet "+str(i)
		ui.label(b,heading,9,cy-16,92,32,15,ui.ink)
		ui.label(b,(t.name if t.name else "Sans titre") if t else "Libre",116,cy-30,b.size.x-152,34,17,ui.ink,true,0)
		if t:
			ui.label(b,"%d s    ·    %d clé%s"%[t.duration,t.frames.size(),"s" if t.frames.size()>1 else ""],116,cy+3,b.size.x-152,23,14,ui.ink,false,0)
			ui.label(b,"›",b.size.x-33,cy-18,24,36,23,ui.ink)
			b.accessibility_name=heading+" "+t.name
		else: b.disabled=true
	button("Poses",h-65,ui.go.bind("Poses"),false,16,(w-40)/2)
	button("Reçues   ›",h-65,open_archive,true,(w+8)/2,(w-40)/2)

func open_archive():
	shelf=0
	mode="archive"
	refresh()

func archive():
	var collection=ui.db.get("received_clips",[])
	title("Les animations de tes amis",81,22)
	title("Tes 24 dernières animations acceptées",125,15)
	var step=(h-345)/6
	if not collection:
		title("Aucune animation reçue",h*0.42,19)
	for i in 6:
		var id=shelf*6+i
		if id>=collection.size(): break
		var project=collection[id]
		var y=178+i*step
		button(project.name+"   ·   "+str(project.duration)+" s",y,view_received.bind(id),false,16,w-91,step-9)
		var b=button("",y,ask_remove.bind(id),false,w-68,52,step-9)
		ui.symbol(b,"trash",13,(b.size.y-26)*0.5,26,ui.tab_tint)
		b.accessibility_name="Retirer "+project.name
	var count=maxi(1,ceili(collection.size()/6.0))
	if count>1:
		button("‹",h-157,scroll_archive.bind(-1),false,16,67).disabled=shelf==0
		title("%d / %d"%[shelf+1,count],h-156,17)
		button("›",h-157,scroll_archive.bind(1),false,w-83,67).disabled=shelf==count-1
	button("Mes projets",h-83,back,false,16,(w-40)/2)
	button("Recevoir un QR",h-83,ui.open_inbox,true,(w+8)/2,(w-40)/2)

func scroll_archive(dir):
	shelf+=dir
	refresh()

func view_received(id):
	archived=true
	incoming=true
	mode="preview"
	track=ui.db.received_clips[id].duplicate(true)
	refresh()

func ask_remove(id):
	ui.hub.confirm("Retirer de la liste ?","Le projet enregistré restera disponible.","Retirer",remove_received.bind(id))

func remove_received(id):
	var old=ui.db.received_clips.pop_at(id)
	if not Store.save(ui.db):
		ui.db.received_clips.insert(id,old)
		return ui.toast("Écriture impossible")
	shelf=mini(shelf,maxi(0,ceili(ui.db.received_clips.size()/6.0)-1))
	refresh()

func select(i):
	track=(ui.db.pose_work if i==0 else ui.db.sequences[i-1]).duplicate(true)
	mode="preview"
	refresh()

func preview_animation():
	title("Animation reçue" if incoming else "Aperçu avant l’envoi",80,22)
	picker(137)
	var height=h-511
	ui.panel(p,16,197,w-32,height,ui.surface,18)
	var v=ui.stage(p,16,197,w-32,height)
	actor=v.put(person,(w-32)/2,height*0.89,height*0.69)
	clock=0.0
	playing=ui.db.settings.motion and track.frames.size()>1
	Track.apply(actor,track.frames[0].v)
	control=button("Pause" if playing else "Lire",h-369,toggle,false,w-127,98,43)
	control.visible=track.frames.size()>1
	title(track.name if track.name else "Animation",h-300,22)
	title("%d s   ·   %d clé%s   ·   "%[track.duration,track.frames.size(),"s" if track.frames.size()>1 else ""]+("Boucle" if track.loop else "Une fois"),h-257,16)
	title("Seuls le titre, les gestes et les expressions voyagent.",h-201,15)
	button("Enregistrer dans mes projets" if incoming else "Afficher le QR",h-132,proceed,true)
	button("Retour" if archived else ("Refuser" if incoming else "Autre animation"),h-69,back)

func toggle():
	if clock>=1: clock=0.0
	playing=not playing
	control.text="Pause" if playing else "Lire"

func tick(dt):
	if not playing or mode!="preview": return
	clock+=dt/track.duration
	if clock>=1:
		if track.loop: clock=fmod(clock,1)
		else:
			clock=1.0
			playing=false
			control.text="Rejouer"
	Track.apply(actor,Track.sample(track,clock*Track.END))

func proceed():
	playing=false
	mode="select" if incoming else "code"
	refresh()

func qr():
	title(track.name if track.name else "Animation Plaza",88,22)
	var side=minf(w-32,h-387)
	var x=(w-side)/2
	ui.panel(p,x,154,side,side,ui.WHITE,15,2,1)
	if ui.native and bytes.is_empty():
		var text=Code.encode(track)
		if text: bytes=Marshalls.base64_to_raw(ui.native.makeqr(text))
	var img=Image.new()
	var valid=bytes.size()>0 and img.load_png_from_buffer(bytes)==OK
	if valid: ui.draw_qr(p,img,x+4,158,side-8,side-8)
	else:
		ui.symbol(p,"qr",w/2-40,154+side/2-59,80)
		ui.label(p,"QR sur Android" if not ui.native else "Animation non valide",x,154+side/2+28,side,39,16,ui.INK)
	title("Mii Plaza 2.0.0 ou plus récent",h-229,17)
	title("Titre et animation uniquement. Aucun Mii inclus.",h-191,15)
	row(["Enregistrer","Partager"],h-132,send,1)
	p.get_child(-1).disabled=not valid
	p.get_child(-2).disabled=not valid
	button("Retour",h-69,back)

func send(i):
	if bytes: ui.deliver("Plaza-animation.png",bytes,"image/png","share" if i else "save")

func destination():
	title("Choisis un emplacement",84,21)
	var step=(h-260)/Track.SLOTS
	for i in Track.SLOTS:
		var old=ui.db.sequences[i]
		var label="Remplacer « "+old.name+" »" if old else "Libre"
		button("%d     %s"%[i+1,label],156+i*step,choose_slot.bind(i),not old,16,w-32,step-12)
	button("Annuler",h-70,back)

func choose_slot(i):
	slot=i
	if ui.db.sequences[i]:
		mode="replace"
		refresh()
	else: accept()

func confirm_save():
	title("Remplacer cette animation ?",h/2-125,22)
	title(ui.db.sequences[slot].name,h/2-62,18)
	button("Remplacer",h/2,accept,true)
	button("Annuler",h/2+60,back)

func accept():
	var old=ui.db.sequences[slot]
	var previous=ui.db.get("received_clips",[])
	var updated=previous.duplicate()
	updated.erase(track)
	updated.push_front(track.duplicate(true))
	ui.db.received_clips=updated.slice(0,24)
	ui.db.sequences[slot]=track.duplicate(true)
	if not Store.save(ui.db):
		ui.db.sequences[slot]=old
		ui.db.received_clips=previous
		ui.soundtrack.sfx.event("failure")
		return ui.toast("Écriture impossible")
	ui.soundtrack.sfx.event("success")
	if archived:
		archived=false
		incoming=false
		open_archive()
	else: ui.open_inbox()
	ui.toast("Disponible dans Poses → Projets · %d"%(slot+1))

func back():
	match mode:
		"archive": mode="list"
		"replace": mode="select"
		"select": mode="preview"
		"preview":
			if archived:
				archived=false
				incoming=false
				playing=false
				mode="archive"
				return refresh()
			if incoming: return ui.open_inbox()
			mode="list"
			playing=false
		"code":
			if direct: return ui.go("Poses")
			mode="preview"
			bytes.clear()
		_: return ui.hub.back("Partage")
	refresh()

func leave():
	archived=false
	bytes.clear()
	playing=false
	mode="list"
	direct=false
	incoming=false
	track={}
