extends RefCounted

const D=preload("res://scripts/avatar_data.gd")
# Indices in Plaza's common palette, in Ver3 slot order.
const HAIR=[8,1,2,3,4,5,6,7]
const SLOTS={
	"skin":[0,1,2,3,4,5], "hair_color":HAIR, "brow_color":HAIR, "beard_color":HAIR,
	"iris":[8,9,10,11,12,13], "lip":[19,20,21,22,23], "frame":[8,14,15,16,17,18],
	"color":[0,1,2,3,4,5,6,7,8,9,10,11]
}
# Fallbacks for designs beyond the console ranges. Matched against the
# silhouettes and color channels of the corresponding portrait textures.
const SHAPES={
	"eye":[48,3,7,7,13,27,37,7,48,24,7,45,7,7,47,9,44,42,26,34],
	"brow":[1,23,23,4],
	"mouth":[13,34,34,10,24,13,10,34,0,34,6,13,20,34,17,11],
	"glasses":[1,2,2,4,7,7,6,7,8,7,7]
}

static func nearest(d,key,switch2,allowed=[]):
	var palette=D.SKIN if key=="skin" else (D.COLORS if key=="color" else D.HAIR)
	var slots=range(palette.size()) if switch2 else SLOTS[key]
	if not allowed.is_empty(): slots=allowed
	if not d.custom.has(key) and d[key] in slots: return d[key]
	var target=D.color(d,key,palette)
	var best=INF
	var index=0
	for i in slots:
		var color=D.tone(i,palette,key)
		var delta=Vector3(target.r-color.r,target.g-color.g,target.b-color.b)
		var score=delta.dot(delta*Vector3(0.30,0.59,0.11))
		# Avoid giving dark neutral hair a vivid hue in the small Wii palette.
		if key in ["hair_color","brow_color","beard_color"] and target.s<0.17:
			score+=0.12*color.s*color.s
		if score<best:
			index=i
			best=score
	return index

static func console_name(text):
	# A Ver3 name has ten 16-bit cells. Skip control codes and non-BMP glyphs.
	var result=""
	for ch in text.strip_edges():
		var n=ch.unicode_at(0)
		# FFL name validation also excludes percent signs and backslashes.
		if n>=32 and n<=0xffff and n not in [37,92,127]: result+=ch
		if result.length()==10: break
	result=result.strip_edges()
	return result if not result.is_empty() else "Mii"

static func convert(source,switch2=false):
	var d=source.duplicate(true)
	d.name=console_name(source.name)
	if d.glasses3d: d.glasses=d.glasses3d
	if d.island_hair==preload("res://scripts/island_hair.gd").SHAVED: d.hair=30
	elif d.legacy_hair:
		var original=preload("res://scripts/island_hair.gd").original("AllLegacy",d.legacy_hair)
		if original>=0: d.hair=original
	for key in ["face","nose","eye","mouth","stache","brow"]:
		var id=d["island_"+key]
		if not id: continue
		var limit=D.MAX_VALUES[D.KEYS.find(key)]
		if key=="mouth" and id>55: id=1+[0,1,4,5,7,11,27,29][id-56]
		if key=="stache": d.stache=mini(id,5)
		elif id<=limit+1: d[key]=id-1
	if d.stubble3d: d.beard=4
	for key in SLOTS: d[key]=nearest(source,key,switch2)
	for key in SHAPES:
		if switch2 and key=="glasses": continue
		var first=D.MAX_VALUES[D.KEYS.find(key)]+1-SHAPES[key].size()
		if d[key]<first: continue
		var old=d[key]
		d[key]=SHAPES[key][old-first]
		# Keep the visual angle when a replacement has a different neutral tilt.
		if key=="eye" or key=="brow":
			var zero=D.C.EYE_ZERO if key=="eye" else D.C.BROW_ZERO
			var rot=key+"_rot"
			d[rot]=clampi(d[rot]+zero[d[key]]-zero[old],0,7 if key=="eye" else 11)
	d.eye_size=mini(7,d.eye_size)
	d.brow_y=maxi(3,d.brow_y)
	d.stache_y=mini(16,d.stache_y)
	if d.island_beard: d.beard=[1,2,3,3,3,3,3,3,1,2,1,2,3][d.island_beard-1]
	d.merge(D.EXTRAS,true)
	d.custom={}
	d.raw=""
	d.erase("meme_id")
	d.outfit=D.Outfit.DEFAULT.duplicate()
	for k in ["mood","pose","shirt","accessory","snout"]: d[k]=0
	return d

static func gender(source):
	if source.raw=="": return 0
	var raw=Marshalls.base64_to_raw(source.raw)
	return 1 if raw.size()==88 and raw[40]==1 else 0

static func payload(converted,sex):
	var bytes=D.char_bytes(converted)
	bytes[40]=sex
	return Marshalls.raw_to_base64(bytes)
