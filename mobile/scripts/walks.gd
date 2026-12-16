extends RefCounted
# Ground-plane simulation. A spatial grid bounds the neighbour queries even
# at capacity. Short steps keep paths out of the fountain and street furniture.
const CELL=2.9
const STEP=1.0/12.0
const TAGS=["Salut !","On danse ?","Bravo !","Hé hé !","À bientôt !","Bisous !","Super !","Disco !"]
const CLIPS=[[0,8],[5,5],[6,4],[2,2],[7,0],[17,20],[22,23],[21,21]]
var pos=PackedVector3Array()
var prev=PackedVector3Array()
var goal=PackedVector3Array()
var home=PackedVector3Array()
var velocity=PackedVector3Array()
var energy=[]
var sociable=[]
var cooldown=[]
var pause=[]
var clips=[]
var pairs=[]
var emoji=[]
var random=RandomNumberGenerator.new()
var elapsed=0.0
var grid={}
var circles={}
var meetings=0
var live_count=0
var life_width
var life_depth
var range_x
var range_z
var arrival_grace=1.4
var conversation=-1

func setup(life,positions,seed_value=0):
	life_width=life.decor.radius-1.6
	life_depth=life.decor.length_z-2.2
	if seed_value: random.seed=seed_value
	else: random.randomize()
	var ids={}
	for i in life.people.size(): ids[life.Social.index_of(life.ui.db,life.people[i])]=i
	for i in life.people.size():
		var d=life.people[i]
		var favorite=5
		for key in d.get("stats",{}):
			if not str(key).begins_with("friend_"): continue
			var other=int(str(key).trim_prefix("friend_"))
			if other in ids and ids[other]!=i and d.stats[key]>favorite:
				favorite=d.stats[key]
				circles[i]=ids[other]
		var at=life.SPOTS[i] if i<5 else positions[i-5]
		pos.append(at)
		prev.append(at)
		home.append(at)
		goal.append(at)
		velocity.append(Vector3.ZERO)
		energy.append(life.temper(life.people[i],0)*0.01)
		sociable.append(life.temper(life.people[i],1)*0.01)
		cooldown.append(random.randf_range(0.25,3.8))
		pause.append(random.randf_range(0,1.9))
		clips.append(-1)
		pairs.append(-1)
		emoji.append(0)

func clear(at):
	if absf(at.x)>range_x or at.z>range_z or at.z< -1.65: return false
	if at.distance_squared_to(Vector3(0,0,-3.95))<6.25: return false
	if absf(absf(at.x)-(life_width+0.32))<1.0 and at.z>life_depth-0.7: return false
	if life_width>7.4:
		var row=roundi((at.z-13)/17.0)
		var x=absf(at.x)
		if row>=0 and absf(at.z-13-row*17)<1.36 and x>6.82 and fposmod(x-6.82,14)<5.3: return false
	return true

func destination(i):
	if circles.has(i) and circles[i]<live_count and random.randf()<0.45:
		var near=pos[circles[i]]+Vector3.RIGHT.rotated(Vector3.UP,random.randf()*TAU)*1.8
		if clear(near) and clear(near.lerp(pos[i],0.5)):
			goal[i]=near
			return
	var r=2.1+energy[i]*4.3
	for attempt in 8:
		var angle=random.randf()*TAU
		var point=pos[i]+Vector3(cos(angle),0,sin(angle))*random.randf_range(1.3,r)
		if clear(point) and clear(point.lerp(pos[i],0.5)):
			goal[i]=point
			return
	goal[i]=home[i]

func chat(i,j):
	var kind=random.randi_range(0,CLIPS.size()-1)
	pairs[i]=j
	pairs[j]=i
	conversation=i
	meetings+=1
	for id in [i,j]:
		emoji[id]=kind
		clips[id]=CLIPS[kind][0 if id==i else 1]
		pause[id]=3.1
		cooldown[id]=random.randf_range(7,14)
		velocity[id]=Vector3.ZERO
		goal[id]=pos[id]

func step(count):
	live_count=count
	grid.clear()
	var keys=[]
	prev=pos.duplicate()
	for i in count:
		var key=Vector2i(floori(pos[i].x/CELL),floori(pos[i].z/CELL))
		if not grid.has(key): grid[key]=[]
		grid[key].append(i)
		keys.append(key)
	for i in count:
		cooldown[i]-=STEP
		pause[i]-=STEP
		if pause[i]>0: continue
		if pairs[i]>=0:
			pairs[i]=-1
			if i==conversation: conversation=-1
		if pos[i].distance_to(goal[i])<0.24:
			destination(i)
			if random.randf()<0.32:
				pause[i]=random.randf_range(1.6,3.7)
				clips[i]=[0,2,6,8,11,18,19,20,22][random.randi()%9]
				velocity[i]=Vector3.ZERO
				continue
		var heading=pos[i].direction_to(goal[i])
		var steer=Vector3.ZERO
		var partner=-1
		for x in 3:
			for z in 3:
				var k=keys[i]+Vector2i(x-1,z-1)
				if k not in grid: continue
				for j in grid[k]:
					if i==j: continue
					var away=prev[i]-prev[j]
					var distance=away.length()
					if distance<1.66: steer+=away.normalized()*(1.66-distance)*2.65
					if distance>1.3 and distance<2.52 and cooldown[i]<=0 and cooldown[j]<=0 and pause[j]<=0 and pairs[j]<0:
						partner=j
		if partner>=0 and random.randf()<0.025+0.14*sociable[i]:
			chat(i,partner)
			continue
		var rushing=energy[i]>0.54 and pos[i].distance_to(goal[i])>2.65
		var desired=(heading+steer).limit_length()*(0.62+0.73*energy[i])*(1.55 if rushing else 1.0)
		velocity[i]=velocity[i].lerp(desired,0.54)
		var next=pos[i]+velocity[i]*STEP
		if clear(next) and velocity[i].length()>0.09:
			pos[i]=next
			clips[i]=10
		else:
			destination(i)
			clips[i]=-1

func advance(dt,scene,crowd):
	if arrival_grace>0:
		arrival_grace-=dt
		return
	range_x=minf(life_width,crowd.limits.x-0.18)
	range_z=minf(life_depth,crowd.limits.y-0.23)
	elapsed+=minf(dt,0.2)
	while elapsed>=STEP:
		elapsed-=STEP
		step(crowd.count)
	for i in live_count:
		var at=prev[i].lerp(pos[i],elapsed/STEP)
		if i>=crowd.near_count:
			var id=i-crowd.near_count
			crowd.positions[id]=at
			crowd.batches[id/crowd.PAGE].multimesh.set_instance_transform(id%crowd.PAGE,Transform3D(Basis.IDENTITY,at))
			if not crowd.details.has(i): continue
		var a=scene.actors[i] if i<crowd.near_count else crowd.details[i]
		var yaw=clampf(velocity[i].x*1.35,-1.32,1.32)
		if pairs[i]>=0: yaw=signf(pos[pairs[i]].x-pos[i].x)*0.96
		a.rotation.y=lerp_angle(a.rotation.y,yaw,minf(1,dt*6))
		a.position=at
		a.motion.speed=clampf(velocity[i].length()*1.23,0.76,2.1) if clips[i]==10 else 1.0
		if a.motion.clip!=clips[i]:
			if clips[i]<0: a.motion.clip=-1
			else: a.motion.play(clips[i],true)
