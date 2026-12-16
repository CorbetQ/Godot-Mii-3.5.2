extends "res://scripts/plaza_module.gd"
const OPTIONS={
	"layer":["Sans veste","Ouverte","Fermée"],
	"weave":["Coton","Jean","Laine","Cuir"],"lift":["Fine","Épaisse","Plateforme"]}
const COLORS=["202632","fff8ea","cf3145","f39350","fbc753","3d9b73","4bc5c6","3467ae","9d70cb","b47758"]
const Pieces=preload("res://scripts/adornments.gd")
const Local=preload("res://scripts/local_piece.gd")
const SLOTS=["hat","neck","bag"]
# Each shelf holds four choices. Removal stays available on every page.
const HEAD_ORDER=[1,2,3,15,4,5,6,7,8,9,10,11,12,13,14,16]
const HATS=Data.Outfit.ACCESSORIES.hat+Data.Outfit.LEGACY
var from_dressing=false
var adjusting=false
var adjusting_drag=false
const LABELS=["Tête","Cou","Dos"]
const DYES=["242338","fff5da","de385a","fa9550","ffc534","259776","23b7c8","3566d6","9759c3","f59ac5"]
const DYE_NAMES=["Encre","Crème","Framboise","Orange","Miel","Menthe","Turquoise","Bleu","Violet","Rose"]
var category=0
var shelf=0
var edging=false
var look
var actor
var index=0
var ink=1
var turning=0.0
var rack
var dye="outer"
var stamp
var painting=false
var last_pixel=-1

func draw(app):
	prepare(app)
	look=ui.closet.avatar
	if look.is_empty(): return ui.go.call_deferred("Accueil")
	var ph=h-468
	ui.paint(p,"portrait_stage",16,78,w-32,ph)
	scene=ui.stage(p,16,78,w-32,ph)
	actor=scene.put(look,(w-32)/2,ph,ph*0.9,turning if index!=2 else 0.0)
	if index==4 and category==0:
		scene.fit_portrait(actor,true)
	else: scene.fit_full_body(actor,13)
	scene.mouse_filter=Control.MOUSE_FILTER_STOP
	scene.gui_input.connect(gesture)
	var y=h-375
	if index==5: return show_collection(y)
	if index==4: return accessories(y)
	row(["Couches","Matières","Peindre","Armoire"],y,section,index)
	if index==0:
		if look.outfit.island_top: button("Collection Île   ·   Changer de tenue",y+56,open_collection)
		else: selection("layer",y+56)
		for i in 3:
			var key=SLOTS[i]
			var label=HATS[Data.Outfit.head_id(look)] if i==0 else Data.Outfit.ACCESSORIES[key][look.outfit[key]]
			var b=button("",y+110+i*51,open_rack.bind(i),false,16,w-32,45)
			b.accessibility_name=LABELS[i]+", "+label
			ui.panel(b,14,14,17,17,Pieces.dye(look.outfit,key,Data.Outfit.head_id(look),Data.Outfit.top(look)).to_html(false),9,0,1)
			ui.label(b,LABELS[i],43,0,70,45,16,ui.ink,true,0)
			ui.label(b,label+"    ›",120,0,w-172,45,16,ui.ink,false,2)
		button("Collection Île   ›",y+264,open_collection,true,16,(w-40)/2,43)
		button("Mon objet 3D   ›" if look.outfit.model else "Importer un GLB",y+264,open_rack.bind(3),false,(w+8)/2,(w-40)/2,43)
	elif index in [1,2] and look.outfit.island_top:
		title("Cette tenue utilise ses propres textures.",y+85,17)
		button("Choisir un imprimé",y+146,open_collection.bind(4),true)
		button("Reprendre la tenue Plaza",y+208,classic_clothes)
	elif index==1:
		selection("weave",y+58)
		title("Épaisseur de la semelle",y+108,15)
		selection("lift",y+153)
		row(["Veste et sac","Lacets","Semelle"],y+208,set_dye,["outer","lace","sole"].find(dye))
		var step=(w-12)/10.0
		for i in 10:
			var b=ui.btn(p,"✓" if look.outfit[dye]==COLORS[i] else "",6+step*i,y+262,step-0.6,42,color.bind(i),COLORS[i],ui.WHITE,17,14)
			b.accessibility_name="Teinte "+str(i+1)
	elif index==2:
		var jersey=actor.chest.get_node("Jersey")
		var cam=scene.vp.get_child(0)
		var center=jersey.to_global(Vector3(0,0.68,0))
		cam.position.x=center.x
		cam.position.y=center.y
		cam.size=jersey.global_transform.basis.y.length()*0.55
		stamp=jersey
		title("Dessine sur le torse",y+59,21)
		title("Le motif suit le volume du vêtement.",y+102,15)
		var step=(w-24)/5
		for i in 5:
			var b=ui.btn(p,"Gomme" if i==0 else ("✓" if ink==i else ""),16+step*i,y+159,step-8,56,set_ink.bind(i),look.outfit["ink"+str(i)] if i else ui.card,ui.ink)
			b.accessibility_name="Gomme" if i==0 else "Encre "+str(i)
			if ink==i: ui.highlight(b)
		button("Annuler le trait",y+238,revert).disabled=ui.closet.stack.is_empty()
	else:
		var id=ui.edit_id
		if id<0:
			title("Enregistre le Mii pour créer son armoire.",y+113,16)
			button("Mes tenues partagées",y+196,back,true)
		else:
			var d=ui.db.people[id]
			rack=d.get("closet",[])
			title("Armoire de "+d.name+"    ·    %d / 6"%rack.size(),y+55,19)
			for i in 6:
				var pos_y=y+110+int(i/3)*63
				var step=(w-24)/3
				var b=button("Porter "+str(i+1) if i<rack.size() else "Libre",pos_y,wear.bind(i),false,16+step*(i%3),step-8,54)
				b.disabled=i>=rack.size()
				if i<rack.size(): ui.panel(b,14,43,b.size.x-28,5,rack[i].outfit.top,2)
			button("Ranger",y+250,store,true,16,(w-40)/2).disabled=rack.size()>=6
			button("Retirer la dernière",y+250,remove,false,(w+8)/2,(w-40)/2).disabled=rack.is_empty()
	button("Dressing",h-62,back,true,16,(w-40)/2)
	button("Couture et QR",h-62,ui.go.bind("Couture"),false,(w+8)/2,(w-40)/2)

func selection(k,y):
	row(OPTIONS[k],y,alter.bind(k),look.outfit[k])

func section(i):
	index=i
	refresh()

func set_dye(i):
	dye=["outer","lace","sole"][i]
	refresh()

func color(i):
	ui.closet.remember()
	look.outfit[dye]=COLORS[i]
	refresh()

func alter(i,k):
	if k=="hat" and i==Data.Outfit.head_id(look): return
	ui.closet.remember()
	if k=="hat": Data.Outfit.set_head(look,i)
	else: look.outfit[k]=i
	refresh()

func set_ink(i):
	ink=i
	refresh()

func gesture(e):
	if index!=2 or look.outfit.island_top:
		if e is InputEventScreenDrag or (e is InputEventMouseMotion and e.button_mask&1):
			turning=wrapf(turning+e.relative.x*0.014,-PI,PI)
			actor.rotation.y=turning
		return
	if e is InputEventMouseButton:
		painting=e.pressed
		last_pixel=-1
	elif not e is InputEventMouseMotion or not (e.button_mask&1): return
	if not painting: return
	var camera=scene.vp.get_child(0)
	var local=stamp.to_local(camera.project_ray_origin(e.position*Vector2(scene.vp.size)/scene.size))
	var uv=Vector2(local.x+0.161,0.841-local.y)/0.322
	if not Rect2(0,0,1,1).has_point(uv): return
	var target=int(uv.x*12)+int(uv.y*12)*12
	if target==last_pixel: return
	if last_pixel<0: ui.closet.remember()
	last_pixel=target
	var art=look.outfit.art if look.outfit.art else "0".repeat(144)
	art[target]=str(ink)
	look.outfit.art=art
	var old=stamp.get_node_or_null("Print")
	if old:
		stamp.remove_child(old)
		old.queue_free()
	Data.Outfit.stamp(stamp,look)

func revert():
	if ui.closet.stack:
		ui.closet.redo.append(look.duplicate(true))
		ui.closet.avatar=ui.closet.stack.pop_back()
		ui.closet.sync_pages()
		if index==4 and not category:
			var selected=Data.Outfit.head_id(ui.closet.avatar)
			if selected: shelf=HEAD_ORDER.find(selected)/4
		refresh()

func wear(i):
	ui.closet.remember()
	look.merge(rack[i].duplicate(true),true)
	ui.closet.sync_pages()
	refresh()

func store():
	var outfit=Data.Outfit.snapshot(look)
	if outfit in rack: return ui.toast("Déjà dans cette armoire")
	commit(rack+[outfit])

func remove():
	ui.hub.confirm("Retirer cette tenue ?","La tenue portée ne changera pas.","Retirer",commit.bind(rack.slice(0,-1)))

func commit(items):
	var person_data=ui.db.people[ui.edit_id]
	person_data.closet=items
	if not Store.save(ui.db):
		person_data.closet=rack
		return ui.toast("Écriture impossible")
	refresh()

func back():
	if adjusting:
		adjusting=false
		refresh()
	elif index==4 and not from_dressing:
		turning=0.0
		section(0)
	else: ui.go("Dressing")

func leave():
	if ui.closet.avatar: ui.closet.sync_pages()
	from_dressing=false
	adjusting=false
	adjusting_drag=false
	index=0
	category=0
	shelf=0
	edging=false
	turning=0.0
	look=null
	rack=null

func open_head():
	look=ui.closet.avatar
	from_dressing=true
	open_rack(0)

func open_rack(id):
	adjusting=false
	category=id
	edging=false
	shelf=int(look.outfit[SLOTS[id]]/4) if id<3 else 0
	if not id: shelf=maxi(0,HEAD_ORDER.find(Data.Outfit.head_id(look)))/4
	turning=PI if id==2 or (id==3 and look.outfit.anchor==2) else 0.0
	index=4
	ui.go("Style")

func reverse_view():
	turning=0.0 if cos(turning)<0 else PI
	refresh()

func accessories(y):
	var o=look.outfit
	var spin=button("Face" if cos(turning)<0 else "Dos",90,reverse_view,false,w-94,66,42)
	spin.accessibility_name="Voir le Mii de face" if cos(turning)<0 else "Voir le Mii de dos"
	button("Annuler",90,revert,false,26,81,42).disabled=ui.closet.stack.is_empty()
	row(LABELS+["Perso"],y,open_rack,category)
	if category==0 and adjusting and Data.Outfit.head_id(look):
		head_fit(y)
		return
	adjusting=false
	if category==3: custom_piece(y)
	else:
		var key=SLOTS[category]
		var names=HATS if category==0 else Data.Outfit.ACCESSORIES[key]
		var current=Data.Outfit.head_id(look) if category==0 else o[key]
		if category==0:
			button("Retirer",y-68,alter.bind(0,"hat"),false,26,81,42).disabled=not current
			button("Ajuster",y-68,toggle_fit,true,w-108,80,42).disabled=not current
		var pages=HEAD_ORDER.size()/4 if category==0 else ceili(names.size()/4.0)
		title(["Coiffes","Tour de cou","Sacs et ailes"][category]+"    ·    %d / %d"%[shelf+1,pages],y+51,17)
		for i in 2:
			var b=button(["‹","›"][i],y+52,flip_page.bind(2*i-1,pages),false,16 if i==0 else w-62,46,42)
			b.accessibility_name="Précédents" if i==0 else "Suivants"
		var span=(w-24)/4
		for i in 4:
			var id=HEAD_ORDER[shelf*4+i] if category==0 else shelf*4+i
			var b=button("",y+102,alter.bind(id,key),false,16+span*i,span-8,94)
			b.accessibility_name=names[id]
			if id==current:
				ui.highlight(b)
				b.accessibility_description="Sélectionné"
			if id==0: ui.label(b,"×",0,1,b.size.x,64,32,ui.ink)
			else:
				var mini_view=ui.stage(b,4,4,b.size.x-8,60)
				var pivot=Node3D.new()
				mini_view.vp.add_child(pivot)
				var sample=o.duplicate()
				sample[key]=id
				if not category:
					for k in Data.Outfit.FIT: sample[k]=Data.Outfit.DEFAULT[k]
				Pieces.attach(actor,pivot,sample,key,id if not category else 0,Data.Outfit.top(look))
				pivot.rotation=Vector3(0.13,PI-0.18 if key=="bag" and id!=2 else -0.19,0)
				mini_view.fit_full_body(pivot,4)
				mini_view.vp.render_target_update_mode=SubViewport.UPDATE_ONCE
			ui.label(b,names[id],1,63,b.size.x-2,28,14,ui.ink)
		row(["Couleur","Détails","Auto"],y+205,select_dye,int(edging))
		var pitch=(w-16)/10.0
		for i in 10:
			var c=DYES[i]
			var check=o[dye_key()]==c
			var b=ui.btn(p,"✓" if check else "",8+i*pitch,y+262,pitch-1,42,apply_dye.bind(c),c,ui.legible_on(c),19,20)
			b.accessibility_name=DYE_NAMES[i]
			if check: b.accessibility_description="Sélectionné"
	button("Style +",h-62,show_style,false,16,(w-40)/2)
	button("Dressing",h-62,ui.go.bind("Dressing"),true,(w+8)/2,(w-40)/2)

func show_style():
	from_dressing=false
	turning=0.0
	section(0)

func toggle_fit():
	adjusting=not adjusting
	refresh()

func head_fit(y):
	title(HATS[Data.Outfit.head_id(look)]+"    ·    Ajustement",y+56,18)
	for i in 3:
		var key=Data.Outfit.FIT[i]
		var shift=[80,-25,-20][i]
		var control=slider(["Taille (%)","Hauteur","Profondeur"][i],y+107+i*50,look.outfit[key]+shift,shift,Data.Outfit.PARTS[key]+shift,change_fit.bind(key,shift))
		control.drag_started.connect(start_fit)
		control.drag_ended.connect(end_fit)
	button("Réinitialiser",y+265,reset_fit,false,16,(w-40)/2,45)
	button("Terminé",y+265,toggle_fit,true,(w+8)/2,(w-40)/2,45)
	button("Dressing",h-62,ui.go.bind("Dressing"))

func start_fit():
	adjusting_drag=true
	ui.closet.remember()

func end_fit(_changed):
	adjusting_drag=false
	refresh()

func change_fit(value,key,shift):
	if not adjusting_drag: ui.closet.remember()
	look.outfit[key]=value-shift
	Pieces.Headwear.fit(actor.head.get_node("Piece_hat"),look.outfit)

func reset_fit():
	ui.closet.remember()
	for key in Data.Outfit.FIT: look.outfit[key]=Data.Outfit.DEFAULT[key]
	refresh()

func flip_page(delta,pages):
	shelf=posmod(shelf+delta,pages)
	refresh()

func select_dye(id):
	if id==2: return apply_dye("")
	edging=id==1
	refresh()

func dye_key():
	return ("hat_edge_dye" if not category else "edge_dye") if edging else SLOTS[category]+"_dye"

func apply_dye(c):
	if look.outfit[dye_key()]==c: return
	ui.closet.remember()
	look.outfit[dye_key()]=c
	refresh()

func custom_piece(y):
	var o=look.outfit
	if not o.model:
		title("Ton propre accessoire",y+74,21)
		title("GLB statique  ·  5 Mo  ·  20 000 triangles maximum",y+117,15)
		title("Couleurs unies ou textures PNG intégrées",y+147,14)
		button("Importer un fichier .glb",y+197,ui.pick.bind("extra_piece"),true,32,w-64,51)
		if DirAccess.dir_exists_absolute(Local.DIR) and DirAccess.get_files_at(Local.DIR).size():
			button("Nettoyer les objets inutilisés",y+260,clean_prompt,false,32,w-64,43)
		else: title("Le modèle reste sur cet appareil.",y+258,14)
		return
	row(["Sur la tête","Devant","Au dos"],y+54,anchor_piece,o.anchor)
	for i in 4:
		var name=Data.Outfit.LOCAL[i+2]
		var offset=[25,-50,-50,-180][i]
		var control=slider(["Taille (%)","Hauteur","Profondeur","Rotation (°)"][i],y+101+i*40,o[name]+offset,offset,Data.Outfit.PARTS[name]+offset,change_offset.bind(name,offset))
		control.drag_started.connect(ui.closet.remember)
		control.drag_ended.connect(func(changed):
			if changed: refresh())
	if Local.exists(o.model):
		button("Remplacer",y+264,ui.pick.bind("extra_piece"),false,16,(w-40)/2,42)
	else: button("Réimporter",y+264,ui.pick.bind("extra_piece"),true,16,(w-40)/2,42)
	button("Retirer",y+264,remove_piece,false,(w+8)/2,(w-40)/2,42)

func receive(kind,value):
	if kind!="extra_piece" or index!=4 or category!=3: return
	var id=Local.install(Marshalls.base64_to_raw(value))
	if id.is_empty(): return ui.toast("GLB incompatible ou trop volumineux")
	ui.closet.remember()
	look.outfit.model=id
	refresh()

func change_offset(value,key,offset):
	adjust_piece(value-offset,key)

func adjust_piece(value,key):
	look.outfit[key]=value
	Local.fit(actor,look.outfit)
	scene.fit_full_body(actor,13)

func anchor_piece(id):
	ui.closet.remember()
	look.outfit.anchor=id
	turning=PI if id==2 else 0.0
	refresh()

func remove_piece():
	ui.closet.remember()
	for key in Data.Outfit.LOCAL: look.outfit[key]=Data.Outfit.DEFAULT[key]
	refresh()


func clean_prompt():
	ui.hub.confirm("Nettoyer les objets ?","Seules les copies locales sans tenue associée seront effacées. Tes fichiers d’origine sont conservés.","Nettoyer",clean_storage)

func clean_storage():
	# Protect the library, saved looks, draft and active fitting history.
	var keep=JSON.stringify([ui.db,ui.a,ui.history,ui.future,look,ui.closet.stack,ui.closet.redo])
	if FileAccess.file_exists(Store.RECOVERY): keep+=FileAccess.get_file_as_string(Store.RECOVERY)
	var removed=Local.clean(keep)
	refresh()
	ui.toast("Objets supprimés · "+str(removed) if removed else "Aucun objet inutilisé")

const Clothes=preload("res://scripts/island_clothes.gd")
var island_slot=0
var island_page=0

func open_collection(slot=0):
	island_slot=slot
	var current=ui.closet.avatar.outfit[Clothes.KEYS[slot]]
	island_page=maxi(0,current-(0 if slot==4 else 1))/6
	index=5
	ui.go("Style")

func show_collection(y):
	var o=look.outfit
	var prints=island_slot==4
	var count=18 if prints else Clothes.TITLES[island_slot].size()
	var pages=ceili(count/6.0)
	var spin=button("Face" if cos(turning)<0 else "Dos",90,reverse_view,false,w-94,66,42)
	spin.accessibility_name="Changer de côté"
	button("Annuler",90,revert,false,26,81,42).disabled=ui.closet.stack.is_empty()
	row(["Hauts","Bas","Pieds","Tenues","Motifs"],y,open_collection,island_slot)
	title(Clothes.CATEGORIES[island_slot]+"    ·    %d / %d"%[island_page+1,pages],y+53,17)
	for i in 2:
		var b=button(["‹","›"][i],y+52,collection_page.bind(2*i-1,pages),false,16 if i==0 else w-62,46,42)
		b.accessibility_name="Précédents" if i==0 else "Suivants"
		b.disabled=pages==1
	var span=(w-24)/3
	for i in 6:
		var n=island_page*6+i
		if n>=count: break
		var id=n if prints else n+1
		var label=("Uni" if id==0 else "Motif %02d"%id) if prints else Clothes.TITLES[island_slot][n]
		var b=button("",y+101+int(i/3)*86,choose_cloth.bind(id),false,16+span*(i%3),span-8,80)
		b.accessibility_name=label
		var d=look.duplicate(true)
		Clothes.select(d.outfit,island_slot,id)
		if d.outfit==o:
			ui.highlight(b)
			b.accessibility_description="Sélectionné"
		d.pose=0
		d.weight=64
		d.height=64
		ui.thumbnail(b,d,b.size.x,57,false,[0,1,2,4,0][island_slot])
		ui.label(b,label,2,54,b.size.x-4,24,13,ui.ink)
	title("Les motifs habillent la tenue classique." if prints else "Choisis une pièce pour l’essayer.",y+267,14)
	button("Tenue Plaza",h-62,classic_clothes,false,16,(w-40)/2).disabled=not o.island_top
	button("Dressing",h-62,back,true,(w+8)/2,(w-40)/2)

func collection_page(delta,count):
	island_page=posmod(island_page+delta,count)
	refresh()

func choose_cloth(id):
	ui.closet.remember()
	Clothes.select(look.outfit,island_slot,id)
	refresh()

func classic_clothes():
	ui.closet.remember()
	Clothes.reset(look.outfit)
	refresh()
