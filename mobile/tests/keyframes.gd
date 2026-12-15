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

func shot(file):
	await create_timer(0.23).timeout
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		check(root.get_visible_rect().grow(1).encloses(rect),[file,b.text,rect])
		check(minf(b.size.x,b.size.y)>=40,[file,b.text,"size"])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

class QRBridge:
	var code=""
	var saved=[]
	func navigationtheme(_dark,_background): pass
	func makeqr(text):
		code=text
		var mock_image=Image.create(90,90,false,Image.FORMAT_RGBA8)
		mock_image.fill(Color.WHITE)
		return Marshalls.raw_to_base64(mock_image.save_png_to_buffer())
	func deliver(name,mime,_bytes,operation):
		saved.append([name,mime,operation])

var T
var C
var L

func verify_format():
	for i in L.CLIPS.size():
		var data=L.sequence(i)
		check(T.parse(data)==data and C.decode(C.encode(data))==data,"template "+str(i))
	var full=T.fresh("🌷".repeat(24))
	full.frames=[]
	for i in 48:
		var pose=[]
		for def in T.CHANNELS: pose.append(def[2-i%2])
		full.frames.append(T.key(i*21,pose,i%5))
	var extended=full.duplicate(true)
	for f in extended.frames:
		f.curve=5
		f.ease=[58,41]
	var largest=C.encode(extended)
	check(largest.length()==C.MAX_LENGTH and C.decode(largest)==extended,"full size custom QR")
	var code=C.encode(full)
	check(code.length()<=C.MAX_LENGTH and C.decode(code)==full,"one QR at capacity")
	check(not C.decode(code.left(-4)) and not C.decode("MP1:"+code),"invalid QR")
	var broken=Marshalls.base64_to_raw(code.trim_prefix(C.PREFIX))
	broken[11]^=4
	check(not C.decode(C.PREFIX+Marshalls.raw_to_base64(broken)),"checksum")
	check(not T.insert(full,999,T.REST),"key count")
	full.frames[2].at=0
	check(not T.parse(full),"out of order")
	full.frames[2].at=42
	full.frames[0].v[10]=80
	check(not T.parse(full),"unknown eye")
	var seq=T.fresh()
	var to=T.REST.duplicate()
	to[0]=112
	to[8]=51
	T.insert(seq,1000,to)
	for i in 5:
		seq.frames[0].curve=i
		var v=T.sample(seq,250)
		check(is_equal_approx(float(v[0]),[27.625,37.0,18.25,55.75,12.0][i]),"curve "+str(i))
		check(v[8]==-1 and T.sample(seq,1000)[8]==51,"discrete mouth")
	check(T.mirror(T.mirror(to))==to,"symmetric mirror")

func run():
	T=load("res://scripts/pose_track.gd")
	C=load("res://scripts/animation_code.gd")
	L=load("res://scripts/pose_library.gd")
	verify_format()
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.people.clear()
	for i in 4:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.db.scores.pose0_0=112
	ui.db.scores.pose0_8=19
	ui.db=ui.Store.restore(JSON.stringify(ui.db))
	check(ui.db.sequences[0].frames[0].v[0]==112 and ui.db.sequences[0].frames[0].v[8]==19,"legacy poses")
	var saved=ui.db.people[0].duplicate(true)
	ui.go("Poses")
	var c=ui.modules.Poses
	c.recall(0)
	check(c.pose[0]==112,"restore legacy pose")
	c.tool(2)
	c.adjust(87,0)
	c.add_key()
	check(c.at==200 and c.track.frames.size()==2,"create")
	c.adjust(144,0)
	c.scrub(100,true)
	check(is_equal_approx(c.pose[0],115.5),"interpolation")
	c.adjust(45,1)
	check(c.track.frames[1].at==100,"auto-key")
	c.history(false)
	check(c.track.frames.size()==2,"undo")
	c.history(true)
	c.copy_or_paste()
	c.scrub(620,true)
	c.copy_or_paste()
	check(c.track.frames[3].v[1]==45,"paste")
	c.switch_zone(2)
	c.arm_move()
	c.scrub(823,false)
	c.scrub(870,true)
	check(c.track.frames[-1].at==870,"drag key")
	c.history(false)
	check(c.track.frames[-1].at==620,"drag undo")
	c.remove_key()
	check(c.track.frames.size()==3,"delete")
	c.play_settings(0)
	c.duration(2)
	c.play()
	c.tick(4.5)
	check(c.at==1000 and not c.playing and c.track.duration==4,"one-shot timing")
	c.tool(1)
	check(c.track.frames.back().v==c.track.frames.front().v and c.track.loop,"close loop")
	c.reverse_track()
	check(T.parse(c.track)==c.track,"reverse")
	c.switch_zone(3)
	c.select_section(2)
	c.preset(0)
	c.scrub(370,true)
	await shot("modeles")
	c.switch_zone(0)
	await shot("corps")
	c.switch_zone(1)
	await shot("visage")
	c.choose_eyes(0)
	await shot("yeux")
	c.select_shape(25)
	c.back()
	c.choose_eyes(2)
	c.select_shape(79)
	c.back()
	c.open_gallery(12)
	c.select_shape(27)
	c.back()
	c.open_gallery(8)
	await shot("bouches")
	c.select_shape(51)
	c.back()
	var face=c.rig.head.get_child(0)
	check(face.lids[0][0].texture==ui.Portrait.texture_for("Eye_25") and face.lids[1][0].texture==ui.Portrait.texture_for("Eye_79"),"different eyes")
	check(face.brows[1][0].texture==ui.Portrait.texture_for("Eyebrow_27") and face.lips[0].texture==ui.Portrait.texture_for("Mouth_51"),"custom textures")
	check(saved==ui.db.people[0],"avatar unchanged")
	c.history(false)
	c.switch_zone(2)
	await shot("piste")
	c.request_save(1)
	c.action(0)
	await shot("projets")
	c.request_save(1)
	check(c.page_mode=="overwrite","overwrite prompt")
	c.back()
	c.back()
	c.switch_zone(3)
	c.select_section(2)
	c.preset(0)
	c.scrub(370,true)
	c.pose_action(2)
	check(ui.cast[0].custom_pose==c.pose,"photo pose")
	ui.go("Poses")
	c.action(2)
	c.send_film()
	var film=ui.modules["Cinéma"]
	check(film.frames_total()==45 and film.single==c.track,"single sequence timing")
	film.start(0)
	film.tick(1.1)
	await shot("video")
	film.back()
	film.back()
	check(ui.route=="Poses","return to editor")
	check(ui.Store.load_db().pose_work==c.track,"autosave")
	ui.go("Cinéma")
	film.choose_move(0)
	film.open_custom()
	film.apply_custom(ui.db.sequences[1])
	film.sample(17)
	var actor=film.scene.actors[0]
	check(actor.arms[1].rotation.z>1.3,"cinema custom actor")
	film.show_mode("projects")
	film.manage(0,1)
	var db=ui.Store.load_db()
	check(db.films[0].cuts[0].clip_track==ui.db.sequences[1],"embedded track")
	ui.db.settings.dark=true
	ui.go("Partage")
	await shot("partage_anim")
	ui.go("QR animation")
	var exchange=ui.modules["QR animation"]
	exchange.select(0)
	await shot("envoi")
	check(exchange.track==c.track,"send draft")
	var bridge=QRBridge.new()
	ui.native=bridge
	exchange.proceed()
	check(C.decode(bridge.code)==c.track and not exchange.bytes.is_empty(),"QR bridge")
	exchange.send(0)
	exchange.send(1)
	check(bridge.saved.size()==2 and bridge.saved[1]==["Plaza-animation.png","image/png","share"],"save and share")
	ui.native=null
	var draft=ui.db.pose_work.duplicate(true)
	var old=ui.db.sequences[0].duplicate(true)
	var received=L.sequence(3)
	ui.open_inbox()
	ui.received("extra_animation","ANIM1:broken")
	check(ui.route=="Partage","reject malformed")
	ui.received("extra_animation",C.encode(received))
	check(ui.route=="QR animation" and exchange.incoming,"animation scan")
	exchange.choose(1)
	check(ui.selected==1,"preview with another avatar")
	await shot("reception")
	exchange.back()
	check(ui.route=="Partage" and ui.share_tab==1 and ui.db.sequences[0]==old,"reject with no mutation")
	ui.db.settings.motion=false
	ui.received("extra_animation",C.encode(received))
	check(not exchange.playing,"reduced motion")
	exchange.toggle()
	exchange.tick(0.3)
	check(exchange.clock>0,"manual preview")
	exchange.proceed()
	await shot("destination")
	exchange.choose_slot(0)
	check(exchange.mode=="replace" and ui.db.sequences[0]==old,"slot protected")
	exchange.back()
	exchange.choose_slot(4)
	db=ui.Store.load_db()
	check(db.sequences[4]==received and db.sequences[0]==old and db.pose_work==draft,"save QR without replacing draft")
	ui.go("Poses")
	c.recall(4)
	check(c.track==received,"received animation editable")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.65).timeout
	print("Keyframes failures: ",failures)
	quit(0 if not failures else 1)
