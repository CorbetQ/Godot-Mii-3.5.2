extends SceneTree

var failures=[]
var ui

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok: failures.append(msg)

func settle():
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw

func triangles(actor):
	var count=0
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.is_visible_in_tree(): continue
		for i in part.mesh.get_surface_count():
			var array=part.mesh.surface_get_arrays(i)
			var ix=array[Mesh.ARRAY_INDEX]
			count+=(ix.size() if ix!=null else array[Mesh.ARRAY_VERTEX].size())/3
	return count

func vertices(actor):
	var count=0
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if not part.mesh or not part.is_visible_in_tree(): continue
		for i in part.mesh.get_surface_count():
			count+=part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size()
	return count

func controls(mode):
	# A second route must use the current skin even when it contains no 3D.
	for night in [false,true]:
		ui.db.settings.dark=night
		ui.go("Bibliothèque")
		var field=ui.page.find_children("*","LineEdit",true,false)[0]
		var tab=button("Tous, sélectionné")
		check((field.material!=null)==(mode!=0),"field finish "+str(mode))
		check((tab.material!=null)==(mode!=0),"tab finish "+str(mode))
		if mode:
			check(tab.get_theme_stylebox("normal").bg_color.is_equal_approx(Color(ui.RED)),"active tab "+str(mode))
			check(ui.accent==ui.RED,"accent "+str(mode))
		var sample=ui.thumb_texture().gradient.colors[2]
		check(sample.is_equal_approx(Color(ui.visuals.skin.marker)),"slider colour "+str(mode))
		ui.hub.confirm("Titre","Détail","Tester",Callable())
		check((button("Tester").material!=null)==(mode!=0),"modal finish "+str(mode))
		ui.hub.close_dialog()
		await process_frame
	ui.db.settings.dark=false

func button(title):
	for b in ui.page.find_children("*","Button",true,false):
		if b.accessibility_name==title: return b
	failures.append("missing: "+title)
	return null

func count_colors(image,red_only=false):
	var colors={}
	for y in range(0,image.get_height(),2):
		for x in range(0,image.get_width(),2):
			var color=image.get_pixel(x,y)
			if color.a>.99:
				if red_only and (color.g8>0 or color.b8>0 or color.r8%85!=0):
					failures.append("outside Virtual Boy palette")
					return -1
				colors[color.to_rgba32()]=true
	return colors.size()

func eyeshadow(before):
	var empty=ui.Store.decode(ui.Store.encode(before))
	check(empty.hide_eyeshadow==0 and ui.D.original_paint(empty),"legacy makeup")
	ui.change_cat(3)
	ui.set_feature("hide_eyeshadow")
	ui.choose("eyeshadow",42)
	var original=ui.a.duplicate(true)
	var hide=button("Fard Transparent")
	if hide: hide.pressed.emit()
	check(ui.D.eye_paint(ui.a).a==0. and ui.a.eyeshadow==42,"transparent eyelid")
	check(ui.Store.decode(ui.Store.encode(ui.a)).hide_eyeshadow==1,"Plaza round trip")
	check(ui.D.char_bytes(ui.a).slice(38)==ui.D.char_bytes(original).slice(38),"unchanged CharInfo traits")
	ui.undo(false)
	check(ui.a==original,"undo transparency")
	ui.undo(true)
	ui.choose("eyeshadow",33)
	check(ui.a.hide_eyeshadow==0 and ui.a.iris==before.iris,"restore on tint")
	var d=before.duplicate(true)
	d.custom.eyeshadow="bb00ff"
	var loaded=ui.Store.decode(ui.Store.encode(d))
	check(ui.D.eye_paint(loaded).is_equal_approx(Color("bb00ff")),"custom dye")
	# Read back the shader on a known five-channel fixture (RGBA + black ink).
	var port=SubViewport.new()
	port.size=Vector2i(50,10)
	port.transparent_bg=true
	port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(port)
	var samples=Image.create_empty(50,10,false,Image.FORMAT_RGBA8)
	var colors=[Color.RED,Color.GREEN,Color.BLUE,Color.BLACK,Color.TRANSPARENT]
	for i in 5: samples.fill_rect(Rect2i(i*10,0,10,10),colors[i])
	var tile=TextureRect.new()
	tile.texture=ImageTexture.create_from_image(samples)
	tile.material=ShaderMaterial.new()
	tile.material.shader=preload("res://scripts/channels.gdshader")
	port.add_child(tile)
	for pair in [["mode",1],["painted_eye",true],["tint",Color.BLUE],["eye_paint",ui.D.eye_paint(d)]]:
		tile.material.set_shader_parameter(pair[0],pair[1])
	await settle()
	var on=port.get_texture().get_image()
	d.hide_eyeshadow=1
	tile.material.set_shader_parameter("eye_paint",ui.D.eye_paint(d))
	await settle()
	var off=port.get_texture().get_image()
	print("Paint readback ",on.get_pixel(5,5)," -> ",off.get_pixel(5,5))
	check(on.get_pixel(5,5).a>.99 and off.get_pixel(5,5).a<.01,"red channel alpha")
	for x in [15,25,35,45]:
		check(on.get_pixel(x,5)==off.get_pixel(x,5),"untouched eye channel "+str(x))
	# FaceMake_8 carries both pigments at the same height. Exercise the
	# flattened export path too, without depending on the 3D lights.
	samples.fill(Color("825a5a"))
	samples.fill_rect(Rect2i(0,0,24,10),Color("ff9988"))
	tile.texture=ImageTexture.create_from_image(samples)
	tile.material=ShaderMaterial.new()
	tile.material.shader=preload("res://scripts/export_maps.gdshader")
	var blank=Image.create_empty(1,1,false,Image.FORMAT_RGBA8)
	blank.fill(Color.TRANSPARENT)
	for pair in [["skin",Color.WHITE],["classic_shadow",true],["marks",ImageTexture.create_from_image(blank)],["blush",tile.texture],["eye_paint",ui.D.eye_paint(d)]]:
		tile.material.set_shader_parameter(pair[0],pair[1])
	await settle()
	var exported=port.get_texture().get_image()
	check(exported.get_pixel(20,2).g>.98 and exported.get_pixel(5,2).g<.8,"hide makeup without losing cheek colour")
	port.queue_free()

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.music=false
	ui.db.settings.motion=false
	var old=ui.db.settings.duplicate()
	old.erase("console")
	check(ui.Options.parse(old).console==0,"legacy backups")
	old.console=10
	check(ui.Options.parse(old).console==0,"unknown style")
	ui.go("Réglages")
	ui.prefs.open("Affichage")
	ui.prefs.open("Styles graphiques")
	for name in ui.visuals.NAMES.slice(1): button(name)
	var before=ui.starter(0)
	before.island_eye=3
	ui.new_avatar("Test",before)
	await eyeshadow(before)
	ui.new_avatar("Test",before)
	ui.go("Accueil")
	await settle()
	var normal=triangles(ui.view.actors[0])
	var full_vertices=vertices(ui.view.actors[0])
	var original=ui.db.draft.duplicate(true)
	for i in [1,2,3,4,5,6,7,8,9,0]:
		ui.set_preference("console",i,"Accueil")
		await settle()
		check(ui.Options.parse(ui.db.settings).console==i,"parse style "+str(i))
		check(ui.view.console==i,"viewport style "+str(i))
		check(ui.db.draft==original,"unchanged draft "+str(i))
		var cap={1:25,2:256,3:4,8:4}.get(i,0)
		if cap:
			var screen=count_colors(root.get_texture().get_image(),i==8)
			var sprite=count_colors(ui.view.texture.get_image(),i==8)
			print("Palette ",i," screen=",screen," actor=",sprite)
			check(screen<=cap and screen>=4,"palette UI "+str(i))
			check(sprite<=cap and sprite>=3,"palette Mii "+str(i))
		if i in [1,2,3,8,9]:
			var pic=Image.create_empty(40,40,false,Image.FORMAT_RGBA8)
			pic.fill(Color("919293"))
			var qr=ui.draw_qr(ui.page,pic,20,20,80,80)
			await settle()
			var center=qr.get_global_rect().get_center()
			var value=root.get_texture().get_image().get_pixelv(Vector2i(center))
			check(absf(value.r-.569)<.012 and not qr.material,"unfiltered QR "+str(i))
		if cap:
			ui.scene_id=1
			ui.go("Studio photo")
			await settle()
			var photo=count_colors(ui.photo_vp.get_texture().get_image(),i==8)
			check(photo<=cap and photo>=4,"palette photo "+str(i))
			check(ui.diorama.stage!=ui.scene,"separate silhouette and photo backdrop")
			ui.move_photo(ui.photo_rect.get_center())
			await settle()
			check(ui.diorama.cast_shadows[0].position.x==ui.scene.actors[0].position.x,"contact shadow")
		if i==4:
			var low=triangles(ui.view.actors[0])
			print("N64 triangles ",normal," -> ",low)
			check(low<normal*0.5 and low>1000,"silhouette budget")
			check(vertices(ui.view.actors[0])<full_vertices*0.5,"compact vertex streams")
			check(ui.view.vp.size==Vector2i((ui.view.size*(240./432.)).round()),"native N64 raster")
			check(not ui.view.lighting.rim.visible and not ui.view.lighting.key.shadow_enabled,"single key")
		if i in [8,9]:
			ui.go("Atelier")
			ui.change_cat(3)
			check(not ui.visuals.editor.enabled(ui) and ui.view.console==i,"full editor "+str(i))
			ui.choose("island_eye",14)
			check(ui.a.island_eye==14,"custom editor selection")
			ui.undo(false)
			check(ui.a.island_eye==3,"custom editor undo")
			ui.go("Accueil")
		if i in [5,6,7]:
			ui.go("Atelier")
			ui.change_cat(3)
			var next=button("Page suivante")
			if next: next.pressed.emit()
			check(ui.offset==12,"page 2")
			ui.choose("island_eye",14)
			check(ui.a.island_eye==14 and ui.a.hair_color==before.hair_color,"edit one part")
			ui.undo(false)
			check(ui.a.island_eye==3,"undo")
			ui.visuals.editor.toggle(ui)
			check(not ui.visuals.editor.enabled(ui),"advanced")
			ui.visuals.editor.toggle(ui)
			ui.navigate_back()
			check(is_instance_valid(ui.hub.dialog),"confirm exit")
			ui.hub.close_dialog()
			ui.go("Accueil")
		if i==0:
			check(triangles(ui.view.actors[0])==normal,"pooled meshes untouched")
			check(not ui.visuals.screen,"restore original")
		await controls(i)
	ui.db.settings.contrast=true
	ui.set_preference("console",4,"Bibliothèque")
	check(button("Tous, sélectionné").material==null,"high contrast avoids pattern")
	ui.db.settings.contrast=false
	ui.set_preference("console",0,"Bibliothèque")
	ui.set_preference("theme",2,"Bibliothèque")
	check(ui.RED==ui.experience.BASE[2] and ui.visuals.skin.marker==ui.RED,"studio palette restored")
	ui.queue_free()
	await create_timer(.45).timeout
	print("Console styles failures: ",failures)
	quit(0 if failures.is_empty() else 1)
