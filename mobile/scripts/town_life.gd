extends Control
# Interactions are local. Automatic conversations never award challenge points.
const SKY=["Auto","Soleil","Pluie","Neige","Pétales","Confettis"]
const CLOCK=["Heure locale","Midi","Soir","Nuit"]
const PLACES=[
	["Hôtel de ville","Bibliothèque","library"],["Fontaine","Fontaine","brand"],
	["Boutique","Collection","closet"],["Café","Voisins","music"],
	["Cinéma","Cinéma","gallery"],["Parc","Arcade","arcade"],
	["Appartements","Maison","home"],["Studio","Studio photo","photo"],
	["Musée","Souvenirs","star"]]
var life
var map
var find
var nav
var weather=0
var night=0.0
var hour=0.0
var time=0.0
var minute=-1
var timer=0.0
var event=""
var lod=[]
var coarse=false
var recent=0
var gathering=-1
var celebrate_until=0.0
var dirty=false
var dialogue
var last_weather=-1

func build(owner,box):
	life=owner
	mouse_filter=MOUSE_FILTER_IGNORE
	size=box.size
	box.add_child(self)
	box.move_child(self,1)
	var ui=life.ui
	var today="%02d/%02d"%[life.date.day,life.date.month]
	var events={"01/01":"Bonne année !","14/02":"Fête de l’amitié","21/06":"Fête de la musique","31/10":"Halloween","25/12":"Joyeuses fêtes !","31/12":"Réveillon"}
	event=events.get(today,"")
	for d in life.people:
		var birthday=d.get("birthday","").split("/")
		if birthday.size()==2 and int(birthday[0])==life.date.day and int(birthday[1])==life.date.month:
			event="Bon anniversaire, "+d.name+" !"
			break
	nav=ui.btn(box,"Ville   ›",11,size.y-55,95,43,show_map,"fffffff2",ui.INK,16,21)
	find=ui.btn(box,"Suivre",11,60,98,42,follow,"182c49dc",ui.WHITE,15,21)
	find.visible=false
	dialogue=ui.label(box,"",12,57,size.x-24,36,17,ui.WHITE)
	dialogue.add_theme_color_override("font_outline_color",Color("292745"))
	dialogue.add_theme_constant_override("outline_size",6)
	if event:
		dialogue.text=event
		if ui.db.settings.motion: ui.celebrate(box,size*0.5,size.x*0.36)
	for n in life.decor.get_children():
		if not n is MultiMeshInstance3D: continue
		var mesh=n.multimesh.mesh
		if mesh is SphereMesh and mesh.radial_segments>8:
			var low=mesh.duplicate()
			low.radial_segments=7
			low.rings=3
			lod.append([n.multimesh,mesh,low])
		elif mesh is CylinderMesh and mesh.radial_segments>=16:
			var low=mesh.duplicate()
			low.radial_segments=12
			lod.append([n.multimesh,mesh,low])
	update_light(true)

func update_light(first=false):
	var t=Time.get_time_dict_from_system()
	var opt=life.ui.db.settings
	hour=[t.hour+t.minute/60.0,12.0,18.75,23.0][opt.clock]
	var dim=1.0-smoothstep(5.5,8.0,hour)+smoothstep(17.25,20.8,hour)
	var warm=sin(PI*dim)
	night=dim*0.91
	var sky=Color("74d5ff").lerp(Color("ffb277"),warm).lerp(Color("26326c"),dim*dim)
	var current=opt.weather
	if not current:
		var cycle=(life.day*7+int(hour*2))%11
		current=5 if event else (1 if cycle<6 else [3,4,2,2][life.season])
	weather=current
	if weather in [2,3]: sky=sky.lerp(Color("869ab4"),0.38)
	var cam=life.decor.cam
	cam.environment.background_color=sky
	life.decor.paint_town.set_shader_parameter("night",night)
	var sun=life.scene.vp.get_child(1)
	sun.rotation_degrees=Vector3(-50+19*dim,-35+26*sin((hour-12)*PI/12),0)
	sun.light_color=Color("fff6ec").lerp(Color("ffb578"),warm).lerp(Color("c3d5ff"),dim*dim)
	sun.shadow_opacity=0.48 if weather in [2,3] else 0.81
	life.still_frames=3
	if not first and last_weather!=weather: life.ui.toast("Météo · "+SKY[weather])
	last_weather=weather
	queue_redraw()

func show_map():
	if is_instance_valid(map): return
	var ui=life.ui
	map=ui.place(life.p,ColorRect.new(),0,0,life.w,life.h)
	map.color=Color("0a162bb9")
	var w=minf(life.w-28,480)
	var h=minf(710,life.h-34)
	var card=ui.panel(map,(life.w-w)/2,(life.h-h)/2,w,h,ui.canvas_color,26,6)
	card.mouse_filter=MOUSE_FILTER_STOP
	ui.label(card,"La ville",20,15,w-96,42,25,ui.ink,true,0)
	ui.btn(card,"×",w-60,14,44,44,close_map,ui.card,ui.ink,25,22).accessibility_name="Fermer le plan"
	ui.label(card,event if event else "%s   ·   %s   ·   %d habitants"%[["Hiver","Printemps","Été","Automne"][life.season],SKY[weather],life.people.size()],20,60,w-40,30,16,ui.ink,false,0)
	var step=(w-24)/3
	for i in PLACES.size():
		var entry=PLACES[i]
		var b=ui.btn(card,"",16+step*(i%3),101+int(i/3)*91,step-8,83,visit.bind(i),ui.card,ui.ink,15,17)
		ui.symbol(b,entry[2],b.size.x/2-17,10,34)
		ui.label(b,entry[0],3,47,b.size.x-6,26,15,ui.ink)
		b.accessibility_name=entry[0]+", "+entry[1]
	var a=(w-40)/2
	ui.label(card,"Ambiance",18,385,w-36,34,19,ui.ink,true,0)
	ui.btn(card,SKY[ui.db.settings.weather]+"   ›",16,430,a,52,cycle.bind("weather",6),ui.card,ui.ink).accessibility_name="Météo, "+SKY[ui.db.settings.weather]
	ui.btn(card,CLOCK[ui.db.settings.clock]+"   ›",24+a,430,a,52,cycle.bind("clock",4),ui.card,ui.ink)
	ui.label(card,"Caméra",18,503,w-36,32,19,ui.ink,true,0)
	ui.btn(card,"Visite guidée",16,549,a,52,travel.bind(2),ui.accent,ui.WHITE).disabled=not ui.db.settings.motion
	ui.btn(card,"Suivre mon Mii",24+a,549,a,52,travel.bind(1),ui.card,ui.ink)
	ui.label(card,"Loupe  ·  Glisse pour te déplacer",12,617,w-24,30,16,ui.ink)
	ui.label(card,"Deux doigts pour zoomer et tourner",12,648,w-24,30,15,ui.ink,false)
	if ui.db.settings.motion:
		card.position.y+=22
		card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(card,"position:y",(life.h-h)/2,0.2)

func cycle(key,n):
	var ui=life.ui
	ui.set_preference(key,(ui.db.settings[key]+1)%n,"")
	update_light()
	close_map()
	show_map()

func close_map():
	if is_instance_valid(map):
		map.get_parent().remove_child(map)
		map.queue_free()
	map=null

func visit(i):
	close_map()
	var ui=life.ui
	match i:
		1: travel(3)
		3: ui.duo.browse(ui,"Ma Plaza")
		8: ui.duo.memories(ui)
		_: ui.open_tool(PLACES[i][1])

func follow():
	var id=life.focused
	life.release_camera()
	travel(1,id)

func travel(mode,id=0):
	close_map()
	var lens=life.lens
	if not lens.active: lens.toggle_view()
	lens.mode=mode
	lens.tracked=id
	lens.distance=7.6 if mode==1 else 10.2
	lens.orbit=0
	if mode==3: lens.center=Vector2(0,-3.95)
	life.still_frames=3

func gesture(event):
	var lens=life.lens
	if not lens.active or life.focused>=0 or is_instance_valid(map): return
	var ui=life.ui
	if event is InputEventScreenDrag and ui.touches.has(event.index) and ui.touches.size()==2:
		var other=ui.touches.values()[0] if ui.touches.keys()[0]!=event.index else ui.touches.values()[1]
		var from=ui.touches[event.index]-other
		var to=event.position-other
		if minf(from.length(),to.length())<12: return
		lens.distance=clampf(lens.distance*from.length()/to.length(),5.4,maxf(19,lens.bounds.y*1.6))
		lens.orbit+=from.angle_to(to)
		lens.mode=0
		life.still_frames=3
	elif event is InputEventMouseMotion and event.button_mask&1 and ui.touches.size()<2:
		var pos=(event.position-ui.position)/ui.scale_ui
		if not Rect2(51,125,life.w-102,size.y-120).has_point(pos): return
		lens.mode=0
		lens.center-=event.relative.rotated(-lens.orbit)*lens.distance/(size.y*ui.scale_ui)
		life.still_frames=3

func update(dt):
	nav.visible=life.focused<0 and not life.lens.active
	find.visible=life.focused>=0 and life.tip.visible
	dialogue.visible=nav.visible
	var enabled=life.ui.db.settings.motion
	timer+=dt
	if timer>=1.0:
		timer=0.0
		var tick=Time.get_unix_time_from_system()/60
		if int(tick)!=minute:
			minute=int(tick)
			update_light()
		var far=life.decor.cam.position.distance_to(life.frame_aim)>(17 if coarse else 20)
		if far!=coarse:
			coarse=far
			for mesh in lod: mesh[0].mesh=mesh[2 if coarse else 1]
			life.still_frames=3
	if not enabled: return
	time+=dt
	if weather>1: queue_redraw()
	var walks=life.walks
	if walks.meetings!=recent:
		recent=walks.meetings
		var i=walks.conversation
		if i<0: return
		var j=walks.pairs[i]
		if j<0: return
		var a=life.people[i]
		var b=life.people[j]
		var kind=walks.emoji[i]
		dirty=true
		if time>6: dialogue.text=a.name+"  ·  "+walks.TAGS[kind]+"   "+b.name
		var x=life.Social.index_of(life.ui.db,a)
		var y=life.Social.index_of(life.ui.db,b)
		if x>=0 and y>=0 and a.stats.get("met_"+str(y),0)!=life.day:
			a.stats["met_"+str(y)]=life.day
			b.stats["met_"+str(x)]=life.day
			var bond=mini(55,life.Social.bonus(life.ui.db,x,y)+2)
			a.stats["friend_"+str(y)]=bond
			b.stats["friend_"+str(x)]=bond
			if bond>=6: walks.circles[i]=j
	elif time>maxf(6,celebrate_until) and walks.conversation<0:
		dialogue.text=""
	# Neighbours celebrate together, with an occasional dance at the fountain.
	var round_id=int(time/52)
	if life.focused<0 and time>2 and (event or round_id>0) and round_id!=gathering:
		gathering=round_id
		celebrate_until=time+3.4
		for i in mini(5,walks.live_count):
			walks.pause[i]=3.4
			walks.clips[i]=5 if i%2==0 else 21
			walks.goal[i]=walks.pos[i]
		dialogue.text=event if event else "Tous en piste !"
	if dirty and fmod(time,25)<dt:
		life.ui.save()
		dirty=false

func _draw():
	if weather<=1: return
	for i in 67:
		var speed=0.11+0.12*fposmod(i*0.327,1.0)
		var y=fposmod(i*0.679+time*speed*(4.7 if weather==2 else 1),1.0)
		var x=fposmod(i*0.618+0.032*sin(time*1.8+i)-y*0.1,1.0)
		var pos=Vector2(x,y)*size
		match weather:
			2: draw_line(pos,pos+Vector2(-1.6,9),Color("c4e6ff99"),1.25,true)
			3: draw_circle(pos,1.3+speed*3,Color("ffffffe0"),true,-1,true)
			4: draw_line(pos,pos+Vector2(3,2),Color("ffbbd9e8"),3,true)
			5: draw_line(pos,pos+Vector2(4*cos(i+time),4*sin(i+time)),Color(["ffca4f","ff748d","60d4ec","f8efff"][i%4]),2.8,true)
