extends SceneTree
const D=preload("res://scripts/avatar_data.gd")
const S=preload("res://scripts/store.gd")
func _initialize():
	var errors=[]
	var n=0
	for dir in ["Dummy/charinfo","Mii/Charinfo"]:
		var path=ProjectSettings.globalize_path("res://../mods/Timimimi.Mii/Assets/"+dir)
		for file in DirAccess.get_files_at(path):
			if not file.ends_with(".charinfo"): continue
			n+=1
			var raw=FileAccess.get_file_as_bytes(path.path_join(file))
			var avatar=D.parse_char(raw)
			if not avatar: errors.append(file+" rejected"); continue
			if avatar.name=="": errors.append(file+" empty name")
			var encoded=D.char_bytes(avatar)
			if encoded!=raw: errors.append(file+" differences "+str(range(88).filter(func(i): return raw[i]!=encoded[i])))
			if S.decode(S.encode(avatar)).is_empty(): errors.append(file+" invalid JSON conversion")
	for i in [0,1,86,87,89,255]:
		var bytes=PackedByteArray()
		bytes.resize(i)
		if D.parse_char(bytes): errors.append("size")
	var obj=D.fresh()
	obj.name="Élodie"
	obj.custom.iris="89aabb"
	if D.parse_char(D.char_bytes(obj)).name!=obj.name: errors.append("UTF16")
	if S.decode(S.encode(obj)).custom!=obj.custom: errors.append("custom")
	for palette in [D.HAIR,D.EYES,D.LIPS]:
		var tones={}
		for index in 100:
			tones[D.tone(index,palette).to_html(false)]=true
		if tones.size()!=100: errors.append("duplicate tone")
	for id in 6:
		obj.accessory=id
		if S.decode(S.encode(obj)).accessory!=id: errors.append("accessory lost")
	obj.accessory=6
	if S.valid_avatar(obj): errors.append("accessory out of range")
	obj.accessory=0
	obj.pose=26
	if S.valid_avatar(obj): errors.append("pose")
	if S.decode('{"version":1,"avatar":{}}'): errors.append("malformed")
	var code=S.encode(D.fresh()).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	if not S.decode(code.decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()): errors.append("QR")
	if n!=39: errors.append("wrong fixture count")
	print("CharInfo fixtures ",n," / failures ",errors)
	quit(0 if not errors else 1)
