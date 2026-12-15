extends SceneTree
# Confirm that the buttons have distinct, non-empty 3D images even when
# other features would normally cover the part in the main portrait.
var ui
var issues=[]
var views=0
var images=0

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func inspect(k):
	var start=ui.a.duplicate(true)
	ui.set_feature(k)
	ui.page_to(0)
	for n in 4: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw
	var seen={}
	var count=0
	for b in ui.picker.get_children():
		if not b is Button or b.disabled: continue
		for img in b.get_children():
			if not img is TextureRect: continue
			count+=1
			if not img.texture:
				issues.append([k,b.accessibility_name,"no texture"])
				continue
			var data=img.texture.get_image()
			if not data.get_used_rect().has_area():
				issues.append([k,b.accessibility_name,"empty"])
			var code=hash(data.get_data())
			if code in seen: issues.append([k,b.accessibility_name,"same as",seen[code]])
			seen[code]=b.accessibility_name
	if count<2 or start!=ui.a: issues.append([k,count,"missing choices or changed avatar"])
	images+=count
	views+=1
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder and k in ["island_nose","island_eye","island_mouth","island_front","hair_part","hair_pin","glasses3d","island_beard","island_brow"]:
		root.get_texture().get_image().save_png(folder.path_join("detail_"+k+".png"))

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"motion":false,"effects":false,"music":false},true)
	var d=ui.starter(4)
	d.merge({"glasses3d":4,"glass_tint":3,"island_stache":3,"island_beard":2,"hair_tone":2,"hide_lipstick":1},true)
	d.outfit.hat=1
	ui.IslandHair.select(d,"island_front",6)
	ui.IslandHair.select(d,"hair_part",5)
	ui.IslandHair.select(d,"hair_pin",4)
	ui.new_avatar("Test",d)
	for i in 7:
		ui.change_cat(i)
		var groups=ui.EditorCatalog.HAIR[0]+ui.EditorCatalog.HAIR[1]+ui.EditorCatalog.HAIR[2] if i==1 else ui.TABS[i]
		for k in groups: await inspect(k)
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Preview groups ",views,", images ",images,", issues ",issues)
	quit(int(not issues.is_empty()))
