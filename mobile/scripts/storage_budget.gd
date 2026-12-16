extends RefCounted

# A dry run of Store.save. Serialize the non-roster fields once and measure
# each complete record separately so a large library can yield between frames.
const Store=preload("res://scripts/store.gd")
const MIB=1024*1024
const GIB=1024*MIB
const PROJECTS=4*MIB
# 128 local PNGs, up to 528 x 528 RGBA, including encoding overhead.
const CACHE=160*MIB
const RESERVES=[1,2,5,10]
var sizes=[]
var current=0
var trash=0
var cache=0
var template_bytes=0

static func bytes(value):
	return JSON.stringify(value).to_utf8_buffer().size()

func begin(db):
	sizes.clear()
	trash=0
	var rest=db.duplicate()
	rest.people=[]
	current=bytes(rest)
	cache=CACHE if db.settings.disk else 0
	template_bytes=0
	for i in 8:
		var avatar=Store.D.fresh(i)
		avatar.merge({"fav":false,"group":"","trash":false,"stats":{}})
		template_bytes=maxi(template_bytes,bytes(avatar))

func add(person):
	var length=bytes(person)
	current+=length+int(not sizes.is_empty())
	sizes.append(length)
	trash+=int(person.get("trash",false))

static func file_size(path):
	if not FileAccess.file_exists(path): return 0
	var file=FileAccess.open(path,FileAccess.READ)
	if not file: return 0
	var length=file.get_length()
	file.close()
	return length

static func free_space(native):
	if native and native.has_method("storagefree"):
		# The Android bridge transports a decimal string to preserve 64 bits.
		var raw=native.storagefree()
		return raw.to_int() if raw.is_valid_int() else -1
	var dir=DirAccess.open("user://")
	return dir.get_space_left() if dir else -1

func project(available,reserve_gib,primary_bytes,backup_bytes):
	var ordered=sizes.duplicate()
	ordered.sort()
	var count=ordered.size()
	var typical=template_bytes
	if count:
		var average=ceili(float(ordered.reduce(func(a,b):return a+b,0))/count)
		typical=maxi(typical,maxi(average,ordered[ceili(0.90*count)-1]))
	# Round up by 25% and allow a JSON separator for every addition.
	var unit=ceili(typical*1.25)+1
	var reserve=reserve_gib*GIB
	var slots=maxi(0,Store.LIMIT-count)
	# Keep a portable backup, leaving room for new films, outfits and links.
	var portable=maxi(0,Store.MAX_BYTES-PROJECTS-current)/unit
	# At the peak of Store.replace there can be a primary, .bak, staged
	# replacement and staged recovery. The existing recovery is never credited.
	var occupied=mini(current,primary_bytes)+mini(current,backup_bytes)
	var overhead=4*current-occupied+cache
	var disk=maxi(0,available-reserve-overhead)/(4*unit)
	var left=mini(slots,mini(portable,disk))
	var reason="library"
	if available<0:
		reason="unknown"
		left=-1
	elif slots==0: reason="full"
	elif portable<=disk and portable<slots: reason="backup"
	elif disk<slots: reason="device"
	return {"count":count,"trash":trash,"active":count-trash,"unit":unit,
		"available":available,"reserve":reserve,"left":left,"reason":reason,
		"total":count+left if left>=0 else -1,"current":current,"cache":cache,
		"overhead":overhead,"slots":slots,"portable":portable,"disk":disk if available>=0 else -1}
