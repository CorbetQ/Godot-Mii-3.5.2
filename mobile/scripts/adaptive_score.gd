extends Node

# The native mixer decodes all ten short Vorbis streams in the same callback.
# Only gains change during navigation. There are no seeks or per-tab players.
const Grid=preload("res://scripts/score_grid.gd")
const FOLDER="res://art/like_you/"
const DUCK_SECONDS=0.09
const RETURN_SECONDS=0.28
signal released
var grid=Grid.new()
var score=AudioStreamPlayer.new()
var cue=AudioStreamPlayer.new()
var bank=AudioStreamSynchronized.new()
var saves={}
var active=false
var suspended=false
var waiting=false
var palette=0
var envelope=1.0
var level_db=-3.0
var effect_db=-3.0
var allow_cue=true

func _ready():
	add_child(score)
	add_child(cue)
	cue.finished.connect(_after_save)
	set_process(false)

func _load_bank():
	if score.stream: return true
	bank.stream_count=Grid.FILES.size()
	for i in Grid.FILES.size():
		var track=load(FOLDER+Grid.FILES[i]+".ogg")
		if not track: return false
		track.loop=true
		bank.set_sync_stream(i,track)
	for name in ["SAVE_F","SAVE_Ab"]:
		saves[name]=load(FOLDER+name+".ogg")
		if not saves[name]: return false
	score.stream=bank
	return true

func clock():
	if not score.has_stream_playback(): return 0
	var playback=score.get_stream_playback()
	var cycle=playback.get_loop_count()
	var pos=playback.get_playback_position()
	if cycle!=playback.get_loop_count():
		cycle=playback.get_loop_count()
		pos=playback.get_playback_position()
	return cycle*Grid.CYCLE+roundi(pos*Grid.RATE)

func select(id):
	if not id:
		palette=0
		return
	if palette==id: return
	if not active:
		if not _load_bank(): return
		grid.start(id)
		_apply_mix()
		active=true
		envelope=1.0
		score.volume_db=level_db
		score.play()
		score.stream_paused=suspended
		set_process(true)
	else:
		var frame=clock()
		if grid.advance(frame): _apply_mix()
		grid.request(id,frame)
	palette=id

func _apply_mix():
	var trim=grid.trim_db()
	for i in range(1,grid.weights.size()):
		bank.set_sync_stream_volume(i,linear_to_db(grid.weights[i])+trim if grid.weights[i]>0 else -100.0)

func confirm():
	if not palette or not allow_cue or waiting or cue.playing: return
	cue.stream=saves[Grid.save_name(clock())]
	cue.volume_db=effect_db
	waiting=true

func _after_save():
	if not palette: stop_all()

func stop_all():
	if not active: return
	palette=0
	waiting=false
	score.stop()
	cue.stop()
	active=false
	set_process(false)
	released.emit()

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
		suspended=what==NOTIFICATION_APPLICATION_PAUSED
		if active:
			score.stream_paused=suspended
			cue.stream_paused=suspended

func _process(dt):
	if suspended or not active: return
	if grid.pending or grid.angle>0:
		if grid.advance(clock()): _apply_mix()
	if not allow_cue:
		waiting=false
		if cue.playing: cue.stop()
	var down=waiting or cue.playing or not palette
	envelope=move_toward(envelope,0.0 if down else 1.0,dt/(DUCK_SECONDS if down else RETURN_SECONDS))
	score.volume_db=level_db+linear_to_db(maxf(envelope,0.00001))
	if envelope<=0:
		if waiting:
			waiting=false
			cue.play()
		elif not palette and not cue.playing:
			stop_all()
