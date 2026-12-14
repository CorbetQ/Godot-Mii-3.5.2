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
		check(g.points==i,"one tap counted")
		if i==1: await shot("reponse")
		if i==0:
			check(g.answers[correct].get_child(0).text.begins_with("✓"),"revealed")
		g.next_meme()
		await process_frame
	check(not g.playing and ui.db.points==15,"quiz reward")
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
