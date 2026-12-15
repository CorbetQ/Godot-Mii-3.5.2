extends SceneTree
# Optional repeatable audit, also runnable against last release's exported pack.
var ui
var folder=OS.get_environment("PLAZA_CAPTURES")
var result={}
var errors=[]
func _initialize():
	if not folder or OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func settle():
	for i in 4: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw

func screen(id):
	await settle()
	var total=0
	var unnamed=0
	var small=0
	var labels=0
	for n in ui.page.find_children("*","Control",true,false):
		if not n.is_visible_in_tree() or n.get_viewport()!=root: continue
		if n is BaseButton or n is LineEdit or n is Slider:
			total+=1
			if n.accessibility_name.strip_edges()=="": unnamed+=1
			if minf(n.size.x,n.size.y)<40: small+=1
		if n is Label and n.text and n.get_theme_font_size("font_size")<15: labels+=1
	result[id]={"controls":total,"unnamed":unnamed,"small":small,"labels_under_15":labels}
	root.get_texture().get_image().save_png(folder.path_join(id+".png"))
	print(id," ",result[id])

func timing(id,v):
	await settle()
	var dt=[]
	for i in 28:
		var t=Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i>=4: dt.append((Time.get_ticks_usec()-t)/1000.0)
	dt.sort()
	var tris=0
	var count=0
	for n in v.vp.find_children("*","MultiMeshInstance3D",true,false):
		if not n.multimesh: continue
		var m=n.multimesh
		count+=m.instance_count
		var a=m.mesh.surface_get_arrays(0)
		tris+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3*m.instance_count
	var mats={}
	var geometry=0
	var masks=0
	for n in v.vp.find_children("*","MeshInstance3D",true,false):
		if not n.mesh: continue
		mats[n.material_override]=true
		for i in n.mesh.get_surface_count():
			var a=n.mesh.surface_get_arrays(i)
			geometry+=(a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX]!=null else a[Mesh.ARRAY_VERTEX].size())/3
	for n in v.vp.find_children("*","SubViewport",true,false):
		masks+=n.size.x*n.size.y
	result[id]={"median_ms":dt[12],"p95_ms":dt[22],"instances":count,"triangles_instanced":tris,"triangles_singles":geometry,"materials_singles":mats.size(),"mask_px":masks,"size":str(v.vp.size),"draws":v.vp.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}
	print(id," ",result[id])

func run():
	seed(101)
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	ui.db.settings.quality=1
	ui.go("Accueil")
	await screen("welcome")
	for i in 5: add_demo(i)
	ui.selected=1
	ui.go("Accueil")
	await screen("home")
	await timing("idle",ui.view)
	ui.db.settings.dark=true
	ui.go("Accueil")
	await screen("night")
	ui.db.settings.dark=false
	for route in ["Créer","Bibliothèque","Fiche","Partage","Outils","Réglages","Arcade","Studio photo","Ma Plaza"]:
		ui.go(route)
		await screen(route)
	await timing("square5",ui.life.scene)
	ui.life.meet(0)
	await screen("zoom")
	ui.go("Accueil")
	ui.new_avatar("Tom",ui.demo(1))
	await screen("editor")
	ui.open_dressing()
	await screen("outfit")
	ui.go("Accueil")
	ui.db.settings.motion=true
	ui.go("Accueil")
	await timing("live",ui.view)
	ui.db.settings.motion=false
	for i in range(5,500): add_demo(i)
	ui.go("Ma Plaza")
	for i in 260:
		if ui.life.crowd.count==500: break
		await process_frame
	if ui.life.crowd.count!=500: errors.append("crowd")
	await screen("city")
	await timing("square500",ui.life.scene)
	# Start a fresh scene for moving residents. Keep measurements separate
	# from both atlas baking and camera motion during arrivals.
	ui.db.settings.motion=true
	ui.go("Ma Plaza")
	for i in 420:
		if ui.life.crowd.count==500: break
		await process_frame
	if ui.life.crowd.count!=500: errors.append("animated crowd")
	await timing("moving500",ui.life.scene)
	ui.db.settings.motion=false
	ui.go("Réglages")
	var scene=ui.stage(ui.page,0,0,800,540)
	scene.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	scene.vp.transparent_bg=false
	scene.vp.get_child(0).environment.background_color=Color("e9eef8")
	for i in 3:
		var d=ui.demo([0,1,4][i])
		if i==0: d.shirt=6
		if i==1:
			d.shirt=8
			d.outfit.shoe=5
		if i==2:
			d.glasses=2
			d.beard=4
			d.shirt=2
			d.outfit.shoe=1
			d.pose=1
		scene.put(d,135+i*264,498,415,-0.23+i*0.22)
	await settle()
	scene.texture.get_image().save_png(folder.path_join("models.png"))
	await timing("models3",scene)
	var f=FileAccess.open(folder.path_join("measurements.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"  ")+"\n")
	f.close()
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.7).timeout
	print("Audit failures: ",errors)
	quit(0 if not errors else 1)

func add_demo(i):
	var d=ui.demo(i%8)
	d.merge({"stats":{},"fav":i==1,"trash":false,"group":""},true)
	ui.db.people.append(d)
