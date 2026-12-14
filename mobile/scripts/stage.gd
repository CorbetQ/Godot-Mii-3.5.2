extends TextureRect
const Puppet=preload("res://scripts/puppet.gd")
const Portrait=preload("res://scripts/portrait.gd")
var vp=SubViewport.new()
var actors=[]
var units=100.0

func setup(w,h,ratio=2.0):
	size=Vector2(w,h)
	expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter=MOUSE_FILTER_IGNORE
	vp.size=Vector2i(size*ratio)
	vp.transparent_bg=true
	vp.own_world_3d=true
	vp.msaa_3d=Viewport.MSAA_2X if ratio>=1.5 else Viewport.MSAA_DISABLED
	add_child(vp)
	texture=vp.get_texture()
	var cam=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=h/units
	cam.position.z=20
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("fff3f8")
	cam.environment.ambient_light_energy=0.82
	cam.environment.background_mode=Environment.BG_COLOR
	vp.add_child(cam)
	light(Vector3(-35,-31,0),0.85,Color("fff6e7"))
	light(Vector3(-15,135,0),1.6,Color("fff7ec"))
	return self

func light(rot,power,c):
	var lamp=DirectionalLight3D.new()
	lamp.rotation_degrees=rot
	lamp.light_energy=power
	lamp.light_color=c
	vp.add_child(lamp)

func put(d,x,y,pixels,angle=0.0,roam=false,portrait=false):
	var a=Puppet.new().build(d)
	vp.add_child(a)
	a.scale=Vector3.ONE*pixels/(units*2.59)
	a.position=Vector3((x-size.x/2)/units,(size.y/2-y)/units,y/units)
	a.rotation.y=angle
	a.roam=roam
	var use_pack=portrait and Portrait.has_face(d)
	if use_pack:
		a.animated=false
		for child in a.head.get_children(): child.free()
		a.eyes.clear()
		a.head.scale=Vector3.ONE*0.935
		var face=Portrait.new()
		a.head.add_child(face)
		face.scale=Vector3.ONE*0.021
		face.position.y=-0.59
		face.build(d)
	a.dress(d,use_pack)
	actors.append(a)
	return a

func clear():
	for a in actors:
		vp.remove_child(a)
		a.queue_free()
	actors.clear()
