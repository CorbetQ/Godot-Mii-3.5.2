extends RefCounted

# One timeline in source frames. Compute every boundary from the original
# downbeat so rounding individual beats never accumulates across the loop.
const RATE=48000
const CYCLE=4189091
const EIGHTH=CYCLE/384.0
const BEAT=2.0*EIGHTH
const FILES=["00_CORE","01_FACE","02_HAIR","03_EYES","04_NOSE","05_MOUTH","06_ACCESSORIES","07_CLOTHES","08_BODY","09_PROFILE"]
const TABS=[1,2,1,3,4,5,6,8,9]
var weights=PackedFloat64Array()
var source=PackedFloat64Array()
var target=0
var pending=0
var boundary=0
var since=0
var angle=0.0

static func layer(route,category):
	match route:
		"Atelier": return TABS[category]
		"Dressing","Couture": return 7
		"Style": return 6
	return 0

static func save_name(frame):
	var bar=1+floori((frame%CYCLE)*48.0/CYCLE)
	return "SAVE_Ab" if bar>=29 and bar<=42 else "SAVE_F"

func start(id):
	weights.resize(FILES.size())
	weights.fill(0.0)
	weights[0]=1.0
	weights[id]=1.0
	target=id
	pending=0
	angle=0.0

func request(id,frame):
	if id==pending: return
	if id==target:
		pending=0
		return
	pending=id
	boundary=roundi((floori(frame/EIGHTH)+1)*EIGHTH)
	if boundary<=frame: boundary=roundi(boundary+EIGHTH)

func advance(frame):
	if pending and frame>=boundary:
		# Sample the previous transition at the exact handoff, even if a
		# slow frame spanned it. Never add a second independent tween.
		_blend(boundary)
		source=weights.duplicate()
		since=boundary
		target=pending
		pending=0
		angle=acos(clampf(source[target],0.0,1.0))
		if angle<0.00001: start(target)
		_blend(frame)
		return true
	if angle==0.0: return false
	_blend(frame)
	return true

func _blend(frame):
	if angle==0.0: return
	var t=clampf((frame-since)/BEAT,0.0,1.0)
	if t>=1.0:
		angle=0.0
		weights.fill(0.0)
		weights[0]=1.0
		weights[target]=1.0
		return
	# Spherical interpolation also preserves unit power when changing
	# direction mid-fade (the destination may already be audible).
	var a=sin((1.0-t)*angle)/sin(angle)
	for i in range(1,weights.size()): weights[i]=source[i]*a
	weights[target]+=sin(t*angle)/sin(angle)

# Coincident attacks in these pairs add coherently. Measured midpoint
# trims affect only the leads, vanish at both ends and also work on retarget.
const TRIMS=[[1,6,1.4],[1,7,1.2],[1,9,0.9],[4,5,1.0],[6,7,2.6],[8,9,2.2]]
func trim_db():
	var trim=0.0
	for pair in TRIMS:
		var overlap=2.0*weights[pair[0]]*weights[pair[1]]
		trim+=pair[2]*overlap*overlap
	return -trim
