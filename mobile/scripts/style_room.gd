extends "res://scripts/plaza_module.gd"
const OPTIONS={
	"layer":["Sans veste","Ouverte","Fermée"],"neck":["Aucun","Écharpe","Bijou","Nœud"],
	"bag":["Sans sac","À dos","Sacoche"],"hat":["Sans chapeau","Canotier","Béret","Ourson"],
	"weave":["Coton","Jean","Laine","Cuir"],"lift":["Fine","Épaisse","Plateforme"]}
const COLORS=["202632","fff8ea","cf3145","f39350","fbc753","3d9b73","4bc5c6","3467ae","9d70cb","b47758"]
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
	scene.fit_full_body(actor,13)
	scene.mouse_filter=Control.MOUSE_FILTER_STOP
	scene.gui_input.connect(gesture)
	var y=h-375
	row(["Couches","Matières","Peindre","Armoire"],y,section,index)
	if index==0:
		for i in 4: selection(["layer","neck","bag","hat"][i],y+55+55*i)
		title("Glisse sur le Mii pour le faire pivoter",h-105,15)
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
	ui.closet.remember()
	look.outfit[k]=i
	refresh()

func set_ink(i):
	ink=i
	refresh()

func gesture(e):
	if index!=2:
		if e is InputEventMouseMotion and e.button_mask&1:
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
	ui.go("Dressing")

func leave():
	index=0
	turning=0.0
	look=null
	rack=null
