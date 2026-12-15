extends Skeleton3D
# Ten retargeted joints support both Plaza animation and authored keyframes.
const Island=preload("res://scripts/island.gd")
const Wear=preload("res://scripts/outfit.gd")
const Palette=preload("res://scripts/palette.gd")
const CATEGORIES=["Hauts","Bas","Souliers","Costumes","Imprimés"]
const KEYS=["island_top","island_bottom","island_shoes","island_suit","island_print"]
const GROUPS=["Tops","Bottoms","Shoes","All"]
const STYLES=[
	["TshirtLong","TshirtHalf","TshirtSleeveless","TshirtLong_In","TshirtHalf_In","TshirtSleeveless_In",
	"YshirtLong","YshirtPuff","YshirtSleeveless","YshirtLong_In","YshirtPuff_In","YshirtSleeveless_In",
	"CoatLong","OuterLong","longAlineHalf","longAlineSleeveless","longAlongLong","longAlongSleeveless",
	"longBoxDressLong","longBoxDressSleeveless","longDressSleeveless","longOverallLong","longSalopetteHalf","longSalopetteLong"],
	["PantsLong","PantsWide","SkirtBox","SkirtMini","SkirtLong"],
	["Standard","Sneaker","Highcut","Skate","Loafer","Mule","Pointed","Pumps","Sandal","BootsShort","BootsLong"],
	["BodySuitLong","BoxLong","CostumeLong","CupLong","CylinderLong","MonsterLong","PlumpLong"]]
const TITLES=[
	["Manches longues","T-shirt","Débardeur","Pull ajusté","T-shirt ajusté","Marcel","Chemise","Bouffante","Chemisier","Chemise cintrée","Ballon","Sans manches","Manteau","Veste","Trapèze","Bretelles","Tunique","Chasuble","Robe droite","Robe légère","Robe longue","Combinaison","Salopette","Bleu de travail"],
	["Pantalon","Large","Jupe droite","Mini","Jupe longue"],
	["Classiques","Baskets","Montantes","Skate","Mocassins","Mules","Pointues","Escarpins","Sandales","Bottines","Bottes"],
	["Justaucorps","Cube","Mascotte","Tasse","Cylindre","Monstre","Ballon"]]
const TEXTURE=["ClothTopsTshirtLongTexDefault_Body_","ClothBottomsPantsLongTexDefault_Body_","ClothShoesStandardTexDefault_Body_","ClothSocksBodyBaseTexDefault_Socks_"]
var actor
var binding=Skin.new()

static func select(o,slot,id):
	if not o.island_top:
		o.island_top=1
		o.island_bottom=1
		o.island_shoes=1
	if slot!=3: o.island_suit=0
	if slot==1 and STYLES[0][o.island_top-1].begins_with("long"): o.island_top=1
	if slot==4 and id:
		o.island_top=1
		o.island_bottom=1
		o.island_shoes=1
	o[KEYS[slot]]=id

static func reset(o):
	for key in KEYS: o[key]=0

static func style_name(slot,id):
	return "Cloth"+GROUPS[slot]+STYLES[slot][id-1]

static func textile(slot,tint,pattern,low=false):
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/island_cloth.gdshader")
	mat.set_shader_parameter("tint",tint)
	if slot<0: return mat
	var base=TEXTURE[slot]
	if pattern:
		mat.set_shader_parameter("albedo",Island.texture(base+"Alb.%02d"%(pattern-1),low))
		mat.set_shader_parameter("pattern",true)
	elif slot==3 or (low and slot in [0,1]):
		base="BodyBaseDefault_"+["Tops","Bottoms","","Socks"][slot]+"_"
		low=true
		mat.set_shader_parameter("albedo",Island.texture(base+"Alb",low))
		mat.set_shader_parameter("underlayer",true)
	for pair in [["normal_map","Nrm"],["occlusion","Ocl"],["rough","Rgh"],["metalness","Mtl"],["coverage","Skm" if base.begins_with("BodyBaseDefault") or slot==3 else "Msk"]]:
		var tex=Island.texture(base+pair[1],low)
		if tex: mat.set_shader_parameter(pair[0],tex)
	return mat

func piece(slot,id,shade,pattern,low):
	var name_key=style_name(slot,id)
	var obj=Island.part(self,name_key,textile(slot if id==1 and slot<3 else -1,shade,pattern,low))
	if not obj: return
	obj.skeleton=NodePath("..")
	obj.skin=binding

func fit(puppet,d,skin,low):
	actor=puppet
	name="Island"
	process_priority=50
	for i in 10:
		add_bone("joint%d"%i)
		binding.add_bind(i,Transform3D.IDENTITY)
	var o=d.outfit
	var top=Wear.top(d)
	var bottoms=Color(o.pants)
	var shoes=Color(o.feet)
	if o.island_suit:
		piece(3,o.island_suit,top,0,low)
	else:
		var cut=STYLES[0][o.island_top-1]
		piece(0,o.island_top,top,o.island_print,low)
		if not cut.begins_with("long"):
			piece(1,o.island_bottom,bottoms,o.island_print,low)
		piece(2,o.island_shoes,shoes,o.island_print,low)
		for i in 2:
			if "Half" in cut or "Sleeveless" in cut or "Puff" in cut:
				var sleeve=preload("res://scripts/body.gd").form(actor.arms[i],preload("res://scripts/body.gd").SLEEVE,skin,0,0,0,0,Palette.Finish.SKIN)
				sleeve.scale=Vector3(0.78,1.08,0.78)
				if not "Sleeveless" in cut:
					sleeve.scale.y=0.76
					sleeve.position.y=-0.13
			if o.island_bottom>2 or cut.begins_with("long") or o.island_shoes>=5:
				var x=(i*2-1)*0.116
				var leg=actor.legs[i].get_child(0)
				var body=preload("res://scripts/body.gd")
				body.form(leg,[[0.04,0.064,0.06,0],[0.215,0.064,0.068,0],[0.40,0.083,0.079,0]],skin,x,0,0,0,Palette.Finish.SKIN)
				if o.island_shoes not in [6,7,8,9]:
					var sock=body.form(leg,[[0.039,0.076,0.077,0],[0.135,0.072,0.076,0]],Color.WHITE,x)
					sock.material_override=textile(3,Color.WHITE,o.island_print,low)
	synchronize()

func _process(_delta):
	synchronize()

# Transform the cloth's neutral T-pose into the same local spaces as the
# hands and feet. Keep the elbow and knee pivots in the unscaled spaces.
func synchronize():
	var trunk=actor.body.transform*actor.chest.transform
	var chest=trunk*Transform3D(Basis.from_scale(Vector3(1.17,1.08,1.02)),Vector3(0,-0.692,0))
	var pelvis=Transform3D(Basis.from_scale(Vector3(0.91*actor.build_width,1.035*actor.leg_length,0.93)),actor.body.position)
	set_bone_pose(0,chest)
	set_bone_pose(1,pelvis)
	for i in 2:
		var s=i*2-1
		var arm=actor.shoulders.transform*actor.arms[i].transform
		var hand_space=Transform3D(Basis(Vector3.BACK,-s*PI/2)*Basis.from_scale(Vector3(0.99,1.04,1.01)),Vector3.ZERO)
		hand_space.origin=Vector3(0,0,0.019)-hand_space.basis*Vector3(0.15*s,0.975,0)
		var upper=arm*hand_space
		set_bone_pose(2+i,upper)
		set_bone_pose(4+i,arm*bend(i,Vector3(0,-0.224,0))*hand_space)
		var hip=actor.legs[i]
		var leg=hip.transform*hip.get_child(0).transform
		var leg_space=Transform3D(Basis.from_scale(Vector3(1.16,0.70,1.07)),Vector3.ZERO)
		set_bone_pose(6+i,leg*leg_space)
		set_bone_pose(8+i,leg*bend(i+2,Vector3(0.116*s,0.23,0))*leg_space)

func bend(i,pin):
	var theta=actor.joint_angles[i]
	if theta==0: return Transform3D.IDENTITY
	var space=actor.bindings[i].space
	var rot=space.inverse()*Basis(Vector3.BACK,theta)*space
	return Transform3D(rot,pin-rot*pin)
