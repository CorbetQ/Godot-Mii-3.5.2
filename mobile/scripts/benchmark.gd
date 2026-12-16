extends RefCounted

const Life=preload("res://scripts/life.gd")
const Options=preload("res://scripts/options.gd")
const LEVELS=[5,45,120,250,500]
const WARM_US=650000
const SAMPLE_US=2000000
const TIMEOUT_US=20000000

var ui
var prefs:
	get: return ui.prefs
var running=false
var results=[]
var best={}
var previous={}
var message=""
var sim
var container
var status
var heading
var bar
var level
var quality
var started
var warmed
var measured
var last
var samples=[]
var original_fps
var saver

func reset():
	results.clear()
	best={}
	previous={}
	message=""

func draw(settings):
	ui=settings.ui
	if results:
		summary()
		return
	var h=prefs.h
	var w=prefs.w
	var g=prefs.extra/5
	prefs.box(0,125)
	prefs.badge(prefs.p,"quality",18,30,62)
	var width=w-98-(100 if prefs.opts.crowd_limit!=500 else 12)
	prefs.line("Affichage sur l’île",19,16,true,98,width)
	prefs.line("%s   ·   %d Mii"%[Options.QUALITY[prefs.opts.quality],prefs.opts.crowd_limit],52,24,false,98,width)
	prefs.line("Tester la Plaza en 3D",153+g,22)
	var steps=[
		["01","De 5 à 500 Mii","La foule grandit par paliers sur une île de test."],
		["02","Objectif de 30 images par seconde","Le test mesure la fluidité et les ralentissements."],
		["03","À toi de valider","Seul l’affichage est limité. Tous tes Mii restent là."]]
	for i in 3:
		var y=202+g*1.5+i*(74+g)
		ui.panel(prefs.p,0,y+3,44,44,prefs.soft,15)
		ui.label(prefs.p,steps[i][0],0,y+3,44,44,17,prefs.tint)
		prefs.line(steps[i][1],y-3,17,false,56)
		prefs.line(steps[i][2],y+23,15,true,56)
	var note="Laisse l’appli ouverte pendant le test."
	if ui.experience.saving: note="Économiseur actif. Le résultat peut être plus bas."
	prefs.line(message if message else note,h-160,16,true,0,w,1)
	prefs.action("Lancer le benchmark",h-115,start,true)
	prefs.action("Capacité de stockage   ›",h-52,prefs.storage.open.bind(prefs))
	if prefs.opts.crowd_limit!=500:
		var b=ui.btn(prefs.p,"Rétablir",w-91,36,81,48,ui.set_preference.bind("crowd_limit",500),prefs.soft,prefs.tint,14,16)
		b.accessibility_name="Rétablir la limite de 500 Mii"

func start():
	if running: return
	reset()
	original_fps=Engine.max_fps
	saver=ui.experience.saving
	Engine.max_fps=30 if saver else 60
	running=true
	for child in prefs.p.get_children():
		child.visible=false
		child.queue_free()
	var w=prefs.w
	var h=prefs.h
	heading=prefs.line("Préparation de la Plaza",0,21,false,0,w,1)
	status=prefs.line("Chargement de la scène…",42,16,true,0,w,1)
	container=ui.place(prefs.p,Control.new(),0,92,w,h-278)
	container.clip_contents=true
	ui.panel(prefs.p,0,h-155,w,10,prefs.soft,5)
	bar=ui.panel(prefs.p,0,h-155,8,10,ui.accent,5)
	prefs.line("Les réglages restent inchangés pendant le test.",h-118,16,true,0,w,1)
	prefs.action("Annuler le test",h-52,cancel)
	begin(0,0)

func begin(index,profile):
	level=index
	quality=profile
	started=Time.get_ticks_usec()
	warmed=0
	measured=0
	samples.clear()
	heading.text="%d Mii   ·   %s"%[LEVELS[level],Options.QUALITY[quality]]
	status.text="Préparation de la scène…"
	bar.size.x=maxf(8,prefs.w*level/LEVELS.size())
	var avatars=[]
	for i in LEVELS[level]: avatars.append(ui.demo(i%8))
	sim=Life.new()
	sim.ui=ui
	sim.people=avatars
	var height=minf(ui.H-439,382)
	sim.scene=ui.stage(container,0,0,ui.W,height,quality)
	# Scale the presentation only. The render target stays at Plaza resolution.
	sim.scene.scale=Vector2.ONE*minf(container.size.x/ui.W,container.size.y/height)
	sim.scene.position=(container.size-sim.scene.size*sim.scene.scale)/2
	sim.scene.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	sim.populate(quality,true,0)
	sim.walks=preload("res://scripts/walks.gd").new()
	sim.walks.setup(sim,sim.crowd.positions,712)
	sim.walks.arrival_grace=0.0

func dispose():
	if sim and is_instance_valid(sim.scene):
		sim.scene.visible=false
		sim.scene.queue_free()
	sim=null

func stop():
	if not running: return
	running=false
	dispose()
	Engine.max_fps=original_fps
	reset()

func cancel():
	stop()
	message="Test interrompu. Aucun réglage modifié."
	ui.go("Réglages")

func tick(dt):
	if not is_instance_valid(container) or not container.is_inside_tree():
		stop()
		return
	var now=Time.get_ticks_usec()
	if now-started>TIMEOUT_US:
		cancel()
		return
	var crowd=sim.crowd
	if crowd.ready_count<LEVELS[level]:
		status.text="Préparation des portraits   ·   %d / %d"%[crowd.ready_count,LEVELS[level]]
		return
	crowd.arrival=crowd.ready_count
	crowd.advance(dt)
	crowd.limits=crowd.target_limits
	sim.auto_frame()
	var cam=sim.decor.cam
	cam.position=sim.frame_origin
	cam.look_at(sim.frame_aim)
	crowd.update_detail(dt,sim.scene,cam,-1,quality)
	sim.walks.advance(dt,sim.scene,crowd)
	sim.decor.paint_town.set_shader_parameter("flow",crowd.timer*0.68)
	for i in sim.scene.actors.size():
		if i<sim.decor.cast_shadows.size(): sim.decor.cast_shadows[i].position=sim.scene.actors[i].position+Vector3.UP*0.023
	if not warmed:
		warmed=now
		status.text="Stabilisation de la scène…"
	if now-warmed<WARM_US: return
	if not measured:
		measured=now
		last=now
		return
	# Monotonic wall time includes actual GPU pacing. Godot delta can be clamped.
	samples.append((now-last)/1000.0)
	last=now
	var elapsed=now-measured
	status.text="Mesure   ·   %.1f i/s   ·   %d %s"%[samples.size()*1000000.0/elapsed,samples.size(),"image" if samples.size()==1 else "images"]
	bar.size.x=prefs.w*(level+minf(1,elapsed/float(SAMPLE_US)))/LEVELS.size()
	if elapsed>=SAMPLE_US:
		var row=score(samples,LEVELS[level],quality)
		results.append(row)
		if row.ok: best=row
		dispose()
		var next=next_probe(level,row)
		if next:
			begin(next[0],next[1])
		else:
			running=false
			Engine.max_fps=original_fps
			if best.is_empty(): best=results[0]
			ui.go("Réglages")

static func score(times,count,profile):
	var ordered=times.duplicate()
	ordered.sort()
	var fps=1000.0*times.size()/maxf(0.001,times.reduce(func(a,b):return a+b,0.0))
	var p90=ordered[ceili(ordered.size()*0.9)-1]
	return {"count":count,"quality":profile,"fps":fps,"p90":p90,"ok":fps>=28 and p90<=45}

# Repeat an overloaded tier at reduced resolution. Only try high quality
# once the whole plaza fits. Never recommend a pair that was not measured.
static func next_probe(index,row):
	if row.quality==2: return []
	if not row.ok: return [index,0] if row.quality==1 else []
	if index+1==LEVELS.size(): return [index,2] if row.quality==1 else []
	return [index+1,1 if index==0 else row.quality]

func summary():
	var w=prefs.w
	var h=prefs.h
	prefs.box(0,121)
	prefs.badge(prefs.p,"quality",16,29,60)
	var caption="Réglages appliqués" if previous else ("Profil recommandé" if best.ok else "Objectif non atteint · Minimum")
	prefs.line(caption,14,16,true,92)
	prefs.line("%s   ·   %d Mii"%[Options.QUALITY[best.quality],best.count],44,23,false,92)
	prefs.line("%.1f i/s   ·   %.1f ms au 90ᵉ percentile"%[best.fps,best.p90],79,15,true,92)
	prefs.line("Profil",138,15,true,6,90)
	prefs.line("Mii",138,15,true,96,55,1)
	prefs.line("i/s",138,15,true,157,63,1)
	prefs.line("P90",138,15,true,222,w-300,1)
	var step=minf(54,(h-365)/6)
	for i in results.size():
		var row=results[i]
		var y=173+i*step
		if row==best: ui.panel(prefs.p,0,y-1,w,step-2,prefs.soft,10)
		prefs.line(Options.QUALITY[row.quality],y,16,false,6,90)
		prefs.line(str(row.count),y,16,false,96,55,1)
		prefs.line("%.1f"%row.fps,y,16,false,157,63,1)
		prefs.line("%.1f ms"%row.p90,y,15,false,222,w-300,1)
		prefs.line("OK" if row.ok else "Lent",y,15,true,w-70,65,1)
	prefs.line("90 % des images ont pris au plus le temps P90.",h-184,15,true,0,w,1)
	prefs.line("Économiseur actif pendant le test." if saver else "La limite concerne uniquement les Mii affichés.",h-156,15,true,0,w,1)
	prefs.action("Rétablir mes réglages" if previous else "Appliquer ce profil et cette limite",h-114,apply,not previous)
	var half=(w-10)/2
	ui.btn(prefs.p,"Refaire le test",0,h-52,half,52,start,ui.card,ui.ink,16,15)
	ui.btn(prefs.p,"Stockage   ›",half+10,h-52,half,52,prefs.storage.open.bind(prefs),ui.card,ui.ink,16,15)

func apply():
	var values=ui.db.settings.duplicate()
	var old={}
	if previous:
		values.merge(previous,true)
	else:
		old={"quality":values.quality,"crowd_limit":values.crowd_limit}
		values.quality=best.quality
		values.crowd_limit=best.count
	if ui.save_preferences(values,""):
		previous=old
		ui.go("Réglages")
