extends RefCounted

const Palette=preload("res://scripts/palette.gd")
const MAP_SHADER=preload("res://scripts/export_maps.gdshader")
const SKIN=preload("res://scripts/complexion.gdshader")
const CLOTH=preload("res://scripts/island_cloth.gdshader")
const HAIR=preload("res://scripts/hair.gdshader")
const CEL=preload("res://scripts/cel.gdshader")
const LENS=preload("res://scripts/island_lens.gdshader")
const GLASSES=preload("res://scripts/spectacles.gdshader")
const FRAME=preload("res://scripts/island_glass.gdshader")
var maps={}
var cached={}
var materials=[]
var textures=[]
var failed=false

# All maps are rendered in one frame alongside the high resolution face mask.
func prepare(actor):
	for obj in actor.find_children("*","MeshInstance3D",true,false):
		if not obj.is_visible_in_tree() or not obj.mesh: continue
		for i in obj.mesh.get_surface_count():
			var src=obj.get_active_material(i)
			if not src is ShaderMaterial or src.shader not in [CLOTH,SKIN] or maps.has(src): continue
			var mat=ShaderMaterial.new()
			mat.shader=MAP_SHADER
			var cloth=src.shader==CLOTH
			mat.set_shader_parameter("textile",cloth)
			var keys=["pattern","underlayer","tint","albedo","occlusion","coverage","metalness"] if cloth else ["skin","beard","blush","marks","stubble","has_beard","make_top","eye_paint","original_paint","classic_shadow","wrinkle_up","wrinkle_low","stubble3d","makeup3d"]
			for key in keys:
				var val=src.get_shader_parameter(key)
				if val!=null: mat.set_shader_parameter(key,val)
			var vp=SubViewport.new()
			vp.disable_3d=true
			vp.size=Vector2i(512,512) if cloth else Vector2i(1024,512)
			vp.render_target_update_mode=SubViewport.UPDATE_ONCE
			var surface=ColorRect.new()
			surface.size=vp.size
			surface.material=mat
			vp.add_child(surface)
			actor.add_child(vp)
			maps[src]=vp

func image(tex,face=false):
	var img=tex.get_image()
	if not img or img.is_empty():
		failed=true
		return null
	if img.is_compressed() and img.decompress()!=OK:
		failed=true
		return null
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	if face:
		# ViewportTexture stores premultiplied edge pixels. glTF uses straight alpha.
		if img.get_used_rect().size==Vector2i.ZERO:
			failed=true
			return null
		img.fix_alpha_edges()
		if img.get_format()==Image.FORMAT_RGBA8:
			var rgba=img.get_data()
			var rect=img.get_used_rect()
			for y in range(rect.position.y,rect.end.y):
				var i=(y*img.get_width()+rect.position.x)*4
				for x in rect.size.x:
					var alpha=rgba[i+3]
					if alpha>0 and alpha<255:
						for k in 3: rgba[i+k]=mini(255,roundi(rgba[i+k]*255.0/alpha))
					i+=4
			img.set_data(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8,rgba)
			img.fix_alpha_edges()
	return img

func describe(mat):
	if cached.has(mat): return cached[mat]
	var name="Matière"
	var color=Color.WHITE
	var transparent=""
	var rough=0.8
	var metal=0.0
	var tex
	var scale_u=1.0
	var normal
	var nearest=false
	var face=false
	var repeat=false
	if mat is BaseMaterial3D:
		color=mat.albedo_color
		tex=mat.albedo_texture
		face=tex is ViewportTexture
		name="Traits du visage" if face else "Détail"
		if mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
			transparent="MASK" if mat.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED else "BLEND"
		metal=mat.metallic
		rough=mat.roughness
		repeat=mat.texture_repeat and not face
	elif mat is ShaderMaterial:
		if mat.shader==SKIN:
			name="Teint et maquillage"
			scale_u=0.5
			tex=maps[mat].get_texture()
		elif mat.shader==CLOTH:
			name="Tissu Île"
			tex=maps[mat].get_texture()
			normal=mat.get_shader_parameter("normal_map")
			repeat=true
		elif mat.shader==HAIR:
			name="Barbe" if mat.get_shader_parameter("beard") else "Cheveux"
			rough=0.68
			if mat.get_shader_parameter("bump_locks"): normal=mat.get_shader_parameter("lock_normal")
		elif mat.shader==GLASSES:
			name="Lunettes"
			color=mat.get_shader_parameter("tint")
			tex=mat.get_shader_parameter("pair")
			scale_u=0.5
			transparent="MASK"
			rough=0.38
		elif mat.shader==LENS:
			var opacity=mat.get_shader_parameter("opacity")
			if opacity<0: return {}
			name="Verres"
			color=mat.get_shader_parameter("tint").darkened(0.5)
			color.a=opacity
			transparent="BLEND"
			rough=0.22
		elif mat.shader==FRAME:
			name="Monture"
			color=mat.get_shader_parameter("tint")
			normal=mat.get_shader_parameter("relief")
			rough=0.37
		elif mat.shader==CEL:
			color=mat.get_shader_parameter("tint")
			var finish=mat.get_shader_parameter("finish")
			if mat.get_shader_parameter("printed"):
				name="Motif personnalisé"
				color=Color.WHITE
				tex=mat.get_shader_parameter("ink")
				transparent="MASK"
				nearest=true
			elif finish==Palette.Finish.CAP:
				name="Coiffe"
				tex=mat.get_shader_parameter("fabric")
			elif finish==Palette.Finish.METAL:
				name="Métal"
				metal=0.65
				rough=0.3
			elif finish in [Palette.Finish.SKIN,Palette.Finish.FACE]: name="Peau"
			elif finish in [Palette.Finish.LEATHER,Palette.Finish.SHOE]:
				name="Cuir"
				rough=0.53
			else: name="Tissu"
		else:
			failed=true
			return {}
	var base=color.srgb_to_linear()
	var pbr={"baseColorFactor":[base.r,base.g,base.b,color.a],"roughnessFactor":rough,"metallicFactor":metal}
	var item={"name":name,"pbrMetallicRoughness":pbr,"doubleSided":true}
	if transparent:
		item.alphaMode=transparent
		if transparent=="MASK": item.alphaCutoff=0.40
	if tex:
		pbr.baseColorTexture={"index":textures.size()}
		textures.append([image(tex,face),2 if nearest else (1 if repeat else 0),name])
	if normal:
		item.normalTexture={"index":textures.size(),"scale":0.16}
		textures.append([image(normal),1,name+" · relief"])
	var result={"id":materials.size(),"name":name,"scale_u":scale_u,"uv":tex!=null or normal!=null}
	cached[mat]=result
	materials.append(item)
	return result

# Preserve the two-tone cuts, including classic hair meshes without UVs.
static func locks(mat,vertices,source):
	var style=mat.get_shader_parameter("blend_style")
	var base=mat.get_shader_parameter("tint").srgb_to_linear()
	var accent=mat.get_shader_parameter("accent").srgb_to_linear() if style else base
	var fringe=mat.get_shader_parameter("fringe_piece")
	var colors=PackedColorArray()
	colors.resize(vertices.size())
	for i in vertices.size():
		var p=vertices[i]
		var factor=0.0
		match style:
			1: factor=1.0-smoothstep(12,51,p.y)
			2: factor=1.0 if fringe else smoothstep(13,29,p.z)
			3: factor=smoothstep(-1,1,p.x)
			4: factor=smoothstep(39,63,p.y)
			5: factor=1.0-smoothstep(-27,-10,p.z)
		var c=base.lerp(accent,factor)
		if source!=null: c*=lerpf(0.82,1,smoothstep(0.5,1,source[i].a))
		c.a=1
		colors[i]=c
	return colors
