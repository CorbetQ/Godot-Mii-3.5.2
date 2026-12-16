extends SceneTree

const Book=preload("res://scripts/help_book.gd")
const D=preload("res://scripts/avatar_data.gd")
const Store=preload("res://scripts/store.gd")
const Console=preload("res://scripts/console_mii.gd")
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
	await process_frame
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func check_text():
	for l in ui.page.find_children("*","Label",true,false):
		if l.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			check(l.get_visible_line_count()>=l.get_line_count(),"clipped paragraph "+l.text)
			check(l.position.y+l.size.y<=l.get_parent().size.y+1,"overflow "+l.text)
		else:
			var width=l.get_theme_font("font").get_string_size(l.text,HORIZONTAL_ALIGNMENT_LEFT,-1,l.get_theme_font_size("font_size")).x
			check(width<=l.size.x+1,"clipped title "+l.text)

func press(title):
	for b in ui.page.find_children("*","Button",true,false):
		if not b.disabled and (b.text==title or b.accessibility_name.begins_with(title)):
			b.pressed.emit()
			return
	check(false,"Missing "+title)

func check_examples():
	var zoe=D.fresh(1)
	var raw=Store.encode(zoe).to_utf8_buffer()
	var packed=raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var payload="MP1:"+Marshalls.raw_to_base64(packed)
	check([raw.size(),packed.size(),payload.length()]==[955,436,588],"MP1 example lengths")
	var bytes=D.char_bytes(zoe)
	check(bytes.slice(16,22).hex_encode()=="5a006f00e900" and bytes[49]==2 and bytes[41]==64 and bytes[42]==64,"Zoé offsets")
	check(D.KEYS.size()==43 and D.KEYS[4]=="hair","CharInfo schema")
	zoe.eye=60
	check(Console.convert(zoe).eye==48 and zoe.eye==60,"eye substitution")
	check(preload("res://scripts/wii_mii.gd").encode(preload("res://scripts/wii_mii.gd").convert(zoe),1).size()==74,"Wii example")

func export_document(name,pages):
	await ui.prefs.handbook.export_pdf()
	var filename="Mii-Plaza-Technique-"+name+".pdf"
	var data=FileAccess.get_file_as_bytes("user://"+filename)
	check(("/Count %d "%pages) in data.slice(0,256).get_string_from_ascii(),"export "+name)
	if folder:
		var file=FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
		file.store_buffer(data)
		file.close()

func run():
	check_examples()
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.go("Réglages")
	press("Aide et infos")
	await shot("tech-aide")
	check_text()
	press("Documentation technique")
	var book=ui.prefs.handbook
	check(book.technical and book.rows.size()==47,"technical index")
	await shot("tech-index")
	check_text()
	var seen={}
	var images={}
	for pair in book.rows:
		check(not seen.has(pair[1][0]),"duplicate "+pair[1][0])
		seen[pair[1][0]]=true
		for card in pair[1].slice(4):
			images[card[0]]=true
			var img=Book.screenshot(card[0])
			check(img!=null and img.get_size()==Vector2i(432,768),"missing illustration "+card[0])
	check(images.size()==90,"90 distinct illustrations")
	await export_document("Manuel",48)
	press("QR Plaza")
	await shot("tech-qr")
	await export_document("Theme-05",6)
	press("Du profil au QR")
	check(book.current==0,"QR example")
	await shot("tech-zoe")
	await export_document("mp1",1)
	press("Agrandir · Lire ce QR")
	await shot("tech-code")
	ui.navigate_back()
	check(book.current==0 and book.zoom==-1,"close plate")
	ui.navigate_back()
	ui.navigate_back()
	book.search("chiffrement")
	check(book.rows.any(func(pair): return pair[1][0]=="ccm"),"search aliases")
	book.search("glb")
	check(book.rows.any(func(pair): return pair[1][0]=="locaux"),"full text search")
	ui.navigate_back()
	check(book.technical and book.current==-1 and not book.term,"dismiss search")
	ui.db.settings.merge({"dark":true,"reading":true,"contrast":true},true)
	ui.go("Réglages")
	check_text()
	for i in book.chapters.size():
		book.select_theme(i)
		for j in book.rows.size():
			if j%book.LIMIT==0:
				await process_frame
				check_text()
			book.open_lesson(j)
			await process_frame
			check_text()
			if i==3 and j==0: await shot("tech-charinfo")
			ui.navigate_back()
	ui.navigate_back()
	ui.navigate_back()
	check(ui.prefs.section=="Aide et infos","back to help")
	press("Guides illustrés")
	check(not book.technical and book.rows.size()==76,"user manual preserved")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Technical failures: ",failures)
	quit(int(not failures.is_empty()))
