extends SceneTree

const Bytes=preload("res://scripts/byte_map.gd")
var ui
var failures=[]
var folder=OS.get_environment("PLAZA_CAPTURES")

class Bridge:
	var sent=[]
	var request=""
	func deliver(filename,mime,payload,mode):
		sent.append([filename,mime,Marshalls.base64_to_raw(payload),mode])
	func pick(kind): request=kind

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
	await RenderingServer.frame_post_draw
	if folder: root.get_texture().get_image().save_png(folder.path_join(file+".png"))
	for b in ui.page.find_children("*","Button",true,false):
		if not b.is_visible_in_tree() or b.get_viewport()!=root: continue
		var text=b.get_theme_font("font").get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,b.get_theme_font_size("font_size"))
		check(text.x<=b.size.x+1,"clip "+b.text)
		check(minf(b.size.x,b.size.y)>=40,"size "+b.text)

func press(title):
	for b in ui.page.find_children("*","Button",true,false):
		if b.is_visible_in_tree() and not b.disabled and (b.text==title or b.accessibility_name.begins_with(title)):
			b.pressed.emit()
			return
	check(false,"Missing "+title)

func inspect_file():
	var bridge=Bridge.new()
	var x=ui.prefs.inspector
	ui.go("Réglages")
	ui.prefs.open("Explorateur")
	var d=ui.demo(0)
	d.name="Zoé🌙"
	var formatted=("\n "+JSON.stringify(JSON.parse_string(Bytes.Store.encode(d)),"  ")+"\n").to_utf8_buffer()
	ui.native=bridge
	press("Ouvrir un fichier .miiplaza")
	check(bridge.request=="inspect_file","open without a library")
	ui.native=null
	ui.received("inspect_file",Marshalls.raw_to_base64(formatted))
	check(x.external.name==d.name and x.id==-1 and ui.db.people.is_empty(),"external read only")
	var s=x.snapshot(Bytes.FILE_ID)
	check(s.data[Bytes.FILE]==formatted,"original order and whitespace")
	for i in formatted.size():
		var detail=s.describe(Bytes.FILE,i)
		check(detail[2]<=i and i<=detail[3],"every byte mapped")
	x.load_file("{}".to_utf8_buffer())
	check(x.snapshot(Bytes.FILE_ID)==s and x.external.name==d.name,"reject without replacing")
	check(not Bytes.new().read_file(" ".repeat(16385).to_utf8_buffer()),"size limit")
	ui.navigate_back()
	var person=ui.starter(0)
	person.merge({"stats":{},"fav":false,"trash":false,"group":"","pose":1,"glasses3d":3,"glass_tint":0,"island_hair":4},true)
	person.outfit.merge({"island_top":1,"island_shoes":1,"island_bottom":1,"island_print":3},true)
	ui.db.people.append(person)
	ui.selected=0
	ui.prefs.open("Explorateur")
	press("Fichier Mii Plaza")
	press("Nom")
	var view=x.snapshot(Bytes.FILE_ID)
	check(view.data[Bytes.FILE]==Bytes.Store.file_bytes(person),"matches share file")
	check(view.data[Bytes.FILE]==x.snapshot(1).data[Bytes.DOC],"matches expanded QR")
	await shot("plaza-file")
	press("Coupe")
	check(view.describe(Bytes.FILE,x.at)[0]=="avatar.hair","hair anchor")
	press("Voir dans CharInfo")
	check(x.kind==0 and x.at==49,"linked CharInfo")
	press("Fichier Mii Plaza")
	press("Tenue")
	press("Voir dans QR Plaza")
	check(x.kind==1 and x.at==x.snapshot(1).lookup["avatar.outfit"],"outfit links to QR")
	press("Fichier Mii Plaza")
	ui.native=bridge
	press("Exporter")
	ui.native=null
	check(bridge.sent.back()==["Avatar.miiplaza","application/octet-stream",view.data[Bytes.FILE],"save"],"save Plaza bytes")

func validate_glb(raw,filename):
	check(raw.size()>1000 and raw.decode_u32(0)==0x46546c67 and raw.decode_u32(4)==2 and raw.decode_u32(8)==raw.size(),"GLB header")
	if raw.size()<28: return {}
	var start=20+raw.decode_u32(12)
	var text=raw.slice(20,start).get_string_from_utf8()
	var doc=JSON.parse_string(text)
	check(not text.contains("user://") and not text.contains("res://") and not text.contains("avatar.") and not text.contains("birthday"),"no private metadata")
	check(doc.asset.version=="2.0" and not doc.has("cameras") and not doc.has("animations") and not doc.has("skins"),"static model")
	check(raw.decode_u32(start+4)==0x004e4942 and raw.decode_u32(start)+start+8==raw.size(),"embedded buffer")
	for view in doc.bufferViews:
		check(int(view.byteOffset)%4==0 and view.byteOffset+view.byteLength<=doc.buffers[0].byteLength,"aligned data")
	var mask=false
	for tex in doc.images:
		var view=doc.bufferViews[tex.bufferView]
		var offset=start+8+int(view.byteOffset)
		var img=Image.new()
		check(not tex.has("uri") and img.load_png_from_buffer(raw.slice(offset,offset+int(view.byteLength)))==OK,"embedded PNG")
		if tex.name=="Traits du visage":
			mask=img.get_used_rect().size.x>100 and img.get_used_rect().size.y>50
	check(mask,"nonempty face")
	var state=GLTFState.new()
	var reader=GLTFDocument.new()
	check(reader.append_from_buffer(raw,"",state)==OK,"glTF roundtrip")
	var scene=reader.generate_scene(state)
	check(scene!=null,"import 3D")
	if scene:
		var pieces=scene.find_children("*","MeshInstance3D",true,false)
		check(pieces.size()>=8 and pieces.size()==doc.meshes.size(),"complete components")
		scene.free()
	if folder:
		var f=FileAccess.open(folder.path_join(filename+".glb"),FileAccess.WRITE)
		f.store_buffer(raw)
		f.close()
	return doc

func models():
	var share=ui.model_share
	var original=ui.db.people[0].duplicate(true)
	var bridge=Bridge.new()
	ui.go("Partage")
	await shot("model-share")
	press("Modèle 3D (.glb)")
	check(ui.share_tab==6 and share.actor!=null,"model route")
	await shot("model-preview")
	press("Tourner à droite")
	check(share.actor.rotation.y>0.5,"rotating preview")
	press("Revenir de face")
	ui.native=bridge
	press("Enregistrer")
	share.send("share")
	while share.busy: await process_frame
	ui.native=null
	check(bridge.sent.size()==1,"single save")
	if not bridge.sent: return
	var first=bridge.sent[0]
	check(first[0].ends_with(".glb") and first[1]=="model/gltf-binary" and first[3]=="save","MIME and name")
	var doc=validate_glb(first[2],"island")
	check(doc.nodes.any(func(n):return n.name=="Tenue Île"),"clothing")
	check(doc.materials.any(func(m):return m.name=="Monture"),"frames")
	check(doc.materials.filter(func(m):return m.name=="Verres").size()==1,"one active lens")
	ui.native=bridge
	press("Partager")
	ui.native=null
	check(bridge.sent.back()[2]==first[2] and bridge.sent.back()[3]=="share","share same file")
	press("Bras baissés")
	await share.send("save")
	check(share.output!=first[2] and original==ui.db.people[0],"neutral pose, library intact")
	press("Pose du Mii")
	press("Enregistrer")
	ui.navigate_back()
	await process_frame
	await process_frame
	check(ui.share_tab==0 and not share.busy and not share.output,"cancel cleanly")
	var d=ui.demo(5)
	d.merge({"stats":{},"fav":false,"trash":false,"group":"","pose":2,"flip":1,"beard":4,"glasses":3,"shirt":2},true)
	d.outfit.art=ui.D.Outfit.pattern(1)
	d.outfit.hat=2
	d.hair_tone=1
	ui.db.people.append(d)
	ui.selected=1
	ui.db.settings.dark=true
	ui.go("Partage")
	press("Modèle 3D (.glb)")
	await shot("model-night")
	ui.native=bridge
	await share.send("share")
	ui.native=null
	var classic=validate_glb(share.output,"classic")
	check(classic.materials.any(func(m):return m.name=="Motif personnalisé"),"print present")
	check(classic.materials.any(func(m):return m.name=="Lunettes"),"classic glasses")
	check(share.filename("../🌙//")=="Mii-Plaza.glb" and share.filename("Zoé")=="Mii-Zoe.glb","safe filenames")

func run():
	ui=load("res://main.tscn").instantiate()
	root.add_child(ui)
	ui.db.settings.merge({"music":false,"motion":false,"dark":false},true)
	ui.db.people.clear()
	await inspect_file()
	await models()
	ui.go("Accueil")
	ui.soundtrack.stop()
	ui.queue_free()
	await create_timer(0.35).timeout
	print("Model failures: ",failures)
	quit(int(not failures.is_empty()))
