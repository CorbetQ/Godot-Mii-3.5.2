extends RefCounted
# Optional user-authored accessories. Only an opaque content ID goes into
# the local outfit. No file names, filesystem paths or model data in a QR.
const DIR="user://pieces/"
const MAX_FILE=5000000
const MAX_STORED=32*1024*1024
static var cache={}

static func exists(id):
	return id.length()==64 and id.is_valid_hex_number(false) and FileAccess.file_exists(DIR+id+".glb")

static func digest(raw):
	var ctx=HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(raw)
	return ctx.finish().hex_encode()

static func number(n,limit):
	return typeof(n) in [TYPE_INT,TYPE_FLOAT] and n>=0 and n<=limit and n==int(n)

# Parse the container before letting the glTF importer see a byte. A single
# embedded BIN is sufficient. No external URI, animation, skin or mandatory extension.
static func supported(bytes):
	if bytes.size()<48 or bytes.size()>MAX_FILE: return false
	if bytes.decode_u32(0)!=0x46546c67 or bytes.decode_u32(4)!=2 or bytes.decode_u32(8)!=bytes.size(): return false
	var end=20+bytes.decode_u32(12)
	if end+8>=bytes.size() or end>524288 or bytes.decode_u32(16)!=0x4e4f534a: return false
	if bytes.decode_u32(end+4)!=0x004e4942 or bytes.decode_u32(end)+end+8!=bytes.size(): return false
	var json=JSON.new()
	if json.parse(bytes.slice(20,end).get_string_from_utf8())!=OK: return false
	var doc=json.data
	if not doc is Dictionary: return false
	if doc.get("extensionsUsed",[]) not in [[],["GODOT_single_root"]]: return false
	for k in ["skins","animations","cameras","extensionsRequired","extensions"]:
		if doc.has(k): return false
	for key in ["meshes","nodes","buffers","bufferViews","accessors","images","materials","textures"]:
		var items=doc.get(key,[])
		if not items is Array or items.size()>256: return false
		for item in items:
			if not item is Dictionary or item.has("uri") or item.has("extensions"): return false
	if not doc.has_all(["meshes","nodes","buffers","bufferViews","accessors"]): return false
	if not doc.get("asset") is Dictionary or doc.asset.get("version")!="2.0": return false
	if doc.meshes.is_empty() or doc.meshes.size()>24 or doc.nodes.size()>64 or doc.buffers.size()!=1: return false
	var length=bytes.size()-end-8
	if not number(doc.buffers[0].get("byteLength"),length): return false
	var vertices=0
	for acc in doc.accessors:
		if acc.has("sparse") or not number(acc.get("count"),60000): return false
		vertices+=int(acc.count)
		if vertices>240000: return false
	for view in doc.bufferViews:
		if view.get("buffer")!=0 or not number(view.get("byteOffset",0),length) or not number(view.get("byteLength"),length): return false
		if view.get("byteOffset",0)+view.byteLength>length: return false
	var pixels=0
	for item in doc.get("images",[]):
		if not number(item.get("bufferView"),doc.bufferViews.size()-1): return false
		var view=doc.bufferViews[int(item.bufferView)]
		var offset=end+8+int(view.get("byteOffset",0))
		if item.get("mimeType")!="image/png" or view.byteLength<33: return false
		if bytes.slice(offset,offset+8).hex_encode()!="89504e470d0a1a0a": return false
		var size=bytes.slice(offset+16,offset+24)
		size.bswap32()
		var x=size.decode_u32(0)
		var y=size.decode_u32(4)
		if x>1024 or y>1024 or x==0 or y==0: return false
		pixels+=x*y
		if pixels>2097152: return false
	var counts=[]
	for mesh in doc.meshes:
		if not mesh.get("primitives") is Array or mesh.primitives.size()>12: return false
		var count=0
		for surface in mesh.primitives:
			if not surface is Dictionary or surface.has("targets") or surface.has("extensions") or surface.get("mode",4)!=4: return false
			if not surface.get("attributes") is Dictionary: return false
			var idx=surface.get("indices",surface.attributes.get("POSITION"))
			if not number(idx,doc.accessors.size()-1): return false
			count+=int(doc.accessors[int(idx)].count)
		counts.append(count)
	var parents={}
	var count=0
	for i in doc.nodes.size():
		var node=doc.nodes[i]
		if node.has("mesh"):
			if not number(node.mesh,counts.size()-1): return false
			count+=counts[int(node.mesh)]
		if not node.get("children",[]) is Array: return false
		for child in node.get("children",[]):
			if not number(child,doc.nodes.size()-1) or parents.has(int(child)): return false
			parents[int(child)]=i
	for i in doc.nodes.size():
		var ancestor=i
		for depth in 16:
			if not parents.has(ancestor): break
			ancestor=parents[ancestor]
			if depth==15: return false
	return count>=3 and count<=60000

static func parse(bytes):
	if not supported(bytes): return {}
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_buffer(bytes,"",state)!=OK: return {}
	var nodes=state.get_nodes()
	var parts=[]
	var bounds=AABB()
	# Instantiate only mesh resources. Never add imported scene nodes.
	for node in nodes:
		if node.mesh<0: continue
		var xf=node.xform
		var parent=node.parent
		while parent>=0:
			xf=nodes[parent].xform*xf
			parent=nodes[parent].parent
		var mesh=state.get_meshes()[node.mesh].mesh.get_mesh()
		if not mesh or not xf.is_finite(): return {}
		var box=xf*mesh.get_aabb()
		if not box.is_finite(): return {}
		bounds=bounds.merge(box) if parts else box
		parts.append([mesh,xf])
	if not parts or bounds.get_longest_axis_size()<0.00001: return {}
	return {"parts":parts,"bounds":bounds}

static func put(id,data):
	if cache.size()>=4: cache.erase(cache.keys().front())
	cache[id]=data

static func install(raw):
	var data=parse(raw)
	if not data: return ""
	var id=digest(raw)
	if not exists(id):
		var dir=DirAccess.open("user://")
		if not dir.dir_exists("pieces") and dir.make_dir("pieces")!=OK: return ""
		var used=raw.size()
		for file in DirAccess.get_files_at(DIR):
			var item=FileAccess.open(DIR+file,FileAccess.READ)
			if item: used+=item.get_length()
		if used>MAX_STORED: return ""
		var out=FileAccess.open(DIR+id+".glb",FileAccess.WRITE)
		if not out: return ""
		var ok=out.store_buffer(raw)
		out.close()
		if not ok:
			DirAccess.remove_absolute(DIR+id+".glb")
			return ""
	put(id,data)
	return id

static func attach(actor,o):
	var id=o.model
	if not cache.has(id):
		if not exists(id): return
		var bytes=FileAccess.get_file_as_bytes(DIR+id+".glb")
		if digest(bytes)!=id: return
		var data=parse(bytes)
		if not data: return
		put(id,data)
	var data=cache[id]
	var parent=actor.head if o.anchor==0 else actor.chest.get_node("Jersey")
	var node=Node3D.new()
	node.name="Personal"
	parent.add_child(node)
	var bounds=data.bounds
	var unit=1.0/bounds.get_longest_axis_size()
	for part in data.parts:
		var obj=MeshInstance3D.new()
		obj.mesh=part[0]
		obj.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*unit),-bounds.get_center()*unit)*part[1]
		node.add_child(obj)
	fit(actor,o)

static func fit(actor,o):
	var parent=actor.head if o.anchor==0 else actor.chest.get_node("Jersey")
	var node=parent.get_node_or_null("Personal")
	if not node: return
	var span=[1.38,0.323,0.67][o.anchor]
	var at=[Vector3(0,0.734,0),Vector3(0,0.714,0.282),Vector3(0,0.706,-0.337)][o.anchor]
	node.position=at+Vector3(0,o.rise3d-50,o.depth3d-50)*(0.014 if o.anchor==0 else 0.006)
	node.scale=Vector3.ONE*span*(0.25+o.size3d*0.01)
	node.rotation.y=deg_to_rad(o.turn3d-180)+(PI if o.anchor==2 else 0.0)


static func clean(references):
	var removed=0
	for file in DirAccess.get_files_at(DIR):
		if file.get_extension()!="glb": continue
		var id=file.get_basename()
		if not exists(id) or references.contains(id): continue
		if DirAccess.remove_absolute(DIR+file)==OK:
			cache.erase(id)
			removed+=1
	return removed
