extends SceneTree
# Run only with a disposable user data directory (see scripts/check.sh).
const App=preload("res://main.tscn")
var app
var errors=[]
var captures=""
func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		printerr("Set PLAZA_TEST=1 with disposable user data")
		quit(2)
		return
	captures=OS.get_environment("PLAZA_CAPTURES")
	run.call_deferred()

func check(ok,msg):
	if not ok:
		errors.append(msg)
		printerr(msg)

func settle():
	await process_frame
	await process_frame
	await process_frame

func grab(name):
	await settle()
	while app.baking: await process_frame
	await create_timer(0.27).timeout
	if captures!="":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(name+".png"))

func run():
	app=App.instantiate()
	root.add_child(app)
	await settle()
	app.db.people=[]
	app.db.points=0
	app.new_avatar()
	await grab("edition")
	app.change_cat(1)
	await grab("coiffures")
	app.choose("hair",11)
	app.undo(false)
	check(app.a.hair!=11,"undo")
	app.undo(true)
	check(app.a.hair==11,"redo")
	app.toggle_lock()
	app.shuffle_avatar()
	check(app.a.hair==11,"lock")
	app.a.name="Élodie"
	app.commit_avatar()
	await settle()
	check(app.db.people.size()==1,"save")
	check(app.Store.load_db().people.size()==1,"load")
	app.show_id(0)
	app.profile_action(2)
	check(app.db.people[0].fav,"favorite")
	app.profile_action(1)
	app.commit_avatar()
	check(app.db.people.size()==2,"duplicate")
	app.show_id(1)
	app.profile_action(5)
	check(app.active().size()==1,"trash")
	app.show_id(1)
	app.profile_action(5)
	check(app.active().size()==2,"restore")
	var d=app.demo(3)
	var b=app.D.char_bytes(d)
	app.received("avatar",Marshalls.raw_to_base64(b))
	check(app.route=="Importation","import")
	app.accept_import()
	check(app.active().size()==3,"charinfo import")
	app.go("Studio photo")
	app.photo_action(1)
	app.photo_action(1)
	app.photo_action(7)
	app.photo_action(8)
	app.photo_action(12)
	await grab("groupe")
	await app.capture("photo")
	app.photo_action(14)
	app.scene_id=5
	app.frame_id=0
	app.effect=0
	await app.capture("photo")
	for i in 3:
		app.open_game(i)
		await settle()
		var game=app.page.get_children().filter(func(n): return n.has_method("begin"))[0]
		game.begin()
		await grab("jeu"+str(i))
		match i:
			0:
				for j in game.goal: game.guess(game.target)
			1:
				for j in game.goal:
					for k in game.cards.size():
						if game.cards[k].id==j: game.flip(k)
			2:
				game.advance(0.01)
				check(game.drops.size()>0,"spawn")
				game.drops[0][0].position=Vector2(game.px-21,game.player_y-21)
				game.drops[0][1]=false
				game.advance(0.001)
				check(game.points==1,"collision")
				game.seconds=0
		await settle()
		check(not game.playing,"finish "+str(i))
	check(app.db.points==10,"stars")
	app.go("Atelier")
	app.turn_screen()
	await grab("large")
	app.change_cat(8)
	await grab("profil")
	app.turn_screen()
	await settle()
	app.go("Réglages")
	app.setting("dark")
	app.go("Accueil")
	await grab("nuit")
	print("Smoke failures: ",errors)
	quit(0 if not errors else 1)
