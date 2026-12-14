extends RefCounted
const D=preload("res://scripts/avatar_data.gd")
var origin="Accueil"
var result={}
var busy=false
var error=""
var waiting=false

func start(ui):
	origin=ui.route
	result={}
	error=""
	ui.go("Face2Mii")

func leave(ui):
	result={}
	waiting=false
	ui.go(origin)

func pick(ui):
	if busy: return
	if not ui.native:
		ui.toast("La sélection de photos nécessite Android.")
		return
	waiting=true
	error=""
	ui.native.pick("face")

func received(ui,kind,value):
	busy=kind=="face_busy"
	if not waiting or ui.route!="Face2Mii":
		if ui.route=="Face2Mii" and not busy: ui.go("Face2Mii")
		return
	if not busy: waiting=false
	match kind:
		"face_error": error=value
		"face_ready":
			result=make_avatar(ui,JSON.parse_string(value))
			if result.is_empty(): error="Essaie une autre photo de face."
	ui.go("Face2Mii")

static func nearest(rgb,palette):
	var best=0
	var distance=INF
	for i in palette.size():
		var c=Color(palette[i])
		var diff=Vector3(c.r-rgb.r,c.g-rgb.g,c.b-rgb.b).length_squared()
		if diff<distance:
			distance=diff
			best=i
	return best

static func make_avatar(ui,v):
	if not v is Dictionary: return {}
	for key in ["skin","hair","iris"]:
		if not v.get(key) is String or not Color.html_is_valid(v[key]): return {}
	for key in ["ratio","jaw","eyes","opening","gap","brow","nose","mouth","smile","teeth"]:
		if typeof(v.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v[key]): return {}
	var d=ui.demo(4)
	d.name="Mon Mii"
	d.face=7 if v.ratio<1.17 else (9 if v.jaw<0.63 else (4 if v.ratio>1.36 else 1))
	d.hair=78 if v.get("longHair",false) else (62 if v.ratio<1.3 else 29)
	d.hair_color=nearest(Color(v.hair),D.HAIR)
	d.brow_color=d.hair_color
	d.beard_color=d.hair_color
	d.skin=nearest(Color(v.skin),D.SKIN)
	d.iris=nearest(Color(v.iris),D.EYES)
	d.custom={"hair_color":v.hair.substr(1),"brow_color":v.hair.substr(1),"iris":v.iris.substr(1)}
	d.eye=2 if v.opening<0.052 else (25 if v.opening<0.074 else 32)
	d.eye_rot=D.C.EYE_ZERO[d.eye]
	d.eye_size=clampi(roundi(v.eyes*19)-1,2,5)
	d.eye_gap=clampi(roundi(v.gap*13),2,5)
	d.eye_tall=clampi(roundi(v.opening*45),1,5)
	d.brow_y=clampi(14-roundi(v.brow*32),7,12)
	d.brow_gap=d.eye_gap
	d.nose_size=clampi(roundi(v.nose*21)-3,1,5)
	d.mouth=22 if v.teeth>0.033 else (19 if v.smile>0.006 else 1)
	d.mouth_size=clampi(roundi(v.mouth*11)-1,2,5)
	return ui.Store.valid_avatar(d)

func edit(ui):
	if not result: return
	ui.new_avatar(result.name,result)
	result={}

func draw(ui):
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var ready=not result.is_empty()
	var base=88.0+(h-766)*0.15
	ui.label(page,"Ton portrait en Mii" if not ready else "Voici ton Mii",10,base,w-20,48,27,ui.ink)
	ui.label(page,"Analyse sur cet appareil  ·  Hors ligne",10,base+49,w-20,32,16,ui.ink,false)
	var bottom=h-290
	var width=minf(374,w-44)
	var x=(w-width)/2
	var y=base+98
	var box=ui.panel(page,x,y,width,bottom-y,ui.surface,25)
	var preview=ui.stage(box,0,6,width,box.size.y-12)
	if ready:
		preview.fit_full_body(preview.put(result,width/2,preview.size.y,preview.size.y),8)
	else:
		var avatar=ui.demo(4)
		avatar.mood=4
		var sz=preview.size.y
		preview.put(avatar,width/2,sz*1.58,sz*1.48)
		for i in [-1,1]:
			for j in [-1,1]:
				var cx=width/2+i*minf(sz*0.42,width*0.41)
				var cy=box.size.y/2+j*sz*0.40
				ui.panel(box,cx-(25 if i>0 else 0),cy-2,26,4,ui.accent,2)
				ui.panel(box,cx-2,cy-(25 if j>0 else 0),4,26,ui.accent,2)
	var message="Choisis une photo de face, bien éclairée, avec une seule personne."
	if ready: message="Coiffure et couleurs estimées. Ajuste les détails dans l’Atelier."
	if error!="": message=error
	if busy: message="Analyse des traits du visage…"
	var desc=ui.label(page,message,30,bottom+4,w-60,73,17,ui.ink,false)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var main=ui.btn(page,"Retoucher dans l’Atelier" if ready else "Choisir une photo",x,bottom+85,width,55,edit.bind(ui) if ready else pick.bind(ui),ui.accent,ui.WHITE,18)
	main.disabled=busy
	var alt=ui.btn(page,"Changer de photo" if ready else "Créer sans photo",x,bottom+151,width,51,pick.bind(ui) if ready else ui.new_avatar,ui.card,ui.ink)
	alt.disabled=busy
	var privacy=ui.label(page,"La photo reste sur ton téléphone. Face2Mii n’en conserve aucune copie.",28,bottom+213,w-56,60,14,ui.ink,false)
	privacy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
