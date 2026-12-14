extends RefCounted

# Keep materials local to a model's lifetime. Only the shader is shared.
static func paint(color,soft=0.0,gloss=0.0):
	var material=ShaderMaterial.new()
	material.shader=preload("res://scripts/cel.gdshader")
	material.set_shader_parameter("tint",Color(color))
	material.set_shader_parameter("softness",soft)
	material.set_shader_parameter("sheen",gloss)
	return material
