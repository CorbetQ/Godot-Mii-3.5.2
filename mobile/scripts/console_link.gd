extends RefCounted

const Console=preload("res://scripts/console_mii.gd")
const D=preload("res://scripts/avatar_data.gd")
const Wii=preload("res://scripts/wii_mii.gd")
const TARGETS=["Wii","Wii U / 3DS","Switch"]
const STEPS=["Profil","Visage","Cheveux","Sourcils","Yeux","Nez","Bouche","Pilosité","Lunettes","Grain de beauté"]
const COLORS=["Rouge","Orange","Jaune","Vert clair","Vert","Bleu","Bleu clair","Rose","Violet","Marron","Blanc","Noir"]
# Row-major selector IDs. Coordinates are one-based in the guide.
# Sources and conventions are documented in docs/1.3.8/README.md.
const WII_HAIR=[
	33,40,51,44,39,70,45,49,59,56,68,31,32,47,37,48,66,52,58,50,55,64,60,62,
	43,38,42,23,67,54,36,41,65,30,57,34,12,13,69,26,4,25,1,19,5,8,27,7,
	14,3,22,10,6,20,11,63,17,35,21,0,61,16,46,9,18,2,28,53,71,24,15,29]
const NX_HAIR=[
	33,47,40,37,32,107,48,51,55,70,44,66,52,50,38,49,43,31,56,68,62,115,76,119,64,81,116,121,22,58,
	60,87,125,117,73,75,42,89,57,54,80,34,23,86,88,118,39,36,45,67,59,65,41,30,12,16,10,82,128,129,
	14,95,105,100,6,20,93,102,27,4,17,110,123,8,106,72,3,21,0,98,63,90,11,120,5,74,108,94,124,25,
	99,69,35,13,122,113,53,24,85,83,71,131,96,101,29,7,15,112,79,1,109,127,91,26,61,103,2,77,18,92,
	84,9,19,130,97,104,46,78,28,114,126,111]
const EYES=[2,4,0,8,39,17,1,26,16,15,27,20,33,11,19,32,9,12,23,34,21,25,40,35,5,41,13,36,37,6,
	24,30,31,18,28,46,7,44,38,42,45,29,3,43,22,10,14,47,48,49,50,53,59,56,54,58,57,55,51,52]
const BROWS=[6,0,12,1,9,19,7,21,8,17,5,4,11,10,2,3,14,20,15,13,22,18,16,23]
const NOSES=[1,10,2,3,6,0,5,4,8,9,7,11,13,14,12,17,16,15]
const WII_MOUTH=[23,1,18,21,22,5,0,8,10,16,6,13,7,9,2,11,3,4,15,17,20,19,14,12]
const NX_MOUTH=[23,1,19,21,22,5,0,8,10,16,6,13,7,9,2,17,3,4,15,11,20,18,14,12,27,30,24,25,29,28,26,35,31,34,33,32]
const NX_GLASSES=[0,4,9,2,10,3,12,5,1,11,13,8,14,7,6,18,17,19,16,15]
const NX_FACE=[0,1,8,2,3,9,4,5,10,6,7,11]
const NX_SKIN=[0,7,1,4,5,6,3,2,8,9]
const ALL_COLORS=[2,24,10,23,15,20,21,25,26,27,28,29,30,31,32,33,34,35,36,37,
	38,39,40,41,42,43,44,45,46,47,48,16,49,12,50,51,52,53,54,55,
	56,57,58,59,13,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,
	5,11,75,76,77,78,79,80,81,82,14,83,6,17,7,84,85,86,87,88,
	1,3,89,19,90,91,22,92,93,94,8,0,95,9,18,4,96,97,98,99]
var target=0
var step=-1

func open(ui):
	step=-1
	ui.console_gender=Console.gender(ui.current())
	ui.select_share(5)

func select(ui,id):
	target=id
	step=-1
	ui.go("Partage")

func turn(ui,id):
	step=id
	ui.go("Partage")

func converted(d):
	return Wii.convert(d) if target==0 else Console.convert(d,target==2)

func show(ui):
	var d=ui.current()
	var copy=converted(d)
	if step>=0: return sheet(ui,copy)
	var p=ui.page
	var w=ui.W
	var h=ui.H
	var col=(w-44)/3
	for i in 3:
		ui.tab(p,TARGETS[i],16+i*(col+6),139,col,45,select.bind(ui,i),target==i)
	if ui.active().size()>1:
		for i in 2: ui.btn(p,["‹","›"][i],16 if i==0 else w-62,196,46,43,ui.cycle_share.bind(2*i-1),ui.card,ui.ink,23)
	ui.label(p,copy.name,68,195,w-136,45,21,ui.ink)
	var half=(w-40)/2
	var height=h-526
	for i in 2:
		var tile=ui.panel(p,16+i*(half+8),250,half,height,ui.card,16,0,1)
		var view=ui.stage(tile,1,1,half-2,height-38)
		view.fit_portrait(view.put(d if i==0 else copy,half/2,height,height))
		ui.label(tile,"Original" if i==0 else TARGETS[target],4,height-38,half-8,32,16,ui.ink)
	for i in 2:
		ui.tab(p,["Masculin","Féminin"][i],16+i*(half+8),h-264,half,44,ui.set_console_gender.bind(i),ui.console_gender==i)
	if target==1:
		ui.label(p,"Échange par QR dans l’éditeur Mii officiel",10,h-211,w-20,44,16,ui.ink)
		ui.btn(p,"Afficher le QR",16,h-155,half,52,ui.console_code,ui.accent,ui.WHITE)
		ui.btn(p,"Lire un QR",24+half,h-155,half,52,ui.select_share.bind(1),ui.card,ui.ink)
	else:
		ui.label(p,"Recréation manuelle sur "+TARGETS[target],10,h-217,w-20,30,17,ui.ink)
		ui.label(p,"Le transfert radio direct est indisponible.",10,h-188,w-20,24,14,ui.ink,false)
		ui.btn(p,"Ouvrir la fiche",16,h-155,w-32,52,turn.bind(ui,0),ui.accent,ui.WHITE)

func grid(d,i):
	var nx=target==2
	match i:
		1: return [NX_FACE.find(d.face),4,3] if nx else [d.face,2,4]
		2: return [NX_HAIR.find(d.hair),6,5] if nx else [WII_HAIR.find(d.hair),3,4]
		3: return [BROWS.find(d.brow),6 if nx else 3,4]
		4: return [EYES.find(d.eye),6 if nx else 3,5 if nx else 4]
		5: return [NOSES.find(d.nose),6 if nx else 3,3 if nx else 4]
		6: return [NX_MOUTH.find(d.mouth),6,6] if nx else [WII_MOUTH.find(d.mouth),3,4]
		7: return [d.stache,3 if nx else 2,2]
		8: return [NX_GLASSES.find(d.glasses),5,4] if nx else [d.glasses,3,3]
		9: return [d.mole,2,1]
	return []

static func position(index,cols):
	return "Ligne %d  ·  Colonne %d"%[1+floori(float(index)/cols),1+index%cols]

static func delta(n,less,more):
	return "Par défaut" if n==0 else (less if n<0 else more)+" × "+str(absi(n))

func tint(d,key):
	var palette=D.SKIN if key=="skin" else D.HAIR
	var swatch=D.tone(d[key],palette,key).to_html(false)
	if key=="skin":
		return ["Peau",position(NX_SKIN.find(d.skin),5) if target==2 else position(d.skin,3),swatch]
	if target==2: return ["Toutes les couleurs",position(ALL_COLORS.find(d[key]),10),swatch]
	return ["Couleur",position(Console.SLOTS[key].find(d[key]),4 if key.ends_with("_color") else 3),swatch]

func rows(d,sex,i):
	var nx=target==2
	var list=[]
	var g=grid(d,i)
	if i>0: list.append(["Moustache" if i==7 else "Modèle",position(g[0]%(g[1]*g[2]),g[1])])
	match i:
		0:
			list=[["Nom",d.name],["Genre",["Masculin","Féminin"][sex]],["Couleur favorite",COLORS[d.color],D.COLORS[d.color]],
				["Taille",str(roundi(d.height*100.0/127))+" %"],["Corpulence",str(roundi(d.weight*100.0/127))+" %"]]
		1:
			list.append(tint(d,"skin"))
			if nx:
				list.append(["Rides",position(d.lines,4)])
				list.append(["Maquillage",position(d.makeup,4)])
			else: list.append(["Traits",position(Wii.TEXTURES.find([d.lines,d.makeup]),3)])
		2:
			list.append(tint(d,"hair_color"))
			list.append(["Miroir","Inverser" if d.flip else "Non"])
		3,4:
			var key="eye" if i==4 else "brow"
			list.append(tint(d,"iris" if i==4 else "brow_color"))
			list.append(["Taille",delta(d[key+"_size"]-4,"Réduire","Agrandir")])
			list.append(["Position",delta(d[key+"_y"]-(12 if i==4 else 10),"Monter","Descendre")])
			list.append(["Écart",delta(d[key+"_gap"]-2,"Rapprocher","Écarter")])
			var normal=D.C.EYE_ZERO[d.eye] if i==4 else D.C.BROW_ZERO[d.brow]
			list.append(["Coins externes",delta(d[key+"_rot"]-normal,"Abaisser","Relever")])
			if nx: list.append(["Épaisseur",delta(d[key+"_tall"]-3,"Aplatir","Étirer")])
		5,6,8:
			var key={5:"nose",6:"mouth",8:"glass"}[i]
			if i==8 and d.glasses==0: return [["Lunettes","Aucune"]]
			if i!=5: list.append(tint(d,"lip" if i==6 else "frame"))
			list.append(["Taille",delta(d[key+"_size"]-4,"Réduire","Agrandir")])
			list.append(["Position",delta(d[key+"_y"]-{5:9,6:13,8:10}[i],"Monter","Descendre")])
			if i==6 and nx: list.append(["Épaisseur",delta(d.mouth_tall-3,"Aplatir","Étirer")])
		7:
			if d.stache==0: list[0][1]="Aucune"
			list.append(["Barbe","Aucune" if d.beard==0 else position(d.beard,3 if nx else 2)])
			if d.stache or d.beard: list.append(tint(d,"beard_color"))
			if d.stache:
				list.append(["Taille moustache",delta(d.stache_size-4,"Réduire","Agrandir")])
				list.append(["Position",delta(d.stache_y-10,"Monter","Descendre")])
		9:
			if d.mole==0: return [["Grain de beauté","Désactivé"]]
			list.append(["Taille",delta(d.mole_size-4,"Réduire","Agrandir")])
			list.append(["Position verticale",delta(d.mole_y-20,"Monter","Descendre")])
			list.append(["Position horizontale",delta(d.mole_x-2,"À gauche","À droite")])
	return list

func page_number(g):
	return 1+floori(float(g[0])/(g[1]*g[2]))

func save_guide(ui,d):
	var lines=PackedStringArray([d.name+"  ·  "+TARGETS[target],"Commence avec un Mii par défaut. Choisis chaque modèle avant de le régler."])
	for i in STEPS.size():
		var g=grid(d,i)
		lines.append("\n%d. %s"%[i+1,STEPS[i]]+("  ·  Page "+str(page_number(g)) if g else ""))
		for item in rows(d,ui.console_gender,i):
			lines.append(item[0]+"  ·  "+item[1])
	ui.deliver("Fiche-Mii-"+TARGETS[target]+".txt","\n".join(lines).to_utf8_buffer(),"text/plain","save")

func sheet(ui,d):
	var p=ui.page
	var w=ui.W
	var h=ui.H
	var g=grid(d,step)
	var items=rows(d,ui.console_gender,step)
	var bottom=h-155
	var top=bottom-278
	var height=top-232
	ui.label(p,STEPS[step],18,134,w-118,44,23,ui.ink,true,0)
	ui.label(p,"%d / %d"%[step+1,STEPS.size()],w-94,134,76,44,16,ui.ink)
	ui.panel(p,16,179,w-32,5,"575b66" if ui.dark else "e5e8ed",3)
	ui.panel(p,16,179,(w-32)*(step+1)/STEPS.size(),5,ui.accent,3)
	var box=ui.panel(p,16,196,w-32,height,ui.card,16,0,1)
	var half=(w-32)/2
	var view=ui.stage(box,2,2,half-4,height-4)
	var actor=view.put(d,half/2,height,height)
	if step==0: view.fit_full_body(actor,6)
	else: view.fit_portrait(actor)
	if g:
		var count=g[1]*g[2]
		var first=page_number(g)
		var pitch=minf(25,minf((half-28)/g[1],(height-56)/g[2]))
		var label="Page "+str(first) if step!=7 else "Moustache"
		ui.label(box,label,half,6,half,32,16,ui.ink)
		for j in count:
			if step==2 and target==2 and first==5 and j>=12: break
			var x=half+(half-pitch*g[1])/2+(j%g[1])*pitch
			var y=38+(height-45-g[2]*pitch)/2+floori(float(j)/g[1])*pitch
			var chosen=j==g[0]%count
			var size=pitch*(0.94 if chosen else 0.63)
			ui.panel(box,x+(pitch-size)/2,y+(pitch-size)/2,size,size,ui.accent if chosen else ("515868" if ui.dark else "d3d9e3"),4)
	else:
		ui.label(box,d.name,half+3,height/2-45,half-6,43,22,ui.ink)
		ui.label(box,"Fiche "+TARGETS[target],half,height/2,half,35,16,ui.ink,false)
	ui.label(p,"Commence avec un Mii par défaut." if step==0 else "Choisis le modèle, puis ajuste depuis sa position initiale.",10,top-34,w-20,33,14,ui.ink,false)
	var gap=minf(47,265.0/items.size())
	for i in items.size():
		var y=top+gap*i
		var item=items[i]
		ui.label(p,item[0],20,y,w*0.42,gap,15,ui.ink,false,0)
		if item.size()==3: ui.panel(p,w*0.46,y+gap/2-9,18,18,item[2],9,0,1)
		ui.label(p,item[1],w*0.52,y,w*0.48-20,gap,15,ui.ink,true,2)
		if i<items.size()-1: ui.panel(p,20,y+gap-1,w-40,1,"444958" if ui.dark else "e1e4eb",0)
	ui.btn(p,"Retour",16,bottom,92,50,turn.bind(ui,step-1),ui.card,ui.ink)
	ui.btn(p,"Fiche texte",116,bottom,w-265,50,save_guide.bind(ui,d),ui.card,ui.ink,15)
	var last=step==STEPS.size()-1
	ui.btn(p,"Terminer" if last else "Suivant",w-141,bottom,125,50,turn.bind(ui,-1 if last else step+1),ui.accent,ui.WHITE)
