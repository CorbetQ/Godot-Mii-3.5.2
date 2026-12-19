extends "res://scripts/plaza_module.gd"

const Bundle=preload("res://scripts/local_bundle.gd")
const Track=preload("res://scripts/pose_track.gd")
const ROUTE="Wi-Fi local"
const KINDS=["mii","look","clip"]
const PICK_SIZE=9
var receiver=false
var state="select"
var category=0
var chosen=[]
var offset=0
var clip_index=-1
var peers=[]
var peer_page=0
var ticket=""
var outgoing=""
var incoming={}
var qr_only=false
var session=0
var live=false
var digits=""
var outcome=""
var stored=""
var until=0
var timer_label
var actor
var clock=0.0
var playing=false

func open(app,receive_mode):
	ui=app
	receiver=receive_mode
	category=0
	chosen.clear()
	offset=0
	clip_index=-1
	if not receiver:
		var list=app.active()
		if list:
			var first=maxi(0,list.find(app.current()))
			chosen.append(first)
			offset=int(first/PICK_SIZE)*PICK_SIZE
		state="select"
		app.go(ROUTE)
	else: start()

func draw(app):
	prepare(app)
	timer_label=null
	actor=null
	match state:
		"select": selection()
		"browse": devices()
		"host": listening()
		"pair","waiting": compare()
		"preview": review()
		"result": result()
		"scan":
			hero("scan","Scanner le QR de connexion","Utilise le QR de l’écran Wi-Fi local de ton ami.")
			button("Relancer le scan",h-154,scan,true)
			button("Rechercher à proximité",h-88,start)
		_:
			var text={"link":"Connexion…","moving":"Réception…" if receiver else "Envoi en cours…","confirming":"Confirmation…","starting":"Ouverture du Wi-Fi…"}.get(state,"Échange en cours…")
			hero("wifi",text,"Garde Mii Plaza ouvert sur les deux appareils.")
			if state=="moving" and not receiver: title("En attente de l’enregistrement chez ton ami",h*.66,15)
			button("Annuler",h-92,back)

func hero(icon,heading,detail):
	var y=h*.32
	ui.panel(p,w/2-67,y-67,134,134,ui.muted_theme,67)
	ui.symbol(p,icon,w/2-37,y-37,74,ui.tab_tint)
	title(heading,y+92,25)
	title(detail,y+143,16)

func selection():
	row(["Mii","Tenue","Animation"],82,switch_kind,category)
	var caption=""
	var enabled=true
	if category==2:
		title("Choisis un projet",145,21)
		var dy=(h-345)/7
		for i in 7:
			var t=project(i)
			var b=button("",198+i*dy,select_clip.bind(i),clip_index==i,16,w-32,dy-6)
			var name="Brouillon" if i==0 else "Projet "+str(i)
			var detail=((t.name if t.name else "Sans titre")+"  ·  %d s"%t.duration) if t else "Libre"
			var c=ui.WHITE if clip_index==i else ui.ink
			ui.label(b,name,8,1,93,dy-9,15,c)
			ui.label(b,detail,112,1,b.size.x-123,dy-9,16,c,true,0)
			b.accessibility_name=name+", "+detail
			b.disabled=not t
		caption="Seuls le titre, les gestes et les expressions voyagent."
		enabled=clip_index>=0
	elif not ui.active():
		hero("library","Bibliothèque vide","Enregistre un Mii avant de partager son profil.")
		button("Créer un Mii",h-103,ui.go.bind("Créer"),true)
		return
	else:
		title(("%d Mii sélectionné"%chosen.size()+("s" if chosen.size()>1 else "")) if category==0 else "Choisis la tenue d’un Mii",137,21)
		if category==0:
			ui.label(p,"Jusqu’à 30 par envoi",18,180,w-193,44,15,ui.ink,false,0)
			var page_ids=range(offset,mini(offset+PICK_SIZE,roster.size()))
			var full=page_ids.all(func(idx): return idx in chosen)
			button("Vider la page" if full else "Toute la page",180,toggle_page.bind(page_ids,full),false,w-170,154,44)
		grid(roster,233 if category==0 else 195,h-200,true)
		caption="Prénom et tenue inclus · Surnom et anniversaire retirés" if category==0 else "Seule la tenue est envoyée."
		enabled=not chosen.is_empty()
	title(caption,h-138,14)
	button("Rechercher un téléphone",h-84,start,true,16,w-32,56).disabled=not enabled

func project(i):
	if i==0: return ui.db.get("pose_work",{})
	var projects=ui.db.get("sequences",[])
	return projects[i-1] if i>0 and i<=projects.size() else {}

func select_clip(i):
	clip_index=i
	refresh()

func switch_kind(i):
	category=i
	if i==1 and chosen.size()>1: chosen=chosen.slice(0,1)
	refresh()

func toggle_page(ids,full):
	for i in ids:
		if full: chosen.erase(i)
		elif not i in chosen and chosen.size()<Bundle.MAX_MII: chosen.append(i)
	refresh()

func toggle(i):
	if category==1: chosen=[i]
	elif i in chosen: chosen.erase(i)
	elif chosen.size()>=Bundle.MAX_MII: return ui.toast("30 Mii maximum par envoi")
	else: chosen.append(i)
	refresh()

func page_by(dir):
	offset+=dir*PICK_SIZE
	refresh()

func grid(items,y,end,interactive):
	var dx=(w-24)/3
	var dy=(end-y)/3
	for i in mini(PICK_SIZE,items.size()-offset):
		var id=offset+i
		var d=items[id]
		var x=16+(i%3)*dx
		var top=y+int(i/3)*dy
		var b=ui.glass(p,x,top,dx-8,dy-7,toggle.bind(id),14) if interactive else ui.panel(p,x,top,dx-8,dy-7,ui.card,14,0,1)
		var portrait=ui.place(b,Control.new(),4,3,dx-16,dy-38)
		portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.thumbnail(portrait,d,dx-16,dy-38,category==0,-1,category==1)
		ui.label(b,d.name,4,dy-37,dx-16,26,15,ui.ink)
		if interactive:
			b.accessibility_name=d.name
			if id in chosen:
				ui.highlight(b)
				ui.panel(b,7,6,24,24,ui.accent,12)
				ui.label(b,"✓",7,5,24,24,17,ui.WHITE)
	if items.size()>PICK_SIZE:
		button("‹",end+4,page_by.bind(-1),false,16,60).disabled=offset==0
		title("%d / %d"%[1+int(offset/PICK_SIZE),ceili(items.size()/float(PICK_SIZE))],end+4,17,84,w-168)
		button("›",end+4,page_by.bind(1),false,w-76,60).disabled=offset+PICK_SIZE>=items.size()

func encode():
	var content=[]
	match category:
		0:
			for i in chosen: content.append(roster[i])
		1: content.append(Data.Outfit.snapshot(roster[chosen[0]]))
		2: content.append(project(clip_index))
	return Bundle.encode(KINDS[category],content)

func start(invitation=""):
	stop()
	if not ui.native:
		state="result"
		ui.soundtrack.sfx.event("failure")
		outcome="Ouvre Mii Plaza sur Android pour échanger."
		return ui.go(ROUTE)
	outgoing="" if receiver else encode()
	if not receiver and not outgoing: return ui.toast("Sélection non valide")
	state="starting" if receiver else ("link" if invitation else "browse")
	peers.clear()
	peer_page=0
	qr_only=false
	ticket=""
	stored=""
	live=true
	session+=1
	until=Time.get_ticks_msec()+120000
	ui.go(ROUTE)
	ui.native.localstart(session,outgoing,invitation)

func countdown(y):
	timer_label=title("",y,15)
	update_clock()

func update_clock():
	if not is_instance_valid(timer_label): return
	var left=maxi(0,ceili((until-Time.get_ticks_msec())/1000.0))
	timer_label.text="Temps restant   ·   %d min %02d s"%[int(left/60),left%60]

func listening():
	title("Ton téléphone",95,18)
	ui.label(p,ticket.get_slice(":",3),14,143,w-28,54,34,ui.tab_tint)
	title("Ton ami choisit ce nom sur son écran.",204,16)
	var side=minf(310,minf(w-70,h-451))
	var x=(w-side)/2
	var y=269+(h-451-side)*.5
	var img=Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(ui.native.makeqr(ticket)))==OK:
		ui.panel(p,x-9,y-9,side+18,side+18,ui.WHITE,14)
		ui.draw_qr(p,img,x,y,side,side)
	title("Détection indisponible · Utilise ce QR" if qr_only else "Ton ami peut aussi scanner ce QR.",h-167,16)
	countdown(h-130)
	button("Arrêter la réception",h-74,back)

func devices():
	title("Téléphones à proximité",92,24)
	title("Connectez-vous au même réseau Wi-Fi.",145,16)
	title("Sur l’autre téléphone, ouvre Partage → Recevoir",177,15)
	title("puis « Recevoir en Wi-Fi local ».",203,15)
	if not peers:
		ui.symbol(p,"wifi",w/2-45,h*.48-45,90,ui.tab_tint)
		title("Utilise le QR de connexion" if qr_only else "Recherche en cours…",h*.48+62,20)
	else:
		var step=minf(80,(h-515)/4)
		for i in mini(4,peers.size()-peer_page):
			var name=peers[peer_page+i]
			ui.action_row("wifi",name,258+step*i,step-7,connect_to.bind(name))
		if peers.size()>4:
			button("‹",h-243,turn_peers.bind(-4),false,16,60).disabled=peer_page==0
			title("%d / %d"%[1+int(peer_page/4),ceili(peers.size()/4.0)],h-243)
			button("›",h-243,turn_peers.bind(4),false,w-76,60).disabled=peer_page+4>=peers.size()
	countdown(h-186)
	button("Scanner le QR de connexion",h-134,scan,peers.is_empty(),16,w-32,52)
	button("Modifier ma sélection",h-68,back)

func turn_peers(step):
	peer_page+=step
	refresh()

func connect_to(name):
	if state!="browse" or not name in peers: return
	state="link"
	refresh()
	ui.native.localchoose(name)

func scan():
	stop()
	state="scan"
	refresh()
	ui.pick("nearby")

func compare():
	ui.symbol(p,"wifi",w/2-41,h*.21-41,82,ui.tab_tint)
	title("Vérifiez les deux écrans",h*.33,23)
	ui.panel(p,24,h*.415,w-48,102,ui.card,20,0,1)
	ui.label(p,digits.left(3)+"  "+digits.right(3),24,h*.415,w-48,102,50,ui.tab_tint)
	title("Confirme uniquement si les codes sont identiques.",h*.415+112,15)
	countdown(h-216)
	if state=="pair": button("Les codes correspondent",h-157,approve,true,16,w-32,55)
	else: title("En attente de ton ami…",h-155,19)
	button("Refuser",h-82,decline)

func approve():
	if state!="pair": return
	state="waiting"
	ui.native.localreply("approve")
	refresh()

func decline():
	if state not in ["pair","waiting","preview"]: return
	var reply="refused" if state=="preview" else "deny"
	if state=="waiting": return back()
	state="confirming"
	ui.native.localreply(reply)
	refresh()

func review():
	var items=incoming.items
	var kind=incoming.kind
	title({"mii":"Mii reçus" if items.size()>1 else "Mii reçu","look":"Tenue reçue","clip":"Animation reçue"}[kind],88,24)
	if kind=="mii" and items.size()>1:
		var count=Bundle.unseen(ui.db,incoming).size()
		var details="Aucun nouveau Mii" if not count else ("%d nouveau"%count+("x Mii" if count>1 else " Mii"))
		var skipped=items.size()-count
		if skipped: details+="   ·   %d doublon"%skipped+("s ignorés" if skipped>1 else " ignoré")
		title(details,137,15)
		grid(items,191,h-248,false)
	else:
		var d=person.duplicate(true)
		if kind=="look": d.merge(items[0],true)
		if kind=="mii": d=items[0]
		actor=preview(d,156,h-494)
		if kind=="clip":
			clock=0.0
			playing=ui.db.settings.motion
			Track.apply(actor,items[0].frames[0].v)
			button("Pause" if playing else "Lire",h-326,play_clip,false,w-112,88)
		title(items[0].name if kind!="look" else "Aperçu sur "+person.name,h-271,21)
		title({"mii":"Bibliothèque","look":"Mes tenues","clip":"Animations reçues"}[kind],h-232,15)
	countdown(h-189)
	button("Enregistrer",h-135,accept,true,16,w-32,54)
	button("Refuser",h-67,decline)

func play_clip():
	playing=not playing
	if clock>=1.: clock=0.0
	refresh_clip_button()

func refresh_clip_button():
	for b in p.find_children("*","Button",true,false):
		if b.text in ["Lire","Pause"]: b.text="Pause" if playing else "Lire"

func tick(dt):
	if live: update_clock()
	if state=="preview" and playing and is_instance_valid(actor):
		var clip=incoming.items[0]
		clock+=dt/clip.duration
		if clock>=1:
			clock=fmod(clock,1.) if clip.loop else 1.
			if not clip.loop:
				playing=false
				refresh_clip_button()
		Track.apply(actor,Track.sample(clip,clock*Track.END))

func accept():
	if state!="preview": return
	var answer=Bundle.install(ui,incoming)
	if answer not in ["saved","duplicate"]: return ui.toast(answer)
	stored=answer
	state="confirming"
	ui.native.localreply(answer)
	refresh()

func receive(kind,value):
	if kind=="extra_scan_local" and state=="scan":
		if value.is_empty(): return start()
		if not value.begins_with("LOCAL1:"): return ui.toast("Ce QR ne correspond pas au Wi-Fi local")
		return start(value)
	if not kind.begins_with("extra_local_") or not live or not value.begins_with(str(session)+":"): return
	var data=value.substr(str(session).length()+1)
	var event=kind.trim_prefix("extra_local_")
	match event:
		"visible":
			ticket=data
			state="host"
		"qr_only": qr_only=true
		"found","gone":
			if state!="browse": return
			if event=="found" and not data in peers: peers.append(data)
			if event=="gone": peers.erase(data)
			if peer_page>=peers.size(): peer_page=maxi(0,peer_page-4)
		"pair":
			state="pair"
			digits=data
			until=Time.get_ticks_msec()+65000
		"moving": state="moving"
		"preview":
			incoming=Bundle.decode(data)
			state="preview"
			offset=0
			until=Time.get_ticks_msec()+90000
			if not incoming:
				decline()
				ui.toast("Contenu non valide")
				return
		"saved","duplicate","refused","lost","wifi","timeout":
			outcome=stored if stored else event
			ui.soundtrack.sfx.event("success" if outcome in ["saved","duplicate"] else ("cancel" if outcome=="refused" else "failure"))
			stop()
			state="result"
		_: return
	refresh()

func result():
	var ok=outcome in ["saved","duplicate"]
	var text={
		"saved":["Enregistré" if receiver else "Envoi confirmé","Le contenu est enregistré sur ce téléphone." if receiver else "Ton ami a enregistré le contenu."],
		"duplicate":["Déjà enregistré","Ce contenu est déjà présent sur le téléphone."],
		"refused":["Échange refusé","Aucun élément ajouté."],
		"wifi":["Wi-Fi indisponible","Vérifie que vous utilisez le même Wi-Fi privé."],
		"timeout":["Délai dépassé","Relancez la connexion sur les deux appareils."],
		"lost":["Échange interrompu","Vérifie le réseau et réessaie si nécessaire."],
		"paused":["Échange interrompu","Mii Plaza est passé à l’arrière-plan."]
	}.get(outcome,["Wi-Fi local",outcome])
	hero("receive" if receiver else "share",text[0],text[1])
	if receiver and ok:
		match incoming.kind:
			"mii": button("Bibliothèque",h-158,ui.filter_by.bind(0),true)
			"clip": button("Animations reçues",h-158,open_clips,true)
			"look": button("Dressing",h-158,ui.open_dressing,true)
	else: button("Nouvelle réception" if receiver else ("Nouvel envoi" if ok else "Réessayer"),h-158,start if receiver else select_again,true)
	button("Retour au partage",h-85,exit_page)

func open_clips():
	ui.go("QR animation")
	ui.modules["QR animation"].open_archive()

func stop():
	if live and ui.native: ui.native.localstop()
	live=false
	playing=false
	outgoing=""
	ticket=""
	digits=""

func suspend():
	if not live: return
	stop()
	outcome=stored if stored else "paused"
	state="result"
	refresh()

func leave():
	stop()
	incoming={}
	state="select"

func back():
	if receiver or state in ["select","result"]: exit_page()
	else: select_again()

func select_again():
	stop()
	state="select"
	refresh()

func exit_page():
	if receiver: ui.open_inbox()
	else: ui.go("Partage")
