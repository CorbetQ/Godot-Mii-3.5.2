extends Node3D
# The foreground keeps its rigs. Distant residents use pages of impostors
# rendered from their real portrait and outfit in an off-screen stage.
const CAPACITY=500
const SIDE=96
const COLS=8
const PAGE=COLS*4
const Stage=preload("res://scripts/stage.gd")
static var cache={}
var positions=[]
var batches=[]
var resident_tint=Color.WHITE
var atlas_quality=2
var images=[]
var textures=[]
var pending=[]
var avatars=[]
var arrival=0.0
var count=0
var near_count=0
var ready_count=0
var timer=0.0
var paused=false
var animated
var limits=Vector2(3.35,2.52)
var target_limits=limits
var step_size
var details={}
var detail_delay=0.0
const DETAIL_LIMIT=[6,9,12]

static func layout(total,aspect):
	var result=[]
	for row in 32:
		for col in range(-23,24):
			var x=col*1.94+([0.0,0.93][row%2] if row>1 else 0.0)
			var z=-1.19+row*2.85
			if row<2 and abs(x)<3.8: continue
			if row>2 and (row%6==5 or (abs(col)%7==4 and row%6<4)): continue
			x+=0.24*sin(row*1.94+col*1.34)
			z+=0.35*cos(row+col*1.67)
			var weight=maxf(absf(x)/clampf(aspect,0.65,1.55),z*0.57)+0.05*Vector2(x,z).length()
			result.append([weight,Vector3(x,0,z)])
	result.sort_custom(func(a,b): return a[0]<b[0])
	var slots=[]
	for i in total: slots.append(result[i][1])
	return slots

func setup(view,list,motion):
	atlas_quality=view.quality
	resident_tint=view.lighting.distant_tint
	avatars=list
	near_count=view.actors.size()
	animated=motion
	count=near_count
	ready_count=count
	arrival=count
	positions=layout(avatars.size()-near_count,view.size.aspect())
	for i in range(near_count,avatars.size()):
		var d=avatars[i]
		var key=hash([atlas_quality,d.height,d.weight,d.shirt,d.accessory,d.outfit,d.pose,d.mood,d.color,d.custom,d.get("meme_id",0),data_keys(d)])
		pending.append([key,d])
	step_size=maxf(3.5,avatars.size()/11.0)
	produce.call_deferred()

static func data_keys(d):
	var keys=[]
	for k in Stage.Puppet.Data.KEYS: keys.append(d[k])
	for k in Stage.Puppet.Data.EXTRAS: keys.append(d[k])
	return keys

func set_lighting(tint):
	resident_tint=tint
	for batch in batches:
		batch.material_override.set_shader_parameter("scene_tint",resident_tint)

func add_batch():
	var image=Image.create(SIDE*COLS,SIDE*4,false,Image.FORMAT_RGBA8)
	var texture=ImageTexture.create_from_image(image)
	images.append(image)
	textures.append(texture)
	var mesh=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.mesh=QuadMesh.new()
	mesh.instance_count=PAGE
	mesh.visible_instance_count=0
	mesh.custom_aabb=AABB(Vector3(-60,-2,-10),Vector3(120,12,120))
	var node=MultiMeshInstance3D.new()
	node.multimesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material=ShaderMaterial.new()
	material.shader=preload("res://scripts/residents.gdshader")
	material.set_shader_parameter("atlas",texture)
	material.set_shader_parameter("moving",animated)
	material.set_shader_parameter("scene_tint",resident_tint)
	node.material_override=material
	# One instanced contact pass per page, independent of the model complexity.
	var shadows=MultiMeshInstance3D.new()
	shadows.multimesh=mesh
	shadows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var matte=ShaderMaterial.new()
	matte.shader=preload("res://scripts/contact.gdshader")
	shadows.material_override=matte
	add_child(shadows)
	add_child(node)
	batches.append(node)

func produce():
	if not is_inside_tree() or not pending: return
	var tmp=Stage.new()
	add_child(tmp)
	tmp.setup(SIDE*4,SIDE*2,1.0,atlas_quality)
	tmp.mask_side=128
	tmp.visible=false
	tmp.vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var i=0
	while i<pending.size():
		while paused:
			await get_tree().process_frame
			if not is_inside_tree(): return
		# Render at most eight unique outfits in a single readback. The layout
		# keeps each pair of portrait masks inside its own padded tile.
		var end=mini(pending.size(),i+8)
		var unique={}
		tmp.clear()
		for j in range(i,end):
			var key=pending[j][0]
			if key in cache or key in unique: continue
			var col=unique.size()%4
			var row=unique.size()/4
			unique[key]=Vector2i(col,row)*SIDE
			var actor=tmp.put(pending[j][1],SIDE/2,SIDE,SIDE)
			tmp._fit(actor,actor,Vector2.ONE*(SIDE-6),0)
			actor.position.x+=(col-1.5)*SIDE/tmp.units
			actor.position.y+=(0.5-row)*SIDE/tmp.units
		var tiles
		if unique:
			await RenderingServer.frame_post_draw
			if not is_inside_tree(): return
			await RenderingServer.frame_post_draw
			if not is_inside_tree(): return
			tiles=tmp.texture.get_image()
			tiles.convert(Image.FORMAT_RGBA8)
		while i<end:
			var key=pending[i][0]
			if not cache.has(key):
				cache[key]=tiles.get_region(Rect2i(unique[key],Vector2i(SIDE,SIDE)))
			var batch=i/PAGE
			var id=i%PAGE
			if id==0: add_batch()
			var tile=Vector2i(id%COLS,id/COLS)
			images[batch].blit_rect(cache[key],Rect2i(0,0,SIDE,SIDE),tile*SIDE)
			var mesh=batches[batch].multimesh
			mesh.set_instance_transform(id,Transform3D(Basis.IDENTITY,positions[i]))
			set_sprite(i,true)
			i+=1
		while cache.size()>CAPACITY: cache.erase(cache.keys()[0])
		var page_index=(end-1)/PAGE
		textures[page_index].update(images[page_index])
		ready_count=i+near_count
		await get_tree().process_frame
		if not is_inside_tree(): return
	tmp.queue_free()

func advance(dt):
	if paused: return
	arrival=minf(ready_count,arrival+dt*step_size) if animated else ready_count
	while count<int(arrival):
		var id=count-near_count
		var pos=positions[id]
		target_limits.x=maxf(target_limits.x,absf(pos.x)+0.94)
		target_limits.y=maxf(target_limits.y,pos.z+0.64)
		batches[id/PAGE].multimesh.visible_instance_count=id%PAGE+1
		count+=1
	limits=limits.lerp(target_limits,1-exp(-dt*5.5) if animated else 1.0)
	if limits.distance_to(target_limits)<0.002: limits=target_limits
	if animated:
		timer+=dt
		for node in batches: node.material_override.set_shader_parameter("clock",timer)

func pick(pos,view,cam):
	var nearest=-1
	var distance=INF
	for i in count-near_count:
		if not cam.is_position_in_frustum(positions[i]+Vector3.UP): continue
		var projected=cam.unproject_position(positions[i]+Vector3.UP)*view.size/Vector2(view.vp.size)
		var d=pos.distance_to(projected)
		if d<distance and d<clampf(1.02*view.size.y/cam.position.distance_to(positions[i]),13,58):
			nearest=i+near_count
			distance=d
	return nearest

func select(i):
	paused=i>=0
	var at=positions[i-near_count] if i>=near_count else Vector3(0,0,-200)
	clear_path(at)
	detail_delay=0.0

func clear_path(at):
	for node in batches: node.material_override.set_shader_parameter("target",at)
	# Match the billboard corridor, including the duplicate of a close-up.
	for a in details.values():
		var offset=a.position-at
		a.visible=not (absf(offset.x)<1.02 and offset.z>=-0.1 and offset.z<5.2)

func set_sprite(local,enabled):
	var id=local%PAGE
	# Keep the transform for walking, picking and the shared contact shadow.
	batches[local/PAGE].multimesh.set_instance_custom_data(id,Color(
		float(id%COLS)/COLS,float(id/COLS)/4.0,float(local%37)/37.0,1.0 if enabled else 0.0))

func update_detail(dt,view,cam,tracked,quality):
	if paused or count<=near_count: return false
	detail_delay-=dt
	if animated and detail_delay>0 and (tracked<near_count or details.has(tracked)): return false
	# Project in logical screen pixels. A wider exit threshold avoids flicker
	# as a resident crosses the boundary or the camera follows a walker.
	var focal=view.size.y*0.5/tan(deg_to_rad(cam.fov)*0.5)
	var local=cam.global_transform.affine_inverse()
	var candidates=[]
	for i in range(near_count,count):
		var p=local*(positions[i-near_count]+Vector3.UP)
		if p.z>=-cam.near: continue
		var scale_px=focal/-p.z
		var pixels=2.1*scale_px
		var existing=details.has(i)
		if i!=tracked:
			if pixels<(56.0 if existing else 72.0): continue
			var edge=Vector2(absf(p.x),absf(p.y))*scale_px-view.size*0.5
			if edge.x>pixels*0.4 or edge.y>pixels*0.6: continue
		var score=pixels/(1.0+0.65*Vector2(p.x,p.y).length()/-p.z)
		candidates.append([INF if i==tracked else score*(1.18 if existing else 1.0),i])
	candidates.sort_custom(func(a,b): return a[0]>b[0])
	var wanted=[]
	for n in mini(candidates.size(),DETAIL_LIMIT[quality]): wanted.append(candidates[n][1])
	for i in details.keys():
		if i in wanted: continue
		details[i].visible=false
		details[i].queue_free()
		details.erase(i)
		set_sprite(i-near_count,true)
	# Limit new portrait textures per frame, even after a camera jump.
	var made=0
	for i in wanted:
		if details.has(i): continue
		if made>=2: return true
		var a=view.make_actor(avatars[i],210,350,207)
		a.position=positions[i-near_count]
		if animated: a.animate()
		details[i]=a
		set_sprite(i-near_count,false)
		made+=1
	detail_delay=0.12
	return made>0
