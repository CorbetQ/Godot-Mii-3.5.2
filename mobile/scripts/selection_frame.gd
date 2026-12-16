extends Control
var handle=Color.WHITE
# Selection is relative to the displayed image, independent of screen DPI.
var area=Rect2(0,0,1,1)
var cells=Vector2i.ONE
var drag=-1
var start
var origin

func bounds():
	return Rect2(area.position*size,area.size*size)

func corners(r):
	return [r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)]

func _draw():
	var r=bounds()
	var shade=Color("11172e99")
	draw_rect(Rect2(0,0,size.x,r.position.y),shade)
	draw_rect(Rect2(0,r.end.y,size.x,size.y-r.end.y),shade)
	draw_rect(Rect2(0,r.position.y,r.position.x,r.size.y),shade)
	draw_rect(Rect2(r.end.x,r.position.y,size.x-r.end.x,r.size.y),shade)
	for i in range(1,cells.x):
		var x=r.position.x+r.size.x*i/cells.x
		guide(Vector2(x,r.position.y),Vector2(x,r.end.y))
	for j in range(1,cells.y):
		var y=r.position.y+r.size.y*j/cells.y
		guide(Vector2(r.position.x,y),Vector2(r.end.x,y))
	draw_rect(r,Color("152342bb"),false,5)
	draw_rect(r,Color.WHITE,false,2)
	for point in corners(r):
		draw_circle(point,10,Color.WHITE)
		draw_circle(point,7,handle)

func guide(a,b):
	draw_line(a,b,Color("11172e99"),3.0)
	draw_line(a,b,Color.WHITE,1.0)

func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		drag=-1
		if event.pressed:
			origin=bounds()
			start=event.position
			var distance=32.0
			for i in 4:
				var d=corners(origin)[i].distance_to(start)
				if d<distance:
					drag=i
					distance=d
			if drag<0 and origin.has_point(start): drag=4
	elif event is InputEventMouseMotion and drag>=0:
		move_to(event.position)

func move_to(point):
	var delta=point-start
	var r=origin
	if drag==4:
		r.position=(r.position+delta).clamp(Vector2.ZERO,size-r.size)
	else:
		var min_size=Vector2(54,54).min(size)
		var a=origin.position
		var b=origin.end
		if drag in [0,3]: a.x=clampf(a.x+delta.x,0,b.x-min_size.x)
		else: b.x=clampf(b.x+delta.x,a.x+min_size.x,size.x)
		if drag in [0,1]: a.y=clampf(a.y+delta.y,0,b.y-min_size.y)
		else: b.y=clampf(b.y+delta.y,a.y+min_size.y,size.y)
		r=Rect2(a,b-a)
	area=Rect2(r.position/size,r.size/size)
	queue_redraw()

func region(pixels):
	var a=Vector2i((area.position*Vector2(pixels)).round()).clamp(Vector2i.ZERO,pixels-Vector2i.ONE)
	var b=Vector2i((area.end*Vector2(pixels)).round()).clamp(a+Vector2i.ONE,pixels)
	return Rect2i(a,b-a)
