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
	for node in ui.page.find_children("*","Control",true,false):
		if not (node is Button or node is Label) or node.text.is_empty() or not node.is_visible_in_tree() or node.get_viewport()!=root: continue
		var text_width=node.get_theme_font("font").get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,node.get_theme_font_size("font_size")).x
		check(text_width<=node.size.x+1,[file,"clip",node.text,text_width,node.size.x])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func tap(text):
	for node in ui.page.find_children("*","Control",true,false):
		if not (node is Button or node is Label) or node.text!=text: continue
		var b=node if node is Button else node.get_parent()
		if b is Button and not b.disabled:
			b.pressed.emit()
			return
	check(false,"Missing button "+text)

func shortcut_test():
	ui.db.settings.motion=false
	var targets=[["Bibliothèque","Ma Plaza","Voisins"],["Atelier","Dressing","Studio photo"],["Défis","Animations"],["Recevoir","QR d’animation","Sauvegardes"]]
	for i in 4:
		for item in ui.life.LINKS[i]: targets[i].append(item[1])
		for item in targets[i]:
			ui.go("Réglages")
			ui.prefs.show_tab(i)
			tap(item)
			var dst={"Recevoir":"Partage","QR d’animation":"QR animation","Sauvegardes":"Réglages"}.get(item,item)
			await process_frame
			await process_frame
			check(ui.route==dst,[item,ui.route])
			if item=="Recevoir": check(ui.share_tab==1,"open inbox")
			if item=="Sauvegardes": check(ui.prefs.section==item,"backup link")

func drawer():
	return ui.page.get_node("Navigation").get_child(0)

func check_dock(open):
	var node=drawer()
	var row=node.get_node("Tabs")
	var handle=node.get_child(0)
	var safe=ui.safe_area.grow(1)
	check(node.get_parent().clip_contents,"clip during movement")
	check(safe.encloses(handle.get_global_rect()),"grip inside safe area")
	check(row.is_visible_in_tree()==open,"tabs hidden when folded")
	var tabs=row.find_children("*","Button",true,false)
	check(tabs.size()==5,"five tabs")
	for b in tabs:
		check(b.disabled!=open,"hidden tabs disabled")
		if open: check(safe.encloses(b.get_global_rect()),"tabs inside safe area")
		else: check(b.focus_mode==Control.FOCUS_NONE,"hidden tabs cannot take focus")
	for b in ui.page.find_children("*","Button",true,false):
		if b.text=="Revenir aux réglages":
			check(b.get_global_rect().end.y<=handle.get_global_rect().position.y,"grip above return action")

func dock_test():
	var original=ui.safe_area
	var settings=ui.db.settings.duplicate()
	ui.db.settings.merge({"motion":true,"effects":true,"collapse":true,"dark":true},true)
	ui.safe_area=ui.content_rect(Vector2(591,1280),Rect2(0,0,591,1280),[591,1280,45,67],[])
	ui.go("Réglages")
	ui.prefs.open("Interface")
	await create_timer(0.30).timeout
	check_dock(false)
	drawer().get_child(0).pressed.emit()
	await create_timer(0.30).timeout
	check_dock(true)
	drawer().get_child(0).pressed.emit()
	await process_frame
	drawer().get_child(0).pressed.emit()
	await create_timer(0.32).timeout
	check_dock(true)
	ui.db.settings.motion=false
	ui.safe_area=Rect2(0,23,360,603)
	for dst in ["Accueil","Bibliothèque","Créer","Partage","Arcade","Réglages"]:
		ui.go(dst)
		check_dock(true)
		drawer().get_child(0).pressed.emit()
		check_dock(false)
		drawer().get_child(0).pressed.emit()
		check(ui.route==dst,"stay on "+dst)
		await process_frame
	ui.experience.unfolded=false
	ui.safe_area=original
	ui.prefs.section=""
	ui.db.settings=settings
	ui.go("Accueil")

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await dock_test()
	for i in 12:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.db.people[11].trash=true
	ui.db.points=17
	ui.db.people[1].stats.friend_2=37
	ui.db.scores.arcade=43
	ui.db.sequences=[ui.modules.Poses.Track.fresh("Danse")]
	ui.db.films=[{"host":1,"guest":2,"title":"Plaza","cuts":ui.modules["Cinéma"].cuts.duplicate(true)}]
	ui.db.draft=ui.demo(3)
	var old=ui.db.duplicate(true)
	old.settings={"dark":false,"music":false,"sounds":true,"quality":1,"accent":"079fe3"}
	var imported=ui.Store.restore(JSON.stringify(old))
	check(imported.settings.motion and imported.settings.music_level==80 and imported.settings.photo_size==1080,"upgrade")
	old.settings.merge({"timer":"oui","live":3,"blur":[],"music_level":-5,"photo_size":8192})
	check(ui.Store.restore(JSON.stringify(old)).settings==imported.settings,"invalid optional preferences")
	old.settings.dark=21
	check(not ui.Store.restore(JSON.stringify(old)),"invalid required field")
	ui.go("Réglages")
	await shot("reglages")
	tap("Affichage")
	tap("Élevé")
	await shot("affichage")
	check(ui.Store.load_db().settings.quality==2,"quality")
	ui.set_accent(6,ui.Options.COLORS[6])
	check(ui.accent==ui.RED,"locked gold")
	ui.set_accent(1,ui.Options.COLORS[1])
	tap("Flou de mouvement")
	ui.navigate_back()
	tap("Thème nocturne")
	await shot("reglages-nuit")
	tap("Animations auto")
	tap("Affichage")
	await shot("affichage-nuit")
	check(not ui.db.settings.blur and ui.db.settings.dark and not ui.db.settings.motion,"display options")
	tap("Réglages")
	tap("Son et musique")
	var sliders=ui.page.find_children("*","HSlider",true,false)
	sliders[0].value=35
	sliders[1].value=0
	check(ui.soundtrack.volume_db < -15 and not ui.db.settings.sounds,"volume")
	tap("Effets sonores")
	check(ui.db.settings.sounds_level==80 and ui.db.settings.sounds,"resume after silence")
	await shot("musique-nuit")
	tap("Musique")
	check(not ui.soundtrack.enabled and not ui.db.settings.music,"mute")
	ui.setting_home("music")
	check(ui.route=="Accueil" and ui.soundtrack.enabled and ui.db.settings.music_level==35,"home toggle")
	tap("Réglages")
	tap("Thème nocturne")
	tap("Place et photos")
	tap("Ma Plaza")
	tap("Retardateur")
	tap("2 160 × 2 160")
	await shot("place-photos")
	check(ui.shot_size==2160 and ui.timer_on and ui.Store.load_db().settings.live,"studio preferences")
	tap("Studio photo")
	ui.photo_action(13)
	ui.photo_action(14)
	var saved=ui.Store.load_db()
	check(not saved.settings.timer and saved.settings.photo_size==1080,"studio saves preferences")
	ui.go("Réglages")
	tap("Aide et infos")
	await shot("aide")
	tap("Guide des outils")
	await shot("guide")
	for i in [1,2,3]:
		tap(ui.life.TABS[i])
		await shot("guide-"+str(i))
	ui.navigate_back()
	tap("Réinitialiser les préférences")
	await shot("reset")
	tap("Annuler")
	check(ui.db.settings.live and ui.prefs.section=="Aide et infos","cancel reset")
	tap("Réinitialiser les préférences")
	tap("Réinitialiser")
	check(ui.db.settings==ui.Options.DEFAULTS and ui.db.draft and ui.db.people.size()==12 and ui.db.scores.arcade==43,"reset without data loss")
	tap("Sauvegardes")
	await shot("sauvegardes")
	ui.backup()
	var local=ui.Store.read_file("user://Plaza-sauvegarde.json")
	check(ui.prefs.counts(local)==[11,1,0,1,1,17] and local.people[1].stats.friend_2==37,"export projects and relationships")
	ui.received("backup",Marshalls.raw_to_base64("{}".to_utf8_buffer()))
	check(ui.route=="Réglages" and ui.db.people.size()==12,"invalid import")
	imported.people=imported.people.slice(0,4)
	imported.points=98
	imported.settings.timer=true
	imported.settings.photo_size=2160
	imported.sequences=[]
	var packet=Marshalls.raw_to_base64(JSON.stringify(imported).to_utf8_buffer())
	ui.received("backup",packet)
	await shot("restauration")
	tap("Annuler")
	check(ui.db.points==17 and ui.pending.is_empty() and not FileAccess.file_exists(ui.Store.RECOVERY),"cancel import")
	ui.received("backup",packet)
	tap("Remplacer mes données")
	check(ui.route=="Bibliothèque" and ui.Store.load_db().points==98 and ui.db.people.size()==4 and ui.cast.is_empty(),"replace")
	check(not ui.soundtrack.enabled and ui.shot_size==2160 and ui.timer_on,"apply imported preferences")
	ui.save()
	ui.save()
	ui.go("Réglages")
	tap("Sauvegardes")
	await shot("copie-locale")
	tap("Avant la restauration")
	await shot("avant-restauration")
	tap("Revenir à cette copie")
	check(ui.db.points==17 and ui.db.people.size()==12 and ui.db.sequences[0].name=="Danse" and ui.db.films[0].title=="Plaza","recover projects")
	check(ui.Store.read_file(ui.Store.RECOVERY).points==98,"swap recovery copy")
	ui.save()
	ui.Store.write_file(ui.Store.SAVE,"{}")
	check(ui.Store.load_db().points==17 and ui.Store.read_file(ui.Store.SAVE).points==17,"repair failed write")
	# Simulate a filesystem unable to open the staging file.
	var tmp=ui.Store.SAVE+".tmp"
	check(DirAccess.make_dir_absolute(tmp)==OK,"block temporary write")
	check(not ui.set_preference("timer",true,"") and not ui.timer_on,"failed settings write")
	check(not ui.Store.replace(ui.db,imported) and ui.Store.read_file(ui.Store.RECOVERY).points==98,"failed restore keeps undo")
	ui.a=ui.demo(0)
	ui.edit_id=-1
	ui.commit_avatar()
	check(ui.db.people.size()==12 and ui.a and ui.db.draft,"failed avatar write retains editor")
	DirAccess.remove_absolute(tmp)
	await shortcut_test()
	ui.go("Accueil")
	await process_frame
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.65).timeout
	print("Preferences failures: ",failures)
	quit(0 if not failures else 1)
