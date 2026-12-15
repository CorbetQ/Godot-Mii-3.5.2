extends SceneTree
# Exercise every dedicated mirror, hat, position, decoration and shared style.
const D=preload("res://scripts/avatar_data.gd")
const H=preload("res://scripts/island_hair.gd")
const Store=preload("res://scripts/store.gd")
const Convert=preload("res://scripts/console_mii.gd")
var problems=[]
var meshes={}
var cases=0

func _initialize(): run.call_deferred()

func exercise(d,hat,low):
	var holder=Node3D.new()
	if not H.build(holder,d,0,low,hat): problems.append(["build",cases])
	for obj in holder.get_children():
		meshes[obj.name]=true
		for deco in obj.get_children(): meshes[deco.name]=true
		if not obj.mesh.get_aabb().is_finite(): problems.append(["geometry",obj.name])
		if not obj.material_override.get_shader_parameter("island_locks"): problems.append(["texture",obj.name])
	holder.free()
	if Store.decode(Store.encode(d))!=d: problems.append(["transfer",cases])
	cases+=1

func run():
	var d=D.fresh(0)
	var attrs={"All":"island_hair","AllLegacy":"legacy_hair","Front":"island_front","Back":"island_back"}
	for group in attrs:
		for n in H.catalog()[group].size():
			H.select(d,attrs[group],n+1)
			if group=="AllLegacy" and Convert.convert(d,true).hair!=int(H.catalog()[group][n]): problems.append(["console",n])
			for hat in [false,true]:
				for mirror in [0,1]:
					d.flip=mirror
					exercise(d,hat,mirror==1)
	for back in H.catalog().Back.size():
		for pin in range(1,H.POINTS.size()):
			if not H.has_pin(back+1,pin): continue
			H.select(d,"island_back",back+1)
			for style in H.catalog().Parts.size():
				if not H.has_part(style+1,pin): continue
				H.select(d,"hair_part",style+1)
				H.select(d,"hair_pin",pin)
				if d.hair_pin!=pin or d.island_back!=back+1: problems.append(["anchor",pin,style])
				for hat in [false,true]:
					d.flip=int(hat)
					exercise(d,hat,hat)
	H.select(d,"island_hair",H.SHAVED)
	exercise(d,false,false)
	if Convert.convert(d,true).hair!=30: problems.append("shaved")
	var missing=[]
	for file in H.Island.archive("hair").get_files():
		if file.begins_with("MiiHair") and file.ends_with(".geo") and not file.get_basename() in meshes:
			missing.append(file)
	print(cases," cases, ",meshes.size()," unique meshes, ",missing.size()," missing ",missing.slice(0,6),", errors ",problems.slice(0,4))
	quit(0 if problems.is_empty() and not missing and meshes.size()==1185 else 1)
