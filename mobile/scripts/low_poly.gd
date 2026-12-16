extends RefCounted

# Cluster in the bind pose, never on a posed skeleton or a shared source mesh.
# Mirror the grid around X, with a cell boundary between the two legs. The
# wide T-pose needs many more columns than a head at the same detail level.
static var cache={}
static func reset():
	cache.clear()

static func reduce(source,steps):
	if not source or source.has_meta("compact") or source.get_surface_count()!=1: return source
	if source is ArrayMesh and source.get_blend_shape_count(): return source
	if cache.has(source): return cache[source]
	var arrays=source.surface_get_arrays(0)
	var xyz=arrays[Mesh.ARRAY_VERTEX]
	var index=arrays[Mesh.ARRAY_INDEX]
	if xyz.size()<60 or index==null or index.size()<240: return source
	var bounds=source.get_aabb()
	var span=bounds.size[bounds.size.max_axis_index()]
	if span<0.0001: return source
	var scale=steps/span
	var center=bounds.get_center()
	var origin=Vector3(0.0 if arrays[Mesh.ARRAY_BONES]!=null else 0.5,0.5,0.5)
	var cells={}
	var groups=[]
	var remap=PackedInt32Array()
	remap.resize(xyz.size())
	for i in xyz.size():
		var cell=Vector3i(((xyz[i]-center)*scale+origin).floor())
		if not cells.has(cell): cells[cell]=[Vector3.ZERO,0,i,INF]
		var group=cells[cell]
		group[0]+=xyz[i]
		group[1]+=1
		groups.append(group)

	for group in cells.values(): group[0]/=group[1]
	# Keep a single set of bone weights per cluster, chosen at the closest
	# original vertex. Otherwise the simplified joint splits when animated.
	for i in xyz.size():
		var group=groups[i]
		var distance=group[0].distance_squared_to(xyz[i])
		if distance<group[3]:
			group[2]=i
			group[3]=distance
	for i in xyz.size():
		var group=groups[i]
		remap[i]=group[2]
		xyz[i]=group[0]
	var faces=PackedInt32Array()
	var used={}
	for i in range(0,index.size(),3):
		var a=remap[index[i]]
		var b=remap[index[i+1]]
		var c=remap[index[i+2]]
		if a==b or b==c or a==c: continue
		var lo=mini(a,mini(b,c))
		var hi=maxi(a,maxi(b,c))
		var tri=Vector3i(lo,a+b+c-lo-hi,hi)
		if used.has(tri): continue
		used[tri]=true
		faces.append(a)
		faces.append(b)
		faces.append(c)
	if faces.size()<48 or faces.size()>=index.size(): return source
	arrays[Mesh.ARRAY_VERTEX]=xyz
	# Compact the entire vertex buffer, including four/eight joint streams.
	# Every attribute uses the same permutation as the position and index.
	var packed={}
	for i in faces.size():
		var vertex=faces[i]
		if not packed.has(vertex): packed[vertex]=packed.size()
		faces[i]=packed[vertex]
	var vertices=packed.keys()
	for slot in Mesh.ARRAY_INDEX:
		var src=arrays[slot]
		if src==null: continue
		var stride=src.size()/xyz.size()
		var dst=src.slice(0,vertices.size()*stride)
		for j in vertices.size():
			for k in stride: dst[j*stride+k]=src[vertices[j]*stride+k]
		arrays[slot]=dst
	arrays[Mesh.ARRAY_INDEX]=faces
	var result=ArrayMesh.new()
	var flags=Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if arrays[Mesh.ARRAY_BONES]!=null and arrays[Mesh.ARRAY_BONES].size()==8*vertices.size() else 0
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},flags)
	result.surface_set_material(0,source.surface_get_material(0))
	if cache.size()>=192: cache.erase(cache.keys().front())
	cache[source]=result
	return result

static func actor(person):
	for part in person.find_children("*","MeshInstance3D",true,false):
		# Keep the separate face decal, glasses and other thin parts intact.
		if not part.mesh or not part.material_override is ShaderMaterial: continue
		if part.mesh is SphereMesh:
			var ball=part.mesh.duplicate()
			ball.radial_segments=8
			ball.rings=4
			part.mesh=ball
			continue
		if part.mesh is PrimitiveMesh: continue
		var shader=part.material_override.shader
		var steps=8.0
		if shader==preload("res://scripts/complexion.gdshader"): steps=7.0
		elif shader==preload("res://scripts/hair.gdshader"): steps=10.0
		elif part.name.begins_with("MiiNose") or part.name.begins_with("Nose"): steps=5.0
		elif part.name.begins_with("Cloth"):
			steps=23.0 if part.mesh.get_aabb().size.x>0.85 else 10.0
		elif part.name.begins_with("Body"): steps=28.0
		elif part.mesh.get_aabb().size.length()<1.2: continue
		part.mesh=reduce(part.mesh,steps)
