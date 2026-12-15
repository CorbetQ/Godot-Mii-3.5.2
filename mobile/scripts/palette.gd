extends RefCounted

enum Finish {SKIN=0, COTTON=1, SHOE=3, CAP=4, DENIM=5, WOOL=6, LEATHER=7, HAIR=8, BEARD=9, METAL=10, RUBBER=11, FACE=12}
const PORES=preload("res://art/materials/skin.png")
const FLECKS=preload("res://art/materials/flecks.png")
const STRANDS=preload("res://art/materials/strand.png")
const TWILL=preload("res://art/materials/denim.png")
const KNIT=preload("res://art/materials/wool.png")
const HIDE=preload("res://art/materials/leather.png")
const THREAD=preload("res://art/materials/cotton.png")
static var pool={}

static func cloth(weave):
	return [Finish.COTTON,Finish.DENIM,Finish.WOOL,Finish.LEATHER][int(weave)]

# Only unmodified materials are pooled. Never share a print, cap or joint.
static func paint(color,finish=Finish.COTTON,torso=false,unique=false,tucked=false):
	var tint=Color(color)
	var key=Vector4i(tint.to_rgba32(),finish,int(torso),int(tucked))
	if not unique and pool.has(key): return pool[key]
	var material=ShaderMaterial.new()
	if finish in [Finish.HAIR,Finish.BEARD]:
		material.shader=preload("res://scripts/hair.gdshader")
		material.set_shader_parameter("beard",finish==Finish.BEARD)
		if finish==Finish.BEARD: material.set_shader_parameter("strands",STRANDS)
		else: material.set_shader_parameter("flecks",FLECKS)
	else:
		material.shader=preload("res://scripts/cel.gdshader")
		material.set_shader_parameter("finish",finish)
		material.set_shader_parameter("softness",float(finish in [Finish.SKIN,Finish.FACE]))
		material.set_shader_parameter("metal",float(finish==Finish.METAL))
		material.set_shader_parameter("nap",0.087 if finish==Finish.WOOL else (0.034 if finish in [Finish.COTTON,Finish.DENIM] else 0.0))
		material.set_shader_parameter("pores",PORES)
		material.set_shader_parameter("torso",torso)
		var tile=THREAD
		match finish:
			Finish.DENIM: tile=TWILL
			Finish.WOOL: tile=KNIT
			Finish.LEATHER,Finish.SHOE,Finish.RUBBER: tile=HIDE
		material.set_shader_parameter("tile",tile)
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("tucked",tucked)
	if not unique:
		if pool.size()>=256: pool.erase(pool.keys().front())
		pool[key]=material
	return material
