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
	if not ok:
		failures.append(msg)
		printerr(msg)

func shot(file):
	await create_timer(0.23).timeout
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		check(root.get_visible_rect().grow(1).encloses(rect),[file,b.text,rect])
		check(minf(b.size.x,b.size.y)>=40,[file,b.text,"size"])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func click(at):
	for down in [true,false]:
		var e=InputEventMouseButton.new()
		e.pressed=down
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
		Input.parse_input_event(e)
		await process_frame

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.people.clear()
	for i in 5:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.db.points=18
	ui.go("Accueil")
	await process_frame
	for tile in ui.page.find_children("*","Button",true,false):
		if tile.accessibility_name=="Ma Plaza":
			await click(tile.get_global_rect().get_center())
			break
	check(ui.route=="Ma Plaza","home tile")
	var life=ui.life
	await shot("plaza")
	var camera=life.decor.cam
	var at=camera.transform
	await click(life.hit[0].get_global_rect().get_center())
	check(life.focused==0,"select actor by touch")
	life.move(1)
	check(camera.position.distance_to(at.origin)>3 and life.scene.material==null,"focus settles without blur")
	await shot("closer")
	ui.navigate_back()
	life.move(1)
	check(life.focused==-1 and camera.transform.is_equal_approx(at),"back restores camera")
	await click(life.lens.toggle.get_global_rect().get_center())
	life.move(1)
	check(life.lens.active,"lens touch")
	var before=life.frame_aim.x
	await click(life.lens.arrows[1].get_global_rect().get_center())
	life.move(0.35)
	check(life.frame_aim.x>before,"pan east")
	life.lens.magnify(1)
	life.move(0.4)
	await shot("lens")
	# Sweep past both edges of the camera even when the residents stand still.
	var checked_edge=false
	for step in range(-10,11):
		life.lens.center=Vector2(step*0.37,0.3)
		life.lens.eased_center=life.lens.center
		life.move(0)
		var bounds=Rect2(Vector2.ZERO,life.scene.size)
		for target in life.hit:
			if not target.visible: continue
			var rect=target.get_rect()
			if rect.position.x<1 or rect.end.x>bounds.end.x-1: checked_edge=true
			check(bounds.grow(0.01).encloses(rect) and minf(rect.size.x,rect.size.y)>=40,"clamped touch area")
	check(checked_edge,"edge covered")
	ui.navigate_back()
	life.move(1)
	check(not life.lens.active and camera.transform.is_equal_approx(at),"lens back")
	var sim=life.walks
	sim.random.seed=122
	sim.arrival_grace=0
	for i in 200: sim.advance(0.1,life.scene,life.crowd)
	check(sim.meetings>0 and sim.pos[0]!=sim.home[0],"residents walk and meet")
	for at_pos in sim.pos: check(sim.clear(at_pos),"no obstruction")
	ui.db.settings.motion=false
	life.expand()
	life.meet(1)
	check(life.zoom==1 and not life.scene.material,"reduced motion")
	ui.navigate_back()
	await shot("square")
	ui.navigate_back()
	ui.db.settings.motion=true
	ui.go("Maison")
	life.change_room(1,2)
	await shot("room")
	ui.go("Caractère")
	life.set_trait(85,1)
	ui.save()
	var saved=ui.Store.load_db()
	check(saved.people[0].stats.room1==2 and saved.people[0].stats.trait1==85,"apartment and personality persistence")
	ui.go("Journal")
	await shot("news")
	ui.go("Collection")
	life.buy(0,{})
	check(life.balance()==15 and ui.db.points==18,"balance and lifetime unlocks")
	ui.go("Fusion")
	var c=ui.modules.Fusion
	check(c.blend(ui.demo(0),ui.demo(1),100,1).hair==ui.demo(1).hair,"inheritance")
	await shot("mix")
	ui.go("Poses")
	c.adjust(117,0)
	c.adjust(83,6)
	c.pose_action(1)
	c.pose_action(0)
	c.recall(0)
	check(c.pose[0]==117 and c.pose[6]==83,"pose recall")
	c.pose_action(2)
	check(is_equal_approx(ui.scene.actors[0].arms[0].rotation.z,deg_to_rad(-117)),"studio pose")
	ui.go("Cinéma")
	var film=ui.modules["Cinéma"]
	film.start(0)
	film.tick(4.0)
	check(film.playing and film.caption.text==film.cuts[1].text,"timeline")
	film.tick(5.1)
	await shot("cinema")
	ui.open_dressing()
	ui.go("Couture")
	var seam=ui.modules.Couture
	seam.alter(1,"collar")
	seam.alter(2,"sleeve")
	var img=Image.create(90,120,false,Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.fill_rect(Rect2i(30,60,30,30),Color.RED)
	var png=Marshalls.raw_to_base64(img.save_png_to_buffer())
	seam.receive("extra_fabric",png)
	check(ui.closet.avatar.outfit.art.length()==144,"image stamp")
	var look=ui.D.Outfit.snapshot(ui.closet.avatar)
	ui.closet.finish(false)
	ui.received("extra_look","LOOK1:"+Marshalls.raw_to_base64(JSON.stringify(look).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)))
	check(seam.incoming and seam.look==look,"look QR")
	seam.accept()
	check(ui.db.looks[0]==look,"look accepted")
	ui.go("Console2Mii")
	var reader=ui.modules.Console2Mii
	reader.category=2
	reader.receive("extra_screen",png)
	check(reader.candidate==7 and reader.draft.hair==reader.Guide.WII_HAIR[7],"cell detection")
	reader.apply_cell(3)
	check(reader.draft.hair==reader.Guide.WII_HAIR[3],"cell correction")
	reader.category=0
	reader.receive("extra_screen",png)
	check(reader.draft.custom.has("skin"),"portrait colors")
	var f=ui.face_creator
	f.start(ui)
	var metrics={"skin":"#d6a57a","hair":"#654831","iris":"#372314","ratio":1.19,"jaw":0.83,"eyes":0.2,"gap":0.25,"opening":0.07,"brow":0.11,"nose":0.27,"mouth":0.46,"smile":0.02,"teeth":0.06,"hairStyle":"crop"}
	f.variants(ui,metrics)
	f.frozen=[1]
	f.combining=true
	metrics.hairStyle="bare"
	f.variants(ui,metrics)
	f.choose(ui,2)
	check(f.result.hair==67 and f.samples.size()==2 and f.candidates.size()==3,"multi-view lock")
	await shot("variants")
	f.leave(ui)
	ui.go("Mèmes")
	var m=ui.modules["Mèmes"]
	m.create()
	m.answers=["Test","Test","B","C"]
	m.save_level()
	check(m.pack.is_empty(),"duplicate answers")
	m.answers[0]="A"
	m.save_level()
	m.options(0)
	check(m.state=="play" and m.order.size()==4,"custom pack")
	m.answer(0)
	await shot("level")
	check(ui.Store.load_db().levels.size()==1,"pack restoration")
	ui.go("PlazaPass")
	var exchange=ui.modules.PlazaPass
	exchange.include_levels=true
	exchange.state="active"
	exchange.receive("extra_card",exchange.payload())
	check(exchange.incoming.levels.size()==1 and exchange.incoming.avatar.raw=="","plaza card")
	exchange.accept()
	check(ui.db.people.size()==6 and ui.db.levels.size()==2,"accept")
	ui.go("Qui est-ce ?")
	var g=ui.modules["Qui est-ce ?"]
	for k in 3: g.ask(k)
	check(not g.secret in g.excluded,"candidate remains")
	g.guess(g.secret)
	ui.go("Mii Party")
	for id in 5:
		g.start(id)
		g.begin()
		g.tick(0.1)
		if id==1: await shot("bowling")
		for n in 5:
			match id:
				0:
					g.clock=g.goal-0.31
					g.answer(0)
					for j in 4: g.tick(0.1)
				1: g.answer(0)
				2: g.answer(g.target)
				3,4:
					g.clock=g.goal+0.02
					g.answer(g.target)
			g.tick(1)
		check(g.state=="results" and g.scores.size()==1,"party "+str(id))
	g.reset()
	g.count(1)
	g.start(2)
	g.begin()
	for j in 5:
		g.answer(g.target)
		g.tick(1)
	check(g.turn==1 and g.state=="ready","pass the phone")
	ui.go("Collection")
	var earned=ui.db.points
	life.claim()
	life.claim()
	check(ui.db.points==earned+2,"once daily")
	ui.soundtrack.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.7).timeout
	print("Plaza 1.3.9 failures: ",failures)
	quit(0 if failures.is_empty() else 1)
