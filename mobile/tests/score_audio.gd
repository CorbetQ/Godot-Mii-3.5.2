# Offline decoder test. Run with godot --headless --path mobile -s tests/score_audio.gd.
# Optional argument after -- is a path for the 48 kHz stereo float audition.
extends SceneTree
const Grid=preload("res://scripts/score_grid.gd")
const Score=preload("res://scripts/adaptive_score.gd")
var bad=[]

func _initialize():
	run.call_deferred()

func run():
	var score=Score.new()
	root.add_child(score)
	if AudioServer.get_mix_rate()!=Grid.RATE or not score._load_bank():
		printerr("Need a 48 kHz audio driver and the imported Vorbis bank")
		quit(2)
		return
	var piece=score.grid
	piece.start(3)
	score._apply_mix()
	var pcm
	if OS.get_cmdline_user_args():
		pcm=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
		if pcm==null:
			quit(2)
			return
	var playback=score.bank.instantiate_playback()
	playback.start()
	var requests=[[12,2],[20,1],[27,4],[32,6],[38,5],[50,7],[59,8],[66,9],[73,6],[73.04,7],[73.1,3],[87.08,1],[90,9]]
	var count=0
	var loops=0
	var previous=-1
	var frames=0
	# Capture the actual interactive bus for the first pass and the seam.
	while count<10*Grid.CYCLE+2048:
		if requests and count>=requests[0][0]*Grid.RATE:
			piece.request(requests.pop_front()[1],count)
		if piece.advance(count): score._apply_mix()
		var buffer=playback.mix_audio(1.0,512 if count<Grid.RATE*94 else 4096)
		if buffer.size()==0:
			bad.append("premature EOF")
			break
		if pcm and count<Grid.RATE*94: pcm.store_buffer(buffer.to_byte_array())
		count+=buffer.size()
		if loops!=playback.get_loop_count():
			loops=playback.get_loop_count()
			var end=count-roundi(playback.get_playback_position()*Grid.RATE)
			print("Loop ",loops," end ",end," delta ",end-previous)
			if previous!=-1 and end-previous!=Grid.CYCLE: bad.append("drift at %s"%loops)
			previous=end
			if loops==1: frames=end
	if loops!=10 or abs(frames-Grid.CYCLE)>256: bad.append("length")
	playback.stop()
	if pcm: pcm.close()
	# Also validate each stream alone. The bank reports max position and
	# minimum loop count, which could otherwise hide a shorter stream.
	for i in Grid.FILES.size():
		var track=score.bank.get_sync_stream(i)
		playback=track.instantiate_playback()
		playback.start()
		count=0
		previous=-1
		loops=0
		while loops<2 and count<3*Grid.CYCLE:
			var buf=playback.mix_audio(1.0,4096)
			if buf.is_empty(): break
			count+=buf.size()
			if loops!=playback.get_loop_count():
				loops=playback.get_loop_count()
				var end=count-roundi(playback.get_playback_position()*Grid.RATE)
				if previous!=-1 and end-previous!=Grid.CYCLE: bad.append(Grid.FILES[i])
				previous=end
		if loops!=2: bad.append("EOF "+Grid.FILES[i])
		playback.stop()
	score.queue_free()
	print("Decoder failures: ",bad)
	quit(0 if bad.is_empty() else 1)
