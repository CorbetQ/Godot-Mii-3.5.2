extends SceneTree
# Contact sheets for the real Stage camera. Run with an isolated user data path.
const Outfit=preload("res://scripts/outfit.gd")
var ui
var failures=[]

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var folder=OS.get_environment("PLAZA_CAPTURES")
	for sheet in ["silhouettes","tenues","poses"]:
		var rows=ceili(Outfit.LOOKS.size()/6.0) if sheet=="tenues" else 1
		var columns=6 if sheet=="tenues" else 4
		var stage=ui.stage(ui.page,0,0,columns*184,rows*280)
		for i in (Outfit.LOOKS.size() if sheet=="tenues" else 4):
			var d=ui.demo(i%8 if sheet=="tenues" else [4,4,0,6][i])
			var angle=[0.0,PI/2,-0.36,0.31][i%4]
			match sheet:
				"silhouettes":
					if i>=2: Outfit.look(d,[2,1][i-2])
				"tenues":
					Outfit.look(d,i)
					angle=[0.0,0.28,-0.28][i%3]
				"poses":
					Outfit.look(d,i)
					d.pose=i
					d.weight=[127,0,64,64][i]
					d.height=[0,127,64,64][i]
					d.outfit.art=Outfit.pattern(1)
					angle=0
			var copy=d.duplicate(true)
			var actor=stage.put(d,92+184*(i%columns),260+280*int(i/columns),228,angle)
			if d!=copy or actor.arms.size()!=2 or not actor.find_child("Neck",true,false):
				failures.append([sheet,i,"assembly"])
			for arm in actor.arms:
				if not arm.global_transform.is_finite(): failures.append([sheet,i,"pose"])
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw
		var image=stage.vp.get_texture().get_image()
		var used=image.get_used_rect()
		if not Rect2i(1,1,image.get_width()-2,image.get_height()-2).encloses(used) or not used.has_area():
			failures.append([sheet,"framing",used])
		if folder:
			var bg=Image.create(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8)
			bg.fill(Color("f1f3f5"))
			image.convert(Image.FORMAT_RGBA8)
			bg.blend_rect(image,Rect2i(Vector2i.ZERO,image.get_size()),Vector2i.ZERO)
			bg.save_png(folder.path_join(sheet+".png"))
		stage.queue_free()
		await process_frame
	await verify_motion(folder)
	print("Silhouette failures: ",failures)
	ui.soundtrack.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if failures.is_empty() else 1)

func verify_motion(folder):
	var moments=[0.52,0.44,0.46,0.29,0.42,0.43,0.43,0.48,0.58,0.33,0.32,0.62]
	var stage=ui.stage(ui.page,0,0,4*192,3*310)
	var moves=[]
	var source=ui.demo(4)
	var copy=source.duplicate(true)
	for i in moments.size():
		var a=stage.put(source,96+192*(i%4),297+310*int(i/4),255,0)
		var m=a.animate()
		moves.append(m)
		m.paused=true
		var neck=a.head.transform
		var arm=a.arms[1].transform
		var eye=m.face.lids[1][1]
		var lip=m.face.lips[1]
		for frame in 61:
			m.sample(i,frame/60.0)
			for joint in [a.head,a.chest,a.body,a.legs[0],a.arms[1]]:
				if not joint.global_transform.is_finite(): failures.append(["joint",i,frame])
		if not neck.is_equal_approx(a.head.transform) or not arm.is_equal_approx(a.arms[1].transform):
			failures.append(["loop",i])
		if m.face.lids[1][0].texture!=eye or m.face.lips[0].texture!=lip:
			failures.append(["face reset",i])
		m.sample(i,moments[i])
	if source!=copy: failures.append("gesture changed avatar")
	if moves[1].face.lids[0][0].texture!=moves[1].face.lids[0][1] or moves[1].face.lids[1][0].texture==moves[1].face.lids[1][1]:
		failures.append("wink")
	if moves[6].actor.body.position.y<0.15: failures.append("jump")
	if moves[4].actor.arms[0].rotation.x>-0.8: failures.append("clap")
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	if folder:
		stage.vp.get_texture().get_image().save_png(folder.path_join("gestes.png"))
	stage.queue_free()
	await process_frame
