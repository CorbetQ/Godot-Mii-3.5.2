extends RefCounted

# These preferences travel with the library. Music files and update consent
# belong to the device and never come from a backup.
const COLORS=["e41c36","775bd4","079777","ce557e","cf6228","375680","a17c35"]
const QUALITY=["Éco","Normal","Élevé"]
const DEFAULTS={
	"console":0,"crowd_limit":500,"theme":0,"limit":1,"haptic":1,"collapse":false,"rotate":false,"adaptive":true,
	"effects":true,"disk":true,"occlusion":true,"smooth":true,"weather":0,"clock":0,
	"contrast":false,"reading":false,"dark":false,"motion":true,"music":true,"sounds":true,"quality":1,"accent":"e41c36",
	"share_music":true,"editor_music":true,"music_level":80,"sounds_level":80,"live":false,"blur":true,"photo_size":1080,"timer":false
}

static func parse(raw):
	if not raw is Dictionary: return {}
	for key in ["dark","music","sounds"]:
		if not raw.get(key) is bool: return {}
	if not raw.get("motion",true) is bool: return {}
	if not raw.get("accent") is String or not Color.html_is_valid(raw.accent): return {}
	if typeof(raw.get("quality")) not in [TYPE_INT,TYPE_FLOAT]: return {}
	if raw.quality<0 or raw.quality>2 or raw.quality!=int(raw.quality): return {}
	var out=DEFAULTS.duplicate()
	for key in out:
		if out[key] is bool and raw.get(key) is bool: out[key]=raw[key]
	for key in ["console","theme","limit","haptic","weather","clock"]:
		var value=raw.get(key)
		var maximum={"console":9,"theme":4,"weather":5,"clock":3}.get(key,2)
		if typeof(value) in [TYPE_INT,TYPE_FLOAT] and value>=0 and value<=maximum and value==int(value):
			out[key]=int(value)
	out.quality=int(raw.quality)
	var cap=raw.get("crowd_limit")
	if typeof(cap) in [TYPE_INT,TYPE_FLOAT] and cap>=5 and cap<=500 and cap==int(cap):
		out.crowd_limit=int(cap)
	if raw.accent in COLORS: out.accent=raw.accent
	for key in ["music_level","sounds_level"]:
		var level=raw.get(key)
		if typeof(level) in [TYPE_INT,TYPE_FLOAT] and level>=0 and level<=100:
			out[key]=roundi(level)
			if not out[key]: out[key.trim_suffix("_level")]=false
	if raw.get("photo_size")==2160: out.photo_size=2160
	return out
