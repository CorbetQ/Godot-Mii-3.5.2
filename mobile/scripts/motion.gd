extends Node
# Clip phases are normalized. The photo studio samples the very same pose
# as live playback without starting a timer or mutating saved avatar data.
const NAMES=["Coucou","Clin d’œil","Éclat de rire","Surprise","Bravo","Danse","Victoire","Merci","Oui","Non","Marche","Sommeil"]
const DURATION=[2.45,1.65,2.4,1.85,2.55,3.8,2.2,2.5,1.8,2.0,3.7,4.3]
var actor
var face
var neck
var base_head
var shoulders=[]
var clip=-1
var phase=0.0
var repeat=false
var paused=false
var clock=0.0
var next_blink=2.2
var speed=1.0
var elapsed=0.0
var stride=0.43
var contact_angle=0.0

func attach(puppet):
	actor=puppet
	face=actor.head.get_child(0)
	base_head=actor.head.rotation
	neck=actor.head.position
	for arm in actor.arms:
		shoulders.append(arm.rotation)
	# Two round hands touch at the centre, regardless of shoulder width.
	var arm=actor.arms[1]
	var palm=actor.palms[1]
	var radius=palm.scale.x*arm.scale.x*0.5
	contact_angle=asin((arm.position.x-radius)/(-palm.position.y*arm.scale.y))
	next_blink+=randf_range(0.0,1.8)
	stride=min(0.47,actor.body.scale.x*0.52)

func play(id,looping=false):
	clip=id
	repeat=looping
	paused=false
	seek(0.0)

func seek(value):
	phase=clampf(value,0,1)
	sample(clip,phase)

func _process(dt):
	if paused: return
	elapsed+=dt
	if elapsed<1.0/60.0: return
	var delta=min(elapsed,0.10)
	elapsed=0.0
	clock+=delta
	if clip>=0:
		var t=phase+delta*speed/DURATION[clip]
		if t<1.0 or repeat:
			seek(fposmod(t,1.0))
			return
		seek(1)
		clip=-1
		next_blink=clock+2.6
	if clock>next_blink+0.21: next_blink=clock+randf_range(2.4,5.3)
	sample(-1,clock)

func sample(id,t):
	var idle=id<0
	var e=1.0 if idle else smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.79,1.0,t))
	var beat=t*TAU
	var pitch=0.0
	var yaw=0.0
	var tilt=0.0
	var lean=0.0
	var sway=0.0
	var twist=0.0
	var lift=0.0
	var rise=0.0
	var step=0.0
	var left=Vector3(-0.034,0,-0.206)
	var right=Vector3(-0.034,0,0.206)
	var blink=0.0
	var wink=0.0
	var brow=0.0
	var angle=0.0
	var mouth=-1
	var opening=1.0
	var closed=60
	match id:
		-1:
			var breath=sin(t*1.95)
			rise=0.012*breath
			pitch=0.017*breath
			yaw=0.044*sin(t*1.18)*sin(t*0.49)
			tilt=0.022*sin(t*0.89)
			left=shoulders[0]-Vector3(0,0,0.018*breath)
			right=shoulders[1]+Vector3(0,0,0.018*breath)
			blink=smoothstep(next_blink,next_blink+0.072,t)*(1.0-smoothstep(next_blink+0.098,next_blink+0.205,t))
			closed=79
		0:
			right=Vector3(0.64,0,2.07+0.37*sin(beat*4))
			sway=0.09
			tilt=0.085
			brow=4
			mouth=22
		1:
			tilt=-0.16
			wink=smoothstep(0.17,0.27,t)*(1.0-smoothstep(0.53,0.69,t))
			brow=8
			angle=0.085
			mouth=19
		2:
			var laugh=abs(sin(beat*2.7))
			rise=0.041*laugh
			pitch=0.045+0.14*laugh
			blink=1.0
			brow=7
			mouth=22
			opening=0.72+0.68*laugh
			left=Vector3(-0.87,0,contact_angle)
			right=Vector3(-0.87,0,-contact_angle)
		3:
			brow=16
			blink=-0.14
			mouth=2
			opening=1.17
			pitch=0.105
			lean=0.09
			left.z=-0.99
			right.z=0.99
			lift=0.095*max(0.0,1.0-pow((t-0.29)/0.18,2))
		4:
			var clap=abs(cos(beat*3))
			left=Vector3(-1.26,0,contact_angle-0.70*clap)
			right=Vector3(-1.26,0,-left.z)
			rise=0.026*(1-clap)
			pitch=0.054*clap
			mouth=22
			brow=6
		5:
			var pulse=sin(beat*3)
			twist=0.28*cos(beat*3)
			sway=0.19*pulse
			tilt=-0.09*pulse
			step=0.28*pulse
			left.z=-1.31+0.83*pulse
			right.z=1.31+0.83*pulse
			rise=0.045*abs(pulse)
			brow=4
			mouth=22
		6:
			var jump=clampf((t-0.21)/0.42,0,1)
			lift=0.78*jump*(1-jump)
			rise=-0.068*(exp(-pow((t-0.17)/0.065,2))+exp(-pow((t-0.66)/0.056,2)))
			left=Vector3(0.7,0,-2.16)
			right=Vector3(0.7,0,2.16)
			step=lift*1.45
			blink=1.0
			mouth=22
			opening=1.28
			pitch=0.08
		7:
			lean=-0.43
			pitch=-0.095
			blink=1.0
			closed=79
			left=Vector3(-0.27,0,-0.18)
			right=Vector3(-0.27,0,0.18)
		8:
			pitch=-0.13+0.19*cos(beat*2.5)
			brow=7
			mouth=19
		9:
			yaw=0.49*sin(beat*2.5)
			angle=0.18
			mouth=23
			twist=yaw*0.17
		10:
			step=stride*sin(beat*4)
			left.x=-step*1.16
			right.x=step*1.16
			twist=-0.28*step
			tilt=0.065*step
			rise=0.027*abs(sin(beat*4))
			yaw=0.18
			brow=4
		11:
			closed=79
			blink=1.0
			pitch=-0.19+0.07*cos(beat*2)
			tilt=0.18
			brow=-5
			rise=0.022*sin(beat*2)
			mouth=2
			opening=0.75+0.36*sin(beat*2)
	# Pivot the torso around the hips and the head around the collar.
	actor.body.position.y=e*lift
	actor.chest.rotation=Vector3(-lean,twist,sway)*e
	actor.chest.scale.y=actor.torso_length*(1.0+rise*e)
	var anchor=actor.body.transform*(actor.chest.transform*Vector3(0,0.49,0))
	var rest=Vector3(0,actor.body.scale.y*(actor.chest.position.y+0.49*actor.torso_length),0)
	var nod=Vector3(-pitch,yaw,tilt)*e+actor.chest.rotation
	actor.head.rotation=base_head+nod
	actor.head.position=anchor+Basis.from_euler(nod)*(neck-rest)
	for i in 2:
		var goal=right if i else left
		actor.arms[i].rotation=shoulders[i].lerp(goal,e)
		actor.legs[i].rotation.x=step*e*(1 if i else -1)
	actor.sync_joints()
	if face:
		face.expression(snappedf(blink*e,0.04),snappedf(max(blink,wink)*e if wink>0 else blink*e,0.04),
			roundf(brow*e),snappedf(angle*e,0.01),mouth if e>0.38 else -1,snappedf(lerpf(1,opening,e),0.04),closed)
