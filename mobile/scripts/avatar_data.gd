class_name AvatarData
extends RefCounted

# Indices of the 88-byte CharInfo layout used by mii_head_plus.gd.
const KEYS = ["face","skin","lines","makeup","hair","hair_color","flip","eye","iris","eye_size","eye_tall","eye_rot","eye_gap","eye_y","brow","brow_color","brow_size","brow_tall","brow_rot","brow_gap","brow_y","nose","nose_size","nose_y","mouth","lip","mouth_size","mouth_tall","mouth_y","beard_color","beard","stache","stache_size","stache_y","glasses","frame","glass_size","glass_y","mole","mole_size","mole_x","mole_y","snout"]
const MAX_VALUES=[11,9,11,11,131,99,1,79,99,8,6,7,12,18,27,99,8,6,11,12,18,17,8,18,51,99,8,6,18,99,5,5,8,18,19,99,7,20,1,8,16,30,255]
const DEFAULTS = [0,0,0,0,1,1,0,0,0,4,3,4,2,12,0,1,4,3,6,2,10,0,4,9,0,0,4,3,13,1,0,0,4,10,0,0,4,10,0,4,2,20,0]
const Outfit=preload("res://scripts/outfit.gd")
const C=preload("res://scripts/calibration.gd")
const HAIR=C.COMMON
const SKIN=C.SKIN
const COLORS=C.FAVORITE
const EYES=C.COMMON
const LIPS=C.COMMON
# Optional Plaza controls. The 88-byte console schema stays unchanged.
const EXTRAS={"hide_lipstick":0,"saved_cut":0,"island_hair":0,"legacy_hair":0,"island_front":0,"island_back":0,"hair_pin":0,"hair_part":0,
	"fringe":0,"back_hair":0,"hair_tone":0,"tips":35,"ears":0,"island_beard":0,"glasses3d":0,"glass_tint":0,
	"island_face":0,"island_nose":0,"island_eye":0,"island_brow":0,"island_mouth":0,"island_stache":0,
	"wrinkle_up":0,"wrinkle_low":0,"stubble3d":0,"blush3d":0,"lash":0,"lid":0,"sparkle":0,"hide_eyeshadow":0,"eyeshadow":100}
const EXTRA_LIMITS={"hide_lipstick":1,"saved_cut":245,"island_hair":116,"legacy_hair":129,"island_front":83,"island_back":58,"hair_pin":12,"hair_part":25,
	"tips":99,"island_beard":13,"glasses3d":19,"glass_tint":3,
	"island_face":16,"island_nose":31,"island_eye":80,"island_brow":42,"island_mouth":63,"island_stache":15,
	"wrinkle_up":8,"wrinkle_low":14,"stubble3d":14,"blush3d":10,"lash":6,"lid":4,"sparkle":9,"hide_eyeshadow":1,"eyeshadow":100}
const POSES = ["Debout","Coucou","Victoire","Danse"]
const MOODS = ["Sourire","Joie","Surprise","Sérieux","Clin d’œil"]
const PERSONALITIES = ["Rêveur","Énergique","Curieux","Sociable","Calme","Farceur"]

static func fresh(n=0):
	var d = {"name":["Léo","Zoé","Sacha","Maya","Noé","Lina","Tom","Aya"][n%8],"nick":"","birthday":"","mood":0,"pose":0,"shirt":0,"accessory":0,"personality":n%6,"color":[5,7,3,1,8,0,4,2][n%8],"height":64,"weight":64,"custom":{},"raw":""}
	d.outfit=Outfit.DEFAULT.duplicate()
	d.merge(EXTRAS)
	for i in KEYS.size(): d[KEYS[i]]=DEFAULTS[i]
	d.iris=8
	d.lip=1
	d.hair=[1,2,4,5,3,7,6,9][n%8]
	d.hair_color=[1,3,8,0,7,6,5,1][n%8]
	d.skin=[0,6,2,3,0,1,6,2][n%8]
	d.glasses=1 if n==2 else 0
	d.eye=[0,0,0,2,1,5,0,0][n%8]
	d.pose=[0,0,0,0,0,1,0,0][n%8]
	d.mood=1 if n in [1,4] else 0
	d.brow_size=3
	d.brow_y=10
	d.brow_tall=1
	d.eye_size=3
	d.mouth_size=3
	return d

static func tone(index,palette,key=""):
	if index==100 and key=="eyeshadow": return Color("593024")
	if index==8 and key in ["hair_color","brow_color","beard_color"]: return Color("1e1a18")
	return Color(palette[index])

static func color(d,k,palette):
	if k in d.custom: return Color(d.custom[k])
	return tone(int(d[k]),palette,k)

# 100 keeps the authored tones of mixed makeup textures. Transparency
# only affects the sampled paint, never the saved palette entry.
static func original_paint(d):
	return d.eyeshadow==100 and not d.custom.has("eyeshadow")

static func eye_paint(d):
	var paint=color(d,"eyeshadow",EYES)
	paint.a=0.0 if d.hide_eyeshadow else 1.0
	return paint

static func upper_lip(d):
	if d.custom.has("lip"): return Color(d.custom.lip).darkened(0.35)
	return Color(C.UPPER[int(d.lip)])

static func parse_char(b):
	if b.size()!=88 or b[39]>11 or b[41]>127 or b[42]>127: return {}
	for i in KEYS.size():
		if b[i+45]>MAX_VALUES[i]: return {}
	var d=fresh()
	d.raw=Marshalls.raw_to_base64(b)
	d.name=b.slice(16,38).get_string_from_utf16().strip_edges().left(10)
	if d.name.is_empty(): d.name="Invité"
	d.height=b[41]
	d.weight=b[42]
	d.color=b[39]
	d.pose=0
	for i in KEYS.size(): d[KEYS[i]]=b[i+45]
	return d

static func char_bytes(d):
	var b=Marshalls.base64_to_raw(d.raw) if d.raw!="" else PackedByteArray()
	if b.size()!=88:
		b=Crypto.new().generate_random_bytes(16)
		b[6]=(b[6]&15)|64
		b[8]=(b[8]&63)|128
		b.resize(88)
	var name_bytes=d.name.to_utf16_buffer()
	name_bytes.resize(20)
	if name_bytes.decode_u16(18) in range(0xd800,0xdc00): name_bytes.encode_u16(18,0)
	name_bytes.resize(22)
	for i in 22: b[16+i]=name_bytes[i]
	b[39]=d.color
	b[41]=d.height
	b[42]=d.weight
	for i in KEYS.size(): b[45+i]=d[KEYS[i]]
	return b
