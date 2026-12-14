extends RefCounted
const D=preload("res://scripts/avatar_data.gd")
var origin="Accueil"
var result={}
var busy=false
var error=""
var waiting=false
const CUTS=[62,5,45,33,76,21,85,96,0,30]


func start(ui):
	busy=false
	waiting=false
	origin=ui.route
	result={}
	error=""
	ui.go("Face2Mii")

func leave(ui):
	result={}
	waiting=false
	ui.go(origin)

func pick(ui,camera=false):
	if busy or waiting: return
	if not ui.native:
		ui.toast("La sélection de photos nécessite Android.")
		return
	waiting=true
	error=""
	ui.native.pick("selfie" if camera else "face")

func received(ui,kind,value):
	if not waiting or ui.route!="Face2Mii": return
	busy=kind=="face_busy"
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
	for key in ["eyeTilt","browTilt"]:
		var measure=v.get(key,0.0)
		if typeof(measure) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(measure): return {}
	var d=ui.demo(4)
	d.name="Mon Mii"
	d.face=7 if v.ratio<1.17 else (9 if v.jaw<0.63 else (4 if v.ratio>1.36 else 1))
	var style=v.get("hairStyle","")
	d.hair={"long":85,"fringe":33,"volume":5,"short":45,"bare":30,"classic":62}.get(style,78 if v.get("longHair",false) else 62)
	var brow=v.get("browColor",v.hair)
	if not brow is String or not Color.html_is_valid(brow): return {}
	d.hair_color=nearest(Color(v.hair),D.HAIR)
	d.brow_color=nearest(Color(brow),D.HAIR)
	d.beard_color=d.hair_color
	d.skin=nearest(Color(v.skin),D.SKIN)
	d.iris=nearest(Color(v.iris),D.EYES)
	d.custom={"hair_color":Color(v.hair).to_html(false),"brow_color":Color(brow).to_html(false),
		"iris":Color(v.iris).to_html(false),"skin":Color(v.skin).lerp(Color(D.SKIN[d.skin]),0.3).to_html(false)}
	d.glasses=1 if v.get("glasses",false)==true else 0
	d.glass_y=11
	d.brow=7 if v.brow>0.095 else 17
	d.brow_rot=clampi(D.C.BROW_ZERO[d.brow]+roundi(v.get("browTilt",0.0)*26.0),0,11)
	d.eye=2 if v.opening<0.052 else (18 if v.opening<0.062 else (25 if v.opening<0.076 else 32))
	d.eye_rot=clampi(D.C.EYE_ZERO[d.eye]+roundi(v.get("eyeTilt",0.0)*19.0),0,7)
	d.eye_size=clampi(roundi(v.eyes*19)-1,2,5)
	d.eye_gap=clampi(roundi(v.gap*13),2,5)
	d.eye_tall=clampi(roundi(v.opening*45),1,5)
	d.brow_y=clampi(14-roundi(v.brow*32),7,12)
	d.brow_gap=d.eye_gap
	d.nose_size=clampi(roundi(v.nose*21)-3,1,5)
	d.mouth=22 if v.teeth>0.033 and v.smile>0.003 else (2 if v.teeth>0.05 else (19 if v.smile>0.006 else 1))
	d.mouth_tall=clampi(2+roundi(v.teeth*16),2,5)
	d.mouth_size=clampi(roundi(v.mouth*11)-1,2,5)
	return ui.Store.valid_avatar(d)

func edit(ui):
	if not result: return
	ui.new_avatar(result.name,result)
	result={}

func adjust(ui,kind):
	if result.is_empty(): return
	if kind=="hair": result.hair=CUTS[(CUTS.find(result.hair)+1)%CUTS.size()]
	if kind=="glasses": result.glasses=0 if result.glasses else 1
	ui.go("Face2Mii")

func draw(ui):
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var ready=not result.is_empty()
	var base=88.0+(h-766)*0.15
	ui.label(page,"Ton portrait en Mii" if not ready else "Voici ton Mii",10,base,w-20,48,27,ui.ink)
	ui.label(page,"Analyse sur cet appareil  ·  Hors ligne",10,base+49,w-20,32,16,ui.ink,false)
	var bottom=h-306
	var width=minf(374,w-44)
	var x=(w-width)/2
	var y=base+98
	var box=ui.panel(page,x,y,width,bottom-y,ui.surface,25)
	box.clip_contents=true
	var preview=ui.stage(box,0,0,width,box.size.y)
	var avatar=result if ready else ui.demo(4)
	if not ready: avatar.mood=4
	var sz=minf(preview.size.y*1.40,width*1.36)
	preview.put(avatar,width/2,sz*1.03+(preview.size.y-sz*0.71)*0.5,sz)
	if not ready:
		for i in [-1,1]:
			for j in [-1,1]:
				var cx=width/2+i*minf(sz*0.39,width*0.41)
				var cy=box.size.y/2+j*sz*0.285
				ui.panel(box,cx-(25 if i>0 else 0),cy-2,26,4,ui.accent,2)
				ui.panel(box,cx-2,cy-(25 if j>0 else 0),4,26,ui.accent,2)
	var row=(width-12)/2
	if ready and not busy and not error:
		ui.btn(page,"Changer de coupe",x,bottom+12,row,46,adjust.bind(ui,"hair"),ui.card,ui.ink,15)
		ui.btn(page,"Sans lunettes" if result.glasses else "Avec lunettes",x+row+12,bottom+12,row,46,adjust.bind(ui,"glasses"),ui.card,ui.ink,15)
	else:
		var message="Prends un selfie ou choisis un visage sur une photo de groupe."
		if error!="": message=error
		if busy: message="Analyse des traits du visage…"
		var desc=ui.label(page,message,30,bottom+1,w-60,67,16,ui.ink,false)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var main=ui.btn(page,"Retoucher dans l’Atelier" if ready else "Prendre une photo",x,bottom+72,width,53,edit.bind(ui) if ready else pick.bind(ui,true),ui.accent,ui.WHITE,18)
	main.disabled=busy
	var alt=ui.btn(page,"Appareil photo" if ready else "Choisir une photo",x,bottom+135,row if ready else width,50,pick.bind(ui,ready),ui.card,ui.ink)
	alt.disabled=busy
	if ready:
		ui.btn(page,"Galerie",x+row+12,bottom+135,row,50,pick.bind(ui),ui.card,ui.ink).disabled=busy
	else:
		ui.btn(page,"Créer sans photo",x,bottom+192,width,45,ui.new_avatar,ui.canvas_color,ui.ink,16).disabled=busy
	var privacy=ui.label(page,"La photo reste sur ton téléphone. Face2Mii n’en conserve aucune copie.",28,bottom+(202 if ready else 238),w-56,60,14,ui.ink,false)
	privacy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
