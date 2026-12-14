extends SceneTree
const D=preload("res://scripts/avatar_data.gd")
const S=preload("res://scripts/store.gd")
const Console=preload("res://scripts/console_mii.gd")
func check_console(errors):
	var source=D.fresh()
	source.name="Maëlle🐈123456"
	source.custom={"iris":"4654a8","hair_color":"000000","skin":"ffb66b"}
	source.shirt=7
	source.accessory=3
	source.brow_y=0
	source.eye_size=8
	source.stache_y=18
	var original=source.duplicate(true)
	var preview=Console.convert(source)
	if Console.console_name("A%\\B")!="AB": errors.append("console forbidden characters")
	if preview.name!="Maëlle1234" or Console.console_name("🐈")!="Mii": errors.append("console name")
	if preview.iris!=12 or preview.hair_color!=8 or preview.skin!=1: errors.append("console palette")
	if preview.brow_y!=3 or preview.eye_size!=7 or preview.stache_y!=16: errors.append("console limits")
	if preview.shirt or preview.accessory or source!=original: errors.append("console copy")
	var exported=D.parse_char(Marshalls.base64_to_raw(Console.payload(preview,1)))
	if Console.gender(exported)!=1 or exported.name!=preview.name: errors.append("console profile")
	for i in 100:
		var avatar=D.fresh()
		for key in ["iris","hair_color","brow_color","beard_color","lip","frame"]: avatar[key]=i
		avatar.skin=i%10
		avatar.glasses=i%20
		avatar.eye=i%80
		avatar.mouth=i%52
		avatar.brow=i%28
		var expanded=Console.convert(avatar,true)
		for key in ["iris","hair_color","brow_color","beard_color","lip","frame","skin","glasses"]:
			if expanded[key]!=avatar[key]: errors.append("Switch 2 "+key)
		var copy=Console.convert(avatar)
		for key in Console.SLOTS:
			if copy[key] not in Console.SLOTS[key]: errors.append("palette "+key)
		if copy.glasses>8 or copy.eye>59 or copy.mouth>35 or copy.brow>23: errors.append("console shape")
		if copy!=Console.convert(copy): errors.append("unstable conversion")

func _initialize():
	var errors=[]
	check_console(errors)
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
