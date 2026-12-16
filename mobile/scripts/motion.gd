extends Node
# Clip phases are normalized. The photo studio samples the very same pose
# as live playback without starting a timer or mutating saved avatar data.
const NAMES=["Coucou","Clin d’œil","Éclat de rire","Surprise","Bravo","Danse","Victoire","Merci","Oui","Non","Marche","Sommeil",
	"Grand bond","Effort","Soupir","Ta-da !","Défilé","Coup de cœur","Curiosité","Atchoum","Timidité","Disco","Héros","Youpi !"]
const DURATION=[2.45,1.65,2.4,1.85,2.55,3.8,2.2,2.5,1.8,2.0,3.7,4.3,1.32,2.4,2.05,1.69,2.3,2.1,2.5,1.6,2.7,3.8,2.25,2.7]
var rig=preload("res://scripts/motion_rig.gd").new()
var actor
var face
var head_offset
var head_scale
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
	actor.add_child(rig)
	rig.bind_puppet(actor)
	face=actor.head.get_child(0)
	base_head=actor.head.rotation
	head_scale=actor.head.scale
	head_offset=actor.head.position-actor.chest.transform*actor.neck_socket()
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

func sample(id,t,impact=0.0):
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
	var elbows=Vector2.ZERO
	var knees=Vector2.ZERO
	var crouch=0.0
	var depth=false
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
			brow=0.65*sin(t*1.87)+0.4*sin(t*0.63)
			tilt+=0.018*sin(t*0.43)
			closed=79
		0:
			# Lead from the shoulder, then wave from the elbow.
			right=Vector3(0.46,0,1.35+0.10*sin(beat*2))
			elbows.y=0.68+0.41*sin(beat*4-0.32)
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
			# Solve the symmetric two-link reach so palms still touch.
			var bend=0.48+0.32*clap
			elbows=Vector2(bend,-bend)
			var touch=asin(sin(contact_angle)/cos(bend*0.5))-bend*0.5
			left=Vector3(-1.26,0,touch-0.47*clap)
			right=Vector3(-1.26,0,-left.z)
			rise=0.026*(1-clap)
			pitch=0.054*clap
			mouth=22
			brow=6
		5:
			var pulse=sin(beat*3)
			elbows=Vector2(-0.49+0.20*pulse,0.49+0.20*pulse)
			knees=Vector2(maxf(pulse,0),maxf(-pulse,0))*0.49
			twist=0.28*cos(beat*3)
			sway=0.19*pulse
			tilt=-0.09*pulse
			step=0.28*pulse
			left.z=-1.31+0.60*pulse
			right.z=1.31+0.60*pulse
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
			var swing=cos(beat*4)
			knees=Vector2(maxf(swing,0),maxf(-swing,0))*0.73
			depth=true
			elbows=Vector2(-0.32+0.33*step,-0.32-0.33*step)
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
		12: # Take-off, flight and landing compression. Travel is supplied by the QR stage.
			var jump=clampf((t-0.18)/0.51,0,1)
			var air=4.0*jump*(1-jump)
			lift=air*0.19
			rise=-0.11*(exp(-pow((t-0.17)/0.062,2))+exp(-pow((t-0.73)/0.052,2)))
			step=air*stride
			left.z=-0.69-1.6*air
			right.z=0.69+1.6*air
			tilt=air*0.11
			pitch=rise+0.07*air
			brow=11
			mouth=22
			blink=smoothstep(0.66,0.71,t)*(1-smoothstep(0.73,0.79,t))
		13: # Lift a stubborn weight, alternating shoulders.
			var tug=sin(beat*3)
			var heave=absf(tug)
			rise=0.056-0.13*heave
			sway=0.126*tug
			tilt=0.075*tug
			yaw=0.085*cos(beat*3)
			left.z=-1.98-0.32*tug
			right.z=1.98-0.32*tug
			left.x=-0.36
			right.x=-0.36
			step=0.15*tug
			brow=-5
			angle=0.15
			blink=heave
			mouth=2
			opening=0.7
		14:
			var sigh=smoothstep(0.22,0.52,t)
			rise=0.067-0.17*sigh
			pitch=0.08-0.22*sigh
			lean=-0.18*sigh
			tilt=-0.075*sigh
			left.z=-0.18-0.54*(1-sigh)
			right.z=-left.z
			blink=sigh
			closed=79
			angle=-0.14
			mouth=2
			opening=1.0-0.43*sigh
		15:
			var fan=smoothstep(0.2,0.36,t)
			rise=-0.09+0.125*fan
			left=Vector3(-0.74*(1-fan),0,lerpf(contact_angle,-1.47,fan))
			right=Vector3(-0.74*(1-fan),0,lerpf(-contact_angle,2.1,fan))
			brow=9
			mouth=22
			wink=fan*(1-smoothstep(0.58,0.77,t))
			sway=-0.12*fan
			tilt=-0.075*fan
		16:
			var pose=sin(beat)
			twist=0.61*pose
			yaw=-0.44*pose
			tilt=-0.12*pose
			sway=-0.115*pose
			left.z=-0.63+0.46*pose
			right.z=0.63+0.46*pose
			mouth=19
			brow=5
		17:
			var hug=smoothstep(0.14,0.35,t)
			left=Vector3(-1.14,0,contact_angle-0.81*(1-hug))
			right=Vector3(-1.14,0,-left.z)
			rise=0.027*sin(beat*3)
			tilt=0.16
			blink=hug
			mouth=22
			brow=8
		18:
			var peek=cos(beat*1.6)
			sway=0.165*peek
			tilt=0.17*peek
			yaw=-0.19*peek
			brow=15
			mouth=2
			opening=0.57
			left.x=0.38
			right.x=0.38
		19:
			var sneeze=exp(-pow((t-0.54)/0.067,2))
			lean=0.12-0.50*sneeze
			pitch=0.12-0.19*sneeze
			rise=0.04-0.105*sneeze
			blink=smoothstep(0.29,0.45,t)
			mouth=2
			opening=0.6+0.85*sneeze
			left.z=-0.27-0.76*sneeze
			right.z=-left.z
		20:
			tilt=-0.12
			sway=0.08*sin(beat*2)
			pitch=-0.14
			yaw=0.17*sin(beat)
			angle=-0.15
			brow=5
			left=Vector3(-0.61,0,contact_angle)
			right=Vector3(-0.61,0,-contact_angle)
			mouth=19
		21:
			var groove=sin(beat*4)
			var swing=cos(beat*2)
			elbows=Vector2(-0.54+0.25*groove,0.54+0.25*groove)
			knees=Vector2(maxf(groove,0),maxf(-groove,0))*0.56
			rise=0.056*groove
			sway=0.21*swing
			twist=0.32*groove
			step=0.31*groove
			tilt=-0.14*groove
			left.z=-1.29+0.62*swing
			right.z=1.29+0.62*swing
			mouth=22
			blink=0.98 if t>0.46 and t<0.7 else 0.0
		22:
			left.z=-0.7
			right=Vector3(-0.42,0,2.35)
			sway=-0.16
			lean=0.09
			tilt=0.14
			pitch=0.11
			step=-0.32
			mouth=19
			brow=6
			angle=0.16
		23:
			var jig=sin(beat*3)
			elbows=Vector2(-1,1)*(0.42+0.32*jig)
			left.z=-1.94+0.34*jig
			right.z=1.94-0.34*jig
			rise=absf(jig)*0.041
			yaw=0.25*sin(beat)
			tilt=0.11*jig
			brow=9
			mouth=22
			blink=1.0
	if id in [3,6,12]:
		# Fold both legs in flight and absorb the landing at the knees.
		var compression=maxf(-rise,0.0)
		knees=Vector2.ONE*(2.5*lift)
		crouch=6.0*compression
		rise=0.0
		elbows=Vector2(-1,1)*(lift+compression*3)
	elif id in [1,7,8,9,11,13,14,16,18,19,22]:
		depth=true
		elbows=Vector2.ONE*(-0.19-0.09*sin(beat*2))
	# Keep the torso rigid. A breath rocks the upper body, while a
	# downward impulse bends both legs instead of scaling the shirt.
	lean+=rise*0.48
	pitch-=rise*0.22
	crouch+=maxf(-rise,0.0)*4.0+impact*0.62
	# On landing, move the hips back as the knees fold. Equal and opposite
	# hip and knee rotations keep the shins upright and the soles level.
	var thighs=(Vector2(-step,step)-0.47*knees-Vector2.ONE*crouch)*e
	knees=(knees+Vector2.ONE*crouch)*e
	var setback=-thigh_length(0)*sin(crouch*e)
	# Put the lowest heel or toe on the ground during the stride.
	var height=e*lift
	if knees!=Vector2.ZERO or step!=0.0:
		height-=minf(sole_height(0,thighs.x,knees.x),sole_height(1,thighs.y,knees.y))
	pose_trunk(height,Vector3(-lean,twist,sway)*e,Vector3(-pitch,yaw,tilt)*e,setback)
	for i in 2:
		var goal=right if i else left
		rig.limb(i,shoulders[i].lerp(goal,e),elbows[i]*e,depth)
		rig.limb(i+2,Vector3.RIGHT*thighs[i],knees[i],true)
	if face:
		face.expression(snappedf(blink*e,0.04),snappedf(max(blink,wink)*e if wink>0 else blink*e,0.04),
			roundf(brow*e),snappedf(angle*e,0.01),mouth if e>0.38 else -1,snappedf(lerpf(1,opening,e),0.04),closed)

func pose_trunk(height,rotation,nod,setback=0.0):
	var collar=rig.trunk(Vector3(0,height,setback),rotation,nod)
	actor.head.basis=collar.basis*Basis.from_euler(base_head)*Basis.from_scale(head_scale)
	actor.head.position=collar*head_offset

func thigh_length(side):
	var hip=actor.legs[side]
	return hip.position.y-actor.joint_pin(side+2).y*hip.get_child(0).scale.y

func sole_height(side,thigh_angle,bend):
	var hip=actor.legs[side]
	var leg=hip.get_child(0)
	var shin=actor.joint_pin(side+2).y*leg.scale.y
	var shin_angle=thigh_angle+bend
	var toe=(0.223 if shin_angle>0 else -0.143)*leg.scale.z
	return (hip.position.y-shin)*(1.0-cos(thigh_angle))+shin*(1.0-cos(shin_angle))-toe*sin(shin_angle)
