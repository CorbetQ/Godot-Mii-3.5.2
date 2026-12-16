extends RefCounted

# A separate rig in each Stage keeps the thumbnail baker, live preview and
# exports independent, even when they share the same cached materials.
var key=DirectionalLight3D.new()
var rim=DirectionalLight3D.new()
var environment: Environment
var quality=2
var profile=""
var distant_tint=Color.WHITE

func setup(viewport,env,level=2):
	quality=level
	rim.visible=quality>0
	environment=env
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	key.name="Key"
	rim.name="Rim"
	viewport.add_child(key)
	viewport.add_child(rim)
	key.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	glasshouse(false)

func set_sources(direction,tint,power,edge,edge_tint,edge_power,fill,ambient):
	key.rotation_degrees=direction
	key.light_color=tint
	key.light_energy=power
	rim.rotation_degrees=edge
	rim.light_color=edge_tint
	rim.light_energy=edge_power
	environment.ambient_light_color=fill
	environment.ambient_light_energy=ambient

func shadows(enabled,distance,opacity,bias):
	key.shadow_enabled=enabled and quality>0
	key.directional_shadow_max_distance=distance
	key.shadow_opacity=opacity*(0.66 if quality==1 else 1.0)
	key.shadow_bias=0.031
	key.shadow_normal_bias=bias

# Stable portrait light, independent of the clock and the interface theme.
func glasshouse(cast_shadows):
	profile="Verrière"
	set_sources(Vector3(-32,-32,0),Color("fff5eb"),0.97,
		Vector3(-23,126,0),Color("e1f4ff"),0.57,Color("ebf6ff"),0.69)
	shadows(cast_shadows,32,0.44,0.84)

# Daylight, sun and evening modify a set's own light. The transparent set
# keeps the portrait rig but still honours the selected photo setting.
const SETS=["Plage","Parc","Ville","Studio","Espace","Transparent"]
const AZIMUTH=[-43.0,28.0,-54.0,-30.0,48.0,-32.0]
const ALTITUDE=[52.0,60.0,35.0,38.0,27.0,32.0]
const KEY=["fff1d7","fff4d9","ffe3c3","fff4ec","d9e7ff","fff5eb"]
const RIM=["c4ecff","dfefbb","ffc78f","e1f4ff","bbacff","e1f4ff"]
const FILL=["cdeaff","d9f3dd","e2d9ed","ebf6ff","c9caff","ebf6ff"]

func photo(id,mode):
	profile=SETS[id]+"/"+["Jour","Soleil","Soir"][mode]
	var sun=mode==1
	var dusk=mode==2
	var yaw=AZIMUTH[id]
	var height=ALTITUDE[id]
	var tint=Color(KEY[id])
	var edge=Color(RIM[id])
	var fill=Color(FILL[id])
	if sun:
		yaw=-yaw
		height*=0.69
		tint=tint.lerp(Color("ffbd7d"),0.77)
		edge=Color("ffb365")
		fill=fill.lerp(Color("ffdec2"),0.65)
	elif dusk:
		height*=0.55
		yaw*=0.70
		tint=tint.lerp(Color("aec9ff"),0.81)
		edge=Color("ffa775") if id in [2,3] else Color("85bcff")
		fill=fill.lerp(Color("858ad7"),0.76)
	var energy=[0.99,1.08,0.71][mode]
	if id==4: energy*=0.88
	set_sources(Vector3(-height,yaw,0),tint,energy,
		Vector3(-18,-signf(yaw)*132,0),edge,[0.65,0.95,1.04][mode],fill,[0.48,0.43,0.29][mode])
	shadows(true,36,[0.59,0.70,0.51][mode],1.12)

# Clock and weather already drive the sky. Use the same continuous factors
# for people, sets, and far-away portraits, with no atlas rebuild per minute.
func island(hour,night,weather):
	profile="Île"
	var warm=maxf(0.0,sin(PI*night))
	var cloudy=weather in [2,3]
	var snow=weather==3
	var cloud=0.68 if cloudy else 0.0
	var tint=Color("fff4df").lerp(Color("ffb171"),warm).lerp(Color("a4c7ff"),night*night)
	var edge=Color("d9f3ff").lerp(Color("ffac60"),warm).lerp(Color("7dbaff"),night*night)
	var sky=Color("ddf4ff").lerp(Color("ffd8ba"),warm).lerp(Color("889cdc"),night)
	tint=tint.lerp(Color("e5f1ff") if snow else Color("cbdcf1"),cloud)
	var yaw=-35+26*sin((hour-12)*PI/12)
	var power=lerpf(1.02,0.62,night)*(0.88 if weather==2 else 1.0)
	var bounce=0.13 if snow else 0.0
	set_sources(Vector3(-50+19*night+9*warm,yaw,0),tint,power,
		Vector3(-13,145+0.32*yaw,0),edge,(0.67+0.38*warm+0.32*night)*(1-0.44*cloud),
		sky,0.58-0.21*night+bounce)
	shadows(true,29,0.44 if cloudy else 0.80,0.83)
	distant_tint=Color.WHITE.lerp(tint,0.54)*lerpf(1.0,0.79,night)
	if weather==2: distant_tint*=0.94
	distant_tint.a=1
