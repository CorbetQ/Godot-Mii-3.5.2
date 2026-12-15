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

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.people.clear()
	for i in 12:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.db.points=13
	ui.db.people[11].trash=true
	ui.db.people[9].group="Dimanche"
	var social=ui.duo.Social
	var legacy="bond_"+str(ui.db.people[2].name.hash())
	ui.db.people[0].stats[legacy]=6
	ui.db=ui.Store.restore(JSON.stringify(ui.db))
	check(social.bonus(ui.db,0,2)==6 and social.bonus(ui.db,10,0)==6,"legacy namesakes")
	check(not legacy in ui.db.people[0].stats,"legacy key migrated")
	check(not social.pair(ui.db,0,11) and not social.pair(ui.db,1,1),"invalid pair")
	ui.go("Journal")
	for b in ui.page.find_children("*","Button",true,false):
		if b.text=="Souvenirs":
			b.pressed.emit()
			break
	check(ui.route=="Souvenirs","first launch journal")
	ui.navigate_back()
	check(ui.route=="Journal","journal return")
	ui.go("Ma Plaza")
	var life=ui.life
	var duo=ui.duo
	life.meet(2)
	life.move(1)
	check(life.invite.visible,"invite on zoom")
	life.visit_neighbor()
	check(ui.route=="Entre amis" and duo.other==2 and duo.scene.actors.size()==2,"visit from plaza")
	await create_timer(1.12).timeout
	check(is_equal_approx(duo.pair_actors[1].position.x,0.92),"guest arrival")
	await shot("duo")
	duo.interact(1)
	await shot("dance")
	var score=life.affinity_for(ui,0,2)
	check(score==life.affinity_for(ui,2,0) and social.bonus(ui.db,0,2)==21,"mutual bond")
	check(not social.record(ui,2,0,2) and ui.db.moments.size()==3,"daily replay")
	check(social.bonus(ui.db,0,10)==6,"different namesakes")
	ui.db.people[10].name="Oscar"
	check(social.bonus(ui.Store.restore(JSON.stringify(ui.db)),0,10)==6,"rename")
	check(not "friend_" in ui.Store.encode(ui.db.people[0]),"private data")
	duo.memories()
	await shot("moments")
	duo.filter_log(0)
	ui.navigate_back()
	check(duo.other==2 and ui.route=="Entre amis","duo return")
	duo.pick_another()
	await shot("neighbors")
	duo.page_by(1)
	check(duo.index==1,"pagination")
	duo.search("DImANche")
	check(duo.index==0 and duo.results.get_child_count()==4,"search group")
	duo.select(2)
	duo.outside(0)
	check(ui.cast.size()==2 and ui.cast[1].d.name==ui.db.people[2].name,"photo pair")
	await shot("studio_duo")
	duo.open(ui,2,"Maison")
	duo.outside(2)
	var game=ui.modules["Mii Party"]
	check(game.team==[0,2] and is_same(game.player(1),ui.db.people[2]),"duel players")
	game.start(2)
	for player in 2:
		game.begin()
		for round_number in 5:
			game.answer(game.target)
			game.tick(1)
	check(game.state=="results" and game.scores==[500,500] and ui.db.moments[0][0]==6,"completed duel")
	await shot("duel")
	duo.open(ui,2,"Caractère")
	duo.outside(1)
	var film=ui.modules["Cinéma"]
	check(film.guest==2 and film.scene.actors.size()==2,"dual cast")
	await shot("duofilm")
	film.choose_cast(1)
	film.move_cast(1)
	await shot("casting")
	film.filter_cast("Dimanche")
	film.pick(9)
	film.choose_move(1)
	await shot("gestures")
	film.set_move(21)
	film.select_cut(1)
	film.change(1)
	film.cuts[1].text="Coucou !"
	film.start(0)
	film.tick(4.0)
	check(film.background==3 and film.caption.text=="Coucou !","second set")
	film.back()
	check(not film.playing and not duo.completed(3),"cancel playback")
	film.start(0)
	film.tick(9.2)
	check(not film.playing and ui.db.moments[0][0]==5,"finished film")
	film.show_mode("projects")
	film.project_name="Une journée au parc"
	film.manage(0,1)
	await shot("projects")
	film.cuts[0].reply=10
	film.manage(0,1)
	check(film.mode=="replace" and ui.db.films[0].cuts[0].reply==21,"confirm replace")
	film.back()
	ui.db=ui.Store.load_db()
	check(ui.db.films[0].guest==9 and ui.db.films[0].title=="Une journée au parc","reload")
	ui.db.people[9].trash=true
	film.manage(0,0)
	check(film.mode=="projects","missing actor")
	ui.db.people[9].trash=false
	film.manage(0,0)
	check(film.cuts[0].reply==21 and film.cuts[1].text=="Coucou !","reopen project")
	var bad=ui.db.duplicate(true)
	bad.films[0].cuts[2].clip=555
	bad.moments=[null,[1,2],["1",1,2,20260101],[0,2,22222,20260101]]
	var clean=ui.Store.restore(JSON.stringify(bad))
	check(clean.films[0].is_empty() and clean.moments.is_empty() and clean.people.size()==12,"ignore malformed extras")
	film.show_mode("projects")
	film.manage(0,2)
	check(film.mode=="erase" and not ui.db.films[0].is_empty(),"confirm removal")
	film.store_slot()
	check(ui.Store.load_db().films[0].is_empty(),"delete project")
	ui.go("Défis")
	for i in 5: check(duo.completed(i),"challenge "+str(i))
	await shot("quests")
	var total=ui.db.points
	duo.claim(1)
	duo.claim(1)
	check(ui.db.points==total+1,"single prize")
	ui.db.settings.dark=true
	ui.db.settings.motion=false
	ui.go("Maison")
	duo.browse(ui,"Maison")
	duo.select(2)
	duo.interact(2)
	check(duo.pair_actors[0].motion.paused,"reduced motion")
	await shot("duo_night")
	ui.go("Journal")
	check(life.scene.actors.size()==2,"journal reenactment")
	await shot("news_duo")
	await crop_test()
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.75).timeout
	print("Friends failures: ",failures)
	quit(0 if not failures else 1)

func crop_test():
	ui.go("Console2Mii")
	var reader=ui.modules.Console2Mii
	reader.category=2
	var img=Image.create(300,300,false,Image.FORMAT_RGBA8)
	img.fill(Color("c3d9ee"))
	img.fill_rect(Rect2i(60,30,180,240),Color.WHITE)
	img.fill_rect(Rect2i(120,150,60,60),Color.RED)
	reader.receive("extra_screen",Marshalls.raw_to_base64(img.save_png_to_buffer()))
	reader.begin_crop()
	var frame=reader.frame
	for pair in [[Vector2.ZERO,Vector2(0.2,0.1)],[Vector2.ONE,Vector2(0.8,0.9)]]:
		var click=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=pair[0]*frame.size
		click.pressed=true
		frame._gui_input(click)
		frame.move_to(pair[1]*frame.size)
	check(frame.region(img.get_size())==Rect2i(60,30,180,240),"crop coordinates")
	await shot("crop")
	reader.end_crop(1)
	check(reader.candidate==7 and reader.draft.hair==reader.Guide.WII_HAIR[7],"recognition after crop")
	reader.turn(5)
	check(reader.draft.hair==reader.Guide.WII_HAIR[19],"change hair page")
	reader.begin_crop()
	reader.reset_frame()
	reader.back()
	check(reader.image.get_size()==Vector2i(180,240),"cancel crop")
	ui.navigate_back()
	check(reader.original==null and reader.image==null,"release capture")
