class_name AvatarData
extends RefCounted

# Indices of the 88-byte CharInfo layout used by mii_head_plus.gd.
const KEYS = ["face","skin","lines","makeup","hair","hair_color","flip","eye","iris","eye_size","eye_tall","eye_rot","eye_gap","eye_y","brow","brow_color","brow_size","brow_tall","brow_rot","brow_gap","brow_y","nose","nose_size","nose_y","mouth","lip","mouth_size","mouth_tall","mouth_y","beard_color","beard","stache","stache_size","stache_y","glasses","frame","glass_size","glass_y","mole","mole_size","mole_x","mole_y","snout"]
const MAX_VALUES=[11,9,11,11,131,99,1,79,99,8,6,7,12,18,27,99,8,6,11,12,18,17,8,18,51,99,8,6,18,99,5,5,8,18,19,99,7,20,1,8,16,30,255]
const DEFAULTS = [0,0,0,0,1,1,0,0,0,4,3,4,2,12,0,1,4,3,6,2,10,0,4,9,0,0,4,3,13,1,0,0,4,10,0,0,4,10,0,4,2,20,0]
const HAIR = ["262032","573228","9a5031","f9ba50","df6139","4b326c","f4e3cb","665049","1894b3","ed6c99","6b87ee","65c692"]
const SKIN = ["ffcfaa","f5b489","d38960","a95c42","773e32","573331","ffdfc8","dda375","bf7954","efaa91"]
const COLORS = ["ff535f","ff923a","ffc631","8bce40","39b380","159cfa","3461cf","ef70ae","895fea","795143","f6f7ff","384465"]
const EYES = ["2b2132","694633","166395","138975","7053ad","54687c"]
const LIPS = ["672e35","bd4050","f57276","893658","774234"]
const POSES = ["Debout","Coucou","Victoire","Danse"]
const MOODS = ["Sourire","Joie","Surprise","Sérieux","Clin d’œil"]
const PERSONALITIES = ["Rêveur","Énergique","Curieux","Sociable","Calme","Farceur"]

static func fresh(n=0):
	var d = {"name":["Léo","Zoé","Sacha","Maya","Noé","Lina","Tom","Aya"][n%8],"nick":"","birthday":"","mood":0,"pose":0,"shirt":0,"accessory":0,"personality":n%6,"color":[5,7,3,1,8,0,4,2][n%8],"height":64,"weight":64,"custom":{},"raw":""}
	for i in KEYS.size(): d[KEYS[i]]=DEFAULTS[i]
	d.hair=[1,2,4,5,3,7,6,9][n%8]
	d.hair_color=[1,2,0,0,3,4,5,1][n%8]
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

# Keep the original presets and extend CharInfo indices with Plaza shades.
static func tone(index,palette):
	if index<palette.size(): return Color(palette[index])
	if index<20:
		return Color.from_hsv(0.06,0.06,0.11+0.87*(index-palette.size())/(19-palette.size()))
	var i=index-20
	return Color.from_hsv((i%10)/10.0, [0.26,0.46,0.64,0.81,0.9,0.83,0.72,0.61][int(i/10)], [1.0,1.0,0.97,0.93,0.8,0.64,0.46,0.29][int(i/10)])

static func color(d,k,palette):
	if k in d.custom: return Color(d.custom[k])
	return tone(int(d[k]),palette)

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
