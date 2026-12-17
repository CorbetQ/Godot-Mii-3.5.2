extends RefCounted

# All three layouts edit the same live avatar. Keep the Plaza history, draft,
# palette, page offsets, gesture handling and import/export semantics.
const TRIM=preload("res://scripts/console_trim.gdshader")
const CHARCOAL="233337"
const ICONS=["face","hair","brows","eyes","nose","mouth","glasses","body","brand"]
const WHITE="ffffff"
const TITLES=["Visage","Cheveux","Sourcils","Yeux","Nez","Bouche","Détails","Corps","Profil"]
var advanced=false
var mode
var wide
var rail
var light
var dark
var active
var stroke

func enabled(ui):
	return ui.db.settings.console in [5,6,7] and not advanced

func toggle(ui):
	advanced=not advanced
	ui.detail_mode=""
	ui.go("Atelier")

func slab(ui,p,x,y,w,h,top,base,edge,r=10,thick=1.6,backdrop=0):
	var tex=ColorRect.new()
	tex.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat=ShaderMaterial.new()
	mat.shader=TRIM
	mat.set_shader_parameter("top_tint",Color(top))
	mat.set_shader_parameter("bottom_tint",Color(base))
	mat.set_shader_parameter("stroke",Color(edge))
	mat.set_shader_parameter("extent",Vector2(w,h))
	mat.set_shader_parameter("curvature",float(r))
	mat.set_shader_parameter("line_width",float(thick))
	mat.set_shader_parameter("backdrop",backdrop)
	mat.set_shader_parameter("night",ui.dark)
	tex.material=mat
	return ui.place(p,tex,x,y,w,h)

func button(ui,p,txt,x,y,w,h,cb,kind="",fs=16):
	var b=ui.btn(p,"",x,y,w,h,cb,"00000000",CHARCOAL,fs,10)
	b.accessibility_name=txt
	var f=CHARCOAL
	var colors=[light,dark,stroke]
	match kind:
		"active":
			colors=active
			f=WHITE
		"white": colors=["ffffff","e8edeb","a9b5b2"]
		"gold": colors=["fff786","ffcf36","e1b828"]
		"green":
			colors=["488664","1e513e","103e31"]
			f=WHITE
		"soft": colors=["fbfff9","f2ffdc","b1cf7e"]
	slab(ui,b,0,0,w,h,colors[0],colors[1],colors[2],minf(11,h/4),2 if mode==5 else 1.3)
	if txt: ui.label(b,txt,2,0,w-4,h,fs,f)
	return b

func icon(ui,p,id,title,x,y,w,h,cb,kind="",fg=CHARCOAL):
	var b=button(ui,p,"",x,y,w,h,cb,kind)
	var s=minf(34,minf(w,h)*0.72)
	ui.symbol(b,id,(w-s)/2,(h-s)/2,s,fg)
	b.accessibility_name=title
	return b

func tabs(ui,x,y,w,h,vertical=false):
	var order=[8,7,0,1,2,3,4,5,6] if mode==5 else [0,1,2,3,4,5,6,7]
	var count=order.size()+int(mode==7)
	var dx=w if vertical else w/count
	var dy=h/count if vertical else h
	for i in order.size():
		var idx=order[i]
		var on=idx==ui.cat
		var b=icon(ui,ui.page,ICONS[idx],TITLES[idx],x+(0 if vertical else dx*i),y+(i*dy if vertical else 0),dx-1,dy-1,ui.change_cat.bind(idx),"active" if on else "",WHITE if on or mode==5 or mode==7 else "124836")
		if on:
			b.accessibility_description="Sélectionné"
			if mode==7:
				b.get_child(0).material.set_shader_parameter("bottom_tint",Color("d4ff46"))
				b.get_child(1).self_modulate=Color("31490d")
	if mode==7: icon(ui,ui.page,"photo","Enregistrer le portrait",x+dx*8,y,dx-1,dy-1,snapshot.bind(ui),"white","63ab10")

func snapshot(ui):
	var image=ui.view.texture.get_image()
	if image and not image.is_empty(): ui.deliver("Mii-portrait.png",image.save_png_to_buffer(),"image/png","save")

func build(ui):
	mode=ui.db.settings.console
	wide=ui.W>ui.H
	var p=ui.page
	var w=ui.W
	var h=ui.H
	var index=mode-5
	light=["c6dddc","d7ffec","c6ff6a"][index]
	dark=["779695","6ec599","66bd0a"][index]
	stroke=["597678","579478","78bc18"][index]
	active=[["20b392","006851","086a59"],["39935f","17513d","154b39"],["f6ff92","a7d911","88ba12"]][index]
	var top=0 if mode==6 else (60 if wide else 54)
	var foot=55
	var left=clampf(w*0.346,262,0.42*w) if wide else 0
	var py=top if wide else minf(h*0.49,h-(424 if mode==5 else 391))
	var ph=h-py-foot
	rail=48 if mode==6 else 0
	var background=["e0f0ef","88d2a7","ceffae"][index]
	ui.panel(p,0,0,w,h,ui.surface if ui.dark else background,0)
	var vw=left if wide else w
	var vh=ph if wide else py-top
	slab(ui,p,0,top,vw,vh,["fcfefe","4de5d9","a4ff98"][index],["cdffff","83fff1","fffef6"][index],background,0,0,mode)
	if mode!=6: tabs(ui,4,2,w-8,top-5)
	else: tabs(ui,left+2,py+1,rail-2,ph-2,true)
	ui.view=ui.stage(p,0,top,vw,vh)
	ui.preview_turn=null
	ui.update_face()
	var y=top+vh-48
	var key_color="white" if mode!=5 else ""
	ui.undo_btn=button(ui,p,"↶",7,top+7,43,42,ui.undo.bind(false),key_color,24)
	ui.undo_btn.accessibility_name="Annuler la modification"
	ui.redo_btn=button(ui,p,"↷",vw-50,top+7,43,42,ui.undo.bind(true),key_color,24)
	ui.redo_btn.accessibility_name="Rétablir la modification"
	ui.sync_history()
	icon(ui,p,"rotate","Pivoter l’écran",7,y,43,42,ui.turn_screen,key_color)
	button(ui,p,"−",vw-94,y,41,42,ui.zoom_by.bind(-0.2),key_color,22).accessibility_name="Dézoomer"
	button(ui,p,"+",vw-49,y,42,42,ui.zoom_by.bind(0.2),key_color,22).accessibility_name="Zoomer"
	if mode!=7: icon(ui,p,"photo","Enregistrer le portrait",7,y-47,43,42,snapshot.bind(ui),key_color)
	if ui.cat==1:
		ui.preview_turn=button(ui,p,"Face" if cos(ui.angle)<0 else "Dos",vw-55,y-47,49,42,ui.turn_preview,key_color,14)
		ui.preview_turn.accessibility_name="Tourner le Mii"
	if mode==5 and not ui.dark:
		slab(ui,p,left,py,w-left,ph,"d5e5e4","b7cccb","98b5b5",12,3)
	elif not ui.dark and mode==7:
		slab(ui,p,left,py,w-left,ph,"bcff9c","fffff5","82b25f",0,0)
	elif not ui.dark and mode==6:
		slab(ui,p,left+rail,py,w-left-rail,ph,"b5f1ce","89c6a9","67a07f",0,1)
	ui.picker=ui.place(p,Control.new(),left+rail,py,w-left-rail,ph)
	ui.draw_picker()
	var fw=w-12
	var fc=["","white","soft"][index]
	var footer=h-foot+5
	button(ui,p,"Quitter",4,footer,fw*0.22,46,ui.navigate_back,fc)
	button(ui,p,"Atelier +",6+fw*0.22,footer,fw*0.27,46,toggle.bind(ui),"white")
	button(ui,p,"Profil",8+fw*0.49,footer,fw*0.21,46,ui.change_cat.bind(8),"white")
	button(ui,p,"Enregistrer",10+fw*0.70,footer,fw*0.30,46,ui.commit_avatar,"green" if mode!=7 else "gold",16)

func turn_page(ui,delta,n,total):
	var start=posmod(int(ui.offset/n)+delta,ceili(float(total)/n))*n
	ui.page_to(start)

func change_part(ui):
	var keys=ui.TABS[ui.cat]
	ui.set_feature(keys[posmod(keys.find(ui.key)+1,keys.size())])

func choices(ui):
	var p=ui.picker
	var w=p.size.x
	var h=p.size.y
	var k=ui.key
	var cat=ui.cat
	# Use the full Plaza panel for named poses, colour libraries, multipart
	# hairstyles and profile fields. They include options absent on console.
	if cat in [7,8] or k=="hide_eyeshadow" or k in ui.EditorCatalog.HAIR[1] or k in ui.EditorCatalog.HAIR[2] or ui.detail_mode:
		ui.panel(p,0,0,w,h,ui.canvas_color,0)
		ui.plaza_picker(w,h)
		return
	var spec=ui.limit(k)
	var first=ui.EditorCatalog.first(k)
	var total=spec[1]-first+1
	var rows=mini(4,ceili(total/3.0))
	var n=rows*3
	ui.offset=clampi(int(ui.offset/n)*n,0,int((total-1)/n)*n)
	var count=ceili(float(total)/n)
	var controls=ui.ADJUST.get(k,[])
	var left=90 if mode==7 else 5
	var side=102 if mode==7 else (140 if mode==6 else 146)
	var gw=w-left-side-6
	var head=49
	var btnskin="white" if mode!=5 else ""
	var width=gw-92
	var title=ui.EditorCatalog.TITLES.get(k,spec[0])
	if count>1: title+="  %d/%d"%[int(ui.offset/n)+1,count]
	if count>1:
		button(ui,p,"‹",left,4,44,42,turn_page.bind(ui,-1,n,total),btnskin,26).accessibility_name="Page précédente"
		button(ui,p,"›",left+gw-44,4,44,42,turn_page.bind(ui,1,n,total),btnskin,26).accessibility_name="Page suivante"
	else: width=gw
	var middle=left+(46 if count>1 else 0)
	if ui.TABS[cat].size()>1:
		button(ui,p,title+"  ›",middle,4,width,42,change_part.bind(ui),btnskin,15).accessibility_name="Changer de détail · "+title
	else: ui.label(p,title,middle,4,width,42,16,ui.ink)
	var dx=(gw+3)/3
	var dy=(h-head)/rows
	for i in mini(n,total-ui.offset):
		var id=first+ui.offset+i
		var selected=ui.EditorCatalog.selected(ui.a,k)==id
		var b=button(ui,p,"",left+dx*(i%3),head+dy*int(i/3),dx-4,dy-4,ui.choose.bind(k,id),"white")
		var candidate=ui.a.duplicate(true)
		ui.apply_option(candidate,k,id)
		b.accessibility_name=spec[0]+" "+str(id)
		if spec[2] is Array:
			ui.label(b,spec[2][id],2,0,dx-8,dy-4,14,CHARCOAL)
		elif not id and k in ui.EditorCatalog.EMPTY:
			ui.label(b,"Sans",2,0,dx-8,dy-4,14,CHARCOAL)
		elif not feature_sprite(ui,b,candidate,k,id):
			ui.thumbnail(b,candidate,dx-4,dy-4,true,-1,false,k in ui.REAR_VIEW,k)
		if selected:
			b.accessibility_description="Sélectionné"
			var c=["05aa80","ff5726","91c91a"][mode-5]
			var finish=b.get_child(0).material
			finish.set_shader_parameter("top_tint",Color(["81ffdb","fff1d2","faffcb"][mode-5]))
			finish.set_shader_parameter("bottom_tint",Color(["19d395","ffaf8a","dbfa83"][mode-5]))
			slab(ui,b,0,0,dx-4,dy-4,"00000000","00000000",c,10,3.8)
	var sx=w-side
	if mode==7:
		swatches(ui,sx,6,side-4,h-12,2)
		arrows(ui,4,5,left-8,h-10,controls)
	elif mode==6:
		swatches(ui,sx,5,43,h-10,1)
		arrows(ui,sx+47,5,side-51,h-10,controls)
	else:
		var color_height=clampf(h-274,86,h*0.34)
		swatches(ui,sx,5,side-4,color_height,3)
		arrows(ui,sx,10+color_height,side-4,h-color_height-15,controls)

func swatches(ui,x,y,w,h,cols):
	var k=ui.palette_key()
	var colors=ui.QUICK_COLORS.get(k,[8,1,2,3,4,7]).slice(0,6)
	if mode==7 and k in ["hair_color","brow_color","beard_color","frame"]: colors=[8,1,2,3,4,5,6,7]
	var rows=ceili(float(colors.size())/cols)
	var dx=w/cols
	var dy=minf(dx*1.35,h/rows)
	for i in colors.size():
		var id=colors[i]
		var color=ui.D.tone(id,ui.PALETTES[k],k)
		var b=ui.btn(ui.picker,"",x+dx*(i%cols),y+dy*int(i/cols),dx-2,dy-2,ui.choose.bind(k,id),"00000000")
		b.accessibility_name="Teinte "+str(i+1)
		var on=id==ui.a[k] and not ui.a.custom.has(k)
		slab(ui,b,1,1,dx-4,dy-4,Color(color).lightened(0.11),color,["05aa80","ff5726","91c91a"][mode-5] if on else "ffffff",8,3.2 if on else 1.8)
		if on:
			b.accessibility_description="Sélectionnée"
			ui.label(b,"✓",0,0,dx-2,dy-2,17,ui.legible_on(color))
	if h-rows*dy>=42:
		button(ui,ui.picker,"+",x,y+rows*dy,w-2,42,ui.open_colors,"white",21).accessibility_name="Toutes les couleurs"

func arrows(ui,x,y,w,h,fields):
	var p=ui.picker
	var style=["","green","gold"][mode-5]
	if fields.is_empty():
		button(ui,p,"Couleurs",x,y,w,42,ui.open_colors,style,14)
		button(ui,p,"Aléatoire",x,y+48,w,42,ui.shuffle_avatar,style,14)
		button(ui,p,"Dressing",x,y+96,w,42,ui.open_island_closet,style,14)
		return
	var stride=minf(57,(h-43.0)/fields.size())
	var glyphs={"gap":["→←","←→"],"size":["−","+"],"tall":["−","+" ],"y":["↑","↓"],"rot":["↶","↷"],"x":["←","→"]}
	for i in fields.size():
		var field=fields[fields.size()-i-1]
		var limit=ui.limit(field)
		for j in 2:
			var next=clampi(ui.a[field]+2*j-1,0,limit[1])
			var kind=field.get_slice("_",1)
			var label="" if kind in ["gap","size","tall"] else glyphs[kind][j]
			var b=button(ui,p,label,x+j*w/2,y+stride*i,w/2-1,stride-2,ui.choose.bind(field,next),style,19)
			if not label:
				var glyph=AdjustMark.new()
				glyph.kind=kind
				glyph.large=j==1
				glyph.tint=Color(WHITE if mode==6 else CHARCOAL)
				glyph.mouse_filter=Control.MOUSE_FILTER_IGNORE
				ui.place(b,glyph,0,0,b.size.x,b.size.y)
			b.accessibility_name=("Diminuer · " if j==0 else "Augmenter · ")+limit[0]
			b.accessibility_description="%d / %d"%[ui.a[field],limit[1]]
			b.disabled=next==ui.a[field]
			if b.disabled: b.modulate.a=0.56
	button(ui,p,"Réinitialiser",x,y+stride*fields.size(),w,42,ui.reset_adjustments,style,14)

# The console grids display the individual ink layers on white. Reuse the
# authored masks and colour channels, without the adjacent eye, nose or skin.
func feature_sprite(ui,b,d,key,id):
	if key not in ["island_eye","island_brow","island_mouth"]: return false
	var index=["island_eye","island_brow","island_mouth"].find(key)
	var file=["Eye%03d","Eyebrow%02d","Mouth%03d"][index]%(id-1)
	var src=ui.Island.face_tex(file)
	if not src: return false
	var icon=TextureRect.new()
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.texture=src
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/channels.gdshader")
	mat.set_shader_parameter("quality",1)
	mat.set_shader_parameter("mode",[1,3,2][index])
	if index==0:
		mat.set_shader_parameter("painted_eye",true)
		mat.set_shader_parameter("eye_paint",ui.D.eye_paint(d))
	mat.set_shader_parameter("greyscale",index==1)
	mat.set_shader_parameter("tint",Color("171b1b") if index==1 else ui.D.color(d,ui.palette_key(),ui.PALETTES[ui.palette_key()]))
	if index==2:
		mat.set_shader_parameter("upper",ui.D.upper_lip(d))
		mat.set_shader_parameter("hide_lipstick",ui.Island.lipstick_hidden(d))
	icon.material=mat
	var size=src.get_size()
	# Source cells include an asymmetric margin towards the nose.
	# Centre the visible ink and keep a gutter inside the selection bezel.
	var ink=src.get_meta("eye_rect",Rect2(Vector2.ZERO,size))
	var bounds=ink.size.max(size*.73)
	var factor=minf((b.size.x-18)/bounds.x,(b.size.y-18)/bounds.y)
	var origin=b.size/2-ink.get_center()*factor
	b.clip_contents=true
	ui.place(b,icon,origin.x,origin.y,size.x*factor,size.y*factor)
	return true

class AdjustMark extends Control:
	var tint: Color
	var kind: String
	var large: bool
	func _draw():
		var c=size/2
		var radius=minf(c.x,c.y)*.68
		var axes=[Vector2.RIGHT,Vector2.LEFT]
		if kind=="tall": axes=[Vector2.UP,Vector2.DOWN]
		if kind=="size":
			axes=[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)]
		draw_circle(c,radius*(.33 if large else .20),tint,true,-1,true)
		for axis in axes:
			var ray=axis.normalized()
			var end=c+axis*radius*(.90 if large else .32)
			var from=c+axis*radius*(.45 if large else .94)
			var root=end+ray*radius*(-.29 if large else .29)
			var wing=ray.orthogonal()*radius*.25
			draw_line(from,root,tint,2.,true)
			draw_colored_polygon(PackedVector2Array([end,root+wing,root-wing]),tint)

# A small, interactive procession of the owner's Mii. The featured actor
# stays in front and the original bottom navigation stays reachable.
func channel_home(ui):
	mode=5
	light="eefbf9"
	dark="abc5c4"
	stroke="749592"
	active=["2abd9e","087860","21645d"]
	var p=ui.page
	var w=ui.W
	var h=ui.H-76
	var people=ui.active()
	var draft=not ui.db.draft.is_empty()
	var person=ui.db.draft if draft else ui.current()
	var first=not draft and people.is_empty()
	slab(ui,p,0,0,w,h,"def5f4","fbffff","abcac8",0,0,8)
	slab(ui,p,0,0,w,64,light,dark,stroke,0)
	ui.symbol(p,"brand",14,12,42,"106c66")
	ui.label(p,"Place Mii",65,6,w-219,50,25,CHARCOAL,true,0)
	var music=ui.db.settings.music
	icon(ui,p,"music" if music else "muted","Couper la musique" if music else "Activer la musique",w-145,9,47,45,ui.setting_home.bind("music"),"white")
	var score=button(ui,p,"",w-92,9,81,45,ui.go.bind("Arcade"),"white")
	ui.symbol(score,"star",10,10,24,"287366")
	ui.label(score,ui.db.points,35,0,40,45,16,CHARCOAL)
	score.accessibility_name="Arcade, %d étoiles"%ui.db.points
	var vh=h-204
	var side=minf(85,w*.205)
	ui.view=ui.stage(p,0,68,w,vh)
	var x=w/2
	var size_px=minf(vh*.42,w*.72)
	var y=vh-10
	var actor=ui.view.put(person,x,y,size_px,-.08)
	if ui.db.settings.motion: actor.animate()
	var tap=ui.btn(p,"",x-size_px*.32,68+y-size_px*.98,size_px*.64,size_px*.98,ui.edit_featured,"00000000")
	tap.accessibility_name="Ouvrir "+person.name+" dans l’Atelier"
	var cast=people.filter(func(d): return d!=person)
	if first or (draft and people.is_empty()): cast=[ui.starter(0),ui.starter(1),ui.starter(2),ui.starter(6)]
	for i in mini(cast.size(),4):
		var sign_x=-1 if i%2==0 else 1
		var place=Vector2(x+sign_x*w*(.105 if i<2 else .174),vh*(.237 if i<2 else .51))
		var tall=minf(vh*(.21 if i<2 else .256),w*.31)
		var other=ui.view.put(cast[i],place.x,place.y,tall,-sign_x*.28)
		if ui.db.settings.motion: other.animate()
		var hit=ui.btn(p,"",place.x-maxf(22,tall*.275),68+place.y-tall,maxf(44,tall*.55),tall,ui.choose_avatar if people else ui.go.bind("Créer"),"00000000")
		hit.accessibility_name="Choisir un Mii" if people else "Créer un Mii"
	if not ui.db.settings.motion: ui.freeze_preview(ui.view.vp)
	var callbacks=[ui.edit_featured,ui.open_dressing,ui.go.bind("Studio photo"),ui.go.bind("Ma Plaza"),ui.go.bind("Arcade"),ui.go.bind("Outils")]
	var gap=minf(108,vh/3.5)
	for i in 6:
		var col=int(i/3)
		var bx=10 if not col else w-side-10
		var by=68+vh*.5+gap*(i%3-1)-37
		var b=button(ui,p,"",bx,by,side,74,callbacks[i],"white")
		ui.symbol(b,ui.hub.MARKS[i],(side-34)/2,8,34,"137c71")
		ui.label(b,["Atelier","Dressing","Photo","Île","Arcade","Outils"][i],1,43,side-2,25,15,CHARCOAL)
		b.accessibility_name=ui.hub.TILES[i]
	var title=("Brouillon · " if draft else "")+person.name
	if people.size()>1 and not draft:
		button(ui,p,title+"  ›",w*.18,h-128,w*.64,46,ui.choose_avatar,"white",21)
	else: ui.label(p,title,10,h-129,w-20,48,23,ui.ink)
	button(ui,p,"Animations",11,h-68,w*.44,54,ui.performance.open.bind(ui,person),"",18)
	button(ui,p,"Reprendre" if draft else ("Créer mon Mii" if first else "Modifier"),w*.44+21,h-68,w*.56-32,54,ui.go.bind("Créer") if first else ui.edit_featured,"active",18)
	ui.hub.dock()
