extends SceneTree
# Exercise the UI and the exact binary hand-off used by the Android plugin.
var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")
class Bridge:
	var files=[]
	func navigationtheme(_dark,_color): pass
	func deliver(filename,mime,payload,operation):
		files.append([filename,mime,Marshalls.base64_to_raw(payload),operation])

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func tap(label):
	for node in ui.page.find_children("*","Button",true,false):
		if node.accessibility_name!=label and node.text!=label: continue
		var point=node.get_global_rect().get_center()
		var motion=InputEventMouseMotion.new()
		motion.position=point
		Input.parse_input_event(motion)
		await process_frame
		for down in [true,false]:
			var click=InputEventMouseButton.new()
			click.button_index=MOUSE_BUTTON_LEFT
			click.position=point
			click.pressed=down
			Input.parse_input_event(click)
			await process_frame
		await process_frame
		return
	check(false,"Missing action "+label)

func wait_export():
	for n in 180:
		if not ui.link.generating: return
		await process_frame
	check(false,"export timeout")

func check_file(entry,title,operation):
	var bytes=entry[2]
	check(entry[0]==title and entry[1]=="application/pdf" and entry[3]==operation,"Android PDF delivery")
	check(bytes.slice(0,8).get_string_from_ascii()=="%PDF-1.4","PDF version")
	check(bytes.slice(0,260).get_string_from_ascii().contains("/Count 6 "),"six pages")
	var tail=bytes.slice(-55).get_string_from_ascii()
	check(tail.ends_with("%%EOF\n") and tail.contains("startxref"),"PDF trailer")
	var start=tail.get_slice("startxref\n",1).to_int()
	check(bytes.slice(start,start+4).get_string_from_ascii()=="xref","PDF offsets")
	if folder:
		var file=FileAccess.open(folder.path_join(title),FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()

func shot(label):
	if not folder: return
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label+".png"))

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.native=Bridge.new()
	var f=ui.link.initial(1)
	f.merge({"trash":false,"name":"Éloïse","hair":101,"hair_color":3,"flip":1,"brow_color":3,"brow_gap":3,"iris":12,
		"eye_size":5,"eye_y":11,"eye_rot":4,"mouth":1,"lip":26,"nose":2,"nose_size":3,"color":7,"weight":47,"height":84,
		"glasses":9,"frame":24,"mole":1,"mole_x":7,"mole_y":15,"mole_size":3},true)
	var m=ui.link.initial(0)
	m.merge({"trash":false,"name":"Yanis","hair":76,"hair_color":5,"eye":23,"brow":1,"brow_y":8,"brow_rot":7,"nose":7,
		"mouth":1,"mouth_y":14,"mouth_size":5,"color":5,"face":4,"skin":1,"weight":76,"beard":3,"stache":3,
		"stache_y":8,"beard_color":5,"glasses":1,"frame":8},true)
	ui.db.people=[m,f]
	ui.selected=0
	var before=ui.db.people.duplicate(true)
	ui.go("Partage")
	ui.link.open(ui)
	await process_frame
	# Leaving mid-render must not send a stale document to the picker.
	ui.link.export_pdf(ui,"save")
	ui.link.export_pdf(ui,"share")
	ui.link.select(ui,2)
	await wait_export()
	check(ui.native.files.is_empty(),"cancel on page change")
	await tap("Wii")
	await tap("Exporter en PDF")
	await wait_export()
	check(ui.native.files.size()==1,"save once")
	if ui.native.files: check_file(ui.native.files[0],"Fiche-Mii-Wii-M.pdf","save")
	await tap("Switch")
	await tap("›")
	await tap("Féminin")
	check(ui.current().name=="Éloïse" and ui.console_gender==1,"selected profile and gender")
	await shot("guide-export")
	await tap("Ouvrir la fiche")
	await shot("guide-start")
	for n in 4: await tap("Suivant")
	check(ui.link.step==4,"eye step")
	await shot("guide-eye")
	await tap("Partager le PDF")
	await wait_export()
	check(ui.native.files.size()==2,"share once")
	if ui.native.files.size()==2: check_file(ui.native.files[1],"Fiche-Mii-Switch-F.pdf","share")
	check(ui.db.people==before and ui.link.step==4,"export preserves library and place in guide")
	await tap("Consoles")
	for dest in [["Wii U","Wii-U"],["3DS","3DS"],["Switch 2","Switch-2"]]:
		await tap(dest[0])
		await shot("export-"+dest[1])
		await tap("Exporter en PDF")
		await wait_export()
		check_file(ui.native.files.back(),"Fiche-Mii-"+dest[1]+"-F.pdf","save")
		check(ui.console_gender==1,"keep chosen gender "+dest[0])
	check(ui.native.files.size()==5 and ui.db.people==before,"all consoles")
	ui.native=null
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.3).timeout
	print("Guide failures: ",failures)
	quit(0 if not failures else 1)
