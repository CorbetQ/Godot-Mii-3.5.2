extends Node
const Meme=preload("res://scripts/meme_scene.gd")
const NAMES=["Qui est-ce ?","Mémoire express","Course des bulles","Guess the Meme","Écho musical","Pile au centre"]
const RULES=["Retrouve le visage montré parmi les portraits.","Retourne les cartes et rassemble les paires.","Glisse ton Mii, attrape les bulles bleues et évite les rouges.",
	"Chaque bonne réponse ajoute le Mii à ta bibliothèque. Vise 60 % pour les étoiles.",
	"Écoute les notes et touche les couleurs dans le même ordre. La suite gagne une note à chaque tour.",
	"Touche le bouton quand le curseur traverse la zone verte. Une erreur coûte deux secondes."]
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
var paused=false
var pause_button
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
var quiz=[]
var choices=[]
var answers=[]
var question=0
var sequence=[]
var pads=[]
var cursor=0
var prompt
var pointer
var zone
var phase=0.0
var track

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
	var area=ui.panel(root,(w-area_w)/2,top,area_w,h-top-30,ui.card,23,3,1)
	var y=14 if wide else 35
	ui.label(area,NAMES[id],0,y,area_w,39,23,ui.ink)
	var desc=ui.label(area,RULES[id],15,y+41,area_w-30,67,16,ui.ink,false)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if not wide and game==3:
		Meme.place_scene(ui,area,3,Rect2(12,y+114,area_w-24,h-top-225-y-124))
	elif not wide:
		var v=ui.stage(area,0,y+115,area_w,h*0.25)
		var d=actor.duplicate(true)
		d.pose=2
		v.put(d,area_w/2,h*0.24,h*0.225)
	var record="Record   ·   "+str(previous)
	if game==3: record+="     •     %d / 40 Mii"%Meme.Cast.collected(ui.db.people)
	ui.label(area,record,0,h-top-225,area_w,35,16,ui.ink)
	for i in 3:
		ui.btn(area,["5 scènes","10 scènes","40 scènes"][i] if game==3 else ["Facile","Normal","Expert"][i],10+i*(area_w-15)/3,h-top-175,(area_w-15)/3-6,43,ui.difficulty.bind(i),ui.accent if i==level else ui.card,"ffffff" if i==level else ui.ink,14)
	ui.btn(area,"Jouer",23,h-top-114,area_w-46,54,begin,ui.accent,"ffffff",20)
	var count=[6,8,12][level]
	for i in count:
		var d=ui.active()[i].duplicate(true) if i<ui.active().size() else ui.demo(i)
		# Use distinct outfits for lookalikes, including duplicate imports.
		d.color=i
		d.custom.erase("color")
		d.outfit.top=""
		d.shirt=0
		pool.append(d)

func begin():
	if playing: return
	for n in root.get_children():
		if n!=self and n is Control and n.position.y>=66: n.queue_free()
	var wide=w>h
	var y=68 if wide else 82
	timer_label=ui.label(root,"",15,y,140,38,19,ui.ink)
	score_label=ui.label(root,"",w-188,y,165,38,19,ui.ink,true,2)
	field=ui.place(root,Control.new(),16,y+47,w-32,h-y-65)
	seconds=[[50,45,38],[60,53,45],[40,36,32],[0,0,0],[60,65,75],[28,25,24]][game][level]
	goal=[[3,5,7],[3,4,6],[8,12,16],[5,10,40],[3,5,7],[5,8,12]][game][level]
	points=0
	playing=true
	pause_button=ui.btn(root,"Pause",w-99,11,84,44,pause_game,ui.WHITE,ui.INK,16)
	match game:
		0: guess_round()
		1: memory()
		2: race()
		3:
			quiz=range(Meme.TITLES.size())
			quiz.shuffle()
			quiz.resize(goal)
			meme_round()
		4: echo_game()
		5: precision()

# Keep delayed turns on the playfield's clock, including the memory
# mismatch and the notes in Écho musical. A pause must freeze both.
func wait_turn(duration):
	var timer=Timer.new()
	timer.one_shot=true
	field.add_child(timer)
	timer.start(duration)
	timer.timeout.connect(timer.queue_free)
	return timer.timeout

func pause_game():
	if not playing or paused: return
	paused=true
	field.process_mode=Node.PROCESS_MODE_DISABLED
	var status="%s · %d sur %d"%[NAMES[game],points,goal]
	if game!=3: status+=" · %d s restantes"%ceili(seconds)
	ui.hub.confirm("Partie en pause",status,"Reprendre",resume_game,"Quitter la partie",ui.go.bind("Arcade"),true)

func resume_game():
	paused=false
	field.process_mode=Node.PROCESS_MODE_INHERIT

func _process(delta):
	if not playing or paused or game==3: return
	if game==4 and locked: return
	seconds-=delta
	timer_label.text="%d s"%max(0,ceil(seconds))
	score_label.text="%d / %d"%[points,goal]
	if seconds<=0: finish(false)
	elif points>=goal: finish(true)
	elif game==2: advance(delta)
	elif game==5: move_pointer(delta)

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
	ui.thumbnail(b,pool[target],150,145)
	for i in pool.size():
		var card=ui.glass(field,(185 if wide else 0)+i%columns*tw,top+int(i/columns)*th,tw-7,th-7,guess.bind(i))
		ui.thumbnail(card,pool[i],tw-7,th-7)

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
		ui.symbol(cover,"brand",(tw-17)/2-20,(th-20)/2-20,40,"ffffff")
		var face=ui.place(b,Control.new(),0,0,tw-7,th-8)
		face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.thumbnail(face,pool[deck[i]],tw-7,th-8)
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
		await wait_turn(0.7)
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
	if ui.db.settings.motion: player.animate()

func _input(e):
	if playing and not paused and game==2 and (e is InputEventMouseButton or e is InputEventMouseMotion):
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
			if player.motion: player.motion.play(3 if drop[1] else 6)
			points=max(0,points+(-1 if drop[1] else 1))
			ui.tone(195 if drop[1] else 887)
		if collision or y>field.size.y:
			drops.erase(drop)
			b.queue_free()

func finish(won):
	if not playing: return
	playing=false
	pause_button.queue_free()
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
	var title="Bravo !" if won else "Temps écoulé"
	if game==3: title=("%d / %d  ·  "%[points,goal])+("Bravo !" if won else "Bien tenté !")
	ui.label(box,title,0,20,364,44,26,ui.ink)
	ui.label(box,"%d points    ·    +%d étoiles"%[score,stars],0,81,364,34,18,ui.ink)
	ui.btn(box,"Rejouer",24,143,316,51,ui.go.bind("Partie"),ui.accent,"ffffff")
	ui.btn(box,"Retour à l’arcade",24,209,316,48,ui.go.bind("Arcade"),ui.card,ui.ink)

static func options(correct):
	var rest=range(Meme.TITLES.size())
	rest.erase(correct)
	rest.shuffle()
	var result=rest.slice(0,3)
	result.append(correct)
	result.shuffle()
	return result

func meme_round():
	locked=false
	for n in field.get_children():
		field.remove_child(n)
		n.queue_free()
	target=quiz[question]
	choices=options(target)
	answers.clear()
	timer_label.text="%d / %d"%[question+1,goal]
	score_label.text="%d pts"%(points*100)
	var size=field.size
	var wide=w>h
	var split=size.x*0.52 if wide else 0.0
	var left=split+12 if wide else 0.0
	var width=size.x-left
	var bh=clampf((size.y-100)/4.0,56,75) if wide else clampf((size.y-350)/2,66,92)
	var y=(size.y-bh*2-75)/2 if wide else size.y-2*bh-90
	var frame=Rect2(0,0,split,size.y) if wide else Rect2(0,0,size.x,y-24)
	ui.panel(field,0,0,frame.size.x,frame.size.y,ui.surface,18)
	var picture=frame.grow(-6)
	if not wide: picture.size.y-=46
	Meme.place_scene(ui,field,target,picture)
	if not wide:
		prompt=ui.label(field,"Quel est ce mème ?",0,frame.size.y-50,size.x,44,20,ui.ink)
	for i in 4:
		var bw=(width-10)/2
		var b=ui.glass(field,left+i%2*(bw+10),y+int(i/2)*(bh+8),bw,bh-2,choose_meme.bind(i),14)
		var txt=ui.label(b,Meme.TITLES[choices[i]],6,2,bw-12,bh-6,16,ui.ink)
		txt.add_theme_font_size_override("font_size",15)
		txt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		answers.append(b)

func choose_meme(slot):
	if not playing or locked: return
	locked=true
	var correct=choices[slot]==target
	if correct: points+=1
	ui.tone(910 if correct else 220)
	score_label.text="%d pts"%(points*100)
	for i in 4:
		var b=answers[i]
		b.disabled=true
		var win=choices[i]==target
		if win or i==slot:
			b.add_theme_stylebox_override("disabled",ui.style("097754" if win else "b7233e",14))
			b.get_child(0).add_theme_color_override("font_color",Color.WHITE)
			b.get_child(0).text=("✓  " if win else "×  ")+Meme.TITLES[choices[i]]
	var left=answers[0].position.x
	var last=question+1==goal
	var msg=Meme.Cast.award(ui,target) if correct else "Raté !"
	if correct: ui.celebrate(field,answers[slot].get_rect().get_center(),answers[slot].size.x*0.36)
	if correct and w<=h:
		prompt.text=msg
		msg="Collection  %d/40"%Meme.Cast.collected(ui.db.people)
	ui.btn(field,msg+("   Résultats  ›" if last else "   Suivant  ›"),left,answers[2].get_rect().end.y+13,field.size.x-left,51,next_meme,"087653" if correct else ui.accent,ui.WHITE,16)

func next_meme():
	if not playing or not locked: return
	question+=1
	if question==goal: finish(points*5>=goal*3)
	else: meme_round()

const KEYS=["1668cd","b61b55","087754","7832ae"]
const NOTES=[262,330,392,523]
func echo_game():
	var side=minf(184,minf((field.size.x-12)/2,(field.size.y-65)/2))
	var x=field.size.x/2-side-6
	var y=field.size.y/2-side+22
	prompt=ui.label(field,"",0,y-57,field.size.x,42,19,ui.ink)
	for i in 4:
		var b=ui.btn(field,["Do","Mi","Sol","Do +"][i],x+(i%2)*(side+12),y+int(i/2)*(side+12),side,side,play_key.bind(i),KEYS[i],ui.WHITE,26,21)
		pads.append(b)
	sequence=[randi()%4]
	score_label.text="0 / %d"%goal
	timer_label.text="%d s"%int(seconds)
	echo_round()

func pulse(i):
	ui.tone(NOTES[i])
	var b=pads[i]
	b.modulate=Color(1.7,1.7,1.7)
	b.scale=Vector2.ONE*0.89
	var tween=b.create_tween().set_parallel()
	tween.tween_property(b,"scale",Vector2.ONE,0.27)
	tween.tween_property(b,"modulate",Color.WHITE,0.32)

func echo_round(extend=true):
	locked=true
	cursor=0
	if extend: sequence.append(randi()%4)
	prompt.text="Regarde et écoute"
	await wait_turn(0.52)
	for k in sequence:
		if not playing or not is_inside_tree(): return
		pulse(k)
		prompt.text="♪  "+pads[k].text
		await wait_turn([0.75,0.61,0.48][level])
	prompt.text="À toi !"
	locked=false

func play_key(i):
	if not playing or locked: return
	pulse(i)
	if sequence[cursor]!=i:
		seconds-=3
		ui.toast("Réessaie   − 3 s")
		echo_round(false)
		return
	cursor+=1
	if cursor==sequence.size():
		points+=1
		score_label.text="%d / %d"%[points,goal]
		if points>=goal: finish(true)
		else: echo_round()
	else: prompt.text="%d sur %d"%[cursor,sequence.size()]

func precision():
	var mid=field.size.y/2
	var size=minf(225,mid-42)
	var view=ui.stage(field,0,0,field.size.x,mid-26)
	var d=actor.duplicate(true)
	d.pose=2
	view.put(d,field.size.x/2,mid-30,size)
	track=ui.panel(field,14,mid-8,field.size.x-28,42,ui.surface,21)
	zone=ui.panel(track,0,1,track.size.x*[0.32,0.23,0.16][level],40,"12ad78",15)
	zone.position.x=(track.size.x-zone.size.x)/2
	pointer=ui.panel(track,0,-12,13,66,ui.accent,6,3)
	ui.btn(field,"Stop !",field.size.x/2-139,mid+65,278,60,hit,ui.accent,ui.WHITE,23,27)

func move_pointer(dt):
	phase+=dt*[2.9,3.8,4.7][level]
	pointer.position.x=(track.size.x-13)*(0.5+0.5*sin(phase-PI/2))

func hit():
	if not playing or locked: return
	var at=pointer.position.x+6.5
	if at>=zone.position.x and at<=zone.get_rect().end.x:
		points+=1
		ui.tone(920)
		zone.position.x=randf_range(22,track.size.x-zone.size.x-22)
	else:
		seconds-=2
		ui.tone(200)
	locked=true
	await wait_turn(0.25)
	locked=false
