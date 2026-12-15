extends SceneTree
# godot --headless --path mobile --script "$PWD/tools/bake_surfaces.gd"
# Periodic data, never colour. RG = signed height gradients, B = pigment,
# A = perceptual roughness. Derivatives wrap over both borders.
const N=256
var noise=PackedFloat32Array()

func value(u:float,v:float,w:int,h:int)->float:
	var x=u*w
	var y=v*h
	var i=floori(x)
	var j=floori(y)
	var x0=posmod(i,w)
	var x1=posmod(i+1,w)
	var y0=posmod(j,h)*N
	var y1=posmod(j+1,h)*N
	var t=smoothstep(0.,1.,x-i)
	return lerpf(lerpf(noise[x0+y0],noise[x1+y0],t),lerpf(noise[x0+y1],noise[x1+y1],t),smoothstep(0.,1.,y-j))

func relief(kind,u:float,v:float,grain:float)->Vector3:
	var h=0.0
	var pigment=0.0
	var rough=0.0
	var cloud=value(u,v,8,8)
	match kind:
		"strand":
			# Group the fibre flow into broad locks. No single-hair noise.
			var x=u+0.031*sin(TAU*v+0.6*sin(TAU*u*2))+0.006*value(u,v,6,3)
			var lock=value(x,v,7,2)
			var phase=TAU*(3.0*x+0.087*sin(TAU*(x*2.0+0.17*lock))+0.17*lock)
			var sweep=sin(phase)+0.21*sin(2.0*phase)
			var accent=smoothstep(0.52,0.88,sweep)
			var deep=1.0-smoothstep(-1.0,-0.79,sweep)
			h=0.28*sweep+0.17*lock
			pigment=0.33*lock+0.17*sweep+0.17*accent-0.18*deep
			rough=0.736-0.063*lock+0.032*deep
		"cotton":
			var a=TAU*(u*16+0.047*cloud)
			var b=TAU*(v*16+0.05*value(u,v,14,11))
			h=0.51*cos(a)*cos(b)+0.12*(cos(2*a)+cos(2*b))+grain*0.19
			pigment=0.72*h+grain*0.22+cloud*0.08
			rough=0.84-h*0.07+grain*0.035
		"denim":
			var warp=value(u,v,64,5)
			var twill=TAU*(29*u-23*v+warp*0.13+0.12*cloud)
			h=0.44*cos(twill)+0.24*cos(TAU*64*u)+0.23*grain
			pigment=0.37*cos(twill)+0.38*warp+0.39*grain+0.18*cloud
			rough=0.78-0.08*h+0.07*warp
		"wool":
			var x=fposmod(12*u+0.03*cloud,1.)*2.-1.
			var y=v*15+0.71*pow(abs(x),1.27)+0.032*cloud
			var loop=sin(PI*abs(x))
			h=(loop*0.9-0.587)+0.56*cos(TAU*y)*(0.4+0.8*loop)+0.11*grain
			pigment=0.80*h+0.15*grain+0.09*cloud+0.08*sin(TAU*3*y)
			rough=0.90-0.05*h+0.029*grain
		"leather","skin":
			# Closest and second-closest cell give irregular creases.
			var size=31 if kind=="leather" else 45
			var p=Vector2(u,v)*size
			var q=p.floor()
			var near=4.0
			var second=4.0
			for i in range(-1,2):
				for j in range(-1,2):
					var cell=q+Vector2(i,j)
					var k=posmod(int(cell.x),size)+N*posmod(int(cell.y),size)
					var dist=p.distance_squared_to(cell+Vector2(0.5,0.5)+0.42*Vector2(noise[k],noise[k+64]))
					second=minf(second,maxf(near,dist))
					near=minf(near,dist)
			if kind=="leather":
				h=smoothstep(0.0,0.31,second-near)-0.58+0.14*grain+0.21*cloud
				pigment=h*0.72+0.14*grain+0.18*cloud
				rough=0.49-h*0.137+0.042*grain
			else:
				h=smoothstep(0.0,0.10,near)-0.81+0.20*grain
				pigment=0.33*h+0.22*grain+0.29*cloud
				rough=0.69-0.10*h+0.06*cloud
	return Vector3(h,pigment,rough)

func _initialize():
	var rng=RandomNumberGenerator.new()
	rng.seed=123656
	for i in N*N: noise.append(rng.randf_range(-1,1))
	var dir="res://art/materials/"
	DirAccess.make_dir_recursive_absolute(dir)
	for kind in ["cotton","denim","wool","leather","skin","strand"]:
		var pixels=PackedVector3Array()
		for y in N:
			for x in N: pixels.append(relief(kind,x/float(N),y/float(N),noise[y*N+x]))
		var tile=Image.create(N,N,false,Image.FORMAT_RGBA8)
		for y in N:
			for x in N:
				var p=pixels[y*N+x]
				var dx=pixels[y*N+posmod(x-1,N)].x-pixels[y*N+(x+1)%N].x
				var dy=pixels[posmod(y-1,N)*N+x].x-pixels[(y+1)%N*N+x].x
				tile.set_pixel(x,y,Color(0.5+0.38*dx,0.5+0.38*dy,0.5+0.48*p.y,p.z).clamp())
		if tile.save_png(dir+kind+".png")!=OK:
			quit(1)
			return
	# A separate one-channel tile keeps flecks independent of the haircut.
	var flecks=Image.create(128,128,false,Image.FORMAT_L8)
	for y in 128:
		for x in 128:
			var g=rng.randf()
			flecks.set_pixel(x,y,Color(g,g,g))
	quit(flecks.save_png(dir+"flecks.png"))
