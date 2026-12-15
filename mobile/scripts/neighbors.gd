extends RefCounted
# people[] is append-only. Sorting, filters and reversible trash change only
# the visible list. Local references never enter a QR or a shared portrait.
const ACTIONS=["Salut","Visite","Danse","Fou rire","Duo photo","Tournage","Duel"]
const CLIPS=[[0,8],[0,17],[21,5],[2,2],[22,15],[15,23],[6,4]]
const POINTS=[3,6,6,6,4,5,5]
const DETAILS=["se sont salués sur la place.","ont passé un moment à la maison.","ont improvisé un pas de danse.","ont partagé un fou rire.","ont posé ensemble au Studio.","ont joué dans un film.","ont fini un duel dans Mii Party."]
const MAX_NEWS=60

static func active(db,i):
	return i>=0 and i<db.people.size() and not db.people[i].get("trash",false)

static func pair(db,a,b):
	return a!=b and active(db,a) and active(db,b)

static func today():
	var d=Time.get_date_dict_from_system()
	return d.year*10000+d.month*100+d.day

static func index_of(db,d):
	for i in db.people.size():
		if is_same(db.people[i],d): return i
	return -1

static func neighbors(db,a):
	var result=[]
	for i in db.people.size():
		if i!=a and active(db,i): result.append(i)
	return result

static func bonus(db,a,b):
	if not pair(db,a,b): return 0
	return clampi(maxi(db.people[a].stats.get("friend_"+str(b),0),db.people[b].stats.get("friend_"+str(a),0)),0,55)

static func migrate(db):
	# A legacy shared name score cannot be split reliably. Retain its value
	# for each existing namesake, then maintain each pair independently.
	var by_key={}
	for i in db.people.size():
		var key="bond_"+str(db.people[i].name.hash())
		if not by_key.has(key): by_key[key]=[]
		by_key[key].append(i)
	for i in db.people.size():
		var stats=db.people[i].stats
		for key in stats.keys():
			if not key.begins_with("bond_"): continue
			for j in by_key.get(key,[]):
				if j!=i:
					stats["friend_"+str(j)]=clampi(maxi(stats.get("friend_"+str(j),0),stats[key]),0,55)
			stats.erase(key)
	var events=db.get("moments",[])
	db.moments=[]
	if not events is Array: return
	for item in events.slice(0,MAX_NEWS):
		if not item is Array or item.size()!=4: continue
		var vals=[]
		for n in item:
			if typeof(n) in [TYPE_INT,TYPE_FLOAT] and is_finite(n) and n==int(n): vals.append(int(n))
		if vals.size()!=4: continue
		if vals[0] not in range(ACTIONS.size()) or vals[1]==vals[2]: continue
		if mini(vals[1],vals[2])<0 or maxi(vals[1],vals[2])>=db.people.size(): continue
		if vals[3]>=20000101 and vals[3]<=99991231: db.moments.append(vals)

static func record(ui,a,b,kind):
	var db=ui.db
	if not pair(db,a,b): return false
	var day=today()
	var first=mini(a,b)
	var second=maxi(a,b)
	var stats=db.people[first].stats
	var key="day%d_%d"%[kind,second]
	# Replaying a gesture is free, but only the first encounter per activity
	# and per day increases closeness. No dependence on journal retention.
	if stats.get(key)==day: return false
	stats[key]=day
	stats["friend_"+str(second)]=mini(55,bonus(db,a,b)+POINTS[kind])
	if not db.has("moments"): db.moments=[]
	db.moments.push_front([kind,a,b,day])
	if db.moments.size()>MAX_NEWS: db.moments.resize(MAX_NEWS)
	db.scores["activity%d"%kind]=day
	ui.save()
	return true

static func rank_name(value):
	return "Inséparables" if value>=90 else ("Amis" if value>=65 else ("Rivaux" if value<35 else "Voisins"))
