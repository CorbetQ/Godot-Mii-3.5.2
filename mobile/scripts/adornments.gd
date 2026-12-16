extends RefCounted
# Original geometry in the head and jersey joint spaces. The fitting room
# builds its swatches with these same functions, including the back view.
const Headwear=preload("res://scripts/headwear.gd")
const Body=preload("res://scripts/body.gd")
const Palette=preload("res://scripts/palette.gd")
const F=Palette.Finish
const BRASS=Color("f7bb51")
const INK=Color("24223b")
const PEARL=Color("fff2d6")
static var shapes={}
static var cube=BoxMesh.new()

static func dye(o,key,head_id=0,legacy_color=null):
	if o[key+"_dye"]: return Color(o[key+"_dye"])
	if key=="hat":
		if head_id>11 and legacy_color!=null: return legacy_color
		if o.outer=="36539e": return Color(Headwear.SWATCHES[head_id][0])
	if key=="neck" and o.neck==2: return BRASS
	return Color(o.trim if key in ["neck","edge"] else o.outer)

static func attach(actor,parent,o,key,head_id=0,legacy_color=null):
	var root=Node3D.new()
	root.name="Piece_"+key
	parent.add_child(root)
	var id=head_id if head_id else int(o[key])
	var shell=dye(o,key,id,legacy_color)
	var trim=dye(o,"edge")
	match key:
		"hat":
			if o.hat_edge_dye: trim=Color(o.hat_edge_dye)
			elif not o.edge_dye and o.trim=="ffffff": trim=Color(Headwear.SWATCHES[id][1])
			Headwear.attach(root,id,shell,trim,o)
		"neck":
			if id<=3: classic_neck(actor,root,id,shell)
			else: necklace(actor,root,id,shell,trim)
		"bag":
			if id<=2: classic_bag(actor,root,id,shell,trim)
			else: pack(actor,root,id,shell,trim)
	return root

static func block(p,at,dims,color,finish=F.LEATHER):
	var m=MeshInstance3D.new()
	m.mesh=cube
	m.material_override=Palette.paint(color,finish)
	m.scale=dims
	m.position=at
	p.add_child(m)
	return m

# Rounded medallion / lens in the XY plane, with a bevel on both faces.
static func disc(p,at,r,depth,color,finish=F.METAL):
	var m=Body.form(p,[[-0.50,0.001,0.001,0],[-0.50,0.89,0.89,0],[-0.36,1,1,0],
		[0.36,1,1,0],[0.50,0.89,0.89,0],[0.50,0.001,0.001,0]],color,at.x,at.y,at.z,0,finish)
	m.scale=Vector3(r,depth,r)
	m.rotation.x=PI/2
	return m

# Extruded outlines for the collars, ribbons and wings. Cache the uncoloured
# mesh by silhouette and depth, including mirrored instances.
static func cutout(p,points,z,depth,color,finish=F.COTTON):
	var key=hash([points,depth])
	if not shapes.has(key):
		var path=PackedVector2Array()
		for q in points: path.append(Vector2(q[0],q[1]))
		if Geometry2D.is_polygon_clockwise(path): path.reverse()
		var faces=Geometry2D.triangulate_polygon(path)
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in [-1,1]:
			for i in faces.size():
				var v=path[faces[i if side<0 else faces.size()-1-i]]
				st.set_normal(Vector3(0,0,side))
				st.add_vertex(Vector3(v.x,v.y,depth*side*0.5))
		for i in path.size():
			var a=path[i-1]
			var b=path[i]
			var n=Vector3(b.y-a.y,a.x-b.x,0).normalized()
			for k in [0,2,1,1,2,3]:
				var v=a if k%2==0 else b
				st.set_normal(n)
				st.add_vertex(Vector3(v.x,v.y,depth*(0.5 if k>=2 else -0.5)))
		shapes[key]=st.commit()
	var m=MeshInstance3D.new()
	p.add_child(m)
	m.mesh=shapes[key]
	m.material_override=Palette.paint(color,finish)
	m.position.z=z
	return m

static func classic_neck(actor,body,id,shell):
	if id==1:
		Body.band(body,0.926,0.102,0.23,0.213,shell)
		actor.ball(body,Vector3(0.115,0.836,0.215),Vector3(0.063,0.16,0.025),shell,-0.26)
	elif id==2:
		for i in 13:
			var u=(i-6)*0.024
			actor.ball(body,Vector3(u,0.806+u*u*5.4,0.232-u*u*1.6),Vector3.ONE*(0.027 if i==6 else 0.014),shell,0,Palette.Finish.METAL)
	elif id==3:
		for side in [-1,1]: actor.ball(body,Vector3(0.057*side,0.923,0.208),Vector3(0.072,0.044,0.025),shell,0.25*side)

static func classic_bag(actor,body,id,shell,trim):
	if id==1:
		actor.ball(body,Vector3(0,0.709,-0.208),Vector3(0.209,0.245,0.106),shell)
		actor.ball(body,Vector3(0,0.636,-0.296),Vector3(0.16,0.09,0.051),trim)
		for side in [-1,1]: actor.ball(body,Vector3(side*0.164,0.775,0.151),Vector3(0.027,0.192,0.018),shell,side*0.09)
	elif id==2:
		actor.ball(body,Vector3(0,0.735,0.242),Vector3(0.019,0.32,0.014),shell,0.66)
		actor.ball(body,Vector3(0.144,0.511,0.205),Vector3(0.143,0.108,0.069),shell)
		actor.ball(body,Vector3(0.144,0.551,0.253),Vector3(0.134,0.046,0.031),trim)

static func necklace(a,p,id,s,t):
	var dark=s.darkened(0.35)
	match id:
		4:
			for side in [-1,1]:
				a.ball(p,Vector3(0.123*side,0.834,0.193),Vector3(0.015,0.175,0.019),INK,-side*0.221,F.LEATHER).rotation.x=-0.44
			block(p,Vector3(0,0.655,0.269),Vector3(0.326,0.192,0.109),s)
			block(p,Vector3(0,0.719,0.275),Vector3(0.333,0.046,0.12),t,F.METAL)
			block(p,Vector3(0,0.747,0.279),Vector3(0.109,0.065,0.104),INK)
			block(p,Vector3(0.115,0.749,0.267),Vector3(0.05,0.016,0.047),BRASS)
			disc(p,Vector3(0,0.647,0.337),0.092,0.073,INK,F.RUBBER)
			disc(p,Vector3(0,0.647,0.375),0.077,0.019,BRASS)
			disc(p,Vector3(0,0.647,0.386),0.066,0.012,Color("193451"))
			disc(p,Vector3(-0.02,0.666,0.394),0.018,0.005,Color("96e8fa"))
		5:
			Body.band(p,0.916,0.043,0.225,0.212,dark)
			for side in [-1,1]:
				var e=Node3D.new()
				p.add_child(e)
				e.position=Vector3(0.178*side,0.845,0.178)
				e.rotation.y=side*0.51
				disc(e,Vector3.ZERO,0.103,0.088,dark,F.LEATHER)
				disc(e,Vector3(0,0,0.053),0.099,0.064,s,F.RUBBER)
				disc(e,Vector3(0,0,0.091),0.065,0.018,t)
				disc(e,Vector3(0,0,0.102),0.037,0.013,s)
		6:
			cutout(p,[[-0.026,0.9],[-0.055,0.591],[0,0.538],[0.055,0.591],[0.026,0.9]],0.243,0.016,s)
			cutout(p,[[-0.047,0.965],[-0.023,0.879],[0.023,0.879],[0.047,0.965]],0.24,0.048,dark)
			for i in 2: block(p,Vector3(0,0.625+i*0.052,0.255),Vector3(0.093-i*0.01,0.016,0.005),t,F.COTTON).rotation.z=0.36
		7:
			for side in [-1,1]:
				var flap=cutout(p,[[0,0.762],[0.152,0.967],[0.216,0.957],[0.085,0.771],[0.025,0.747]],0.224,0.024,s)
				flap.scale.x=side
				a.ball(p,Vector3(side*0.115,0.859,0.24),Vector3(0.01,0.124,0.011),t,-side*0.65)
				a.ball(p,Vector3(side*0.048,0.671,0.26),Vector3(0.037,0.11,0.015),s,side*0.34)
			disc(p,Vector3(0,0.758,0.267),0.045,0.039,BRASS)

static func pack(a,p,id,s,t):
	for side in [-1,1]:
		var root=Node3D.new()
		p.add_child(root)
		root.scale.x=side
		root.rotation.y=0.16*side
		if id in [5,7]:
			a.ball(p,Vector3(side*0.163,0.787,0.154),Vector3(0.036,0.199,0.02),s,-side*0.08,F.LEATHER)
			block(p,Vector3(side*0.162,0.718,0.174),Vector3(0.065,0.036,0.023),BRASS,F.METAL)
		match id:
			3: # Two contrasting panels per butterfly wing.
				var top=[[0.036,0.69],[0.22,0.94],[0.545,1.049],[0.748,1.034],[0.832,0.965],[0.797,0.846],[0.627,0.74],[0.369,0.691],[0.096,0.656]]
				cutout(root,top,-0.257,0.048,s)
				cutout(root,[[0.048,0.677],[0.419,0.717],[0.64,0.655],[0.711,0.559],[0.661,0.452],[0.535,0.417],[0.359,0.456]],-0.266,0.045,s)
				for face in [-1,1]:
					a.ball(root,Vector3(0.503,0.878,-0.257+face*0.025),Vector3(0.286,0.081,0.013),t,0.328)
					a.ball(root,Vector3(0.471,0.568,-0.266+face*0.023),Vector3(0.166,0.079,0.014),t,-0.34)
					a.ball(root,Vector3(0.673,0.819,-0.257+face*0.024),Vector3(0.039,0.029,0.013),PEARL)
			4:
				for n in 4:
					var v=Vector3(0.439-n*0.055,0.823-0.067*n,-0.26-n*0.023)
					a.ball(root,v,Vector3(0.363-0.038*n,0.078,0.048),s.darkened(n*0.06),0.4-n*0.165)
				a.ball(root,Vector3(0.253,0.699,-0.346),Vector3(0.194,0.116,0.067),t,0.4)
			6:
				a.ball(root,Vector3(0.414,0.861,-0.291),Vector3(0.328,0.125,0.027),t,0.32)
				a.ball(root,Vector3(0.385,0.623,-0.28),Vector3(0.236,0.088,0.031),t,-0.25)
				a.ball(root,Vector3(0.449,0.882,-0.319),Vector3(0.214,0.018,0.009),s,0.32)
			7:
				var tank=Body.form(p,[[0.454,0.084,0.084,0],[0.51,0.064,0.064,0],[0.562,0.113,0.108,0],
					[0.844,0.113,0.103,0],[0.892,0.09,0.092,0],[0.932,0.045,0.05,0],[0.94,0.001,0.001,0]],s,side*0.152,0,-0.309,0,F.METAL)
				Body.band(tank,0.552,0.059,0.116,0.112,t)
				Body.band(tank,0.776,0.043,0.116,0.112,t)
				a.ball(tank,Vector3(0,0.411,0),Vector3(0.048,0.106,0.046),Color("ffb747"))
	if id==5:
		a.ball(p,Vector3(0,0.694,-0.272),Vector3(0.285,0.277,0.152),s,0,F.DENIM)
		a.ball(p,Vector3(0,0.632,-0.39),Vector3(0.216,0.145,0.09),s.darkened(0.22),0,F.DENIM)
		a.ball(p,Vector3(0,0.892,-0.348),Vector3(0.363,0.086,0.094),t,0,F.WOOL)
		for side in [-1,1]:
			a.ball(p,Vector3(0.14*side,0.807,-0.43),Vector3(0.031,0.166,0.017),Color("784838"),0,F.LEATHER)
			block(p,Vector3(0.14*side,0.718,-0.453),Vector3(0.065,0.046,0.014),BRASS,F.METAL)
		disc(p,Vector3(0,0.636,-0.481),0.059,0.012,t)
	elif id==6:
		a.ball(p,Vector3(0,0.679,-0.269),Vector3(0.155,0.236,0.142),s)
		for i in 2: Body.band(p,0.598+i*0.117,0.044,0.16,0.146,INK,0,-0.27)
	elif id==7:
		block(p,Vector3(0,0.692,-0.243),Vector3(0.296,0.269,0.143),INK)
		disc(p,Vector3(0,0.694,-0.36),0.066,0.04,t)
	else: a.ball(p,Vector3(0,0.718,-0.303),Vector3(0.103,0.136,0.05),BRASS,0,F.METAL)
