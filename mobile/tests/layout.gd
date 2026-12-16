extends SceneTree
var ui
var failures=[]
func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()
func shot(screen):
	for i in 3: await process_frame
	while ui.baking: await process_frame
	await create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder!="": root.get_texture().get_image().save_png(folder.path_join(screen+".png"))
	var small=0
	var total=0
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		if not root.get_visible_rect().grow(1).encloses(rect): failures.append([screen,"bounds",b.text,rect])
		if min(b.size.x,b.size.y)<40: small+=1
		total+=1
	for b in ui.page.find_children("*","Control",true,false):
		if not (b is Button or b is Label) or not b.is_visible_in_tree() or b.get_viewport()!=root or b.text.is_empty(): continue
		if b is Label and b.autowrap_mode!=TextServer.AUTOWRAP_OFF: continue
		var width=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
		if width>b.size.x+1: failures.append([screen,"clip",b.text,width,b.size.x])
	if small: failures.append([screen,"small buttons",small])
	print(screen," targets ",small,"/",total)
func check_symbols():
	for id in ["arcade", "body", "brand", "brows", "closet", "editor", "eyes", "face", "file", "gallery", "glasses", "hair", "handheld", "home", "library", "moon", "mouth", "music", "muted", "nose", "photo", "plus", "qr", "quality", "reading", "receive", "rotate", "scan", "settings", "share", "sound", "star"]:
		var mask=load("res://art/rouge/"+id+".svg")
		if not mask or mask.get_width()!=256 or not mask.get_image().has_mipmaps():
			failures.append(["icon import",id])
func run():
	check_symbols()
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await shot("accueil")
	ui.performance.open(ui,ui.demo(4))
	ui.performance.scrub(0.33)
	await shot("animations")
	ui.performance.choose(10)
	ui.performance.turn()
	ui.performance.turn()
	ui.performance.scrub(0.25)
	await shot("marche-profil")
	ui.performance.facing=0.0
	ui.performance.actor.rotation.y=0.0
	ui.performance.choose(0)
	ui.performance.scrub(0.33)
	ui.turn_screen()
	await shot("animations-large")
	ui.turn_screen()
	for i in 5: await process_frame
	ui.navigate_back()
	for screen in ["Bibliothèque","Partage","Réglages","Mises à jour","Studio photo","Arcade"]:
		ui.go(screen)
		await shot(screen)
	ui.go("Partage")
	for tab in [1,2,3,4]:
		ui.select_share(tab)
		await shot("partage"+str(tab))
	ui.open_console(true)
	await shot("switch2-preview")
	ui.select_share(4)
	await shot("switch2-code")
	ui.link.open(ui)
	for i in ui.link.TAB_ORDER:
		ui.link.select(ui,i)
		await shot("console"+str(i))
		for step in [0,2,4,7,9]:
			ui.link.turn(ui,step)
			await shot("guide%d-%d"%[i,step])
	ui.go("Studio photo")
	for tab in [0,2]:
		ui.select_photo_tab(tab)
		await shot("studio"+str(tab))
	ui.select_photo_tab(1)
	ui.turn_screen()
	await shot("decors-large")
	ui.turn_screen()
	for i in 5: await process_frame
	ui.new_avatar()
	await shot("atelier")
	ui.toggle_adjust()
	await shot("ajustements")
	ui.change_cat(7)
	await shot("corps")
	var w=ui.closet
	w.start(ui)
	for i in [0,4,3]:
		w.enter_tab(i)
		await shot("dressing"+str(i))
	ui.turn_screen()
	await shot("motif-large")
	w.enter_tab(4)
	await shot("looks-large")
	w.finish(true)
	await shot("atelier-large")
	ui.change_cat(6)
	await shot("barbe-large")
	ui.turn_screen()
	for i in 5: await process_frame
	ui.commit_avatar()
	ui.show_id(0)
	await shot("fiche")
	ui.db.settings.dark=true
	ui.go("Accueil")
	await shot("nuit")
	print("Layout failures: ",failures)
	ui.soundtrack.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if failures.is_empty() else 1)
