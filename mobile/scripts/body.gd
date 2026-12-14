extends RefCounted
# Elliptical sections around a vertical axis. Each ring defines height,
# half-width, depth and the forward offset of its center.
static var cache={}
static func form(parent,profile,color,x=0.0,y=0.0,z=0.0,pleats=0.0):
	var key=hash([profile,pleats])
	if not cache.has(key):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count=64 if pleats>0 else 32
		for k in profile.size():
			var ring=profile[k]
			for i in count:
				var a=i*TAU/count
				var ridge=1.0+pleats*cos(a*16.0)
				st.add_vertex(Vector3(sin(a)*ring[1]*ridge,ring[0],cos(a)*ring[2]*ridge)+Vector3(0,0,ring[3]))
				if k:
					var v=k*count+i
					var w=k*count+(i+1)%count
					for j in [v-count,v,w,w,w-count,v-count]: st.add_index(j)
		st.generate_normals()
		cache[key]=st.commit()
	var item=MeshInstance3D.new()
	item.mesh=cache[key]
	parent.add_child(item)
	item.position=Vector3(x,y,z)
	var mat=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.roughness=0.72
	mat.metallic_specular=0.23
	item.material_override=mat
	return item

const TOP=[
	[0.443,0.001,0.001,0],[0.445,0.213,0.148,0],[0.457,0.242,0.169,0],
	[0.487,0.248,0.174,0],[0.55,0.241,0.17,0],[0.654,0.222,0.158,0],
	[0.73,0.22,0.16,0],[0.81,0.233,0.17,0],[0.864,0.245,0.177,0],
	[0.894,0.244,0.175,0],[0.919,0.227,0.164,0],[0.945,0.189,0.149,0],
	[0.967,0.145,0.127,0],[0.985,0.104,0.104,0],[0.985,0.001,0.001,0]]
const SLEEVE=[
	[-0.4,0.065,0.069,0.034],[-0.365,0.079,0.081,0.029],[-0.295,0.085,0.086,0.01],
	[-0.223,0.081,0.083,-0.002],[-0.169,0.085,0.092,0],[-0.087,0.095,0.102,0],
	[-0.014,0.099,0.111,0],[0.018,0.092,0.104,0],[0.045,0.078,0.088,0],
	[0.066,0.051,0.062,0],[0.075,0.001,0.001,0]]
const SHOE=[
	[0.024,0.111,0.166,0.04],[0.04,0.123,0.184,0.04],[0.062,0.121,0.182,0.04],
	[0.08,0.118,0.176,0.04],[0.098,0.114,0.157,0.029],[0.122,0.098,0.117,0.007],
	[0.148,0.091,0.107,0],[0.15,0.001,0.001,0]]
const SOLE=[[0,0.001,0.001,0.04],[0.003,0.113,0.17,0.04],[0.012,0.125,0.186,0.04],
	[0.032,0.126,0.186,0.04],[0.04,0.123,0.183,0.04],[0.042,0.001,0.001,0.04]]
const Outfit=preload("res://scripts/outfit.gd")
static func band(parent,y,height,rx,rz,tint,x=0.0,z=0.0):
	form(parent,[[y,rx*0.94,rz*0.94,0],[y+0.004,rx,rz,0],[y+height-0.004,rx,rz,0],[y+height,rx*0.94,rz*0.94,0]],tint,x,0,z)

static func legs(actor,body,d,skin,pants,trim):
	var cut=int(d.outfit.cut)
	var skirt=cut in [2,5,8]
	for i in [-1,1]:
		var x=i*0.117
		if skirt or cut in [1,4,9]:
			form(body,[[0.095,0.068,0.079,0],[0.172,0.075,0.086,0],[0.217,0.081,0.091,-0.004],
				[0.272,0.077,0.089,0.006],[0.322,0.088,0.096,0],[0.392,0.094,0.11,0]],skin,x)
			if not skirt:
				var hem=0.354 if cut==9 else (0.32 if cut==1 else 0.235)
				form(body,[[hem,0.08,0.095,0],[hem,0.116,0.127,0],[0.42,0.119,0.14,0],[0.51,0.1,0.11,0]],pants,x)
				band(body,hem-0.003,0.026,0.119,0.133,trim,x)
				if cut==9:
					actor.ball(body,Vector3(x+i*0.066,0.409,0.111),Vector3(0.022,0.056,0.018),trim,-0.25*i)
					band(body,0.19,0.029,0.086,0.098,pants,x)
			if d.outfit.shoe!=9:
				band(body,0.10,0.092,0.085,0.099,Color("faf6ef"),x)
		else:
			var hem=0.113 if cut==7 else 0.096
			var ankle=0.082 if cut==10 else (0.12 if cut==7 else 0.1)
			form(body,[[hem,ankle,ankle*1.14,0],[0.15,ankle,ankle*1.14,0],
				[0.225,0.092,0.106,-0.005],[0.286,0.091,0.105,0.003],
				[0.35,0.106,0.118,0],[0.426,0.118,0.143,0],[0.49,0.106,0.13,0]],pants,x)
			match cut:
				3:
					actor.ball(body,Vector3(x+i*0.055,0.285,0.098),Vector3(0.019,0.163,0.028),trim,i*-0.045)
					band(body,0.123,0.044,0.105,0.119,trim,x)
				6:
					actor.ball(body,Vector3(x+i*0.045,0.321,0.091),Vector3(0.074,0.068,0.04),pants.lightened(0.17))
					actor.ball(body,Vector3(x+i*0.045,0.354,0.112),Vector3(0.077,0.025,0.026),trim)
				10:
					for y in [0.174,0.226]: band(body,y,0.024,0.098,0.111,trim,x)
				11: band(body,0.132,0.07,0.107,0.12,pants.lerp(trim,0.5),x)
	if skirt:
		var pleats=0.046 if cut==5 else 0.0
		var hem=0.103 if cut==8 else 0.242
		var width=0.329 if cut==8 else 0.304
		form(body,[[hem,0.01,0.01,0],[hem+0.002,width-0.007,0.196,0],[hem+0.017,width,0.20,0],
			[0.427,0.24,0.167,0],[0.479,0.214,0.151,0]],pants,0,0,0,pleats)
		form(body,[[hem+0.009,width+0.003,0.204,0],[hem+0.035,width-0.001,0.201,0]],trim,0,0,0,pleats)
	else:
		form(body,[[0.405,0.119,0.092,0],[0.428,0.21,0.128,0],[0.464,0.232,0.154,0]],pants)

static func shoes(actor,body,d,feet,trim):
	var kind=int(d.outfit.shoe)
	for i in [-1,1]:
		var shoe=Node3D.new()
		body.add_child(shoe)
		shoe.position.x=i*0.128
		shoe.rotation.y=i*0.16
		var sole=feet.lightened(0.17) if kind==0 else (Color("343343") if kind in [2,4,6,8,9] else trim)
		form(shoe,SHOE,feet)
		form(shoe,SOLE,sole).scale.y=1.48 if kind in [7,11] else (0.73 if kind==9 else 1.0)
		if kind in [2,4,8,10]:
			var h={2:0.287,4:0.193,8:0.221,10:0.337}[kind]
			form(shoe,[[0.068,0.118,0.136,0],[0.14,0.11,0.12,0],[h,0.118,0.136,0],[h,0.076,0.084,0]],feet)
			band(shoe,h-0.04,0.041,0.123,0.143,trim)
			if kind==10: band(shoe,h-0.089,0.02,0.121,0.142,trim)
		if kind in [1,3,5,7,8,11]:
			for j in 3:
				actor.ball(shoe,Vector3(0,0.134-j*0.019,0.105+j*0.036),Vector3(0.064,0.011,0.017),trim)
			if kind==3: actor.ball(shoe,Vector3(0,0.054,0.155),Vector3(0.104,0.045,0.072),trim)
			if kind in [5,11]:
				actor.ball(shoe,Vector3(i*0.105,0.072,0.04),Vector3(0.022,0.024,0.119),trim).rotation.x=0.19
				actor.ball(shoe,Vector3(0,0.06,0.205),Vector3(0.074,0.032,0.021),trim)
			if kind==7: band(shoe,0.108,0.051,0.113,0.133,feet)
			if kind==8:
				for j in 2: actor.ball(shoe,Vector3(0,0.137+j*0.03,0.126),Vector3(0.079,0.014,0.014),trim,0.27 if j else -0.27)
			if kind==11: band(shoe,0.12,0.045,0.108,0.122,trim)
		if kind==6: actor.ball(shoe,Vector3(0,0.105,0.147),Vector3(0.077,0.02,0.021),trim)
		if kind==9:
			for j in [-1,1]: actor.ball(shoe,Vector3(j*0.035,0.111,0.151),Vector3(0.041,0.025,0.021),trim,j*0.45)

static func arms(actor,body,d,skin,shirt,trim):
	for i in [-1,1]:
		var arm=Node3D.new()
		body.add_child(arm)
		arm.position=Vector3(0.21*i,0.865,0)
		var raised=d.pose==2 or (d.pose==1 and i==1)
		arm.rotation.z=i*(2.15 if raised else (1.34 if d.pose==3 else 0.236))
		arm.rotation.x=-0.16 if not raised else 0.25
		actor.arms.append(arm)
		if d.shirt in [2,5,7,9]:
			form(arm,[[-0.42,0.056,0.062,0.036],[-0.342,0.064,0.068,0.028],
				[-0.275,0.069,0.072,0.022],[-0.208,0.067,0.071,0.023],[-0.178,0.06,0.063,0.023]],skin)
			form(arm,SLEEVE,shirt).scale=Vector3(1.05,0.51,1.05)
			band(arm,-0.214,0.035,0.096,0.101,trim,0,0.033)
		else:
			form(arm,SLEEVE,trim if d.shirt==4 else shirt)
			band(arm,-0.403,0.05,0.082,0.087,shirt if d.shirt==4 else (trim if d.shirt>=6 else shirt.darkened(0.14)),0,0.033)
			if d.shirt==10:
				for j in 3: band(arm,-0.35+j*0.108,0.098,0.098,0.107,shirt,0,0.015)
			if d.shirt==11:
				form(arm,[[-0.376,0.125,0.14,0.025],[-0.1,0.097,0.105,0]],shirt)
				band(arm,-0.379,0.034,0.128,0.144,trim,0,0.025)
		var hand=Node3D.new()
		arm.add_child(hand)
		hand.position=Vector3(0,-0.399,0.035)
		hand.rotation.z=-i*0.12
		form(hand,[[-0.153,0.006,0.008,0.01],[-0.146,0.037,0.045,0.012],[-0.127,0.061,0.072,0.013],
			[-0.086,0.075,0.088,0.01],[-0.041,0.073,0.083,0.004],[-0.008,0.06,0.063,0],[0.034,0.056,0.061,0]],skin)
		actor.ball(hand,Vector3(-0.049*i,-0.062,0.06),Vector3(0.039,0.052,0.038),skin,-i*0.38)

static func make(actor,body,d,skin,shirt):
	var trim=Color(d.outfit.trim)
	legs(actor,body,d,skin,Color(d.outfit.pants),trim)
	shoes(actor,body,d,Color(d.outfit.feet),trim)
	arms(actor,body,d,skin,shirt,trim)
	form(body,TOP,shirt)
	form(body,[[0.952,0.17,0.145,0],[0.969,0.151,0.137,0],[0.992,0.112,0.107,0],[0.995,0.09,0.09,0]],trim if d.shirt>=4 else shirt.darkened(0.16))
	form(body,[[0.985,0.098,0.096,0],[1.14,0.099,0.099,0]],skin).name="Neck"
	var decorated=d.outfit.art!=""
	match int(d.shirt):
		0: band(body,0.454,0.037,0.251,0.176,shirt.darkened(0.11))
		1,9:
			for y in ([0.55,0.66,0.77] if d.shirt==1 else [0.544,0.752]):
				band(body,y,0.042 if d.shirt==1 else 0.102,0.244,0.178,trim)
		3:
			var factor=0.45 if decorated else 1.0
			for i in [-1,1]: actor.ball(body,Vector3(0.035*i*factor,0.907 if decorated else 0.74,0.175),Vector3(0.047,0.075,0.016)*factor,trim,-i*0.65)
		4,8:
			if d.shirt==4: band(body,0.451,0.055,0.251,0.178,trim)
			if not decorated:
				actor.ball(body,Vector3(0,0.718,0.17),Vector3(0.011,0.248,0.009),trim)
				for j in 4: actor.ball(body,Vector3(-0.035,0.572+j*0.092,0.173),Vector3.ONE*0.013,trim)
			if d.shirt==8:
				for i in [-1,1]:
					actor.ball(body,Vector3(i*0.129,0.565,0.137),Vector3(0.067,0.013,0.021),trim,0.12*i).rotation.y=i*0.46
		6:
			actor.ball(body,Vector3(0,0.91,-0.133),Vector3(0.241,0.144,0.129),shirt.darkened(0.13))
			for i in [-1,1]:
				actor.ball(body,Vector3(0.053*i,0.884,0.177),Vector3(0.009,0.091,0.009),trim,i*0.14)
				actor.ball(body,Vector3(0.063*i,0.797,0.177),Vector3(0.014,0.019,0.012),trim)
			actor.ball(body,Vector3(0,0.555,0.144),Vector3(0.164,0.078,0.04),shirt.darkened(0.12))
		7:
			band(body,0.44,0.19,0.252,0.178,trim)
			actor.ball(body,Vector3(0,0.685,0.142),Vector3(0.175,0.158,0.041),trim)
			for i in [-1,1]:
				actor.ball(body,Vector3(0.123*i,0.841,0.143),Vector3(0.034,0.139,0.026),trim,i*0.004)
				actor.ball(body,Vector3(0.121*i,0.819,0.169),Vector3.ONE*0.021,Color("ffe391"))
		10:
			for j in 4:
				var y=0.455+j*0.12
				form(body,[[y,0.234,0.17,0],[y+0.021,0.258,0.186,0],[y+0.064,0.266,0.194,0],
					[y+0.108,0.257,0.185,0],[y+0.122,0.23,0.169,0]],shirt)
			actor.ball(body,Vector3(0,0.695,0.195),Vector3(0.014,0.25,0.009),trim)
		11:
			band(body,0.475,0.105,0.252,0.181,trim)
			band(body,0.51,0.026,0.254,0.182,shirt.lightened(0.3))
	if d.shirt in [2,8,9,11]:
		var long=d.shirt in [8,11]
		for i in [-1,1]:
			actor.ball(body,Vector3(0.066*i,0.844 if long else 0.914,0.163),Vector3(0.039 if long else 0.052,0.154 if long else 0.079,0.029),trim,-i*0.51)
	Outfit.stamp(body,d)

static func hat(actor,mount,tint,cap):
	var trim=tint.darkened(0.22)
	form(mount,[[0.31,0.01,0.01,0],[0.32,0.685,0.707,-0.018],[0.375,0.699,0.723,-0.018],
		[0.506,0.675,0.691,-0.018],[0.67,0.57,0.594,-0.018],[0.799,0.402,0.442,-0.018],
		[0.872,0.215,0.236,-0.018],[0.902,0.001,0.001,-0.018]],tint)
	if cap:
		actor.ball(mount,Vector3(0,0.344,0.543),Vector3(0.626,0.039,0.446),trim,-0.01)
		actor.ball(mount,Vector3(0,0.897,0),Vector3(0.071,0.045,0.071),trim)
		actor.ball(mount,Vector3(0,0.555,0.656),Vector3(0.105,0.111,0.025),Color.WHITE).rotation.x=-0.52
		actor.ball(mount,Vector3(0,0.565,0.685),Vector3(0.057,0.059,0.016),tint).rotation.x=-0.52
	else:
		form(mount,[[0.277,0.658,0.667,-0.018],[0.29,0.729,0.748,-0.018],[0.32,0.742,0.755,-0.018],
			[0.481,0.719,0.729,-0.018],[0.512,0.698,0.713,-0.018],[0.51,0.645,0.654,-0.018]],trim)
		actor.ball(mount,Vector3(0,0.954,-0.075),Vector3.ONE*0.155,Color("fff6e1"))
