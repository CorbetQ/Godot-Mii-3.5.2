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
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		if b.get_parent().clip_contents: continue
		check(root.get_visible_rect().grow(1).encloses(rect),[file,b.text,rect])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	ui.db.people.clear()
	for i in 7:
		var d=ui.demo(i%4)
		d.merge({"stats":{},"fav":false,"trash":false,"group":""},true)
		ui.db.people.append(d)
	ui.selected=0
	ui.db.selected=0
	ui.db=ui.Store.restore(JSON.stringify(ui.db))
	ui.apply_preferences()
	ui.go("Réglages")
	ui.prefs.open("Interface")
	await shot("ambiance")
	ui.experience.change(1,"theme")
	ui.prefs.open("Performances")
	await shot("moteur")
	ui.prefs.open("Diagnostic")
	await shot("diagnostic")
	var test=Image.create(48,48,false,Image.FORMAT_RGBA8)
	var key="test".sha256_text()
	ui.experience.remember(key,test)
	ui.experience.load_portrait(key)
	check(key in ui.thumbs and ui.experience.hits>0,"disk portrait")
	ui.experience.forget()
	check(not FileAccess.file_exists("user://portraits-v2/"+key+".png"),"purge")
	ui.db.settings.motion=true
	ui.db.settings.clock=2
	ui.db.settings.weather=4
	ui.go("Ma Plaza")
	await shot("quartier")
	var city=ui.life.city
	city.show_map()
	await shot("ville")
	city.cycle("clock",4)
	check(city.night>0.85,"night sky")
	city.travel(2)
	check(ui.life.lens.mode==2 and ui.life.lens.active,"tour")
	city.travel(1,1)
	check(ui.life.lens.tracked==1,"follow")
	ui.db.settings.motion=false
	ui.db.settings.theme=0
	ui.open_dressing()
	ui.go("Style")
	var st=ui.modules.Style
	st.alter(1,"layer")
	st.alter(1,"hat")
	st.alter(3,"neck")
	st.alter(1,"bag")
	st.alter(1,"weave")
	st.color(7)
	await shot("vestiaire")
	st.section(1)
	await shot("matieres")
	st.section(2)
	var press=InputEventMouseButton.new()
	press.pressed=true
	press.position=st.scene.size*0.5
	st.gesture(press)
	check("1" in st.look.outfit.art,"paint directly on garment")
	await shot("dessin")
	st.section(3)
	st.store()
	var saved=ui.Store.restore(JSON.stringify(ui.db))
	check(saved.people[0].closet[0].outfit.layer==1 and saved.people[0].closet[0].outfit.hat==1,"personal closet")
	st.wear(0)
	check(st.look.outfit.weave==1,"fabric restored")
	st.back()
	ui.go("Poses")
	var pose=ui.modules.Poses
	pose.toggle_handles()
	var base=pose.tip(0)
	var goal=base+Vector2(-19,-20)
	pose.reach(0,goal)
	check(pose.tip(0).distance_to(goal)<base.distance_to(goal) and abs(pose.pose[32])>0,"articulated hand")
	pose.pose[3]=38
	pose.pose[35]=-56
	pose.store_pose(pose.pose)
	pose.select_section(4)
	await shot("articulations")
	pose.edit_curve()
	var handles=ui.page.find_children("*","HSlider",true,false)
	handles[0].value=78
	handles[1].value=91
	check(pose.curve_points==[78,91],"adjust curve handles")
	await shot("courbe")
	pose.apply_curve()
	check(pose.track.frames[0].ease==[78,91],"custom curve")
	var code=load("res://scripts/animation_code.gd")
	check(code.decode(code.encode(pose.track))==pose.track,"articulated QR")
	var old=pose.track.duplicate(true)
	old.frames[0].v.resize(32)
	check(pose.Track.parse(old).frames[0].v[32]==0,"legacy 32 channels")
	var shared=ui.modules["QR animation"]
	shared.receive_code(ui,code.encode(pose.track))
	shared.proceed()
	shared.choose_slot(5)
	check(ui.Store.restore(JSON.stringify(ui.db)).received_clips.size()==1,"saved incoming clips")
	ui.go("QR animation")
	shared.open_archive()
	shared.view_received(0)
	check(shared.track==pose.track and shared.incoming,"archived preview")
	shared.back()
	shared.remove_received(0)
	check(not ui.db.received_clips and ui.db.sequences[5]==pose.track,"remove without losing project")
	ui.go("Cinéma")
	var film=ui.modules["Cinéma"]
	film.guest=1
	film.cuts[0].clip_track=pose.track.duplicate(true)
	film.show_mode("timeline")
	var audio=PackedByteArray()
	audio.resize(88200)
	for i in range(0,44100,2): audio.encode_s16(i,roundi(sin(i*0.1)*19000))
	ui.received("extra_voice",Marshalls.raw_to_base64(audio))
	check(film.envelope.size()==15 and film.envelope[0]>0.7 and film.envelope[-1]<0.05,"lip envelope")
	film.volume(50)
	check(film.sound_data().decode_s16(40)==audio.decode_s16(40)/2,"volume")
	await shot("montage")
	film.track_cell(0,2)
	check(film.cuts[0].camera==1,"animated camera")
	film.back()
	film.start(0)
	await process_frame
	film.tick(0.1)
	film.stop()
	ui.go("Accueil")
	check(film.audio.is_empty(),"session-only audio")
	var f=ui.face_creator
	f.start(ui)
	var m={"skin":"#d6a57a","hair":"#dfdcd9","iris":"#372314","ratio":1.19,"jaw":0.83,"eyes":0.2,"gap":0.25,"opening":0.07,"brow":0.11,"nose":0.27,"mouth":0.46,"smile":0.02,"teeth":0.06,"hairStyle":"crop","frameShape":5,"frameSize":5,"frameColor":"#18171d","glasses":true,"beard":3,"stache":2,"beardColor":"#e6e5e3","frameQuality":0.94,"lightQuality":0.87}
	f.variants(ui,m)
	f.combining=true
	m.glasses=false
	m.frameQuality=0.1
	f.variants(ui,m)
	check(f.samples.size()==2 and f.result.glasses==5 and f.candidates.size()==3,"weighted observations")
	f.details(ui,true)
	await shot("indices")
	f.details(ui,false)
	await shot("fusion")
	ui.go("Accueil")
	root.size=Vector2i(1050,660)
	await create_timer(0.35).timeout
	check(ui.split_layout,"landscape split")
	await shot("paysage")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.65).timeout
	print("Evolution failures: ",failures)
	quit(0 if failures.is_empty() else 1)
