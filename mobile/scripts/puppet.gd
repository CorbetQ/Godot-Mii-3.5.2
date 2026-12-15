extends Node3D
const Data=preload("res://scripts/avatar_data.gd")
static var sphere
static var detail_mesh
var head=Node3D.new()
var arms=[]
var legs=[]
var chest=Node3D.new()
var body=Node3D.new()
var motion
var leg_length=1.0
var torso_length=1.0
var build_width=1.0
var palms=[]
var shoulders=Node3D.new()
var hips=Node3D.new()

# Keep the CharInfo range intact. Proportions only affect the 3D rig.
static func stature(height):
	return (height-64.0)/64.0

static func height_ratio(height):
	return 1.0+stature(height)*0.079

# Rotate the joints outside the non-uniform torso scale. Otherwise the
# hands squash and the arms change length as they swing across the body.
func sync_joints():
	shoulders.position=body.transform*(chest.transform*Vector3(0,0.361,0))
	shoulders.rotation=chest.rotation
	hips.position=body.position

func animate():
	if not motion:
		motion=preload("res://scripts/motion.gd").new()
		add_child(motion)
		motion.attach(self)
	return motion

const Palette=preload("res://scripts/palette.gd")
func ball(parent,p,s,c,roll=0.0,finish=Palette.Finish.COTTON):
	if not sphere:
		sphere=SphereMesh.new()
		sphere.radial_segments=18
		sphere.rings=9
		detail_mesh=SphereMesh.new()
		detail_mesh.radial_segments=10
		detail_mesh.rings=5
	var m=MeshInstance3D.new()
	m.mesh=detail_mesh if s.length_squared()<0.005 else sphere
	m.material_override=Palette.paint(c,finish)
	parent.add_child(m)
	m.position=p
	m.scale=s*2.0
	m.rotation.z=roll
	return m

func build(d):
	var skin=Data.color(d,"skin",Data.SKIN)
	var shirt=Data.Outfit.top(d)
	var h=stature(d.height)
	var w=(d.weight-64.0)/64.0
	leg_length=1.0+0.096*h
	torso_length=1.0+0.06*h
	build_width=1.0+w*(0.135 if w<0 else 0.224)+maxf(h,0.0)*0.059
	add_child(body)
	add_child(shoulders)
	add_child(hips)
	body.scale=Vector3(build_width*0.86,1.22,0.89*(1.0+0.09*w))
	preload("res://scripts/body.gd").make(self,body,d,skin,shirt)
	add_child(head)
	sync_joints()
	head.position.y=1.79+body.scale.y*(chest.position.y+0.49*torso_length-1.032)
	head.scale=Vector3.ONE*0.935
	if d.has("meme_id") and d.pose==0:
		preload("res://scripts/meme_cast.gd").pose(self,d.meme_id-1)
	return self

func dress(d):
	if d.outfit.hat:
		var tint=Color(d.outfit.outer)
		var brim=preload("res://scripts/body.gd")
		var hat=Node3D.new()
		head.add_child(hat)
		hat.position.y=-0.03
		hat.scale=Vector3(1.04,1.1,1.13)
		brim.form(hat,[[0.31,0.718,0.762,0],[0.39,0.72,0.76,0],[0.76,0.548,0.579,0],[0.86,0.419,0.49,0],[0.897,0.003,0.003,0]],tint)
		var r=[0,0.915,0.765,0.703][d.outfit.hat]
		ball(hat,Vector3(0,0.337,0),Vector3(r,0.061,r*1.04),tint)
		brim.band(hat,0.412,0.091,0.697,0.74,Color(d.outfit.trim))
		if d.outfit.hat==2: ball(hat,Vector3(-0.334,0.844,0),Vector3(0.54,0.151,0.47),tint)
		if d.outfit.hat==3:
			for side in [-1,1]: ball(hat,Vector3(0.458*side,0.732,0),Vector3.ONE*0.205,tint)
		return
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
			1: ball(mount,Vector3(i*0.66,-0.18,0.138),Vector3.ONE*0.051,Color("ffcc3b"),0,Palette.Finish.METAL)
			2: ball(mount,Vector3(i*0.7,0,0),Vector3(0.1,0.221,0.202),tint)
			3: ball(mount,Vector3(i*0.092+0.42,0.54,0.435),Vector3(0.107,0.129,0.046),tint,-i*0.3)
	if d.accessory>=4:
		preload("res://scripts/body.gd").hat(self,mount,tint,d.accessory==4)

# Build the joint bindings once, on the first non-straight key. The crowd
# never allocates a unique material for an unarticulated limb.
var bindings={}
func flex(index,angle):
	if angle==0.0 and not bindings.has(index): return
	if not bindings.has(index):
		var limb=arms[index] if index<2 else legs[index-2].get_child(0)
		var pin=Vector3(0,-0.224,0) if index<2 else Vector3(0.116*(index%2*2-1),0.23,0)
		var joint={"parts":[],"skins":[],"pin":pin,"space":Basis.from_scale(limb.scale)}
		for piece in limb.get_children():
			var center=piece.position.y
			if piece is MeshInstance3D:
				var bounds=piece.transform*piece.get_aabb()
				center=bounds.get_center().y
				if bounds.position.y<pin.y and bounds.end.y>pin.y and piece.material_override is ShaderMaterial:
					var mat=piece.material_override.duplicate()
					piece.material_override=mat
					var k=piece.transform.affine_inverse()*pin
					var s=piece.scale*limb.scale
					mat.set_shader_parameter("hinge",Vector3(k.x,k.y,s.x/s.y))
					joint.skins.append(mat)
					continue
			if center<pin.y: joint.parts.append([piece,piece.transform])
		bindings[index]=joint
	var b=bindings[index]
	var turn=b.space.inverse()*Basis(Vector3.BACK,angle)*b.space
	var motion=Transform3D(turn,b.pin-turn*b.pin)
	for pair in b.parts: pair[0].transform=motion*pair[1]
	for mat in b.skins: mat.set_shader_parameter("flexion",angle)
