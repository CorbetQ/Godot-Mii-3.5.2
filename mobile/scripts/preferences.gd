extends RefCounted

const Options=preload("res://scripts/options.gd")
const Store=preload("res://scripts/store.gd")
const NAMES=["Rouge","Violet","Vert","Rose","Orange","Bleu","Or"]
const TECH="Documentation technique"
var lab_from_tools=false
var inspector=preload("res://scripts/byte_inspector.gd").new()
var storage=preload("res://scripts/storage_benchmark.gd").new()
var bench=preload("res://scripts/benchmark.gd").new()
const PARENTS={"Styles graphiques":"Affichage","Explorateur":TECH,"Benchmark":"Performances",TECH:"Aide et infos","Guides illustrés":"Aide et infos","Performances":"Interface","Diagnostic":"Performances","Retirer le morceau":"Son et musique","Réinitialisation":"Aide et infos","Guide des outils":"Aide et infos"}
var handbook=preload("res://scripts/handbook.gd").new()
var section=""
var recovering=false
var guide_tab=0
var guide_term=""
var guide_page=0
var guide_holder
const TERMS={
	"Son et musique":"adaptative atelier dressing audio mp3 ogg effets volume jingle",
	"Affichage":"nes snes game boy gameboy n64 mii channel wii u 3ds retro shader ecran pixel flou",
	"Explorateur":"json code tableur fichier miiplaza donnees charinfo wii u 3ds switch 2 qr",
	"Accessibilité":"lecture contraste texte agrandi mouvement flou animations lisibilite",
	"Partage":"exporter pdf fiche grille recréer qr code wii u 3ds nintendo switch 2 console convertir fichier charinfo envoyer",
	"Recevoir":"importer scan image qr photo fichier tenue","Face2Mii":"selfie visage appareil photo galerie",
	"Ma Plaza":"place 3d zoom loupe village","Poses":"expression visage mains animation images cles",
	"Studio photo":"image galerie decor filtre png retardateur","Cinéma":"film mp4 video camera",
	"Arcade":"mini jeux guess the meme course echo musical bulles memoire pile",
	"Dressing":"habit vetement look motif","Collection":"boutique etoiles acheter tenue",
	"Bibliothèque":"corbeille restaurer collection groupes","Atelier":"modifier creer editer prenom coiffure",
	"Sauvegardes":"fichier restaurer exporter donnees json copie",
	"Stockage":"capacite espace libre limite memoire combien mii marge reserve corbeille","QR d’animation":"animer envoyer code",
	"PlazaPass":"amis partager reseau local wifi","Console2Mii":"photo ecran wii switch"
}
var ui
var p
var w
var h
var extra
var muted
var tint
var soft
var opts

func open(target):
	if target in ["Explorateur","Benchmark"]: lab_from_tools=ui.route=="Outils"
	if target=="Explorateur": inspector.select(ui.selected)
	if target=="Benchmark": bench.reset()
	if target in ["Guides illustrés",TECH]: handbook.start(target==TECH)
	if target=="Guide des outils": reset_guide()
	section=target
	ui.go("Réglages")

func back():
	if section=="Stockage": return storage.back(self)
	if section=="Explorateur":
		if inspector.viewer: inspector.close_json()
		elif inspector.full: inspector.toggle_qr()
		elif lab_from_tools: ui.hub.back()
		else:
			section=TECH
			ui.go("Réglages")
		return
	if section=="Benchmark":
		if bench.running: bench.cancel()
		elif lab_from_tools: ui.hub.back()
		else: open("Performances")
		return
	if section in ["Guides illustrés",TECH] and handbook.back(): return
	if section=="Guide des outils" and guide_term: return clear_term()
	if ui.hub.trail and ui.hub.trail.back()=="Outils": return ui.hub.back()
	if section: open(PARENTS.get(section,""))
	else: ui.go("Accueil")

func prepare(app,previewing=false):
	ui=app
	opts=ui.db.settings
	muted=ui.ink if opts.contrast else ("bec7d5" if ui.dark else "566175")
	tint=ui.tab_tint
	soft=ui.muted_theme
	w=minf(ui.W-36,528)
	var available=ui.H-66-(76 if ui.W<=ui.H and not previewing else 0)
	h=clampf(available-32,592,812)
	extra=h-592
	if available<h:
		# Landscape while the Android window rotates, or split-screen mode.
		var scroller=ui.place(ui.page,ScrollContainer.new(),(ui.W-w)/2-8,66,w+16,available)
		scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		var wrap=Control.new()
		wrap.custom_minimum_size=Vector2(w+8,h+32)
		scroller.add_child(wrap)
		p=ui.place(wrap,Control.new(),8,16,w,h)
	else:
		p=ui.place(ui.page,Control.new(),(ui.W-w)/2,66+(available-h)/2,w,h)

func draw(app):
	prepare(app)
	match section:
		"Son et musique": audio()
		"Interface": ui.experience.show()
		"Explorateur": inspector.draw(self)
		"Benchmark": bench.draw(self)
		"Stockage": storage.draw(self)
		"Performances": ui.experience.render_settings()
		"Diagnostic": ui.experience.diagnostics()
		"Affichage": display()
		"Styles graphiques": ui.visuals.settings(self)
		"Accessibilité": access()
		"Place et photos": plaza()
		"Sauvegardes": backups()
		"Aide et infos": about()
		"Guides illustrés",TECH: handbook.draw(self)
		"Guide des outils": guide()
		"Retirer le morceau","Réinitialisation": confirm()
		_: hub()

func line(text,y,fs=16,sub=false,x=0,width=-1,align=0):
	return ui.label(p,text,x,y,width if width>0 else w-x,28,fs,muted if sub else ui.ink,not sub,align)

func box(y,height):
	return ui.panel(p,0,y,w,height,ui.card,19,3,1)

func action(text,y,callback,primary=false):
	return ui.btn(p,text,0,y,w,52,callback,ui.accent if primary else ui.card,ui.WHITE if primary else ui.ink,17,15)

func badge(parent,id,x,y,size=42):
	ui.panel(parent,x,y,size,size,soft,roundi(size/2))
	ui.symbol(parent,id,x+size*0.2,y+size*0.2,size*0.6,tint)

func entry(y,height,id,title,detail,callback):
	var b=ui.btn(p,"",1,y,w-2,height,callback,"00000000")
	badge(b,id,14,(height-42)/2)
	ui.label(b,title,70,height/2-26,w-116,28,18,ui.ink,true,0)
	ui.label(b,detail,70,height/2,w-116,25,14,muted,false,0)
	ui.label(b,"›",w-43,0,30,height,30,muted)
	b.accessibility_name=title+", "+detail
	return b

func group(y,height,rows):
	box(y,height)
	var step=height/rows.size()
	for i in rows.size():
		var item=rows[i]
		var at=y+i*step
		if i: ui.panel(p,71,at,w-91,1,ui.visuals.skin.line,0)
		entry(at,step,item[0],item[1],item[2],item[3])

func quick(x,y,height,id,title,key):
	var width=(w-12)/2
	var b=ui.btn(p,"",x,y,width,height,ui.setting.bind(key),ui.card,ui.ink,16,18)
	ui.symbol(b,id,16,15,30,tint if opts[key] else muted)
	ui.switch_icon(b,width-62,17,opts[key])
	ui.label(b,title,16,height-41,width-28,30,17,ui.ink,true,0)
	b.accessibility_name=title+(", activé" if opts[key] else ", désactivé")

func toggle(y,height,title,description,key,enabled=true):
	var b=ui.btn(p,"",0,y,w,height,ui.setting.bind(key),ui.card,ui.ink,16,16)
	ui.label(b,title,17,height/2-28,w-101,30,17,ui.ink,true,0)
	ui.label(b,description,17,height/2-1,w-96,26,14,muted,false,0)
	ui.switch_icon(b,w-64,height/2-13,enabled and opts[key])
	b.accessibility_name=title+(", activé" if enabled and opts[key] else ", désactivé")+", "+description
	b.disabled=not enabled
	if not enabled: b.modulate.a=0.72

func choice(y,labels,key,values):
	var span=(w+8)/labels.size()
	for i in labels.size():
		ui.tab(p,labels[i],i*span,y,span-8,49,ui.set_preference.bind(key,values[i]),opts[key]==values[i])

func hub():
	var hero=86+extra*0.14
	var tile=94+extra*0.12
	var gap=14+extra*0.07
	box(0,hero)
	ui.panel(p,15,(hero-54)/2,54,54,ui.RED,16)
	ui.symbol(p,"brand",24,(hero-36)/2,36,ui.WHITE)
	line("Mii Plaza",hero/2-26,21,false,83,w-234)
	line("Version "+ui.updates.current,hero/2,15,true,83,w-234)
	var state=ui.updates.state
	var notice=state in ["ready","available","permission"]
	var tag={"checking":"Recherche…","available":"Disponible","downloading":"En cours…","ready":"Prête","permission":"À installer","current":"À jour","failed":"Mises à jour"}.get(state,"Mises à jour")
	var update=ui.btn(p,tag,w-144,(hero-46)/2,130,46,ui.go.bind("Mises à jour"),ui.accent if notice else soft,ui.WHITE if notice else tint,15,23)
	update.accessibility_name="Mises à jour, "+tag
	var y=hero+gap
	quick(0,y,tile,"moon","Thème nocturne","dark")
	quick((w+12)/2,y,tile,"body","Animations auto","motion")
	y+=tile+gap
	line("Préférences",y-6,19,false,3,155)
	ui.btn(p,"Interface et rendu  ›",w-182,y-13,182,41,open.bind("Interface"),soft,tint,15,20)
	y+=38+extra*0.04
	var music="Musique %d %%"%opts.music_level if opts.music else "Musique coupée"
	var fx="effets %d %%"%opts.sounds_level if opts.sounds else "effets coupés"
	group(y,h-y,[
		["music","Son et musique",music+" · "+fx,open.bind("Son et musique")],
		["reading","Accessibilité","Texte, contraste et mouvement",open.bind("Accessibilité")],
		["quality","Affichage","Qualité 3D · "+Options.QUALITY[opts.quality].to_lower()+"   ·   "+(ui.visuals.NAMES[opts.console] if opts.console else (NAMES[Options.COLORS.find(ui.accent)] if ui.accent in Options.COLORS else ui.experience.THEMES[opts.theme])),open.bind("Affichage")],
		["photo","Place et photos",("Ma Plaza" if opts.live else "Accueil")+" au démarrage · %d px"%opts.photo_size,open.bind("Place et photos")],
		["file","Sauvegardes","%d Mii · Stockage et sauvegardes"%ui.active().size(),open.bind("Sauvegardes")],
		["brand","Aide et infos","Guide, confidentialité et réinitialisation",open.bind("Aide et infos")]])

func access():
	var top=158+extra*0.35
	box(0,top)
	badge(p,"reading",19,(top-54)/2,54)
	line("Aperçu de lecture",top/2-48,20,false,90,w-106)
	line("Retrouve tes Mii préférés",top/2-14,16,true,90,w-106)
	line("dans la bibliothèque.",top/2+12,16,true,90,w-106)
	var y=top+22
	var step=(h-y+12)/4
	toggle(y,step-12,"Texte agrandi","Agrandit les textes selon la place","reading")
	toggle(y+step,step-12,"Contraste renforcé","Accentue le texte et les bordures","contrast")
	toggle(y+step*2,step-12,"Animations auto","Mouvements des Mii et des menus","motion")
	toggle(y+step*3,step-12,"Flou de mouvement","Pendant le zoom sur la place" if opts.motion else "Active les animations auto","blur",opts.motion)

func display():
	var height=180+extra*0.55
	box(0,height)
	line("Aperçu 3D",height/2-54,22,false,21,w/2)
	line(ui.current().name,height/2-21,17,true,21,w/2)
	ui.panel(p,20,height/2+19,137,35,ui.accent,18)
	var text=ui.legible_on(ui.accent)
	ui.label(p,"Mode "+Options.QUALITY[opts.quality].to_lower(),20,height/2+19,137,35,15,text)
	var size=height-22
	var view=ui.stage(p,w*0.49,4,w*0.5,height-8)
	view.lighting.glasshouse(opts.quality>0 and opts.occlusion)
	var actor=view.put(ui.current(),w*0.25,height-15,size,-0.16)
	view.fit_full_body(actor,11)
	if opts.motion: actor.animate()
	else: ui.freeze_preview(view.vp)
	ui.btn(p,"Styles graphiques   ·   "+ui.visuals.NAMES[opts.console]+"   ›",0,height+9,w,47,open.bind("Styles graphiques"),soft,tint,17,14)
	var y=height+62+extra*0.06
	line("Qualité de Studio Rouge" if opts.console else "Qualité 3D",y,19)
	choice(y+36,Options.QUALITY,"quality",[0,1,2])
	line(["Aplats de couleur, sans reflets ni grain.","Relief doux et reflets satinés.","Ombres, reflets et grain fin des matières."][opts.quality],y+90,15,true)
	y+=118+extra*0.09
	line("Boutons de Studio Rouge" if opts.console else "Couleur des boutons",y,19)
	var span=(w+7)/7
	for i in Options.COLORS.size():
		var color=Options.COLORS[i]
		var on=(opts.accent if opts.console else ui.accent)==color
		var locked=i==6 and ui.db.points<20
		var b=ui.btn(p,"✓" if on else ("★" if locked else ""),i*span,y+37,span-7,48,ui.set_accent.bind(i,color),color,ui.WHITE,21,15)
		b.material=null
		b.accessibility_name=NAMES[i]+(", sélectionné" if on else (", à débloquer" if locked else ""))
	line("Or débloqué" if ui.db.points>=20 else "Or · %d / 20 étoiles"%ui.db.points,y+90,15,true)
	toggle(h-78,78,"Flou de mouvement","Pendant le zoom sur la place" if opts.motion else "Active les animations auto pour l’utiliser","blur",opts.motion)

func plaza():
	var gap=extra*0.24
	line("Écran de démarrage",0,20)
	choice(40,["Accueil","Ma Plaza"],"live",[false,true])
	line("Ouvre la place en 3D dès le lancement." if opts.live else "Commence avec ton Mii et les raccourcis.",96,15,true)
	var y=145+gap
	line("Studio photo",y,20)
	toggle(y+41,83,"Retardateur","Déclenche la photo après 3 secondes","timer")
	y+=146+gap
	line("Taille des photos",y,18)
	choice(y+39,["1 080 × 1 080","2 160 × 2 160"],"photo_size",[1080,2160])
	line("Les photos en haute définition occupent plus de place.",y+96,15,true)
	line("Les réglages du Studio sont synchronisés ici.",y+128,15,true)
	group(h-138-gap,138+gap,[
		["brand","Ma Plaza","Explorer la place en 3D",ui.go.bind("Ma Plaza")],
		["photo","Studio photo","Préparer une scène",ui.go.bind("Studio photo")]])

func audio():
	var height=116+extra*0.16
	volume(0,height,"Musique","music","music")
	var y=height+14+extra*0.1
	volume(y,height,"Effets sonores","sounds","sound")
	y+=height+12+extra*0.08
	var row=72+extra*0.12
	toggle(y,row,"Musique adaptative","Atelier et dressing","editor_music")
	var top=y+row+12+extra*0.08
	box(top,h-top)
	badge(p,"music",16,top+12,44)
	line(ui.soundtrack.title,top+9,18,false,80,w-98)
	line("Morceau importé" if ui.soundtrack.custom else "Musique par défaut",top+35,15,true,80,w-98)
	line("MP3 ou Ogg Vorbis · 32 Mio maximum",h-168,15,true,0,w,1)
	ui.btn(p,"Importer une musique",15,h-126,w-30,50,ui.pick.bind("music"),ui.accent,ui.WHITE)
	var reset=ui.btn(p,"Revenir à la musique par défaut",15,h-64,w-30,48,open.bind("Retirer le morceau"),ui.surface,ui.ink,15)
	reset.disabled=not ui.soundtrack.custom

func volume(y,height,title,key,id):
	box(y,height)
	var header=ui.btn(p,"",1,y,w-2,64,ui.setting.bind(key),"00000000")
	ui.symbol(header,id,17,18,28,tint)
	ui.label(header,title,59,0,w-150,64,18,ui.ink,true,0)
	var bar=ui.place(p,HSlider.new(),18,y+height-59,w-107,46)
	ui.style_slider(bar)
	bar.value=opts[key+"_level"]
	bar.accessibility_name="Volume · "+title
	bar.step=1
	var value=line("",y+height-50,17,false,w-85,67,2)
	var mark=Control.new()
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	header.add_child(mark)
	var refresh=func():
		for n in mark.get_children(): n.queue_free()
		ui.switch_icon(mark,w-66,19,opts[key])
		value.text=("%d %%"%bar.value) if opts[key] else "Coupé"
		header.accessibility_name=title+", "+value.text
	refresh.call()
	bar.drag_started.connect(func(): bar.set_meta("moving",true))
	bar.value_changed.connect(func(level):
		opts[key+"_level"]=int(level)
		opts[key]=level>0
		ui.apply_preferences()
		refresh.call()
		if not bar.get_meta("moving",false): ui.save())
	bar.drag_ended.connect(func(changed):
		bar.set_meta("moving",false)
		if not changed: return
		ui.save()
		if key=="sounds": ui.tone(740))

func counts(data):
	var active=data.people.filter(func(d): return not d.trash).size()
	var animations=data.get("sequences",[]).filter(func(slot): return not slot.is_empty()).size()
	var films=data.get("films",[]).filter(func(slot): return not slot.is_empty()).size()
	return [active,data.people.size()-active,data.looks.size(),animations,films,int(data.points)]

const STATS=["Mii","Corbeille","Tenues","Animations","Films","Étoiles"]
func backups():
	var height=196+extra*0.38
	line("Sur cet appareil",0,19,false,0,w-156)
	ui.btn(p,"Stockage   ›",w-143,-8,143,42,storage.open.bind(self),soft,tint,16,16)
	box(41,height)
	var values=counts(ui.db)
	var span=w/3
	var step=height/2
	for i in values.size():
		var x=(i%3)*span
		var y=41+(0 if i<3 else step)
		if i%3: ui.panel(p,x,y+step/4,1,step/2,ui.surface,0)
		ui.label(p,str(values[i]),x,y+step/2-34,span,39,26,tint)
		line(STATS[i],y+step/2+3,15,true,x,span,1)
	ui.panel(p,17,41+step,w-34,1,ui.surface,0)
	var top=height+61+extra*0.14
	line("Fichier de sauvegarde",top,19)
	line("Inclut aussi les brouillons, les liens entre Mii,",top+36,15,true)
	line("les records et les réglages. Les photos et la musique",top+58,15,true)
	line("restent sur cet appareil.",top+80,15,true)
	action("Exporter la sauvegarde",h-208,ui.backup,true)
	action("Restaurer un fichier",h-145,ui.pick.bind("backup"))
	var exists=FileAccess.file_exists(Store.RECOVERY)
	if exists:
		group(h-78,78,[["file","Avant la restauration","Revoir la bibliothèque précédente",recover]])
	else:
		line("Tu pourras vérifier le contenu du fichier",h-68,15,true,0,w,1)
		line("avant de remplacer tes données.",h-46,15,true,0,w,1)

func recover():
	var previous=Store.read_file(Store.RECOVERY)
	if not previous: return ui.toast("Copie locale indisponible")
	ui.pending=previous
	recovering=true
	ui.go("Importation")

func preview(app):
	prepare(app,true)
	line("Bibliothèque précédente" if recovering else "Vérifier la sauvegarde",0,23)
	line("Compare les données avant de les remplacer.",36,16,true)
	var height=h-312
	box(85,height)
	var current=counts(ui.db)
	var next=counts(ui.pending)
	var step=(height-58)/current.size()
	line("Contenu",99,16,false,18,w*0.4)
	line("Actuel",99,15,true,w*0.45,w*0.24,1)
	line("Copie" if recovering else "Fichier",99,16,false,w*0.7,w*0.27,1)
	for i in current.size():
		var y=138+i*step
		ui.panel(p,14,y,w-28,1,ui.surface,0)
		line(STATS[i],y+step/2-14,16,true,18,w*0.4)
		line(str(current[i]),y+step/2-14,16,false,w*0.45,w*0.24,1)
		ui.label(p,str(next[i]),w*0.7,y,w*0.27,step,17,tint)
	line("La bibliothèque, les projets et les réglages",h-211,16,true)
	line("seront remplacés. Tu pourras revenir en arrière",h-187,16,true)
	line("depuis Réglages › Sauvegardes.",h-163,16,true)
	action("Revenir à cette copie" if recovering else "Remplacer mes données",h-116,ui.restore_db,true)
	action("Annuler",h-52,ui.navigate_back)

func about():
	var height=103+extra*0.33
	box(0,height)
	ui.symbol(p,"brand",18,(height-60)/2,60,tint)
	line("Mii Plaza  "+ui.updates.current,height/2-43,21,false,94)
	line("CorbetQ · Timiimiimii · Godot",height/2-10,15,true,94)
	line("Sans affiliation à Nintendo",height/2+15,15,true,94)
	var y=height+14+extra*0.12
	group(y,198,[
		["reading","Guides illustrés","Pas à pas et manuels PDF",open.bind("Guides illustrés")],
		["quality",TECH,"Modèles 3D, données et QR",open.bind(TECH)],
		["gallery","Guide des outils","Retrouver une fonctionnalité",open.bind("Guide des outils")]])
	y+=211+extra*0.1
	line("Confidentialité",y,20)
	line("Face2Mii analyse les photos sur ce téléphone.",y+32,16,true)
	line("Les portraits sources ne sont pas conservés.",y+56,16,true)
	line("Ta bibliothèque reste locale. Le partage d’un",y+87,16,true)
	line("Mii ou d’une animation se fait à ta demande.",y+111,16,true)
	line("Les mises à jour utilisent GitHub. La recherche",y+142,16,true)
	line("quotidienne se règle dans « Mises à jour ».",y+166,16,true)
	action("Réinitialiser les préférences",h-52,open.bind("Réinitialisation"))

func reset_guide():
	guide_term=""
	guide_tab=0
	guide_page=0

func tools(app):
	prepare(app,true)
	guide()

func show_tab(i):
	if ui.route=="Réglages": section="Guide des outils"
	guide_tab=i
	clear_term()

func clear_term():
	guide_term=""
	guide_page=0
	ui.go(ui.route)

func guide():
	var field=ui.field(p,guide_term,"Chercher un outil, une action…",0,0,w,search_guide,48)
	field.accessibility_name="Rechercher un outil"
	field.clear_button_enabled=true
	guide_holder=ui.place(p,Control.new(),0,53,w,h-53)
	draw_results()

func search_guide(text):
	guide_term=text
	guide_page=0
	draw_results()

func shift_results(step):
	guide_page+=step
	draw_results()

static func fold(text):
	var result=text.to_lower()
	var letters="àâäçéèêëîïôöùûü’-"
	for i in letters.length(): result=result.replace(letters[i],"aaaceeeeiioouuu  "[i])
	return result

func results():
	var all=[]
	for i in 4: all.append_array(catalogue(i))
	all.append_array([
		["file","Explorateur","JSON, octets, CharInfo et QR",open.bind("Explorateur")],
		["quality","Benchmark","Rendu 3D et capacité de stockage",open.bind("Benchmark")],
		["file","Stockage","Places disponibles pour tes Mii",storage.open.bind(self)],
		["quality",TECH,"Fonctionnement, formats et données",open.bind(TECH)],
		["reading","Guides illustrés","Aide, tutoriels et manuel PDF",open.bind("Guides illustrés")],
		["quality","Performances","Rendu, fluidité et diagnostic",open.bind("Performances")],
		["settings","Interface","Thème, vibrations et rotation",open.bind("Interface")],
		["plus","Créer un Mii","Modèles, photo, import et fusion",ui.go.bind("Créer")],
		["star","Favoris","Voir les Mii marqués d’une étoile",ui.filter_by.bind(1)],
		["music","Son et musique","Volume et effets sonores",open.bind("Son et musique")],
		["reading","Accessibilité","Texte, contraste et mouvement",open.bind("Accessibilité")],
		["quality","Affichage","Styles graphiques, qualité 3D et couleur",open.bind("Affichage")],
		["photo","Place et photos","Démarrage, retardateur, résolution",open.bind("Place et photos")],
		["settings","Mises à jour","Version de l’application",ui.go.bind("Mises à jour")],
		["moon","Réglages","Thème nocturne et animations auto",open.bind("")]])
	var words=Array(fold(guide_term).split(" ",false))
	var found=[]
	for item in all:
		var tags=fold(item[1]+" "+item[2]+" "+TERMS.get(item[1],""))
		if words.all(func(word): return word in tags): found.append(item)
	return found

func draw_results():
	for n in guide_holder.get_children():
		guide_holder.remove_child(n)
		n.queue_free()
	var parent=p
	p=guide_holder
	var height=p.size.y
	if guide_term.strip_edges().is_empty():
		var span=(w+6)/ui.life.TABS.size()
		for i in ui.life.TABS.size():
			ui.tab(p,ui.life.TABS[i],i*span,0,span-6,43,show_tab.bind(i),i==guide_tab)
		group(55,height-55,catalogue(guide_tab))
	else:
		var found=results()
		var count=found.size()
		if not count:
			line("Aucun outil trouvé",94,22,false,0,w,1)
			line("Essaie « photo », « QR » ou « musique ».",138,16,true,0,w,1)
			action("Effacer la recherche",195,clear_term)
		else:
			var paged=count>6
			var visible=found.slice(guide_page*6,guide_page*6+6)
			line("%d résultat%s"%[count,"s" if count>1 else ""],1,17)
			group(40,minf(visible.size()*82.0,height-(97 if paged else 40)),visible)
			if paged:
				ui.btn(p,"‹",0,height-47,66,46,shift_results.bind(-1),ui.card,ui.ink,24).disabled=guide_page==0
				line("%d / %d"%[guide_page+1,ceili(count/6.0)],height-39,16,false,70,w-140,1)
				ui.btn(p,"›",w-66,height-47,66,46,shift_results.bind(1),ui.card,ui.ink,24).disabled=(guide_page+1)*6>=count
	p=parent

func catalogue(index):
	var rows=[]
	match index:
		0:
			rows=[
				["library","Bibliothèque","Retrouver ses Mii et ses favoris",ui.filter_by.bind(0)],
				["brand","Ma Plaza","Explorer la place en 3D",ui.go.bind("Ma Plaza")],
				["face","Voisins","Organiser une rencontre",ui.duo.browse.bind(ui,ui.route)]]
		1:
			rows=[
				["editor","Atelier","Retoucher le Mii ou le brouillon",ui.edit_featured],
				["closet","Dressing","Habiller son Mii",ui.open_dressing],
				["photo","Studio photo","Préparer une scène",ui.go.bind("Studio photo")]]
		2:
			rows=[
				["star","Défis","Remplir les objectifs du jour",ui.go.bind("Défis")],
				["body","Animations","Faire réagir le Mii",ui.performance.open.bind(ui,ui.current())]]
		3:
			rows=[
				["receive","Recevoir","Scanner un QR ou ouvrir un fichier",ui.open_inbox],
				["qr","QR d’animation","Partager un projet ou un brouillon",ui.go.bind("QR animation")],
				["file","Sauvegardes","Exporter ou restaurer la bibliothèque",open.bind("Sauvegardes")]]
	for item in ui.life.LINKS[index]:
		rows.append([item[0],item[1],item[2],ui.open_tool.bind(item[1])])
	return rows

func confirm():
	var reset=section=="Réinitialisation"
	var y=h/2-202
	box(y,404)
	badge(p,"settings" if reset else "music",w/2-35,y+26,70)
	line("Réinitialiser les préférences ?" if reset else "Retirer le morceau importé ?",y+119,21,false,0,w,1)
	var text=["Le son, l’affichage, la place et les photos","retrouveront leurs réglages d’origine.","Tes créations et ta musique seront conservées."] if reset else ["La musique par défaut sera rétablie.","Seule la copie dans Mii Plaza sera effacée.","Le fichier d’origine restera sur ton téléphone."]
	for i in text.size(): line(text[i],y+167+i*24,15,true,12,w-24,1)
	ui.btn(p,"Réinitialiser" if reset else "Retirer le morceau",18,y+267,w-36,50,reset_defaults if reset else ui.default_music,ui.RED,ui.WHITE)
	ui.btn(p,"Annuler",18,y+332,w-36,50,back,ui.surface,ui.ink)

func reset_defaults():
	section=""
	if ui.save_preferences(Options.DEFAULTS.duplicate(),"Réglages"):
		ui.toast("Préférences réinitialisées")
