extends RefCounted

const Writer=preload("res://scripts/model_glb.gd")
const TAB=6
const MIME="model/gltf-binary"
var ui
var actor
var neutral=false
var busy=false
var failed=false
var angle=0.0
var file
var output=PackedByteArray()
var controls=[]
var caption
var serial=0

func open(app):
	ui=app
	neutral=false
	angle=0
	ui.select_share(TAB)

func leave():
	serial+=1
	failed=false
	busy=false
	controls.clear()
	actor=null
	output=PackedByteArray()

static func filename(title):
	# The Android bridge accepts only ASCII letters, digits and separators.
	var stem=""
	var accents="àâäçéèêëîïôöùûüÿ"
	for ch in title:
		var j=accents.find(ch.to_lower())
		if j>=0: stem+="aaaceeeeiioouuuy"[j]
		elif ch.to_lower() in "abcdefghijklmnopqrstuvwxyz0123456789" and ch.unicode_at(0)<128: stem+=ch
		elif stem and not stem.ends_with("-"): stem+="-"
	stem=stem.trim_suffix("-")
	return "Mii-"+(stem if stem else "Plaza")+".glb"

func draw(app,source):
	ui=app
	var d=source.duplicate(true)
	if neutral:
		d.pose=0
		d.erase("meme_id")
	var p=ui.page
	var w=ui.W-32
	var h=ui.H-488
	var foot=140+h
	file=filename(d.name)
	var preview=ui.panel(p,16,140,w,h,ui.card,19,3,1)
	preview.clip_contents=true
	ui.paint(preview,"portrait_stage",5,5,w-10,h-10)
	var view=ui.stage(preview,0,0,w,h)
	view.mask_side=1024
	actor=view.put(d,w/2,h-12,h-28)
	view.fit_full_body(actor,14)
	actor.rotation.y=angle
	preview.mouse_filter=Control.MOUSE_FILTER_STOP
	preview.gui_input.connect(rotate_model)
	ui.panel(preview,13,13,67,32,ui.card,16)
	ui.label(preview,"GLB",13,13,67,32,16,ui.ink)
	for i in 2:
		var b=ui.btn(preview,"‹" if i==0 else "›",12 if i==0 else w-58,h/2-24,46,48,turn.bind((i*2-1)*PI/4),ui.card,ui.ink,24,23)
		b.accessibility_name="Tourner à gauche" if i==0 else "Tourner à droite"
	var front=ui.btn(preview,"Face",w-82,h-49,69,41,turn.bind(0),ui.card,ui.ink,15,19)
	front.accessibility_name="Revenir de face"
	ui.label(p,d.name+"   ·   Modèle 3D",16,foot+5,w,35,21,ui.ink)
	var col=(w+10)/2
	for i in 2:
		controls.append(ui.tab(p,["Pose du Mii","Bras baissés"][i],16+col*i,foot+47,col-10,46,set_pose.bind(i==1),neutral==(i==1)))
	caption=ui.label(p,"Modèle fixe avec tenue, accessoires et textures",16,foot+101,w,32,16,ui.ink,false)
	controls.append(ui.btn(p,"Enregistrer",16,foot+145,col-10,54,send.bind("save"),ui.accent,ui.WHITE,18,16))
	controls.append(ui.btn(p,"Partager",16+col,foot+145,col-10,54,send.bind("share"),ui.card,ui.ink,18,16))
	ui.btn(p,"Retour au partage",16,foot+211,w,46,ui.select_share.bind(0),ui.card,ui.ink,16,15)

func turn(delta):
	angle=wrapf(angle+delta,-PI,PI) if delta else 0
	actor.rotation.y=angle

func rotate_model(event):
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		if event.relative.x: turn(event.relative.x*0.012)

func set_pose(value):
	if value==neutral: return
	neutral=value
	ui.go("Partage")

func send(op):
	if busy or not is_instance_valid(actor): return
	if output.is_empty():
		failed=false
		busy=true
		var token=serial
		for b in controls: b.disabled=true
		caption.text="Préparation des textures…"
		var writer=Writer.new()
		writer.prepare(actor)
		# Let the nested viewports render before reading the face and UV maps.
		for frame in 2:
			await RenderingServer.frame_post_draw
			if token!=serial or not is_instance_valid(actor): return
		caption.text="Assemblage du modèle…"
		await ui.get_tree().process_frame
		if token!=serial or not is_instance_valid(actor): return
		output=writer.capture(actor)
		for vp in writer.maps.maps.values(): vp.queue_free()
		for b in controls: b.disabled=false
		busy=false
		if output.is_empty():
			failed=true
			ui.soundtrack.sfx.event("failure")
			caption.text="Export impossible. "+writer.problem
			return
		caption.text="%s   ·   %d triangles   ·   %d Kio"%[file,writer.triangles,ceili(output.size()/1024.0)]
	ui.deliver(file,output,MIME,op)
