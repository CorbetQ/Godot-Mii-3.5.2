extends SceneTree

var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")
var ui

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok: failures.append(msg)

func settle():
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw

func save_frame(pic,name):
	if folder: pic.save_png(folder.path_join("profile-"+name+".png"))

func spread(pic,box):
	var lo=1.0
	var hi=0.0
	for y in range(box.position.y,box.end.y):
		for x in range(box.position.x,box.end.x):
			var red=pic.get_pixel(x,y).r
			lo=minf(lo,red)
			hi=maxf(hi,red)
	return (hi-lo)*255.0

# Compare identical cameras at the same resolution. A reduction in
# supersampling alone must never pass for a different material profile.
func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	ui.db.settings.occlusion=true
	ui.go("Réglages")
	ui.hide()
	var person=ui.demo(0)
	person.custom={"hair_color":"884428","brow_color":"5f2d1f"}
	var scenes=[]
	for quality in 3:
		var frame=ui.stage(root,-500,-500,400,400,quality)
		frame.vp.size=Vector2i(512,512)
		frame.vp.msaa_3d=Viewport.MSAA_DISABLED
		frame.vp.transparent_bg=false
		frame.vp.get_child(0).environment.background_color=Color("e7eff8")
		frame.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		frame.lighting.glasshouse(true)
		frame.put(person,200,372,346,-0.26)
		frame.fit_portrait(frame.actors[0])
		check(frame.quality==quality and frame.lighting.quality==quality,"stage profile")
		check(frame.lighting.rim.visible==(quality!=0),"rim")
		check(frame.lighting.key.shadow_enabled==(quality!=0),"shadow map")
		scenes.append(frame)
	await settle()
	var samples=[]
	var hair=[]
	var shirt=[]
	for quality in 3:
		var pic=scenes[quality].vp.get_texture().get_image()
		save_frame(pic,str(quality))
		samples.append(hash(pic.get_data()))
		hair.append(spread(pic,Rect2i(167,95,48,45)))
		shirt.append(spread(pic,Rect2i(220,412,43,58)))
		check(pic.get_pixel(256,256)!=pic.get_pixel(0,0),"missing subject")
	print("Red channel range, hair / cotton ",hair," / ",shirt)
	for swatch in [hair,shirt]:
		check(swatch[0]<2.1,"solid fill")
		check(swatch[1]>5.0 and swatch[1]<swatch[2],"intermediate shading")
	check(samples[0]!=samples[1] and samples[1]!=samples[2] and samples[0]!=samples[2],"three distinct finishes")
	for quality in 3:
		var frame=scenes[quality]
		frame.lighting.photo(2,2)
		check(frame.lighting.key.shadow_enabled==(quality!=0),"studio shadows")
		frame.lighting.island(23.0,1.0,1)
		check(frame.lighting.key.shadow_enabled==(quality!=0),"island shadows")
		frame.queue_free()
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Profiles failures: ",failures)
	quit(0 if not failures else 1)
