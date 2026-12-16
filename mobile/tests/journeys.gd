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
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		check(root.get_visible_rect().grow(1).encloses(rect),[file,b.text,rect])
		check(minf(b.size.x,b.size.y)>=40,[file,b.text,"size"])
	for node in ui.page.find_children("*","Control",true,false):
		if not (node is Button or node is Label) or node.text.is_empty() or not node.is_visible_in_tree() or node.get_viewport()!=root: continue
		if node is Label and node.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			check(node.get_visible_line_count()>=node.get_line_count(),[file,"wrapped",node.text])
			continue
		var text_width=node.get_theme_font("font").get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,node.get_theme_font_size("font_size")).x
		check(text_width<=node.size.x+1,[file,"clip",node.text,text_width,node.size.x])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func tap(target):
	var match_node
	var parent=ui.hub.dialog if is_instance_valid(ui.hub.dialog) else ui.page
	for b in parent.find_children("*","Button",true,false):
		if b.disabled or not b.is_visible_in_tree(): continue
		var text=b.text==target or b.accessibility_name==target
		for label in b.get_children():
			if label is Label and label.text==target: text=true
		if text:
			match_node=b
			break
	if not match_node:
		check(false,["missing",target,ui.route])
		return
	var point=match_node.get_global_rect().get_center()
	var movement=InputEventMouseMotion.new()
	movement.position=point
	Input.parse_input_event(movement)
	await process_frame
	for state in [true,false]:
		var click=InputEventMouseButton.new()
		click.position=point
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=state
		Input.parse_input_event(click)
		await process_frame
	await process_frame

func search(text):
	var input=ui.page.find_children("*","LineEdit",true,false)[0]
	input.text=text
	input.text_changed.emit(text)

func navigation():
	await shot("bienvenue")
	await tap("Créer mon Mii")
	check(ui.route=="Créer","creation hub")
	await shot("creer")
	await tap("Zoé")
	check(ui.route=="Atelier" and ui.a.name=="Zoé","start template")
	await tap("Modifier le prénom et le profil")
	check(ui.cat==8,"profile link")
	ui.write_text("Zora","name")
	ui.navigate_back()
	await shot("sortie")
	ui.navigate_back()
	check(ui.route=="Atelier" and not ui.hub.dialog and ui.a.name=="Zora","back dismisses draft prompt")
	await tap("Retour")
	await tap("Continuer à modifier")
	check(ui.route=="Atelier" and not ui.hub.dialog,"continue editing")
	ui.navigate_back()
	await tap("Enregistrer le brouillon")
	check(ui.route=="Créer" and ui.Store.load_db().draft.name=="Zora","back to templates")
	await tap("Tom")
	await shot("protection")
	ui.navigate_back()
	check(ui.db.draft.name=="Zora" and not ui.hub.dialog,"cancel replacement")
	await tap("Reprendre le brouillon")
	await tap("Réinitialiser")
	await tap("Annuler")
	check(ui.a.name=="Zora","cancel reset")
	await tap("Enregistrer")
	check(ui.route=="Bibliothèque" and ui.db.people.size()==1,"create + save")
	await tap("Zora")
	await shot("ma-fiche")
	await tap("Corbeille")
	await tap("Annuler")
	check(not ui.db.people[0].trash,"keep profile")
	await tap("Studio photo")
	ui.navigate_back()
	check(ui.route=="Fiche","studio to profile")
	await tap("Modifier")
	ui.write_text("Zora 2","name")
	ui.navigate_back()
	await tap("Supprimer le brouillon")
	var cleared=ui.Store.load_db()
	check(ui.route=="Fiche" and not cleared.draft and cleared.draft_index==-1 and cleared.people[0].name=="Zora" and not ui.a,"discard edits safely")
	await tap("Modifier")
	ui.write_text("Zora 2","name")
	ui.navigate_back()
	await tap("Enregistrer le brouillon")
	check(ui.route=="Fiche","editor to profile")
	await tap("Partager")
	check(ui.route=="Partage","share profile")
	ui.navigate_back()
	check(ui.route=="Fiche","share to profile")
	ui.go("Accueil")
	await tap("Partage")
	ui.received("avatar",Marshalls.raw_to_base64(ui.Store.encode(ui.demo(1)).to_utf8_buffer()))
	ui.accept_import()
	check(ui.Store.load_db().draft.name=="Zora 2" and ui.active().size()==2,"QR/file preserves unrelated draft")
	await tap("Zora")
	await tap("Ajouter aux favoris")
	await tap("Retour à la bibliothèque")
	await tap("Favoris")
	await tap("Partage")
	await tap("Changer de Mii  ›")
	check(ui.route=="Choisir un Mii","contextual picker")
	await shot("choisir-mii")
	await tap("Tom")
	check(ui.route=="Partage" and ui.selected==1 and ui.filter_id==1,"select for sharing, preserve filter")
	check(ui.Store.load_db().selected==1,"remember selection")
	await shot("envoyer")
	await tap("Accueil")
	await tap("Reprendre  ›")
	check(ui.a.name=="Zora 2" and ui.edit_id==0,"resume original editor")
	ui.go("Accueil")
	await tap("Créer")
	await tap("Tom")
	await tap("Remplacer le brouillon")
	check(ui.route=="Atelier" and ui.a.name=="Tom" and ui.Store.load_db().draft.name=="Tom","confirm switch")
	ui.write_text("Amélie","name")
	await tap("Enregistrer")
	search("amelie")
	check(ui.library_ids==[2],"accent insensitive library search")
	await tap("Amélie")
	await tap("Corbeille")
	await tap("Mettre à la corbeille")
	check(ui.db.people[2].trash and ui.route=="Bibliothèque","confirmed trash")
	await tap("Corbeille")
	await tap("Amélie")
	await tap("Restaurer ce Mii")
	check(ui.active().size()==3 and ui.filter_id==0 and ui.selected==2,"restore")
	await tap("Accueil")
	await shot("mes-mii")
	await tap("Changer de Mii  ›")
	await tap("Annuler")
	check(ui.route=="Accueil" and ui.selected==2,"cancel picker from home")
	await tap("Changer de Mii  ›")
	await tap("Tom")
	check(ui.route=="Accueil" and ui.Store.load_db().selected==1,"choose from home")
	await tap("Tous les outils")
	search("video")
	check(ui.prefs.results().size()==1,"accent insensitive")
	await tap("Cinéma")
	ui.navigate_back()
	check(ui.route=="Outils" and ui.prefs.guide_term=="video","contextual return from tool")
	search("qr")
	await shot("recherche-qr")
	search("sans-aucun-resultat")
	await tap("Effacer la recherche")
	check(ui.prefs.guide_term.is_empty(),"clear query")
	await tap("Création")
	await shot("outils")
	await tap("Poses")
	ui.navigate_back()
	check(ui.route=="Outils" and ui.prefs.guide_tab==1,"return to category")
	ui.navigate_back()
	check(ui.route=="Accueil","return from tools")

func directory():
	ui.go("Outils")
	var rows=ui.prefs.results()
	check(rows.size()==42,"complete tool directory")
	for title in ["Guides illustrés","Documentation technique","Stockage"]:
		check(rows.any(func(row): return row[1]==title),["tool directory includes",title])
	for entry in rows:
		var title=entry[1]
		ui.go("Accueil")
		ui.go("Outils")
		search(title)
		check(ui.prefs.results().any(func(row): return row[1]==title),["search by title",title])
		entry[3].call()
		await process_frame
		check(ui.route!="Outils",["open",title])
		ui.navigate_back()
		if title=="Atelier": await tap("Enregistrer le brouillon")
		await process_frame
		check(ui.route=="Outils" and ui.prefs.guide_term==title,["back with query",title,ui.route])
	ui.go("Accueil")
	ui.go("Outils")
	search("couture")
	await tap("Couture")
	var seam=ui.modules.Couture
	var sleeve=(ui.closet.avatar.outfit.sleeve+1)%3
	seam.alter(sleeve,"sleeve")
	ui.navigate_back()
	check(ui.route=="Dressing" and ui.closet.avatar.outfit.sleeve==sleeve,"keep sewing changes in fitting")
	check(not ui.closet.undo_buttons[0].disabled,"undo enabled after sewing")
	ui.closet.undo(false)
	check(ui.closet.avatar==ui.a,"undo sewing")
	ui.closet.undo(true)
	check(ui.closet.avatar.outfit.sleeve==sleeve,"redo sewing")
	ui.navigate_back()
	check(ui.closet.prompt=="discard","warn before losing edited look")
	ui.closet.finish(false)
	check(ui.route=="Outils" and ui.prefs.guide_term=="couture","back from fitting")

func games():
	for id in 6:
		ui.open_game(id)
		var game=ui.running_game
		game.begin()
		await process_frame
		if id==1:
			game.flip(0)
			for i in range(1,game.cards.size()):
				if game.cards[i].id!=game.cards[0].id:
					game.flip(i)
					break
		if id==0: await tap("Pause")
		elif id==3: ui.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		else: ui.navigate_back()
		check(game.paused and ui.hub.dialog,["pause",id])
		var remaining=game.seconds
		ui.refresh_size()
		if id==1 or id==4:
			await create_timer(0.82).timeout
			check(game.locked and (game.flipped==0 if id==1 else game.prompt.text=="Regarde et écoute"),["freeze turn",id])
		if id==2: await shot("pause")
		await process_frame
		check(game==ui.running_game and game.seconds==remaining,["freeze clock",id])
		ui.navigate_back()
		check(not game.paused and not ui.hub.dialog,["resume",id])
		if id==1:
			await create_timer(0.85).timeout
			check(game.flipped==-1 and not game.locked,"unfreeze cards")
		if id==4:
			await create_timer(2.65).timeout
			check(not game.locked,"resume notes")
		ui.navigate_back()
		await tap("Quitter la partie")
		check(ui.route=="Arcade",["exit",id])

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	await navigation()
	await directory()
	ui.go("Accueil")
	await games()
	ui.db.settings.dark=true
	ui.go("Accueil")
	await shot("accueil-nuit")
	ui.go("Créer")
	await shot("creer-nuit")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.8).timeout
	print("Journeys failures: ",failures)
	quit(0 if not failures else 1)
