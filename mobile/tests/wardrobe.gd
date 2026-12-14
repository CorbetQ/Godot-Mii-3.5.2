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
	for invalid in [{"shoe":6},{"cut":-1},{"art":"12"},{"art":"5".repeat(144)},{"ink1":"0000"},{"pants":true},{"cut":1.5},{"unknown":1}]:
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
	w.finish(false)
	check(app.a==old,"cancel")
	app.change_cat(7)
	app.set_feature("shirt")
	check(app.route=="Dressing","shortcut")
	w.enter_tab(4)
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
	quit(0 if errors.is_empty() else 1)
