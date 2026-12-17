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

# Android plugin functions are dispatched dynamically. has_method alone can
# miss a registered JNI function even though the singleton can call it.
static func bridge(native,method):
	return native and (native.has_method(method) or (Engine.has_singleton("Plaza") and native==Engine.get_singleton("Plaza")))

static func free_space(native):
	if bridge(native,"storagefree"):
		# The Android bridge transports a decimal string to preserve 64 bits.
		var raw=str(native.storagefree()).strip_edges()
		return raw.to_int() if raw.is_valid_int() else -1
	var dir=DirAccess.open("user://")
	return dir.get_space_left() if dir else -1

# A margin is a device preference. A restored library must not dictate the
# free space or capacity of the phone that is importing it.
const MARGIN="user://plaza.reserve"
static func margin():
	if FileAccess.file_exists(MARGIN):
		var value=FileAccess.get_file_as_string(MARGIN).to_int()
		if value in RESERVES: return value
	return 2

# The JSON, its parsed dictionaries, the outgoing library and a recovery
# snapshot can coexist during a restore. Budget one byte of JSON per 64
# physical bytes, including headroom for the renderer and other apps.
static func memory_budget(native):
	if bridge(native,"backupbudget"):
		var raw=str(native.backupbudget()).strip_edges()
		if raw.is_valid_int() and raw.to_int()>0: return raw.to_int()
	var info=OS.get_memory_info()
	var physical=int(info.get("physical",0))
	if physical<=0: physical=int(info.get("available",0))
	return maxi(0,physical/64)

func project(available,reserve_gib,primary_bytes,backup_bytes,memory_bytes):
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
	# At peak: primary, .bak, staged replacement and staged recovery.
	var occupied=mini(current,primary_bytes)+mini(current,backup_bytes)
	var overhead=4*(current+PROJECTS)-occupied+cache
	var disk=maxi(0,available-reserve-overhead)/(4*unit)
	# Disk and RAM are independent readings. Never report a disk error
	# or a full gauge solely because the OS withheld its RAM statistics.
	var memory=maxi(0,memory_bytes-PROJECTS-current)/unit if memory_bytes>0 else disk
	var reason=("memory" if memory<disk else "device") if memory_bytes>0 else "disk_only"
	var raw=count+mini(disk,memory)
	# Round the TOTAL down, not the number of free slots. A lower reading
	# never deletes or truncates existing profiles, including the trash.
	var total=(raw/100)*100
	var left=maxi(0,total-count)
	if available<0:
		reason="unknown"
		left=-1
		total=-1
	return {"count":count,"trash":trash,"active":count-trash,"unit":unit,
		"available":available,"reserve":reserve,"left":left,"reason":reason,
		"total":total,"current":current,"cache":cache,"memory":memory_bytes,
		"overhead":overhead,"raw":raw if left>=0 else -1}

func result(native,reserve_gib):
	return project(free_space(native),reserve_gib,file_size(Store.SAVE),file_size(Store.SAVE+".bak"),memory_budget(native))

static func measure(data,native):
	var calc=load("res://scripts/storage_budget.gd").new()
	calc.begin(data)
	for person in data.people: calc.add(person)
	return calc.result(native,margin())
