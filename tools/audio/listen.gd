# Record both real players and the SFX bus at the mixer output.
# No main scene, imported music, microphone or user data is involved.
extends SceneTree
const Share=preload("res://scripts/share_music.gd")
const Sfx=preload("res://scripts/share_sfx.gd")

func _initialize():
	run.call_deferred()

func run():
	var folder=OS.get_environment("PLAZA_BANK")
	if folder.is_empty() or AudioServer.get_mix_rate()!=48000:
		quit(2)
		return
	var music=Share.new()
	var fx=Sfx.new()
	root.add_child(music)
	root.add_child(fx)
	music.level=-1.1
	music.prepare()
	while not music.failed and not music._loaded(): await process_frame
	if music.failed:
		quit(2)
		return
	var capture=AudioEffectCapture.new()
	capture.buffer_length=50
	AudioServer.add_bus_effect(0,capture)
	var schedule=[[7.5,2,"channel"],[15,3,"qr"],[25,2,"back"],[32.5,1,"back"],[37.5,3,"guide"]]
	music.request(Share.CHOICE)
	while capture.get_frames_available()<46*48000:
		await process_frame
		var pos=capture.get_frames_available()
		if schedule and pos>=roundi(schedule[0][0]*48000):
			var event=schedule.pop_front()
			var outgoing=music.clock(music.state==Share.READING)
			music.request(event[1])
			fx.event(event[2])
			print("Cue ",event," at ",pos," source frame ",outgoing," target origin ",music.since)
	var file=FileAccess.open(folder.path_join("listen.f32"),FileAccess.WRITE)
	file.store_buffer(capture.get_buffer(capture.get_frames_available()).to_byte_array())
	file.close()
	print("SFX count ",fx.count," dropped ",capture.get_discarded_frames())
	var success=fx.count==5 and capture.get_discarded_frames()==0
	AudioServer.remove_bus_effect(0,0)
	music.stop_all()
	await create_timer(.3).timeout
	music.queue_free()
	fx.queue_free()
	await process_frame
	quit(0 if success else 1)
