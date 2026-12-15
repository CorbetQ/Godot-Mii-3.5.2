extends "res://scripts/pose_editor.gd"
const MIX=[["face","skin","lines","makeup"],["hair","hair_color","flip"],["brow","brow_color","brow_size","brow_tall","brow_rot","brow_gap","brow_y"],["eye","iris","eye_size","eye_gap","eye_rot","eye_tall","eye_y"],["nose","nose_size","nose_y"],["mouth","mouth_y","mouth_size","mouth_tall","lip"],["beard","beard_color","stache","stache_size","stache_y"],["glasses","frame","glass_size","glass_y"],["mole","mole_size","mole_x","mole_y"],["color","outfit","shirt","accessory"]]
var parents=[0,1]
var ratio=50
var roll=423
var child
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
	else: ui.start_creation("Fusion",blend(roster[parents[0]],roster[parents[1]],ratio,roll))

func swap(i):
	parents[i]=(parents[i]+1)%roster.size()
	if roster.size()>1 and parents[0]==parents[1]: parents[1-i]=(parents[1-i]+1)%roster.size()
	refresh()
