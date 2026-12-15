extends RefCounted
# Common controls on the 432-point safe surface used by Studio Rouge.
const Data=preload("res://scripts/avatar_data.gd")
const Store=preload("res://scripts/store.gd")
const Motion=preload("res://scripts/motion.gd")
const Decor=preload("res://scripts/diorama.gd")
var ui
var p
var w
var h
var roster=[]
var person
var day
var date
var scene
var decor

func prepare(app):
	ui=app
	p=app.page
	w=app.W
	h=app.H
	date=Time.get_date_dict_from_system()
	day=date.year*10000+date.month*100+date.day
	roster=ui.active()
	person=ui.current()
	if not roster:
		roster=[person,ui.demo(0),ui.demo(2),ui.demo(3)]
		for d in roster: d.stats={}
	if not person.has("stats"): person.stats={}
	var home=ui.btn(p,"",w-60,11,45,44,ui.go.bind("Accueil"),ui.WHITE)
	ui.symbol(home,"home",9,8,27,ui.RED)
	home.accessibility_name="Accueil"

func refresh():
	ui.go(ui.route)

func choose(delta):
	var ids=[]
	for i in ui.db.people.size():
		if not ui.db.people[i].get("trash",false): ids.append(i)
	if ids: ui.selected=ids[posmod(ids.find(ui.selected)+delta,ids.size())]
	refresh()

func picker(y):
	title(person.name if ui.selected>=0 else "Aperçu · "+person.name,y,19,66, w-132)
	if ui.active().size()>1:
		button("‹",y,choose.bind(-1),false,16,46)
		button("›",y,choose.bind(1),false,w-62,46)

func title(txt,y,fs=16,x=16,width=-1):
	return ui.label(p,txt,x,y,w-32 if width<0 else width,44,fs,ui.ink)

func button(txt,y,action,active=false,x=16,width=-1,height=46):
	return ui.btn(p,txt,x,y,w-32 if width<0 else width,height,action,ui.accent if active else ui.card,ui.WHITE if active else ui.ink,16,14)

func row(names,y,action,selected=-1):
	var step=(w-24)/names.size()
	for i in names.size():
		var choice=button(names[i],y,action.bind(i),i==selected,16+i*step,step-8)
		if i==selected:
			choice.accessibility_description="Sélectionné"
			ui.panel(choice,(step-40)/2,40,32,3,ui.legible_on(ui.accent),2)

func slider(txt,y,v,lo,hi,action):
	var name=title(txt,y,15,12,108)
	var s=ui.place(p,HSlider.new(),128,y,w-199,44)
	ui.style_slider(s)
	s.min_value=lo
	s.max_value=hi
	s.step=1
	s.value=v
	var caption=title(str(v),y,15,w-65,52)
	s.value_changed.connect(func(value):
		caption.text=str(int(value))
		action.call(int(value)))
	s.drag_ended.connect(func(changed):
		if changed: ui.save())
	s.accessibility_name=name.text
	return s

func preview(d,y,height,close=false,x=16,width=-1):
	if width<0: width=w-32
	ui.panel(p,x,y,width,height,ui.surface,18)
	var v=ui.stage(p,x,y,width,height)
	var actor=v.put(d,width/2,height,height*0.92)
	if close: v.fit_portrait(actor)
	else: v.fit_full_body(actor,12)
	return actor

func stage(y,height,width=-1):
	if width<0: width=w-32
	var box=ui.panel(p,(w-width)/2,y,width,height,ui.surface,18)
	box.clip_contents=true
	scene=ui.stage(box,0,0,420,420)
	scene.scale=Vector2.ONE*width/420
	scene.position.y=(height-width)/2
	return box

func backdrop(id,light=0):
	decor=Decor.new()
	scene.vp.add_child(decor)
	decor.build(scene,id,light)

func award(amount):
	ui.db.points=mini(1000000000,ui.db.points+amount)
	ui.db.scores["plaza_day"]=day
	ui.save()

func need_person():
	if ui.selected>=0: return false
	ui.toast("Enregistre d’abord un Mii dans la bibliothèque")
	return true

func tick(_dt): pass
func leave(): pass
func receive(_kind,_value): pass
func back(): ui.hub.back("Ma Plaza")
