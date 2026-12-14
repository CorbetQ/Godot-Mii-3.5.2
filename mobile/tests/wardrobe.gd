extends SceneTree
# Test only with an isolated user data directory.
var app
var errors=[]
var captures=""
const Store=preload("res://scripts/store.gd")
const D=preload("res://scripts/avatar_data.gd")

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	captures=OS.get_environment("PLAZA_CAPTURES")
	run.call_deferred()

func check(ok,msg):
	if not ok:
		errors.append(msg)
		printerr(msg)

func grab(name):
	for i in 4: await process_frame
	while app.baking: await process_frame
	await create_timer(0.27).timeout
	if captures!="":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(captures.path_join(name+".png"))

func run():
	var beta=D.fresh()
	beta.erase("outfit")
	var upgraded=Store.valid_avatar(beta)
	check(upgraded.outfit==D.Outfit.DEFAULT,"old outfits")
	for invalid in [{"shoe":12},{"cut":12},{"cut":-1},{"art":"12"},{"art":"5".repeat(144)},{"ink1":"0000"},{"pants":true},{"cut":1.5},{"unknown":1}]:
		beta.outfit=invalid
		check(Store.valid_avatar(beta).is_empty(),"malformed clothing")
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	app.new_avatar()
	var old=app.a.duplicate(true)
	var w=app.closet
	w.start(app)
	w.pick(4)
	w.back()
	check(w.prompt=="discard" and app.route=="Dressing","back warns before losing unsaved changes")
	w.back()
	check(w.avatar.shirt==4,"resume fitting")
	w.finish(false)
	check(app.a==old,"cancel")
	app.change_cat(7)
	app.set_feature("shirt")
	check(app.route=="Dressing","shortcut")
	w.enter_tab(4)
	w.page_by(1,3)
	w.pick(7)
	await grab("nouveautes")
	for i in D.Outfit.LOOKS.size():
		var look=D.fresh()
		D.Outfit.look(look,i)
		check(Store.decode(Store.encode(look))==look,"look "+str(i))
	w.pick(11)
	w.save_look()
	w.save_look()
	check(app.db.looks.size()==1,"unique saved look")
	check(Store.load_db().looks==app.db.looks,"saved after restart")
	w.show_saved(false)
	w.pick(1)
	w.show_saved(true)
	w.pick(0)
	check(w.avatar.shirt==11 and w.avatar.outfit.cut==8,"restore custom outfit")
	w.manage()
	w.pick(0)
	check(w.prompt=="delete" and app.db.looks.size()==1,"delete confirmation")
	w.remove_look()
	check(Store.load_db().looks.is_empty(),"remove saved outfit")
	w.show_saved(false)
	w.pick(1)
	await grab("looks")
	w.enter_tab(0)
	await grab("hauts")
	w.enter_tab(1)
	w.pick(5)
	await grab("bas")
	w.enter_tab(2)
	w.pick(1)
	await grab("chaussures")
	w.open_dye("feet")
	await grab("nuances")
	w.change_color("ff5252")
	w.enter_tab(0)
	w.pick(5)
	w.enter_tab(3)
	w.templates()
	await grab("modeles")
	w.stamp(0)
	check(w.avatar.outfit.art==D.Outfit.pattern(0),"stamp")
	w.tool("2")
	w.toggle_fill()
	w.remember()
	w.grid.plot(Vector2(1,1))
	check(w.avatar.outfit.art.count("2")>32 and w.avatar.outfit.art.contains("3"),"contiguous fill")
	w.undo(false)
	check(w.avatar.outfit.art==D.Outfit.pattern(0),"undo fill")
	w.toggle_fill()
	w.clear_art()
	w.toggle_mirror()
	w.tool("1")
	var board=w.grid
	var step=board.size.x/12
	w.remember()
	board.plot(Vector2(2.5,2.5)*step)
	board.plot(Vector2(2.5,5.5)*step)
	check(w.avatar.outfit.art.count("1")==8,"mirror and interpolation")
	w.undo(false)
	check(w.avatar.outfit.art=="","undo")
	w.undo(true)
	check(w.avatar.outfit.art.count("1")==8,"redo")
	w.clear_art()
	w.toggle_mirror()
	var art=["000000000000","000001100000","000001100000","000012210000","011122221110","001222222100","000122221000","000122221000","001221122100","001110011100","000000000000","000000000000"]
	w.paint_art("".join(art))
	w.draw()
	await grab("motif")
	app.turn_screen()
	await grab("motif-large")
	w.enter_tab(0)
	await grab("dressing-large")
	app.turn_screen()
	await grab("tenue")
	var outfit=w.avatar.outfit.duplicate()
	w.enter_tab(4)
	w.save_look()
	check(app.db.looks[0].outfit.art==outfit.art,"saved pattern")
	var state=Store.restore(JSON.stringify(app.db))
	check(state.looks==app.db.looks,"backup round trip")
	state.erase("looks")
	check(Store.restore(JSON.stringify(state)).looks==[],"1.0.1 backup")
	state.looks=[{"shirt":12,"outfit":outfit}]
	check(Store.restore(JSON.stringify(state)).is_empty(),"malformed saved outfit")
	w.finish(true)
	app.undo(false)
	check(app.a==old,"undo in studio")
	app.undo(true)
	check(app.a.outfit==outfit,"redo in studio")
	check(Store.load_db().draft.outfit==outfit,"draft")
	var file=Store.encode(app.a)
	check(Store.decode(file).outfit==outfit,"Plaza file")
	check(Store.decode(file.to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE).decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()).outfit==outfit,"QR")
	check(D.char_bytes(app.a).size()==88,"CharInfo")
	app.commit_avatar()
	check(Store.load_db().people[-1].outfit==outfit,"library")
	await grab("collection")
	print("Wardrobe failures: ",errors)
	app.soundtrack.stop()
	app.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if errors.is_empty() else 1)
