extends SceneTree
const Local=preload("res://scripts/local_piece.gd")
const Store=preload("res://scripts/store.gd")
const Wear=preload("res://scripts/outfit.gd")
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
	for i in 4: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var rect=b.get_global_rect()
		if b.get_parent().clip_contents: continue
		check(root.get_visible_rect().grow(1).encloses(rect),[file,b.text,rect])
		check(minf(b.size.x,b.size.y)>=40,[file,b.text,"touch target"])
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))

func tap(label):
	for b in ui.page.find_children("*","Button",true,false):
		if b.accessibility_name!=label and b.text!=label: continue
		var point=b.get_global_rect().get_center()
		var move=InputEventMouseMotion.new()
		move.position=point
		Input.parse_input_event(move)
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
	check(false,"action "+label)

# Build a static prop in memory. No third-party fixtures or external files.
func make_piece():
	var container=Node3D.new()
	var shape=MeshInstance3D.new()
	shape.mesh=TorusMesh.new()
	shape.position=Vector3(2,3,4)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color("f9af15")
	shape.material_override=mat
	container.add_child(shape)
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	var err=doc.append_from_scene(container,state)
	var bytes=doc.generate_buffer(state)
	check(err==OK and not bytes.is_empty(),"export test fixture")
	container.free()
	return bytes

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.db.people.clear()
	var original=ui.demo(0)
	original.merge({"stats":{},"fav":false,"trash":false,"group":"","pose":0,"accessory":0},true)
	ui.db.people.append(original)
	ui.selected=0
	ui.open_dressing()
	var w=ui.closet
	w.enter_tab(4)
	w.page_by(-1,4)
	await shot("collection")
	await tap("Félin")
	check(w.avatar.outfit.hat==4 and w.avatar.outfit.neck==5,"full look")
	await tap("Style +")
	var st=ui.modules.Style
	await shot("style")
	await tap("Tête, Félin")
	await shot("coiffes")
	await tap("Aviateur")
	await tap("Orange")
	check(st.look.outfit.hat==5 and st.look.outfit.hat_dye=="fa9550","choose + dye")
	await tap("Suivants")
	await tap("Couronne")
	await tap("Miel")
	await tap("Détails")
	await tap("Turquoise")
	await shot("couronne")
	st.open_rack(1)
	st.alter(4,"neck")
	await shot("colliers")
	st.open_rack(2)
	st.alter(3,"bag")
	st.apply_dye("7357b5")
	await shot("ailes")
	st.reverse_view()
	await shot("face")
	var saved=Store.decode(Store.encode(w.avatar))
	check(saved.outfit==w.avatar.outfit,"native pieces survive exchange")
	check(saved.outfit.hat_dye=="ffc534" and saved.outfit.bag_dye=="7357b5","separate colours")
	for key in Wear.ACCESSORIES:
		for i in range(1,Wear.ACCESSORIES[key].size()):
			var d=original.duplicate(true)
			d.outfit[key]=i
			var a=st.scene.put(d,125,280,250)
			var piece=a.find_child("Piece_"+key,true,false)
			check(piece and piece.get_child_count()>0,["empty",key,i])
			check(Store.decode(Store.encode(d)).outfit==d.outfit,["round trip",key,i])
			a.free()
			st.scene.actors.erase(a)
	for bad in [{"hat":12},{"neck":8},{"bag":8},{"model":"../test"},{"rise3d":101},{"size3d":4.3},{"edge_dye":"blue"}]:
		check(Wear.parse(bad).is_empty(),["invalid",bad])
	st.alter(0,"hat")
	st.open_rack(3)
	var before=w.avatar.duplicate(true)
	ui.received("extra_piece","AA==")
	check(w.avatar==before and not Local.supported(PackedByteArray()),"reject invalid prop")
	var bytes=make_piece()
	check(Local.supported(bytes),"GLB valid")
	ui.received("extra_piece",Marshalls.raw_to_base64(bytes))
	var id=w.avatar.outfit.model
	check(Local.exists(id) and st.actor.head.has_node("Personal"),"local GLB")
	if id:
		Local.cache.clear()
		st.adjust_piece(32,"depth3d")
		st.anchor_piece(2)
		check(st.actor.chest.has_node("Jersey/Personal"),"back anchor after reload")
		st.anchor_piece(0)
		st.adjust_piece(70,"rise3d")
		st.adjust_piece(40,"size3d")
		st.refresh()
		await shot("import")
		var portable=Store.encode(w.avatar)
		check(not portable.contains(id) and Store.decode(portable).outfit.model=="","model excluded from sharing")
		check(Wear.saved(Wear.snapshot(w.avatar)).outfit.model==id,"local wardrobe reference")
		st.remove_piece()
		check(w.avatar==before,"remove local piece")
		check(Local.clean(id)==0 and Local.exists(id),"protect saved references")
		check(Local.clean("")==1 and not Local.exists(id),"clean unused files")
	st.back()
	st.back()
	await tap("Collection Île")
	await tap("T-shirt")
	check(w.avatar.outfit.island_top==2,"island shirt")
	await shot("ile")
	await tap("Motifs")
	await tap("Motif 03")
	await shot("imprimes")
	check(Store.decode(Store.encode(w.avatar)).outfit==w.avatar.outfit,"island transfer")
	await tap("Tenues")
	await tap("Monstre")
	await shot("costumes")
	await tap("Dressing")
	w.finish(false)
	check(not original.outfit.hat,"library unchanged")
	var d=ui.demo(2)
	d.merge({"hair":33,"flip":0,"accessory":0,"pose":0,"outfit":Wear.DEFAULT.duplicate(),"custom":{"hair_color":"88472a"}},true)
	ui.new_avatar("Lina",d)
	await shot("coupe")
	await tap("Frange")
	ui.choose("fringe",2)
	await tap("Arrière")
	ui.choose("back_hair",2)
	await shot("cheveux")
	await tap("Nuances")
	ui.choose("hair_tone",1)
	ui.choose("tips",35)
	await shot("nuances")
	ui.change_cat(0)
	await tap("Oreilles")
	ui.choose("ears",3)
	await shot("oreilles")
	var copy=Store.decode(Store.encode(ui.a))
	check(copy.fringe==2 and copy.back_hair==2 and copy.ears==3 and copy.tips==35 and copy.hair_tone==1,"Plaza hair round trip")
	check(ui.ConsoleMii.convert(copy,true).fringe==0,"console base only")
	for k in ui.D.EXTRAS:
		var invalid=copy.duplicate(true)
		invalid[k]=ui.D.EXTRA_LIMITS.get(k,5)+1
		check(Store.valid_avatar(invalid).is_empty(),["invalid attribute",k])
		copy.erase(k)
	check(Store.valid_avatar(copy).fringe==0,"legacy hair defaults")
	ui.change_cat(6)
	await tap("Île +")
	ui.choose("glasses3d",4)
	await shot("lunettes")
	await tap("Verres")
	ui.choose("glass_tint",1)
	await shot("verres")
	check(ui.a.glasses3d==4 and ui.a.glasses==0 and ui.ConsoleMii.convert(ui.a,true).glasses==4,"frame conversion")
	await tap("Barbe +")
	ui.choose("island_beard",4)
	await shot("barbe")
	check(ui.a.island_beard==4 and ui.a.beard==0 and ui.ConsoleMii.convert(ui.a,true).beard==3,"island beard")
	ui.choose("beard",1)
	check(ui.a.island_beard==0,"classic beard")
	ui.change_cat(0)
	await tap("Île +")
	ui.choose("island_face",13)
	await shot("formes")
	ui.change_cat(3)
	await tap("Île +")
	ui.choose("island_eye",2)
	ui.choose("sparkle",1)
	ui.choose("lash",1)
	await shot("regard")
	ui.change_cat(4)
	await tap("Île +")
	ui.choose("island_nose",27)
	await shot("nez")
	ui.change_cat(5)
	await tap("Île +")
	ui.choose("island_mouth",63)
	await shot("bouche")
	var transfer=Store.encode(ui.a).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	var decoded=Store.decode(transfer.decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
	check(decoded.island_face==13 and decoded.island_nose==27 and decoded.island_mouth==63 and decoded.island_eye==2,"MP1")
	var face=ui.model.head.get_child(0)
	for side in 2:
		check(face.lashes[side][0].get_parent()==face.lids[side][0],"lash follows eye transform")
	face.expression(1.,1.,0.,0.,2,1.0)
	check(not face.lashes[0][0].visible,"hide lashes during blink")
	check(face.lids[0][0].texture!=face.lids[0][1],"blink")
	face.expression(0.,0.,0.,0.,-1,1.0)
	check(face.lashes[0][0].visible,"restore lashes")
	check(face.lids[0][0].texture==face.lids[0][1] and face.lips[0].texture==face.lips[1],"restore face")
	ui.choose("mouth",1)
	check(ui.a.island_mouth==0,"restore Plaza picker")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Accessories failures: ",failures)
	quit(0 if not failures else 1)
