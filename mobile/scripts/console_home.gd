extends RefCounted

const ART=preload("res://scripts/console_tile.gdshader")
const COLORS=["00b3ac","ee4665","ee8b12","28a166","8152d9","3173c8"]

func update_time(clock):
	clock.text=Time.get_time_string_from_system().left(5)

func focus_cover(outlines,index):
	for i in outlines.size(): outlines[i].visible=i==index

func build(ui,hub):
	var red=ui.db.settings.console==8
	var page=ui.page
	var w=ui.W
	var h=ui.H-hub.BAR_HEIGHT
	var draft=not ui.db.draft.is_empty()
	var person=ui.db.draft if draft else ui.current()
	var first=not draft and ui.selected<0
	var tile_w=(w-64)/3
	var row=minf(tile_w+34,h*.222)
	var end=h-row*2-12
	var hero=ui.panel(page,0,60,w,end-64,ui.canvas_color,0)
	ui.visuals.skin.tone(ui,hero,ui.canvas_color,w,end-64,ui.visuals.skin.Role.HERO)
	var bar=ui.panel(page,0,0,w,60,ui.canvas_color,0)
	ui.visuals.skin.tone(ui,bar,ui.canvas_color,w,60,ui.visuals.skin.Role.HEADER)
	var x=18
	if not red:
		var avatar=ui.btn(page,"",x,8,44,44,ui.choose_avatar if ui.selected>=0 else ui.go.bind("Créer"),ui.card,ui.ink,14,22)
		avatar.accessibility_name="Changer de Mii" if ui.selected>=0 else "Créer un Mii"
		var clock=ui.label(page,"",w-220,6,66,47,18,ui.ink)
		update_time(clock)
		var tick=Timer.new()
		clock.add_child(tick)
		tick.timeout.connect(update_time.bind(clock))
		tick.start(1.)
		ui.thumbnail(avatar,person,44,44,true)
		x+=56
	else:
		ui.symbol(page,"brand",x,12,36,ui.ink)
		x+=46
	ui.label(page,"Mii Plaza",x,4,w-(173 if red else 224)-x,52,24,ui.ink,true,0)
	var music=ui.db.settings.music
	var song=ui.btn(page,"",w-151,8,45,44,ui.setting_home.bind("music"),"00000000")
	song.accessibility_name="Couper la musique" if music else "Activer la musique"
	ui.symbol(song,"music" if music else "muted",10,10,24,ui.ink)
	var score=ui.btn(page,"",w-96,8,80,44,ui.go.bind("Arcade"),"00000000")
	ui.symbol(score,"star",8,9,26,ui.ink if red else "f3a322")
	ui.label(score,ui.db.points,35,0,43,44,18,ui.ink)
	score.accessibility_name="Arcade, %d étoiles"%ui.db.points

	var cy=(end+60)/2
	if not draft and not first and ui.active().size()>1:
		ui.btn(page,"Changer de Mii  ›",22,cy-111,166,43,ui.choose_avatar,"00000000",ui.tab_tint,16)
	else:
		var status="BROUILLON" if draft else ("MODÈLE" if first else "MON MII")
		ui.label(page,status,24,cy-105,w*.42,30,16,ui.tab_tint,true,0)
	ui.label(page,person.name,22,cy-78,w*.44,65,46,ui.ink,true,0)
	var title="Reprendre  ›" if draft else ("Créer mon Mii" if first else "Modifier  ›")
	var edit=ui.btn(page,title,22,cy+3,166,49,ui.go.bind("Créer") if first else ui.edit_featured,ui.RED,ui.WHITE,18,6)
	if red: ui.highlight(edit)
	ui.btn(page,"Animations",22,cy+62,166,45,ui.performance.open.bind(ui,person),ui.card,ui.ink,16,6)

	var vw=w*.55
	var vh=end-69
	ui.view=ui.stage(page,w-vw,60,vw,vh)
	ui.view.lighting.glasshouse(ui.db.settings.quality>0 and ui.db.settings.occlusion)
	var host=ui.view.put(person,vw/2,vh*.94,minf(vh*.90,vw*1.38),-.09)
	ui.view.fit_full_body(host,vh*.06)
	if not red:
		# The shoe line moves as the automatic framing adapts to hair and hats.
		var floor_y=60+vh/2-host.position.y*ui.view.units
		var shadow=ui.paint(page,"contact",w-vw/2-61,floor_y-9,122,20)
		page.move_child(shadow,ui.view.get_index())
	if ui.db.settings.motion:
		host.animate()
		var hit=ui.btn(page,"",w-vw+20,66,vw-20,vh-10,ui.react.bind(host),"00000000")
		hit.accessibility_name="Faire réagir le Mii"
	else: ui.freeze_preview(ui.view.vp)

	var actions=[ui.edit_featured,ui.open_dressing,ui.go.bind("Studio photo"),ui.go.bind("Ma Plaza"),ui.go.bind("Arcade"),ui.go.bind("Outils")]
	var outlines=[]
	for i in 6:
		var tile_h=row-34
		var b=ui.btn(page,"",20+(tile_w+12)*(i%3),end+6+row*int(i/3),tile_w,row-3,actions[i],"00000000",ui.ink,16,4)
		b.accessibility_name=hub.TILES[i]
		if not red:
			var frame=ui.panel(b,-5,-5,tile_w+10,tile_h+10,ui.visuals.skin.marker,5)
			frame.material=null
			ui.panel(frame,3,3,tile_w+4,tile_h+4,ui.canvas_color,3).material=null
			outlines.append(frame)
			frame.visible=i==0
			b.focus_entered.connect(focus_cover.bind(outlines,i))
			b.mouse_entered.connect(focus_cover.bind(outlines,i))
		var art=ui.panel(b,0,0,tile_w,tile_h,ui.card if red else COLORS[i],4)
		if not ui.contrast:
			var mat=ShaderMaterial.new()
			mat.shader=ART
			mat.set_shader_parameter("extent",Vector2(tile_w,tile_h))
			mat.set_shader_parameter("index",i)
			art.material=mat
		elif red:
			art.add_theme_stylebox_override("panel",ui.style(ui.card,1,0,1))
		var side=roundf(minf(tile_h,tile_w)*.57)
		var mark=ui.symbol(b,hub.MARKS[i],(tile_w-side)/2,(tile_h-side)/2,side,ui.WHITE)
		ui.label(b,hub.TILES[i],-3,tile_h+1,tile_w+6,27,16,ui.ink)
		if ui.db.settings.motion and ui.db.settings.effects:
			mark.pivot_offset=Vector2.ONE*side/2
			mark.scale=Vector2.ONE*.8
			mark.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(mark,"scale",Vector2.ONE,.22).set_delay(i*.028)
	hub.dock()
