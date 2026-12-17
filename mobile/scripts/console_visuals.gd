extends RefCounted

const NAMES=["Studio Rouge","NES","SNES","Game Boy","N64","Mii Channel","Mii 3DS","Mii Wii U","Virtual Boy","Nintendo Switch"]
const NOTES=[
	["Style d’origine","Éclairage selon la qualité 3D."],
	["8 bits · 25 couleurs","Encre noire et tons francs."],
	["16 bits · 256 couleurs","Ombres en paliers et ciel pastel."],
	["Écran LCD · 4 tons","Pixels carrés et verts d’olive."],
	["Facettes · 240 lignes","Textures 32 × 32 · RVB 5 bits."],
	["Atelier Wii","Reflets chauds et onglets lagon."],
	["Atelier à deux écrans","Damier turquoise et outils latéraux."],
	["Atelier panoramique","Cheveux satinés et bandeau vert."],
	["LED · 4 intensités","Rouge sur noir et grille en relief."],
	["Menu HOME","Tuiles colorées et sélection cyan."]]
const PIXEL=preload("res://art/Jersey10-Regular.ttf")
const FILTER=preload("res://scripts/console_filter.gdshader")
const LOW=preload("res://scripts/low_poly.gd")
const COLUMNS=[0,144,192,108,240,640,400,1280,224,1280]
static var cubes={}
static var current=0
var home=preload("res://scripts/console_home.gd").new()
var editor=preload("res://scripts/console_editor.gd").new()
var screen
var ui

static func pixels():
	return current in [1,2,3,8]

static func palette_for(id):
	if not cubes.has(id):
		var path="res://art/retro/"+NAMES[id].to_lower()+".lut"
		var data=FileAccess.get_file_as_bytes(path)
		assert(data.size()==32*32*32*3)
		cubes[id]=ImageTexture.create_from_image(Image.create_from_data(1024,32,false,Image.FORMAT_RGB8,data))
	return cubes[id]

# Post-process the finished composition, including the 2D layers inside photos
# and films. Applying the same lookup to the UI leaves the touch grid intact.
static func attach(parent,controls=false,logical=432.0):
	if not current: return
	var layer=CanvasLayer.new()
	layer.name="ConsoleFilter"
	layer.layer=110
	parent.add_child(layer)
	var rect=ColorRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat=ShaderMaterial.new()
	mat.shader=FILTER
	mat.set_shader_parameter("style",current)
	mat.set_shader_parameter("controls",controls)
	var cols=float(COLUMNS[current])
	# Interface gets its own, finer text grid, especially for the four-tone LCD.
	if controls: cols=432.0
	else: cols=maxf(36,cols*logical/432.)
	mat.set_shader_parameter("columns",cols)
	if current in [1,2]: mat.set_shader_parameter("palette",palette_for(current))
	rect.material=mat
	layer.add_child(rect)
	return mat

func install(app):
	ui=app
	var id=app.db.settings.console
	if current!=id:
		editor.advanced=false
		LOW.reset()
	current=id
	RenderingServer.global_shader_parameter_set("console_style",current)

var skin=preload("res://scripts/console_skin.gd").new()

func theme():
	skin.apply(ui,current)

func page_filter():
	screen=null
	if pixels() or (current and ui.route=="Partie"):
		screen=attach(ui.page,pixels())

func protect(rect):
	if not screen or rect.get_viewport()!=ui.get_viewport(): return
	var mat=screen
	var bounds=rect.get_global_rect().grow(2)
	var ratio=ui.get_viewport_rect().size
	mat.set_shader_parameter("untouched",Vector4(bounds.position.x/ratio.x,bounds.position.y/ratio.y,bounds.end.x/ratio.x,bounds.end.y/ratio.y))
	rect.tree_exiting.connect(func(): mat.set_shader_parameter("untouched",Vector4.ONE*-1.0),CONNECT_ONE_SHOT)

func choose(index):
	if current!=index: ui.set_preference("console",index)

func settings(prefs):
	var p=prefs.p
	var w=prefs.w
	var h=prefs.h
	var height=156+prefs.extra*0.45
	prefs.box(0,height)
	prefs.line(NAMES[current],height/2-67,25,false,18,w*0.53)
	prefs.line(NOTES[current][0],height/2-21,16,false,18,w*0.53)
	prefs.line(NOTES[current][1],height/2+7,15,true,18,w*0.53)
	var view=ui.stage(p,w*0.56,6,w*0.43,height-12)
	view.lighting.glasshouse(prefs.opts.quality>0 and prefs.opts.occlusion)
	var actor=view.put(ui.current(),w*0.21,height-20,height-25,-0.12)
	view.fit_full_body(actor,6)
	if prefs.opts.motion: actor.animate()
	else: ui.freeze_preview(view.vp)
	var y=height+8
	prefs.line("Choisir un style",y,19)
	y+=33
	var dy=(h-y-96)/ceilf(NAMES.size()/2.0)
	var dx=(w+10)/2
	for i in NAMES.size():
		var on=current==i
		var b=ui.btn(p,"",i%2*dx,y+int(i/2)*dy,dx-10,dy-6,choose.bind(i),ui.RED if on else ui.card,ui.ink,16,15)
		b.accessibility_name=NAMES[i]+(", sélectionné" if on else "")
		var swatches=["e41c36","155fd9","9050c0","8bac0f","edb12e","05ae94","2dceb2","8ad720","e80000","00a9b5"]
		var fg=ui.WHITE if on else ui.ink
		var cy=(dy-6)/2
		ui.panel(b,12,cy-14,28,28,ui.WHITE if on else swatches[i],7)
		if on: ui.label(b,"✓",12,cy-14,28,28,20,ui.RED)
		else: ui.symbol(b,"brand" if i>=5 or i==0 else "quality",17,cy-9,18,"ffffff")
		ui.label(b,NAMES[i],49,0,dx-64,dy-6,17,fg,true,0)
	prefs.line("Effet immédiat · Tes Mii restent inchangés.",h-93,15,true,0,w,1)
	prefs.action("Retour à l’affichage",h-52,prefs.open.bind("Affichage"),true)

func backdrop(parent,w,h):
	var surface=ColorRect.new()
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/console_hills.gdshader")
	mat.set_shader_parameter("style",current)
	mat.set_shader_parameter("grid",Vector2(w,h)*COLUMNS[current]/432.0)
	surface.material=mat
	ui.place(parent,surface,0,0,w,h)
	ui.panel(parent,0,0,w,72,ui.RED,0)

func sprite(icon,w,h):
	if not current or icon.material or icon.texture is ViewportTexture or not icon.texture: return
	if icon.has_meta("unfiltered") or minf(w,h)<1: return
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://scripts/console_sprite.gdshader")
	var size=Vector2(w,h)
	var pitch=[1.,2.15,1.65,2.4,1.5,1.0,1.1,0.55,1.8,0.5][current]
	mat.set_shader_parameter("cells",(size/pitch).round().max(Vector2(14,14)))
	icon.material=mat
