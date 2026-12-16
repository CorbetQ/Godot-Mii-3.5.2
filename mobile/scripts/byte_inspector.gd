extends RefCounted

const Map=preload("res://scripts/byte_map.gd")
const PAGE=32
const Reader=preload("res://scripts/json_viewer.gd")
const JSON_TAB=5
var viewer
var ui
var prefs:
	get: return ui.prefs
var id=-1
var snapshots={}
var external={}
var info
var kind=0
var layer=""
var at=0
var full=false
var holder
var jump
var w
var h

func select(index):
	id=index
	viewer=null
	snapshots.clear()
	external={}
	info=null
	kind=0
	layer=Map.CHAR
	at=49
	full=false

func draw(settings):
	ui=settings.ui
	w=prefs.w
	h=prefs.h
	if viewer and viewer.standalone:
		render()
		return
	if not external and (id<0 or id>=ui.db.people.size() or avatar().trash):
		select(-1)
		for j in ui.db.people.size():
			if not ui.db.people[j].trash:
				select(j)
				break
	if id<0 and not external:
		prefs.badge(prefs.p,"file",w/2-32,96,64)
		prefs.line("Aucun Mii à explorer",187,22,false,0,w,1)
		prefs.line("Choisis un fichier ou crée ton premier Mii.",229,16,true,0,w,1)
		prefs.action("Créer un Mii",298,ui.go.bind("Créer"),true)
		prefs.action("Ouvrir un fichier .miiplaza",364,ui.pick.bind("inspect_file"))
		prefs.action("Ouvrir un .json",430,ui.pick.bind("inspect_json"))
		return
	if info==null: info=Map.D.char_bytes(avatar())
	render()

func avatar():
	return external if external else ui.db.people[id]

func load_file(raw):
	var s=Map.new()
	var d=s.read_file(raw)
	if not d:
		ui.toast("Fichier .miiplaza invalide ou trop volumineux")
		return
	select(-1)
	external=d
	snapshots[Map.FILE_ID]=s
	kind=Map.FILE_ID
	layer=Map.FILE
	at=s.lookup.get("avatar.name",0)
	ui.go("Réglages")

func load_json(raw):
	var next=Reader.new()
	var error=next.open_file(raw)
	if error:
		ui.toast(error)
		return
	viewer=next
	ui.go("Réglages")

func close_json():
	if viewer.back(): return
	viewer=null
	if id<0 and not external: ui.go("Réglages")
	else: render()

func view_bytes(index):
	var qr=viewer.source==Map.DOC
	viewer=null
	kind=1 if qr else Map.FILE_ID
	show(Map.DOC if qr else Map.FILE,index)

func retry():
	snapshots.erase(kind)
	render()

func snapshot(index):
	if not snapshots.has(index):
		var s=Map.new()
		s.capture(avatar(),info,index,ui.native)
		snapshots[index]=s
	return snapshots[index]

func format_tab(index):
	if index==JSON_TAB:
		if viewer: return
		var qr=kind==1
		var bytes=snapshot(1 if qr else Map.FILE_ID)
		var source=Map.DOC if qr else Map.FILE
		if not bytes.data.has(source):
			ui.toast("Impossible de lire ce document")
			return
		viewer=Reader.new()
		viewer.open(bytes,source,at if layer==source else 0)
		render()
		return
	if kind==index and not viewer: return
	viewer=null
	kind=index
	layer=[Map.CHAR,Map.MP,Map.WIRE,Map.WIRE,Map.FILE][index]
	at=0
	render()

func show(which,offset):
	if which==Map.DOC:
		kind=1
		if offset is String: offset=snapshot(1).lookup.get("avatar."+offset,0)
	elif which==Map.CHAR: kind=0
	layer=which
	at=clampi(offset,0,snapshot(kind).data[layer].size()-1)
	render()

func qr_field(path):
	var qr=snapshot(1)
	if path in qr.lookup: show(Map.DOC,qr.lookup[path])
	else: ui.toast("Champ absent du QR Plaza")

func submit(_text=""):
	if not jump.text.is_valid_int() or int(jump.text)<0 or int(jump.text)>=snapshot(kind).data[layer].size():
		ui.toast("Saisis un numéro entre 0 et %d."%(snapshot(kind).data[layer].size()-1))
		return
	show(layer,int(jump.text))

func toggle_qr():
	full=not full
	render()

func save():
	var s=snapshot(kind)
	var name="Mii-"+Map.FORMATS[kind].replace(" / ","-").replace(" ","-")
	if kind==Map.FILE_ID: ui.deliver("Avatar.miiplaza",s.data[Map.FILE],"application/octet-stream","save")
	elif kind==0: ui.deliver(name+".charinfo",info,"application/octet-stream","save")
	elif full: ui.deliver(name+".png",s.png,"image/png","save")
	else: ui.deliver(name+".bin",s.data[layer],"application/octet-stream","save")

func picture(s):
	var image=Image.new()
	if image.load_png_from_buffer(s.png)==OK:
		var side=minf(w,h-169)
		var view=ui.place(holder,TextureRect.new(),(w-side)/2,48,side,side)
		view.texture=ImageTexture.create_from_image(image)
		view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		view.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		view.accessibility_name="QR de "+avatar().name
	ui.label(holder,avatar().name+"  ·  "+Map.FORMATS[kind],0,0,w,40,22,ui.ink)
	ui.btn(holder,"Enregistrer l’image",0,h-106,w,48,save,ui.accent,ui.WHITE)
	ui.btn(holder,"Revenir aux octets",0,h-48,w,48,toggle_qr,ui.card,ui.ink)

func render():
	if is_instance_valid(holder):
		holder.visible=false
		holder.queue_free()
	holder=ui.place(prefs.p,Control.new(),0,0,w,h)
	if viewer and viewer.standalone:
		ui.btn(holder,"‹  Retour",0,0,96,50,close_json,ui.card,ui.ink)
		ui.label(holder,"Document JSON",100,0,w-215,50,18,ui.ink)
		ui.btn(holder,"Exporter",w-111,0,111,50,viewer.save,ui.accent,ui.WHITE)
		viewer.draw(self,holder,62)
		return
	var s=snapshot(kind)
	if full:
		picture(s)
		return
	var d=avatar()
	var pick=ui.btn(holder,"",0,0,w-139,54,ui.pick.bind("inspect_file") if external and not ui.active() else ui.choose_avatar,ui.card)
	pick.accessibility_name="Choisir un Mii, "+d.name
	ui.thumbnail(pick,d,54,52,true)
	ui.label(pick,d.name,59,2,w-227,27,19,ui.ink,true,0)
	ui.label(pick,"Fichier ouvert" if external else "Changer de Mii",59,26,w-224,23,14,prefs.muted,false,0)
	ui.label(pick,"›",w-172,0,29,53,24,ui.ink)
	var see=not s.png.is_empty()
	if viewer:
		ui.btn(holder,"Exporter .json",w-129,0,129,54,viewer.save,ui.accent,ui.WHITE)
	elif s.data.is_empty():
		ui.btn(holder,"Réessayer",w-129,0,129,54,retry,ui.accent,ui.WHITE)
	else:
		ui.btn(holder,"Voir le QR" if see else ("Exporter" if kind in [0,Map.FILE_ID] else "Exporter .bin"),w-129,0,129,54,toggle_qr if see else save,ui.accent,ui.WHITE)
	var order=[0,Map.FILE_ID,JSON_TAB,1,2,3]
	var start_x=0.0
	for j in order.size():
		var tab_id=order[j]
		var title="JSON" if tab_id==JSON_TAB else ("Wii U/3DS" if tab_id==2 else Map.FORMATS[tab_id])
		var width=(w-20)*[0.17,0.15,0.13,0.17,0.21,0.17][j]
		var tab=ui.tab(holder,title,start_x,64,width,43,format_tab.bind(tab_id),tab_id==(JSON_TAB if viewer else kind))
		if tab_id==Map.FILE_ID: tab.accessibility_name="Fichier Mii Plaza"
		start_x+=width+4
	if viewer:
		viewer.draw(self,holder,117)
		return
	var col=(w+6)/4
	if s.data.is_empty():
		prefs.badge(holder,"file",w/2-26,176,52)
		ui.label(holder,"Conversion interrompue",0,239,w,42,21,ui.ink)
		var message=ui.label(holder,s.problem if s.problem else "Ce profil ne peut pas être exporté.",20,283,w-40,94,16,prefs.muted,false)
		message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		ui.btn(holder,"Voir le fichier Mii Plaza",20,390,w-40,48,format_tab.bind(Map.FILE_ID),ui.card,ui.ink)
		return
	var bytes=s.data[layer]
	if kind==0:
		for j in 4:
			var start=[0,16,38,45]
			var active=at>=start[j] and at<[16,38,45,88][j]
			ui.tab(holder,["Identité","Nom","Profil","Visage"][j],col*j,117,col-6,41,show.bind(layer,start[j]),active)
	elif kind==Map.FILE_ID:
		ui.btn(holder,"Ouvrir .miiplaza",0,117,w*0.42-6,41,ui.pick.bind("inspect_file"),prefs.soft,prefs.tint,15)
		var anchors=["avatar.name","avatar.outfit","avatar.hair"]
		for j in 3:
			var width=w*0.58/3
			var b=ui.btn(holder,["Nom","Tenue","Coupe"][j],w*0.42+j*width,117,width-4,41,show.bind(Map.FILE,s.lookup.get(anchors[j],0)),ui.card,ui.ink,14)
			b.disabled=not anchors[j] in s.lookup
	else:
		var keys=s.data.keys()
		col=(w+6)/keys.size()
		for j in keys.size():
			ui.tab(holder,"JSON brut" if keys[j]==Map.DOC else keys[j],j*col,117,col-6,41,show.bind(keys[j],0),layer==keys[j])
	var first=(at/PAGE)*PAGE
	var end=mini(first+PAGE,bytes.size())
	ui.btn(holder,"‹",0,171,44,42,show.bind(layer,first-PAGE),ui.card,ui.ink,24).disabled=first==0
	ui.label(holder,"%d – %d"%[first,end-1],48,169,w-244,24,16,ui.ink)
	ui.label(holder,"%d octets"%bytes.size(),48,191,w-244,23,14,prefs.muted,false)
	ui.btn(holder,"›",w-192,171,44,42,show.bind(layer,end),ui.card,ui.ink,24).disabled=end==bytes.size()
	jump=ui.field(holder,"","N°",w-136,171,73,func(_x):pass,6)
	jump.add_theme_constant_override("minimum_character_width",2)
	jump.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_NUMBER
	jump.size.x=73
	jump.accessibility_name="Numéro d’octet, de 0 à %d"%(bytes.size()-1)
	jump.text_submitted.connect(submit)
	ui.btn(holder,"Aller",w-56,171,56,42,submit,ui.card,ui.ink,15)
	var detail=s.describe(layer,at)
	var step=48+minf(13,prefs.extra/6)
	col=(w+6)/8
	for i in range(first,end):
		var same=i>=detail[2] and i<=detail[3]
		var bg=ui.accent if i==at else (prefs.soft if same else ui.card)
		var fg=ui.WHITE if i==at else (prefs.tint if same else ui.ink)
		var b=ui.btn(holder,"%02X"%bytes[i],(i%8)*col,225+((i-first)/8)*step,col-6,step-6,show.bind(layer,i),bg,fg,17,10)
		b.accessibility_name="Octet %d, hexadécimal %02X, décimal %d"%[i,bytes[i],bytes[i]]
		if i==at:
			ui.panel(b,(col-23)/2,step-12,17,3,ui.WHITE,2)
			b.accessibility_name+=", sélectionné"
	var y=225+step*4+5
	ui.panel(holder,0,y,w,h-y,ui.card,18,3,1)
	ui.label(holder,"N° %d    ·    0x%02X    ·    %d    ·    %s"%[at,bytes[at],bytes[at],Map.binary(bytes[at])],14,y+5,w-28,28,16,prefs.tint,true,0)
	var swatch=layer==Map.CHAR and at in Map.PALETTES
	if swatch:
		var color=Map.PALETTES[at][bytes[at]]
		ui.panel(holder,w-45,y+35,28,28,color,14,0,1)
		detail[1]+="   #"+color.to_upper()
	ui.label(holder,detail[0],14,y+34,w-62 if swatch else w-28,29,20,ui.ink,true,0)
	var body=ui.label(holder,detail[1],14,y+65,w-28,h-y-117,15,prefs.muted,false,0)
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var size=16 if ui.reading else 15
	body.add_theme_font_size_override("font_size",size)
	while size>13 and body.get_line_count()>body.get_visible_line_count():
		size-=1
		body.add_theme_font_size_override("font_size",size)
	body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	ui.btn(holder,"‹",10,h-49,49,41,show.bind(layer,at-1),prefs.soft,prefs.tint,22).disabled=at==0
	ui.btn(holder,"›",w-59,h-49,49,41,show.bind(layer,at+1),prefs.soft,prefs.tint,22).disabled=at==bytes.size()-1
	if kind==Map.FILE_ID and not detail[4]:
		ui.btn(holder,"Voir dans QR Plaza  ›",67,h-49,w-134,41,qr_field.bind(detail[0]),prefs.soft,prefs.tint,15)
	elif detail[4]:
		ui.btn(holder,"Voir dans "+detail[4]+"  ›",67,h-49,w-134,41,show.bind(detail[4],detail[5]),prefs.soft,prefs.tint,15)
	else:
		ui.label(holder,"Hexa  ·  Décimal  ·  Binaire",63,h-49,w-126,41,14,prefs.muted,false)
