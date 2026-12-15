extends RefCounted

# A bounded pool for immutable colours. Textured caps use their own material.
static var pool={}
static func paint(color,soft=0.0,gloss=0.0,finish=0,unique=false):
	var tint=Color(color)
	var key=Vector4i(tint.to_rgba32(),int(soft*100),int(gloss*100),finish)
	if not unique and pool.has(key): return pool[key]
	var material=ShaderMaterial.new()
	material.shader=preload("res://scripts/cel.gdshader")
	material.set_shader_parameter("tint",tint)
	material.set_shader_parameter("softness",soft)
	material.set_shader_parameter("sheen",gloss)
	material.set_shader_parameter("finish",finish)
	if not unique:
		if pool.size()>=256: pool.erase(pool.keys().front())
		pool[key]=material
	return material
