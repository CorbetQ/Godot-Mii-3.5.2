extends SceneTree
# Regenerate the scene picker from the same world and camera as the PNG export.
func _initialize():
	run.call_deferred()

func run():
	for id in 5:
		var stage=preload("res://scripts/stage.gd").new()
		root.add_child(stage)
		stage.setup(420,420)
		var set_3d=preload("res://scripts/diorama.gd").new()
		stage.vp.add_child(set_3d)
		set_3d.build(stage,id,0)
		for frame in 3: await RenderingServer.frame_post_draw
		var image=stage.vp.get_texture().get_image().get_region(Rect2i(0,84,840,560))
		image.resize(240,160,Image.INTERPOLATE_LANCZOS)
		if image.save_webp("res://art/set%d.webp"%id,false,0.92)!=OK:
			quit(1)
			return
		stage.queue_free()
	quit()
