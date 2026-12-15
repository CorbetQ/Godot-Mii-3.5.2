extends "res://scripts/plaza_module.gd"
const Social=preload("res://scripts/neighbors.gd")
const Flat=preload("res://scripts/flat.gd")
const PER_PAGE=5
const CHALLENGES=["Rendre visite à un voisin","Danser ou rire à deux","Préparer une photo à deux","Tourner un film à deux","Finir un duel Mii Party"]
const TASKS=[[1],[2,3],[4],[5],[6]]
var other=-1
var source="Ma Plaza"
var index=0
var term=""
var results
var current_action=1
var pair_actors=[]
var note
var gauge
var status
var animation
var link_page=false
var arrival
var companion_room

func open(app,id,origin):
	other=id
	source=origin
	current_action=1
	link_page=false
	app.go("Entre amis")

func browse(app,origin):
	app.current()
	if app.selected<0: return app.toast("Enregistre d’abord deux Mii dans la bibliothèque")
	source=origin
	index=0
	term=""
	link_page=false
	app.go("Voisins")

func draw(app):
	prepare(app)
	match ui.route:
		"Voisins": directory()
		"Entre amis": visit()
		"Souvenirs": timeline()
		"Défis": challenges()

func back():
	match ui.route:
		"Défis": ui.hub.back("Collection")
		"Souvenirs": ui.go("Entre amis" if from_visit else "Journal")
		"Entre amis":
			if link_page: ui.go("Voisins")
			else: ui.go(source,true)
		_: ui.go(source,true)

func clear_list():
	for n in results.get_children():
		results.remove_child(n)
		n.queue_free()

func directory():
	title("Avec "+person.name,82,22)
	var field=ui.field(p,term,"Chercher un voisin ou un groupe",16,136,w-32,search)
	field.clear_button_enabled=true
	results=ui.place(p,Control.new(),0,189,w,h-189)
	fill_list()

func search(t):
	term=t
	index=0
	fill_list()

func page_by(i):
	index+=i
	if ui.route=="Voisins": fill_list()
	else: refresh()

func paging(parent,y,count):
	index=clampi(index,0,maxi(0,(count-1)/PER_PAGE))
	var n=maxi(1,ceili(count/float(PER_PAGE)))
	ui.btn(parent,"‹",16,y,58,46,page_by.bind(-1),ui.card,ui.ink,24).disabled=index==0
	ui.label(parent,"Page %d / %d"%[index+1,n],80,y,w-160,46,16,ui.ink)
	ui.btn(parent,"›",w-74,y,58,46,page_by.bind(1),ui.card,ui.ink,24).disabled=index+1>=n

func fill_list():
	clear_list()
	var rows=[]
	var q=ui.prefs.fold(term.strip_edges())
	for id in Social.neighbors(ui.db,ui.selected):
		var d=ui.db.people[id]
		if q!="" and not q in ui.prefs.fold(d.name+" "+d.group+" "+d.nick): continue
		rows.append([id,ui.life.affinity_for(ui,ui.selected,id)])
	rows.sort_custom(func(a,b): return a[1]>b[1] if a[1]!=b[1] else a[0]<b[0])
	if rows.is_empty():
		ui.label(results,"Aucun résultat" if q else "Ajoute un autre Mii pour jouer à deux.",12,110,w-24,54,18,ui.ink)
		ui.btn(results,"Bibliothèque",40,182,w-80,48,ui.filter_by.bind(0),ui.accent,ui.WHITE)
		return
	paging(results,results.size.y-64,rows.size())
	var step=(results.size.y-74)/PER_PAGE
	for j in mini(PER_PAGE,rows.size()-index*PER_PAGE):
		var r=rows[index*PER_PAGE+j]
		var d=ui.db.people[r[0]]
		var b=ui.btn(results,"",16,j*step,w-32,step-9,select.bind(r[0]),ui.card,ui.ink,16,17)
		b.accessibility_name=d.name+" · "+str(r[1])+" %"
		var cy=b.size.y/2
		var face=ui.panel(b,9,cy-36,72,72,ui.surface,18)
		ui.thumbnail(face,d,72,72,true)
		ui.label(b,d.name,96,cy-31,b.size.x-185,33,19,ui.ink,true,0)
		var desc=d.group if d.group!="" else Social.rank_name(r[1])
		ui.label(b,desc+"  ·  N° "+str(r[0]+1),96,cy+3,b.size.x-172,25,14,ui.ink,false,0)
		ui.label(b,str(r[1])+" %  ›",b.size.x-89,cy-22,82,44,16,"ff93a7" if ui.dark else "bd142e")

func select(id):
	other=id
	current_action=1
	link_page=true
	ui.go("Entre amis")

func pick_another():
	index=0
	term=""
	ui.go("Voisins")

func visit():
	if not Social.pair(ui.db,ui.selected,other):
		title("Choisis un autre Mii",158,22)
		button("Voir mes voisins",224,pick_another,true)
		return
	var friend=ui.db.people[other]
	var fresh=Social.record(ui,ui.selected,other,1)
	if fresh: current_action=1
	var side=minf(w-32,h-473)
	var box=stage(83,side,side)
	pair_actors=[scene.put(person,118,350,236,0.28),scene.put(friend,302,350,236,-0.28)]
	var flat=Flat.new()
	flat.style=ui.life.room_style(person)
	flat.trophies=ui.life.badges(ui.db.points)
	scene.vp.add_child(flat)
	flat.build(scene,3,0)
	companion_room=flat
	var ribbon=ui.panel(box,11,11,box.size.x-22,38,"17253adf",18)
	note=ui.label(ribbon,"",6,0,ribbon.size.x-12,38,15,ui.WHITE)
	for i in 2:
		var chip=ui.panel(box,10+i*(box.size.x-14)*0.5,box.size.y-43,(box.size.x-26)*0.5,33,"ffffffef",16)
		ui.label(chip,[person,friend][i].name,5,0,chip.size.x-10,33,15,ui.INK)
	var y=91+side
	status=title("",y,19,16,w-171)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	button("Autre voisin",y,pick_another,false,w-147,131,43)
	var rail=ui.panel(p,16,y+57,w-32,11,ui.surface,6)
	gauge=ui.panel(rail,0,0,0,11,"fa506a",6)
	update_gauge(false)
	play(current_action,fresh)
	if fresh and ui.db.settings.motion:
		var guest_motion=pair_actors[1].motion
		guest_motion.play(10)
		guest_motion.paused=true
		walk_in(0.0)
		arrival=box.create_tween()
		arrival.tween_method(walk_in,0.0,1.0,0.93)
		arrival.tween_callback(guest_motion.play.bind(Social.CLIPS[1][1]))
	var base=h-260
	title("À la maison",base-48,17)
	row(["Visite","Danse","Fou rire"],base,interact)
	title("Une activité ensemble",base+60,17)
	row(["Studio photo","Cinéma","Mii Party"],base+108,outside)
	button("Voir nos souvenirs",h-76,memories,true)

func walk_in(t):
	var progress=1.0-pow(1.0-t,1.35)
	companion_room.position_actor(1,lerpf(493,302,progress),350+5*sin(PI*t))
	pair_actors[1].rotation.y=lerpf(-1.54,-0.28,smoothstep(0.54,1.0,t))
	pair_actors[1].motion.seek(0.125+0.625*progress)

func leave():
	if arrival and arrival.is_valid(): arrival.kill()
	if animation and animation.is_valid(): animation.kill()
	pair_actors.clear()
	companion_room=null

func update_gauge(animate):
	var value=ui.life.affinity_for(ui,ui.selected,other)
	status.text=Social.rank_name(value)+"   ·   "+str(value)+" %"
	var width=maxf(1.0,(w-32)*value/100.0)
	if animate and ui.db.settings.motion:
		if animation and animation.is_valid(): animation.kill()
		animation=gauge.create_tween()
		animation.tween_property(gauge,"size:x",width,0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else: gauge.size.x=width

func play(kind,fresh):
	note.text=["","Bienvenue chez "+person.name+" !","En piste !","Ha ha ha !"][kind]
	if fresh: note.text+="   ♥"
	for i in 2:
		var motion=pair_actors[i].animate()
		motion.play(Social.CLIPS[kind][i])
		if not ui.db.settings.motion:
			motion.seek(0.42)
			motion.paused=true
	if fresh: ui.celebrate(scene.get_parent(),scene.get_parent().size*Vector2(0.50,0.57),scene.get_parent().size.y*0.35,true)

func interact(i):
	if arrival and arrival.is_valid():
		arrival.kill()
		walk_in(1.0)
	current_action=i+1
	var fresh=Social.record(ui,ui.selected,other,current_action)
	play(current_action,fresh)
	update_gauge(true)

func outside(i):
	match i:
		0:
			ui.cast.clear()
			for k in 2:
				ui.add_actor([person,ui.db.people[other]][k])
				ui.cast[k].clip=Social.CLIPS[current_action][k]
				ui.cast[k].phase=0.42
			ui.arrange()
			ui.scene_id=1
			ui.photo_tab=0
			Social.record(ui,ui.selected,other,4)
			ui.go("Studio photo")
		1:
			ui.modules["Cinéma"].guest=other
			ui.go("Cinéma")
		2:
			var game=ui.modules["Mii Party"]
			game.team=[ui.selected,other]
			game.players=2
			ui.go("Mii Party")

var together=false
var from_visit=false

func memories(app=null):
	if app: ui=app
	index=0
	from_visit=ui.route=="Entre amis"
	together=from_visit
	ui.go("Souvenirs")

func timeline():
	var events=[]
	for event in ui.db.get("moments",[]):
		var a=event[1]
		var b=event[2]
		if not Social.pair(ui.db,a,b): continue
		if together and (ui.selected not in [a,b] or (from_visit and other not in [a,b])): continue
		events.append(event)
	row(["Toute la place","Ce duo" if from_visit else person.name],80,filter_log,int(together))
	p.get_child(-1).disabled=ui.selected<0
	if not events:
		title("Ton premier souvenir t’attend",212,22)
		title("Salue un voisin sur la place ou invite-le.",265,16)
		button("Aller sur la place",336,ui.go.bind("Ma Plaza"),true)
		return
	paging(p,h-64,events.size())
	var step=(h-224)/PER_PAGE
	for j in mini(PER_PAGE,events.size()-index*PER_PAGE):
		var event=events[j+index*PER_PAGE]
		var a=ui.db.people[event[1]]
		var b=ui.db.people[event[2]]
		var item=button("",149+j*step,revisit.bind(event),false,16,w-32,step-10)
		var cy=item.size.y/2
		var icon=ui.panel(item,10,cy-30,60,60,ui.surface,16)
		ui.symbol(icon,["brand","home","music","face","photo","gallery","arcade"][event[0]],12,12,36)
		var stamp="Aujourd’hui" if event[3]==day else "%02d/%02d/%04d"%[event[3]%100,event[3]/100%100,event[3]/10000]
		ui.label(item,stamp+"   ·   "+Social.ACTIONS[event[0]],84,cy-31,w-147,28,14,"ff93a7" if ui.dark else "bd142e",true,0)
		ui.label(item,a.name+" et "+b.name,84,cy-2,w-147,32,17,ui.ink,true,0)
		ui.label(item,"›",w-65,cy-20,28,40,25,ui.ink)

func filter_log(i):
	together=i==1
	index=0
	refresh()

func revisit(event):
	ui.selected=event[1]
	open(ui,event[2],"Journal")

func completed(i):
	for k in TASKS[i]:
		if ui.db.scores.get("activity%d"%k)==day: return true
	return false

func challenges():
	title("Défis entre amis",84,23)
	title("Jusqu’à 5 étoiles par jour",125,16)
	var step=(h-264)/5
	for i in TASKS.size():
		var used=ui.db.scores.get("prize%d"%i)==day
		var ready=completed(i)
		var box=ui.panel(p,16,185+i*step,w-32,step-9,ui.card,17,2,1)
		var cy=box.size.y/2
		ui.label(box,CHALLENGES[i],16,cy-28,box.size.x-139,32,16,ui.ink,true,0)
		ui.label(box,"Accompli" if ready else "À faire",16,cy+3,box.size.x-151,24,14,ui.ink,false,0)
		ui.btn(box,"Reçu" if used else ("+ 1 ★" if ready else "Choisir"),box.size.x-111,cy-22,98,44,claim.bind(i),ui.accent if ready else ui.surface,ui.WHITE if ready else ui.ink,15).disabled=used
	button("Voir la boutique",h-67,back,true)

func claim(i):
	if not completed(i): return browse(ui,"Défis")
	var key="prize%d"%i
	if ui.db.scores.get(key)==day: return
	ui.db.scores[key]=day
	ui.db.points=mini(1000000000,ui.db.points+1)
	ui.save()
	refresh()
	ui.celebrate(p,Vector2(w/2,165+(i+0.5)*(h-264)/5),84)
