extends RefCounted

# A category is a view, not a change to the Mii. Only tiles and explicit
# restore actions call choose(). Page numbers are offsets into the visible
# choices, so mandatory features never need a synthetic "none" tile.
const Hair=preload("res://scripts/island_hair.gd")
const REQUIRED=["island_face","island_hair","legacy_hair","island_front","island_back","island_brow","island_eye","island_nose","island_mouth"]
const HAIR=[["island_hair","legacy_hair"],["island_front","island_back","hair_part","hair_pin"],["hair_tone","flip"]]
const SECTION_NAMES=["Coupes","Composer","Finitions"]
const TITLES={"height":"Corps","mood":"Humeur","hair_part":"Attaches","hair_pin":"Position","wrinkle_up":"Front","wrinkle_low":"Joues","island_stache":"Moustache"}
const EMPTY={"hair_part":"Libre","glasses3d":"Sans","island_beard":"Sans","island_stache":"Sans","stubble3d":"Sans"}

static func initial(ui,cat):
	if cat!=1: return ui.TABS[cat][0]
	if Hair.composed(ui.a): return "island_front"
	return "legacy_hair" if ui.a.legacy_hair else "island_hair"

static func first(k):
	return 1 if k in REQUIRED else 0

static func pages(ui,k):
	return ceili((ui.limit(k)[1]+1-first(k))/6.0)

static func page_of(ui,k):
	return floori(maxi(0,mini(selected(ui.a,k),ui.limit(k)[1])-first(k))/6.0)*6

static func preview(ui,d):
	if ui.cat not in [3,5] or not d.mood: return d
	# Keep the saved expression, but temporarily open eyes and relax the
	# mouth so the actual selected traits can be inspected.
	var neutral=d.duplicate()
	neutral.mood=0
	return neutral

static func section(key):
	for i in HAIR.size():
		if key in HAIR[i]: return i
	return 0

static func open_section(ui,i):
	if section(ui.key)==i: return
	var target=HAIR[i][0]
	if not i and Hair.cut_id(ui.a)>Hair.SHAVED: target="legacy_hair"
	ui.set_feature(ui.hair_tabs.get(i,target))

static func range_picker(ui,w,h):
	var p=ui.picker
	ui.btn(p,"‹ Retour",14,5,92,42,ui.page_to.bind(ui.offset),ui.card,ui.ink,15)
	ui.label(p,"Aller aux modèles",111,5,w-132,42,17,ui.ink)
	var count=pages(ui,ui.key)
	var cols=5 if count>12 else 4
	var rows=ceili(float(count)/cols)
	var dx=(w-20)/cols
	var dy=minf(68.0,(h-57)/rows)
	for i in count:
		var start=i*6+first(ui.key)
		var end=mini(start+5,ui.limit(ui.key)[1])
		var text=str(start) if start==end else "%d – %d"%[start,end]
		var b=ui.btn(p,text,13+dx*(i%cols),52+dy*int(i/cols),dx-6,dy-6,ui.page_to.bind(i*6),ui.card,ui.ink,15)
		b.accessibility_name="Modèles "+text
		if i*6==ui.offset: ui.highlight(b)

static func draw(ui,w,h):
	var p=ui.picker
	var k=ui.key
	var cat=ui.cat
	if ui.detail_mode=="pages":
		range_picker(ui,w,h)
		return
	if ui.detail_mode=="adjust":
		ui.btn(p,"‹ Modèles",14,5,106,42,ui.toggle_adjust,ui.card,ui.ink,15)
		ui.label(p,ui.limit(k)[0],125,5,w-251,42,17,ui.ink)
		ui.btn(p,"Par défaut",w-121,5,107,42,ui.reset_adjustments,ui.card,ui.ink,14).accessibility_name="Réinitialiser les réglages de "+ui.limit(k)[0]
		ui.adjustments(w,h)
		ui.palette(h-56,w,6)
		return
	var tabs=ui.TABS[cat]
	var top=5.0
	if cat==1:
		var group=section(k)
		tabs=HAIR[group]
		var step=(w-18)/3
		for i in 3:
			ui.tab(p,SECTION_NAMES[i],12+i*step,4,step-6,42,open_section.bind(ui,i),group==i)
		top=54
	elif cat==7:
		var step=(w-18)/tabs.size()
		for i in tabs.size():
			var item=tabs[i]
			ui.tab(p,TITLES.get(item,ui.limit(item)[0]),12+i*step,5,step-6,42,ui.set_feature.bind(item),item==k)
		if k=="height":
			ui.adjustments(w,h)
		else:
			draw_models(ui,12,54,w-24,h-117)
		ui.palette(h-56,w,6)
		return
	var space=h-63-top
	var x=12.0
	if tabs.size()>1:
		var stride=minf(62,space/tabs.size())
		for i in tabs.size():
			var item=tabs[i]
			var title=TITLES.get(item,ui.limit(item)[0])
			ui.tab(p,title,12,top+i*stride,101,stride-5,ui.set_feature.bind(item),item==k,true)
		if k=="island_mouth":
			var hidden=ui.Island.lipstick_hidden(ui.a)
			var button=ui.btn(p,"",12,top+stride*2,101,94,ui.choose.bind("hide_lipstick",int(not hidden)),ui.card,ui.ink)
			button.accessibility_name="Masquer le rouge à lèvres"
			button.accessibility_description="Activé" if hidden else "Désactivé"
			button.toggle_mode=true
			button.set_pressed_no_signal(hidden)
			ui.label(button,"Masquer le",2,6,97,21,14,ui.ink)
			ui.label(button,"rouge à lèvres",2,26,97,21,14,ui.ink)
			ui.switch_icon(button,27,56,hidden)
		x=122
	var span=w-x-12
	var start=top
	if k=="hair_pin":
		draw_positions(ui,x,top,span,space)
	else:
		var count=pages(ui,k)
		if k=="hide_eyeshadow":
			ui.label(p,"Fard à paupières",x,top,span,38,17,ui.ink)
			start+=40
		elif count>1 or cat==1 or (cat in [3,5] and ui.a.mood) or k=="glass_tint":
			draw_heading(ui,x,top,span,count)
			start+=48
		draw_models(ui,x,start,span,h-63-start)
	ui.palette(h-56,w,6)

static func selected(d,k):
	if k=="island_mouth": return Hair.Island.mouth_shape(d.island_mouth)
	var old_key={"glasses3d":"glasses","island_stache":"stache","island_beard":"beard"}.get(k,"")
	if old_key and not d[k] and d[old_key]: return -1
	return d[k]

static func draw_heading(ui,x,y,w,count):
	var p=ui.picker
	var k=ui.key
	var d=ui.a
	var available=w
	if count>1:
		var right=x+w
		ui.btn(p,"‹",right-166,y,42,42,ui.shift_page.bind(-6),ui.card,ui.ink,22).accessibility_name="Page précédente"
		var jump=ui.btn(p,"%d / %d"%[int(ui.offset/6)+1,count],right-118,y,70,42,show_pages.bind(ui),ui.muted_theme,ui.tab_tint,14)
		jump.accessibility_name="Aller à la page"
		jump.accessibility_description="Page %d sur %d"%[int(ui.offset/6)+1,count]
		ui.btn(p,"›",right-42,y,42,42,ui.shift_page.bind(6),ui.card,ui.ink,22).accessibility_name="Page suivante"
		available-=172
	var title=ui.limit(k)[0]
	if k in EMPTY and selected(d,k) and (k!="hair_part" or Hair.composed(d)):
		var remove=ui.btn(p,"Retirer",x,y,available,42,ui.choose.bind(k,0),ui.card,ui.ink,14)
		remove.accessibility_name="Sans attache" if k=="hair_part" else "Retirer · "+title
		return
	if ui.cat==1:
		match section(k):
			0:
				if not Hair.whole(d) and d.saved_cut:
					ui.btn(p,"Ma coupe",x,y,available,42,ui.resume_cut,ui.accent,ui.WHITE,14).accessibility_name="Reprendre ma coupe"
					return
				title="Coupe entière"
			1:
				if Hair.whole(d) and d.island_front:
					ui.btn(p,"Reprendre",x,y,available,42,ui.resume_composition,ui.accent,ui.WHITE,14).accessibility_name="Reprendre ma composition"
					return
				title="Sur mesure" if Hair.composed(d) else "Créer une coupe"
			2:
				title="Couleur des cheveux" if ui.palette_key()=="hair_color" else "Couleur de la nuance"
	elif k=="glass_tint" and not d.glasses3d and not d.glasses:
		title="Choisis d’abord une monture"
	elif ui.cat in [3,5] and d.mood: title="Aperçu neutre"
	ui.label(p,title,x+2,y,available-4,42,15,ui.ink,true,0)

static func show_pages(ui):
	ui.detail_mode="pages"
	ui.draw_picker()

static func draw_positions(ui,x,y,w,h):
	var d=ui.a
	var p=ui.picker
	if d.hair_part and Hair.whole(d):
		ui.label(p,"Attache gardée en mémoire",x,y+h*0.23,w,38,16,ui.ink)
		ui.btn(p,"Reprendre ma composition",x+8,y+h*0.5,w-16,46,ui.resume_composition,ui.accent,ui.WHITE)
		return
	if not d.hair_part or not Hair.composed(d):
		ui.label(p,"Choisis d’abord une attache",x,y+h*0.23,w,38,16,ui.ink)
		ui.btn(p,"Voir les attaches",x+12,y+h*0.5,w-24,46,ui.set_feature.bind("hair_part"),ui.accent,ui.WHITE)
		return
	var dy=(h-41)/3
	var dx=(w-51)/4
	for j in 4:
		ui.label(p,["Gauche","Centre","Droite","Duo"][j],x+54+dx*j,y,dx-6,28,13,ui.ink)
	for row in 3:
		var cy=y+30+row*dy
		ui.label(p,["Haut","Milieu","Bas"][row],x,cy,49,dy-5,13,ui.ink)
		for j in 4:
			var id=row*4+[2,1,3,4][j]
			var enabled=Hair.has_part(d.hair_part,id)
			var b=ui.btn(p,"" if enabled else "–",x+53+dx*j,cy,dx-5,dy-5,ui.choose.bind("hair_pin",id),ui.card if enabled else ui.surface,ui.ink,18,10)
			b.disabled=not enabled
			b.accessibility_name="Attache "+Hair.TITLES[id]
			if enabled:
				var candidate=d.duplicate(true)
				candidate.hair_pin=id
				show_tile(ui,b,candidate,true,id==d.hair_pin)
			else: b.accessibility_description="Indisponible avec cette attache"

static func draw_models(ui,x,y,w,h):
	var k=ui.key
	var spec=ui.limit(k)
	var options=spec[2]
	var named=options is Array
	var total=spec[1]+1-first(k)
	var cols=2 if total in [2,4] else 3
	var rows=ceili(mini(6,total)/float(cols))
	var dx=(w+6)/cols
	var dy=h/rows
	for j in 6:
		var id=first(k)+ui.offset+j
		if id>spec[1]: break
		var b=ui.glass(ui.picker,x+dx*(j%cols),y+dy*int(j/cols),dx-6,dy-6,ui.choose.bind(k,id),13)
		var candidate=ui.a.duplicate(true)
		ui.apply_option(candidate,k,id)
		var picked=id==selected(ui.a,k)
		if k in HAIR[1] and not Hair.composed(ui.a): picked=false
		if k=="glass_tint" and not ui.a.glasses and not ui.a.glasses3d:
			b.disabled=true
			picked=false
		var tag=options[id] if named else (EMPTY.get(k,"Sans") if not id else str(id))
		if k=="island_hair" and id==Hair.SHAVED: tag="Rasé"
		b.accessibility_name=spec[0]+" "+tag
		if k=="hair_part" and not id: b.accessibility_name="Cheveux libres"
		var rear=k in ui.REAR_VIEW
		if k=="hair_part" and not id and not Hair.composed(ui.a):
			# "Libre" previews the other mode without destroying its saved tie.
			b.disabled=true
			b.accessibility_description="Aucune attache active"
		if k in ["hair_tone","flip"]: rear=cos(ui.angle)<0
		show_tile(ui,b,candidate,rear,picked,tag,named)

static func show_tile(ui,b,candidate,rear,picked,tag="",named=false):
	var w=b.size.x
	var h=b.size.y
	var text_below=named and h>=65
	var side_label=named and not text_below
	var tw=w*0.44 if side_label else w
	ui.thumbnail(b,preview(ui,candidate),tw,h-20 if text_below else h,ui.key!="pose",-1,false,rear,ui.key if ui.key!="pose" else "")
	if not tag.is_empty():
		if text_below: ui.label(b,tag,2,h-23,w-4,21,13,ui.ink)
		elif side_label: ui.label(b,tag,tw,0,w-tw-2,h,13,ui.ink)
		else:
			var width=minf(w-5,17+6*tag.length())
			ui.panel(b,w-width-3,h-22,width,19,ui.card,8)
			ui.label(b,tag,w-width-3,h-22,width,19,12,ui.ink)
	if picked:
		ui.highlight(b)
		ui.panel(b,4,4,20,20,ui.RED,10)
		ui.label(b,"✓",4,4,20,20,14,ui.WHITE)
