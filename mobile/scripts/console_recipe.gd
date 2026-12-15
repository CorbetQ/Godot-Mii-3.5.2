extends RefCounted

const Console=preload("res://scripts/console_mii.gd")
const D=preload("res://scripts/avatar_data.gd")
const Wii=preload("res://scripts/wii_mii.gd")
enum {WII, WII_U, SWITCH, THREE_DS, SWITCH_2}
const TARGETS=["Wii","Wii U","Switch","3DS","Switch 2"]
const TAB_ORDER=[WII,WII_U,THREE_DS,SWITCH,SWITCH_2]
const STEPS=["Profil","Visage","Cheveux","Sourcils","Yeux","Nez","Bouche","Pilosité","Lunettes","Grain de beauté"]
const COLORS=["Rouge","Orange","Jaune","Vert clair","Vert","Bleu","Bleu clair","Rose","Violet","Marron","Blanc","Noir"]
# Row-major selector IDs. Coordinates are one-based in the guide.
# Sources and conventions are documented in docs/1.3.8/README.md and docs/2.0.3/README.md.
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
const VER3_MOUTH=WII_MOUTH+[27,30,24,25,29,28,26,35,31,34,33,32]
const NX_MOUTH=[23,1,19,21,22,5,0,8,10,16,6,13,7,9,2,17,3,4,15,11,20,18,14,12,27,30,24,25,29,28,26,35,31,34,33,32]
const NX_GLASSES=[0,4,9,2,10,3,12,5,1,11,13,8,14,7,6,18,17,19,16,15]
const NX_FACE=[0,1,8,2,3,9,4,5,10,6,7,11]
const NX_SKIN=[0,7,1,4,5,6,3,2,8,9]
const ALL_COLORS=[2,24,10,23,15,20,21,25,26,27,28,29,30,31,32,33,34,35,36,37,
	38,39,40,41,42,43,44,45,46,47,48,16,49,12,50,51,52,53,54,55,
	56,57,58,59,13,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74,
	5,11,75,76,77,78,79,80,81,82,14,83,6,17,7,84,85,86,87,88,
	1,3,89,19,90,91,22,92,93,94,8,0,95,9,18,4,96,97,98,99]
var target=WII

func slug():
	return TARGETS[target].replace(" ","-")

func is_switch():
	return target in [SWITCH,SWITCH_2]

func is_ver3():
	return target in [WII_U,THREE_DS]

func creation_path():
	match target:
		WII: return "Chaîne Mii  ›  Nouveau Mii"
		WII_U: return "Menu Wii U  ›  Éditeur Mii  ›  Nouveau Mii"
		THREE_DS: return "Menu HOME  ›  Éditeur Mii  ›  Nouveau Mii"
		_: return "Paramètres de la console  ›  Mii  ›  Créer ou modifier un Mii"

func start_instruction(sex):
	var profile=GENDERS[sex]
	if target==WII: return "Choisis « "+profile+" », puis crée ton Mii à partir de zéro."
	if target==SWITCH_2: return "Crée un Mii à partir de zéro. Pour le style, choisis « "+profile+" »."
	return "Crée un Mii à partir de zéro, choisis « "+profile+" », puis règle la taille."

func finish_instruction():
	if target==WII: return "Sélectionne « Quitter », puis enregistre le Mii."
	if is_ver3(): return "Valide le visage, complète le profil et enregistre le Mii dans l’éditeur."
	return "Sélectionne « Terminé », puis confirme l’enregistrement du Mii."

func converted(d):
	return Wii.convert(d) if target==WII else Console.convert(d,is_switch())

func grid(d,i):
	var nx=is_switch()
	match i:
		1:
			if target==WII: return [d.face,2,4]
			return [NX_FACE.find(d.face),4 if nx else 3,3 if nx else 4]
		2:
			if target==WII: return [WII_HAIR.find(d.hair),3,4]
			return [NX_HAIR.find(d.hair),6 if nx else 3,5 if nx else 4]
		3: return [BROWS.find(d.brow),6 if nx else 3,4]
		4: return [EYES.find(d.eye),6 if nx else 3,5 if nx else 4]
		5: return [NOSES.find(d.nose),6 if nx else 3,3 if nx else 4]
		6:
			if nx: return [NX_MOUTH.find(d.mouth),6,6]
			return [(VER3_MOUTH if is_ver3() else WII_MOUTH).find(d.mouth),3,4]
		7: return facial_hair(d.stache)
		8: return [NX_GLASSES.find(d.glasses),5,4] if nx else [d.glasses,3,3]
		9: return [d.mole,2,1]
	return []

func facial_hair(id):
	return [id,3 if is_switch() else 2,3 if is_ver3() else 2]

static func position(index,cols):
	return "Ligne %d  ·  Colonne %d"%[1+floori(float(index)/cols),1+index%cols]

static func delta(n,less,more):
	return "Par défaut" if n==0 else (less if n<0 else more)+" × "+str(absi(n))

func palette_grid(key):
	if is_switch(): return [NX_SKIN,5] if key=="skin" else [ALL_COLORS,10]
	if target==WII and key=="lip": return [Console.SLOTS.lip.slice(0,Wii.FIELDS.lip[2]+1),3]
	var cols=4 if key.ends_with("_color") else 3
	if target==WII_U: cols=2
	if target==THREE_DS: cols=1
	return [Console.SLOTS[key],cols]

func tint(d,key):
	var palette=D.SKIN if key=="skin" else D.HAIR
	var swatch=D.tone(d[key],palette,key).to_html(false)
	var grid_data=palette_grid(key)
	var index=grid_data[0].find(d[key])
	var value=position(index,grid_data[1])
	if target==THREE_DS: value="Case %d depuis le haut"%(index+1)
	var title="Peau" if key=="skin" else ("Toutes les couleurs" if is_switch() else "Couleur")
	return [title,value,swatch]

# The start-from-scratch profiles are described by DefaultM.charinfo and
# DefaultF.charinfo in the source repository. Test every field against them
# without shipping the files' identifiers or relying on a Plaza preset.
const GENDERS=["Masculin","Féminin"]
const GROUPS=[
	["name","color","height","weight"],["face","skin","lines","makeup"],
	["hair","hair_color","flip"],["brow","brow_color","brow_size","brow_y","brow_gap","brow_rot","brow_tall"],
	["eye","iris","eye_size","eye_y","eye_gap","eye_rot","eye_tall"],["nose","nose_size","nose_y"],
	["mouth","lip","mouth_size","mouth_y","mouth_tall"],["stache","beard","beard_color","stache_size","stache_y"],
	["glasses","frame","glass_size","glass_y"],["mole","mole_size","mole_x","mole_y"]]
const LIP_MODELS=[1,5,0,13,7,4,11,27,24,29]
const REVERSIBLE=[47,107,48,51,55,70,43,56,62,115,64,81,116,121,60,87,73,34,39,12,16,128,14,95,105,93,102,123,106,0,98,63,5,74,99,69,85,71,96,101,1,109,61,103,77,84,19,46,78]

static func initial(sex):
	var start=D.fresh()
	for n in D.KEYS.size(): start[D.KEYS[n]]=D.DEFAULTS[n]
	start.merge({"name":"Mii","color":0,"height":64,"weight":64,"iris":8,"lip":19,"nose":1,"mouth":23,
		"hair":12 if sex else 33,"brow":0 if sex else 6,"eye":4 if sex else 2,"eye_rot":3 if sex else 4,
		"beard_color":8,"frame":8},true)
	if sex:
		start.outfit.cut=2
		start.outfit.pants=D.COLORS[0]
		start.outfit.trim=D.COLORS[0]
	return start

static func progress(d,sex,i):
	var state=initial(sex)
	for n in i+1:
		for key in GROUPS[n]: state[key]=d[key]
	if sex:
		state.outfit.pants=D.COLORS[state.color]
		state.outfit.trim=D.COLORS[state.color]
	return state

func page_number(g):
	return 1+floori(float(g[0])/(g[1]*g[2]))

func cell_count(g,i):
	if i==2 and is_switch() and page_number(g)==5: return 12
	if i==5 and is_ver3() and page_number(g)==2: return 6
	return g[1]*g[2]

# Omit controls which the chosen model does not expose. For a beard
# without a moustache, illustrate the beard selector, not "none".
func selector(d,i):
	if i==7 and not d.stache:
		return facial_hair(d.beard) if d.beard else []
	if (i==8 and not d.glasses) or (i==9 and not d.mole): return []
	return grid(d,i)

static func model_name(d,i):
	if i==7: return "Moustache" if d.stache else "Barbe"
	if i==9: return "Grain de beauté"
	return "Modèle"

func adjustments(d,sex,i):
	var base=initial(sex)
	var active=[]
	for key in GROUPS[i]:
		if d[key]==base[key] and key not in ["eye_rot","brow_rot"]: continue
		if key=="eye_rot" and d.eye_rot==D.C.EYE_ZERO[d.eye]: continue
		if key=="brow_rot" and d.brow_rot==D.C.BROW_ZERO[d.brow]: continue
		if (i==7 and not d.stache and not d.beard) or (i==8 and not d.glasses) or (i==9 and not d.mole): continue
		if i==7 and not d.stache and key in ["stache_size","stache_y"]: continue
		if key=="lip" and d.mouth not in LIP_MODELS: continue
		if key=="flip" and d.hair not in REVERSIBLE: continue
		if key=="hair_color" and d.hair==30: continue
		if i==3 and d.brow==23 and key!="brow": continue
		active.append(key)
	return active

func rows(d,sex,i):
	var base=initial(sex)
	var nx=is_switch()
	var list=[]
	var g=selector(d,i)
	if g:
		var key=GROUPS[i][0]
		if i==7 and not d.stache: key="beard"
		var label=model_name(d,i)
		if d[key]==base[key]: label="Modèle de départ"
		var value=position(g[0]%(g[1]*g[2]),g[1])
		if i==9: value="Activer"
		list.append([label,value])
	match i:
		0:
			list=[["Nom",d.name],["Style" if target==SWITCH_2 else "Genre",GENDERS[sex]],["Couleur favorite",COLORS[d.color],D.COLORS[d.color]],
				["Taille",str(roundi(d.height*100.0/127))+" %"],["Corpulence",str(roundi(d.weight*100.0/127))+" %"]]
		1:
			list.append(tint(d,"skin"))
			if target!=WII:
				list.append(["Rides",position(d.lines,4 if nx else 3) if d.lines else "Aucune"])
				list.append(["Maquillage",position(d.makeup,4 if nx else 3) if d.makeup else "Aucun"])
			else:
				var texture=Wii.TEXTURES.find([d.lines,d.makeup])
				list.append(["Traits",position(texture,3) if texture else "Aucun"])
		2:
			if d.hair!=30: list.append(tint(d,"hair_color"))
			if d.hair in REVERSIBLE: list.append(["Miroir",("Appuyer sur Y une fois" if target==SWITCH_2 else "Inverser une fois") if d.flip else "Ne pas inverser"])
		3,4:
			if i==3 and d.brow==23: return list
			var key="eye" if i==4 else "brow"
			list.append(tint(d,"iris" if i==4 else "brow_color"))
			list.append(["Taille",delta(d[key+"_size"]-base[key+"_size"],"Réduire","Agrandir")])
			list.append(["Position",delta(d[key+"_y"]-base[key+"_y"],"Monter","Descendre")])
			list.append(["Écart",delta(d[key+"_gap"]-base[key+"_gap"],"Rapprocher","Écarter")])
			# Selecting a new shape establishes its own neutral angle.
			var normal=D.C.EYE_ZERO[d.eye] if i==4 else D.C.BROW_ZERO[d.brow]
			list.append(["Coins externes",delta(d[key+"_rot"]-normal,"Abaisser","Relever")])
			if target!=WII: list.append(["Épaisseur",delta(d[key+"_tall"]-base[key+"_tall"],"Aplatir","Étirer")])
		5,6,8:
			var key={5:"nose",6:"mouth",8:"glass"}[i]
			if i==8 and not d.glasses: return [["Lunettes","Aucune"]]
			if i==8 or (i==6 and d.mouth in LIP_MODELS): list.append(tint(d,"lip" if i==6 else "frame"))
			list.append(["Taille",delta(d[key+"_size"]-base[key+"_size"],"Réduire","Agrandir")])
			list.append(["Position",delta(d[key+"_y"]-base[key+"_y"],"Monter","Descendre")])
			if i==6 and target!=WII: list.append(["Épaisseur",delta(d.mouth_tall-base.mouth_tall,"Aplatir","Étirer")])
		7:
			if not d.stache: list.append(["Moustache","Aucune"])
			if d.stache or not d.beard: list.append(["Barbe","Aucune" if d.beard==0 else position(d.beard,3 if nx else 2)])
			if d.stache or d.beard: list.append(tint(d,"beard_color"))
			if d.stache:
				list.append(["Taille moustache",delta(d.stache_size-base.stache_size,"Réduire","Agrandir")])
				list.append(["Position moustache",delta(d.stache_y-base.stache_y,"Monter","Descendre")])
		9:
			if not d.mole: return [["Grain de beauté","Désactivé"]]
			list.append(["Taille",delta(d.mole_size-base.mole_size,"Réduire","Agrandir")])
			list.append(["Position verticale",delta(d.mole_y-base.mole_y,"Monter","Descendre")])
			list.append(["Position horizontale",delta(d.mole_x-base.mole_x,"À gauche","À droite")])
	return list
