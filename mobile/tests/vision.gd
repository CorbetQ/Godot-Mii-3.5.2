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

func settle():
	for i in 5: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw

func ratio(a,b):
	var x=Color(a).srgb_to_linear().get_luminance()
	var y=Color(b).srgb_to_linear().get_luminance()
	return (maxf(x,y)+0.05)/(minf(x,y)+0.05)

func shot(file):
	await settle()
	for node in ui.page.find_children("*","Control",true,false):
		if not node.is_visible_in_tree() or node.get_viewport()!=root: continue
		if node is BaseButton or node is LineEdit or node is Slider:
			check(not node.accessibility_name.is_empty(),[file,"missing name",node.get_path()])
			check(minf(node.size.x,node.size.y)>=40,[file,"target",node.accessibility_name,node.size])
		if node is Button:
			check(node.focus_mode==Control.FOCUS_ALL,[file,"keyboard",node.accessibility_name])
		if (node is Button or node is Label) and node.text and node.size.x>1:
			var font=node.get_theme_font("font")
			var size=node.get_theme_font_size("font_size")
			var width=font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
			check(width<=node.size.x+1,[file,"clip",node.text,width,node.size.x])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func button(prefix):
	for b in ui.page.find_children("*","Button",true,false):
		if b.accessibility_name.begins_with(prefix): return b
	check(false,"missing "+prefix)
	return null

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	var old=ui.db.settings.duplicate()
	old.erase("contrast")
	old.erase("reading")
	var parsed=ui.Options.parse(old)
	check(not parsed.contrast and not parsed.reading,"old settings")
	ui.go("Réglages")
	button("Accessibilité").pressed.emit()
	check(ui.prefs.section=="Accessibilité","accessibility panel")
	button("Texte agrandi").pressed.emit()
	button("Contraste renforcé").pressed.emit()
	check(ui.Store.load_db().settings.reading and ui.Store.load_db().settings.contrast,"persist")
	check(ui.type_size(16,28)==18,"larger text")
	check(button("Flou de mouvement").disabled,"disable blur when idle")
	await shot("lecture")
	for color in ui.Options.COLORS:
		var b=ui.btn(ui.page,"Test",10,70,100,44,Callable(),color,ui.WHITE)
		for state in ["normal","pressed","hover","hover_pressed"]:
			var fg=b.get_theme_color("font_color" if state=="normal" else "font_"+state+"_color")
			check(ratio(b.get_theme_stylebox(state).bg_color,fg)>=4.5,[color,state,"contrast"])
		b.queue_free()
	for dark in [false,true]:
		ui.db.settings.dark=dark
		if dark:
			ui.go("Réglages")
			await shot("parametres-nuit")
			button("Accessibilité").pressed.emit()
			check(ui.prefs.section=="Accessibilité","night panel")
		if dark: await shot("lecture-nuit")
		ui.go("Accueil")
		await shot("accueil-lisible"+str(int(dark)))
		check(ui.view.vp.render_target_update_mode==SubViewport.UPDATE_DISABLED,"static preview")
		var tile=button("Atelier")
		tile.grab_focus()
		check(tile.has_focus() and not tile.get_theme_stylebox("focus").draw_center,"keyboard focus ring")
		ui.go("Bibliothèque")
		var e=ui.page.find_children("*","LineEdit",true,false)[0]
		check(ratio(e.get_theme_color("font_placeholder_color"),ui.card)>=4.5,"placeholder")
	ui.db.settings.dark=false
	ui.go("Outils")
	ui.prefs.guide_term="contraste"
	var found=ui.prefs.results()
	check(found.size()==1 and found[0][1]=="Accessibilité","search for contrast")
	if found:
		found[0][3].call()
		check(ui.route=="Réglages" and ui.prefs.section=="Accessibilité","search link")
		ui.navigate_back()
		check(ui.route=="Outils","return to search")
	ui.new_avatar("Tom",ui.demo(1))
	await shot("atelier-lisible")
	ui.change_cat(3)
	ui.toggle_adjust()
	await settle()
	var sliders=ui.picker.find_children("*","HSlider",true,false)
	check(sliders.size()==5,"sliders")
	for s in sliders: check(not s.accessibility_name.is_empty(),"slider name")
	ui.db.draft={}
	for i in 12:
		var person=ui.demo(i%8)
		person.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(person)
	ui.selected=0
	ui.go("Ma Plaza")
	for i in 48:
		if ui.life.crowd.count==12: break
		await process_frame
	await settle()
	check(ui.life.crowd.count==12 and ui.life.still_frames==0,"static crowd loaded")
	ui.life.meet(0)
	await settle()
	check(ui.life.zoom==1 and ui.life.tip.visible,"static zoom")
	ui.life.release_camera()
	await settle()
	check(ui.life.focused<0 and ui.life.zoom==0,"static return")
	ui.life.lens.toggle_view()
	await settle()
	ui.life.lens.nudge(1)
	await settle()
	check(ui.life.lens.eased_center.x>0 and ui.life.scene.material==null,"static lens movement")
	ui.life.lens.toggle_view()
	await settle()
	button("Chercher un Mii sur la place").pressed.emit()
	check(ui.route=="Choisir un Mii" and ui.picker_origin=="Ma Plaza","crowd picker")
	await settle()
	ui.navigate_back()
	check(ui.route=="Ma Plaza","picker return")
	ui.db.settings.motion=true
	ui.go("Accueil")
	await settle()
	check(ui.view.vp.render_target_update_mode!=SubViewport.UPDATE_DISABLED,"moving preview")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.7).timeout
	print("Vision failures: ",failures)
	quit(0 if not failures else 1)
