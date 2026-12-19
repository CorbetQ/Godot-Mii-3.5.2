extends AudioStreamPlayer

const SOUNDS=["adjust","channel","back","cancel","guide","qr","failure","success"]
var clips={}
var allowed=true
var muted=false
var queued=""
var last_ms=-1000
var last=""
var count=0

func _ready():
	if AudioServer.get_bus_index("SFX")<0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1,"SFX")
	bus="SFX"
	for id in SOUNDS:
		var file="res://art/hand/"+id+".wav"
		if ResourceLoader.exists(file): clips[id]=load(file)
		elif OS.is_debug_build(): push_warning("Effet absent · "+file)

func configure(opts):
	allowed=opts.sounds and opts.sounds_level>0
	volume_db=linear_to_db(maxi(1,opts.sounds_level)/100.0)
	if not allowed: silence()

func silence():
	queued=""
	stop()

func event(id):
	if not allowed or muted or not clips.has(id): return
	# A synchronous result replaces its originating click in this input cycle.
	if queued=="" or SOUNDS.find(id)>SOUNDS.find(queued):
		if queued=="": _flush.call_deferred()
		queued=id

func _flush():
	var id=queued
	queued=""
	if id=="" or not allowed or muted: return
	var now=Time.get_ticks_msec()
	if (last==id and now-last_ms<100) or (id in ["channel","adjust","back"] and (now-last_ms<58 or (playing and last in ["success","failure"]))): return
	stream=clips[id]
	play()
	count+=1
	last_ms=now
	last=id
