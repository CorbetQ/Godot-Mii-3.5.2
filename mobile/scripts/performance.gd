extends RefCounted
const Motion=preload("res://scripts/motion.gd")
var ui
var origin
var subject
var player
var actor
var index=0
var choices=[]
const PER_PAGE=12
var switcher
var speed_button
var play_button
var timeline
var title
var rate=1.0
var facing=0.0

func open(host,d):
	ui=host
	player=null
	origin=ui.route
	subject=d.duplicate(true)
	index=0
	rate=1.0
	facing=0.0
	if origin=="Studio photo":
		index=max(0,ui.cast[ui.who].get("clip",-1))
		facing=ui.cast[ui.who].angle
	ui.go("Animations")

func build():
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var wide=w>h
	var keep=is_instance_valid(player)
	var phase=player.phase if keep else 0.0
	var stopped=keep and player.paused
	var split=w*0.45 if wide else 0
	var top=75 if wide else h-clampf(h*0.415,358,415)
	var width=w-split
	var vw=split if wide else w
	var vh=h-90 if wide else top-90
	ui.panel(page,14,76,vw-28,vh,ui.surface,18)
	var stage=ui.stage(page,0,76,vw,vh)
	var size_px=min(vh*0.815,vw*1.22)
	var baseline=vh*0.936
	var shadow=ui.paint(page,"shadow",vw/2-size_px*0.23,76+baseline-size_px*0.045,size_px*0.46,size_px*0.09)
	page.move_child(shadow,stage.get_index())
	actor=stage.put(subject,vw/2,baseline,size_px,facing)
	player=actor.animate()
	ui.btn(page,"Tourner",vw-107,88,84,42,turn,ui.card,ui.ink,14)
	speed_button=ui.tab(page,"× 1" if rate<1 else "× 0,5",24,88,72,42,slower,rate<1)
	speed_button.accessibility_name="Vitesse de lecture"
	title=ui.label(page,"",split+16,top-3,width-168,42,18,ui.ink,true,0)
	switcher=ui.btn(page,"",w-139,top-5,120,42,turn_page,ui.card,ui.ink,15,20)
	var span=(width-32)/3
	var row=(h-top-170)/4
	choices.clear()
	for i in Motion.NAMES.size():
		var b=ui.btn(page,Motion.NAMES[i],split+19+(i%3)*span,top+40+int((i%PER_PAGE)/3)*row,span-6,row-6,choose.bind(i),ui.card,ui.ink,15)
		choices.append(b)
	play_button=ui.btn(page,"Pause",split+18,h-126,92,46,toggle,ui.surface,ui.ink,15)
	timeline=HSlider.new()
	timeline.max_value=1.0
	timeline.step=0.001
	timeline.accessibility_name="Instant de l’animation"
	timeline.value_changed.connect(scrub)
	ui.style_slider(timeline,5)
	ui.place(page,timeline,split+124,h-126,width-150,46)
	ui.btn(page,"Rejouer",split+18,h-66,width*0.315,49,choose.bind(-1),ui.card,ui.ink,15)
	ui.btn(page,"Figer pour la photo",split+28+width*0.315,h-66,width*0.685-46,49,freeze,ui.accent,ui.WHITE,16)
	choose(index)
	if keep:
		if stopped: scrub(phase)
		else: player.seek(phase)
	elif origin=="Studio photo" and ui.cast[ui.who].get("clip",-1)>=0:
		scrub(ui.cast[ui.who].phase)
	elif not ui.db.settings.motion: scrub(0.42)

func slower():
	rate=0.5 if rate==1 else 1.0
	player.speed=rate
	speed_button.text="× 1" if rate<1 else "× 0,5"

func turn():
	facing=fposmod(facing+PI/4,TAU)
	actor.rotation.y=facing

func turn_page():
	show_page(1 if choices[0].visible else 0)

func show_page(number):
	for i in choices.size(): choices[i].visible=i/PER_PAGE==number
	switcher.text="Nouveaux  ›" if number==0 else "‹  Classiques"
	switcher.accessibility_name=switcher.text

func choose(i):
	if i>=0: index=i
	show_page(index/PER_PAGE)
	for j in choices.size():
		var b=choices[j]
		for state in ["normal","hover","pressed","hover_pressed"]:
			var skin=b.get_theme_stylebox(state)
			skin.bg_color=Color(ui.muted_theme if j==index else ui.card)
			skin.set_border_width_all(3 if j==index else (2 if ui.db.settings.console in [1,2,3,4] else 1))
			skin.border_color=Color(ui.visuals.skin.marker if j==index else ui.visuals.skin.edge)
			if j==index and ui.db.settings.console==4: skin.border_color=Color(ui.visuals.skin.indicator)
		b.accessibility_name=b.text+(", sélectionné" if index==j else "")
	title.text=subject.name+"   ·   "+Motion.NAMES[index]
	player.play(index,true)
	player.speed=rate
	play_button.text="Pause"

func toggle():
	player.paused=not player.paused
	play_button.text="Lire" if player.paused else "Pause"

func scrub(t):
	player.paused=true
	player.seek(t)
	play_button.text="Lire"
	timeline.set_value_no_signal(player.phase)

func tick():
	if is_instance_valid(player) and not player.paused: timeline.set_value_no_signal(player.phase)

func freeze():
	if origin!="Studio photo":
		if ui.cast.is_empty():
			ui.add_actor(subject)
			ui.arrange()
		else: ui.cast[ui.who].d=subject.duplicate(true)
	var member=ui.cast[ui.who]
	member.clip=index
	member.phase=player.phase
	member.angle=actor.rotation.y
	ui.photo_tab=0
	ui.go("Studio photo")
