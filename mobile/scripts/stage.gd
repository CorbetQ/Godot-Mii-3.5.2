extends TextureRect
const Puppet=preload("res://scripts/puppet.gd")
const Portrait=preload("res://scripts/portrait.gd")
var vp=SubViewport.new()
var lighting=preload("res://scripts/scene_light.gd").new()
var actors=[]
var units=100.0
var mask_side=512
var quality=2
const Visuals=preload("res://scripts/console_visuals.gd")
var console=0

# Meshes occupy layers 1–18. Encode the per-camera quality in the two
# reserved bits so shared materials can serve multiple viewports at once.
const GEOMETRY_MASK=(1<<18)-1

func setup(w,h,ratio=2.0,profile=2):
	quality=clampi(profile,0,2)
	size=Vector2(w,h)
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter=MOUSE_FILTER_IGNORE
	if Visuals.current in [1,2,3,4,8]: ratio=1.0
	vp.size=Vector2i(size*ratio)
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.msaa_3d=Viewport.MSAA_2X if ratio>=1.5 else Viewport.MSAA_DISABLED
	add_child(vp)
	texture=vp.get_texture()
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=h/units
	cam.cull_mask=GEOMETRY_MASK | (quality<<18)
	cam.position.z=20
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	vp.add_child(cam)
	lighting.setup(vp,cam.environment,0 if Visuals.current in [1,2,3,4,8] else quality)
	console=Visuals.current
	if console:
		Visuals.attach(vp,false,minf(w,h))
		if console<=4 or console==8: texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		if console in [4,8]: mask_side=224
	return self

func put(d,x,y,pixels,angle=0.0,garment_only=false):
	var a=make_actor(d,x,y,pixels,angle,garment_only)
	actors.append(a)
	return a

# Temporary crowd models must not change the fixed actor and hit-test order.
func make_actor(d,x,y,pixels,angle=0.0,garment_only=false):
	var body_mesh=preload("res://scripts/body.gd")
	body_mesh.compact=console==4
	var a=Puppet.new().build(d,mask_side<=256)
	body_mesh.compact=false
	vp.add_child(a)
	a.scale=Vector3.ONE*pixels/(units*2.59)
	a.position=Vector3((x-size.x/2)/units,(size.y/2-y)/units,y/units)
	a.rotation.y=angle
	if not garment_only:
		var face=Portrait.new()
		a.head.add_child(face)
		face.scale=Vector3.ONE*0.021
		face.position.y=-0.59
		face.quality=quality
		face.build(d,mask_side)
		a.dress(d)
	if console==4: Visuals.LOW.actor(a)
	return a

func clear():
	for a in actors:
		vp.remove_child(a)
		a.queue_free()
	actors.clear()

# The orthographic preview looks down the Z axis. Fit the full assembly,
# including any hat, raised arms and soles, before reading back the texture.
func fit_full_body(actor,padding):
	_fit(actor,actor,size-Vector2.ONE*padding*2,0)

func fit_portrait(actor,side_controls=false):
	var area=size*Vector2(0.94,0.82)
	if side_controls: area.x=minf(area.x,maxf(size.x*0.61,size.x-110.0))
	_fit(actor,actor.head,area,size.y*0.046)

func _fit(actor,subject,area,offset_y):
	var bounds=Rect2()
	for part in subject.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.mesh: continue
		# The facial decal extends well outside the visible face.
		if subject!=actor and part.material_override is StandardMaterial3D and part.material_override.albedo_texture is ViewportTexture: continue
		var box=part.global_transform*part.get_aabb()
		var rect=Rect2(box.position.x,box.position.y,box.size.x,box.size.y)
		bounds=bounds.merge(rect) if bounds.has_area() else rect
	if not bounds.has_area(): return
	var fit=minf(area.x/bounds.size.x,area.y/bounds.size.y)/units
	var origin=Vector2(actor.position.x,actor.position.y)
	var offset=(origin-bounds.get_center())*fit
	actor.scale*=fit
	actor.position=Vector3(offset.x,offset.y+offset_y/units,actor.position.z)

# Leave an even margin around a floating head, or room for shoulders below it.
func fit_studio(actor,head_only):
	_fit(actor,actor.head,Vector2(364,364) if head_only else Vector2(310,276),0 if head_only else 41)
