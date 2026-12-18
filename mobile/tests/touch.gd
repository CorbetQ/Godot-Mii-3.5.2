extends SceneTree
# Drive the same Control event paths used by single-finger touch emulation.
var app
var failures=[]
var captures

# Android hosts the real codec, tested against QR fixtures in LegacyTest.
# Exercise its Godot boundary and outgoing intent arguments with a tiny PNG.
class ShareBridge:
	var info
	var basic
	var sent=[]
	var calls=0
	func navigationtheme(_dark,_background): pass
	func switchqr(base,expanded):
		basic=Marshalls.base64_to_raw(base)
		return consoleqr(expanded)
	func consoleqr(payload):
		calls+=1
		info=Marshalls.base64_to_raw(payload)
		var image=Image.create(8,8,false,Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		var png=Marshalls.raw_to_base64(image.save_png_to_buffer())
		return png+":"+png
	func deliver(filename,mime,payload,op):
		sent.append([filename,mime,Marshalls.base64_to_raw(payload),op])

func _initialize():
	if OS.get_environment("PLAZA_TEST")!="1":
		quit(2)
		return
	captures=OS.get_environment("PLAZA_CAPTURES")
	run.call_deferred()

func verify(ok,message):
	if not ok:
		failures.append(message)
		printerr(message)

func tap(target):
	var match_node
	for node in app.page.find_children("*","Control",true,false):
		if not (node is Button or node is Label) or node.text!=target or not node.is_visible_in_tree(): continue
		var b=node if node is Button else node.get_parent()
		if b is Button and not b.disabled:
			match_node=b
			break
	if not match_node:
		verify(false,"Missing button "+target+" on "+app.route)
		return
	var point=match_node.get_global_rect().get_center()
	var motion=InputEventMouseMotion.new()
	motion.position=point
	Input.parse_input_event(motion)
	await process_frame
	for state in [true,false]:
		var click=InputEventMouseButton.new()
		click.position=point
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=state
		Input.parse_input_event(click)
		await process_frame
	await process_frame

func shot(file):
	if not captures: return
	while app.baking: await process_frame
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(file+".png"))

func run():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await tap("Animations")
	var show=app.performance
	verify(app.route=="Animations" and show.player.repeat,"animation gallery")
	await tap("Clin d’œil")
	await tap("Pause")
	verify(show.index==1 and show.player.paused,"pause wink")
	show.timeline.value=0.4
	await shot("clin-oeil")
	await tap("× 0,5")
	verify(show.player.speed==0.5,"half speed")
	await tap("Lire")
	await tap("Victoire")
	show.timeline.value=0.42
	await tap("Figer pour la photo")
	verify(app.route=="Studio photo" and app.cast[0].clip==6 and is_equal_approx(app.cast[0].phase,0.42),"pose for photo")
	await shot("victoire")
	await tap("Animer")
	verify(show.player.paused and show.index==6,"resume frozen pose")
	app.navigate_back()
	app.navigate_back()
	await tap("Atelier")
	verify(app.route=="Atelier" and app.a==app.starter(4),"edit featured Mii")
	app.navigate_back()
	await tap("Enregistrer le brouillon")
	await tap("Dressing")
	verify(app.route=="Dressing","shortcut")
	var closet=app.closet
	await tap("›")
	await tap("Atelier")
	verify(closet.avatar.get("shirt")==7,"second page")
	await tap("Tourner")
	await shot("profil-tenue")
	await tap("Tourner")
	await tap("Tourner")
	await tap("Tourner")
	await tap("Motif")
	await tap("Modèles de motif")
	await tap("Étoile")
	await shot("etoile")
	await tap("Looks")
	await tap("Mémoriser")
	verify(app.db.looks.size()==1,"store outfit")
	await shot("mes-tenues")
	await tap("Appliquer la tenue")
	verify(app.route=="Atelier","apply")
	await tap("Enregistrer")
	verify(app.route=="Bibliothèque" and app.active().size()==1,"save Mii")
	app.new_avatar()
	app.write_text("Lou","name")
	app.go("Accueil")
	await tap("Dressing")
	verify(closet.quick_entry,"saved looks from the home shortcut")
	await tap("Mes tenues")
	await tap("Tenue 1")
	await tap("Appliquer la tenue")
	await tap("Enregistrer")
	verify(app.active().size()==2 and app.db.people[1].shirt==7 and app.db.people[1].outfit.art==app.D.Outfit.pattern(1),"reuse on second Mii")
	app.go("Partage")
	await tap("›")
	verify(app.selected==0 and app.route=="Partage","change shared Mii")
	await shot("partage")
	await tap("QR Mii Plaza")
	verify(app.share_tab==2,"display QR")
	await tap("Retour")
	verify(app.share_tab==0,"return from QR")
	var original=app.current().duplicate(true)
	var bridge=ShareBridge.new()
	app.native=bridge
	await tap("Convertir vers Wii U / 3DS")
	verify(app.share_tab==3,"console preview")
	await tap("Féminin")
	await tap("Générer le QR")
	verify(app.share_tab==4 and bridge.info!=null and bridge.info[40]==1,"console gender")
	verify(app.current()==original,"conversion is non-destructive")
	for i in 4: await process_frame
	var card_image=Image.new()
	verify(card_image.load_png_from_buffer(app.qr_bytes)==OK and card_image.get_size()==Vector2i(840,1740),"portrait card")
	await tap("Partager")
	verify(bridge.sent==[["Carte-Mii.png","image/png",app.qr_bytes,"share"]],"share the full card")
	bridge.sent.clear()
	await tap("QR simple")
	app.refresh_size()
	verify(bridge.calls==1,"same QR after resize")
	await tap("Enregistrer")
	await tap("Partager")
	verify(bridge.sent==[["Mii-WiiU-3DS.png","image/png",app.qr_bytes,"save"],
		["Mii-WiiU-3DS.png","image/png",app.qr_bytes,"share"]],"save and send displayed code")
	await tap("Retour")
	verify(app.share_tab==3 and app.qr_bytes.is_empty(),"return to conversion")
	app.navigate_back()
	verify(app.share_tab==0,"back to sharing")
	bridge.sent.clear()
	await tap("QR Nintendo Switch 2")
	verify(app.share_tab==3 and app.console_switch2,"Switch 2 preview")
	await tap("Féminin")
	await tap("Générer le QR")
	for i in 4: await process_frame
	verify(app.share_tab==4 and bridge.basic!=null and bridge.basic[40]==1 and bridge.info[40]==1,"Switch 2 gender")
	verify(card_image.load_png_from_buffer(app.qr_bytes)==OK and card_image.get_size()==Vector2i(1680,900),"landscape card")
	await tap("Partager")
	verify(bridge.sent==[["Carte-Mii-Switch-2.png","image/png",app.qr_bytes,"share"]],"share Switch 2 card")
	bridge.sent.clear()
	await tap("QR simple")
	await tap("Enregistrer")
	verify(bridge.sent==[["Mii-Switch-2.png","image/png",app.qr_bytes,"save"]] and bridge.calls==2,"save Switch 2 QR")
	app.navigate_back()
	app.navigate_back()
	app.native=null
	app.received("switch2",Marshalls.raw_to_base64(bridge.info))
	verify(app.route=="Importation" and app.import_system=="Nintendo Switch 2" and app.pending.name==original.name,"Switch 2 import preview")
	await tap("Annuler")
	verify(app.current()==original,"Switch 2 cancel")
	await tap("Recevoir")
	verify(app.share_tab==1,"receive tab")
	await tap("Envoyer")
	verify(app.share_tab==0,"send tab")
	app.native=bridge
	await tap("Consoles")
	await tap("Ouvrir la fiche")
	await tap("Suivant")
	await tap("Suivant")
	verify(app.link.step==2 and app.share_tab==5,"Wii guide hair")
	await tap("Fiche texte")
	verify(bridge.sent.back()[0]=="Fiche-Mii-Wii.txt" and bridge.sent.back()[2].get_string_from_utf8().contains("10. Grain de beauté"),"save complete guide")
	await tap("Retour")
	verify(app.link.step==1,"back one step")
	await tap("Consoles")
	await tap("Féminin")
	for dest in ["3DS","Switch 2","Wii U"]:
		await tap(dest)
		await tap("Afficher le QR")
		verify(app.share_tab==4 and app.console_switch2==(dest=="Switch 2"),"QR "+dest)
		await tap("Retour")
		verify(app.share_tab==5 and app.console_gender==1 and app.link.TARGETS[app.link.target]==dest,"QR back "+dest)
	await tap("Switch")
	await tap("Ouvrir la fiche")
	verify(app.link.step==0 and app.link.target==2,"Switch guide")
	for i in 9: await tap("Suivant")
	await tap("Terminer")
	verify(app.link.step==-1 and app.current()==original,"original retained")
	app.native=null
	app.go("Studio photo")
	await tap("Décors")
	await tap("Ville")
	verify(app.scene_id==2,"select 3D city")
	await shot("decors")
	await tap("Effets")
	await tap("Chaud")
	verify(app.effect==1,"photo effect")
	await shot("effets")
	await tap("Personnages")
	await tap("+ Ajouter")
	verify(not app.photo_tools.results.is_empty(),"studio chooser")
	if app.photo_tools.results: await tap(app.photo_tools.results[0].name)
	verify(app.cast.size()==2,"group photo")
	app.go("Accueil")
	await tap("Réglages")
	await tap("Mises à jour")
	verify(app.route=="Mises à jour","updates screen")
	app.navigate_back()
	verify(app.route=="Réglages","updates back")
	await tap("Animations auto")
	verify(not app.db.settings.motion and not app.Store.load_db().settings.motion,"reduced motion")
	await tap("Thème nocturne")
	await tap("Accueil")
	await tap("Dressing")
	await shot("dressing-nuit")
	verify(app.dark and app.route=="Dressing","night mode")
	print("Touch failures: ",failures)
	app.soundtrack.stop()
	app.queue_free()
	await process_frame
	await create_timer(0.65).timeout
	quit(0 if failures.is_empty() else 1)
