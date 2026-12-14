extends SceneTree
# Drive the Android/Godot signal boundary without a camera or a personal photo.
var errors=[]
var ui
var f
var thumb
var metrics={"skin":"ffcdab","hair":"8b5a36","iris":"373127","ratio":1.19,"jaw":0.83,"eyes":0.2,"gap":0.25,"opening":0.07,"brow":0.11,"nose":0.27,"mouth":0.46,"smile":0.02,"teeth":0.06,"glasses":true}

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		errors.append(msg)
		printerr(msg)

func capture(name):
	# A fresh 3D viewport with a nested facial decal needs several frames.
	for i in 5: await process_frame
	await create_timer(0.23).timeout
	await RenderingServer.frame_post_draw
	var picture=ui.view if ui.route=="Importation" else f.reveal.stage
	check(picture.vp.get_texture().get_image().get_used_rect().size.y>picture.vp.size.y/3,name+" visible")
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: root.get_texture().get_image().save_png(folder.path_join(name+".png"))

func scan(d):
	var raw=ui.Store.encode(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	ui.received("code","MP1:"+Marshalls.raw_to_base64(raw))
	var show=ui.view.get_parent()
	show.set_process(false)
	return show

func submit():
	f.waiting=true
	ui.received("face_busy",thumb)
	if f.showing: f.reveal.set_process(false)
	return f.reveal

func action(text):
	for b in ui.page.find_children("*","Button",true,false):
		if b.text==text and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return true
	return false

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.sounds=false
	ui.db.people.clear()
	await process_frame
	var d=ui.demo(0)
	var show=scan(d)
	check(not show.prompt.visible and ui.active().is_empty(),"no premature import")
	show.advance(0.61)
	check(show.actor.visible and show.actor.position.y>show.base.y and not show.prompt.visible,"airborne before prompt")
	await capture("jump")
	ui.navigate_back()
	check(ui.pending.is_empty() and ui.active().is_empty(),"cancel during QR")
	show=scan(d)
	show.advance(1.02)
	check(show.prompt.visible and show.actor.position==show.base and ui.active().is_empty(),"land without writing")
	show.advance(1)
	await capture("arrived")
	check(action("Enregistrer"),"accept button")
	ui.accept_import()
	check(ui.active().size()==1,"single confirmed import")
	show=scan(d)
	show.complete()
	check(show.prompt.visible and show.actor.visible,"skip")
	ui.refresh_size()
	check(ui.view.get_parent().finished,"resize does not replay QR")
	check(action("Importer une copie") and ui.active().size()==2,"duplicate prompt")
	for kind in ["ver3","switch2"]:
		ui.received(kind,Marshalls.raw_to_base64(ui.D.char_bytes(d)))
		check(ui.route=="Importation" and ui.view.get_parent().qr and not ui.view.get_parent().prompt.visible,kind)
		ui.navigate_back()
	# Use an existing Mii's portrait as a synthetic camera thumbnail.
	var stage=ui.stage(ui.page,0,0,172,172)
	stage.fit_portrait(stage.put(ui.demo(3),86,218,220))
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var photo=stage.vp.get_texture().get_image()
	var b=Image.create(photo.get_width(),photo.get_height(),false,Image.FORMAT_RGBA8)
	b.fill(Color("a3e4e6"))
	b.blend_rect(photo,Rect2i(Vector2i.ZERO,photo.get_size()),Vector2i.ZERO)
	thumb=Marshalls.raw_to_base64(b.save_jpg_to_buffer())
	metrics.compare=thumb
	f=ui.face_creator
	f.start(ui)
	var block=submit()
	block.advance(0.85)
	check(f.busy and block.cube.visible and not block.actor.head.visible and block.skip.disabled,"cube hides face")
	await capture("struggle")
	block.advance(6)
	check(f.busy and f.showing and f.result.is_empty() and not block.finished,"wait for real result")
	ui.received("face_ready",JSON.stringify(metrics))
	block.advance(0.54)
	check(block.actor.head.visible and block.revealed and f.result.glasses==1,"reveal measured actor")
	await capture("reveal")
	block.advance(1)
	check(not f.showing and not f.busy and f.compare and f.block_photo==null and not f.samples[0].has("compare"),"session preview")
	var previous=f.result.duplicate(true)
	var old_compare=f.compare
	f.combining=true
	block=submit()
	ui.received("face_error","Essaie une autre photo.")
	block.advance(2.2)
	check(block.outcome=="failed" and block.actor.head.visible,"give up animation")
	await capture("sigh")
	block.advance(1)
	check(not f.showing and f.result==previous and f.samples.size()==1 and f.compare==old_compare,"retain previous portrait")
	check(action("Garder le portrait précédent") and not f.error and f.result==previous,"recover after failed photo")
	block=submit()
	ui.received("face_ready","{}")
	check(block.outcome=="failed" and not block.skip.disabled,"invalid measurements")
	block.skip.pressed.emit()
	check(not f.showing and f.result==previous,"skip failed attempt")
	block=submit()
	ui.navigate_back()
	ui.received("face_ready",JSON.stringify(metrics))
	check(ui.route!="Face2Mii" and f.result.is_empty() and f.compare==null and f.block_photo==null,"ignore late result")
	ui.db.settings.motion=false
	show=scan(ui.demo(1))
	check(show.finished and show.actor.visible and show.prompt.visible and show.actor.motion.paused,"instant QR")
	ui.navigate_back()
	f.start(ui)
	submit()
	ui.received("face_ready",JSON.stringify(metrics))
	check(not f.showing and not f.busy and f.result.glasses==1 and ui.active().size()==2,"instant portrait")
	f.leave(ui)
	ui.db.settings.motion=true
	ui.performance.open(ui,d)
	var gallery=ui.performance
	check(gallery.choices.size()==24 and gallery.player.DURATION.size()==24,"24 clips")
	gallery.switcher.pressed.emit()
	check(not gallery.choices[0].visible and gallery.choices[23].visible,"second page")
	check(action("Disco"),"play new gesture")
	gallery.scrub(0.37)
	gallery.freeze()
	check(ui.cast[0].clip==21 and ui.cast[0].phase==0.37,"freeze for photo")
	ui.performance.open(ui,d)
	check(gallery.choices[21].visible and gallery.index==21 and gallery.player.paused,"reopen new gesture")
	ui.soundtrack.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.75).timeout
	print("Arrivals failures: ",errors)
	quit(0 if errors.is_empty() else 1)
