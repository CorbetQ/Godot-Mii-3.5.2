extends Skeleton3D
# Bone coordinates are in actor units. Keep the garment fitting scales
# outside the hierarchy so they never stretch the next bone in the chain.
var actor
var upper=[]
var lower=[]
var waist
var spine
var collar
var fit
var limb_fit=[]

func joint(label,parent,offset):
	var id=add_bone(label)
	if parent>=0: set_bone_parent(id,parent)
	set_bone_rest(id,Transform3D(Basis.IDENTITY,offset))
	reset_bone_pose(id)
	return id

func bind_puppet(a):
	actor=a
	waist=joint("Pelvis",-1,Vector3.ZERO)
	fit=Basis.from_scale(a.chest.scale)
	spine=joint("Spine",waist,a.chest.position)
	collar=joint("Neck",spine,fit*a.neck_socket())
	for i in 4:
		var side=i%2
		var suffix="_L" if side else "_R"
		var arm=i<2
		var root=a.arms[side] if arm else a.legs[side]
		var part=root if arm else root.get_child(0)
		var pin=a.joint_pin(i)
		var base=root.position
		if arm:
			base.y=0.361*fit.y.y
		else:
			base.x=pin.x*part.scale.x
		var start=joint(("Shoulder" if arm else "Hip")+suffix,spine if arm else waist,base)
		var offset=part.scale*pin
		if not arm: offset=Vector3.UP*(part.position.y+offset.y)
		var mid=joint(("Elbow" if arm else "Knee")+suffix,start,offset)
		var tip=a.palms[side].position if arm else Vector3(pin.x,0.09,0)
		joint(("Hand" if arm else "Ankle")+suffix,mid,part.scale*(tip-pin))
		limb_fit.append(Basis.from_scale(root.scale))
		upper.append(start)
		lower.append(mid)

func trunk(offset,rotation,nod):
	set_bone_pose_position(waist,offset)
	set_bone_pose_rotation(spine,Quaternion.from_euler(rotation))
	set_bone_pose_rotation(collar,Quaternion.from_euler(nod))
	actor.body.position=get_bone_pose_position(waist)
	var torso=get_bone_global_pose(spine)
	actor.chest.transform=Transform3D(torso.basis*fit,torso.origin)
	actor.sync_joints()
	return get_bone_global_pose(collar)

func limb(i,rotation,angle,depth=false):
	var axis=Vector3.RIGHT if depth else Vector3.BACK
	set_bone_pose_rotation(upper[i],Quaternion.from_euler(rotation))
	set_bone_pose_rotation(lower[i],Quaternion(axis,angle))
	var root=actor.arms[i] if i<2 else actor.legs[i-2]
	root.basis=Basis(get_bone_pose_rotation(upper[i]))*limb_fit[i]
	actor.flex(i,angle,depth)
