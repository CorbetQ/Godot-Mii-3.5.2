extends RefCounted
# Integer positions are thousandths of the sequence, independent of playback FPS.
# Keep the original ten channels in their original order for 1.3.9–11 poses.
const END=1000
const MAX_KEYS=48
const SLOTS=6
const CURVES=["Douce","Linéaire","Accélération","Freinage","Palier","Sur mesure"]
const DISCRETE=[8,10,11,12]
const REST=[
	12,12,0,0,0, 0,0,0,-1,100, -1,-1,-1,0,0, 0,0,0,0,0,
	0,0,0,0,100, 0,0,100,0,0, 0,0, 0,0,0,0]
const CHANNELS=[
	["Lever G",0,160],["Lever D",0,160],["Écart G",-42,60],["Écart D",-42,60],["Pencher",-38,38],
	["Fermer G",0,100],["Fermer D",0,100],["Hauteur",-22,22],["Bouche",-1,51],["Ouverture",25,190],
	["Œil G",-1,79],["Œil D",-1,79],["Sourcils",-1,27],["Incliner",-32,32],["Tourner",-65,65],
	["Avant G",-65,90],["Avant D",-65,90],["Avant G",-60,90],["Avant D",-60,90],["Pencher",-25,25],
	["Incliner",-32,32],["Tourner",-45,45],["Angle",-40,40],["Asymétrie",-18,18],["Largeur",40,165],
	["Hauteur",-20,20],["Angle",-32,32],["Taille",55,145],["Angle",-35,35],["Hauteur",-16,16],
	["Écart",-20,20],["Saut",0,60],
	["Coude G",-125,125],["Coude D",-125,125],["Genou G",-125,125],["Genou D",-125,125]]
const MIRROR_PAIRS=[[0,1],[2,3],[5,6],[10,11],[15,16],[17,18],[32,33],[34,35]]
const FLIP=[4,14,19,21,23,26]

static func key(at,values,curve=0):
	var channels=values.duplicate()
	if channels.size()==32: channels.append_array([0,0,0,0])
	var result={"at":at,"v":channels,"curve":curve}
	if curve==5: result.ease=[15,85]
	return result

static func fresh(name="Mon animation"):
	return {"name":name,"duration":3,"loop":true,"frames":[key(0,REST)]}

static func number(n,lo,hi):
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=lo and n<=hi and n==int(n)

static func parse(raw):
	if not raw is Dictionary or not raw.get("name") is String or not raw.get("loop") is bool: return {}
	if not number(raw.get("duration"),1,12) or not raw.get("frames") is Array: return {}
	if raw.frames.is_empty() or raw.frames.size()>MAX_KEYS: return {}
	var data=fresh(raw.name.strip_edges().left(24))
	data.duration=int(raw.duration)
	data.loop=raw.loop
	data.frames=[]
	var last=-1
	for f in raw.frames:
		if not f is Dictionary or not number(f.get("at"),last+1,END) or not number(f.get("curve"),0,CURVES.size()-1): return {}
		if not f.get("v") is Array or f.v.size() not in [32,CHANNELS.size()]: return {}
		var values=[]
		for k in f.v.size():
			if not number(f.v[k],CHANNELS[k][1],CHANNELS[k][2]): return {}
			values.append(int(f.v[k]))
		last=int(f.at)
		var current=key(last,values,int(f.curve))
		if f.curve==5:
			var shape=f.get("ease",[])
			if not shape is Array or shape.size()!=2 or not number(shape[0],0,100) or not number(shape[1],0,100): return {}
			current.ease=[int(shape[0]),int(shape[1])]
		data.frames.append(current)
	return data if data.frames[0].at==0 else {}

static func restore(db):
	var collection=db.get("received_clips",[])
	db.received_clips=[]
	if collection is Array:
		for item in collection.slice(0,24):
			var clip=parse(item)
			if clip and not clip in db.received_clips: db.received_clips.append(clip)
	var saved=db.get("sequences",[])
	db.sequences=[]
	for i in SLOTS:
		var file=parse(saved[i]) if saved is Array and i<saved.size() else {}
		if i<3 and db.scores.has("pose%d_0"%i):
			if not file:
				file=fresh("Pose %d"%(i+1))
				for k in 10:
					var v=db.scores.get("pose%d_%d"%[i,k],REST[k])
					file.frames[0].v[k]=clampi(int(v),CHANNELS[k][1],CHANNELS[k][2])
			for k in 10: db.scores.erase("pose%d_%d"%[i,k])
		db.sequences.append(file)
	db.pose_work=parse(db.get("pose_work"))

static func previous(track,at):
	for i in range(track.frames.size()-1,-1,-1):
		if track.frames[i].at<=at: return i
	return 0

static func bezier(t,handles):
	return 3*t*(1-t)*((1-t)*handles[0]+t*handles[1])*0.01+t*t*t

static func sample(track,at):
	var i=previous(track,at)
	var a=track.frames[i]
	if i==track.frames.size()-1 or at<=a.at or a.curve==4: return a.v.duplicate()
	var b=track.frames[i+1]
	var t=float(at-a.at)/(b.at-a.at)
	match a.curve:
		0: t=smoothstep(0,1,t)
		2: t=t*t
		3: t=1-(1-t)*(1-t)
		5: t=bezier(t,a.ease)
	var values=a.v.duplicate()
	for k in values.size():
		if k not in DISCRETE: values[k]=lerpf(a.v[k],b.v[k],t)
	return values

static func rounded(values):
	var result=[]
	for v in values: result.append(roundi(v))
	return result

static func insert(track,at,values):
	var i=previous(track,at)
	if track.frames[i].at==at:
		track.frames[i].v=rounded(values)
		return true
	if track.frames.size()>=MAX_KEYS: return false
	var f=key(at,rounded(values),track.frames[i].curve)
	if f.curve==5: f.ease=track.frames[i].ease.duplicate()
	track.frames.insert(i+1,f)
	return true

static func mirror(values):
	var result=values.duplicate()
	for pair in MIRROR_PAIRS:
		result[pair[0]]=values[pair[1]]
		result[pair[1]]=values[pair[0]]
	for k in FLIP: result[k]=-values[k]
	return result

static func apply(a,v):
	var m=a.animate()
	m.paused=true
	for i in 2:
		var side=i*2-1
		a.arms[i].rotation=Vector3(deg_to_rad(-v[15+i]),0,deg_to_rad(v[i]*side))
		a.legs[i].rotation=Vector3(deg_to_rad(-v[17+i]),0,deg_to_rad(v[2+i]*side))
		a.flex(i,deg_to_rad(side*v[32+i]) if v.size()>32 else 0.0)
		a.flex(i+2,deg_to_rad(side*v[34+i]) if v.size()>32 else 0.0)
	a.body.position.y=v[31]*0.01
	a.chest.rotation=Vector3(deg_to_rad(v[20]),deg_to_rad(v[21]),deg_to_rad(v[19]))
	var anchor=a.body.transform*(a.chest.transform*Vector3(0,0.49,0))
	var rest=Vector3(0,a.body.scale.y*(a.chest.position.y+0.49*a.torso_length),0)
	var nod=a.chest.rotation+Vector3(deg_to_rad(v[13]),deg_to_rad(v[14]),deg_to_rad(v[4]))
	a.head.position=anchor+Basis.from_euler(nod)*(m.neck-rest)
	a.head.rotation=m.base_head+nod
	a.sync_joints()
	m.face.expression(v[5]*0.01,v[6]*0.01,v[7],deg_to_rad(v[22]),v[8],v[9]*0.01,79,v)
