extends SceneTree
# Validate every source file, including the alternate mesh variants not shown
# in the editor. Do not generate or distribute any asset pack.
const P=preload("res://scripts/portrait.gd")
const D=preload("res://scripts/avatar_data.gd")

func _initialize():
	var errors=[]
	var meshes=0
	var textures=0
	if not P.open(OS.get_environment("PLAZA_TEST_PACK")):
		printerr("No portrait directory or valid ZIP")
		quit(1)
		return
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
