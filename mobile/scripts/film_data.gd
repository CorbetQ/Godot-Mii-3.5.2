extends RefCounted
# Project files reference local library slots. No rendered images or audio.
const SLOTS=3
const SHOTS=3
const GESTURES=preload("res://scripts/motion.gd").NAMES
static var FIELDS={"clip":GESTURES.size(),"reply":GESTURES.size(),"camera":3,"set_id":5}

static func valid_id(n,low,limit):
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=low and n<limit and n==int(n)

static func project(input,count):
	if not input is Dictionary or not input.get("title") is String: return {}
	if not valid_id(input.get("host"),0,count) or not valid_id(input.get("guest"),-1,count): return {}
	if input.host==input.guest or not input.get("cuts") is Array or input.cuts.size()!=SHOTS: return {}
	var cuts=[]
	for raw in input.cuts:
		if not raw is Dictionary or not raw.get("text") is String: return {}
		var shot={"text":raw.text.left(30)}
		for field in FIELDS:
			if not valid_id(raw.get(field),0,FIELDS[field]): return {}
			shot[field]=int(raw[field])
		for role in ["clip_track","reply_track"]:
			if raw.has(role):
				var data=preload("res://scripts/pose_track.gd").parse(raw[role])
				if not data: return {}
				shot[role]=data
		cuts.append(shot)
	return {"host":int(input.host),"guest":int(input.guest),"title":input.title.left(24),"cuts":cuts}

static func restore(db):
	var slots=db.get("films",[])
	db.films=[]
	for i in SLOTS:
		db.films.append(project(slots[i],db.people.size()) if slots is Array and i<slots.size() else {})
