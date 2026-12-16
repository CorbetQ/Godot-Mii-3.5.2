extends RefCounted

# Head-local patterns. Bake the curved panels, piping and embroidery into
# one indexed mesh per finish and dye. Instances reuse the same geometry.
const Palette=preload("res://scripts/palette.gd")
const F=Palette.Finish
enum {BASE, EDGE, SHADE, LIGHT, GOLD, INK, PINK, PEARL, LEAF, GLASS}
const SIDES=[-1,1]
const LABELS=["Tissu","Garniture","Ombre","Passepoil","Laiton","Encre","Rose","Ivoire","Feuillage","Verre"]
# Automatic pair for each cut, used only when there is no custom dye.
const SWATCHES=[["36539e","ffffff"],["e1a34b","d44045"],["d42d54","ffcca3"],["a2654d","ffe7c2"],
	["385073","ffac80"],["915537","ffca56"],["218ba6","fff8db"],["e53253","fff6d8"],["efad34","0a9899"],
	["e36a8e","fff3d4"],["fdeada","ff8a9b"],["483590","d9a137"],["3dcab1","ffdf67"],["415699","4ac1df"],
	["de3156","f5b155"],["ca3147","fff0cd"],["3e879e","ffd887"]]
static var library={}
var batches={}
var counts={}
var frame=Transform3D.IDENTITY

static func attach(root,id,shell,trim,o):
	if not library.has(id):
		var maker=new()
		maker.pattern(id)
		var parts={}
		for key in maker.batches:
			var st=maker.batches[key]
			st.generate_normals()
			parts[key]=st.commit()
		library[id]=parts
	var colors=[shell,trim,shell.darkened(0.26),shell.lightened(0.24),Color("ffbf43"),Color("282238"),
		Color("ff8996"),Color("fff4df"),Color("3b9671"),Color("244968")]
	for key in library[id]:
		var m=MeshInstance3D.new()
		m.name=LABELS[key.x]
		m.mesh=library[id][key]
		m.material_override=Palette.paint(colors[key.x],key.y)
		root.add_child(m,true)
	var parent=root.get_parent()
	if parent.get_child_count()>0 and "mount_profile" in parent.get_child(0):
		var profile=parent.get_child(0).mount_profile
		if profile: Fit.bind(root,id,profile,parent.get_child(0))
	fit(root,o)

const Fit=preload("res://scripts/head_fit.gd")
static func fit(root,o):
	Fit.apply(root,o)

func batch(color,finish):
	var key=Vector2i(color,finish)
	if not batches.has(key):
		var st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key]=st
	return batches[key]

# Stitch two consecutive loops. The seam shares the first vertex, so the
# interpolated normal is continuous even at the back of a curved brim.
func ring(st,points,first):
	var count=points.size()
	var start=counts.get(st,0)
	counts[st]=start+count
	for v in points: st.add_vertex(frame*v)
	if first: return
	for j in count:
		var a=start+j
		var b=start+(j+1)%count
		for i in [a-count,a,b,b,b-count,a-count]: st.add_index(i)

# Sections run from the bottom rim towards the top. Optional offsets
# shift the centre of each oval to drape the wool to one side.
func loft(rows,color=BASE,finish=F.COTTON,count=36,curve=0.0):
	var st=batch(color,finish)
	for j in rows.size():
		var q=rows[j]
		var path=PackedVector3Array()
		for i in count:
			var t=TAU*i/count
			var x=q[1]*sin(t)
			var z=q[2]*cos(t)
			var y=q[0]+curve*(x*x-0.7*z*z)
			if q.size()>3: z+=q[3]
			if q.size()>4: x+=q[4]
			path.append(Vector3(x,y,z))
		ring(st,path,j==0)

func oval(p,r,c,finish=F.COTTON,roll=0.0,n=14):
	var st=batch(c,finish)
	var rot=Basis(Vector3.BACK,roll)
	var steps=n/2
	for j in steps+1:
		var u=PI*(j/float(steps)-0.5)
		var path=PackedVector3Array()
		var k=maxf(0.002,cos(u))
		for i in n:
			var t=TAU*i/n
			path.append(p+rot*(r*Vector3(k*sin(t),sin(u),k*cos(t))))
		ring(st,path,j==0)

func cord(points,r,c,finish=F.COTTON):
	var st=batch(c,finish)
	var axis=Vector3.BACK
	for i in points.size():
		var tangent=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		if absf(axis.dot(tangent))>0.98: axis=Vector3.UP
		var side=axis.cross(tangent).normalized()
		axis=tangent.cross(side)
		var path=PackedVector3Array()
		for j in 8:
			var a=j*TAU/8
			path.append(points[i]+(axis*cos(a)+side*sin(a))*r)
		ring(st,path,i==0)

func band(y,height,r,c,finish=F.COTTON,curve=0.0):
	loft([[y,r-0.035,r-0.01],[y,r,r+0.025],[y+0.012,r+0.009,r+0.034],
		[y+height-0.012,r+0.009,r+0.034],[y+height,r,r+0.025],[y+height,r-0.04,r-0.015]],c,finish,36,curve)

func dome(finish):
	loft([[0.30,0.61,0.63],[0.31,0.72,0.74],[0.35,0.735,0.76],[0.47,0.713,0.74],
		[0.60,0.664,0.69],[0.72,0.576,0.60],[0.81,0.454,0.48],[0.875,0.31,0.33],
		[0.905,0.163,0.18],[0.914,0.001,0.001]],BASE,finish)

func rosette(p,r,c):
	for i in 6:
		var a=i*TAU/6
		oval(p+Vector3(sin(a),cos(a),0)*r*0.55,Vector3(0.31,0.5,0.21)*r,c,F.COTTON,-a,10)
	oval(p+Vector3(0,0,r*0.20),Vector3(0.38,0.38,0.25)*r,GOLD,F.METAL)

func star(p,r,c):
	var st=batch(c,F.METAL)
	for j in 4:
		var path=PackedVector3Array()
		for i in 10:
			var t=TAU*i/10
			var k=r*(1.0 if i%2==0 else 0.53)*[0.03,1.0,0.93,0.025][j]
			path.append(p+Vector3(-k*sin(t),k*cos(t),r*[-0.14,0.0,0.16,0.42][j]))
		ring(st,path,j==0)

func pattern(id):
	match id:
		1: boater()
		2: beret()
		3,4: knit_animal(id==3)
		5: aviator()
		6: bucket()
		7: ribbon()
		8: diadem()
		9: wreath()
		10: bunny()
		11: magician()
		12: earrings()
		13: headphones()
		14: clip()
		15: baseball()
		16: beanie()

func boater():
	loft([[0.395,0.56,0.60],[0.39,0.709,0.737],[0.50,0.706,0.731],[0.756,0.659,0.689],
		[0.791,0.646,0.675],[0.815,0.588,0.621],[0.815,0.553,0.581],[0.80,0.52,0.55],[0.80,0.001,0.001]])
	loft([[0.35,0.57,0.61],[0.34,0.937,0.965],[0.352,0.966,0.994],[0.379,0.967,0.995],
		[0.395,0.949,0.98],[0.402,0.626,0.653]],BASE,F.COTTON,48,0.047)
	band(0.403,0.153,0.714,EDGE)
	band(0.564,0.029,0.696,LIGHT)
	frame=Transform3D(Basis(Vector3.UP,-0.77),Vector3(0,0,0))
	rosette(Vector3(0,0.483,0.754),0.132,PEARL)

func beret():
	band(0.328,0.088,0.692,SHADE,F.LEATHER)
	loft([[0.389,0.64,0.67],[0.402,0.721,0.746],[0.44,0.783,0.779,0,-0.028],
		[0.51,0.832,0.804,0,-0.062],[0.594,0.816,0.796,0,-0.101],[0.686,0.76,0.74,0,-0.123],
		[0.778,0.658,0.65,0,-0.156],[0.84,0.52,0.54,0,-0.19],[0.892,0.319,0.35,0,-0.213],
		[0.91,0.001,0.001,0,-0.215]],BASE,F.WOOL,44)
	oval(Vector3(-0.233,0.929,0),Vector3(0.042,0.075,0.044),SHADE,F.WOOL,0.37)
	frame=Transform3D(Basis(Vector3.UP,0.57),Vector3(0,0,0))
	oval(Vector3(0,0.553,0.748),Vector3(0.116,0.112,0.031),EDGE)
	star(Vector3(0,0.554,0.78),0.084,GOLD)

func knit_animal(bear):
	dome(F.WOOL)
	band(0.291,0.118,0.739,BASE,F.WOOL,0.038)
	band(0.309,0.029,0.752,EDGE,F.WOOL,0.038)
	for side in SIDES:
		frame=Transform3D(Basis(Vector3.BACK,-side*0.36),Vector3(side*0.46,0.76,0.01))
		if bear:
			oval(Vector3.ZERO,Vector3(0.206,0.197,0.119),BASE,F.WOOL,0,20)
			oval(Vector3(0,0.014,0.091),Vector3(0.127,0.123,0.049),EDGE,F.WOOL)
		else:
			loft([[-0.13,0.22,0.15],[-0.02,0.203,0.136],[0.223,0.078,0.065],[0.273,0.044,0.041],[0.288,0.001,0.001]],BASE,F.WOOL,18)
			loft([[-0.03,0.135,0.03,0.094],[-0.012,0.126,0.03,0.107],[0.195,0.023,0.016,0.074],
				[0.21,0.001,0.001,0.068]],PINK,F.WOOL,16)
		frame=Transform3D.IDENTITY
		oval(Vector3(side*0.187,0.572,0.654),Vector3(0.031,0.046,0.027),INK)
		oval(Vector3(side*0.188-0.007,0.588,0.677),Vector3.ONE*0.009,PEARL,F.COTTON,0,8)
		if not bear:
			for j in 2:
				cord([Vector3(side*0.266,0.505-j*0.045,0.683),Vector3(side*0.365,0.528-j*0.068,0.622)],0.011,EDGE)
	if bear: oval(Vector3(0,0.506,0.72),Vector3(0.141,0.095,0.06),EDGE,F.WOOL)
	var z=0.779 if bear else 0.728
	oval(Vector3(0,0.537,z),Vector3(0.051,0.029,0.025),INK if bear else PINK)
	for side in SIDES:
		cord([Vector3(0,0.531,z),Vector3(0,0.497,z+0.006),Vector3(side*0.034,0.476,z+0.006),Vector3(side*0.068,0.493,z)],0.009,INK)

func aviator():
	dome(F.LEATHER)
	band(0.423,0.116,0.728,SHADE,F.LEATHER)
	band(0.299,0.062,0.735,EDGE,F.WOOL)
	cord([Vector3(-0.15,0.572,0.79),Vector3(0,0.603,0.806),Vector3(0.15,0.572,0.79)],0.031,GOLD,F.METAL)
	for i in SIDES:
		oval(Vector3(i*0.672,0.186,0),Vector3(0.106,0.322,0.265),BASE,F.LEATHER)
		oval(Vector3(i*0.743,0.106,0),Vector3(0.059,0.207,0.197),EDGE,F.WOOL)
		oval(Vector3(i*0.797,0.104,0),Vector3(0.021,0.061,0.063),GOLD,F.METAL)
		frame=Transform3D(Basis(Vector3.UP,i*0.32)*Basis(Vector3.RIGHT,-0.39),Vector3(i*0.236,0.538,0.681))
		oval(Vector3.ZERO,Vector3(0.238,0.232,0.118),SHADE,F.LEATHER,0,24)
		oval(Vector3(0,0,0.076),Vector3(0.213,0.212,0.092),GOLD,F.METAL,0,26)
		oval(Vector3(0,0,0.134),Vector3(0.168,0.168,0.065),GLASS,F.METAL,0,24)
		oval(Vector3(-0.063,0.063,0.188),Vector3(0.067,0.021,0.011),PEARL,F.METAL,0.61)
		oval(Vector3(0.085,-0.059,0.184),Vector3.ONE*0.015,EDGE,F.METAL)
		frame=Transform3D.IDENTITY

func bucket():
	loft([[0.414,0.596,0.634],[0.43,0.718,0.743],[0.55,0.7,0.723],[0.763,0.605,0.639],
		[0.823,0.556,0.582],[0.85,0.449,0.5],[0.857,0.002,0.002]],BASE,F.DENIM)
	loft([[0.42,0.634,0.65],[0.245,0.886,0.922],[0.247,0.913,0.943],[0.272,0.91,0.936],
		[0.39,0.756,0.785],[0.455,0.711,0.741],[0.46,0.61,0.63]],BASE,F.DENIM,48,-0.037)
	loft([[0.257,0.91,0.939],[0.268,0.924,0.948],[0.298,0.89,0.918],[0.297,0.87,0.899]],EDGE,F.DENIM,48,-0.037)
	band(0.44,0.047,0.717,SHADE,F.DENIM)
	frame=Transform3D(Basis(Vector3.UP,-0.62),Vector3.ZERO)
	rosette(Vector3(0,0.531,0.743),0.147,EDGE)

func headband(c,finish=F.COTTON):
	var path=PackedVector3Array()
	for i in 41:
		var t=(i-20)*PI/39
		var u=cos(t)
		var x=0.53+0.186*u
		var y=0.144+0.66*u
		if finish==F.LEATHER:
			# Curve out over the temple, then back in towards the cushion.
			x=0.646+0.091*u+0.045*sin(PI*u)
			y+=0.03*u-0.01*u*u
		path.append(Vector3(x*sin(t),y,0.045))
	cord(path,0.027 if finish==F.LEATHER else 0.038,c,finish)

func ribbon():
	headband(EDGE)
	# Fabric bridge over the band, under the central knot.
	cord([Vector3(0,0.79,0.045),Vector3(0,0.787,0.173),Vector3(0,0.733,0.342),Vector3(0,0.721,0.432)],0.064,BASE)
	for side in SIDES:
		frame=Transform3D(Basis(Vector3.RIGHT,-0.48)*Basis(Vector3.BACK,-side*1.28),Vector3(0,0.757,0.372))
		loft([[0.02,0.077,0.056],[0.126,0.129,0.072],[0.297,0.211,0.105],[0.373,0.194,0.096],
			[0.414,0.134,0.073],[0.438,0.001,0.001]],BASE,F.COTTON,22)
		oval(Vector3(0,0.234,0.096),Vector3(0.038,0.112,0.012),SHADE)
		oval(Vector3(side*0.064,0.215,0.084),Vector3(0.017,0.12,0.017),LIGHT)
		frame=Transform3D.IDENTITY
		oval(Vector3(0.187*side,0.675,0.48),Vector3(0.175,0.069,0.05),BASE,F.COTTON,-side*0.45)
	oval(Vector3(0,0.758,0.456),Vector3(0.102,0.139,0.104),EDGE)
	oval(Vector3(0,0.765,0.554),Vector3(0.044,0.042,0.022),GOLD,F.METAL)

func diadem():
	# One curved wall, rolled rim and a row of alternating points.
	var st=batch(BASE,F.METAL)
	for j in 6:
		var path=PackedVector3Array()
		for i in 80:
			var t=TAU*i/80
			var tip=pow(1.0-absf((i+5)%10-5)/5.0,1.52)
			var r=[0.485,0.55,0.568,0.569,0.525,0.485][j]+(tip*0.041 if j in [3,4] else 0.0)
			var h=[0.549,0.548,0.658,0.752,0.752,0.549][j]+(tip*(0.181+0.04*cos(4*t)) if j in [3,4] else 0.0)
			path.append(Vector3(r*sin(t),h,r*cos(t)))
		ring(st,path,j==0)
	for y in [0.552,0.628]: band(y,0.031,0.558,GOLD,F.METAL)
	for i in 8:
		frame=Transform3D(Basis(Vector3.UP,i*TAU/8),Vector3.ZERO)
		oval(Vector3(0,0.929+0.04*cos(i*PI),0.589),Vector3.ONE*0.047,GOLD,F.METAL)
		oval(Vector3(0,0.743,0.575),Vector3(0.087,0.103,0.044),GOLD,F.METAL)
		oval(Vector3(0,0.743,0.604),Vector3(0.067,0.082,0.04),EDGE if i%2==0 else PEARL,F.METAL)
		oval(Vector3(-0.017,0.775,0.641),Vector3.ONE*0.014,PEARL,F.METAL,0,8)

func wreath():
	band(0.474,0.058,0.637,LEAF)
	for i in 16:
		frame=Transform3D(Basis(Vector3.UP,i*TAU/16)*Basis(Vector3.RIGHT,-0.47),Vector3(0,0.185,0))
		oval(Vector3(0.123,0.077,0.775),Vector3(0.063,0.148,0.022),LEAF,F.COTTON,-0.84,10)
		rosette(Vector3(0,0.014,0.791),0.154 if i%2==0 else 0.103,BASE if i%2==0 else EDGE)

func bunny():
	headband(BASE,F.WOOL)
	cord([Vector3(0.236,0.726,0.044),Vector3(0.268,0.73,0.178),Vector3(0.275,0.753,0.289)],0.033,BASE,F.WOOL)
	for i in SIDES:
		frame=Transform3D(Basis(Vector3.BACK,-i*0.235),Vector3(i*0.226,0.709,0.042))
		var bend=-0.108 if i>0 else 0.0
		loft([[-0.101,0.086,0.071],[0.1,0.115,0.08],[0.32,0.137,0.102],[0.498,0.12,0.088,0,bend*0.3],
			[0.589,0.076,0.066,0.034,bend*0.72],[0.621,0.041,0.039,0.048,bend],[0.627,0.002,0.002,0.05,bend]],BASE,F.WOOL,24)
		oval(Vector3(bend*0.18,0.291,0.087),Vector3(0.076,0.253,0.032),EDGE,F.WOOL,-bend*1.1)
		frame=Transform3D.IDENTITY
	rosette(Vector3(0.275,0.771,0.29),0.121,EDGE)

func magician():
	loft([[0.365,0.61,0.633],[0.38,0.726,0.752],[0.58,0.695,0.726],[0.966,0.716,0.734],
		[1.037,0.749,0.768],[1.067,0.737,0.756],[1.082,0.673,0.693],[1.069,0.611,0.63],[1.069,0.001,0.001]])
	loft([[0.345,0.57,0.591],[0.333,0.879,0.89],[0.345,0.915,0.932],[0.379,0.913,0.932],
		[0.397,0.865,0.88],[0.398,0.594,0.62]],BASE,F.COTTON,44,0.081)
	band(0.402,0.16,0.724,EDGE)
	band(0.563,0.029,0.709,GOLD,F.METAL)
	frame=Transform3D(Basis(Vector3.UP,-0.46),Vector3.ZERO)
	star(Vector3(0,0.493,0.762),0.145,GOLD)

func earrings():
	for i in SIDES:
		oval(Vector3(i*0.568,-0.151,0.154),Vector3(0.055,0.055,0.038),GOLD,F.METAL)
		oval(Vector3(i*0.568,-0.151,0.189),Vector3(0.037,0.037,0.02),EDGE,F.METAL)
		cord([Vector3(i*0.568,-0.176,0.15),Vector3(i*0.593,-0.259,0.153)],0.014,GOLD,F.METAL)
		oval(Vector3(i*0.593,-0.274,0.158),Vector3(0.067,0.079,0.061),BASE,F.METAL)
		oval(Vector3(i*0.593-0.017,-0.244,0.211),Vector3.ONE*0.015,PEARL,F.METAL,0,8)

func headphones():
	headband(BASE,F.LEATHER)
	for i in SIDES:
		frame=Transform3D(Basis(Vector3.UP,i*PI/2),Vector3.ZERO)
		# Compact pads. Keep the inner contact against the temple while
		# reducing the outer shell and leave the hinge under the headband.
		oval(Vector3(0,0.021,0.613),Vector3(0.158,0.165,0.075),INK,F.LEATHER)
		oval(Vector3(0,0.021,0.656),Vector3(0.144,0.153,0.072),BASE,F.RUBBER,0,20)
		oval(Vector3(0,0.021,0.711),Vector3(0.109,0.112,0.026),EDGE,F.METAL,0,20)
		oval(Vector3(0,0.021,0.73),Vector3(0.086,0.088,0.015),BASE,F.RUBBER)
		star(Vector3(0,0.021,0.748),0.055,EDGE)

func clip():
	frame=Transform3D(Basis(Vector3.UP,0.523)*Basis(Vector3.RIGHT,-0.52)*Basis(Vector3.BACK,-0.41),Vector3(0.379,0.491,0.566))
	oval(Vector3.ZERO,Vector3(0.232,0.047,0.041),GOLD,F.METAL)
	oval(Vector3(0.031,0.005,0.023),Vector3(0.171,0.021,0.029),EDGE)
	rosette(Vector3(-0.109,0.013,0.058),0.139,BASE)
	oval(Vector3(0.131,0.008,0.058),Vector3.ONE*0.034,PEARL,F.METAL)

func baseball():
	dome(F.COTTON)
	band(0.297,0.043,0.728,SHADE)
	# The bill follows a shallow arc. Stitch a piping line along its edge.
	var st=batch(EDGE,F.COTTON)
	for k in 6:
		var path=PackedVector3Array()
		for i in 48:
			var a=TAU*i/48
			var r=[0.01,0.95,1.0,1.0,0.966,0.01][k]
			var x=0.636*sin(a)*r
			var z=0.61+0.453*cos(a)*r
			var y=[0.282,0.282,0.294,0.314,0.33,0.33][k]-0.207*x*x-0.094*(z-0.65)
			path.append(Vector3(x,y,z))
		ring(st,path,k==0)
	var stitching=PackedVector3Array()
	for i in 37:
		var a=(i-18)*PI/36
		var x=0.637*sin(a)
		var z=0.61+0.454*cos(a)
		stitching.append(Vector3(x,0.297-0.207*x*x-0.094*(z-0.65),z))
	cord(stitching,0.008,BASE)
	for i in 6:
		frame=Transform3D(Basis(Vector3.UP,(i+0.5)*TAU/6),Vector3.ZERO)
		cord([Vector3(0,0.322,0.728),Vector3(0,0.476,0.713),Vector3(0,0.602,0.664),
			Vector3(0,0.721,0.576),Vector3(0,0.81,0.454),Vector3(0,0.876,0.31),
			Vector3(0,0.905,0.163),Vector3(0,0.914,0.01)],0.009,SHADE)
	oval(Vector3(0,0.921,0),Vector3(0.081,0.042,0.081),EDGE)
	frame=Transform3D(Basis(Vector3.RIGHT,-0.43),Vector3(0,0.562,0.696))
	oval(Vector3.ZERO,Vector3(0.156,0.153,0.049),PEARL,F.COTTON,0,22)
	star(Vector3(0,0,0.054),0.111,BASE)

func beanie():
	dome(F.WOOL)
	band(0.282,0.181,0.747,BASE,F.WOOL,0.039)
	band(0.309,0.027,0.758,EDGE,F.WOOL,0.039)
	band(0.36,0.026,0.758,EDGE,F.WOOL,0.039)
	oval(Vector3(0,0.98,-0.042),Vector3.ONE*0.139,EDGE,F.WOOL)
	for i in 10:
		var t=i*TAU/10
		oval(Vector3(0.105*sin(t),1+0.042*cos(3*t),0.106*cos(t)-0.046),Vector3.ONE*0.064,EDGE,F.WOOL,0,10)
	frame=Transform3D(Basis(Vector3.UP,-0.58),Vector3.ZERO)
	oval(Vector3(0,0.39,0.808),Vector3(0.111,0.09,0.024),PEARL)
	star(Vector3(0,0.394,0.834),0.068,BASE)
