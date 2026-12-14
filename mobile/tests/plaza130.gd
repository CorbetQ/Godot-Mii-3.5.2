extends SceneTree
const Scene=preload("res://scripts/meme_scene.gd")
var ui
var failures=[]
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
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func game(id,level):
	ui.level=level
	ui.open_game(id)
	return ui.page.get_children().filter(func(n): return n.has_method("begin"))[0]

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var s=Vector2(1080,2400)
	for safe in [Rect2(0,0,1080,2400),Rect2(0,101,1080,2199)]:
		var frame=ui.content_rect(s,safe,[1080,2400,90,100],[Rect2i(497,15,86,86)])
		check(frame.position.y==116 and frame.end.y==2300,"punch hole and navigation insets")
	var f=ui.face_creator
	f.start(ui)
	await shot("face2mii")
	var metrics={"skin":"#d6a57a","hair":"#654831","iris":"#372314","ratio":1.19,"jaw":0.83,"eyes":0.2,"gap":0.25,"opening":0.07,"brow":0.11,"nose":0.27,"mouth":0.46,"smile":0.02,"teeth":0.06,"longHair":true}
	check(f.make_avatar(ui,{}).is_empty(),"malformed measurements")
	f.waiting=true
	ui.received("face_busy","")
	check(f.busy,"face busy")
	ui.received("face_ready",JSON.stringify(metrics))
	var portrait=metrics.merged({"hairStyle":"fringe","browColor":"#281713","glasses":true,"eyeTilt":0.04,"browTilt":-0.02})
	var original=f.result
	f.result=f.make_avatar(ui,portrait)
	check(f.result.hair==33 and f.result.glasses==1 and f.result.custom.brow_color=="281713" and f.result.custom.has("skin"),"portrait details")
	f.adjust(ui,"hair")
	f.adjust(ui,"glasses")
	check(f.result.hair==76 and f.result.glasses==0 and ui.db.people.is_empty(),"quick corrections stay in preview")
	f.waiting=true
	ui.received("face_cancel","")
	check(not f.waiting and not f.busy and f.result.hair==76,"cancelling preserves preview")
	var details=metrics.merged({"hairStyle":"crop","frameShape":5,"frameSize":5,"frameColor":"#18171d","glasses":true,"beard":3,"stache":2,"beardColor":"#e6e5e3"})
	f.waiting=true
	ui.received("face_ready",JSON.stringify(details))
	var measured=f.result.duplicate(true)
	check(measured.hair==67 and measured.glasses==5 and measured.glass_size==5 and measured.custom.frame=="18171d","fitted frames and crop")
	check(measured.beard==3 and measured.stache==2 and measured.custom.beard_color=="e6e5e3","facial hair")
	f.adjust(ui,"skin")
	f.apply_tone(ui,"ffcdab")
	f.adjust(ui,"hair_color")
	f.apply_tone(ui,"f5f2ee")
	check(f.result.custom.skin=="ffcdab" and f.result.custom.beard_color=="f5f2ee","palette corrections")
	f.adjust(ui,"reset")
	check(f.result==measured and ui.db.people.is_empty(),"restore without saving")
	var roundtrip=ui.Store.decode(ui.Store.encode(measured))
	check(roundtrip.stache==2 and roundtrip.custom.frame=="18171d" and roundtrip.beard==3,"portrait sharing")
	details.frameShape=20
	check(f.make_avatar(ui,details).is_empty(),"invalid frame")
	portrait.hairStyle="bare"
	check(f.make_avatar(ui,portrait).hair==30,"bare scalp")
	portrait.eyeTilt="invalid"
	check(f.make_avatar(ui,portrait).is_empty(),"malformed tilt")
	f.result=original
	ui.go("Face2Mii")
	var expected=f.result.duplicate(true)
	check(expected.get("mouth")==22 and expected.get("hair")==78 and ui.db.people.is_empty(),"preview")
	await shot("portrait")
	f.edit(ui)
	check(ui.route=="Atelier" and ui.edit_id==-1 and ui.a==expected,"new editable profile")
	ui.commit_avatar()
	check(ui.db.people.size()==1 and ui.db.people[0].custom.iris=="372314","persist generated Mii")
	f.start(ui)
	f.waiting=true
	f.leave(ui)
	ui.received("face_ready",JSON.stringify(metrics))
	check(ui.route=="Bibliothèque" and f.result.is_empty(),"late photo ignored")
	ui.go("Arcade")
	await shot("arcade6")
	check(Scene.TITLES.size()==40,"forty scenes")
	var names={}
	for id in 40:
		var avatar=Scene.Cast.create(id)
		var clone=ui.Store.decode(ui.Store.encode(avatar))
		check(clone.get("meme_id",0)==id+1 and not names.has(avatar.name),"invalid collectible "+str(id))
		names[avatar.name]=true
	var invalid=Scene.Cast.create(1)
	invalid.meme_id=41
	check(ui.Store.valid_avatar(invalid).is_empty(),"invalid collection number")
	var g=game(3,2)
	await shot("quiz-start")
	g.begin()
	check(g.goal==40 and g.quiz.size()==40,"long pack")
	var seen={}
	for i in 40:
		var key=Scene.TITLES[g.target]
		check(not seen.has(key),"duplicate scene")
		seen[key]=true
		check(g.answers.size()==4 and g.choices.has(g.target),"choices")
		var distinct={}
		for j in g.choices: distinct[Scene.TITLES[j]]=true
		check(distinct.size()==4,"four unique names")
		var correct=g.choices.find(g.target)
		if g.target in [0,2,3,5,9,13,23,34]: await shot("meme"+str(g.target))
		g.choose_meme((correct+1)%4 if i==0 else correct)
		g.choose_meme(correct)
		check(g.points==i and ui.db.people.size()==i+1,"one tap counted")
		if i>0:
			check(ui.db.people.back().meme_id==g.target+1,"scene and prize match")
		if i==1: await shot("reponse")
		if i==0:
			check(g.answers[correct].get_child(0).text.begins_with("✓"),"revealed")
		g.next_meme()
		await process_frame
	check(not g.playing and ui.db.points==15,"quiz reward")
	var restored=ui.Store.load_db()
	check(Scene.Cast.collected(restored.people)==39,"39 persisted and no prize on wrong answer")
	var last=g.quiz[0]
	check(Scene.Cast.award(ui,last).begins_with("Mii gagné"),"last prize")
	var prize=ui.db.people.back()
	prize.name="Renommé"
	prize.group="Perso"
	prize.fav=true
	prize.hair=3
	ui.save()
	ui.db=ui.Store.load_db()
	check(Scene.Cast.award(ui,last)=="Déjà obtenu","renaming and reloading")
	ui.db.people.back().trash=true
	check(Scene.Cast.award(ui,last)=="Mii restauré","restore instead of duplicate")
	prize=ui.Store.load_db().people.back()
	check(prize.hair==3 and prize.name=="Renommé" and prize.fav and not prize.trash,"keep edits")
	check(ui.db.people.size()==41 and Scene.Cast.collected(ui.db.people)==40,"unique rewards")
	ui.group_filter="Mèmes"
	ui.filter_id=2
	ui.go("Bibliothèque")
	check(ui.library_ids.size()==39,"collection library")
	await process_frame
	while ui.baking: await process_frame
	for tile in ui.shelf.get_children():
		if tile is Button and tile.get_child_count() and tile.get_child(0) is TextureRect:
			check(tile.get_child(0).texture!=null,"reward thumbnail")
	await shot("collectibles")
	g=game(4,0)
	g.begin()
	await shot("echo")
	check(g.locked,"listen first")
	while g.locked: await process_frame
	g.play_key((g.sequence[0]+1)%4)
	check(g.locked and g.seconds<58,"wrong key")
	for n in 3:
		while g.locked: await process_frame
		for k in g.sequence.duplicate(): g.play_key(k)
	check(not g.playing and ui.db.points==20,"music win")
	g=game(5,0)
	g.begin()
	await shot("precision")
	for n in 5:
		g.pointer.position.x=g.zone.position.x+1
		g.hit()
		await create_timer(0.3).timeout
	check(not g.playing and ui.db.points==25,"precision win")
	print("Plaza 1.3 failures: ",failures)
	ui.soundtrack.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.55).timeout
	quit(0 if failures.is_empty() else 1)
