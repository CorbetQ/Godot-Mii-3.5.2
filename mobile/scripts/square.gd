extends "res://scripts/diorama.gd"
# World units, independent of the framing of the photo sets.
const CREAM="fff0ce"
const STEEL="344765"
const SPARK="ffdb79"
const WATER="33cdeb"
const CENTRE=Vector3(0,1.34,-1.45)
const EYE=Vector3(0,5.15,10.8)
var cam
var paint_town
var night
var season


var radius=4.75
var length_z=5.1

func construct(view,light,quarter,slots=[]):
	for at in slots:
		radius=maxf(radius,absf(at.x)+1.98)
		length_z=maxf(length_z,at.z+2.8)
	stage=view
	landscape=true
	season=quarter
	night=[0.0,0.27,0.78][light]
	rng.seed=1234
	cam=view.vp.get_child(0)
	cam.projection=Camera3D.PROJECTION_PERSPECTIVE
	cam.fov=43
	cam.far=235
	cam.position=EYE
	cam.look_at(CENTRE)
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color(["70cefa","ffcb9c","4656a0"][light])
	view.vp.transparent_bg=false
	var sun=view.vp.get_child(1)
	sun.rotation_degrees=Vector3(-43,-32,0)
	sun.shadow_enabled=true
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=29
	sun.shadow_opacity=0.84
	sun.shadow_normal_bias=0.83
	sun.shadow_bias=0.031
	view.vp.get_child(2).rotation_degrees=Vector3(-13,167,0)
	view.vp.get_child(1).light_color=Color(["fff5ec","ffce97","ffe4b9"][light])
	# Small, shared primitives for everything from cobbles to rooftops.
	var orb=SphereMesh.new()
	orb.radius=1
	orb.height=2
	orb.radial_segments=12
	orb.rings=6
	primitives.ball=orb
	# Small blossoms, bolts and foliage are instanced separately. Keep the
	# curved silhouette of the fountain, lamps and large tree crowns.
	for entry in [["petal",6,2],["bud",8,3]]:
		var small=SphereMesh.new()
		small.radius=1
		small.height=2
		small.radial_segments=entry[1]
		small.rings=entry[2]
		primitives[entry[0]]=small
	for j in 17:
		ball(Vector3(-32+j*4,0,-22-randf2(0,4)),Vector3(6,randf2(7,11),5),"86babe" if j%2==0 else "6ca6bb")
		ball(Vector3(-26+j*3,randf2(10,12),-21),Vector3(randf2(1.5,4),0.83,1.3),"edefff")
	pavement()
	var extent=maxi(4,ceili(radius/4.15)+1)
	for x in range(-extent,extent+1): shopfront(Vector3(x*4.15,0,-10.7+minf(4,abs(x))*0.45),x)
	if radius>9:
		for z in range(13,int(length_z-2),17):
			for side in [-1,1]:
				for x in range(8,int(radius)-1,14):
					var pt=Vector3(x*side,0,z)
					planter(pt)
					bench(pt+Vector3(side*2.3,0,-0.42))
					lamp(pt+Vector3(side*0.91,0,0))
	if radius>9:
		# A final promenade frames the foreground when the camera rises.
		var border=length_z+1.6
		for side in [-1,1]:
			box(Vector3(side*(radius+6),-0.017,border*0.48),Vector3(10,0.06,border+12),"82c36d")
			box(Vector3(side*(radius+1.52),0.018,border*0.48),Vector3(0.7,0.055,border+12),CREAM)
			for j in range(3,int(radius),5):
				var corner=Vector3(j*side,0,border)
				tree(corner)
				bench(corner+Vector3(side*2.4,0,-0.75))
				planter(corner+Vector3(side*1.35,0,0.54))
				lamp(corner+Vector3(side*1.38,0,0.55))
				if j+5<radius: garland(corner+UP*3.22,corner+Vector3(side*5,3.22,0))
		box(Vector3(0,-0.061,border+4),Vector3(radius*2+9,0.169,5.51),"7fbb72")
		box(Vector3(0,-0.048,border+4),Vector3(5.1,0.17,6.42),"ffd897")
		for j in range(-int(radius),int(radius),4):
			if abs(j)>3: ball(Vector3(j,0.15,border+2.6),Vector3(2.22,0.55,0.84),"40905e")
	for side in [-1,1]:
		for z in range(-6,ceili(length_z),6):
			if z<6 or z%12==0: shopfront(Vector3(side*(radius+5.25),0,z),side*2+z)
		for z in range(10,ceili(length_z),6):
			tree(Vector3(side*(radius+0.65),0,z))
			lamp(Vector3(side*radius,0,z-2.55))
		if radius>8:
			for x in range(9,int(radius),5):
				tree(Vector3(side*x,0,-5.7))
				bench(Vector3(side*(x-2),0,-4.45))
		for z in [-6.4,1.9,5.1]: tree(Vector3(side*(radius if z>0 else 6.6),0,z))
		bench(Vector3(side*4.5,0,-3.15))
		for z in [-4.6,0.34]:
			var at=Vector3(side*(4.7 if z<0 else radius+0.18),0,z)
			lamp(at)
			planter(at+Vector3(-side*0.68,0,0.15))
		planter(Vector3(side*(radius-1.28),0,length_z-1.55))
		garland(Vector3(side*4.7,3.3,-4.6),Vector3(0,3.54,-8.4))
	fountain(Vector3(0,0,-3.95))
	marketplace()
	flush()
	var paint=ShaderMaterial.new()
	paint_town=paint
	paint.shader=preload("res://scripts/town.gdshader")
	paint.set_shader_parameter("night",night)
	for node in get_children():
		if node is MultiMeshInstance3D:
			node.material_override=paint
			if node.multimesh.mesh==primitives.petal: node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for a in stage.actors:
		var shadow=MeshInstance3D.new()
		shadow.mesh=PlaneMesh.new()
		shadow.mesh.size=Vector2(1.48,1.04)
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat=ShaderMaterial.new()
		mat.shader=preload("res://scripts/footprint.gdshader")
		shadow.material_override=mat
		shadow.scale=a.scale
		add_child(shadow)
		cast_shadows.append(shadow)

func pavement():
	box(Vector3(0,-0.23,29),Vector3(130,0.25,112),"d79977")
	if radius>4.75:
		box(Vector3(0,-0.069,34),Vector3(120,0.13,94),"f9d4a3")
		for x in range(-int(radius/8),int(radius/8)+1):
			for z in range(7,int(length_z),17):
				ring(Vector3(x*8.0,0.004,z),2.88,0.065,CREAM)
				ring(Vector3(x*8.0,0.004,z),2.67,0.029,"de8b65")
		for x in [-radius+0.22,radius-0.22]:
			box(Vector3(x,0.008,length_z/2),Vector3(0.18,0.018,length_z+6),CREAM)
	var tiles=["f6cf9f","ffe0b6","fad8aa","f5c99c"]
	for x in range(-13,14):
		for z in range(-14,12):
			var at=Vector3((x+0.5*(z%2))*0.88,-0.069,z*0.73)
			box(at,Vector3(0.871,0.132,0.719),tiles[rng.randi()%4] if abs(x)<7 else "d89374")
	for r in [2.77,3.05,3.14]:
		ring(Vector3(0,0.001,0.64),r,0.045 if r<3 else 0.023,"fff2da")
	for i in 28:
		var a=i*TAU/28
		box(Vector3(sin(a)*2.918,0.004,0.64+cos(a)*2.918),Vector3(0.13,0.009,0.13),"e69768",a+PI/4)

func shopfront(p,n):
	var paint=["ff8f7a","55beae","f69957","8195de","ed7398"][posmod(n,5)]
	details(p,n,paint)
	var plaster=["ffce91","ffe7c0","ffb69e","bce3d3"][posmod(n,4)]
	var height=5.1 if n==0 else 3.8+posmod(n,3)*0.41
	box(p+UP*height/2,Vector3(4.09,height,2.96),plaster)
	for y in [0.19,height-0.1,2.3]: box(p+UP*y,Vector3(4.14,0.17,3.1),CREAM)
	for j in 6:
		box(p+UP*(height+0.07+j*0.14),Vector3(4.29,0.17,3.47-0.51*j),paint if j%2==0 else Color(paint).darkened(0.09))
	for i in [-1,0,1]:
		for level in [0,1]:
			var at=p+DEPTH*1.52+Vector3(i*1.27,1.09+level*1.93,0)
			var glass=SPARK if night>0.5 and (i+n+level)%3!=0 else "467995"
			box(at,Vector3(1.03,1.38-level*0.27,0.12),CREAM)
			box(at+DEPTH*0.06,Vector3(0.84,1.22-level*0.27,0.08),glass)
			box(at+DEPTH*0.11,Vector3(0.052,1.24-level*0.27,0.04),CREAM)
			box(at+DEPTH*0.11+UP*0.14,Vector3(0.84,0.057,0.04),CREAM)
	for j in 12:
		var at=p+Vector3(-1.815+j*0.33,2.17,1.81)
		var tint=paint if j%2 else CREAM
		emit_shape("box",at,Vector3(0.33,0.12,0.82),tint,Basis(Vector3.RIGHT,0.35))
		ball(at+Vector3(0,-0.17,0.37),Vector3(0.165,0.18,0.078),tint)
	if n==0:
		var at=p+Vector3(0,4.42,1.68)
		ball(at,Vector3(0.83,0.83,0.17),paint)
		ball(at+DEPTH*0.09,Vector3(0.73,0.73,0.17),CREAM)
		at+=DEPTH*0.27
		var t=Time.get_time_dict_from_system()
		for value in [t.minute/60.0,(t.hour+t.minute/60.0)/12.0]:
			rod(at,at+Vector3(sin(value*TAU),cos(value*TAU),0)*(0.55 if value==t.minute/60.0 else 0.36),0.045,STEEL)
		ball(at,Vector3.ONE*0.09,"ef3248")

func lamp(p):
	glow(p+Vector3(0,2.84,0.295),1.02)
	for s in [-1,1]:
		rod(p+Vector3(s*0.16,2.57,0.14),p+Vector3(s*0.22,3.08,0.14),0.022,STEEL)
		rod(p+Vector3(0,2.46,0),p+Vector3(s*0.18,2.15,0),0.03,"eeb658")
		rod(p+Vector3(s*0.18,2.15,0),p+Vector3(0,1.97,0),0.03,"eeb658")
	for y in [2.57,3.05]: disc(p+UP*y,0.24,0.06,"eeb658")
	disc(p+UP*0.14,0.19,0.28,STEEL)
	rod(p,p+UP*2.7,0.072,STEEL)
	for y in [0.48,2.52,3.18]: disc(p+UP*y,0.13,0.07,"eeb658")
	ball(p+UP*2.84,Vector3(0.24,0.34,0.24),SPARK)
	rod(p+UP*3.04,p+UP*3.28,0.35,STEEL,"cone")
	ball(p+UP*3.31,Vector3.ONE*0.075,SPARK)

func garland(start,end):
	var last=start
	for j in range(1,15):
		var pos=start.lerp(end,j/14.0)-UP*sin(PI*j/14)*0.51
		rod(last,pos,0.018,STEEL)
		var c=["ff667c",SPARK,"46dacf",CREAM][j%4]
		rod(pos,pos-UP*0.29,0.137,c,"cone")
		last=pos

func tree(p):
	disc(p+UP*0.108,1.08,0.216,CREAM)
	disc(p+UP*0.21,0.96,0.08,"65b16c")
	rod(p,p+UP*2.86,0.2,"905646")
	for i in 8:
		var v=Vector3(cos(i*TAU/8),0,sin(i*TAU/8))
		rod(p+UP*1.58,p+UP*2.83+v,0.09,"905646")
		var pos=p+v*0.94+UP*(2.99+randf2(-0.2,0.2))
		var tint=["57b7a3","ff92b1","6acc67","f79243"][season]
		ball(pos,Vector3.ONE*0.89,Color(tint).lightened((i%3)*0.11))
		if season==0: ball(pos+UP*0.49,Vector3(0.85,0.55,0.84),"f5faff")
		ball(p+v*0.64+UP*0.45,Vector3(0.43,0.37,0.42),"64be60")
	ball(p+UP*3.98,Vector3.ONE*1.15,["f5faff","ffbbcd","a8de4d","ffbd46"][season])

func planter(p):
	disc(p+UP*0.26,0.47,0.49,"df7153")
	disc(p+UP*0.51,0.51,0.11,CREAM)
	foliage(p+UP*0.51,0.45)
	for j in 7:
		var at=p+Vector3(0.33*cos(j),0.89+0.16*sin(j*2.6),0.37*sin(j))
		flower(at,0.08,["ff3858","fff6c1","ff954f"][j%3])

func bench(p):
	for side in [-1,1]:
		var rest=p+Vector3(side*1.13,0.69,0)
		rod(rest+DEPTH*0.28,rest-DEPTH*0.32,0.041,STEEL)
		for z in [-0.28,0.28]:
			rod(rest+DEPTH*z,rest+DEPTH*z-UP*0.68,0.042,STEEL)
			ball(rest+DEPTH*z,Vector3.ONE*0.055,"eeb658")
		for y in [0.7,0.92,1.14]: ball(p+Vector3(side*0.92,y,-0.27),Vector3.ONE*0.038,"eeb658")
	for side in [-1,1]:
		var at=p+Vector3(side*0.92,0,0)
		rod(at+DEPTH*0.3,at-DEPTH*0.31+UP*0.56,0.063,STEEL)
		rod(at-DEPTH*0.35,at-DEPTH*0.4+UP*1.12,0.061,STEEL)
	for i in 4:
		box(p+Vector3(0,0.5,i*0.21-0.32),Vector3(2.55,0.109,0.184),"c06437")
		if i<3: box(p+Vector3(0,0.7+i*0.22,-0.37),Vector3(2.55,0.18,0.12),"d67940")

func fountain(p):
	glow(p+Vector3(0,2.5,0.36),0.94)
	for j in 36:
		var angle=TAU*j/36.0
		var point=p+Vector3(sin(angle),0,cos(angle))*1.898
		box(point+UP*0.502,Vector3(0.31,0.10,0.29),"ffe7bd" if j%2==0 else "ffda9d",angle)
		box(point+UP*0.22,Vector3(0.205,0.21,0.12),"35aac6",angle)
	ring(p+UP*0.076,1.97,0.089,"a27354")
	ring(p+UP*0.322,1.93,0.042,"eeb658")
	disc(p+UP*0.21,1.93,0.42,"f1c99d")
	disc(p+UP*0.435,1.98,0.14,CREAM)
	disc(p+UP*0.51,1.79,0.04,WATER)
	for j in 2:
		var at=p+UP*(0.6+j*0.82)
		disc(at+UP*0.21,0.28-j*0.14,0.91,CREAM)
		disc(at+UP*0.73,1.01-j*0.52,0.16,CREAM)
		disc(at+UP*0.82,0.96-j*0.52,0.057,WATER)
		for i in 8:
			var dir=Vector3(cos(i*TAU/8),0,sin(i*TAU/8))
			var origin=at+UP*0.82+dir*(0.86-j*0.5)
			for k in 6:
				var t=k/6.0
				var next=(k+1)/6.0
				rod(origin+dir*t*0.48-UP*t*t*0.9,origin+dir*next*0.48-UP*next*next*0.9,0.042,"7bebff")
			ball(origin+dir*0.48-UP*0.86,Vector3(0.139,0.08,0.132),"edfcff")
	ball(p+UP*2.49,Vector3.ONE*0.28,SPARK)
	ring(p+UP*2.49,0.46,0.046,SPARK,Vector3(PI/2,0,0))

# The otherwise unused instance alpha is a compact material index. This
# keeps the town batched by mesh instead of issuing a draw per shop or tile.
func emit_shape(kind,at,scale3,c,rot=Basis.IDENTITY):
	if kind=="ball":
		var extent=scale3[scale3.max_axis_index()]
		if extent<0.115: kind="petal"
		elif extent<0.32: kind="bud"
	var tag=0
	if c is String:
		if c in ["c06437","d67940","905646","8d4a2d","bd683f"]: tag=2
		elif c in [STEEL,"eeb658","a35825","a27354"]: tag=3
		elif c=="467995": tag=4
		elif c==SPARK: tag=5
		elif c in [WATER,"7bebff","edfcff"]: tag=6
	if is_equal_approx(at.y,-0.069): tag=1
	var dye=Color(c)
	dye.a=tag/16.0
	super.emit_shape(kind,at,scale3,dye,rot)

var halo_texture
func glow(at,radius):
	if not halo_texture:
		var grad=Gradient.new()
		grad.offsets=PackedFloat32Array([0,0.22,0.5,1.0])
		grad.colors=PackedColorArray([Color("fff5adcb"),Color("ffb7486a"),Color("ff913426"),Color("ff903400")])
		halo_texture=GradientTexture2D.new()
		halo_texture.gradient=grad
		halo_texture.width=96
		halo_texture.height=96
		halo_texture.fill=GradientTexture2D.FILL_RADIAL
		halo_texture.fill_from=Vector2(0.5,0.5)
		halo_texture.fill_to=Vector2(1,0.5)
	var sprite=Sprite3D.new()
	sprite.texture=halo_texture
	sprite.position=at
	sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sprite.pixel_size=radius/48.0
	sprite.modulate.a=0.56+night*0.49
	sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)

func details(p,n,paint):
	for i in [-1,1]:
		var sill=p+Vector3(i*1.27,2.52,1.72)
		box(sill,Vector3(1.09,0.17,0.29),"8d4a2d")
		for x in 6:
			var at=sill+Vector3(-0.45+x*0.18,0.16,0)
			ball(at,Vector3(0.165,0.13,0.17),"52914e")
			ball(at+Vector3(0,0.056,0.134),Vector3.ONE*0.078,["ffe688","ff6f80","fffce5"][x%3])
		for j in 8:
			box(p+Vector3(i*1.95,0.43+j*0.44,1.52),Vector3(0.23 if j%2==0 else 0.35,0.38,0.16),CREAM)
		for j in [-1,1]:
			var shutter=p+Vector3(i*1.27+j*0.57,3.04,1.61)
			box(shutter,Vector3(0.15,0.98,0.08),paint)
			for k in 6: box(shutter+Vector3(0,-0.36+k*0.14,0.05),Vector3(0.133,0.036,0.05),Color(paint).darkened(0.13))
	for j in 5: box(p+Vector3(0,0.12+j*0.063,1.94-j*0.12),Vector3(1.49,0.094,0.13),CREAM)
	for i in [-1,1]: ball(p+Vector3(i*0.12,0.94,1.69),Vector3.ONE*0.063,"eeb658")
	if n!=0:
		box(p+Vector3(1.24,4.23,0),Vector3(0.54,1.65,0.57),"b46654")
		box(p+Vector3(1.24,5.08,0),Vector3(0.65,0.17,0.65),CREAM)
	else:
		var eye=p+Vector3(0,4.42,1.96)
		ring(eye,0.726,0.066,"eeb658",Vector3(PI/2,0,0))
		for k in 12:
			var angle=k*TAU/12
			ball(eye+Vector3(cos(angle),sin(angle),0)*0.593,Vector3.ONE*0.043,STEEL)
		for j in 3:
			disc(p+Vector3(0,5.95+j*0.18,0),0.94-j*0.16,0.22,STEEL)
		ball(p+UP*6.45,Vector3(0.63,0.39,0.63),"54a7aa")
		rod(p+UP*6.55,p+UP*7.42,0.05,"eeb658")
		ball(p+UP*7.44,Vector3.ONE*0.11,SPARK)
		box(p+Vector3(0.43,7.13,0),Vector3(0.86,0.43,0.063),"e41c36")


# A café terrace and market occupy the apron behind the fountain. Keep
# shopfront geometry outside the walking bounds shared with walks.gd.
func marketplace():
	cart(Vector3(-3.28,0,-6.02))
	cafe(Vector3(3.43,0,-6.19))
	mailbox(Vector3(2.58,0,-3.69))
	bicycle(Vector3(-4.37,0,-2.39))
	for side in [-1,1]:
		var place=Vector3(side*6.54,0,-3.91)
		for j in 4:
			var at=place+Vector3((0.55 if j%2==0 else -0.46),3.1+(j%3)*0.43,j*0.19)
			rod(place+UP*0.41,at,0.011,CREAM)
			ball(at,Vector3(0.35,0.46,0.35),["fa536d","54beef","ffac24","73d879"][j])
			ball(at+Vector3(-0.15,0.21,0.25),Vector3(0.062,0.09,0.052),"fff3de")
		for i in 12:
			var x=side*randf2(2.45,6.41)
			var pos=Vector3(x,0.013,randf2(-5.3,-1.98))
			ball(pos,Vector3(0.05,0.012,0.089),["f993a3","ffdc77","fff4d1"][i%3])
		for j in 3:
			var sign=Vector3(side*(4.15+j*4.15),3.92,-7.95+j*0.37)
			box(sign,Vector3(2.37,0.64,0.13),"8d4a2d")
			box(sign+DEPTH*0.087,Vector3(2.24,0.51,0.09),["ef5c65","259489","4e71ba"][j])
			var text3=Label3D.new()
			text3.font=preload("res://art/Bold.ttf")
			text3.text=["CAFÉ","FLEURS","MUSIQUE"][j] if side==1 else ["GLACES","MARCHÉ","PHOTO"][j]
			text3.outline_size=0
			text3.font_size=42
			text3.pixel_size=0.009
			text3.position=sign+DEPTH*0.146
			text3.double_sided=false
			add_child(text3)
		for j in 4:
			var at=Vector3(side*(radius+2.42),0,-1.95+j*5.25)
			if at.z<length_z:
				if j%2==0: cafe(at)
				else: cart(at)
	# Rooftop chimneys, dormers and a second, more distant row of houses.
	for i in range(-10,11):
		var base=Vector3(i*4.37,0,-16.3)
		var ht=randf2(3.9,6.45)
		box(base+UP*ht/2,Vector3(4.21,ht,3.54),["e0a489","96bcaf","ffc579"][posmod(i,3)])
		for j in 4:
			box(base+UP*(ht+0.22*j),Vector3(4.48,0.23,3.87-j*0.86),"825772")
		for k in 4:
			box(base+Vector3(-1.47+k,ht-0.84,1.79),Vector3(0.58,1.07,0.12),SPARK if k%2 else STEEL)
		box(base+Vector3(-1.22,ht+0.51,0.2),Vector3(0.53,1.68,0.59),"c07963")
	# Alternating flower borders trace the perimeter in the wide shot.
	if radius>9:
		for side in [-1,1]:
			for j in range(0,int(length_z),4):
				var at=Vector3(side*(radius+1.79),0,j)
				box(at+UP*0.2,Vector3(1.05,0.37,3.88),"ffebbb")
				box(at+UP*0.49,Vector3(0.89,0.43,3.75),"389568")
				for k in 8:
					ball(at+Vector3(randf2(-0.31,0.31),0.69,k*0.45-1.6),Vector3(0.18,0.21,0.18),["ff7793","fff0d3","ffd137"][k%3])

func mailbox(p):
	disc(p+UP*0.052,0.33,0.1,STEEL)
	rod(p,p+UP*0.76,0.082,STEEL)
	box(p+UP*1.04,Vector3(0.67,0.79,0.55),"ea3347")
	ball(p+UP*1.43,Vector3(0.34,0.17,0.28),"f0444c")
	box(p+Vector3(0,1.32,0.292),Vector3(0.48,0.083,0.034),STEEL)
	box(p+Vector3(0,0.95,0.29),Vector3(0.39,0.24,0.032),CREAM)
	for i in [-1,1]:
		rod(p+Vector3(0,0.95,0.321),p+Vector3(i*0.19,1.06,0.321),0.012,"da3446")

func bicycle(p):
	var red="fa6351"
	for i in [-1,1]:
		var at=p+Vector3(i*0.51,0.36,0)
		ring(at,0.35,0.034,STEEL,Vector3(PI*0.5,0,0))
		for j in 6:
			rod(at,at+Vector3(cos(j*PI/3),sin(j*PI/3),0)*0.323,0.009,CREAM)
		rod(at,at+Vector3(-i*0.17,0.43,0),0.034,red)
		rod(at,p+UP*0.32,0.032,red)
		rod(p+UP*0.32,at+Vector3(-i*0.17,0.43,0),0.033,red)
	rod(p+Vector3(-0.34,0.79,0),p+Vector3(0.34,0.79,0),0.038,red)
	rod(p+Vector3(0.34,0.66,0),p+Vector3(0.31,1.15,0),0.028,STEEL)
	ball(p+Vector3(-0.34,0.85,0),Vector3(0.18,0.062,0.08),STEEL)
	box(p+Vector3(0.57,0.96,0),Vector3(0.4,0.26,0.32),"eeb658")
	flower(p+Vector3(0.56,1.21,0),0.12,"ff87ac")

func cafe(p):
	rod(p,p+UP*2.83,0.055,"8d4a2d")
	for i in 18:
		var rot=Basis(UP,TAU*i/18.0)
		var color="ee5155" if i%2 else CREAM
		var point=p+rot*Vector3(0,2.38,0.77)
		emit_shape("box",point,Vector3(0.52,0.093,1.4),color,rot*Basis(Vector3.RIGHT,0.38))
		ball(p+rot*Vector3(0,2.08,1.39),Vector3(0.29,0.17,0.259),color)
	ball(p+UP*2.79,Vector3.ONE*0.16,"eeb658")
	disc(p+UP*0.94,0.77,0.124,"bd683f")
	for side in [-1,1]:
		var stool=p+Vector3(side*0.99,0,0.3)
		disc(stool+UP*0.33,0.11,0.66,STEEL)
		disc(stool+UP*0.62,0.36,0.13,"39acbe")
		disc(stool+UP*0.045,0.27,0.09,STEEL)
		var cup=p+Vector3(side*0.42,1.08,0.14)
		disc(cup,0.12,0.18,CREAM)
		disc(cup+UP*0.092,0.09,0.009,"8d4a2d")
		ring(cup+Vector3(side*0.123,0,0),0.065,0.021,CREAM,Vector3(PI/2,0,0))

func cart(p):
	box(p+UP*0.86,Vector3(1.99,0.95,0.81),"58c9be")
	box(p+UP*1.31,Vector3(2.15,0.132,0.96),CREAM)
	for i in [-1,1]:
		var at=p+Vector3(i*0.73,0.42,0.45)
		ring(at,0.392,0.063,"8d4a2d",Vector3(PI/2,0,0))
		for k in 8: rod(at,at+Vector3(cos(k*PI/4),sin(k*PI/4),0)*0.351,0.016,CREAM)
		ball(at,Vector3.ONE*0.11,"eeb658")
		rod(p+Vector3(i*0.93,1.31,0),p+Vector3(i*0.93,2.32,0),0.054,"bd683f")
	for j in 9:
		var col="ff7896" if j%2 else CREAM
		var q=p+Vector3(0.265*(j-4),2.34,0)
		box(q,Vector3(0.266,0.19,1.11),col)
		ball(q+Vector3(0,-0.091,0.485),Vector3(0.136,0.187,0.083),col)
	for j in 4:
		var q=p+Vector3(0.39*j-0.58,1.36,0.16)
		rod(q+UP*0.31,q,0.159,"ecaf62","cone")
		ball(q+UP*0.39,Vector3.ONE*0.174,["ff8c9b","95dda4","fcaf47",CREAM][j])
