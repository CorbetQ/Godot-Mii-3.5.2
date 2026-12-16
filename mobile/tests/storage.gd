extends SceneTree

const Budget=preload("res://scripts/storage_budget.gd")
const Store=preload("res://scripts/store.gd")
const G=Budget.GIB
var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

class Volume:
	var free="12884901888"
	func storagefree(): return free
	func navigationtheme(_dark,_colour): pass

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func measure():
	var calc=Budget.new()
	calc.begin(ui.db)
	for person in ui.db.people: calc.add(person)
	check(calc.current==JSON.stringify(ui.db).to_utf8_buffer().size(),"exact UTF-8 bytes")
	return calc

func limits():
	ui.db.people.clear()
	var calc=measure()
	var empty=calc.project(64*G,2,0,0)
	check(empty.total==Store.LIMIT and empty.unit>0 and empty.active==0,"empty library")
	for i in 12:
		var avatar=ui.demo(i%8)
		avatar.merge({"fav":false,"trash":i<3,"group":"île 🌴","stats":{"friend_4":5}})
		ui.db.people.append(avatar)
	calc=measure()
	var normal=calc.project(8*G,2,0,0)
	check(normal.total==Store.LIMIT and normal.left==Store.LIMIT-12 and normal.trash==3,"trash takes slots")
	check(normal.active==9 and normal.reason=="library","active")
	check(calc.project(-1,2,0,0).left==-1,"unavailable")
	check(calc.project(0,2,0,0).left==0 and calc.project(G,2,0,0).left==0,"reserve")
	var boundary=2*G+normal.overhead+normal.unit*4*7
	check(calc.project(boundary,2,0,0).left==7 and calc.project(boundary-1,2,0,0).left==6,"disk rounding")
	check(calc.project(boundary,5,0,0).left==0,"larger reserve")
	check(calc.project(boundary,2,calc.current,calc.current).overhead==2*calc.current+Budget.CACHE,"existing files")
	ui.db.settings.disk=false
	calc=measure()
	check(calc.project(boundary,2,0,0).cache==0,"cache disabled")
	ui.db.settings.disk=true
	ui.db.people[11].closet=[ui.db.people[11].outfit.duplicate(true)]
	ui.db.people[10].closet=[ui.db.people[10].outfit.duplicate(true)]
	calc=measure()
	check(calc.project(8*G,2,0,0).unit>normal.unit,"clothing included")
	var unit=calc.project(8*G,2,0,0).unit
	calc.current=Store.MAX_BYTES-Budget.PROJECTS-unit*5+1
	var small=calc.project(32*G,2,0,0)
	check(small.reason=="backup" and small.left==4,"backup budget")
	calc.current=Store.MAX_BYTES
	check(calc.project(64*G,2,0,0).left==0,"backup exhausted")
	for i in Store.LIMIT-12: calc.add(ui.db.people[0])
	check(calc.project(64*G,2,0,0).reason=="full","library full")

func press(title):
	for b in ui.page.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and b.text.begins_with(title):
			b.pressed.emit()
			return
	check(false,"missing "+title)

func shot(file):
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Control",true,false):
		if not b.is_visible_in_tree() or not (b is Button or b is Label) or b.text.is_empty(): continue
		var width=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size")).x
		check(width<=b.size.x+1,[file,"clip",b.text,width,b.size.x])
		if b is Button: check(minf(b.size.x,b.size.y)>=40 and b.accessibility_name!="",[file,b.text])
	if folder: root.get_texture().get_image().save_png(folder.path_join("storage-"+file+".png"))

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false,"crowd_limit":5},true)
	limits()
	var free=Budget.free_space(null)
	print("Data volume bytes ",free)
	check(free>=0,"local volume")
	var volume=Volume.new()
	ui.native=volume
	var prefs=ui.prefs
	var store=prefs.storage
	var original=JSON.stringify(ui.db)
	var before=Budget.file_size(Store.SAVE)
	ui.go("Réglages")
	prefs.open("Benchmark")
	await shot("benchmark")
	press("Capacité de stockage")
	await shot("example")
	check(store.result.available==12*G and store.result.left==1988 and store.reserve==2,"full precision")
	press("Détail du calcul")
	await shot("method")
	ui.navigate_back()
	check(not store.details and prefs.section=="Stockage","return from calculation")
	volume.free=str(3*G)
	press("5 Gio")
	await shot("low")
	check(store.result.left==0 and store.result.reason=="device","insufficient")
	press("1 Gio")
	await shot("smaller")
	check(store.result.left==1988,"reserve selection")
	volume.free="-1"
	press("Relancer la mesure")
	await shot("unavailable")
	check(store.result.reason=="unknown","unknown volume")
	ui.navigate_back()
	check(prefs.section=="Benchmark" and not prefs.bench.running,"return to benchmark")
	prefs.open("Sauvegardes")
	await shot("backups")
	press("Stockage")
	ui.navigate_back()
	await process_frame
	check(prefs.section=="Sauvegardes","early cancellation")
	check(JSON.stringify(ui.db)==original and Budget.file_size(Store.SAVE)==before,"read only")
	volume.free=str(64*G)
	ui.db.settings.dark=true
	ui.db.settings.reading=true
	ui.db.settings.contrast=true
	press("Stockage")
	await shot("dark")
	press("Détail du calcul")
	await shot("dark-method")
	ui.native=null
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Storage failures: ",failures)
	quit(0 if not failures else 1)
