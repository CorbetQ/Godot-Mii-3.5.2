extends RefCounted

const Store=preload("res://scripts/store.gd")
const Outfit=preload("res://scripts/outfit.gd")
const Track=preload("res://scripts/pose_track.gd")
const Budget=preload("res://scripts/storage_budget.gd")
const MAX_MII=30
const MAX_BYTES=262144

# Only the shareable part participates in duplicate detection. Never attach
# console identifiers, stats, the birthday, nicknames or a local mesh path.
static func card(source):
	var d=Store.valid_avatar(source)
	if not d: return {}
	d.nick=""
	d.birthday=""
	d.raw=""
	d.erase("meme_id")
	d.outfit=Outfit.parse(Outfit.portable(d.outfit))
	return d

static func encode(kind,items):
	if items.is_empty() or items.size()>(MAX_MII if kind=="mii" else 1): return ""
	var rows=[]
	for item in items:
		var record={}
		match kind:
			"mii": record=card(item)
			"look": record=Outfit.saved(item)
			"clip": record=Track.parse(item)
		if not record: return ""
		if kind!="clip": record.outfit=Outfit.portable(record.outfit)
		rows.append(record)
	var text=JSON.stringify({"version":1,"kind":kind,"items":rows})
	return text if text.to_utf8_buffer().size()<=MAX_BYTES else ""

static func decode(text):
	if text.length()>MAX_BYTES or text.to_utf8_buffer().size()>MAX_BYTES: return {}
	var parser=JSON.new()
	if parser.parse(text)!=OK: return {}
	var data=parser.data
	if not data is Dictionary or data.get("version")!=1 or not data.get("items") is Array: return {}
	var kind=data.get("kind")
	if kind not in ["mii","look","clip"]: return {}
	if data.items.is_empty() or data.items.size()>(MAX_MII if kind=="mii" else 1): return {}
	var clean=[]
	for item in data.items:
		if not item is Dictionary: return {}
		if kind!="clip":
			if not item.get("outfit") is Dictionary: return {}
			for field in Outfit.LOCAL:
				if item.outfit.has(field): return {}
		var record={}
		match kind:
			"mii": record=card(item)
			"look": record=Outfit.saved(item)
			"clip": record=Track.parse(item)
		if not record: return {}
		clean.append(record)
	return {"kind":kind,"items":clean}

static func unseen(db,data):
	var items=data.items
	if data.kind=="clip": return [] if items[0] in db.get("received_clips",[]) else items
	if data.kind=="look": return [] if items[0] in db.looks else items
	var names={}
	var known={}
	for d in items: names[d.name]=true
	for d in db.people:
		if not d.trash and d.name in names: known[JSON.stringify(card(d))]=true
	var result=[]
	for d in items:
		var key=JSON.stringify(d)
		if not known.has(key):
			known[key]=true
			result.append(d)
	return result

# Stage a new top-level database and one changed array. One atomic write
# for a whole batch. No partial import if the disk fills during the write.
static func install(ui,data,write=Store.save):
	var rows=unseen(ui.db,data)
	if not rows: return "duplicate"
	var next=ui.db.duplicate()
	match data.kind:
		"mii":
			next.people=ui.db.people.duplicate()
			for item in rows:
				var profile=item.duplicate(true)
				profile.merge({"fav":false,"group":"","trash":false,"stats":{}})
				next.people.append(profile)
			var budget=Budget.measure(next,ui.native)
			if budget.total<next.people.size() or budget.available<budget.reserve+budget.overhead or (budget.memory>0 and budget.current+Budget.PROJECTS>budget.memory):
				return "Vérifie la capacité dans Stockage"
			next.selected=ui.db.people.size()
		"look":
			if ui.db.looks.size()>=Outfit.MAX_SAVED: return "Mes tenues est plein"
			next.looks=[rows[0]]+ui.db.looks
		"clip":
			var clips=ui.db.get("received_clips",[])
			if clips.size()>=24: return "Libère une place dans Animations reçues"
			next.received_clips=[rows[0]]+clips
	if not write.call(next): return "Écriture impossible sur cet appareil"
	ui.db.merge(next,true)
	if data.kind=="mii": ui.selected=next.selected
	return "saved"
