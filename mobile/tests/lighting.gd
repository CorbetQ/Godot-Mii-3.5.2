extends SceneTree

var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok: failures.append(msg)

func settle():
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw

func save_frame(name,pic):
	if folder: pic.save_png(folder.path_join("light-"+name+".png"))

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	ui.db.settings.occlusion=true
	ui.db.settings.quality=1
	ui.db.settings.clock=1
	ui.db.settings.weather=1
	ui.db.people.clear()
	for i in 8:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		if i==0:
			d.hair=78
			d.custom={"hair_color":"8f4223","brow_color":"5f2d1f"}
		ui.db.people.append(d)
	ui.selected=0
	ui.db.selected=0
	ui.db.points=20
	ui.go("Accueil")
	await settle()
	var portrait=ui.view.lighting
	check(portrait.profile=="Verrière" and portrait.key.shadow_enabled,"home lighting")
	var direction=portrait.key.rotation
	save_frame("accueil",root.get_texture().get_image())
	ui.go("Bibliothèque")
	for step in 160:
		await process_frame
		if not ui.baking and not ui.load_queue: break
	await settle()
	check(ui.shelf.get_child_count()==8 and ui.thumbs.size()>=8,"library baking")
	save_frame("bibliotheque",root.get_texture().get_image())

	# A second active world must not alter the light of a portrait being baked.
	var other=ui.stage(root,-500,-500,155,155,0)
	var setup=other.lighting
	check(setup.profile=="Verrière" and setup.key.rotation.is_equal_approx(direction),"default portrait")
	check(not setup.key.shadow_enabled,"economy portrait")
	ui.go("Studio photo")
	ui.cast.clear()
	ui.add_actor(ui.db.people[0])
	var seen={}
	for id in 6:
		for mode in 3:
			ui.scene_id=id
			ui.lighting=mode
			ui.render_scene()
			var rig=ui.scene.lighting
			var state=[rig.key.rotation,rig.key.light_color,rig.key.light_energy,rig.rim.light_color]
			check(not seen.has(hash(state)),str("duplicate set ",id,"/",mode))
			seen[hash(state)]=true
			check(rig.key.shadow_enabled and not rig.rim.shadow_enabled,"single shadow map")
			if id==2 or (id==5 and mode==0):
				await settle()
				var frame=ui.scene.vp.get_texture().get_image()
				check(frame.get_pixelv(frame.get_size()/2).a>0.95,"photo body")
				if id==5: check(frame.get_pixel(1,1).a==0.0,"transparent background")
				save_frame("photo-%d-%d"%[id,mode],frame)
	check(setup.key.rotation.is_equal_approx(direction),"independent viewport")
	other.queue_free()
	ui.go("Ma Plaza")
	var life=ui.life
	var city=life.city
	var sun=life.scene.lighting.key
	await settle()
	var midday=sun.light_energy
	var start=sun.rotation
	save_frame("midi",life.scene.vp.get_texture().get_image())
	ui.db.settings.clock=2
	city.update_light()
	check(sun.light_color.b<0.85 and not start.is_equal_approx(sun.rotation),"sunset")
	await settle()
	save_frame("soir",life.scene.vp.get_texture().get_image())
	ui.db.settings.clock=3
	city.update_light()
	check(sun.light_energy<midday and sun.light_color.b>sun.light_color.r,"night")
	await settle()
	save_frame("nuit",life.scene.vp.get_texture().get_image())
	var opacity=sun.shadow_opacity
	ui.db.settings.weather=2
	city.update_light()
	check(sun.shadow_opacity<opacity,"rain")
	check(life.crowd.resident_tint!=Color.WHITE and life.crowd.batches.size()>0,"distant residents")
	for batch in life.crowd.batches:
		check(batch.material_override.get_shader_parameter("scene_tint").is_equal_approx(life.crowd.resident_tint),"tint sync")
	print("Lighting failures: ",failures)
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	quit(0 if not failures else 1)
