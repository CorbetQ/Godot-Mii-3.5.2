extends SceneTree
# Same scene and camera for the exported reference and candidate APKs.
# PLAZA_CAPTURES points to an isolated output directory.
var app
var stage
var fabrics={}
var reference=false
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func subject(kind):
	var d=app.demo(0)
	match kind:
		"chestnut","dusk","small","warm":
			d.custom={"hair_color":"884428","brow_color":"5f2d1f"}
		"fringe","inclined","side":
			d.hair=101
			d.custom={"hair_color":"884428","brow_color":"5f2d1f"}
		"silver":
			d=app.demo(4)
			d.hair=1
			d.glasses=1
			d.beard=5
			d.stache=1
			d.eye=2
			d.brow=7
			d.custom={"hair_color":"f4efe3","brow_color":"fff8ef","beard_color":"ede8df","iris":"4356a3"}
		"copper":
			d=app.demo(4)
			d.beard=3
			d.hair=33
			d.stache=2
			d.custom={"hair_color":"7e3922","beard_color":"88442c","brow_color":"7f3822","iris":"4e7a58"}
		"ebony":
			d=app.demo(1)
			d.accessory=1
			d.custom={"hair_color":"22191e","iris":"553223"}
		"coat","hat","shoes":
			d=app.demo(3)
			d.eye=25
			d.outfit.merge({"weave":3,"layer":1,"neck":2,"outer":"6c3727","trim":"edc468","top":"246e68","pants":"344365","shoe":8,"feet":"814832","sole":"262537","lace":"efca86"},true)
			if kind=="hat": d.outfit.hat=2
		"cotton","denim","wool","leather":
			d=app.demo(2)
			d.outfit.weave=["cotton","denim","wool","leather"].find(kind)
			d.outfit.top="3668a4"
		"print":
			d.outfit.art=app.D.Outfit.pattern(1)
			d.outfit.top="814675"
			d.outfit.weave=2
		"blond":
			d=app.demo(2)
			d.custom={"hair_color":"eac57b","brow_color":"99734a","iris":"477b86"}
	return d

func setup(kind):
	stage.clear()
	var cam=stage.vp.get_child(0)
	cam.position=Vector3(0,0,20)
	cam.size=4
	var d=subject(kind)
	var actor=stage.put(d,200,372,346,0.0)
	var dir=-0.26
	if kind in ["copper","ebony"]: dir=0.36
	if kind in ["silver","small","fringe","inclined"]: dir=0.0
	if kind=="side": dir=0.68
	if kind=="inclined": actor.head.rotation=Vector3(0.57,-0.13,-0.39)
	actor.rotation.y=dir
	match kind:
		"cotton","denim","wool","leather","coat","print":
			cam.position.y=actor.chest.get_node("Jersey").to_global(Vector3(0,0.678,0)).y
			cam.size=actor.scale.y*(1.07 if kind=="coat" else 0.79)
		"shoes":
			cam.position.y=actor.position.y+actor.scale.y*0.19
			cam.size=actor.scale.y*0.682
		"small","inclined": stage.fit_full_body(actor,13)
		_: stage.fit_portrait(actor)
	var lamp=stage.vp.get_child(1)
	lamp.light_color=Color("fff6e7")
	lamp.rotation_degrees=Vector3(-35,-31,0)
	if kind=="dusk":
		lamp.light_color=Color("c3d5ff")
		lamp.rotation_degrees=Vector3(-24,43,0)
	elif kind=="warm":
		lamp.light_color=Color("ffb578")
		lamp.rotation_degrees=Vector3(-26,38,0)
	return actor

func check_tiles():
	var palette=load("res://scripts/palette.gd")
	for tile in [palette.STRANDS,palette.PORES,palette.THREAD,palette.TWILL,palette.KNIT,palette.HIDE]:
		var data=tile.get_image()
		if data.get_size()!=Vector2i(256,256) or not data.has_mipmaps():
			failures.append("LOD "+tile.resource_path)
		var sample=data.get_pixel(43,94)
		if sample.a>=1.0 or sample.a<=0.0: failures.append("roughness "+tile.resource_path)
	var flecks=palette.FLECKS.get_image()
	if flecks.get_size()!=Vector2i(128,128) or not flecks.has_mipmaps():
		failures.append("highlight mipmaps")
	var normal=palette.paint(Color.RED,palette.Finish.HAIR)
	var tucked=palette.paint(Color.RED,palette.Finish.HAIR,false,false,true)
	if normal==tucked or normal!=palette.paint(Color.RED,palette.Finish.HAIR):
		failures.append("shared material variants")

func inspect_shot(kind,actor,pic):
	# An empty head, a failed shader or a solid fallback must fail the suite.
	if pic.get_pixel(pic.get_width()*2/5,pic.get_height()/2).is_equal_approx(pic.get_pixel(0,0)):
		failures.append("empty "+kind)
	if reference: return
	if kind in ["cotton","denim","wool","leather"]:
		var panel=pic.get_region(Rect2i(263,205,151,192))
		var code=hash(panel.get_data())
		if fabrics.has(code): failures.append("same finish "+kind)
		fabrics[code]=true
		var m=actor.chest.get_node("Jersey").get_child(0).material_override
		var sleeve=actor.arms[0].get_child(0).material_override
		if m.get_shader_parameter("tile")!=sleeve.get_shader_parameter("tile"):
			failures.append("sleeve "+kind)
		actor.flex(0,0.6)
		var joint=actor.arms[0].get_child(0).material_override
		if joint==sleeve or not is_equal_approx(joint.get_shader_parameter("flexion"),0.6):
			failures.append("articulated sleeve "+kind)
	if kind=="fringe":
		# Soft sheen on the fringe, no clipped white band.
		var arc=0.0
		for x in range(265,325):
			arc+=pic.get_pixel(x,139).g-pic.get_pixel(x,83).g
		arc*=255.0/60
		if arc<15 or arc>65: failures.append("fringe "+str(arc))
		var bright=local_contrast(pic,128)
		var shadow=local_contrast(pic,78)
		print("Fringe grain, highlight / shade ",bright," / ",shadow)
		if bright<0.7 or bright>7.5 or shadow>0.8 or shadow>=0.48*bright:
			failures.append("grain outside highlight")

func local_contrast(pic,y0):
	var total=0.0
	for y in range(y0,y0+16):
		for x in range(265,324):
			total+=absf(pic.get_pixel(x,y).g-pic.get_pixel(x+1,y).g)
	return total*255.0/(16*59)

func shot(kind,edge):
	stage.vp.size=Vector2i(edge,edge)
	var actor=setup(kind)
	for _n in 3: await process_frame
	await RenderingServer.frame_post_draw
	var pic=stage.vp.get_texture().get_image()
	if pic.get_width()!=edge or actor.head.get_child(0).lids.size()!=2: failures.append(kind)
	inspect_shot(kind,actor,pic)
	if folder and pic.save_png(folder.path_join(kind+".png"))!=OK: failures.append("PNG "+kind)

func timed(kind):
	stage.vp.size=Vector2i(640,640)
	var actor=setup(kind)
	var times=[]
	var last=0
	for i in 45:
		actor.rotation.y=-0.44+0.02*i
		await RenderingServer.frame_post_draw
		var now=Time.get_ticks_usec()
		if i>=9: times.append((now-last)*0.001)
		last=now
	times.sort()
	print("BENCH ",kind," ",times[18]," ",times[34]," ",stage.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	app.db.settings.music=false
	app.db.settings.motion=false
	app.go("Réglages")
	app.hide()
	stage=load("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.setup(400,400,1.65)
	stage.mask_side=768
	stage.vp.transparent_bg=false
	stage.vp.get_child(0).environment.background_color=Color("e7eff8")
	stage.vp.get_child(0).environment.background_mode=Environment.BG_COLOR
	stage.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	Engine.max_fps=0
	print("MATERIALS ",ProjectSettings.get_setting("application/config/version")," ",RenderingServer.get_video_adapter_name())
	reference=ProjectSettings.get_setting("application/config/version")=="2.0.0"
	if not reference: check_tiles()
	var mode=OS.get_environment("PLAZA_COMPARE")
	if mode=="bench":
		for kind in ["chestnut","silver","denim","coat"]: await timed(kind)
	else:
		var list=["fringe","inclined","side","chestnut","silver","copper","ebony","blond","hat","cotton","denim","wool","leather","coat","shoes","print","warm","dusk","small"]
		for kind in list:
			if not mode or kind in mode.split(","): await shot(kind,256 if kind=="small" else 672)
	app.soundtrack.stop()
	app.queue_free()
	stage.queue_free()
	await create_timer(0.35).timeout
	print("Materials failures: ",failures)
	quit(0 if not failures else 1)
