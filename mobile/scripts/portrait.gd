extends Node3D
# Static editor preview. Only reads original assets from a local folder or
# user-selected ZIP, never includes them in the Android build.
const Catalog=preload("res://scripts/catalog.gd")
const D=preload("res://scripts/avatar_data.gd")
static var folder=""
static var archive
static var paths={}
static var meshes={}
static var textures={}
var mask
static func available():
	return folder!="" or archive!=null

static func open(path=""):
	if path=="" and OS.has_feature("editor"):
		var root=ProjectSettings.globalize_path("res://").path_join("../mods/Timimimi.Mii/Assets/Mii/")
		if DirAccess.dir_exists_absolute(root+"AFLResHigh_2_3_shape"):
			folder=root
			return true
	if path=="" or not FileAccess.file_exists(path): return false
	var z=ZIPReader.new()
	if z.open(path)!=OK: return false
	var index={}
	# The repository also contains incompatible meshes with identical names
	# under model/head. Android flattens the selected files into a second ZIP.
	for f in z.get_files():
		var file=f.get_file()
		if not file in Catalog.HASHES: continue
		var folder_name="AFLResHigh_2_3_"+("shape" if file.ends_with("glb") else "texture")
		if f!=file and f.get_base_dir().get_file()!=folder_name: continue
		if file in index: return false
		index[file]=f
	if index.size()!=Catalog.HASHES.size(): return false
	# Verify the core before switching packs. All other hashes are checked
	# lazily in read() to avoid decompressing every file at Android startup.
	for file in ["Faceline_0.glb","Mask_0.glb","Eye_2.png"]:
		if not matches(file,z.read_file(index[file])): return false
	meshes.clear()
	textures.clear()
	paths=index
	archive=z
	return true

static func read(file):
	if not Catalog.HASHES.has(file): return PackedByteArray()
	var raw=PackedByteArray()
	if archive!=null and file in paths:
		raw=archive.read_file(paths[file])
	elif folder!="":
		var path=folder+"AFLResHigh_2_3_"+("shape/" if file.ends_with("glb") else "texture/")+file
		if FileAccess.file_exists(path): raw=FileAccess.get_file_as_bytes(path)
	return raw if matches(file,raw) else PackedByteArray()

static func matches(file,raw):
	if raw.is_empty(): return false
	var h=HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(raw)
	return h.finish().hex_encode()==Catalog.HASHES[file]

static func mesh_for(file):
	if meshes.has(file): return meshes[file]
	var raw=read(file+".glb")
	if raw.is_empty(): return null
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_buffer(raw,"",state)!=OK: return null
	var model=doc.generate_scene(state)
	var items=model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D: items.append(model)
	if not items.is_empty(): meshes[file]=items[0].mesh
	model.free()
	return meshes.get(file)

static func has_face(d):
	if not available(): return false
	return mesh_for("Faceline_%d"%d.face)!=null and mesh_for("Mask_%d"%d.face)!=null and texture_for("Eye_%d"%d.eye)!=null and texture_for("Mouth_%d"%d.mouth)!=null

static func texture_for(file):
	if file in textures: return textures[file]
	var raw=read(file+".png")
	if raw.is_empty(): return null
	var im=Image.new()
	if im.load_png_from_buffer(raw)!=OK: return null
	textures[file]=ImageTexture.create_from_image(im)
	return textures[file]

func part(file,color,tex=null):
	var geo=mesh_for(file)
	if not geo: return null
	var obj=MeshInstance3D.new()
	obj.mesh=geo
	var m=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=0.93
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if tex:
		m.albedo_texture=tex
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	obj.material_override=m
	add_child(obj)
	return obj

func decal(file,x,y,sx,sy,color,flip=false,angle=0.0,mode=0):
	var tex=texture_for(file)
	if not tex: return
	var sprite=Sprite2D.new()
	sprite.texture=tex
	sprite.flip_h=flip
	sprite.position=Vector2(x,y)
	sprite.scale=Vector2(sx,sy)
	sprite.rotation=angle
	if mode==0: sprite.modulate=color
	else:
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/channels.gdshader")
		mat.set_shader_parameter("tint",color)
		mat.set_shader_parameter("mode",mode)
		sprite.material=mat
	mask.add_child(sprite)

func build(d):
	var skin=D.color(d,"skin",D.SKIN)
	var hair=D.color(d,"hair_color",D.HAIR)
	part("Faceline_%d"%d.face,skin)
	for key in ["Hair1","Forehead1","Cap1"]:
		var layer=part(key+"_%d"%d.hair,skin if key=="Forehead1" else (D.color(d,"color",D.COLORS) if key=="Cap1" else hair))
		if layer and d.flip: layer.scale.x=-1
		if layer and d.accessory>=4:
			var mat=ShaderMaterial.new()
			mat.shader=preload("res://scripts/tucked.gdshader")
			mat.set_shader_parameter("tint",layer.material_override.albedo_color)
			layer.material_override=mat
	mask=SubViewport.new()
	mask.size=Vector2i(512,512)
	mask.transparent_bg=true
	mask.disable_3d=true
	mask.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(mask)
	part("Mask_%d"%d.face,Color.WHITE,mask.get_texture())
	if d.lines: decal("Faceline_%d"%d.lines,256,256,1,1,skin.darkened(0.35))
	if d.makeup: decal("FaceMake_%d"%d.makeup,256,256,1,1,Color("f69790"))
	for i in [-1,1]:
		var ex=(1+d.eye_size*0.4)*0.256
		var ey=ex*(0.64+d.eye_tall*0.12)
		var bx=(1+d.brow_size*0.4)*0.225
		var by=bx*(0.64+d.brow_tall*0.12)
		var id=d.eye
		if d.mood==1 or (d.mood==4 and i>0): id=43
		decal("Eye_%d"%id,256+i*(d.eye_gap*7.1+76*ex),147.61+8.61*d.eye_y,ex,ey,D.color(d,"iris",D.EYES),i>0,i*(d.eye_rot-4)*0.17,1)
		decal("Eyebrow_%d"%d.brow,256+i*(d.brow_gap*7.1+72*bx),132.4+8.61*d.brow_y,bx,by,D.color(d,"brow_color",D.HAIR),i>0,i*(d.brow_rot-6)*0.15)
		if d.stache:
			var s=0.34+d.stache_size*0.076
			decal("Mustache_%d"%d.stache,256+i*64*s,254+8.61*d.stache_y,s,s,D.color(d,"beard_color",D.HAIR),i>0)
	var mw=0.26+0.1*d.mouth_size
	decal("Mouth_%d"%([d.mouth,1,11,23,d.mouth][int(d.mood)]),256,234+8.61*d.mouth_y,mw,mw*(0.64+d.mouth_tall*0.12),D.color(d,"lip",D.LIPS),false,0,2)
	if d.mole: decal("Mole_1",142+14.23*d.mole_x,144+8.61*d.mole_y,0.12+0.055*d.mole_size,0.12+0.055*d.mole_size,Color.BLACK)
	if d.beard: part("Beard_%d"%d.beard,D.color(d,"beard_color",D.HAIR))
	var ns=0.4+0.17*d.nose_size
	var nose=part("Nose_%d"%d.nose,skin)
	if nose:
		nose.position=Vector3(0,37.5-1.5*d.nose_y,24.5)
		nose.scale=Vector3.ONE*ns
	decal("Noseline_%d"%d.nose,256,217+8.61*d.nose_y,ns*0.35,ns*0.35,Color("422a23"))
	if d.glasses:
		for i in [-1,1]:
			var s=0.32+d.glass_size*0.041
			decal("Glass_%d"%d.glasses,256+i*128*s,165+8.61*d.glass_y,s,s,D.color(d,"frame",D.HAIR),i>0)
