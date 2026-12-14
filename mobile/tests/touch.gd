extends SceneTree
# Drive the same Control event paths used by single-finger touch emulation.
var app
var failures=[]
var captures

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	captures=OS.get_environment("PLAZA_CAPTURES")
	run.call_deferred()

func verify(ok,message):
	if not ok:
		failures.append(message)
		printerr(message)

func tap(target):
	var match_node
	for node in app.page.find_children("*","Control",true,false):
		if not (node is Button or node is Label) or node.text!=target or not node.is_visible_in_tree(): continue
		var b=node if node is Button else node.get_parent()
		if b is Button and not b.disabled:
			match_node=b
			break
	if not match_node:
		verify(false,"Missing button "+target+" on "+app.route)
		return
	var point=match_node.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new()
	motion.position=point
	Input.parse_input_event(motion)
	await process_frame
	for state in [true,false]:
		var click=InputEventMouseButton.new()
		click.position=point
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=state
		Input.parse_input_event(click)
		await process_frame
	await process_frame

func shot(file):
	if not captures: return
	while app.baking: await process_frame
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(file+".png"))

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await tap("Dressing")
	verify(app.route=="Dressing","shortcut")
	var closet=app.closet
	await tap("›")
	await tap("Atelier")
	verify(closet.avatar.get("shirt")==7,"second page")
	await tap("Tourner")
	await shot("profil-tenue")
	await tap("Tourner")
	await tap("Tourner")
	await tap("Tourner")
	await tap("Motif")
	await tap("Modèles de motif")
	await tap("Étoile")
	await shot("etoile")
	await tap("Looks")
	await tap("Mémoriser")
	verify(app.db.looks.size()==1,"store outfit")
	await shot("mes-tenues")
	await tap("Appliquer la tenue")
	verify(app.route=="Atelier","apply")
	await tap("Enregistrer")
	verify(app.route=="Bibliothèque" and app.active().size()==1,"save Mii")
	app.new_avatar()
	app.a.name="Lou"
	await tap("Dressing")
	await tap("Looks")
	await tap("Mes tenues")
	await tap("Tenue 1")
	await tap("Appliquer la tenue")
	await tap("Enregistrer")
	verify(app.active().size()==2 and app.db.people[1].shirt==7 and app.db.people[1].outfit.art==app.D.Outfit.pattern(1),"reuse on second Mii")
	app.go("Partage")
	await tap("›")
	verify(app.selected==0 and app.route=="Partage","change shared Mii")
	await shot("partage")
	app.go("Studio photo")
	await tap("Décors")
	await tap("Ville")
	verify(app.scene_id==2,"select 3D city")
	await shot("decors")
	await tap("Effets")
	await tap("Filtre · Sans filtre")
	verify(app.effect==1,"photo effect")
	await shot("effets")
	await tap("Personnages")
	await tap("+ Ajouter")
	verify(app.cast.size()==2,"group photo")
	app.go("Accueil")
	await tap("Nuit")
	await tap("Dressing")
	await shot("dressing-nuit")
	verify(app.dark and app.route=="Dressing","night mode")
	print("Touch failures: ",failures)
	app.soundtrack.stop()
	app.queue_free()
	await process_frame
	await create_timer(0.15).timeout
	quit(0 if failures.is_empty() else 1)
