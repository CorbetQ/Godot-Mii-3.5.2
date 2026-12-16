extends "res://scripts/plaza_module.gd"
const Social=preload("res://scripts/neighbors.gd")
const TABS=["Vie","Création","Jeux","Échanges"]
const LINKS=[
	[["home","Maison","Décorer chez soi"],["brand","Caractère","Liens et habitudes"],["file","Journal","Édition du jour"],["star","Collection","Défis et boutique"]],
	[["editor","Fusion","Mélanger deux Mii"],["body","Poses","Gestes et expressions"],["photo","Cinéma","Tourner un film"],["closet","Couture","Créer une tenue"]],
	[["arcade","Mii Party","5 jeux en duel"],["face","Qui est-ce ?","Trouver le Mii"],["gallery","Mèmes","Créer et jouer"],["star","Arcade","Les classiques"]],
	[["share","PlazaPass","Wi-Fi local"],["handheld","Console2Mii","Analyser un écran"],["scan","Face2Mii","Portraits et variantes"],["qr","Partage","Fichiers et QR"]]]
const ITEMS=["Crépuscule","Citrus","Jardin","Flocons","Confettis","Bord de mer","Citrouille"]
const STYLES=[[8,0,9,"623785","ffc044"],[6,1,1,"fd7628","ffea7d"],[5,5,3,"56b182","ffeced"],[10,6,2,"7fb8fc","eff7ff"],[7,4,0,"f06a91","fff6bf"],[1,3,7,"168dbc","f4f9ff"],[6,2,8,"f07b2a","46334a"]]
const TRAITS=["Énergie","Sociabilité","Malice"]
var tab_id=0
var first_control=0
var menu_y=0
var people=[]
var hit=[]
var clock=0.0
var bubble
var index=0

var news=0
var season=0

func draw(app):
	prepare(app)
	season=int((date.month%12)/3)
	match ui.route:
		"Ma Plaza": plaza()
		"Maison": room()
		"Caractère": character()
		"Journal": broadcast()
		"Collection": collection()

func set_tab(i):
	if i==tab_id: return
	tab_id=i
	while p.get_child_count()>first_control:
		var old=p.get_child(first_control)
		p.remove_child(old)
		old.queue_free()
	draw_menu(menu_y)

func open(i):
	ui.open_tool(LINKS[tab_id][i][1])

const Square=preload("res://scripts/square.gd")
const SPOTS=[Vector3(0,0,1.9),Vector3(-2.74,0,0.63),Vector3(2.74,0,0.65),Vector3(1.28,0,-1.46),Vector3(-1.28,0,-1.46)]
const Crowd=preload("res://scripts/crowd.gd")
var crowd
var lens
var walks
var closeup
var count_label
var frame_origin
var frame_aim
var focused=-1
var zoom=0.0
var blur
var tip
var invite
var target_position
var saved_position
var saved_yaw
var expanded=false
var city
var still_signature=[]
var still_frames=0

# Shared with the benchmark so the GPU and crowd use the live Plaza rules.
func populate(quality,animated,light):
	if people.size()>45:
		if quality==1 and scene.console!=4: scene.vp.size=Vector2i(scene.size*1.35)
		scene.vp.msaa_3d=Viewport.MSAA_DISABLED
	for i in mini(people.size(),5):
		var a=scene.put(people[i],210,350,241 if i==0 else 207)
		a.position=SPOTS[i]
		if animated:
			var motion=a.animate()
			motion.speed=0.74+temper(people[i],0)*0.004
			motion.play([0,10,10,7,5][i],true)
	decor=Square.new()
	scene.vp.add_child(decor)
	crowd=Crowd.new()
	scene.vp.add_child(crowd)
	crowd.setup(scene,people,animated)
	decor.construct(scene,light,season,crowd.positions)
	crowd.set_lighting(scene.lighting.distant_tint)

func plaza():
	var hour=Time.get_time_dict_from_system().hour
	var light=2 if hour<7 or hour>=20 else (1 if hour>=17 else 0)
	var height=h-164 if expanded else minf(h-439,382)
	var box=ui.panel(p,0,66,w,height,ui.surface,0)
	box.clip_contents=true
	scene=ui.stage(box,0,0,w,height)
	still_signature=[]
	still_frames=0
	people=[person]
	for d in roster:
		if not is_same(d,person) and people.size()<mini(Crowd.CAPACITY,ui.db.settings.crowd_limit): people.append(d)
	hit=[]
	focused=-1
	zoom=0
	clock=0
	populate(ui.db.settings.quality,ui.db.settings.motion,light)
	box.mouse_filter=Control.MOUSE_FILTER_STOP
	box.gui_input.connect(spotlight)
	count_label=ui.label(box,"",w/2-61,10,122,40,16,ui.WHITE)
	count_label.add_theme_constant_override("outline_size",5)
	count_label.add_theme_color_override("font_outline_color",Color("4e2b27"))
	blur=ShaderMaterial.new()
	blur.shader=preload("res://scripts/zoom.gdshader")
	for i in mini(people.size(),5):
		var b=ui.btn(box,"",0,0,70,100,meet.bind(i),"00000000")
		b.accessibility_name="Saluer "+people[i].name
		hit.append(b)
	bubble=ui.btn(box,("Au démarrage" if expanded else "Agrandir  +"),11,10,137,40,landing,ui.card,ui.ink,14,20)
	bubble.accessibility_name="Agrandir la place ou modifier le démarrage"
	ui.btn(box,"★  "+str(ui.db.points),box.size.x-90,10,78,40,ui.go.bind("Collection"),ui.card,ui.ink,15,20)
	tip=ui.btn(box,"",w/2-101,height-54,202,44,back,ui.visuals.skin.deep,ui.WHITE,16,22)
	tip.visible=false
	invite=ui.btn(box,"À deux   ›",w/2+5,height-54,w/2-18,44,visit_neighbor,ui.accent,ui.WHITE,16,22)
	invite.visible=false
	lens=preload("res://scripts/lens.gd").new()
	lens.build(ui,box,decor)
	walks=preload("res://scripts/walks.gd").new()
	walks.setup(self,crowd.positions)
	city=preload("res://scripts/town_life.gd").new()
	city.build(self,box)
	move(0)
	var line=height+73
	if expanded:
		button("Réduire la place",line+10,expand,false,16,w-32,54)
		return
	if roster.size()>5:
		var chooser=button(person.name+"   ›",line,ui.choose_avatar,false,74,w-148)
		chooser.accessibility_name="Chercher un Mii sur la place, "+person.name
		button("‹",line,choose.bind(-1),false,16,46)
		button("›",line,choose.bind(1),false,w-62,46)
	else: picker(line)
	first_control=p.get_child_count()
	menu_y=line
	draw_menu(line)

func draw_menu(line):
	row(TABS,line+53,set_tab,tab_id)
	var gap=(h-line-119)/2
	for i in 4:
		var data=LINKS[tab_id][i]
		var span=(w-24)/2
		var b=button("",line+111+int(i/2)*gap,open.bind(i),false,16+i%2*span,span-8,gap-9)
		var y=b.size.y/2
		ui.symbol(b,data[0],14,y-28,28)
		ui.label(b,data[1],50,y-32,span-64,34,18,ui.ink,true,0)
		ui.label(b,data[2],14,y+3,span-31,29,14,ui.ink,false,0)
		b.accessibility_name=data[1]

func expand():
	expanded=not expanded
	refresh()

func landing():
	if not expanded: return expand()
	if not ui.set_preference("live",not ui.db.settings.live,""): return
	ui.toast("Démarrage sur "+("Ma Plaza" if ui.db.settings.live else "l’accueil classique"))

func back():
	if ui.route=="Ma Plaza":
		if is_instance_valid(city.map): return city.close_map()
		if focused>=0: return release_camera()
		if lens.active: return lens.toggle_view()
		if expanded: return expand()
		ui.hub.back()
	else: ui.hub.back("Ma Plaza")

func spotlight(event):
	if event is InputEventMouseButton and event.pressed and focused<0 and not lens.active:
		var id=crowd.pick(event.position,scene,decor.cam)
		# At crowd scale, resolve a tap to the nearest projected centre.
		# Tiny overlapping buttons would hide the residents behind them.
		var best=22.0
		if id>=0:
			var at=crowd.positions[id-crowd.near_count]+Vector3.UP
			best=event.position.distance_to(decor.cam.unproject_position(at)*scene.size/Vector2(scene.vp.size))
		for j in hit.size():
			if hit[j].visible: continue
			var at=scene.actors[j].position+Vector3.UP
			if not decor.cam.is_position_in_frustum(at): continue
			var d=event.position.distance_to(decor.cam.unproject_position(at)*scene.size/Vector2(scene.vp.size))
			if d<best:
				best=d
				id=j
		if id>=0: meet(id)

func visit_neighbor():
	if focused<1: return
	var id=Social.index_of(ui.db,people[focused])
	if Social.pair(ui.db,ui.selected,id): ui.duo.open(ui,id,"Ma Plaza")

func meet(i):
	if focused>=0 or zoom>0: return
	focused=i
	crowd.select(i)
	if i>=crowd.near_count:
		closeup=scene.put(people[i],210,350,207)
		closeup.position=crowd.positions[i-crowd.near_count]
		if ui.db.settings.motion: closeup.animate()
	else: closeup=scene.actors[i]
	var a=closeup
	saved_position=a.position
	saved_yaw=a.rotation.y
	target_position=a.position+Vector3.UP*1.34*a.scale.y
	tip.text="‹   "+people[i].name
	tip.accessibility_name="Revenir à la place, "+people[i].name
	invite.visible=ui.selected>=0 and i>0
	tip.size.x=w/2-18 if invite.visible else 202
	tip.position.x=13 if invite.visible else w/2-101
	tip.visible=true
	if ui.db.settings.motion: a.motion.play([0,2,6].pick_random())
	if ui.selected>=0 and i>0:
		Social.record(ui,ui.selected,Social.index_of(ui.db,people[i]),0)
	ui.tone(769)
	bubble.text=people[i].name.left(10)+"  ·  "+("Salut !" if i==0 else str(affinity(people[i]))+" %")
	move(0)

func release_camera():
	invite.visible=false
	tip.visible=false
	bubble.text="Au démarrage" if expanded else "Agrandir  +"
	if not ui.db.settings.motion or zoom==0:
		zoom=0
		camera_pose(0,0)
		unfocus()
		move(0)

func unfocus():
	if focused>=crowd.near_count:
		scene.actors.erase(closeup)
		closeup.queue_free()
	closeup=null
	focused=-1
	crowd.select(-1)
	for a in scene.actors: a.visible=true

func leave():
	if is_instance_valid(city) and city.dirty: ui.save()
	city=null
	lens=null
	walks=null
	crowd=null
	closeup=null
	people=[]
	hit=[]

func tick(dt):
	if ui.route!="Ma Plaza": return
	city.update(dt)
	if not ui.db.settings.motion:
		# A held arrow, new atlas or change of subject wakes the renderer.
		var state=[focused,lens.active,lens.center,lens.distance,lens.mode,lens.tracked,crowd.ready_count]
		if state!=still_signature or lens.arrows.any(func(b):return b.button_pressed):
			still_signature=state
			still_frames=3
		if still_frames==0: return
		still_frames-=1
		scene.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	move(dt)

func camera_pose(t,speed):
	var cam=decor.cam
	crowd.clear_path(saved_position if t>0.67 or focused>=crowd.near_count else Vector3(0,0,-200))
	var base=frame_origin
	var dest=target_position+Vector3(0,0.25,4.55)
	var aim=frame_aim.lerp(target_position,t)
	cam.position=base.lerp(dest,t)
	cam.look_at(aim)
	decor.paint_town.set_shader_parameter("cut_distance",lerpf(lens.cut(),3.4,t))
	closeup.rotation.y=lerpf(saved_yaw,0,t)
	var blur_amount=0.049*speed
	if not ui.db.settings.blur or not ui.db.settings.motion or absf(blur_amount)<0.001:
		scene.material=null
	else:
		scene.material=blur
		blur.set_shader_parameter("velocity",blur_amount)
		blur.set_shader_parameter("pan",Vector2(clampf(saved_position.x*0.0045,-0.024,0.024),-0.005)*speed)
		blur.set_shader_parameter("focus",cam.unproject_position(target_position)/Vector2(scene.vp.size))

func view_origin():
	return Vector3(0,6.05,13.8) if expanded else Square.EYE

# Fit the front and back corners of the occupied rectangle to the perspective
# frustum. Extend in both axes as the rows fill, keeping the HUD clear.
func auto_frame():
	frame_origin=view_origin()
	frame_aim=Square.CENTRE
	if crowd.limits.x<=3.35 and crowd.limits.y<=2.52: return
	var radius=crowd.limits.x
	var last=crowd.limits.y
	var zmid=(last-2.75)/2.0
	var depth=(last+2.75)/2.0
	var theta=lerpf(0.44,0.83,smoothstep(3.0,12.0,maxf(radius,depth)))
	var dir=Vector3(0,sin(theta),cos(theta))
	var vf=tan(deg_to_rad(43.0*0.5))
	var margin=0.76 if not expanded else 0.9
	var distance=maxf(radius/(vf*scene.size.aspect()*0.95)+depth*dir.z+1.23*dir.y,
		(depth*dir.y+1.4*dir.z)/(vf*margin)+depth*dir.z+1.28*dir.y)
	var blend=smoothstep(3.35,5.4,maxf(radius,last))
	frame_aim=Square.CENTRE.lerp(Vector3(0,1.3,zmid),blend)
	frame_origin=view_origin().lerp(frame_aim+dir*maxf(distance,12.95),blend)

func move(dt):
	var cam=decor.cam
	if focused>=0:
		lens.frame(0,self)
		var direction=1.0 if tip.visible else -1.0
		zoom=clampf(zoom+direction*dt/0.76,0,1) if ui.db.settings.motion else 1.0
		var ease=0.5-0.5*cos(zoom*PI)
		camera_pose(ease,direction*sin(zoom*PI))
		for i in hit.size():
			hit[i].visible=false
			if i!=focused:
				var a=scene.actors[i]
				var block=a.position.z>saved_position.z and abs(a.position.x-saved_position.x)<1.9
				a.visible=not block or ease<0.7
				decor.cast_shadows[i].visible=a.visible
		if zoom>0 or direction>0: return
		unfocus()
	crowd.advance(dt)
	auto_frame()
	lens.frame(dt,self)
	decor.paint_town.set_shader_parameter("cut_distance",lens.cut())
	cam.position=frame_origin
	cam.look_at(frame_aim)
	var tracked=lens.tracked if lens.active and lens.mode==1 else -1
	if crowd.update_detail(dt,scene,cam,tracked,int(ui.db.settings.quality)):
		still_frames=3
	count_label.visible=not lens.active
	count_label.text=("%d / %d"%[crowd.count,people.size()] if crowd.count<people.size() else "%d Mii"%crowd.count) if people.size()>5 else ""
	if ui.db.settings.motion:
		clock+=dt
		decor.paint_town.set_shader_parameter("flow",clock*0.68)
		walks.advance(dt,scene,crowd)
		lens.talk(walks,cam,scene)
	for i in mini(people.size(),5):
		var a=scene.actors[i]
		decor.cast_shadows[i].visible=true
		decor.cast_shadows[i].position=a.position+Vector3.UP*0.023
		var scale=scene.size/Vector2(scene.vp.size)
		if not cam.is_position_in_frustum(a.position+Vector3.UP):
			hit[i].visible=false
			continue
		var foot=cam.unproject_position(a.position)*scale
		var head=cam.unproject_position(a.position+Vector3.UP*2.6*a.scale.y)*scale
		var size=Vector2(maxf(52,(foot.y-head.y)*0.65),maxf(14 if people.size()>10 else 54,foot.y-head.y))
		if people.size()>10: size.x=maxf(15,size.y*0.6)
		# A walking Mii can straddle the camera edge. Keep its actual touch area
		# inside the viewport, with a finger-sized target in the close view.
		var rect=Rect2(Vector2(head.x-size.x/2,head.y),size).intersection(Rect2(Vector2.ZERO,scene.size))
		hit[i].visible=rect.has_area() and (people.size()<=10 or size.x>=40)
		hit[i].mouse_filter=Control.MOUSE_FILTER_IGNORE if lens.active else Control.MOUSE_FILTER_STOP
		if not hit[i].visible: continue
		var minimum=Vector2.ONE*44
		hit[i].size=rect.size.max(minimum).min(scene.size)
		hit[i].position=rect.position.clamp(Vector2.ZERO,scene.size-hit[i].size)

func temper(d,k):
	return clampi(d.get("stats",{}).get("trait"+str(k),[45,84,66,72,25,61][d.personality] if k==0 else 50),0,100)

func affinity_for(app,a,b):
	if not Social.pair(app.db,a,b): return 0
	var gap=0
	for k in 3: gap+=abs(temper(app.db.people[a],k)-temper(app.db.people[b],k))
	return clampi(53-int(gap/5)+Social.bonus(app.db,a,b),0,100)

func affinity(other):
	return affinity_for(ui,ui.selected,Social.index_of(ui.db,other))

func room_style(d):
	var style=[]
	for k in 4: style.append(clampi(d.stats.get("room"+str(k),0),0,2 if k==3 else 3))
	return style

func room():
	picker(77)
	var side=minf(w-32,h-336)
	stage(133,side,side)
	var a=scene.put(person,210,372,205)
	var room_set=preload("res://scripts/flat.gd").new()
	room_set.style=room_style(person)
	room_set.trophies=badges(ui.db.points)
	scene.vp.add_child(room_set)
	room_set.build(scene,3,0)
	if ui.db.settings.motion: a.animate()
	var start=144+side
	title("Chez "+person.name+"   ·   "+str(room_set.trophies)+" / 3 trophées",start,19)
	for k in 4:
		var list=[["Pêche","Menthe","Lilas","Ciel"],["Acajou","Miel","Chêne","Ardoise"],["Cerise","Azur","Mangue","Jade"],["Lampe","Plante","Fauteuil"]][k]
		var slot=room_set.style[k]
		button(["Mur","Sol","Salon","Objet"][k]+" · "+list[slot],start+51+int(k/2)*56,change_room.bind(k,(slot+1)%list.size()),false,16+k%2*(w-24)/2,(w-40)/2)
	button("Collection",h-62,ui.go.bind("Collection"),false,16,(w-40)/2)
	button("Inviter un voisin",h-62,ui.duo.browse.bind(ui,"Maison"),true,(w+8)/2,(w-40)/2)

func change_room(k,v):
	if need_person(): return
	person.stats["room"+str(k)]=v
	ui.save()
	refresh()

func character():
	picker(80)
	preview(person,134,h-554)
	for k in 3: slider(TRAITS[k],h-412+k*51,temper(person,k),0,100,set_trait.bind(k))
	title("Entente avec les voisins",h-249,20)
	var n=0
	var ids=Social.neighbors(ui.db,ui.selected)
	var levels={}
	for id in ids: levels[id]=affinity_for(ui,ui.selected,id)
	ids.sort_custom(func(a,b): return levels[a]>levels[b] if levels[a]!=levels[b] else a<b)
	for id in ids:
		var value=affinity_for(ui,ui.selected,id)
		button(ui.db.people[id].name+"   ·   "+Social.rank_name(value)+"   "+str(value)+" %    ›",h-204+n*54,ui.duo.open.bind(ui,id,"Caractère"))
		n+=1
		if n==2: break
	if not n: title("Ajoute un autre Mii à ta bibliothèque.",h-176)
	button("Tous les voisins",h-72,ui.duo.browse.bind(ui,"Caractère"),true)

func set_trait(value,k):
	if ui.selected<0: return
	person.stats["trait"+str(k)]=value
	if k==0: person.personality=1 if value>=70 else (4 if value<=30 else 3)

func broadcast():
	var host=roster[(day+news)%roster.size()]
	var guest=roster[(day+news+1)%roster.size()]
	var lines=["a réussi à plier une pizza en forme de château.","propose des cours de danse aux plantes du quartier.","a battu le record de sieste dans un ascenseur.","a confondu une répétition de théâtre avec une réunion de copropriété.","a ouvert une boutique de chaussettes célibataires.","annonce une pluie de confettis pour ce soir.","a retrouvé ses clés dans une coupe de champion."]
	var story=guest.name+" "+lines[(day+news*3+guest.personality)%lines.size()]
	var event_kind=-1
	var events=ui.db.get("moments",[]).filter(func(e): return e[3]==day and Social.pair(ui.db,e[1],e[2]))
	if news<events.size():
		var e=events[news]
		host=ui.db.people[e[1]]
		guest=ui.db.people[e[2]]
		story=host.name+" et "+guest.name+" "+Social.DETAILS[e[0]]
		event_kind=e[0]
	var box=stage(86,minf(342,h-434))
	if event_kind<0:
		var a=scene.put(host,210,414,311)
		backdrop(3,0)
		if ui.db.settings.motion: a.animate().play(8,true)
	else:
		scene.put(host,118,365,237,0.28)
		scene.put(guest,302,365,237,-0.28)
		backdrop([1,3,2,1,0,3,2][event_kind])
		for i in 2:
			var motion=scene.actors[i].animate()
			motion.play(Social.CLIPS[event_kind][i],true)
			if not ui.db.settings.motion:
				motion.seek(0.42)
				motion.paused=true
	ui.panel(box,0,box.size.y-53,box.size.x,53,ui.visuals.skin.deep,0)
	ui.label(box,"PLAZA TV   /   "+(host.name if event_kind<0 else Social.ACTIONS[event_kind]),5,box.size.y-49,box.size.x-10,42,18,ui.WHITE)
	title("Le %02d/%02d   ·   Édition %d / 3"%[date.day,date.month,news+1],h-327,21)
	var text=ui.label(p,story,35,h-275,w-70,136,21,ui.ink)
	text.add_theme_font_size_override("font_size",21)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title("Un souvenir de ta place" if event_kind>=0 else "Fiction du jour",h-123,15)
	button("Souvenirs",h-65,ui.duo.memories.bind(ui),false,16,(w-40)/2)
	button("Sujet suivant   ›",h-65,func(): news=(news+1)%3; refresh(),true,(w+8)/2,(w-40)/2)

func badges(points):
	return int(points>=5)+int(points>=15)+int(points>=30)

func balance():
	return maxi(0,ui.db.points-int(ui.db.scores.get("spent",0)))

func collection():
	picker(78)
	title("%d ★ à dépenser    ·    %d / 3 trophées"%[balance(),badges(ui.db.points)],130,19)
	var id=[0,1,2,3+season][index]
	var d=person.duplicate(true)
	var style=STYLES[id]
	d.shirt=style[0]
	d.outfit.merge({"cut":style[1],"shoe":style[2],"top":style[3],"trim":style[4],"art":Data.Outfit.pattern(id%6)},true)
	Data.Outfit.set_head(d,Data.Outfit.ACCESSORIES.hat.size()-1+[1,2,3,4,5,2,5][id])
	var mannequin=preview(d,182,h-548)
	if ui.db.settings.motion: mannequin.animate().play(16)
	row(["Soir","Citrus","Jardin","Saison"],h-355,set_shop,index)
	var owned=ui.db.scores.get("item"+str(id))==1
	title(ITEMS[id]+"   ·   "+("Dans ta collection" if owned else "Tenue et accessoire"),h-301,18)
	button("Essayer dans l’Atelier" if owned else "Acheter   ·   3 ★",h-248,buy.bind(id,d),true)
	title("Défi du jour   ·   Gagner dans Ma Plaza",h-182,17)
	button("Bonus récupéré" if ui.db.scores.get("bonus")==day else "Récupérer 2 ★",h-132,claim).disabled=ui.db.scores.get("plaza_day")!=day or ui.db.scores.get("bonus")==day
	button("Mes trophées",h-67,ui.go.bind("Maison"),false,16,(w-40)/2)
	button("Défis entre amis",h-67,ui.go.bind("Défis"),true,(w+8)/2,(w-40)/2)

func set_shop(i):
	index=i
	refresh()

func buy(id,d):
	var key="item"+str(id)
	if ui.db.scores.get(key)==1:
		ui.start_creation(d.name,d,ui.selected)
		return
	if balance()<3: return ui.toast("Il faut 3 étoiles disponibles")
	ui.db.scores[key]=1
	ui.db.scores.spent=int(ui.db.scores.get("spent",0))+3
	ui.save()
	refresh()
	ui.celebrate(p,Vector2(w/2,182+(h-548)*0.5),w*0.34)

func claim():
	if ui.db.scores.get("plaza_day")!=day or ui.db.scores.get("bonus")==day: return
	ui.db.scores.bonus=day
	award(2)
	refresh()
	ui.celebrate(p,Vector2(w/2,h-110),w*0.29)
