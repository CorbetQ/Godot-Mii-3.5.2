extends SceneTree
var folder=OS.get_environment("PLAZA_CAPTURES")
func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()
func run():
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.people.clear()
	for i in 510:
		var d=ui.demo(i%8)
		d.name="Invité "+str(i)
		d.color=i%12
		d.outfit.top=Color.from_hsv(fposmod(i*0.616,1.0),0.72,0.89).to_html(false)
		d.shirt=i%12
		d.outfit.shoe=i%12
		d.outfit.cut=i%11
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	var life=ui.life
	life.expanded=true
	ui.go("Ma Plaza")
	var c=life.crowd
	var valid=life.people.size()==500
	var distance=0.0
	for n in [8,36,200,500]:
		while c.count<n: await process_frame
		if n==500: await create_timer(1.0).timeout
		valid=valid and distance<life.decor.cam.position.length()
		distance=life.decor.cam.position.length()
		print("count ",c.count," ready ",c.ready_count," cam ",life.decor.cam.position)
		await RenderingServer.frame_post_draw
		if folder: root.get_texture().get_image().save_png(folder.path_join("grand%d.png"%n))
	var cam=life.decor.cam
	var mis=0
	for j in 495:
		if not cam.is_position_in_frustum(c.positions[j]+Vector3.UP): mis+=1
	print("outside ",mis)
	valid=valid and mis==0 and c.ready_count==500 and scene_count(c)==495
	for a in life.scene.actors:
		if not cam.is_position_in_frustum(a.position+Vector3.UP): valid=false
	life.meet(499)
	life.move(1)
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join("full500.png"))
	valid=valid and life.focused==499 and life.scene.actors.size()==6
	ui.navigate_back()
	life.move(1)
	valid=valid and life.focused<0 and life.scene.actors.size()==5
	life.city.travel(1,499)
	for i in 12: life.move(0.12)
	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	var last=c.count-1-c.near_count
	var hidden=c.batches[last/c.PAGE].multimesh.get_instance_custom_data(last%c.PAGE).a<0.5
	valid=valid and hidden and c.details.has(499) and c.details.size()<=c.DETAIL_LIMIT[ui.db.settings.quality]
	print("Tracked last resident ",c.details.has(499)," extra rigs ",c.details.size()," pages ",c.batches.size())
	if folder: root.get_texture().get_image().save_png(folder.path_join("follow500.png"))
	print("Meetings ",life.walks.meetings)
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.5).timeout
	print("Crowd checks ",valid)
	quit(0 if valid else 1)

func scene_count(c):
	var count=0
	for page in c.batches: count+=page.multimesh.visible_instance_count
	return count
