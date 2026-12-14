extends "res://scripts/plaza_module.gd"
# Preview and export sample the same timeline on a fixed clock.
const FPS=15
const SHOT=3
var cuts=[{"clip":0,"camera":0,"text":"Bonjour !"},{"clip":5,"camera":1,"text":""},{"clip":6,"camera":2,"text":"Fin"}]
var set_id=1
var idx=0
var frame=0
var playing=false
var exporting=false
var actor
var camera
var caption
var vp
var message
var cursor
var elapsed=0.0
var generation=0

func draw(app):
	if exporting: leave()
	prepare(app)
	picker(75)
	var side=minf(w-32,h-486)
	vp=SubViewport.new()
	vp.size=Vector2i(480,480)
	vp.disable_3d=true
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	p.add_child(vp)
	var output=ui.place(p,TextureRect.new(),(w-side)/2,130,side,side)
	output.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	output.texture=vp.get_texture()
	scene=ui.stage(vp,0,0,420,420)
	scene.scale=Vector2.ONE*480/420
	actor=scene.put(person,210,368,265)
	backdrop(set_id)
	camera=scene.vp.get_child(0)
	actor.animate().paused=true
	caption=ui.label(vp,"",10,406,460,62,24,ui.WHITE)
	caption.add_theme_color_override("font_outline_color",Color("221a35"))
	caption.add_theme_constant_override("outline_size",7)
	var y=139+side
	row(["1    0–3 s","2    3–6 s","3    6–9 s"],y,select_cut,idx)
	cursor=ui.panel(p,16,y+48,5,4,ui.RED,2)
	var cut=cuts[idx]
	ui.field(p,cut.text,"Dialogue de ce plan",16,y+62,w-32,func(v): cut.text=v; caption.text=v,30)
	row([Motion.NAMES[cut.clip]+"  ›",["Fixe","Travelling","Zoom"][cut.camera]+"  ›"],y+113,change)
	button("Décor   ·   "+ui.SET_NAMES[set_id]+"   ›",y+169,change.bind(2))
	message=title("3 plans   ·   9 secondes   ·   sans son",y+222,14)
	row(["Lecture","Exporter MP4"],h-67,start,1)
	sample(idx*SHOT*FPS+18)

func change(i):
	if playing: return
	if i==0: cuts[idx].clip=(cuts[idx].clip+1)%Motion.NAMES.size()
	if i==1: cuts[idx].camera=(cuts[idx].camera+1)%3
	if i==2: set_id=(set_id+1)%4
	refresh()

func select_cut(i):
	if playing: return
	idx=i
	refresh()

func sample(n):
	var cut=cuts[int(n/(SHOT*FPS))]
	var t=(n%(SHOT*FPS))/float(SHOT*FPS-1)
	actor.motion.sample(cut.clip,t)
	camera.size=4.2-(1.26*smoothstep(0,1,t) if cut.camera==2 else (0.72 if cut.camera==1 else 0.0))
	camera.position.x=0.49*(2*t-1) if cut.camera==1 else 0.0
	caption.text=cut.text
	cursor.size.x=maxf(3,(w-32)*(n+1)/(cuts.size()*SHOT*FPS))

func start(i):
	if playing: return
	if i and not ui.native: return ui.toast("L’export MP4 nécessite Android")
	exporting=i==1
	playing=true
	frame=0
	elapsed=0
	generation+=1
	for b in p.get_children():
		if b is Button and b.position.y>66: b.disabled=true
		if b is LineEdit: b.editable=false
	if exporting: export_frame(generation)

func export_frame(token):
	sample(frame)
	message.text="Encodage sur l’appareil   ·   %d %%"%int(100*frame/(cuts.size()*SHOT*FPS))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if token!=generation or not exporting: return
	var bytes=vp.get_texture().get_image().save_jpg_to_buffer(0.94)
	ui.native.movieframe(generation,frame,Marshalls.raw_to_base64(bytes),frame+1==cuts.size()*SHOT*FPS)

func receive(kind,value):
	if not exporting or int(value)!=generation: return
	if kind=="extra_next":
		frame+=1
		export_frame(generation)
	elif kind in ["extra_movie","extra_failed"]:
		exporting=false
		playing=false
		refresh()
		if kind=="extra_failed": ui.toast("Encodage indisponible sur cet appareil")

func tick(dt):
	if not playing or exporting: return
	elapsed+=dt
	frame=floori(elapsed*FPS)
	if frame>=cuts.size()*SHOT*FPS:
		playing=false
		refresh()
	else:
		sample(frame)
		message.text="Lecture   ·   %.1f / 9 s"%elapsed

func leave():
	if exporting: ui.native.cancelmovie(generation)
	generation+=1
	playing=false
	exporting=false
