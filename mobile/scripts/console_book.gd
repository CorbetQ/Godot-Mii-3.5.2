extends "res://scripts/guide_pdf.gd"

const Stage=preload("res://scripts/stage.gd")
const Recipe=preload("res://scripts/console_recipe.gd")
const PAPER="f4f6fa"
const PHOTO="e9eff7"
const WHITE="ffffff"
const LINE="dde4ef"
const MUTED="506078"
const GREEN="006956"
const HEADINGS=["","Visage et coiffure","Le regard","Nez et bouche","Barbe et lunettes","Dernières touches"]
const HINTS=[
	"",
	"Compte les lignes depuis le haut et les colonnes depuis la gauche, à partir de 1.",
	"Choisis la forme avant les réglages. Pour la rotation, observe les coins extérieurs.",
	"Règle le nez avant la bouche. Vérifie la distance entre les deux sur le portrait.",
	"Commence par la pilosité. Choisis ensuite la monture avant de la déplacer.",
	"Pour le grain de beauté, la gauche et la droite sont celles de l’écran."]
const TIPS=[
	"",
	"Vérifie le contour des joues et du menton.",
	"Compare le sens de la raie et de la frange.",
	"Contrôle l’espace au-dessus des yeux.",
	"Vérifie l’écart des yeux et leur inclinaison.",
	"Aligne la pointe du nez avec le portrait.",
	"Certaines bouches ont une couleur fixe.",
	"La barbe et la moustache partagent la même couleur.",
	"Vérifie la hauteur de la monture sur le nez.",
	"Compare sa position au nez et à la bouche."]
var recipe=Recipe.new()
var sex=0
var accent=""
var console=""
var d={}
var original={}

# Use one off-screen viewport and immediately compress each still. The page
# owns the viewport, so navigating away cancels the job and releases the GPU.
func generate(owner,source,target,gender,theme,indicator):
	recipe.target=target
	console=recipe.TARGETS[target]
	sex=gender
	accent=theme
	original=source.duplicate(true)
	d=recipe.converted(original)
	var view=Stage.new()
	owner.add_child(view)
	view.hide()
	view.setup(300,300,1.8)
	view.mask_side=768
	view.vp.transparent_bg=false
	view.vp.get_child(0).environment.background_color=Color(PHOTO)
	view.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var poses=[Recipe.initial(sex),Recipe.progress(d,sex,9)]
	for i in range(1,10): poses.append(Recipe.progress(d,sex,i))
	var reference=original.duplicate(true)
	reference.pose=0
	reference.mood=0
	reference.erase("meme_id")
	poses.append(reference)
	# Portrait IDs 0/1 are the two silhouettes. IDs 2..10 show each
	# successive feature, and 11 is the original before conversion.
	for i in poses.size():
		if not is_instance_valid(view) or not view.is_inside_tree(): return PackedByteArray()
		indicator.text="PDF   %d / %d"%[i+1,poses.size()]
		if i>=3 and i<=10 and poses[i]==poses[i-1]:
			images[i]=images[i-1]
			continue
		view.clear()
		var actor=view.put(poses[i],150,285,270)
		if i<2: view.fit_full_body(actor,9)
		else: view.fit_portrait(actor)
		# The face masks themselves use nested subviewports.
		for frame in 3:
			await RenderingServer.frame_post_draw
			if not is_instance_valid(view) or not view.is_inside_tree(): return PackedByteArray()
		var pic=view.vp.get_texture().get_image()
		if not pic or pic.is_empty() or not add_portrait(i,pic):
			view.queue_free()
			return PackedByteArray()
	view.queue_free()
	cover()
	for n in range(1,6):
		header(n+1)
		text(30,93,HEADINGS[n],25,true)
		text(30,116,HINTS[n],13,false,MUTED,535)
		step_card(2*n-1,132)
		if n==5: final_card()
		else: step_card(2*n,470)
		end_page()
	return finish()

func header(n):
	box(0,0,W,H,PAPER)
	box(0,0,W,56,accent)
	box(28,12,32,32,WHITE,10)
	text(28,36,"M",22,true,accent,32,1)
	text(71,35,"Mii Plaza",20,true,WHITE)
	text(270,34,"GUIDE DE CRÉATION",11,true,WHITE,155,2)
	box(438,13,129,30,WHITE,15)
	text(438,33,("Nintendo " if recipe.is_switch() or recipe.target==Recipe.THREE_DS else "")+console,12,true,accent,129,1)
	box(30,806,535,1,LINE)
	text(30,826,d.name+"   /   "+Recipe.GENDERS[sex],12,true,MUTED,240)
	for j in 6: box(249+j*17,819,13,5,accent if j<n else "cdd6e3",2.5)
	text(452,826,"Page %d sur 6"%n,12,true,MUTED,113,2)

func counter(n,y,title):
	box(46,y,34,32,accent,11)
	text(46,y+22,"%02d"%n,16,true,WHITE,34,1)
	text(91,y+23,title,20,true,INK,292)

func chip(x,y,c):
	box(x-1,y-1,18,18,"b8c2d1",9)
	box(x,y,16,16,c,8)

func cover():
	header(1)
	text(30,102,"Recréer "+d.name,32,true,INK,532)
	text(30,128,"Pars du modèle "+["masculin","féminin"][sex]+" par défaut et suis les dix étapes.",15,false,MUTED,535)
	for i in 2:
		var x=28+277*i
		box(x,150,262,234,PHOTO,20)
		portrait(i,x+34,152,194)
		box(x+13,345,236,29,WHITE,14)
		text(x+18,365,["Départ  ·  "+Recipe.GENDERS[sex],"Résultat  ·  "+console][i],14,true,INK,226,1)
	box(277,238,41,41,accent,21)
	text(277,268,"›",35,true,WHITE,41,1)
	box(28,400,539,269,WHITE,19)
	counter(1,418,"Profil et proportions")
	text(46,477,recipe.creation_path(),14,true,INK,501)
	text(46,498,recipe.start_instruction(sex),13,false,MUTED,501)
	for k in 2:
		var y=532+k*38
		var amount=d[["height","weight"][k]]
		text(46,y,["Taille","Corpulence"][k],14,true)
		box(170,y-8,238,6,LINE,3)
		box(170,y-8,238*amount/127.0,6,accent,3)
		box(289,y-13,1,16,MUTED)
		box(162+238*amount/127.0,y-13,16,16,accent,8)
		text(420,y,"%d %%  ·  %d/127"%[roundi(amount*100.0/127),amount],13,true,INK,127,2)
	text(46,596,"Pars du milieu. Le point coloré indique la cible sur chaque curseur.",12,false,MUTED,500)
	box(46,610,502,1,LINE)
	text(46,641,"Couleur favorite",14,true)
	chip(179,628,recipe.D.COLORS[d.color])
	text(204,641,recipe.COLORS[d.color],14,true,INK,107)
	text(321,641,"Nom",14,true)
	text(369,641,d.name,14,true,accent,177,2)
	box(28,683,539,109,"e5edf8",18)
	text(46,710,"Comment lire les étapes",16,true)
	text(46,735,"Le point blanc indique le modèle. Le cadre foncé repère la couleur.",13,false,INK,497)
	text(46,755,"« Monter × 2 » signifie deux appuis vers le haut depuis ce modèle.",13,false,INK,497)
	text(46,775,"« Par défaut » signifie que tu peux laisser ce réglage tel quel.",13,false,INK,497)
	end_page()

func diagram(g,i,y):
	var w=g[1]
	var h=g[2]
	var page=recipe.page_number(g)
	var title="Page %d"%page
	if i==7: title=recipe.model_name(d,i)
	if i==9: title="Activer"
	var key={1:"skin",2:"hair_color",3:"brow_color",4:"iris",6:"lip",7:"beard_color",8:"frame"}.get(i,"")
	if (i==2 and d.hair==30) or (i==3 and d.brow==23) or (i==6 and d.mouth not in Recipe.LIP_MODELS): key=""
	var center=81 if key else 120
	if key: text(center-38,y+218,title,11,true,MUTED,76,1)
	else: text(46,y+218,title if i==9 else ("Modèle  ·  "+title),11,true,MUTED,148,1)
	var pitch=minf(17,minf(72.0/h,70.0/w))
	var count=recipe.cell_count(g,i)
	for j in count:
		var x=center+(j%w-w*0.5)*pitch
		var top=y+264+(floori(float(j)/w)-h*0.5)*pitch
		var chosen=j==g[0]%(w*h)
		box(x+1,top+1,pitch-2,pitch-2,accent if chosen else "d3dce9",3)
		if chosen: box(x+pitch*0.32,top+pitch*0.32,pitch*0.36,pitch*0.36,WHITE,4)
	if key: color_grid(key,y)

func color_grid(key,y):
	text(121,y+218,"Couleur",11,true,MUTED,76,1)
	var palette=recipe.palette_grid(key)
	var ids=palette[0]
	var cols=palette[1]
	var rows=ceili(float(ids.size())/cols)
	var pitch=minf(17,70.0/maxi(rows,cols))
	var colors=Recipe.D.SKIN if key=="skin" else Recipe.D.HAIR
	for j in ids.size():
		var x=159+(j%cols-cols*0.5)*pitch
		var top=y+264+(floori(float(j)/cols)-rows*0.5)*pitch
		var ink=Recipe.D.tone(ids[j],colors,key).to_html(false)
		box(x+0.3,top+0.3,pitch-0.6,pitch-0.6,"c9d2de",1.3)
		box(x+0.7,top+0.7,pitch-1.4,pitch-1.4,ink,1)
	# Paint the ring last so a neighbour never clips it.
	var id=ids.find(d[key])
	var left=159+(id%cols-cols*0.5)*pitch
	var top=y+264+(floori(float(id)/cols)-rows*0.5)*pitch
	box(left-1.7,top-1.7,pitch+3.4,pitch+3.4,INK,3)
	box(left,top,pitch,pitch,WHITE,1.8)
	box(left+1,top+1,pitch-2,pitch-2,Recipe.D.tone(d[key],colors,key).to_html(false),1)

func step_card(i,y):
	box(28,y,539,321,WHITE,18)
	counter(i+1,y+15,recipe.STEPS[i])
	var active=recipe.adjustments(d,sex,i)
	var keep=active.is_empty()
	box(404,y+17,143,27,"dff4ee" if keep else PAPER,14)
	text(404,y+35,"À conserver" if keep else "À modifier",13,true,GREEN if keep else accent,143,1)
	box(46,y+59,148,148,PHOTO,10)
	portrait(i+1,49,y+62,142)
	var g=recipe.selector(d,i)
	if g: diagram(g,i,y+5)
	else:
		text(46,y+242,"Aucun ajout",13,true,GREEN,148,1)
		text(46,y+261,"Passe à la suite.",12,false,MUTED,148,1)
	var lines=recipe.rows(d,sex,i)
	var gap=minf(38,208.0/lines.size())
	var x=210
	for n in lines.size():
		var entry=lines[n]
		var base=y+65+gap*(n+0.68)
		var primary=n==0 and not g.is_empty()
		var neutral=entry[1] in ["Par défaut","Aucun","Aucune","Désactivé","Ne pas inverser"]
		if primary: box(x,base-gap*0.64,339,gap-2,PAPER,7)
		elif n>0: box(x,base-gap*0.66,339,0.65,LINE)
		text(x+7,base,entry[0],13,primary,MUTED,132)
		if entry.size()==3: chip(x+148,base-13,entry[2])
		var start=x+(170 if entry.size()==3 else 142)
		var tint=MUTED if neutral else (accent if primary and not keep and entry[0]!="Modèle de départ" else INK)
		text(start,base,entry[1],13.5,not neutral,tint,542-start,2)
	var hint=TIPS[i]
	if keep: hint="Garde le réglage de départ et passe à la suite."
	elif i==2 and recipe.target==Recipe.THREE_DS and d.hair!=30:
		hint="Compte les teintes de haut en bas sur l’écran tactile."
	elif i==2 and recipe.target==Recipe.WII_U and d.hair!=30:
		hint="Repère les deux colonnes de teintes sur le GamePad."
	elif i==2 and recipe.is_switch() and d.hair!=30:
		hint="Pour la teinte, ouvre « Toutes les couleurs »."
	elif i==3 and d.brow==23: hint="Choisis la case sans sourcils."
	elif i==4 and "eye_rot" in active: hint="Tourne les coins après avoir choisi la forme."
	elif i==2 and d.hair==30: hint="La coupe sans cheveux n’a pas de teinte."
	elif i==6 and d.mouth in recipe.LIP_MODELS: hint="Choisis la couleur après la forme des lèvres."
	text(217,y+299,hint,12,false,GREEN if keep else MUTED,325)

func final_card():
	box(28,470,539,321,WHITE,18)
	text(46,509,"Vérifie et enregistre",21,true)
	for j in 2:
		var x=46+j*145
		box(x,528,133,133,PHOTO,10)
		portrait(11-j,x+3,531,127)
		text(x,684,["Original Plaza","Sur "+console][j],13,true,MUTED,133,1)
	text(343,552,"Nom sur la console",13,false,MUTED)
	text(343,579,d.name,21,true,INK,200)
	text(343,610,Recipe.GENDERS[sex],14,true)
	chip(344,625,recipe.D.COLORS[d.color])
	text(370,638,recipe.COLORS[d.color],14,true)
	text(343,675,"Taille %d %%   ·   Corps %d %%"%[roundi(d.height*100.0/127),roundi(d.weight*100.0/127)],13,true,MUTED,201)
	box(46,704,502,1,LINE)
	var changes=[]
	for i in Recipe.GROUPS.size():
		for key in Recipe.GROUPS[i]:
			if original[key]!=d[key] or original.custom.has(key):
				changes.append(Recipe.STEPS[i].to_lower())
				break
	var summary="La tenue et les animations de Plaza restent sur le téléphone."
	if changes: summary="Adaptations pour "+console+"  ·  "+", ".join(changes)+"."
	if summary.length()>80:
		summary="La console utilise des équivalents pour %d catégories. Suis les choix indiqués."%changes.size()
	text(46,729,summary,12,false,MUTED,499)
	text(46,753,"Compare le résultat au portrait de droite. Vérifie le nom et la couleur.",13,true,INK,500)
	text(46,774,recipe.finish_instruction(),13,true,accent,498)
