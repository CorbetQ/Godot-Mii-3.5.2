extends RefCounted

# Plaza additions use the portrait's bind coordinates. A lock is an oval
# section swept along a cubic curve. Its tangent drives the same directional
# highlight as the existing hair. No changes to the underlying GLB files.
const Palette=preload("res://scripts/palette.gd")
const D=preload("res://scripts/avatar_data.gd")
static var meshes={}
static var sphere

static func tint(d,hair,tucked,front,base=false):
	var mat=Palette.paint(hair,Palette.Finish.HAIR,false,d.hair_tone!=0 or base,tucked)
	if base and d.fringe: mat.set_shader_parameter("shorten",true)
	if d.hair_tone:
		mat.set_shader_parameter("blend_style",int(d.hair_tone))
		mat.set_shader_parameter("accent",D.color(d,"tips",D.HAIR))
		mat.set_shader_parameter("fringe_piece",front)
	return mat

static func lock(st,a,b,c,d,rx,rz,tip=0.1):
	var base=st.get_meta("next",0)
	st.set_meta("next",base+13*12)
	for i in 13:
		var u=i/12.0
		var point=a.bezier_interpolate(b,c,d,u)
		var tangent=a.bezier_derivative(b,c,d,u).normalized()
		var lateral=tangent.cross(Vector3.BACK).normalized()
		var forward=lateral.cross(tangent).normalized()
		var radius=lerpf(0.08,1.0,smoothstep(0,0.31,u))*lerpf(1.0,tip,smoothstep(0.53,1.0,u))
		for j in 12:
			var theta=TAU*j/12.0
			var edge=lateral*rx*cos(theta)+forward*rz*sin(theta)
			var n=(lateral*cos(theta)/rx+forward*sin(theta)/rz).normalized()
			if i==0: n=-tangent
			elif i==12: n=tangent
			elif i>8: n=(n+tangent*(i-8)*0.17).normalized()
			st.set_normal(n)
			st.set_tangent(Plane(tangent,1))
			st.set_color(Color(1.0,0.86,1.0,lerpf(0.65,1.0,u)))
			st.add_vertex(point+radius*edge)
			if i:
				var v=base+12*i+j
				var w=base+12*i+(j+1)%12
				for k in [v-12,v,w,w,w-12,v-12]: st.add_index(k)

	# Seal both ends, including the cut edge of a straight fringe.
	for i in range(1,11):
		for idx in [base,base+i,base+i+1,base+144,base+145+i,base+144+i]:
			st.add_index(idx)

static func shape(front,id):
	var code=id+(10 if front else 0)
	if meshes.has(code): return meshes[code]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match code:
		11:
			for i in range(-2,3):
				var z=31-1.6*i*i
				lock(st,Vector3(i*5,60,8),Vector3(i*9,58,z),Vector3(i*11,50,z+2),Vector3(i*10-4,38+abs(i)*2,z),6.6,4)
		12:
			for s in [-1,1]:
				lock(st,Vector3(s*2,64,5),Vector3(s*7,61,32),Vector3(s*23,48,30),Vector3(s*27,28,12),9,5)
		13:
			lock(st,Vector3(14,64,4),Vector3(23,55,33),Vector3(-2,47,37),Vector3(-25,40,18),10,6)
			lock(st,Vector3(14,64,3),Vector3(21,62,20),Vector3(24,49,26),Vector3(27,32,12),7,4)
		14:
			for i in range(-3,4):
				var z=30-0.8*i*i
				lock(st,Vector3(i*5,59,12),Vector3(i*6,56,z),Vector3(i*7,49,z+2),Vector3(i*7,42-0.7*abs(i),z),4.6,4,0.67)
		15:
			for i in range(-2,3):
				var z=30-2.0*i*i
				lock(st,Vector3(i*5,64,7),Vector3(i*10+12,57,z+9),Vector3(i*11-10,40,z+5),Vector3(i*10+3,45-abs(i)*2,z),7.3,5.6)
		1:
			for i in range(-3,4):
				var z=-28+2.6*i*i
				lock(st,Vector3(i*5,53,-16),Vector3(i*10,44,z),Vector3(i*11,2,z),Vector3(i*12,-20+abs(i)*2,z-6),8.5,9.5,0.25)
		2:
			for s in [-1,1]:
				lock(st,Vector3(s*19,46,-7),Vector3(s*42,49,-15),Vector3(s*46,21,-14),Vector3(s*38,-5,-9),10,11,0.18)
		3:
			for s in [-1,1]:
				lock(st,Vector3(s*18,64,-4),Vector3(s*38,63,-7),Vector3(s*38,46,-12),Vector3(s*23,40,-15),13.1,14.7)
		4:
			for s in [-1,1]:
				for i in 5:
					var v=Vector3(s*(28+min(i,2)*2),35-i*9,-9+i*3)
					lock(st,v+Vector3(-s*5,8,0),v+Vector3(s*5,4,0),v+Vector3(s*4,-3,1),v+Vector3(-s*3,-9,2),6.5-i*0.62,6.6)
		5:
			lock(st,Vector3(0,49,-23),Vector3(31,60,-45),Vector3(46,27,-37),Vector3(31,1,-17),13,13,0.18)
	meshes[code]=st.commit()
	return meshes[code]

static func stud(root,p,size,mat,roll=0.0):
	if not sphere:
		sphere=SphereMesh.new()
		sphere.radial_segments=18
		sphere.rings=10
	var m=MeshInstance3D.new()
	root.add_child(m)
	m.mesh=sphere
	m.material_override=mat
	m.position=p
	m.scale=2.0*size
	m.rotation.z=roll

static func build(root,d,hair,skin,offset,tucked,wearing=false):
	for front in ([] if wearing else [true,false]):
		var id=d.fringe if front else d.back_hair
		if not id: continue
		var piece=MeshInstance3D.new()
		piece.name="Fringe" if front else "BackHair"
		piece.mesh=shape(front,id)
		piece.material_override=tint(d,hair,tucked,front)
		piece.position.y=offset
		if d.flip: piece.scale.x=-1
		root.add_child(piece)
	if not d.ears: return
	if d.ears<5:
		preload("res://scripts/island.gd").ears(root,d.ears,skin,offset)
		return
	var face=Palette.paint(skin,Palette.Finish.FACE)
	var recess=Palette.paint(skin.lerp(Color("9a4f3a"),0.26),Palette.Finish.FACE)
	for s in [-1,1]:
		var size=[0,5.1,7.2,9.3,12.5,6.8][int(d.ears)]
		var pointed=d.ears in [3,4]
		var at=Vector3((26.5+size*0.29)*s,21+offset+(4 if pointed else 0),1.6)
		var roll=0.64*s if pointed else 0.0
		stud(root,at,Vector3(size,4.7 if pointed else size*1.12,3.8),face,roll)
		stud(root,at+Vector3(0.75*s,0,3.05),Vector3(size*0.62,2.4 if pointed else 0.61*size,1.03),recess,roll)
		if d.ears==5:
			stud(root,at+Vector3(0,-5,3),Vector3.ONE*2.35,Palette.paint(Color("ffe7aa"),Palette.Finish.METAL))
