extends "res://scripts/plaza_module.gd"
const MIX=[["face","skin","lines","makeup"],["hair","hair_color","flip"],["brow","brow_color","brow_size","brow_tall","brow_rot","brow_gap","brow_y"],["eye","iris","eye_size","eye_gap","eye_rot","eye_tall","eye_y"],["nose","nose_size","nose_y"],["mouth","mouth_y","mouth_size","mouth_tall","lip"],["beard","beard_color","stache","stache_size","stache_y"],["glasses","frame","glass_size","glass_y"],["mole","mole_size","mole_x","mole_y"],["color","outfit","shirt","accessory"]]
const JOINTS=["Bras gauche","Bras droit","Jambe G","Jambe D","Tête","Regard G","Regard D","Sourcils","Bouche","Ouverture"]
const LIMITS=[[0,150],[0,150],[-42,45],[-42,45],[-24,24],[0,100],[0,100],[-9,9],[-1,35],[45,170]]
const REST=[12,12,0,0,0,0,0,0,-1,100]
var parents=[0,1]
var ratio=50
var roll=423
var child
var rig
var slot=0
var zone=0
var pose=REST.duplicate()

func draw(app):
	prepare(app)
	if ui.route=="Fusion": fusion()
	else: poses()

static func blend(a,b,percent,number):
	var d=Data.fresh()
	d.name="Fusion"
	var random=RandomNumberGenerator.new()
	random.seed=number
	for keys in MIX:
		var parent=b if random.randi_range(1,100)<=percent else a
		for k in keys:
			d[k]=parent[k]
			if parent.custom.has(k): d.custom[k]=parent.custom[k]
	for k in ["height","weight"]: d[k]=roundi(lerpf(a[k],b[k],percent/100.0))
	return Store.valid_avatar(d)

func fusion():
	if roster.size()==1: roster.append(ui.demo(0))
	for i in 2:
		parents[i]%=roster.size()
		var d=roster[parents[i]]
		var x=16+i*(w-24)/2
		preview(d,80,116,true,x,(w-40)/2)
		button(d.name+"   ›",203,swap.bind(i),false,x,(w-40)/2)
	child=blend(roster[parents[0]],roster[parents[1]],ratio,roll)
	preview(child,264,h-471,true)
	title("Héritage du deuxième Mii",h-205,16)
	var bar=slider("Part en %",h-166,ratio,0,100,func(v): ratio=v)
	bar.drag_ended.connect(func(_changed): refresh())
	row(["Autre mélange","Retoucher   ›"],h-79,mix_action,1)

func mix_action(i):
	if i==0:
		roll=randi()
		refresh()
	else: ui.new_avatar("Fusion",blend(roster[parents[0]],roster[parents[1]],ratio,roll))

func swap(i):
	parents[i]=(parents[i]+1)%roster.size()
	if roster.size()>1 and parents[0]==parents[1]: parents[1-i]=(parents[1-i]+1)%roster.size()
	refresh()

static func apply_pose(a,values):
	for i in 2:
		a.arms[i].rotation.z=deg_to_rad(values[i])*(i*2-1)
		a.legs[i].rotation.z=deg_to_rad(values[i+2])*(i*2-1)
	a.head.rotation.z=deg_to_rad(values[4])
	a.head.get_child(0).expression(values[5]*0.01,values[6]*0.01,values[7],0,values[8],values[9]*0.01)

func poses():
	picker(76)
	rig=preview(person,134,h-568)
	apply_pose(rig,pose)
	row(["Corps","Visage"],h-425,switch_zone,zone)
	for j in 5:
		var k=j+zone*5
		slider(JOINTS[k],h-371+j*46,pose[k],LIMITS[k][0],LIMITS[k][1],adjust.bind(k))
	var labels=[]
	for n in 3: labels.append("Pose %d%s"%[n+1," •" if "pose%d_0"%n in ui.db.scores else ""])
	row(labels,h-133,recall,slot)
	row(["Réinitialiser","Enregistrer","Studio photo"],h-70,pose_action,2)

func adjust(v,k):
	pose[k]=v
	apply_pose(rig,pose)

func switch_zone(i):
	zone=i
	refresh()

func recall(i):
	slot=i
	for k in REST.size(): pose[k]=clampi(int(ui.db.scores.get("pose%d_%d"%[slot,k],REST[k])),LIMITS[k][0],LIMITS[k][1])
	refresh()

func pose_action(i):
	if i==2:
		ui.cast.clear()
		ui.add_actor(person)
		ui.cast[0].custom_pose=pose.duplicate()
		ui.arrange()
		ui.photo_tab=0
		ui.go("Studio photo")
	elif i==1:
		for k in pose.size(): ui.db.scores["pose%d_%d"%[slot,k]]=pose[k]
		ui.save()
		refresh()
		ui.toast("Pose %d enregistrée"%(slot+1))
	else:
		pose=REST.duplicate()
		refresh()
