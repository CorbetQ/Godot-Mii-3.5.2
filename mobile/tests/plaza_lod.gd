extends SceneTree
var folder=OS.get_environment("PLAZA_CAPTURES")
var failures=[]
func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func run():
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":true},true)
	ui.db.people.clear()
	for i in 12:
		var d=ui.demo(i%8)
		if i==5:
			d.merge({"hair":1,"custom":{},"hair_color":8,"brow_color":8,"beard_color":8,"beard":1,"glasses":1,"frame":8,"color":5},true)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.selected=0
	var life=ui.life
	ui.go("Ma Plaza")
	var c=life.crowd
	while c.count<12: await process_frame
	var lens=life.lens
	lens.toggle_view()
	var at=c.positions[0]
	lens.center=Vector2(at.x,at.z)
	lens.distance=7.6
	for i in 10: await process_frame
	check(c.details.has(5) and life.still_frames==0,"static resident wakes and settles")
	check(life.scene.actors.size()==5 and c.details.size()<=c.DETAIL_LIMIT[ui.db.settings.quality],"bounded fixed actors")
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join("lens.png"))
	var mesh=c.batches[0].multimesh
	check(mesh.get_instance_custom_data(0).a<0.5,"no overlapping sprite")
	life.meet(5)
	check(life.focused==5 and life.closeup.visible and c.details.has(5) and not c.details[5].visible,"single close-up")
	life.release_camera()
	check(life.focused==-1 and c.details.has(5) and c.details[5].visible,"return restores detail")
	lens.distance=30.0
	for i in 6: await process_frame
	check(c.details.is_empty() and mesh.get_instance_custom_data(0).a>0.5,"restore distant sprite")
	lens.mode=1
	lens.tracked=5
	for i in 5: await process_frame
	check(c.details.has(5) and c.details.size()==1,"follow overrides distance")
	lens.mode=0
	lens.distance=7.6
	for i in 8: await process_frame
	check(c.details.has(5),"detail after second zoom")
	ui.db.settings.motion=true
	ui.go("Ma Plaza")
	c=life.crowd
	while c.count<12: await process_frame
	life.lens.toggle_view()
	life.lens.mode=1
	life.lens.tracked=5
	for i in 10: life.move(0.13)
	check(c.details.has(5) and c.details[5].position.is_equal_approx(c.positions[0]) and c.details[5].motion!=null,"walk in sync")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.3).timeout
	print("LOD failures: ",failures)
	quit(0 if not failures else 1)
