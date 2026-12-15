extends RefCounted
const D=preload("res://scripts/avatar_data.gd")
var origin="Accueil"
var result={}
var busy=false
var showing=false
var reveal
var block_photo
var error=""
var waiting=false
var initial={}
var palette=""
var candidates=[]
var samples=[]
var frozen=[]
var compare
var option=0
var combining=false
var details_open=false
const METRICS=["lightQuality","hairQuality","eyeQuality","frameQuality","beardQuality","jawQuality"]
const FEATURES=["Teint et lumière","Cheveux","Regard","Lunettes","Barbe et moustache","Contours et bouche"]
const VOTES=["skin","hairStyle","eyeTilt","frameShape","beard","jaw"]
var confidence=[]
const GROUPS=[["skin","face","lines"],["hair","hair_color","brow_color"],["eye","eye_rot","eye_size","eye_tall","eye_gap","iris","brow","brow_y","brow_rot"],["glasses","frame","glass_size"],["stache","beard","beard_color"],["mouth","mouth_size","mouth_tall","nose","nose_size"]]

func clear_session():
	details_open=false
	confidence.clear()
	showing=false
	reveal=null
	block_photo=null
	samples.clear()
	frozen.clear()
	candidates.clear()
	compare=null
	combining=false
	option=0

func combine(ui):
	if samples.size()>=5: return ui.toast("Maximum de cinq photos par portrait")
	combining=true
	pick(ui)

func variants(ui,input):
	var merged=input.duplicate(true)
	merged.erase("compare")
	if not combining: samples.clear()
	samples.append(merged.duplicate(true))
	for k in merged:
		if typeof(merged[k]) not in [TYPE_FLOAT,TYPE_INT]: continue
		var vals=[]
		for photo in samples:
			if photo.has(k): vals.append(photo[k])
		vals.sort()
		merged[k]=vals[vals.size()/2]
		if vals.size()==2 and k not in ["frameSize","frameShape","beard","stache"]:
			merged[k]=(float(vals[0])+vals[1])/2.0
	for k in ["skin","hair","browColor","iris","beardColor"]:
		var sum_color=Color(0,0,0,0)
		var total=0.0
		for photo in samples:
			if photo.has(k):
				var weight=quality(photo,0 if k=="skin" else (4 if k=="beardColor" else (2 if k=="iris" else 1)))
				sum_color+=Color(photo[k])*weight
				total+=weight
		if total: merged[k]=(sum_color/float(total)).to_html(false)
	for k in ["glasses","hairStyle","beard","stache","frameShape"]:
		var votes={}
		for photo in samples:
			var group=1 if k=="hairStyle" else (3 if k in ["glasses","frameShape"] else 4)
			if photo.has(k): votes[photo[k]]=votes.get(photo[k],0.0)+quality(photo,group)
		for choice in votes:
			if votes[choice]>votes.get(merged.get(k),0): merged[k]=choice
	# Keep presence and shape from the same observation.
	if merged.get("glasses",false):
		var best=-1.0
		for photo in samples:
			var support=quality(photo,3)
			if photo.get("glasses",false) and support>best:
				best=support
				for key in ["frameShape","frameSize","frameColor"]:
					if key in photo: merged[key]=photo[key]
	confidence.clear()
	for i in 6:
		var trust=0.0
		var agreement=0.0
		var key=VOTES[i]
		for photo in samples:
			trust+=quality(photo,i)
			var value=photo.get(key)
			var ref=merged.get(key)
			if value==ref: agreement+=1
			elif i==0: agreement+=clampf(1.0-absf(Color(value).get_luminance()-Color(ref).get_luminance())*3,0,1)
			elif i in [2,5] and value!=null and ref!=null: agreement+=clampf(1.0-absf(value-ref)*5,0,1)
		confidence.append((trust/samples.size())*(0.62+0.38*agreement/samples.size()))
	var base=make_avatar(ui,merged)
	var soft=base.duplicate(true)
	soft.eye_tall=mini(6,base.eye_tall+1)
	soft.mouth=19 if base.mouth!=19 else 22
	soft.brow_y=maxi(0,base.brow_y-1)
	var alt=base.duplicate(true)
	alt.hair={67:51,33:76,45:67,85:96,5:21,68:55,62:45,30:30}.get(base.hair,62)
	alt.eye=2 if base.eye!=2 else 32
	alt.face=0 if base.face!=0 else 1
	candidates=[base,soft,alt]
	option=0
	select_variant(0)
	initial=result.duplicate(true)
	compare=block_photo if block_photo else decode_preview(input.get("compare",""))

static func quality(photo,i):
	var value=photo.get(METRICS[i],0.62)
	return clampf(value,0.08,1.0) if typeof(value) in [TYPE_FLOAT,TYPE_INT] else 0.5

func details(ui,visible):
	details_open=visible
	ui.go("Face2Mii")

func inspection(ui):
	var w=ui.W
	var h=ui.H
	var p=ui.page
	ui.label(p,"Fiabilité des indices",15,81,w-30,44,24,ui.ink)
	ui.label(p,"Qualité des mesures sur %d photo(s)"%samples.size(),15,129,w-30,32,16,ui.ink,false)
	var step=minf(85,(h-337)/6.0)
	for i in 6:
		var y=178+i*step
		var value=confidence[i]
		var status="Solide" if value>0.76 else ("Moyenne" if value>0.49 else "À vérifier")
		ui.panel(p,18,y,w-36,step-7,ui.card,15,2)
		ui.label(p,FEATURES[i],33,y+4,w-177,31,16,ui.ink,true,0)
		ui.label(p,status,w-141,y+4,108,31,15,ui.ink,true,2)
		ui.panel(p,34,y+step-26,w-68,7,ui.surface,4)
		ui.panel(p,34,y+step-26,(w-68)*value,7,"149478" if value>0.76 else "d47b30",4)
	ui.label(p,"Ces indices ne mesurent pas la ressemblance.",16,h-145,w-32,29,15,ui.ink,false)
	ui.label(p,"Verrouille les traits réussis avant d’ajouter une photo.",16,h-116,w-32,29,15,ui.ink,false)
	ui.btn(p,"Revenir au portrait",18,h-72,w-36,52,details.bind(ui,false),ui.accent,ui.WHITE)

static func decode_preview(data):
	if not data is String or data.is_empty(): return null
	var image=Image.new()
	if image.load_jpg_from_buffer(Marshalls.base64_to_raw(data))!=OK: return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func select_variant(index):
	var next=candidates[index].duplicate(true)
	if result:
		for group in frozen:
			for k in GROUPS[group]:
				next[k]=result[k]
				next.custom.erase(k)
				if k in result.custom: next.custom[k]=result.custom[k]
	result=next
	option=index

func choose(ui,i):
	if i==3: palette="" if palette=="lock" else "lock"
	else:
		select_variant(i)
		palette=""
	ui.go("Face2Mii")

func lock(ui,i):
	if i in frozen: frozen.erase(i)
	else: frozen.append(i)
	ui.go("Face2Mii")
const CUTS=[51,67,45,68,33,76,55,62,5,21,85,96,0,30]
const TONES=["ffe1c9","ffcdab","f4b994","e2a789","c88760","ac694b","885039","673a2b","45291e","301e1a"]
const TINTS=["f5f2ee","c7c6c3","828286","f5d894","cf9957","ab5428","79482c","492b1c","271a17","141313"]


func start(ui):
	clear_session()
	initial={}
	palette=""
	busy=false
	waiting=false
	origin=ui.route
	result={}
	error=""
	ui.go("Face2Mii")

func release(ui):
	if waiting and ui.native: ui.native.cancelface()
	busy=false
	clear_session()
	initial={}
	palette=""
	result={}
	waiting=false

func leave(ui):
	if details_open: return details(ui,false)
	ui.go(origin,true)

func pick(ui,camera=false):
	if busy or waiting: return
	if not ui.native:
		combining=false
		ui.toast("La sélection de photos nécessite Android.")
		return
	waiting=true
	error=""
	ui.native.pick("selfie" if camera else "face")

func received(ui,kind,value):
	if not waiting or ui.route!="Face2Mii": return
	if kind=="face_busy":
		busy=true
		error=""
		if ui.db.settings.motion:
			block_photo=decode_preview(value)
			showing=true
		ui.go("Face2Mii")
		return
	waiting=false
	busy=false
	match kind:
		"face_cancel":
			showing=false
			block_photo=null
		"face_error": error=value if value else "Essaie une autre photo de face."
		"face_ready":
			var details=JSON.parse_string(value)
			if make_avatar(ui,details):
				variants(ui,details)
				palette=""
				error=""
			else: error="Essaie une autre photo de face."
	combining=false
	if showing and is_instance_valid(reveal):
		reveal.resolve(result,error.is_empty())
	else: ui.go("Face2Mii")

func finish_reveal(ui):
	if ui.route!="Face2Mii" or busy: return
	details_open=false
	confidence.clear()
	showing=false
	reveal=null
	block_photo=null
	ui.go("Face2Mii")

func reveal_page(ui):
	ui.label(ui.page,"Création du Mii",12,80,ui.W-24,50,27,ui.ink)
	var section=Rect2(18,145,ui.W-36,ui.H-324)
	reveal=ui.Reveal.new()
	reveal.setup(ui,section,ui.demo(4),false)
	var caption=ui.label(ui.page,"Analyse sur cet appareil…",18,ui.H-173,ui.W-36,56,20,ui.ink)
	var skip=ui.btn(ui.page,"Création en cours…",22,ui.H-105,ui.W-44,51,finish_reveal.bind(ui),ui.accent,ui.WHITE,18,16)
	skip.disabled=true
	ui.label(ui.page,"Hors ligne   ·   Aucune photo enregistrée",8,ui.H-49,ui.W-16,38,14,ui.ink,false)
	reveal.start_face(block_photo,caption,skip,finish_reveal.bind(ui))
	if not busy: reveal.resolve(result,error.is_empty())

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
	if v.get("chin") is float and v.get("temple") is float:
		if v.chin<0.22 and v.jaw<0.69: d.face=9
		elif v.temple>0.91 and v.jaw>0.79 and v.ratio>1.17: d.face=3
	var style=v.get("hairStyle","")
	if not style is String or not v.get("glasses",false) is bool: return {}
	for key in ["frameShape","frameSize","beard","stache"]:
		var n=v.get(key,0)
		if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(n) or n<0 or n>19 or n!=int(n): return {}
	var beard=v.get("beardColor",v.hair)
	var frame=v.get("frameColor","242123")
	if not beard is String or not Color.html_is_valid(beard) or not frame is String or not Color.html_is_valid(frame): return {}
	d.hair={"long":85,"fringe":33,"volume":5,"crop":67,"quiff":68,"short":45,"bare":30,"classic":62}.get(style,78 if v.get("longHair",false) else 62)
	var brow=v.get("browColor",v.hair)
	if not brow is String or not Color.html_is_valid(brow): return {}
	d.hair_color=nearest(Color(v.hair),D.HAIR)
	d.brow_color=nearest(Color(brow),D.HAIR)
	d.beard_color=nearest(Color(beard),D.HAIR)
	d.beard=int(v.get("beard",0))
	d.stache=int(v.get("stache",0))
	d.stache_size=3
	d.stache_y=9
	d.mouth_y=13
	d.frame=nearest(Color(frame),D.HAIR)
	d.skin=nearest(Color(v.skin),D.SKIN)
	d.iris=nearest(Color(v.iris),D.EYES)
	d.custom={"hair_color":Color(v.hair).to_html(false),"brow_color":Color(brow).to_html(false),
		"beard_color":Color(beard).to_html(false),"frame":Color(frame).to_html(false),
		"iris":Color(v.iris).to_html(false),"skin":Color(v.skin).lerp(Color(D.SKIN[d.skin]),0.12).to_html(false)}
	d.glasses=int(v.get("frameShape",1)) if v.get("glasses",false) else 0
	d.glass_size=int(v.get("frameSize",4))
	d.glass_y=11
	d.brow=7 if v.brow>0.095 else 17
	d.brow_rot=clampi(D.C.BROW_ZERO[d.brow]+roundi(v.get("browTilt",0.0)*26.0),0,11)
	d.eye=18 if v.opening<0.044 else (2 if v.opening<0.068 else (25 if v.opening<0.076 and v.smile>0.015 else 32))
	d.eye_rot=clampi(D.C.EYE_ZERO[d.eye]+roundi(v.get("eyeTilt",0.0)*19.0),0,7)
	d.eye_size=clampi(roundi(v.eyes*19)-1,2,5)
	d.eye_gap=clampi(roundi(v.gap*13),2,5)
	d.eye_tall=clampi(roundi(v.opening*45),1,5)
	d.brow_y=clampi(14-roundi(v.brow*32),7,12)
	d.brow_gap=d.eye_gap
	d.nose=5 if v.nose>0.29 else 1
	d.nose_size=clampi(roundi(v.nose*21)-3,1,5)
	d.mouth=22 if v.teeth>0.033 and v.smile>0.003 else (2 if v.teeth>0.05 else (19 if v.smile>0.012 else 23))
	d.mouth_tall=clampi(2+roundi(v.teeth*16),2,5)
	d.mouth_size=clampi(roundi(v.mouth*11)-1,2,5)
	return ui.Store.valid_avatar(d)

func edit(ui):
	if result: ui.protect_draft(accept_portrait.bind(ui))

func accept_portrait(ui):
	clear_session()
	if not result: return
	ui.new_avatar(result.name,result)
	initial={}
	palette=""
	result={}

func adjust(ui,kind):
	if result.is_empty(): return
	palette=""
	match kind:
		"hair": result.hair=CUTS[(CUTS.find(result.hair)+1)%CUTS.size()]
		"glasses":
			var frames=[0,5,9,3,12,1]
			result.glasses=frames[(frames.find(result.glasses)+1)%frames.size()]
		"beard": result.beard=[3,0,4,2,5,1][result.beard]
		"stache": result.stache=[2,4,1,5,3,0][result.stache]
		"skin","hair_color": palette=kind
		"reset": result=initial.duplicate(true)
	ui.go("Face2Mii")

func apply_tone(ui,hex):
	if palette=="skin":
		result.skin=nearest(Color(hex),D.SKIN)
		result.custom.skin=hex
	elif palette=="hair_color":
		for key in ["hair_color","brow_color","beard_color"]:
			result[key]=nearest(Color(hex),D.HAIR)
			result.custom[key]=hex
	palette=""
	ui.go("Face2Mii")

func quick_controls(ui,x,y,width):
	if palette=="lock":
		for i in 6:
			var width3=(width-12)/3
			ui.btn(ui.page,["Teint","Cheveux","Regard","Lunettes","Barbe","Bas du visage"][i]+(" ✓" if i in frozen else ""),x+(width3+6)*(i%3),y+53*int(i/3),width3,46,lock.bind(ui,i),ui.accent if i in frozen else ui.card,ui.WHITE if i in frozen else ui.ink,14)
		return
	if palette!="":
		var colors=TONES if palette=="skin" else TINTS
		var cell=(width-5*6)/6
		for i in colors.size():
			var button=ui.btn(ui.page,"",x+(cell+6)*(i%5),y+53*int(i/5),cell,46,apply_tone.bind(ui,colors[i]),Color(colors[i]))
			button.accessibility_name=("Teint " if palette=="skin" else "Cheveux ")+str(i+1)
		ui.btn(ui.page,"‹",x+5*(cell+6),y,cell,99,adjust.bind(ui,"close"),ui.card,ui.ink,26)
		return
	var keys=["skin","hair","hair_color","glasses","beard","stache"]
	var names=["Teint","Coupe","Couleur","Lunettes","Barbe","Moustache"]
	var cell=(width-14)/3
	for i in keys.size():
		var b=ui.btn(ui.page,names[i],x+(cell+7)*(i%3),y+53*int(i/3),cell,46,adjust.bind(ui,keys[i]),ui.card,ui.ink,15)
		if keys[i] in ["skin","hair_color"]:
			ui.panel(b,(cell-32)*0.5,38,32,4,Color(result.custom[keys[i]]),2)
			if i==2: b.accessibility_name="Couleur des cheveux et de la barbe"

func keep_portrait(ui):
	error=""
	ui.go("Face2Mii")

func draw(ui):
	if details_open and confidence.size()==6: return inspection(ui)
	if showing: return reveal_page(ui)
	var w=ui.W
	var h=ui.H
	var page=ui.page
	var ready=not result.is_empty()
	var controls=ready and not busy and not error
	var base=88.0+(h-766)*0.15
	ui.label(page,"Ton portrait en Mii" if not ready else ("Ton dernier Mii" if error else "Voici ton Mii"),10,base,w-20,48,27,ui.ink)
	if ready and error and not busy:
		ui.btn(page,"Garder le portrait précédent",w/2-133,base+46,266,43,keep_portrait.bind(ui),ui.card,ui.ink,15)
	elif controls and not initial.is_empty() and result!=initial:
		ui.btn(page,"↶   Rétablir le portrait",w/2-113,base+46,226,43,adjust.bind(ui,"reset"),ui.card,ui.ink,15)
	else:
		ui.label(page,"Analyse sur cet appareil  ·  Hors ligne",10,base+49,w-20,32,16,ui.ink,false)
	var bottom=h-306
	var width=minf(374,w-44)
	var x=(w-width)/2
	var y=base+98
	var box=ui.panel(page,x,y,width,bottom-y-(39 if controls else 0),ui.surface,25)
	box.clip_contents=true
	var pane=width
	if controls and compare:
		pane=width/2
		var photo=ui.place(box,TextureRect.new(),0,0,pane,box.size.y)
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.texture=compare
	var preview=ui.stage(box,width-pane,0,pane,box.size.y)
	var avatar=result if ready else ui.demo(4)
	if not ready: avatar.mood=4
	var sz=minf(preview.size.y*1.40,pane*1.36)
	var actor=preview.put(avatar,pane/2,sz*1.03+(preview.size.y-sz*0.71)*0.5,sz)
	if ui.db.settings.motion and not busy: actor.animate()
	if not ready:
		for i in [-1,1]:
			for j in [-1,1]:
				var cx=width/2+i*minf(sz*0.39,width*0.41)
				var cy=box.size.y/2+j*sz*0.285
				ui.panel(box,cx-(25 if i>0 else 0),cy-2,26,4,ui.accent,2)
				ui.panel(box,cx-2,cy-(25 if j>0 else 0),4,26,ui.accent,2)
	var row=(width-12)/2
	if controls:
		quick_controls(ui,x,bottom-30,width)
	else:
		var message="Prends un selfie ou choisis un visage sur une photo de groupe."
		if error!="": message=error
		if busy: message="Analyse des traits du visage…"
		var desc=ui.label(page,message,30,bottom+1,w-60,67,16,ui.ink,false)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var main=ui.btn(page,"Retoucher dans l’Atelier" if ready else "Prendre une photo",x,bottom+79,width,50,edit.bind(ui) if ready else pick.bind(ui,true),ui.accent,ui.WHITE,18)
	main.disabled=busy
	var alt=ui.btn(page,"Appareil photo" if ready else "Choisir une photo",x,bottom+137,row if ready else width,50,pick.bind(ui,ready),ui.card,ui.ink)
	alt.disabled=busy
	if ready:
		ui.btn(page,"Galerie",x+row+12,bottom+137,row,50,pick.bind(ui),ui.card,ui.ink).disabled=busy
	else:
		ui.btn(page,"Créer sans photo",x,bottom+192,width,45,ui.start_creation,ui.canvas_color,ui.ink,16).disabled=busy
	if controls and candidates:
		var step=(width+6)/4
		for i in 4:
			var active=(palette=="lock") if i==3 else i==option
			ui.btn(page,["Fidèle","Doux","Variante","Verrous"][i],x+step*i,bottom+196,step-6,43,choose.bind(ui,i),ui.accent if active else ui.card,ui.WHITE if active else ui.ink,14)
		ui.btn(page,"+ Combiner  ·  %d/5"%samples.size(),x,bottom+249,width*0.55,44,combine.bind(ui),ui.card,ui.ink,15).disabled=samples.size()>=5
		ui.btn(page,"Fiabilité  ›",x+width*0.55+9,bottom+249,width*0.45-9,44,details.bind(ui,true),ui.card,ui.ink,15)
		return
	var privacy=ui.label(page,"La photo reste sur ton téléphone. Face2Mii n’en conserve aucune copie.",28,bottom+(202 if ready else 238),w-56,60,14,ui.ink,false)
	privacy.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
