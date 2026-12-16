extends "res://scripts/plaza_module.gd"
const Social=preload("res://scripts/neighbors.gd")
const GAMES=["Course d’obstacles","Bowling","Calcul express","Réflexes","Piste de danse"]
const RULES=["Saute quand la haie approche du Mii.","Vise le centre pour faire tomber les quilles.","Trouve la somme avant la fin du temps.","Attends le vert. Un faux départ vaut zéro.","Touche la flèche quand elle atteint le cercle."]
const COLORS=["36a387","2263ba","e27b24","cc365a","7943bd"]
const ARROWS=["‹","›","↑","↓"]
var team=[]
var game=0
var state="menu"
var players=1
var turn=0
var scores=[]
var seed_value
var random=RandomNumberGenerator.new()
var clock
var points
var round_id
var remain
var choices=[]
var pads=[]
var target
var jump
var pins=[]
var status
var goal
var view
var pawn
var moving
var prompt
var feedback
var secret=-1
var suspects=[]
var asking=[]
var excluded=[]
var accused=-1
var grid_people=[]

func draw(app):
	prepare(app)
	if ui.route=="Qui est-ce ?":
		if secret<0: new_riddle()
		riddle()
		return
	match state:
		"menu": menu()
		"ready","results": result()
		"play": field()

func player(n):
	if n<team.size() and Social.active(ui.db,team[n]): return ui.db.people[team[n]]
	return roster[n%roster.size()]

func menu():
	if team.size()==2: title(player(0).name+"    contre    "+player(1).name,79,20)
	else: picker(79)
	row(["Solo","2 joueurs","3 joueurs","4 joueurs"],134,count,players-1)
	var step=(h-273)/5
	for i in 5:
		var b=button("",195+i*step,start.bind(i),false,16,w-32,step-10)
		var y=b.size.y/2
		ui.panel(b,9,y-30,60,60,COLORS[i],17)
		ui.symbol(b,["body","quality","plus","star","music"][i],21,y-18,36,ui.WHITE)
		ui.label(b,GAMES[i],83,y-31,w-156,34,19,ui.ink,true,0)
		ui.label(b,"Record   ·   "+str(ui.db.scores.get("party"+str(i),0)),83,y+1,w-156,25,14,ui.ink,false,0)
		ui.label(b,"›",w-86,y-24,45,48,29,ui.ink)
	title("Une manche chacun sur le même téléphone",h-65,15)

func count(i):
	team.clear()
	players=i+1
	refresh()

func start(i):
	game=i
	scores=[]
	turn=0
	state="ready"
	seed_value=randi()
	refresh()

func result():
	var complete=state=="results"
	var d=player(turn)
	title(GAMES[game],86,26)
	var hero=preview(d,151,h-529)
	if ui.db.settings.motion:
		var gesture=14 if complete and scores.max()==0 else (23 if complete else 0)
		hero.animate().play(gesture,true)
		if complete and scores.max()>0: ui.celebrate(p,Vector2(w/2,151+(h-529)*0.5),w*0.34)
	if complete:
		title("Résultats   ·   "+("+2 ★" if scores.max()>0 else "Essaie encore"),h-366,21)
		for j in scores.size():
			title(("★   " if scores[j]==scores.max() else "")+"%s    ·    %d pts"%[player(j).name if team else "Joueur "+str(j+1),scores[j]],h-318+44*j,17)
	else:
		title("Joueur %d sur %d    ·    %s"%[turn+1,players,d.name],h-352,21)
		title(RULES[game],h-284,16)
		title("5 essais   ·   Jusqu’à 500 points",h-229,16)
		if scores: title("Joueur précédent   ·   %d points"%scores[-1],h-181)
	button("Rejouer" if complete else "Jouer",h-128,start.bind(game) if complete else begin,true)
	button("Autres jeux",h-69,reset)

func begin():
	state="play"
	random.seed=seed_value
	round_id=0
	points=0
	refresh()

func field():
	status=title("",81,19)
	var height=h-359
	var box=ui.panel(p,16,136,w-32,height,COLORS[game],20)
	box.clip_contents=true
	view=ui.stage(box,0,0,w-32,height)
	pawn=view.put(player(turn),86,height-52,166,0.27)
	prompt=ui.label(box,"",12,12,box.size.x-24,88,30,ui.WHITE)
	var ground=height-52
	var middle=box.size.x/2
	pins=[]
	if game==0:
		ui.panel(box,0,ground,box.size.x,57,"ffe8af",0)
		moving=ui.panel(box,360,ground-49,19,49,"f45447",4)
		ui.panel(moving,0,11,19,9,"fff6dc",1)
	elif game==1:
		ui.panel(box,middle-84,104,168,height-122,"ffdd95",13)
		for j in 10:
			var line=0 if j==0 else (1 if j<3 else (2 if j<6 else 3))
			var x=middle-10+36*(j-line*(line+1)/2-line*0.5)
			var pin=ui.panel(box,x,199-line*26,20,36,"fffaf4",10,2)
			ui.panel(pin,1,9,18,6,"e92743",3)
			pins.append(pin)
		moving=ui.panel(box,0,ground-24,43,43,"382878",22,3)
		for j in 3: ui.panel(moving,12+j*7,8+7*(j%2),5,5,"151439",3)
	elif game==3:
		moving=ui.panel(box,middle+5,ground-174,121,121,"ec2341",61,4,4)
	elif game==4:
		ui.panel(box,middle+19,ground-77,79,79,"421683",40,0,5)
		moving=ui.label(box,"",middle+20,0,77,77,50,"fff991")
	pads=[]
	var n=[1,1,4,1,4][game]
	for i in n:
		pads.append(button("",h-129,answer.bind(i),true,16+i*(w-24)/n,(w-24)/n-8,84))
		pads[-1].add_theme_font_size_override("font_size",26)
	feedback=title(RULES[game],h-210,15)
	setup_round()

func setup_round():
	if round_id>=5:
		scores.append(points)
		if turn+1==players:
			state="results"
			var key="party"+str(game)
			ui.db.scores[key]=maxi(int(ui.db.scores.get(key,0)),scores.max())
			if scores.max()>0: award(2)
			if players==2: Social.record(ui,Social.index_of(ui.db,player(0)),Social.index_of(ui.db,player(1)),6)
		else:
			turn+=1
			state="ready"
		refresh()
		return
	if ui.db.settings.motion:
		pawn.animate().speed=1.0
		pawn.motion.play([10,0,8,0,21][game],true)
	status.text="J%d   ·   Essai %d / 5   ·   %d pts"%[turn+1,round_id+1,points]
	clock=0.0
	jump=-5.0
	remain=0.0
	goal=random.randf_range(1.35,2.38)
	target=random.randi_range(0,3)
	for b in pads: b.disabled=false
	match game:
		0: pads[0].text="Sauter"
		1:
			goal=random.randf_range(0,PI)
			pads[0].text="Lancer"
			for pin in pins: pin.visible=true
		2:
			var a=random.randi_range(3,27)
			var b=random.randi_range(5,24)
			prompt.text="%d + %d = ?"%[a,b]
			for i in 4: pads[i].text=str(a+b+(i-target)*2)
		3: pads[0].text="Maintenant !"
		4:
			moving.text=ARROWS[target]
			for i in 4: pads[i].text=ARROWS[i]

func answer(i):
	if state!="play" or remain>0: return
	match game:
		0:
			if clock-jump>0.72: jump=clock
		1:
			var score=roundi(10*(1-abs(sin(clock*3.4+goal))))*10
			for j in score/10: pins[j].visible=false
			moving.position.y=236
			finish(score)
		2: finish(maxi(10,100-int(clock*16)) if i==target else 0)
		3: finish(maxi(5,110-int(120*(clock-goal))) if clock>=goal else 0)
		4: finish(maxi(0,100-int(245*abs(clock-goal))) if i==target else 0)

func finish(score):
	points+=score
	if ui.db.settings.motion:
		pawn.motion.speed=2.1
		pawn.motion.play(15 if score else 14)
		if score>=90: ui.celebrate(view,Vector2(86,view.size.y-134),76)
	feedback.text="Bravo !   + %d"%score if score else "Raté !"
	ui.tone(851 if score else 182)
	for b in pads: b.disabled=true
	remain=0.76
	round_id+=1

func tick(dt):
	if ui.route!="Mii Party" or state!="play": return
	if remain>0:
		remain-=dt
		if remain<=0:
			feedback.text=RULES[game]
			setup_round()
		return
	clock+=minf(dt,0.1)
	match game:
		0:
			var lift=sin(PI*clampf((clock-jump)/0.7,0,1))*95
			pawn.position.y=(52-view.size.y/2+lift)/100
			moving.position.x=76+(1.0-clock/goal)*(view.size.x-80)
			if clock>=goal: finish(clampi(int((lift-37)*1.8),0,100))
		1:
			moving.position.x=view.size.x/2-21+sin(clock*3.4+goal)*61
			if clock>=6: finish(0)
		2:
			if clock>=5: finish(0)
		3:
			prompt.text="Vite !" if clock>=goal else "Attends…"
			moving.get_theme_stylebox("panel").bg_color=Color("2be889" if clock>=goal else "ff943c")
			if clock>=goal+1: finish(0)
		4:
			moving.position.y=39+(view.size.y-167)*clock/goal
			if clock>=goal+0.45: finish(0)

func reset():
	state="menu"
	refresh()

func back():
	if ui.route=="Mii Party" and state!="menu": reset()
	else: ui.hub.back("Ma Plaza")

func leave():
	team.clear()
	state="menu"
	secret=-1

const QUESTIONS=["Lunettes ?","Barbe ?","Cheveux clairs ?","Haut bleu ?","Yeux foncés ?","Peau claire ?","Sourire ?","Accessoire ?"]
func test(d,i):
	return [d.glasses!=0,d.beard!=0,Data.color(d,"hair_color",Data.HAIR).get_luminance()>0.44,Data.Outfit.top(d).b>Data.Outfit.top(d).r,Data.color(d,"iris",Data.EYES).get_luminance()<0.46,Data.color(d,"skin",Data.SKIN).get_luminance()>0.62,d.mood<=1,Data.Outfit.head_id(d)!=0][i]

func new_riddle():
	grid_people=ui.active().duplicate()
	grid_people.shuffle()
	grid_people=grid_people.slice(0,9)
	var i=0
	while grid_people.size()<6:
		var d=ui.demo(i)
		i+=1
		if not grid_people.any(func(other): return other.name==d.name): grid_people.append(d)
	secret=randi()%grid_people.size()
	asking=[]
	excluded=[]
	accused=-1

func riddle():
	var turn_over=accused>=0
	var text="Qui se cache dans la grille ?"
	if turn_over: text=("Bravo !  +2 ★" if secret==accused else "C’était "+grid_people[secret].name)
	elif asking:
		text=QUESTIONS[asking[-1]]+"   "+("Oui" if test(grid_people[secret],asking[-1]) else "Non")
	title(text,78,21)
	var span=(w-24)/3
	var height=(h-379)/3
	var stage_view=ui.stage(p,0,128,w,h-379)
	for i in grid_people.size():
		var d=grid_people[i]
		var x=16+(i%3)*span
		var y=128+int(i/3)*height
		var b=button("",y,guess.bind(i),i==secret and turn_over,x,span-8,height-8)
		b.accessibility_name=d.name
		b.disabled=turn_over or i in excluded
		if i in excluded or (turn_over and i!=secret): b.modulate.a=0.33
		else:
			var hero=stage_view.put(d,x+(span-8)/2,y-128+height-35,height-42)
			if turn_over and ui.db.settings.motion: hero.animate().play(1 if secret==accused else 18)
		ui.label(b,d.name,4,height-38,span-16,26,14,ui.WHITE if i==secret and turn_over else ui.ink)
	p.move_child(stage_view,-1)
	if turn_over:
		button("Nouvelle enquête",h-133,again,true)
		return
	title("Touche un portrait pour répondre",h-242,17)
	for i in 8:
		var b=button(QUESTIONS[i],h-194+46*int(i/2),ask.bind(i),false,16+i%2*(w-24)/2,(w-40)/2,42)
		b.disabled=i in asking

func again():
	new_riddle()
	refresh()

func ask(k):
	if k in asking or accused>=0: return
	asking.append(k)
	for i in grid_people.size():
		if test(grid_people[i],k)!=test(grid_people[secret],k) and i not in excluded: excluded.append(i)
	refresh()

func guess(i):
	if accused>=0 or i in excluded: return
	accused=i
	if i==secret: award(2)
	refresh()
