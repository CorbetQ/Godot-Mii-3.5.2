extends "res://scripts/plaza_module.gd"
var code=false
var direct=false
var look={}
var incoming=false

func draw(app):
	prepare(app)
	var avatar=ui.closet.avatar
	if incoming:
		var model=person.duplicate(true)
		model.merge(look,true)
		preview(model,84,h-313)
		title("Tenue reçue   ·   "+("Collection Île" if look.outfit.island_top else Data.Outfit.TOPS[look.shirt]),h-218,19)
		button("Ajouter à mes tenues",h-146,accept,true)
		button("Annuler",h-79,back)
		return
	if code and ui.native:
		var shared=Data.Outfit.snapshot(avatar)
		shared.outfit=Data.Outfit.portable(shared.outfit)
		var packed=JSON.stringify(shared).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
		var png=ui.native.makeqr("LOOK1:"+Marshalls.raw_to_base64(packed))
		var image=Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(png))==OK:
			ui.draw_qr(p,image,16,101,w-32,w-32)
			title("Dans Partage, choisis Lire un QR.",h-219)
			button("Enregistrer le QR",h-146,ui.deliver.bind("Tenue.png",image.save_png_to_buffer(),"image/png","save"),true)
		button("Retour à la couture",h-78,toggle)
		return
	if avatar.outfit.island_top:
		preview(avatar,86,h-350)
		title("Collection Île",h-239,20)
		row(["Imprimés","QR de la tenue"],h-174,action)
		button("Retour au dressing",h-69,ui.go.bind("Dressing"),true)
		return
	preview(avatar,86,h-475)
	title("Manches",h-378,17)
	row(["Original","Courtes","Longues"],h-335,alter.bind("sleeve"),avatar.outfit.sleeve)
	title("Col",h-285,17)
	row(["Original","Contrasté","Montant"],h-243,alter.bind("collar"),avatar.outfit.collar)
	row(["Image → motif","QR de la tenue"],h-174,action)
	title("Motif de 12 × 12 pixels, quatre couleurs",h-125,14)
	button("Retour au dressing",h-69,ui.go.bind("Dressing"),true)

func accept():
	if look in ui.db.looks: return ui.toast("Tenue déjà enregistrée")
	if ui.db.looks.size()>=Data.Outfit.MAX_SAVED: return ui.toast("Mes tenues est plein")
	ui.db.looks.push_front(look)
	if not ui.save():
		ui.db.looks.pop_front()
		ui.soundtrack.sfx.event("failure")
		return
	ui.soundtrack.sfx.event("success")
	back()
	ui.toast("Ajoutée dans Mes tenues")

func back():
	if code: return toggle()
	# From the tool finder, a pristine fitting can close immediately.
	# Edited clothes still go through the Dressing to apply or cancel.
	if direct and not incoming and ui.closet.avatar==ui.a: return ui.closet.finish(false)
	ui.go("Partage" if incoming else "Dressing")

func leave():
	direct=false
	code=false
	incoming=false
	look={}

func toggle():
	code=not code
	refresh()

func action(i):
	if i: toggle()
	elif ui.closet.avatar.outfit.island_top: ui.modules.Style.open_collection(4)
	else: ui.pick("extra_fabric")

func alter(value,k):
	ui.closet.remember()
	ui.closet.avatar.outfit[k]=value
	refresh()

static func motif(image,outfit):
	var side=mini(image.get_width(),image.get_height())
	var img=image.get_region(Rect2i((image.get_width()-side)/2,(image.get_height()-side)/2,side,side))
	img.resize(12,12,Image.INTERPOLATE_LANCZOS)
	var palette=[img.get_pixel(6,6)]
	for i in 3:
		var best=palette[0]
		var score=-1
		for j in 144:
			var c=img.get_pixel(j%12,j/12)
			var delta=INF
			if c.a<0.4: continue
			for base in palette: delta=minf(delta,dist(c,base))
			if delta>score:
				score=delta
				best=c
		palette.append(best)
	for i in 4: outfit["ink"+str(i+1)]=palette[i].to_html(false)
	outfit.art=""
	for i in 144:
		var c=img.get_pixel(i%12,i/12)
		var k=0
		for j in 4:
			if dist(c,palette[j])<dist(c,palette[k]): k=j
		outfit.art+="0" if c.a<0.4 else str(k+1)

static func dist(c,b):
	return Vector3(c.r-b.r,c.g-b.g,c.b-b.b).length_squared()

func receive(kind,value):
	if kind!="extra_fabric" or incoming: return
	var image=Image.new()
	var bytes=Marshalls.base64_to_raw(value)
	if image.load_png_from_buffer(bytes)!=OK and image.load_jpg_from_buffer(bytes)!=OK: return ui.toast("Image illisible")
	ui.closet.remember()
	motif(image,ui.closet.avatar.outfit)
	ui.closet.section=3
	ui.closet.patterns=false
	ui.closet.dye=""
	back()
