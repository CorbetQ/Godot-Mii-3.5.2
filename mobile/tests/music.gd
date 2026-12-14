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
	verify(ProjectSettings.get_setting("application/config/version")=="1.3.10","exported version")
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
	music.stop()
	ui.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	print("Music failures: ",errors)
	quit(0 if errors.is_empty() else 1)
