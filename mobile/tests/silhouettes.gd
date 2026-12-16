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
	await verify_sizes(folder)
	await verify_edges(folder)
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

func verify_sizes(folder):
	var stage=ui.stage(ui.page,0,0,960,630)
	var sizes=[[64,64],[127,64],[64,0],[127,0],[0,127]]
	var height_at_rest=[]
	for i in 10:
		var j=i%5
		var d=ui.demo(4 if i<5 else 0)
		d.height=sizes[j][0]
		d.weight=sizes[j][1]
		if i>=5: Outfit.look(d,1)
		var saved=d.duplicate(true)
		var actor=stage.put(d,96+192*j,296+315*int(i/5),270,0 if i<5 else 0.39)
		height_at_rest.append(actor.head.position.y)
		var motion=actor.animate()
		motion.paused=true
		var rest=actor.head.position
		var fit=actor.chest.basis
		var head_fit=actor.head.scale
		var socket=actor.neck_socket()
		var head_pin=actor.head.transform.affine_inverse()*(actor.chest.transform*socket)
		var leg=actor.legs[0].get_child(0)
		var foot=leg.get_child(-1)
		var knee=actor.joint_pin(2)
		var shin_length=(leg.transform*knee).distance_to(leg.transform*foot.position)
		var hand=actor.palms[1]
		var arm=actor.arms[1]
		var elbow=motion.rig.find_bone("Elbow_L")
		var wrist=motion.rig.find_bone("Hand_L")
		var pin=arm.global_transform*actor.joint_pin(1)
		var upper=arm.global_position.distance_to(pin)
		var lower=pin.distance_to(hand.global_position)
		for clip in motion.NAMES.size():
			for f in [0.0,0.25,0.44,0.71,1.0]:
				motion.sample(clip,f)
				var basis=actor.chest.basis
				if not (basis.transposed()*basis).is_equal_approx(fit.transposed()*fit):
					failures.append(["torso stretch or shear",i,clip,f])
				if not actor.head.scale.is_equal_approx(head_fit) or not (actor.head.transform*head_pin).is_equal_approx(actor.chest.transform*socket):
					failures.append(["neck separation",i,clip,f])
				if not actor.shoulders.position.is_equal_approx(actor.chest.transform*Vector3(0,0.361,0)):
					failures.append(["shoulder separation",i,clip,f])
				if not is_equal_approx(shin_length,(leg.transform*knee).distance_to(leg.transform*foot.position)):
					failures.append(["shin stretch",i,clip,f])
				var palm=hand.global_transform.basis.get_scale().abs()
				if maxf(palm.z,maxf(palm.x,palm.y))/minf(palm.z,minf(palm.x,palm.y))>1.01:
					failures.append(["stretched hand",i,clip,f])
				pin=arm.global_transform*actor.joint_pin(1)
				if not is_equal_approx(upper,arm.global_position.distance_to(pin)) or not is_equal_approx(lower,pin.distance_to(hand.global_position)):
					failures.append(["bone length",i,clip,f])
				var mid=actor.global_transform*motion.rig.get_bone_global_pose(elbow).origin
				var end=actor.global_transform*motion.rig.get_bone_global_pose(wrist).origin
				if not mid.is_equal_approx(pin) or not end.is_equal_approx(hand.global_position):
					failures.append(["skeleton alignment",i,clip,f])
				if f==1.0 and actor.joint_angles!=[0.0,0.0,0.0,0.0]:
					failures.append(["joint reset",i,clip])
				if clip==0 and f==0.44 and actor.joint_angles[1]<0.2:
					failures.append(["wave",i])
				if clip==10 and f==0.25 and actor.joint_angles[2]<0.6:
					failures.append(["stride",i])
				if clip==4 and f==0.25:
					var gap=hand.global_position.distance_to(actor.palms[0].global_position)
					if not is_equal_approx(gap,palm.x): failures.append(["clap",i,gap,palm.x])
		if not rest.is_equal_approx(actor.head.position) or saved!=d:
			failures.append(["stature after motion",i])
		if not is_equal_approx(foot.global_transform.basis.y.length()/actor.scale.y,1.22*1.2*0.9):
			failures.append(["shoe height",i])
		if j==3 and actor.build_width<0.92: failures.append("tall thin build")
	if not height_at_rest[1]>height_at_rest[0] or not height_at_rest[0]>height_at_rest[4]:
		failures.append("height order")
	for n in 4: await process_frame
	await RenderingServer.frame_post_draw
	if folder:
		var img=stage.vp.get_texture().get_image()
		var bg=Image.create(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8)
		bg.fill(Color("f1f3f5"))
		img.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i.ZERO)
		bg.save_png(folder.path_join("proportions.png"))
	stage.queue_free()
	await process_frame

# Pale facial hair on warm skin exposes any double application of alpha.
func verify_edges(folder):
	var d=ui.demo(4)
	d.hair=1
	d.glasses=0
	d.stache=1
	d.beard=5
	d.brow=7
	d.brow_y=10
	d.shirt=5
	d.outfit.shoe=1
	d.outfit.trim="fff3e8"
	d.custom={"iris":"455699","hair_color":"fff4de","beard_color":"fff5ea","brow_color":"ffffff"}
	d.height=127
	d.weight=0
	d.pose=2
	d.mood=4
	var stage=ui.stage(ui.page,0,0,560,835)
	stage.put(d,280,810,758,0)
	for frame in 4: await process_frame
	await RenderingServer.frame_post_draw
	var pic=stage.vp.get_texture().get_image()
	# The brow and cheek boundary contain only skin and pale hair.
	# In both regions red should remain high even at partial coverage.
	for region in [Rect2(0.345,0.218,0.115,0.033),Rect2(0.300,0.343,0.092,0.044)]:
		var low=1.0
		var high=0.0
		for y in range(int(region.position.y*pic.get_height()),int(region.end.y*pic.get_height())):
			for x in range(int(region.position.x*pic.get_width()),int(region.end.x*pic.get_width())):
				var pixel=pic.get_pixel(x,y)
				low=minf(low,pixel.r)
				high=maxf(high,pixel.b)
		if low<0.90 or high<0.75: failures.append(["light hair edge",region,low,high])
	if folder:
		var bg=Image.create(pic.get_width(),pic.get_height(),false,Image.FORMAT_RGBA8)
		bg.fill(Color("e5ebf5"))
		pic.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(pic,Rect2i(Vector2i.ZERO,pic.get_size()),Vector2i.ZERO)
		bg.save_png(folder.path_join("contours.png"))
	stage.queue_free()
	await process_frame
