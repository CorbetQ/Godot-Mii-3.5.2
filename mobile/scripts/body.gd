extends RefCounted
# Elliptical sections around a vertical axis. Each ring defines height,
# half-width, depth and the forward offset of its center.
static var cache={}
static func form(parent,profile,color,x=0.0,y=0.0,z=0.0):
	var key=hash(profile)
	if not cache.has(key):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var count=32
		for k in profile.size():
			var ring=profile[k]
			for i in count:
				var a=i*TAU/count
				st.add_vertex(Vector3(sin(a)*ring[1],ring[0],cos(a)*ring[2])+Vector3(0,0,ring[3]))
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
static func make(actor,body,d,skin,shirt):
	var ink=Color("2a3446")
	var pants=Color("414959")
	for i in [-1,1]:
		form(body,TROUSER,pants,i*0.117).rotation.z=i*0.016
		form(body,SHOE,ink,i*0.135).rotation.y=i*0.11
		form(body,SOLE,ink.lightened(0.17),i*0.135).rotation.y=i*0.11
		var arm=Node3D.new()
		body.add_child(arm)
		arm.position=Vector3(0.208*i,0.86,0)
		arm.rotation.z=i*([0.245,2.1 if i==1 else 0.245,2.05,1.34][int(d.pose)])
		arm.rotation.x=-0.08
		actor.arms.append(arm)
		form(arm,SLEEVE,shirt)
		form(arm,[[-0.417,0.075,0.075,0],[-0.405,0.085,0.086,0],[-0.37,0.085,0.086,0]],shirt.darkened(0.1))
		actor.ball(arm,Vector3(0,-0.477,0),Vector3(0.089,0.097,0.094),skin)
		actor.ball(arm,Vector3(-0.049*i,-0.47,0.054),Vector3(0.046,0.055,0.05),skin)
	form(body,TOP,shirt)
	form(body,[[0.952,0.153,0.137,0],[0.971,0.148,0.137,0],[0.992,0.112,0.107,0],[0.995,0.09,0.09,0]],shirt.darkened(0.16))
	form(body,[[0.985,0.101,0.099,0],[1.14,0.103,0.103,0]],skin)
	if d.shirt==1:
		for y in [0.55,0.66,0.77]:
			form(body,[[y,0.238,0.17,0],[y+0.05,0.235,0.17,0]],Color.WHITE)
	if d.shirt==2:
		for i in [-1,1]: actor.ball(body,Vector3(0.065*i,0.904,0.145),Vector3(0.052,0.08,0.03),Color.WHITE,-i*0.45)
	if d.shirt==3:
		for i in [-1,1]: actor.ball(body,Vector3(0.035*i,0.74,0.164),Vector3(0.047,0.075,0.016),Color.WHITE,-i*0.65)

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
