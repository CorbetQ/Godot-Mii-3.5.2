extends Node

enum {OFF, CHOICE, CONFIG, READING}
const DIR="res://art/hand/"
const STEMS=["share_drums","share_bass","share_ensemble","share_reading"]
const RATE=48000
const FAST=2880000
const SLOW=3840000
const EIGHTH=11250
const CROSS=7680
const MIXES=[Vector4.ZERO,Vector4(1,1,0,0),Vector4(1,1,1,0),Vector4(0,0,0,1)]
const MUTE=-INF
var bank=AudioStreamSynchronized.new()
var fast=AudioStreamPlayer.new()
var slow=AudioStreamPlayer.new()
var state=OFF
var gains=Vector4.ZERO
var origin=Vector4.ZERO
var since=0
var span=0
var suspended=false
var requested=false
var pending=[]
var failed=false
var level=-3.0
var first_drum_stop=0
signal unavailable

# Pure routing: no knowledge of packets, console conversion or QR payloads.
static func decide(route,tab=0,mode="",notice=-1,shown=false,scan=false):
	if shown: return READING
	if scan: return CONFIG
	match route:
		"Partage":
			if tab in [2,4] or (tab==5 and notice>=0) or mode=="result": return READING
			if tab in [0,1] or (tab==5 and mode!="edit"): return CHOICE
			return CONFIG
		"Wi-Fi local": return READING if mode in ["result","host"] else CONFIG
		"QR animation": return READING if mode in ["code","preview"] else CONFIG
		"PlazaPass": return READING if mode in ["incoming","ticket"] else CONFIG
		"Importation": return OFF if mode=="backup" else READING
		"Choisir un Mii": return CONFIG if mode in ["Partage","Wi-Fi local","QR animation","PlazaPass"] else OFF
		"Couture": return READING if mode in ["code","incoming"] else OFF
	return OFF

static func view(ui):
	var mode=""
	match ui.route:
		"Partage":
			if ui.share_tab==5 and ui.link.editing: mode="edit"
			if ui.share_tab==ui.model_share.TAB and (ui.model_share.failed or not ui.model_share.output.is_empty()): mode="result"
		"Wi-Fi local": mode=ui.modules[ui.route].state
		"QR animation": mode=ui.modules[ui.route].mode
		"PlazaPass":
			var visit=ui.modules[ui.route]
			mode="ticket" if visit.state=="active" and visit.invitation else visit.state
		"Choisir un Mii": mode=ui.picker_origin
		"Importation":
			if ui.pending.has("people"): mode="backup"
		"Couture":
			var sewing=ui.modules[ui.route]
			if sewing.code and ui.native: mode="code"
			if sewing.incoming: mode="incoming"
	return decide(ui.route,ui.share_tab,mode,ui.link.step,ui.audio_qr,ui.audio_scanning)

static func map_frame(frame:int,source:int,target:int)->int:
	return roundi(float(posmod(frame,source))*target/source)%target

static func start_frame(frame:int,source:int,target:int)->int:
	# Both players share the same device queue. Its output latency cancels.
	# Aim at the same phase at the midpoint, not at the start of the fade.
	return posmod(map_frame(frame+CROSS/2,source,target)-CROSS/2,target)

func _ready():
	add_child(fast)
	add_child(slow)
	set_process(false)

func _missing(path):
	if OS.is_debug_build(): push_warning("De main en main · flux audio absent ou invalide · "+path)
	failed=true
	stop_all()
	unavailable.emit()

func prepare():
	if requested or failed: return
	requested=true
	for stem in STEMS:
		var path=DIR+stem+".ogg"
		if not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path)!=OK:
			_missing(path)
			return
		pending.append(path)

func _exit_tree():
	# Godot keeps a reference per threaded request until it is collected.
	# Only teardown may need to finish a load interrupted by closing the app.
	for path in pending:
		ResourceLoader.load_threaded_get(path)
	pending.clear()

func _loaded():
	if fast.stream: return true
	for stem in STEMS:
		var path=DIR+stem+".ogg"
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS: return false
			ResourceLoader.THREAD_LOAD_LOADED: pass
			_:
				_missing(path)
				return false
	bank.stream_count=3
	for i in STEMS.size():
		var path=DIR+STEMS[i]+".ogg"
		var ogg=ResourceLoader.load_threaded_get(path)
		pending.erase(path)
		if not ogg is AudioStreamOggVorbis or roundi(ogg.get_length()*RATE)!=(SLOW if i==3 else FAST):
			_missing(path)
			return false
		ogg.loop=true
		if i<3: bank.set_sync_stream(i,ogg)
		else: slow.stream=ogg
	fast.stream=bank
	return true

func clock(reading:bool)->int:
	var player=slow if reading else fast
	if not player.has_stream_playback(): return 0
	var playback=player.get_stream_playback()
	var cycle=playback.get_loop_count()
	var pos=playback.get_playback_position()
	if cycle!=playback.get_loop_count():
		cycle=playback.get_loop_count()
		pos=playback.get_playback_position()
	# Vorbis reports the end of its prefetch block at the next mixer boundary.
	return maxi(0,cycle*(SLOW if reading else FAST)+roundi(pos*RATE)-128)

func request(id:int):
	if id==OFF or failed:
		stop_all()
		return
	if state==id: return
	prepare()
	if failed: return
	var old=state
	if span and not suspended: _advance(clock(old==READING))
	state=id
	if old==OFF or not fast.stream or not (fast.playing or slow.playing):
		gains=MIXES[id]
		set_process(true)
		# First start can wait for the imported streams. Rendering never waits.
		return
	origin=gains
	var reading=id==READING
	var old_slow=old==READING
	var frame=clock(old_slow)
	if old_slow!=reading or slow.playing:
		span=CROSS
		since=frame
		var target=slow if reading else fast
		if not target.playing:
			var start=start_frame(frame,SLOW if old_slow else FAST,SLOW if reading else FAST)
			_apply()
			target.play(start/float(RATE))
			target.stream_paused=suspended
			since=start
		else: since=clock(reading)
		# Accelerate the drum gate if an attack is due before the 80 ms tail.
		first_drum_stop=3840
		if reading:
			var until=EIGHTH/2-posmod(frame,EIGHTH/2)
			first_drum_stop=mini(3840,maxi(1,until-512))
			if first_drum_stop<1024:
				gains.x=0
				origin.x=0
				_apply()
	else:
		since=(floori(frame/float(EIGHTH))+1)*EIGHTH
		span=45000 if id==CONFIG else 22500

func _advance(frame:int):
	if not span or frame<since: return
	var t=clampf(float(frame-since)/span,0,1)
	var k=t*t*(3-2*t)
	gains=origin.lerp(MIXES[state],k)
	if state==READING:
		gains.x=origin.x*clampf(1.0-float(frame-since)/maxi(1,first_drum_stop),0,1)
	if t>=1:
		span=0
		gains=MIXES[state]
		if state==READING: fast.stop()
		else: slow.stop()
	_apply()

func _apply():
	fast.volume_db=level
	for i in 3:
		bank.set_sync_stream_volume(i,linear_to_db(gains[i]) if gains[i]>0 else MUTE)
	slow.volume_db=level+linear_to_db(gains.w) if gains.w>0 else -100.0

func _process(_dt):
	if not _loaded(): return
	if state==OFF:
		set_process(false)
		return
	if suspended: return
	if not fast.playing and not slow.playing:
		_apply()
		if state==READING: slow.play()
		else: fast.play()
	elif span: _advance(clock(state==READING))
	elif fast.volume_db!=level: _apply()

func pause(value):
	suspended=value
	fast.stream_paused=value
	slow.stream_paused=value

func stop_all():
	if state==OFF: return
	state=OFF
	span=0
	fast.stop()
	slow.stop()
	gains=Vector4.ZERO
	# A quick Back must still drain outstanding requests without starting music.
	set_process(not failed and not pending.is_empty())
