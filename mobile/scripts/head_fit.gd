extends RefCounted

# Everything here is measured in the animated head's space, before the
# model is turned or resized by the stage. Cache only measurements.
const Writer=preload("res://scripts/model_glb.gd")
const SLOPE=0.126
static var profiles={}

static func measure(face,d,offset):
	var stamp=[d.face,d.island_face,d.hair,d.flip,d.fringe,d.back_hair,d.ears,d.hair_part,d.hair_pin]
	var parts=[]
	for obj in face.get_children():
		# This is called after building the scalp and before the facial decal.
		if obj is MeshInstance3D and not obj.name.begins_with("MiiHairParts"):
			parts.append(obj)
			stamp.append(obj.mesh.get_instance_id())
			stamp.append(obj.transform)
	stamp.append(d.outfit.hat if d.outfit.hat else -d.accessory)
	var key=hash(stamp)
	if profiles.has(key): return profiles[key]
	var h=offset*0.021
	var data={"offset":h,"band":0.207+h,"width":0.549,"front":0.50,"back":0.69,
		"ears":d.ears,"temple":0.55,"top":0.76+h,"clip":Vector3(0.412,0.421+h,0.35)}
	var pins=[Vector3(0.412,0.421+h,0.0),Vector3(-0.412,0.421+h,0.0)]
	var vertices=PackedVector3Array()
	for obj in parts:
		var tf=face.transform*obj.transform
		for j in obj.mesh.get_surface_count():
			var a=obj.mesh.surface_get_arrays(j)
			var v=a[Mesh.ARRAY_VERTEX]
			var normals=a[Mesh.ARRAY_NORMAL]
			# Account for the same shortened fringe and tucked hair as the GPU.
			Writer.deform(obj.get_active_material(j),v,normals)
			v=tf*v
			vertices.append_array(v)
			if d.accessory==3 and not d.outfit.hat:
				for k in pins.size():
					pins[k].z=maxf(pins[k].z,front_at(v,a[Mesh.ARRAY_INDEX],pins[k]))
	if pins[0].z>0 or pins[1].z>0:
		# Prefer a lock over exposed skin on asymmetric fringes.
		data.clip=pins[1] if pins[1].z>pins[0].z+0.065 else pins[0]
	for p in vertices:
		var x=absf(p.x)
		if x<0.24 and absf(p.z+0.07)<0.35: data.top=maxf(data.top,p.y)
		if absf(p.y-h)<0.135 and absf(p.z)<0.23: data.temple=maxf(data.temple,x)
		# Intersect a tilted strip around the forehead. Exclude long
		# side locks and ponytails from the sizing of the skull.
		if absf(p.y-data.band-SLOPE*p.z)>0.105: continue
		if absf(p.z+0.085)<0.29: data.width=maxf(data.width,x)
		if x<0.29:
			data.front=maxf(data.front,p.z)
			data.back=maxf(data.back,-p.z)
	data.width=minf(data.width,0.672)
	data.front=minf(data.front,0.651)
	data.back=minf(data.back,0.806)
	data.temple=minf(data.temple,0.704)
	data.top=minf(data.top,0.998+h)
	var radius=Vector3(0.48,0.56,0.52)
	var level=data.top-0.186
	for p in vertices:
		if absf(p.y-level)<0.08:
			if absf(p.z+0.06)<0.25: radius.x=maxf(radius.x,absf(p.x))
			if absf(p.x)<0.22:
				radius.y=maxf(radius.y,p.z)
				radius.z=maxf(radius.z,-p.z)
	data.crown=radius
	if profiles.size()>=256: profiles.erase(profiles.keys().front())
	profiles[key]=data
	return data

# Ray through the hair slide's pin. Pick the visible triangle, including
# on mirrored and asymmetric cuts; the pin itself enters the mesh.
static func front_at(v,indices,p):
	var best=0.0
	for i in range(0,indices.size() if indices!=null else v.size(),3):
		var a=v[indices[i] if indices!=null else i]
		var b=v[indices[i+1] if indices!=null else i+1]
		var c=v[indices[i+2] if indices!=null else i+2]
		if p.x<min(a.x,b.x,c.x) or p.x>max(a.x,b.x,c.x): continue
		var point=Geometry3D.ray_intersects_triangle(p+Vector3.BACK*2,Vector3.FORWARD,a,b,c)
		if point!=null: best=maxf(best,point.z)
	return best

# Local contact height, opening radius, crown height, front/back slope.
const CAPS={
	1:[0.37,0.709,0.814,0.105],2:[0.345,0.697,0.904,0.126],
	3:[0.321,0.736,0.914,0.15],4:[0.321,0.736,0.914,0.15],
	5:[0.322,0.731,0.914,0.14],6:[0.391,0.720,0.853,0.127],
	11:[0.367,0.723,1.076,0.098],15:[0.30,0.734,0.914,0.145],16:[0.314,0.742,0.914,0.143]}

static func bind(root,id,m,face):
	var pivot=Vector3.ZERO
	var target=Vector3.ZERO
	var scale=Vector3.ONE
	var tilt=0.0
	if CAPS.has(id):
		var row=CAPS[id]
		var w=m.width+0.03
		var depth=(m.back+m.front)*0.5+0.034
		var level=m.band
		if id==6: level+=0.073
		if id==15: level+=0.048
		if id in [1,11]: level+=0.036
		var peak=m.top+(0.18 if id==11 else 0.042)
		if id==2: peak+=0.009
		scale=Vector3(w/row[1],(peak-level)/(row[2]-row[0]),depth/(row[1]+0.026))
		tilt=-row[3]
		target=Vector3(0,level,(m.front-m.back)*0.5)
		pivot.y=row[0]
		# Each mesh has its own local bind space. Never write into a
		# shared skin or hair shader belonging to another Mii.
		var layers=[]
		for part in face.get_children():
			if part is SubViewport: break
			if not part is MeshInstance3D or part.name.begins_with("MiiHairParts"): continue
			var mat=part.material_override
			if not mat is ShaderMaterial or mat.shader not in [Writer.Materials.CEL,Writer.Materials.HAIR,Writer.Materials.SKIN]: continue
			mat=mat.duplicate()
			mat.set_shader_parameter("fitted_hat",true)
			# Leave room between the scalp and the outer locks at the seam.
			mat.set_shader_parameter("lining_radius",0.938 if mat.shader==Writer.Materials.HAIR else 0.868)
			part.material_override=mat
			layers.append([mat,face.transform*part.transform])
		root.set_meta("lining",layers)
		root.set_meta("volume",Transform3D(Basis.from_scale(Vector3(row[1],row[2]-row[0],row[1]+0.026)),pivot))
	elif id==12:
		pivot=Vector3(0,-0.151,0.154)
		target=Vector3(0,-0.17+m.offset,0.038)
		scale=Vector3(0.906,0.91,1.0)
		if m.ears:
			# The fifth style has an existing stud. Hang the drop from it.
			if m.ears==5:
				target=Vector3(0,-0.254+m.offset,0.106)
				scale.x=1.054
			else:
				target=Vector3(0,-0.172+m.offset,0.121)
				scale.x=1.022
	elif id==14:
		pivot=Vector3(0.379,0.491,0.566)
		target=m.clip+Vector3.BACK*0.023
		scale=Vector3.ONE*0.89
		if m.clip.x<0: scale.x=-scale.x
	elif id==8:
		pivot.y=0.551
		target=Vector3(0,m.top-0.197,-0.072)
		var r=clampf(m.crown.x*0.97,0.396,0.495)
		scale=Vector3(r/0.55,0.839,(r+0.046)/0.55)
		tilt=-0.091
	elif id==9:
		pivot.y=0.52
		target=Vector3(0,0.384+m.offset,(m.front-m.back)*0.5)
		scale=Vector3((m.width-0.038)/0.637,0.847,((m.front+m.back)*0.5-0.021)/0.637)
		tilt=-0.121
	else:
		var headset=id==13
		var radius=m.temple+0.013 if headset else m.width+0.018
		pivot=Vector3(0,0.09,0)
		target=Vector3(0,-0.015+m.offset if headset else 0.094+m.offset,0.008 if headset else -0.043)
		scale=Vector3(radius/(0.654 if headset else 0.617),(m.top-target.y-0.026)/(0.744 if headset else 0.714),1.064 if headset else 0.98)
		tilt=-0.08 if headset else 0.086
	var angles=Basis(Vector3.RIGHT,tilt)
	if CAPS.has(id):
		# Rake just the band towards the nape, keeping the crown centred.
		angles=Basis.IDENTITY
		angles.z.y=-tilt
	root.set_meta("mount",[target,pivot,angles*Basis.from_scale(scale)])

static func apply(root,o):
	var mount=root.get_meta("mount",[Vector3.ZERO,Vector3.ZERO,Basis.IDENTITY])
	var basis=mount[2]*(1.0+(o.hat_size-20)*0.01)
	var shift=Vector3(0,(o.hat_lift-25)*0.01,(o.hat_depth-20)*0.01)
	root.transform=Transform3D(basis,mount[0]+shift-basis*mount[1])
	if root.has_meta("lining"):
		var to_band=(root.transform*root.get_meta("volume")).affine_inverse()
		for item in root.get_meta("lining"):
			var local=to_band*item[1]
			item[0].set_shader_parameter("to_lining",local)
			item[0].set_shader_parameter("from_lining",local.affine_inverse())
