extends SceneTree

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

func shot(file):
	await process_frame
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func tap(name):
	for b in ui.page.find_children("*","Button",true,false):
		if not b.disabled and (b.text==name or b.accessibility_name.begins_with(name)):
			b.pressed.emit()
			return
	check(false,"Missing button "+name)

func layout():
	for l in ui.page.find_children("*","Label",true,false):
		if l.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			check(l.get_visible_line_count()>=l.get_line_count(),"clipped paragraph "+l.text)
			check(l.position.y+l.size.y<=l.get_parent().size.y+1,"overflow "+l.text)
		else:
			var width=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
			check(width<=l.size.x+1,"clipped title "+l.text)
	for b in ui.page.find_children("*","Button",true,false):
		check(minf(b.size.x,b.size.y)>=40,"target "+b.accessibility_name)

func export_check(filename,count):
	var before=ui.native.files.size()
	await ui.prefs.handbook.export_pdf()
	check(ui.native.files.size()==before+1,"missing file "+filename)
	if before==ui.native.files.size(): return
	var file=ui.native.files[before]
	check(file[0]==filename and file[1]=="application/pdf" and file[3]=="save","PDF handoff "+filename)
	var data=file[2]
	check(data.slice(0,8).get_string_from_ascii()=="%PDF-1.4","PDF magic")
	check(("/Count %d "%count) in data.slice(0,256).get_string_from_ascii(),"page count "+filename)
	if folder:
		var output=FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
		output.store_buffer(data)
		output.close()

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.native=Bridge.new()
	ui.go("Réglages")
	tap("Aide et infos")
	tap("Guides illustrés")
	var book=ui.prefs.handbook
	check(book.rows.size()==76,"catalogue")
	await shot("guides")
	layout()
	tap("Atelier")
	await shot("guides-atelier")
	tap("›")
	check(book.page==1,"pagination")
	tap("Nez, bouche")
	check(book.current==6,"selected guide")
	await shot("guides-bouche")
	tap("Agrandir")
	await shot("guides-zoom")
	check(book.zoom==0,"zoom")
	ui.navigate_back()
	check(book.zoom==-1 and book.current==6,"close illustration")
	await export_check("Mii-Plaza-bouche.pdf",1)
	ui.navigate_back()
	check(book.current==-1 and book.page==1,"restore page")
	await export_check("Mii-Plaza-Theme-02.pdf",9)
	ui.navigate_back()
	var field=ui.page.find_children("*","LineEdit",true,false)[0]
	field.text_changed.emit("levres")
	check(book.rows.size()==1,"accent insensitive")
	tap("Nez, bouche")
	ui.navigate_back()
	check(book.term=="levres","restore search")
	book.search("inexistant")
	check(not book.rows,"no matches")
	tap("Voir tous les thèmes")
	tap("Manuel complet en PDF")
	await process_frame
	ui.navigate_back()
	await process_frame
	check(ui.prefs.section=="Aide et infos" and ui.native.files.size()==2,"cancel export on departure")
	tap("Guides illustrés")
	await export_check("Mii-Plaza-Manuel.pdf",77)
	ui.db.settings.merge({"dark":true,"reading":true,"contrast":true},true)
	ui.go("Réglages")
	await shot("guides-nuit")
	layout()
	for i in book.chapters.size():
		book.select_theme(i)
		for j in book.rows.size():
			if j%book.LIMIT==0:
				await process_frame
				layout()
			book.open_lesson(j)
			await process_frame
			layout()
			if i==0 and j==2: await shot("guides-brouillon")
			ui.navigate_back()
	ui.native=null
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Handbook failures: ",failures)
	quit(int(not failures.is_empty()))
