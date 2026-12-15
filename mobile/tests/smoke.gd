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

func check_portrait(actor,screen):
	var face=actor.head.get_child(0) if actor.head.get_child_count() else null
	check(face and face.get_script()==app.Portrait and face.find_children("*","MeshInstance3D",true,false).size()>=3 and face.mask.get_child_count()>=5,"missing portrait on "+screen)

func run():
	app=App.instantiate()
	root.add_child(app)
	await settle()
	check(app.view.actors.size()==1,"Studio Rouge featured Mii")
	for actor in app.view.actors:
		check_portrait(actor,"home")
	check(app.limit("island_hair")[1]==116 and app.limit("legacy_hair")[1]==129 and app.limit("island_eye")[1]==80,"full catalog")
	await grab("accueil")
	var starters={}
	for i in 8:
		var starter=app.starter(i)
		check(app.Portrait.has_face(starter),"starter face "+str(i))
		var encoded=app.D.char_bytes(starter)
		var decoded=app.D.parse_char(encoded)
		check(not decoded.is_empty() and app.D.char_bytes(decoded)==encoded,"starter CharInfo "+str(i))
		starters[starter.name]=true
	check(starters.size()==8,"eight starter portraits")
	app.go("Bibliothèque")
	await grab("modeles-mii")
	app.show_id(-8)
	check(app.a==app.starter(7),"last starter selectable")
	app.db.people=[]
	app.db.points=0
	app.new_avatar()
	await grab("edition")
	check_portrait(app.model,"editor")
	app.toggle_adjust()
	await grab("ajuster")
	var sliders=app.picker.get_children().filter(func(n): return n is HSlider)
	check(sliders.size()==5,"eye controls")
	sliders[0].drag_started.emit()
	sliders[0].value=5
	sliders[0].drag_ended.emit(true)
	check(app.Store.load_db().draft.eye_size==5,"eye slider")
	app.undo(false)
	app.open_colors()
	app.shift_colors(-1)
	app.choose("iris",93)
	check(app.Store.decode(app.Store.encode(app.a)).iris==93,"color in Plaza")
	check(app.D.parse_char(app.D.char_bytes(app.a)).iris==93,"color in CharInfo")
	await grab("nuancier")
	app.close_colors()
	check(app.detail_mode=="adjust","return from palette")
	app.undo(false)
	app.change_cat(7)
	app.set_feature("pose")
	app.angle=-0.43
	app.choose("accessory",4)
	check(app.Store.decode(app.Store.encode(app.a)).accessory==4,"cap in Plaza")
	await grab("accessoires")
	app.choose("accessory",5)
	await grab("bonnet")
	app.angle=0.0
	app.choose("accessory",0)
	app.change_cat(1)
	await grab("coiffures")
	app.choose("island_hair",11)
	app.undo(false)
	check(app.a.island_hair!=11,"undo")
	app.undo(true)
	check(app.a.island_hair==11,"redo")
	app.toggle_lock()
	app.shuffle_avatar()
	check(app.a.island_hair==11,"lock")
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
	check(app.active().size()==2,"trash confirmation required")
	app.move_to_trash()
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
	check_portrait(app.scene.actors[0],"photo")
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
				check_portrait(game.player,"arcade")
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
	app.change_cat(3)
	app.toggle_adjust()
	await grab("large_yeux")
	app.change_cat(8)
	await grab("profil")
	app.turn_screen()
	await settle()
	app.go("Réglages")
	app.setting("dark")
	app.go("Accueil")
	await grab("nuit")
	print("Smoke failures: ",errors)
	app.soundtrack.stop()
	app.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if not errors else 1)
