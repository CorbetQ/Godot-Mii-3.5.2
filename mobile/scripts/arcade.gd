extends Node
const D=preload("res://scripts/avatar_data.gd")
const NAMES=["Qui est-ce ?","Mémoire express","Course des bulles"]
const RULES=["Retrouve le visage montré parmi les portraits.","Retourne les cartes et rassemble les paires.","Glisse ton avatar, attrape les bulles bleues et évite les rouges."]
var ui
var root
var w
var h
var game
var level
var field
var points=0
var goal=0
var seconds=0.0
var playing=false
var timer_label
var score_label
var pool=[]
var cards=[]
var flipped=-1
var locked=false
var target
var drops=[]
var delay=0
var player
var px
var player_y
var actor={}
var record_key

func open(app,id,difficulty):
	ui=app
	root=ui.page
	w=ui.W
	h=ui.H
	game=id
	level=difficulty
	actor=ui.current()
	record_key=NAMES[id]+" "+str(level+1)
	var previous=int(ui.db.scores.get(record_key,0))
	var wide=w>h
	var top=69 if wide else 104
	var area_w=min(w-30,430)
	var area=ui.glass(root,(w-area_w)/2,top,area_w,h-top-30,func(): pass,23)
	var y=14 if wide else 35
	ui.label(area,NAMES[id],0,y,area_w,39,23,ui.ink)
	var desc=ui.label(area,RULES[id],15,y+41,area_w-30,67,16,ui.ink,false)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not wide:
		var v=ui.stage(area,0,y+115,area_w,h*0.25)
		var d=actor.duplicate(true)
		d.pose=2
		v.put(d,area_w/2,h*0.24,h*0.225)
	ui.label(area,"Record   ·   "+str(previous),0,h-top-225,area_w,35,16,ui.ink)
	for i in 3:
		ui.btn(area,["Facile","Normal","Expert"][i],10+i*(area_w-15)/3,h-top-175,(area_w-15)/3-6,43,ui.difficulty.bind(i),ui.accent if i==level else ui.card,"ffffff" if i==level else ui.ink,14)
	ui.btn(area,"Jouer",23,h-top-114,area_w-46,54,begin,"74b929","ffffff",20)
	var count=[6,8,12][level]
	for i in count:
		var d=ui.active()[i].duplicate(true) if i<ui.active().size() else D.fresh(i)
		if i>=ui.active().size():
			d.hair=i%12
			d.color=i%12
		# Use distinct outfits for lookalikes, including duplicate imports.
		d.color=i
		d.custom.erase("color")
		d.shirt=0
		pool.append(d)

func begin():
	for n in root.get_children():
		if n!=self and n is Control and n.position.y>=66: n.queue_free()
	var wide=w>h
	var y=68 if wide else 82
	timer_label=ui.label(root,"",15,y,140,38,19,ui.ink)
	score_label=ui.label(root,"",w-188,y,165,38,19,ui.ink,true,2)
	field=ui.place(root,Control.new(),16,y+47,w-32,h-y-65)
	seconds=[[50,45,38],[60,53,45],[40,36,32]][game][level]
	goal=[[3,5,7],[3,4,6],[8,12,16]][game][level]
	points=0
	playing=true
	match game:
		0: guess_round()
		1: memory()
		2: race()

func _process(delta):
	if not playing: return
	seconds-=delta
	timer_label.text="%d s"%max(0,ceil(seconds))
	score_label.text="%d / %d"%[points,goal]
	if seconds<=0: finish(false)
	elif points>=goal: finish(true)
	elif game==2: advance(delta)

func guess_round():
	for child in field.get_children(): child.queue_free()
	var wide=w>h
	var columns=4 if wide else 3
	var width=field.size.x-(185 if wide else 0)
	var top=0 if wide else 167
	var tw=width/columns
	var th=min(tw*1.35,(field.size.y-top)/ceil(pool.size()/float(columns)))
	top+=(field.size.y-top-th*ceil(pool.size()/float(columns)))/2
	target=randi()%pool.size()
	var b=ui.panel(field,(field.size.x-150)/2 if not wide else 0,0,150,151,ui.card,19,5)
	ui.thumbnail(b,pool[target],150,145,false,false)
	for i in pool.size():
		var card=ui.glass(field,(185 if wide else 0)+i%columns*tw,top+int(i/columns)*th,tw-7,th-7,guess.bind(i))
		ui.thumbnail(card,pool[i],tw-7,th-7,false,false)

func guess(id):
	if not playing: return
	if id==target:
		points+=1
		guess_round()
	else:
		seconds-=3
		ui.toast("Essaie encore   − 3 s")

func memory():
	var deck=[]
	for i in goal: deck.append_array([i,i])
	deck.shuffle()
	var cols=4 if goal==4 or w>h else 3
	var tw=field.size.x/cols
	var th=min(tw*1.42,field.size.y/ceil(deck.size()/float(cols)))
	var top=(field.size.y-th*ceil(deck.size()/float(cols)))/2
	for i in deck.size():
		var b=ui.glass(field,(i%cols)*tw,top+int(i/cols)*th,tw-7,th-8,flip.bind(i))
		var cover=ui.panel(b,5,5,tw-17,th-20,ui.accent,13)
		ui.paint(cover,"brand",(tw-17)/2-20,(th-20)/2-20,40,40,"ffffff")
		var face=ui.place(b,Control.new(),0,0,tw-7,th-8)
		face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.thumbnail(face,pool[deck[i]],tw-7,th-8,false,false)
		face.hide()
		cards.append({"face":face,"cover":cover,"id":deck[i]})

func flip(i):
	if locked or not playing or cards[i].face.visible: return
	cards[i].face.show()
	cards[i].cover.hide()
	if flipped<0:
		flipped=i
		return
	if cards[i].id==cards[flipped].id: points+=1
	else:
		locked=true
		await get_tree().create_timer(0.7).timeout
		if not playing: return
		for j in [i,flipped]:
			cards[j].face.hide()
			cards[j].cover.show()
		locked=false
	flipped=-1

func race():
	ui.paint(field,"sky",0,0,field.size.x,field.size.y)
	var v=ui.stage(field,0,0,field.size.x,field.size.y)
	px=field.size.x/2
	player_y=field.size.y-53
	player=v.put(actor,px,field.size.y-4,106)

func _input(e):
	if playing and game==2 and (e is InputEventMouseButton or e is InputEventMouseMotion):
		var pos=field.get_local_mouse_position()
		if pos.y>=0:
			px=clampf(pos.x,24,field.size.x-24)
			player.position.x=(px-field.size.x/2)/100

func advance(dt):
	delay-=dt
	if delay<=0:
		delay=[0.78,0.64,0.49][level]
		var bad=randf()<0.26
		var b=ui.panel(field,randf_range(3,field.size.x-45),0,42,42,"f45865" if bad else "00a9ef",21,3,2)
		ui.panel(b,9,6,17,9,"ffffffaa",6)
		ui.label(b,"×" if bad else "+",0,4,42,34,21,"ffffff")
		drops.append([b,bad])
	for drop in drops.duplicate():
		var b=drop[0]
		b.position.y+=dt*field.size.y*[0.37,0.53,0.7][level]
		var x=b.position.x+21
		var y=b.position.y+21
		var collision=abs(x-px)<44 and abs(y-player_y)<55
		if collision:
			points=max(0,points+(-1 if drop[1] else 1))
			ui.tone(195 if drop[1] else 887)
		if collision or y>field.size.y:
			drops.erase(drop)
			b.queue_free()

func finish(won):
	playing=false
	var stars=(level+1)*5 if won else 0
	var score=points*100+max(0,int(seconds))*int(won)
	ui.db.points+=stars
	ui.db.scores[record_key]=max(score,ui.db.scores.get(record_key,0))
	if actor.has("stats"):
		actor.stats[NAMES[game]]=max(score,actor.stats.get(NAMES[game],0))
	ui.save()
	field.queue_free()
	timer_label.hide()
	score_label.hide()
	var y=(h-282)/2+18
	var box=ui.panel(root,w/2-182,y,364,282,ui.card,24,8)
	ui.label(box,"Bravo !" if won else "Temps écoulé",0,20,364,44,26,ui.ink)
	ui.label(box,"%d points    ·    +%d étoiles"%[score,stars],0,81,364,34,18,ui.ink)
	ui.btn(box,"Rejouer",24,143,316,51,ui.go.bind("Partie"),ui.accent,"ffffff")
	ui.btn(box,"Retour à l’arcade",24,209,316,48,ui.go.bind("Arcade"),ui.card,ui.ink)
