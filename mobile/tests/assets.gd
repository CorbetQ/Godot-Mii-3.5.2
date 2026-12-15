extends SceneTree
# Validate every source file, including the alternate mesh variants.
const P=preload("res://scripts/portrait.gd")
const D=preload("res://scripts/avatar_data.gd")

const Island=preload("res://scripts/island.gd")
const Clothes=preload("res://scripts/island_clothes.gd")

func collection(errors):
	var counts={}
	for group in ["island","face","hair"]:
		var archive=Island.archive(group)
		if not archive:
			errors.append(group)
			continue
		var loaded=[0,0]
		for file in archive.get_files():
			var key=file.get_basename().get_file()
			if file.ends_with(".geo"):
				var mesh=Island.mesh(key,group)
				if not mesh or not mesh.get_surface_count() or not mesh.get_aabb().is_finite(): errors.append(file)
				loaded[0]+=1
			elif file.ends_with(".png"):
				var tex=Island.texture(key,file.begins_with("lo/"),group)
				if not tex or not tex.get_width(): errors.append(file)
				loaded[1]+=1
		counts[group]=loaded
	for slot in Clothes.STYLES.size():
		for id in Clothes.STYLES[slot].size():
			var key=Clothes.style_name(slot,id+1)
			var m=Island.mesh(key)
			if not m or not m.surface_get_format(0)&Mesh.ARRAY_FORMAT_BONES: errors.append(key)
	for i in 16:
		var head=Island.mesh("MiiHead%02d"%i,"face")
		if not head or not head.surface_get_format(0)&Mesh.ARRAY_FORMAT_TEX_UV2: errors.append(["head",i])
		var mask=Island.mesh("MiiHead%02dMask"%i,"face")
		var samples=0
		for v in mask.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var y=v.y*100-Island.HEAD_HEIGHT[i]
			if absf(v.x*100)>0.5 or y<9.5 or y>46: continue
			samples+=1
			if absf(Island.bridge(i+1,y,0)-v.z*100)>0.05: errors.append(["nose anchor",i,y])
		if samples<6: errors.append(["centre profile",i])
	for i in 19:
		var glasses=Island.mesh("MiiGlass%02d"%i)
		if not glasses or glasses.get_surface_count()!=3: errors.append(["glasses",i])
	if counts!={"island":[83,286],"face":[87,504],"hair":[1198,1001]}: errors.append(counts)
	print("Collection ",counts)

func _initialize():
	var errors=[]
	collection(errors)
	var meshes=0
	var textures=0
	for file in P.Catalog.HASHES:
		var id=file.get_basename()
		if file.ends_with(".glb"):
			var m=P.mesh_for(id)
			if not m or not m.get_surface_count(): errors.append(file)
			meshes+=1
		else:
			var t=P.texture_for(id)
			if not t or t.get_width()<1: errors.append(file)
			textures+=1
	for id in 12:
		var d=D.fresh()
		d.face=id
		if not P.has_face(d): errors.append("missing face "+str(id))
	for id in range(1,20):
		var pair=P.lenses(id).get_image()
		var original=P.texture_for("Glass_%d"%id).get_image()
		if pair.get_width()!=2*original.get_width(): errors.append("lens width")
		var other=pair.get_region(Rect2i(original.get_width(),0,original.get_width(),original.get_height()))
		other.flip_x()
		if other.get_data()!=original.get_data(): errors.append("asymmetric frame")
	if D.C.COMMON[8]!="000000" or D.C.COMMON[49]!="123f66": errors.append("color indices")
	if D.C.EYE_ZERO.size()!=80 or D.C.BROW_ZERO.size()!=28: errors.append("rotation tables")
	print("Meshes ",meshes,", textures ",textures,", asset failures ",errors)
	quit(0 if errors.is_empty() and meshes==589 and textures==248 else 1)
