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
	["Verger",7,4,10,"fff0de","84b442","84b442","ffc32c"]]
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
const PARTS={"layer":2,"neck":3,"bag":2,"hat":3,"weave":3,"lift":2}
const DEFAULT={"layer":0,"neck":0,"bag":0,"hat":0,"weave":0,"lift":0,"outer":"36539e","lace":"","sole":"","collar":0,"sleeve":0,"cut":0,"shoe":0,"top":"","trim":"ffffff","pants":"414959","feet":"2a3446",
	"ink1":"ffffff","ink2":"ffcd39","ink3":"f04b59","ink4":"243458","art":""}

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
		elif k=="art":
			if v!="" and v.length()!=SIDE*SIDE: return {}
			for digit in v:
				if digit not in "01234": return {}
			out[k]=v
		elif k in ["top","lace","sole"] and v=="": continue
		elif v.length()==6 and Color.html_is_valid(v) and not v.begins_with("#"): out[k]=v.to_lower()
		else: return {}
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

static func snapshot(d):
	var outfit=d.outfit.duplicate()
	outfit.top=top(d).to_html(false)
	return {"shirt":d.shirt,"outfit":outfit}

static func saved(value):
	if not value is Dictionary or not value.has("shirt") or not value.has("outfit"): return {}
	var shirt=value.shirt
	if typeof(shirt) not in [TYPE_INT,TYPE_FLOAT] or shirt<0 or shirt>=TOPS.size() or int(shirt)!=shirt: return {}
	var outfit=parse(value.outfit)
	if outfit.is_empty() or outfit.top=="": return {}
	return {"shirt":int(shirt),"outfit":outfit}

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
			surface.set_uv(Vector2(u,j))
			surface.add_vertex(Vector3(x,0.841-j*0.322,z))
		if i:
			var v=i*2
			for q in [v-2,v,v+1,v+1,v-1,v-2]: surface.add_index(q)
	badge.name="Print"
	badge.mesh=surface.commit()
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(image)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	badge.material_override=mat
	body.add_child(badge)
