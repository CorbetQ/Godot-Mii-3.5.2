# Capture the actual Godot mix bus. Use an isolated headless instance.
extends SceneTree
const Share=preload("res://scripts/share_music.gd")
var failures=[]

func _initialize():
	run.call_deferred()

func run():
	var dest=OS.get_environment("PLAZA_BANK")
	if dest.is_empty():
		quit(2)
		return
	var capture=AudioEffectCapture.new()
	capture.buffer_length=14
	AudioServer.add_bus_effect(0,capture)
	var song=Share.new()
	root.add_child(song)
	song.level=-1.1
	song.request(Share.CHOICE)
	var start=Time.get_ticks_usec()
	var last=start
	var played=false
	var events=[[1.5,2],[3,3],[4,2],[5,1],[6,3],[7,1],[8,2],[8.04,3],[8.1,2],[8.14,1],[8.22,3]]
	var max_gap=0
	while Time.get_ticks_usec()-start<9600000:
		await process_frame
		var now=Time.get_ticks_usec()
		var t=float(now-start)/1000000
		if not played and song.fast.playing:
			print("Player ready ms ",t*1000)
			played=true
		if events and t>=events[0][0]:
			var e=events.pop_front()
			var old=song.clock(song.state==3)
			song.request(e[1])
			print("Event ",e," mixer ",capture.get_frames_available()," frame ",old," start ",song.since)
		max_gap=maxi(max_gap,now-last)
		last=now
	var frames=capture.get_frames_available()
	print("Frames ",frames," dropped ",capture.get_discarded_frames()," longest frame us ",max_gap)
	if frames<430000 or capture.get_discarded_frames() or song.state!=3 or song.gains!=Share.MIXES[3]:
		failures.append("mix or transition")
	var file=FileAccess.open(dest.path_join("bus.f32"),FileAccess.WRITE)
	file.store_buffer(capture.get_buffer(frames).to_byte_array())
	file.close()
	AudioServer.remove_bus_effect(0,0)
	song.stop_all()
	await create_timer(.30).timeout
	song.queue_free()
	await process_frame
	print("Bus failures ",failures)
	quit(0 if failures.is_empty() else 1)
