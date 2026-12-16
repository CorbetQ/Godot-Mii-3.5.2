extends "res://scripts/plaza_module.gd"
# Guided reverse lookup against the same editor grids as the console guide.
const Guide=preload("res://scripts/console_link.gd")
const CATEGORIES=["Portrait","Visage","Cheveux","Sourcils","Yeux","Nez","Bouche","Lunettes"]
const KEYS=["","face","hair","brow","eye","nose","mouth","glasses"]
var source=0
var category=0
var sheet=0
var image
var original
var frame
var cropping=false
var crop=Rect2(0,0,1,1)
var before={}
var draft={}
var rect
var result=""
var candidate=-1

func grid():
	var nx=source==1
	match category:
		1: return [Guide.NX_FACE,4,3] if nx else [range(8),2,4]
		2: return [Guide.NX_HAIR,6,5] if nx else [Guide.WII_HAIR,3,4]
		3: return [Guide.BROWS,6 if nx else 3,4]
		4: return [Guide.EYES if nx else Guide.EYES.slice(0,48),6 if nx else 3,5 if nx else 4]
		5: return [Guide.NOSES,6,3] if nx else [Guide.NOSES.slice(0,12),3,4]
		6: return [Guide.NX_MOUTH,6,6] if nx else [Guide.WII_MOUTH,3,4]
		7: return [Guide.NX_GLASSES,5,4] if nx else [range(9),3,3]
	return [[],1,1]

func draw(app):
	prepare(app)
	if not draft: draft=ui.demo(4)
	if cropping: return framing()
	row(["Wii","Switch"],81,select,source)
	var g=grid()
	var pages=maxi(1,ceili(float(g[0].size())/(g[1]*g[2])))
	button(CATEGORIES[category]+"   ›",139,cycle,false,16,w*0.52)
	button("Page %d / %d"%[sheet+1,pages],139,turn.bind(pages),false,w*0.52+26,w*0.48-42).disabled=pages==1
	var height=h-507
	if image:
		var factor=minf((w-32)/image.get_width(),height/image.get_height())
		var size=Vector2(image.get_size())*factor
		rect=Rect2((w-size.x)/2,197+(height-size.y)/2,size.x,size.y)
		var texture=ui.draw_qr(p,image,rect.position.x,rect.position.y,size.x,size.y)
		texture.mouse_filter=Control.MOUSE_FILTER_STOP
		texture.gui_input.connect(tap)
		if category:
			var cell=size/Vector2(g[1],g[2])
			for i in g[1]*g[2]:
				var pos=rect.position+Vector2(i%g[1],i/g[1])*cell
				var frame=ui.panel(p,pos.x,pos.y,cell.x,cell.y,"00000000",3,0,4 if i==candidate else 1)
				frame.get_theme_stylebox("panel").border_color=Color(ui.RED if i==candidate else "ffffff88")
	else:
		var box=ui.panel(p,16,197,w-32,height,ui.surface,18)
		ui.symbol(box,"scan",box.size.x/2-31,box.size.y/2-43,62)
		ui.label(box,"Importer une capture de la console",4,height/2+21,box.size.x-8,43,16,ui.ink)
	if original: button("Recadrer le portrait" if category==0 else "Recadrer la grille",h-304,begin_crop,false,16,w-32,42)
	else: title("Centre le visage avec l’outil de recadrage." if category==0 else "Isole la grille, puis vérifie la case.",h-308,16)
	preview(draft,h-259,156,true,16,154)
	title(result if result else "Analyse expérimentale",h-253,16,178,w-190)
	title("Touche une case pour corriger" if category else "Teint, cheveux, lunettes",h-208,14,174,w-182)
	button("Importer une image",h-154,ui.pick.bind("extra_screen"),false,178,w-194)
	row(["Recommencer","Retoucher   ›"],h-75,finish,1)

func begin_crop():
	cropping=true
	refresh()

func framing():
	title("Isole le visage" if not category else "Aligne les cases de la grille",80,22)
	title("Glisse les coins rouges ou déplace le cadre.",124,15)
	var pixels=Vector2(original.get_size())
	var size=pixels*minf((w-58)/pixels.x,(h-337)/pixels.y)
	var pos=Vector2((w-size.x)/2,184+(h-337-size.y)/2)
	ui.draw_qr(p,original,pos.x,pos.y,size.x,size.y)
	frame=ui.place(p,preload("res://scripts/selection_frame.gd").new(),pos.x,pos.y,size.x,size.y)
	frame.handle=Color(ui.visuals.skin.marker)
	frame.area=crop
	frame.cells=Vector2i(grid()[1],grid()[2])
	button("Image entière",h-126,reset_frame)
	row(["Annuler","Analyser"],h-67,end_crop,1)

func reset_frame():
	frame.area=Rect2(0,0,1,1)
	frame.queue_redraw()

func end_crop(i):
	cropping=false
	if i:
		crop=frame.area
		image=original.get_region(frame.region(original.get_size()))
		# A guess made on the full screenshot must not survive a failed crop.
		draft=before.duplicate(true)
		analyse()
	refresh()

func back():
	if cropping: end_crop(0)
	else: super.back()

func select(i):
	source=i
	sheet=0
	reset_source()

func cycle():
	category=(category+1)%CATEGORIES.size()
	sheet=0
	reset_source()

func turn(n):
	sheet=(sheet+1)%n
	if image:
		draft=before.duplicate(true)
		if candidate>=0: apply_cell(candidate)
		else: analyse()
	refresh()

func reset_source():
	leave()
	refresh()

func finish(i):
	if i: ui.start_creation("Mon Mii",draft)
	else:
		draft=ui.demo(4)
		reset_source()

func leave():
	cropping=false
	crop=Rect2(0,0,1,1)
	original=null
	before={}
	image=null
	result=""
	candidate=-1

func tap(e):
	if category and e is InputEventMouseButton and e.pressed:
		var g=grid()
		var uv=e.position/rect.size
		apply_cell(int(uv.x*g[1])+g[1]*int(uv.y*g[2]))
		refresh()

func apply_cell(i):
	var g=grid()
	var n=sheet*g[1]*g[2]+i
	if i<0 or n>=g[0].size():
		candidate=-1
		result="Choisis la case"
		return
	candidate=i
	draft[KEYS[category]]=g[0][n]
	if category==4: draft.eye_rot=Data.C.EYE_ZERO[draft.eye]
	if category==3: draft.brow_rot=Data.C.BROW_ZERO[draft.brow]
	result="Ligne %d   ·   Case %d"%[i/g[1]+1,i%g[1]+1]

static func highlighted(img,cols,rows):
	# A selection border has more chroma than the neutral button edges.
	var best=0.16
	var runner=0.0
	var winner=-1
	for i in rows*cols:
		var score=0.0
		for j in 28:
			var t=0.12+0.76*j/28
			for b in [0.04,0.10,0.90,0.96]:
				for side in [Vector2(t,b),Vector2(b,t)]:
					var v=(Vector2(i%cols,i/cols)+side)*Vector2(img.get_size())/Vector2(cols,rows)
					score+=img.get_pixelv(Vector2i(v)).s/224
		if score>best:
			runner=best
			best=score
			winner=i
		else: runner=maxf(score,runner)
	return winner if best-runner>0.045 else -1

static func median(img,x,y,x2,y2):
	var colors=[]
	for col in range(x,x2):
		for line in range(y,y2): colors.append(img.get_pixel(col,line))
	colors.sort_custom(func(a,b): return a.v<b.v)
	return colors[colors.size()/2]

func portrait():
	var img=image.duplicate()
	img.resize(100,100,Image.INTERPOLATE_BILINEAR)
	var hair=median(img,32,12,68,24)
	var skin=median(img,29,60,44,69)
	var face=ui.face_creator
	draft.custom.skin=skin.to_html(false)
	draft.skin=face.nearest(skin,Data.SKIN)
	for k in ["brow_color","hair_color"]:
		draft[k]=face.nearest(hair,Data.HAIR)
		draft.custom[k]=hair.to_html(false)
	var dark=0
	for x in [20,21,22,47,48,50,51,78,79,80]:
		for y in range(42,59):
			if img.get_pixel(x,y).v<skin.v*0.46: dark+=1
	draft.glasses=1 if dark>18 else 0
	result="Couleurs estimées"

func receive(kind,value):
	if kind!="extra_screen": return
	var loaded=Image.new()
	var bytes=Marshalls.base64_to_raw(value)
	if loaded.load_png_from_buffer(bytes)!=OK and loaded.load_jpg_from_buffer(bytes)!=OK:
		return ui.toast("Image illisible")
	before=draft.duplicate(true)
	original=loaded
	image=original
	crop=Rect2(0,0,1,1)
	cropping=false
	analyse()
	refresh()

func analyse():
	candidate=-1
	if category==0: portrait()
	else: apply_cell(highlighted(image,grid()[1],grid()[2]))
