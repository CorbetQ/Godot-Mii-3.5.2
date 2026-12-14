extends SceneTree
# Offline regression tests. This suite never contacts GitHub.
const Updates=preload("res://scripts/updates.gd")
var failures=[]
var app

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func release_sample():
	var asset={"name":"MiiPlaza-1.10.0.apk","size":86000000,"state":"uploaded","digest":"sha256:"+"a".repeat(64),
		"browser_download_url":Updates.REPO+"/releases/download/v1.10.0/MiiPlaza-1.10.0.apk"}
	return {"tag_name":"v1.10.0","prerelease":false,"draft":false,"assets":[asset]}

func check_versions():
	var fixture=release_sample()
	check(Updates.parse_release(fixture,"1.2.1").state=="available","numeric ordering")
	for v in ["1.10.0","1.10.1","2.0.0"]:
		check(Updates.parse_release(fixture,v).state=="current","no downgrade")
	for v in ["","v1.1","v1.2.2-beta","v1.10.0/","v01.10.0","v-1.0.0"]:
		var malformed=release_sample()
		malformed.tag_name=v
		check(Updates.parse_release(malformed,"1.2.1").is_empty(),"malformed tag")
	for k in ["draft","prerelease"]:
		var invalid=release_sample()
		invalid[k]=true
		check(Updates.parse_release(invalid,"1.0.0").is_empty(),"stable only")
	for change in [{"digest":null},{"digest":"sha256:"+"g".repeat(64)},{"state":"new"},{"size":0},{"size":Updates.LIMIT+1},{"browser_download_url":"https://example.org/a.apk"},{"name":"other.apk"}]:
		var invalid=release_sample()
		invalid.assets[0].merge(change,true)
		check(Updates.parse_release(invalid,"1.0.0").is_empty(),"invalid asset")
	check(Updates.parse_release({},"1.0.0").is_empty(),"no data")

func run():
	check_versions()
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	var updater=app.updates
	check(not updater.auto and updater.state=="idle","opt in")
	updater.state="checking"
	updater.complete(2,0,[],PackedByteArray())
	check(updater.state=="failed","offline handling")
	updater.state="checking"
	updater.complete(0,200,[],JSON.stringify(release_sample()).to_utf8_buffer())
	check(updater.state=="available","received release")
	for i in 12:
		var avatar=app.demo(i%8)
		avatar.name="Mii "+str(i)
		avatar.merge({"fav":i==3,"trash":i==9,"group":"Famille" if i==3 else "","stats":{}})
		app.db.people.append(avatar)
	app.save()
	app.db=app.Store.load_db()
	app.filter_by(0)
	check(app.library_ids.size()==11 and app.library_ids.front()==11 and not 9 in app.library_ids,"empty search on reload")
	check(app.shelf.find_children("*","TextureRect",true,false).size()==9,"first page")
	app.shift_lib(1)
	check(app.shelf.find_children("*","TextureRect",true,false).size()==2,"second page")
	app.search="  faMILLE "
	app.fill_shelf()
	check(app.library_ids==[3] and app.lib_page==0,"case and whitespace")
	app.search="   "
	app.fill_shelf()
	check(app.library_ids.size()==11,"spaces mean no query")
	app.search="inexistant"
	app.filter_by(1)
	check(app.library_ids==[3],"favorites reset search")
	app.filter_by(2)
	check(app.library_ids==[3],"collections")
	app.filter_by(3)
	check(app.library_ids==[9],"trash only")
	app.pending=app.Store.restore(JSON.stringify(app.db))
	app.restore_db()
	check(app.library_ids.size()==11 and app.filter_id==0,"show all on restore")
	app.new_avatar()
	app.a.name="Zoé"
	app.sort_alpha=true
	app.commit_avatar()
	check(app.library_ids.front()==12 and app.lib_page==0,"new Mii visible")
	while app.baking: await process_frame
	await create_timer(0.35).timeout
	while app.baking: await process_frame
	await RenderingServer.frame_post_draw
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: root.get_texture().get_image().save_png(folder.path_join("bibliotheque-pleine.png"))
	check(app.shelf.get_child(0).get_child(0).texture!=null,"rendered thumbnail")
	print("Library and update failures: ",failures)
	app.soundtrack.stop()
	app.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if failures.is_empty() else 1)
