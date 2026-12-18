extends SceneTree

const Bundle=preload("res://scripts/local_bundle.gd")
const Track=preload("res://scripts/pose_track.gd")
var failures=[]
var ui
var local
var bridge

class Bridge:
	var active=false
	var sent=""
	var reply=""
	var id=0
	var target=""
	var scanner=""
	var invitation=""
	func pick(value): scanner=value
	var free="15880676966"
	func navigationtheme(_d,_c): pass
	func localstart(token,text,_qr):
		active=true
		invitation=_qr
		id=token
		sent=text
	func localstop(): active=false
	func localchoose(name): target=name
	func localreply(value): reply=value
	func storagefree(): return free
	func backupbudget(): return "128000000"
	func makeqr(_value):
		var sample=Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
		sample.fill(Color.WHITE)
		return Marshalls.raw_to_base64(sample.save_png_to_buffer())

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	run.call_deferred()

func check(ok,msg):
	if not ok:
		failures.append(msg)
		printerr(msg)

func shot(name):
	for i in 200:
		await process_frame
		if i>=5 and not ui.baking and ui.load_queue.is_empty(): break
	await RenderingServer.frame_post_draw
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder: root.get_texture().get_image().save_png(folder.path_join("wifi-"+name+".png"))
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		check(root.get_visible_rect().grow(1).encloses(b.get_global_rect()),"bounds "+name+" "+b.accessibility_name)
		check(minf(b.size.x,b.size.y)>=40,"size "+name+" "+b.accessibility_name)

func event(key,value=""):
	ui.received("extra_local_"+key,str(bridge.id)+":"+value)

func tap(txt):
	for b in ui.page.find_children("*","Button",true,false):
		if txt in [b.accessibility_name,b.text] and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return
	check(false,"missing "+txt)

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":OS.get_environment("DARK")=="1"},true)
	for i in 12:
		var d=ui.starter(i%8)
		d.merge({"name":["Lina","Léo","Zoé","Alice","Noé","Emma","Rose","Axel","Maya","Léo","Paul","Jo"][i],"fav":false,"stats":{},"group":"Privé","trash":i==11},true)
		d.nick="Ne pas envoyer"
		d.birthday="05/09"
		d.hide_eyeshadow=1
		d.custom.eyeshadow="ff77aa"
		ui.db.people.append(d)
	ui.db.draft=ui.demo(3)
	var draft=ui.db.draft.duplicate(true)
	ui.db.pose_work=Track.fresh("Salut")
	ui.selected=0
	local=ui.modules["Wi-Fi local"]
	bridge=Bridge.new()
	ui.native=bridge
	ui.go("Partage")
	await shot("partage")
	tap("Envoyer en Wi-Fi local")
	check(ui.route=="Wi-Fi local" and local.chosen==[0],"default selection")
	tap("Zoé")
	tap("Maya")
	await shot("lot")
	tap("Rechercher un téléphone")
	check(bridge.active,"start discovery")
	var sent=bridge.sent
	check(not sent.contains("Ne pas envoyer") and not sent.contains("05/09") and not sent.contains("Privé"),"metadata removed")
	var received=Bundle.decode(sent)
	check(received.items.size()==3 and received.items[0].custom.eyeshadow=="ff77aa","preserve face")
	check(not Bundle.unseen(ui.db,received),"existing duplicates")
	check(not Bundle.decode("bad") and not Bundle.decode('{"kind":"mii","version":1,"items":[{}]}'),"invalid")
	var invalid=JSON.parse_string(sent)
	invalid.items[0].outfit.model="a".repeat(64)
	check(not Bundle.decode(JSON.stringify(invalid)),"device files")
	var big=[]
	for i in Bundle.MAX_MII:
		var avatar=ui.starter(i%8)
		avatar.name="Lot "+str(i)
		big.append(avatar)
	var full=Bundle.decode(Bundle.encode("mii",big))
	check(Bundle.unseen(ui.db,full).size()==30,"full batch")
	big.append(big[0])
	check(not Bundle.encode("mii",big),"batch limit")
	event("qr_only")
	tap("Scanner le QR de connexion")
	check(bridge.scanner=="nearby" and not bridge.active,"scan outside session")
	ui.received("extra_scan_local","other")
	check(local.state=="scan" and not bridge.active,"wrong QR")
	ui.received("extra_scan_local","LOCAL1:192.168.3.8:56821:Plaza-11223B")
	check(bridge.invitation.ends_with("Plaza-11223B") and bridge.sent==sent and local.state=="link","QR fallback")
	event("timeout")
	check(not bridge.active and local.outcome=="timeout","expired")
	local.start()
	event("found","Plaza-8C913B")
	event("found","Plaza-8C913B")
	event("found","Plaza-11A153")
	event("gone","Plaza-11A153")
	check(local.peers.size()==1,"discovery updates")
	await shot("appareils")
	local.connect_to("Plaza-8C913B")
	check(bridge.target=="Plaza-8C913B","peer selected")
	event("pair","030612")
	await shot("code")
	tap("Les codes correspondent")
	check(bridge.reply=="approve","consent")
	event("moving")
	event("lost")
	check(local.outcome=="lost" and not bridge.active,"interrupted")
	local.select_again()
	tap("Tenue")
	var look=Bundle.decode(local.encode())
	check(look.kind=="look" and look.items[0].size()==3,"garment only")
	tap("Animation")
	local.select_clip(0)
	var clip=local.encode()
	check(Bundle.decode(clip).items[0]==ui.db.pose_work,"clip")
	ui.navigate_back()
	ui.open_inbox()
	await shot("recevoir")
	tap("Recevoir en Wi-Fi local")
	var older=bridge.id
	event("visible","LOCAL1:192.168.4.10:57210:Plaza-8C913B")
	check(local.state=="host" and bridge.sent.is_empty(),"receive only")
	event("pair","123456")
	tap("Refuser")
	check(bridge.reply=="deny","declined")
	event("refused")
	local.start()
	event("preview","{]")
	check(bridge.reply=="refused" and not local.incoming,"invalid data refused")
	event("refused")
	local.start()
	ui.received("extra_local_lost",str(older)+":")
	check(local.state=="starting","late signal")
	event("pair","654321")
	tap("Les codes correspondent")
	event("moving")
	var source=received.items
	source[0].name="Jade"
	source[1].name="Lucas"
	source.append(source[1])
	event("preview",Bundle.encode("mii",source))
	await shot("apercu")
	var before=ui.db.duplicate(true)
	check(Bundle.install(ui,local.incoming,func(_copy): return false)!="saved" and ui.db==before,"atomic rollback")
	bridge.free="200"
	local.accept()
	check(ui.db==before and local.state=="preview","insufficient storage")
	bridge.free="15880676966"
	local.accept()
	check(bridge.reply=="saved" and ui.db.people.size()==14,"two new Mii")
	event("saved")
	check(ui.Store.load_db().people.size()==14 and ui.db.draft==draft,"saved and draft intact")
	local.start()
	event("preview",sent)
	local.accept()
	check(bridge.reply=="duplicate" and ui.db.people.size()==14,"duplicate receipt")
	event("duplicate")
	check(Bundle.install(ui,look)=="saved" and ui.db.looks.size()==1,"look")
	local.start()
	event("preview",clip)
	await shot("animation")
	local.accept()
	event("saved")
	check(ui.Store.load_db().received_clips.size()==1,"saved animation")
	local.start()
	local.suspend()
	check(local.state=="result" and not bridge.active,"stop in background")
	local.start()
	ui.navigate_back()
	check(ui.route=="Partage" and ui.share_tab==1 and not bridge.active,"stop on back")
	ui.native=null
	ui.queue_free()
	await create_timer(.3).timeout
	print("Local share failures: ",failures)
	quit(0 if failures.is_empty() else 1)
