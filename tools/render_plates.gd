extends SceneTree
# godot --path mobile --resolution 432x768 --script ../tools/render_plates.gd
# Fixed demo data only. No library, network, Android plugin or live avatar.
const DATA=preload("res://scripts/technical_topics.gd").CHAPTERS
const REG=preload("res://art/Regular.ttf")
const BOLD=preload("res://art/Bold.ttf")
const INK="212938"
const RED="d61431"
const MUTE="465771"
const COLORS=[RED,"205ac3","007361","6f43ae"]
var canvas
var sample
var failures=[]
var id

func _initialize():
	run.call_deferred()

func rect(x,y,w,h,color,r=0):
	var p=Panel.new()
	var style=StyleBoxFlat.new()
	style.bg_color=Color(color)
	style.set_corner_radius_all(r)
	p.add_theme_stylebox_override("panel",style)
	canvas.add_child(p)
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)

func text(x,y,w,h,body,fs,color=INK,bold=true,center=false):
	var font=BOLD if bold else REG
	while fs>13 and font.get_string_size(body,0,-1,fs).x>w: fs-=1
	if fs<15 or font.get_string_size(body,0,-1,fs).x>w: failures.append([id,body,fs])
	var l=Label.new()
	l.text=body
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(color))
	l.horizontal_alignment=1 if center else 0
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	canvas.add_child(l)
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)

func arrow(a,b,color):
	var line=Line2D.new()
	line.default_color=Color(color)
	line.width=4
	line.add_point(a)
	line.add_point(b)
	canvas.add_child(line)
	var tip=Polygon2D.new()
	tip.color=Color(color)
	tip.polygon=PackedVector2Array([Vector2(0,0),Vector2(-13,-8),Vector2(-13,8)])
	tip.position=b
	tip.rotation=(b-a).angle()
	canvas.add_child(tip)

func qr(key):
	rect(19,135,394,394,"ffffff",18)
	if key=="@zigzag":
		for j in 8:
			for i in 8:
				rect(29+i*47,145+j*47,44,44,["ebe6f6","dcf3ed","e5edfc","fce4e9"][i/2],6)
		for j in 4:
			var x=380-94*j
			var y=496 if j%2==0 else 167
			var step=-47 if j%2==0 else 47
			for i in 8:
				arrow(Vector2(x,y+i*step),Vector2(x-47,y+i*step),COLORS[j])
				if i<7: arrow(Vector2(x-47,y+i*step),Vector2(x,y+(i+1)*step),COLORS[j])
			if j<3: arrow(Vector2(x-47,y+7*step),Vector2(x-94,y+7*step),COLORS[j])
		text(331,495,82,32,"Début",17,RED,true,true)
		return
	var img=TextureRect.new()
	img.texture=ImageTexture.create_from_image(sample)
	img.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	img.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	canvas.add_child(img)
	img.position=Vector2(30,146)
	img.size=Vector2(372,372)
	if key=="@finder":
		for pos in [Vector2(46,162),Vector2(358,162),Vector2(46,474)]:
			var line=Line2D.new()
			line.default_color=Color(RED)
			line.width=5
			line.points=PackedVector2Array([Vector2(-4,-4),Vector2(32,-4),Vector2(32,32),Vector2(-4,32),Vector2(-4,-4)])
			line.position=pos
			canvas.add_child(line)

func draw_plate(info,icon,chapter):
	canvas=Control.new()
	root.add_child(canvas)
	rect(0,0,432,768,"edf2f9")
	rect(0,0,432,113,INK)
	var symbol=TextureRect.new()
	symbol.texture=load("res://art/rouge/"+icon+".svg")
	symbol.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	symbol.modulate=Color.WHITE
	canvas.add_child(symbol)
	symbol.position=Vector2(24,18)
	symbol.size=Vector2(27,27)
	text(63,14,345,36,chapter.to_upper(),18,"cbd7eb")
	text(23,51,386,48,info[0],30,"ffffff")
	if id in ["@sample","@finder","@zigzag"]:
		qr(id)
		for n in range(1,info.size()):
			var r=info[n].split("|")
			var y=542+(n-1)*82
			rect(21,y,390,75,"ffffff",14)
			text(35,y+7,363,29,r[1],22,COLORS[n-1])
			text(35,y+35,363,33,r[2],19,MUTE,false)
		if id=="@sample":
			text(21,636,390,42,"Code lisible   ·   85 × 85 modules",22,RED,true,true)
	else:
		var linked=info[1].begins_with("01|")
		for n in 4:
			var r=info[n+1].split("|")
			var y=135+n*145
			var tint=COLORS[n]
			rect(20,y+3,392,124,"d9e2f0",19)
			rect(20,y,392,124,"ffffff",19)
			rect(33,y+15,86,46,tint,13)
			text(37,y+15,78,46,r[0],23,"ffffff",true,true)
			text(132,y+11,266,52,r[1],25,INK)
			text(36,y+66,361,42,r[2],21,MUTE,false)
			if n<3 and linked: arrow(Vector2(76,y+118),Vector2(76,y+151),"98aecb")
	rect(21,713,390,2,"ccd6e5")
	text(23,722,386,33,"Mii Plaza    /    Documentation technique",17,MUTE,true,true)

func run():
	if root.size!=Vector2i(432,768):
		printerr("Expected 432x768")
		quit(2)
		return
	sample=Image.load_from_file(ProjectSettings.globalize_path("res://../tools/zoe-qr.png"))
	var zip=ZIPPacker.new()
	var temp="res://art/collection/technical.tmp"
	if zip.open(temp)!=OK or sample==null:
		quit(2)
		return
	var seen={}
	for theme in DATA:
		for item in theme[3]:
			for card in item.slice(4):
				id=card[0]
				if not id.begins_with("@"): continue
				if seen.has(id): failures.append(id)
				seen[id]=true
				draw_plate(card[4],theme[0],theme[1])
				await process_frame
				await RenderingServer.frame_post_draw
				var img=root.get_texture().get_image()
				var bytes=img.save_png_to_buffer()
				zip.start_file(id+".png")
				zip.write_file(bytes)
				zip.close_file()
				canvas.free()
	zip.close()
	print(seen.size()," diagrams, errors ",failures)
	if not failures: DirAccess.rename_absolute(temp,"res://art/collection/technical.pack")
	quit(int(not failures.is_empty()))
