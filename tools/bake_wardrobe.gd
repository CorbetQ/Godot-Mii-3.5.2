# One-time migration of the original procedural designs. Optional for artists.
# From a checkout that includes the old mobile/ sources and imports, run
# godot --headless --path mobile --script ../tools/bake_wardrobe.gd
# The Rust application and its build consume the resulting archive directly.
extends SceneTree

const Locks=preload("res://scripts/hair_parts.gd")
const Palette=preload("res://scripts/palette.gd")
const Actor=preload("res://scripts/puppet.gd")
const Pieces=preload("res://scripts/adornments.gd")
const Headwear=preload("res://scripts/headwear.gd")
const BASE=Color.RED
const EDGE=Color.GREEN
var archive=ZIPPacker.new()
var metadata={}

func write(name,bytes):
	assert(archive.start_file(name)==OK)
	assert(archive.write_file(bytes)==OK)
	assert(archive.close_file()==OK)

func flatten(node,root,batches):
	var t=root*node.transform
	for child in node.get_children(): flatten(child,t,batches)
	if not node is MeshInstance3D: return
	var mat=node.material_override
	var tint=mat.get_shader_parameter("tint")
	var finish=int(mat.get_shader_parameter("finish"))
	var key=[tint.to_html(false),finish]
	if not batches.has(key):
		batches[key]=[PackedVector3Array(),PackedVector3Array(),PackedInt32Array()]
	var batch=batches[key]
	var norm=t.basis.inverse().transposed()
	var mirror=t.basis.determinant()<0
	for s in node.mesh.get_surface_count():
		var a=node.mesh.surface_get_arrays(s)
		var start=batch[0].size()
		batch[0].append_array(t*a[Mesh.ARRAY_VERTEX])
		for n in a[Mesh.ARRAY_NORMAL]: batch[1].append((norm*n).normalized())
		var ix=a[Mesh.ARRAY_INDEX]
		for k in range(0,ix.size() if ix!=null else a[Mesh.ARRAY_VERTEX].size(),3):
			for j in ([0,2,1] if mirror else [0,1,2]):
				batch[2].append(start+(ix[k+j] if ix!=null else k+j))

func store(name,node):
	var batches={}
	flatten(node,Transform3D.IDENTITY,batches)
	var data=PackedInt32Array([batches.size()]).to_byte_array()
	metadata[name]=batches.keys()
	for k in batches:
		var b=batches[k]
		var nv=b[0].size()
		data.append_array(PackedInt32Array([nv,b[2].size(),0]).to_byte_array())
		data.append_array(b[0].to_byte_array())
		data.append_array(b[1].to_byte_array())
		data.resize(data.size()+20*nv)
		data.append_array(b[2].to_byte_array())
	write(name+".geo",data)
	node.free()

func _initialize():
	assert(archive.open(ProjectSettings.globalize_path("res://../native/src/model/wardrobe.pack"))==OK)
	var actor=Actor.new()
	var parent=Node3D.new()
	for front in [true,false]:
		for i in range(1,6):
			var item=MeshInstance3D.new()
			item.mesh=Locks.shape(front,i)
			item.material_override=Palette.paint(BASE)
			store(("fringe" if front else "back_hair")+str(i),item)
	for i in range(1,17):
		var h=Node3D.new()
		parent.add_child(h)
		Headwear.attach(h,i,BASE,EDGE,{"hat_size":20,"hat_lift":25,"hat_depth":20})
		store("hat%d"%i,h)
	for i in range(1,8):
		var neck=Node3D.new()
		if i<4: Pieces.classic_neck(actor,neck,i,BASE)
		else: Pieces.necklace(actor,neck,i,BASE,EDGE)
		store("neck%d"%i,neck)
		var bag=Node3D.new()
		if i<3: Pieces.classic_bag(actor,bag,i,BASE,EDGE)
		else: Pieces.pack(actor,bag,i,BASE,EDGE)
		store("bag%d"%i,bag)
	write("materials.json",JSON.stringify(metadata).to_utf8_buffer())
	archive.close()
	parent.free()
	for n in [actor.head,actor.body,actor.chest,actor.shoulders,actor.hips]: n.free()
	actor.free()
	quit()
