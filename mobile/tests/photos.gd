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
	print("Photo failures: ",errors)
	ui.soundtrack.stop()
	ui.soundtrack.stream=null
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if errors.is_empty() else 1)
