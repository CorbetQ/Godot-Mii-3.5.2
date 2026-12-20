extends SceneTree

var errors=[]
func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func verify(ok,msg):
	if not ok: errors.append(msg)

func run():
	var ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	var music=ui.soundtrack
	verify(ProjectSettings.get_setting("application/config/version")=="2.1.11","exported version")
	verify(ui.db.settings.music,"enabled on first run")
	if ResourceLoader.exists(music.BUILTIN):
		verify(music.stream and music.stream.loop and music.playing,"default loop")
		print("Default soundtrack duration ",music.stream.get_length())
	var test_file=OS.get_environment("PLAZA_SONG")
	if test_file:
		ui.go("Réglages")
		ui.import_music(test_file,"Personnel.mp3")
		verify(music.custom and music.stream.loop and music.playing,"import and play")
		verify(not JSON.stringify(ui.db).contains("Personnel"),"excluded from backup")
		ui.setting("music")
		await process_frame
		verify(music.stream_paused,"mute")
		ui.setting("music")
		await process_frame
		verify(not music.stream_paused and music.playing,"resume")
		verify(music.import_file("res://art/OFL.txt","bad.mp3")!="" and music.custom,"keep song on bad input")
		var other=load("res://scripts/soundtrack.gd").new()
		root.add_child(other)
		verify(other.custom and other.title=="Personnel","restore")
		other.queue_free()
		ui.default_music()
		verify(not music.custom and not FileAccess.file_exists(music.TRACK),"reset")
	test_grid()
	await test_editor(ui)
	music.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	print("Music failures: ",errors)
	quit(0 if errors.is_empty() else 1)

const Grid=preload("res://scripts/score_grid.gd")

func power(grid):
	var total=0.0
	for i in range(1,grid.weights.size()): total+=grid.weights[i]*grid.weights[i]
	return total

func test_grid():
	var grid=Grid.new()
	grid.start(3)
	grid.request(2,12*Grid.RATE)
	verify(grid.boundary==578182,"12 s -> 12.04545 s")
	grid.advance(578181)
	verify(grid.weights[3]==1.0,"no early transition")
	grid.advance(589091)
	verify(absf(grid.weights[3]-sqrt(0.5))<0.0001 and absf(power(grid)-1)<0.00001,"equal power")
	grid.advance(600001)
	verify(grid.weights[2]==1.0 and grid.weights[3]==0.0,"hair at 12.50")
	grid.request(3,Grid.CYCLE-1500)
	verify(grid.boundary==Grid.CYCLE,"seam quantization")
	grid.advance(Grid.CYCLE+9000)
	grid.request(1,Grid.CYCLE+9200)
	grid.request(7,Grid.CYCLE+9600)
	grid.request(2,Grid.CYCLE+10000)
	verify(grid.pending==2,"last tap wins")
	var previous=grid.weights.duplicate()
	for t in range(9000,36000,100):
		grid.advance(Grid.CYCLE+t)
		verify(grid.weights[0]==1 and absf(power(grid)-1)<0.00001,"constant power and bed")
		verify(absf(grid.weights[2]-previous[2])<0.01,"continuous retargeting")
		previous=grid.weights.duplicate()
	verify(grid.weights[2]==1 and grid.angle==0,"one lead")
	grid.start(8)
	grid.request(9,0)
	grid.advance(roundi(2*Grid.EIGHTH))
	verify(absf(grid.trim_db()+2.2)<0.001 and grid.weights[0]==1.0,"coincident cello attacks")
	grid.advance(roundi(4*Grid.EIGHTH))
	verify(grid.trim_db()==0.0,"no trim on solo")
	for bar in range(1,49):
		var frame=10*Grid.CYCLE+roundi((bar-0.5)*Grid.CYCLE/48.0)
		verify(Grid.save_name(frame)==("SAVE_Ab" if bar>=29 and bar<=42 else "SAVE_F"),"key at bar %d"%bar)

func test_editor(ui):
	var music=ui.soundtrack
	var ensemble=music.editor
	verify(ui.db.settings.editor_music,"adaptive default")
	ui.new_avatar("Alba")
	var player=ensemble.score
	verify(ensemble.active and ensemble.palette==3 and player.playing,"start on eyes")
	if music.stream: verify(music.stream_paused,"hold personal track")
	for i in Grid.FILES.size():
		var track=ensemble.bank.get_sync_stream(i)
		verify(track.loop and roundi(track.get_length()*Grid.RATE)==Grid.CYCLE,Grid.FILES[i])
	var playback=player.get_stream_playback()
	ui.change_cat(1)
	ui.change_cat(8)
	ui.change_cat(0)
	ui.toggle_lock()
	verify(player.get_stream_playback()==playback and ensemble.palette==1,"same clock through rebuilds")
	ui.open_island_closet()
	verify(ensemble.palette==7,"clothes")
	ui.closet.finish(false)
	verify(ensemble.palette==1 and player.get_stream_playback()==playback,"dressing returns to same clock")
	await create_timer(.85).timeout
	verify(ensemble.grid.weights[1]==1 and ensemble.grid.weights[0]==1,"settled on face")
	ensemble.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify(player.stream_paused,"pause in app background")
	ensemble.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	verify(not player.stream_paused and playback==player.get_stream_playback(),"resume without restart")
	ui.a.name=""
	ui.commit_avatar()
	verify(not ensemble.waiting and not ensemble.cue.playing,"invalid name")
	ui.a.name="Alba"
	var tmp=ui.Store.SAVE+".tmp"
	if DirAccess.make_dir_absolute(tmp)==OK:
		ui.commit_avatar()
		verify(ui.route=="Atelier" and not ensemble.waiting and not ensemble.cue.playing,"failed write")
		DirAccess.remove_absolute(tmp)
	else: verify(false,"write failure fixture")
	ui.db.settings.sounds=false
	ui.apply_preferences()
	ensemble.confirm()
	verify(not ensemble.waiting,"sound effects disabled")
	ui.db.settings.sounds=true
	ui.apply_preferences()
	player.seek(54.0)
	await create_timer(.21).timeout
	ui.commit_avatar()
	verify(ui.route=="Bibliothèque" and ensemble.waiting and ensemble.cue.stream==ensemble.saves.SAVE_Ab,"successful save in A flat")
	await create_timer(.39).timeout
	verify(ensemble.cue.playing and ensemble.envelope==0,"score ducked")
	ensemble.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	verify(ensemble.cue.stream_paused,"pause one-shot")
	ensemble.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await create_timer(3.0).timeout
	verify(not ensemble.active and not ensemble.cue.playing,"return to background")
	if music.stream: verify(music.playing and not music.stream_paused,"personal song resumes")
	ui.new_avatar("Sol")
	ensemble.confirm()
	ensemble.confirm()
	verify(ensemble.waiting and ensemble.cue.stream==ensemble.saves.SAVE_F,"single F cue")
	await create_timer(3.65).timeout
	verify(ensemble.envelope>0.99 and player.playing and ensemble.clock()>Grid.RATE*2,"editor stays in time")
	ui.db.settings.music=false
	ui.apply_preferences()
	verify(not player.playing and not ensemble.active and not ensemble.cue.playing,"music disabled")
	ui.db.settings.music=true
	ui.set_preference("editor_music",false,"Atelier")
	verify(not ensemble.active and not ui.Store.load_db().settings.editor_music,"persistent opt out")
	if music.stream: verify(not music.stream_paused,"personal song instead")
