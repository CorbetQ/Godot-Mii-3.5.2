extends RefCounted

# Reduce the triangle list in bind space. Retain the representative vertex's
# original UVs, bone indices and weights. Never edit the pooled source meshes.
static var cache={}
static func reset():
	cache.clear()

static func reduce(source):
	if not source or source.has_meta("compact") or source.get_surface_count()!=1 or (source is ArrayMesh and source.get_blend_shape_count()): return source
	if cache.has(source): return cache[source]
	var arrays=source.surface_get_arrays(0)
	var xyz=arrays[Mesh.ARRAY_VERTEX]
	var index=arrays[Mesh.ARRAY_INDEX]
	if xyz.size()<94 or index==null or index.size()<360: return source
	var bounds=source.get_aabb()
	var span=bounds.size[bounds.size.max_axis_index()]
	if span<0.0001: return source
	var scale=(46.0 if arrays[Mesh.ARRAY_BONES]!=null else (14.0 if xyz.size()>1200 else 9.0))/span
	var cells={}
	var remap=PackedInt32Array()
	remap.resize(xyz.size())
	for i in xyz.size():
		var cell=Vector3i((xyz[i]-bounds.position)*scale)
		if not cells.has(cell): cells[cell]=i
		remap[i]=cells[cell]
	var faces=PackedInt32Array()
	for i in range(0,index.size(),3):
		var a=remap[index[i]]
		var b=remap[index[i+1]]
		var c=remap[index[i+2]]
		if a!=b and b!=c and a!=c:
			faces.append(a)
			faces.append(b)
			faces.append(c)
	if faces.size()<48 or faces.size()>=index.size(): return source
	arrays[Mesh.ARRAY_INDEX]=faces
	var result=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,source.surface_get_material(0))
	if cache.size()>=192: cache.erase(cache.keys().front())
	cache[source]=result
	return result

static func actor(person):
	for part in person.find_children("*","MeshInstance3D",true,false):
		# Decals must sit on the unbroken facial shell. A flat normal in the
		# fragment shader still gives the skin a faceted appearance.
		if not part.material_override is ShaderMaterial: continue
		# Keep tiny accessories and layered garments in register.
		if part.mesh is PrimitiveMesh: continue
		if part.mesh and part.mesh.get_aabb().size.length()<1.2 and part.material_override.shader!=preload("res://scripts/hair.gdshader"): continue
		if part.material_override.shader==preload("res://scripts/complexion.gdshader"): continue
		if part.name.begins_with("MiiNose") or part.name.begins_with("Nose"): continue
		part.mesh=reduce(part.mesh)
