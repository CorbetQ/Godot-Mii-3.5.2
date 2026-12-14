extends RefCounted

# A missing outfit means a pre-1.0 avatar. Preserve the original shirt index
# and follow the favourite colour until an independent top colour is chosen.
const SIDE=12
const TOPS=["Pull","Marinière","Polo","Cœur","Veste","T-shirt"]
const BOTTOMS=["Pantalon","Short","Jupe","Jogging","Bermuda","Jupe plissée"]
const SHOES=["Ville","Baskets","Bottes","Tennis","Bottines","Sport"]
const LOOKS=[
	["Océan",1,1,1,"147bd4","fffaf0","273f67","f1f5ff"],
	["Campus",4,0,3,"ed535b","ffe8c9","273248","d8444d"],
	["Sakura",2,5,4,"fff5f6","df609a","df609a","5b364b"],
	["Pistache",5,3,5,"9ad741","fff9ea","234d57","7dbb35"],
	["Caramel",0,4,2,"ffb745","9c5326","6f4531","a05736"],
	["Bonbon",3,2,1,"936ae2","ffda65","5344ab","ffd651"]]
const DYES=["top","trim","pants","feet","ink1","ink2","ink3","ink4"]
const DEFAULT={"cut":0,"shoe":0,"top":"","trim":"ffffff","pants":"414959","feet":"2a3446",
	"ink1":"ffffff","ink2":"ffcd39","ink3":"f04b59","ink4":"243458","art":""}

static func parse(value):
	if not value is Dictionary: return {}
	var out=DEFAULT.duplicate()
	for k in value:
		if k not in DEFAULT: return {}
		var v=value[k]
		if k in ["cut","shoe"]:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or v<0 or v>5 or int(v)!=v: return {}
			out[k]=int(v)
		elif not v is String: return {}
		elif k=="art":
			if v!="" and v.length()!=SIDE*SIDE: return {}
			for digit in v:
				if digit not in "01234": return {}
			out[k]=v
		elif k=="top" and v=="": continue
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
		var z=0.178*sqrt(1.0-pow(x/0.237,2))
		for j in 2:
			surface.set_uv(Vector2(u,j))
			surface.add_vertex(Vector3(x,0.86-j*0.322,z))
		if i:
			var v=i*2
			for q in [v-2,v,v+1,v+1,v-1,v-2]: surface.add_index(q)
	badge.mesh=surface.commit()
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(image)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	badge.material_override=mat
	body.add_child(badge)
