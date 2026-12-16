extends RefCounted

# A single, self-contained glTF 2.0 scene. Export only the selected puppet,
# never its stage, scripts, cameras, file paths or avatar dictionary.
const Materials=preload("res://scripts/model_materials.gd")
const LIMIT=32*1024*1024
var maps=Materials.new()
var binary=StreamPeerBuffer.new()
var doc={"asset":{"version":"2.0","generator":"Mii Plaza"},"scene":0,"scenes":[{"nodes":[0]}],
	"nodes":[],"buffers":[],"bufferViews":[],"accessors":[],"meshes":[],"images":[],"textures":[],
	"samplers":[{"wrapS":33071,"wrapT":33071},{},{"magFilter":9728,"minFilter":9728,"wrapS":33071,"wrapT":33071}]}
var triangles=0
var problem=""
var pivots={}
var origin
var groups={}

func prepare(actor):
	maps.prepare(actor)

func align():
	while binary.get_position()%4: binary.put_u8(0)

func block(bytes,target=0):
	align()
	var entry={"buffer":0,"byteOffset":binary.get_position(),"byteLength":bytes.size()}
	if target: entry.target=target
	binary.put_data(bytes)
	doc.bufferViews.append(entry)
	return doc.bufferViews.size()-1

func accessor(values,type,component=5126):
	var indices=type=="SCALAR"
	var view=block(values.to_byte_array(),34963 if indices else 34962)
	doc.accessors.append({"bufferView":view,"componentType":component,"count":values.size(),"type":type})
	return doc.accessors.size()-1

static func xyz(v):
	return [v.x,v.y,v.z]

func group(node,label):
	var offset=origin*node.global_position
	groups[node]=doc.nodes.size()
	pivots[node]=offset
	doc.nodes.append({"name":label,"translation":xyz(offset),"children":[]})

func anchor(part,actor):
	var cur=part
	while cur!=actor:
		if groups.has(cur): return cur
		cur=cur.get_parent()
	return actor

func capture(actor):
	origin=actor.global_transform.affine_inverse()
	group(actor,"Mii")
	group(actor.head,"Tête")
	group(actor.chest,"Torse")
	for i in 2:
		group(actor.arms[i],["Bras D","Bras G"][i])
		group(actor.legs[i],["Jambe D","Jambe G"][i])
	for skeleton in actor.find_children("*","Skeleton3D",true,false):
		if skeleton.has_method("synchronize"): group(skeleton,"Tenue Île")
	for part in actor.find_children("*","MeshInstance3D",true,false):
		if not part.is_visible_in_tree() or not part.mesh: continue
		var owner=anchor(part,actor)
		var tf=origin*part.global_transform
		tf.origin-=pivots[owner]
		if not tf.is_finite() or absf(tf.basis.determinant())<1e-14: continue
		var primitives=[]
		for surface in part.mesh.get_surface_count():
			var material=part.get_active_material(surface)
			var spec=maps.describe(material)
			if maps.failed: return fail("Texture manquante ou matériau incompatible")
			if not spec: continue
			var prim=primitive(part,surface,tf,material,spec)
			if not prim: return fail("Géométrie incompatible")
			primitives.append(prim)
		if primitives:
			var title=str(part.name)
			if title.begins_with("@") or title.begins_with("MeshInstance"):
				title=maps.materials[primitives[0].material].name
			doc.nodes[groups[owner]].children.append(doc.nodes.size())
			doc.nodes.append({"name":title,"mesh":doc.meshes.size()})
			doc.meshes.append({"name":title,"primitives":primitives})
		if binary.get_position()>LIMIT: return fail("Modèle trop volumineux")
	if not doc.meshes or not doc.nodes[1].children: return fail("Visage indisponible")
	# Whole outfits can replace every classic limb. Exclude unused pivots.
	var active=[doc.nodes[0]]
	for i in range(1,groups.size()):
		if doc.nodes[i].children:
			doc.nodes[0].children.append(active.size())
			active.append(doc.nodes[i])
	var delta=groups.size()-active.size()
	for group_node in active.slice(1):
		for j in group_node.children.size(): group_node.children[j]-=delta
	active.append_array(doc.nodes.slice(groups.size()))
	doc.nodes=active
	doc.materials=maps.materials
	for row in maps.textures:
		var encoded=row[0].save_png_to_buffer()
		if encoded.is_empty(): return fail("Image illisible")
		doc.textures.append({"source":doc.images.size(),"sampler":row[1]})
		doc.images.append({"name":row[2],"mimeType":"image/png","bufferView":block(encoded)})
		if binary.get_position()>LIMIT: return fail("Textures trop volumineuses")
	if not doc.images: return fail("Visage indisponible")
	return finish()

func fail(reason):
	problem=reason
	return PackedByteArray()

# Island clothing uses an independent, weighted ten-joint skeleton. Bake
# current joint transforms instead of exporting the garment's rest pose.
static func skin(part,a,v,n):
	var bones=a[Mesh.ARRAY_BONES]
	if bones==null: return true
	var skeleton=part.get_node_or_null(part.skeleton)
	if not skeleton is Skeleton3D or not part.skin: return false
	var weight=a[Mesh.ARRAY_WEIGHTS]
	var stride=bones.size()/v.size()
	var transforms=[]
	var normal_matrices=[]
	for j in part.skin.get_bind_count():
		var pose=skeleton.get_bone_global_pose(part.skin.get_bind_bone(j))*part.skin.get_bind_pose(j)
		transforms.append(pose)
		normal_matrices.append(pose.basis.inverse().transposed())
	for i in v.size():
		var point=Vector3.ZERO
		var normal=Vector3.ZERO
		var total=0.0
		for k in stride:
			var slot=i*stride+k
			var w=weight[slot]
			if w<=0: continue
			var j=bones[slot]
			if j>=transforms.size(): return false
			point+=w*(transforms[j]*v[i])
			normal+=w*(normal_matrices[j]*n[i])
			total+=w
		if total>0:
			v[i]=point/total
			n[i]=normal.normalized()
	return true

static func deform(mat,v,n):
	if not mat is ShaderMaterial or mat.shader not in [Materials.HAIR,Materials.CEL,Materials.SKIN]: return
	var fitted=mat.get_shader_parameter("fitted_hat")
	var lining_radius=mat.get_shader_parameter("lining_radius") if fitted else 0.0
	var to_lining=mat.get_shader_parameter("to_lining") if fitted else null
	var from_lining=mat.get_shader_parameter("from_lining") if fitted else null
	var shorten=mat.shader==Materials.HAIR and mat.get_shader_parameter("shorten")
	var tucked=mat.shader!=Materials.SKIN and mat.get_shader_parameter("tucked")
	var flexion=mat.get_shader_parameter("flexion") if mat.shader==Materials.CEL else 0
	if not (shorten or tucked or flexion or fitted): return
	var hinge=mat.get_shader_parameter("hinge") if flexion else null
	var depth=mat.get_shader_parameter("depth_hinge") if flexion and mat.get_shader_parameter("depth_bend") else null
	for i in v.size():
		var p=v[i]
		if shorten:
			var f=smoothstep(12,24,p.z)*smoothstep(25,37,p.y)*(1.0-smoothstep(38,55,p.y))
			p+=Vector3(0,5.5,-1.4)*f
		if tucked:
			var scale_xz=lerpf(1,minf(1,25.0/maxf(0.1,Vector2(p.x,p.z).length())),smoothstep(42,54,p.y))
			p=Vector3(p.x*scale_xz,minf(p.y,52),p.z*scale_xz)
		if fitted:
			var q=to_lining*p
			if mat.shader==Materials.HAIR: q.y+=0.20*smoothstep(-0.56,-0.10,q.y)*smoothstep(0.20,0.81,-q.z)
			var t=smoothstep(-0.25,-0.025,q.y)
			q.y=minf(q.y,0.82)
			var radius=lining_radius-0.60*pow(maxf(q.y,0.0),2)
			var shrink=lerpf(1,minf(1,radius/maxf(Vector2(q.x,q.z).length(),0.001)),t)
			p=from_lining*Vector3(q.x*shrink,q.y,q.z*shrink)
		if flexion:
			var angle=flexion*(1.0-smoothstep(-0.049,0.049,p.y-hinge.y))
			var axis=Vector3.RIGHT if depth else Vector3.BACK
			var pivot=Vector3(hinge.x,hinge.y,depth.x if depth else 0.0)
			var aspect=Vector3(hinge.z,1,depth.y if depth else 1.0)
			p=pivot+((p-pivot)*aspect).rotated(axis,angle)/aspect
			n[i]=n[i].rotated(axis,angle)
		v[i]=p

func primitive(part,surface,tf,mat,spec):
	var a=part.mesh.surface_get_arrays(surface)
	var v=a[Mesh.ARRAY_VERTEX]
	if v==null or v.is_empty(): return {}
	var index=a[Mesh.ARRAY_INDEX]
	if index==null or index.is_empty():
		index=PackedInt32Array()
		index.resize(v.size())
		for i in v.size(): index[i]=i
	if index.size()%3: return {}
	var n=a[Mesh.ARRAY_NORMAL]
	if n==null:
		n=PackedVector3Array()
		n.resize(v.size())
		for i in range(0,index.size(),3):
			var dir=(v[index[i+2]]-v[index[i]]).cross(v[index[i+1]]-v[index[i]])
			for k in 3: n[index[i+k]]+=dir
	var attr={}
	if mat is ShaderMaterial and mat.shader==Materials.HAIR:
		attr.COLOR_0=accessor(Materials.locks(mat,v,a[Mesh.ARRAY_COLOR]),"VEC4")
	if not skin(part,a,v,n): return {}
	deform(mat,v,n)
	var normals=tf.basis.inverse().transposed()
	var lo=Vector3.INF
	var hi=-Vector3.INF
	for i in v.size():
		v[i]=tf*v[i]
		n[i]=(normals*n[i]).normalized()
		if not v[i].is_finite() or not n[i].is_finite(): return {}
		if n[i].is_zero_approx(): n[i]=Vector3.UP
		lo=lo.min(v[i])
		hi=hi.max(v[i])
	# Godot fronts wind clockwise. Mirroring the haircut already flips them.
	if tf.basis.determinant()>0:
		for i in range(0,index.size(),3):
			var temp=index[i+1]
			index[i+1]=index[i+2]
			index[i+2]=temp
	attr.POSITION=accessor(v,"VEC3")
	doc.accessors[attr.POSITION].min=xyz(lo)
	doc.accessors[attr.POSITION].max=xyz(hi)
	attr.NORMAL=accessor(n,"VEC3")
	if spec.uv:
		var uv=a[Mesh.ARRAY_TEX_UV]
		if uv==null: return {}
		if spec.scale_u!=1:
			for i in uv.size(): uv[i].x*=spec.scale_u
		attr.TEXCOORD_0=accessor(uv,"VEC2")
		if maps.materials[spec.id].has("normalTexture"):
			attr.TANGENT=accessor(tangents(v,n,uv,index),"VEC4")
	triangles+=index.size()/3
	return {"attributes":attr,"indices":accessor(index,"SCALAR",5125),"material":spec.id}

# Compute a handed tangent frame after posing, including mirrored UVs.
static func tangents(v,n,uv,index):
	var u=PackedVector3Array()
	var b=PackedVector3Array()
	u.resize(v.size())
	b.resize(v.size())
	for i in range(0,index.size(),3):
		var a=index[i]
		var j=index[i+1]
		var k=index[i+2]
		var s=uv[j]-uv[a]
		var t=uv[k]-uv[a]
		var det=s.cross(t)
		if absf(det)<1e-10: continue
		var edge1=v[j]-v[a]
		var edge2=v[k]-v[a]
		var along=(edge1*t.y-edge2*s.y)/det
		var across=(edge2*s.x-edge1*t.x)/det
		for p in [a,j,k]:
			u[p]+=along
			b[p]+=across
	var result=PackedVector4Array()
	for i in v.size():
		var axis=n[i]
		var tangent=axis.cross(u[i]).cross(axis)
		if tangent.length_squared()<1e-12: tangent=axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT)
		tangent=tangent.normalized()
		var sign_w=-1 if axis.cross(tangent).dot(b[i])<0 else 1
		result.append(Vector4(tangent.x,tangent.y,tangent.z,sign_w))
	return result

func finish():
	align()
	doc.buffers=[{"byteLength":binary.get_size()}]
	var text=JSON.stringify(doc,"",false,true).to_utf8_buffer()
	while text.size()%4: text.append(32)
	var out=StreamPeerBuffer.new()
	out.put_u32(0x46546c67)
	out.put_u32(2)
	out.put_u32(28+text.size()+binary.get_size())
	out.put_u32(text.size())
	out.put_u32(0x4e4f534a)
	out.put_data(text)
	out.put_u32(binary.get_size())
	out.put_u32(0x004e4942)
	out.put_data(binary.data_array)
	return out.data_array
