extends Node3D
const Data=preload("res://scripts/avatar_data.gd")
static var sphere
static var materials={}
var head=Node3D.new()
var arms=[]
var legs=[]
var chest=Node3D.new()
var body=Node3D.new()
var motion

func animate():
	if not motion:
		motion=preload("res://scripts/motion.gd").new()
		add_child(motion)
		motion.attach(self)
	return motion

func ball(parent,p,s,c,roll=0.0):
	if not sphere:
		sphere=SphereMesh.new()
		sphere.radial_segments=24
		sphere.rings=12
	var m=MeshInstance3D.new()
	m.mesh=sphere
	if not materials.has(c):
		materials[c]=preload("res://scripts/palette.gd").paint(c)
	m.material_override=materials[c]
	parent.add_child(m)
	m.position=p
	m.scale=s*2.0
	m.rotation.z=roll
	return m

func build(d):
	var skin=Data.color(d,"skin",Data.SKIN)
	var shirt=Data.Outfit.top(d)
	var h=0.88+d.height/530.0
	var w=0.76+d.weight/260.0
	add_child(body)
	body.scale=Vector3(w*0.86,h*1.22,0.89)
	preload("res://scripts/body.gd").make(self,body,d,skin,shirt)
	add_child(head)
	head.position.y=1.79+(h-1)*1.22
	head.scale=Vector3.ONE*0.935
	return self

func dress(d):
	if not d.accessory: return
	var tint=Data.Outfit.top(d)
	var mount=Node3D.new()
	head.add_child(mount)
	mount.scale=Vector3(0.82,0.93,0.95)
	if d.accessory>=4:
		mount.position.y=-0.047
		mount.scale=Vector3(1.01,1.08,1.15)
	for i in [-1,1]:
		match int(d.accessory):
			1: ball(mount,Vector3(i*0.66,-0.18,0.138),Vector3.ONE*0.051,Color("ffcc3b"))
			2: ball(mount,Vector3(i*0.7,0,0),Vector3(0.1,0.221,0.202),tint)
			3: ball(mount,Vector3(i*0.092+0.42,0.54,0.435),Vector3(0.107,0.129,0.046),tint,-i*0.3)
	if d.accessory>=4:
		preload("res://scripts/body.gd").hat(self,mount,tint,d.accessory==4)
