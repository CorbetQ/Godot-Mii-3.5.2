extends SceneTree
# Run with PLAZA_TEST=1 and an isolated XDG_DATA_HOME. Requires a GL display.
const H=preload("res://scripts/island_hair.gd")
const Catalog=preload("res://scripts/editor_catalog.gd")
var ui
var failures=[]
var screens=0
var targets=0

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok: failures.append(msg)

func shot(file):
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if not folder: return
	for i in 4: await process_frame
	while ui.baking: await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(file+".png"))==OK,file)

func inspect():
	screens+=1
	var area=root.get_visible_rect()
	var rects=[]
	var state=[area.size,ui.key,ui.detail_mode]
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		targets+=1
		var r=b.get_global_rect()
		var title=b.accessibility_name
		check(title!="",[state,"unnamed",r])
		check(area.grow(1).encloses(r),[state,title,"bounds",r])
		check(minf(b.size.x,b.size.y)>=39.99,[state,title,"size",b.size])
		for other in rects:
			if r.grow(-0.75).intersects(other[0]):
				check(false,[state,"overlap",other[1],title])
		rects.append([r,title])
	# Inspect layout only for intermediate pages. Capture real renders for
	# selected states and exercise taps/thumbnail rendering in accessories.gd.
	ui.load_queue.clear()

func examine(size):
	root.size=size
	for n in 4: await process_frame
	var dark=size.y>800
	ui.db.settings.merge({"dark":dark,"reading":dark,"contrast":dark},true)
	ui.apply_preferences()
	var original=ui.a.duplicate(true)
	for i in ui.TABS.size():
		ui.change_cat(i)
		var tabs=Catalog.HAIR[0]+Catalog.HAIR[1]+Catalog.HAIR[2] if i==1 else ui.TABS[i]
		for k in tabs:
			ui.set_feature(k)
			inspect()
			if Catalog.pages(ui,k)>1 and k not in ["height","hair_pin"]:
				Catalog.show_pages(ui)
				inspect()
				ui.navigate_back()
				check(ui.detail_mode=="" and ui.key==k,["back",k])
			if k in ui.ADJUST and k!="height":
				ui.toggle_adjust()
				inspect()
				ui.toggle_adjust()
			ui.open_colors()
			inspect()
			ui.close_colors()
			ui.load_queue.clear()
			await process_frame
	check(ui.a==original,["browsing changed the Mii",size])
	ui.change_cat(1)
	ui.set_feature("hair_pin")
	if dark: await shot("tall")
	if size.x>size.y: await shot("wide")
	print(size," cumulative screens ",screens," controls ",targets," errors ",failures.size())

func hair_pairs():
	var avatar=ui.starter(0)
	H.select(avatar,"island_front",5)
	for style in range(1,26):
		H.select(avatar,"hair_part",style)
		for point in range(1,13):
			var previous=avatar.hair_pin
			H.select(avatar,"hair_pin",point)
			var expected=point if H.has_part(style,point) else previous
			check(avatar.hair_pin==expected and H.has_part(style,expected),["point",style,point])
			for back in range(1,59):
				H.select(avatar,"island_back",back)
				check(avatar.hair_part==style and avatar.island_front==5 and avatar.island_back==back and avatar.hair_pin==expected,["combination",style,point,back])

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"motion":false,"effects":false,"music":false},true)
	hair_pairs()
	ui.new_avatar()
	ui.change_cat(1)
	ui.choose("hair_part",5)
	ui.choose("hair_pin",4)
	for size in [Vector2i(360,640),Vector2i(432,924),Vector2i(768,432)]:
		await examine(size)
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Editor errors ",failures.size()," ",failures.slice(0,6))
	quit(int(not failures.is_empty()))
