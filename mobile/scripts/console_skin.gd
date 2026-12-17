extends RefCounted

# Every layout uses the same roles, including the sidebar, tools and dialogs.
# Palette samples, photos and QR matrices have no role and stay untouched.
const FINISH=preload("res://scripts/console_skin.gdshader")
const PRIMARY=["","163795","493698","29432b","193e98","006e65","006950","427000","550000","0065bd"]
const LIGHT=[
	[],["101b47","83b5fa","f7f8ff","c0d8ff","162555"],
	["271a55","d9d4fa","fffaff","cdc6ff","46337d"],
	["132b13","9aba6a","e2f6aa","a1c96a","142c17"],
	["112650","c6deff","f2f8ff","b5d4ff","182f6c"],
	["203d43","d5eeee","f7fffe","bbdbda","779f9d"],
	["133c35","ccfae8","f7fff8","a8eccf","549b80"],
	["263a13","e4f9bd","fffff8","d0f29e","91b560"],
	["ff0000","000000","100000","330000","aa0000"],
	["282b30","eeeeee","ffffff","e0e3e5","d1d4d7"]]
const NIGHT=[
	[],["f8fbff","0b1230","17295a","253f80","7796db"],
	["fff8ff","171234","30244e","463268","a894df"],
	["ebffb7","101b10","273928","435437","afcf75"],
	["f6fbff","081532","192d57","23457c","6397e6"],
	["ebffff","0c1d24","20373e","30555b","65969c"],
	["e5fff7","09251e","163e35","215c49","56a88c"],
	["f9ffec","152010","28391c","3d542a","87ae59"],
	["ff0000","000000","100000","330000","aa0000"],
	["f8fafc","242526","343638","414448","55585b"]]
enum Role { PAPER, HEADER, TILE, BAR, STAGE, HERO }
var mode=0
var edge
var line
var pressed
var deep
var marker
var indicator
var materials={}
var signature=[]

func apply(ui,id):
	mode=id
	indicator=["","ffe42b","ffe873","e7ffa7","ffcb16","b8fff6","bcffce","faff85","ff0000","36f6df"][id]
	var key=[id,ui.dark,ui.contrast,ui.RED]
	if key!=signature:
		signature=key
		materials.clear()
		ui.thumb=null
	edge="4b5260" if ui.dark else "e0e4e9"
	if id:
		ui.RED=PRIMARY[id]
		var sw=(NIGHT if ui.dark else LIGHT)[id]
		edge=sw[4]
		ui.surface=sw[3]
		if not ui.contrast or id==8:
			ui.ink=sw[0]
			ui.canvas_color=sw[1]
			ui.card=sw[2]
	var primary=Color(ui.RED)
	deep=primary.darkened(0.27).to_html(false)
	pressed=Color(ui.card).lerp(primary.lightened(0.32) if ui.dark else primary,0.28 if ui.dark else 0.18).to_html(false)
	line=Color(ui.card).lerp(Color(ui.ink),0.28 if ui.dark else 0.18).to_html(false)
	marker=primary.lightened(0.63).to_html(false) if ui.dark else ui.RED

	if id==8:
		marker=indicator
		line="aa0000"
		pressed="550000"
	if id==9: marker="00d4ce" if ui.dark else "00bfc7"

func box(s,r,shadow,border):
	if not mode or r<=0: return
	if mode==8:
		s.set_corner_radius_all(0)
		s.anti_aliasing=false
		s.shadow_size=0
		if border:
			s.border_color=Color(edge)
			s.set_border_width_all(1)
		return
	if mode==9:
		s.set_corner_radius_all(5 if r>=8 and r<20 else r)
		s.shadow_size=1 if shadow else 0
		s.shadow_offset=Vector2(0,1)
		s.shadow_color=Color("11182020")
		s.border_color=Color(edge)
		return
	if mode<=3:
		s.set_corner_radius_all(3 if mode==2 else 1)
		s.anti_aliasing=false
		s.shadow_size=0
	elif mode==4:
		s.set_corner_radius_all(mini(r,7))
	elif mode==5:
		s.set_corner_radius_all(mini(r+3,24))
	elif mode==6:
		s.set_corner_radius_all(mini(r,10))
	if border or shadow:
		s.border_color=Color(edge)
		s.set_border_width_all(2 if mode<=4 else 1)
		s.border_width_bottom=4 if mode<=4 else 2
		if mode>=4:
			s.shadow_color=Color(edge,0.33 if mode==4 else 0.23)
			s.shadow_offset=Vector2(0,2)
			s.shadow_size=1 if mode==4 else 3

func tone(ui,node,color,w,h,role=Role.TILE):
	if not mode or ui.contrast or w<12 or h<12: return
	if role==Role.TILE and Color(color) not in [Color(ui.card),Color(ui.RED),Color(ui.muted_theme),Color(ui.surface),Color.WHITE,Color(deep)]: return
	# Materials are shared across cells of a grid, never across dimensions.
	var key=Vector3i(roundi(w),roundi(h),role)
	if not materials.has(key):
		var mat=ShaderMaterial.new()
		mat.shader=FINISH
		mat.set_shader_parameter("extent",Vector2(w,h))
		mat.set_shader_parameter("role",role)
		mat.set_shader_parameter("night",ui.dark)
		if materials.size()>=128: materials.erase(materials.keys().front())
		materials[key]=mat
	node.material=materials[key]

# Built-in windows are drawn by a separate viewport, outside the page shader.
func picker(ui,button):
	if not mode and not ui.dark and ui.RED=="e41c36": return
	var theme=Theme.new()
	theme.default_font=ui.visuals.PIXEL if ui.visuals.pixels() else ui.Regular
	theme.default_font_size=17
	var bg=ui.style(ui.card,12,0,1)
	bg.set_content_margin_all(10)
	theme.set_stylebox("panel","PopupPanel",bg)
	for type in ["Button","LineEdit","OptionButton","Label","CheckButton"]:
		for state in ["","_hover","_focus","_pressed","_hover_pressed"]:
			theme.set_color("font"+state+"_color",type,Color(ui.ink))
		if type in ["Label","CheckButton"]: continue
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			var skin=ui.style(ui.surface if state=="normal" else pressed,6,0,1)
			skin.set_content_margin_all(5)
			theme.set_stylebox(state,type,skin)
	theme.set_color("caret_color","LineEdit",Color(marker))
	button.theme=theme
	button.picker_created.connect(func(): button.get_popup().theme=theme)
