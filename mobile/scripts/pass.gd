extends "res://scripts/plaza_module.gd"
var invitation=""
var incoming={}
var state="home"
var include_levels=false
var scanning=false
var code=""

func draw(app):
	prepare(app)
	match state:
		"home":
			picker(80)
			preview(person,143,h-556)
			title("Échange sur le même Wi-Fi",h-401,21)
			title("Carte du Mii, tenue et total d’étoiles",h-353)
			title("Sans anniversaire, surnom ni identifiant",h-316,14)
			button("Joindre mes mèmes   ·   "+("Oui" if include_levels else "Non"),h-251,toggle)
			button("Inviter un ami",h-180,start.bind(""),true)
			button("Scanner son invitation",h-119,scan)
			title("Montre le QR uniquement à ton ami.",h-62,14)
		"pair":
			preview(person,120,h-482)
			title("Envoyer cette carte et recevoir la sienne ?",h-303,18)
			button("Confirmer l’échange",h-191,start.bind(code),true)
			button("Annuler",h-115,cancel)
		"active":
			if invitation:
				var img=Image.new()
				if img.load_png_from_buffer(Marshalls.base64_to_raw(ui.native.makeqr(invitation)))==OK:
					ui.draw_qr(p,img,16,115,w-32,w-32)
				title("QR à usage unique   ·   90 secondes",h-220,18)
			else: title("Connexion en cours…",h/2,18)
			button("Annuler",h-105,cancel)
		"incoming":
			preview(incoming.avatar,108,h-439)
			title(incoming.avatar.name+"    ·    "+str(incoming.points)+" ★",h-310,23)
			title("%d mèmes joints"%incoming.levels.size(),h-252)
			button("Ajouter à ma bibliothèque",h-174,accept,true)
			button("Refuser",h-100,cancel)

func toggle():
	include_levels=not include_levels
	refresh()

func scan():
	if not ui.native: return ui.toast("Lecture sur Android")
	scanning=true
	ui.pick("camera")

func payload():
	var avatar=Store.valid_avatar(person)
	avatar.raw=""
	avatar.nick=""
	avatar.birthday=""
	avatar.outfit=Data.Outfit.portable(avatar.outfit)
	return JSON.stringify({"avatar":avatar,"points":ui.db.points,"levels":ui.db.get("levels",[]) if include_levels else []})

func start(ticket):
	if not ui.native: return ui.toast("PlazaPass nécessite Android")
	scanning=false
	ui.native.plazapass(ticket,payload())
	state="active"
	refresh()

func receive(kind,value):
	if kind=="extra_pair" and state=="home" and scanning:
		code=value
		state="pair"
		refresh()
		return
	if state!="active": return
	match kind:
		"extra_invite":
			invitation=value
			refresh()
		"extra_offline":
			cancel()
			ui.toast("Vérifiez votre Wi-Fi et recréez l’invitation")
		"extra_card":
			var j=JSON.parse_string(value)
			if not j is Dictionary or not Store.valid_avatar(j.get("avatar")) or typeof(j.get("points")) not in [TYPE_INT,TYPE_FLOAT]:
				cancel()
				return ui.toast("Carte non valide")
			incoming={"avatar":Store.valid_avatar(j.avatar),"levels":ui.modules["Mèmes"].validate(j.get("levels")),"points":clampi(int(j.points),0,1000000000)}
			state="incoming"
			refresh()

func accept():
	var d=incoming.avatar
	if d.birthday!="": d.birthday=""
	d.raw=""
	if ui.db.people.size()>=ui.Store.LIMIT: return ui.toast("Bibliothèque pleine")
	if not ui.db.has("levels"): ui.db.levels=[]
	if ui.db.levels.size()+incoming.levels.size()>30: return ui.toast("Pas assez de place pour les mèmes")
	var before=ui.db.levels.size()
	ui.db.levels.append_array(incoming.levels)
	ui.a=d.duplicate(true)
	ui.edit_id=-1
	ui.commit_avatar(true)
	if ui.edit_id<0: ui.db.levels.resize(before)

func cancel():
	leave()
	refresh()

func back():
	if state=="home": ui.hub.back("Ma Plaza")
	else: cancel()

func leave():
	if ui.native and state=="active": ui.native.stoppass()
	scanning=false
	state="home"
	invitation=""
	code=""
	incoming={}
