extends RefCounted
var orbit=0.0
var mode=0
var tracked=0
var active=false
var amount=0.0
var center=Vector2.ZERO
var distance=10.6
var controls=[]
var toggle
var arrows=[]
var speech=[]
var directions=[Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]
var span
var bounds
var eased_center
var eased_distance

func build(ui,box,decor):
	span=box.size
	bounds=Vector2(decor.radius,decor.length_z)
	for i in 3:
		var chip=ui.panel(box,0,0,91,29,"fffffff2",13,2)
		ui.label(chip,"",1,0,89,29,13,ui.INK)
		chip.visible=false
		speech.append(chip)
	toggle=ui.btn(box,"",span.x-56,span.y-56,45,45,toggle_view,"fffffffa",ui.INK,18,23)
	toggle.accessibility_name="Loupe"
	toggle.draw.connect(draw_icon)
	var centres=[Vector2(7,span.y/2-22),Vector2(span.x-51,span.y/2-22),Vector2(span.x/2-22,7),Vector2(span.x/2-22,span.y-51)]
	for i in 4:
		var b=ui.btn(box,["‹","›","↑","↓"][i],centres[i].x,centres[i].y,44,44,nudge.bind(i),"182c49cf",ui.WHITE,24,22)
		b.accessibility_name=["Gauche","Droite","Haut","Bas"][i]
		arrows.append(b)
		controls.append(b)
	for i in 2:
		var b=ui.btn(box,["−","+"][i],11+i*49,span.y-56,44,44,magnify.bind(i),"ffffffed",ui.INK,22,22)
		controls.append(b)
	for b in controls: b.visible=false

func draw_icon():
	var ink=Color("202e43")
	if active:
		toggle.draw_line(Vector2(15,15),Vector2(30,30),ink,3.0,true)
		toggle.draw_line(Vector2(15,30),Vector2(30,15),ink,3.0,true)
	else:
		toggle.draw_arc(Vector2(20,20),9,0,TAU,36,ink,3.0,true)
		toggle.draw_line(Vector2(26,26),Vector2(33,33),ink,3.45,true)

func toggle_view():
	active=not active
	mode=0
	orbit=0
	if active:
		center=Vector2(0,0.3)
		eased_center=center
		distance=9.8
		eased_distance=distance
	toggle.queue_redraw()
	toggle.accessibility_name="Vue automatique" if active else "Loupe"
	for b in controls: b.visible=active

func nudge(i):
	mode=0
	center+=directions[i].rotated(-orbit)*distance*0.095

func magnify(i):
	distance=clampf(distance*(1.38 if i==0 else 0.72),5.4,maxf(19,bounds.y*1.6))

func frame(dt,life):
	var enabled=life.focused<0
	toggle.visible=enabled
	for b in controls: b.visible=enabled and active
	for b in speech: b.visible=false
	if not enabled: return
	if active:
		if mode==1:
			var pos=life.scene.actors[tracked].position if tracked<life.crowd.near_count else life.crowd.positions[tracked-life.crowd.near_count]
			center=Vector2(pos.x,pos.z)
		elif mode==2 and life.ui.db.settings.motion:
			orbit=sin(life.clock*0.21)*0.77
			center=Vector2(sin(life.clock*0.33)*bounds.x*0.61,lerpf(-3.9,bounds.y*0.72,0.5-0.5*cos(life.clock*0.24)))
			distance=10.4+sin(life.clock*0.46)*2.1
		for i in 4:
			if arrows[i].button_pressed:
				center+=directions[i]*distance*minf(0.1,dt)*0.86
		center.x=clampf(center.x,-bounds.x,bounds.x)
		center.y=clampf(center.y,-5.7,bounds.y)
	var motion=life.ui.db.settings.motion
	amount=move_toward(amount,1.0 if active else 0.0,dt*1.65 if motion else 1)
	if amount<=0:
		life.scene.material=null
		return
	var t=0.5-0.5*cos(PI*amount)
	var approach=1.0-exp(-10*dt) if motion else 1.0
	eased_center=eased_center.lerp(center,approach)
	eased_distance=lerpf(eased_distance,distance,approach)
	var aim=Vector3(eased_center.x,1.08,eased_center.y)
	var eye=aim+Vector3(0,0.43,0.903).rotated(Vector3.UP,orbit)*eased_distance
	life.frame_origin=life.frame_origin.lerp(eye,t)
	life.frame_aim=life.frame_aim.lerp(aim,t)
	if motion and life.ui.db.settings.blur and t>0 and t<1:
		life.scene.material=life.blur
		life.blur.set_shader_parameter("focus",Vector2(0.5,0.5))
		life.blur.set_shader_parameter("pan",Vector2.ZERO)
		life.blur.set_shader_parameter("velocity",0.042*sin(PI*amount))
	else: life.scene.material=null

func talk(walks,cam,view):
	if walks.conversation<0: return
	var shown=0
	for i in walks.live_count:
		if walks.pairs[i]<=i or walks.pause[i]<=0.25: continue
		var point=walks.pos[i].lerp(walks.pos[walks.pairs[i]],0.5)+Vector3.UP*2.68
		if not cam.is_position_in_frustum(point) or cam.position.distance_to(point)>20: continue
		var at=cam.unproject_position(point)*view.size/Vector2(view.vp.size)
		if at.y<80 or at.y>span.y-25 or at.x<52 or at.x>span.x-52: continue
		var chip=speech[shown]
		chip.position=at-Vector2(45.5,29)
		chip.get_child(0).text=walks.TAGS[walks.emoji[i]]
		chip.visible=true
		shown+=1
		if shown==speech.size(): break

func cut():
	return maxf(0.0,eased_distance-3.45)*smoothstep(0.18,1,amount) if amount>0 else 0.0
