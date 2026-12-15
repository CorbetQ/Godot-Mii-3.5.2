extends RefCounted
const Track=preload("res://scripts/pose_track.gd")
const PREFIX="ANIM1:"
# 3 bytes + up to 96 UTF-8 bytes + 48 * (2+32+4+2) bytes + 6 check bytes.
# Even 48 unrelated keys fit in one byte-mode QR. Sparse changes use a
# channel bitmap so a typical animation needs only a small fraction of that.
const MAX_LENGTH=2706
const ALL=0xffffffff

static func digest(data):
	var h=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(data)
	return h.finish().slice(0,6)

static func encode(project):
	var t=Track.parse(project)
	if not t: return ""
	var name=t.name.to_utf8_buffer()
	var raw=PackedByteArray([name.size(),t.duration+(128 if t.loop else 0),t.frames.size()])
	raw.append_array(name)
	var before=Track.REST
	for f in t.frames:
		var changed=0
		var mask=0
		for k in 32:
			if before[k]!=f.v[k]:
				changed+=1
				mask|=1<<k
		if changed>=28: mask=ALL
		var block=raw.size()
		raw.resize(block+(2 if mask==ALL else 6))
		var hinges=f.v.slice(32)!=before.slice(32)
		raw.encode_u16(block,f.at|(16384 if hinges else 0)|(f.curve<<10)|(32768 if mask==ALL else 0))
		if mask!=ALL: raw.encode_u32(block+2,mask)
		for k in 32:
			if mask&(1<<k): raw.append(f.v[k]-Track.CHANNELS[k][1])
		if hinges:
			for k in range(32,36): raw.append(f.v[k]+125)
		if f.curve==5: raw.append_array(PackedByteArray(f.ease))
		before=f.v
	raw.append_array(digest(raw))
	return PREFIX+Marshalls.raw_to_base64(raw)

static func decode(code):
	if not code.begins_with(PREFIX) or code.length()>MAX_LENGTH: return {}
	var text=code.trim_prefix(PREFIX)
	if text.length()<20 or text.length()%4: return {}
	for c in text:
		if c not in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+/=": return {}
	var raw=Marshalls.base64_to_raw(text)
	if raw.size()<15 or Marshalls.raw_to_base64(raw)!=text: return {}
	var size=raw.size()-6
	if digest(raw.slice(0,size))!=raw.slice(size): return {}
	var pos=3+raw[0]
	if raw[0]>96 or pos>size or raw[2]>Track.MAX_KEYS: return {}
	var name=raw.slice(3,pos)
	var project=Track.fresh(name.get_string_from_utf8())
	if project.name.length()>24 or project.name.to_utf8_buffer()!=name: return {}
	for c in project.name:
		if c.unicode_at(0)<32: return {}
	project.loop=bool(raw[1]&128)
	project.duration=raw[1]&127
	project.frames=[]
	var pose=Track.REST.duplicate()
	for i in raw[2]:
		if pos+2>size: return {}
		var header=raw.decode_u16(pos)
		pos+=2
		var bits=ALL
		if (header&32768)==0:
			if pos+4>size: return {}
			bits=raw.decode_u32(pos)
			pos+=4
		for k in 32:
			if bits&(1<<k):
				if pos>=size: return {}
				pose[k]=Track.CHANNELS[k][1]+raw[pos]
				pos+=1
		if header&16384:
			if pos+4>size: return {}
			for k in 4: pose[32+k]=raw[pos+k]-125
			pos+=4
		var f=Track.key(header&1023,pose,(header>>10)&15)
		if f.curve==5:
			if pos+2>size: return {}
			f.ease=[raw[pos],raw[pos+1]]
			pos+=2
		project.frames.append(f)
	return Track.parse(project) if pos==size else {}
