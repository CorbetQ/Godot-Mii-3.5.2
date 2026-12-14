extends RefCounted

# RFLCharData layout, in big-endian words. See https://wiibrew.org/wiki/Mii_data
const D=preload("res://scripts/avatar_data.gd")
const Console=preload("res://scripts/console_mii.gd")
# Word offset, shift from the least significant bit, maximum valid value.
# The mask is the smallest binary mask covering the field's legal values.
const FIELDS={
	"color":[0,1,11], "height":[22,8,127], "weight":[22,0,127],
	"face":[32,13,7], "skin":[32,10,5], "texture":[32,6,11],
	"hair":[34,9,71], "hair_color":[34,6,7], "flip":[34,5,1],
	"brow":[36,11,23], "brow_rot":[36,6,11], "brow_color":[38,13,7],
	"brow_size":[38,9,8], "brow_y":[38,4,18], "brow_gap":[38,0,12],
	"eye":[40,10,47], "eye_rot":[40,5,7], "eye_y":[40,0,18],
	"iris":[42,13,5], "eye_size":[42,9,7], "eye_gap":[42,5,12],
	"nose":[44,12,11], "nose_size":[44,8,8], "nose_y":[44,3,18],
	"mouth":[46,11,23], "lip":[46,9,2], "mouth_size":[46,5,8], "mouth_y":[46,0,18],
	"glasses":[48,12,8], "frame":[48,9,5], "glass_size":[48,5,7], "glass_y":[48,0,20],
	"stache":[50,14,3], "beard":[50,12,3], "beard_color":[50,9,7],
	"stache_size":[50,5,8], "stache_y":[50,0,16], "mole":[52,15,1],
	"mole_size":[52,11,8], "mole_y":[52,6,30], "mole_x":[52,1,16]
}
# A Wii face has one layer shared by wrinkles and makeup.
const TEXTURES=[[0,0],[0,1],[0,6],[0,9],[5,0],[2,0],[3,0],[7,0],[8,0],[0,10],[9,0],[11,0]]
# Closest available silhouettes from Plaza's meshes and feature textures.
const REPLACE={
	"face":[0,1,0,6],
	"hair":[6,71,22,5,68,17,11,56,11,13,6,54,9,6,67,5,65,35,0,1,2,4,5,6,7,9,11,13,14,15,
		17,18,19,20,21,33,25,26,27,28,29,35,46,56,58,60,35,62,63,64,35,6,5,42,11,31,15,6,9,6],
	"eye":[40,40,24,42,44,27,40,17,15,34,38,40],
	"nose":[11,1,1,11,9,11], "mouth":[0,19,6,0,23,13,18,2,2,20,14,9],
	"beard":[1,3], "stache":[1,2]
}

static func convert(source):
	var d=Console.convert(source)
	for key in REPLACE:
		var first=FIELDS[key][2]+1
		var old=d[key]
		if old<first: continue
		d[key]=REPLACE[key][old-first]
		if key=="eye":
			d.eye_rot=clampi(d.eye_rot+D.C.EYE_ZERO[d.eye]-D.C.EYE_ZERO[old],0,7)
	if not [d.lines,0] in TEXTURES: d.lines=0
	if d.lines!=0 or not [0,d.makeup] in TEXTURES: d.makeup=0
	d.eye_tall=3
	d.brow_tall=3
	d.mouth_tall=3
	d.lip=Console.nearest(source,"lip",false,[19,20,21])
	return d

static func encode(d,sex):
	var bytes=PackedByteArray()
	bytes.resize(74)
	bytes[0]=sex<<6
	var name_bytes=d.name.to_utf16_buffer()
	name_bytes.bswap16()
	for i in mini(20,name_bytes.size()): bytes[2+i]=name_bytes[i]
	# Regular, non-special ID. Never put a phone hardware identifier in a Mii.
	var stamp=(int(Time.get_unix_time_from_system()-1136073600)>>2)&0xfffffff
	for i in 4: bytes[24+i]=((stamp|0x80000000)>>(24-8*i))&255
	var origin=Crypto.new().generate_random_bytes(4)
	origin[0]&=127
	for i in 4: bytes[28+i]=origin[i]
	bytes[33]=4 # disable sharing via the Mii Parade
	for key in FIELDS:
		var f=FIELDS[key]
		var value=TEXTURES.find([d.lines,d.makeup]) if key=="texture" else d[key]
		if key in Console.SLOTS: value=Console.SLOTS[key].find(value)
		if value<0 or value>f[2]: return PackedByteArray()
		var bits=value<<f[1]
		bytes[f[0]]|=bits>>8
		bytes[f[0]+1]|=bits&255
	return bytes

static func crc(bytes):
	var sum=0
	for b in bytes:
		sum^=int(b)<<8
		for i in 8: sum=((sum<<1)^(0x1021 if sum&0x8000 else 0))&65535
	return sum

static func decode(bytes):
	if bytes.size() not in [74,76] or (bytes.size()==76 and crc(bytes)!=0): return {}
	if bytes[22]>128 or bytes[23]>128 or bytes[36]&4 or bytes[40]&3 or bytes[42]&16 or bytes[48]&1: return {}
	var name_bytes=bytes.slice(2,22)
	name_bytes.bswap16()
	for i in range(0,20,2):
		var ch=name_bytes.decode_u16(i)
		if ch==0:
			name_bytes.resize(i)
			break
		if ch<32 or (ch>=0xd800 and ch<=0xdfff): return {}
	var d=D.fresh()
	d.name=name_bytes.get_string_from_utf16().strip_edges()
	if d.name.is_empty(): return {}
	for key in FIELDS:
		var f=FIELDS[key]
		var mask=1
		while mask<f[2]: mask=(mask<<1)|1
		var value=(((bytes[f[0]]<<8)|bytes[f[0]+1])>>f[1])&mask
		if key in ["height","weight"]: value=mini(127,bytes[f[0]+int(key=="weight")])
		if value>f[2] or (key=="brow_y" and value<3): return {}
		if key=="texture":
			d.lines=TEXTURES[value][0]
			d.makeup=TEXTURES[value][1]
		else:
			d[key]=Console.SLOTS[key][value] if key in Console.SLOTS else value
	d.brow_tall=3
	return D.parse_char(Marshalls.base64_to_raw(Console.payload(d,(bytes[0]>>6)&1)))
