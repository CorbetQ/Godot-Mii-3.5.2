extends RefCounted

const Budget=preload("res://scripts/storage_budget.gd")
const Store=preload("res://scripts/store.gd")
var origin=""
var reserve=2
var details=false
var result={}

func open(settings):
	reserve=Budget.margin()
	origin="Outils" if settings.ui.route=="Outils" else settings.section
	details=false
	result={}
	settings.open("Stockage")

func back(settings):
	if details: return toggle(settings)
	if origin=="Benchmark":
		settings.section=origin
		settings.ui.go("Réglages")
	elif origin=="Sauvegardes": settings.open(origin)
	elif origin=="Outils": settings.ui.hub.back()
	else: settings.open("Performances")

func toggle(settings):
	details=not details
	settings.ui.go("Réglages")

func refresh(settings,value):
	if value!=reserve and not Store.write_file(Budget.MARGIN,str(value)):
		return settings.ui.toast("Impossible de mémoriser la marge")
	reserve=value
	result={}
	settings.ui.go("Réglages")

static func number(n):
	var text=str(n)
	if n<1000: return text
	return number(n/1000)+" "+text.right(3)

static func amount(n):
	if n<0: return "Indisponible"
	if n==0: return "0 octet"
	var text=""
	if n>=Budget.GIB: text="%.2f Gio"%(n/float(Budget.GIB))
	elif n>=Budget.MIB: text="%.1f Mio"%(n/float(Budget.MIB))
	else: text="%.1f Kio"%(n/1024.0)
	return text.replace(".",",")

func draw(settings):
	if result:
		render(settings)
		return
	var root=settings.p
	var ui=settings.ui
	var status=settings.line("Mesure de la bibliothèque…",settings.h/2-26,19,false,0,settings.w,1)
	var progress=settings.line("Tes données restent intactes.",settings.h/2+8,15,true,0,settings.w,1)
	await ui.get_tree().process_frame
	if not is_instance_valid(root) or settings.p!=root or not root.is_inside_tree(): return
	var budget=Budget.new()
	budget.begin(ui.db)
	var roster=ui.db.people
	var start=Time.get_ticks_usec()
	for i in roster.size():
		budget.add(roster[i])
		if Time.get_ticks_usec()-start>3500:
			progress.text="%d / %d Mii"%[i+1,roster.size()]
			await ui.get_tree().process_frame
			if not is_instance_valid(root) or settings.p!=root or not root.is_inside_tree(): return
			start=Time.get_ticks_usec()
	result=budget.result(ui.native,reserve)
	status.queue_free()
	progress.queue_free()
	render(settings)

func render(settings):
	if details:
		method(settings)
		return
	var ui=settings.ui
	var w=settings.w
	var h=settings.h
	var extra=settings.extra
	var r=result
	var known=r.left>=0
	var hero=164+extra*0.25
	settings.box(0,hero)
	settings.line("Estimation sur disque" if r.reason=="disk_only" else "Capacité de la bibliothèque",12,16,true,0,w,1)
	var headline="Encore %s Mii"%number(r.left) if r.left>0 else ("0 Mii supplémentaire" if known else "Mesure indisponible")
	ui.label(settings.p,headline,12,38+extra*0.11,w-24,45,30,settings.tint)
	var total="Jusqu’à %s Mii au total"%number(r.total) if known else "Espace libre non communiqué"
	if known and r.total<r.count: total="%s Mii conservés"%number(r.count)
	settings.line(total,hero-82,17,false,0,w,1)
	var span=w-40
	var used=span*r.count/float(maxi(1,maxi(r.count,r.total))) if known else 0.0
	ui.panel(settings.p,20,hero-48,span,10,ui.surface,5)
	if r.total>0: ui.panel(settings.p,20,hero-48,span,10,settings.soft,5)
	if used>0: ui.panel(settings.p,20,hero-48,maxf(2,used),10,ui.accent,5)
	var active="%s actifs"%number(r.active) if r.active>1 else "%s actif"%number(r.active)
	settings.line("%s  ·  %s à la corbeille"%[active,number(r.trash)],hero-35,14,true,0,w,1)
	var y=hero+14+extra*0.08
	settings.line("À garder libre sur le téléphone",y,18)
	var step=(w+8)/Budget.RESERVES.size()
	for i in Budget.RESERVES.size():
		var v=Budget.RESERVES[i]
		ui.tab(settings.p,"%d Gio"%v,step*i,y+36,step-8,46,refresh.bind(settings,v),v==reserve)
	y+=99+extra*0.07
	var height=123+extra*0.34
	settings.box(y,height)
	var labels=["Espace disponible","Sauvegarde actuelle","Par nouveau Mii"]
	var values=[r.available,r.current,r.unit]
	for i in 3:
		var at=y+height*(i+0.5)/3-14
		settings.line(labels[i],at,16,true,16,w-167)
		settings.line(amount(values[i]),at,16,false,w-154,138,2)
		if i<2: ui.panel(settings.p,16,y+height*(i+1)/3,w-32,1,ui.surface,0)
	var why={
		"memory":["Capacité selon la mémoire vive","Une marge protège la lecture des sauvegardes."],
		"device":["Capacité selon le stockage","La marge choisie reste libre sur cet appareil."],
		"disk_only":["Estimation selon le stockage","Mémoire vive non communiquée par le système."],
		"unknown":["Mesure indisponible","Vérifie le stockage et relance la mesure."]}[r.reason]
	if known and r.left==0:
		why=["Aucune place disponible","Tes Mii restent accessibles et modifiables."]
	settings.line(why[0],h-192,17,false,0,w,1)
	settings.line(why[1],h-165,15,true,0,w,1)
	settings.line("Total arrondi à la centaine inférieure.",h-138,14,true,0,w,1)
	settings.action("Relancer la mesure",h-106,refresh.bind(settings,reserve),true)
	ui.btn(settings.p,"Détail du calcul   ›",0,h-46,w,46,toggle.bind(settings),ui.card,ui.ink,16,15)

func method(settings):
	var r=result
	var step=(settings.h-113)/4
	settings.line("Comment estimer les places ?",0,21)
	var rows=[
		["Bibliothèque · corbeille incluse","%s places mesurées, soit %s retenues."%[number(r.raw),number(r.total)] if r.total>=0 else "Capacité indisponible.","Les 500 Mii de l’île sont une limite d’affichage."],
		["Poids d’un Mii","La taille retenue couvre au moins 90 % des fiches." if r.count else "Bibliothèque vide, mesure des modèles de base.","Avec 25 %% de marge, on prévoit %s."%amount(r.unit)],
		["Sauvegarde et mémoire","Budget JSON selon la RAM · "+amount(r.memory) if r.memory>0 else "Mémoire vive inconnue · stockage seul","4 Mio de marge pour les autres projets."],
		["Marge sur le téléphone","%d Gio libres et quatre copies de la sauvegarde."%reserve,"Cache des portraits inclus à hauteur de 160 Mio." if r.cache else "Cache des portraits désactivé."]]
	for i in rows.size():
		var y=45+i*step
		settings.box(y,step-10)
		settings.line(rows[i][0],y+step/2-47,17,false,14,settings.w-28)
		settings.line(rows[i][1],y+step/2-16,15,true,14,settings.w-28)
		settings.line(rows[i][2],y+step/2+8,15,true,14,settings.w-28)
	settings.action("Retour au résultat",settings.h-52,toggle.bind(settings),true)
