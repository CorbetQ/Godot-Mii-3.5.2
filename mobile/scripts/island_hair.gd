extends RefCounted

# Compact choices are one-based in Plaza. Keep source numbers in the pack,
# including the three gaps in AllLegacy, for console conversion and mirrors.
const Island=preload("res://scripts/island.gd")
const D=preload("res://scripts/avatar_data.gd")
const Palette=preload("res://scripts/palette.gd")
const KEYS=["island_hair","legacy_hair","island_front","island_back","hair_pin","hair_part"]
const SHAVED=116
const POINTS=["","UpperCenter","UpperLeft","UpperRight","UpperLeftRight","MiddleCenter","MiddleLeft","MiddleRight","MiddleLeftRight","LowerCenter","LowerLeft","LowerRight","LowerLeftRight"]
const TITLES=["Libre","Haut","Haut G","Haut D","Haut duo","Centre","Gauche","Droite","Duo","Nuque","Bas G","Bas D","Bas duo"]
static var ids={}

static func catalog():
	if ids.is_empty():
		var pack=Island.archive("hair")
		if pack: ids=JSON.parse_string(pack.read_file("catalog.json").get_string_from_utf8())
	return ids

static func active(d):
	return d.island_hair or d.legacy_hair or d.island_front or d.island_back

static func exists(key):
	return Island.contains("hair",key+".geo")

static func original(group,value):
	var entries=catalog().get(group,[])
	if value<1 or value>entries.size(): return -1
	return int(entries[value-1])

# The complete model and the assembled hairstyle are alternatives. The
# inactive one stays in the user profile, including when saved to a file.
static func whole(d):
	return d.island_hair or d.legacy_hair

static func composed(d):
	return not whole(d) and (d.island_front or d.island_back)

static func cut_id(d):
	return d.island_hair if d.island_hair else (SHAVED+d.legacy_hair if d.legacy_hair else d.saved_cut)

static func reset(d):
	for k in KEYS: d[k]=0
	d.saved_cut=0

static func select(d,key,value):
	if key not in KEYS: return
	if key in ["island_hair","legacy_hair"]:
		if value<=0: return
		d.island_hair=value if key=="island_hair" else 0
		d.legacy_hair=value if key=="legacy_hair" else 0
		d.saved_cut=0
		return
	if key in ["hair_pin","hair_part"]:
		if not value:
			d.hair_part=0
			d.hair_pin=0
			return
		# Position changes must never substitute a different style.
		if key=="hair_pin" and not has_part(d.hair_part,value): return
	elif value<=0: return
	if whole(d): d.saved_cut=cut_id(d)
	d.island_hair=0
	d.legacy_hair=0
	if not d.island_back: d.island_back=1
	if not d.island_front: d.island_front=1
	d[key]=value
	if key=="hair_part" and not has_part(value,d.hair_pin):
		# Keep the side or the pair. Prefer the closest available height.
		var side=(d.hair_pin-1)%4 if d.hair_pin else 0
		var distance=100
		for point in [1+side,5+side,9+side]:
			if has_part(value,point) and absi(point-d.hair_pin)<distance:
				distance=absi(point-d.hair_pin)
				d.hair_pin=point

static func covered(d):
	return d.accessory>=4 if not d.outfit.hat else d.outfit.hat in [1,2,3,4,5,6,11]

static func hidden_tie(d):
	if not composed(d) or not d.hair_pin or not d.hair_part or not covered(d): return false
	return not exists("MiiHairPartsHat%03d_%s"%[original("Parts",d.hair_part),POINTS[d.hair_pin]])

static func has_part(style,point):
	return style and point and exists("MiiHairParts%03d_%s"%[original("Parts",style),POINTS[point]])

static func has_pin(back,point):
	return exists("MiiHairBack%03d_%s"%[original("Back",back),POINTS[point]])

static func piece(root,d,group,value,offset,low,hat):
	var number=original(group,value)
	if number<0: return false
	var base="MiiHair"+group+"%03d"%number
	var key=base
	var hat_key="MiiHair"+group+"Hat%03d"%number
	var point=d.hair_pin
	if group in ["Parts","Back"] and point and has_part(d.hair_part,point):
		var suffix="_"+POINTS[point]
		# Pieces use absolute head-space bind coordinates. A dedicated
		# tied back mesh is optional, never replace the selected back.
		if not hat:
			if exists(key+suffix): key+=suffix
		elif exists(hat_key+suffix):
			key=hat_key+suffix
		elif group=="Parts":
			# High ties are hidden inside a hat. Keep the saved selection.
			return true
		elif exists(hat_key):
			key=hat_key
	elif group=="Parts":
		return false
	elif hat and exists(hat_key):
		key=hat_key
	var maps=key if Island.contains("hair",key+".png") else base
	var mirror=d.flip==1
	if mirror and exists(key+"_Flip"):
		key+="_Flip"
		mirror=false
	var geo=Island.mesh(key,"hair")
	if not geo: return false
	var obj=MeshInstance3D.new()
	root.add_child(obj)
	obj.name=key
	obj.mesh=geo
	obj.position.y=offset
	obj.scale.x=-1.0 if mirror else 1.0
	var dye=D.color(d,"hair_color",D.HAIR)
	var mat=Palette.paint(dye,Palette.Finish.HAIR,false,true,hat and not key.contains("Hat"))
	var tex=Island.texture(maps,low,"hair")
	if tex:
		mat.set_shader_parameter("island_locks",true)
		mat.set_shader_parameter("lock_map",tex)
	var normal=Island.texture(maps+"_Nrm",low,"hair")
	if normal:
		mat.set_shader_parameter("bump_locks",true)
		mat.set_shader_parameter("lock_normal",normal)
	if d.hair_tone:
		mat.set_shader_parameter("blend_style",int(d.hair_tone))
		mat.set_shader_parameter("accent",D.color(d,"tips",D.HAIR))
		mat.set_shader_parameter("fringe_piece",group=="Front")
	obj.material_override=mat
	if exists(key+"_Deco"):
		var ribbon=Palette.paint(D.color(d,"color",D.COLORS),Palette.Finish.COTTON)
		Island.part(obj,key+"_Deco",ribbon,"hair")
	return true

static func build(root,d,offset,low,tucked):
	# MiiHairNothing contains accessory locators only. Keep the scalp closed.
	if d.island_hair==SHAVED: return true
	if d.island_hair: return piece(root,d,"All",d.island_hair,offset,low,tucked)
	if d.legacy_hair: return piece(root,d,"AllLegacy",d.legacy_hair,offset,low,tucked)
	if not (d.island_front or d.island_back): return false
	var ok=piece(root,d,"Back",maxi(1,d.island_back),offset,low,tucked)
	if not ok: return false
	if d.hair_pin and d.hair_part: piece(root,d,"Parts",d.hair_part,offset,low,tucked)
	return piece(root,d,"Front",maxi(1,d.island_front),offset,low,tucked)
