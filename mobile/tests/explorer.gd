extends SceneTree

const Bytes=preload("res://scripts/byte_map.gd")
const Reader=preload("res://scripts/json_viewer.gd")
var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

# Android's JNISingleton has its own Java method map. These checks cover
# lookup, framing, rejection and cache lifetime. LegacyTest checks the codec.
class Plugin:
	var calls=0
	var available=true
	var valid=false
	func has_java_method(method): return available and method in ["inspectqr","makeqr"]
	func inspectqr(base,expanded):
		calls+=1
		if not valid: return ""
		assert(Marshalls.base64_to_raw(base).size()==88)
		var sizes=[112,96,192] if expanded.is_empty() else [144,96,192,15,8]
		var reply=""
		for n in sizes:
			var bytes=PackedByteArray()
			bytes.resize(n)
			if n==8: bytes=PackedByteArray([46,50,53,60,70,74,80,79])
			reply+=":"+Marshalls.raw_to_base64(bytes)
		return reply
	func makeqr(_text): return ""

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func shot(file):
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var text=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size"))
		check(text.x<=b.size.x+1,"clip "+b.text)
		check(minf(b.size.x,b.size.y)>=39.99,"size "+b.text)

func press(title):
	for b in ui.page.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text==title or b.accessibility_name.begins_with(title)):
			b.pressed.emit()
			return
	check(false,"Missing "+title)

func run():
	var source=Reader.new()
	var bom=PackedByteArray([239,187,191])+' { "a" : [1,2], "b": "quoted" } '.to_utf8_buffer()
	check(source.open_file(bom)=="" and source.raw==bom and source.rows[2].at==bom.find(49),"BOM + byte offsets")
	var labels=Reader.new()
	check(labels.open_file('{"x":[1,2],"x":3}'.to_utf8_buffer())=="" and labels.rows.size()==7,"duplicate key values retained")
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":true},true)
	ui.db.people.clear()
	ui.go("Réglages")
	ui.prefs.guide_term="tableur"
	check(ui.prefs.results().any(func(row): return row[1]=="Explorateur"),"search tools")
	ui.prefs.guide_term=""
	ui.prefs.open("Explorateur")
	var x=ui.prefs.inspector
	var raw='[{"id":9007199254740993,"name":"Zoé🌙","test":false,"meta":{"tags":["été",null],"a.b":-1.0e3}},{"id":2,"name":"Ada","meta":{}}]'.to_utf8_buffer()
	ui.received("inspect_json",Marshalls.raw_to_base64(raw))
	check(x.viewer and x.viewer.standalone and x.viewer.raw==raw,"external read only")
	await shot("json-file")
	press("Tableur")
	check(x.viewer.matches.size()==9,"all leaves and empty containers")
	check(x.viewer.rows[x.viewer.matches[0]].token=="9007199254740993","exact integer")
	var before=x.viewer
	for invalid in ["", "bad", "1 3", "[1,]", " ".repeat(Reader.MAX_BYTES+1)]:
		x.load_json(invalid.to_utf8_buffer())
		check(x.viewer==before,"invalid never replaces")
	press("Exporter")
	check(FileAccess.get_file_as_bytes("user://Document.json")==raw,"lossless bytes")
	ui.navigate_back()
	check(not x.viewer and ui.db.people.is_empty(),"return to empty library")
	for token in ["null","0","true",'"word"',"{}","[]"]:
		var viewer=Reader.new()
		check(viewer.open_file(token.to_utf8_buffer())=="" and viewer.rows[0].cell,token)
	var d=ui.demo(0)
	d.merge({"name":"Camille","stats":{},"fav":false,"trash":false,"group":"","glasses3d":3},true)
	d.outfit.hat=2
	ui.db.people.append(d)
	var people=ui.db.people.duplicate(true)
	ui.selected=0
	ui.prefs.open("Explorateur")
	press("JSON")
	await shot("json-code")
	press("Tableur")
	await shot("json-table")
	var viewer=x.viewer
	var search=viewer.toolbar.find_children("*","LineEdit",true,false)[0]
	search.text="hat"
	search.text_changed.emit("hat")
	check(viewer.matches and viewer.rows[viewer.matches[0]].path=="avatar.outfit.hat","nested search")
	await shot("json-filter")
	press("avatar.outfit.hat,")
	await shot("json-detail")
	press("Voir les octets")
	check(x.kind==Bytes.FILE_ID and x.at==x.snapshot(x.kind).lookup["avatar.outfit.hat"],"jump into file")
	press("QR Plaza")
	press("JSON brut")
	press("JSON")
	check(x.viewer.raw==x.snapshot(1).data[Bytes.DOC] and x.viewer.source==Bytes.DOC,"QR document")
	press("Suivant")
	press("Tableur")
	press("Code")
	check(x.viewer.cursor>0,"page kept")
	x.viewer.search("hair_color")
	check(not x.viewer.matches.is_empty(),"search keys")
	press("avatar.hair_color,")
	press("Voir les octets")
	check(x.kind==1 and x.layer==Bytes.DOC and x.at==x.snapshot(1).lookup["avatar.hair_color"],"QR offset")
	var plugin=Plugin.new()
	ui.native=plugin
	plugin.available=false
	press("Wii U/3DS")
	check(not plugin.calls and x.snapshot(2).problem,"unavailable plugin")
	plugin.available=true
	press("Réessayer")
	check(plugin.calls==1 and x.snapshot(2).problem,"empty native reply")
	plugin.valid=true
	press("Réessayer")
	check(x.snapshot(2).data[Bytes.WIRE].size()==112,"3DS inspection")
	press("Ver3")
	check(plugin.calls==2,"no re-encoding between layers")
	press("Switch 2")
	check(x.snapshot(3).data[Bytes.WIRE].size()==144 and x.snapshot(3).data[Bytes.EXT].size()==15,"Switch inspection")
	press("Wii U/3DS")
	check(plugin.calls==3 and ui.db.people==people,"stable nonce and read-only")
	ui.native=null
	ui.db.settings.dark=false
	ui.go("Réglages")
	press("JSON")
	press("Tableur")
	await shot("json-light")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Explorer failures: ",failures)
	quit(int(not failures.is_empty()))
