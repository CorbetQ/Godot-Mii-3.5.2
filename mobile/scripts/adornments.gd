extends RefCounted
# Original geometry in the head and jersey joint spaces. The fitting room
# builds its swatches with these same functions, including the back view.
const Body=preload("res://scripts/body.gd")
const Palette=preload("res://scripts/palette.gd")
const F=Palette.Finish
const BRASS=Color("f7bb51")
const INK=Color("24223b")
const PEARL=Color("fff2d6")
const ROSE=Color("f3919b")
static var shapes={}
static var cube=BoxMesh.new()

static func dye(o,key):
	if o[key+"_dye"]: return Color(o[key+"_dye"])
	if key=="neck" and o.neck==2: return BRASS
	return Color(o.trim if key in ["neck","edge"] else o.outer)

static func attach(actor,parent,o,key):
	var root=Node3D.new()
	root.name="Piece_"+key
	parent.add_child(root)
	var shell=dye(o,key)
	var trim=dye(o,"edge")
	var id=int(o[key])
	match key:
		"hat":
			root.position.y=-0.03
			root.scale=Vector3(1.04,1.1,1.13)
			if id<=3: classic_hat(actor,root,id,shell,trim)
			else: crown(actor,root,id,shell,trim)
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

# Extruded outlines for the ears, ribbons and wings. Cache the uncoloured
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

static func blossom(actor,p,at,r,tint):
	for i in 5:
		var t=i*TAU/5.0
		actor.ball(p,at+Vector3(sin(t),cos(t),0)*r*0.57,Vector3(0.37,0.54,0.21)*r,tint,-t)
	actor.ball(p,at+Vector3(0,0,r*0.17),Vector3.ONE*r*0.35,BRASS,0,F.METAL)

static func classic_hat(actor,hat,id,tint,trim):
	Body.form(hat,[[0.31,0.718,0.762,0],[0.39,0.72,0.76,0],[0.76,0.548,0.579,0],[0.86,0.419,0.49,0],[0.897,0.003,0.003,0]],tint)
	var r=[0,0.915,0.765,0.703][id]
	actor.ball(hat,Vector3(0,0.337,0),Vector3(r,0.061,r*1.04),tint)
	Body.band(hat,0.412,0.091,0.697,0.74,trim)
	if id==2: actor.ball(hat,Vector3(-0.334,0.844,0),Vector3(0.54,0.151,0.47),tint)
	if id==3:
		for side in [-1,1]: actor.ball(hat,Vector3(0.458*side,0.732,0),Vector3.ONE*0.205,tint)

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

static func crown(a,p,id,s,t):
	var dark=s.darkened(0.25)
	if id in [4,5,6]:
		var finish={4:F.WOOL,5:F.LEATHER,6:F.DENIM}[id]
		Body.form(p,[[0.31,0.729,0.759,0],[0.37,0.727,0.767,0],[0.52,0.701,0.711,0],
			[0.66,0.617,0.63,0],[0.76,0.526,0.54,0],[0.84,0.372,0.39,0],[0.884,0.234,0.235,0],[0.90,0.002,0.002,0]],s,0,0,0,0,finish)
	match id:
		4: # Knit cap with piping, contrasting insets and an embroidered nose.
			Body.band(p,0.299,0.157,0.748,0.785,s.lightened(0.12),0,0,F.WOOL)
			Body.band(p,0.315,0.022,0.752,0.789,t)
			for side in [-1,1]:
				var ear=Node3D.new()
				p.add_child(ear)
				ear.position=Vector3(side*0.45,0.665,0.085)
				ear.rotation.z=-side*0.32
				cutout(ear,[[-0.206,0],[-0.04,0.35],[0,0.37],[0.04,0.35],[0.206,0]],0,0.155,s,F.WOOL)
				cutout(ear,[[-0.135,0.034],[0,0.273],[0.135,0.034]],0.081,0.012,ROSE)
				a.ball(p,Vector3(side*0.138,0.561,0.68),Vector3(0.026,0.045,0.024),INK)
			a.ball(p,Vector3(0,0.498,0.731),Vector3(0.043,0.024,0.022),ROSE)
		5: # Flight goggles with a copper rim and enamel highlights.
			Body.band(p,0.443,0.103,0.735,0.76,dark,0,0,F.LEATHER)
			block(p,Vector3(0,0.533,0.77),Vector3(0.21,0.046,0.031),BRASS,F.METAL)
			for side in [-1,1]:
				a.ball(p,Vector3(side*0.665,0.178,0),Vector3(0.091,0.281,0.293),s,0,F.LEATHER)
				a.ball(p,Vector3(side*0.71,0.108,0.06),Vector3(0.075,0.181,0.198),t,0,F.WOOL)
				var eye=Node3D.new()
				p.add_child(eye)
				eye.position=Vector3(side*0.224,0.533,0.689)
				eye.rotation=Vector3(-0.4,side*0.29,0)
				disc(eye,Vector3.ZERO,0.204,0.135,dark,F.LEATHER)
				disc(eye,Vector3(0,0,0.069),0.182,0.045,BRASS)
				disc(eye,Vector3(0,0,0.094),0.151,0.025,Color("22435d"))
				a.ball(eye,Vector3(-0.05,0.055,0.113),Vector3(0.061,0.018,0.008),Color("8ad8fa"),0.62)
		6:
			Body.form(p,[[0.282,0.899,0.94,0],[0.304,0.905,0.944,0],[0.42,0.72,0.757,0],[0.54,0.71,0.721,0]],s,0,0,0,0,F.DENIM)
			Body.band(p,0.278,0.026,0.91,0.948,t)
			Body.band(p,0.421,0.048,0.731,0.76,dark)
			blossom(a,p,Vector3(-0.398,0.471,0.646),0.109,t)
		7:
			for side in [-1,1]:
				a.ball(p,Vector3(side*0.215,0.754,0.374),Vector3(0.228,0.177,0.106),s,side*0.353)
				a.ball(p,Vector3(side*0.212,0.752,0.443),Vector3(0.162,0.076,0.053),dark,side*0.36)
				a.ball(p,Vector3(side*0.182,0.669,0.471),Vector3(0.13,0.031,0.045),s,side*-0.26)
			a.ball(p,Vector3(0,0.737,0.477),Vector3(0.099,0.118,0.084),t)
		8:
			Body.band(p,0.568,0.118,0.633,0.665,s,0,0,F.METAL)
			Body.band(p,0.559,0.036,0.651,0.68,BRASS,0,0,F.METAL)
			for i in 10:
				var pivot=Node3D.new()
				p.add_child(pivot)
				pivot.rotation.y=TAU*i/10
				var high=0.943 if i%2==0 else 0.851
				cutout(pivot,[[-0.202,0.635],[-0.131,0.714],[0,high],[0.131,0.714],[0.202,0.635]],0.61,0.061,s,F.METAL)
				a.ball(pivot,Vector3(0,high,0.61),Vector3.ONE*0.044,BRASS,0,F.METAL)
				if i%2==0: a.ball(pivot,Vector3(0,0.724,0.658),Vector3(0.072,0.101,0.047),t,0,F.METAL)
		9:
			for i in 7:
				var angle=(i-3)*0.43
				var pivot=Node3D.new()
				p.add_child(pivot)
				pivot.rotation.y=angle
				blossom(a,pivot,Vector3(0,0.52+absf(angle)*0.036,0.615),0.145 if i%2 else 0.132,t if i%2 else s)
		10:
			for side in [-1,1]:
				var angle=-0.32 if side>0 else 0.15
				a.ball(p,Vector3(0.264*side,0.866,0.015),Vector3(0.142,0.433,0.121),s,angle,F.WOOL)
				a.ball(p,Vector3(0.264*side,0.893,0.075),Vector3(0.086,0.325,0.085),t,angle)
				a.ball(p,Vector3(0.24*side,0.663,0.158),Vector3(0.196,0.102,0.174),s,angle,F.WOOL)
		11:
			Body.form(p,[[0.361,0.75,0.77,0],[0.39,0.743,0.777,0],[0.466,0.673,0.699,0],[0.946,0.687,0.705,0],[1.025,0.73,0.747,0],[1.04,0.701,0.729,0],[1.042,0.001,0.001,0]],s)
			Body.band(p,0.431,0.152,0.704,0.734,t)
			Body.band(p,0.364,0.057,0.893,0.919,s)
			a.ball(p,Vector3(0,0.386,0),Vector3(0.892,0.03,0.917),s)
			disc(p,Vector3(-0.381,0.511,0.624),0.084,0.061,BRASS).rotation.y=-0.49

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
