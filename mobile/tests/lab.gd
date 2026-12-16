extends SceneTree

const Bytes=preload("res://scripts/byte_map.gd")
const Bench=preload("res://scripts/benchmark.gd")
const Options=preload("res://scripts/options.gd")
var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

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
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func press(title):
	for b in ui.page.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text==title or b.accessibility_name.begins_with(title)):
			b.pressed.emit()
			return
	check(false,"Missing "+title)

func check_bytes(snapshot):
	for layer in snapshot.data:
		for i in snapshot.data[layer].size():
			var d=snapshot.describe(layer,i)
			check(d[0] and d[1] and d[2]>=0 and d[2]<=i and i<=d[3] and d[3]<snapshot.data[layer].size(),"%s byte %d"%[layer,i])
			if d[4] in snapshot.data: check(d[5]>=0 and d[5]<snapshot.data[d[4]].size(),"link")

func encoding():
	var d=Bytes.D.fresh(1)
	d.name="Zoé🌙"
	d.nick="A\"B\\C"
	d.custom={"iris":"343434"}
	d.island_hair=2
	var info=Bytes.D.char_bytes(d)
	var char_map=Bytes.new()
	char_map.capture(d,info,0,null)
	check_bytes(char_map)
	check(Bytes.D.KEYS.size()==Bytes.LABELS.size() and char_map.describe(Bytes.CHAR,49)[5]=="hair","CharInfo schema")
	check(char_map.describe(Bytes.CHAR,23)[3]==25 and char_map.describe(Bytes.CHAR,25)[2]==22,"UTF-16 pair")
	var mp=Bytes.new()
	mp.capture(d,info,1,null)
	check_bytes(mp)
	var code=mp.data[Bytes.MP].get_string_from_ascii()
	var packed=Marshalls.base64_to_raw(code.trim_prefix("MP1:"))
	check(packed==mp.data[Bytes.ZIP] and packed[0]==120,"MP1 to zlib")
	var text=packed.decompress_dynamic(16384,FileAccess.COMPRESSION_DEFLATE)
	check(text==mp.data[Bytes.DOC] and text.get_string_from_utf8()==Bytes.Store.encode(d),"exact JSON")
	for path in ["avatar.name","avatar.nick","avatar.island_hair","avatar.custom.iris","avatar.hair"]:
		check(path in mp.lookup and mp.describe(Bytes.DOC,mp.lookup[path])[0]==path,path)
	check(mp.describe(Bytes.DOC,mp.lookup["avatar.hair"])[5]==49,"hair links back")
	# Native tests exercise the real random record and layout. Cover all
	# byte indices and layer boundaries here without an Android activity.
	var console=Bytes.new()
	console.data={Bytes.VER:info+PackedByteArray([0,0,0,0,0,0,0,0]),Bytes.WIRE:PackedByteArray(),Bytes.EXT:PackedByteArray()}
	var wire=PackedByteArray()
	wire.resize(144)
	console.data[Bytes.WIRE]=wire
	console.layout=PackedByteArray()
	console.layout.resize(192)
	console.layout.fill(49)
	console.extras=[46,50,53,60,70,74,80,79]
	console.data[Bytes.EXT]=wire.slice(0,15)
	check_bytes(console)
	for i in 96:
		var j=console.describe(Bytes.VER,i)[5]
		check(console.describe(Bytes.WIRE,j)[5]==i,"nonce/cipher mapping %d"%i)
	check(console.describe(Bytes.WIRE,127)[5]==14 and console.describe(Bytes.WIRE,128)[4]=="","extension boundary")

func inspector_ui():
	ui.go("Réglages")
	ui.prefs.open("Documentation technique")
	press("Explorer un Mii")
	var inspect=ui.prefs.inspector
	check(inspect.id==-1 and not inspect.snapshots,"empty library")
	ui.navigate_back()
	for i in 12:
		var d=ui.demo(i)
		d.merge({"stats":{},"fav":false,"trash":i==11,"group":""},true)
		ui.db.people.append(d)
	ui.selected=2
	var before=ui.db.people.duplicate(true)
	press("Explorer un Mii")
	press("Choisir un Mii")
	check(ui.route=="Choisir un Mii" and 11 not in ui.library_ids,"picker excludes trash")
	ui.show_id(0)
	check(ui.selected==2 and inspect.id==0 and inspect.at==49,"private picker")
	await shot("lab-charinfo")
	var original=inspect.info
	press("Voir dans JSON")
	check(inspect.layer==Bytes.DOC and inspect.at==inspect.snapshot(1).lookup["avatar.hair"],"follow field")
	await shot("lab-json")
	press("Voir dans CharInfo")
	check(inspect.at==49 and inspect.info==original,"stable UUID")
	press("Exporter")
	check(FileAccess.get_file_as_bytes("user://Mii-CharInfo.charinfo")==original,"export frozen bytes")
	inspect.jump.text="87"
	press("Aller")
	check(inspect.at==87,"last byte")
	inspect.jump.text="88"
	press("Aller")
	check(inspect.at==87,"invalid offset")
	press("QR Plaza")
	press("Octet 9,")
	press("Voir dans Compressé")
	check(inspect.layer==Bytes.ZIP and inspect.at==3,"Base64 link")
	ui.navigate_back()
	check(ui.prefs.section=="Documentation technique" and before==ui.db.people,"exit read only")

func decision():
	var stable=Bench.score([30,31,34,32,31],45,1)
	var uneven=Bench.score([16,16,16,16,16,16,16,16,60,60],45,1)
	check(stable.ok and not uneven.ok and uneven.fps>30 and uneven.p90==60,"stutter gate")
	check(Bench.next_probe(1,uneven)==[1,0] and Bench.next_probe(1,stable)==[2,1],"retry low")
	check(Bench.next_probe(4,stable)==[4,2] and Bench.next_probe(4,Bench.score([40],500,2))==[],"upper bound")
	var opts=Options.DEFAULTS.duplicate()
	for v in [0,-5,4,42.5,501,"5",null]:
		opts.crowd_limit=v
		check(Options.parse(opts).crowd_limit==500,"invalid limits")
	opts.erase("crowd_limit")
	check(Options.parse(opts).crowd_limit==500,"migration")

func benchmark_ui():
	ui.prefs.open("Performances")
	press("Benchmark")
	var b=ui.prefs.bench
	var old=ui.db.settings.duplicate()
	var saved=ui.db.people.duplicate(true)
	var fps=Engine.max_fps
	await shot("lab-benchmark")
	press("Lancer le benchmark")
	await process_frame
	ui.navigate_back()
	check(not b.running and Engine.max_fps==fps and ui.db.settings==old,"cancel")
	b.start()
	await shot("lab-run")
	while b.running: await process_frame
	check(b.results and b.best in b.results and b.best.fps>0 and b.best.p90>0,"real rendered frame timing")
	print("Local benchmark ",b.results)
	check(Engine.max_fps==fps and ui.db.settings==old and ui.db.people==saved,"no implicit edits")
	press("Appliquer ce profil et cette limite")
	var stored=Bytes.Store.load_db().settings
	check(stored.quality==b.best.quality and stored.crowd_limit==b.best.count,"applied profile persists")
	press("Rétablir mes réglages")
	check(ui.db.settings==old and Bytes.Store.load_db().settings==old,"undo profile")
	b.start()
	ui.go("Accueil")
	check(not b.running and not b.sim and Engine.max_fps==fps,"navigation cancels")
	ui.selected=9
	ui.db.settings.crowd_limit=5
	ui.go("Ma Plaza")
	check(ui.life.people.size()==5 and ui.life.people[0].name==ui.db.people[9].name and ui.life.roster.size()==11,"limit prioritizes selected Mii")
	check(saved==ui.db.people,"library intact")

func run():
	encoding()
	decision()
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.db.people.clear()
	await inspector_ui()
	await benchmark_ui()
	ui.go("Accueil")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Lab failures: ",failures)
	quit(int(not failures.is_empty()))
