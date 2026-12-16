extends Control
# The time ruler is drawn in logical pixels, with a larger hit area than its marks.
signal scrubbed(at,finished)
var track
var ink
var red
var at=0
var dragging=false
var font
var edit=true

func setup(ui,data):
	track=data
	ink=Color(ui.ink)
	red=Color(ui.visuals.skin.marker)
	font=ui.visuals.PIXEL if ui.visuals.pixels() else ui.Bold
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND

func _draw():
	if not track: return
	var y=31
	var length=size.x-24
	var base=Color(ink,0.18)
	draw_line(Vector2(12,y),Vector2(size.x-12,y),base,4,true)
	for i in 41:
		var x=12+length*i/40
		var deep=9 if i%10==0 else (6 if i%5==0 else 3)
		draw_line(Vector2(x,y-deep),Vector2(x,y+deep),base,1.3,true)
	var pos=12+length*at/1000.0
	draw_line(Vector2(12,y),Vector2(pos,y),red,3,true)
	var count=track.frames.size()
	var active=false
	for f in track.frames:
		var x=12+length*f.at/1000.0
		var selected=f.at==at
		if selected: active=true
		var color=red if selected else ink
		var r=8 if selected else 6
		draw_colored_polygon(PackedVector2Array([Vector2(x-r,y),Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r)]),color)
	draw_line(Vector2(pos,y-12),Vector2(pos,y+13),red,2.4,true)
	draw_circle(Vector2(pos,y),3.0,Color.WHITE)
	var t=("%.2f / %d s"%[at*track.duration/1000.0,track.duration]).replace(".",",")
	draw_string(font,Vector2(4,14),t,HORIZONTAL_ALIGNMENT_LEFT,136,14,ink)
	draw_string(font,Vector2(size.x-220,14),("%d clés"%count if count!=1 else "1 clé"),HORIZONTAL_ALIGNMENT_RIGHT,216,14,red if active else ink)

func _gui_input(event):
	if not edit: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging=event.pressed
		scrub(event.position.x,not dragging)
	elif event is InputEventMouseMotion and dragging:
		scrub(event.position.x,false)

func scrub(x,finished):
	var value=clampi(roundi(1000*(x-12)/(size.x-24)),0,1000)
	var nearest=16
	var target=value
	for f in track.frames:
		var distance=absi(f.at-value)
		if distance<nearest:
			nearest=distance
			target=f.at
	scrubbed.emit(target,finished)
