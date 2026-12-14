extends Control
# One clock drives the body, shadows, prop, cues and the confirmation panel.
# The scene belongs to the page. Back destroys it without invoking its completion.
const CubeShader=preload("res://scripts/photo_cube.gdshader")
const LightShader=preload("res://scripts/spotlight.gdshader")
const QR=preload("res://art/rouge/qr.svg")
const CAMERA=preload("res://art/rouge/photo.svg")
const LAND=0.93
const MIN_TUG=1.47
const COLORS=["ffb721","ef3d56","09c7c1","9375ff","ff7531"]
var ui
var stage
var actor
var base
var unit
var ground
var cube
var light
var foreground
var floor_art
var qr=false
var timer=0.0
var finished=false
var incoming={}
var outcome=""
var release_at=INF
var badge
var prompt
var caption
var skip
var done
var dust=0.0
var burst=0.0
var jump=0.0
var shadow=1.0
var printed=0.0
var scan=0.0
var struck=false
var revealed=false

func setup(app,area,d,is_qr):
	ui=app
	qr=is_qr
	ui.place(ui.page,self,area.position.x,area.position.y,area.size.x,area.size.y)
	clip_contents=true
	mouse_filter=MOUSE_FILTER_IGNORE
	var sky=ui.place(self,ColorRect.new(),0,0,size.x,size.y)
	sky.mouse_filter=MOUSE_FILTER_IGNORE
	light=ShaderMaterial.new()
	light.shader=LightShader
	light.set_shader_parameter("extent",size)
	light.set_shader_parameter("dark",ui.dark)
	sky.material=light
	floor_art=ui.place(self,Control.new(),0,0,size.x,size.y)
	floor_art.mouse_filter=MOUSE_FILTER_IGNORE
	floor_art.draw.connect(draw_floor)
	ground=size.y*0.874
	unit=minf(size.y*(0.234 if qr else 0.243),size.x*0.325)
	if qr and d.accessory>=4: unit*=0.91
	stage=ui.stage(self,0,0,size.x,size.y)
	spawn(d)
	foreground=ui.place(self,Control.new(),0,0,size.x,size.y)
	foreground.mouse_filter=MOUSE_FILTER_IGNORE
	foreground.draw.connect(draw_fx.bind(foreground))

func spawn(d):
	if actor: stage.clear()
	actor=stage.put(d,size.x/2,ground,unit*2.59)
	actor.animate().paused=true
	base=actor.position

func start_qr(panel,chip):
	badge=chip
	prompt=panel
	prompt.visible=false
	prompt.pivot_offset=Vector2(prompt.size.x/2,0)
	advance(0.0)

func start_face(photo,label,button,callback):
	done=callback
	caption=label
	skip=button
	cube=MeshInstance3D.new()
	var shape=BoxMesh.new()
	shape.size=Vector3.ONE
	shape.subdivide_width=23
	shape.subdivide_height=23
	shape.subdivide_depth=23
	# Vertex shader expands the unit box.
	cube.extra_cull_margin=1.0
	cube.mesh=shape
	var skin=ShaderMaterial.new()
	skin.shader=CubeShader
	skin.set_shader_parameter("portrait",photo if photo else CAMERA)
	cube.material_override=skin
	stage.vp.add_child(cube)
	advance(0.0)

func resolve(result,success):
	if finished or outcome!="": return
	outcome="ready" if success else "failed"
	if success: incoming=result
	release_at=maxf(MIN_TUG,timer+0.05)
	skip.text="Voir mon Mii" if success else "Passer l’animation"
	skip.disabled=false

func _process(dt):
	if not finished: advance(minf(dt,0.08))

func advance(dt):
	timer+=dt
	if qr: spring()
	else: struggle()
	if not is_inside_tree(): return
	light.set_shader_parameter("glow",0.76*sin(PI*burst))
	floor_art.queue_redraw()
	foreground.queue_redraw()

func spring():
	var t=timer
	var p=clampf((t-0.19)/(LAND-0.19),0,1)
	var after=t-LAND
	badge.modulate.a=smoothstep(-0.02,0.2,after)
	var pop=smoothstep(0.18,0.73,t)
	jump=4*p*(1-p)
	shadow=(0.24+pop*0.76)*(1-0.48*jump)
	printed=smoothstep(0,0.14,t)*(1-smoothstep(0.46,0.86,t))
	scan=smoothstep(0.0,0.48,t)
	var height=0.13+0.87*pop
	actor.visible=pop>0.001
	actor.scale=Vector3.ONE*(unit/stage.units)*height
	actor.position=base+Vector3(0,unit/stage.units*(0.91*jump+0.77*(1-pop)*(1-p)),0)
	actor.rotation.y=-0.52*(1-pop)+0.2*jump
	actor.motion.sample(12,clampf(0.18+0.51*(t-0.19)/(LAND-0.19),0,1))
	if t>=0.19 and not struck:
		struck=true
		ui.tone(784)
	if after>=0 and not revealed:
		revealed=true
		if skip: skip.hide()
		ui.tone(1046)
		prompt.visible=true
		prompt.modulate.a=0.0
		prompt.scale=Vector2.ONE*0.94
		var enter=prompt.create_tween().set_parallel()
		enter.tween_property(prompt,"modulate:a",1.0,0.14)
		enter.tween_property(prompt,"scale",Vector2.ONE,0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	dust=clampf(after*2.7,0,1)
	burst=clampf(after*1.35,0,1)
	if after>=0.8:
		actor.motion.play(0)
		actor.motion.speed=1.18
		finished=true
		set_process(false)

func struggle():
	var drop=clampf(timer/0.49,0,1)
	var hit=timer-0.49
	var settled=smoothstep(0.04,0.38,hit)
	var u=maxf(0,timer-release_at)
	var success=outcome=="ready"
	var efforts=sin(hit*8.6)
	var rest=1-smoothstep(0.0,0.23,u)
	var bounce=0.16*maxf(0,sin(hit*PI/0.24))*(1-settled) if hit>0 else 0.0
	var impulse=exp(-pow((hit-0.052)/0.066,2))
	if hit>=0 and not struck:
		struck=true
		ui.tone(246)
		caption.text="Un peu de patience…"
	dust=clampf(hit*2.9,0,1)
	if timer>=release_at and not revealed:
		revealed=true
		if success:
			spawn(incoming)
			caption.text="Et voilà !"
		else: caption.text="Une autre photo ?"
		ui.tone(880 if success else 196)
	if u<=0:
		actor.motion.sample(13,0.2+fposmod(maxf(hit,0)/2.19,1.0/3.0) if hit>0 else 0.0)
		for i in 2:
			var side=1 if i else -1
			var turn=1.66+side*0.16*efforts
			actor.arms[i].rotation.z=side*lerpf(0.21,turn,smoothstep(-0.095,0.085,hit))
		actor.chest.scale.y*=1.0-0.095*impulse
		actor.head.position.y-=0.075*impulse
		actor.sync_joints()
	elif success:
		actor.motion.sample(15,minf(1,u*0.88+0.12))
		burst=clampf((u-0.13)*1.3,0,1)
	else:
		actor.motion.sample(14,minf(0.72,0.19+u*0.69))
	# Keep the photo attached to the animated head, then release on a ballistic arc.
	var grip=actor.head.position
	var fall=(1.0-drop*drop)*(size.y*0.36/unit+0.64)
	var fly=maxf(0,u-0.09)
	var departure=Vector3.ZERO
	var twist=0.0
	if success:
		departure=Vector3(2.77*fly,7.9*fly-3.8*fly*fly,0)
		twist=-4.85*fly
	else:
		var slip=smoothstep(0,0.87,fly)
		departure=Vector3(-1.48*slip,-3.65*slip*slip,0)
		twist=1.04*slip
	var idle_wobble=settled*efforts*rest
	cube.scale=Vector3.ONE*(unit/stage.units)
	cube.position=base+(grip+Vector3(0,0.174+fall+bounce,0.13+1.49*smoothstep(0.0,0.03,fly))+departure)*cube.scale.x
	cube.rotation=Vector3(-0.09+0.05*idle_wobble,0.196+0.185*idle_wobble+1.9*fly,-0.19*(1-drop)+0.095*idle_wobble+twist)
	cube.material_override.set_shader_parameter("sweep",0.58*cos(timer*5.7))
	actor.head.visible=hit<0 or fly>0.022
	if u>=1.18: complete()

func complete():
	if finished: return
	finished=true
	set_process(false)
	if qr:
		if skip: skip.hide()
		badge.modulate.a=1.0
		light.set_shader_parameter("glow",0.0)
		burst=0.0
		dust=0.0
		prompt.visible=true
		prompt.modulate.a=1
		prompt.scale=Vector2.ONE
		printed=0
		jump=0
		shadow=1
		actor.visible=true
		actor.position=base
		actor.scale=Vector3.ONE*(unit/stage.units)
		actor.rotation.y=0
		actor.motion.sample(-1,0)
		actor.motion.paused=not ui.db.settings.motion
		floor_art.queue_redraw()
		foreground.queue_redraw()
	elif done.is_valid(): done.call()

func draw_floor():
	var foot=Vector2(size.x/2,ground)
	var c=Color("acc8dc" if not ui.dark else "6077a0")
	floor_art.draw_set_transform(foot,0,Vector2(1,0.235))
	floor_art.draw_circle(Vector2.ZERO,unit*1.37,Color(c,0.36),true,-1,true)
	floor_art.draw_arc(Vector2.ZERO,unit*1.37,0,TAU,92,Color(Color.WHITE,0.78),3,true)
	floor_art.draw_arc(Vector2.ZERO,unit*1.26,0,TAU,80,Color(Color.WHITE,0.4),2,true)
	for i in 12:
		var r=unit*(0.62-i*0.032)*shadow
		floor_art.draw_circle(Vector2.ZERO,r,Color("11274e0b"))
	floor_art.draw_set_transform(Vector2.ZERO)
	if printed>0:
		var side=unit*(1.0+0.47*printed)
		var center=foot-Vector2(0,side*0.65)
		floor_art.draw_set_transform(center,-0.12+0.12*scan,Vector2.ONE)
		var s=ui.style(Color(Color.WHITE,printed),15,4)
		floor_art.draw_style_box(s,Rect2(-Vector2.ONE*side*0.5,Vector2.ONE*side))
		floor_art.draw_texture_rect(QR,Rect2(-Vector2.ONE*side*0.425,Vector2.ONE*side*0.85),false,Color(Color("152a47"),printed))
		var y=side*(scan-0.5)*0.84
		floor_art.draw_line(Vector2(-side*0.49,y),Vector2(side*0.49,y),Color(Color("09d8cc"),printed),4,true)

func draw_fx(fx):
	if finished: return
	var hub=Vector2(size.x/2,ground-unit*1.48)
	if dust>0 and dust<1:
		for i in [-1,1]:
			for j in 4:
				var p=Vector2(i*(0.32+dust*(0.55+j*0.117)),sin(PI*dust)*(-0.07-0.10*j))
				var origin=Vector2(hub.x,ground) if qr else hub+Vector2(i*unit*0.36,unit*0.22)
				fx.draw_circle(origin+p*unit,unit*(0.14-0.016*j)*sin(PI*dust),Color(Color.WHITE,1.0-dust),true,-1,true)
	if not qr and timer>=0.7 and timer<release_at:
		for i in [-1,1]:
			for j in 3:
				var a=Vector2(i,0).rotated(i*(j-1)*0.43)
				var p=hub+a*unit*(0.96+0.08*sin(timer*12+i))
				fx.draw_line(p,p+a*(0.14+0.1*abs(sin(timer*8+j)))*unit,Color("ffc331"),5,true)
	if outcome=="failed" and timer>release_at+0.4:
		var t=smoothstep(0.4,1.15,timer-release_at)
		var drop=hub+Vector2(0.61,-0.41+0.38*t)*unit
		var r=sin(PI*t)*unit*0.078
		if r>0.1:
			fx.draw_colored_polygon(PackedVector2Array([drop+Vector2(-r,0),drop+Vector2(0,-2.05*r),drop+Vector2(r,0)]),Color("5bcfff"))
			fx.draw_circle(drop,r,Color("5bcfff"),true,-1,true)
			fx.draw_circle(drop+Vector2(0.33,0.15)*r,r*0.28,Color.WHITE)
	if burst>0 and burst<1:
		for i in 22:
			var ray=Vector2.RIGHT.rotated(i*2.4)
			var p=hub+ray*unit*(0.65+burst*(0.67+0.11*(i%5)))+Vector2(0,0.7*unit*burst*burst)
			if not Rect2(Vector2(15,15),size-Vector2(30,30)).has_point(p): continue
			var spin=burst*(3+i%6)
			var r=(4+i%6)*sin(burst*PI)
			fx.draw_set_transform(p,spin)
			var color=Color(COLORS[i%5])
			if i%2: fx.draw_rect(Rect2(-r*0.34,-r*0.75,r*0.68,r*1.5),color)
			else:
				var star=PackedVector2Array()
				for j in 8: star.append(Vector2.RIGHT.rotated(j*PI/4)*r*(0.35 if j%2 else 1.1))
				fx.draw_colored_polygon(star,color)
