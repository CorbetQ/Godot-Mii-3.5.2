# Offline Godot 4.7.2 validation. Mix 10 cycles of each imported stream.
extends SceneTree
const Share=preload("res://scripts/share_music.gd")
var errors=[]

func _initialize():
	run.call_deferred()

func run():
	var player=Share.new()
	root.add_child(player)
	var baseline=OS.get_static_memory_usage()
	var start=Time.get_ticks_usec()
	player.prepare()
	while not player.failed and not player._loaded():
		await process_frame
	if player.failed or AudioServer.get_mix_rate()!=48000:
		quit(2)
		return
	print("Load us ",Time.get_ticks_usec()-start," bytes ",OS.get_static_memory_usage()-baseline)
	var total=0
	for i in 4:
		var stream=player.slow.stream if i==3 else player.bank.get_sync_stream(i)
		var frames=Share.SLOW if i==3 else Share.FAST
		var engine=stream.instantiate_playback()
		engine.start()
		var count=0
		var previous=-128
		var loops=0
		var worst=0
		var cpu=0
		var peak=0.0
		while count<10*frames+512:
			var before=Time.get_ticks_usec()
			var block=engine.mix_audio(1.0,1024)
			var cost=Time.get_ticks_usec()-before
			cpu+=cost
			worst=maxi(worst,cost)
			if block.size()!=1024:
				errors.append("EOF "+str(i))
				break
			count+=block.size()
			if loops!=engine.get_loop_count():
				loops=engine.get_loop_count()
				var end=count-roundi(engine.get_playback_position()*Share.RATE)
				if end-previous!=frames: errors.append([i,loops,end-previous])
				previous=end
				for f in range(1,block.size()):
					peak=maxf(peak,(block[f]-block[f-1]).length())
		if loops!=10: errors.append("loop count")
		print(Share.STEMS[i]," cycles ",loops," next ",previous," us ",cpu," worst block us ",worst," seam block max derivative ",peak)
		total+=cpu
		engine.stop()
	print("Decoder wall usec ",total," allocated delta ",OS.get_static_memory_usage()-baseline," errors ",errors)
	quit(0 if errors.is_empty() else 1)
