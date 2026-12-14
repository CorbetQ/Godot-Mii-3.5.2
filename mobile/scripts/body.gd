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
	[0.446,0.001,0.001,0],[0.447,0.218,0.157,0],[0.458,0.245,0.17,0],
	[0.481,0.247,0.172,0],[0.61,0.229,0.165,0],[0.77,0.221,0.164,0],
	[0.861,0.232,0.169,0],[0.904,0.223,0.164,0],[0.94,0.199,0.151,0],
	[0.967,0.149,0.137,0],[0.98,0.09,0.1,0],[0.98,0.001,0.001,0]]
const SLEEVE=[
	[-0.41,0.001,0.001,0],[-0.409,0.071,0.073,0],[-0.39,0.084,0.085,0],
	[-0.21,0.083,0.086,0],[-0.063,0.086,0.092,0],[-0.007,0.094,0.099,0],
	[0.035,0.088,0.092,0],[0.066,0.071,0.078,0],[0.084,0.043,0.051,0],[0.092,0.001,0.001,0]]
const TROUSER=[
	[0.107,0.001,0.001,0],[0.109,0.085,0.094,0],[0.125,0.095,0.101,0],
	[0.331,0.099,0.115,0],[0.44,0.119,0.144,0],[0.49,0.11,0.134,0],[0.51,0.001,0.001,0]]
const SHOE=[
	[0.023,0.001,0.001,0.04],[0.024,0.111,0.166,0.04],[0.04,0.124,0.18,0.04],
	[0.074,0.122,0.179,0.04],[0.103,0.111,0.165,0.034],[0.134,0.091,0.112,0],[0.15,0.001,0.001,0]]
const SOLE=[[0,0.001,0.001,0.04],[0.003,0.113,0.17,0.04],[0.014,0.125,0.182,0.04],[0.036,0.125,0.18,0.04],[0.04,0.001,0.001,0.04]]
const Outfit=preload("res://scripts/outfit.gd")
static func band(parent,y,height,rx,rz,tint,x=0.0):
	form(parent,[[y,rx,rz,0],[y+height,rx,rz,0]],tint,x)

static func legs(actor,body,d,skin,pants,trim):
	var cut=int(d.outfit.cut)
	for i in [-1,1]:
		var x=i*0.117
		if cut in [1,2,4,5]:
			form(body,[[0.10,0.073,0.084,0],[0.20,0.08,0.091,0],[0.36,0.087,0.10,0]],skin,x)
			var hem=[0,0.323,0.32,0,0.232,0.32][cut]
			if cut in [1,4]:
				form(body,[[hem,0.09,0.095,0],[hem,0.117,0.13,0],[0.44,0.119,0.144,0],[0.51,0.1,0.11,0]],pants,x)
				band(body,hem,0.025,0.118,0.132,trim,x)
			band(body,0.10,0.087,0.085,0.111,Color("faf6ef"),x)
		else:
			form(body,TROUSER,pants,x).rotation.z=i*0.016
			if cut==3:
				actor.ball(body,Vector3(x+i*0.055,0.285,0.098),Vector3(0.021,0.163,0.029),trim,i*-0.045)
				band(body,0.12,0.041,0.101,0.11,trim,x)
	if cut in [2,5]:
		var pleats=0.045 if cut==5 else 0.0
		form(body,[[0.242,0.01,0.01,0],[0.244,0.297,0.196,0],[0.26,0.304,0.20,0],
			[0.446,0.232,0.162,0],[0.48,0.214,0.151,0]],pants,0,0,0,pleats)
		form(body,[[0.254,0.307,0.204,0],[0.277,0.302,0.201,0]],trim,0,0,0,pleats)

static func shoes(actor,body,d,feet,trim):
	var kind=int(d.outfit.shoe)
	for i in [-1,1]:
		var shoe=Node3D.new()
		body.add_child(shoe)
		shoe.position.x=i*0.128
		shoe.rotation.y=i*0.13
		var sole=feet.lightened(0.17) if kind==0 else (Color("343343") if kind in [2,4] else trim)
		form(shoe,SHOE,feet)
		form(shoe,SOLE,sole)
		if kind in [2,4]:
			var h=0.29 if kind==2 else 0.194
			form(shoe,[[0.068,0.118,0.136,0],[0.14,0.109,0.121,0],[h,0.116,0.132,0]],feet)
			band(shoe,h-0.034,0.035,0.12,0.134,trim)
		if kind in [1,3,5]:
			for j in 2:
				actor.ball(shoe,Vector3(0,0.124-j*0.016,0.087+j*0.049),Vector3(0.07,0.012,0.017),trim)
			if kind==3:
				actor.ball(shoe,Vector3(0,0.054,0.153),Vector3(0.104,0.045,0.072),trim)
			if kind==5:
				actor.ball(shoe,Vector3(i*0.105,0.072,0.04),Vector3(0.022,0.024,0.119),trim).rotation.x=0.19
				actor.ball(shoe,Vector3(0,0.06,0.205),Vector3(0.074,0.032,0.021),trim)

static func make(actor,body,d,skin,shirt):
	var trim=Color(d.outfit.trim)
	legs(actor,body,d,skin,Color(d.outfit.pants),trim)
	shoes(actor,body,d,Color(d.outfit.feet),trim)
	for i in [-1,1]:
		var arm=Node3D.new()
		body.add_child(arm)
		arm.position=Vector3(0.208*i,0.86,0)
		arm.rotation.z=i*([0.245,2.1 if i==1 else 0.245,2.05,1.34][int(d.pose)])
		arm.rotation.x=-0.08
		actor.arms.append(arm)
		if d.shirt in [2,5]:
			form(arm,SLEEVE,skin,0,-0.09).scale=Vector3(0.83,0.86,0.83)
			form(arm,SLEEVE,shirt).scale=Vector3(1.15,0.47,1.15)
			band(arm,-0.196,0.029,0.098,0.102,trim)
		else:
			form(arm,SLEEVE,trim if d.shirt==4 else shirt)
			band(arm,-0.415,0.047,0.086,0.088,shirt if d.shirt==4 else shirt.darkened(0.12))
		actor.ball(arm,Vector3(0,-0.477,0),Vector3(0.089,0.097,0.094),skin)
		actor.ball(arm,Vector3(-0.049*i,-0.47,0.054),Vector3(0.046,0.055,0.05),skin)
	form(body,TOP,shirt)
	form(body,[[0.952,0.153,0.137,0],[0.971,0.148,0.137,0],[0.992,0.112,0.107,0],[0.995,0.09,0.09,0]],trim if d.shirt>=4 else shirt.darkened(0.16))
	form(body,[[0.985,0.101,0.099,0],[1.14,0.103,0.103,0]],skin).name="Neck"
	if d.shirt==1:
		for y in [0.55,0.66,0.77]:
			band(body,y,0.048,0.238,0.17,trim)
	if d.shirt==2:
		for i in [-1,1]: actor.ball(body,Vector3(0.065*i,0.904,0.145),Vector3(0.052,0.08,0.03),trim,-i*0.45)
	if d.shirt==3:
		var factor=1.0 if d.outfit.art=="" else 0.45
		for i in [-1,1]: actor.ball(body,Vector3(0.035*i*factor,0.74 if factor==1.0 else 0.91,0.165),Vector3(0.047,0.075,0.016)*factor,trim,-i*0.65)
	if d.shirt==4:
		band(body,0.461,0.045,0.248,0.174,trim)
		actor.ball(body,Vector3(0,0.718,0.166),Vector3(0.014,0.253,0.008),trim)
		for j in 4: actor.ball(body,Vector3(-0.035,0.584+j*0.092,0.166),Vector3.ONE*0.012,trim)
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
