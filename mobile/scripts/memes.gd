extends "res://scripts/plaza_module.gd"
const Sets=preload("res://scripts/meme_scene.gd")
const VERSION="plaza-memes-1"
var state="home"
var answers=["","","",""]
var set_id=0
var clip=0
var pack=[]
var pending=[]
var order=[]
var index=0
var choice=-1
var editing=-1

static func validate(levels):
	if not levels is Array or levels.size()>30: return []
	var checked=[]
	for item in levels:
		if not item is Dictionary or not item.get("answers") is Array or item.answers.size()!=4: return []
		var unique=[]
		for ans in item.answers:
			if not ans is String or ans.length()>28 or ans.strip_edges()=="" or ans.strip_edges().to_lower() in unique: return []
			unique.append(ans.strip_edges().to_lower())
		var d=Store.valid_avatar(item.get("avatar"))
		if d.is_empty(): return []
		for key in ["scene","clip"]:
			var n=item.get(key)
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or n!=int(n) or n<0 or n>=(40 if key=="scene" else Motion.NAMES.size()): return []
		# Never export internal IDs, birthdays or library metadata.
		d.raw=""
		d.birthday=""
		d.nick=""
		checked.append({"avatar":d,"answers":item.answers.duplicate(),"scene":int(item.scene),"clip":int(item.clip)})
	return checked

func draw(app):
	prepare(app)
	pack=validate(ui.db.get("levels",[]))
	match state:
		"home": library()
		"editing": edit()
		"import": review()
		"play": play()

func set_state(mode):
	state=mode
	refresh()

func library():
	title("Guess the Meme",80,25)
	title("Mon pack   ·   %d / 30 scènes"%pack.size(),127,17)
	if pack:
		index=posmod(index,pack.size())
		var level=pack[index]
		illustrate(level.avatar,level.scene,level.clip)
		title(level.answers[0],421,17)
		row(["‹",str(index+1)+" · Modifier","Retirer","›"],475,browse)
	else:
		ui.Games.Meme.place_scene(ui,p,3,Rect2(16,163,w-32,256))
		title("Crée ta première devinette.",438,18)
	button("+   Nouvelle scène",h-223,create,true)
	row(["Jouer","Partager","Importer"],h-161,options)
	button("Jouer aux 40 mèmes classiques",h-79,ui.open_game.bind(3))

func browse(i):
	match i:
		0,3: index+=-1 if i==0 else 1
		1:
			var d=pack[index]
			editing=index
			answers=d.answers.duplicate()
			clip=d.clip
			set_id=d.scene
			state="editing"
		2:
			if editing!=index:
				editing=index
				ui.toast("Touche encore Retirer pour confirmer")
				return
			pack.remove_at(index)
			save_pack()
			editing=-1
	refresh()

func create():
	if pack.size()>=30: return ui.toast("Le pack est complet")
	editing=-1
	answers=["","","",""]
	set_state("editing")

func edit():
	if editing<0: picker(89)
	else: title("Modifier   ·   "+pack[editing].avatar.name,89,21)
	illustrate(person if editing<0 else pack[editing].avatar,set_id,clip)
	row(["Décor %d   ›"%(set_id+1),Motion.NAMES[clip]+"   ›"],414,cycle)
	for j in 4:
		ui.field(p,answers[j],"Bonne réponse" if j==0 else "Proposition "+str(j+1),16,473+j*49,w-32,change_answer.bind(j),28)
	button("Enregistrer dans le pack",h-72,save_level,true)

func change_answer(text,j):
	answers[j]=text

func cycle(i):
	if i: clip=(clip+1)%Motion.NAMES.size()
	else: set_id=(set_id+1)%40
	refresh()

func illustrate(d,id,animation):
	var bg=Sets.new()
	bg.id=id
	ui.place(p,bg,w/2-200,151,400,252)
	var view=ui.stage(p,w/2-200,151,400,252)
	var a=view.put(d,200,244,215)
	a.animate().paused=true
	a.motion.sample(animation,0.42)

func save_level():
	var result=validate([{"avatar":person if editing<0 else pack[editing].avatar,"answers":answers,"scene":set_id,"clip":clip}])
	if not result: return ui.toast("Quatre réponses distinctes sont nécessaires")
	if editing<0:
		pack.append(result[0])
		index=pack.size()-1
	else: pack[editing]=result[0]
	editing=-1
	save_pack()
	set_state("home")

func save_pack():
	ui.db.levels=pack.duplicate(true)
	ui.save()

func options(i):
	if i==2: return ui.pick("extra_pack")
	if not pack: return ui.toast("Crée une scène pour commencer")
	if i: ui.deliver("Mes-memes.plaza",JSON.stringify({"format":VERSION,"levels":pack}).to_utf8_buffer(),"application/octet-stream","share")
	else:
		index=0
		next_level()

func receive(kind,value):
	if kind!="extra_pack": return
	var j=JSON.parse_string(Marshalls.base64_to_raw(value).get_string_from_utf8())
	if j is Dictionary and j.get("format")==VERSION: pending=validate(j.get("levels"))
	else: pending=[]
	if not pending or pending.size()+pack.size()>30: return ui.toast("Pack invalide ou trop grand")
	set_state("import")

func review():
	title("Ajouter %d scènes ?"%pending.size(),89,21)
	illustrate(pending[0].avatar,pending[0].scene,pending[0].clip)
	button("Ajouter à mon pack",487,merge_pack,true)
	button("Annuler",548,back)

func merge_pack():
	pack.append_array(pending)
	pending=[]
	save_pack()
	set_state("home")

func play():
	var d=pack[index]
	title("Scène %d sur %d"%[index+1,pack.size()],84,22)
	illustrate(d.avatar,d.scene,d.clip)
	title("Quel est ce mème ?" if choice<0 else ("Bravo !" if choice==0 else "Raté !"),419,20)
	for i in 4:
		var j=order[i]
		var b=button(d.answers[j],471+i*50,answer.bind(j),choice>=0 and j==0)
		b.disabled=choice>=0
	if choice>=0: button("Suivant" if index+1<pack.size() else "Terminer",h-72,next_level,true)

func answer(i):
	if choice>=0: return
	choice=i
	refresh()

func next_level():
	if state=="play": index+=1
	if index==pack.size():
		index=0
		return set_state("home")
	order=range(4)
	order.shuffle()
	choice=-1
	set_state("play")

func leave():
	state="home"
	pending=[]
	editing=-1

func back():
	editing=-1
	if state=="home": ui.hub.back("Ma Plaza")
	else: set_state("home")
