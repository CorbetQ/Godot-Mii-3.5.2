extends AudioStreamPlayer

# Only this device owns the imported song. Never serialize it in the Plaza JSON.
const BUILTIN="res://art/default.mp3"
const TRACK="user://personal.track"
const LIMIT=32*1024*1024
var title=""
var custom=false
var enabled=false
var editor=preload("res://scripts/adaptive_score.gd").new()
var fallback_notes=[]
var monitoring=false

func _ready():
	add_child(editor)
	editor.released.connect(_background)
	volume_db=-10
	var file=FileAccess.open(TRACK,FileAccess.READ)
	if file and file.get_length()<=LIMIT+1024:
		var name=file.get_line()
		var candidate=decode(file.get_buffer(file.get_length()-file.get_position()))
		if candidate:
			install(candidate,name)
			return
	use_default()

func use_default():
	custom=false
	stop()
	stream=load(BUILTIN) if ResourceLoader.exists(BUILTIN) else null
	title="Mii Creation (Profile)" if stream else "Mélodie Plaza"
	if stream: stream.loop=true
	set_enabled(enabled)

func set_enabled(value):
	enabled=value
	if not enabled: editor.stop_all()
	_background()

func scene(route,category,opts):
	editor.level_db=volume_db+7.0
	editor.effect_db=-3.0+linear_to_db(maxf(opts.sounds_level,1)/80.0)
	editor.allow_cue=opts.sounds and opts.sounds_level>0
	if not opts.editor_music or not enabled:
		editor.stop_all()
	else:
		editor.select(editor.Grid.layer(route,category))
	_background()

func _background():
	var audible=enabled and not monitoring and not editor.active
	if not audible:
		for note in fallback_notes:
			if is_instance_valid(note): note.queue_free()
		fallback_notes.clear()
	if not stream: return
	if audible and not has_stream_playback(): play()
	stream_paused=not audible

func track_note(player):
	fallback_notes=fallback_notes.filter(is_instance_valid)
	fallback_notes.append(player)

func monitor_movie(value):
	monitoring=value
	if monitoring: editor.stop_all()
	_background()

func decode(bytes):
	if bytes.size()<32 or bytes.size()>LIMIT: return null
	var audio
	if bytes.slice(0,4).get_string_from_ascii()=="OggS":
		audio=AudioStreamOggVorbis.load_from_buffer(bytes)
	elif bytes.slice(0,3).get_string_from_ascii()=="ID3" or (bytes[0]==255 and bytes[1]&224==224):
		audio=AudioStreamMP3.load_from_buffer(bytes)
	if not audio or audio.get_length()<=0: return null
	audio.loop=true
	return audio

func install(audio,name):
	stop()
	custom=true
	title=name
	stream=audio
	set_enabled(enabled)

func import_file(path,filename):
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return "Fichier illisible"
	if file.get_length()>LIMIT: return "Musique trop volumineuse · 32 Mio maximum"
	var data=file.get_buffer(file.get_length())
	var audio=decode(data)
	if not audio: return "Choisis un MP3 ou un Ogg Vorbis valide"
	var name=filename.get_file().get_basename().replace("\n"," ").replace("\r"," ").strip_edges().left(96)
	if name.is_empty(): name="Ma musique"
	var tmp=TRACK+".tmp"
	var output=FileAccess.open(tmp,FileAccess.WRITE)
	if not output: return "Stockage indisponible"
	output.store_line(name)
	output.store_buffer(data)
	output.flush()
	var ok=output.get_error()==OK and output.get_position()==name.to_utf8_buffer().size()+1+data.size()
	output.close()
	if not ok or DirAccess.rename_absolute(tmp,TRACK)!=OK:
		DirAccess.remove_absolute(tmp)
		return "Enregistrement impossible"
	install(audio,name)
	return ""

func reset():
	if FileAccess.file_exists(TRACK) and DirAccess.remove_absolute(TRACK)!=OK: return false
	use_default()
	return true
