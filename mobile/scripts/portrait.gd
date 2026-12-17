extends Node3D
var quality=2
# Raw portraits are read directly from the installed application.
# Desktop development can use the same files from the original project.
const Catalog=preload("res://scripts/catalog.gd")
const D=preload("res://scripts/avatar_data.gd")
const BUNDLE="res://portraits/"
static var meshes={}
static var textures={}
var mount_profile={}
var hide_lipstick=false
var eye_paint=Color("593024")
var mask
var lids=[]
var brows=[]
var lips
var lashes=[[],[]]
var last_expression=[]
const Island=preload("res://scripts/island.gd")
const IslandHair=preload("res://scripts/island_hair.gd")
const Parts=preload("res://scripts/hair_parts.gd")
const Palette=preload("res://scripts/palette.gd")

static func read(file):
	if not Catalog.HASHES.has(file): return PackedByteArray()
	var path=BUNDLE+file
	if OS.has_feature("editor") and not FileAccess.file_exists(BUNDLE+"Faceline_0.glb"):
		var root=ProjectSettings.globalize_path("res://").path_join("../mods/Timimimi.Mii/Assets/Mii/")
		path=root+"AFLResHigh_2_3_"+("shape/" if file.ends_with("glb") else "texture/")+file
	if not FileAccess.file_exists(path): return PackedByteArray()
	var raw=FileAccess.get_file_as_bytes(path)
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
	return mesh_for("Faceline_%d"%d.face)!=null and mesh_for("Mask_%d"%d.face)!=null and texture_for("Eye_%d"%d.eye)!=null and texture_for("Mouth_%d"%d.mouth)!=null

static func texture_for(file):
	if file in textures: return textures[file]
	var raw=read(file+".png")
	if raw.is_empty(): return null
	var im=Image.new()
	if im.load_png_from_buffer(raw)!=OK: return null
	textures[file]=ImageTexture.create_from_image(im)
	if file.begins_with("Eye_"): textures[file].set_meta("eye_rect",Rect2(im.get_used_rect()))
	return textures[file]

func part(file,color,tex=null,tucked=false):
	var geo=mesh_for(file)
	if not geo: return null
	var obj=MeshInstance3D.new()
	obj.mesh=geo
	var m
	if not tex:
		var finish=Palette.Finish.FACE
		if file.begins_with("Hair"): finish=Palette.Finish.HAIR
		elif file.begins_with("Beard"): finish=Palette.Finish.BEARD
		elif file.begins_with("Cap"): finish=Palette.Finish.CAP
		m=Palette.paint(color,finish,false,finish==Palette.Finish.CAP,tucked)
	else:
		m=StandardMaterial3D.new()
		m.albedo_color=color
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.albedo_texture=tex
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	obj.material_override=m
	add_child(obj)
	return obj

# Centres of round blue-channel iris masks, in the original 152 × 128 sprites.
# Skip closed eyes and decorative designs that already carry highlights.
const IRIS_CENTRES={
	"Eye_2":Vector2(93,70),"Eye_18":Vector2(120,64),
	"Eye_25":Vector2(103,67),"Eye_32":Vector2(97,69),
}

# Eight closed-mouth styles have no separate ink under the lip colour.
# Use their authored outlines for both old and new portraits and for poses.
func mouth_texture(id,custom_file=""):
	if hide_lipstick:
		if custom_file and custom_file.ends_with("_NoLip"): return Island.face_tex(custom_file)
		var index=int(custom_file.substr(5,3)) if custom_file else id
		if index in Island.NO_LIP:
			return Island.face_tex("Mouth%03d_NoLip"%index)
	return Island.face_tex(custom_file) if custom_file else texture_for("Mouth_%d"%id)

func decal(file,x,y,sx,sy,color,flip=false,angle=0.0,mode=0,upper=Color.BLACK,custom_file="",sparkle=0):
	var tex
	if mode==2: tex=mouth_texture(int(file.get_slice("_",1)),custom_file)
	else: tex=Island.face_tex(custom_file) if custom_file else texture_for(file)
	if not tex: return
	var sprite=Sprite2D.new()
	sprite.texture=tex
	sprite.flip_h=flip
	sprite.position=Vector2(x,y)
	sprite.scale=Vector2(sx,sy)
	sprite.rotation=angle
	if file.begins_with("Eyebrow_"): mode=3
	elif file.begins_with("Mustache_"): mode=4
	if mode==0: sprite.modulate=color
	else:
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/channels.gdshader")
		mat.set_shader_parameter("quality",quality)
		if mode>=3:
			mat.set_shader_parameter("strands",Palette.STRANDS)
			mat.set_shader_parameter("flecks",Palette.FLECKS)
		if file in IRIS_CENTRES:
			var glint=IRIS_CENTRES[file]+Vector2(8 if flip else -8,-9)
			mat.set_shader_parameter("glint",glint/Vector2(tex.get_size()))
		if mode in [3,4] and custom_file: mat.set_shader_parameter("greyscale",true)
		if mode==1:
			mat.set_shader_parameter("painted_eye",custom_file!="" or file=="Eye_20")
			mat.set_shader_parameter("eye_paint",eye_paint)
		if mode==1 and sparkle:
			mat.set_shader_parameter("reflection",Island.face_tex("Highlight%02d"%(sparkle-1)))
			mat.set_shader_parameter("shine",true)
		mat.set_shader_parameter("tint",color)
		if mode==2: mat.set_shader_parameter("hide_lipstick",hide_lipstick)
		mat.set_shader_parameter("upper",upper)
		mat.set_shader_parameter("mode",mode)
		sprite.material=mat
	mask.add_child(sprite)
	if mode==1: lids.append([sprite,tex,sprite.scale.y,mat_glint(sprite),sprite.position,sprite.rotation,sprite.scale.x,custom_file!="" or file=="Eye_20"])
	elif mode==2: lips=[sprite,tex,sprite.scale,sprite.position.y]
	elif file.begins_with("Eyebrow_"): brows.append([sprite,sprite.position.y,sprite.rotation,tex,custom_file!=""])
	return sprite

func eye_detail(parent,i,key,id,color):
	# The pupil-only styles have a lot of empty space towards the temple.
	# Measure the visible ink before upload, then inherit the eye transform.
	var rect=parent.texture.get_meta("eye_rect")
	var centre=rect.get_center()-parent.texture.get_size()*0.5
	centre.x*=-i
	var upper=key.ends_with("Upper")
	var lash=key.begins_with("Eyelash")
	var size=clampf(rect.size.x/115.0,0.55,1.05)
	var distance=rect.size.y*0.5+size*(24 if lash else 12)
	var sprite=Sprite2D.new()
	sprite.texture=Island.face_tex(key+"%02d"%id)
	sprite.position=centre+Vector2(0,-distance if upper else distance)
	sprite.flip_h=i>0
	sprite.flip_v=lash and not upper
	sprite.scale=Vector2.ONE*size
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/island_feature.gdshader")
	mat.set_shader_parameter("tint",color)
	sprite.material=mat
	parent.add_child(sprite)
	lashes[(i+1)/2].append(sprite)

func mat_glint(sprite):
	return sprite.material.get_shader_parameter("glint")

# Update the mask only on changed frames. Neutral restores the exact custom art.
func expression(left,right,lift,slant,mouth,opening,closed=79,custom=null):
	var state=[left,right,lift,slant,mouth,opening,closed]
	if custom: state.append_array(custom.slice(10,13)+custom.slice(23,31))
	if last_expression==state or lids.size()!=2 or brows.size()!=2 or not lips: return
	last_expression=state
	for i in 2:
		var lid=lids[i]
		var side=1 if i else -1
		var amount=right if i else left
		var shut=amount>=0.76
		var eye=custom[10+i] if custom else -1
		for detail in lashes[i]: detail.visible=amount<0.45 and eye<0
		var glint=lid[3]
		if shut or eye>=0:
			var file="Eye_%d"%(closed if shut else eye)
			lid[0].texture=texture_for(file)
			glint=Vector2(-1,-1)
			if not shut and file in IRIS_CENTRES:
				glint=(IRIS_CENTRES[file]+Vector2(side*8,-9))/Vector2(lid[0].texture.get_size())
		else: lid[0].texture=lid[1]
		lid[0].scale=Vector2(lid[6],lid[2]*(0.78 if shut else 1.0-amount))*(custom[27]*0.01 if custom else 1.0)
		lid[0].rotation=lid[5]-(side*deg_to_rad(custom[28]) if custom else 0.0)
		lid[0].position=lid[4]+(Vector2(side*custom[30],-custom[29]) if custom else Vector2.ZERO)
		lid[0].material.set_shader_parameter("glint",glint)
		lid[0].material.set_shader_parameter("painted_eye",not shut and (eye==20 if eye>=0 else lid[7]))
		var brow=brows[i]
		brow[0].texture=texture_for("Eyebrow_%d"%custom[12]) if custom and custom[12]>=0 else brow[3]
		if brow[4]: brow[0].material.set_shader_parameter("greyscale",not custom or custom[12]<0)
		brow[0].position.y=brow[1]-lift+(side*custom[23] if custom else 0)
		brow[0].rotation=brow[2]-slant*side
	lips[0].texture=lips[1] if mouth<0 else mouth_texture(mouth)
	lips[0].scale=lips[2]*Vector2(custom[24]*0.01 if custom else 1.0,opening)
	lips[0].position.y=lips[3]-(custom[25] if custom else 0)
	lips[0].rotation=deg_to_rad(custom[26]) if custom else 0.0
	mask.render_target_update_mode=SubViewport.UPDATE_ONCE

const C=preload("res://scripts/calibration.gd")
const HEAD_OFFSET=[0,0,3,0,0,0,3,3,1.5,-2,1.5,3]

# The glasses mesh has two UV intervals. The file stores just one lens.
static func lenses(id):
	var key="pair_%d"%id
	if not textures.has(key):
		var half=texture_for("Glass_%d"%id)
		if not half: return null
		var left=half.get_image()
		var right=left.duplicate()
		right.flip_x()
		var pair=Image.create(left.get_width()*2,left.get_height(),false,left.get_format())
		var rect=Rect2i(Vector2i.ZERO,left.get_size())
		pair.blit_rect(left,rect,Vector2i.ZERO)
		pair.blit_rect(right,rect,Vector2i(left.get_width(),0))
		textures[key]=ImageTexture.create_from_image(pair)
	return textures[key]

func build(d,side=512):
	hide_lipstick=Island.lipstick_hidden(d)
	eye_paint=D.eye_paint(d)
	var skin=D.color(d,"skin",D.SKIN)
	var hair=D.color(d,"hair_color",D.HAIR)
	var beard=D.color(d,"beard_color",D.HAIR)
	var offset=Island.HEAD_HEIGHT[d.island_face-1] if d.island_face else HEAD_OFFSET[int(d.face)]
	var head_key="MiiHead%02d"%(d.island_face-1)
	var face=Island.face_part(self,head_key,null) if d.island_face else part("Faceline_%d"%d.face,skin)
	if face and (d.island_face or d.wrinkle_up or d.wrinkle_low or d.stubble3d or d.blush3d or d.lines or d.makeup or d.beard>=4):
		var complexion=ShaderMaterial.new()
		complexion.shader=preload("res://scripts/complexion.gdshader")
		complexion.set_shader_parameter("skin",skin)
		complexion.set_shader_parameter("classic_shadow",d.makeup in [3,6,7,8])
		complexion.set_shader_parameter("original_paint",D.original_paint(d))
		complexion.set_shader_parameter("eye_paint",eye_paint)
		complexion.set_shader_parameter("pores",Palette.PORES)
		complexion.set_shader_parameter("strands",Palette.STRANDS)
		complexion.set_shader_parameter("flecks",Palette.FLECKS)
		complexion.set_shader_parameter("has_beard",d.beard>=4)
		complexion.set_shader_parameter("softness",1.0)
		complexion.set_shader_parameter("beard",beard)
		complexion.set_shader_parameter("blush",texture_for("FaceMake_%d"%d.makeup))
		complexion.set_shader_parameter("marks",texture_for("Faceline_%d"%d.lines))
		complexion.set_shader_parameter("stubble",texture_for("Beard_%d"%max(0,d.beard-3)))
		Island.complexion(complexion,d,side<=256)
		face.material_override=complexion
	var tucked=IslandHair.covered(d)
	var wearing=IslandHair.build(self,d,offset,side<=256,tucked)
	# Plaza facelines are open at the crown. The island meshes assume
	# a fully closed head even for thin crests and shaved sides.
	if wearing and not d.island_face:
		var scalp=part("Forehead1_30",skin)
		if scalp:
			scalp.position.y=offset+0.4
			scalp.scale=Vector3(0.979,0.989,0.966)
	for key in ([] if wearing else ["Hair1","Forehead1","Cap1"]):
		var layer=part(key+"_%d"%d.hair,skin if key=="Forehead1" else (D.Outfit.top(d) if key=="Cap1" else hair),null,tucked)
		if not layer: continue
		layer.position.y=offset
		if d.flip: layer.scale.x=-1
		if key=="Hair1" and (d.hair_tone or d.fringe): layer.material_override=Parts.tint(d,hair,tucked,false,true)
		if key=="Cap1": layer.material_override.set_shader_parameter("fabric",texture_for("Cap_%d"%d.hair))
	Parts.build(self,d,hair,skin,offset,tucked,wearing)
	if d.outfit.hat or d.accessory:
		mount_profile=preload("res://scripts/head_fit.gd").measure(self,d,offset)
	mask=SubViewport.new()
	mask.size=Vector2i(side,side)
	mask.size_2d_override=Vector2i(512,512)
	mask.size_2d_override_stretch=true
	mask.transparent_bg=true
	mask.disable_3d=true
	mask.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(mask)
	var surface=Island.face_part(self,head_key+"Mask",Island.decal_material(mask.get_texture(),Color.WHITE)) if d.island_face else part("Mask_%d"%d.face,Color.WHITE,mask.get_texture())
	if surface:
		# Transparent viewports already multiply colour by coverage.
		surface.material_override.blend_mode=BaseMaterial3D.BLEND_MODE_PREMULT_ALPHA
		surface.material_override.render_priority=1
	draw_mask(d,beard)
	if d.island_beard: Island.chin(self,d.island_beard,beard,offset,side<=256,d.island_face)
	elif d.beard>0 and d.beard<4:
		var chin=part("Beard_%d"%d.beard,beard)
		if chin: chin.position.y=-offset
	if d.island_nose: Island.nose(self,d,skin,offset,side<=256)
	else:
		var ns=0.4+0.17*d.nose_size
		var nose=part("Nose_%d"%d.nose,skin)
		var outline=part("Noseline_%d"%d.nose,Color("422520"),texture_for("Noseline_%d"%d.nose))
		for obj in [nose,outline]:
			if obj:
				obj.position=Island.nose_anchor(d,offset)
				obj.scale=Vector3.ONE*ns
		if outline: outline.material_override.render_priority=2
	if d.glasses3d: Island.glasses(self,d,D.color(d,"frame",D.HAIR),offset,side<=256)
	elif d.glasses:
		var glass=part("Glass_0",D.color(d,"frame",D.HAIR),lenses(d.glasses))
		if glass:
			glass.position=Island.glass_anchor(d,offset)
			glass.scale=Vector3.ONE*(0.4+0.15*d.glass_size)
			var frame=ShaderMaterial.new()
			frame.shader=preload("res://scripts/spectacles.gdshader")
			frame.set_shader_parameter("pair",lenses(d.glasses))
			frame.set_shader_parameter("tint",D.color(d,"frame",D.HAIR))
			glass.material_override=frame
			glass.material_override.render_priority=3

# Eye and brow sprites rotate at the inner edge. The distance between the
# pivots stays independent of width and vertical stretch.
func draw_mask(d,beard):
	var ex=(1+d.eye_size*0.4)*5.34375/20.8
	var ey=ex*(0.64+d.eye_tall*0.12)
	var bx=(1+d.brow_size*0.4)*5.0625/20.8
	var by=bx*(0.64+d.brow_tall*0.12)*1.05556
	var eye_angle=deg_to_rad(11.25*(d.eye_rot-C.EYE_ZERO[int(d.eye)]))
	var brow_angle=deg_to_rad(11.25*(d.brow_rot-C.BROW_ZERO[int(d.brow)]))
	for i in [-1,1]:
		var id=d.eye
		if d.mood==1 or (d.mood==4 and i>0): id=60
		var eye=Vector2(256+i*(d.eye_gap*7.1169-1),147.61+8.60875*d.eye_y)
		eye+=Vector2(i*76*ex,0).rotated(-i*eye_angle)
		var eye_sprite=decal("Eye_%d"%id,eye.x,eye.y,ex,ey,D.color(d,"iris",D.EYES),i>0,-i*eye_angle,1,Color.BLACK,"Eye%03d"%(d.island_eye-1) if d.island_eye and id==d.eye else "",d.sparkle)
		if eye_sprite and id==d.eye:
			if d.lash:
				var upper=d.lash<6
				eye_detail(eye_sprite,i,"EyelashUpper" if upper else "EyelashLower",d.lash-1 if upper else 0,Color("291b18"))
			if d.lid:
				var upper=d.lid<=2
				eye_detail(eye_sprite,i,"EyelidUpper" if upper else "EyelidLower",(d.lid-1)%2,Color("6d3d3099"))
		var brow=Vector2(256+i*d.brow_gap*7.1169,132.4+8.60875*d.brow_y)
		brow+=Vector2(i*72*bx,0).rotated(-i*brow_angle)
		decal("Eyebrow_%d"%d.brow,brow.x,brow.y,bx,by,D.color(d,"brow_color",D.HAIR),i>0,-i*brow_angle,3,Color.BLACK,"Eyebrow%02d"%(d.island_brow-1) if d.island_brow else "")
		if d.island_stache:
			var s=(1+d.stache_size*0.4)*0.148
			decal("Mustache_1",256+i*128*s,254.11+8.60875*d.stache_y,s,s,beard,i>0,0,4,Color.BLACK,"Mustache%02d"%(d.island_stache-1))
		elif d.stache:
			var s=(1+d.stache_size*0.4)*4.5/16.0
			decal("Mustache_%d"%d.stache,256+i*64*s,254.11+8.60875*d.stache_y,s,s,beard,i>0)
	var mw=(1+d.mouth_size*0.4)*6.1875/24.0
	decal("Mouth_%d"%([d.mouth,22,2,23,d.mouth][int(d.mood)]),256,234.07+8.60875*d.mouth_y,mw,mw*(0.64+d.mouth_tall*0.12),D.color(d,"lip",D.LIPS),false,0,2,D.upper_lip(d),Island.mouths(d.island_mouth) if d.island_mouth and d.mood in [0,4] else "")
	if d.mole:
		var ms=(2+d.mole_size*0.4)/16.0
		decal("Mole_1",142.13+14.234*d.mole_x,143.68+8.60875*d.mole_y,ms,ms,Color.BLACK,false,0,4,Color.BLACK,"Mole01" if d.island_face else "")
