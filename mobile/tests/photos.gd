extends SceneTree
# Exercise the real PNG encoder and desktop delivery path with packaged assets.
var errors=[]

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func run():
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.soundtrack.stop()
	await process_frame
	ui.db.points=5
	var folder=OS.get_environment("PLAZA_CAPTURES")
	ui.go("Studio photo")
	for id in 6:
		ui.cast.clear()
		ui.add_actor(ui.demo(4))
		if id==1:
			for i in 2: ui.add_actor(ui.demo(i))
			for i in 3:
				ui.cast[i].clip=[6,0,1][i]
				ui.cast[i].phase=0.43
		if id==3:
			for i in [0,1,2,3,5,6,7]: ui.add_actor(ui.demo(i))
		ui.arrange()
		ui.D.Outfit.look(ui.cast[0].d,[7,2,8,6,10,5][id])
		ui.scene_id=id
		ui.shot_size=2160 if id==0 else 1080
		await ui.capture("photo")
		var image=Image.new()
		for file in DirAccess.get_files_at("user://"):
			if file.begins_with("Plaza-") and file.ends_with(".png"):
				image.load_png_from_buffer(FileAccess.get_file_as_bytes("user://"+file))
				DirAccess.remove_absolute("user://"+file)
		if image.get_size()!=Vector2i.ONE*ui.shot_size:
			errors.append(["dimensions",id])
			continue
		if image.get_pixel(0,0).a!=(0.0 if id==5 else 1.0): errors.append(["alpha",id])
		if image.get_pixelv(image.get_size()/2).a<0.9: errors.append(["subject",id])
		if folder: image.save_png(folder.path_join("photo%d.png"%id))
		print(ui.SET_NAMES[id]," PNG ",image.get_size())
	await test_studio(ui)
	print("Photo failures: ",errors)
	ui.soundtrack.stop()
	ui.soundtrack.stream=null
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if errors.is_empty() else 1)

func snapshot(ui,tag):
	for i in 6: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: root.get_texture().get_image().save_png(folder.path_join("studio-"+tag+".png"))
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		if not root.get_visible_rect().grow(1).encloses(rect) or minf(b.size.x,b.size.y)<40:
			errors.append(["bounds",tag,b.accessibility_name,rect])

func export_closeup(ui,tag):
	await snapshot(ui,tag)
	var view=ui.photo_vp.get_texture().get_image()
	await ui.capture("photo")
	var output=Image.new()
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with("Plaza-") and name.ends_with(".png"):
			output.load_png_from_buffer(FileAccess.get_file_as_bytes("user://"+name))
			DirAccess.remove_absolute("user://"+name)
	if output.get_size()!=Vector2i.ONE*ui.shot_size:
		errors.append(["resolution",tag])
		return
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: output.save_png(folder.path_join("export-"+tag+".png"))
	var rect=output.get_used_rect()
	if rect.size.x<ui.shot_size*.38 or output.get_pixelv(output.get_size()/2).a<.8: errors.append(["empty",tag,rect])
	if ui.scene_id==5:
		if ui.photo_tools.mode==ui.photo_tools.HEAD:
			if not Rect2i(Vector2i.ONE*4,output.get_size()-Vector2i.ONE*8).encloses(rect): errors.append(["alpha margins",tag,rect])
		elif rect.end.y!=ui.shot_size: errors.append(["shoulders",tag])
	elif output.get_pixel(4,4).a<1.: errors.append(["decor",tag])
	# Allow texture antialiasing and the different export mask resolution.
	view.resize(128,128,Image.INTERPOLATE_LANCZOS)
	output.resize(128,128,Image.INTERPOLATE_LANCZOS)
	var diff=0.0
	for x in 128:
		for y in 128:
			var delta=view.get_pixel(x,y)-output.get_pixel(x,y)
			diff+=absf(delta.r)+absf(delta.g)+absf(delta.b)+absf(delta.a)
	diff/=65536.
	if diff>.045: errors.append(["different from preview",tag,diff])
	print(tag," PNG ",ui.shot_size," bounds ",rect," preview delta ",diff)

func gesture(ui):
	var tools=ui.photo_tools
	var point=ui.position+ui.photo_rect.get_center()*ui.scale_ui
	var hover=InputEventMouseMotion.new()
	hover.position=point
	Input.parse_input_event(hover)
	await process_frame
	var start=InputEventMouseButton.new()
	start.button_index=MOUSE_BUTTON_LEFT
	start.pressed=true
	start.position=point
	Input.parse_input_event(start)
	await process_frame
	var drag=InputEventMouseMotion.new()
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	drag.position=point+Vector2(12,7)
	drag.relative=drag.position-point
	Input.parse_input_event(drag)
	await process_frame
	var end=start.duplicate()
	end.pressed=false
	end.position=drag.position
	Input.parse_input_event(end)
	await process_frame
	if tools.pan.x<=0 or tools.pan.y<=0: errors.append("pan gesture")
	for down in [true,false]:
		for i in 2:
			var touch=InputEventScreenTouch.new()
			touch.index=i
			touch.pressed=down
			touch.position=point+Vector2(40 if i else -40,0)
			Input.parse_input_event(touch)
			await process_frame
		if down:
			var pinch=InputEventScreenDrag.new()
			pinch.index=1
			pinch.position=point+Vector2(56,0)
			pinch.relative=Vector2(16,0)
			Input.parse_input_event(pinch)
			await process_frame
	if tools.zoom<1.1: errors.append("pinch gesture")
	tools.recenter()
	if not is_equal_approx(tools.zoom,1.) or tools.pan!=Vector2.ZERO: errors.append("recenter")

func test_studio(ui):
	var tools=ui.photo_tools
	ui.cast.clear()
	ui.scene_id=5
	ui.add_actor(ui.starter(0))
	var subject=ui.starter(4)
	subject.outfit.hat=8
	subject.outfit.hat_dye="ffc534"
	subject.glasses3d=3
	ui.add_actor(subject)
	ui.arrange()
	ui.cast[1].x=313
	ui.cast[1].angle=.12
	var original=ui.cast.duplicate(true)
	ui.go("Studio photo")
	ui.select_photo_tab(0)
	await snapshot(ui,"groupe")
	tools.change_mode(tools.HEAD)
	if ui.scene.actors.size()!=1 or ui.scene.actors[0].body.visible or not ui.scene.actors[0].head.visible: errors.append("isolated head")
	ui.shot_size=2160
	await export_closeup(ui,"couronne")
	await gesture(ui)
	ui.shot_size=1080
	tools.turn(-1)
	tools.tilt(3)
	tools.zoom_by(.88)
	tools.pan=Vector2(12,-5)
	tools.position_closeup()
	await export_closeup(ui,"angle")
	tools.change_mode(tools.PORTRAIT)
	await export_closeup(ui,"portrait")
	tools.change_mode(tools.SCENE)
	if ui.scene.actors.size()!=2 or ui.cast!=original: errors.append("group restored")
	tools.open_picker(false)
	if tools.results.is_empty(): errors.append("picker without filter")
	tools.filter_people("zzzz-absent")
	if tools.results: errors.append("empty filter result")
	ui.navigate_back()
	if ui.route!="Studio photo" or ui.cast!=original: errors.append("cancelled selection")
	ui.cast[1].d.outfit.hat=11
	ui.cast[1].clip=6
	ui.cast[1].phase=.42
	tools.change_mode(tools.HEAD)
	await export_closeup(ui,"magicien")
	ui.choose_set(2)
	ui.select_photo_tab(3)
	tools.set_caption("En ville !")
	tools.change_text(0)
	await export_closeup(ui,"ville")
	ui.timer_on=true
	ui.capture("photo")
	await process_frame
	ui.navigate_back()
	await create_timer(1.1).timeout
	if ui.taking or ui.route!="Studio photo" or is_instance_valid(tools.countdown): errors.append("cancel timer")
