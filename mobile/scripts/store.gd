extends RefCounted
const D=preload("res://scripts/avatar_data.gd")
const SAVE="user://plaza.json"
const RECOVERY="user://plaza.before-restore.json"
const LIMIT=2000
const MAX_BYTES=32*1024*1024

static func valid_avatar(value):
	if not value is Dictionary: return {}
	var d=D.fresh()
	for k in d:
		if k=="outfit":
			d.outfit=D.Outfit.parse(value.get(k,{}))
			if d.outfit.is_empty(): return {}
			continue
		if k in D.EXTRAS and not k in value: continue
		if not k in value: return {}
		var v=value[k]
		if d[k] is int:
			if not (v is float or v is int) or v<0 or v>255 or int(v)!=v: return {}
			d[k]=int(v)
		elif d[k] is String:
			if not v is String or v.length()>128: return {}
			d[k]=v
		elif k=="custom":
			if not v is Dictionary: return {}
			for color in v:
				if color not in ["hair_color","tips","brow_color","skin","iris","lip","frame","beard_color","color"] or not v[color] is String or not Color.html_is_valid(v[color]): return {}
				d.custom[color]=v[color]
	for k in D.EXTRAS:
		if d[k]>D.EXTRA_LIMITS.get(k,5): return {}
	for i in D.KEYS.size():
		if d[D.KEYS[i]]>D.MAX_VALUES[i]: return {}
	for pair in [["color",11],["pose",3],["mood",4],["shirt",D.Outfit.TOPS.size()-1],["accessory",5],["personality",5],["height",127],["weight",127],["face",11],["hair",131],["eye",79],["brow",27],["mouth",51],["glasses",19],["skin",9]]:
		if d[pair[0]]>pair[1]: return {}
	if d.name.strip_edges()=="" or d.name.length()>24: return {}
	if value.has("meme_id"):
		var id=value.meme_id
		if typeof(id) not in [TYPE_INT,TYPE_FLOAT] or id<1 or id>40 or int(id)!=id: return {}
		d.meme_id=int(id)
	if d.raw!="" and Marshalls.base64_to_raw(d.raw).size()!=88: return {}
	return d

static func encode(d):
	var a=valid_avatar(d)
	if not a: return ""
	a.raw=""
	for k in D.EXTRAS:
		if a[k]==D.EXTRAS[k]: a.erase(k)
	a.outfit=D.Outfit.portable(a.outfit)
	return JSON.stringify({"version":1,"avatar":a})

static func file_bytes(d):
	return encode(d).to_utf8_buffer()

static func plaza_qr(packed):
	return "MP1:"+Marshalls.raw_to_base64(packed)

static func decode(s):
	var j=JSON.parse_string(s)
	if not j is Dictionary or j.get("version")!=1: return {}
	return valid_avatar(j.get("avatar"))

static func restore(s):
	var j=JSON.parse_string(s)
	if not j is Dictionary or j.get("version")!=1 or not j.get("people") is Array or not j.get("settings") is Dictionary: return {}
	if not j.get("scores") is Dictionary or typeof(j.get("points")) not in [TYPE_INT,TYPE_FLOAT]: return {}
	if j.people.size()>LIMIT or j.points<0 or j.points>1000000000: return {}
	for key in j.scores:
		if typeof(j.scores[key]) not in [TYPE_INT,TYPE_FLOAT]: return {}
	j.settings=preload("res://scripts/options.gd").parse(j.settings)
	if not j.settings: return {}
	j.points=int(j.points)
	j.levels=load("res://scripts/memes.gd").validate(j.get("levels",[]))
	j.draft_index=clampi(int(j.draft_index),-1,j.people.size()-1) if typeof(j.get("draft_index")) in [TYPE_INT,TYPE_FLOAT] else -1
	var choice=j.get("selected",-1)
	j.selected=int(choice) if typeof(choice) in [TYPE_INT,TYPE_FLOAT] and choice>=0 and choice<j.people.size() and choice==int(choice) else -1
	j.draft=valid_avatar(j.get("draft"))
	var looks=j.get("looks",[])
	if not looks is Array or looks.size()>D.Outfit.MAX_SAVED: return {}
	j.looks=[]
	for item in looks:
		var look=D.Outfit.saved(item)
		if look.is_empty(): return {}
		j.looks.append(look)
	for i in j.people.size():
		var a=j.people[i]
		var d=valid_avatar(a)
		if d.is_empty(): return {}
		d.fav=a.get("fav")==true
		d.trash=a.get("trash")==true
		if not a.get("group","") is String: return {}
		d.group=a.get("group","").left(32)
		d.stats={}
		if a.get("stats") is Dictionary:
			for k in a.stats:
				if typeof(a.stats[k]) in [TYPE_INT,TYPE_FLOAT]: d.stats[k]=int(a.stats[k])
		var rack=[]
		if a.get("closet") is Array:
			for item in a.closet.slice(0,6):
				var suit=D.Outfit.saved(item)
				if suit: rack.append(suit)
		if rack: d.closet=rack
		j.people[i]=d
	preload("res://scripts/neighbors.gd").migrate(j)
	preload("res://scripts/pose_track.gd").restore(j)
	preload("res://scripts/film_data.gd").restore(j)
	return j

static func stage(path,text):
	var f=FileAccess.open(path,FileAccess.WRITE)
	if not f: return false
	var ok=f.store_string(text)
	f.flush()
	ok=ok and f.get_error()==OK
	f.close()
	if not ok: DirAccess.remove_absolute(path)
	return ok

static func write_file(path,text):
	var tmp=path+".tmp"
	if not stage(tmp,text): return false
	if DirAccess.rename_absolute(tmp,path)==OK: return true
	DirAccess.remove_absolute(tmp)
	return false

static func install():
	if FileAccess.file_exists(SAVE) and DirAccess.rename_absolute(SAVE,SAVE+".bak")!=OK: return false
	if DirAccess.rename_absolute(SAVE+".tmp",SAVE)==OK: return true
	# A power loss between renames is also handled by load_db().
	if FileAccess.file_exists(SAVE+".bak"): DirAccess.rename_absolute(SAVE+".bak",SAVE)
	return false

static func save(data):
	if not stage(SAVE+".tmp",JSON.stringify(data)): return false
	if install(): return true
	DirAccess.remove_absolute(SAVE+".tmp")
	return false

# Stage both files before replacing either. Even a failed attempt to undo a
# restoration on a full disk must leave the previous snapshot available.
static func replace(current,incoming):
	var before=JSON.stringify(current)
	if restore(before).is_empty(): return false
	if not stage(SAVE+".tmp",JSON.stringify(incoming)): return false
	if not write_file(RECOVERY,before) or not install():
		DirAccess.remove_absolute(SAVE+".tmp")
		return false
	return true

static func read_file(path):
	if not FileAccess.file_exists(path): return {}
	return restore(FileAccess.get_file_as_string(path))

static func load_db():
	var result=read_file(SAVE)
	if result: return result
	result=read_file(SAVE+".bak")
	if result:
		# Do not rotate a damaged primary over its last known good backup.
		write_file(SAVE,JSON.stringify(result))
	return result
