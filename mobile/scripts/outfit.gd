extends RefCounted

# A missing outfit means a pre-1.0 avatar. Preserve the original shirt index
# and follow the favourite colour until an independent top colour is chosen.
const SIDE=12
const TOPS=["Pull","Marinière","Polo","Cœur","Veste","T-shirt","Hoodie","Salopette","Blazer","Rugby","Doudoune","Kimono"]
const BOTTOMS=["Pantalon","Short","Jupe","Jogging","Bermuda","Jupe plissée","Cargo","Évasé","Jupe longue","Athlétisme","Legging","Revers"]
const SHOES=["Ville","Baskets","Bottes","Tennis","Bottines","Sport","Mocassins","Skate","Randonnée","Ballerines","Pluie","Running"]
const LOOKS=[
	["Océan",1,1,1,"147bd4","fffaf0","273f67","f1f5ff"],
	["Campus",4,0,3,"ed535b","ffe8c9","273248","d8444d"],
	["Sakura",2,5,4,"fff5f6","df609a","df609a","5b364b"],
	["Pistache",5,3,5,"9ad741","fff9ea","234d57","7dbb35"],
	["Caramel",0,4,2,"ffb745","9c5326","6f4531","a05736"],
	["Bonbon",3,2,1,"936ae2","ffda65","5344ab","ffd651"],
	["Lagune",6,6,7,"16b7ad","f3ffe5","324956","177887"],
	["Atelier",7,11,6,"ffc960","416ba0","416ba0","87472e"],
	["Gala",8,7,9,"352954","f2c567","352954","242338"],
	["Derby",9,9,11,"3350a5","fffff0","d64355","1b2941"],
	["Neige",10,10,8,"db4763","fff4df","302d50","904c31"],
	["Kyoto",11,8,9,"f8b4cf","b33464","b33464","542446"],
	["Érable",6,11,8,"e0622d","f6dfc4","34495e","75432d"],
	["Bruine",10,1,10,"ffcb20","ffffed","3576af","ef5750"],
	["Matcha",11,7,6,"7eb685","224a50","f6eed5","224a50"],
	["Pop",9,5,7,"5441aa","ffbf28","f06186","5441aa"],
	["Minuit",8,0,0,"173357","ecf4fd","172339","172339"],
	["Verger",7,4,10,"fff0de","84b442","84b442","ffc32c"],
	["Aurore",0,5,9,"e2c6ff","fff5d5","7151a6","fff6d8",8,0,3,"edaf45","9077eb"],
	["Reportage",1,6,8,"f9edda","213352","384a47","825236",6,4,5,"ffa925","407873"],
	["Orbite",10,3,11,"e0ebf9","ff9c32","253e65","45618e",5,0,7,"784833","2979be"],
	["Clochette",5,2,4,"ffe9ca","f8fff8","3c8273","f28ca4",9,7,4,"ff809e","fcf5e1"],
	["Félin",6,1,1,"ec7892","ffe4e6","3c3051","88497e",4,5,0,"462960","86549c"],
	["Prestige",8,0,0,"273453","c62947","1e2644","151d37",11,3,0,"212442","402551"]]
const MAX_SAVED=12
const PATTERNS=[
	["Cœur","00000000","01100110","13311331","13133331","13333331","01333310","00133100","00011000"],
	["Étoile","00011000","00011000","00122100","11222211","01222210","00122100","01211210","11000011"],
	["Fleur","00033000","00333300","03022030","33322333","33333333","03044030","00044000","00444000"],
	["Éclair","00002220","00022200","00222000","02222220","00022200","00222000","00220000","02200000"],
	["Chat","40000004","44000044","44444444","41444414","44433444","04144140","00411400","00000000"],
	["Vagues","00000000","00110011","01111111","11001100","00440044","04444444","44004400","00000000"]]

static func pattern(index):
	var art="0".repeat(24)
	for i in 8: art+="00"+PATTERNS[index][i+1]+"00"
	return art+"0".repeat(24)

const DYES=["top","trim","pants","feet","ink1","ink2","ink3","ink4"]
const LEGACY=["Boucles","Casque","Barrette","Casquette","Bonnet"]
const FIT=["hat_size","hat_lift","hat_depth"]
const ACCESSORIES={
	"hat":["Sans","Canotier","Béret","Ourson","Félin","Aviateur","Bob","Ruban","Couronne","Fleurs","Lapin","Magicien"],
	"neck":["Sans","Écharpe","Bijou","Nœud","Photo","Casque","Cravate","Marin"],
	"bag":["Sans","À dos","Sacoche","Papillon","Plumes","Rando","Abeille","Réacteur"]}
const PARTS={"hat_size":40,"hat_lift":50,"hat_depth":40,"island_top":24,"island_bottom":5,"island_shoes":11,"island_suit":8,"island_print":17,"layer":2,"neck":7,"bag":7,"hat":11,"weave":3,"lift":2,"anchor":2,"size3d":150,"rise3d":100,"depth3d":100,"turn3d":360}
const LOCAL=["model","anchor","size3d","rise3d","depth3d","turn3d"]
const DEFAULT={"hat_size":20,"hat_lift":25,"hat_depth":20,"hat_edge_dye":"","island_top":0,"island_bottom":0,"island_shoes":0,"island_suit":0,"island_print":0,
	"hat_dye":"","neck_dye":"","bag_dye":"","edge_dye":"","model":"","anchor":0,"size3d":75,"rise3d":50,"depth3d":50,"turn3d":180,
	"layer":0,"neck":0,"bag":0,"hat":0,"weave":0,"lift":0,"outer":"36539e","lace":"","sole":"","collar":0,"sleeve":0,"cut":0,"shoe":0,"top":"","trim":"ffffff","pants":"414959","feet":"2a3446",
	"ink1":"ffffff","ink2":"ffcd39","ink3":"f04b59","ink4":"243458","art":""}

# Keep the original file IDs. Only the fitting room uses a continuous
# index. Old avatars with two fields still display the outfit first.
static func head_id(d):
	return d.outfit.hat if d.outfit.hat or not d.accessory else ACCESSORIES.hat.size()-1+d.accessory

static func set_head(d,id):
	var last=ACCESSORIES.hat.size()-1
	d.outfit.hat=id if id<=last else 0
	d.accessory=maxi(0,id-last)
	for key in FIT: d.outfit[key]=DEFAULT[key]

static func parse(value):
	if not value is Dictionary: return {}
	var out=DEFAULT.duplicate()
	for k in value:
		if k not in DEFAULT: return {}
		var v=value[k]
		if k in PARTS:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>PARTS[k] or int(v)!=v: return {}
			out[k]=int(v)
		elif k in ["collar","sleeve"]:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>2 or int(v)!=v: return {}
			out[k]=int(v)
		elif k in ["cut","shoe"]:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>=(BOTTOMS.size() if k=="cut" else SHOES.size()) or int(v)!=v: return {}
			out[k]=int(v)
		elif not v is String: return {}
		elif k=="model":
			if v!="" and (v.length()!=64 or not v.is_valid_hex_number(false) or v.begins_with("+") or v.begins_with("-")): return {}
			out[k]=v.to_lower()
		elif k=="art":
			if v!="" and v.length()!=SIDE*SIDE: return {}
			for digit in v:
				if digit not in "01234": return {}
			out[k]=v
		elif (k in ["top","lace","sole"] or k.ends_with("_dye")) and v=="": continue
		elif v.length()==6 and Color.html_is_valid(v) and not v.begins_with("#"): out[k]=v.to_lower()
		else: return {}
	if out.island_top or out.island_bottom or out.island_shoes or out.island_suit or out.island_print:
		if not (out.island_top and out.island_shoes and out.island_bottom): return {}
	return out

static func top(d):
	if d.outfit.top!="": return Color(d.outfit.top)
	return Color(d.custom.get("color",preload("res://scripts/calibration.gd").FAVORITE[int(d.color)]))

static func look(d,index):
	var row=LOOKS[index]
	d.shirt=row[1]
	d.outfit.cut=row[2]
	d.outfit.shoe=row[3]
	for i in 4: d.outfit[DYES[i]]=row[4+i]

	if row.size()>8:
		set_head(d,row[8])
		d.outfit.neck=row[9]
		d.outfit.bag=row[10]
		d.outfit.hat_edge_dye=""
		d.outfit.hat_dye=row[11]
		d.outfit.bag_dye=row[12]
		d.outfit.neck_dye=""
		d.outfit.edge_dye=""

# Personal mesh files stay on this device. Omit unused additions so old
# readers can still accept an ordinary look created with legacy pieces.
static func portable(outfit):
	var result=outfit.duplicate()
	for k in LOCAL: result.erase(k)
	for k in PARTS:
		if k.begins_with("island_") and not result[k]: result.erase(k)
	for k in FIT:
		if result[k]==DEFAULT[k]: result.erase(k)
	for k in ["hat_dye","neck_dye","bag_dye","edge_dye","hat_edge_dye"]:
		if not result[k]: result.erase(k)
	return result

static func snapshot(d):
	var outfit=d.outfit.duplicate()
	outfit.top=top(d).to_html(false)
	return {"shirt":d.shirt,"outfit":outfit,"accessory":d.accessory}

static func saved(value):
	if not value is Dictionary or not value.has("shirt") or not value.has("outfit"): return {}
	var shirt=value.shirt
	if typeof(shirt) not in [TYPE_INT,TYPE_FLOAT] or shirt<0 or shirt>=TOPS.size() or int(shirt)!=shirt: return {}
	var outfit=parse(value.outfit)
	if outfit.is_empty() or outfit.top=="": return {}
	var accessory=value.get("accessory",0)
	if typeof(accessory) not in [TYPE_FLOAT,TYPE_INT] or accessory<0 or accessory>LEGACY.size() or int(accessory)!=accessory: return {}
	return {"shirt":int(shirt),"outfit":outfit,"accessory":int(accessory)}

static func stamp(body,d):
	if d.outfit.art.is_empty(): return
	var image=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	for i in SIDE*SIDE:
		var id=d.outfit.art[i]
		if id!="0": image.set_pixel(i%SIDE,int(i/SIDE),Color(d.outfit["ink"+id]))
	var badge=MeshInstance3D.new()
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Wrap the design around the front of the jumper.
	for i in SIDE+1:
		var u=i/float(SIDE)
		var x=(u-0.5)*0.322
		var z=(0.228 if d.outfit.layer else (0.209 if d.shirt==10 else 0.193))*sqrt(1.0-pow(x/0.268,2))
		for j in 2:
			surface.set_normal(Vector3(x/0.268,0,z/0.193).normalized())
			surface.set_uv(Vector2(u,j))
			surface.add_vertex(Vector3(x,0.841-j*0.322,z))
		if i:
			var v=i*2
			for q in [v-2,v,v+1,v+1,v-1,v-2]: surface.add_index(q)
	badge.name="Print"
	badge.mesh=surface.commit()
	var palette=preload("res://scripts/palette.gd")
	var mat=palette.paint(Color.WHITE,palette.cloth(d.outfit.weave),true,true)
	mat.set_shader_parameter("ink",ImageTexture.create_from_image(image))
	mat.set_shader_parameter("printed",true)
	badge.material_override=mat
	body.add_child(badge)
