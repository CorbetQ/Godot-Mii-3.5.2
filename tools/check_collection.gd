extends SceneTree
const Store = preload("res://scripts/store.gd")
const D = preload("res://scripts/avatar_data.gd")
# Stress-test both mask resolutions and body extremes outside the main UI
# tests. Use the same entry points for joints and sharing as the application.
var problems=[]

func _initialize(): run.call_deferred()

func run():
	var stage=preload("res://scripts/stage.gd").new()
	root.add_child(stage)
	stage.setup(240,320,1.0)
	var max_size=0
	var coverage={}
	for i in 160:
		stage.mask_side=512 if i<80 else 256
		var d=D.fresh(i%8)
		d.height=127 if i%2 else 0
		d.weight=127 if i%4<2 else 0
		for k in D.EXTRAS:
			d[k]=1+i%D.EXTRA_LIMITS.get(k,5)
		if i%2: d.stubble3d=0
		else: d.island_beard=0
		d.eye_rot=i%8
		d.eye_size=i%9
		d.eye_tall=i%7
		d.pose=i%4
		d.mood=0
		d.outfit.island_top=i%24+1
		d.outfit.island_shoes=i%11+1
		d.outfit.island_bottom=i%5+1
		d.outfit.island_print=i%17+1
		d.outfit.island_suit=1+i%7 if i%80>=72 else 0
		var data=Store.encode(d).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
		max_size=maxi(max_size,data.size())
		var back=Store.decode(data.decompress_dynamic(8192,FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8())
		if back!=d: problems.append(["transfer",i])
		var actor=stage.make_actor(d,120,310,300,0.3)
		var face=actor.head.get_child(0)
		var rig=actor.get_node("Island")
		for item in rig.get_children():
			if item.name.begins_with("Cloth"): coverage[item.name]=true
		for blink in [0.,1.,0.]:
			face.expression(blink,blink,0.,0.,-1,1.)
			for side in 2:
				var eyelid=face.lashes[side][0]
				if not eyelid.global_transform.is_finite() or eyelid.visible!=(blink<0.45): problems.append(["blink",i])
			for j in 4: actor.flex(j,blink*(0.5 if j<2 else 0.7)*(1 if j%2 else -1))
			rig.synchronize()
			for bone in 10:
				if not rig.get_bone_pose(bone).is_finite(): problems.append(["bone",i,bone])
		actor.free()
		if i%12==0: await process_frame
	print("160 face + clothing + transfer tests, 2 LODs, unique garment models ",coverage.size()," max DEFLATE ",max_size," errors ",problems.slice(0,5))
	stage.queue_free()
	await process_frame
	quit(0 if problems.is_empty() and coverage.size()==47 else 1)
