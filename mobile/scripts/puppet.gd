extends Node3D
const Data=preload("res://scripts/avatar_data.gd")
static var sphere
static var materials={}
var head=Node3D.new()
var eyes=[]
var arms=[]
var phase=randf()*TAU
var base=0.0
var roam=false
var animated=true
var elapsed=0.0

func ball(parent,p,s,c,roll=0.0):
	if not sphere:
		sphere=SphereMesh.new()
		sphere.radial_segments=24
		sphere.rings=12
	var m=MeshInstance3D.new()
	m.mesh=sphere
	if not materials.has(c):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(c)
		mat.roughness=0.68
		mat.metallic_specular=0.23
		materials[c]=mat
	m.material_override=materials[c]
	parent.add_child(m)
	m.position=p
	m.scale=s*2.0
	m.rotation.z=roll
	return m

func stroke(parent,a,b,r,c):
	var delta=b-a
	var m=ball(parent,(a+b)*0.5,Vector3(r,delta.length()*0.5+r*0.64,r),c)
	m.quaternion=Quaternion(Vector3.UP,delta.normalized())
	return m

func build(d):
	var skin=Data.color(d,"skin",Data.SKIN)
	var hair=Data.color(d,"hair_color",Data.HAIR)
	var shirt=Data.color(d,"color",Data.COLORS)
	var ink=Color("302032")
	var h=0.88+d.height/530.0
	var w=0.76+d.weight/260.0
	var body=Node3D.new()
	add_child(body)
	body.scale=Vector3(w*0.81,h*1.28,0.87)
	var pants=Color("304766")
	for i in [-1,1]:
		ball(body,Vector3(i*0.137,0.31,0),Vector3(0.106,0.255,0.111),pants,-i*0.08)
		ball(body,Vector3(i*0.16,0.096,0.05),Vector3(0.135,0.095,0.185),ink)
		ball(body,Vector3(i*0.16,0.048,0.06),Vector3(0.133,0.046,0.18),Color.WHITE)
		var arm=Node3D.new()
		body.add_child(arm)
		arm.position=Vector3(0.19*i,0.85,0)
		arm.rotation.z=i*([0.32,2.38 if i==1 else 0.32,2.33,1.34][int(d.pose)])
		arm.rotation.x=-0.14
		arms.append(arm)
		ball(arm,Vector3(0,-0.17,0),Vector3(0.098,0.236,0.106),shirt)
		ball(arm,Vector3(0,-0.41,0),Vector3(0.104,0.117,0.105),skin)
	ball(body,Vector3(0,0.68,0),Vector3(0.286,0.376,0.215),shirt)
	ball(body,Vector3(0,0.96,0),Vector3(0.16,0.105,0.15),shirt.darkened(0.2))
	if d.shirt==1:
		for y in [0.55,0.65,0.75]: ball(body,Vector3(0,y,0.005),Vector3(0.281,0.045,0.215),Color.WHITE)
	elif d.shirt==2:
		for i in [-1,1]: ball(body,Vector3(0.069*i,0.861,0.158),Vector3(0.063,0.113,0.04),Color.WHITE,-i*0.4)
	elif d.shirt==3:
		for i in [-1,1]: ball(body,Vector3(0.043*i,0.72,0.21),Vector3(0.054,0.089,0.018),Color.WHITE,-i*0.63)
	add_child(head)
	base=1.75*h
	head.position.y=base
	head.scale=Vector3(0.82+(int(d.face)%4-1)*0.044,0.945+(int(d.face)/4-1)*0.045,1)
	ball(head,Vector3.ZERO,Vector3(0.612,0.631,0.569),skin)
	ball(head,Vector3(0,-0.17,0.031),Vector3(0.58,0.474,0.55),skin)
	var style=int(d.hair)%12
	var side=-1 if d.flip else 1
	if style!=0:
		ball(head,Vector3(0,0.155,-0.083),Vector3(0.674,0.611,0.634),hair)
		ball(head,Vector3(0,0.397,0.137),Vector3(0.63,0.337,0.497),hair)
		for i in [-1,1]:
			ball(head,Vector3(0.54*i,0.154,0.167),Vector3(0.112,0.302,0.193),hair,i*0.22)
			if style in [2,3,7,9]:
				ball(head,Vector3(i*0.537,-0.09,-0.15),Vector3(0.19,0.535,0.295),hair,i*0.04)
			if style in [2,8]:
				ball(head,Vector3(i*0.626,0.43,-0.2),Vector3(0.254,0.265,0.24),hair)
		if style in [1,3,6,9,10]:
			ball(head,Vector3(0.165*side,0.487,0.419),Vector3(0.497,0.23,0.234),hair,0.35*side)
			ball(head,Vector3(-0.359*side,0.409,0.382),Vector3(0.267,0.177,0.209),hair,0.58*side)
			if style in [1,6]: ball(head,Vector3(0.21*side,0.63,0.155),Vector3(0.4,0.155,0.245),hair,0.38*side)
		if style in [2,7,8,11]:
			for i in range(-2,3):
				ball(head,Vector3(i*0.189,0.441-abs(i)*0.016,0.465-i*i*0.035),Vector3(0.167,0.211,0.155),hair,i*0.18)
		if style in [4,5]:
			for i in range(13):
				var t=PI*i/12
				ball(head,Vector3(0.552*cos(t),0.19+0.433*sin(t),0.31),Vector3.ONE*(0.154 if style==4 else 0.223),hair)
		if style in [5,7]: ball(head,Vector3(0,0.733,-0.247),Vector3(0.366,0.318,0.326),hair)
	for i in [-1,1]:
		ball(head,Vector3(i*0.59,-0.098,0.024),Vector3(0.116,0.148,0.111),skin)
		ball(head,Vector3(i*0.625,-0.104,0.099),Vector3(0.053,0.076,0.032),skin.darkened(0.13))
		var eye=Node3D.new()
		head.add_child(eye)
		eyes.append(eye)
		var x=clampf(0.236+(d.eye_gap-2)*0.021,0.12,0.35)
		var y=clampf(-0.06+(12-d.eye_y)*0.019,-0.21,0.075)
		eye.position=Vector3(i*x,y,0.586-x*x*0.86)
		eye.rotation.y=i*x*1.5
		eye.rotation.z=i*(d.eye_rot-4)*0.074
		var sz=clampf(0.68+d.eye_size*0.08,0.5,1.4)
		eye.scale=Vector3(sz,sz*clampf(0.7+d.eye_tall*0.1,0.5,1.5),1)
		eye.set_meta("sy",eye.scale.y)
		var iris=Data.color(d,"iris",Data.EYES)
		var typ=int(d.eye)%6
		if d.mood==1 or (d.mood==4 and i==1) or typ==4:
			for j in [-1,1]: stroke(eye,Vector3(j*0.076,-0.018,0),Vector3(0,0.031,0.004),0.022,ink)
		else:
			if typ in [0,1,2,5]:
				ball(eye,Vector3.ZERO,Vector3(0.123,0.082,0.033),Color.WHITE)
				stroke(eye,Vector3(-0.109,0.046,0.01),Vector3(0.0,0.081,0.016),0.015,ink)
				stroke(eye,Vector3(0.109,0.046,0.01),Vector3(0.0,0.081,0.016),0.015,ink)
			ball(eye,Vector3(0,0,0.02),Vector3(0.052,0.076-typ*0.005,0.037),iris)
			ball(eye,Vector3(-0.012,0.025,0.056),Vector3.ONE*0.013,Color.WHITE)
			if typ in [2,3]: stroke(eye,Vector3(i*0.036,0.047,0.04),Vector3(i*0.103,0.087,0.029),0.015,ink)
		var bx=clampf(0.219+(d.brow_gap-2)*0.02,0.11,0.37)
		var by=clampf(0.094+(10-d.brow_y)*0.018,0,0.28)
		ball(head,Vector3(i*bx,by,0.58-bx*bx*0.87-by*by*0.82),Vector3(0.075+d.brow_size*0.009,0.012+0.004*d.brow_tall+0.004*(int(d.brow)%4),0.029),Data.color(d,"brow_color",Data.HAIR),i*((d.brow_rot-6)*0.1-0.09+0.42*int(d.mood==3))).rotate_y(i*bx)
		ball(head,Vector3(i*0.344,-0.203,0.462),Vector3(0.089,0.044,0.02),skin.lerp(Color("ff5269"),0.015 if d.makeup==0 else 0.65)).rotation.y=i*0.56
		if d.lines:
			for j in 3: ball(head,Vector3(i*(0.283+j*0.04),-0.186-(j%2)*0.035,0.509-0.022*j),Vector3.ONE*0.012,skin.darkened(0.32))
	ball(head,Vector3(0,-0.201+(9-d.nose_y)*0.012,0.572),Vector3(0.049+0.003*(int(d.nose)%6),0.042+0.012*(int(d.nose)%3),0.053)*(0.6+d.nose_size*0.1),skin.darkened(0.11))
	if int(d.nose)%3==0:
		stroke(head,Vector3(0.02,-0.151,0.618),Vector3(-0.035,-0.213,0.642),0.009,ink)
		stroke(head,Vector3(-0.035,-0.213,0.642),Vector3(0.04,-0.22,0.64),0.009,ink)
	var my=-0.334+(13-d.mouth_y)*0.014
	var lip=Data.color(d,"lip",Data.LIPS)
	var mw=0.086+d.mouth_size*0.011
	var mt=0.012+d.mouth_tall*0.009
	if d.beard: ball(head,Vector3(0,-0.45,0.26),Vector3(0.24+0.045*d.beard,0.24,0.217),Data.color(d,"beard_color",Data.HAIR))
	if d.mood in [1,2] or int(d.mouth)%5 in [1,2]:
		ball(head,Vector3(0,my,0.593-my*my*0.49),Vector3(mw if d.mood!=2 else 0.053,mt*1.5,0.033),lip)
		if d.mood!=2: ball(head,Vector3(0,my+0.031,0.625-my*my*0.49),Vector3(mw*0.84,mt*0.49,0.014),Color.WHITE)
	else:
		for j in range(-3,3):
			var a=j/3.0
			var b=(j+1)/3.0
			var curve=0.0 if d.mood==3 else mt*(-0.55 if int(d.mouth)%5==3 else 0.76)
			stroke(head,Vector3(a*mw,my+a*a*curve,0.599-my*my*0.49),Vector3(b*mw,my+b*b*curve,0.599-my*my*0.49),0.012,lip)
	if d.mole:
		var mx=clampf((d.mole_x-8)*0.04,-0.4,0.4)
		var yy=clampf((13-d.mole_y)*0.018,-0.35,0.24)
		ball(head,Vector3(mx,yy,0.592-mx*mx-yy*yy),Vector3.ONE*(0.01+0.004*d.mole_size),ink)
	for i in [-1,1]:
		if d.stache: ball(head,Vector3(i*0.085,-0.28+(10-d.stache_y)*0.012,0.564),Vector3(0.072+d.stache_size*0.012,0.031+0.006*d.stache,0.027),Data.color(d,"beard_color",Data.HAIR),-0.24*i)
		if d.glasses:
			var frame=Data.color(d,"frame",Data.HAIR)
			var torus=TorusMesh.new()
			torus.inner_radius=0.144
			torus.outer_radius=0.183
			torus.rings=32 if int(d.glasses)%2 else 6
			torus.ring_segments=8
			var lens=ball(head,Vector3(i*0.214,-0.068+(10-d.glass_y)*0.015,0.624),Vector3.ONE*(0.38+0.028*d.glass_size),frame)
			lens.mesh=torus
			lens.rotation.x=PI/2
			if i==1: ball(head,Vector3(0,lens.position.y,0.621),Vector3(0.097,0.018,0.018),frame)
		if d.accessory==1: ball(head,Vector3(i*0.66,-0.18,0.138),Vector3.ONE*0.051,Color("ffcc3b"))
		if d.accessory==2: ball(head,Vector3(i*0.7,0,0),Vector3(0.1,0.221,0.202),shirt)
		if d.accessory==3: ball(head,Vector3(i*0.092+0.42,0.54,0.435),Vector3(0.107,0.129,0.046),shirt,-i*0.3)
	return self

func _process(dt):
	if not animated: return
	elapsed+=dt
	var t=elapsed+phase
	head.position.y=base+sin(t*2.6)*0.016
	head.rotation.z=0.036*sin(t*1.8)
	for e in eyes: e.scale.y=e.get_meta("sy")*clampf(abs(fmod(t,4.0)-2)*13.0,0.04,1)
	if arms.size()==2 and arms[1].rotation.z>2: arms[1].rotation.z=2.45+0.22*sin(5*t)
	if roam:
		position.x+=cos(t*0.74)*dt*0.14
		rotation.y+=cos(t)*dt*0.26
		position.y+=sin(t*5)*dt*0.07
