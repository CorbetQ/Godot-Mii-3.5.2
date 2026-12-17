extends RefCounted

# Render the selected feature at thumbnail resolution, not by enlarging a
# low-res portrait. Only change the temporary model used for the button.
const Hair=preload("res://scripts/island_hair.gd")
const Island=preload("res://scripts/island.gd")
const Portrait=preload("res://scripts/portrait.gd")
const EYES=["island_eye","island_brow","lid","lash","sparkle","hide_eyeshadow"]
const HAIR=["island_hair","legacy_hair","island_front","island_back","hair_part","hair_pin","hair_tone","flip"]
const FRAME=preload("res://scripts/thumbnail.gdshader")

static func decorate(img):
	var m=ShaderMaterial.new()
	m.shader=FRAME
	img.material=m

static func render(stage,d,key,rear):
	var angle=PI if rear else 0.0
	# Wider tiles in landscape can use the full row width. Keep the
	# vertical field of view and adjust the framing of horizontal pieces.
	var aspect=float(stage.vp.size.x)/stage.vp.size.y
	d.pose=0
	d.erase("meme_id")
	if key!="mood": d.mood=0
	d.outfit.hat=0
	d.accessory=0
	if key in EYES or key in ["island_nose","wrinkle_up","wrinkle_low","blush3d","mole","ears"]:
		d.glasses=0
		d.glasses3d=0
	if key in EYES or key in ["wrinkle_up","ears","island_face","mole"]:
		d.island_hair=Hair.SHAVED
		d.legacy_hair=0
		d.island_front=0
		d.island_back=0
	if key in ["island_mouth","island_nose"]:
		d.island_stache=0
		d.stache=0
		d.island_beard=0
		d.beard=0
		d.stubble3d=0
	if key=="island_back":
		d.hair_part=0
		d.hair_pin=0
	if key=="ears": angle=-0.65
	var actor=stage.put(d,60,120,120,angle)
	var face=actor.head.get_child(0)
	if key=="island_nose":
		for sprite in face.mask.get_children(): sprite.visible=false
		if stage.console in [5,6,7]:
			for part in face.get_children():
				if part is MeshInstance3D: part.visible=part.name.begins_with("MiiNose")
	var offset=Island.HEAD_HEIGHT[d.island_face-1] if d.island_face else Portrait.HEAD_OFFSET[d.face]
	if key in HAIR:
		if key=="hair_pin":
			# The whole head gives each placement a common reference frame.
			stage.fit_portrait(actor)
			return
		var group="MiiHair"
		if key=="island_front": group="MiiHairFront"
		if key=="island_back": group="MiiHairBack"
		if key=="hair_part": group="MiiHairParts"
		var area=Rect2()
		for o in face.get_children():
			if not o is MeshInstance3D or not o.name.begins_with(group): continue
			var box=o.transform*o.get_aabb()
			var rect=Rect2(box.position.x,box.position.y,box.size.x,box.size.y)
			area=area.merge(rect) if area.has_area() else rect
		if area.has_area():
			if key=="island_front":
				# Frame the hairline, even on front pieces with long side locks.
				focus(stage,actor,face,Vector3(0,offset+51,0),maxf(47,60/aspect))
				return
			var extent=maxf(area.size.x/aspect,area.size.y)
			focus(stage,actor,face,Vector3(area.get_center().x,area.get_center().y,0),maxf(32,extent*1.10))
		else: stage.fit_portrait(actor)
		return
	var anchor=Vector3(0,offset+33,0)
	var span=74.0
	# The face mask uses 512 logical units with ~0.196 model units per
	# texel. Follow the actual decal pivot after size/spacing/rotation.
	var decal=null
	match key:
		"island_eye","lid","lash","sparkle","hide_eyeshadow":
			decal=face.lids[0][0]
			span=maxf(24,absf(decal.scale.x)*40)
		"island_brow":
			decal=face.brows[0][0]
			span=maxf(22,absf(decal.scale.x)*37)
		"island_mouth":
			decal=face.lips[0]
			span=maxf(25,absf(decal.scale.x)*43)
		"island_stache":
			anchor.y=offset+31-1.69*d.stache_y
			span=maxf(32,(1+0.4*d.stache_size)*16.2)
		"island_nose":
			anchor=Island.nose_anchor(d,offset)
			span=maxf(18,(0.4+0.17*d.nose_size)*21)
		"glasses3d","glass_tint":
			anchor=Island.glass_anchor(d,offset)
			span=maxf(46,(0.4+0.15*d.glass_size)*58)/aspect
		"island_beard","stubble3d":
			anchor.y=offset+9
			span=54
		"mole":
			anchor=Vector3((142.13+14.234*d.mole_x-256)*0.196,offset+52.5-d.mole_y*1.69,0)
			span=28
		"ears":
			anchor=Vector3(26,offset+23,4)
			span=32
		"blush3d","wrinkle_low":
			anchor.y=offset+24
			span=53
		"wrinkle_up":
			anchor.y=offset+44
			span=45
		"mood": span=63
	if decal:
		anchor.x=clampf((decal.position.x-256)*0.196,-20,20)
		anchor.y=offset+80.7-decal.position.y*0.196
	focus(stage,actor,face,anchor,span)

static func focus(stage,actor,face,anchor,span):
	var center=face.to_global(anchor)
	var factor=stage.size.y/(span*stage.units*face.global_basis.y.length())
	actor.scale*=factor
	actor.position.x=(actor.position.x-center.x)*factor
	actor.position.y=(actor.position.y-center.y)*factor
