extends Node3D
# Tabletop sets in the same world as the portraits. Height zero is the
# floor. The orthographic projection fixes the 420-unit editor coordinates.
const TILT=0.235
const UP=Vector3.UP
const DEPTH=Vector3.BACK
const VISTAS=preload("res://art/vistas.png")
var rng=RandomNumberGenerator.new()
var batches={}
var primitives={}
var stage
var lights
var landscape=false
var cast_shadows=[]

func build(view,id,illumination):
	stage=view
	lights=illumination
	rng.seed=739+id
	var cam=view.vp.get_child(0)
	cam.rotation.x=-TILT
	cam.position=Vector3(0,1.58,0)+cam.transform.basis.z*20
	cam.environment.ambient_light_color=Color(["e8f5ff","ffdfdb","dbddff"][lights])
	cam.environment.ambient_light_energy=0.44
	var key=view.vp.get_child(1)
	key.rotation_degrees=Vector3(-49,[-36,39,-18][lights],0)
	key.light_color=Color(["fff5de","ffce97","bcdfff"][lights])
	key.light_energy=0.46
	key.shadow_enabled=true
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance=36
	key.shadow_opacity=0.56
	key.shadow_bias=0.035
	key.shadow_normal_bias=1.2
	var rim=view.vp.get_child(2)
	rim.rotation_degrees=Vector3(-28,140,0)
	rim.light_energy=0.28
	# Camera-facing background plate behind the real floor, props and cast.
	# Inset the UVs so the adjacent painting never leaks into the export.
	var region=Rect2(627*(id%2),418*int(id/2),627,418).grow(-3)
	var dims=VISTAS.get_size()
	var sky=MeshInstance3D.new()
	sky.mesh=QuadMesh.new()
	sky.mesh.size=Vector2(5.1,3.4)
	sky.position=Vector3(0,1.58,0)-cam.transform.basis.z*13+cam.transform.basis.y*0.43
	sky.rotation=cam.rotation
	sky.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture=VISTAS
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR
	mat.uv1_scale=Vector3(region.size.x/dims.x,region.size.y/dims.y,1)
	mat.uv1_offset=Vector3(region.position.x/dims.x,region.position.y/dims.y,0)
	mat.albedo_color=Color(["ffffff","ffdec9","bccbff"][lights])
	sky.material_override=mat
	add_child(sky)
	match id:
		0: beach()
		1: garden()
		2: city()
		3: booth()
		4: orbit()
	if stage.actors.size()>4:
		# Raised back row for groups of five to eight.
		var top=(1.58*cos(TILT)-1.5*sin(TILT)-0.42)/cos(TILT)
		box(Vector3(0,top/2,-1.55),Vector3(4.55,top,0.89),["a05b3a","75664f","544474","a563a6","494880"][id])
		box(Vector3(0,top-0.032,-1.55),Vector3(4.58,0.064,0.94),["eba767","b49062","9a81bc","ffd1e1","94ceff"][id])
	flush()
	# Soft foot contact supplements the directional light at every zoom.
	for actor in stage.actors:
		var spot=MeshInstance3D.new()
		spot.mesh=PlaneMesh.new()
		spot.mesh.size=Vector2(1.15,0.96)
		var shadow=StandardMaterial3D.new()
		shadow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		shadow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		var fade=Gradient.new()
		fade.colors=PackedColorArray([Color("2317396b"),Color("23173900")])
		var decal=GradientTexture2D.new()
		decal.fill=GradientTexture2D.FILL_RADIAL
		decal.fill_from=Vector2(0.5,0.5)
		decal.fill_to=Vector2(1,0.5)
		decal.gradient=fade
		decal.width=128
		decal.height=128
		shadow.albedo_texture=decal
		spot.material_override=shadow
		spot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spot)
		cast_shadows.append(spot)
		actor.head.rotation.x=-TILT*0.68
		position_actor(cast_shadows.size()-1,actor.position.x*100+210,actor.position.z*100)

func position_actor(index,x,y):
	var a=stage.actors[index]
	# Keep distant subjects on the dry foreground for large groups.
	var depth=(y-210-158*cos(TILT))/(100*sin(TILT))
	var floor_z=max(-1.5,depth)
	a.position=Vector3((x-210)/100,(floor_z-depth)*tan(TILT),floor_z)
	cast_shadows[index].position=Vector3(a.position.x,0.014+(a.position.y if stage.actors.size()>4 and abs(y-252)<1 else 0.0),floor_z)
	cast_shadows[index].scale=a.scale/(1+abs(a.position.y))

func randf2(lo,hi):
	return rng.randf_range(lo,hi)

func emit_shape(kind,at,scale3,c,rot=Basis.IDENTITY):
	if not batches.has(kind): batches[kind]=[]
	batches[kind].append([Transform3D(rot.scaled_local(scale3),at),Color(c)])

func ball(p,r,c,angle=0.0):
	emit_shape("ball",p,r,c,Basis(DEPTH,angle))

func box(p,dims,c,angle=0.0):
	emit_shape("box",p,dims,c,Basis(UP,angle))

func rod(a,b,r,c,kind="tube"):
	var axis=b-a
	emit_shape(kind,(a+b)*0.5,Vector3(r,axis.length(),r),c,Basis(Quaternion(UP,axis.normalized())))

func disc(p,r,h,c):
	rod(p-UP*h/2,p+UP*h/2,r,c,"disc")

func ring(p,r,t,c,rot=Vector3.ZERO):
	var key="ring"+str(t/r)
	if not primitives.has(key):
		var torus=TorusMesh.new()
		torus.inner_radius=1.0-t/r
		torus.outer_radius=1.0+t/r
		torus.rings=clampi(ceili(r*28.0),16,64)
		torus.ring_segments=6 if landscape else 8
		primitives[key]=torus
	emit_shape(key,p,Vector3.ONE*r,c,Basis.from_euler(rot))

func flush():
	for kind in batches:
		var mesh=primitives.get(kind)
		if not mesh:
			if kind=="ball":
				mesh=SphereMesh.new()
				mesh.radius=1
				mesh.height=2
				mesh.radial_segments=18
				mesh.rings=10
			elif kind=="box": mesh=BoxMesh.new()
			else:
				mesh=CylinderMesh.new()
				mesh.height=1
				mesh.bottom_radius=1
				mesh.top_radius=0.02 if kind=="cone" else 1.0
				mesh.radial_segments=(32 if landscape else 48) if kind=="disc" else (9 if landscape else 14)
		var node=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=mesh
		mm.instance_count=batches[kind].size()
		for i in mm.instance_count:
			var row=batches[kind][i]
			mm.set_instance_transform(i,row[0])
			mm.set_instance_color(i,row[1])
		node.multimesh=mm
		if not landscape:
			var material=ShaderMaterial.new()
			material.shader=preload("res://scripts/scenery.gdshader")
			material.set_shader_parameter("finish",1 if kind=="ball" else (2 if kind=="box" else 0))
			node.material_override=material
		add_child(node)
	batches.clear()

func flower(p,s,c):
	for j in 5:
		var a=j*TAU/5.0
		ball(p+Vector3(sin(a),cos(a),-0.1)*s,Vector3(0.64,0.94,0.52)*s,c,-a)
	ball(p+DEPTH*s*0.29,Vector3.ONE*s*0.67,"ffc340")

func foliage(p,s):
	for j in 8:
		var a=TAU*j/8
		var v=Vector3(cos(a),randf2(0.28,1.15),sin(a))*s
		emit_shape("ball",p+v*0.51,Vector3(0.22,0.66,0.24)*s,["17996d","49c764","8edd58"][j%3],Basis(Quaternion(UP,v.normalized())))

func fan(points,c):
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for triangle in points:
		for v in triangle: st.add_vertex(v)
	st.generate_normals()
	var node=MeshInstance3D.new()
	node.mesh=st.commit()
	var material=StandardMaterial3D.new()
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.albedo_color=Color(c)
	node.material_override=material
	add_child(node)

func palm(base):
	var prev=base
	for i in 12:
		var t=(i+1)/12.0
		var q=base+Vector3(0.42*t*t,2.28*t,0)
		rod(prev,q,0.124-t*0.046,"b37342")
		rod(prev,prev.lerp(q,0.14),0.128-t*0.046,"915834")
		prev=q
	for j in 10:
		var a=TAU*j/10+0.24
		var side=Vector3(sin(a),0,-cos(a))
		var direction=Vector3(cos(a),0,sin(a))*(1.12 if j%2 else 0.89)
		var triangles=[]
		var pitch=0.68 if j%2 else 0.32
		var last=prev
		var width=0.0
		for k in 9:
			var t=(k+1)/9.0
			var point=prev+direction*t+UP*(sin(t*PI)*pitch*0.62-t*t*0.51+0.3*t*(j%2))
			var span=sin(PI*t)*0.177
			for i in [-1,1]:
				var l=last+(side*i-UP*0.5)*width
				var r=point+(side*i-UP*0.5)*span
				triangles.append([last,point,r])
				triangles.append([last,r,l])
			width=span
			last=point
		fan(triangles,["36b865","78d95b","119e69"][j%3])
	for i in 3: ball(prev+Vector3((i-1)*0.13,-0.138,0.108),Vector3.ONE*0.112,"975734")

func beach():
	box(Vector3(0,-0.12,0.17),Vector3(11,0.24,6.6),"e5be7f")
	var ocean=MeshInstance3D.new()
	ocean.mesh=PlaneMesh.new()
	ocean.mesh.size=Vector2(9,4.35)
	ocean.position=Vector3(0,0.023,-2.12)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/shoreline.gdshader")
	mat.set_shader_parameter("sunlight",Color(["ffffff","ffdfbc","abbfff"][lights]))
	ocean.material_override=mat
	ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	palm(Vector3(-2.01,0,-1.84))
	var pole=Vector3(1.83,0,-1.1)
	rod(pole,pole+UP*1.675,0.026,"cd8642")
	for j in 12:
		var a=j*TAU/12
		var b=(j+1)*TAU/12
		var edge=pole+UP*1.264
		var l=edge+Vector3(cos(a),0,sin(a))*0.77
		var r=edge+Vector3(cos(b),0,sin(b))*0.77
		var col="ff565e" if j%2 else "fff7d7"
		fan([[l,pole+UP*1.65,r],[l,r,r-UP*0.09],[l,r-UP*0.09,l-UP*0.09]],col)
		ball((l+r)*0.5-UP*0.09,Vector3(0.2,0.103,0.2),col)
	for i in [-1,1]:
		for j in 6:
			var p=Vector3(i*randf2(1.7,2.24),0.01,randf2(0.38,1.98))
			foliage(p,randf2(0.19,0.43))
			if j%2: flower(p+UP*0.22,0.066,"ff7564")
	for j in 72:
		var p=Vector3(randf2(-2.15,2.15),0.001,randf2(-1.75,2.36))
		ball(p,Vector3(randf2(0.01,0.051),0.004,0.023),"e3b976" if j%3 else "fff6da")

func blossom(p,s):
	rod(p,p+UP*1.49*s,0.12*s,"79514c")
	for j in 5:
		var dir=Vector3(cos(j*1.257),0,sin(j*1.257))
		rod(p+UP*0.68*s,p+(dir*0.51+UP*1.66)*s,0.069*s,"875650")
	for j in 16:
		var a=TAU*j/9
		var r=0.61 if j<9 else 0.32
		var q=p+Vector3(cos(a)*r,randf2(1.59,1.9)+(0.39 if j>8 else 0.0),sin(a)*r)*s
		ball(q,Vector3(0.52,0.44,0.48)*s,["fe88b1","ffa4be","ffcada","f77bab"][j%4])
		for k in 3:
			ball(q+Vector3(randf2(-0.3,0.3),randf2(-0.21,0.22),0.38)*s,Vector3.ONE*0.078*s,"ffe6ec")

func garden():
	box(Vector3(0,-0.1,-0.59),Vector3(12,0.2,7.4),"91d668")
	for i in [-1,1]:
		blossom(Vector3(i*2.15,0,-2.56),0.94 if i<0 else 0.82)
		for j in 11:
			var p=Vector3(i*randf2(1.43,2.1),0,-5.0+j*0.33)
			ball(p,Vector3(0.45,0.39,0.38),["5bb557","78d061","319663"][j%3])
		for j in 20:
			var p=Vector3(i*randf2(1.36,2.16),0,randf2(-1.32,2.18))
			var h=randf2(0.17,0.43)
			rod(p,p+UP*h,0.014,"26864b")
			flower(p+UP*h,0.055,["f8577a","ffe556","fff6e5","9880ef"][j%4])
			if j%3==0: foliage(p,0.24)
	for j in 4:
		box(Vector3(0,0.17+j*0.13,-3.9),Vector3(4.4,0.061,0.066),"f5d69c")
	for i in range(-4,5): box(Vector3(i*0.5,0.346,-3.87),Vector3(0.083,0.69,0.088),"fff3cb")
	for j in 7:
		var p=Vector3(sin(j*0.74)*0.39,-0.011,-3.43+0.69*j)
		ball(p,Vector3(1.16+j*0.073,0.019,0.63),"ffddaf")
	for i in 58:
		var p=Vector3(randf2(-2.2,2.2),0.018,randf2(-3,2.55))
		ball(p,Vector3(0.035,0.006,0.025),"ffc1d1" if i%2 else "fff4f5")

func city():
	box(Vector3(0,-0.119,-0.4),Vector3(10,0.218,6.1),"5c557f")
	for i in range(-4,5):
		for j in range(-4,5): box(Vector3(i*0.62,0,j*0.62),Vector3(0.606,0.009,0.606),"9f89aa" if (i+j)%2 else "b09cbb")
	for j in range(-8,9):
		rod(Vector3(j*0.29,0,-2.45),Vector3(j*0.29,0.66,-2.45),0.022,"33335d")
	for h in [0.09,0.56,0.681]: box(Vector3(0,h,-2.45),Vector3(5,0.048,0.055),"242449")
	for i in [-1,1]:
		var p=Vector3(i*1.827,0,-1.62)
		disc(p,0.128,0.23,"39345c")
		rod(p,p+UP*2.35,0.039,"3b325e")
		disc(p+UP*1.9,0.114,0.07,"ffa844")
		ball(p+UP*2.075,Vector3(0.159,0.227,0.159),"fff2ab")
		rod(p+UP*2.244,p+UP*2.413,0.25,"373458","cone")
		for j in 4:
			var q=Vector3(i*(1.79+0.13*j),0,0.34+j*0.21)
			disc(q,0.205,0.51,"534475")
			foliage(q+UP*0.246,0.28)
	for i in range(-9,9):
		var x=i*0.25
		var p=Vector3(x,2.78+0.122*x*x,-2.06)
		rod(p,Vector3(x+0.25,2.78+0.122*pow(x+0.25,2),-2.06),0.015,"493353")
		rod(p,p-UP*0.094,0.016,"493353")
		ball(p-UP*0.144,Vector3.ONE*0.061,"ffe296" if i%2 else "ff9690")

func booth():
	box(Vector3(0,-0.15,-1),Vector3(10,0.22,8),"966ebb")
	disc(Vector3(0,-0.071,0),3.12,0.14,"c28fbb")
	ring(Vector3(0,0.002,0),2.73,0.019,"fff8db")
	ring(Vector3(0,0.002,0),2.82,0.01,"fff8db")
	for i in 2:
		var col=["df6ea9","ffcd84"][i]
		var r=2.037-i*0.154
		var p=Vector3(0,0.865,-3.59+0.08*i)
		ring(p,r,0.092,col,Vector3(PI/2,0,0))
		for k in [-1,1]:
			rod(Vector3(k*r,-0.08,p.z),Vector3(k*r,0.89,p.z),0.092,col)
	for i in [-1,1]:
		for j in 9:
			var p=Vector3(randf2(1.43,2.29)*i,randf2(0.008,0.44),randf2(-2.91,-2.06))
			ball(p,Vector3.ONE*randf2(0.16,0.42),["ffe7b9","cf94ea","ffc1d9","91d8eb"][j%4])
		for j in 3:
			var p=Vector3(i*(1.371+j*0.285),1.478+sin(2.69*j+i)*0.46,-2.42-j*0.04)
			var col=["f86898","78ccec","ffbd55"][j]
			rod(Vector3(1.78*i,0.02,-2.43),p,0.008,"fff4e6")
			ball(p,Vector3(0.209,0.26,0.204),col)
			rod(p-UP*0.308,p-UP*0.23,0.044,col,"cone")
			ball(p+Vector3(-0.073,0.14,0.144),Vector3(0.034,0.057,0.016),"fff9ec",-0.43)
	for j in 18:
		var p=Vector3(randf2(-2,2),randf2(0.8,2.9),-4.11)
		var r=randf2(0.01,0.037)
		ball(p,Vector3.ONE*r,"fff8cd")

func orbit():
	disc(Vector3(0,-0.123,0),3.844,0.241,"5c5a96")
	for j in 4:
		ring(Vector3(0,-0.008,0),1.61+j*0.57,0.022,"6fdaff" if j%2 else "cdd6ff")
	for i in [-1,1]:
		for j in 3:
			var p=Vector3((1.91+j*0.125)*i,0,-1.61+j*0.41)
			var h=0.73+j*0.317
			rod(p,p+UP*h,0.148,"414775")
			rod(p+UP*(h-0.31),p+UP*(h-0.08),0.161,"61e2ff")
			disc(p+UP*h,0.187,0.078,"a7c7ef")
