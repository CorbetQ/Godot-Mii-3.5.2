extends Node
# Release checks are opt-in and device-local. The library never goes on the wire.
const API="https://api.github.com/repos/CorbetQ/Godot-Mii-3.5.2/releases/latest"
const REPO="https://github.com/CorbetQ/Godot-Mii-3.5.2"
const PREFS="user://updates.cfg"
const SCREEN="Mises à jour"
const LIMIT=256*1024*1024
var ui
var current=ProjectSettings.get_setting("application/config/version")
var state="idle"
var release={}
var detail=""
var progress=0
var prefs=ConfigFile.new()
var auto=false
var http=HTTPRequest.new()
var meter
var progress_text

static func parts(version):
	var numbers=version.split(".")
	if numbers.size()!=3: return []
	var result=[]
	for n in numbers:
		if n.length()>6 or not n.is_valid_int() or int(n)<0 or str(int(n))!=n: return []
		result.append(int(n))
	return result

static func newer(candidate,installed):
	var a=parts(candidate)
	var b=parts(installed)
	if a.is_empty() or b.is_empty(): return false
	for i in 3:
		if a[i]!=b[i]: return a[i]>b[i]
	return false

static func parse_release(data,installed):
	if not data is Dictionary or data.get("draft")!=false or data.get("prerelease")!=false: return {}
	var tag=data.get("tag_name")
	if not tag is String or not tag.begins_with("v"): return {}
	var version=tag.substr(1)
	if parts(version).is_empty() or parts(installed).is_empty(): return {}
	if not newer(version,installed): return {"state":"current","version":version}
	if not data.get("assets") is Array: return {}
	var filename="MiiPlaza-"+version+".apk"
	for item in data.assets:
		if not item is Dictionary or item.get("name")!=filename or item.get("state")!="uploaded": continue
		if item.get("browser_download_url")!=REPO+"/releases/download/"+tag+"/"+filename: continue
		var digest=item.get("digest")
		var bytes=item.get("size")
		if not digest is String or not digest.begins_with("sha256:"): continue
		var hex=digest.substr(7).to_lower()
		if hex.length()!=64 or not hex.is_valid_hex_number(false) or hex[0] in ["+","-"]: continue
		if typeof(bytes) not in [TYPE_INT,TYPE_FLOAT] or bytes<=0 or bytes>LIMIT or int(bytes)!=bytes: continue
		return {"state":"available","version":version,"size":int(bytes),"digest":hex}
	return {}

func setup(host):
	ui=host
	add_child(http)
	http.timeout=16
	http.body_size_limit=1024*1024
	http.max_redirects=0
	http.request_completed.connect(complete)
	prefs.load(PREFS)
	auto=prefs.get_value("check","daily",false)==true
	var now=int(Time.get_unix_time_from_system())
	var last=int(prefs.get_value("check","last",0))
	if auto and ui.native and (last>now or now-last>=86400): check_release.call_deferred()

func refresh():
	if ui.route==SCREEN: ui.go(SCREEN)
	elif ui.route=="Réglages" and ui.prefs.section=="": ui.go("Réglages")
	elif state in ["ready","available","failed"] and not release.is_empty():
		ui.toast("Mise à jour · Ouvre Réglages pour continuer")

func toggle():
	auto=not auto
	prefs.set_value("check","daily",auto)
	if prefs.save(PREFS)!=OK: ui.toast("Réglage non enregistré")
	if auto and state in ["idle","failed"]: check_release()
	else: refresh()

func check_release():
	if state in ["checking","downloading","canceling"]: return
	state="checking"
	detail=""
	release={}
	prefs.set_value("check","last",int(Time.get_unix_time_from_system()))
	prefs.save(PREFS)
	refresh()
	var headers=["Accept: application/vnd.github+json","User-Agent: MiiPlaza-Android"]
	if http.request(API,headers)!=OK: fail("Connexion à GitHub impossible.")

func fail(message):
	state="failed"
	detail=message
	refresh()

func complete(result,status,_headers,body):
	if state!="checking": return
	if result!=HTTPRequest.RESULT_SUCCESS or status!=200:
		fail("Limite GitHub atteinte. Réessaie plus tard." if status in [403,429] else "Vérifie ta connexion et réessaie.")
		return
	release=parse_release(JSON.parse_string(body.get_string_from_utf8()),current)
	if release.is_empty():
		fail("Version stable introuvable ou fichier incomplet.")
		return
	state=release.state
	refresh()

func action():
	match state:
		"available":
			if not ui.native: return open_release()
			progress=0
			state="downloading"
			refresh()
			ui.native.fetchupdate(release.version,release.digest,release.size)
		"downloading":
			state="canceling"
			refresh()
			ui.native.cancelupdate()
		"ready","permission":
			if ui.native: ui.native.installupdate()
		_: check_release()

func native_status(event,value):
	if event=="progress":
		if state!="downloading": return
		progress=clampi(int(value),0,100)
		if is_instance_valid(meter): meter.value=progress
		if is_instance_valid(progress_text): progress_text.text=str(progress)+" %"
		return
	if event=="failed":
		fail(value)
		return
	if event in ["ready","permission"]:
		state=event
		refresh()

func open_release():
	if OS.shell_open(REPO+"/releases/latest")!=OK: ui.toast("Navigateur indisponible")

func draw():
	var page=ui.page
	var w=ui.W
	var h=ui.H
	var y=78+clampf((h-766)*0.16,0,66)
	ui.symbol(page,"brand",w/2-41,y+4,82)
	ui.label(page,"Mii Plaza",15,y+90,w-30,44,28,ui.ink)
	ui.label(page,"Version installée · "+current,15,y+133,w-30,32,17,ui.ink,false)
	var title="Rechercher une mise à jour"
	var info="Seules les versions stables sont proposées."
	var button="Vérifier maintenant"
	match state:
		"checking":
			title="Recherche en cours…"
			info="Consultation des versions publiées sur GitHub."
			button="Vérification…"
		"available":
			title="Version "+release.version+" disponible"
			info="Android demandera confirmation avant l’installation."
			button="Télécharger · %.1f Mo"%(release.size/1000000.0)
		"downloading","canceling":
			title="Téléchargement de la "+release.version
			button="Annuler" if state=="downloading" else "Annulation…"
		"ready","permission":
			title="Version "+release.version+" vérifiée"
			info="Android va ouvrir le programme d’installation."
			if state=="permission": info="Après autorisation dans Android, touche Installer."
			button="Installer"
		"current":
			title="Mii Plaza est à jour"
			info="Dernière version publique · "+release.version
			button="Vérifier à nouveau"
		"failed":
			title="Mise à jour indisponible"
			info=detail
			button="Réessayer"
	y+=192
	ui.panel(page,16,y,w-32,195,ui.surface,18)
	ui.label(page,title,26,y+12,w-52,39,20,ui.ink)
	if state in ["downloading","canceling"]:
		meter=ProgressBar.new()
		meter.show_percentage=false
		meter.value=progress
		meter.add_theme_stylebox_override("fill",ui.style(ui.accent,7))
		meter.add_theme_stylebox_override("background",ui.style(ui.visuals.skin.line,7))
		ui.place(page,meter,35,y+67,w-139,14)
		progress_text=ui.label(page,str(progress)+" %",w-98,y+54,72,40,16,ui.ink)
	else:
		ui.label(page,info,24,y+48,w-48,42,15,ui.ink,false)
	ui.btn(page,button,30,y+103,w-60,54,action,ui.accent,ui.WHITE,17).disabled=state in ["checking","canceling"]
	ui.label(page,"Installation avec confirmation Android",24,y+160,w-48,28,13,ui.ink,false)
	y+=214
	ui.btn(page,"Vérification automatique · "+("Oui" if auto else "Non"),16,y,w-32,51,toggle,ui.card,ui.ink,16)
	ui.label(page,"Au démarrage, au maximum une fois par jour.",12,y+54,w-24,32,14,ui.ink,false)
	ui.label(page,"Aucun Mii ni fichier personnel envoyé à GitHub.",12,y+82,w-24,30,14,ui.ink,false)
	if ResourceLoader.exists(ui.soundtrack.BUILTIN):
		ui.label(page,"L’APK public remplace la musique intégrée par la mélodie Plaza.",10,y+118,w-20,31,14,ui.ink)
	ui.btn(page,"Versions sur GitHub",16,h-74,w*0.55-21,51,open_release,ui.card,ui.ink,15)
	ui.btn(page,"Sauvegarder",w*0.55+5,h-74,w*0.45-21,51,ui.backup,ui.card,ui.ink,15)
