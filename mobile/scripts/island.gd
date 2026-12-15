extends RefCounted

# Read only the converted arrays. Never instantiate scene nodes from the source.
const Palette=preload("res://scripts/palette.gd")
const PATH="res://art/collection/"
static var packs={}
static var index_by_group={}
static var models={}
static var images={}

static func archive(group):
	if not packs.has(group):
		var zip=ZIPReader.new()
		if zip.open(PATH+group+".pack")!=OK: return null
		packs[group]=zip
		# ZIPReader searches the central directory for every file_exists.
		# Index once so variant fallback does not scan thousands of entries.
		var index={}
		for path in zip.get_files(): index[path]=true
		index_by_group[group]=index
	return packs[group]

static func contains(group,path):
	if not index_by_group.has(group) and not archive(group): return false
	return index_by_group[group].has(path)

static func texture(key,low=false,group="island"):
	var name=("lo/" if low else "")+key+".png"
	if images.has(name): return images[name]
	var zip=archive(group)
	if not contains(group,name): return null
	var im=Image.new()
	if im.load_png_from_buffer(zip.read_file(name))!=OK: return null
	im.generate_mipmaps()
	if images.size()>=96: images.erase(images.keys().front())
	images[name]=ImageTexture.create_from_image(im)
	if key.begins_with("Eye") and key.substr(3).is_valid_int():
		images[name].set_meta("eye_rect",Rect2(im.get_used_rect()))
	return images[name]

static func mesh(key,group="island"):
	if models.has(key): return models[key]
	var zip=archive(group)
	if not contains(group,key+".geo"): return null
	var bytes=StreamPeerBuffer.new()
	bytes.data_array=zip.read_file(key+".geo")
	var item=ArrayMesh.new()
	for i in bytes.get_u32():
		var nv=bytes.get_u32()
		var ni=bytes.get_u32()
		var flags=bytes.get_u32()
		var a=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=bytes.get_data(nv*12)[1].to_vector3_array()
		a[Mesh.ARRAY_NORMAL]=bytes.get_data(nv*12)[1].to_vector3_array()
		a[Mesh.ARRAY_TEX_UV]=bytes.get_data(nv*8)[1].to_vector2_array()
		var rgb=bytes.get_data(nv*12)[1].to_vector3_array()
		if flags&2: a[Mesh.ARRAY_TEX_UV2]=bytes.get_data(nv*8)[1].to_vector2_array()
		if flags&1:
			a[Mesh.ARRAY_BONES]=bytes.get_data(nv*16)[1].to_int32_array()
			a[Mesh.ARRAY_WEIGHTS]=bytes.get_data(nv*16)[1].to_float32_array()
		a[Mesh.ARRAY_INDEX]=bytes.get_data(ni*4)[1].to_int32_array()
		var colors=PackedColorArray()
		for c in rgb: colors.append(Color(c.x,c.y,c.z))
		a[Mesh.ARRAY_COLOR]=colors
		item.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	if models.size()>=128: models.erase(models.keys().front())
	models[key]=item
	return item

static func part(parent,key,material,group="island"):
	var geo=mesh(key,group)
	if not geo: return null
	var obj=MeshInstance3D.new()
	obj.name=key
	obj.mesh=geo
	obj.material_override=material
	parent.add_child(obj)
	return obj

static func ears(root,id,skin,y):
	for s in [-1,1]:
		var ear=part(root,"MiiEar%02d"%(id-1),Palette.paint(skin,Palette.Finish.FACE))
		if ear:
			ear.position=Vector3(s*24.1,22.9+y,3.3)
			ear.rotation.y=-0.50*s
			ear.rotation.z=-0.28*s
			ear.scale=Vector3(s*100,100,100)

static func chin(root,id,beard,y,low,head):
	var key="MiiBeard%02d"%(id-1)
	var mat=Palette.paint(beard,Palette.Finish.BEARD,false,true)
	mat.set_shader_parameter("layered",true)
	for i in 3:
		var tex=texture(key+"_Mim"+["","_2","_3"][i],low)
		if tex: mat.set_shader_parameter(["shade_map","glint_map","detail_map"][i],tex)
	var obj=part(root,key,mat)
	if obj:
		obj.scale=Vector3.ONE*100
		obj.position=Vector3(0,CHIN_Y[head-1],CHIN_Z[head-1]) if head else Vector3(0,-y,0.12)

# The 32 x 32 position maps store depth modulo 256 in alpha. Only the
# centre column is needed for nose and bridge anchors. Consecutive samples
# stay within half a cycle on this column. Decode once per head.
static var profiles={}
static func bridge(head,y,clearance):
	if not head: return 25.14+clearance
	if not profiles.has(head):
		var img=Image.new()
		var raw=archive("hair").read_file("MiiFaceline%02d_Pos.png"%(head-1))
		if img.load_png_from_buffer(raw)!=OK or img.get_size()!=Vector2i(32,32): return 25.14+clearance
		var samples=PackedFloat32Array([0.0])
		var prev=img.get_pixel(15,0).a8
		for row in range(1,32):
			var alpha=img.get_pixel(15,row).a8
			samples.append(samples[-1]+float(posmod(alpha-prev+128,256)-128)/82.0)
			prev=alpha
		profiles[head]=samples
	var depths=profiles[head]
	var row=clampf((80.594-y)*32.0/100.237-0.5,0.0,31.0)
	var i=floori(row)
	return 25.14+clearance+lerpf(depths[i],depths[mini(i+1,31)],row-i)-depths[15]

static func nose_anchor(d,offset):
	var y=36.5-1.5*d.nose_y
	return Vector3(0,offset+y,bridge(d.island_face,y,0.86))

static func glass_anchor(d,offset):
	var y=46.0-1.5*d.glass_y
	return Vector3(0,offset+y,bridge(d.island_face,y,2.36))

static func glasses(root,d,tint,y,low):
	var key="MiiGlass%02d"%(d.glasses3d-1)
	var model=mesh(key)
	if not model: return
	var obj=MeshInstance3D.new()
	obj.name=key
	root.add_child(obj)
	obj.mesh=model
	obj.position=glass_anchor(d,y)
	obj.scale=Vector3.ONE*(40.0+15.0*d.glass_size)
	var frame=ShaderMaterial.new()
	frame.shader=preload("res://scripts/island_glass.gdshader")
	frame.set_shader_parameter("tint",tint)
	frame.set_shader_parameter("relief",texture(key+"_Nrm",low))
	obj.set_surface_override_material(0,frame)
	# The two alternative lens surfaces occupy the same plane. Draw one.
	for i in [1,2]:
		var lens=ShaderMaterial.new()
		lens.shader=preload("res://scripts/island_lens.gdshader")
		lens.render_priority=3
		var active=(i==1)==(d.glass_tint==3)
		lens.set_shader_parameter("tint",tint)
		lens.set_shader_parameter("opacity",[0.035,0.28,0.63,1.0][d.glass_tint] if active else -1.0)
		obj.set_surface_override_material(i,lens)

const HEAD_HEIGHT=[0,0,3,0,0,0,3,3,1.5,-2,1.5,3,-2,-1,-2,-2]
const CHIN_Y=[0,0.5,-0.5,-3.1,0,-0.5,-2.7,-1,0.2,0,0.2,-4.5,0,0,-0.7,-3.3]
const CHIN_Z=[0,0,0,0,1.8,3,0,0,0,0,0,0.7,0,0.3,1.3,0]
const NO_LIP=[0,1,4,5,7,11,27,29]

static func face_tex(key,low=false):
	return texture(key,low,"face")

static func face_part(root,key,material):
	var obj=part(root,key,material,"face")
	if obj: obj.scale=Vector3.ONE*100
	return obj

static func decal_material(tex,tint):
	var m=StandardMaterial3D.new()
	m.albedo_color=tint
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.albedo_texture=tex
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func nose(root,d,skin,offset,low):
	var key="MiiNose%02d"%(d.island_nose-1)
	var line=face_part(root,key+"Line",decal_material(face_tex(key+"_NoseLine_Msk",low),Color("422520")))
	line.material_override.render_priority=2
	var solid
	if mesh(key,"face"):
		var mat=Palette.paint(skin,Palette.Finish.FACE,false,true)
		mat.set_shader_parameter("nose_detail",true)
		mat.set_shader_parameter("height_map",face_tex(key+"_Hgt",low))
		mat.set_shader_parameter("shade_map",face_tex(key+"_Mim",low))
		mat.set_shader_parameter("highlight_map",face_tex(key+"_Mim_2",low))
		solid=face_part(root,key,mat)
	for item in [solid,line]:
		if item:
			item.position=nose_anchor(d,offset)
			item.scale*=0.4+0.17*d.nose_size

static func complexion(mat,d,low):
	if d.island_face:
		mat.set_shader_parameter("new_head",true)
		mat.set_shader_parameter("face_map",face_tex("MiiHead%02d_Head_Nmh"%(d.island_face-1),low))
	for pair in [["wrinkle_up","WrinkleUpper"],["wrinkle_low","WrinkleLower"],["stubble3d","BeardShort"]]:
		if d[pair[0]]:
			mat.set_shader_parameter(pair[0],face_tex(pair[1]+"%02d"%(d[pair[0]]-1)))
	if d.blush3d:
		var upper=d.blush3d>7
		mat.set_shader_parameter("make_top",upper)
		mat.set_shader_parameter("makeup3d",face_tex(("MakeUpper%02d"%(d.blush3d-8)) if upper else ("MakeLower%02d"%(d.blush3d-1))))

# Previous versions offered the eight unpainted textures as separate
# shapes. Treat them as the same shape with the switch on, without
# rewriting saved avatars when they are opened or shared.
static func mouth_shape(id):
	return NO_LIP[id-56]+1 if id>55 else id

static func lipstick_hidden(d):
	return d.hide_lipstick==1 or d.island_mouth>55

static func mouths(id):
	return "Mouth%03d"%(id-1) if id<=55 else "Mouth%03d_NoLip"%NO_LIP[id-56]
