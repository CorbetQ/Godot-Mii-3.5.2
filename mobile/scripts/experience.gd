extends RefCounted

const THEMES=["Rubis","Océan","Forêt","Prune","Corail"]
const BASE=["e41c36","1257aa","00725e","713392","bf391c"]
const FPS=[30,60,120]
const CACHE="user://portraits-v2"
var ui
var frame_time=0.0
var count=0
var multiplier=1.0
var slow=0
var fast=0
var hits=0
var info
var unfolded=false
var saving=false
var cache_files=[]
var check_power=0.0
var actual=0
var last_scene

func init(app):
	ui=app
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	cache_files=Array(DirAccess.get_files_at(CACHE))
	cache_files.sort_custom(func(a,b): return FileAccess.get_modified_time(CACHE+"/"+a)<FileAccess.get_modified_time(CACHE+"/"+b))
	trim()
	configure()

func configure():
	saving=ui.native and ui.native.has_method("powersaver") and ui.native.powersaver()
	Engine.max_fps=30 if saving else FPS[ui.db.settings.limit]
	multiplier=1.0
	slow=0
	fast=0

func trim():
	while cache_files.size()>128:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE+"/"+cache_files.pop_front()))

func forget():
	for file in cache_files:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CACHE+"/"+file))
	cache_files.clear()
	ui.thumbs.clear()
	hits=0
	ui.toast("Cache des portraits vidé")

func load_portrait(key):
	var path=key+".png"
	if not ui.db.settings.disk or not cache_files.has(path): return
	var image=Image.load_from_file(CACHE+"/"+path)
	if image and not image.is_empty() and image.get_width()<=600:
		if ui.thumbs.size()>=96: ui.thumbs.erase(ui.thumbs.keys()[0])
		ui.thumbs[key]=ImageTexture.create_from_image(image)
		hits+=1

func remember(key,image):
	if not ui.db.settings.disk: return
	var path=key+".png"
	if image.save_png(CACHE+"/"+path)==OK:
		cache_files.erase(path)
		cache_files.append(path)
		trim()

func signal_press(text,primary):
	var tone=740 if primary else 580
	if text in ["‹","Annuler","Retour","Fermer","−"]: tone=400
	elif text in ["+","›","Suivant"]: tone=830
	elif "nregistrer" in text or "ppliquer" in text: tone=990
	if not ui.soundtrack.feedback(text): ui.tone(tone)
	if ui.native and ui.native.has_method("feedback") and ui.db.settings.haptic:
		ui.native.feedback(ui.db.settings.haptic)

func change(i,key):
	ui.set_preference(key,i)

func show():
	var prefs=ui.prefs
	var opt=ui.db.settings
	var w=prefs.w
	var p=prefs.p
	var gap=prefs.extra/6
	prefs.line("Ambiance de Studio Rouge" if opt.console else "Ambiance",0,20)
	var width=(w+6)/5
	for i in 5:
		var b=ui.btn(p,("✓ " if i==opt.theme else "")+THEMES[i],i*width,39,width-6,48,change.bind(i,"theme"),BASE[i],ui.WHITE,15,16)
		b.material=null
		b.accessibility_name=THEMES[i]+(", sélectionné" if i==opt.theme else "")
	prefs.line("Retour haptique",103+gap,18)
	prefs.choice(139+gap,["Aucun","Léger","Marqué"],"haptic",[0,1,2])
	prefs.toggle(205+2*gap,78,"Barre rétractable","Toucher la poignée en bas","collapse")
	prefs.toggle(294+3*gap,78,"Rotation automatique","Disposition adaptée en paysage","rotate")
	prefs.toggle(383+4*gap,78,"Effets d’interface","Transitions et animation des icônes","effects",opt.motion)
	prefs.action("Performances et rendu   ›",478+5*gap,prefs.open.bind("Performances"),true)
	prefs.action("Revenir aux réglages",prefs.h-52,prefs.open.bind(""))

func render_settings():
	var prefs=ui.prefs
	var opts=ui.db.settings
	var g=prefs.extra/6
	prefs.line("Limite d’images par seconde",0,19)
	prefs.choice(37,["30","60","120"],"limit",[0,1,2])
	prefs.toggle(103+g,72,"Qualité adaptative","Ajuste la définition des vues 3D","adaptive")
	prefs.toggle(185+g*2,72,"Cache des portraits","128 vignettes locales au maximum","disk")
	prefs.toggle(267+g*3,72,"Ombres de contact","Assombrit les creux des vêtements","occlusion")
	prefs.toggle(349+g*4,72,"Lissage renforcé","Anticrénelage 4× en qualité élevée","smooth")
	var half=(prefs.w-12)/2
	ui.btn(prefs.p,"Diagnostic et moteur   ›",0,442+g*5,half,52,prefs.open.bind("Diagnostic"),ui.card,ui.ink)
	ui.btn(prefs.p,"Régler la qualité 3D",half+12,442+g*5,half,52,prefs.open.bind("Affichage"),ui.card,ui.ink)
	prefs.action("Benchmark   ·   3D et stockage   ›",prefs.h-52,prefs.open.bind("Benchmark"),true)

func diagnostics():
	var prefs=ui.prefs
	var w=prefs.w
	prefs.box(0,225)
	prefs.line("Diagnostic en direct",16,21,false,20)
	prefs.line(RenderingServer.get_video_adapter_name(),54,15,true,20,w-40)
	prefs.line(RenderingServer.get_current_rendering_method()+"   ·   "+RenderingServer.get_current_rendering_driver_name(),83,16,true,20,w-40)
	info=prefs.line("",121,18,false,20,w-40)
	prefs.line("Économie Android   ·   30 i/s" if saving else "Dernière scène 3D   ·   "+str(actual)+" i/s",157,16,true,20)
	prefs.line("%d vignettes   ·   %d rechargées"%( [cache_files.size(),hits] ),185,15,true,20)
	prefs.action("Vider le cache",243,forget)
	var supported=ui.native and ui.native.has_method("vulkanmode")
	var active=supported and ui.native.vulkanmode()
	prefs.line("Vulkan expérimental",322,21)
	prefs.line("Essai au prochain démarrage sur Android.",365,16,true)
	prefs.line("Retour automatique à OpenGL au suivant.",396,16,true)
	var b=prefs.action("Annuler l’essai" if active else "Tester Vulkan au prochain lancement",450,vulkan.bind(not active),true)
	b.disabled=not supported
	prefs.action("Retour aux performances",prefs.h-52,prefs.open.bind("Performances"))

func vulkan(enable):
	if not ui.native.tryvulkan(enable): return ui.toast("Vulkan indisponible sur cet appareil")
	ui.go("Réglages")

func adapt(dt):
	frame_time+=dt
	count+=1
	if frame_time<0.7: return
	check_power+=frame_time
	if check_power>=8:
		check_power=0.0
		if ui.native and ui.native.has_method("powersaver") and ui.native.powersaver()!=saving: configure()
	var rate=roundi(count/frame_time)
	frame_time=0
	count=0
	if is_instance_valid(info) and info.is_inside_tree():
		info.text="%d i/s    ·    %.1f Mo de textures"%[rate,Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0]
	var stage
	if ui.route=="Ma Plaza": stage=ui.life.scene
	elif ui.route in ["Accueil","Atelier","Fiche"]: stage=ui.view
	elif ui.route=="Dressing": stage=ui.closet.preview
	if not is_instance_valid(stage) or not stage.is_inside_tree() or stage.vp.render_target_update_mode==SubViewport.UPDATE_DISABLED: return
	actual=rate
	if not ui.db.settings.adaptive or ui.baking: return
	if last_scene!=stage.get_instance_id():
		last_scene=stage.get_instance_id()
		multiplier=1.0
		fast=0
		slow=0
		return
	var target=Engine.max_fps
	slow=slow+1 if rate<target*0.72 else 0
	fast=fast+1 if rate>target*0.93 else 0
	if slow<3 and fast<6: return
	var prev=multiplier
	multiplier=clampf(multiplier+(-0.15 if slow>=3 else 0.1),0.65,1.0)
	slow=0
	fast=0
	if is_equal_approx(prev,multiplier): return
	var factor=[1.0,1.65,2.2][ui.db.settings.quality]
	if ui.route=="Ma Plaza" and ui.life.people.size()>45 and ui.db.settings.quality==1: factor=1.35
	stage.vp.size=Vector2i(stage.size*maxf(0.85,factor*multiplier))
	if ui.route=="Ma Plaza": ui.life.still_frames=3

func sidebar(side):
	var page=ui.page
	var h=ui.size.y
	var root=ui.place(page,Control.new(),-side,0,side,h)
	ui.panel(root,0,0,side,h,ui.card,0)
	var x=side/2
	var w=minf(side-36,470)
	if ui.route=="Accueil":
		var team=ui.active()
		ui.label(root,"Tes habitants" if team else "Les modèles",x-w/2,28,w,48,27,ui.ink)
		ui.paint(root,"portrait_stage",x-w/2,91,w,h-458)
		var stage=ui.stage(root,x-w/2,91,w,h-458)
		var count=mini(3,team.size()) if team else 3
		var height=minf(w*0.58,h-500)
		for i in count:
			var d=team[i] if team else ui.demo(i)
			var offset=[0,-1,1][i] if count==3 else (i-0.5 if count==2 else 0)
			var back=absf(offset)
			var guest=stage.put(d,w*(0.5+0.29*offset),h-481-back*18,height*(1-back*0.26),-0.32*offset)
			guest.position.z=-back*0.8
			if ui.db.settings.motion: guest.animate()
		if not ui.db.settings.motion: ui.freeze_preview(stage.vp)
		ui.label(root,"Raccourcis",x-w/2,h-349,w,54,23,ui.ink)
		var items=[["Face2Mii","face",ui.face_creator.start.bind(ui)],["Poses","body",ui.go.bind("Poses")],["Cinéma","gallery",ui.go.bind("Cinéma")],["Recevoir un QR","scan",ui.open_inbox]]
		for i in items.size():
			var entry=items[i]
			var b=ui.btn(root,entry[0],x-w/2,h-285+68*i,w,58,entry[2],ui.muted_theme,ui.tab_tint,18,17)
			ui.symbol(b,entry[1],17,14,29,ui.tab_tint)
		return
	ui.panel(root,x-w/2,20,w,56,ui.RED,22)
	ui.label(root,"Mii Plaza",x-w/2,20,w,56,26,ui.WHITE)
	ui.paint(root,"portrait_stage",x-w/2,94,w,h-403)
	var hero=ui.stage(root,x-w/2,94,w,h-403)
	var avatar=ui.current()
	var model=hero.put(avatar,w/2,h-403,228,-0.16)
	hero.fit_full_body(model,21)
	ui.freeze_preview(hero.vp)
	ui.label(root,avatar.name,x-w/2,h-303,w,52,25,ui.ink)
	for i in 5:
		var b=ui.tab(root,ui.hub.TABS[i],x-w/2,h-247+i*48,w,43,ui.hub.tab.bind(i),ui.route==ui.hub.TABS[i],true)
		b.disabled=ui.route=="Partie"
