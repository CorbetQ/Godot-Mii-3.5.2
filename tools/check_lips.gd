extends SceneTree
# Compare actual alpha rendered by the mobile canvas shader with the source
# colour channels at native size. Use a display, not the headless renderer.
const Portrait=preload("res://scripts/portrait.gd")
const Island=preload("res://scripts/island.gd")
var failures=[]
var counts={"clear":0,"teeth":0,"ink":0}

func _initialize(): run.call_deferred()

func exercise(island):
	var n=55 if island else 52
	var face=Portrait.new()
	root.add_child(face)
	var vp=SubViewport.new()
	face.add_child(vp)
	face.mask=vp
	vp.transparent_bg=true
	vp.disable_3d=true
	var cell=Island.face_tex("Mouth000").get_size() if island else Portrait.texture_for("Mouth_0").get_size()
	vp.size=Vector2i(cell*Vector2(11,10))
	var masked=[]
	for row in 2:
		face.hide_lipstick=row==1
		for i in n:
			var center=cell*(Vector2(i%11,int(i/11)+5*row)+Vector2(0.5,0.5))
			var item=face.decal("Mouth_%d"%i,center.x,center.y,1,1,Color.RED,false,0,2,Color.MAGENTA,Island.mouths(i+1) if island else "")
			if not item or item.texture.get_size()!=cell:
				failures.append(["missing or unexpected size",island,i])
				continue
			if row:
				masked.append([i,item])
				if i in Island.NO_LIP and item.texture!=Island.face_tex("Mouth%03d_NoLip"%i):
					failures.append(["outline",island,i])
	vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var actual=vp.get_texture().get_image()
	var folder=OS.get_environment("PLAZA_CAPTURES")
	if folder and island: actual.save_png(folder.path_join("mouths.png"))
	for pair in masked:
		var item=pair[1]
		var src=item.texture.get_image()
		var pos=Vector2i(item.position-cell/2)
		var errors=0
		var strokes=0
		for y in src.get_height():
			for x in src.get_width():
				var p=src.get_pixel(x,y)
				if p.a<0.99: continue
				var q=actual.get_pixel(pos.x+x,pos.y+y)
				if p.b>0.99:
					counts.teeth+=1
					if q.a<0.95 or q.r<0.95: errors+=1
				elif p.r+p.g>0.99 and p.b<0.01:
					counts.clear+=1
					if q.a>0.03: errors+=1
				# Some classic textures encode linework as 040000.
				elif p.r+p.g+p.b<0.022:
					strokes+=1
					counts.ink+=1
					if q.a<0.96 or q.r>0.04: errors+=1
		if errors or not strokes: failures.append(["pixels",island,pair[0],errors,strokes])
	face.queue_free()
	await process_frame

func run():
	await exercise(true)
	await exercise(false)
	print("Mouth pixels ",counts," failures ",failures.size()," ",failures.slice(0,6))
	quit(int(not failures.is_empty() or counts.clear==0 or counts.teeth==0 or counts.ink==0))
