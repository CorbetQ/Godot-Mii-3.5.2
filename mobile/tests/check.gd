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

const Wii=preload("res://scripts/wii_mii.gd")
func check_wii(errors):
	for i in 132:
		var avatar=D.fresh()
		avatar.name="Néo旅"
		for j in D.KEYS.size():
			avatar[D.KEYS[j]]=i%(D.MAX_VALUES[j]+1)
		avatar.brow_y=maxi(avatar.brow_y,3)
		avatar.height=i%128
		avatar.weight=127-avatar.height
		var copy=avatar.duplicate(true)
		var d=Wii.convert(avatar)
		var data=Wii.encode(d,i%2)
		var result=Wii.decode(data)
		if avatar!=copy or data.size()!=74 or result.is_empty() or Console.gender(result)!=i%2:
			errors.append("Wii record "+str(i))
			continue
		for k in D.KEYS+["name","color","height","weight"]:
			if result[k]!=d[k]: errors.append("Wii mismatch "+k+" "+str(i))
		var crc=Wii.crc(data)
		data.append(crc>>8)
		data.append(crc&255)
		if Wii.decode(data).is_empty(): errors.append("Wii checksum")
		data[24]^=4
		if Wii.decode(data) or Wii.decode(data.slice(0,73)): errors.append("Wii malformed")
	var invalid=Wii.encode(Wii.convert(D.fresh()),0)
	invalid[34]=255
	if Wii.decode(invalid): errors.append("Wii invalid hair")
	var test=Wii.encode(Wii.convert(D.fresh()),1)
	if test.slice(0,8).hex_encode()!="400a004c00e9006f" or test[34]!=2 or test[35]!=64: errors.append("Wii byte order")

func check_guide(guide,errors):
	# A default model chosen in the editor is different from the demo
	# avatars. Compare with the original 88-byte records in the fork.
	for sex in 2:
		var file="res://../mods/Timimimi.Mii/Assets/Mii/Charinfo/Default%s.charinfo"%("F" if sex else "M")
		var fixture=D.parse_char(FileAccess.get_file_as_bytes(file))
		var start=guide.initial(sex)
		if Console.gender(fixture)!=sex: errors.append("default gender")
		for key in D.KEYS+["color","height","weight"]:
			if fixture[key]!=start[key]: errors.append("default "+str(sex)+" "+key)
		for target in guide.TAB_ORDER:
			guide.target=target
			for i in range(1,10):
				if guide.adjustments(start,sex,i): errors.append("unexpected changes at "+str(i))
			for i in [2,3,4]:
				if not guide.adjustments(start,1-sex,i): errors.append("missing gender change "+str(i))
	guide.target=2
	var avatar=guide.initial(1)
	avatar.hair=111
	avatar.eye=2
	avatar.eye_rot=5
	avatar.brow_y=8
	avatar.mouth=23
	avatar.lip=29
	avatar.beard=4
	avatar.mole=1
	avatar.mole_x=9
	var grid=guide.selector(avatar,2)
	if guide.page_number(grid)!=5 or guide.cell_count(grid,2)!=12: errors.append("last hair page")
	if guide.rows(avatar,1,4)[5][1]!="Relever × 1": errors.append("relative eye angle")
	if guide.rows(avatar,1,3)[3][1]!="Monter × 2": errors.append("relative brows")
	if guide.adjustments(avatar,1,6): errors.append("fixed lip color")
	if guide.selector(avatar,7)!=[4,3,2] or guide.rows(avatar,1,7)[0][0]!="Barbe": errors.append("beard only")
	if guide.rows(avatar,1,9)[3][1]!="À droite × 7": errors.append("mole horizontal")
	for i in 10:
		var state=guide.progress(avatar,1,i)
		for j in 10:
			var expected=avatar if j<=i else guide.initial(1)
			for key in guide.GROUPS[j]:
				if state[key]!=expected[key]: errors.append("step "+str(i)+" "+key)

	avatar.merge({"hair":111,"hair_color":7,"nose":15,"face":8,"eye":52,"mouth":18,"glasses":19,
		"stache":5,"beard":5,"eye_tall":5,"lines":9,"makeup":11},true)
	for dest in [guide.WII_U,guide.THREE_DS]:
		guide.target=dest
		var copy=guide.converted(avatar)
		if guide.grid(copy,1)!=[2,3,4] or guide.rows(copy,1,1)[2][1]!="Ligne 4  ·  Colonne 1": errors.append("Ver3 face")
		if guide.grid(copy,2)!=[131,3,4] or guide.page_number(guide.grid(copy,2))!=11: errors.append("Ver3 hair")
		var slot="Case 8 depuis le haut" if dest==guide.THREE_DS else "Ligne 4  ·  Colonne 2"
		if guide.tint(copy,"hair_color")[1]!=slot: errors.append("Ver3 palette")
		if guide.grid(copy,4)!=[59,3,4] or guide.rows(copy,1,4).back()[0]!="Épaisseur": errors.append("Ver3 eyes")
		var nose=guide.grid(copy,5)
		if nose!=[17,3,4] or guide.page_number(nose)!=2 or guide.cell_count(nose,5)!=6: errors.append("Ver3 nose")
		if guide.grid(copy,6)!=[2,3,4] or guide.grid(copy,7)!=[5,2,3]: errors.append("Ver3 mouth / beard")
		if guide.grid(copy,8)[1]!=3 or copy.glasses>=9: errors.append("Ver3 glasses")
	guide.target=guide.WII
	if guide.palette_grid("lip")!=[[19,20,21],3]: errors.append("Wii lip palette")
	guide.target=guide.SWITCH_2
	var nx=guide.converted(avatar)
	if guide.grid(nx,8)!=[17,5,4] or guide.grid(nx,6)!=[21,6,6]: errors.append("Switch 2 glasses / mouth")
	if guide.palette_grid("frame")[0].size()!=100 or guide.rows(nx,1,0)[1][0]!="Style": errors.append("Switch 2 palette / style")

func _initialize():
	var errors=[]
	check_console(errors)
	check_wii(errors)
	var guide=preload("res://scripts/console_link.gd").new()
	check_guide(guide,errors)
	for target in guide.TAB_ORDER:
		guide.target=target
		for n in 132:
			var avatar=D.fresh()
			for i in D.KEYS.size(): avatar[D.KEYS[i]]=n%(D.MAX_VALUES[i]+1)
			var d=guide.converted(avatar)
			for i in guide.STEPS.size():
				var g=guide.grid(d,i)
				if i>0 and (g[0]<0 or g[0]%(g[1]*g[2])>=guide.cell_count(g,i)): errors.append("missing grid %s %s"%[i,n])
				for item in guide.rows(d,1,i):
					if "Colonne 0" in item[1] or "Ligne 0" in item[1]: errors.append("missing location")
	if guide.ALL_COLORS.size()!=100 or guide.NX_HAIR.find(111)!=131: errors.append("Switch grid")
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
