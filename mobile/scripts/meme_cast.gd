extends RefCounted
const D=preload("res://scripts/avatar_data.gd")
# Permanent collection numbers (index + 1). Keep the order when adding scenes.
# Name, hair, colour, skin, face, outfit, dye, expression, stance, head roll.
const CAST=[
	["Max Large",62,"6a4530",0,1,16,"1c2945",0,0,-2],
	["Nico",62,"b05c28",1,7,9,"2869ac",1,1,10],
	["Toxine",76,"211728",3,9,6,"7230ac",2,2,-11],
	["Roméo",62,"522a19",1,4,0,"2089cc",3,3,12],
	["Tempo",41,"281d20",4,1,1,"df2839",4,4,-14],
	["Braise",33,"803c20",2,7,4,"e69b29",5,5,7],
	["Diva",78,"bd753a",0,9,15,"242135",6,6,-14],
	["Cosmo",51,"7c45bb",3,7,10,"7134ca",7,7,-5],
	["Shiba",96,"e59737",2,7,5,"f59c2b",3,8,16],
	["Bull",30,"332221",0,4,16,"162945",8,9,4],
	["Débat",49,"63311d",2,1,8,"38527b",9,5,6],
	["Panique",57,"fcac35",0,7,6,"1575ac",10,10,-10],
	["Lou",85,"d49148",0,9,3,"ef8bb9",11,3,14],
	["Hector",51,"f4f1de",0,4,1,"e4ecfc",12,5,4],
	["Étincelle",78,"813f24",1,9,6,"423246",13,3,-12],
	["Selim",45,"251613",3,1,3,"fff5e0",9,6,12],
	["Victor",62,"915931",1,7,6,"339c94",2,11,-7],
	["Cortège",76,"15121c",6,1,16,"191824",1,7,3],
	["Patience",45,"3a241c",3,4,1,"efe4c9",14,12,-6],
	["Théorème",85,"72402d",2,1,8,"432451",11,10,9],
	["Écho",62,"34152b",1,7,9,"dc2347",7,6,5],
	["Pop",53,"f1e2c7",0,7,5,"ab57e5",7,7,13],
	["Arpège",28,"dc7735",2,4,1,"ee6239",1,13,-12],
	["Papillon",49,"312121",0,4,16,"314e72",3,6,16],
	["Solo",78,"331f50",1,9,6,"56337b",14,12,8],
	["Nova",57,"522f2b",3,7,10,"eaf4fb",10,14,-10],
	["Scotch",45,"5d3d28",0,1,1,"172734",4,6,11],
	["Retour",76,"211825",6,1,3,"f6f7fa",0,0,-4],
	["Azur",32,"28397a",0,9,15,"5364d6",11,8,9],
	["Sire",51,"914321",1,4,11,"9c6131",3,8,-11],
	["Plan B",62,"c47c4c",1,7,16,"39547b",9,6,8],
	["Futé",76,"241815",4,1,1,"253146",13,15,-9],
	["Veilleur",33,"6a362d",0,4,6,"5d7e9c",0,12,10],
	["Allô",85,"bc7544",2,9,2,"ec4282",6,10,-14],
	["Kévin",62,"622b22",1,1,9,"ef5627",2,16,13],
	["Alto",96,"b06536",3,7,10,"dd5633",7,7,-16],
	["Glaçon",45,"315586",0,9,0,"2584c8",10,7,11],
	["Mélancolie",51,"3b241d",1,4,1,"373442",14,12,-6],
	["Bongo",28,"f6d5aa",2,7,5,"5656ca",1,13,14],
	["Vinyle",62,"b94729",0,1,16,"252641",4,17,-12],
]
# Eye and mouth shapes, eye opening, brow height and inner angle, mouth size.
const FACES=[
	[2,23,2,11,0,3], [60,22,3,10,0,4], [32,23,3,11,-2,4],
	[25,2,5,9,1,3], [18,22,3,10,0,4], [2,19,3,10,1,3],
	[34,2,4,10,-2,5], [32,2,5,9,0,5], [2,5,2,11,-1,3],
	[18,19,2,10,-1,3], [25,2,5,9,2,4], [25,23,2,10,1,3],
	[18,22,1,9,2,3], [32,19,1,10,-1,3], [2,23,1,10,2,2]
]
# Left/right arm spread, pitch, chin and stride in degrees. Each is a static pose.
const STANCES=[
	[11,14,30,-32,3,18], [112,57,20,-42,7,6], [60,108,-34,-9,-8,9],
	[18,29,25,-35,7,13], [22,121,-13,28,5,6], [20,30,-65,-59,-6,0],
	[15,96,-10,0,3,8], [121,121,22,22,10,5], [67,71,-29,-29,-4,7],
	[16,104,-12,8,6,3], [60,127,-18,33,-7,7], [113,24,17,-24,-10,12],
	[12,12,-24,-28,-18,2], [63,54,-58,-73,-6,11], [88,10,-30,18,8,10],
	[16,75,-23,-36,-4,1], [92,32,8,13,-11,11], [44,90,-39,8,7,16]
]

static func create(index):
	var c=CAST[index]
	var f=FACES[c[7]]
	var d=D.fresh()
	d.meme_id=index+1
	d.name=c[0]
	d.hair=c[1]
	d.skin=c[3]
	d.face=c[4]
	D.Outfit.look(d,c[5])
	d.outfit.top=c[6]
	d.custom={"hair_color":c[2],"brow_color":c[2],"beard_color":c[2],"color":c[6]}
	d.eye=f[0]
	d.eye_rot=D.C.EYE_ZERO[d.eye]
	d.eye_tall=f[2]
	d.eye_y=13
	d.eye_gap=3
	d.brow=7 if c[4] in [7,9] else 17
	d.brow_rot=clampi(D.C.BROW_ZERO[d.brow]+f[4],0,11)
	d.brow_gap=3
	d.brow_y=f[3]
	d.brow_tall=0
	d.nose=1
	d.nose_size=1
	d.mouth=f[1]
	d.mouth_size=f[5]
	d.mouth_y=13
	d.mouth_tall=5 if c[7] in [6,7,10] else 2
	d.lip=0
	d.glass_y=11
	d.iris=[0,1,10,48][index%4]
	if index==9: d.eye=2; d.eye_rot=D.C.EYE_ZERO[d.eye]
	if index==12: d.eye_gap=4; d.mouth_y=12
	if index==18: d.outfit.pants="322c2e"; d.outfit.trim="ebe2d9"
	d.mood=4 if index in [1,39] else 0
	if index in [4,13,15,29,37]: d.beard=5 if index==13 else 4
	if index in [10,15,17,19,23,30]:
		d.glasses=2 if index in [15,17] else 1
		d.custom.frame="21182b"
	if index in [8,21,22,35,38]: d.accessory=2
	if index in [6,33]: d.accessory=1
	if index in [18,29]: d.stache=2
	if index==0: d.weight=106
	return d

static func pose(actor,index):
	var c=CAST[index]
	var p=STANCES[c[8]]
	actor.head.rotation_degrees=Vector3(p[4],0,c[9])
	for i in 2:
		var side=2*i-1
		actor.arms[i].rotation_degrees=Vector3(p[i+2],0,side*p[i])
		actor.legs[i].rotation_degrees=Vector3(side*p[5],0,side*p[5]*0.26)

static func collected(people):
	var ids={}
	for person in people:
		if person.has("meme_id") and not person.trash: ids[person.meme_id]=true
	return ids.size()

static func award(ui,index):
	var retired=null
	for person in ui.db.people:
		if person.get("meme_id",0)!=index+1: continue
		if not person.trash: return "Déjà obtenu"
		retired=person
	if retired:
		retired.trash=false
		if ui.Store.save(ui.db): return "Mii restauré"
		retired.trash=true
		return "Échec de sauvegarde"
	if ui.db.people.size()>=ui.Store.LIMIT: return "Bibliothèque pleine"
	var d=create(index)
	d.merge({"fav":false,"group":"Mèmes","trash":false,"stats":{}})
	ui.db.people.append(d)
	if ui.Store.save(ui.db): return "Mii gagné · "+d.name
	ui.db.people.pop_back()
	return "Échec de sauvegarde"

# Supporting roles are costumed separately. Only the leading role is awarded.
static func supporting(scene,slot):
	var roles={
		2:[[34,62,"422619","f47c28",1,2]],
		3:[[12,78,"8d4a2d","27b6aa",3,3],[14,85,"df9442","e72144",0,1]],
		6:[[12,85,"643b29","eab975",0,2]],
		24:[[1,76,"231a29","ff5083",2,1],[32,62,"452b1f","342145",0,3]],
		25:[[27,76,"241818","f4f4fa",0,3]],
		28:[[33,78,"925329","f5cb4d",1,2]]
	}
	var row=roles[scene][slot-1]
	var d=create(row[0])
	d.erase("meme_id")
	d.hair=row[1]
	d.custom.hair_color=row[2]
	d.custom.brow_color=row[2]
	d.shirt=0
	d.outfit=D.Outfit.DEFAULT.duplicate()
	d.outfit.top=row[3]
	d.pose=row[4]
	d.mood=row[5]
	return d
